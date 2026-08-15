#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
OBJ_DIR="$PROJECT_DIR/build/rtl-board/obj_dir"
VERILATOR_BIN="${SKY_VERILATOR:-$(command -v verilator || true)}"
SDL_CONFIG="${SKY_SDL_CONFIG:-$(command -v sdl2-config || true)}"

if [[ -z "$VERILATOR_BIN" || ! -x "$VERILATOR_BIN" ]]; then
	echo "Missing Verilator. Install it or set SKY_VERILATOR." >&2
	exit 1
fi
if [[ -z "$SDL_CONFIG" || ! -x "$SDL_CONFIG" ]]; then
	echo "Missing sdl2-config. Install SDL2 or set SKY_SDL_CONFIG." >&2
	exit 1
fi

mkdir -p "$OBJ_DIR"

env -u VERILATOR_ROOT "$VERILATOR_BIN" \
	--cc \
	--exe \
	--build \
	-j 0 \
	-Wno-fatal \
	-Wno-WIDTHEXPAND \
	-Wno-WIDTHTRUNC \
	-Wno-ASCRANGE \
	--top-module sky_unlock_full_spec_sim_top \
	--Mdir "$OBJ_DIR" \
	-I"$PROJECT_DIR/src" \
	-I"$PROJECT_DIR/src/hdmi" \
	-I"$PROJECT_DIR/src/game" \
	--CFLAGS "$("$SDL_CONFIG" --cflags) -O3 -std=c++17" \
	--LDFLAGS "$("$SDL_CONFIG" --libs)" \
	"$PROJECT_DIR/src/common/fifo.v" \
	"$PROJECT_DIR/src/common/lfsr32.v" \
	"$PROJECT_DIR/src/common/ff_sync.v" \
	"$PROJECT_DIR/src/common/debounce.v" \
	"$PROJECT_DIR/src/common/button_conditioner.v" \
	"$PROJECT_DIR/src/common/reset_sync.v" \
	"$PROJECT_DIR/src/game/air_input_mapper.v" \
	"$PROJECT_DIR/src/game/air_game_ctrl.v" \
	"$PROJECT_DIR/src/game/game_core.v" \
	"$PROJECT_DIR/src/overlay/air_bg_layer.v" \
	"$PROJECT_DIR/src/overlay/air_obj_layer.v" \
	"$PROJECT_DIR/src/overlay/air_ui_layer.v" \
	"$PROJECT_DIR/src/overlay/air_result_overlay.v" \
	"$PROJECT_DIR/src/hdmi/svo_enc.v" \
	"$PROJECT_DIR/rtl-sim/sky_unlock_full_spec_sim_top.v" \
	"$PROJECT_DIR/rtl-sim/sky_unlock_board.cpp"

echo "Built: $OBJ_DIR/Vsky_unlock_full_spec_sim_top"
