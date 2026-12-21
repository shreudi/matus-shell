#!/usr/bin/env python3
"""Format QML via the same qmlls binary the VS Code Qt/QML extension uses,
so CLI formatting and editor format-on-save can never disagree.

Incremental: files whose content hash matches .qmlformat.cache are skipped,
so the common edit-check cycle only pays for the files actually touched.
Parallel: large batches are split across several qmlls clients — qmlls is
single-threaded and long single sessions segfault nondeterministically
(observed around Modules/Drawers/Launcher), so short parallel
sessions are both faster and more stable.

Usage: qmlformat.py [--check] [--all] file.qml ...
    default: rewrite files in place
    --check: report only, exit 1 if any file would change
    --all: ignore the cache and check every file
"""

import concurrent.futures
import hashlib
import json
import os
import re
import selectors
import shutil
import subprocess
import sys

VSCODE_QMLLS = os.path.expanduser(
    "~/.config/Code/User/globalStorage/theqtcompany.qt-qml/qmlls/files/qmlls"
)
QMLLS = shutil.which("qmlls6") or os.environ.get("QMLLS") or VSCODE_QMLLS
RESPONSE_TIMEOUT = 30  # seconds; normal responses take ~100ms
REPO_ROOT = os.path.abspath(
    os.path.join(os.path.dirname(os.path.abspath(__file__)), os.pardir, os.pardir)
)
CACHE_FILE = os.path.join(REPO_ROOT, ".qmlformat.cache")
FULL_RUN_CHUNKS = 8  # parallel qmlls clients for large batches
CHUNK_MIN = 32  # below this many files, one client is cheaper than spinning up several

GREEN = "\033[0;32m"
YELLOW = "\033[0;33m"
BOLD = "\033[1m"
RESET = "\033[0m"


def content_hash(text):
    return hashlib.sha1(text.encode("utf-8")).hexdigest()


def load_cache():
    try:
        with open(CACHE_FILE, encoding="utf-8") as fh:
            data = json.load(fh)
        return data if isinstance(data, dict) else {}
    except (OSError, ValueError):
        return {}


def save_cache(cache):
    with open(CACHE_FILE, "w", encoding="utf-8") as fh:
        json.dump(cache, fh)


