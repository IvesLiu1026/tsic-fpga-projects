#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
BUILD_DIR="$PROJECT_DIR/build/rtl-board"
BMP_OUT="$BUILD_DIR/dino-virtual-board.bmp"
PNG_OUT="$PROJECT_DIR/art/rtl-preview/virtual-board-full-spec.png"

mkdir -p "$BUILD_DIR" "$(dirname "$PNG_OUT")"

SDL_VIDEODRIVER=dummy "$SCRIPT_DIR/run_rtl_board_sim.sh" \
	--headless \
	--smoke \
	--frames 52 \
	--screenshot "$BMP_OUT"

if command -v magick >/dev/null 2>&1; then
	magick "$BMP_OUT" -strip "$PNG_OUT"
elif command -v sips >/dev/null 2>&1; then
	sips -s format png "$BMP_OUT" --out "$PNG_OUT" >/dev/null
else
	echo "PASS: RTL board simulation passed; PNG conversion skipped." >&2
	echo "BMP: $BMP_OUT"
	exit 0
fi

echo "PASS: full-spec virtual-board PNG updated: $PNG_OUT"
