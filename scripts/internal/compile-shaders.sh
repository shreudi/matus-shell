#!/bin/bash
# Used by: Makefile (make build) & packaging/arch/PKGBUILD (build function)
#
# Compiles GLSL fragment shaders (quickshell/Shaders/frag/*.frag) to Qt Shader
# Binary format (quickshell/Shaders/qsb/*.frag.qsb) using Qt's qsb tool.

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"
SHADERS_DIR="$REPO_ROOT/quickshell/Shaders"

find_qsb() {
    local candidate qt_bins
    if [ -n "${QSB:-}" ]; then
        printf '%s\n' "$QSB"
        return 0
    fi
    for candidate in \
        "$(command -v qsb 2>/dev/null || true)" \
        "$(command -v qsb-qt6 2>/dev/null || true)"; do
        if [ -n "$candidate" ] && [ -x "$candidate" ]; then
            printf '%s\n' "$candidate"
            return 0
        fi
    done
    if command -v qtpaths6 >/dev/null 2>&1; then
        qt_bins="$(qtpaths6 --query QT_INSTALL_BINS 2>/dev/null || true)"
        if [ -n "$qt_bins" ] && [ -x "$qt_bins/qsb" ]; then
            printf '%s\n' "$qt_bins/qsb"
            return 0
        fi
    fi
    for candidate in /usr/lib/qt6/bin/qsb /usr/lib64/qt6/bin/qsb; do
        if [ -x "$candidate" ]; then
            printf '%s\n' "$candidate"
            return 0
        fi
    done
    return 1
}

QSB="$(find_qsb || true)"

if [ -z "$QSB" ] || [ ! -x "$QSB" ]; then
    echo "Error: qsb not found (checked \$QSB, qsb, qsb-qt6, qtpaths6, /usr/lib/qt6/bin/qsb, /usr/lib64/qt6/bin/qsb)" >&2
    echo "Install: sudo pacman -S qt6-shadertools (Arch) or your distro's equivalent" >&2
    exit 1
fi

mkdir -p "$SHADERS_DIR/qsb"

for frag in "$SHADERS_DIR/frag"/*.frag; do
    [ -f "$frag" ] || continue
    base=$(basename "$frag" .frag)
    out="$SHADERS_DIR/qsb/$base.frag.qsb"
    echo "Compiling $base.frag -> $base.frag.qsb"
    "$QSB" --glsl "100 es,120,150" --hlsl 100 --msl 12 -o "$out" "$frag"
    if [ "$base" = "blobfield" ]; then
        liquid_out="$SHADERS_DIR/qsb/blobfield_liquid.frag.qsb"
        echo "Compiling $base.frag (-DFIELD_LIQUID) -> blobfield_liquid.frag.qsb"
        "$QSB" --glsl "100 es,120,150" --hlsl 100 --msl 12 -D FIELD_LIQUID -o "$liquid_out" "$frag"
    fi
done

echo "Done."
