#!/usr/bin/env bash
set -euo pipefail

matus_bin="${1:-./result/bin/matus}"

"$matus_bin" --help >/dev/null
json="$("$matus_bin" doctor --json || true)"
printf '%s\n' "$json" | python3 -c '
import json, sys
data = json.load(sys.stdin)
by_name = {c["name"]: c for c in data["checks"]}
required = ["quickshell", "matugen", "qt6-m3shapes-git", "skwd-deck-bin", "skwd-paper-bin", "shell.qml", "shaders"]
failed = [f"{k}: {by_name.get(k)}" for k in required if by_name.get(k, {}).get("status") != "ok"]
if failed:
    print("Smoke test failed:\n" + "\n".join(failed), file=sys.stderr)
    sys.exit(1)
print("Smoke test passed:", ", ".join(required))
'
