#!/usr/bin/env python3
"""Summarize and gate official Gowin reports for T4-B Dino Game.

The hard gate enforces device capacity, a usable bitstream, complete P&R,
production clocks, ROM initialization evidence, and timing correctness.
Recommended headroom is reported separately and is fatal only with
``--strict-safety``.
"""

from __future__ import annotations

import argparse
import hashlib
import re
import sys
from dataclasses import dataclass
from pathlib import Path


LOGIC_CAPACITY = 4608
CLS_CAPACITY = 2304
BSRAM_CAPACITY = 10
PIXEL_REQUIRED_MHZ = 25.2
PIXEL_SAFETY_MHZ = 30.0


def clean(fragment: str) -> str:
    return re.sub(r"\s+", " ", re.sub(r"<[^>]+>", " ", fragment)).strip()


@dataclass(frozen=True)
class Resource:
    used: int
    total: int
    percent: int


def resource(html: str, name: str) -> Resource | None:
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
    if usage:
        used, total = int(usage.group(1)), int(usage.group(2))
    elif name == "BSRAM":
        primitive_usage = re.search(r"(\d+)", usage_text)
        if not primitive_usage:
            return None
        used, total = int(primitive_usage.group(1)), BSRAM_CAPACITY
    else:
        return None
    percentage = re.search(r"(\d+)", clean(match.group(2)))
    percent = int(percentage.group(1)) if percentage else round(100 * used / total)
    return Resource(used, total, percent)


def count_value(html: str, label: str) -> int | None:
    match = re.search(rf"{re.escape(label)}</td>\s*<td>(\d+)</td>", html, re.S)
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
    values: list[float] = []
    for row in table_rows(html, anchor):
        if len(row) < 2:
            continue
        try:
            values.append(float(row[1]))
        except ValueError:
            continue
    return min(values) if values else None


def tns_values(html: str) -> list[float]:
    values: list[float] = []
    for row in table_rows(html, "Total_Negative_Slack_Report"):
        if len(row) < 3:
            continue
        try:
            values.append(float(row[2]))
        except ValueError:
            continue
    return values


def clock_frequencies(html: str) -> dict[str, float]:
    clocks: dict[str, float] = {}
    for row in table_rows(html, "Clock_Report"):
        if len(row) < 5:
            continue
        match = re.search(r"[0-9.]+", row[4])
        if match:
            clocks[row[1]] = float(match.group(0))
    return clocks


def max_frequencies(html: str) -> dict[str, tuple[float, float]]:
    clocks: dict[str, tuple[float, float]] = {}
    for row in table_rows(html, "Max_Frequency_Report"):
        if len(row) < 4:
            continue
        constraint = re.search(r"([0-9.]+)\(MHz\)", row[2])
        actual = re.search(r"([0-9.]+)\(MHz\)", row[3])
        if constraint and actual:
            clocks[row[1]] = (float(constraint.group(1)), float(actual.group(1)))
    return clocks


def sha256(path: Path) -> str:
    digest = hashlib.sha256()
    with path.open("rb") as stream:
        for chunk in iter(lambda: stream.read(1024 * 1024), b""):
            digest.update(chunk)
    return digest.hexdigest()


def load_asset_manifest(path: Path) -> tuple[list[tuple[str, Path]], list[str]]:
    assets: list[tuple[str, Path]] = []
    failures: list[str] = []
    if not path.is_file():
        return [], [f"asset manifest is missing: {path}"]
    for line_number, raw_line in enumerate(path.read_text().splitlines(), start=1):
        if not raw_line.strip():
            continue
        parts = raw_line.split("\t", 1)
        if len(parts) != 2 or not re.fullmatch(r"[0-9a-f]{64}", parts[0]):
            failures.append(f"invalid asset manifest row {line_number}")
            continue
        assets.append((parts[0], Path(parts[1])))
    if not assets:
        failures.append("asset manifest contains no ROM files")
    return assets, failures


