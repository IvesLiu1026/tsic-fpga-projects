# LAST SIGNAL / 末班訊號

> Historical concept only. The user paused this direction on 2026-08-02 after
> playtesting found the combined lane-change, jump, and contextual switch loop too
> demanding. Keep this document as design evidence, not the active T4-A brief.

## Pitch

MUX, a maintenance robot on a magnetic rail board, must restore three relay stations
before a city transit line blacks out. The game uses the readable forward-moving,
three-lane language of an urban rail runner, but the player also edits the approaching
track: a highlighted switch row can be rotated before it locks.

This project does not use Subway Surfers names, characters, police chase, graffiti,
coins, hoverboard items, art, audio, level layouts, or branding.

## Visual and interaction thesis

**Visual thesis:** a midnight-blue maintenance tunnel cut by cold-cyan perspective
rails, with amber reserved for the one action that needs attention.  The road and MUX
remain the dominant visual; HUD text is a narrow status strip, never a field of panels.

Screen hierarchy has one job per state: TITLE is a poster for `LAST SIGNAL`, PLAY is the
track and current context, and RESULT is score plus one ACTION-to-retry decision.

Three restrained motions communicate state instead of decorating it: sleepers advance
to sell speed, the selected switch bracket pulses before lock, and a fault-red edge flash
marks damage.  The generated MUX source adds run/jump/switch/recoil poses without changing
this hierarchy when its synchronous ROM is integrated.

## Native three-button controls

| Physical position | Keyboard | Meaning |
|---|---|---|
| LEFT | `A` / Left | move one lane left |
| ACTION | Space / Enter / `E` | start, jump, or activate highlighted switch |
| RIGHT | `D` / Right | move one lane right |

`R` resets the virtual board and `Q` / Escape exits SDL; they are simulation controls,
not hidden gameplay inputs. LEFT+RIGHT is neutral. There are no gameplay chords.

## Context ACTION

Only one context may be active at once:

1. TITLE or RESULT: start a run.
2. A switchable row in the switch window: rotate its obstacle and pickup lane masks.
3. Otherwise during PLAY: jump.

The HUD and target row show the active context before the input is accepted. Pattern
construction prevents a required jump and a switch decision from sharing the same
window.

## First playable slice

- Three lanes and six depth rows.
- Deterministic pattern ROM with a safe route in every entry.
- Full-lane maintenance carts, low jump barriers, signal cells, and switch beacons.
- Three signal health cells.
- A 45-second run divided into three relay sectors.
- Fixed-point depth, one shared projector, and scanline row selection.
- Graybox procedural renderer first; indexed sprite assets later.

## Win, loss, and scoring

- Collision without protection removes one signal health and clears the chain.
- Signal cells add score and chain.
- Correct jump clears and successful track switches add larger rewards.
- The run ends when health reaches zero or the third relay sector is completed.
- Result records the run score and the best volatile score until reset.

Exact values are parameters until keyboard playtesting stabilizes the first slice.
