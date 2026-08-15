#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
BINARY="$ROOT/build/rtl-play-full-spec/obj_dir/Vbit_nut_full_spec_sim_top"

if [[ ! -x "$BINARY" ]]; then
    "$ROOT/build-rtl-play-full-spec.sh"
fi

cd "$ROOT"
exec "$BINARY" "$@"
