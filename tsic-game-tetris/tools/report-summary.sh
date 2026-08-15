#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
PNR="$ROOT/build/gowin_tetris/impl/pnr/tsic_tetris.rpt.txt"
TIMING="$ROOT/build/gowin_tetris/impl/pnr/tsic_tetris_tr_content.html"

if [[ ! -f "$PNR" || ! -f "$TIMING" ]]; then
    printf '%s\n' 'No completed Gowin report. Run ./build-fpga.sh first.' >&2
    exit 1
fi

printf '%s\n' '=== Tang Nano 4K implementation summary ==='
grep -E '^  (Logic|Register|CLS|BSRAM)[[:space:]]+\|' "$PNR" || true

python3 - "$PNR" <<'PY'
from pathlib import Path
import re
import sys

text = Path(sys.argv[1]).read_text(errors="ignore")
expected = {"btn_1": "19", "btn_2": "16", "btn_3": "13", "btn_4": "17", "btn_5": "18"}
actual = {}
for line in text.splitlines():
    match = re.match(r"^(btn_[1-5])\s+\|.*?\|\s*([0-9]+)/3\s+\|", line)
    if match:
        actual[match.group(1)] = match.group(2)

if actual != expected:
    print(f"ERROR: canonical BTN pinout mismatch: expected {expected}, got {actual}", file=sys.stderr)
    raise SystemExit(2)
print("Canonical BTN pinout          | " + ", ".join(f"{name}={pin}" for name, pin in expected.items()))
PY

python3 - "$TIMING" <<'PY'
from html import unescape
from pathlib import Path
import re
import sys

text = unescape(Path(sys.argv[1]).read_text(errors="ignore"))
rows = []
for row in re.findall(r"<tr[^>]*>(.*?)</tr>", text, flags=re.S | re.I):
    cols = [re.sub(r"<[^>]+>", "", c).strip() for c in re.findall(r"<t[dh][^>]*>(.*?)</t[dh]>", row, flags=re.S | re.I)]
    if cols:
        rows.append(cols)

violations = [r for r in rows if any("Violated Endpoints" in c for c in r)]
fmax = [r for r in rows if any("MHz" in c for c in r) and len(r) >= 2]
for row in violations[:4]:
    print(" | ".join(row))
print("Clock frequency rows:")
for row in fmax[:8]:
    print("  " + " | ".join(row))

nums = []
for row in fmax:
    for c in row:
        m = re.fullmatch(r"([0-9.]+)\(MHz\)", c)
        if m:
            nums.append(float(m.group(1)))
pixel_candidates = [n for n in nums if 25.0 <= n <= 100.0]
if pixel_candidates and max(pixel_candidates) < 30.0:
    print("WARNING: reported pixel-domain Fmax appears below 30 MHz", file=sys.stderr)

bad = []
for row in violations:
    label = next((c for c in row if "Violated Endpoints" in c), "")
    values = [int(c) for c in row if re.fullmatch(r"[0-9]+", c)]
    if values and values[-1] != 0:
        bad.append((label, values[-1]))
if bad:
    for label, count in bad:
        print(f"ERROR: {label}: {count}", file=sys.stderr)
    raise SystemExit(2)
PY
