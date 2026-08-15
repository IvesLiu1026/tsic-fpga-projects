#!/usr/bin/env bash
set -euo pipefail

PROJECT_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
LAB_ROOT="$(cd "$PROJECT_ROOT/.." && pwd)"

# shellcheck disable=SC1091
source "$LAB_ROOT/tools/gowin-env.sh"
export DYLD_LIBRARY_PATH="$GOWIN_HOME/IDE/lib:$GOWIN_HOME/Programmer/bin:${DYLD_LIBRARY_PATH:-}"
export DYLD_FRAMEWORK_PATH="$GOWIN_HOME/IDE/lib:${DYLD_FRAMEWORK_PATH:-}"

SOURCE_STAGE="$PROJECT_ROOT/build/gowin_t1a_source"
BUILD_NAME="${T1A_BUILD_NAME:-gowin_t1a_coin_rush}"
PROJECT_DIR="$PROJECT_ROOT/build/$BUILD_NAME"
PROJECT_NAME="t1a_coin_rush"
PART_NUMBER="GW1NSR-LV4CQN48PC6/I5"
SYNTH_FREQUENCY="${T1A_SYNTH_FREQUENCY:-30}"
PLACE_OPTION="${T1A_PLACE_OPTION:-2}"
ROUTE_OPTION="${T1A_ROUTE_OPTION:-1}"

case "$PLACE_OPTION" in
	0|1|2) ;;
	*) echo "T1A_PLACE_OPTION must be 0, 1, or 2" >&2; exit 2 ;;
esac

case "$ROUTE_OPTION" in
	0|1|2) ;;
	*) echo "T1A_ROUTE_OPTION must be 0, 1, or 2" >&2; exit 2 ;;
esac

rm -rf "$SOURCE_STAGE" "$PROJECT_DIR"
mkdir -p "$SOURCE_STAGE" "$PROJECT_DIR"
rsync -a "$PROJECT_ROOT/src/" "$SOURCE_STAGE/src/"

# Gowin resolves readmemh paths from an internal process directory. Rewrite
# only the disposable staged sources so every ROM points at the real assets.
export T1A_ASSET_ROOT="$PROJECT_ROOT/src/assets"
find "$SOURCE_STAGE/src" -type f -name '*.v' -exec \
	perl -pi -e 's#"src/assets/#"$ENV{T1A_ASSET_ROOT}/#g' {} +

ADD_FILES=""
while IFS= read -r source_file; do
	ADD_FILES+="add_file \"${source_file//\\//}\""$'\n'
done < <(find "$SOURCE_STAGE/src" -type f \( -name '*.v' -o -name '*.vh' \) | sort)

ADD_FILES+="add_file \"${PROJECT_ROOT//\\//}/src/hdmi_coin.cst\""$'\n'
ADD_FILES+="add_file \"${PROJECT_ROOT//\\//}/src/hdmi_coin.sdc\""$'\n'

(
	cd "$PROJECT_DIR"
	printf '%s\n' "$(cat <<EOF
create_project -name $PROJECT_NAME -dir "${PROJECT_DIR//\\//}" -pn "$PART_NUMBER" -force
set_device -name GW1NSR-4C "$PART_NUMBER"
$ADD_FILES
set_option -output_base_name $PROJECT_NAME
set_option -top_module top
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
SYNTH_LOG="$PROJECT_DIR/impl/gwsynthesis/$PROJECT_NAME.log"
test -f "$BITSTREAM"

if [[ -f "$SYNTH_LOG" ]] && grep -Eq "Cannot open file '.*\\.mem'|read memory initialization file .* failed" "$SYNTH_LOG"; then
	echo "ERROR: Gowin did not load one or more ROM assets: $SYNTH_LOG" >&2
	exit 1
fi

python3 "$PROJECT_ROOT/tools/report_summary.py" --require-timing "$PROJECT_DIR"
echo "Built: $BITSTREAM"
