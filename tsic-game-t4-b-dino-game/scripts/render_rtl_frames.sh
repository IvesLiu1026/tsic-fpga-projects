#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
IVERILOG_BIN="${IVERILOG:-iverilog}"
VVP_BIN="${VVP:-vvp}"
OUTPUT_DIR="${1:-$PROJECT_ROOT/build/rtl-frames}"
BUILD_DIR="$(mktemp -d "${TMPDIR:-/tmp}/dino-rtl-frames.XXXXXX")"
trap 'rm -rf "$BUILD_DIR"' EXIT

mkdir -p "$OUTPUT_DIR"

"$IVERILOG_BIN" -g2012 -Wall -I "$PROJECT_ROOT/src" \
	-s rtl_frame_dump_tb -o "$BUILD_DIR/rtl_frame_dump_tb.vvp" \
	"$PROJECT_ROOT/tests/rtl_frame_dump_tb.v" \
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

(
	cd "$PROJECT_ROOT"
	"$VVP_BIN" "$BUILD_DIR/rtl_frame_dump_tb.vvp" \
		+OUT_TITLE="$OUTPUT_DIR/title.ppm" \
		+OUT_SKIN="$OUTPUT_DIR/skin.ppm" \
		+OUT_PLAY="$OUTPUT_DIR/play.ppm" \
		+OUT_PAUSE="$OUTPUT_DIR/pause.ppm" \
		+OUT_GAME_OVER="$OUTPUT_DIR/game-over.ppm"
)

for frame in title skin play pause game-over; do
	file="$OUTPUT_DIR/$frame.ppm"
	bytes="$(wc -c < "$file" | tr -d ' ')"
	if [[ "$bytes" != "921615" ]]; then
		echo "FAIL: $file is $bytes bytes; expected 921615" >&2
		exit 1
	fi
done

echo "PASS: RTL frames written to $OUTPUT_DIR"
