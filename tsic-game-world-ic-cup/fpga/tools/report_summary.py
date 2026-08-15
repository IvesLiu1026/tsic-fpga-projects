#!/usr/bin/env python3
"""Print and gate Tang Nano 4K resource/timing reports."""

from __future__ import annotations

import argparse
import re
import sys
from pathlib import Path


def clean(fragment: str) -> str:
    return re.sub(r"\s+", " ", re.sub(r"<[^>]+>", " ", fragment)).strip()


def resource(html: str, name: str) -> tuple[str, int] | None:
    match = re.search(
        rf'<td class="label">\s*(?:<b>)?{re.escape(name)}(?:</b>)?\s*</td>'
        r"\s*<td>(.*?)</td>\s*<td>(.*?)</td>",
        html,
        re.S | re.I,
    )
    if not match:
        return None
    usage, utilization = clean(match.group(1)), clean(match.group(2))
    pct_match = re.search(r"(\d+)", utilization)
    return usage, int(pct_match.group(1)) if pct_match else -1


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("build", type=Path)
    parser.add_argument("--strict-target", action="store_true")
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

    values = {}
    for name in ("Logic", "Register", "CLS", "BSRAM", "DSP"):
        values[name] = resource(report, name) or resource(synthesis, name)
    values["BSRAM"] = values["BSRAM"] or ("0/10", 0)
    values["DSP"] = values["DSP"] or ("0/16", 0)
    for name, result in values.items():
        print(f"{name:9} {result[0]:18} {result[1]:3}%" if result else f"{name:9} unavailable")

    pixel_row = re.search(
        r"<td>\s*(?:[^<]*/)?u_div/clkdiv_inst/CLKOUT\.default_gen_clk\s*</td>\s*"
        r"<td>25\.200\(MHz\)</td>\s*<td[^>]*>(.*?)</td>",
        timing,
        re.S,
    )
    pixel_value = re.search(r"([0-9.]+)\(MHz\)", clean(pixel_row.group(1))) if pixel_row else None
    fmax = float(pixel_value.group(1)) if pixel_value else 0.0
    setup = re.search(r"Numbers of Setup Violated Endpoints</td>\s*<td>(\d+)</td>", timing, re.S)
    hold = re.search(r"Numbers of Hold Violated Endpoints</td>\s*<td>(\d+)</td>", timing, re.S)
    setup_count = int(setup.group(1)) if setup else -1
    hold_count = int(hold.group(1)) if hold else -1
    print(f"Pixel Fmax {fmax:.3f} MHz (required 25.200, preferred 30.000)")
    print(f"Violations setup={setup_count} hold={hold_count}")

    failures = []
    if setup_count != 0 or hold_count != 0:
        failures.append("timing violations are non-zero")
    if fmax < 25.2:
        failures.append("pixel clock does not meet 25.2 MHz")
    if args.strict_target and fmax < 30.0:
        failures.append("pixel clock misses the 30 MHz stretch target")
    for name in ("Logic", "CLS"):
        if values[name] and values[name][1] > 90:
            failures.append(f"{name} exceeds the 90% safety ceiling")
    for name, limit in (("BSRAM", 10), ("DSP", 4)):
        match = re.search(r"(\d+)", values[name][0])
        if match and int(match.group(1)) > limit:
            failures.append(f"{name} exceeds the {limit} block budget")
    if failures:
        for failure in failures:
            print(f"ERROR: {failure}", file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
