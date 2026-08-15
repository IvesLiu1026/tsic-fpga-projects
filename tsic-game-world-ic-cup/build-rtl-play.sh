#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SHARED="$ROOT/fpga/platform"
OBJ_DIR="$ROOT/build/rtl-play/obj_dir"
SDL_CFLAGS="$(sdl2-config --cflags)"
SDL_LIBS="$(sdl2-config --libs)"

python3 "$ROOT/fpga/tools/build_font5x7.py" --check
python3 "$ROOT/fpga/tools/build_message_rows.py" --check

mkdir -p "$OBJ_DIR"

verilator \
  --cc \
  --exe \
  --build \
  -j 0 \
  -Wno-fatal \
  --top-module coinfall_fast_sim_top \
  --Mdir "$OBJ_DIR" \
  -I"$ROOT/fpga/src" \
  --CFLAGS "$SDL_CFLAGS -O3 -std=c++17" \
  --LDFLAGS "$SDL_LIBS" \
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
  "$ROOT/rtl-sim/coinfall_fast_sim_top.v" \
  "$ROOT/rtl-sim/coinfall_sdl.cpp"

echo "Built: $OBJ_DIR/Vcoinfall_fast_sim_top"
