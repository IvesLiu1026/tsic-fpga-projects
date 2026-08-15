#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

# shellcheck disable=SC1091
source "$ROOT/tools/gowin-env.sh"
export DYLD_LIBRARY_PATH="$GOWIN_HOME/IDE/lib:$GOWIN_HOME/Programmer/bin:${DYLD_LIBRARY_PATH:-}"
export DYLD_FRAMEWORK_PATH="$GOWIN_HOME/IDE/lib:${DYLD_FRAMEWORK_PATH:-}"

usage() {
    cat <<'EOF'
Usage: tools/tsic-gowin-upload.sh <bitstream.fs>
       tools/tsic-gowin-upload.sh --flash <bitstream.fs>

Uploads a Gowin .fs bitstream to GW1NSR-4C with official programmer_cli.
Default: SRAM (run 2). --flash: embedded Flash erase/program/verify (run 6).
EOF
}

run_mode="2"
if [ "${1:-}" = "--flash" ]; then
    run_mode="6"
    shift
fi

bitstream="${1:-}"
if [ -z "$bitstream" ] || [ ! -f "$bitstream" ]; then
    usage
    exit 2
fi

if ! command -v programmer_cli >/dev/null 2>&1; then
    echo "Missing tool: programmer_cli"
    exit 1
fi

programmer_cli --device GW1NSR-4C --run "$run_mode" --fsFile "$bitstream"
