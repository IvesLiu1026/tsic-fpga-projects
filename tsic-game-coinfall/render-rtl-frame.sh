#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SHARED="$ROOT/../tsic-game-temple-runner/src"
OUT_DIR="${TMPDIR:-/tmp}/coinfall-rtl"
PPM="${1:-$OUT_DIR/coinfall-rtl-title.ppm}"
SCENE="${2:-0}"
BIN="$OUT_DIR/frame_dump-${SCENE}-$$"
mkdir -p "$OUT_DIR"
trap 'rm -f "$BIN"' EXIT
python3 "$ROOT/fpga/tools/build_message_rows.py" --check

iverilog -g2001 -Wall -I "$ROOT/fpga/src" \
  -s rtl_frame_dump_tb -o "$BIN" \
  "$SHARED/common/bin2bcd_seq.v" \
  "$ROOT/fpga/src/common/font5x7_ascii_map.v" \
  "$ROOT/fpga/src/common/font5x7_rom.v" \
  "$ROOT/fpga/src/common/message_row_rom.v" \
  "$ROOT/fpga/src/common/pet_index_rom.v" \
  "$ROOT/fpga/src/game/coinfall_bcd_display.v" \
  "$ROOT/fpga/src/game/coinfall_state.v" \
  "$ROOT/fpga/src/video/coinfall_video_timing_640x480.v" \
  "$ROOT/fpga/src/video/coinfall_renderer.v" \
  "$ROOT/fpga/src/video/coinfall_video_core.v" \
  "$ROOT/fpga/tests/rtl_frame_dump_tb.v"

(cd "$ROOT" && vvp "$BIN" "+OUT=$PPM" "+SCENE=$SCENE")
echo "Rendered: $PPM"
