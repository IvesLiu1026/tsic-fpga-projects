#!/usr/bin/env python3
"""Build deterministic shared-palette sprite atlases from preserved source art."""

from __future__ import annotations

import argparse
import hashlib
import json
import sys
from dataclasses import dataclass
from pathlib import Path

try:
    from PIL import Image, ImageDraw
except ImportError as error:  # pragma: no cover - dependency diagnostic
    raise SystemExit(
        "Pillow is required. Set LAST_SIGNAL_PYTHON to a Python with PIL installed."
    ) from error


ROOT = Path(__file__).resolve().parents[1]

# Index zero is transparent.  The remaining entries intentionally match the
# procedural renderer palette, so a future sprite overlay needs one palette,
# not a second 24-bit color table.
PALETTE = (
    (255, 0, 255),
    (2, 5, 11),
    (5, 11, 22),
    (10, 20, 36),
    (19, 35, 58),
    (23, 32, 45),
    (34, 45, 60),
    (64, 83, 106),
    (115, 135, 157),
    (7, 94, 114),
    (18, 217, 208),
    (233, 255, 255),
    (255, 194, 71),
    (255, 122, 61),
    (255, 63, 95),
    (100, 255, 241),
)


@dataclass(frozen=True)
class AtlasSpec:
    name: str
    source: Path
    source_sha256: str
    frame_size: int
    inner_size: int
    order: tuple[str, ...]
    mem_output: Path
    atlas_output: Path
    preview_output: Path


SPECS = (
    AtlasSpec(
        name="mux_player",
        source=ROOT / "art/source/mux-spritesheet-gpt-image-2-v1.png",
        source_sha256="49f157de4c4065afa7deb79200e71440081add83df7dc00ecec71e2512afca0a",
        frame_size=32,
        inner_size=30,
        order=(
            "idle",
            "run_contact_a",
            "run_passing",
            "run_contact_b",
            "jump_rise",
            "jump_apex",
            "switch_activate",
            "damage_recoil",
        ),
        mem_output=ROOT / "src/assets/mux_player_4bpp.mem",
        atlas_output=ROOT / "art/generated/mux_player_atlas.png",
        preview_output=ROOT / "art/generated/mux_player_atlas_preview.png",
    ),
    AtlasSpec(
        name="track_objects",
        source=ROOT / "art/source/track-objects-gpt-image-2-v1.png",
        source_sha256="0051be722c1d7db9d7df29bdb69a3a6c44c22bebd24dc6d809b8fb0cbec5a3d8",
        frame_size=16,
        inner_size=15,
        order=(
            "cart_normal",
            "cart_warning",
            "barrier_normal",
            "barrier_warning",
            "signal_cell",
            "signal_cell_pulse",
            "switch_left",
            "switch_right",
        ),
        mem_output=ROOT / "src/assets/track_objects_4bpp.mem",
        atlas_output=ROOT / "art/generated/track_objects_atlas.png",
        preview_output=ROOT / "art/generated/track_objects_atlas_preview.png",
    ),
)

METADATA_OUTPUT = ROOT / "art/generated/sprite_atlas_metadata.json"


def sha256(path: Path) -> str:
    digest = hashlib.sha256()
    digest.update(path.read_bytes())
    return digest.hexdigest()


def is_chroma(pixel: tuple[int, int, int]) -> bool:
    red, green, blue = pixel
    # GPT Image's nominally solid magenta contains a small deterministic color
    # field plus dark anti-aliased fringes.  Gate by magenta hue as well as
    # brightness; cyan, amber, cold white and navy steel remain outside it.
    bright_key = (
        red >= 190 and blue >= 175 and green <= 96 and abs(red - blue) <= 75
    )
    magenta_fringe = (
        red > green * 1.55 + 12
        and blue > green * 1.55 + 12
        and abs(red - blue) <= 80
    )
    return bright_key or magenta_fringe


def nearest_palette(pixel: tuple[int, int, int]) -> int:
    red, green, blue = pixel
    best_index = 1
    best_distance = 1 << 30
    for index, (pr, pg, pb) in enumerate(PALETTE[1:], start=1):
        distance = (red - pr) ** 2 + (green - pg) ** 2 + (blue - pb) ** 2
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


def build_frame(
    source: Image.Image, box: tuple[int, int, int, int], spec: AtlasSpec
) -> tuple[Image.Image, list[int], tuple[int, int, int, int]]:
    cell = source.crop(box).convert("RGB")
    mask = Image.new("L", cell.size, 0)
    mask_pixels = mask.load()
    cell_pixels = cell.load()
    for y in range(cell.height):
        for x in range(cell.width):
            if not is_chroma(cell_pixels[x, y]):
                mask_pixels[x, y] = 255

    bbox = mask.getbbox()
    if bbox is None:
        raise ValueError(f"no foreground found in {spec.name} cell {box}")
    rgba = cell.convert("RGBA")
    rgba.putalpha(mask)
    rgba = rgba.crop(bbox)

    scale = min(spec.inner_size / rgba.width, spec.inner_size / rgba.height)
    resized_size = (
        max(1, int(round(rgba.width * scale))),
        max(1, int(round(rgba.height * scale))),
    )
    rgba = rgba.resize(resized_size, Image.Resampling.NEAREST)

    fitted = Image.new("RGBA", (spec.frame_size, spec.frame_size), (0, 0, 0, 0))
    offset_x = (spec.frame_size - rgba.width) // 2
    offset_y = spec.frame_size - rgba.height - 1
    fitted.alpha_composite(rgba, (offset_x, offset_y))

    indexed: list[int] = []
    quantized = Image.new("RGBA", fitted.size, (0, 0, 0, 0))
    fitted_pixels = fitted.load()
    quantized_pixels = quantized.load()
    for y in range(spec.frame_size):
        for x in range(spec.frame_size):
            red, green, blue, alpha = fitted_pixels[x, y]
            if alpha < 128:
                index = 0
                quantized_pixels[x, y] = (0, 0, 0, 0)
            else:
                index = nearest_palette((red, green, blue))
                quantized_pixels[x, y] = (*PALETTE[index], 255)
            indexed.append(index)
    return quantized, indexed, bbox


