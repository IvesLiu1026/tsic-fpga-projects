# Integration notes

Project ID: `T4-A` (group identifier pending)

Official baseline repo: `https://github.com/czl0706/tsic-proj2-coin.git`

Official baseline commit: `432e9ace9683961aff70fc0005bb98091c9a4419`

Original submission: `submission/idea-2026-08-05.md` (chat-preserved text); SHA-256
`3d1457e05b653899bfca6f2f61d2a53dac90cfb436419343c6e1124364475209`

Teammate content preserved: all mechanics and delivery requirements in the submission;
no teammate RTL or image files were supplied in this message.

## Referenced methods

- Official baseline `src/top.v`, `src/common/`, and HDMI separation: board input and
  video pipeline lineage.
- `tsic-game-t4-a-last-signal/src/common`, `src/hdmi`, `src/ip`, video timing, SDL
  event-batching tests, and Gowin report parser: self-contained three-button platform,
  independent clock-domain reset, fast RTL-board and strict P&R methods only.
- Existing multi-skill projects listed in root `AGENTS.md`: conflict questions and
  test coverage informed the single state owner and explicit collision priority; no
  score constants or full game modules are copied.

Sibling projects are never compiled by this project. Platform files adapted here are
vendored, renamed where appropriate, and listed in the local source manifest.

## New integration assumptions

- The right-side three-button profile is LEFT/ACTION/RIGHT on pins 13/17/18.
- The user-supplied “E.V. computer” is interpreted as the compact status strip.
- Spider aim uses four discrete steps and charged web length uses four radii, fitting
  a digital three-button controller.
- Survival length is 60 seconds and Spider-Man mode lasts 12 seconds.
- Backgrounds are procedural; GPT Image 2 is used for sprite source sheets.
- Browser mirror remains omitted because the user previously chose RTL virtual-board
  and keyboard testing. This is documented as N/A, never as PASS.

## Omitted/deferred

- Boss QTE and bird web snap are deferred by the submission's own “if we have time”
  boundary until core playability and measured hardware headroom are known.
- No Flash write is performed during implementation. A guarded script is delivered,
  while actual Flash programming remains a separate physical-board decision.

## Current status

The first playable implementation and its automated verification completed on
2026-08-05. Asset freshness, RTL unit/video tests, five exact frame regressions, fast
and full-spec RTL virtual-board smoke tests, official synthesis, placement, routing,
timing, and bitstream generation pass. The accepted build is 74% Logic, 82% CLS,
4/10 BSRAM, 0 DSP, and 30.078 MHz pixel Fmax; exact source/build hashes are recorded in
`VERIFICATION.md` and the build manifests.

This is an FPGA build-ready draft, not a physical-board release. No SRAM or Flash write
was performed, and HDMI, three-button response, cold boot, and extended play remain
pending. Group identity also remains pending, so no `projects/student/` alias was
invented.
