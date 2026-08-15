#!/usr/bin/env bash
set -euo pipefail

project_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
out_dir="$project_dir/art/rtl-preview"
sim="$project_dir/build/rtl-frame-dump.out"
mkdir -p "$out_dir" "$project_dir/build"

cd "$project_dir"
iverilog -g2012 -Wall -s rtl_frame_dump_tb -o "$sim" \
  src/video/spider_sprite_rom.v src/video/spider_renderer.v tests/rtl_frame_dump_tb.v

names=(title peter spider hit result)
for scene in 0 1 2 3 4; do
  name="${names[$scene]}"
  ppm="$out_dir/$name.ppm"
  vvp "$sim" +SCENE="$scene" +OUT="$ppm"
  size="$(wc -c < "$ppm" | tr -d ' ')"
  if [[ "$size" != 921615 ]]; then
    printf 'FAIL: %s size=%s expected=921615\n' "$ppm" "$size" >&2
    exit 1
  fi
  if command -v magick >/dev/null 2>&1; then magick "$ppm" "$out_dir/$name.png"; fi
done

hash_count="$(shasum -a 256 "$out_dir"/{title,peter,spider,hit,result}.ppm | awk '{print $1}' | sort -u | wc -l | tr -d ' ')"
if [[ "$hash_count" != 5 ]]; then
  printf 'FAIL: deterministic scenes are not all distinct\n' >&2
  exit 1
fi
shasum -a 256 "$out_dir"/{title,peter,spider,hit,result}.ppm
printf 'PASS: five distinct production RTL frames in %s\n' "$out_dir"
