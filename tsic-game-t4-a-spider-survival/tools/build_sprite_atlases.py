#!/usr/bin/env python3
"""Build deterministic shared-palette 4bpp atlases from GPT Image 2 sources."""

from __future__ import annotations

import argparse
import hashlib
import json
from dataclasses import dataclass
from io import BytesIO
from pathlib import Path

try:
    from PIL import Image, ImageDraw
except ImportError as error:  # pragma: no cover - dependency diagnostic
    raise SystemExit("Pillow is required to build SPIDER SURVIVAL assets") from error


ROOT = Path(__file__).resolve().parents[1]

# Index zero is transparent. Remaining entries are fixed so Python and Verilog
# can share one tiny palette without runtime color quantization.
PALETTE = (
    (255, 0, 255),
    (3, 6, 17),
    (11, 16, 32),
    (28, 35, 64),
    (48, 58, 92),
    (89, 100, 123),
    (154, 163, 179),
    (244, 246, 242),
    (21, 58, 165),
    (42, 109, 221),
    (138, 21, 56),
    (226, 58, 69),
    (243, 161, 119),
    (255, 211, 61),
    (57, 217, 237),
    (155, 68, 232),
)


@dataclass(frozen=True)
class AtlasSpec:
    name: str
    source: Path
    source_sha256: str
    frame_width: int
    frame_height: int
    inner_width: int
    inner_height: int
    bottom_align: bool
    order: tuple[str, ...]
    mem_output: Path
    atlas_output: Path
    preview_output: Path


SPECS = (
    AtlasSpec(
        name="character",
        source=ROOT / "art/source/characters-gpt-image-2-v1.png",
        source_sha256="74989cca9f9a9efb5ef86ec04fdb1516b016e2aada194316cc29efa73e95a9e3",
        frame_width=24,
        frame_height=32,
        inner_width=22,
        inner_height=30,
        bottom_align=True,
        order=(
            "peter_idle",
            "peter_run_contact",
            "peter_run_passing",
            "peter_jump",
            "spider_aim_30",
            "spider_aim_60",
            "spider_swing_left",
            "spider_swing_right",
        ),
        mem_output=ROOT / "src/assets/character_4bpp.mem",
        atlas_output=ROOT / "art/generated/character_atlas.png",
        preview_output=ROOT / "art/generated/character_atlas_preview.png",
    ),
    AtlasSpec(
        name="object",
        source=ROOT / "art/source/objects-gpt-image-2-v1.png",
        source_sha256="5e9ec0bd082c117292f9fb4584ccfc00d8ff6269b3b2e5680e459045c9b1dda3",
        frame_width=24,
        frame_height=24,
        inner_width=22,
        inner_height=22,
        bottom_align=False,
        order=(
            "web_pickup",
            "spider_emblem",
            "taxi",
            "shuriken",
            "falling_billboard",
            "rooftop_drone",
            "shield_reward",
            "hormone_reward",
        ),
        mem_output=ROOT / "src/assets/object_4bpp.mem",
        atlas_output=ROOT / "art/generated/object_atlas.png",
        preview_output=ROOT / "art/generated/object_atlas_preview.png",
    ),
)

METADATA_OUTPUT = ROOT / "art/generated/sprite_atlas_metadata.json"


