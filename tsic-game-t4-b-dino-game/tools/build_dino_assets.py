#!/usr/bin/env python3
"""Build the T4-B Dino Game's fixed-palette sprite and message ROMs.

This converter intentionally uses only the Python standard library.  It reads
the reviewed RGBA intermediates, checks the immutable GPT Image source hashes,
performs a documented nearest-neighbour fit, maps pixels to literal 4-bit
palettes, and writes both ROM words and visual QA artifacts.

Run without arguments to regenerate the outputs.  Run with ``--check`` to
rebuild everything in memory and compare it with the checked-in artifacts.
"""

from __future__ import annotations

import argparse
import binascii
import hashlib
import json
import struct
import sys
import zlib
from dataclasses import dataclass
from pathlib import Path
from typing import Iterable, Sequence


PROJECT_ROOT = Path(__file__).resolve().parents[1]
ALPHA_THRESHOLD = 128
ALGORITHM_VERSION = "dino-fixed-rom-v2"


@dataclass(frozen=True)
class InputGate:
    path: str
    sha256: str
    width: int
    height: int
    color_type: int


SOURCE_GATES = (
    InputGate(
        "art/source/dino-skins-gpt-image-2-v1.png",
        "ba7917c2169e20181a10f7fef221f8b84731cf8afc2df2688e1b96106d6029e9",
        1254,
        1254,
        2,
    ),
    InputGate(
        "art/source/dino-objects-gpt-image-2-v1.png",
        "117f87f17699cd31299bf16ca72792eacabdcddfbee7596136b78195a0e50419",
        1536,
        1024,
        2,
    ),
)

# These alpha files are the visually reviewed chroma-key intermediates.  Their
# hashes are gated too so a fresh, unreviewed background-removal result cannot
# silently become FPGA content.
ALPHA_GATES = (
    InputGate(
        "art/generated/dino-skins-alpha-v1.png",
        "2eb9be0e49dedcc21b1b990247efd892e5037ff3fc2907c45ad24f1323dcdc45",
        1254,
        1254,
        6,
    ),
    InputGate(
        "art/generated/dino-objects-alpha-v1.png",
        "c7316e32fb46460b64bdf584692a580b610d0dcb5c3bb888664cad698db70747",
        1536,
        1024,
        6,
    ),
)

# Index 0 is always transparent.  The remaining RGB888 values are literal and
# must be copied exactly into the renderer palette case statement.
SKIN_PALETTE: tuple[tuple[int, int, int], ...] = (
    (0x00, 0x00, 0x00),  # 0 transparent
    (0x14, 0x18, 0x17),  # 1 ink / eye
    (0xFB, 0xF8, 0xEE),  # 2 white highlight
    (0x00, 0x6B, 0x39),  # 3 green shadow
    (0x1E, 0xA4, 0x51),  # 4 green midtone
    (0x57, 0xDC, 0x86),  # 5 green highlight
    (0xA5, 0x47, 0x00),  # 6 orange shadow
    (0xF5, 0x8D, 0x05),  # 7 orange midtone
    (0xFF, 0xD2, 0x50),  # 8 orange highlight
    (0x03, 0x4A, 0xA8),  # 9 blue shadow
    (0x07, 0x8A, 0xFC),  # A blue midtone
    (0x59, 0xBF, 0xFF),  # B blue highlight
    (0x5C, 0x62, 0x60),  # C pearl shadow
    (0xB9, 0xBF, 0xBC),  # D pearl midtone
    (0xE2, 0xE2, 0xDC),  # E pearl highlight
    (0xE9, 0xDC, 0x9A),  # F shared belly / tooth cream
)

OBJECT_PALETTE: tuple[tuple[int, int, int], ...] = (
    (0x00, 0x00, 0x00),  # 0 transparent
    (0x16, 0x0E, 0x0F),  # 1 ink
    (0xF8, 0xF5, 0xE8),  # 2 white highlight
    (0x6F, 0x19, 0x03),  # 3 dark red
    (0xD9, 0x1B, 0x08),  # 4 red
    (0xFF, 0x4A, 0x0A),  # 5 orange-red
    (0x58, 0x32, 0x06),  # 6 dark brown
    (0xA8, 0x54, 0x05),  # 7 brown
    (0xE3, 0x67, 0x02),  # 8 orange
    (0xF6, 0xAD, 0x04),  # 9 gold
    (0xFF, 0xE3, 0x4D),  # A pale yellow
    (0x4B, 0x59, 0x48),  # B dark gray
    (0x9F, 0xA4, 0x9B),  # C mid gray
    (0x29, 0xA0, 0x2C),  # D leaf green
    (0x32, 0xD6, 0xD1),  # E hourglass cyan
    (0xD7, 0xDC, 0xD3),  # F light gray
)

SKIN_FRAMES = (
    "emerald_green",
    "sunset_orange",
    "cobalt_blue",
    "pearl_white",
)

OBJECT_FRAMES = (
    "red_prehistoric_berry",
    "golden_spotted_dinosaur_egg",
    "amber_fossil",
    "gray_jagged_rock",
    "fiery_red_orange_meteor",
    "cyan_hourglass",
    "yellow_shield_star",
    "empty_reserved",
)

