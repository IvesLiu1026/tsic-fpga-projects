#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
printf '%s\n' 'TSIC Tetris simulator: http://127.0.0.1:8080'
/usr/bin/python3 -m http.server 8080 --bind 127.0.0.1 --directory "$ROOT/sim"
