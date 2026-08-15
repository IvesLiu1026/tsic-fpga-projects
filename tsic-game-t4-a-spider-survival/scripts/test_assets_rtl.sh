#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
BUILD="$ROOT/build/tests"
IVERILOG_BIN="${SPIDER_SURVIVAL_IVERILOG:-$(command -v iverilog || true)}"
VVP_BIN="${SPIDER_SURVIVAL_VVP:-$(command -v vvp || true)}"

if [[ -z "$IVERILOG_BIN" || -z "$VVP_BIN" ]]; then
    echo "iverilog and vvp are required" >&2
    exit 1
fi

mkdir -p "$BUILD"
cd "$ROOT"
"$IVERILOG_BIN" -g2012 -s sprite_rom_tb \
    -o "$BUILD/sprite_rom_tb" \
    tests/sprite_rom_tb.v src/video/spider_sprite_rom.v
"$VVP_BIN" "$BUILD/sprite_rom_tb"

