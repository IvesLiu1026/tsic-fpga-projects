#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SOURCE="$ROOT/tools/usb_capture_viewer.cpp"
BINARY="$ROOT/build/usb_capture_viewer"
SDL_CONFIG="/opt/homebrew/bin/sdl2-config"

if [[ ! -x "$BINARY" || "$SOURCE" -nt "$BINARY" ]]; then
    mkdir -p "$ROOT/build"
    /usr/bin/clang++ \
        -std=c++17 -O2 -Wall -Wextra -Wpedantic \
        $("$SDL_CONFIG" --cflags) \
        "$SOURCE" \
        $("$SDL_CONFIG" --libs) \
        -o "$BINARY"
fi

exec "$BINARY"
