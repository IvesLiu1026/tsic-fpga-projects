# TSIC Project: Coinfall

Coinfall 是為 Tang Nano 4K (`GW1NSR-LV4CQN48PC6/I5`) 設計的五鍵
2D arcade 遊戲。角色在雨夜城市中左右移動、可變高度跳躍、二段跳與長按
滑行，收集由上方落下的金幣，同時躲避由右側接近的地面障礙。

特殊物品包含回復 Energy 的補包、正向獎勵的飛行關卡，以及反向操作、慢跳、
反磁鐵與暴雨等懲罰。FPGA 與 browser simulator 使用相同數值、生成機率、
碰撞規則、角色 ROM、文字與狀態名稱。

畫面為 `640x480@60` HDMI，內部以 `320x240` logical pixels 即時計算，再用
2x nearest-neighbor 輸出。設計沒有 framebuffer、不依賴外部 RAM，也沒有
CPU。

## 立即執行

```bash
cd /path/to/tsic-fpga-projects/tsic-game-coinfall

# RTL、ROM 與 browser parity regression
make test

# 產生／開啟 game-state testbench 波形
make wave-state
make wave-state-view

# 啟動 browser simulator
make sim

# 啟動真正的 Verilator + SDL 互動 RTL 模擬器
make rtl-play

# 官方 Gowin synthesis + place-and-route
make build

# 顯示最近一次資源與 timing
make report

# test 後再完整 build
make verify
```

Simulator：

```text
http://127.0.0.1:8891/tsic-game-coinfall/sim/
```

## 可玩的 RTL 模擬器

`make rtl-play` 會使用 Verilator 執行真正的 Coinfall 遊戲狀態、碰撞、ROM
與 pixel renderer，再由 SDL 即時顯示。它和 browser simulator 不同：遊戲
與畫面內容都來自 Verilog。

```bash
make rtl-play
```

第一次會自動編譯；修改 RTL 或 C++ harness 後可強制重建：

```bash
make rtl-play-build
make rtl-play
```

鍵盤與實體五鍵一對一：

| RTL input | Keyboard | Coinfall 動作 |
|---|---|---|
| `BTN1` | `A` / Left | 左移 |
| `BTN2` | `D` / Right | 右移 |
| `BTN3` | `W` / Up / Space | 跳躍、二段跳 |
| `BTN4` | `S` / Down | 長按滑行 |
| `BTN5` | `M` / Shift | 長按磁鐵 |

視窗下方會顯示五顆虛擬按鈕；送入 RTL 時會亮起。極短的鍵盤點按至少會鎖存
一個 video frame，長按仍保留真實 level input 行為。`R` 重置整個 RTL，
`Esc` 離開。BTN1+BTN2 長按回首頁的板端操作也保留。

此模式不模擬 Gowin PLL、OSER10、差分輸出電氣訊號與 HDMI 線材；這些仍需
最後以實體板和螢幕驗證。

為了讓互動速度接近 60 FPS，desktop wrapper 只計算每個 `2×2` logical-pixel
block 的一個代表 pixel，跳過重複像素與大部分 HDMI blanking，再由 SDL 做
相同的 nearest-neighbor 2× 放大。遊戲每 frame 更新一次的行為、掉落物
blanking scan、ROM latency 與 renderer pipeline 仍由原始 RTL 執行；Tang
Nano 4K bitstream 使用的 production video core 沒有被修改。

最新 SRAM bitstream：

```text
build/gowin_coinfall/impl/pnr/coinfall.fs
```

## 五鍵操作

| 動作 | 實體按鈕 | FPGA Pin | Browser |
|---|---|---:|---|
| 左移 | `BTN1 / btn_1` | 19 | `A` / Left |
| 右移 | `BTN2 / btn_2` | 16 | `D` / Right |
| 跳躍、二段跳 | `BTN3 / btn_3` | 13 | `W` / Up / Space |
| 長按滑行 | `BTN4 / btn_4` | 17 | `S` / Down |
| 磁鐵 | `BTN5 / btn_5` | 18 | `M` / Shift |
| 回首頁 | BTN1 + BTN2 約 0.75 秒 | 19 + 16 | 左右同按 |
| 系統 reset | 板載 `resetn` | 14 | - |

五顆外接鍵依玩家視角由左到右，麵包板欄位為
`22, 18, 19, 20, 21`，但這些數字不是 FPGA Pin。完整 source of truth 是
[`TSIC-HW-TN4K-5BTN revision 1.0`](../TANG_NANO_4K_5BUTTON_SPEC.md)。

Raw input 為 active-low，各自經 2-FF synchronizer，再由共用 debounce bank
確認穩定狀態。

## 遊戲機制

- Title 或 game-over 畫面按任一遊戲鍵開始。
- 地面可一段跳，空中可再跳一次；按住跳躍可維持較高跳躍弧線。
- 滑行沒有倒數時間。角色在地面時按多久就滑多久，放開立即站起。
- 掉落物共用 8 個硬體 slots：普通金幣、金色寶物、青色飛行核心、青色
  Energy 補包，以及四種紅色懲罰圖示。
- 每局把 title 等待時間混入 LFSR seed；一般雨依進度以 `9..24`、`7..22`、
  `5..20` frames 的寬間隔生成，x 混合高低位元組、y 在 `24..39` 間錯開。
  共享風向約每 64 frames 改變一次，不增加 per-drop drift registers。
- 完整掉落池為 62.5% coin、12.5% gold、6.25% flight、6.25% Energy Pack、
  12.5% 四種懲罰；特殊物比例是上一版的兩倍。
