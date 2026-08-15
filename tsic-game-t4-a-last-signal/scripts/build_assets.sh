#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
PYTHON_BIN="${LAST_SIGNAL_PYTHON:-$(command -v python3 || true)}"

if [[ -z "$PYTHON_BIN" ]] || ! "$PYTHON_BIN" -c 'import PIL' >/dev/null 2>&1; then
    echo "Pillow is required; set LAST_SIGNAL_PYTHON to a Python with PIL" >&2
    exit 1
fi

exec "$PYTHON_BIN" "$ROOT/tools/build_sprite_atlases.py" "$@"
