#!/usr/bin/env bash
set -euo pipefail

BOARD_LOCK="/tmp/tsic2026-board.lock"
FFPLAY="/opt/homebrew/bin/ffplay"

if [[ ! -f "$BOARD_LOCK" ]] ||
	! grep -qx 'project=tsic-game-t1a-coin-rush' "$BOARD_LOCK"; then
	echo "T1-A does not hold the shared-board lock; refusing to open capture." >&2
	exit 1
fi

if [[ ! -x "$FFPLAY" ]]; then
	echo "ffplay not found: $FFPLAY" >&2
	exit 1
fi

exec "$FFPLAY" \
	-hide_banner -loglevel warning \
	-fflags nobuffer -flags low_delay -framedrop \
	-window_title "T1-A COIN RUSH - PHYSICAL BUTTONS" \
	-x 960 -y 720 \
	-f avfoundation -pixel_format nv12 -framerate 60.00024 \
	-video_size 640x480 -i "USB Video:none" -an
