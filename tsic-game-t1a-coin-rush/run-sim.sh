#!/usr/bin/env bash
set -euo pipefail

PROJECT_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PORT="${T1A_SIM_PORT:-8894}"

echo "T1-A Coin Rush simulator: http://127.0.0.1:$PORT/sim/"
cd "$PROJECT_ROOT"
python3 -m http.server "$PORT" --bind 127.0.0.1
