#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
IVERILOG_BIN="${IVERILOG:-iverilog}"
VVP_BIN="${VVP:-vvp}"
BUILD_DIR="$(mktemp -d "${TMPDIR:-/tmp}/dino-rtl-tests.XXXXXX")"
trap 'rm -rf "$BUILD_DIR"' EXIT

compile_and_run() {
	local top="$1"
	shift
	local output="$BUILD_DIR/$top.vvp"

	echo "[RTL] compile $top"
	"$IVERILOG_BIN" -g2012 -Wall -I "$PROJECT_ROOT/src" \
		-s "$top" -o "$output" "$@"
	echo "[RTL] run $top"
	(
		cd "$PROJECT_ROOT"
		"$VVP_BIN" "$output"
	)
}

compile_and_run dino_menu_tb \
	"$PROJECT_ROOT/tests/dino_menu_tb.v" \
	"$PROJECT_ROOT/src/game/dino_menu.v"

compile_and_run spawn_queue_tb \
	"$PROJECT_ROOT/tests/spawn_queue_tb.v" \
	"$PROJECT_ROOT/src/common/fifo.v" \
	"$PROJECT_ROOT/src/common/lfsr32.v" \
	"$PROJECT_ROOT/src/game/spawn_queue.v"

compile_and_run dino_game_ctrl_tb \
	"$PROJECT_ROOT/tests/dino_game_ctrl_tb.v" \
	"$PROJECT_ROOT/src/common/bin2bcd.v" \
	"$PROJECT_ROOT/src/common/fifo.v" \
	"$PROJECT_ROOT/src/common/lfsr32.v" \
	"$PROJECT_ROOT/src/game/spawn_queue.v" \
	"$PROJECT_ROOT/src/game/dino_game_ctrl.v"

compile_and_run full_video_compile_tb \
	"$PROJECT_ROOT/tests/full_video_compile_tb.v" \
	"$PROJECT_ROOT/src/common/bin2bcd.v" \
	"$PROJECT_ROOT/src/common/fifo.v" \
	"$PROJECT_ROOT/src/common/lfsr32.v" \
	"$PROJECT_ROOT/src/common/rom.v" \
	"$PROJECT_ROOT/src/game/spawn_queue.v" \
	"$PROJECT_ROOT/src/game/dino_menu.v" \
	"$PROJECT_ROOT/src/game/dino_game_ctrl.v" \
	"$PROJECT_ROOT/src/overlay/dino_bg_layer.v" \
	"$PROJECT_ROOT/src/overlay/dino_sprite_layer.v" \
	"$PROJECT_ROOT/src/overlay/dino_ui_layer.v" \
	"$PROJECT_ROOT/src/game/game_core.v"

echo "PASS: all deterministic Dino RTL tests"
