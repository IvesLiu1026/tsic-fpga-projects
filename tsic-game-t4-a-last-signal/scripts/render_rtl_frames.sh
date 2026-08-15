#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
BUILD="$ROOT/build/frame-dump"
OUT_DIR="$ROOT/art/rtl-preview"
IVERILOG_BIN="${LAST_SIGNAL_IVERILOG:-$(command -v iverilog || true)}"
VVP_BIN="${LAST_SIGNAL_VVP:-$(command -v vvp || true)}"

if [[ -z "$IVERILOG_BIN" || -z "$VVP_BIN" ]]; then
    echo "iverilog and vvp are required" >&2
    exit 1
fi
mkdir -p "$BUILD" "$OUT_DIR"

"$IVERILOG_BIN" -g2012 -I "$ROOT/src" \
    -s rtl_frame_dump_tb -o "$BUILD/rtl_frame_dump_tb" \
    "$ROOT/tests/rtl_frame_dump_tb.v" \
    "$ROOT/src/game/square8x8_behav.v" \
    "$ROOT/src/game/projection_engine.v" \
    "$ROOT/src/game/spawn_pattern.v" \
    "$ROOT/src/game/last_signal_input_mapper.v" \
    "$ROOT/src/game/last_signal_state.v" \
    "$ROOT/src/video/video_timing_640x480.v" \
    "$ROOT/src/video/last_signal_renderer.v" \
    "$ROOT/src/video/last_signal_video_core.v"

for scene in title play jump hit result; do
    output="$OUT_DIR/$scene.ppm"
    "$VVP_BIN" "$BUILD/rtl_frame_dump_tb" "+SCENE=$scene" "+OUT=$output"
    size="$(stat -f '%z' "$output")"
    if [[ "$size" != "921615" ]]; then
        echo "FAIL: $scene frame size is $size, expected 921615" >&2
        exit 1
    fi
done

for scene in play jump hit result; do
    if cmp -s "$OUT_DIR/title.ppm" "$OUT_DIR/$scene.ppm"; then
        echo "FAIL: title and $scene RTL frames are identical" >&2
        exit 1
    fi
done

if command -v magick >/dev/null 2>&1; then
    for scene in title play jump hit result; do
        magick "$OUT_DIR/$scene.ppm" "$OUT_DIR/$scene.png"
    done
fi

shasum -a 256 "$OUT_DIR"/*.ppm
echo "PASS: deterministic title/play/jump/hit/result RTL frames"
