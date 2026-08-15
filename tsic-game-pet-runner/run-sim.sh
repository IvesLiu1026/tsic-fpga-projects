#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
PORT="${1:-8890}"
echo "Pet Run: http://127.0.0.1:${PORT}/tsic-game-pet-runner/sim/"
cd "$ROOT"
/usr/bin/python3 -m http.server "$PORT" --bind 127.0.0.1
