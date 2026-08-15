#!/usr/bin/env python3
"""Build the five-player, two-frame 4-bpp FPGA sprite atlas.

The source PNGs are 128x128 presentation sprites.  The FPGA consumes ten
32x32 frames in this stable order:

    goalkeeper, defender, midfielder, forward, captain
    (idle followed by kick for each player)

Index zero is transparent and indices 1..15 use the fixed palette mirrored in
``coinfall_renderer.v``.  A tiny PNG reader is kept here deliberately so the
asset can be rebuilt on the lab Mac without Pillow or another Python package.
"""

from __future__ import annotations

import argparse
import binascii
import struct
import zlib
from pathlib import Path


ROOT = Path(__file__).resolve().parents[2]
SOURCE_DIR = ROOT / "sim" / "assets" / "players"
DEFAULT_OUTPUT = ROOT / "fpga" / "src" / "assets" / "player_pet_4bpp.mem"

PLAYERS = ("goalkeeper", "defender", "midfielder", "forward", "captain")
POSES = ("idle", "kick")

# Transparent plus a shared football-kit palette.  Do not add the former
# purple/magenta cutout key: source pixels in that hue family are discarded.
PALETTE = (
    (0x00, 0x00, 0x00),  # 0 transparent (RGB value is unused)
    (0x16, 0x14, 0x1F),  # 1 outline / boots
    (0x43, 0x2B, 0x22),  # 2 hair
    (0x9B, 0x5A, 0x39),  # 3 skin shadow
    (0xF1, 0xB1, 0x70),  # 4 skin
    (0xF2, 0xEC, 0xD9),  # 5 white
    (0x8F, 0x1F, 0x24),  # 6 dark red
    (0xE3, 0x38, 0x22),  # 7 red
    (0xF2, 0xC8, 0x35),  # 8 yellow
    (0x16, 0x70, 0x3E),  # 9 dark green
    (0x31, 0xB4, 0x5A),  # A green
    (0x14, 0x48, 0x91),  # B dark blue
    (0x24, 0x82, 0xCE),  # C blue
    (0xDD, 0x68, 0x98),  # D pink
    (0x85, 0x91, 0xA1),  # E cool grey
    (0x6F, 0x46, 0x2D),  # F light hair / warm detail
)


def paeth(a: int, b: int, c: int) -> int:
    estimate = a + b - c
    da = abs(estimate - a)
    db = abs(estimate - b)
    dc = abs(estimate - c)
    if da <= db and da <= dc:
        return a
    return b if db <= dc else c


def decode_rgba_png(path: Path) -> tuple[int, int, list[tuple[int, int, int, int]]]:
    """Decode an 8-bit, non-interlaced RGB/RGBA PNG using stdlib only."""

    data = path.read_bytes()
    if data[:8] != b"\x89PNG\r\n\x1a\n":
        raise ValueError(f"{path} is not a PNG")

    cursor = 8
    width = height = color_type = bit_depth = interlace = None
    compressed = bytearray()
    while cursor < len(data):
        length = struct.unpack(">I", data[cursor : cursor + 4])[0]
        kind = data[cursor + 4 : cursor + 8]
        payload = data[cursor + 8 : cursor + 8 + length]
        expected_crc = struct.unpack(">I", data[cursor + 8 + length : cursor + 12 + length])[0]
        if binascii.crc32(kind + payload) & 0xFFFFFFFF != expected_crc:
            raise ValueError(f"{path}: bad {kind!r} CRC")
        cursor += 12 + length
        if kind == b"IHDR":
            width, height, bit_depth, color_type, _, _, interlace = struct.unpack(
                ">IIBBBBB", payload
            )
        elif kind == b"IDAT":
            compressed.extend(payload)
        elif kind == b"IEND":
            break

    if bit_depth != 8 or color_type not in (2, 6) or interlace != 0:
        raise ValueError(
            f"{path}: expected non-interlaced 8-bit RGB/RGBA, got "
            f"depth={bit_depth}, type={color_type}, interlace={interlace}"
        )
    assert width is not None and height is not None
    channels = 4 if color_type == 6 else 3
    stride = width * channels
    raw = zlib.decompress(bytes(compressed))
    if len(raw) != height * (stride + 1):
        raise ValueError(f"{path}: unexpected decompressed length")

    previous = bytearray(stride)
    rows: list[bytearray] = []
    offset = 0
    for _ in range(height):
        filter_kind = raw[offset]
        source = raw[offset + 1 : offset + stride + 1]
        offset += stride + 1
        row = bytearray(stride)
        for index, value in enumerate(source):
            left = row[index - channels] if index >= channels else 0
            above = previous[index]
            upper_left = previous[index - channels] if index >= channels else 0
            if filter_kind == 0:
                decoded = value
            elif filter_kind == 1:
                decoded = value + left
            elif filter_kind == 2:
                decoded = value + above
            elif filter_kind == 3:
                decoded = value + ((left + above) >> 1)
            elif filter_kind == 4:
                decoded = value + paeth(left, above, upper_left)
            else:
                raise ValueError(f"{path}: unsupported PNG filter {filter_kind}")
            row[index] = decoded & 0xFF
        rows.append(row)
        previous = row

    pixels: list[tuple[int, int, int, int]] = []
    for row in rows:
        for x in range(width):
            start = x * channels
            red, green, blue = row[start : start + 3]
            alpha = row[start + 3] if channels == 4 else 255
            pixels.append((red, green, blue, alpha))
    return width, height, pixels


