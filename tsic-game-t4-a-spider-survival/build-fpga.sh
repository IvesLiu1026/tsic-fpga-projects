#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
LAB_ROOT="$(cd "$ROOT/.." && pwd)"
# shellcheck disable=SC1091
source "$LAB_ROOT/tools/gowin-env.sh"

if [ -z "${GOWIN_HOME:-}" ] || [ ! -x "$GOWIN_HOME/IDE/bin/gw_sh" ]; then
    echo "ERROR: Gowin gw_sh is unavailable; set GOWIN_HOME or install GowinIDE" >&2
    exit 1
fi

export DYLD_LIBRARY_PATH="$GOWIN_HOME/IDE/lib:$GOWIN_HOME/Programmer/bin:${DYLD_LIBRARY_PATH:-}"
export DYLD_FRAMEWORK_PATH="$GOWIN_HOME/IDE/lib:${DYLD_FRAMEWORK_PATH:-}"

PROJECT_DIR="$ROOT/build/gowin_spider_survival"
STAGE_DIR="$PROJECT_DIR/staged"
PROJECT_NAME="spider_survival"
PROJECT_MANIFEST="$ROOT/spider_survival.gprj"
PART_NUMBER="GW1NSR-LV4CQN48PC6/I5"
SYNTH_FREQUENCY="${SPIDER_SURVIVAL_SYNTH_FREQUENCY:-30}"
PLACE_OPTION="${SPIDER_SURVIVAL_PLACE_OPTION:-2}"
ROUTE_OPTION="${SPIDER_SURVIVAL_ROUTE_OPTION:-1}"

case "$PLACE_OPTION" in
    0|1|2) ;;
    *)
        echo "ERROR: SPIDER_SURVIVAL_PLACE_OPTION must be 0, 1, or 2" >&2
        exit 2
        ;;
esac
case "$ROUTE_OPTION" in
    0|1|2) ;;
    *)
        echo "ERROR: SPIDER_SURVIVAL_ROUTE_OPTION must be 0, 1, or 2" >&2
        exit 2
        ;;
esac
case "$PROJECT_DIR" in
    "$ROOT"/build/gowin_spider_survival) ;;
    *)
        echo "ERROR: refusing unexpected build directory: $PROJECT_DIR" >&2
        exit 2
        ;;
esac

if [ ! -f "$PROJECT_MANIFEST" ] || [ -L "$PROJECT_MANIFEST" ]; then
    echo "ERROR: explicit project source manifest is missing or is a symlink" >&2
    exit 2
fi

source_files=()
while IFS= read -r relative_path; do
    source_files+=("$relative_path")
done < <(
    sed -n 's@.*<File path="\([^"]*\)" type="file\.verilog" enable="1"/>.*@\1@p' \
        "$PROJECT_MANIFEST"
)

if [ "${#source_files[@]}" -eq 0 ]; then
    echo "ERROR: no enabled Verilog files found in spider_survival.gprj" >&2
    exit 2
fi