def split_chunks(items, n):
    size = -(-len(items) // n)
    return [items[i : i + size] for i in range(0, len(items), size)]


class QmlsClient:
    def __init__(self, binary):
        if not os.path.isfile(binary):
            sys.exit(f"qmlls not found at {binary} (set QMLLS env to override)")
        # bufsize=0 so select() on the fd never fights an internal read buffer
        self.proc = subprocess.Popen(
            [binary],
            stdin=subprocess.PIPE,
            stdout=subprocess.PIPE,
            stderr=subprocess.DEVNULL,
            bufsize=0,
        )
        self._sel = selectors.DefaultSelector()
        self._sel.register(self.proc.stdout, selectors.EVENT_READ)
        self._buf = b""
        self._id = 0

    def send(self, method, params, notification=False):
        msg = {"jsonrpc": "2.0", "method": method, "params": params}
        if not notification:
            self._id += 1
            msg["id"] = self._id
        data = json.dumps(msg).encode()
        self.proc.stdin.write(b"Content-Length: %d\r\n\r\n" % len(data) + data)
        self.proc.stdin.flush()
        return None if notification else self._id

    def _read_chunk(self, n):
        if not self._sel.select(RESPONSE_TIMEOUT):
            raise RuntimeError(f"qmlls did not respond within {RESPONSE_TIMEOUT}s")
        chunk = self.proc.stdout.read(n)
        if not chunk:
            raise RuntimeError("qmlls exited unexpectedly")
        self._buf += chunk

    def _read_line(self):
        while True:
            nl = self._buf.find(b"\n")
            if nl != -1:
                line, self._buf = self._buf[: nl + 1], self._buf[nl + 1 :]
                return line
            self._read_chunk(4096)

    def read(self):
        length = 0
        while True:
            line = self._read_line()
            if line in (b"\r\n", b"\n"):
                break
            key, _, value = line.decode().partition(":")
            if key.strip().lower() == "content-length":
                length = int(value.strip())
        while len(self._buf) < length:
            self._read_chunk(length - len(self._buf))
        body, self._buf = self._buf[:length], self._buf[length:]
        return json.loads(body)

    def request(self, method, params):
        rid = self.send(method, params)
        while True:
            msg = self.read()
            if msg.get("id") == rid:
                return msg

    def kill(self):
        if self.proc.poll() is None:
            self.proc.kill()
            self.proc.wait()
        self._sel.close()


def start_client():
    client = QmlsClient(QMLLS)
    client.request(
        "initialize",
        {
            "processId": os.getpid(),
            "rootUri": f"file://{REPO_ROOT}",
            "capabilities": {},
        },
    )
    client.send("initialized", {}, notification=True)
    return client


def try_start_client():
    try:
        return start_client()
    except RuntimeError:
        return None


def clean_spacing(text):
    """Reduce excessive vertical whitespace:

    - Strips trailing whitespace on each line.
    - Collapses multiple consecutive blank lines into at most one blank line.
    - Removes redundant blank lines directly following an opening brace '{'
      (enforces Qt convention 'blank-after-open-brace').
    - Removes redundant blank lines directly preceding a closing brace '}'.
    """
    lines = [line.rstrip() for line in text.splitlines()]
    text = "\n".join(lines)
    if text and not text.endswith("\n"):
        text += "\n"
    text = re.sub(r"(\{\s*)\n\s*\n+", r"\1\n", text)
    text = re.sub(r"\n\s*\n+(\s*\})", r"\n\1", text)
    text = re.sub(r"\n{3,}", "\n\n", text)
    return text


def format_file(client, path, text):
    """Returns formatted text, original text if no edits, or None if qmlls died."""
    uri = "file://" + path
    client.send(
        "textDocument/didOpen",
        {"textDocument": {"uri": uri, "languageId": "qml", "version": 1, "text": text}},
        notification=True,
    )
    try:
        resp = client.request(
            "textDocument/formatting",
            {
                "textDocument": {"uri": uri},
                "options": {
                    "tabSize": 4,
                    "insertSpaces": True,
                    "trimTrailingWhitespace": True,
                    "insertFinalNewline": True,
                    "trimFinalNewlines": True,
                },
            },
        )
    except RuntimeError:
        return None
    client.send(
        "textDocument/didClose", {"textDocument": {"uri": uri}}, notification=True
    )
    if resp.get("error"):
        return text
    formatted = apply_edits(text, resp.get("result") or [])
    return clean_spacing(formatted)


def process_chunk(paths, texts):
    """Format a list of paths with one qmlls client.

    Returns a list of (path, new_text_or_None, error_or_None).
    """
    out = []
    client = None
    try:
        for path in paths:
            text = texts[path]
            new = None
            if client is None:
                client = try_start_client()
            if client is not None:
                try:
                    new = format_file(client, path, text)
                    if new is None:
                        client.kill()
                        client = try_start_client()
                        if client is not None:
                            new = format_file(client, path, text)
                except OSError:
                    new = None
            if new is None:
                if client is not None:
                    client.kill()
                    client = None
                out.append((path, None, "qmlls died or hung mid-session; skipped"))
            else:
                out.append((path, new, None))
    finally:
        if client is not None:
            client.kill()
    return out


def apply_edits(text, edits):
    lines = text.split("\n")
    starts = [0]
    for line in lines:
        starts.append(starts[-1] + len(line.encode("utf-16-le")) // 2 + 1)

    def pos(p):
        return (starts[p["line"]] + p["character"]) * 2

    buf = text.encode("utf-16-le")
    for e in sorted(edits, key=lambda e: pos(e["range"]["start"]), reverse=True):
        buf = (
            buf[: pos(e["range"]["start"])]
            + e["newText"].encode("utf-16-le")
            + buf[pos(e["range"]["end"]) :]
        )
    return buf.decode("utf-16-le")


def main():
    check = "--check" in sys.argv
    force_all = "--all" in sys.argv
    files = [os.path.abspath(f) for f in sys.argv[1:] if not f.startswith("-")]
    if not files:
        sys.exit(__doc__)

    texts = {}
    for path in files:
        with open(path, encoding="utf-8") as fh:
            texts[path] = fh.read()

    cache = {} if force_all else load_cache()
    work = [p for p in files if cache.get(p) != content_hash(texts[p])]
    if len(work) < len(files):
        print(
            f"  {len(files) - len(work)} of {len(files)} file(s) unchanged since last run; cached"
        )

    if work:
        n = 1 if len(work) <= CHUNK_MIN else FULL_RUN_CHUNKS
        chunks = split_chunks(work, n)
        if n == 1:
            results = process_chunk(chunks[0], texts)
        else:
            with concurrent.futures.ThreadPoolExecutor(max_workers=n) as pool:
                results = [
                    r
                    for chunk_results in pool.map(process_chunk, chunks, [texts] * n)
                    for r in chunk_results
                ]
    else:
        results = []

    changed = []
    verified = {}
    for path, new, err in sorted(results):
        rel = os.path.relpath(path)
        if err is not None:
            print(f"  {YELLOW}SKIPPED{RESET}: {rel} ({err})")
            continue
        if new != texts[path]:
            changed.append(rel)
            if check:
                print(f"  {YELLOW}FORMAT DIFF{RESET}: {rel}")
            else:
                with open(path, "w", encoding="utf-8") as fh:
                    fh.write(new)
                print(f"  {GREEN}Formatted{RESET}: {rel}")
            # Cache only clean state: an unfixed --check diff must resurface next run
            if not check:
                verified[path] = content_hash(new)
        else:
            verified[path] = content_hash(texts[path])

    cache.update(verified)
    save_cache({p: h for p, h in cache.items() if p in texts})

    if check:
        if changed:
            print(
                f"{BOLD}{len(changed)} file(s) need formatting; run scripts/dev/fix.sh{RESET}"
            )
            sys.exit(1)
        print(f"  {GREEN}All files formatted correctly.{RESET}")


if __name__ == "__main__":
    try:
        main()
    except RuntimeError as e:
        # Unresponsive qmlls (e.g. hung at initialize): fail loudly, never block
        sys.exit(f"qmlformat: {e}")
