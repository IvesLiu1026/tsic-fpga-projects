#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
OUT_DIR="$ROOT/art/rtl-preview"
SIM_BIN="${TMPDIR:-/tmp}/tsic-theme-preview"

mkdir -p "$OUT_DIR"
cd "$ROOT"

iverilog -g2012 -Isrc -Isrc/hdmi -s theme_preview_tb -o "$SIM_BIN" \
	tests/theme_preview_tb.v \
	src/game/*.v \
	src/overlay/bg_layer.v \
	src/overlay/obj_layer.v \
	src/overlay/theme_overlay.v \
	src/common/*.v

render_screen() {
	name=$1
	state=$2
	sector=$3
	event=${4:-0}
	vvp "$SIM_BIN" "+STATE=$state" "+SECTOR=$sector" "+EVENT=$event" "+OUT=$OUT_DIR/$name.ppm"
	sips -s format png "$OUT_DIR/$name.ppm" --out "$OUT_DIR/$name.png" >/dev/null
}

render_screen title 0 1
render_screen stage-clear 2 1
render_screen gameplay 1 4
render_screen collision-plus 1 2 1
render_screen collision-damage 1 2 2
render_screen collision-time 1 2 3
render_screen collision-energy 1 2 4

printf 'Rendered RTL previews in %s\n' "$OUT_DIR"
