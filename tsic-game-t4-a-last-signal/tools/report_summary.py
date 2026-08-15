#!/usr/bin/env python3
"""Print and gate official Tang Nano 4K Gowin resource/timing reports."""

from __future__ import annotations

import argparse
import re
import sys
from pathlib import Path


def clean(fragment: str) -> str:
    return re.sub(r"\s+", " ", re.sub(r"<[^>]+>", " ", fragment)).strip()


def resource(html: str, name: str) -> tuple[int, int, int] | None:
    match = re.search(
        rf'<td class="label">\s*(?:<b>)?{re.escape(name)}(?:</b>)?\s*</td>'
        r"\s*<td>(.*?)</td>\s*<td>(.*?)</td>",
        html,
        re.S | re.I,
    )
    if not match:
        return None
    usage_text = clean(match.group(1))
    usage = re.search(r"(\d+)\s*/\s*(\d+)", usage_text)
    percent = re.search(r"(\d+)", clean(match.group(2)))
    if usage:
        used = int(usage.group(1))
        total = int(usage.group(2))
    elif name in {"DSP", "BSRAM"}:
        primitive_usage = re.search(r"(\d+)", usage_text)
        if not primitive_usage:
            return None
        used = int(primitive_usage.group(1))
        total = 16 if name == "DSP" else 10
    else:
        return None
    utilization = int(percent.group(1)) if percent else -1
    return used, total, utilization


def count_value(html: str, label: str) -> int | None:
    match = re.search(
        rf"{re.escape(label)}</td>\s*<td>(\d+)</td>", html, re.S
    )
    return int(match.group(1)) if match else None


def table_rows(html: str, anchor: str) -> list[list[str]]:
    match = re.search(
        rf'<a name="{re.escape(anchor)}"[^>]*>.*?</a>.*?'
        r"<table[^>]*>(.*?)</table>",
        html,
        re.S | re.I,
    )
    if not match:
        return []
    rows: list[list[str]] = []
    for row in re.findall(r"<tr>(.*?)</tr>", match.group(1), re.S | re.I):
        cells = [
            clean(cell)
            for cell in re.findall(r"<td[^>]*>(.*?)</td>", row, re.S | re.I)
        ]
        if cells:
            rows.append(cells)
    return rows


def min_path_slack(html: str, anchor: str) -> float | None:
    slacks: list[float] = []
    for row in table_rows(html, anchor):
        if len(row) < 2:
            continue
        try:
            slacks.append(float(row[1]))
        except ValueError:
            pass
    return min(slacks) if slacks else None


def parse_pixel_fmax(html: str) -> tuple[float, float] | None:
    section_match = re.search(
        r'name="Max_Frequency_Report".*?'
        r'name="Total_Negative_Slack_Report"',
        html,
        re.S | re.I,
    )
    section = section_match.group(0) if section_match else html
    for row in re.findall(r"<tr>(.*?)</tr>", section, re.S | re.I):
        cells = [
            clean(cell)
            for cell in re.findall(r"<td[^>]*>(.*?)</td>", row, re.S | re.I)
        ]
        if len(cells) < 3:
            continue
        # Gowin rows are normally: number, clock, constraint, actual Fmax,
        # logic level, entity. Locate the first two MHz cells rather than
        # depending on the optional trailing columns.
        mhz_values = []
        for cell in cells:
            mhz_match = re.search(r"([0-9.]+)\(MHz\)", cell)
            if mhz_match:
                mhz_values.append(float(mhz_match.group(1)))
        if len(mhz_values) < 2:
            continue
        required, actual = mhz_values[0], mhz_values[1]
        if abs(required - 25.2) < 0.01 or "clkdiv" in cells[0].lower():
            return required, actual
    return None


def clock_summary_frequency(html: str, clock_name: str) -> float | None:
    """Return a named clock frequency from Gowin's Clock Summary table."""
    for row in table_rows(html, "Clock_Report"):
        if len(row) < 5 or row[1] != clock_name:
            continue
        match = re.search(r"[0-9.]+", row[4])
        return float(match.group(0)) if match else None
    return None


