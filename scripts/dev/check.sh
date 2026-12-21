#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
ROOT_DIR="$(cd "$SCRIPT_DIR/../.." && pwd)"

RED="\033[0;31m"
GREEN="\033[0;32m"
YELLOW="\033[0;33m"
BOLD="\033[1m"
RESET="\033[0m"

failed=0

mapfile -t qml_files < <(find "$ROOT_DIR" -name "*.qml" -not -path "*/build/*" -not -path "*/.agents/*" -not -path "*/.claude/*" -not -path "*/vendor/*" | sort)

if [ ${#qml_files[@]} -eq 0 ]; then
    echo -e "${YELLOW}No QML files found.${RESET}"
    exit 0
fi

echo -e "${BOLD}=== Checking QML formatting with qmlls ===${RESET}"
if ! python3 "$SCRIPT_DIR/qmlformat.py" --check "${qml_files[@]}"; then
    failed=1
fi
echo

echo -e "${BOLD}=== Checking QML conventions ===${RESET}"
if ! python3 "$SCRIPT_DIR/qml-lint-conventions.py"; then
    failed=1
fi
echo

echo -e "${BOLD}=== Checking Hub search metadata ===${RESET}"
if ! python3 "$SCRIPT_DIR/check-search-meta.py"; then
    failed=1
fi
echo

if [ $failed -ne 0 ]; then
    echo -e "${BOLD}${RED}Formatting or convention violations found.${RESET}"
    exit 1
else
    echo -e "${BOLD}${GREEN}All checks passed.${RESET}"
    exit 0
fi
