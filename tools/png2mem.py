#!/usr/bin/env python3
from __future__ import annotations

import argparse
from pathlib import Path

from PIL import Image


ROOT = Path(__file__).resolve().parents[1]


def resolve_path(value: str) -> Path:
    path = Path(value).expanduser()
    if path.is_absolute():
        return path
    return ROOT / path


def rgb565(r: int, g: int, b: int) -> int:
    return ((r >> 3) << 11) | ((g >> 2) << 5) | (b >> 3)


def convert_png(png_path: Path, output_dir: Path) -> tuple[int, int, Path]:
    with Image.open(png_path) as image:
        rgba = image.convert("RGBA")
        width, height = rgba.size
        out_path = output_dir / f"{png_path.stem}.mem"

        with out_path.open("w", encoding="ascii", newline="\n") as out:
            for _y in range(height):
                for _x in range(width):
                    r, g, b, a = rgba.getpixel((_x, _y))
                    if a == 0:
                        r = g = b = 0
                    out.write(f"{rgb565(r, g, b):04X}\n")

    return width, height, out_path


def main() -> int:
    parser = argparse.ArgumentParser(description="Convert PNG sprites to RGB565 .mem files.")
    parser.add_argument("input_dir", nargs="?", default="tsic-proj2-coin/png")
    parser.add_argument("output_dir", nargs="?", default="tsic-proj2-coin/src/assets")
    args = parser.parse_args()

    input_dir = resolve_path(args.input_dir)
    output_dir = resolve_path(args.output_dir)

    if not input_dir.is_dir():
        raise SystemExit(f"Input folder not found: {input_dir}")

    output_dir.mkdir(parents=True, exist_ok=True)
    png_files = sorted(input_dir.glob("*.png"))
    if not png_files:
        raise SystemExit(f"No .png files found in: {input_dir}")

    for png_path in png_files:
        width, height, out_path = convert_png(png_path, output_dir)
        print(f"{png_path.name} -> {out_path.name} ({width} x {height}, RGB565)")

    print(f"Converted {len(png_files)} PNG file(s).")
    print(f"Input dir : {input_dir}")
    print(f"Output dir: {output_dir}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
