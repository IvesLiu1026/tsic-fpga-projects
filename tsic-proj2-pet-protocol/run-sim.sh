#!/usr/bin/env bash
set -euo pipefail

PROJECT_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PORT="${1:-8877}"

echo "TSIC Project: http://127.0.0.1:$PORT/sim/"
exec python3 -m http.server "$PORT" --bind 127.0.0.1 --directory "$PROJECT_ROOT"
