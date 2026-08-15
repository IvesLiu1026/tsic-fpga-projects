#!/bin/sh
set -eu

ROOT=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
OUT_DIR=${TMPDIR:-/tmp}/pet-protocol-rtl-tests

mkdir -p "$OUT_DIR"
cd "$ROOT"

run_game_test() {
	top=$1
	iverilog -g2012 -Isrc -s "$top" -o "$OUT_DIR/$top" \
		"tests/$top.v" \
		src/game/game_ctrl.v \
		src/game/spawn_queue.v \
		src/game/spawn_postprocess.v \
		src/game/skill_slot.v \
		src/common/*.v
	vvp "$OUT_DIR/$top"
}

run_game_test game_ctrl_tb
run_game_test boot_auto_start_tb
run_game_test object_slots_tb
run_game_test combat_controls_tb
run_game_test arcade_modes_tb
run_game_test leaderboard_tb

iverilog -g2012 -Isrc -s spawn_queue_tb -o "$OUT_DIR/spawn_queue_tb" \
	tests/spawn_queue_tb.v src/game/spawn_queue.v src/common/lfsr32.v
vvp "$OUT_DIR/spawn_queue_tb"

iverilog -g2012 -Isrc -s reset_sync_tb -o "$OUT_DIR/reset_sync_tb" \
	tests/reset_sync_tb.v src/common/reset_sync.v
vvp "$OUT_DIR/reset_sync_tb"

iverilog -g2012 -Isrc -s debounce_bank_tb -o "$OUT_DIR/debounce_bank_tb" \
	tests/debounce_bank_tb.v src/common/debounce_bank.v
vvp "$OUT_DIR/debounce_bank_tb"

printf '%s\n' "PASS: all RTL tests"