# Slot IDs are an RTL interface: append-only unless the renderer is updated in
# the same change.  Slots 19..30 let the UI compose dynamic numbers/popups from
# the same ROM, while 31 is an explicit all-zero sentinel.
MESSAGE_TEXTS = (
    "DINO GAME",       # 0
    "PLAY",            # 1
    "CHANGE SKIN",     # 2
    "START SELECT",    # 3
    "SELECT SKIN",     # 4
    "GREEN",           # 5
    "ORANGE",          # 6
    "BLUE",            # 7
    "WHITE",           # 8
    "ENTER CONFIRM",   # 9
    "TIME",            # 10
    "SCORE",           # 11
    "BEST",            # 12
    "SHIELD",          # 13
    "PAUSED",          # 14
    "GAME OVER",       # 15
    "ENTER RETRY",     # 16
    "SKILL MENU",      # 17
    "TIME +5",         # 18
    "0",               # 19
    "1",               # 20
    "2",               # 21
    "3",               # 22
    "4",               # 23
    "5",               # 24
    "6",               # 25
    "7",               # 26
    "8",               # 27
    "9",               # 28
    "+",               # 29
    "-",               # 30
    "",                # 31 blank
)

# Verbatim 5x7 glyph rows from src/overlay/dino_ui_layer.v's font_row
# function at the time this ROM pipeline was introduced.  Within each row the
# leftmost character is x=0, matching glyph_bits[4-glyph_source_x].
GLYPH_5X7 = {
    " ": "00000_00000_00000_00000_00000_00000_00000",
    "A": "01110_10001_10001_11111_10001_10001_10001",
    "B": "11110_10001_10001_11110_10001_10001_11110",
    "C": "01111_10000_10000_10000_10000_10000_01111",
    "D": "11110_10001_10001_10001_10001_10001_11110",
    "E": "11111_10000_10000_11110_10000_10000_11111",
    "F": "11111_10000_10000_11110_10000_10000_10000",
    "G": "01111_10000_10000_10111_10001_10001_01111",
    "H": "10001_10001_10001_11111_10001_10001_10001",
    "I": "11111_00100_00100_00100_00100_00100_11111",
    "K": "10001_10010_10100_11000_10100_10010_10001",
    "L": "10000_10000_10000_10000_10000_10000_11111",
    "M": "10001_11011_10101_10101_10001_10001_10001",
    "N": "10001_11001_10101_10011_10001_10001_10001",
    "O": "01110_10001_10001_10001_10001_10001_01110",
    "P": "11110_10001_10001_11110_10000_10000_10000",
    "R": "11110_10001_10001_11110_10100_10010_10001",
    "S": "01111_10000_10000_01110_00001_00001_11110",
    "T": "11111_00100_00100_00100_00100_00100_00100",
    "U": "10001_10001_10001_10001_10001_10001_01110",
    "V": "10001_10001_10001_10001_01010_01010_00100",
    "W": "10001_10001_10001_10101_10101_11011_10001",
    "Y": "10001_01010_00100_00100_00100_00100_00100",
    "0": "01110_10001_10011_10101_11001_10001_01110",
    "1": "00100_01100_00100_00100_00100_00100_01110",
    "2": "01110_10001_00001_00010_00100_01000_11111",
    "3": "11110_00001_00001_01110_00001_00001_11110",
    "4": "00010_00110_01010_10010_11111_00010_00010",
    "5": "11111_10000_10000_11110_00001_00001_11110",
    "6": "01110_10000_10000_11110_10001_10001_01110",
    "7": "11111_00001_00010_00100_01000_01000_01000",
    "8": "01110_10001_10001_01110_10001_10001_01110",
    "9": "01110_10001_10001_01111_00001_00001_01110",
    "+": "00000_00100_00100_11111_00100_00100_00000",
    "-": "00000_00000_00000_11111_00000_00000_00000",
}


@dataclass(frozen=True)
class RgbaImage:
    width: int
    height: int
    rgba: bytes
    source_color_type: int = 6

    def pixel(self, x: int, y: int) -> tuple[int, int, int, int]:
        offset = (y * self.width + x) * 4
        return tuple(self.rgba[offset : offset + 4])  # type: ignore[return-value]


@dataclass(frozen=True)
class FrameResult:
    name: str
    indices: tuple[int, ...]
    source_cell: tuple[int, int]
    source_bbox: tuple[int, int, int, int] | None
    fitted_size: tuple[int, int]
    frame_offset: tuple[int, int]


@dataclass(frozen=True)
class MessageResult:
    text: str
    bits: tuple[int, ...]


def sha256_bytes(data: bytes) -> str:
    return hashlib.sha256(data).hexdigest()


def sha256_path(path: Path) -> str:
    digest = hashlib.sha256()
    with path.open("rb") as stream:
        for block in iter(lambda: stream.read(1024 * 1024), b""):
            digest.update(block)
    return digest.hexdigest()


def paeth_predictor(left: int, above: int, upper_left: int) -> int:
    estimate = left + above - upper_left
    left_distance = abs(estimate - left)
    above_distance = abs(estimate - above)
    upper_left_distance = abs(estimate - upper_left)
    if left_distance <= above_distance and left_distance <= upper_left_distance:
        return left
    if above_distance <= upper_left_distance:
        return above
    return upper_left


