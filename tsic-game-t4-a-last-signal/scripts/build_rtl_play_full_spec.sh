#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
OBJ_DIR="$ROOT/build/rtl-play-full-spec/obj_dir"
VERILATOR_BIN="${LAST_SIGNAL_VERILATOR:-$(command -v verilator || true)}"
SDL_CONFIG="${LAST_SIGNAL_SDL_CONFIG:-$(command -v sdl2-config || true)}"

if [[ -z "$VERILATOR_BIN" || ! -x "$VERILATOR_BIN" ]]; then
    echo "verilator not found; install it or set LAST_SIGNAL_VERILATOR" >&2
    exit 1
fi
if [[ -z "$SDL_CONFIG" || ! -x "$SDL_CONFIG" ]]; then
    echo "sdl2-config not found; install SDL2 or set LAST_SIGNAL_SDL_CONFIG" >&2
    exit 1
fi

mkdir -p "$OBJ_DIR"
env -u VERILATOR_ROOT "$VERILATOR_BIN" \
    --cc --exe --build -j 0 -Wno-fatal \
    --top-module last_signal_full_spec_sim_top \
    --Mdir "$OBJ_DIR" \
    -I"$ROOT/src" \
    --CFLAGS "$($SDL_CONFIG --cflags) -O3 -std=c++17 -DLAST_SIGNAL_FULL_SPEC=1" \
    --LDFLAGS "$($SDL_CONFIG --libs)" \
    "$ROOT/src/common/reset_sync.v" \
    "$ROOT/src/common/ff_sync.v" \
    "$ROOT/src/common/debounce3.v" \
    "$ROOT/src/game/square8x8_behav.v" \
    "$ROOT/src/game/projection_engine.v" \
    "$ROOT/src/game/spawn_pattern.v" \
    "$ROOT/src/game/last_signal_input_mapper.v" \
    "$ROOT/src/game/last_signal_state.v" \
    "$ROOT/src/video/video_timing_640x480.v" \
    "$ROOT/src/video/last_signal_renderer.v" \
    "$ROOT/src/video/last_signal_video_core.v" \
    "$ROOT/rtl-sim/last_signal_full_spec_sim_top.v" \
    "$ROOT/rtl-sim/last_signal_sdl.cpp"

echo "Built: $OBJ_DIR/Vlast_signal_full_spec_sim_top"
