#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PORT="${PORT:-8893}"
PYTHON_BIN="${BIT_NUT_PYTHON:-/usr/bin/python3}"
echo "BIT NUT RUSH: http://127.0.0.1:${PORT}/sim/"
cd "$ROOT"
"$PYTHON_BIN" -m http.server "$PORT"
