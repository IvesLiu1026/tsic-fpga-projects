#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SOURCE="$ROOT/tools/usb_capture_viewer.cpp"
BINARY="$ROOT/build/usb_capture_viewer"

if [[ -n "${TSIC_FFMPEG_PATH:-}" && -x "$TSIC_FFMPEG_PATH" ]]; then
    FFMPEG="$TSIC_FFMPEG_PATH"
elif command -v ffmpeg >/dev/null 2>&1; then
    FFMPEG="$(command -v ffmpeg)"
elif [[ -x /opt/homebrew/bin/ffmpeg ]]; then
    FFMPEG="/opt/homebrew/bin/ffmpeg"
elif [[ -x /usr/local/bin/ffmpeg ]]; then
    FFMPEG="/usr/local/bin/ffmpeg"
else
    echo "error: ffmpeg was not found; install it with 'brew install ffmpeg'" >&2
    exit 1
fi

if [[ -n "${TSIC_SDL_CONFIG:-}" && -x "$TSIC_SDL_CONFIG" ]]; then
    SDL_CONFIG="$TSIC_SDL_CONFIG"
elif command -v sdl2-config >/dev/null 2>&1; then
    SDL_CONFIG="$(command -v sdl2-config)"
elif [[ -x /opt/homebrew/bin/sdl2-config ]]; then
    SDL_CONFIG="/opt/homebrew/bin/sdl2-config"
elif [[ -x /usr/local/bin/sdl2-config ]]; then
    SDL_CONFIG="/usr/local/bin/sdl2-config"
else
    echo "error: sdl2-config was not found; install it with 'brew install sdl2'" >&2
    exit 1
fi

if [[ ! -x "$BINARY" || "$SOURCE" -nt "$BINARY" ]]; then
    mkdir -p "$ROOT/build"
    /usr/bin/clang++ \
        -std=c++17 -O2 -Wall -Wextra -Wpedantic \
        $("$SDL_CONFIG" --cflags) \
        "$SOURCE" \
        $("$SDL_CONFIG" --libs) \
        -o "$BINARY"
fi

export TSIC_FFMPEG_PATH="$FFMPEG"
exec "$BINARY"
