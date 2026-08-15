#!/usr/bin/env python3
"""Build the BIT NUT RUSH shared-palette sprite atlases.

The generated source sheets stay in ``art/generated`` with full RGBA detail.
Production uses three deterministic, fixed-order atlases:

* eight 32x32 squirrel poses (8192 4-bit words),
* sixteen 16x16 item slots (4096 4-bit words; 13 currently occupied), and
* four 32x32 obstacles (4096 4-bit words).

Index zero is transparent.  Indices 1..15 are the exact colors implemented by
``fpga/src/video/bit_nut_palette.v``.  The PNG decoder/encoder intentionally
uses only Python's standard library so ``--check`` works on a clean lab Mac
without Pillow.  The crop, alpha-weighted downsample, shared-palette matching,
stable frame order, and byte-exact check adapt the documented World IC Cup and
Pet Protocol asset methods to this project's own generated artwork.
"""

from __future__ import annotations

import argparse
import binascii
import hashlib
import json
import struct
import zlib
from pathlib import Path
from typing import Iterable, Sequence


ROOT = Path(__file__).resolve().parents[2]

SQUIRREL_SOURCE = ROOT / "art/generated/squirrel-actions-v3.png"
ITEM_SOURCE = ROOT / "art/generated/object-atlas-v3.png"
OBSTACLE_SOURCE = ROOT / "art/generated/obstacle-atlas-v3.png"

SQUIRREL_PNG = ROOT / "art/generated/squirrel-atlas-v3-8x32.png"
ITEM_PNG = ROOT / "art/generated/item-atlas-v3-16x16.png"
OBSTACLE_PNG = ROOT / "art/generated/obstacle-atlas-v3-4x32.png"
PREVIEW_PNG = ROOT / "art/generated/sprite-atlas-v3-preview.png"
METADATA_JSON = ROOT / "art/generated/sprite-atlas-v3-metadata.json"

SIM_SQUIRREL_PNG = ROOT / "sim/assets/squirrel-atlas-v3-8x32.png"
SIM_ITEM_PNG = ROOT / "sim/assets/item-atlas-v3-16x16.png"
SIM_OBSTACLE_PNG = ROOT / "sim/assets/obstacle-atlas-v3-4x32.png"

SQUIRREL_MEM = ROOT / "fpga/src/assets/bit_nut_squirrel_8x32_4bpp.mem"
ITEM_MEM = ROOT / "fpga/src/assets/bit_nut_items_16x16_4bpp.mem"
OBSTACLE_MEM = ROOT / "fpga/src/assets/bit_nut_obstacles_4x32_4bpp.mem"

SQUIRREL_FRAMES = (
    "alert-idle",
    "run-contact",
    "run-pass",
    "run-air",
    "jump-rise",
    "double-jump",
    "fall",
    "hurt",
)
ITEM_FRAMES = (
    "coin",
    "gold",
    "shield",
    "flight",
    "magnet",
    "heal",
    "clone",
    "ghost",
    "double",
    "plus",
    "minus",
    "mirror",
    "invert",
    "reserved-13",
    "reserved-14",
    "reserved-15",
)
OBSTACLE_FRAMES = ("mine", "electric-hurdle", "stump", "laser-gate")

