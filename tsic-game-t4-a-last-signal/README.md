# LAST SIGNAL / 末班訊號

> **產品方向：PAUSED（2026-08-02）** — 使用者實際試玩後判定三線換道、跳躍與
> context switch 的組合太難上手。本資料夾保留為已驗證的技術原型與 2.5D／SDL／
> P&R 參考，不再代表 T4-A 的現行遊戲方向；不刪除、不假裝成完成的玩家版本。

T4-A 的三鍵、RTL-first、三跑道 streaming 2.5D 遊戲。目標平台為 Tang Nano
4K (`GW1NSR-LV4CQN48PC6/I5`) 與 `640x480@60` HDMI。

玩家控制維修機器人 MUX 穿越斷電的城市軌道，在三個 relay sector 結束前
恢復訊號。一般 ACTION 是跳躍；當前方 switch row 亮起時，同一顆 ACTION 會
旋轉該排的障礙與 signal-cell lane mask。這讓三顆按鈕不需要 chord、雙擊或
隱藏模擬器功能。

## 目前狀態（更新至 2026-08-02）

這一版已通過自動 RTL regression、deterministic RTL frame、fast/full-spec
Verilator + SDL，以及官方 Gowin synthesis + P&R。最後一次 strict P&R 為
Logic `2827/4608 (62%)`、CLS `1706/2304 (75%)`、Register `860/3573 (25%)`、
BSRAM `0/10`、DSP `1/16`，Pixel Fmax `35.455 MHz`；setup/hold violation 與
TNS 均為 0，recovery/removal slack 分別為 `0.881 ns` / `1.984 ns`。

這是**自動驗證通過但產品方向已暫停的 hardware prototype**，不是實體板驗收完成版：
Browser 依使用者決定為 `N/A`；實體 HDMI、pin 13/17/18 continuity 與三鍵手感
仍為 `NOT TESTED`，且本次沒有寫入 Flash。完整證據與 bitstream identity 見
[VERIFICATION.md](VERIFICATION.md)。

## 三鍵操作

| 實體位置 | 預定 Physical Pin | 鍵盤 | 功能 |
|---|---:|---|---|
| LEFT | 13 | `A` / Left | 左換道 |
| ACTION | 17 | Space / Enter / `E` | 開始、跳躍、切換軌道 |
| RIGHT | 18 | `D` / Right | 右換道 |
| 板載 reset | 14 | `R` | 系統 reset |

Pin 13/17/18 是依現有右側三鍵 wiring 的開發假設；T4 實體硬體必須先做
continuity diagnostic 才能成為 release 證據。

## RTL-first 執行入口

本專案刻意不建立 Browser mirror。互動畫面必須來自 production Verilog。

```bash
cd /path/to/tsic-fpga-projects/tsic-game-t4-a-last-signal

make test                 # RTL units、video compile、deterministic frame checks
make rtl-play             # 60 Hz production-RTL 鍵盤虛擬板，平常遊玩用這個
make rtl-play-full-spec   # exact 800x525、active-low、sync、debounce 虛擬板
make build                # 官方 Gowin synthesis + P&R
make verify               # 全部可自動驗證的 gates
```

SDL/C++ 只負責 clock、keyboard、framebuffer 與虛擬板 UI；遊戲 state、投影、
碰撞、renderer 和未來 sprite ROM 都由 Verilog 執行。

2026-08-02 的 simulator-only 優化把 SDL input 從每個 RTL clock 輪詢改成
每個完成畫面一次，並在 fast mode 使用絕對 deadline 的 60 Hz pacing。Apple M2
實測畫面內穩定讀值為 `60.0 FPS`；修改前相同 120-frame 視窗測試只有
`2.855 FPS`，修改後（包含 SDL 啟動／關閉時間）為 `53.18 FPS`，steady state
則為 60 FPS。`make rtl-play-full-spec` 仍逐一模擬完整 420,000 pixels/frame，
用途是驗證 timing 與 debounce，本來就不適合作為手感模式。

## GPT Image 2 素材狀態

MUX 與軌道物件的兩張 GPT Image 2 source sheet 已保存，並可 deterministic
轉成 shared-palette 4bpp atlas。玩家 atlas 預估 2 BSRAM、物件 atlas 預估
1 BSRAM；它們目前只是 **staged candidates**，沒有接入 production RTL，所以上述
正式 P&R 的 BSRAM 使用量仍是 0。來源、完整 prompts、hash、frame order 與
`make asset-check` 流程見 [art/README.md](art/README.md)。

## 專案界線

- 官方乾淨基線：`tsic-proj2-coin-original@432e9ace9683961aff70fc0005bb98091c9a4419`。
- RUNEWAY、BIT NUT RUSH、SKY UNLOCK 與 Coinfall 只提供方法參考。
- 本專案不得在 build 時引用兄弟專案 source 或 assets。
- T4-A 原始 submission 尚未收到；不能把這個 prototype 描述成組員原始繳交。

完整來源與假設見 [INTEGRATION_NOTES.md](INTEGRATION_NOTES.md)，玩法見
[GAME_DESIGN.md](GAME_DESIGN.md)，資料路徑見 [ARCHITECTURE.md](ARCHITECTURE.md)，
驗證狀態見 [VERIFICATION.md](VERIFICATION.md)。
