# TSIC ARCADE // TETRIS

面向 Tang Nano 4K（`GW1NSR-LV4CQN48PC6/I5`）的 640×480@60 HDMI 復古街機 Tetris。遊戲規則、棋盤、HUD 與逐像素畫面都在 FPGA 內即時運作；同一專案也附有可直接遊玩的 browser simulator。

RTL、browser companion、規則 regression 與官方 Gowin P&R 均已完成。最終 bitstream 的 pixel-domain Fmax 為 35.436 MHz，setup/hold violations 為 0/0；Logic／CLS 為 63%／83%，詳見 [docs/VALIDATION.md](docs/VALIDATION.md)。

## 特色

- `TSIC ARCADE / TETRIS` attract 畫面、霓虹像素棋盤、HOLD、NEXT、SCORE、HIGH、LEVEL、LINES 與倒數 HUD。
- 10×20 棋盤、七種 tetromino、ghost piece、單顆 next preview，以及每顆限用一次的 Hold。
- 完整隨機 7-bag：free-running LFSR 取樣 compact Fisher–Yates code，涵蓋全部 5040 種排列，每袋七顆各出現一次。
- MARATHON 無限模式與 2:00 BLITZ 計分模式；BLITZ 暫停時不偷扣時間。
- 順時針旋轉與循序 wall kick、soft/hard drop、約 0.5 秒落地調整時間，以及四段 DAS、ARR、SDF handling 設定。
- 20-frame 消行閃爍動畫、combo、Tetris back-to-back 與等級加速。
- pause、game over、restart，以及五顆實體鍵的專用 Hold 和 chord hard drop。
- 16 色 indexed palette、程序式背景與 BSRAM 5×7 glyph；沒有 framebuffer 或背景 bitmap。
- Browser simulator 直接移植現行 FPGA 的固定 60 Hz 規則、640×480 座標、16 色 palette、5×7 ROM 字型與五鍵/chord 操作，並支援鍵盤、滑鼠、multi-touch 與響應式縮放。
- Icarus Verilog 規則／輸入 testbench、官方 Gowin synthesis/P&R 與報告摘要腳本。

## 快速開始

需求：`iverilog`、`vvp`、Python 3；正式 FPGA build 另需 macOS Gowin IDE。`tools/gowin-env.sh` 預設從 `$HOME/Applications/GowinIDE.app/Contents/Resources/Gowin_EDA` 尋找工具，也可事先設定 `GOWIN_HOME`。

```bash
cd /path/to/tsic-fpga-projects/tsic-game-tetris

# RTL testbench
make test

# Browser simulator；開啟 http://127.0.0.1:8080
make sim

# 官方 Gowin synthesis + P&R + timing report
make build

# 重看最近一次 Gowin 摘要
make report

# test 後接完整 build
make
```

直接使用腳本的等價命令是 `./run-tests.sh`、`./serve-sim.sh`、`./build-fpga.sh` 與 `./tools/report-summary.sh`。

## 五顆實體鍵

按鍵為 active-low，先經 2-FF synchronizer，再以連續兩個 60 Hz sample 相同才接受的共享 debounce 轉成遊戲 action。

| 實體鍵 | Pin | 遊戲操作 |
|---|---:|---|
| BTN1 | 19 | Hold／儲存與交換；每顆只能一次；attract 畫面切換模式 |
| BTN2 | 16 | 立即 hard drop；attract 開始；game over 重新開始 |
| BTN3 | 13 | 左移；按住有 DAS/ARR 連發 |
| BTN4 | 17 | 順時針旋轉；attract 畫面也可開始 |
| BTN5 | 18 | 右移；按住有 DAS/ARR 連發 |
| BTN3 + BTN5 | — | 同時按住 soft drop；不會左右移動 |
| BTN1 + BTN4 | — | 遊戲中同時按住約 0.5 秒 pause／resume |

這份 pinout 直接遵守工作區的 [`TSIC-HW-TN4K-5BTN` revision 1.0](../TANG_NANO_4K_5BUTTON_SPEC.md)：五顆外接鍵固定依玩家視角為 `19,16,13,17,18`。Pin 15 是板載 `USR_KEY_2`，不再當作外接 gameplay button。

Attract 畫面中，BTN3 選 MARATHON、BTN5 選 BLITZ、BTN1 切換模式。Handling chord 也只在 attract 生效：先按 BTN1，再於兩個 frame 內加入 BTN3／BTN5／BTN4，分別切換 DAS／ARR／SDF；BTN1+BTN3+BTN5 回到預設。遊戲中 BTN1 會延後兩個 frame 才送出 Hold，讓近乎同時的 BTN1+BTN4 不會先誤換方塊。

四段設定以 60 Hz frame 為單位，而且 reset／斷電後回預設：DAS=`6/9/12/16` frames（100/150/200/267 ms），ARR=`1/2/4/6` frames（17/33/67/100 ms），SDF=`8/4/2/1` frames 一格（7.5/15/30/60 cells/s）。預設為 DAS 2、ARR 2、SDF 3。

BTN1 與 BTN2 因此分別是獨立 Hold 與獨立瞬降；soft drop 則使用右側 BTN3+BTN5 chord，在不增加第六鍵的前提下保留可調 SDF。

## Browser simulator 操作

畫面下方由左到右同樣是 BTN1–BTN5：`H / S / A / K / D`，可用滑鼠或觸控操作。

