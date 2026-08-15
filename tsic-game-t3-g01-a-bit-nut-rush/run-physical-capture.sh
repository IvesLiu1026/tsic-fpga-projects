#!/usr/bin/env bash
set -euo pipefail

BOARD_LOCK="/tmp/tsic2026-board.lock"
FFPLAY="/opt/homebrew/bin/ffplay"
PROJECT_PREFIX="project=tsic-game-t3-g01-a-bit-nut-rush "

if [[ ! -f "$BOARD_LOCK" ]]; then
    echo "T3-A does not hold the shared-board lock; refusing to open capture." >&2
    exit 1
fi

owner_line="$(sed -n '1p' "$BOARD_LOCK")"
if [[ "$owner_line" != "$PROJECT_PREFIX"* ]]; then
    echo "The shared-board lock belongs to another project; refusing capture." >&2
    sed -n '1,4p' "$BOARD_LOCK" >&2
    exit 1
fi

if [[ ! -x "$FFPLAY" ]]; then
    echo "ffplay not found: $FFPLAY" >&2
    exit 1
fi

cleanup_board_lock() {
    if [[ -f "$BOARD_LOCK" ]] &&
        [[ "$(sed -n '1p' "$BOARD_LOCK")" == "$owner_line" ]]; then
        rm -f "$BOARD_LOCK"
    fi
}
trap cleanup_board_lock EXIT INT TERM

"$FFPLAY" \
    -hide_banner -loglevel warning \
    -fflags nobuffer -flags low_delay -framedrop \
    -window_title "T3-A PHYSICAL HDMI - USE BOARD BUTTONS (SPACE PAUSES VIEW)" \
    -x 960 -y 720 \
    -f avfoundation -pixel_format nv12 -framerate 60.00024 \
    -video_size 640x480 -i "USB Video:none" -an
