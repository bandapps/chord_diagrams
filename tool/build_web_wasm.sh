#!/bin/sh
set -eu

if ! command -v em++ >/dev/null 2>&1; then
  echo "em++ not found. Install Emscripten first: https://emscripten.org/docs/getting_started/downloads.html" >&2
  exit 1
fi

ROOT_DIR=$(CDPATH= cd -- "$(dirname "$0")/.." && pwd)
OUT_DIR="$ROOT_DIR/assets"
# Homebrew's version-independent opt/ link; override for other installs.
EMSCRIPTEN_ROOT=${EMSCRIPTEN_ROOT:-/opt/homebrew/opt/emscripten/libexec}
EM_CONFIG_FILE=${EM_CONFIG_FILE:-"$ROOT_DIR/tool/.emscripten_local"}
EM_CACHE_DIR=${EM_CACHE_DIR:-"$ROOT_DIR/.emscripten-cache"}

mkdir -p "$OUT_DIR"
mkdir -p "$EM_CACHE_DIR"

cat >"$EM_CONFIG_FILE" <<EOF
import os
LLVM_ROOT='$EMSCRIPTEN_ROOT/llvm/bin'
BINARYEN_ROOT='$EMSCRIPTEN_ROOT/binaryen'
EMSCRIPTEN_ROOT='$EMSCRIPTEN_ROOT'
NODE_JS='/opt/homebrew/opt/node/bin/node'
EOF

EM_CONFIG="$EM_CONFIG_FILE" EM_CACHE="$EM_CACHE_DIR" em++ "$ROOT_DIR/src/chord_diagrams.cpp" \
  -I"$ROOT_DIR/src" \
  -std=c++20 \
  -O3 \
  -s MODULARIZE=1 \
  -s EXPORT_ES6=0 \
  -s ALLOW_MEMORY_GROWTH=1 \
  -s EXPORTED_RUNTIME_METHODS=HEAPU8 \
  -s EXPORT_NAME=ChordDiagramsModule \
  -s EXPORTED_FUNCTIONS='["_malloc","_free","_chord_diagrams_get_diagram_svg","_chord_diagrams_get_diagram_svg_v2","_chord_diagrams_get_diagram_horizontal_svg","_chord_diagrams_get_position_count","_chord_diagrams_get_position_count_v2","_chord_diagrams_get_notes","_chord_diagrams_get_notes_v2","_chord_diagrams_get_suffixes","_chord_diagrams_get_suffixes_v2","_chord_diagrams_get_midi_notes","_chord_diagrams_render_wav","_chord_diagrams_get_highlight_svg","_chord_diagrams_settings_reset","_chord_diagrams_settings_set_number","_chord_diagrams_settings_set_color"]' \
  -o "$OUT_DIR/chord_diagrams.js"

echo "Generated:"
echo "  $OUT_DIR/chord_diagrams.js"
echo "  $OUT_DIR/chord_diagrams.wasm"
