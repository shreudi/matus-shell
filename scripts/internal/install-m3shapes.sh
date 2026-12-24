#!/bin/bash
# Used by: Makefile (make install-m3shapes)
#
# Clones, builds, and installs soramanew/m3shapes into ~/.local/lib/qt6/qml
# (or $M3SHAPES_PREFIX if overridden for a custom/system-wide install).

set -euo pipefail

REPO_URL="https://github.com/soramanew/m3shapes.git"
DEFAULT_PREFIX="$HOME/.local"
PREFIX="${M3SHAPES_PREFIX:-$DEFAULT_PREFIX}"

missing=()
for tool in git cmake ninja; do
    if ! command -v "$tool" >/dev/null 2>&1; then
        missing+=("$tool")
    fi
done

if [ "${#missing[@]}" -gt 0 ]; then
    echo "Error: missing required build tool(s): ${missing[*]}" >&2
    echo "Install git, cmake, ninja, a C++20 compiler, and Qt6 dev packages (Core, Quick, Qml, ShaderTools)." >&2
    exit 1
fi

TMPDIR_BUILD="$(mktemp -d)"
trap 'rm -rf "$TMPDIR_BUILD"' EXIT

echo "Cloning m3shapes from $REPO_URL..."
git clone --depth 1 "$REPO_URL" "$TMPDIR_BUILD/src"

CMAKE_ARGS=(
    -S "$TMPDIR_BUILD/src"
    -B "$TMPDIR_BUILD/build"
    -G Ninja
    -DCMAKE_BUILD_TYPE=Release
    -DCMAKE_INSTALL_PREFIX="$PREFIX"
    -DM3SHAPES_BUILD_EXAMPLES=OFF
)

# Force lib/ (not lib64 or multiarch lib/<triple>) for the default user-local
# install so QML modules always land in ~/.local/lib/qt6/qml/M3Shapes.
if [ "$PREFIX" = "$DEFAULT_PREFIX" ]; then
    CMAKE_ARGS+=(
        -DCMAKE_INSTALL_LIBDIR=lib
        -DINSTALL_QMLDIR=lib/qt6/qml
    )
fi

echo "Configuring m3shapes (prefix: $PREFIX)..."
cmake "${CMAKE_ARGS[@]}"

echo "Building m3shapes..."
cmake --build "$TMPDIR_BUILD/build"

echo "Installing m3shapes..."
cmake --install "$TMPDIR_BUILD/build"

echo "Installed M3Shapes QML module under $PREFIX"
if [ "$PREFIX" = "$DEFAULT_PREFIX" ]; then
    echo "QML module path: $PREFIX/lib/qt6/qml/M3Shapes"
    echo "Note: matus run adds QML_IMPORT_PATH automatically; for direct 'qs -c matus', export QML_IMPORT_PATH=\"\$HOME/.local/lib/qt6/qml\"."
fi
