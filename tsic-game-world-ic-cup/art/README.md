# Art provenance

## Teammate source material

- `source/stadium-original.png` is the `遊戲背景.png` supplied in `../../T1-B-asset.zip`.
- The ten original character reference PNGs remain in `../../T1-B-asset.zip`.
- `source/characters-chroma.png` is the cleaned two-pose character sheet generated from those
  ten references. It is retained as a reproducible source; runtime images live under
  `../sim/assets/players/`.

The five characters preserve the supplied uniform colors and numbers:

1. captain, red, `10`
2. forward, pink, `9`
3. midfielder, blue, `8`
4. defender, yellow/blue, `4`
5. goalkeeper, green, `1`

## Image-generation record

Mode: OpenAI built-in `image_gen`, using five paired reference boards assembled from the ten
teammate images.

Final generation prompt:

> Create a clean transparent five-row by two-column production sprite sheet derived from the
> supplied teammate references. Each row contains an idle pose and a right-facing soccer kick
> pose. Preserve character identity, uniform color, number, hair, glasses, gloves and armbands.
> Use crisp limited-palette 16-bit pixel art with consistent scale and crop-safe spacing. Include
> no text, ball, dust, grass, shadow, watermark, extra people, duplicate limbs or cropped parts.

The image service returned a rasterized checkerboard instead of alpha, so a second built-in edit
changed only the background to a magenta chroma key. ImageMagick then performed deterministic
color-key removal, connected-component cropping and nearest-neighbor normalization. No character
pixels were redrawn after the built-in edit.

The FPGA builder converts the normalized PNGs into a shared 4bpp palette atlas. The large stadium
image is used by the browser simulator; the FPGA draws a procedural stadium to stay within BSRAM.
