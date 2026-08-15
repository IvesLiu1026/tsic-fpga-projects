#!/usr/bin/env bash
set -euo pipefail

repo_dir="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
tmp_dir="$(mktemp -d "${TMPDIR:-/tmp}/coin-rush-rtl.XXXXXX")"
trap 'rm -rf -- "$tmp_dir"' EXIT

iverilog -g2012 -Wall \
	-I "$repo_dir/src" \
	-s game_ctrl_tb \
	-o "$tmp_dir/game_ctrl_tb.vvp" \
	"$repo_dir/tests/game_ctrl_tb.v" \
	"$repo_dir/src/common/bin2bcd.v" \
	"$repo_dir/src/common/fifo.v" \
	"$repo_dir/src/common/lfsr32.v" \
	"$repo_dir/src/game/spawn_queue.v" \
	"$repo_dir/src/game/spawn_postprocess.v" \
	"$repo_dir/src/game/game_ctrl.v"
vvp "$tmp_dir/game_ctrl_tb.vvp"

iverilog -g2012 -Wall \
	-I "$repo_dir/src" \
	-s spawn_queue_tb \
	-o "$tmp_dir/spawn_queue_tb.vvp" \
	"$repo_dir/tests/spawn_queue_tb.v" \
	"$repo_dir/src/common/fifo.v" \
	"$repo_dir/src/common/lfsr32.v" \
	"$repo_dir/src/game/spawn_queue.v"
vvp "$tmp_dir/spawn_queue_tb.vvp"

echo "All RTL tests passed."
