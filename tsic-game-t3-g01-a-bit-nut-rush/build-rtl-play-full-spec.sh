#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
OBJ_DIR="$ROOT/build/rtl-play-full-spec/obj_dir"
SDL_CONFIG="${BIT_NUT_SDL_CONFIG:-$(command -v sdl2-config)}"

if [[ -z "$SDL_CONFIG" || ! -x "$SDL_CONFIG" ]]; then
    echo "sdl2-config not found; install SDL2 or set BIT_NUT_SDL_CONFIG" >&2
    exit 1
fi

mkdir -p "$OBJ_DIR"
"/usr/bin/python3" "$ROOT/fpga/tools/build_sprite_atlases.py" --check

verilator \
    --cc \
    --exe \
    --build \
    -j 0 \
    -Wno-fatal \
    --top-module bit_nut_full_spec_sim_top \
    --Mdir "$OBJ_DIR" \
    -I"$ROOT/fpga/src/game" \
    --CFLAGS "$("$SDL_CONFIG" --cflags) -O3 -std=c++17 -DBIT_NUT_FULL_SPEC=1" \
    --LDFLAGS "$("$SDL_CONFIG" --libs)" \
    "$ROOT/fpga/platform/common/reset_sync.v" \
    "$ROOT/fpga/platform/common/ff_sync.v" \
    "$ROOT/fpga/platform/common/debounce5.v" \
    "$ROOT/fpga/platform/common/bin2bcd_seq.v" \
    "$ROOT/fpga/src/game/bit_nut_three_button_adapter.v" \
    "$ROOT/fpga/src/game/bit_nut_state.v" \
    "$ROOT/fpga/src/video/bit_nut_hud_bcd.v" \
    "$ROOT/fpga/src/video/bit_nut_palette.v" \
    "$ROOT/fpga/src/video/bit_nut_index_rom.v" \
    "$ROOT/fpga/src/video/bit_nut_renderer.v" \
    "$ROOT/fpga/src/video/bit_nut_sprite_overlay.v" \
    "$ROOT/fpga/src/video/bit_nut_video_timing_640x480.v" \
    "$ROOT/fpga/src/video/bit_nut_video_core.v" \
    "$ROOT/rtl-sim/bit_nut_full_spec_sim_top.v" \
    "$ROOT/rtl-sim/bit_nut_sdl.cpp"

echo "Built: $OBJ_DIR/Vbit_nut_full_spec_sim_top"
