# T1-A Coin Rush

T1-A Coin Rush 是以原始 `tsic-proj2-coin` 為底、整合 T1-A 組員星星素材與企劃後完成的 Tang Nano 4K 2D 吃金幣遊戲。原始資料夾與 `T1-A.zip` 都沒有被覆寫；這個資料夾是可獨立測試、模擬及產生 bitstream 的交付版。

## 立即執行

```bash
cd /path/to/tsic-fpga-projects/tsic-game-t1a-coin-rush

# RTL、browser model、JavaScript 與 top-level compile regression
make test

# 啟動可直接操作的 browser simulator
make sim

# Gowin synthesis + place-and-route + timing gate
make build

# 測試後再完整建置
make verify
```

Browser simulator：

```text
http://127.0.0.1:8894/sim/
```

最後驗證（2026-07-17）：`make test` 全數通過；Gowin 已產生 `.fs`，pixel Fmax 為 30.859 MHz（需求 25.200 MHz），setup / hold violation 都是 0，BSRAM 使用 8 / 10。

## 實體板結果

2026-07-17 已使用官方 Gowin Programmer 將正式 bitstream 成功寫入 Tang Nano 4K SRAM，並由 USB HDMI 擷取到實際結算畫面。實體擷取影像保存在原始驗證工作區，未放入這份公開 source-only snapshot。這是可逆的暫存燒錄，斷電後會恢復原本 Flash 內容。

持有共享板 lock 時，可在 macOS 開啟低延遲實機畫面：

```bash
./run-usb-capture.sh
```

按 `Esc` 或 `Q` 關閉視窗。實機開始／重開請按板載 `USR_KEY_2`（pin 15）；pin 13、17 分別控制左右。

Windows 的 `.vscode/run.ps1` 也已固定使用 Gowin `--run 2` SRAM 模式；不要改成 `--run 5`，後者會清除並改寫 embedded Flash。

## 完成的企劃功能

- 每局固定 90 秒；時間到停止遊戲並顯示分數、最高分與休息／重開提示。
- 三種金幣分別加 1、3、5 分，總分上限 999。
- 無敵星隨機從天空掉落；拾取後 8 秒內速度由 8 提升到 12 px/frame，並免疫炸彈和地面障礙。
- 無敵期間角色會金色閃爍，HUD 同時顯示剩餘秒數。
- 小炸彈扣 1 HP、大炸彈扣 2 HP；玩家共 3 HP，歸零立即結算。
- 受傷後有 90 frames 的保護時間，避免同一障礙連續扣血。
- 一個 48×32 地面障礙會在 x=32..560 間左右往返，碰撞扣 1 HP。
- 每 24 frames 嘗試生成一次落物；落點和類型由雙 LFSR 決定。
- `START` 可在任何時間重開；最高分保留到 FPGA reset。

完整企劃文字與逐項驗收見 [PROJECT_SPEC.md](PROJECT_SPEC.md)，來源合併與已修正問題見 [INTEGRATION_NOTES.md](INTEGRATION_NOTES.md)。

## 操作

| 動作 | FPGA | Browser |
|---|---|---|
| 左移 | `btn_left` / pin 13 | `A` / Left |
| 右移 | `btn_right` / pin 17 | `D` / Right |
| 開始、重新開始 | `btn_start` / pin 15 | Space / Enter |
| 保留輸入 | `btn_skill` / pin 18 | — |
| 系統 reset | `resetn` / pin 14 | — |

實體按鍵是 active-low，已依序經過 2-FF synchronizer 與 debounce。腳位以 `src/hdmi_coin.cst` 為唯一準據。

## 遊戲數值

| 項目 | 數值 |
|---|---:|
| 回合時間 | 90 秒 |
| 初始 HP | 3 |
| 一般速度 | 8 px/frame |
| 星星速度 | 12 px/frame |
| 星星時間 | 8 秒 |
| 小／大炸彈傷害 | 1 / 2 HP |
| 地面障礙傷害 | 1 HP |
| 受傷保護 | 90 frames |
| 落物速度 | 2 px/frame |
| 生成間隔 | 24 frames |
| 障礙速度 | 3 px/frame |

7-bit 類型亂數門檻與 browser model 完全一致：

```text
0..44    +1 coin
45..74   +3 coin
75..89   +5 coin
90..105  small bomb
106..123 large bomb
124..127 star
```

## 架構

```text
top
  -> reset / input synchronizer / debounce
  -> game_core
       -> game_ctrl          90s, HP, star, bomb, obstacle, score
       -> bg_layer           background ROM
       -> obj_layer          object/player ROM + procedural hazards
       -> ui_layer           timer, score, best, HP, star timer
       -> res_overlay        TIME UP / GAME OVER / result / restart hint
  -> svo_hdmi
       -> TMDS encode / serialize
       -> HDMI 640x480@60
```

BCD 顯示結果在 pixel clock 註冊一級，避免原版的碰撞判斷、double-dabble 與字型 ROM 落在同一條長 combinational timing path。

## 專案結構

```text
src/game/                 遊戲狀態、生成、碰撞
src/overlay/              背景、物件、HUD、結算 renderer
src/assets/               FPGA ROM assets；含組員星星 atlas
png/                      原始圖像；含組員 obj_star_16.png
sim/                      零依賴 browser simulator
tests/                    RTL 與 browser regression
build-fpga.sh             macOS Gowin 可重現建置
tools/report_summary.py   資源與 timing gate
```

Gowin 建置使用一次性 staged source，把 `.mem` 路徑改成絕對路徑；正式 `src/` 不會被改寫。若任何 ROM 沒有載入、bitstream 不存在，或 25.2 MHz timing 未通過，`make build` 會失敗而不會假裝建置成功。
