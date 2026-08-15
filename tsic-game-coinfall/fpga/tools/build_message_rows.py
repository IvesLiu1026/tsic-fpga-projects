#!/usr/bin/env python3
"""Build the fixed-message 5x7 row ROM used by the FPGA renderer."""

from __future__ import annotations

import argparse
from pathlib import Path

from build_font5x7 import SLOT_BY_CHAR, build_words


ROOT = Path(__file__).resolve().parents[2]
DEFAULT_OUTPUT = ROOT / "fpga" / "src" / "assets" / "message5x7.mem"

MESSAGES = (
    "TSIC PROJECT",
    "COINFALL",
    "ANY KEY TO RUN",
    "SCORE",
    "COINS",
    "ENERGY",
    "MAGNET",
    "RUN OVER",
    "BEST",
    "COMBO",
    "FLIGHT",
    "LANDING",
    "REVERSE",
    "SLOW",
    "REPULSE",
    "STORM",
)


def build_rows() -> list[int]:
    font = build_words()
    rows = [0] * (16 * 16 * 8)
    for message_id, text in enumerate(MESSAGES):
        if len(text) > 16:
            raise ValueError(f"message {message_id} is longer than 16 characters")
        for index, char in enumerate(text):
            slot = SLOT_BY_CHAR[char]
            for row in range(8):
                address = (message_id << 7) | (index << 3) | row
                rows[address] = font[slot * 8 + row]
    return rows


def format_mem(rows: list[int]) -> str:
    return "".join(f"{row:05b}\n" for row in rows)


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--output", type=Path, default=DEFAULT_OUTPUT)
    parser.add_argument("--check", action="store_true")
    args = parser.parse_args()
    expected = format_mem(build_rows())

    if args.check:
        actual = args.output.read_text() if args.output.exists() else ""
        if actual != expected:
            raise SystemExit(f"{args.output} is stale; regenerate it with this script")
        print(f"PASS: {args.output} contains 16 fixed arcade messages")
        return

    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_text(expected)
    print(f"Wrote {args.output} with 16 fixed arcade messages")


if __name__ == "__main__":
    main()
