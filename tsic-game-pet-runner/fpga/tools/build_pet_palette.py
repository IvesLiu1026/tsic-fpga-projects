#!/usr/bin/env python3
"""Losslessly index the existing 16-color RGB565 pet atlas."""

from pathlib import Path


ROOT = Path(__file__).resolve().parents[2]
SOURCE = ROOT.parent / "tsic-proj2-pet-protocol" / "src" / "assets" / "player_arcade_4x32.mem"
OUTPUT = ROOT / "fpga" / "src" / "assets" / "player_pet_4bpp.mem"


def main() -> None:
    pixels = [int(word, 16) for word in SOURCE.read_text().split()]
    colors = [0, *sorted(set(pixels) - {0})]
    if len(pixels) != 4096:
        raise SystemExit(f"expected 4096 pixels, got {len(pixels)}")
    if len(colors) != 16:
        raise SystemExit(f"expected transparent + 15 colors, got {len(colors)}")
    lookup = {color: index for index, color in enumerate(colors)}
    OUTPUT.parent.mkdir(parents=True, exist_ok=True)
    OUTPUT.write_text("\n".join(f"{lookup[pixel]:X}" for pixel in pixels) + "\n")
    print(f"Wrote {OUTPUT} with {len(colors)} exact colors")


if __name__ == "__main__":
    main()