def decode_png(data: bytes, label: str) -> RgbaImage:
    """Decode non-interlaced, 8-bit RGB/RGBA PNG using the standard library."""

    if data[:8] != b"\x89PNG\r\n\x1a\n":
        raise ValueError(f"{label}: not a PNG file")

    cursor = 8
    width = height = bit_depth = color_type = interlace = None
    compressed = bytearray()
    saw_iend = False

    while cursor < len(data):
        if cursor + 12 > len(data):
            raise ValueError(f"{label}: truncated PNG chunk")
        length = struct.unpack(">I", data[cursor : cursor + 4])[0]
        chunk_type = data[cursor + 4 : cursor + 8]
        chunk_data = data[cursor + 8 : cursor + 8 + length]
        stored_crc = struct.unpack(">I", data[cursor + 8 + length : cursor + 12 + length])[0]
        actual_crc = binascii.crc32(chunk_type + chunk_data) & 0xFFFFFFFF
        if stored_crc != actual_crc:
            raise ValueError(f"{label}: bad CRC in {chunk_type.decode('ascii', 'replace')} chunk")
        cursor += 12 + length

        if chunk_type == b"IHDR":
            if len(chunk_data) != 13:
                raise ValueError(f"{label}: invalid IHDR length")
            width, height, bit_depth, color_type, compression, filtering, interlace = struct.unpack(
                ">IIBBBBB", chunk_data
            )
            if compression != 0 or filtering != 0:
                raise ValueError(f"{label}: unsupported PNG compression/filter method")
        elif chunk_type == b"IDAT":
            compressed.extend(chunk_data)
        elif chunk_type == b"IEND":
            saw_iend = True
            break

    if not saw_iend or width is None or height is None:
        raise ValueError(f"{label}: incomplete PNG")
    if bit_depth != 8 or color_type not in (2, 6) or interlace != 0:
        raise ValueError(
            f"{label}: expected non-interlaced 8-bit RGB/RGBA, got "
            f"bit_depth={bit_depth}, color_type={color_type}, interlace={interlace}"
        )

    bytes_per_pixel = 3 if color_type == 2 else 4
    stride = width * bytes_per_pixel
    inflated = zlib.decompress(bytes(compressed))
    expected_length = height * (stride + 1)
    if len(inflated) != expected_length:
        raise ValueError(
            f"{label}: decompressed length {len(inflated)} != expected {expected_length}"
        )

    previous = bytearray(stride)
    rgba = bytearray(width * height * 4)
    input_offset = 0
    output_offset = 0

    for _row in range(height):
        filter_type = inflated[input_offset]
        input_offset += 1
        filtered = inflated[input_offset : input_offset + stride]
        input_offset += stride
        reconstructed = bytearray(stride)

        for index, value in enumerate(filtered):
            left = reconstructed[index - bytes_per_pixel] if index >= bytes_per_pixel else 0
            above = previous[index]
            upper_left = previous[index - bytes_per_pixel] if index >= bytes_per_pixel else 0
            if filter_type == 0:
                predictor = 0
            elif filter_type == 1:
                predictor = left
            elif filter_type == 2:
                predictor = above
            elif filter_type == 3:
                predictor = (left + above) // 2
            elif filter_type == 4:
                predictor = paeth_predictor(left, above, upper_left)
            else:
                raise ValueError(f"{label}: unsupported PNG row filter {filter_type}")
            reconstructed[index] = (value + predictor) & 0xFF

        for x in range(width):
            source = x * bytes_per_pixel
            rgba[output_offset : output_offset + 3] = reconstructed[source : source + 3]
            rgba[output_offset + 3] = reconstructed[source + 3] if color_type == 6 else 255
            output_offset += 4
        previous = reconstructed

    return RgbaImage(width, height, bytes(rgba), color_type)


def png_chunk(chunk_type: bytes, payload: bytes) -> bytes:
    crc = binascii.crc32(chunk_type + payload) & 0xFFFFFFFF
    return struct.pack(">I", len(payload)) + chunk_type + payload + struct.pack(">I", crc)


def encode_png(image: RgbaImage) -> bytes:
    """Encode RGBA as deterministic filter-0 PNG."""

    stride = image.width * 4
    scanlines = bytearray()
    for row in range(image.height):
        scanlines.append(0)
        begin = row * stride
        scanlines.extend(image.rgba[begin : begin + stride])

    ihdr = struct.pack(">IIBBBBB", image.width, image.height, 8, 6, 0, 0, 0)
    return (
        b"\x89PNG\r\n\x1a\n"
        + png_chunk(b"IHDR", ihdr)
        + png_chunk(b"IDAT", zlib.compress(bytes(scanlines), level=9))
        + png_chunk(b"IEND", b"")
    )


