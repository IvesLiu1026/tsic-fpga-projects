#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SHARED="$ROOT/fpga/platform"
OUT="${TMPDIR:-/tmp}/coinfall-rtl"
mkdir -p "$OUT"

iverilog -g2001 -Wall -I "$ROOT/fpga/src" \
  -s input_mapper_tb -o "$OUT/input_mapper" \
  "$ROOT/fpga/src/game/coinfall_input_mapper.v" \
  "$ROOT/fpga/tests/input_mapper_tb.v"
vvp "$OUT/input_mapper"

iverilog -g2001 -Wall \
  -s video_timing_tb -o "$OUT/video_timing" \
  "$ROOT/fpga/src/video/coinfall_video_timing_640x480.v" \
  "$ROOT/fpga/tests/video_timing_tb.v"
vvp "$OUT/video_timing"

iverilog -g2001 -Wall \
  -s bcd_display_tb -o "$OUT/bcd_display" \
  "$SHARED/common/bin2bcd_seq.v" \
  "$ROOT/fpga/src/game/coinfall_bcd_display.v" \
  "$ROOT/fpga/tests/bcd_display_tb.v"
vvp "$OUT/bcd_display"

iverilog -g2001 -Wall \
  -s bin2bcd_seq_tb -o "$OUT/bin2bcd_seq" \
  "$SHARED/common/bin2bcd_seq.v" \
  "$ROOT/fpga/tests/bin2bcd_seq_tb.v"
vvp "$OUT/bin2bcd_seq"

iverilog -g2001 -Wall -I "$ROOT/fpga/src" \
  -s skill_roulette_tb -o "$OUT/skill_roulette" \
  "$ROOT/fpga/src/game/coinfall_skill_roulette.v" \
  "$ROOT/fpga/tests/skill_roulette_tb.v"
vvp "$OUT/skill_roulette"

iverilog -g2001 -Wall -I "$ROOT/fpga/src" \
  -s state_gameplay_tb -o "$OUT/state_gameplay" \
  "$ROOT/fpga/src/game/coinfall_skill_roulette.v" \
  "$ROOT/fpga/src/game/coinfall_state.v" \
  "$ROOT/fpga/tests/state_gameplay_tb.v"
vvp "$OUT/state_gameplay"

iverilog -g2001 -Wall -I "$ROOT/fpga/src" \
  -s skill_combo_tb -o "$OUT/skill_combo" \
  "$ROOT/fpga/src/game/coinfall_skill_roulette.v" \
  "$ROOT/fpga/src/game/coinfall_state.v" \
  "$ROOT/fpga/tests/skill_combo_tb.v"
vvp "$OUT/skill_combo"

python3 "$ROOT/fpga/tools/build_font5x7.py" --check
python3 "$ROOT/fpga/tools/build_message_rows.py" --check
test "$(wc -l < "$ROOT/fpga/src/assets/player_pet_4bpp.mem" | tr -d ' ')" = "10240"

iverilog -g2001 -Wall -I "$ROOT/fpga/src" \
  -s coinfall_video_core -o "$OUT/video_compile" \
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
  "$ROOT/fpga/src/video/coinfall_video_core.v"

echo "PASS: full World IC Cup video core compiles"
