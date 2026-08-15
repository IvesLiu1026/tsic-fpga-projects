# Project index

The command below is the quickest local entry, not a replacement for the project's README. Run it from the named project directory after installing the [TSIC FPGA Devkit](https://github.com/IvesLiu1026/tsic-fpga-devkit).

| Role | Directory | Quick entry | Recorded status |
|---|---|---|---|
| Personal | `tsic-game-coinfall` | `./run-sim.sh` | Active personal extension |
| Personal | `tsic-game-pet-runner` | `./run-sim.sh` | Active personal extension |
| Personal | `tsic-game-temple-runner` | `./run-sim.sh` or `make rtl-play` | Active personal extension |
| Personal | `tsic-game-tetris` | `./serve-sim.sh` | Active personal extension |
| Personal worktree snapshot | `tsic-proj2-pet-protocol` | `./run-sim.sh` | Active personal extension; exported without nested Git metadata |
| `T1-G08-A` | `tsic-game-t1a-coin-rush` | `./run-sim.sh` | Ready release recorded in project lineage |
| `T1-G08-B` | `tsic-game-world-ic-cup` | `./run-sim.sh` | Current merged feature version requires renewed P&R verification |
| `T3-G01-A` | `tsic-game-t3-g01-a-bit-nut-rush` | `./run-sim.sh` or `./run-rtl-play.sh` | Implementation evidence recorded; physical input/cold boot pending |
| `T3-G08-B` | `tsic-game-t3-g08-b-sky-unlock` | `./scripts/run_simulator.sh` | Simulation-ready / board-pending |
| Archived T4-A prototype | `tsic-game-t4-a-last-signal` | `make rtl-play` | Technically verified, product direction paused |
| Superseded concept | `tsic-game-t4-a-concept-02` | Documentation only | No RTL/build claim |
| T4-A, group pending | `tsic-game-t4-a-spider-survival` | `./run-rtl-play.sh` | P&R hard-pass draft / board-pending |
| T4-B, group pending | `tsic-game-t4-b-dino-game` | `./scripts/run_simulator.sh` | P&R safety-pass draft / board-pending |

## Verification language

- **Simulation-ready** means the documented RTL or browser tests pass; it does not prove physical HDMI or input wiring.
- **P&R pass** means the recorded official Gowin synthesis, placement, routing, and timing gates passed for the documented source identity.
- **Board-pending** means SRAM programming, physical HDMI, buttons, or sustained play still require a real board.
- **Ready** is used only when the project's own release record supports it.

Generated build directories and bitstreams are intentionally absent from this public collection. Rebuild locally and review the project's `VERIFICATION.md`, `ARCHITECTURE.md`, and integration notes before programming hardware. Use SRAM first; Flash is never implied by a build or run command.
