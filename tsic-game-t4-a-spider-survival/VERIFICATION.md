# Verification

Last update: 2026-08-05.

Current status: **FPGA build-ready draft; physical-board verification pending**. The
accepted `.fs` is tied to the current production source, top, part, place/route options,
and its own checksum. No physical-board programming or verification has been performed.

| Layer | Status | Evidence |
|---|---|---|
| Submission preservation/hash | PASS | SHA-256 `3d1457e05b653899bfca6f2f61d2a53dac90cfb436419343c6e1124364475209` |
| GPT Image 2 sources and deterministic atlas freshness | PASS | source/output hashes and `make asset-check` |
| Input/state/mode/combo/hormone/collision RTL tests | PASS | five state/spawn tests in `make test` |
| Shared BCD and complete production video compile | PASS | dedicated BCD TB plus Verilog-2001 production compile gate |
| Exact 800x525 video timing | PASS | active-pixel/sync/frame-tick timing TB |
| Deterministic RTL frames | PASS | five exact scene hashes below |
| Fast Verilator + SDL virtual board | PASS | 16-frame keyboard/input/state smoke journey |
| Full-spec Verilator + SDL virtual board | PASS | 800x525 timing shell, same 16-frame smoke journey |
| Browser mirror | N/A | omitted by explicit user workflow choice |
| Official Gowin synthesis + P&R | PASS | complete placement/routing/bitstream and strict report gate |
| Physical HDMI and three buttons | NOT TESTED | requires shared board |
| SRAM programming | NOT PERFORMED | separate script only |
| Flash programming | NOT PERFORMED | guarded separate script only |

## Deterministic frame evidence

| Scene | SHA-256 |
|---|---|
| Title | `6dc153111741b8ef2ebfb9a290a8298481f3f4a1bf9f9378b974078561aa92a4` |
| Peter street | `36bc6443c6758e36918f086a5548d480f0e89615942b926d60db33f5391402d3` |
| Spider rooftop | `fd9d3f2712ac47840314c53aeb3a60f4243a07c7d52860b4f25011084b7dcf5c` |
| Damage feedback | `ceca626c2041794b9c570e9236444ad1e5d214564dc84a88fa2e872e70af8121` |
| Result | `5d8b545a7394fed19ecc7fb8bc34a62f54744c5e76bda141dd7a0492f1f89e0c` |

## Accepted Gowin build

| Item | Accepted result |
|---|---:|
| Device/top | `GW1NSR-LV4CQN48PC6/I5`, `top` |
| Place/route options | `2` / `1` |
| Logic | 3,391 / 4,608 (74%) |
| Registers | 622 / 3,573 (18%) |
| CLS | 1,881 / 2,304 (82%) |
| BSRAM / DSP | 4 / 10; 0 / 16 |
| Pixel Fmax | 30.078 MHz for 25.2 MHz constraint |
| Setup / hold / TNS | 0 violations / 0 violations / 0 ns |
| Reset recovery / removal minimum slack | 0.232 ns / 2.267 ns |
| Placement/routing/unplaced cells | complete / complete / 0 |
| Production source SHA-256 | `0a231137d0e7da66e0c76c361690a166a3ec76474c0ff90192cec0cc19e09042` |
| Bitstream SHA-256 | `ac1130b877edf23d25f451e1a76b1f9621edebcc5f73b5dd7d9a97b373ac3e2e` |

Evidence lives in `build/gowin_spider_survival/BUILD_MANIFEST.txt`,
`SOURCE_MANIFEST.sha256`, `impl/pnr/spider_survival.rpt.txt`, timing reports, and
`impl/pnr/spider_survival.fs`. `scripts/verify_build_manifest.sh` rejects missing,
symlinked, stale, malformed, or hash-mismatched evidence before programming.

The build passes the project gates: pixel Fmax is at least 30 MHz, setup/hold and TNS
are clean, recovery/removal slack is non-negative, Logic/CLS are below 90%, BSRAM is
at most 8/10, all `.mem` inputs loaded, and there are no unplaced cells. The remaining
release gap is an actual SRAM boot followed by HDMI, three-button, and sustained-play
testing; Flash should be considered only after that SRAM acceptance.
