#!/usr/bin/env bash
set -euo pipefail

if [ "$#" -ne 1 ] || [ "$1" != "--confirm-flash" ]; then
    echo "REFUSED: Flash is non-volatile and requires the literal flag --confirm-flash" >&2
    echo "Usage: ./program-flash.sh --confirm-flash" >&2
    exit 2
fi

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
LAB_ROOT="$(cd "$ROOT/.." && pwd)"
BITSTREAM="$ROOT/build/gowin_spider_survival/impl/pnr/spider_survival.fs"
SOURCE_MANIFEST="$ROOT/build/gowin_spider_survival/SOURCE_MANIFEST.sha256"
BUILD_MANIFEST="$ROOT/build/gowin_spider_survival/BUILD_MANIFEST.txt"
UPLOAD_TOOL="$LAB_ROOT/tools/tsic-gowin-upload.sh"

if [ ! -f "$BITSTREAM" ] || [ -L "$BITSTREAM" ] || [ ! -s "$BITSTREAM" ]; then
    echo "ERROR: exact Flash bitstream is missing, empty, non-regular, or a symlink:" >&2
    echo "  $BITSTREAM" >&2
    echo "Run ./build-fpga.sh first." >&2
    exit 2
fi

"$ROOT/scripts/verify_build_manifest.sh"
IFS= read -r source_hash < "$SOURCE_MANIFEST"

if [ ! -x "$UPLOAD_TOOL" ] || [ -L "$UPLOAD_TOOL" ]; then
    echo "ERROR: root official Gowin upload tool is unavailable: $UPLOAD_TOOL" >&2
    exit 2
fi

bitstream_hash="$(shasum -a 256 "$BITSTREAM" | awk '{print $1}')"
echo "Programming target: Tang Nano 4K embedded Flash (official Gowin run 6)"
echo "Bitstream: $BITSTREAM"
echo "Bitstream SHA-256: $bitstream_hash"
echo "Production source SHA-256: $source_hash"
echo "Flash confirmation accepted: --confirm-flash"

exec "$UPLOAD_TOOL" --flash "$BITSTREAM"
