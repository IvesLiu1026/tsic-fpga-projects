# RUNEWAY // ECHO VAULT

`TSIC ARCADE` 原創三跑道 2.5D streaming runner，目標為 Tang Nano 4K（`GW1NSR-LV4CQN48PC6/I5`）與 `640x480@60` HDMI。作品不使用 Temple Run 名稱、商標或素材；角色 KITE、Echo Vault 世界觀、障礙與視覺均為本專案原創。

核心不是 polygon GPU。場景以 `320x240` logical pixel 即時計算，再做 2× nearest-neighbor 輸出；沒有 framebuffer、Z-buffer、general-purpose triangle rasterizer 或外部記憶體。

## 立即執行

```bash
cd /path/to/tsic-fpga-projects/tsic-game-temple-runner

# 一鍵 RTL regression
make test

# browser simulator（開啟 http://127.0.0.1:8878/sim/）
make sim

# 官方 Gowin synthesis + P&R + 資源/時序 gate
make build

# RTL + 完整 FPGA build
make verify
```

Gowin 產物位於：

```text
build/gowin_runeway/impl/pnr/runeway.fs
```

## 操作

| 動作 | FPGA 五鍵 profile | Physical Pin | Browser |
|---|---|---:|---|
| 左換道 | `BTN1 / btn_1` | 19 | `A` / `←` |
| 右換道 | `BTN2 / btn_2` | 16 | `D` / `→` |
| 跳躍 / 開始 / 重來 | `BTN3 / btn_3` | 13 | `W` / `↑` / `Space` |
| 滑行 / 開始 / 重來 | `BTN4 / btn_4` | 17 | `S` / `↓` |
| ECHO PHASE / 開始 | `BTN5 / btn_5` | 18 | `E` / `X` |
| 暫停 | BTN1＋BTN2 同按 | 19＋16 | `P` 或左＋右 |
| 系統 reset | 板載 `resetn` | 14 | — |
| 靜音 | — | — | `M` |

Pin/profile 依照 [TSIC-HW-TN4K-5BTN revision 1.0](../TANG_NANO_4K_5BUTTON_SPEC.md)。五顆 active-low inputs 各自經 2-FF synchronizer，再共用 1 ms sample timebase、要求四次一致取樣，形成約 4 ms debounce。語意在 `runner_input_mapper` 指定；jump、slide、phase 均有 7-frame buffer。

## 遊戲規則

- 8 個 depth-row slots；每 row 用 coin/obstacle 的 3-bit lane mask 表示密集路線。
- 黃色 seal 必須跳；洋紅 echo gate 必須滑行。
- 安全 pattern ROM 永遠保留至少一條路，且至少一枚 coin 位於安全 lane。
- coin、成功越障與近失都延長 `FLOW`；高 FLOW 增加距離與事件得分。
- BTN5 消耗 8 點能量啟動 18-frame `ECHO PHASE`；正確 jump/slide 會保留技能，只有操作失誤撞上障礙時才消耗 phase clear，獲得 75 基礎分與 `+3 chain`。
- coin／技巧越障／near-miss 分別補充 1／3／2 點 phase 能量，最多儲存三次；HUD 以三格青色 charge 顯示。
- 三格 signal health。受擊會清 combo、短暫無敵並降低速度；歸零進入 game over。
- 速度由 `1.125 depth/frame` 緩升至 `2.25 depth/frame`，spawn interval 由 48 frame 收緊至 24 frame。
- 高分保留於 FPGA 暫存器，重來不清除；重新上電會清除。

詳盡玩法與測試旅程見 [GAME_GUIDE.md](GAME_GUIDE.md)，資料路徑見 [ARCHITECTURE.md](ARCHITECTURE.md)，P&R 紀錄見 [OPTIMIZATION_LOG.md](OPTIMIZATION_LOG.md)。

## 架構摘要

