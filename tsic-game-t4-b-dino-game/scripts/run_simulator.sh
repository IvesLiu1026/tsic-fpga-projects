#!/usr/bin/env bash
set -euo pipefail

script_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
project_dir="$(cd "${script_dir}/.." && pwd)"
port="${1:-8000}"

if [[ ! "${port}" =~ ^[0-9]+$ ]] || (( port < 1 || port > 65535 )); then
  echo "Usage: $0 [port 1-65535]" >&2
  exit 2
fi

echo "Dino Game Browser mirror: http://127.0.0.1:${port}/sim/"
echo "Press Ctrl-C to stop."
exec python3 -m http.server "${port}" --bind 127.0.0.1 --directory "${project_dir}"
