#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
LAB_ROOT="$(cd "$ROOT/.." && pwd)"
# shellcheck disable=SC1091
source "$LAB_ROOT/tools/gowin-env.sh"

export DYLD_LIBRARY_PATH="$GOWIN_HOME/IDE/lib:$GOWIN_HOME/Programmer/bin:${DYLD_LIBRARY_PATH:-}"
export DYLD_FRAMEWORK_PATH="$GOWIN_HOME/IDE/lib:${DYLD_FRAMEWORK_PATH:-}"

PROJECT_DIR="$ROOT/build/gowin_last_signal"
PROJECT_NAME="last_signal"
PART_NUMBER="GW1NSR-LV4CQN48PC6/I5"
SYNTH_FREQUENCY="${LAST_SIGNAL_SYNTH_FREQUENCY:-30}"
PLACE_OPTION="${LAST_SIGNAL_PLACE_OPTION:-2}"
ROUTE_OPTION="${LAST_SIGNAL_ROUTE_OPTION:-1}"
ADD_FILES=""

case "$PLACE_OPTION" in
    0|1|2) ;;
    *)
        echo "LAST_SIGNAL_PLACE_OPTION must be 0, 1, or 2" >&2
        exit 2
        ;;
esac
case "$ROUTE_OPTION" in
    0|1|2) ;;
    *)
        echo "LAST_SIGNAL_ROUTE_OPTION must be 0, 1, or 2" >&2
        exit 2
        ;;
esac

case "$PROJECT_DIR" in
    "$ROOT"/build/gowin_last_signal) ;;
    *)
        echo "Refusing unexpected build directory: $PROJECT_DIR" >&2
        exit 2
        ;;
esac
rm -rf -- "$PROJECT_DIR"
mkdir -p "$PROJECT_DIR"

while IFS= read -r file; do
    ADD_FILES+="add_file \"${file//\\//}\""$'\n'
done < <(
    find "$ROOT/src" -type f \( -name '*.v' -o -name '*.vh' \) \
        ! -name 'square8x8_behav.v' \
        ! -name 'last_signal_square8x8_behav.v' \
        ! -name '*_tb.v' \
        | sort
)
ADD_FILES+="add_file \"${ROOT//\\//}/src/last_signal.cst\""$'\n'
ADD_FILES+="add_file \"${ROOT//\\//}/src/last_signal.sdc\""$'\n'

(
    cd "$PROJECT_DIR"
    printf '%s\n' "$(
        printf '%s\n' \
            "create_project -name $PROJECT_NAME -dir \"${PROJECT_DIR//\\//}\" -pn \"$PART_NUMBER\" -force" \
            "set_device -name GW1NSR-4C \"$PART_NUMBER\"" \
            "$ADD_FILES" \
            "set_option -output_base_name $PROJECT_NAME" \
            "set_option -top_module top" \
            "set_option -verilog_std v2001" \
            "set_option -frequency $SYNTH_FREQUENCY" \
            "set_option -place_option $PLACE_OPTION" \
            "set_option -route_option $ROUTE_OPTION" \
            "set_option -correct_hold_violation 0" \
            "run all" \
            "run close"
    )" | "$GOWIN_HOME/IDE/bin/gw_sh"
)

BITSTREAM="$PROJECT_DIR/impl/pnr/$PROJECT_NAME.fs"
test -s "$BITSTREAM"
python3 "$ROOT/tools/report_summary.py" --strict-target "$PROJECT_DIR"
echo "Built: $BITSTREAM"
