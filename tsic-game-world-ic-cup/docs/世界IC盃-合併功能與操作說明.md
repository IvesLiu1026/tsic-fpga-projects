# 世界 IC 盃：合併功能與操作說明

這是給組員、現場展示與交付驗收用的中文摘要。原始企劃檔仍保留在
[`8B-世界IC盃-原始企劃.docx`](8B-世界IC盃-原始企劃.docx)；逐項企劃來源與合理補完見
[`../PROPOSAL_IMPLEMENTATION.md`](../PROPOSAL_IMPLEMENTATION.md)。

## 成品範圍

合併版同時包含：

- 五位組員選角，對應封裝測試、設備材料、晶圓代工、Fabless 與系統整合。
- 60 秒足球掉落物主賽局、正負分、加時、積水／海綿、紅牌與 `IC創造未來` 彩蛋。
- 每跨過 10 分進入 IC 產業知識 PK，答對得好效果，答錯得壞效果。
- 五個角色 ACTION 主動技能。
- 5 ENERGY 自動啟動的 48-frame、11 技能輪盤。
- PK 答對後排隊的免費輪盤。
- 每 10 個正分接取重抽 `+10% / +20% / +50%` 的 COMBO 系統。
- Browser simulator、Icarus RTL regression、Verilator + SDL 真正 RTL 視窗、Gowin 五鍵／三鍵 build。
- macOS 與 Windows 腳本均從本專案 `fpga/platform/` 取用 common、TMDS 與 Gowin clock RTL。

## 右側三鍵

| 右側按鍵 | Pin | 功能 |
|---|---:|---|
| 左鍵 | 13 | 左移；選角／PK 選左 |
| 中鍵 | 17 | 右移；選角／PK 選右 |
| 右鍵短按 | 18 | 確認選角、PLAY 發動角色技能、PK 射門、結果繼續 |
| 右鍵長按約 1 秒 | 18 | MENU／返回選角 |

Pin 18 長按以 60 個 frame tick 計時。長按成立只發送一次 MENU，放開後不會補送短按。
三鍵版不使用 Pin 19/16，Pin 14 仍是 reset。原五鍵 `top` 仍保留；展示前必須確認燒錄的
bitstream 是 `top_3btn`。

## 五個 ACTION 技能

| 角色 | 技能 | 行為 |
|---|---|---|
| 蔡博丞／封裝測試 | 品質把關 | 8 秒內移除下一個壞物、零扣分，用掉後結束 |
| 黃彥叡／設備材料 | 設備補給 | 立即 +5 秒（上限 99）並排水 32 |
| 黃瑋瑄／晶圓代工 | 良率提升 | 6 秒內正常新生 `-3/-5` 轉為 `+1` |
| 張韶軒／Fabless | 創新突破 | 6 秒內正分×2 |
| 吳育樟／系統整合 | 系統整合 | 清除畫面壞物、+3 秒並排水 16 |

技能共用 15 秒冷卻，只能在 PLAY 啟動；進入 QUIZ、KICK 或 EFFECT 後，持續時間與冷卻
都凍結。

## ENERGY 輪盤

| 技能 | 時間 | 效果 |
|---|---:|---|
| MAGNET | 15 秒 | 擴大接取範圍 |
| DOUBLE SCORE | 8 秒 | 正分與正常扣分×2 |
| SPEED BOOST | 12 秒 | 移動速度 +50% |
| GUARD | 12 秒 | 負面物不扣分，但中斷 COMBO |
| SHIELD | 6 秒 | 負面面值轉正分，然後中斷 COMBO |
| STAR RAIN | 6 秒 | 加速生成掉落物 |
| GAMBLER | 10 秒 | 新生 `+1` 變為 `+3`、`+5` 或 `-5` |
| PORTAL | 10 秒 | 左右都可越界換邊 |
| SLOW FALL | 8 秒 | 掉落速度減半 |
| TRAMPOLINE | 10 秒 | 第一次落地反彈 |
| LIGHTNING | 即時 | 依序收集畫面全部正分物 |

同一時間只有一個輪盤技能。PK 會凍結輪盤動畫和技能秒數。免費輪盤不消耗能量；
若現有技能還沒結束，免費輪盤與滿能量都保留到空閒 PLAY 才啟動。

## COMBO 與效果優先度

COMBO 只計算接住的正分物。每 10 次重抽一個百分比，並從下一個正分物開始；
加成後無條件進位。TIME、ENERGY、海綿與字元不改變 COMBO。漏接最終正分物或碰到負面物
會清空 COMBO、進度與加成。

正分運算：

```text
基礎分 → 創新突破×2 → DOUBLE SCORE×2 → COMBO 百分比 → 無條件進位
```

負面碰撞：

```text
品質把關 → 門框效應 → SHIELD → GUARD → 正常扣分
```

品質把關會先移除壞物，所以不中斷 COMBO；GUARD/SHIELD 是已碰到負面物，所以會中斷。
紅牌優先於掉落類型轉換；良率提升只修正正常原生的 `-3/-5`，不覆蓋紅牌或 GAMBLER 結果。
PORTAL 雙向換邊優先於 PK 邊線長傳的單向換邊；SLOW FALL 與 VAR 同時時用 SLOW FALL，不疊加。

## macOS 執行、測試與 SRAM

```bash
cd /path/to/tsic-fpga-projects/tsic-game-world-ic-cup

make sim                 # Browser simulator
make test                # Icarus + ROM + Browser regression
make rtl-play            # Verilator + SDL 真正 RTL 視窗
make build-3btn          # 官方 Gowin 三鍵 synth/P&R/bitstream
make report-3btn         # 解析當次 report

../tools/tsic-gowin-upload.sh \
  /path/to/tsic-fpga-projects/tsic-game-world-ic-cup/build/gowin_world_ic_cup_3btn/impl/pnr/world_ic_cup_3btn.fs

./run-usb-capture.sh     # HDMI-to-USB 實機畫面
```

Gowin 腳本需工作區的 `tools/gowin-env.sh` 找到本機官方 Gowin EDA；SRAM 腳本使用
`programmer_cli --run 2`，不寫 Flash。

## Windows 10/11 執行、測試與 SRAM

```powershell
.\run-sim.ps1
.\run-tests.ps1
.\build-fpga.ps1 -ThreeButton
.\upload-sram.ps1
.\run-usb-capture.ps1 -ListDevices
.\run-usb-capture.ps1 -DeviceName "USB Video"
```

Windows 不需 WSL。需安裝 Node.js、Python 3、Icarus Verilog、FFmpeg、Gowin EDA/Programmer。
`upload-sram.ps1` 預設選擇三鍵 `.fs` 並固定只程式化 SRAM。

## 交付前驗收

1. `make test` 或 `.\run-tests.ps1` 全數通過，包含 roulette/combo 與 Browser smoke。
2. 對交付 top 重新 build，不沿用舊 `.fs`。
3. 當次 P&R 報告顯示 BSRAM ≤ 10、unplaced cell = 0、setup/hold violated endpoints = 0、
   pixel Fmax ≥ 25.2 MHz。
4. 記錄 bitstream 路徑／top/hash，再執行 SRAM Program；不寫 Flash。
5. HDMI 畫面不是黑畫面，且 Pin 13/17/18 短按、Pin 18 長按、角色 ACTION、ENERGY 輪盤、
   COMBO 與 PK 都實際操作。

任何舊 P&R 數字、舊上板紀錄或舊 HDMI 截圖都只能當歷史資料；合併版的驗收必須以當次 build report
與當次實機結果為準。
