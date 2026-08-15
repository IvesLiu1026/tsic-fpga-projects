#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
LAB_ROOT="$(cd "$ROOT/.." && pwd)"
# shellcheck disable=SC1091
source "$LAB_ROOT/tools/gowin-env.sh"
export DYLD_LIBRARY_PATH="$GOWIN_HOME/IDE/lib:$GOWIN_HOME/Programmer/bin:${DYLD_LIBRARY_PATH:-}"
export DYLD_FRAMEWORK_PATH="$GOWIN_HOME/IDE/lib:${DYLD_FRAMEWORK_PATH:-}"

PROJECT_DIR="$ROOT/build/gowin_runeway"
PROJECT_NAME="runeway"
PART_NUMBER="GW1NSR-LV4CQN48PC6/I5"
ADD_FILES=""
rm -rf "$PROJECT_DIR"
mkdir -p "$PROJECT_DIR"

while IFS= read -r file; do
  ADD_FILES+="add_file \"${file//\\//}\""$'\n'
done < <(find "$ROOT/src" -type f \( -name '*.v' -o -name '*.vh' \) \
  ! -name 'square8x8_behav.v' | sort)
ADD_FILES+="add_file \"${ROOT//\\//}/src/runeway.cst\""$'\n'
ADD_FILES+="add_file \"${ROOT//\\//}/src/runeway.sdc\""$'\n'

(
  cd "$PROJECT_DIR"
  printf '%s\n' "$(cat <<EOF
create_project -name $PROJECT_NAME -dir "${PROJECT_DIR//\\//}" -pn "$PART_NUMBER" -force
set_device -name GW1NSR-4C "$PART_NUMBER"
$ADD_FILES
set_option -output_base_name $PROJECT_NAME
set_option -top_module top
run all
run close
EOF
)" | "$GOWIN_HOME/IDE/bin/gw_sh"
)

BITSTREAM="$PROJECT_DIR/impl/pnr/$PROJECT_NAME.fs"
test -f "$BITSTREAM"
python3 "$ROOT/tools/report_summary.py" --strict-target "$PROJECT_DIR"
echo "Built: $BITSTREAM"
