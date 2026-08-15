# TSIC FPGA Projects

A curated collection of FPGA games and hardware experiments built during and alongside TSIC 2026. The projects target the Tang Nano 4K and combine Verilog RTL, deterministic simulation, browser mirrors, reproducible asset pipelines, and Gowin implementation records.

[繁體中文](README.zh-TW.md)

This repository includes both Ives's personal extensions and student/team projects. Team projects are published with permission and keep their project IDs, official baseline, submitted requirements, implementation boundaries, and verification status. They are not presented as work authored by one person.

## Get the repository

With Git:

```bash
git clone https://github.com/IvesLiu1026/tsic-fpga-projects.git
cd tsic-fpga-projects
```

Without Git, open the repository on GitHub, choose **Code → Download ZIP**, extract it, and open the extracted folder in VS Code.

## Set up the toolchain

Use [TSIC FPGA Devkit](https://github.com/IvesLiu1026/tsic-fpga-devkit) for the Windows or macOS one-click environment. It installs and checks Gowin, Icarus Verilog, OSS CAD Suite, VS Code, playV, and the waveform viewer.

Each project has its own README and run entry. For example:

```bash
cd tsic-game-coinfall
./run-sim.sh
```

Projects with a native RTL board simulator use entries such as `make rtl-play` or `./run-rtl-play.sh`. Windows-first projects retain their `.cmd`, PowerShell, Gowin, and VS Code task workflows. See [PROJECTS.md](PROJECTS.md) for the exact command and current status of every project.

## Collection

### Personal extensions

| Project | Focus |
|---|---|
| [Coinfall / Neon Downpour](tsic-game-coinfall/) | Rainy-night coin runner with movement skills, rewards, and penalties |
| [PET RUN / Moonlit Market Dash](tsic-game-pet-runner/) | Hand-authored high-difficulty jump and slide routes |
| [RUNEWAY / Echo Vault](tsic-game-temple-runner/) | Three-lane 2.5D runner with a shared depth projector |
| [Tetris / Stackstorm](tsic-game-tetris/) | 7-bag, Hold, ghost piece, Marathon, and Blitz modes |
| [Pet Protocol: Neon Arcade](tsic-proj2-pet-protocol/) | Four-stage five-button arcade game with Counter, Pulse, and FEVER |

### Student and team projects

| Project ID | Project | Public status |
|---|---|---|
| `T1-G08-A` | [Coin Rush](tsic-game-t1a-coin-rush/) | Ready release recorded |
| `T1-G08-B` | [World IC Cup](tsic-game-world-ic-cup/) | Merged feature version requires renewed implementation verification |
| `T3-G01-A` | [BIT NUT RUSH](tsic-game-t3-g01-a-bit-nut-rush/) | Implementation evidence recorded; physical buttons and cold boot remain pending |
| `T3-G08-B` | [SKY UNLOCK](tsic-game-t3-g08-b-sky-unlock/) | Simulation and P&R pass; physical board pending |
| `T4-A` | [SPIDER SURVIVAL](tsic-game-t4-a-spider-survival/) | Group ID pending; P&R hard-pass draft; physical board pending |
| `T4-GXX-B` | [DINO GAME](tsic-game-t4-b-dino-game/) | Group ID pending; P&R safety-pass draft; physical board pending |

### Archived concepts

- [LAST SIGNAL](tsic-game-t4-a-last-signal/) is a technically verified prototype paused after playtesting found the control model too demanding.
- [TRI-GUARD](tsic-game-t4-a-concept-02/) is a superseded concept with no RTL, simulator, or bitstream claim.

## Repository boundary

This public snapshot contains source, tests, runtime assets, documentation, and reproducible converters. It intentionally excludes raw course administration, grading material, private work logs, submission archives, generated build directories, release ZIPs, and bitstreams. Verification documents retain the recorded dates, hashes, resource usage, and remaining hardware gates.

The common Project 2 baseline is [`czl0706/tsic-proj2-coin`](https://github.com/czl0706/tsic-proj2-coin) at commit `432e9ace9683961aff70fc0005bb98091c9a4419`, unless a project document states otherwise. See [ATTRIBUTION.md](ATTRIBUTION.md) for authorship and asset provenance, and [LICENSE.md](LICENSE.md) before reusing code or art.

## Contributing

Please preserve project lineage and verification honesty. Do not raise a project from `draft` or `board-pending` without traceable evidence, and do not add build products or raw submissions. Details are in [CONTRIBUTING.md](CONTRIBUTING.md).
