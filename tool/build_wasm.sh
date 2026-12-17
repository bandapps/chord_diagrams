#!/bin/bash
# Compiles chord_diagrams C++ to WebAssembly using Emscripten.
# Requires: emscripten SDK (https://emscripten.org/docs/getting_started/)
#
# Usage: ./tool/build_wasm.sh

set -e

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
PROJECT_DIR="$(dirname "$SCRIPT_DIR")"
SRC="$PROJECT_DIR/src/chord_diagrams.cpp"
OUT_DIR="$PROJECT_DIR/assets"

mkdir -p "$OUT_DIR"

em++ -o "$OUT_DIR/chord_diagrams.js" "$SRC" \
  -std=c++20 \
  -O2 \
  -s MODULARIZE=1 \
  -s 'EXPORT_NAME="ChordDiagramsModule"' \
  -s ALLOW_MEMORY_GROWTH=1 \
  -s 'EXPORTED_RUNTIME_METHODS=["HEAPU8"]' \
  -s 'EXPORTED_FUNCTIONS=["_chord_diagrams_get_diagram_svg","_chord_diagrams_get_diagram_svg_v2","_chord_diagrams_get_diagram_horizontal_svg","_chord_diagrams_get_position_count","_chord_diagrams_get_position_count_v2","_chord_diagrams_get_notes","_chord_diagrams_get_notes_v2","_chord_diagrams_get_suffixes","_chord_diagrams_get_suffixes_v2","_chord_diagrams_get_midi_notes","_chord_diagrams_render_wav","_chord_diagrams_get_highlight_svg","_chord_diagrams_settings_reset","_chord_diagrams_settings_set_number","_chord_diagrams_settings_set_color","_malloc","_free"]'

echo "Built: $OUT_DIR/chord_diagrams.js + chord_diagrams.wasm"
