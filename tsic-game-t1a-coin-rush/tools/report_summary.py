#!/usr/bin/env python3
"""Summarize and optionally gate Gowin resource/timing reports."""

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
    usage = clean(match.group(1))
    pct = re.search(r"(\d+)", clean(match.group(2)))
    return usage, int(pct.group(1)) if pct else -1


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("build", type=Path)
    parser.add_argument("--require-timing", action="store_true")
    args = parser.parse_args()

    pnr = args.build / "impl" / "pnr"
    report_path = next(pnr.glob("*.rpt.html"), None)
    timing_path = next(pnr.glob("*_tr_content.html"), None)
    if not report_path or not timing_path:
        print("ERROR: Gowin P&R reports are missing", file=sys.stderr)
        return 2

    report = report_path.read_text(errors="replace")
    timing = timing_path.read_text(errors="replace")
    synth_path = next((args.build / "impl" / "gwsynthesis").glob("*_syn.rpt.html"), None)
    synth = synth_path.read_text(errors="replace") if synth_path else ""

    values: dict[str, tuple[str, int] | None] = {}
    for name in ("Logic", "Register", "CLS", "BSRAM", "DSP"):
        values[name] = resource(report, name) or resource(synth, name)
        value = values[name]
        print(f"{name:9} {value[0]:18} {value[1]:3}%" if value else f"{name:9} unavailable")

    clock_row = re.search(
        r"<td>u_clkdiv/clkdiv_inst/CLKOUT\.default_gen_clk</td>\s*"
        r"<td>25\.200\(MHz\)</td>\s*<td[^>]*>(.*?)</td>",
        timing,
        re.S,
    )
    if not clock_row:
        clock_row = re.search(
            r"<td>.*?CLKOUT\.default_gen_clk</td>\s*"
            r"<td>25\.200\(MHz\)</td>\s*<td[^>]*>(.*?)</td>",
            timing,
            re.S,
        )
    fmax_match = re.search(r"([0-9.]+)\(MHz\)", clean(clock_row.group(1))) if clock_row else None
    fmax = float(fmax_match.group(1)) if fmax_match else 0.0
    setup = re.search(r"Numbers of Setup Violated Endpoints</td>\s*<td>(\d+)</td>", timing, re.S)
    hold = re.search(r"Numbers of Hold Violated Endpoints</td>\s*<td>(\d+)</td>", timing, re.S)
    setup_count = int(setup.group(1)) if setup else -1
    hold_count = int(hold.group(1)) if hold else -1

    print(f"Pixel Fmax {fmax:.3f} MHz (required 25.200)")
    print(f"Violations setup={setup_count} hold={hold_count}")

    failures: list[str] = []
    if args.require_timing:
        if setup_count != 0 or hold_count != 0:
            failures.append("timing violations are non-zero")
        if fmax < 25.2:
            failures.append("pixel clock does not meet 25.2 MHz")
    for name, capacity in (("Logic", 4608), ("CLS", 2304), ("BSRAM", 10)):
        value = values.get(name)
        used = re.match(r"(\d+)", value[0]) if value else None
        if used and int(used.group(1)) > capacity:
            failures.append(f"{name} exceeds device capacity")

    if failures:
        for failure in failures:
            print(f"ERROR: {failure}", file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
