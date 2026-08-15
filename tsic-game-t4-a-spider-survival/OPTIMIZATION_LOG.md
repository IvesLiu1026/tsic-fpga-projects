# Optimization log

## 2026-08-05 — rejected first production build

The first official Gowin run completed synthesis but could not place the design:

| Metric | Result |
|---|---:|
| Logic | 4,370 / 4,608 (95%) |
| CLS | 2,304 / 2,304 (100%) |
| BSRAM | 4 / 10 |
| Placement | FAIL — 74 equivalent LUTs unplaced |
| Bitstream/timing | unavailable |

This version used six production object slots, four parallel display BCD converters,
and a larger per-kind procedural object path. It is rejected and must never be used
as programming evidence.

## Optimization sequence

- production slots reduced from six to four; six-slot unit tests remain as a generic
  parameterization stress case;
- score, time, combo, and obstacle display conversion share one 64-cycle shift/add-3
  datapath with one atomic frame snapshot;
- object rendering and collision share the complete fixed 24x24 atlas footprint;
- charge display width and web cable use fixed-width shift/add geometry;
- Spider attachment slews by at most eight logical pixels per frame;
- large backgrounds remain procedural and both indexed atlases remain enabled.

Each official build used the same enabled character/object atlases. Exact Peter,
Spider, title, damage, and result frame hashes remained unchanged across the renderer
optimizations.

| Iteration | Main change | Logic | CLS | Pixel Fmax | Decision |
|---|---|---:|---:|---:|---|
| 1 | 6 slots, parallel BCD/text paths | 4,370 (95%) | 2,304 (100%) | unavailable | reject: 74 LUTs unplaced |
| 2 | 4 slots and shared BCD | 4,099 (89%) | 2,154 (94%) | 26.094 MHz | reject: safety gates |
| 3 | parallel layer refactor | 4,152 (91%) | 2,187 (95%) | 27.075 MHz | reject: area/timing |
| 4 | one shared glyph decoder | 3,382 (74%) | 1,899 (83%) | 25.205 MHz | reject: below 30 MHz target |
| 5 | registered layer pipeline | 3,452 (75%) | 1,929 (84%) | 26.717 MHz | reject: below 30 MHz target |
| 6 | glyph-row mux reduction | 3,385 (74%) | 1,886 (82%) | 25.327 MHz | reject: below 30 MHz target |
| 7 | registered text descriptor split | 3,391 (74%) | 1,881 (82%) | **30.078 MHz** | **accepted** |

The accepted build uses 4/10 BSRAM and 0 DSP, completes placement/routing with no
unplaced cells, has zero setup/hold violations and zero TNS, and records positive
minimum recovery/removal slack of 0.232/2.267 ns. Its production-source SHA-256 is
`0a231137d0e7da66e0c76c361690a166a3ec76474c0ff90192cec0cc19e09042`;
the `.fs` SHA-256 is
`ac1130b877edf23d25f451e1a76b1f9621edebcc5f73b5dd7d9a97b373ac3e2e`.
