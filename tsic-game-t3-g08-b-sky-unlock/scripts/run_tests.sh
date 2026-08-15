#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
ROOT_DIR="$(cd "$PROJECT_DIR/.." && pwd)"
BUILD_DIR="$PROJECT_DIR/build/tests"

for tool in iverilog vvp node; do
	if ! command -v "$tool" >/dev/null 2>&1; then
		echo "Missing required tool: $tool" >&2
		exit 1
	fi
done

mkdir -p "$BUILD_DIR"
cd "$PROJECT_DIR"

iverilog -g2012 -Wall \
	-I src -I src/game \
	-s air_input_mapper_tb \
	-o "$BUILD_DIR/air_input_mapper_tb.vvp" \
	tests/air_input_mapper_tb.v \
	src/game/air_input_mapper.v
vvp "$BUILD_DIR/air_input_mapper_tb.vvp"

iverilog -g2012 -Wall \
	-s button_conditioner_tb \
	-o "$BUILD_DIR/button_conditioner_tb.vvp" \
	tests/button_conditioner_tb.v \
	src/common/button_conditioner.v \
	src/common/ff_sync.v \
	src/common/debounce.v
vvp "$BUILD_DIR/button_conditioner_tb.vvp"

iverilog -g2012 -Wall \
	-I src -I src/game \
	-s air_game_ctrl_tb \
	-o "$BUILD_DIR/air_game_ctrl_tb.vvp" \
	tests/air_game_ctrl_tb.v \
	src/common/lfsr32.v \
	src/game/air_game_ctrl.v
vvp "$BUILD_DIR/air_game_ctrl_tb.vvp"

node --check sim/engine.js
node --check sim/app.js
node tests/simulator_smoke.cjs
node tests/simulator_app_smoke.cjs

ACTIVE_CORE_SOURCES=(
	src/common/fifo.v
	src/common/lfsr32.v
	src/game/air_game_ctrl.v
	src/game/air_input_mapper.v
	src/game/game_core.v
	src/overlay/air_bg_layer.v
	src/overlay/air_obj_layer.v
	src/overlay/air_ui_layer.v
	src/overlay/air_result_overlay.v
)

iverilog -g2012 -Wall \
	-I src -I src/hdmi -I src/game \
	-s game_core \
	-o "$BUILD_DIR/game_core_elab.vvp" \
	"${ACTIVE_CORE_SOURCES[@]}"

iverilog -g2012 -Wall \
	-I src -I src/hdmi -I src/game \
	-s top \
	-o "$BUILD_DIR/top_elab.vvp" \
	src/top.v \
	src/common/button_conditioner.v \
	src/common/debounce.v \
	src/common/ff_sync.v \
	src/common/reset_sync.v \
	"${ACTIVE_CORE_SOURCES[@]}" \
	src/hdmi/svo_enc.v \
	src/hdmi/svo_hdmi.v \
	src/hdmi/svo_tmds.v \
	src/ip/gowin_clkdiv.v \
	src/ip/gowin_pllvr.v \
	"$ROOT_DIR/tools/gowin_primitives_stub.v"

"$ROOT_DIR/tools/tsic-pin-audit.sh" "$PROJECT_DIR"

if [[ "${1:-}" == "--frames" ]]; then
	"$SCRIPT_DIR/render_rtl_frames.sh"
fi

echo "PASS: three-button chords, 6-asset Browser visual layer, complete game core, top-level elaboration, and pin audit"
