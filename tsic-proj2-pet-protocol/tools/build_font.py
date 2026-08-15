#!/usr/bin/env python3
from pathlib import Path


ROOT = Path(__file__).resolve().parents[1]
COLS = 6
ROWS = 12
PADDED_ROWS = 16
GLYPHS = [
    "0", "1", "2", "3", "4", "5", "6", "7", "8", "9", None,
    "A", "B", "C", "D", "E", "F", "G", "H", "I", "K", "L",
    "M", "N", "O", "P", "R", "S", "T", "U", "V", "J",
]


def pack_glyph(name: str | None) -> list[str]:
    lines = [] if name is None else (ROOT / "bitmap" / f"{name}.txt").read_text().splitlines()
    words = []
    for row in range(PADDED_ROWS):
        word = 0
        if row < ROWS and row < len(lines):
            for col in range(COLS):
                if col < len(lines[row]) and lines[row][col] == "#":
                    word |= 1 << (COLS - 1 - col)
        words.append(f"{word:02X}")
    return words


def main() -> None:
    output = ROOT / "src" / "assets" / "theme_font.mem"
    output.write_text("\n".join(word for glyph in GLYPHS for word in pack_glyph(glyph)) + "\n")
    print(f"Wrote {output} ({len(GLYPHS) * PADDED_ROWS} lines)")


if __name__ == "__main__":
    main()
