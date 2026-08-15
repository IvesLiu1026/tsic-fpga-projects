#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
LAB_ROOT="$(cd "$ROOT/.." && pwd)"

# shellcheck disable=SC1091
source "$LAB_ROOT/tools/gowin-env.sh"
export DYLD_LIBRARY_PATH="$GOWIN_HOME/IDE/lib:$GOWIN_HOME/Programmer/bin:${DYLD_LIBRARY_PATH:-}"
export DYLD_FRAMEWORK_PATH="$GOWIN_HOME/IDE/lib:${DYLD_FRAMEWORK_PATH:-}"

PROJECT_DIR="$ROOT/build/button_check"
PROJECT_NAME="button_check"
PART_NUMBER="GW1NSR-LV4CQN48PC6/I5"

rm -rf "$PROJECT_DIR"
mkdir -p "$PROJECT_DIR"

(
	cd "$PROJECT_DIR"
	printf '%s\n' "$(cat <<EOF
create_project -name $PROJECT_NAME -dir "$PROJECT_DIR" -pn "$PART_NUMBER" -force
set_device -name GW1NSR-4C "$PART_NUMBER"
add_file "$ROOT/src/common/debounce.v"
add_file "$ROOT/src/common/ff_sync.v"
add_file "$ROOT/src/common/reset_sync.v"
add_file "$ROOT/src/hdmi/svo_defines.vh"
add_file "$ROOT/src/hdmi/svo_enc.v"
add_file "$ROOT/src/hdmi/svo_hdmi.v"
add_file "$ROOT/src/hdmi/svo_tmds.v"
add_file "$ROOT/src/ip/gowin_clkdiv.v"
add_file "$ROOT/src/ip/gowin_pllvr.v"
add_file "$ROOT/tools/button-check/button_check_top.v"
add_file "$ROOT/tools/button-check/button_check_video_simple.v"
add_file "$ROOT/tools/button-check/button_check.cst"
add_file "$ROOT/src/hdmi_coin.sdc"
set_option -output_base_name $PROJECT_NAME
set_option -top_module top
run all
run close
EOF
)" | "$GOWIN_HOME/IDE/bin/gw_sh"
)

BITSTREAM="$PROJECT_DIR/impl/pnr/$PROJECT_NAME.fs"
test -f "$BITSTREAM"
echo "Built: $BITSTREAM"