def sha256(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


def is_chroma(pixel: tuple[int, int, int]) -> bool:
    red, green, blue = pixel
    bright_key = red >= 185 and blue >= 170 and green <= 105 and abs(red - blue) <= 90
    magenta_fringe = (
        red > green * 1.45 + 16
        and blue > green * 1.45 + 16
        and abs(red - blue) <= 95
    )
    return bright_key or magenta_fringe


def nearest_palette(pixel: tuple[int, int, int]) -> int:
    red, green, blue = pixel
    best_index = 1
    best_distance = 1 << 30
    for index, (pr, pg, pb) in enumerate(PALETTE[1:], start=1):
        # Green is weighted slightly higher because it preserves skin/white
        # separation after aggressive downsampling.
        distance = (red - pr) ** 2 + 2 * (green - pg) ** 2 + (blue - pb) ** 2
        if distance < best_distance:
            best_index = index
            best_distance = distance
    return best_index


def cell_box(width: int, height: int, frame: int) -> tuple[int, int, int, int]:
    column = frame % 4
    row = frame // 4
    return (
        column * width // 4,
        row * height // 2,
        (column + 1) * width // 4,
        (row + 1) * height // 2,
    )


def extract_frame(
    source: Image.Image,
    box: tuple[int, int, int, int],
    spec: AtlasSpec,
) -> tuple[Image.Image, list[int], tuple[int, int, int, int]]:
    cell = source.crop(box).convert("RGB")
    mask = Image.new("L", cell.size, 0)
    source_pixels = cell.load()
    mask_pixels = mask.load()
    for y in range(cell.height):
        for x in range(cell.width):
            if not is_chroma(source_pixels[x, y]):
                mask_pixels[x, y] = 255

    foreground_box = mask.getbbox()
    if foreground_box is None:
        raise ValueError(f"no foreground in {spec.name} cell {box}")

    rgba = cell.convert("RGBA")
    rgba.putalpha(mask)
    rgba = rgba.crop(foreground_box)
    scale = min(spec.inner_width / rgba.width, spec.inner_height / rgba.height)
    resized = (
        max(1, int(round(rgba.width * scale))),
        max(1, int(round(rgba.height * scale))),
    )
    rgba = rgba.resize(resized, Image.Resampling.NEAREST)

    fitted = Image.new(
        "RGBA", (spec.frame_width, spec.frame_height), (0, 0, 0, 0)
    )
    offset_x = (spec.frame_width - rgba.width) // 2
    if spec.bottom_align:
        offset_y = spec.frame_height - rgba.height - 1
    else:
        offset_y = (spec.frame_height - rgba.height) // 2
    fitted.alpha_composite(rgba, (offset_x, offset_y))

    quantized = Image.new("RGBA", fitted.size, (0, 0, 0, 0))
    fitted_pixels = fitted.load()
    quantized_pixels = quantized.load()
    words: list[int] = []
    for y in range(spec.frame_height):
        for x in range(spec.frame_width):
            red, green, blue, alpha = fitted_pixels[x, y]
            if alpha < 128:
                index = 0
                quantized_pixels[x, y] = (0, 0, 0, 0)
            else:
                index = nearest_palette((red, green, blue))
                quantized_pixels[x, y] = (*PALETTE[index], 255)
            words.append(index)
    return quantized, words, foreground_box


def png_bytes(image: Image.Image) -> bytes:
    output = BytesIO()
    image.save(output, format="PNG", optimize=False, compress_level=9)
    return output.getvalue()


def preview(atlas: Image.Image, frame_width: int, frame_height: int) -> Image.Image:
    scale = 8
    margin = 8
    canvas = Image.new(
        "RGB",
        (atlas.width * scale + margin * 2, atlas.height * scale + margin * 2),
        (8, 13, 28),
    )
    draw = ImageDraw.Draw(canvas)
    tile = 32
    for y in range(margin, canvas.height - margin, tile):
        for x in range(margin, canvas.width - margin, tile):
            parity = ((x - margin) // tile + (y - margin) // tile) & 1
            fill = (34, 40, 62) if parity else (18, 24, 43)
            draw.rectangle((x, y, x + tile - 1, y + tile - 1), fill=fill)
    enlarged = atlas.resize(
        (atlas.width * scale, atlas.height * scale), Image.Resampling.NEAREST
    )
    canvas.paste(enlarged, (margin, margin), enlarged)
    return canvas


def build_atlas(spec: AtlasSpec) -> tuple[dict[Path, bytes], dict[str, object]]:
    if not spec.source.is_file():
        raise FileNotFoundError(spec.source)
    actual_hash = sha256(spec.source)
    if actual_hash != spec.source_sha256:
        raise ValueError(
            f"source hash changed for {spec.source}: {actual_hash}; "
            f"expected {spec.source_sha256}"
        )

    source = Image.open(spec.source).convert("RGB")
    atlas = Image.new(
        "RGBA", (spec.frame_width * 4, spec.frame_height * 2), (0, 0, 0, 0)
    )
    all_words: list[int] = []
    frames: list[dict[str, object]] = []
    for frame_id, frame_name in enumerate(spec.order):
        source_box = cell_box(source.width, source.height, frame_id)
        frame, words, foreground_box = extract_frame(source, source_box, spec)
        atlas.alpha_composite(
            frame,
            ((frame_id % 4) * spec.frame_width, (frame_id // 4) * spec.frame_height),
        )
        all_words.extend(words)
        frames.append(
            {
                "id": frame_id,
                "name": frame_name,
                "source_cell": list(source_box),
                "foreground_bbox_in_cell": list(foreground_box),
                "nontransparent_words": sum(word != 0 for word in words),
            }
        )

    expected_words = len(spec.order) * spec.frame_width * spec.frame_height
    if len(all_words) != expected_words:
        raise AssertionError(f"{spec.name}: {len(all_words)} != {expected_words}")
    mem = ("\n".join(format(word, "x") for word in all_words) + "\n").encode()
    outputs = {
        spec.mem_output: mem,
        spec.atlas_output: png_bytes(atlas),
        spec.preview_output: png_bytes(preview(atlas, spec.frame_width, spec.frame_height)),
    }
    metadata = {
        "source": str(spec.source.relative_to(ROOT)),
        "source_sha256": actual_hash,
        "source_dimensions": [source.width, source.height],
        "frame_size": [spec.frame_width, spec.frame_height],
        "frame_order": frames,
        "word_count": len(all_words),
        "bits_per_word": 4,
        "transparent_index": 0,
    }
    return outputs, metadata


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument(
        "--check", action="store_true", help="compare generated outputs byte-for-byte"
    )
    args = parser.parse_args()

    outputs: dict[Path, bytes] = {}
    metadata: dict[str, object] = {}
    for spec in SPECS:
        atlas_outputs, atlas_metadata = build_atlas(spec)
        outputs.update(atlas_outputs)
        metadata[spec.name] = atlas_metadata

    outputs[METADATA_OUTPUT] = (
        json.dumps(
            {
                "format": "SPIDER SURVIVAL shared-palette 4bpp atlas v1",
                "palette_rgb888": ["#%02X%02X%02X" % color for color in PALETTE],
                "atlases": metadata,
            },
            indent=2,
            sort_keys=True,
        )
        + "\n"
    ).encode()

    stale: list[str] = []
    for path, expected in outputs.items():
        if args.check:
            if not path.is_file() or path.read_bytes() != expected:
                stale.append(str(path.relative_to(ROOT)))
        else:
            path.parent.mkdir(parents=True, exist_ok=True)
            path.write_bytes(expected)

    if stale:
        print("ERROR: stale or missing generated assets:")
        for path in stale:
            print(f"  {path}")
        return 1

    action = "verified" if args.check else "wrote"
    for spec in SPECS:
        word_count = len(spec.order) * spec.frame_width * spec.frame_height
        print(f"{action}: {spec.name}: {word_count} x 4-bit words")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())

