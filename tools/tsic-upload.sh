#!/usr/bin/env bash
set -euo pipefail

if [ -f "$HOME/.local/oss-cad-suite/environment" ]; then
    # shellcheck disable=SC1091
    source "$HOME/.local/oss-cad-suite/environment"
fi

usage() {
    cat <<'EOF'
Usage: tools/tsic-upload.sh [--flash] <bitstream.fs>

Uploads a Gowin .fs bitstream to Tang Nano 4K with openFPGALoader.
Default is SRAM upload. Add --flash for non-volatile flash.
EOF
}

mode="-m"
if [ "${1:-}" = "--flash" ]; then
    mode="-f"
    shift
fi

bitstream="${1:-}"
if [ -z "$bitstream" ] || [ ! -f "$bitstream" ]; then
    usage
    exit 2
fi

if ! command -v openFPGALoader >/dev/null 2>&1; then
    echo "Missing tool: openFPGALoader"
    exit 1
fi

openFPGALoader -b tangnano4k "$mode" "$bitstream"
