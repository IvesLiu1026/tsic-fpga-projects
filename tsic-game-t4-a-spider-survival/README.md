# SPIDER SURVIVAL — T4-A

Status: **FPGA build-ready draft; physical-board verification pending**. All automated
RTL, frame, virtual-board, synthesis, placement, routing, timing, and bitstream gates
pass. The group identifier is still pending, so the project is recorded as `T4-A` and
does not yet receive a `projects/student/` alias.

SPIDER SURVIVAL is a 60-second, three-button survival game for Tang Nano 4K. Peter runs
through a rainy street collecting web tokens and avoiding cars, shurikens, and falling
billboards. A spider emblem starts a timed rooftop swing mode with a higher multiplier,
harder hazards, and a larger score penalty on damage.

## Controls

| Mode | LEFT | ACTION | RIGHT |
|---|---|---|---|
| Title / Result | — | Start / retry | — |
| Peter | Run left | Jump | Run right |
| Spider-Man | Aim toward 30° | Hold to charge web; release to attach | Aim toward 60° |

Keyboard simulator mappings are `A`/Left, Space/Enter/`E`, and `D`/Right. `R` resets.
The physical profile is active-low LEFT pin 13, ACTION pin 17, RIGHT pin 18, and reset
pin 14.

## Implemented playable scope

- two distinct play scenes and control models;
- web pickups, spider-emblem transformation, combo, score multiplier, and score penalty;
- arachnid hormone meter: at threshold, heal one HP if damaged, otherwise grant a
  one-hit shield;
- elapsed-time difficulty and obstacle counter;
- 3 HP, shield feedback, deterministic spawns, and result/retry;
- real RTL through a Verilator + SDL virtual board;
- official Gowin bitstream plus separate SRAM and Flash scripts.

Boss QTE and random bird-caused web snapping remain explicitly deferred. Adding either
requires its own deterministic tests, playability pass, and a fresh official P&R run;
they are not silently enabled just because the first playable leaves some headroom.

## Play on the RTL virtual board

```bash
cd /path/to/tsic-fpga-projects/tsic-game-t4-a-spider-survival
./run-rtl-play.sh
```

The launcher incrementally rebuilds the real Verilated state/renderer and opens the
SDL board window. Use `./run-rtl-play-full-spec.sh` when exact 800x525 video timing is
more important than simulator speed. Headless smoke targets remain available through
`make rtl-play-smoke` and `make rtl-play-full-spec-smoke`.

## Build and program

```bash
make test
make frames
make build
./program-sram.sh
./program-flash.sh --confirm-flash
```

The accepted Tang Nano 4K build uses 3,391/4,608 Logic (74%), 1,881/2,304 CLS
(82%), 4/10 BSRAM, and reaches 30.078 MHz in the 25.2 MHz pixel domain. The generated
bitstream and current production source are bound by SHA-256 manifests before either
programmer may run.

The Flash script requires the literal confirmation flag and is never called by
`make build` or the SRAM script. Neither SRAM nor Flash programming was performed
during this implementation. See `VERIFICATION.md` before calling the draft
physical-board verified.

## Lineage

The official baseline is `tsic-proj2-coin-original` commit
`432e9ace9683961aff70fc0005bb98091c9a4419`. Gameplay is a new implementation of the
preserved submission above. Board/video techniques referenced from existing projects
are itemized in `INTEGRATION_NOTES.md`; sibling game source is not compiled.
