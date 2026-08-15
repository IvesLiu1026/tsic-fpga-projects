#!/usr/bin/env python3
"""Build the compact 64-slot, eight-row Pet Run 5x7 font ROM image."""

from __future__ import annotations

import argparse
from pathlib import Path


ROOT = Path(__file__).resolve().parents[2]
DEFAULT_OUTPUT = ROOT / "fpga" / "src" / "assets" / "font5x7.mem"

SLOT_BY_CHAR = {
    " ": 0,
    **{char: 1 + index for index, char in enumerate("0123456789")},
    **{char: 11 + index for index, char in enumerate("ABCDEFGHIJKLMNOPQRSTUVWXYZ")},
    "+": 37,
    "-": 38,
    "/": 39,
}

GLYPHS = {
    " ": ("00000",) * 7,
    "0": ("01110", "10001", "10011", "10101", "11001", "10001", "01110"),
    "1": ("00100", "01100", "00100", "00100", "00100", "00100", "01110"),
    "2": ("01110", "10001", "00001", "00010", "00100", "01000", "11111"),
    "3": ("11110", "00001", "00001", "01110", "00001", "00001", "11110"),
    "4": ("00010", "00110", "01010", "10010", "11111", "00010", "00010"),
    "5": ("11111", "10000", "10000", "11110", "00001", "00001", "11110"),
    "6": ("01110", "10000", "10000", "11110", "10001", "10001", "01110"),
    "7": ("11111", "00001", "00010", "00100", "01000", "01000", "01000"),
    "8": ("01110", "10001", "10001", "01110", "10001", "10001", "01110"),
    "9": ("01110", "10001", "10001", "01111", "00001", "00001", "01110"),
    "A": ("01110", "10001", "10001", "11111", "10001", "10001", "10001"),
    "B": ("11110", "10001", "10001", "11110", "10001", "10001", "11110"),
    "C": ("01111", "10000", "10000", "10000", "10000", "10000", "01111"),
    "D": ("11110", "10001", "10001", "10001", "10001", "10001", "11110"),
    "E": ("11111", "10000", "10000", "11110", "10000", "10000", "11111"),
    "F": ("11111", "10000", "10000", "11110", "10000", "10000", "10000"),
    "G": ("01111", "10000", "10000", "10111", "10001", "10001", "01111"),
    "H": ("10001", "10001", "10001", "11111", "10001", "10001", "10001"),
    "I": ("11111", "00100", "00100", "00100", "00100", "00100", "11111"),
    "J": ("00111", "00010", "00010", "00010", "10010", "10010", "01100"),
    "K": ("10001", "10010", "10100", "11000", "10100", "10010", "10001"),
    "L": ("10000", "10000", "10000", "10000", "10000", "10000", "11111"),
    "M": ("10001", "11011", "10101", "10101", "10001", "10001", "10001"),
    "N": ("10001", "11001", "10101", "10011", "10001", "10001", "10001"),
    "O": ("01110", "10001", "10001", "10001", "10001", "10001", "01110"),
    "P": ("11110", "10001", "10001", "11110", "10000", "10000", "10000"),
    "Q": ("01110", "10001", "10001", "10001", "10101", "10010", "01101"),
    "R": ("11110", "10001", "10001", "11110", "10100", "10010", "10001"),
    "S": ("01111", "10000", "10000", "01110", "00001", "00001", "11110"),
    "T": ("11111", "00100", "00100", "00100", "00100", "00100", "00100"),
    "U": ("10001", "10001", "10001", "10001", "10001", "10001", "01110"),
    "V": ("10001", "10001", "10001", "10001", "10001", "01010", "00100"),
    "W": ("10001", "10001", "10001", "10101", "10101", "10101", "01010"),
    "X": ("10001", "10001", "01010", "00100", "01010", "10001", "10001"),
    "Y": ("10001", "10001", "01010", "00100", "00100", "00100", "00100"),
    "Z": ("11111", "00001", "00010", "00100", "01000", "10000", "11111"),
    "+": ("00000", "00100", "00100", "11111", "00100", "00100", "00000"),
    "-": ("00000", "00000", "00000", "11111", "00000", "00000", "00000"),
    "/": ("00001", "00010", "00010", "00100", "01000", "01000", "10000"),
}


def build_words() -> list[int]:
    words = [0] * (64 * 8)
    if set(GLYPHS) != set(SLOT_BY_CHAR):
        missing = sorted(set(SLOT_BY_CHAR) - set(GLYPHS))
        extra = sorted(set(GLYPHS) - set(SLOT_BY_CHAR))
        raise ValueError(f"glyph map mismatch: missing={missing}, extra={extra}")

    for char, slot in SLOT_BY_CHAR.items():
        rows = GLYPHS[char]
        if len(rows) != 7:
            raise ValueError(f"{char!r} must contain seven rows")
        for row_index, row in enumerate(rows):
            if len(row) != 5 or set(row) - {"0", "1"}:
                raise ValueError(f"invalid row {row!r} in {char!r}")
            words[slot * 8 + row_index] = int(row, 2)
        words[slot * 8 + 7] = 0
    return words


def format_mem(words: list[int]) -> str:
    if len(words) != 512:
        raise ValueError(f"expected 512 ROM words, got {len(words)}")
    return "\n".join(
        " ".join(f"{word:02X}" for word in words[start : start + 8])
        for start in range(0, len(words), 8)
    ) + "\n"


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--output", type=Path, default=DEFAULT_OUTPUT)
    parser.add_argument(
        "--check",
        action="store_true",
        help="verify that the checked-in image already matches the generated data",
    )
    args = parser.parse_args()
    expected = format_mem(build_words())

    if args.check:
        actual = args.output.read_text()
        if actual != expected:
            raise SystemExit(f"{args.output} is stale; regenerate it with this script")
        print(f"PASS: {args.output} contains 512 generated font rows")
        return

    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_text(expected)
    print(f"Wrote {args.output} with 64 glyph slots x 8 rows")


if __name__ == "__main__":
    main()
