#!/usr/bin/env bash
set -euo pipefail

project_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
build_dir="$project_dir/build/rtl-play-fast"
mkdir -p "$build_dir"

verilator_bin="${SPIDER_SURVIVAL_VERILATOR:-$(command -v verilator || true)}"
sdl_config_bin="${SPIDER_SURVIVAL_SDL2_CONFIG:-$(command -v sdl2-config || true)}"
if [[ -z "$verilator_bin" || -z "$sdl_config_bin" ]]; then
  echo "ERROR: verilator and sdl2-config are required" >&2
  exit 1
fi

"$verilator_bin" --cc --exe --build -Wno-fatal \
  -Wno-WIDTHEXPAND -Wno-WIDTHTRUNC \
  --top-module spider_fast_sim_top \
  --Mdir "$build_dir/obj_dir" \
  -I"$project_dir/src/game" \
  -CFLAGS "$("$sdl_config_bin" --cflags) -std=c++17 -O2" \
  -LDFLAGS "$("$sdl_config_bin" --libs)" \
  "$project_dir/src/game/spider_survival_spawn_pattern.v" \
  "$project_dir/src/game/spider_survival_state.v" \
  "$project_dir/src/video/spider_sprite_rom.v" \
  "$project_dir/src/video/spider_renderer.v" \
  "$project_dir/rtl-sim/spider_fast_sim_top.v" \
  "$project_dir/rtl-sim/spider_survival_sdl.cpp"

printf '%s\n' "$build_dir/obj_dir/Vspider_fast_sim_top"
