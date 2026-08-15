#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SHARED="$ROOT/../tsic-game-temple-runner/src"
OUT="${TMPDIR:-/tmp}/pet-run-rtl"
mkdir -p "$OUT"

iverilog -g2001 -Wall -I "$ROOT/fpga/src" \
  -s input_mapper_tb -o "$OUT/input_mapper" \
  "$ROOT/fpga/src/game/pet_run_input_mapper.v" \
  "$ROOT/fpga/tests/input_mapper_tb.v"
vvp "$OUT/input_mapper"

iverilog -g2001 -Wall -I "$ROOT/fpga/src" \
  -s pattern_rom_tb -o "$OUT/pattern_rom" \
  "$ROOT/fpga/src/game/pet_run_pattern.v" \
  "$ROOT/fpga/tests/pattern_rom_tb.v"
vvp "$OUT/pattern_rom"

python3 "$ROOT/fpga/tools/build_font5x7.py" --check
iverilog -g2001 -Wall -s font5x7_ascii_map_tb -o "$OUT/font_map" \
  "$ROOT/fpga/src/common/font5x7_ascii_map.v" \
  "$ROOT/fpga/tests/font5x7_ascii_map_tb.v"
vvp "$OUT/font_map"
iverilog -g2001 -Wall -s font5x7_rom_tb -o "$OUT/font_rom" \
  "$ROOT/fpga/src/common/font5x7_rom.v" \
  "$ROOT/fpga/tests/font5x7_rom_tb.v"
(cd "$ROOT" && vvp "$OUT/font_rom")

iverilog -g2001 -Wall -I "$ROOT/fpga/src" \
  -s state_motion_tb -o "$OUT/state_motion" \
  "$ROOT/fpga/src/game/pet_run_pattern.v" \
  "$ROOT/fpga/src/game/pet_run_state.v" \
  "$ROOT/fpga/tests/state_motion_tb.v"
vvp "$OUT/state_motion"

iverilog -g2001 -Wall -I "$ROOT/fpga/src" \
  -s pet_run_video_core -o "$OUT/video_compile" \
  "$SHARED/video/video_timing_640x480.v" \
  "$SHARED/common/bin2bcd_seq.v" \
  "$ROOT/fpga/src/common/font5x7_ascii_map.v" \
  "$ROOT/fpga/src/common/font5x7_rom.v" \
  "$ROOT/fpga/src/common/pet_index_rom.v" \
  "$ROOT/fpga/src/game/pet_run_pattern.v" \
  "$ROOT/fpga/src/game/pet_run_state.v" \
  "$ROOT/fpga/src/video/pet_run_renderer.v" \
  "$ROOT/fpga/src/video/pet_run_video_core.v"

test "$(wc -l < "$ROOT/fpga/src/assets/player_pet_4bpp.mem" | tr -d ' ')" = "4096"
echo "PASS: full Pet Run video core compiles and pet atlas has 4096 indexed pixels"