def is_purple_key(red: int, green: int, blue: int) -> bool:
    """Recognize the magenta/purple matte left around generated cutouts."""

    return (
        red >= 36
        and blue >= 42
        and blue * 4 >= red * 3
        and red > green * 5 // 4
        and blue > green * 5 // 4
        and red + blue > green * 3 + 28
    )


def nearest_palette(red: int, green: int, blue: int) -> int:
    """Return a deterministic, perceptually weighted palette index."""

    best_index = 1
    best_distance = 1 << 62
    for index, (pr, pg, pb) in enumerate(PALETTE[1:], start=1):
        dr = red - pr
        dg = green - pg
        db = blue - pb
        # Green matters most to perceived brightness; a small luma term stops
        # saturated kit colours from swallowing dark outlines.
        luma = (red * 3 + green * 6 + blue) - (pr * 3 + pg * 6 + pb)
        distance = dr * dr * 3 + dg * dg * 5 + db * db * 2 + luma * luma // 8
        if distance < best_distance:
            best_distance = distance
            best_index = index
    return best_index


def build_frame(path: Path) -> list[int]:
    width, height, pixels = decode_rgba_png(path)
    if (width, height) != (128, 128):
        raise ValueError(f"{path}: expected 128x128 source, got {width}x{height}")

    result: list[int] = []
    for output_y in range(32):
        for output_x in range(32):
            alpha_sum = red_sum = green_sum = blue_sum = 0
            for dy in range(4):
                for dx in range(4):
                    red, green, blue, alpha = pixels[
                        (output_y * 4 + dy) * width + output_x * 4 + dx
                    ]
                    if alpha < 24 or is_purple_key(red, green, blue):
                        continue
                    alpha_sum += alpha
                    red_sum += red * alpha
                    green_sum += green * alpha
                    blue_sum += blue * alpha
            # Keep thin hair/boot outlines while rejecting isolated matte dust.
            if alpha_sum < 255 * 2:
                result.append(0)
            else:
                result.append(
                    nearest_palette(
                        red_sum // alpha_sum,
                        green_sum // alpha_sum,
                        blue_sum // alpha_sum,
                    )
                )
    if len(result) != 1024:
        raise AssertionError("frame size changed")
    return result


def build_atlas() -> list[int]:
    atlas: list[int] = []
    for player in PLAYERS:
        for pose in POSES:
            atlas.extend(build_frame(SOURCE_DIR / f"{player}-{pose}.png"))
    if len(atlas) != 10 * 32 * 32:
        raise AssertionError("atlas must contain ten 32x32 frames")
    return atlas


def format_mem(atlas: list[int]) -> str:
    return "".join(f"{index:X}\n" for index in atlas)


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--output", type=Path, default=DEFAULT_OUTPUT)
    parser.add_argument("--check", action="store_true")
    args = parser.parse_args()
    expected = format_mem(build_atlas())

    if args.check:
        actual = args.output.read_text() if args.output.exists() else ""
        if actual != expected:
            raise SystemExit(f"{args.output} is stale; regenerate it with this script")
        print(f"PASS: {args.output} contains five players x idle/kick (10240 nibbles)")
        return

    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_text(expected)
    print(f"Wrote {args.output} with five players x idle/kick (10240 nibbles)")


if __name__ == "__main__":
    main()
