#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
LAB_ROOT="$(cd "$ROOT/.." && pwd)"

# shellcheck disable=SC1091
source "$LAB_ROOT/tools/gowin-env.sh"
export DYLD_LIBRARY_PATH="$GOWIN_HOME/IDE/lib:$GOWIN_HOME/Programmer/bin:${DYLD_LIBRARY_PATH:-}"
export DYLD_FRAMEWORK_PATH="$GOWIN_HOME/IDE/lib:${DYLD_FRAMEWORK_PATH:-}"

PROJECT_DIR="$ROOT/build/gowin_tetris"
SOURCE_STAGE="$ROOT/build/gowin_tetris_src"
PROJECT_NAME="tsic_tetris"
PART_NUMBER="GW1NSR-LV4CQN48PC6/I5"
ADD_FILES=""

rm -rf "$PROJECT_DIR" "$SOURCE_STAGE"
mkdir -p "$PROJECT_DIR" "$SOURCE_STAGE"
# Gowin resolves $readmemh inconsistently on macOS. Compile a disposable source
# stage whose asset reference is absolute; checked-in RTL remains portable and
# untouched, matching the proven project workflow used elsewhere in this lab.
ditto "$ROOT/src" "$SOURCE_STAGE/src"
sed -i '' "s#\"src/assets/#\"$ROOT/src/assets/#g" \
    "$SOURCE_STAGE/src/common/font5x7_rom.v"

while IFS= read -r file; do
    ADD_FILES+="add_file \"${file//\\//}\""$'\n'
done < <(find "$SOURCE_STAGE/src" -type f \( -name '*.v' -o -name '*.vh' \) | sort)
ADD_FILES+="add_file \"${ROOT//\\//}/src/tetris.cst\""$'\n'
ADD_FILES+="add_file \"${ROOT//\\//}/src/tetris.sdc\""$'\n'

(
    cd "$PROJECT_DIR"
    printf '%s\n' "$(cat <<EOF
create_project -name $PROJECT_NAME -dir "${PROJECT_DIR//\\//}" -pn "$PART_NUMBER" -force
set_device -name GW1NSR-4C "$PART_NUMBER"
$ADD_FILES
set_option -output_base_name $PROJECT_NAME
set_option -top_module top
set_option -verilog_std v2001
run all
run close
EOF
)" | "$GOWIN_HOME/IDE/bin/gw_sh"
)

BITSTREAM="$PROJECT_DIR/impl/pnr/$PROJECT_NAME.fs"
test -f "$BITSTREAM"
LOG="$PROJECT_DIR/impl/gwsynthesis/$PROJECT_NAME.log"
if [[ -f "$LOG" ]] && grep -q "Cannot open file '.*\\.mem'" "$LOG"; then
    printf '%s\n' "A .mem asset was not read; inspect $LOG" >&2
    exit 1
fi
"$ROOT/tools/report-summary.sh"
printf 'Built: %s\n' "$BITSTREAM"
