#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
BINARY="$ROOT/build/rtl-play-full-spec/obj_dir/Vlast_signal_full_spec_sim_top"

if [[ ! -x "$BINARY" ]]; then
    "$ROOT/scripts/build_rtl_play_full_spec.sh"
fi

cd "$ROOT"
exec "$BINARY" "$@"
