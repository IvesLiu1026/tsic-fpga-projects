#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
LAB_ROOT="$(cd "$ROOT/.." && pwd)"
SHARED="$ROOT/fpga/platform"

# shellcheck disable=SC1091
source "$LAB_ROOT/tools/gowin-env.sh"
export DYLD_LIBRARY_PATH="$GOWIN_HOME/IDE/lib:$GOWIN_HOME/Programmer/bin:${DYLD_LIBRARY_PATH:-}"
export DYLD_FRAMEWORK_PATH="$GOWIN_HOME/IDE/lib:${DYLD_FRAMEWORK_PATH:-}"

SOURCE_STAGE="$ROOT/build/gowin_world_ic_cup_src"
BUILD_NAME="${WORLD_IC_CUP_BUILD_NAME:-${COINFALL_BUILD_NAME:-gowin_world_ic_cup}}"
PROJECT_DIR="$ROOT/build/$BUILD_NAME"
PROJECT_NAME="${WORLD_IC_CUP_PROJECT_NAME:-world_ic_cup}"
TOP_MODULE="${WORLD_IC_CUP_TOP_MODULE:-top}"
PART_NUMBER="GW1NSR-LV4CQN48PC6/I5"
SYNTH_FREQUENCY="${WORLD_IC_CUP_SYNTH_FREQUENCY:-${COINFALL_SYNTH_FREQUENCY:-30}}"
PLACE_OPTION="${WORLD_IC_CUP_PLACE_OPTION:-${COINFALL_PLACE_OPTION:-2}}"
ROUTE_OPTION="${WORLD_IC_CUP_ROUTE_OPTION:-${COINFALL_ROUTE_OPTION:-1}}"
ADD_FILES=""

case "$PLACE_OPTION" in
  0|1|2) ;;
  *)
    echo "WORLD_IC_CUP_PLACE_OPTION must be 0, 1, or 2" >&2
    exit 2
    ;;
esac
case "$ROUTE_OPTION" in
  0|1|2) ;;
  *)
    echo "WORLD_IC_CUP_ROUTE_OPTION must be 0, 1, or 2" >&2
    exit 2
    ;;
esac

python3 "$ROOT/fpga/tools/build_font5x7.py"
python3 "$ROOT/fpga/tools/build_message_rows.py"
python3 "$ROOT/fpga/tools/build_pet_palette.py"
rm -rf "$SOURCE_STAGE" "$PROJECT_DIR"
mkdir -p "$SOURCE_STAGE" "$PROJECT_DIR"
ditto "$ROOT/fpga/src" "$SOURCE_STAGE/src"

python3 - "$SOURCE_STAGE/src" "$ROOT/fpga/src/assets" <<'PY'
from pathlib import Path
import sys

src = Path(sys.argv[1])
assets = Path(sys.argv[2]).resolve()
for path in src.rglob("*.v"):
    text = path.read_text(encoding="utf-8")
    text = text.replace('"fpga/src/assets/', f'"{assets}/')
    path.write_text(text, encoding="utf-8")
PY

while IFS= read -r file; do
  ADD_FILES+="add_file \"${file//\\//}\""$'\n'
done < <(find "$SOURCE_STAGE/src" -type f \( -name '*.v' -o -name '*.vh' \) | sort)

for file in \
  "$SHARED/common/reset_sync.v" \
  "$SHARED/common/ff_sync.v" \
  "$SHARED/common/debounce5.v" \
  "$SHARED/common/bin2bcd_seq.v" \
  "$SHARED/hdmi/tmds_encoder.v" \
  "$SHARED/hdmi/tmds_tx.v" \
  "$SHARED/ip/gowin_pllvr.v" \
  "$SHARED/ip/gowin_clkdiv.v"; do
  ADD_FILES+="add_file \"${file//\\//}\""$'\n'
done

ADD_FILES+="add_file \"${ROOT//\\//}/fpga/src/coinfall.cst\""$'\n'
ADD_FILES+="add_file \"${ROOT//\\//}/fpga/src/coinfall.sdc\""$'\n'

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
test -f "$BITSTREAM"
LOG="$PROJECT_DIR/impl/gwsynthesis/$PROJECT_NAME.log"
if [[ -f "$LOG" ]] && grep -q "Cannot open file '.*\\.mem'" "$LOG"; then
  echo "A sprite asset was not read; inspect $LOG" >&2
  exit 1
fi
python3 "$ROOT/fpga/tools/report_summary.py" "$PROJECT_DIR"
echo "Built: $BITSTREAM"
