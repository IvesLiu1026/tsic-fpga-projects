#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"

files=(
    spider_survival.gprj
    build-fpga.sh
    scripts/hash_production_sources.sh
    tools/report_summary.py
    src/assets/character_4bpp.mem
    src/assets/object_4bpp.mem
)

while IFS= read -r relative_path; do
    files+=("$relative_path")
done < <(
    sed -n 's@.*<File path="\([^"]*\)" type="file\.[^"]*" enable="1"/>.*@\1@p' \
        spider_survival.gprj
)

for relative_path in "${files[@]}"; do
    case "$relative_path" in
        /*|*..*)
            echo "ERROR: unsafe production source path: $relative_path" >&2
            exit 2
            ;;
    esac
    if [ ! -f "$relative_path" ] || [ -L "$relative_path" ]; then
        echo "ERROR: production source is missing, non-regular, or a symlink: $relative_path" >&2
        exit 2
    fi
done

printf '%s\0' "${files[@]}" \
    | LC_ALL=C sort -zu \
    | xargs -0 shasum -a 256 \
    | shasum -a 256 \
    | awk '{print $1}'
