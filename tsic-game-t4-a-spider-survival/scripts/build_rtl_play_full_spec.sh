#!/usr/bin/env bash
set -euo pipefail

project_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
build_dir="$project_dir/build/rtl-play-full-spec"
mkdir -p "$build_dir"

verilator_bin="${SPIDER_SURVIVAL_VERILATOR:-$(command -v verilator || true)}"
sdl_config_bin="${SPIDER_SURVIVAL_SDL2_CONFIG:-$(command -v sdl2-config || true)}"
if [[ -z "$verilator_bin" || -z "$sdl_config_bin" ]]; then
  echo "ERROR: verilator and sdl2-config are required" >&2
  exit 1
fi

"$verilator_bin" --cc --exe --build -Wno-fatal \
  -Wno-WIDTHEXPAND -Wno-WIDTHTRUNC \
  --top-module spider_full_spec_sim_top \
  --Mdir "$build_dir/obj_dir" \
  -I"$project_dir/src/game" \
  -CFLAGS "$("$sdl_config_bin" --cflags) -std=c++17 -O2 -DSPIDER_FULL_SPEC" \
  -LDFLAGS "$("$sdl_config_bin" --libs)" \
  "$project_dir/src/common/reset_sync.v" \
  "$project_dir/src/common/ff_sync.v" \
  "$project_dir/src/common/debounce3.v" \
  "$project_dir/src/game/spider_survival_spawn_pattern.v" \
  "$project_dir/src/game/spider_survival_state.v" \
  "$project_dir/src/video/video_timing_640x480.v" \
  "$project_dir/src/video/spider_sprite_rom.v" \
  "$project_dir/src/video/spider_renderer.v" \
  "$project_dir/src/video/spider_survival_video_core.v" \
  "$project_dir/rtl-sim/spider_full_spec_sim_top.v" \
  "$project_dir/rtl-sim/spider_survival_sdl.cpp"

printf '%s\n' "$build_dir/obj_dir/Vspider_full_spec_sim_top"
