#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
PYTHON_BIN="${SPIDER_SURVIVAL_PYTHON:-python3}"

if ! "$PYTHON_BIN" -c 'from PIL import Image' >/dev/null 2>&1; then
    echo "Pillow is required; set SPIDER_SURVIVAL_PYTHON to a Python with PIL" >&2
    exit 1
fi

exec "$PYTHON_BIN" "$ROOT/tools/build_sprite_atlases.py" "$@"
