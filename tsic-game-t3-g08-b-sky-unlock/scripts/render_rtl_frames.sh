#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
BUILD_DIR="$PROJECT_DIR/build/tests"
FRAME_DIR="$PROJECT_DIR/art/rtl-preview"

for tool in iverilog vvp node; do
	if ! command -v "$tool" >/dev/null 2>&1; then
		echo "Missing required tool: $tool" >&2
		exit 1
	fi
done

mkdir -p "$BUILD_DIR" "$FRAME_DIR"
cd "$PROJECT_DIR"

iverilog -g2012 -Wall \
	-I src -I src/hdmi -I src/game \
	-s rtl_frame_dump_tb \
	-o "$BUILD_DIR/rtl_frame_dump_tb.vvp" \
	tests/rtl_frame_dump_tb.v \
	src/common/fifo.v \
	src/common/lfsr32.v \
	src/game/air_game_ctrl.v \
	src/game/game_core.v \
	src/overlay/air_bg_layer.v \
	src/overlay/air_obj_layer.v \
	src/overlay/air_ui_layer.v \
	src/overlay/air_result_overlay.v

vvp "$BUILD_DIR/rtl_frame_dump_tb.vvp" \
	+SCENE=1 +OUT="$FRAME_DIR/01_locked.ppm"
vvp "$BUILD_DIR/rtl_frame_dump_tb.vvp" \
	+SCENE=2 +OUT="$FRAME_DIR/02_unlocked.ppm"
vvp "$BUILD_DIR/rtl_frame_dump_tb.vvp" \
	+SCENE=3 +OUT="$FRAME_DIR/03_game_over.ppm"

node tests/check_rtl_frames.cjs

if command -v sips >/dev/null 2>&1; then
	sips -s format png "$FRAME_DIR/01_locked.ppm" \
		--out "$FRAME_DIR/01_locked.png" >/dev/null
	sips -s format png "$FRAME_DIR/02_unlocked.ppm" \
		--out "$FRAME_DIR/02_unlocked.png" >/dev/null
	sips -s format png "$FRAME_DIR/03_game_over.ppm" \
		--out "$FRAME_DIR/03_game_over.png" >/dev/null
	echo "PNG previews updated in $FRAME_DIR"
fi
