# Game design contract

## Visual thesis

A rainy ink-indigo city is interrupted by only three high-salience colors: web white,
warning amber, and the hero's red/blue silhouette. Peter's street scene reads as low,
horizontal motion; Spider-Man's rooftop scene opens vertically around one bright web
line and its anchor. The E.V. strip feels like a compact field computer, not a stack of
dashboard cards.

Large city backgrounds are procedural. GPT Image 2 supplies compact character and
object sheets that are quantized into one shared 16-color palette; palette index zero
is transparent. This keeps visual identity without spending FPGA RAM on a framebuffer.

## Content plan

1. Title: silhouette, two-mode promise, and the three controls.
2. Peter street: full-width street, sparse skyline, web tokens, emblem, and hazards.
3. Transformation beat: short radial web pulse; controls visibly relabel.
4. Spider rooftop: high skyline, aim ray, charge bar, web anchor, and pendulum motion.
5. Result: score, best combo, obstacles survived, and ACTION retry.

The always-visible E.V. strip contains only time, score/combo, HP/shield, hormone
progress, and obstacle count. Spider mode adds the remaining power-up time and current
aim/charge next to the web line rather than another panel.

## Interaction thesis

Web pickups make one crisp white snap and advance both combo and E.V. hormone fill.
The emblem performs a single readable mode wipe. A held ACTION grows one line segment;
release commits a web whose length follows charge. Damage flashes the scene edge and
either visibly breaks the shield or removes one HP. No particle cloud competes with
the next obstacle.

## Rules fixed for the first playable version

- Logical playfield is 320x240, output as 2x nearest-neighbor 640x480.
- One run lasts 60 seconds at a 60 Hz frame tick.
- Web token base value is 10. Peter multiplier is 1x; Spider-Man multiplier is 2x.
- Every three consecutive pickups add one extra combo tier, capped at +3 base units.
- A hit resets combo. It subtracts 20 points in Peter mode and 40 in Spider mode,
  saturating at zero, then consumes shield or one HP.
- Eight web tokens fill the hormone meter. At threshold it heals one HP up to three;
  if already at three HP, it grants one one-hit shield. The meter then clears.
- The spider emblem starts or refreshes a 12-second Spider-Man timer.
- Spider aim has four steps: 30°, 40°, 50°, 60°. LEFT/RIGHT change one step per press.
- ACTION charge uses 0–31 frames. Release attaches a web with one of four discrete
  radii. Pendulum coordinates come from a small LUT/triangle phase; no runtime trig.
- Difficulty increases every 15 seconds by shortening spawn spacing and increasing
  hazard speed. Obstacle count records hazards spawned, not merely time.
- A deterministic pattern replaces nondeterministic randomness during implementation
  and tests.

## Collision/event priority

At each frame boundary: reset/state transitions, then hazard damage, then the lowest
slot pickup, then hormone reward, then mode/difficulty timers, then spawn. This fixed
order prevents one-frame score or immunity ambiguity. Paused/title/result states do
not advance gameplay timers. Restart clears mode, slots, score, combo, hormone, shield,
health, and elapsed difficulty.

## Deferred features

Boss QTE and bird-caused web snapping remain submission-backed extensions, not hidden
MVP promises. They require their own clear three-button contract, deterministic tests,
and a fresh P&R measurement before activation.

