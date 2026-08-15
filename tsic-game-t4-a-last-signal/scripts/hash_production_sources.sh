#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"

files=(
    last_signal.gprj
    build-fpga.sh
    tools/report_summary.py
    src/last_signal.cst
    src/last_signal.sdc
)

while IFS= read -r file; do
    files+=("$file")
done < <(
    find src -type f \( -name '*.v' -o -name '*.vh' \) \
        ! -name 'square8x8_behav.v' \
        ! -name 'last_signal_square8x8_behav.v' \
        ! -name '*_tb.v' \
        | sort
)

printf '%s\0' "${files[@]}" \
    | sort -z \
    | xargs -0 shasum -a 256 \
    | shasum -a 256
