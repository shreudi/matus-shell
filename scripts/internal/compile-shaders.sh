#!/bin/bash
# Used by: Makefile (make build) & install.sh (compile_shaders function)
#
# Compiles GLSL fragment shaders (quickshell/Shaders/frag/*.frag) to Qt Shader
# Binary format (quickshell/Shaders/qsb/*.frag.qsb) using Qt's qsb tool.

QSB="/usr/lib/qt6/bin/qsb"
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"
SHADERS_DIR="$REPO_ROOT/quickshell/Shaders"

if [ ! -f "$QSB" ]; then
    echo "Error: qsb not found at $QSB"
    echo "Install: sudo pacman -S qt6-shadertools"
    exit 1
fi

mkdir -p "$SHADERS_DIR/qsb"

for frag in "$SHADERS_DIR/frag"/*.frag; do
    [ -f "$frag" ] || continue
    base=$(basename "$frag" .frag)
    out="$SHADERS_DIR/qsb/$base.frag.qsb"
    echo "Compiling $base.frag -> $base.frag.qsb"
    "$QSB" --glsl "100 es,120,150" --hlsl 100 --msl 12 -o "$out" "$frag"
done

echo "Done."
