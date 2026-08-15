#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
OBJ_DIR="$PROJECT_DIR/build/rtl-board/obj_dir"
VERILATOR_BIN="${DINO_VERILATOR:-}"
SDL_CONFIG="${DINO_SDL_CONFIG:-$(command -v sdl2-config || true)}"

if [[ -z "$VERILATOR_BIN" ]]; then
	if [[ -x /opt/homebrew/bin/verilator ]]; then
		VERILATOR_BIN=/opt/homebrew/bin/verilator
	else
		VERILATOR_BIN="$(command -v verilator || true)"
	fi
fi
if [[ -z "$VERILATOR_BIN" || ! -x "$VERILATOR_BIN" ]]; then
	echo "Missing Verilator. Install it or set DINO_VERILATOR." >&2
	exit 1
fi
if [[ -z "$SDL_CONFIG" || ! -x "$SDL_CONFIG" ]]; then
	echo "Missing SDL2. Install it or set DINO_SDL_CONFIG." >&2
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
	--top-module dino_full_spec_sim_top \
	--Mdir "$OBJ_DIR" \
	-I"$PROJECT_DIR/src" \
	-I"$PROJECT_DIR/src/hdmi" \
	-I"$PROJECT_DIR/src/game" \
	--CFLAGS "$("$SDL_CONFIG" --cflags) -O3 -std=c++17" \
	--LDFLAGS "$("$SDL_CONFIG" --libs)" \
	"$PROJECT_DIR/src/common/bin2bcd.v" \
	"$PROJECT_DIR/src/common/debounce.v" \
	"$PROJECT_DIR/src/common/ff_sync.v" \
	"$PROJECT_DIR/src/common/fifo.v" \
	"$PROJECT_DIR/src/common/lfsr32.v" \
	"$PROJECT_DIR/src/common/reset_sync.v" \
	"$PROJECT_DIR/src/common/rom.v" \
	"$PROJECT_DIR/src/game/spawn_queue.v" \
	"$PROJECT_DIR/src/game/dino_menu.v" \
	"$PROJECT_DIR/src/game/dino_game_ctrl.v" \
	"$PROJECT_DIR/src/game/game_core.v" \
	"$PROJECT_DIR/src/overlay/dino_bg_layer.v" \
	"$PROJECT_DIR/src/overlay/dino_sprite_layer.v" \
	"$PROJECT_DIR/src/overlay/dino_ui_layer.v" \
	"$PROJECT_DIR/src/hdmi/svo_enc.v" \
	"$PROJECT_DIR/rtl-sim/dino_full_spec_sim_top.v" \
	"$PROJECT_DIR/rtl-sim/dino_board.cpp"

echo "Built: $OBJ_DIR/Vdino_full_spec_sim_top"
