#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
ROOT_DIR="$(cd "$PROJECT_DIR/.." && pwd)"

source "$ROOT_DIR/tools/gowin-env.sh"

GW_SH="$GOWIN_HOME/IDE/bin/gw_sh"
if [[ ! -x "$GW_SH" ]]; then
	echo "Gowin command-line tool not found: $GW_SH" >&2
	exit 1
fi

export DYLD_LIBRARY_PATH="$GOWIN_HOME/IDE/lib:${DYLD_LIBRARY_PATH:-}"
export DYLD_FRAMEWORK_PATH="$GOWIN_HOME/IDE/lib:${DYLD_FRAMEWORK_PATH:-}"
cd "$PROJECT_DIR"

printf 'open_project %s\nrun all\nrun close\n' "$PROJECT_DIR/hdmi_coin.gprj" |
	"$GW_SH"

if [[ ! -f "$PROJECT_DIR/impl/pnr/hdmi_coin.fs" ]]; then
	echo "Gowin finished without creating impl/pnr/hdmi_coin.fs" >&2
	exit 1
fi

# Gowin bundles its own libcrypto under IDE/lib.  Those DYLD variables are
# required by gw_sh on macOS, but must not leak into Homebrew Node afterward.
env -u DYLD_LIBRARY_PATH -u DYLD_FRAMEWORK_PATH \
	node "$SCRIPT_DIR/check_gowin_reports.cjs"
echo "PASS: Gowin generated and verified impl/pnr/hdmi_coin.fs"
