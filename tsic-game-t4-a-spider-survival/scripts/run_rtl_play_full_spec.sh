#!/usr/bin/env bash
set -euo pipefail
project_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
binary="$project_dir/build/rtl-play-full-spec/obj_dir/Vspider_full_spec_sim_top"
"$project_dir/scripts/build_rtl_play_full_spec.sh" >/dev/null
cd "$project_dir"
exec "$binary" "$@"