def make_preview(atlas: Image.Image, frame_size: int) -> Image.Image:
    scale = 8
    margin = 8
    preview = Image.new(
        "RGB",
        (atlas.width * scale + margin * 2, atlas.height * scale + margin * 2),
        (8, 15, 26),
    )
    draw = ImageDraw.Draw(preview)
    tile = max(4, frame_size // 2) * scale
    for y in range(margin, preview.height - margin, tile):
        for x in range(margin, preview.width - margin, tile):
            parity = ((x - margin) // tile + (y - margin) // tile) & 1
            color = (27, 39, 52) if parity else (17, 28, 40)
            draw.rectangle((x, y, min(x + tile - 1, preview.width - margin - 1),
                            min(y + tile - 1, preview.height - margin - 1)), fill=color)
    enlarged = atlas.resize(
        (atlas.width * scale, atlas.height * scale), Image.Resampling.NEAREST
    )
    preview.paste(enlarged, (margin, margin), enlarged)
    return preview


def png_bytes(image: Image.Image) -> bytes:
    from io import BytesIO

    output = BytesIO()
    image.save(output, format="PNG", optimize=False, compress_level=9)
    return output.getvalue()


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
        "RGBA", (spec.frame_size * 4, spec.frame_size * 2), (0, 0, 0, 0)
    )
    words: list[int] = []
    frame_metadata: list[dict[str, object]] = []
    for frame, frame_name in enumerate(spec.order):
        box = cell_box(source.width, source.height, frame)
        image, indices, foreground_bbox = build_frame(source, box, spec)
        atlas.alpha_composite(
            image,
            ((frame % 4) * spec.frame_size, (frame // 4) * spec.frame_size),
        )
        words.extend(indices)
        frame_metadata.append(
            {
                "id": frame,
                "name": frame_name,
                "source_cell": list(box),
                "foreground_bbox_in_cell": list(foreground_bbox),
                "nontransparent_words": sum(index != 0 for index in indices),
            }
        )

    expected_words = len(spec.order) * spec.frame_size * spec.frame_size
    if len(words) != expected_words:
        raise AssertionError(f"{spec.name}: {len(words)} words != {expected_words}")
    mem = ("\n".join(format(word, "x") for word in words) + "\n").encode()
    preview = make_preview(atlas, spec.frame_size)
    outputs = {
        spec.mem_output: mem,
        spec.atlas_output: png_bytes(atlas),
        spec.preview_output: png_bytes(preview),
    }
    metadata = {
        "source": str(spec.source.relative_to(ROOT)),
        "source_sha256": actual_hash,
        "source_dimensions": [source.width, source.height],
        "frame_size": [spec.frame_size, spec.frame_size],
        "frame_order": frame_metadata,
        "word_count": len(words),
        "bits_per_word": 4,
        "transparent_index": 0,
    }
    return outputs, metadata


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument(
        "--check",
        action="store_true",
        help="compare generated bytes with checked-in/runtime outputs",
    )
    args = parser.parse_args()

    all_outputs: dict[Path, bytes] = {}
    atlases: dict[str, object] = {}
    for spec in SPECS:
        outputs, metadata = build_atlas(spec)
        all_outputs.update(outputs)
        atlases[spec.name] = metadata

    metadata_bytes = (
        json.dumps(
            {
                "format": "LAST SIGNAL shared-palette 4bpp atlas v1",
                "palette_rgb888": ["#%02X%02X%02X" % color for color in PALETTE],
                "atlases": atlases,
            },
            indent=2,
            sort_keys=True,
        )
        + "\n"
    ).encode()
    all_outputs[METADATA_OUTPUT] = metadata_bytes

    stale: list[str] = []
    for path, expected in all_outputs.items():
        if args.check:
            if not path.is_file() or path.read_bytes() != expected:
                stale.append(str(path.relative_to(ROOT)))
        else:
            path.parent.mkdir(parents=True, exist_ok=True)
            path.write_bytes(expected)

    if stale:
        print("ERROR: stale or missing generated assets:", file=sys.stderr)
        for path in stale:
            print(f"  {path}", file=sys.stderr)
        return 1

    action = "verified" if args.check else "wrote"
    for spec in SPECS:
        words = len(spec.order) * spec.frame_size * spec.frame_size
        print(f"{action}: {spec.name} {len(spec.order)} frames, {words} x 4-bit words")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
