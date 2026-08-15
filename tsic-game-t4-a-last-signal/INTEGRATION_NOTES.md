# T4-A LAST SIGNAL Integration Notes

Product-direction status: `PAUSED` on 2026-08-02 after user playtesting. Technical
verification remains valid, but this prototype is no longer the active T4-A game idea.
Its source and reports are preserved so the successful RTL-first, virtual-board, 2.5D,
and P&R work remains auditable and reusable only as method-level reference.

Project ID: `T4-A` (group identifier has not yet been supplied)

Official baseline repository: `https://github.com/czl0706/tsic-proj2-coin.git`

Official baseline commit: `432e9ace9683961aff70fc0005bb98091c9a4419`

Official baseline local reference: `../tsic-proj2-coin-original` (read-only)

Original submission: not received as of 2026-08-01. No student submission files are
represented as present in this working project.

## Teammate content preserved

None received yet. When a T4-A submission arrives, preserve it separately, calculate its
SHA-256, and reconcile it with this prototype instead of overwriting the submission.

## Referenced methods

- `tsic-game-temple-runner/src/game/projection_engine.v`: one shared quadratic depth
  projector.
- `tsic-game-temple-runner/src/video/runner_renderer.v`: horizontal-blanking row
  selection, pipelined streaming renderer, and an explicit projected-row chorus that
  prevents Gowin from pruning the shared DSP through a variable-indexed selector.
- `tsic-game-t3-g01-a-bit-nut-rush/rtl-sim/`: fast and full-spec Verilator + SDL
  virtual-board separation.
- `tsic-game-t3-g08-b-sky-unlock/rtl-sim/`: active-low virtual pins, full video timing,
  headless timing contract, and screenshot workflow.
- `tsic-game-coinfall/rtl-sim/`: five-key keyboard pulse capture and fast logical-pixel
  simulation.

Only the minimum interfaces and scheduling methods are adapted. This project is not a
copy of another cohort's complete game and must remain self-contained.

## New integration work

- Original theme: `LAST SIGNAL / 末班訊號`.
- Native three-button profile: physical left / context ACTION / physical right.
- Three-lane streaming 2.5D maintenance-rail game.
- Context ACTION performs a jump during ordinary track play or rotates one highlighted
  switch row while it is inside the deterministic switch window.
- No Browser mirror. Verilator + SDL runs the production RTL state, renderer, and ROM
  path; the omission is intentional and must be recorded as `N/A`, not `PASS`.
- Two original GPT Image 2 sprite-sheet sources were generated on 2026-08-01 at the
  user's request. Their full prompts, hashes, frame order, chroma cleanup, fixed palette,
  and candidate-ROM status are recorded in `art/README.md`.
- Collision, reward, and despawn evaluation were changed from a parallel six-row path
  to a frame-safe sequential scan; accumulated results commit on the next frame edge.
  This preserves deterministic frame behavior while raising the final Pixel Fmax above
  the 30 MHz safety target.

## Assumptions

- The likely three external inputs are the existing right-side physical pins 13, 17,
  and 18. Their semantic order is LEFT / ACTION / RIGHT. Continuity must be checked on
  the actual T4 hardware before release.
- Pin 14 remains system reset. No chord, double-tap, or simulator-only gameplay action
  is required.
- The verified vertical slice uses procedural graybox art. The strict graybox P&R has
  established resource headroom, but generated assets remain staged for a separate,
  measured ROM integration instead of being included in this production bitstream.

## Current verification status

Status on 2026-08-01: **automated hardware release candidate**. Asset freshness, RTL
units, complete video core, deterministic RTL frames, fast/full-spec Verilator + SDL,
and official Gowin synthesis/P&R all pass. Browser validation is `N/A` by explicit user
decision and is not counted as a pass.

Final production P&R evidence:

- Logic `2827/4608 (62%)`, CLS `1706/2304 (75%)`, Register `860/3573 (25%)`;
- BSRAM `0/10`, DSP `1/16`, Pixel Fmax `35.455 MHz`;
- setup/hold violations `0/0`, minimum TNS `0.000 ns`;
- reset recovery/removal slack `0.881 ns` / `1.984 ns`;
- bitstream SHA-256
  `7b5198e84204f5de99fb961c51c1a22b143a18d68b865ff51826a9175102f710`;
- final P&R production-source manifest aggregate
  `0bc7ecb2309b02e0a4511080dfb207d1323525ee9f559a7bf1a04d4526101050`.

The GPT Image 2 player and object atlases are staged candidates, not inputs to this
production build. Their estimates are 2 BSRAM and 1 BSRAM respectively; measured
production utilization remains 0 BSRAM.

Known gates before a physical-board release: continuity-check pins 13/17/18, verify
actual HDMI output, and evaluate three-button hand feel on the T4 hardware. These are
`NOT TESTED`; no physical board was used and no Flash programming was performed during
this verification.
