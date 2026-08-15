#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
BUILD_DIR="$ROOT/build/gowin_spider_survival"
BITSTREAM="$BUILD_DIR/impl/pnr/spider_survival.fs"
SOURCE_MANIFEST="$BUILD_DIR/SOURCE_MANIFEST.sha256"
BUILD_MANIFEST="$BUILD_DIR/BUILD_MANIFEST.txt"

for path in "$BITSTREAM" "$SOURCE_MANIFEST" "$BUILD_MANIFEST"; do
    if [[ ! -f "$path" || -L "$path" || ! -s "$path" ]]; then
        echo "ERROR: required build evidence is missing, empty, non-regular, or a symlink:" >&2
        echo "  $path" >&2
        exit 2
    fi
done

manifest_value() {
    local key="$1"
    local count
    count="$(awk -F= -v key="$key" '$1 == key {count++} END {print count+0}' "$BUILD_MANIFEST")"
    if [[ "$count" -ne 1 ]]; then
        echo "ERROR: BUILD_MANIFEST.txt must contain exactly one $key entry" >&2
        exit 2
    fi
    awk -F= -v key="$key" '$1 == key {sub(/^[^=]*=/, ""); print}' "$BUILD_MANIFEST"
}

[[ "$(manifest_value project)" == "spider_survival" ]] || {
    echo "ERROR: build manifest project mismatch" >&2; exit 2;
}
[[ "$(manifest_value part)" == "GW1NSR-LV4CQN48PC6/I5" ]] || {
    echo "ERROR: build manifest part mismatch" >&2; exit 2;
}
[[ "$(manifest_value top)" == "top" ]] || {
    echo "ERROR: build manifest top mismatch" >&2; exit 2;
}
[[ "$(manifest_value bitstream)" == "impl/pnr/spider_survival.fs" ]] || {
    echo "ERROR: build manifest bitstream path mismatch" >&2; exit 2;
}

if [[ "$(awk 'END {print NR}' "$SOURCE_MANIFEST")" -ne 1 ]]; then
    echo "ERROR: SOURCE_MANIFEST.sha256 must contain exactly one line" >&2
    exit 2
fi
IFS= read -r built_source_hash < "$SOURCE_MANIFEST"
manifest_source_hash="$(manifest_value source_sha256)"
manifest_bitstream_hash="$(manifest_value bitstream_sha256)"
for digest in "$built_source_hash" "$manifest_source_hash" "$manifest_bitstream_hash"; do
    if ! printf '%s\n' "$digest" | grep -Eq '^[0-9a-f]{64}$'; then
        echo "ERROR: build evidence contains an invalid SHA-256" >&2
        exit 2
    fi
done

current_source_hash="$("$ROOT/scripts/hash_production_sources.sh")"
current_bitstream_hash="$(shasum -a 256 "$BITSTREAM" | awk '{print $1}')"
if [[ "$built_source_hash" != "$manifest_source_hash" ||
      "$built_source_hash" != "$current_source_hash" ]]; then
    echo "ERROR: source hash does not match the bitstream build" >&2
    echo "  source manifest: $built_source_hash" >&2
    echo "  build manifest:  $manifest_source_hash" >&2
    echo "  current source:  $current_source_hash" >&2
    exit 2
fi
if [[ "$manifest_bitstream_hash" != "$current_bitstream_hash" ]]; then
    echo "ERROR: bitstream hash does not match BUILD_MANIFEST.txt" >&2
    echo "  build manifest: $manifest_bitstream_hash" >&2
    echo "  current file:   $current_bitstream_hash" >&2
    exit 2
fi

printf 'PASS: build manifests and current source/bitstream hashes match\n'
