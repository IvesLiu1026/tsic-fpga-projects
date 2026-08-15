#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SHARED="$ROOT/../tsic-game-temple-runner/src"
OUT_DIR="$ROOT/build/rtl-frames"
OUTPUT="${1:-$OUT_DIR/pet-run-title.png}"
SCENE_NAME="${2:-title}"
BIN="${TMPDIR:-/tmp}/pet-run-frame-dump-$$"

case "$SCENE_NAME" in
    title) SCENE=0 ;;
    play)  SCENE=1 ;;
    jump)  SCENE=2 ;;
    slide) SCENE=3 ;;
    pause) SCENE=4 ;;
    over)  SCENE=5 ;;
    *)
        echo "Unknown scene: $SCENE_NAME" >&2
        echo "Valid scenes: title play jump slide pause over" >&2
        exit 2
        ;;
esac

case "$OUTPUT" in
    *.png)
        PNG="$OUTPUT"
        PPM="${OUTPUT%.png}.ppm"
        ;;
    *.ppm)
        PPM="$OUTPUT"
        PNG="${OUTPUT%.ppm}.png"
        ;;
    *)
        PNG="${OUTPUT}.png"
        PPM="${OUTPUT}.ppm"
        ;;
esac

mkdir -p "$(dirname "$PPM")" "$(dirname "$PNG")"
trap 'rm -f "$BIN"' EXIT

python3 "$ROOT/fpga/tools/build_font5x7.py" --check

iverilog -g2001 -Wall -I "$ROOT/fpga/src" \
  -s rtl_frame_dump_tb -o "$BIN" \
  "$SHARED/video/video_timing_640x480.v" \
  "$SHARED/common/bin2bcd_seq.v" \
  "$ROOT/fpga/src/common/font5x7_ascii_map.v" \
  "$ROOT/fpga/src/common/font5x7_rom.v" \
  "$ROOT/fpga/src/common/pet_index_rom.v" \
  "$ROOT/fpga/src/game/pet_run_pattern.v" \
  "$ROOT/fpga/src/game/pet_run_state.v" \
  "$ROOT/fpga/src/video/pet_run_renderer.v" \
  "$ROOT/fpga/src/video/pet_run_video_core.v" \
  "$ROOT/fpga/tests/rtl_frame_dump_tb.v"

(cd "$ROOT" && vvp "$BIN" "+OUT=$PPM" "+SCENE=$SCENE")

if command -v magick >/dev/null 2>&1; then
    magick "$PPM" -strip "$PNG"
elif command -v convert >/dev/null 2>&1; then
    convert "$PPM" -strip "$PNG"
elif command -v sips >/dev/null 2>&1; then
    sips -s format png "$PPM" --out "$PNG" >/dev/null
else
    echo "No PNG converter found; the PPM frame is still usable." >&2
    echo "Rendered RTL frame: $PPM"
    exit 0
fi

echo "Rendered RTL frame:"
echo "  PPM: $PPM"
echo "  PNG: $PNG"
