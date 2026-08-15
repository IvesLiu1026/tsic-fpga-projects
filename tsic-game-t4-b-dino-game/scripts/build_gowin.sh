#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd -- "$SCRIPT_DIR/.." && pwd)"
LAB_ROOT="$(cd -- "$PROJECT_ROOT/.." && pwd)"

# shellcheck disable=SC1091
source "$LAB_ROOT/tools/gowin-env.sh"

MODE="${1:-build}"
BUILD_ROOT="$PROJECT_ROOT/build/macos"
PROJECT_NAME="dino_game"
PART_NUMBER="GW1NSR-LV4CQN48PC6/I5"
SYNTH_FREQUENCY="${DINO_SYNTH_FREQUENCY:-30}"
PLACE_OPTION="${DINO_PLACE_OPTION:-2}"
ROUTE_OPTION="${DINO_ROUTE_OPTION:-2}"
STRICT_SAFETY="${DINO_STRICT_SAFETY:-0}"
CANDIDATE="${DINO_CANDIDATE:-}"

if [[ -n "$CANDIDATE" && ! "$CANDIDATE" =~ ^[A-Za-z0-9][A-Za-z0-9._-]*$ ]]; then
	printf 'DINO_CANDIDATE may contain only letters, digits, dot, underscore, and dash\n' >&2
	exit 2
fi
if [[ -n "$CANDIDATE" ]]; then
	OUTPUT_ROOT="$BUILD_ROOT/candidates/$CANDIDATE"
else
	OUTPUT_ROOT="$BUILD_ROOT"
fi
PROJECT_DIR="$OUTPUT_ROOT/dino_game"
STAGE_DIR="$OUTPUT_ROOT/dino_game-stage"
REPORT_SUMMARY="$OUTPUT_ROOT/report-summary.txt"

usage() {
	printf '%s\n' \
		"Usage: $0 [build|check]" \
		"" \
		"  build  stage current RTL, run official Gowin synthesis/P&R, then check" \
		"  check  re-check the existing macOS Gowin reports and bitstream" \
		"" \
		"Optional environment variables:" \
		"  DINO_SYNTH_FREQUENCY=30  synthesis target in MHz" \
		"  DINO_PLACE_OPTION=2       Gowin place option (0, 1, or 2)" \
		"  DINO_ROUTE_OPTION=2       Gowin route option (0, 1, or 2)" \
		"  DINO_CANDIDATE=p1-r2      isolate output under build/macos/candidates/" \
		"  DINO_STRICT_SAFETY=1      turn recommended safety misses into failures"
}

case "$MODE" in
	build|check) ;;
	-h|--help|help)
		usage
		exit 0
		;;
	*)
		usage >&2
		exit 2
		;;
esac

case "$PLACE_OPTION" in
	0|1|2) ;;
	*)
		printf 'DINO_PLACE_OPTION must be 0, 1, or 2 (got %s)\n' "$PLACE_OPTION" >&2
		exit 2
		;;
esac

case "$ROUTE_OPTION" in
	0|1|2) ;;
	*)
		printf 'DINO_ROUTE_OPTION must be 0, 1, or 2 (got %s)\n' "$ROUTE_OPTION" >&2
		exit 2
		;;
esac

case "$STRICT_SAFETY" in
	0|1) ;;
	*)
		printf 'DINO_STRICT_SAFETY must be 0 or 1 (got %s)\n' "$STRICT_SAFETY" >&2
		exit 2
		;;
esac

if [[ "$PROJECT_DIR" != "$OUTPUT_ROOT/dino_game" ]]; then
	printf 'Refusing unexpected Gowin build directory: %s\n' "$PROJECT_DIR" >&2
	exit 2
fi
if [[ "$STAGE_DIR" != "$OUTPUT_ROOT/dino_game-stage" ]]; then
	printf 'Refusing unexpected staged-source directory: %s\n' "$STAGE_DIR" >&2
	exit 2
fi

CHECK_ARGS=(
	"$PROJECT_DIR"
	--project-root "$PROJECT_ROOT"
	--stage-root "$STAGE_DIR"
)
if [[ "$STRICT_SAFETY" == "1" ]]; then
	CHECK_ARGS+=(--strict-safety)
fi

run_check() {
	mkdir -p "$OUTPUT_ROOT"
	python3 "$PROJECT_ROOT/tools/report_summary.py" "${CHECK_ARGS[@]}" 2>&1 | tee "$REPORT_SUMMARY"
}

if [[ "$MODE" == "check" ]]; then
	"$PROJECT_ROOT/scripts/build_assets.sh" --check
	run_check
	exit 0
fi

GW_SH="${GOWIN_HOME:-}/IDE/bin/gw_sh"
if [[ ! -x "$GW_SH" ]]; then
	printf 'Gowin command-line tool not found: %s\n' "$GW_SH" >&2
	exit 1
fi

export DYLD_LIBRARY_PATH="$GOWIN_HOME/IDE/lib:$GOWIN_HOME/Programmer/bin:${DYLD_LIBRARY_PATH:-}"
export DYLD_FRAMEWORK_PATH="$GOWIN_HOME/IDE/lib:${DYLD_FRAMEWORK_PATH:-}"

# The generated asset files must already match their reproducible source pipeline.
"$PROJECT_ROOT/scripts/build_assets.sh" --check