- Energy 每 128 frames 才自然消耗 1，障礙傷害降為 14；補包回 20、飛行回 14，
  只靠自然消耗約可玩 134 秒。
- 飛行持續 420 frames，只有左右控制；障礙暫停，金幣全部是正向獎勵並依
  可預測的左右波形排列。最後 90 frames 顯示 `LANDING` 並自動降回地面。
- 四種懲罰共用紅色，但輪廓分別是雙向箭頭、沙漏、爆散環與閃電；形狀直接
  對應 `REVERSE`、`SLOW`、`REPULSE`、`STORM`，碰到前就能判斷結果。
- 磁鐵吸取 coin、gold、flight 與 Energy 補包，不吸紅色懲罰；`REPULSE`
  時按磁鐵反而會把所有物品推離角色。
- 連續收集 10 個以上為 2x，20 個以上為 4x。漏掉 coin/gold、撞障礙或吃到
  懲罰會中斷 combo。
- 障礙包含 crate、低空 sign、spikes 與高 tower。Tower 需要長按高跳或
  二段跳，sign 則需要滑行。
- 右上角會顯示飛行／降落／懲罰名稱與剩餘量，讓碰撞後的效果可以立即辨認。
- FPGA 版 Top 3 在 reset 或斷電前保留；browser 版存於 localStorage。

所有精確數值與策略見 [GAME_GUIDE.md](GAME_GUIDE.md)。

## FPGA 架構

```text
27 MHz input
    |
    +-> PLL 126 MHz ---------------------> 5x TMDS serializer
    |
    +-> CLKDIV /5 = 25.2 MHz pixel clock
             |
             +-> exact 800x525 video timing
             +-> 60 Hz game-state updates
             +-> 8-slot sequential drop engine
             +-> 3 horizontal-blanking line descriptors
             +-> procedural city/rain/obstacles
             +-> pet, font and fixed-message BSRAM ROMs
             +-> palette RGB -> TMDS encode
```

最新完整 P&R：

```text
Logic       3667 / 4608   80%
Register     973 / 3573   28%
CLS         2036 / 2304   89%
BSRAM          3 / 10     30%
DSP            0 / 16      0%
Pixel Fmax    27.948 MHz
Required      25.200 MHz
Setup/Hold     0 / 0 violations
```

實際 pixel clock 固定為 25.2 MHz，Fmax 餘裕約 2.748 MHz／10.9%。這是完整
Energy 補包、飛行、四種懲罰、四種障礙與八個掉落 slots 都保留後的結果。

資料流與硬體取捨見 [ARCHITECTURE.md](ARCHITECTURE.md)，每輪嘗試與被撤回的
方案見 [OPTIMIZATION_LOG.md](OPTIMIZATION_LOG.md)。

## 專案結構

```text
fpga/src/top.v                         board clock/buttons/HDMI integration
fpga/src/coinfall.cst                  Tang Nano 4K pin constraints
fpga/src/game/coinfall_defs.vh         game/drop/obstacle/penalty constants
fpga/src/game/coinfall_state.v         physics, drops, scoring, leaderboard
fpga/src/game/coinfall_bcd_display.v   shared 20-bit sequential BCD engine
fpga/src/video/coinfall_renderer.v     scanline renderer and HUD
fpga/src/video/coinfall_video_core.v   game/video integration
fpga/src/common/                       pet, font and message ROM modules
fpga/src/assets/                       generated ROM data
fpga/tools/build_message_rows.py       fixed-message ROM generator
fpga/tests/                            Icarus RTL testbenches and frame dump
sim/                                   browser simulator
tests/simulator_smoke.cjs              browser parity smoke test
build-fpga.sh                          reproducible Gowin build
```

保留的 upstream/basic `tsic-proj2-coin` 不會被這份 build 修改。

## macOS 與 nvim

工作區已安裝並驗證：

```text
nvim 0.10.4
svls 0.2.14
Icarus Verilog
Verilator
Yosys / nextpnr-himbaechel
Gowin gw_sh / programmer_cli
openFPGALoader
PowerShell 7
```

建議工作方式：

```bash
cd /path/to/tsic-fpga-projects/tsic-game-coinfall
nvim .
```

在 nvim 可用 `:terminal make test` 做 regression，或設定
`set makeprg=make` 後執行 `:make rtl-test`。Verilog LSP 使用現成的
`svls`；Gowin build 由 terminal 中的 `make build` 執行，不需要 upstream
的 PowerShell build 腳本。

若需要追查玩家物理、技能、掉落物或 FSM，可在 terminal 執行
`make wave-state` 產生 `build/debug/state_gameplay.vcd`，再用
`make wave-state-view` 從 terminal 啟動 Surfer。正常的 `make rtl-test`
不會啟用 VCD dump，因此 regression 速度與輸出維持不變。

環境重查：

```bash
../tools/tsic-env-check.sh
```

## 上板規則

Tang Nano 4K、JTAG 與實體 HDMI 是工作區共享的獨占資源。任何 detect、
SRAM/Flash programming 或實機驗證前，必須先確認其他 task 沒有使用板子，
並依協作規則取得：

```text
/tmp/tsic2026-board.lock
```

取得 lock 後優先使用可逆的 SRAM upload：

```bash
../tools/tsic-upload.sh \
  build/gowin_coinfall/impl/pnr/coinfall.fs
```

目前 E10 bitstream 已在持有 lock 時完成 SRAM upload、CRC check 與 USB HDMI
title 畫面驗證；沒有覆寫板上 Flash。Flash upload 只在明確需要斷電保存時使用。
