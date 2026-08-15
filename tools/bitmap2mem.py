#!/usr/bin/env python3
from __future__ import annotations

import argparse
from pathlib import Path


ROOT = Path(__file__).resolve().parents[1]
COLS = 6
ROWS = 12
PADDED_ROWS = 16


def resolve_path(value: str) -> Path:
    path = Path(value).expanduser()
    if path.is_absolute():
        return path
    return ROOT / path


def pack_glyph(input_dir: Path, basename: str | None) -> list[str]:
    lines: list[str] = []
    if basename is not None:
        glyph_path = input_dir / f"{basename}.txt"
        if not glyph_path.is_file():
            raise SystemExit(f"Missing glyph file: {glyph_path}")
        lines = glyph_path.read_text(encoding="utf-8").splitlines()

    words: list[str] = []
    for row in range(PADDED_ROWS):
        word = 0
        if row < ROWS and row < len(lines):
            line = lines[row]
            for col in range(COLS):
                if col < len(line) and line[col] == "#":
                    word |= 1 << (COLS - 1 - col)
        words.append(f"{word:02X}")
    return words


def write_mem(path: Path, input_dir: Path, glyphs: list[str | None]) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    with path.open("w", encoding="ascii", newline="\n") as out:
        for glyph in glyphs:
            for word in pack_glyph(input_dir, glyph):
                out.write(f"{word}\n")
    print(f"Wrote {path} ({len(glyphs) * PADDED_ROWS} lines).")


def main() -> int:
    parser = argparse.ArgumentParser(description="Pack 6x12 bitmap text glyphs into .mem font ROMs.")
    parser.add_argument("input_dir", nargs="?", default="tsic-proj2-coin/bitmap")
    parser.add_argument("digit_file", nargs="?", default="tsic-proj2-coin/src/assets/font.mem")
    parser.add_argument("res_file", nargs="?", default="tsic-proj2-coin/src/assets/res_font.mem")
    args = parser.parse_args()

    input_dir = resolve_path(args.input_dir)
    digit_file = resolve_path(args.digit_file)
    res_file = resolve_path(args.res_file)

    if not input_dir.is_dir():
        raise SystemExit(f"Input folder not found: {input_dir}")

    digit_glyphs = [str(digit) for digit in range(10)]

    res_glyphs: list[str | None] = [None] * 32
    for digit in range(10):
        res_glyphs[digit] = str(digit)
    for offset, letter in enumerate(["B", "C", "E", "I", "M", "O", "P", "R", "S", "T", "U"]):
        res_glyphs[11 + offset] = letter

    write_mem(digit_file, input_dir, digit_glyphs)
    write_mem(res_file, input_dir, res_glyphs)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
