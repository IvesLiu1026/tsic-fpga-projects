#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
OUT="$ROOT/build/test"
mkdir -p "$OUT"

iverilog -g2012 -Wall -DTETRIS_SIM -I"$ROOT/src" -s tetris_core_tb \
    -o "$OUT/tetris_core_tb" \
    "$ROOT/tests/tetris_core_tb.v" \
    "$ROOT/src/game/tetris_board_ram.v" \
    "$ROOT/src/game/tetris_core.v"
vvp "$OUT/tetris_core_tb"

GOWIN_PRIM_SIM="${GOWIN_PRIM_SIM:-$HOME/Applications/GowinIDE.app/Contents/Resources/Gowin_EDA/IDE/simlib/gw1n/prim_sim.v}"
if [[ -f "$GOWIN_PRIM_SIM" ]]; then
    iverilog -g2012 -Wall -s tetris_board_ram_primitive_tb \
        -o "$OUT/tetris_board_ram_primitive_tb" \
        "$ROOT/tests/tetris_board_ram_primitive_tb.v" \
        "$ROOT/src/game/tetris_board_ram.v" \
        "$GOWIN_PRIM_SIM"
    vvp "$OUT/tetris_board_ram_primitive_tb"
fi

iverilog -g2012 -Wall -I"$ROOT/src" -s input_mapper_tb \
    -o "$OUT/input_mapper_tb" \
    "$ROOT/tests/input_mapper_tb.v" \
    "$ROOT/src/game/input_mapper.v"
vvp "$OUT/input_mapper_tb"

iverilog -g2012 -Wall -I"$ROOT/src" -s frame_debounce5_tb \
    -o "$OUT/frame_debounce5_tb" \
    "$ROOT/tests/frame_debounce5_tb.v" \
    "$ROOT/src/common/frame_debounce5.v"
vvp "$OUT/frame_debounce5_tb"

iverilog -g2012 -Wall -I"$ROOT/src" -s tetris_video \
    -o "$OUT/tetris_video_syntax" \
    "$ROOT/src/common/font5x7_rom.v" \
    "$ROOT/src/video/tetris_video.v"
printf '%s\n' 'PASS: renderer compiles without inferred simulation errors'

NODE_BIN="${NODE_BIN:-}"
if [[ -z "$NODE_BIN" ]] && command -v node >/dev/null 2>&1; then
    NODE_BIN="$(command -v node)"
elif [[ -z "$NODE_BIN" ]] && [[ -x "$HOME/.cache/codex-runtimes/codex-primary-runtime/dependencies/node/bin/node" ]]; then
    NODE_BIN="$HOME/.cache/codex-runtimes/codex-primary-runtime/dependencies/node/bin/node"
fi
if [[ -n "$NODE_BIN" ]]; then
    "$NODE_BIN" --check "$ROOT/sim/tetris-engine.js"
    "$NODE_BIN" --check "$ROOT/sim/game.js"
    "$NODE_BIN" "$ROOT/tests/browser_engine_test.js"
    printf '%s\n' 'PASS: browser simulator JavaScript syntax'
fi

printf '%s\n' 'PASS: all RTL tests'
