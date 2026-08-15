#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
BINARY="$ROOT/build/rtl-play/obj_dir/Vlast_signal_fast_sim_top"

if [[ ! -x "$BINARY" ]]; then
    "$ROOT/scripts/build_rtl_play.sh"
fi

cd "$ROOT"
exec "$BINARY" "$@"