| 鍵盤 | 操作 |
|---|---|
| `H` / `C` / `Shift` | BTN1 Hold；title 畫面切換 MARATHON / BLITZ |
| `S` | BTN2 hard drop；title 開始；game over 重開 |
| `A` / `←` | BTN3 左移；title 選 MARATHON |
| `K` / `↑` | BTN4 順時針旋轉；title 開始 |
| `D` / `→` | BTN5 右移；title 選 BLITZ |
| `A` + `D` | BTN3+BTN5 soft drop |
| `H` + `K` 長按 | BTN1+BTN4 pause／resume |
| `Space` | hard drop；title／game over 開始或重開 |

畫面上的 BTN1–BTN5 可以同時按，因此 soft drop、pause 與 title handling chords 都可用滑鼠／multi-touch 操作。Attract 畫面的設定方式與板端完全相同：BTN1+BTN3／BTN5／BTN4 分別循環 DAS／ARR／SDF，BTN1+BTN3+BTN5 回預設。

Simulator 使用固定 60 Hz tick，重現目前 RTL 的 tetromino masks、spawn、kick 順序、重力、lock delay、8 次 reset 上限、20-frame line clear、計分、模式與狀態轉移；renderer 也沿用 640×480 邏輯座標、palette 與同一份 `font5x7.mem`。它不是 TMDS／BSRAM pipeline 的 cycle-accurate 模擬，仍不能取代 RTL testbench 與實體 HDMI 驗證。

## 規則與計分

FPGA 內部 level 從 0 開始，每累積 10 行加 1；計分倍率使用 `level + 1`。

| 事件 | 分數 |
|---|---:|
| Soft drop | 每下降一格 +1 |
| Hard drop | 每下降一格 +2 |
| Single | `100 × (level + 1)` |
| Double | `300 × (level + 1)` |
| Triple | `500 × (level + 1)` |
| Tetris | `800 × (level + 1)` |
| Back-to-back Tetris | 在 Tetris 基礎分上再加 50% |
| 連續消行 combo | 從第二次連續消行起，另加 `50 × combo × (level + 1)` |

沒有消行會重置 combo；非 Tetris 的消行會中斷 B2B，沒有消行的落塊不會中斷 B2B。BLITZ 沿用同一套計分，從實際 gameplay 2:00 開始倒數，暫停期間停止，歸零後結算。High score 在 FPGA 軟重開後保留，但 reset 或斷電即消失；FPGA 沒有非揮發、多筆排行榜。Browser mirror 也採用這個 session-only 行為；`RESET FPGA` 或重新整理頁面相當於硬體 reset。

FPGA 下落週期是 `max(2, 30 - 2×level)` frames：level 0 約每 0.5 秒下降一格，level 14 以上最快約每 33 ms 一格。方塊接地後另有 30 frames（約 0.5 秒）lock delay；期間成功左右移動或旋轉會重新計時，單顆最多重置 8 次。BTN2 hard drop 仍會立即鎖定。

## 專案結構

```text
src/top.v                    PLL、reset、buttons、game、video、HDMI 整合
src/game/input_mapper.v      五鍵、DAS/ARR/SDF、Hold 與 chords
src/game/tetris_core.v       棋盤、7-bag、Hold、兩種模式、碰撞、計分、狀態機
src/game/tetris_board_ram.v  兩顆 mirrored SDP BSRAM 的 20×10 occupancy
src/video/tetris_video.v     640×480 active-pixel board/HUD/mode renderer
src/common/frame_debounce5.v 五鍵共用的 60 Hz debounce
src/common/font5x7_rom.v     1-cycle、1-BSRAM HUD/font row lookup
src/assets/font5x7.mem       可重現的 5×7 字型來源
src/hdmi/                    SVO timing、TMDS encoder、OSER10/ELVDS
src/ip/                      Gowin PLLVR 與 CLKDIV
tests/                       RTL testbench
sim/                         Browser simulator
tools/report-summary.sh      Gowin resource/timing 摘要
docs/ARCHITECTURE.md         RTL 與 clock/video 架構
docs/VALIDATION.md           測試、P&R 門檻、板端安全流程
```

## 已知限制

- FPGA 只提供順時針旋轉；wall kick 是共用的六候選循序策略，不是完整 SRS，也沒有 T-spin 判定。
- FPGA 的 7-bag 由 deterministic LFSR 與人類按下 START 的時點取樣，不是密碼學亂數；若 reset 後在完全相同 clock 按鍵，仍可能重現同一順序。
- FPGA 與 Browser mirror 的 lock delay 都是 30 個 60 Hz frame，成功的落地左右移動／旋轉最多重置 8 次；不是 TETR.IO 的完整 move-reset 規則。
- Browser 與 FPGA 都是 Fisher–Yates 7-bag，唯一刻意保留的規則端隨機差異是 Browser 使用 `Math.random()`，FPGA 使用 free-running LFSR 在人類時點取樣；兩者都保證每袋七種各一顆。
- BLITZ 是受現代 score-attack 啟發的兩分鐘模式，沿用本專案的 line/combo/B2B 計分；不是 TETR.IO 規則、排行榜或網路服務的複製品。
- FPGA 與 Browser mirror 的 high score、mode、handling 都不寫入非揮發儲存；reset 後回預設，也沒有 Top 5 名字。
- HDMI 路徑只有 640×480@60 視訊，沒有 audio packetizer。
- 本次 lock-delay bitstream 已於 2026-07-14 13:13 成功載入實體板 SRAM 且 CRC 通過，沒有修改 Flash；目前等待 user playtest 確認落地調整手感。後續 JTAG 操作仍須遵守 [docs/VALIDATION.md](docs/VALIDATION.md) 的共享板 lock 流程。
- 最終 P&R 為 Logic 2871/4608（63%）、CLS 1907/2304（83%）、Register 1169/3573（33%）、BSRAM 3/10；pixel Fmax 35.436 MHz 且 setup/hold 0/0，所有資源與 timing 目標均有餘裕。