# Keep this table byte-for-byte aligned with bit_nut_palette.v.  Entry zero is
# only a preview color; ROM index zero is interpreted as transparent.
PALETTE = (
    (0x0B, 0x10, 0x26),
    (0x23, 0x19, 0x42),
    (0x26, 0x3B, 0x66),
    (0x2D, 0xD4, 0xBF),
    (0x8F, 0xFF, 0xD3),
    (0xF9, 0xC7, 0x4F),
    (0xF9, 0x84, 0x4A),
    (0xE6, 0x39, 0x46),
    (0xFF, 0xF1, 0xC1),
    (0x7A, 0x49, 0x30),
    (0x3A, 0x24, 0x1A),
    (0x6B, 0x7A, 0x99),
    (0xFF, 0xFF, 0xFF),
    (0xB8, 0x3B, 0xFF),
    (0x70, 0xC6, 0x5A),
    (0x18, 0x2C, 0x42),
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
        raise ValueError(f"{path}: not a PNG")

    cursor = 8
    width = height = color_type = bit_depth = interlace = None
    compressed = bytearray()
    while cursor < len(data):
        length = struct.unpack(">I", data[cursor : cursor + 4])[0]
        kind = data[cursor + 4 : cursor + 8]
        payload = data[cursor + 8 : cursor + 8 + length]
        expected_crc = struct.unpack(
            ">I", data[cursor + 8 + length : cursor + 12 + length]
        )[0]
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


def png_chunk(kind: bytes, payload: bytes) -> bytes:
    crc = binascii.crc32(kind + payload) & 0xFFFFFFFF
    return struct.pack(">I", len(payload)) + kind + payload + struct.pack(">I", crc)


def encode_rgba_png(
    width: int, height: int, pixels: Sequence[tuple[int, int, int, int]]
) -> bytes:
    if len(pixels) != width * height:
        raise ValueError("PNG pixel count does not match dimensions")
    raw = bytearray()
    for y in range(height):
        raw.append(0)  # deterministic filter: None
        for red, green, blue, alpha in pixels[y * width : (y + 1) * width]:
            raw.extend((red, green, blue, alpha))
    ihdr = struct.pack(">IIBBBBB", width, height, 8, 6, 0, 0, 0)
    return (
        b"\x89PNG\r\n\x1a\n"
        + png_chunk(b"IHDR", ihdr)
        + png_chunk(b"IDAT", zlib.compress(bytes(raw), level=9))
        + png_chunk(b"IEND", b"")
    )


def nearest_palette(red: int, green: int, blue: int) -> int:
    """Return a deterministic perceptually weighted non-transparent index."""

    best_index = 1
    best_distance = 1 << 62
    for index, (pr, pg, pb) in enumerate(PALETTE[1:], start=1):
        dr = red - pr
        dg = green - pg
        db = blue - pb
        luma = (red * 3 + green * 6 + blue) - (pr * 3 + pg * 6 + pb)
        distance = dr * dr * 3 + dg * dg * 5 + db * db * 2 + luma * luma // 8
        if distance < best_distance:
            best_distance = distance
            best_index = index
    return best_index


def grid_box(
    width: int, height: int, columns: int, rows: int, index: int
) -> tuple[int, int, int, int]:
    column = index % columns
    row = index // columns
    return (
        column * width // columns,
        row * height // rows,
        (column + 1) * width // columns,
        (row + 1) * height // rows,
    )


def subject_box(
    width: int,
    pixels: Sequence[tuple[int, int, int, int]],
    cell: tuple[int, int, int, int],
) -> tuple[int, int, int, int]:
    x0, y0, x1, y1 = cell
    hits: list[tuple[int, int]] = []
    for y in range(y0, y1):
        for x in range(x0, x1):
            if pixels[y * width + x][3] >= 24:
                hits.append((x, y))
    if not hits:
        raise ValueError(f"source cell {cell} is fully transparent")
    min_x = min(value[0] for value in hits)
    max_x = max(value[0] for value in hits) + 1
    min_y = min(value[1] for value in hits)
    max_y = max(value[1] for value in hits) + 1
    return min_x, min_y, max_x, max_y


def is_green_key_spill(red: int, green: int, blue: int, alpha: int) -> bool:
    """Reject the small lime fringe that remains around generated fur."""

    return (
        alpha < 250
        and green > 120
        and green * 100 > red * 112
        and green * 100 > blue * 128
    )


def build_frame(
    width: int,
    pixels: Sequence[tuple[int, int, int, int]],
    cell: tuple[int, int, int, int],
    target_size: int,
    bottom_align: bool,
    inner_size: int,
) -> list[int]:
    """Crop one grid cell and alpha-average it into a fixed palette frame."""

    box_x0, box_y0, box_x1, box_y1 = subject_box(width, pixels, cell)
    source_width = box_x1 - box_x0
    source_height = box_y1 - box_y0

    scale_num = min(inner_size * 1_000_000 // source_width,
                    inner_size * 1_000_000 // source_height)
    output_width = max(1, (source_width * scale_num + 500_000) // 1_000_000)
    output_height = max(1, (source_height * scale_num + 500_000) // 1_000_000)
    output_width = min(inner_size, output_width)
    output_height = min(inner_size, output_height)
    offset_x = (target_size - output_width) // 2
    offset_y = (
        target_size - output_height - 1
        if bottom_align
        else (target_size - output_height) // 2
    )

    frame = [0] * (target_size * target_size)
    for out_y in range(output_height):
        sample_y0 = box_y0 + out_y * source_height // output_height
        sample_y1 = box_y0 + (
            (out_y + 1) * source_height + output_height - 1
        ) // output_height
        sample_y1 = min(box_y1, max(sample_y0 + 1, sample_y1))
        for out_x in range(output_width):
            sample_x0 = box_x0 + out_x * source_width // output_width
            sample_x1 = box_x0 + (
                (out_x + 1) * source_width + output_width - 1
            ) // output_width
            sample_x1 = min(box_x1, max(sample_x0 + 1, sample_x1))

            alpha_sum = red_sum = green_sum = blue_sum = 0
            sample_count = 0
            for source_y in range(sample_y0, sample_y1):
                for source_x in range(sample_x0, sample_x1):
                    red, green, blue, alpha = pixels[source_y * width + source_x]
                    sample_count += 1
                    if alpha < 12 or is_green_key_spill(red, green, blue, alpha):
                        continue
                    alpha_sum += alpha
                    red_sum += red * alpha
                    green_sum += green * alpha
                    blue_sum += blue * alpha

            # Keep thin fur/energy details, but reject isolated matte dust.
            if alpha_sum < max(255, sample_count * 255 // 12):
                continue
            palette_index = nearest_palette(
                red_sum // alpha_sum,
                green_sum // alpha_sum,
                blue_sum // alpha_sum,
            )
            frame[
                (offset_y + out_y) * target_size + offset_x + out_x
            ] = palette_index
    return frame


def build_grid_atlas(
    source: Path,
    source_columns: int,
    source_rows: int,
    frame_count: int,
    target_size: int,
    bottom_align: bool,
    inner_size: int,
    output_frames: int | None = None,
) -> list[int]:
    width, height, pixels = decode_rgba_png(source)
    frames: list[list[int]] = []
    for index in range(frame_count):
        frames.append(
            build_frame(
                width,
                pixels,
                grid_box(width, height, source_columns, source_rows, index),
                target_size,
                bottom_align,
                inner_size,
            )
        )
    if output_frames is not None:
        while len(frames) < output_frames:
            frames.append([0] * (target_size * target_size))
    atlas: list[int] = []
    for frame in frames:
        atlas.extend(frame)
    return atlas


def atlas_png(atlas: Sequence[int], frame_size: int, frame_count: int) -> bytes:
    width = frame_size * frame_count
    height = frame_size
    pixels = [(0, 0, 0, 0)] * (width * height)
    for frame_index in range(frame_count):
        frame_offset = frame_index * frame_size * frame_size
        for y in range(frame_size):
            for x in range(frame_size):
                palette_index = atlas[frame_offset + y * frame_size + x]
                if palette_index != 0:
                    red, green, blue = PALETTE[palette_index]
                    pixels[y * width + frame_index * frame_size + x] = (
                        red,
                        green,
                        blue,
                        255,
                    )
    return encode_rgba_png(width, height, pixels)


def format_mem(atlas: Iterable[int]) -> bytes:
    return "".join(f"{index:X}\n" for index in atlas).encode("ascii")


def composite_preview(
    squirrel: Sequence[int], items: Sequence[int], obstacles: Sequence[int]
) -> bytes:
    width = 1024
    height = 384
    pixels: list[tuple[int, int, int, int]] = []
    for y in range(height):
        for x in range(width):
            color = PALETTE[0] if ((x // 16) ^ (y // 16)) & 1 else PALETTE[15]
            pixels.append((*color, 255))

    def paste(atlas: Sequence[int], frame_size: int, frame_count: int,
              scale: int, left: int, top: int) -> None:
        for frame_index in range(frame_count):
            frame_offset = frame_index * frame_size * frame_size
            for source_y in range(frame_size):
                for source_x in range(frame_size):
                    palette_index = atlas[
                        frame_offset + source_y * frame_size + source_x
                    ]
                    if palette_index == 0:
                        continue
                    color = (*PALETTE[palette_index], 255)
                    target_x = left + (frame_index * frame_size + source_x) * scale
                    target_y = top + source_y * scale
                    for dy in range(scale):
                        for dx in range(scale):
                            pixels[(target_y + dy) * width + target_x + dx] = color

    paste(squirrel, 32, 8, 4, 0, 8)
    paste(items, 16, 16, 4, 0, 152)
    paste(obstacles, 32, 4, 4, 256, 240)
    return encode_rgba_png(width, height, pixels)


def sha256(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


def build_outputs() -> dict[Path, bytes]:
    squirrel = build_grid_atlas(
        SQUIRREL_SOURCE, 4, 2, 8, 32, True, 30
    )
    items = build_grid_atlas(
        ITEM_SOURCE, 4, 4, 13, 16, False, 14, output_frames=16
    )
    obstacles = build_grid_atlas(
        OBSTACLE_SOURCE, 4, 1, 4, 32, True, 30
    )

    if len(squirrel) != 8 * 32 * 32:
        raise AssertionError("squirrel atlas must be 8192 nibbles")
    if len(items) != 16 * 16 * 16:
        raise AssertionError("item atlas must be 4096 nibbles")
    if len(obstacles) != 4 * 32 * 32:
        raise AssertionError("obstacle atlas must be 4096 nibbles")
    if any(squirrel[index * 1024 : (index + 1) * 1024].count(0) == 1024
           for index in range(8)):
        raise AssertionError("a squirrel frame became fully transparent")
    if any(items[index * 256 : (index + 1) * 256].count(0) == 256
           for index in range(13)):
        raise AssertionError("an item frame became fully transparent")
    if any(obstacles[index * 1024 : (index + 1) * 1024].count(0) == 1024
           for index in range(4)):
        raise AssertionError("an obstacle frame became fully transparent")

    squirrel_png = atlas_png(squirrel, 32, 8)
    item_png = atlas_png(items, 16, 16)
    obstacle_png = atlas_png(obstacles, 32, 4)
    metadata = {
        "palette_rgb888": [f"#{red:02X}{green:02X}{blue:02X}"
                           for red, green, blue in PALETTE],
        "transparent_index": 0,
        "sources": {
            str(SQUIRREL_SOURCE.relative_to(ROOT)): sha256(SQUIRREL_SOURCE),
            str(ITEM_SOURCE.relative_to(ROOT)): sha256(ITEM_SOURCE),
            str(OBSTACLE_SOURCE.relative_to(ROOT)): sha256(OBSTACLE_SOURCE),
        },
        "atlases": {
            "squirrel": {
                "frame_size": [32, 32],
                "frame_order": list(SQUIRREL_FRAMES),
                "words": len(squirrel),
                "opaque_pixels": sum(value != 0 for value in squirrel),
            },
            "items": {
                "frame_size": [16, 16],
                "frame_order": list(ITEM_FRAMES),
                "words": len(items),
                "opaque_pixels": sum(value != 0 for value in items),
            },
            "obstacles": {
                "frame_size": [32, 32],
                "frame_order": list(OBSTACLE_FRAMES),
                "words": len(obstacles),
                "opaque_pixels": sum(value != 0 for value in obstacles),
            },
        },
    }
    metadata_bytes = (
        json.dumps(metadata, indent=2, sort_keys=True) + "\n"
    ).encode("utf-8")

    return {
        SQUIRREL_PNG: squirrel_png,
        SIM_SQUIRREL_PNG: squirrel_png,
        ITEM_PNG: item_png,
        SIM_ITEM_PNG: item_png,
        OBSTACLE_PNG: obstacle_png,
        SIM_OBSTACLE_PNG: obstacle_png,
        PREVIEW_PNG: composite_preview(squirrel, items, obstacles),
        METADATA_JSON: metadata_bytes,
        SQUIRREL_MEM: format_mem(squirrel),
        ITEM_MEM: format_mem(items),
        OBSTACLE_MEM: format_mem(obstacles),
    }


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument(
        "--check",
        action="store_true",
        help="fail unless every generated atlas is byte-exact and current",
    )
    args = parser.parse_args()

    outputs = build_outputs()
    if args.check:
        stale = [
            str(path.relative_to(ROOT))
            for path, expected in outputs.items()
            if not path.exists() or path.read_bytes() != expected
        ]
        if stale:
            raise SystemExit(
                "stale sprite output(s): " + ", ".join(stale)
                + "; regenerate with fpga/tools/build_sprite_atlases.py"
            )
        print(
            "PASS: 8x32 squirrel + 16x16 item + 4x32 obstacle "
            "shared-palette atlases are current"
        )
        return

    for path, content in outputs.items():
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_bytes(content)
        print(f"Wrote {path.relative_to(ROOT)} ({len(content)} bytes)")


if __name__ == "__main__":
    main()
