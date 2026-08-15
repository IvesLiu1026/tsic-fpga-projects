# Art pipeline

GPT Image 2 source sheets are immutable inputs under `art/source/`. Generated crops,
previews, palette metadata, and atlases go under `art/generated/`; FPGA runtime words
go under `src/assets/`. Large city backdrops are reference-only because production RTL
draws them procedurally.

## Style and frame contract

- comic-book pixel art, strong silhouette, limited ink-indigo/red/blue/web-white palette;
- perfectly flat `#FF00FF` key background with no shadows, gradient, texture, or floor;
- character cells are bottom-aligned and never overlap;
- object cells are centered and never overlap;
- converter uses nearest-neighbor sampling and a fixed shared 16-color palette;
- palette index 0 is transparency; exact frame order is stored in metadata;
- source and output SHA-256 values are checked by `make asset-check`.

The exact successful prompts, failed-output note, filenames, and immutable source hashes
are recorded in `prompts.md`. This is an educational noncommercial prototype and is not
affiliated with or endorsed by the rights holders of the referenced characters.

## Runtime atlas budget

| Atlas | Frames | Frame size | Words | Logical payload |
|---|---:|---:|---:|---:|
| Character | 8 | 24x32 | 6,144 x 4-bit | 24,576 bits |
| Object | 8 | 24x24 | 4,608 x 4-bit | 18,432 bits |

Gowin maps the two synchronous memories across **four BSRAM blocks total** in the
accepted build. That measured report value is authoritative; payload division alone
is not a reliable primitive-count estimate.

The converter is `tools/build_sprite_atlases.py`. Run `scripts/build_assets.sh` to
generate, then `scripts/build_assets.sh --check` for byte-exact freshness verification.
