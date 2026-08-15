#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SHARED="$ROOT/fpga/platform"
OUT_DIR="${TMPDIR:-/tmp}/world-ic-cup-rtl"
PPM="${1:-$OUT_DIR/world-ic-cup-select.ppm}"
SCENE="${2:-0}"
BIN="$OUT_DIR/world-ic-cup-frame-${SCENE}-$$"
mkdir -p "$OUT_DIR"
trap 'rm -f "$BIN"' EXIT
python3 "$ROOT/fpga/tools/build_message_rows.py" --check
python3 "$ROOT/fpga/tools/build_pet_palette.py" --check

if [[ ! "$SCENE" =~ ^[0-9]$ ]]; then
  echo "SCENE must be 0..9" >&2
  exit 2
fi

iverilog -g2001 -Wall -I "$ROOT/fpga/src" \
  -s rtl_frame_dump_tb -o "$BIN" \
  "$SHARED/common/bin2bcd_seq.v" \
  "$ROOT/fpga/src/common/font5x7_ascii_map.v" \
  "$ROOT/fpga/src/common/font5x7_rom.v" \
  "$ROOT/fpga/src/common/message_row_rom.v" \
  "$ROOT/fpga/src/common/pet_index_rom.v" \
  "$ROOT/fpga/src/game/coinfall_bcd_display.v" \
  "$ROOT/fpga/src/game/coinfall_skill_roulette.v" \
  "$ROOT/fpga/src/game/coinfall_state.v" \
  "$ROOT/fpga/src/video/coinfall_video_timing_640x480.v" \
  "$ROOT/fpga/src/video/coinfall_renderer.v" \
  "$ROOT/fpga/src/video/coinfall_video_core.v" \
  "$ROOT/fpga/tests/rtl_frame_dump_tb.v"

(cd "$ROOT" && vvp "$BIN" "+OUT=$PPM" "+SCENE=$SCENE")
echo "Rendered: $PPM"
