#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
BINARY="$ROOT/build/rtl-play/obj_dir/Vbit_nut_fast_sim_top"
if [[ ! -x "$BINARY" ]]; then
    "$ROOT/build-rtl-play.sh"
fi
cd "$ROOT"
exec "$BINARY" "$@"
