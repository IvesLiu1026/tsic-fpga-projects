# T4-A Concept 02 Integration Notes

Project ID: `T4-A Concept 02`（group identifier 尚未提供）

Status: concept-only as of 2026-08-02; no RTL, assets, build output, release, or physical
board claim exists in this directory.

Official baseline repository: `https://github.com/czl0706/tsic-proj2-coin.git`

Official baseline commit: `432e9ace9683961aff70fc0005bb98091c9a4419`

Original submission: not received. No teammate content is represented as present.

## Why this directory exists

`../tsic-game-t4-a-last-signal` was completed as a technically verified 2.5D prototype,
then paused by the user on 2026-08-02 because its combined lane-change, jump, depth, and
context-switch decisions were too demanding in actual play. That project remains intact
as historical technical evidence and is not the baseline or active source for Concept 02.

## Current recommendation

Working title: `TRI-GUARD / 三閘反擊`.

Only the high-level lessons are carried forward: production-RTL keyboard simulation,
three physical buttons, deterministic tests, and formal P&R gates. No LAST SIGNAL game
module, renderer, assets, title, state encoding, or complete directory is copied here.

## Non-negotiable product boundary

- fixed LEFT / CENTER / RIGHT semantics;
- no context action, chords, hold/release timing, double taps, or hidden controls;
- one active judgment at a time in the introductory patterns;
- playability gate before image generation, full RTL expansion, or P&R;
- any future GPT Image 2 source must be preserved with prompt, hash, frame order, and a
  deterministic converter; it cannot be added until the procedural graybox is approved.
