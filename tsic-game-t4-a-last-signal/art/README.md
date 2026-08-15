# LAST SIGNAL Art Pipeline

The production graybox is procedural.  Two original GPT Image 2 source sheets are now
preserved and deterministically converted into **candidate** shared-palette 4bpp atlases.
They are deliberately not referenced by the current RTL source list yet: graybox timing
and the DSP-backed projector must be stable before adding synchronous sprite-ROM latency.

## Source lineage

Generated with Codex's built-in image-generation tool on 2026-08-01 after the user
explicitly requested GPT Image 2 for sprite assets.  No third-party game art or branded
character was supplied as a reference.

| Source | Dimensions | SHA-256 | Role |
|---|---:|---|---|
| `source/mux-spritesheet-gpt-image-2-v1.png` | 1774x887 | `49f157de4c4065afa7deb79200e71440081add83df7dc00ecec71e2512afca0a` | MUX: 8 poses |
| `source/track-objects-gpt-image-2-v1.png` | 1717x916 | `0051be722c1d7db9d7df29bdb69a3a6c44c22bebd24dc6d809b8fb0cbec5a3d8` | cart, barrier, cell, switch pairs |

The source files are immutable inputs.  A changed source hash is an error, not an
automatic atlas refresh.

## Reproducible conversion

```bash
./scripts/build_assets.sh          # rebuild generated previews and .mem candidates
./scripts/build_assets.sh --check  # byte-for-byte freshness check
```

`tools/build_sprite_atlases.py` performs proportional 4x2 cell slicing, deterministic
magenta-key cleanup (including dark fringe pixels), nearest-neighbor fit with bottom
alignment, nearest fixed-palette quantization, and frame-major row-major packing.  Index
0 is transparent.  The fixed 16-color RGB888 table is recorded in
`generated/sprite_atlas_metadata.json` and matches the procedural renderer palette.

| Candidate runtime file | Frames | Frame size | Words | Raw bits | Estimated BSRAM |
|---|---:|---:|---:|---:|---:|
| `src/assets/mux_player_4bpp.mem` | 8 | 32x32 | 8,192 x 4bpp | 32,768 | 2 |
| `src/assets/track_objects_4bpp.mem` | 8 | 16x16 | 2,048 x 4bpp | 8,192 | 1 |
| **Total** | 16 | — | 10,240 | 40,960 | **3/10** |

The release gate remains at most 8/10 BSRAM; the preferred first art integration is the
2-BSRAM player atlas only.  Cart/barrier/cell/switch geometry remains procedural until a
post-ROM P&R proves that the object sheet improves the result enough to justify another
BSRAM and address pipeline.

Frame order is fixed in metadata and must only be appended in a future format version;
existing IDs must not be reordered.

## Final generation prompts

### MUX character sheet

```text
Use case: stylized-concept
Asset type: FPGA game character sprite-sheet source, to be deterministically reduced into eight 32x32 frames with one shared 16-color palette
Primary request: create one coherent 4-column by 2-row sprite sheet for an original maintenance robot named MUX in a forward-running three-lane night metro game
Subject: a compact, highly readable maintenance robot seen from behind, squat rectangular navy-steel body, small articulated legs and arms, one bright cyan signal panel on its back, one restrained amber utility-belt accent, cold-white edge highlights; original design with no resemblance to any existing game character
Frame order: top row left-to-right = idle, run contact A, run passing pose, run contact B; bottom row left-to-right = jump rising, jump apex, switch-activation gesture, damage recoil
Style/medium: crisp hand-authored 16-bit-era pixel art, hard pixel edges, strong silhouette, deliberately limited colors, minimal internal detail suitable for severe downsampling
Composition/framing: exactly eight isolated full-body frames in a precise 4x2 layout; equal cell sizes; identical character scale, body proportions, rear camera angle, and baseline alignment; generous empty margin inside every cell; do not crop any frame
Scene/backdrop: perfectly uniform solid chroma-magenta #FF00FF across the entire background
Color palette: deep midnight navy and blue-gray metal, luminous cyan, cold white, one amber accent; no gradients outside small deliberate pixel clusters
Constraints: no text, no labels, no numbers, no borders, no grid lines, no floor, no cast shadows, no background scenery, no transparency checkerboard, no logos, no trademarks, no watermark; keep every pose visually consistent and separated; use only the solid #FF00FF background outside the sprite silhouettes
Avoid: smooth vector art, 3D render, painterly texture, anti-aliased haze, motion blur, glow bleeding into the magenta background, weapons, human face, police imagery, graffiti, coins, branded clothing
```

### Track-object sheet

```text
Use case: stylized-concept
Asset type: FPGA game object sprite-sheet source, to be deterministically reduced into eight 16x16 frames sharing the same 16-color palette as a navy/cyan/amber maintenance robot
Primary request: create one coherent 4-column by 2-row sprite sheet of original night-metro maintenance hazards and signal pickups for a forward-moving three-lane game
Frame order: top row left-to-right = compact maintenance cart normal, the same cart with amber warning lamp lit, low striped jump barrier normal, the same barrier with warning lamp lit; bottom row left-to-right = cyan diamond signal cell normal, the same signal cell pulsing, track-switch beacon pointing left, track-switch beacon pointing right
Style/medium: crisp hand-authored 16-bit-era pixel art, hard pixel edges, strong simple silhouettes, deliberately limited colors, very low detail suitable for reduction to 16x16
Composition/framing: exactly eight isolated front-facing game-object sprites in a precise 4x2 layout; equal cell sizes; consistent perspective and scale within each matching pair; generous empty margin inside every cell; no cropping
Scene/backdrop: perfectly uniform solid chroma-magenta #FF00FF across the entire background
Color palette: deep midnight navy, blue-gray steel, luminous cyan, cold white, one amber warning accent, tiny fault-red accent only if essential
Constraints: no text, no labels, no numbers, no borders, no grid lines, no floor, no cast shadows, no scenery, no transparent checkerboard, no logos, no trademarks, no watermark; keep paired frames structurally identical except for their stated light/pulse or direction change; use only #FF00FF outside silhouettes
Avoid: coins, weapons, people, animals, police imagery, graffiti, branded train designs, smooth vector art, 3D render, painterly texture, anti-aliasing, motion blur, glow bleeding into the background
```

## Runtime asset rules

- Source, generated preview, and runtime `.mem` are separate layers.
- Never edit `.mem` by hand or overwrite the GPT Image source with a downsample.
- Scaling is nearest-neighbor at power-of-two steps.
- Damage, invulnerability, and switch feedback first reuse frames with palette tint or
  blinking; they do not allocate duplicate atlases.
- After any ROM is connected, rerun generator freshness, RTL pixel frames, fast/full
  equivalence, Gowin BSRAM inference, Fmax, and physical HDMI.
