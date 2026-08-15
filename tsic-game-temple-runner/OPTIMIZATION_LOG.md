# Optimization Log

目標裝置：`GW1NSR-LV4CQN48PC6/I5`。Mandatory gate 是 25.2 MHz domain 零 setup/hold violation；本專案另外把 Pixel Fmax ≥ 30 MHz、Logic/CLS ≤ 90%、BSRAM ≤ 8/10、DSP 1–4/16 當作交付目標。每次結構性改動後都重新跑官方 Gowin synthesis 與 P&R。

## Milestone 1 — direct painter baseline

```text
Result       synthesis resource failure before P&R
Logic        7091 / 4608
Breakdown    4617 LUT, 2474 ALU
Cause        8 rows × 3 lanes of bounding-box math expanded per pixel
```

這輪證實 game state 與板級 elaboration 正確，但 direct parallel painter 不適合 4K device。

## Milestone 2 — horizontal-blanking row selector

每條 horizontal blanking 以 8 clocks 循序選 row，active video 只計算一個 row × 三 lane；road 常數乘法改為 shift/add，並移除 renderer combinational latch。

```text
Logic / CLS  4236 / 4608 (92%), 2219 / 2304 (97%)
Pixel Fmax   18.626 MHz
Setup/Hold   78 / 0 violations
```

資源首次可放入，但組合 pixel path 太長。

## Milestone 3 — registered world/scene/UI pipeline

將世界、物件、HUD 依序註冊，TMDS control 一併對齊。

```text
Logic / CLS  3978 / 4608 (87%), 2117 / 2304 (92%)
Pixel Fmax   23.835 MHz
Setup/Hold   44 / 0 violations
```

## Milestone 4 — blanking-time road precompute

道路中心、半寬、lane boundary 與 edge 在前一條 horizontal blanking 分五拍計算；active pixel 只做範圍比較。high-score update 也移出碰撞拍。

```text
Logic / CLS  3643 / 4608 (80%), 1991 / 2304 (87%)
Pixel Fmax   25.212 MHz
Setup/Hold   0 / 0 violations
```

這是第一個通過實際 25.2 MHz mandatory gate 的版本。

## Milestone 5 — glyph/palette split and deferred score add

UI decode 與 glyph/palette 分開註冊，score gain 先鎖存、下一 pixel clock 再相加。

```text
Logic / CLS  3661 / 4608 (80%), 1997 / 2304 (87%)
Pixel Fmax   27.146 MHz
Setup/Hold   0 / 0 violations
```

## Milestone 6 — collision event pipeline audit

coin/style/near/crash 改成 frame crossing 蒐集、下一拍更新 gameplay、再下一拍更新 score，切斷 `speed_fp` 到 combo/flash 的長路徑。

```text
Logic / CLS  3608 / 4608 (79%), 1959 / 2304 (86%)
Pixel Fmax   33.543 MHz
Setup/Hold   0 / 0 violations
DSP          0 / 16
```

這輪雖超過 30 MHz，synthesis log 卻指出 projector 被 swept；進一步稽核發現投影結果缺少一個不會被跨時序最佳化消除的持續畫面 consumer，因此不把此輪當最終成果。

## Milestone 7 — retained shared DSP projector

billboard selector 繼續使用 `screen_y/spread/scale`；另以所有 projected row bits 的 reduction 驅動遠景 echo-gate glint，使投影資料明確進入最終 RGB。8×8 square 使用一顆 vendor `MULT9X9`，RTL test 則使用等價 behavioral model。

```text
Logic       3767 / 4608   82%
Register    1089 / 3573   31%
CLS         2034 / 2304   89%
BSRAM          0 / 10      0%
DSP            1 / 16      4%  MULT9X9
Pixel Fmax    32.342 MHz
Setup/Hold     0 / 0 violations
```

## Milestone 8 — canonical five buttons and ECHO PHASE (final)

加入 `btn_1..btn_5` canonical ports、正式 Pin `19/16/13/17/18`、第五鍵 phase buffer、三次 charge、phase-clear scoring 與精簡 HUD。每次結構改動都重跑 P&R：

| 版本 | Logic | CLS | Fmax | Setup/Hold | 結果 |
|---|---:|---:|---:|---:|---|
| 直接五鍵＋6-bit energy | 88% | 93% | 30.127 MHz | 0/0 | CLS 偏高 |
| 5-bit power-of-two energy | 87% | 95% | 32.944 MHz | 0/0 | placer packing 偏高 |
| 窄 event/spawn registers | 86% | 92% | 29.876 MHz | 0/0 | 未過 strict 30 MHz |
| 簡化 RTL phase feedback | 84% | 91% | 29.996 MHz | 0/0 | 差 0.004 MHz |
| 五鍵共享四次取樣 debounce | 84% | 90% | 30.487 MHz | 0/0 | 最終通過 |

最終數據：

```text
Logic       3844 / 4608   84%
Register    1067 / 3573   30%
CLS         2070 / 2304   90%
BSRAM          0 / 10      0%
DSP            1 / 16      4%  MULT9X9
Pixel Fmax    30.487 MHz
Setup/Hold     0 / 0 violations
```

最終 bitstream：`build/gowin_runeway/impl/pnr/runeway.fs`。`build-fpga.sh` 以 `--strict-target` 執行報告解析，因此低於 30 MHz、任何 setup/hold violation、BSRAM 超過 8 或 DSP 不在 1–4 都會使 build 失敗。
