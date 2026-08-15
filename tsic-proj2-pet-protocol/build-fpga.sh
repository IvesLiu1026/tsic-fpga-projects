#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
LAB_ROOT="$(cd "$ROOT/.." && pwd)"

# shellcheck disable=SC1091
source "$LAB_ROOT/tools/gowin-env.sh"
export DYLD_LIBRARY_PATH="$GOWIN_HOME/IDE/lib:$GOWIN_HOME/Programmer/bin:${DYLD_LIBRARY_PATH:-}"
export DYLD_FRAMEWORK_PATH="$GOWIN_HOME/IDE/lib:${DYLD_FRAMEWORK_PATH:-}"

SOURCE_STAGE="$ROOT/build/gowin_pet_src"
PROJECT_DIR="$ROOT/build/gowin_pet"
PROJECT_NAME="hdmi_pet"
PART_NUMBER="GW1NSR-LV4CQN48PC6/I5"
ADD_FILES=""

rm -rf "$SOURCE_STAGE" "$PROJECT_DIR"
mkdir -p "$SOURCE_STAGE" "$PROJECT_DIR"
ditto "$ROOT/src" "$SOURCE_STAGE/src"

python3 - "$SOURCE_STAGE/src" "$ROOT/src/assets" <<'PY'
from pathlib import Path
import sys

src = Path(sys.argv[1])
assets = Path(sys.argv[2]).resolve()
for path in src.rglob("*.v"):
    text = path.read_text(encoding="utf-8")
    text = text.replace('"src/assets/', f'"{assets}/')
    path.write_text(text, encoding="utf-8")
PY

while IFS= read -r file; do
    ADD_FILES+="add_file \"${file//\\//}\""$'\n'
done < <(find "$SOURCE_STAGE/src" -type f \( -name '*.v' -o -name '*.vh' \) | sort)
ADD_FILES+="add_file \"${ROOT//\\//}/src/hdmi_coin.cst\""$'\n'
ADD_FILES+="add_file \"${ROOT//\\//}/src/hdmi_coin.sdc\""$'\n'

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

LOG="$PROJECT_DIR/impl/gwsynthesis/$PROJECT_NAME.log"
if [ -f "$LOG" ] && grep -q "Cannot open file '.*\\.mem'" "$LOG"; then
    echo "A .mem asset was not read. Check: $LOG"
    exit 1
fi

echo "Built: $BITSTREAM"
