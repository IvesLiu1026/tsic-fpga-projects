#!/usr/bin/env bash
set -euo pipefail
project_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
binary="$project_dir/build/rtl-play-fast/obj_dir/Vspider_fast_sim_top"
"$project_dir/scripts/build_rtl_play.sh" >/dev/null
cd "$project_dir"
exec "$binary" "$@"
