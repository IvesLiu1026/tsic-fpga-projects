#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
BUILD="$ROOT/build/test"
IVERILOG_BIN="${LAST_SIGNAL_IVERILOG:-$(command -v iverilog || true)}"
VVP_BIN="${LAST_SIGNAL_VVP:-$(command -v vvp || true)}"

if [[ -z "$IVERILOG_BIN" || -z "$VVP_BIN" ]]; then
    echo "iverilog and vvp are required" >&2
    exit 1
fi
mkdir -p "$BUILD"

run_tb() {
    local name="$1"
    shift
    "$IVERILOG_BIN" -g2012 -I "$ROOT/src" \
        -s "$name" -o "$BUILD/$name" "$ROOT/tests/$name.v" "$@"
    "$VVP_BIN" "$BUILD/$name"
}

GAME_COMMON=(
    "$ROOT/src/game/square8x8_behav.v"
    "$ROOT/src/game/projection_engine.v"
    "$ROOT/src/game/spawn_pattern.v"
    "$ROOT/src/game/last_signal_state.v"
)
VIDEO_COMMON=(
    "${GAME_COMMON[@]}"
    "$ROOT/src/game/last_signal_input_mapper.v"
    "$ROOT/src/video/video_timing_640x480.v"
    "$ROOT/src/video/last_signal_renderer.v"
    "$ROOT/src/video/last_signal_video_core.v"
)

run_tb debounce3_tb "$ROOT/src/common/debounce3.v"
run_tb input_mapper_tb "$ROOT/src/game/last_signal_input_mapper.v"
run_tb spawn_pattern_tb "$ROOT/src/game/spawn_pattern.v"
run_tb projection_tb \
    "$ROOT/src/game/square8x8_behav.v" \
    "$ROOT/src/game/projection_engine.v"
run_tb game_input_integration_tb \
    "$ROOT/src/game/last_signal_input_mapper.v" "${GAME_COMMON[@]}"
run_tb game_switch_tb "${GAME_COMMON[@]}"
run_tb game_collision_tb "${GAME_COMMON[@]}"
run_tb video_timing_tb "$ROOT/src/video/video_timing_640x480.v"
run_tb full_video_compile_tb "${VIDEO_COMMON[@]}"

"$ROOT/scripts/render_rtl_frames.sh"
echo "PASS: LAST SIGNAL RTL regression"
