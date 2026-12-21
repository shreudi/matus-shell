#!/usr/bin/env python3
"""Validate Hub search metadata singletons (Pages/*/SearchMeta.qml).

Guards the seam between the search index and the pages it describes:
- every entry carries the fields the results view consumes
- every actuable entry has an explicit icon (nav entries may derive theirs
  from HubRegistry)
- configKey paths are well-formed dotted paths rooted at a known MatusConfig
  domain (the same seam rows write through: MatusConfig.pathValue)
- no duplicate (route, title, controlType) entries
"""

import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent.parent
META_FILES = [
    "quickshell/Modules/Hub/Pages/Style/StyleSearchMeta.qml",
    "quickshell/Modules/Hub/Pages/BackgroundWidgets/WidgetsSearchMeta.qml",
    "quickshell/Modules/Hub/Pages/Bar/BarSearchMeta.qml",
    "quickshell/Modules/Hub/Pages/Dock/DockSearchMeta.qml",
    "quickshell/Modules/Hub/Pages/Lockscreen/LockSearchMeta.qml",
    "quickshell/Modules/Hub/Pages/Services/ServicesSearchMeta.qml",
    "quickshell/Modules/Hub/Pages/AboutUpdates/AboutSearchMeta.qml",
]

# Top-level domains of MatusConfig (property JsonObject declarations)
CONFIG_QML = "quickshell/Core/MatusConfig.qml"
REGISTRY_QML = "quickshell/Modules/Hub/HubRegistry.qml"
KNOWN_DOMAINS = set(re.findall(r"property JsonObject (\w+):", Path(ROOT, CONFIG_QML).read_text()))
KNOWN_ROUTES = set(re.findall(r'"([a-z][a-z0-9-]*(?:/[a-z][a-z0-9-]*)*)":\s*comp\w+', Path(ROOT, REGISTRY_QML).read_text())) | set(
    re.findall(r'slug:\s*"([a-z][a-z0-9-]*(?:/[a-z][a-z0-9-]*)*)"', Path(ROOT, REGISTRY_QML).read_text())
)

REQUIRED = ["route", "section", "title", "keywords", "controlType"]
VALID_CONTROL = {"toggle", "stepper", "slider", "option", "nav"}
KEY_RE = re.compile(r"^[a-z][A-Za-z0-9]*(\.[A-Za-z0-9]+)+$")
ROUTE_RE = re.compile(r"^[a-z][a-z0-9-]*(/[a-z][a-z0-9-]*)*$")


def strip_strings_and_comments(text: str) -> str:
    out = []
    instr = False
    esc = False
    linec = False
    i = 0
    while i < len(text):
        c = text[i]
        if linec:
            out.append("\n" if c == "\n" else " ")
            if c == "\n":
                linec = False
            i += 1
            continue
        if instr:
            if esc:
                esc = False
            elif c == "\\":
                esc = True
            elif c == '"':
                instr = False
            out.append(" ")
            i += 1
            continue
        if c == "/" and i + 1 < len(text) and text[i + 1] == "/":
            linec = True
            out.append(" ")
            i += 1
            continue
        if c == '"':
            instr = True
            out.append(" ")
            i += 1
            continue
        out.append(c)
        i += 1
    return "".join(out)


def parse_entries(text: str):
    """Return (start, end) offsets of entry objects in `entries: [ ... ]`."""
    start = text.index("entries: [")
    i = start + len("entries: ")
    depth = 0
    cur = None
    spans = []
    instr = False
    esc = False
    linec = False
    for j in range(i, len(text)):
        c = text[j]
        if linec:
            if c == "\n":
                linec = False
            continue
        if instr:
            if esc:
                esc = False
            elif c == "\\":
                esc = True
            elif c == '"':
                instr = False
            continue
        if c == "/" and j + 1 < len(text) and text[j + 1] == "/":
            linec = True
            continue
        if c == '"':
            instr = True
            continue
        if c in "[{":
            depth += 1
            if c == "{" and depth == 2 and cur is None:
                cur = j
        elif c in "]}":
            depth -= 1
            if c == "}" and depth == 1 and cur is not None:
                spans.append((cur, j + 1))
                cur = None
            elif c == "]" and depth == 0:
                break
    return spans


def field(entry: str, name: str):
    m = re.search(r'(?<![A-Za-z_])' + name + r':\s*(?:"((?:[^"\\]|\\.)*)"|([^,\n}]+))', entry)
    if not m:
        return None
    return m.group(1) if m.group(1) is not None else m.group(2).strip()


def main() -> int:
    failures = []
    seen = {}
    total = 0
    for rel in META_FILES:
        path = ROOT / rel
        if not path.exists():
            failures.append(f"{rel}: missing search metadata singleton")
            continue
        text = path.read_text()
        clean = strip_strings_and_comments(text)
        # Strip is length-preserving: parse structure on clean text, read
        # field values from the raw text at the same offsets.
        for s, e in parse_entries(clean):
            entry = text[s:e]
            total += 1
            where = f"{rel}"
            for req in REQUIRED:
                if field(entry, req) is None:
                    failures.append(f"{where}: entry missing {req!r} — {entry[:60]!r}")
            ct = field(entry, "controlType")
            if ct and ct not in VALID_CONTROL:
                failures.append(f"{where}: unknown controlType {ct!r}")
            if ct != "nav" and field(entry, "iconName") is None:
                failures.append(f"{where}: actuable entry without iconName — {field(entry, 'title')!r}")
            key = field(entry, "configKey")
            if key is not None:
                if not KEY_RE.match(key):
                    failures.append(f"{where}: malformed configKey {key!r}")
                elif key.split(".")[0] not in KNOWN_DOMAINS:
                    failures.append(f"{where}: configKey root {key.split('.')[0]!r} is not a MatusConfig domain")
            route = field(entry, "route")
            if route is not None:
                if not ROUTE_RE.match(route):
                    failures.append(f"{where}: malformed route {route!r}")
                elif route not in KNOWN_ROUTES:
                    failures.append(f"{where}: unknown route {route!r} (not in HubRegistry)")
            # nav and row controls may share (route, title)
            ident = (route, field(entry, "title"), field(entry, "controlType"))
            if ident in seen:
                failures.append(f"{where}: duplicate entry {ident} (first seen in {seen[ident]})")
            else:
                seen[ident] = where

    print(f"Checked {total} search metadata entries across {len(META_FILES)} chapter singletons.")
    if failures:
        for f in failures:
            print(f"  FAIL {f}")
        print(f"{len(failures)} violation(s) found.")
        return 1
    print("Search metadata check passed.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