def max_frequency_clock_names(html: str) -> set[str]:
    names: set[str] = set()
    for row in table_rows(html, "Max_Frequency_Report"):
        if len(row) >= 4:
            names.add(row[1])
    return names


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("build", type=Path)
    parser.add_argument(
        "--strict-target",
        action="store_true",
        help="require Fmax >= 30 MHz and Logic/CLS <= 90%%",
    )
    args = parser.parse_args()

    pnr = args.build / "impl" / "pnr"
    synthesis_dir = args.build / "impl" / "gwsynthesis"
    report_path = next(pnr.glob("*.rpt.html"), None)
    timing_path = next(pnr.glob("*_tr_content.html"), None)
    synthesis_path = next(synthesis_dir.glob("*_syn.rpt.html"), None)
    synthesis_log_path = next(synthesis_dir.glob("*.log"), None)
    pnr_log_path = next(pnr.glob("*.log"), None)
    bitstream_path = next(pnr.glob("*.fs"), None)
    if not report_path or not timing_path or not synthesis_path:
        print("ERROR: official Gowin P&R/synthesis reports are missing", file=sys.stderr)
        return 2
    if (
        not synthesis_log_path
        or not pnr_log_path
        or not bitstream_path
        or bitstream_path.stat().st_size == 0
    ):
        print("ERROR: synthesis/P&R log or bitstream is missing", file=sys.stderr)
        return 2

    report = report_path.read_text(errors="replace")
    timing = timing_path.read_text(errors="replace")
    synthesis = synthesis_path.read_text(errors="replace")
    synthesis_log = synthesis_log_path.read_text(errors="replace")
    pnr_log = pnr_log_path.read_text(errors="replace")

    values: dict[str, tuple[int, int, int] | None] = {}
    for name in ("Logic", "Register", "CLS", "BSRAM", "DSP"):
        values[name] = resource(report, name) or resource(synthesis, name)
    # Gowin may omit a zero-use primitive family from both resource tables.
    values["BSRAM"] = values["BSRAM"] or (0, 10, 0)
    values["DSP"] = values["DSP"] or (0, 16, 0)

    for name, value in values.items():
        if value is None:
            print(f"{name:9} unavailable")
        else:
            used, total, percent = value
            print(f"{name:9} {used:4}/{total:<4} {percent:3}%")

    frequency = parse_pixel_fmax(timing)
    setup = count_value(timing, "Numbers of Setup Violated Endpoints")
    hold = count_value(timing, "Numbers of Hold Violated Endpoints")
    recovery = min_path_slack(timing, "Recovery_Slack_Table")
    removal = min_path_slack(timing, "Removal_Slack_Table")
    tns_values: list[float] = []
    for row in table_rows(timing, "Total_Negative_Slack_Report"):
        if len(row) < 3:
            continue
        try:
            tns_values.append(float(row[2]))
        except ValueError:
            pass
    minimum_tns = min(tns_values) if tns_values else None

    expected_clocks = {
        "clk_osc": 27.0,
        "u_pll/pllvr_inst/CLKOUT.default_gen_clk": 126.0,
        "u_div/clkdiv_inst/CLKOUT.default_gen_clk": 25.2,
    }
    clock_frequencies = {
        name: clock_summary_frequency(timing, name) for name in expected_clocks
    }
    timed_clock_names = max_frequency_clock_names(timing)

    if frequency:
        required, fmax = frequency
        print(
            f"Pixel Fmax {fmax:.3f} MHz "
            f"(constraint {required:.3f}, strict target 30.000)"
        )
    else:
        required, fmax = 0.0, 0.0
        print("Pixel Fmax unavailable")
    print(f"Violations setup={setup} hold={hold}")
    print(
        f"Reset slack  recovery={recovery:.3f} ns removal={removal:.3f} ns"
        if recovery is not None and removal is not None
        else "Reset slack  unavailable"
    )
    print(
        f"TNS          minimum={minimum_tns:.3f} ns"
        if minimum_tns is not None
        else "TNS          unavailable"
    )

    failures: list[str] = []
    if frequency is None:
        failures.append("pixel-clock frequency row is missing")
    elif required < 25.2 - 0.001:
        failures.append("pixel clock is not constrained to at least 25.2 MHz")
    elif fmax < (30.0 if args.strict_target else 25.2):
        failures.append(
            "pixel Fmax misses "
            f"the {'30 MHz strict' if args.strict_target else '25.2 MHz'} target"
        )
    if setup != 0 or hold != 0:
        failures.append("setup/hold violated endpoints are not both zero")
    if minimum_tns is None or abs(minimum_tns) > 0.0005:
        failures.append("TNS is missing or non-zero")
    if recovery is None or removal is None:
        failures.append("recovery/removal timing tables are missing")
    elif recovery < 0 or removal < 0:
        failures.append("reset recovery/removal has negative slack")

    for clock_name, expected_frequency in expected_clocks.items():
        measured_frequency = clock_frequencies[clock_name]
        if measured_frequency is None:
            failures.append(f"production clock is missing: {clock_name}")
        elif abs(measured_frequency - expected_frequency) > 0.01:
            failures.append(
                f"production clock {clock_name} is {measured_frequency:.3f} MHz, "
                f"expected {expected_frequency:.3f} MHz"
            )
    for clock_name in (
        "u_pll/pllvr_inst/CLKOUT.default_gen_clk",
        "u_div/clkdiv_inst/CLKOUT.default_gen_clk",
    ):
        if clock_name not in timed_clock_names:
            failures.append(f"production clock has no timed paths: {clock_name}")

    for name in ("Logic", "Register", "CLS"):
        if values[name] is None:
            failures.append(f"{name} resource row is missing")
    if args.strict_target:
        for name in ("Logic", "CLS"):
            value = values[name]
            if value and value[2] > 90:
                failures.append(f"{name} exceeds the 90% safety ceiling")

    bsram = values["BSRAM"]
    dsp = values["DSP"]
    if bsram and (bsram[1] != 10 or bsram[0] > 8):
        failures.append(f"BSRAM gate failed: {bsram[0]}/{bsram[1]} (limit 8/10)")
    if dsp and (dsp[1] != 16 or not 0 <= dsp[0] <= 4):
        failures.append(f"DSP gate failed: {dsp[0]}/{dsp[1]} (allowed 0..4/16)")
    if args.strict_target and dsp and dsp[0] != 1:
        failures.append(
            f"production projector DSP gate failed: {dsp[0]}/{dsp[1]} "
            "(expected exactly 1/16)"
        )

    if "GowinSynthesis finish" not in synthesis_log:
        failures.append("synthesis log does not confirm completed synthesis")
    if "Placement and routing completed" not in pnr_log:
        failures.append("P&R log does not confirm completed placement and routing")
    if "Bitstream generation completed" not in pnr_log:
        failures.append("P&R log does not confirm completed bitstream generation")
    combined_logs = synthesis_log + "\n" + pnr_log
    if re.search(r"\b(?:ERROR|FATAL)\b", combined_logs, re.I):
        failures.append("synthesis or P&R log contains ERROR or FATAL")
    if re.search(
        r"\b(?:[1-9]\d*\s+unplaced|unplaced(?:\s+cells?)?\s*[:=]\s*[1-9]\d*|"
        r"[1-9]\d*\s+unrouted|unrouted(?:\s+nets?)?\s*[:=]\s*[1-9]\d*|"
        r"failed\s+to\s+(?:place|route))\b",
        combined_logs,
        re.I,
    ):
        failures.append("placement/routing reports unplaced cells or unrouted nets")
    if re.search(r"unconstrained\s+(?:clock|path)", combined_logs, re.I):
        failures.append("synthesis or P&R log reports an unconstrained clock/path")
    if re.search(
        r"Cannot open file|memory initialization failure|failed to .*\.mem",
        combined_logs,
        re.I,
    ):
        failures.append("asset memory initialization failed")

    if failures:
        for failure in failures:
            print(f"ERROR: {failure}", file=sys.stderr)
        return 1
    print("PASS: Gowin resource, timing, P&R, and bitstream gates")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
