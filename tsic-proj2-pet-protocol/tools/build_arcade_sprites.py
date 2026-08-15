#!/usr/bin/env python3
"""Convert the generated 2x2 pet sheet into FPGA-ready 32x32 RGB565 frames."""

from __future__ import annotations

import json
from pathlib import Path

from PIL import Image


ROOT = Path(__file__).resolve().parents[1]
SOURCE = ROOT / "art/generated/arcade-pet-source.png"
SHEET_OUT = ROOT / "png/player_arcade_4x32.png"
PREVIEW_OUT = ROOT / "art/generated/arcade-pet-preview.png"
IDLE_OUT = ROOT / "png/player_arcade_idle_32.png"
ATLAS_MEM_OUT = ROOT / "src/assets/player_arcade_4x32.mem"
IDLE_MEM_OUT = ROOT / "src/assets/player_arcade_idle_32.mem"
META_OUT = ROOT / "art/generated/arcade-pet-metadata.json"

FRAME_SIZE = 32
INNER_W = 29
INNER_H = 30
FRAME_NAMES = ("idle", "run", "jump", "purge")


def is_chroma(pixel: tuple[int, int, int]) -> bool:
    red, green, blue = pixel
    return red > 35 and blue > 35 and green * 3 < red and green * 3 < blue


def extract_subject(source: Image.Image, box: tuple[int, int, int, int]) -> Image.Image:
    crop = source.crop(box).convert("RGBA")
    pixels = crop.load()
    for y in range(crop.height):
        for x in range(crop.width):
            red, green, blue, _ = pixels[x, y]
            pixels[x, y] = (red, green, blue, 0 if is_chroma((red, green, blue)) else 255)

    subject_box = crop.getbbox()
    if subject_box is None:
        raise RuntimeError(f"No sprite subject found in quadrant {box}")
    return crop.crop(subject_box)


def fit_frame(subject: Image.Image) -> Image.Image:
    scale = min(INNER_W / subject.width, INNER_H / subject.height)
    width = max(1, round(subject.width * scale))
    height = max(1, round(subject.height * scale))
    subject = subject.resize((width, height), Image.Resampling.NEAREST)

    frame = Image.new("RGBA", (FRAME_SIZE, FRAME_SIZE), (0, 0, 0, 0))
    x = (FRAME_SIZE - width) // 2
    y = FRAME_SIZE - height - 1
    frame.alpha_composite(subject, (x, y))
    return frame


def quantize_atlas(atlas: Image.Image) -> Image.Image:
    alpha = atlas.getchannel("A")
    keyed = Image.new("RGB", atlas.size, (255, 0, 255))
    keyed.paste(atlas.convert("RGB"), mask=alpha)
    paletted = keyed.quantize(colors=16, method=Image.Quantize.FASTOCTREE)
    quantized = paletted.convert("RGBA")

    qpixels = quantized.load()
    apixels = alpha.load()
    for y in range(quantized.height):
        for x in range(quantized.width):
            red, green, blue, _ = qpixels[x, y]
            if apixels[x, y] < 128 or is_chroma((red, green, blue)):
                qpixels[x, y] = (0, 0, 0, 0)
            else:
                qpixels[x, y] = (red, green, blue, 255)
    return quantized


def rgb565(pixel: tuple[int, int, int, int]) -> int:
    red, green, blue, alpha = pixel
    if alpha < 128:
        return 0
    value = ((red >> 3) << 11) | ((green >> 2) << 5) | (blue >> 3)
    return value if value != 0 else 0x0821


def write_mem(path: Path, frames: list[Image.Image]) -> None:
    lines: list[str] = []
    for frame in frames:
        for y in range(FRAME_SIZE):
            for x in range(FRAME_SIZE):
                lines.append(f"{rgb565(frame.getpixel((x, y))):04x}")
    path.write_text("\n".join(lines) + "\n", encoding="ascii")


def main() -> None:
    source = Image.open(SOURCE).convert("RGB")
    half_w = source.width // 2
    half_h = source.height // 2
    boxes = (
        (0, 0, half_w, half_h),
        (half_w, 0, source.width, half_h),
        (0, half_h, half_w, source.height),
        (half_w, half_h, source.width, source.height),
    )

    raw_subjects = [extract_subject(source, box) for box in boxes]
    frames = [fit_frame(subject) for subject in raw_subjects]

    atlas = Image.new("RGBA", (FRAME_SIZE * len(frames), FRAME_SIZE), (0, 0, 0, 0))
    for index, frame in enumerate(frames):
        atlas.alpha_composite(frame, (index * FRAME_SIZE, 0))
    atlas = quantize_atlas(atlas)
    frames = [atlas.crop((i * FRAME_SIZE, 0, (i + 1) * FRAME_SIZE, FRAME_SIZE)) for i in range(4)]

    SHEET_OUT.parent.mkdir(parents=True, exist_ok=True)
    PREVIEW_OUT.parent.mkdir(parents=True, exist_ok=True)
    ATLAS_MEM_OUT.parent.mkdir(parents=True, exist_ok=True)

    atlas.save(SHEET_OUT)
    frames[0].save(IDLE_OUT)
    atlas.resize((atlas.width * 8, atlas.height * 8), Image.Resampling.NEAREST).save(PREVIEW_OUT)
    write_mem(ATLAS_MEM_OUT, frames)
    write_mem(IDLE_MEM_OUT, [frames[0]])

    opaque_colors = {
        pixel[:3]
        for pixel in atlas.getdata()
        if pixel[3] >= 128
    }
    metadata = {
        "source": str(SOURCE.relative_to(ROOT)),
        "frame_size": [FRAME_SIZE, FRAME_SIZE],
        "frame_order": list(FRAME_NAMES),
        "source_subject_sizes": [list(subject.size) for subject in raw_subjects],
        "opaque_color_count": len(opaque_colors),
        "atlas_mem_words": FRAME_SIZE * FRAME_SIZE * len(frames),
        "idle_mem_words": FRAME_SIZE * FRAME_SIZE,
    }
    META_OUT.write_text(json.dumps(metadata, indent=2) + "\n", encoding="ascii")
    print(json.dumps(metadata, indent=2))


if __name__ == "__main__":
    main()