def validate_gate(gate: InputGate) -> RgbaImage:
    path = PROJECT_ROOT / gate.path
    if not path.is_file():
        raise ValueError(f"missing gated input: {gate.path}")
    actual_hash = sha256_path(path)
    if actual_hash != gate.sha256:
        raise ValueError(
            f"{gate.path}: SHA-256 mismatch\n"
            f"  expected {gate.sha256}\n"
            f"  actual   {actual_hash}\n"
            "Refuse to rebuild from an unreviewed source."
        )
    image = decode_png(path.read_bytes(), gate.path)
    if (image.width, image.height, image.source_color_type) != (
        gate.width,
        gate.height,
        gate.color_type,
    ):
        raise ValueError(
            f"{gate.path}: expected {gate.width}x{gate.height} color type {gate.color_type}, "
            f"got {image.width}x{image.height} color type {image.source_color_type}"
        )
    return image


def nearest_palette_index(rgb: tuple[int, int, int], palette: Sequence[tuple[int, int, int]]) -> int:
    """Map opaque RGB to indices 1..15; index 0 is never chosen for opaque black."""

    red, green, blue = rgb
    best_index = 1
    best_distance: int | None = None
    for index in range(1, len(palette)):
        pr, pg, pb = palette[index]
        distance = (red - pr) ** 2 + (green - pg) ** 2 + (blue - pb) ** 2
        if best_distance is None or distance < best_distance:
            best_distance = distance
            best_index = index
    return best_index


def threshold_bbox(
    image: RgbaImage,
    cell_x: int,
    cell_y: int,
    cell_width: int,
    cell_height: int,
) -> tuple[int, int, int, int] | None:
    left = cell_width
    top = cell_height
    right = -1
    bottom = -1
    for y in range(cell_height):
        for x in range(cell_width):
            if image.pixel(cell_x + x, cell_y + y)[3] >= ALPHA_THRESHOLD:
                left = min(left, x)
                top = min(top, y)
                right = max(right, x)
                bottom = max(bottom, y)
    if right < left or bottom < top:
        return None
    return left, top, right + 1, bottom + 1


