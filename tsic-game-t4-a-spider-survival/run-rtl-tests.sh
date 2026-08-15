#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
BUILD_ROOT="$ROOT/build"
BUILD="$BUILD_ROOT/tests"
IVERILOG_BIN="${SPIDER_SURVIVAL_IVERILOG:-$(command -v iverilog || true)}"
VVP_BIN="${SPIDER_SURVIVAL_VVP:-$(command -v vvp || true)}"

case "$BUILD" in
    "$ROOT"/build/tests) ;;
    *)
        echo "ERROR: refusing unsafe RTL test output path: $BUILD" >&2
        exit 2
        ;;
esac

if [[ -z "$IVERILOG_BIN" || -z "$VVP_BIN" ]]; then
    echo "ERROR: iverilog and vvp are required for RTL tests" >&2
    exit 1
fi
if [[ -e "$BUILD_ROOT" && ( ! -d "$BUILD_ROOT" || -L "$BUILD_ROOT" ) ]]; then
    echo "ERROR: build must be a real directory, not a file or symlink: $BUILD_ROOT" >&2
    exit 2
fi
if [[ -e "$BUILD" && ( ! -d "$BUILD" || -L "$BUILD" ) ]]; then
    echo "ERROR: build/tests must be a real directory, not a file or symlink: $BUILD" >&2
    exit 2
fi

mkdir -p "$BUILD"
cd "$ROOT"

echo "== deterministic asset freshness =="
./scripts/build_assets.sh --check

compile_and_run() {
    local top="$1"
    shift
    local output="$BUILD/${top}.vvp"

    if [[ -e "$output" && ( ! -f "$output" || -L "$output" ) ]]; then
        echo "ERROR: refusing unsafe RTL test output: $output" >&2
        exit 2
    fi

    echo "== $top =="
    "$IVERILOG_BIN" -g2012 -I src/game -s "$top" -o "$output" "$@"
    "$VVP_BIN" "$output"
}

# Generated asset ROM: catches missing/empty $readmemh data independently of
# renderer behavior.
compile_and_run sprite_rom_tb \
    tests/sprite_rom_tb.v \
    src/video/spider_sprite_rom.v

# Five deterministic state tests: spawn table plus the four state-machine
# contracts (lifecycle, collision priority, Spider mode, timer/difficulty).
compile_and_run game_spawn_pattern_tb \
    tests/game_spawn_pattern_tb.v \
    src/game/spider_survival_spawn_pattern.v

STATE_RTL=(
    src/game/spider_survival_spawn_pattern.v
    src/game/spider_survival_state.v
)
compile_and_run state_lifecycle_tb \
    tests/state_lifecycle_tb.v "${STATE_RTL[@]}"
compile_and_run state_collision_priority_tb \
    tests/state_collision_priority_tb.v "${STATE_RTL[@]}"
compile_and_run state_spider_mode_tb \
    tests/state_spider_mode_tb.v "${STATE_RTL[@]}"
compile_and_run state_timer_spawn_tb \
    tests/state_timer_spawn_tb.v "${STATE_RTL[@]}"

compile_and_run video_timing_tb \
    tests/video_timing_tb.v \
    src/video/video_timing_640x480.v

compile_and_run spider_bcd4_tb \
    tests/spider_bcd4_tb.v \
    src/video/spider_renderer.v

compile_and_run full_video_compile_tb \
    tests/full_video_compile_tb.v \
    src/game/spider_survival_spawn_pattern.v \
    src/game/spider_survival_state.v \
    src/video/video_timing_640x480.v \
    src/video/spider_sprite_rom.v \
    src/video/spider_renderer.v \
    src/video/spider_survival_video_core.v

echo "== production_video_core_v2001 =="
"$IVERILOG_BIN" -g2001 -Wall -I "$ROOT/src/game" \
    -s spider_survival_video_core \
    -o "$BUILD/production_video_core_v2001.vvp" \
    src/game/spider_survival_spawn_pattern.v \
    src/game/spider_survival_state.v \
    src/video/video_timing_640x480.v \
    src/video/spider_sprite_rom.v \
    src/video/spider_renderer.v \
    src/video/spider_survival_video_core.v

echo "PASS: assets, five state tests, timing, and production video compile (v2012 + v2001)"