def load_source_manifest(path: Path) -> tuple[dict[str, str], list[str]]:
    sources: dict[str, str] = {}
    failures: list[str] = []
    if not path.is_file():
        return {}, [f"source manifest is missing: {path}"]
    for line_number, raw_line in enumerate(path.read_text().splitlines(), start=1):
        if not raw_line.strip():
            continue
        parts = raw_line.split("\t", 1)
        if len(parts) != 2 or not re.fullmatch(r"[0-9a-f]{64}", parts[0]):
            failures.append(f"invalid source manifest row {line_number}")
            continue
        relative = parts[1]
        if relative in sources:
            failures.append(f"duplicate source manifest path: {relative}")
            continue
        if Path(relative).is_absolute() or ".." in Path(relative).parts:
            failures.append(f"unsafe source manifest path: {relative}")
            continue
        sources[relative] = parts[0]
    if not sources:
        failures.append("source manifest contains no RTL/constraint files")
    return sources, failures


def production_sources(root: Path) -> dict[str, Path]:
    allowed = {".v", ".vh", ".cst", ".sdc"}
    return {
        path.relative_to(root).as_posix(): path
        for path in sorted((root / "src").rglob("*"))
        if path.is_file() and path.suffix in allowed
    }


def staged_form(root_path: Path, relative: str, project_root: Path) -> bytes:
    """Reproduce the two build-time-only source rewrites in build_gowin.sh."""
    text = root_path.read_text()
    if root_path.suffix == ".v":
        asset_root = (project_root / "src" / "assets").as_posix()
        text = re.sub(
            r'"src/assets/([^"/]+\.mem)"',
            lambda match: f'"{asset_root}/{match.group(1)}"',
            text,
        )
    if relative == "src/common/rom.v":
        text = re.sub(
            r'parameter INIT_FILE = "[^"]*"',
            'parameter INIT_FILE = ""',
            text,
        )
    return text.encode()


def verify_source_binding(
    build: Path, project_root: Path, stage_root: Path
) -> tuple[int, int, list[str]]:
    failures: list[str] = []
    manifest, manifest_failures = load_source_manifest(build / "source-manifest.tsv")
    failures.extend(manifest_failures)
    root_sources = production_sources(project_root)
    staged_sources = production_sources(stage_root)

    expected_paths = set(root_sources)
    if set(staged_sources) != expected_paths:
        missing = sorted(expected_paths - set(staged_sources))
        extra = sorted(set(staged_sources) - expected_paths)
        if missing:
            failures.append(f"staged source files are missing: {', '.join(missing)}")
        if extra:
            failures.append(f"staged source files are unexpected: {', '.join(extra)}")
    if set(manifest) != expected_paths:
        missing = sorted(expected_paths - set(manifest))
        extra = sorted(set(manifest) - expected_paths)
        if missing:
            failures.append(f"source manifest entries are missing: {', '.join(missing)}")
        if extra:
            failures.append(f"source manifest entries are unexpected: {', '.join(extra)}")

    bound = 0
    for relative in sorted(expected_paths & set(staged_sources) & set(manifest)):
        staged_path = staged_sources[relative]
        if sha256(staged_path) != manifest[relative]:
            failures.append(f"staged source changed since build: {relative}")
            continue
        if staged_path.read_bytes() != staged_form(
            root_sources[relative], relative, project_root
        ):
            failures.append(f"current root source no longer matches staged build: {relative}")
            continue
        bound += 1
    return bound, len(expected_paths), failures


