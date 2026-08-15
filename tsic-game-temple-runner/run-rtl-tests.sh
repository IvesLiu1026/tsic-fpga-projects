#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
OUT="${TMPDIR:-/tmp}/runeway-rtl-tests"
mkdir -p "$OUT"
cd "$ROOT"

run_test() {
  local top="$1"; shift
  iverilog -g2012 -Wall -Isrc -s "$top" -o "$OUT/$top" "tests/$top.v" "$@"
  vvp "$OUT/$top"
}

run_test projection_tb src/game/square8x8_behav.v src/game/projection_engine.v
run_test collision_rules_tb src/game/collision_rules.v
run_test spawn_pattern_tb src/game/spawn_pattern.v
run_test debounce5_tb src/common/debounce5.v
run_test input_mapper_tb src/game/runner_input_mapper.v
run_test state_flow_tb src/common/bin2bcd_seq.v src/game/square8x8_behav.v src/game/projection_engine.v \
  src/game/spawn_pattern.v src/game/runner_state.v
run_test video_timing_tb src/video/video_timing_640x480.v

iverilog -g2012 -Wall -Isrc -s runner_video_core -tnull \
  src/common/*.v src/game/*.v src/video/*.v
iverilog -g2012 -Wall -Isrc -s tmds_encoder -tnull src/hdmi/tmds_encoder.v

NODE_BIN="$(command -v node || true)"
if [[ -n "$NODE_BIN" ]]; then
  "$NODE_BIN" --check sim/game.js
  "$NODE_BIN" tests/simulator_smoke.cjs
else
  echo "WARN: node unavailable; simulator smoke skipped"
fi

echo "PASS: all Runeway RTL and simulator checks"
