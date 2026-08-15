#!/usr/bin/env python3
"""Extract stable, human-readable resource and timing gates from Gowin HTML."""

from __future__ import annotations

import argparse
import re
import sys
from pathlib import Path


def clean(fragment: str) -> str:
    return re.sub(r"\s+", " ", re.sub(r"<[^>]+>", " ", fragment)).strip()


def resource(html: str, name: str) -> tuple[str, int] | None:
    match = re.search(
        rf'<td class="label">\s*(?:<b>)?{re.escape(name)}(?:</b>)?\s*</td>\s*<td>(.*?)</td>\s*<td>(.*?)</td>',
        html,
        re.S | re.I,
    )
    if not match:
        return None
    usage, utilization = clean(match.group(1)), clean(match.group(2))
    pct = int(re.search(r"(\d+)", utilization).group(1)) if re.search(r"(\d+)", utilization) else -1
    return usage, pct


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("build", type=Path)
    parser.add_argument("--strict-target", action="store_true", help="require the 30 MHz stretch target")
    args = parser.parse_args()
    pnr = args.build / "impl" / "pnr"
    report_path = next(pnr.glob("*.rpt.html"), None)
    timing_path = next(pnr.glob("*_tr_content.html"), None)
    if not report_path or not timing_path:
        print("ERROR: Gowin reports are missing", file=sys.stderr)
        return 2
    report = report_path.read_text(errors="replace")
    timing = timing_path.read_text(errors="replace")
    synthesis_path = next((args.build / "impl" / "gwsynthesis").glob("*_syn.rpt.html"), None)
    synthesis = synthesis_path.read_text(errors="replace") if synthesis_path else ""

    values: dict[str, tuple[str, int] | None] = {}
    for name in ("Logic", "Register", "CLS", "BSRAM", "DSP"):
        values[name] = resource(report, name) or resource(synthesis, name)
    if values["BSRAM"] is None:
        values["BSRAM"] = ("0/10", 0)
    if values["DSP"] is None:
        values["DSP"] = ("0/16", 0)
    for name, result in values.items():
        print(f"{name:9} {result[0]:18} {result[1]:3}%" if result else f"{name:9} unavailable")

    pixel_row = re.search(
        r'<td>u_div/clkdiv_inst/CLKOUT\.default_gen_clk</td>\s*'
        r'<td>25\.200\(MHz\)</td>\s*<td[^>]*>(.*?)</td>', timing, re.S,
    )
    setup = re.search(r'Numbers of Setup Violated Endpoints</td>\s*<td>(\d+)</td>', timing, re.S)
    hold = re.search(r'Numbers of Hold Violated Endpoints</td>\s*<td>(\d+)</td>', timing, re.S)
    pixel_value = re.search(r"([0-9.]+)\(MHz\)", clean(pixel_row.group(1))) if pixel_row else None
    fmax = float(pixel_value.group(1)) if pixel_value else 0.0
    setup_count = int(setup.group(1)) if setup else -1
    hold_count = int(hold.group(1)) if hold else -1
    print(f"Pixel Fmax {fmax:.3f} MHz (required 25.200, target 30.000)")
    print(f"Violations setup={setup_count} hold={hold_count}")

    failures = []
    if setup_count != 0 or hold_count != 0:
        failures.append("timing violations are non-zero")
    if fmax < 25.2:
        failures.append("pixel clock does not meet 25.2 MHz")
    if args.strict_target and fmax < 30.0:
        failures.append("pixel clock misses strict 30 MHz stretch target")
    for name in ("Logic", "CLS"):
        if values[name] and values[name][1] > 90:
            print(f"WARN: {name} exceeds the preferred 90% ceiling")
    if values["BSRAM"]:
        match = re.search(r"(\d+)", values["BSRAM"][0])
        if match and int(match.group(1)) > 8:
            failures.append("BSRAM exceeds 8/10 budget")
    if values["DSP"]:
        match = re.search(r"(\d+)", values["DSP"][0])
        if match and not 1 <= int(match.group(1)) <= 4:
            failures.append("DSP usage is outside the 1..4 budget")
    if failures:
        for item in failures:
            print(f"ERROR: {item}", file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