for relative_path in "${source_files[@]}"; do
    case "$relative_path" in
        src/*.v|src/*.vh|src/*/*.v|src/*/*.vh) ;;
        *)
            echo "ERROR: unsafe or unsupported source manifest path: $relative_path" >&2
            exit 2
            ;;
    esac
    case "$relative_path" in
        *..*|*_tb.v)
            echo "ERROR: test/traversal path is forbidden in production manifest: $relative_path" >&2
            exit 2
            ;;
    esac
    if [ ! -f "$ROOT/$relative_path" ] || [ -L "$ROOT/$relative_path" ]; then
        echo "ERROR: production source is missing, non-regular, or a symlink: $relative_path" >&2
        exit 2
    fi
done

constraint_files=(
    src/spider_survival.cst
    src/spider_survival.sdc
)
for relative_path in "${constraint_files[@]}"; do
    if ! grep -Fq "path=\"$relative_path\"" "$PROJECT_MANIFEST"; then
        echo "ERROR: constraint missing from explicit project manifest: $relative_path" >&2
        exit 2
    fi
    if [ ! -f "$ROOT/$relative_path" ] || [ -L "$ROOT/$relative_path" ]; then
        echo "ERROR: constraint is missing, non-regular, or a symlink: $relative_path" >&2
        exit 2
    fi
done

runtime_mem_files=(
    "src/assets/character_4bpp.mem:6144"
    "src/assets/object_4bpp.mem:4608"
)
python3 - "$ROOT" "${runtime_mem_files[@]}" <<'PY'
from __future__ import annotations

import re
import sys
from pathlib import Path

root = Path(sys.argv[1]).resolve()
for specification in sys.argv[2:]:
    relative, expected_text = specification.rsplit(":", 1)
    expected = int(expected_text)
    path = root / relative
    if path.is_symlink() or not path.is_file() or path.stat().st_size == 0:
        raise SystemExit(f"ERROR: runtime memory is missing, empty, or a symlink: {relative}")
    tokens: list[str] = []
    for line_number, raw_line in enumerate(path.read_text().splitlines(), 1):
        line = raw_line.split("//", 1)[0].split("#", 1)[0]
        for token in re.split(r"[\s,]+", line.strip()):
            if not token:
                continue
            if not re.fullmatch(r"[0-9a-fA-F]", token):
                raise SystemExit(
                    f"ERROR: {relative}:{line_number} is not a single 4bpp nibble: {token!r}"
                )
            tokens.append(token)
    if len(tokens) != expected:
        raise SystemExit(
            f"ERROR: {relative} has {len(tokens)} nibbles; expected exactly {expected}"
        )
PY

source_hash_before="$("$ROOT/scripts/hash_production_sources.sh")"

rm -rf -- "$PROJECT_DIR"
mkdir -p "$STAGE_DIR"

for relative_path in "${source_files[@]}" "${constraint_files[@]}"; do
    destination="$STAGE_DIR/$relative_path"
    mkdir -p "$(dirname "$destination")"
    cp -- "$ROOT/$relative_path" "$destination"
done

# Gowin resolves relative $readmemh paths inconsistently. Rewrite only the two
# declared runtime assets in the disposable staged source and then prove that
# each absolute path is present. The canonical source remains untouched.
python3 - "$ROOT" "$STAGE_DIR" "${runtime_mem_files[@]}" <<'PY'
from __future__ import annotations

import re
import sys
from pathlib import Path

root = Path(sys.argv[1]).resolve()
stage = Path(sys.argv[2]).resolve()
asset_specs = [item.rsplit(":", 1)[0] for item in sys.argv[3:]]
absolute_assets = {relative: str((root / relative).resolve()) for relative in asset_specs}
seen = {relative: False for relative in asset_specs}

pattern = re.compile(r'"(src/assets/[^"\n]+\.mem)"')
for source in sorted(list(stage.rglob("*.v")) + list(stage.rglob("*.vh"))):
    text = source.read_text()

    def replace(match: re.Match[str]) -> str:
        relative = match.group(1)
        if relative not in absolute_assets:
            raise SystemExit(
                f"ERROR: undeclared runtime memory reference in {source}: {relative}"
            )
        seen[relative] = True
        return f'"{absolute_assets[relative]}"'

    rewritten = pattern.sub(replace, text)
    source.write_text(rewritten)

for relative, was_seen in seen.items():
    if not was_seen:
        raise SystemExit(
            f"ERROR: explicit runtime memory is not referenced by production RTL: {relative}"
        )

for source in sorted(list(stage.rglob("*.v")) + list(stage.rglob("*.vh"))):
    text = source.read_text()
    if re.search(r'"src/assets/[^"\n]+\.mem"', text):
        raise SystemExit(f"ERROR: relative memory path remains in staged source: {source}")
PY

add_files=""
for relative_path in "${source_files[@]}"; do
    staged_path="$STAGE_DIR/$relative_path"
    add_files+="add_file \"${staged_path//\\//}\""$'\n'
done
for relative_path in "${constraint_files[@]}"; do
    staged_path="$STAGE_DIR/$relative_path"
    add_files+="add_file \"${staged_path//\\//}\""$'\n'
done

(
    cd "$PROJECT_DIR"
    printf '%s\n' "$(
        printf '%s\n' \
            "create_project -name $PROJECT_NAME -dir \"${PROJECT_DIR//\\//}\" -pn \"$PART_NUMBER\" -force" \
            "set_device -name GW1NSR-4C \"$PART_NUMBER\"" \
            "$add_files" \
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

bitstream="$PROJECT_DIR/impl/pnr/$PROJECT_NAME.fs"
if [ ! -f "$bitstream" ] || [ -L "$bitstream" ] || [ ! -s "$bitstream" ]; then
    echo "ERROR: exact build bitstream is missing, empty, or a symlink: $bitstream" >&2
    exit 1
fi

python3 "$ROOT/tools/report_summary.py" --strict-target "$PROJECT_DIR"

source_hash_after="$("$ROOT/scripts/hash_production_sources.sh")"
if [ "$source_hash_before" != "$source_hash_after" ]; then
    echo "ERROR: production sources changed while Gowin was building; bitstream rejected" >&2
    exit 1
fi

printf '%s\n' "$source_hash_after" > "$PROJECT_DIR/SOURCE_MANIFEST.sha256"
bitstream_hash="$(shasum -a 256 "$bitstream" | awk '{print $1}')"
printf '%s\n' \
    "project=$PROJECT_NAME" \
    "part=$PART_NUMBER" \
    "top=top" \
    "source_sha256=$source_hash_after" \
    "synth_frequency_mhz=$SYNTH_FREQUENCY" \
    "place_option=$PLACE_OPTION" \
    "route_option=$ROUTE_OPTION" \
    "bitstream=impl/pnr/$PROJECT_NAME.fs" \
    "bitstream_sha256=$bitstream_hash" \
    > "$PROJECT_DIR/BUILD_MANIFEST.txt"

echo "Built: $bitstream"
echo "Bitstream SHA-256: $bitstream_hash"
echo "Production source SHA-256: $source_hash_after"
