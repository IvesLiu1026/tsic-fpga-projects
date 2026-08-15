#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
BINARY="$PROJECT_DIR/build/rtl-board/obj_dir/Vdino_full_spec_sim_top"

NEEDS_BUILD=0
if [[ ! -x "$BINARY" ]]; then
	NEEDS_BUILD=1
elif [[ "$SCRIPT_DIR/build_rtl_board_sim.sh" -nt "$BINARY" ]]; then
	NEEDS_BUILD=1
elif [[ -n "$(find \
	"$PROJECT_DIR/rtl-sim" \
	"$PROJECT_DIR/src" \
	-type f \( -name '*.v' -o -name '*.vh' -o -name '*.cpp' \) \
	-newer "$BINARY" -print -quit)" ]]; then
	NEEDS_BUILD=1
fi

if [[ "$NEEDS_BUILD" -eq 1 ]]; then
	"$SCRIPT_DIR/build_rtl_board_sim.sh"
fi

cd "$PROJECT_DIR"
exec "$BINARY" "$@"
