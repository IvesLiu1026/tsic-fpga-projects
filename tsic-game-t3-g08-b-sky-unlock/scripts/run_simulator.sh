#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
PORT="${1:-8878}"

cd "$PROJECT_DIR"
echo "Open http://127.0.0.1:$PORT/sim/"
exec python3 -m http.server "$PORT" --bind 127.0.0.1
