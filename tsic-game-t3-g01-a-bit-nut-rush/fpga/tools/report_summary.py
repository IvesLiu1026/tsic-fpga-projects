#!/usr/bin/env python3
"""Print and gate the official Tang Nano 4K Gowin P&R reports."""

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
    utilization = clean(match.group(2))
    percent = re.search(r"(\d+)", utilization)
    return usage, int(percent.group(1)) if percent else -1


def count_value(html: str, label: str) -> int:
    match = re.search(
        rf"{re.escape(label)}</td>\s*<td>(\d+)</td>", html, re.S
    )
    return int(match.group(1)) if match else -1


def table_rows(html: str, anchor: str) -> list[list[str]]:
    match = re.search(
        rf'<a name="{re.escape(anchor)}"[^>]*>.*?</a>.*?'
        r'<table[^>]*>(.*?)</table>',
        html,
        re.S | re.I,
    )
    if not match:
        return []
    result: list[list[str]] = []
    for row in re.findall(r"<tr>(.*?)</tr>", match.group(1), re.S | re.I):
        cells = [
            clean(cell)
            for cell in re.findall(r"<td[^>]*>(.*?)</td>", row, re.S | re.I)
        ]
        if cells:
            result.append(cells)
    return result


def min_path_slack(html: str, anchor: str) -> float | None:
    slacks: list[float] = []
    for row in table_rows(html, anchor):
        if len(row) >= 2:
            try:
                slacks.append(float(row[1]))
            except ValueError:
                pass
    return min(slacks) if slacks else None


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("build", type=Path)
    parser.add_argument("--strict-target", action="store_true")
    args = parser.parse_args()
    pnr = args.build / "impl" / "pnr"
    report_path = next(pnr.glob("*.rpt.html"), None)
    timing_path = next(pnr.glob("*_tr_content.html"), None)
    synthesis_path = next(
        (args.build / "impl" / "gwsynthesis").glob("*_syn.rpt.html"), None
    )
    if not report_path or not timing_path:
        print("ERROR: official Gowin P&R reports are missing", file=sys.stderr)
        return 2
    report = report_path.read_text(errors="replace")
    timing = timing_path.read_text(errors="replace")
    synthesis = (
        synthesis_path.read_text(errors="replace") if synthesis_path else ""
    )

    values: dict[str, tuple[str, int] | None] = {}
    for name in ("Logic", "Register", "CLS", "BSRAM", "DSP"):
        values[name] = resource(report, name) or resource(synthesis, name)
    values["BSRAM"] = values["BSRAM"] or ("0/10", 0)
    values["DSP"] = values["DSP"] or ("0/16", 0)
    for name, result in values.items():
        if result:
            print(f"{name:9} {result[0]:18} {result[1]:3}%")
        else:
            print(f"{name:9} unavailable")

    pixel_row = re.search(
        r"<td>\s*(?:[^<]*/)?u_div/clkdiv_inst/CLKOUT\.default_gen_clk\s*</td>"
        r"\s*<td>25\.200\(MHz\)</td>\s*<td[^>]*>(.*?)</td>",
        timing,
        re.S,
    )
    pixel_value = (
        re.search(r"([0-9.]+)\(MHz\)", clean(pixel_row.group(1)))
        if pixel_row
        else None
    )
    fmax = float(pixel_value.group(1)) if pixel_value else 0.0
    setup = count_value(timing, "Numbers of Setup Violated Endpoints")
    hold = count_value(timing, "Numbers of Hold Violated Endpoints")
    recovery = min_path_slack(timing, "Recovery_Slack_Table")
    removal = min_path_slack(timing, "Removal_Slack_Table")
    tns_values: list[float] = []
    for row in table_rows(timing, "Total_Negative_Slack_Report"):
        if len(row) >= 3:
            try:
                tns_values.append(float(row[2]))
            except ValueError:
                pass
    min_tns = min(tns_values) if tns_values else None
    print(f"Pixel Fmax {fmax:.3f} MHz (required 25.200, preferred 30.000)")
    print(f"Violations setup={setup} hold={hold}")
    print(
        "Reset slack  "
        f"recovery={recovery:.3f} ns removal={removal:.3f} ns"
        if recovery is not None and removal is not None
        else "Reset slack  unavailable"
    )
    print(
        f"TNS          minimum={min_tns:.3f} ns"
        if min_tns is not None
        else "TNS          unavailable"
    )

    failures: list[str] = []
    if setup != 0 or hold != 0:
        failures.append("setup/hold violated endpoints are non-zero")
    if fmax < 25.2:
        failures.append("pixel clock does not meet 25.2 MHz")
    if args.strict_target and fmax < 30.0:
        failures.append("pixel clock misses the 30 MHz stretch target")
    if recovery is None or removal is None:
        failures.append("recovery/removal timing tables are missing")
    elif recovery < 0 or removal < 0:
        failures.append("reset recovery/removal has negative slack")
    if min_tns is None:
        failures.append("TNS table is missing")
    elif min_tns < 0:
        failures.append("TNS is negative")
    for name in ("Logic", "CLS"):
        if values[name] and values[name][1] > 90:
            failures.append(f"{name} exceeds the 90% safety ceiling")
    for name, limit in (("BSRAM", 10), ("DSP", 16)):
        if values[name]:
            used = re.search(r"(\d+)", values[name][0])
            if used and int(used.group(1)) > limit:
                failures.append(f"{name} exceeds the {limit}-block device limit")
    if failures:
        for failure in failures:
            print(f"ERROR: {failure}", file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