```text
27 MHz in -> PLL 126 MHz -> CLKDIV /5 -> 25.2 MHz pixel
                 |                            |
                 |                            +-> timing 800x525
                 |                            +-> runner_state
                 |                            +-> blanking-time row selector
                 |                            +-> scanline road/sprites/HUD
                 |                            +-> 4-bit palette -> RGB888
                 +-> OSER10 5x TMDS <---------+-> TMDS encode
```

物件只儲存 `valid + depth + coin mask + obstacle mask + kind`。每 frame 由一個 quadratic projector 依序處理 8 rows，將 `screen_y / lane_spread / scale` 寫入窄暫存器。每條 horizontal blanking 再以 8 clocks 選出碰到下一 scanline 且最近的 row；active video 因此只需畫一個 row 的三 lane，仍維持每 clock 一 pixel。

## 驗證

`run-rtl-tests.sh` 包含：

- `projection_tb`：quadratic depth→screen mapping、lane spread、離散 scale。
- `collision_rules_tb`：coin、jump、slide、phase clear、crash、near-miss。
- `debounce5_tb`：五鍵共享 timebase 與四次一致取樣。
- `input_mapper_tb`：BTN1..BTN5 對應 left/right/jump/slide/phase。
- `spawn_pattern_tb`：16 patterns 全部可通行且具有安全 coin route。
- `state_flow_tb`：title、五鍵 buffer、phase、pause、game over、高分、restart。
- `video_timing_tb`：640×480 active window、sync polarity、frame cadence。
- `simulator_smoke.cjs`：實際載入 browser JS、驗證五個 controls 與 E 鍵 phase activation。
- 完整 game/video RTL 與 TMDS encoder compile check。

`build-fpga.sh` 會使用官方 Gowin `gw_sh`，在新專案自己的 `build/` 內重建，最後由 `tools/report_summary.py` 驗證：

- setup violated endpoints = 0
- hold violated endpoints = 0
- pixel Fmax ≥ 30 MHz（25.2 MHz 是實際工作時脈）
- DSP 使用量為 1–4/16
- BSRAM ≤ 8/10

最新完整 build 的結果是：

```text
Logic      3844 / 4608   84%
Register   1067 / 3573   30%
CLS        2070 / 2304   90%
BSRAM         0 / 10      0%
DSP           1 / 16      4%  (MULT9X9)
Pixel Fmax   30.487 MHz
Setup/Hold violations    0 / 0
```

Logic/CLS ≤ 90% 仍由報告檢查並顯示警告；完整逐輪數據見最佳化紀錄。

## 板子互斥規則

本 repo 的 build/test 不會呼叫 `openFPGALoader`。進行 detect、SRAM/Flash program 或實體畫面驗證前必須：

1. 先用 Codex task/thread 工具確認其他 TSIC task 沒在用板。
2. 確認 `/tmp/tsic2026-board.lock` 不存在。
3. 以 task 名稱與 ISO 時間建立 lock。
4. 測完後無論成功失敗都移除 lock。

若 lock 已存在就不可 detect、不可搶板；仍可安全執行 simulator、RTL tests、Gowin build 與文件工作。

## 已知限制

- FPGA 版沒有音訊；browser 版使用簡短 Web Audio cue。
- 高分是 volatile register，斷電後不保存。
- scanline selector 每條線只 composite 最近的一個 depth-row；極端重疊時遠 row 會被遮蔽，這是刻意的 painter 最佳化。
- 角色與障礙是程序式 4-bit palette pixel art，未配置大型 sprite atlas；避免耗用珍貴 BSRAM。
- HDMI 只驗證數位 timing/P&R 時，實體顯示器相容性仍需遵守共享板 lock 流程完成最終 smoke test。

## 專案隔離

本專案只位於 `tsic-game-temple-runner`。`tsic-proj2-coin` 與 `tsic-proj2-pet-protocol` 僅曾作唯讀板級參考，未被本專案的腳本修改、清理、reset 或覆蓋。
