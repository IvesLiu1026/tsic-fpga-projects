#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PORT="${1:-8878}"
echo "Runeway simulator: http://127.0.0.1:${PORT}/sim/"
cd "$ROOT"
/usr/bin/python3 -m http.server "$PORT" --bind 127.0.0.1
