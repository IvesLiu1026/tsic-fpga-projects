#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
LAB_ROOT="$(cd "$ROOT/.." && pwd)"

/usr/bin/python3 "$ROOT/fpga/tools/build_sprite_atlases.py" --check

# The lab helper only locates the locally installed official Gowin IDE.
# Every HDL/platform source compiled below is vendored inside this project.
# shellcheck disable=SC1091
source "$LAB_ROOT/tools/gowin-env.sh"
export DYLD_LIBRARY_PATH="$GOWIN_HOME/IDE/lib:$GOWIN_HOME/Programmer/bin:${DYLD_LIBRARY_PATH:-}"
export DYLD_FRAMEWORK_PATH="$GOWIN_HOME/IDE/lib:${DYLD_FRAMEWORK_PATH:-}"

PROJECT_NAME="bit_nut"
PROFILE="${BIT_NUT_PROFILE:-3btn}"
case "$PROFILE" in
  3btn)
    TOP_MODULE="top"
    CONSTRAINT_FILE="$ROOT/fpga/src/bit_nut.cst"
    DEFAULT_BUILD_NAME="gowin_bit_nut"
    ;;
  5btn)
    TOP_MODULE="top_5btn"
    CONSTRAINT_FILE="$ROOT/fpga/src/bit_nut_5btn.cst"
    DEFAULT_BUILD_NAME="gowin_bit_nut_5btn"
    ;;
  *)
    echo "BIT_NUT_PROFILE must be 3btn or 5btn" >&2
    exit 2
    ;;
esac
BUILD_NAME="${BIT_NUT_BUILD_NAME:-$DEFAULT_BUILD_NAME}"
PROJECT_DIR="$ROOT/build/$BUILD_NAME"
PART_NUMBER="GW1NSR-LV4CQN48PC6/I5"
SYNTH_FREQUENCY="${BIT_NUT_SYNTH_FREQUENCY:-30}"
PLACE_OPTION="${BIT_NUT_PLACE_OPTION:-1}"
ROUTE_OPTION="${BIT_NUT_ROUTE_OPTION:-1}"
ADD_FILES=""

case "$PLACE_OPTION" in
  0|1|2) ;;
  *) echo "BIT_NUT_PLACE_OPTION must be 0, 1, or 2" >&2; exit 2 ;;
esac
case "$ROUTE_OPTION" in
  0|1|2) ;;
  *) echo "BIT_NUT_ROUTE_OPTION must be 0, 1, or 2" >&2; exit 2 ;;
esac
if [[ ! -x "$GOWIN_HOME/IDE/bin/gw_sh" ]]; then
    echo "Gowin gw_sh not found: $GOWIN_HOME/IDE/bin/gw_sh" >&2
    exit 1
fi

case "$PROJECT_DIR" in
  "$ROOT"/build/gowin_bit_nut*) ;;
  *) echo "Refusing unexpected build directory: $PROJECT_DIR" >&2; exit 2 ;;
esac
rm -rf -- "$PROJECT_DIR"
mkdir -p "$PROJECT_DIR"

STAGED_SOURCE_DIR="$PROJECT_DIR/staged-src"
OVERLAY_SOURCE="$ROOT/fpga/src/video/bit_nut_sprite_overlay.v"
OVERLAY_STAGED="$STAGED_SOURCE_DIR/bit_nut_sprite_overlay.v"
mkdir -p "$STAGED_SOURCE_DIR"
sed \
    -e "s|fpga/src/assets/bit_nut_squirrel_8x32_4bpp.mem|$ROOT/fpga/src/assets/bit_nut_squirrel_8x32_4bpp.mem|g" \
    -e "s|fpga/src/assets/bit_nut_items_16x16_4bpp.mem|$ROOT/fpga/src/assets/bit_nut_items_16x16_4bpp.mem|g" \
    -e "s|fpga/src/assets/bit_nut_obstacles_4x32_4bpp.mem|$ROOT/fpga/src/assets/bit_nut_obstacles_4x32_4bpp.mem|g" \
    "$OVERLAY_SOURCE" > "$OVERLAY_STAGED"

while IFS= read -r file; do
    staged_file="$file"
    if [[ "$file" == "$OVERLAY_SOURCE" ]]; then
        staged_file="$OVERLAY_STAGED"
    fi
    ADD_FILES+="add_file \"${staged_file//\\//}\""$'\n'
done < <(
    find "$ROOT/fpga/platform" "$ROOT/fpga/src" \
        -type f \( -name '*.v' -o -name '*.vh' \) | sort
)
ADD_FILES+="add_file \"${CONSTRAINT_FILE//\\//}\""$'\n'
ADD_FILES+="add_file \"${ROOT//\\//}/fpga/src/bit_nut.sdc\""$'\n'

(
    cd "$PROJECT_DIR"
    printf '%s\n' "$(cat <<EOF
create_project -name $PROJECT_NAME -dir "${PROJECT_DIR//\\//}" -pn "$PART_NUMBER" -force
set_device -name GW1NSR-4C "$PART_NUMBER"
$ADD_FILES
set_option -output_base_name $PROJECT_NAME
set_option -top_module $TOP_MODULE
set_option -verilog_std v2001
set_option -frequency $SYNTH_FREQUENCY
set_option -place_option $PLACE_OPTION
set_option -route_option $ROUTE_OPTION
set_option -correct_hold_violation 0
run all
run close
EOF
)" | "$GOWIN_HOME/IDE/bin/gw_sh"
)

BITSTREAM="$PROJECT_DIR/impl/pnr/$PROJECT_NAME.fs"
test -s "$BITSTREAM"

if rg -n "Cannot open file|ERROR|Unplaced[^0-9]*[1-9]" \
    "$PROJECT_DIR/impl" --glob '*.log' --glob '*.txt'; then
    echo "Gowin log contains an error or unplaced-cell warning." >&2
    exit 1
fi

/usr/bin/python3 "$ROOT/fpga/tools/report_summary.py" \
    "$PROJECT_DIR" --strict-target
shasum -a 256 "$BITSTREAM"
echo "Built: $BITSTREAM"