# Keep the macOS build isolated from the checked-in Windows project and outputs.
rm -rf -- "$PROJECT_DIR" "$STAGE_DIR"
mkdir -p "$PROJECT_DIR" "$STAGE_DIR/src"
cp -R "$PROJECT_ROOT/src/." "$STAGE_DIR/src/"

ASSET_MANIFEST="$PROJECT_DIR/asset-manifest.tsv"
SOURCE_MANIFEST="$PROJECT_DIR/source-manifest.tsv"
TCL_SCRIPT="$PROJECT_DIR/build.gw.tcl"

# Convert every project-relative ROM initializer in disposable RTL to an
# absolute runtime-asset path. Gowin otherwise resolves $readmemh paths
# inconsistently when its working directory changes.
export DINO_ASSET_ROOT="$PROJECT_ROOT/src/assets"
while IFS= read -r staged_verilog; do
	perl -0pi -e 's{"src/assets/([^"/]+\.mem)"}{"$ENV{DINO_ASSET_ROOT}/$1"}g' "$staged_verilog"
done < <(find "$STAGE_DIR/src" -type f -name '*.v' | sort)

# Every production ROM instance supplies INIT_FILE. Keep the staging-only
# module default empty so Gowin prints every explicit asset binding, including
# the skin file that would otherwise be omitted when equal to rom.v's default.
perl -0pi -e 's{parameter INIT_FILE = "[^"]*"}{parameter INIT_FILE = ""}' \
	"$STAGE_DIR/src/common/rom.v"

if rg -n '"src/assets/[^"[:space:]]+\.mem"' "$STAGE_DIR/src" -g '*.v'; then
	printf 'Relative .mem reference remains in staged RTL\n' >&2
	exit 1
fi

: > "$ASSET_MANIFEST"
while IFS= read -r relative_asset; do
	absolute_asset="$PROJECT_ROOT/$relative_asset"
	case "$absolute_asset" in
		"$PROJECT_ROOT"/src/assets/*.mem) ;;
		*)
			printf 'Refusing unexpected asset path: %s\n' "$absolute_asset" >&2
			exit 2
			;;
	esac
	if [[ ! -s "$absolute_asset" ]]; then
		printf 'Referenced asset is missing or empty: %s\n' "$absolute_asset" >&2
		exit 1
	fi
	asset_hash="$(shasum -a 256 "$absolute_asset" | awk '{print $1}')"
	printf '%s\t%s\n' "$asset_hash" "$absolute_asset" >> "$ASSET_MANIFEST"
done < <(
	rg -o --no-filename 'src/assets/[A-Za-z0-9_.-]+\.mem' \
		"$PROJECT_ROOT/src" -g '*.v' | sort -u
)

if [[ ! -s "$ASSET_MANIFEST" ]]; then
	printf 'No runtime .mem references were found in production RTL\n' >&2
	exit 1
fi

: > "$SOURCE_MANIFEST"
while IFS= read -r staged_source; do
	source_hash="$(shasum -a 256 "$staged_source" | awk '{print $1}')"
	printf '%s\t%s\n' "$source_hash" "${staged_source#"$STAGE_DIR"/}" >> "$SOURCE_MANIFEST"
done < <(
	find "$STAGE_DIR/src" -type f \
		\( -name '*.v' -o -name '*.vh' -o -name '*.cst' -o -name '*.sdc' \) | sort
)

ADD_FILES=()
while IFS= read -r source_file; do
	ADD_FILES+=("$source_file")
done < <(
	find "$STAGE_DIR/src" -type f \( -name '*.v' -o -name '*.vh' \) \
		! -name '*_tb.v' | sort
)

{
	printf 'create_project -name %s -dir "%s" -pn "%s" -force\n' \
		"$PROJECT_NAME" "$PROJECT_DIR" "$PART_NUMBER"
	printf 'set_device -name GW1NSR-4C "%s"\n' "$PART_NUMBER"
	for source_file in "${ADD_FILES[@]}"; do
		printf 'add_file "%s"\n' "$source_file"
	done
	printf 'add_file "%s"\n' "$STAGE_DIR/src/hdmi_coin.cst"
	printf 'add_file "%s"\n' "$STAGE_DIR/src/hdmi_coin.sdc"
	printf 'set_option -output_base_name %s\n' "$PROJECT_NAME"
	printf 'set_option -top_module top\n'
	printf 'set_option -verilog_std v2001\n'
	printf 'set_option -frequency %s\n' "$SYNTH_FREQUENCY"
	printf 'set_option -place_option %s\n' "$PLACE_OPTION"
	printf 'set_option -route_option %s\n' "$ROUTE_OPTION"
	printf 'set_option -correct_hold_violation 0\n'
	printf 'run all\n'
	printf 'run close\n'
} > "$TCL_SCRIPT"

(
	cd "$PROJECT_DIR"
	"$GW_SH" < "$TCL_SCRIPT"
)

BITSTREAM="$PROJECT_DIR/impl/pnr/$PROJECT_NAME.fs"
if [[ ! -s "$BITSTREAM" ]]; then
	printf 'Gowin finished without a non-empty bitstream: %s\n' "$BITSTREAM" >&2
	exit 1
fi

run_check
printf 'Built macOS bitstream (not programmed): %s\n' "$BITSTREAM"
printf 'Official reports: %s/impl/gwsynthesis and %s/impl/pnr\n' "$PROJECT_DIR" "$PROJECT_DIR"