def rounded_ratio(numerator: int, denominator: int) -> int:
    return (numerator + denominator // 2) // denominator


def fit_dimensions(source_width: int, source_height: int, max_width: int, max_height: int) -> tuple[int, int]:
    if max_width * source_height <= max_height * source_width:
        width = max_width
        height = max(1, rounded_ratio(source_height * max_width, source_width))
    else:
        height = max_height
        width = max(1, rounded_ratio(source_width * max_height, source_height))
    return min(width, max_width), min(height, max_height)


def build_frames(
    image: RgbaImage,
    names: Sequence[str],
    columns: int,
    rows: int,
    frame_width: int,
    frame_height: int,
    palette: Sequence[tuple[int, int, int]],
    *,
    empty_indices: set[int],
    bottom_align: bool,
) -> tuple[FrameResult, ...]:
    if len(names) != columns * rows:
        raise ValueError("frame-name count does not match source grid")
    if image.width % columns or image.height % rows:
        raise ValueError("source dimensions are not exactly divisible by the requested grid")
    if len(palette) != 16:
        raise ValueError("4bpp palette must contain exactly 16 entries")

    cell_width = image.width // columns
    cell_height = image.height // rows
    results: list[FrameResult] = []

    for frame_index, name in enumerate(names):
        column = frame_index % columns
        row = frame_index // columns
        cell_x = column * cell_width
        cell_y = row * cell_height
        bbox = threshold_bbox(image, cell_x, cell_y, cell_width, cell_height)

        if frame_index in empty_indices:
            if bbox is not None:
                raise ValueError(f"{name}: reserved empty source cell contains alpha >= {ALPHA_THRESHOLD}")
            results.append(
                FrameResult(
                    name,
                    tuple(0 for _ in range(frame_width * frame_height)),
                    (column, row),
                    None,
                    (0, 0),
                    (0, 0),
                )
            )
            continue

        if bbox is None:
            raise ValueError(f"{name}: source cell is unexpectedly empty")
        bbox_left, bbox_top, bbox_right, bbox_bottom = bbox
        source_width = bbox_right - bbox_left
        source_height = bbox_bottom - bbox_top
        fitted_width, fitted_height = fit_dimensions(
            source_width,
            source_height,
            frame_width - 2,
            frame_height - 2,
        )
        offset_x = (frame_width - fitted_width) // 2
        offset_y = frame_height - 1 - fitted_height if bottom_align else (frame_height - fitted_height) // 2
        output = [0] * (frame_width * frame_height)

        for destination_y in range(fitted_height):
            # Pixel-center nearest-neighbour sampling, expressed only with integers.
            source_y = bbox_top + min(
                source_height - 1,
                ((2 * destination_y + 1) * source_height) // (2 * fitted_height),
            )
            for destination_x in range(fitted_width):
                source_x = bbox_left + min(
                    source_width - 1,
                    ((2 * destination_x + 1) * source_width) // (2 * fitted_width),
                )
                red, green, blue, alpha = image.pixel(cell_x + source_x, cell_y + source_y)
                if alpha < ALPHA_THRESHOLD:
                    palette_index = 0
                else:
                    palette_index = nearest_palette_index((red, green, blue), palette)
                output[(offset_y + destination_y) * frame_width + offset_x + destination_x] = palette_index

        if not any(output):
            raise ValueError(f"{name}: fitted frame became empty")
        results.append(
            FrameResult(
                name,
                tuple(output),
                (column, row),
                bbox,
                (fitted_width, fitted_height),
                (offset_x, offset_y),
            )
        )

    return tuple(results)


def mem_bytes(frames: Sequence[FrameResult]) -> bytes:
    return "".join(f"{index:x}\n" for frame in frames for index in frame.indices).encode("ascii")


def build_messages() -> tuple[MessageResult, ...]:
    slot_width = 128
    slot_height = 8
    glyph_width = 5
    glyph_height = 7
    glyph_stride = 6

    if len(MESSAGE_TEXTS) != 32:
        raise ValueError("message ROM requires exactly 32 fixed slots")
    for character, encoded_rows in GLYPH_5X7.items():
        rows = encoded_rows.split("_")
        if len(character) != 1 or len(rows) != glyph_height:
            raise ValueError(f"invalid 5x7 glyph declaration for {character!r}")
        if any(len(row) != glyph_width or set(row) - {"0", "1"} for row in rows):
            raise ValueError(f"invalid 5x7 glyph bits for {character!r}")

    messages: list[MessageResult] = []
    for message_id, text in enumerate(MESSAGE_TEXTS):
        unsupported = sorted(set(text) - set(GLYPH_5X7))
        if unsupported:
            raise ValueError(f"message {message_id} uses unsupported glyphs: {unsupported}")
        rendered_width = 0 if not text else (len(text) - 1) * glyph_stride + glyph_width
        if rendered_width > slot_width:
            raise ValueError(
                f"message {message_id} ({text!r}) needs {rendered_width}px, exceeds {slot_width}px"
            )

        bits = [0] * (slot_width * slot_height)
        for row in range(glyph_height):
            for character_index, character in enumerate(text):
                row_pattern = GLYPH_5X7[character].split("_")[row]
                glyph_x0 = character_index * glyph_stride
                for glyph_x, bit in enumerate(row_pattern):
                    bits[row * slot_width + glyph_x0 + glyph_x] = int(bit)

        # The eighth row is intentionally blank.  It gives the renderer a
        # power-of-two 8-row slot and makes the concatenated address exact.
        if any(bits[7 * slot_width :]):
            raise ValueError(f"message {message_id}: reserved row 7 is not blank")
        messages.append(MessageResult(text, tuple(bits)))

    if any(messages[31].bits):
        raise ValueError("message slot 31 must be entirely blank")
    return tuple(messages)


def message_mem_bytes(messages: Sequence[MessageResult]) -> bytes:
    return "".join(f"{bit}\n" for message in messages for bit in message.bits).encode("ascii")


def message_atlas_image(messages: Sequence[MessageResult]) -> RgbaImage:
    """Stack message slots vertically so atlas y == message_id * 8 + row."""

    width = 128
    slot_height = 8
    height = len(messages) * slot_height
    rgba = bytearray(width * height * 4)
    for message_id, message in enumerate(messages):
        for row in range(slot_height):
            for x in range(width):
                if message.bits[row * width + x]:
                    destination = ((message_id * slot_height + row) * width + x) * 4
                    rgba[destination : destination + 4] = bytes((0xF7, 0xF4, 0xE8, 0xFF))
    return RgbaImage(width, height, bytes(rgba))


def message_preview_image(messages: Sequence[MessageResult], scale: int = 3) -> RgbaImage:
    """Lay the 32 slots out as a compact 2x16 QA contact sheet."""

    columns = 2
    rows = (len(messages) + columns - 1) // columns
    slot_width = 128
    slot_height = 8
    margin = scale
    gap = scale
    scaled_width = slot_width * scale
    scaled_height = slot_height * scale
    width = margin * 2 + columns * scaled_width + (columns - 1) * gap
    height = margin * 2 + rows * scaled_height + (rows - 1) * gap
    rgba = bytearray(width * height * 4)

    background = (0x12, 0x16, 0x22, 0xFF)
    rgba[:] = bytes(background) * (width * height)
    cell_colors = ((0x1D, 0x21, 0x30, 0xFF), (0x25, 0x2A, 0x3C, 0xFF))
    ink = (0xF7, 0xF4, 0xE8, 0xFF)

    for message_id, message in enumerate(messages):
        column = message_id % columns
        row = message_id // columns
        base_x = margin + column * (scaled_width + gap)
        base_y = margin + row * (scaled_height + gap)
        cell_color = cell_colors[message_id & 1]

        for destination_y in range(base_y, base_y + scaled_height):
            begin = (destination_y * width + base_x) * 4
            rgba[begin : begin + scaled_width * 4] = bytes(cell_color) * scaled_width

        for source_y in range(slot_height):
            for source_x in range(slot_width):
                if not message.bits[source_y * slot_width + source_x]:
                    continue
                for repeat_y in range(scale):
                    destination_y = base_y + source_y * scale + repeat_y
                    for repeat_x in range(scale):
                        destination_x = base_x + source_x * scale + repeat_x
                        destination = (destination_y * width + destination_x) * 4
                        rgba[destination : destination + 4] = bytes(ink)

    return RgbaImage(width, height, bytes(rgba))


def message_frame_metadata(messages: Sequence[MessageResult]) -> list[dict[str, object]]:
    slot_width = 128
    slot_height = 8
    words_per_slot = slot_width * slot_height
    records: list[dict[str, object]] = []
    for message_id, message in enumerate(messages):
        xs = [index % slot_width for index, bit in enumerate(message.bits) if bit]
        ys = [index // slot_width for index, bit in enumerate(message.bits) if bit]
        bbox = [min(xs), min(ys), max(xs) + 1, max(ys) + 1] if xs else None
        records.append(
            {
                "id": message_id,
                "text": message.text,
                "base_address": message_id * words_per_slot,
                "word_count": words_per_slot,
                "set_bits": sum(message.bits),
                "ink_bbox_xyxy_exclusive": bbox,
            }
        )
    return records


def message_metadata(
    messages: Sequence[MessageResult],
    message_mem: bytes,
    atlas: RgbaImage,
    preview: RgbaImage,
) -> dict[str, object]:
    canonical_glyphs = json.dumps(GLYPH_5X7, sort_keys=True, separators=(",", ":")).encode("ascii")
    return {
        "schema_version": 1,
        "algorithm_version": ALGORITHM_VERSION,
        "glyph_lineage": "src/overlay/dino_ui_layer.v font_row 5x7 patterns",
        "glyph_table_sha256": sha256_bytes(canonical_glyphs),
        "layout": {
            "slot_count": 32,
            "slot_size": [128, 8],
            "word_width_bits": 1,
            "rom_words": 32768,
            "payload_bits": 32768,
            "character_size": [5, 7],
            "character_stride_x": 6,
            "text_origin": [0, 0],
            "reserved_blank_row": 7,
            "address_concatenation": "{message_id[4:0], row[2:0], x[6:0]}",
            "address_formula": "message_id * 1024 + row * 128 + x",
            "bit_meaning": {"0": "blank", "1": "ink"},
        },
        "rom": {
            "path": "src/assets/dino_message_1bpp.mem",
            "sha256": sha256_bytes(message_mem),
            "bytes_as_text": len(message_mem),
        },
        "atlas": {
            "path": "art/generated/dino_message_1bpp_atlas.png",
            "size": [atlas.width, atlas.height],
            "raw_rgba_sha256": raw_pixel_sha256(atlas),
        },
        "preview": {
            "path": "art/generated/dino_message_1bpp_preview.png",
            "size": [preview.width, preview.height],
            "raw_rgba_sha256": raw_pixel_sha256(preview),
        },
        "messages": message_frame_metadata(messages),
    }


def atlas_image(
    frames: Sequence[FrameResult],
    frame_width: int,
    frame_height: int,
    palette: Sequence[tuple[int, int, int]],
) -> RgbaImage:
    width = len(frames) * frame_width
    rgba = bytearray(width * frame_height * 4)
    for frame_index, frame in enumerate(frames):
        for y in range(frame_height):
            for x in range(frame_width):
                palette_index = frame.indices[y * frame_width + x]
                red, green, blue = palette[palette_index]
                destination = (y * width + frame_index * frame_width + x) * 4
                rgba[destination : destination + 4] = bytes(
                    (red, green, blue, 0 if palette_index == 0 else 255)
                )
    return RgbaImage(width, frame_height, bytes(rgba))


def preview_image(
    frames: Sequence[FrameResult],
    frame_width: int,
    frame_height: int,
    palette: Sequence[tuple[int, int, int]],
    scale: int,
) -> RgbaImage:
    margin = scale
    gap = scale
    scaled_width = frame_width * scale
    scaled_height = frame_height * scale
    width = margin * 2 + len(frames) * scaled_width + (len(frames) - 1) * gap
    height = margin * 2 + scaled_height
    rgba = bytearray(width * height * 4)

    # Fixed checkerboard makes transparency visible without introducing another
    # source asset.  Tiles are one enlarged source pixel wide.
    checker = ((0x1D, 0x21, 0x30), (0x2B, 0x31, 0x44))
    for y in range(height):
        for x in range(width):
            red, green, blue = checker[((x // scale) + (y // scale)) & 1]
            offset = (y * width + x) * 4
            rgba[offset : offset + 4] = bytes((red, green, blue, 255))

    for frame_index, frame in enumerate(frames):
        base_x = margin + frame_index * (scaled_width + gap)
        base_y = margin
        for source_y in range(frame_height):
            for source_x in range(frame_width):
                palette_index = frame.indices[source_y * frame_width + source_x]
                if palette_index == 0:
                    continue
                red, green, blue = palette[palette_index]
                for repeat_y in range(scale):
                    destination_y = base_y + source_y * scale + repeat_y
                    for repeat_x in range(scale):
                        destination_x = base_x + source_x * scale + repeat_x
                        offset = (destination_y * width + destination_x) * 4
                        rgba[offset : offset + 4] = bytes((red, green, blue, 255))
    return RgbaImage(width, height, bytes(rgba))


def raw_pixel_sha256(image: RgbaImage) -> str:
    header = struct.pack(">II", image.width, image.height)
    return sha256_bytes(header + image.rgba)


def frame_metadata(
    frames: Sequence[FrameResult],
    frame_width: int,
    frame_height: int,
) -> list[dict[str, object]]:
    words_per_frame = frame_width * frame_height
    records: list[dict[str, object]] = []
    for index, frame in enumerate(frames):
        records.append(
            {
                "id": index,
                "name": frame.name,
                "source_cell_column_row": list(frame.source_cell),
                "source_bbox_xyxy_exclusive": list(frame.source_bbox) if frame.source_bbox else None,
                "fitted_size": list(frame.fitted_size),
                "frame_offset": list(frame.frame_offset),
                "base_address": index * words_per_frame,
                "word_count": words_per_frame,
                "nontransparent_pixels": sum(value != 0 for value in frame.indices),
                "used_palette_indices": sorted(set(frame.indices) - {0}),
            }
        )
    return records


def palette_metadata(palette: Sequence[tuple[int, int, int]]) -> list[dict[str, object]]:
    return [
        {
            "index": index,
            "hex_rgb888": f"#{red:02X}{green:02X}{blue:02X}",
            "rgb888": [red, green, blue],
            "transparent": index == 0,
        }
        for index, (red, green, blue) in enumerate(palette)
    ]


def expected_outputs() -> dict[str, bytes]:
    # Decode and verify all immutable inputs first, including source PNGs that
    # are retained for lineage but are not fed directly into quantization.
    for gate in SOURCE_GATES:
        validate_gate(gate)
    alpha_images = {gate.path: validate_gate(gate) for gate in ALPHA_GATES}

    skin_frames = build_frames(
        alpha_images["art/generated/dino-skins-alpha-v1.png"],
        SKIN_FRAMES,
        2,
        2,
        32,
        32,
        SKIN_PALETTE,
        empty_indices=set(),
        bottom_align=True,
    )
    object_frames = build_frames(
        alpha_images["art/generated/dino-objects-alpha-v1.png"],
        OBJECT_FRAMES,
        4,
        2,
        16,
        16,
        OBJECT_PALETTE,
        empty_indices={7},
        bottom_align=False,
    )
    messages = build_messages()

    skin_mem = mem_bytes(skin_frames)
    object_mem = mem_bytes(object_frames)
    message_mem = message_mem_bytes(messages)
    if len(skin_mem.splitlines()) != 4096:
        raise ValueError("skin ROM must contain exactly 4096 4-bit words")
    if len(object_mem.splitlines()) != 2048:
        raise ValueError("object ROM must contain exactly 2048 4-bit words")
    message_lines = message_mem.splitlines()
    if len(message_lines) != 32768 or set(message_lines) - {b"0", b"1"}:
        raise ValueError("message ROM must contain exactly 32768 one-bit words")
    if any(messages[31].bits):
        raise ValueError("message ROM slot 31 must contain exactly 1024 zero words")

    skin_atlas = atlas_image(skin_frames, 32, 32, SKIN_PALETTE)
    object_atlas = atlas_image(object_frames, 16, 16, OBJECT_PALETTE)
    skin_preview = preview_image(skin_frames, 32, 32, SKIN_PALETTE, 8)
    object_preview = preview_image(object_frames, 16, 16, OBJECT_PALETTE, 8)
    message_atlas = message_atlas_image(messages)
    message_preview = message_preview_image(messages)
    message_metadata_record = message_metadata(
        messages,
        message_mem,
        message_atlas,
        message_preview,
    )
    message_metadata_bytes = (
        json.dumps(message_metadata_record, indent=2, sort_keys=True) + "\n"
    ).encode("utf-8")

    binary_outputs: dict[str, bytes] = {
        "src/assets/dino_skin_4bpp.mem": skin_mem,
        "src/assets/dino_object_4bpp.mem": object_mem,
        "src/assets/dino_message_1bpp.mem": message_mem,
        "art/generated/dino_skin_4bpp_atlas.png": encode_png(skin_atlas),
        "art/generated/dino_skin_4bpp_preview.png": encode_png(skin_preview),
        "art/generated/dino_object_4bpp_atlas.png": encode_png(object_atlas),
        "art/generated/dino_object_4bpp_preview.png": encode_png(object_preview),
        "art/generated/dino_message_1bpp_atlas.png": encode_png(message_atlas),
        "art/generated/dino_message_1bpp_preview.png": encode_png(message_preview),
        "art/generated/dino_message_1bpp_metadata.json": message_metadata_bytes,
    }

    metadata = {
        "schema_version": 2,
        "algorithm_version": ALGORITHM_VERSION,
        "determinism": {
            "alpha_threshold_inclusive": ALPHA_THRESHOLD,
            "crop": "per-cell bounding box of alpha >= threshold",
            "fit": "aspect-preserving within one-pixel frame padding",
            "sampling": "integer pixel-center nearest-neighbour",
            "quantization": "nearest literal RGB888 palette entry by squared RGB distance; lowest-index tie",
            "dithering": False,
            "skin_alignment": "horizontal center, one-pixel bottom padding",
            "object_alignment": "horizontal and vertical center",
            "message_rasterization": "literal 5x7 rows at x=character_index*6; row 7 blank",
        },
        "inputs": [
            {
                "path": gate.path,
                "sha256": gate.sha256,
                "size": [gate.width, gate.height],
                "png_color_type": gate.color_type,
                "role": "immutable_gpt_image_source" if gate in SOURCE_GATES else "reviewed_alpha_intermediate",
            }
            for gate in (*SOURCE_GATES, *ALPHA_GATES)
        ],
        "skin": {
            "source_grid": [2, 2],
            "frame_size": [32, 32],
            "frame_count": 4,
            "word_width_bits": 4,
            "rom_words": 4096,
            "payload_bits": 16384,
            "rom_path": "src/assets/dino_skin_4bpp.mem",
            "address_formula": "skin_id * 1024 + y * 32 + x",
            "palette": palette_metadata(SKIN_PALETTE),
            "frames": frame_metadata(skin_frames, 32, 32),
        },
        "object": {
            "source_grid": [4, 2],
            "frame_size": [16, 16],
            "frame_count": 8,
            "word_width_bits": 4,
            "rom_words": 2048,
            "payload_bits": 8192,
            "rom_path": "src/assets/dino_object_4bpp.mem",
            "address_formula": "object_type * 256 + y * 16 + x",
            "palette": palette_metadata(OBJECT_PALETTE),
            "frames": frame_metadata(object_frames, 16, 16),
        },
        "message": message_metadata_record,
        "outputs": {
            path: {
                "sha256": sha256_bytes(content),
                "bytes": len(content),
            }
            for path, content in binary_outputs.items()
            if not path.endswith(".png")
        }
        | {
            "art/generated/dino_skin_4bpp_atlas.png": {
                "size": [skin_atlas.width, skin_atlas.height],
                "raw_rgba_sha256": raw_pixel_sha256(skin_atlas),
            },
            "art/generated/dino_skin_4bpp_preview.png": {
                "size": [skin_preview.width, skin_preview.height],
                "raw_rgba_sha256": raw_pixel_sha256(skin_preview),
            },
            "art/generated/dino_object_4bpp_atlas.png": {
                "size": [object_atlas.width, object_atlas.height],
                "raw_rgba_sha256": raw_pixel_sha256(object_atlas),
            },
            "art/generated/dino_object_4bpp_preview.png": {
                "size": [object_preview.width, object_preview.height],
                "raw_rgba_sha256": raw_pixel_sha256(object_preview),
            },
            "art/generated/dino_message_1bpp_atlas.png": {
                "size": [message_atlas.width, message_atlas.height],
                "raw_rgba_sha256": raw_pixel_sha256(message_atlas),
            },
            "art/generated/dino_message_1bpp_preview.png": {
                "size": [message_preview.width, message_preview.height],
                "raw_rgba_sha256": raw_pixel_sha256(message_preview),
            },
        },
    }
    metadata_bytes = (json.dumps(metadata, indent=2, sort_keys=True) + "\n").encode("utf-8")
    binary_outputs["art/generated/dino_assets_metadata.json"] = metadata_bytes
    return binary_outputs


def png_semantically_equal(actual: bytes, expected: bytes, label: str) -> bool:
    actual_image = decode_png(actual, label)
    expected_image = decode_png(expected, f"expected {label}")
    return (
        actual_image.width == expected_image.width
        and actual_image.height == expected_image.height
        and actual_image.rgba == expected_image.rgba
    )


def check_outputs(outputs: dict[str, bytes]) -> bool:
    failures: list[str] = []
    for relative_path, expected in outputs.items():
        path = PROJECT_ROOT / relative_path
        if not path.is_file():
            failures.append(f"missing: {relative_path}")
            continue
        actual = path.read_bytes()
        if relative_path.endswith(".png"):
            try:
                matches = png_semantically_equal(actual, expected, relative_path)
            except (ValueError, zlib.error) as error:
                failures.append(f"invalid PNG {relative_path}: {error}")
                continue
        else:
            matches = actual == expected
        if not matches:
            failures.append(f"stale: {relative_path}")

    if failures:
        print("Dino asset check failed:", file=sys.stderr)
        for failure in failures:
            print(f"  - {failure}", file=sys.stderr)
        print("Run scripts/build_assets.sh to regenerate.", file=sys.stderr)
        return False

    print(
        "Dino assets are fresh: 4 skin frames / 4096 words, "
        "8 object frames / 2048 words, and 32 message slots / 32768 words; "
        "sprite index 0 and message bit 0 are blank."
    )
    return True


def write_outputs(outputs: dict[str, bytes]) -> None:
    for relative_path, content in outputs.items():
        path = PROJECT_ROOT / relative_path
        path.parent.mkdir(parents=True, exist_ok=True)
        temporary = path.with_name(path.name + ".tmp")
        temporary.write_bytes(content)
        temporary.replace(path)
        print(f"wrote {relative_path}")


def parse_args(argv: Iterable[str] | None = None) -> argparse.Namespace:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument(
        "--check",
        action="store_true",
        help="verify gated inputs and compare every generated output without writing",
    )
    return parser.parse_args(argv)


def main(argv: Iterable[str] | None = None) -> int:
    args = parse_args(argv)
    try:
        outputs = expected_outputs()
        if args.check:
            return 0 if check_outputs(outputs) else 1
        write_outputs(outputs)
        print("Dino asset build complete. Run again with --check for freshness verification.")
        return 0
    except (OSError, ValueError, zlib.error) as error:
        print(f"error: {error}", file=sys.stderr)
        return 1


if __name__ == "__main__":
    raise SystemExit(main())