def one_file(directory: Path, pattern: str) -> Path | None:
    return next(directory.glob(pattern), None)


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("build", type=Path)
    parser.add_argument("--project-root", type=Path)
    parser.add_argument("--stage-root", type=Path)
    parser.add_argument(
        "--strict-safety",
        action="store_true",
        help="treat recommended 30 MHz, 90%% Logic/CLS, and 8/10 BSRAM as hard gates",
    )
    args = parser.parse_args()

    build = args.build.resolve()
    project_root = (
        args.project_root.resolve() if args.project_root else build.parents[2]
    )
    stage_root = (
        args.stage_root.resolve() if args.stage_root else build.parent / f"{build.name}-stage"
    )
    synthesis_dir = build / "impl" / "gwsynthesis"
    pnr_dir = build / "impl" / "pnr"
    report_path = one_file(pnr_dir, "*.rpt.html")
    timing_path = one_file(pnr_dir, "*_tr_content.html")
    synthesis_path = one_file(synthesis_dir, "*_syn.rpt.html")
    synthesis_log_path = one_file(synthesis_dir, "*.log")
    pnr_log_path = one_file(pnr_dir, "*.log")
    bitstream_path = one_file(pnr_dir, "*.fs")

    required_files = {
        "P&R resource report": report_path,
        "timing report": timing_path,
        "synthesis report": synthesis_path,
        "synthesis log": synthesis_log_path,
        "P&R log": pnr_log_path,
        "bitstream": bitstream_path,
    }
    missing = [name for name, path in required_files.items() if path is None]
    if missing:
        for name in missing:
            print(f"ERROR: {name} is missing", file=sys.stderr)
        return 2
    assert report_path and timing_path and synthesis_path
    assert synthesis_log_path and pnr_log_path and bitstream_path

    report = report_path.read_text(errors="replace")
    timing = timing_path.read_text(errors="replace")
    synthesis = synthesis_path.read_text(errors="replace")
    synthesis_log = synthesis_log_path.read_text(errors="replace")
    pnr_log = pnr_log_path.read_text(errors="replace")
    combined_logs = synthesis_log + "\n" + pnr_log

    failures: list[str] = []
    safety_misses: list[str] = []

    bound_sources, source_count, source_failures = verify_source_binding(
        build, project_root, stage_root
    )
    failures.extend(source_failures)
    print(
        f"Source files  {bound_sources}/{source_count} current, staged, and hash-bound"
    )

    values: dict[str, Resource | None] = {}
    for name in ("Logic", "Register", "CLS", "BSRAM"):
        values[name] = resource(report, name) or resource(synthesis, name)
        value = values[name]
        if value is None:
            print(f"{name:9} unavailable")
        else:
            print(f"{name:9} {value.used:4}/{value.total:<4} {value.percent:3}%")

    expected_capacities = {
        "Logic": LOGIC_CAPACITY,
        "CLS": CLS_CAPACITY,
        "BSRAM": BSRAM_CAPACITY,
    }
    for name, expected_total in expected_capacities.items():
        value = values[name]
        if value is None:
            failures.append(f"{name} resource row is missing")
        elif value.total != expected_total:
            failures.append(
                f"{name} report capacity is {value.total}, expected {expected_total}"
            )
        elif value.used > value.total:
            failures.append(f"{name} exceeds device capacity: {value.used}/{value.total}")

    for name in ("Logic", "CLS"):
        value = values[name]
        if value and value.percent > 90:
            safety_misses.append(f"{name} exceeds the recommended 90% ceiling")
    bsram = values["BSRAM"]
    if bsram and bsram.used > 8:
        safety_misses.append(f"BSRAM exceeds the recommended 8/10 ceiling ({bsram.used}/10)")

    clocks = clock_frequencies(timing)
    fmax_rows = max_frequencies(timing)
    expected_clocks = {
        "clk_osc": 27.0,
        "u_pll/pllvr_inst/CLKOUT.default_gen_clk": 126.0,
        "u_clkdiv/clkdiv_inst/CLKOUT.default_gen_clk": 25.2,
    }
    for name, expected in expected_clocks.items():
        actual = clocks.get(name)
        if actual is None:
            failures.append(f"production clock is missing: {name}")
        elif abs(actual - expected) > 0.01:
            failures.append(
                f"production clock {name} is {actual:.3f} MHz, expected {expected:.3f} MHz"
            )

    pixel_name = "u_clkdiv/clkdiv_inst/CLKOUT.default_gen_clk"
    serializer_name = "u_pll/pllvr_inst/CLKOUT.default_gen_clk"
    pixel = fmax_rows.get(pixel_name)
    if pixel is None:
        print("Pixel Fmax unavailable")
        failures.append("pixel clock has no max-frequency row")
    else:
        pixel_constraint, pixel_fmax = pixel
        print(
            f"Pixel Fmax {pixel_fmax:.3f} MHz "
            f"(constraint {pixel_constraint:.3f}, hard {PIXEL_REQUIRED_MHZ:.3f}, "
            f"safety {PIXEL_SAFETY_MHZ:.3f})"
        )
        if pixel_constraint < PIXEL_REQUIRED_MHZ - 0.001:
            failures.append("pixel clock constraint is below 25.2 MHz")
        if pixel_fmax < PIXEL_REQUIRED_MHZ:
            failures.append("pixel Fmax is below the 25.2 MHz hard gate")
        elif pixel_fmax < PIXEL_SAFETY_MHZ:
            safety_misses.append("pixel Fmax misses the recommended 30 MHz target")
    if serializer_name not in fmax_rows:
        failures.append("126 MHz serializer clock has no timed paths")

    setup = count_value(timing, "Numbers of Setup Violated Endpoints")
    hold = count_value(timing, "Numbers of Hold Violated Endpoints")
    all_tns = tns_values(timing)
    recovery = min_path_slack(timing, "Recovery_Slack_Table")
    removal = min_path_slack(timing, "Removal_Slack_Table")
    print(f"Violations setup={setup} hold={hold}")
    print(
        f"TNS          minimum={min(all_tns):.3f} ns"
        if all_tns
        else "TNS          unavailable"
    )
    print(
        f"Reset slack  recovery={recovery:.3f} ns removal={removal:.3f} ns"
        if recovery is not None and removal is not None
        else "Reset slack  unavailable"
    )
    if setup != 0 or hold != 0:
        failures.append("setup/hold violated endpoints are not both zero")
    if not all_tns or any(abs(value) > 0.0005 for value in all_tns):
        failures.append("TNS is missing or non-zero")
    if recovery is None or removal is None:
        failures.append("recovery/removal timing tables are missing")
    elif recovery < 0 or removal < 0:
        failures.append("recovery/removal has negative slack")

    assets, manifest_failures = load_asset_manifest(build / "asset-manifest.tsv")
    failures.extend(manifest_failures)
    loaded_assets = 0
    for expected_hash, asset_path in assets:
        if not asset_path.is_file() or asset_path.stat().st_size == 0:
            failures.append(f"ROM asset is missing or empty: {asset_path}")
            continue
        if sha256(asset_path) != expected_hash:
            failures.append(f"ROM asset changed since this build: {asset_path}")
        if str(asset_path) not in synthesis_log:
            failures.append(f"synthesis log has no load/compile evidence for ROM: {asset_path}")
        else:
            loaded_assets += 1
    print(f"ROM assets    {loaded_assets}/{len(assets)} loaded and hash-bound")

    if bitstream_path.stat().st_size == 0:
        failures.append("bitstream is empty")
    if "GowinSynthesis finish" not in synthesis_log:
        failures.append("synthesis log does not confirm completed synthesis")
    if 'Current top module is "top"' not in synthesis_log:
        failures.append('synthesis log does not confirm top module "top"')
    if "Placement and routing completed" not in pnr_log:
        failures.append("P&R log does not confirm completed placement and routing")
    if "Bitstream generation completed" not in pnr_log:
        failures.append("P&R log does not confirm completed bitstream generation")
    if "hdmi_coin.cst" not in pnr_log or "hdmi_coin.sdc" not in timing:
        failures.append("production CST/SDC are not both recorded in official reports")
    if re.search(r"\b(?:ERROR|FATAL)\b", combined_logs, re.I):
        failures.append("synthesis or P&R log contains ERROR/FATAL")
    if re.search(
        r"\b(?:[1-9]\d*\s+unplaced|unplaced(?:\s+cells?)?\s*[:=]\s*[1-9]\d*|"
        r"[1-9]\d*\s+unrouted|unrouted(?:\s+nets?)?\s*[:=]\s*[1-9]\d*|"
        r"failed\s+to\s+(?:place|route))\b",
        combined_logs,
        re.I,
    ):
        failures.append("placement/routing reports unplaced cells or unrouted nets")
    else:
        print("Placement    unplaced=0, unrouted=0 (completed; no positive diagnostics)")
    if re.search(r"unconstrained\s+(?:clock|path)", combined_logs, re.I):
        failures.append("synthesis or P&R log reports an unconstrained clock/path")
    if re.search(
        r"Cannot open file|memory initialization failure|failed to .*\.mem",
        combined_logs,
        re.I,
    ):
        failures.append("ROM memory initialization failed")

    print(f"Bitstream     {bitstream_path} ({bitstream_path.stat().st_size} bytes)")
    print("Hard gate     Fmax>=25.2, TNS=0, reset slack>=0, BSRAM<=10, complete P&R")
    print("Safety target Fmax>=30, Logic/CLS<=90%, BSRAM<=8")

    if safety_misses:
        for miss in safety_misses:
            print(f"SAFETY WARN: {miss}", file=sys.stderr)
        if args.strict_safety:
            failures.extend(f"strict safety: {miss}" for miss in safety_misses)
    else:
        print("SAFETY PASS: recommended headroom targets met")

    if failures:
        for failure in failures:
            print(f"ERROR: {failure}", file=sys.stderr)
        return 1
    print("PASS: official Gowin hard gates and ROM binding")
    print("NOTE: this is toolchain evidence only; no board was programmed or tested")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
