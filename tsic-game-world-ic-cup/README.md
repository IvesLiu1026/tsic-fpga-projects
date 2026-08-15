# 世界 IC 盃 / World IC Cup

T1-B 的 Tang Nano 4K 足球 × IC 產業知識遊戲，同時保留原五鍵版與只使用右側三鍵的
相容版。玩家先選擇五位組員之一；每人都有對應產業角色的 ACTION 主動技能。
球場上另有對全角色共通的能量系統：接滿 5 個 ENERGY 後自動播放 48 frame 輪盤，
從 11 種技能中抽選一種。連續接住正分物會累積 COMBO，每 10 次再抽 `+10% / +20% / +50%`
加成。分數跨過 10 的倍數時進入「PK 大戰：名詞對決」，答對還會排入一次不消耗
ENERGY 的免費輪盤。

原始企劃逐項對照、未指定數值及合理補完都記錄在
[`PROPOSAL_IMPLEMENTATION.md`](PROPOSAL_IMPLEMENTATION.md)；完整玩法見
[`GAME_GUIDE.md`](GAME_GUIDE.md)。原始 DOCX 保留在
[`docs/8B-世界IC盃-原始企劃.docx`](docs/8B-世界IC盃-原始企劃.docx)。

## 快速執行

```bash
cd /path/to/tsic-fpga-projects/tsic-game-world-ic-cup

# Icarus RTL + ROM + browser regression
make test

# 直接玩的 browser simulator
make sim

# Verilator 執行真正 RTL state/renderer
make rtl-play

# 用 Icarus 匯出指定 RTL 場景（0..9）
./render-rtl-frame.sh /tmp/world-ic-cup.ppm 1

# 官方 Gowin synthesis、P&R、timing、bitstream
make build

# 右側三鍵 top 的獨立 build
make build-3btn

# 檢視已產生的正式 report
make report-3btn

# 若已通過 report gate，以官方 Programmer 只寫 SRAM
../tools/tsic-gowin-upload.sh \
  /path/to/tsic-fpga-projects/tsic-game-world-ic-cup/build/gowin_world_ic_cup_3btn/impl/pnr/world_ic_cup_3btn.fs

# 板子已接 HDMI-to-USB 時，打開低延遲實機畫面
./run-usb-capture.sh

# 額外檢查可選的 30 MHz stretch target（硬體只需要 25.2 MHz）
make perf

# 測試後完整 build
make verify
```

Windows 10/11 請使用 `run-sim.ps1`、`run-tests.ps1`、`build-fpga.ps1` 與
`upload-sram.ps1`；安裝方式與 SRAM-only 安全流程見
[`README-WINDOWS.md`](README-WINDOWS.md)。

Browser：

```text
http://127.0.0.1:8892/tsic-game-world-ic-cup/sim/
```

## 驗證狀態與判定方式

- `make test` 的當前 gate 包含五鍵／右側三鍵 mapper、五個角色技能、PK／效果、
  11 技能輪盤生命週期、ENERGY、免費輪盤排隊、COMBO／分數順序、完整 video core compile
  與 Browser deterministic smoke。
- 過去的 P&R 數據只能當當時版本的基準；五技能 + 輪盤 + COMBO 合併版必須重新執行
  `make build` 與 `make build-3btn`，並以各自 `impl/pnr/*.rpt.*` 與 `make report*` 輸出為準。
- 交付 gate 是 BSRAM 不超過 10、unplaced cell 為 0、setup/hold violated endpoints 皆為 0、
  pixel Fmax 不低於 25.2 MHz；不可只因 `.fs` 存在就視為通過。
- 上板是另一道驗收：確認 bitstream 的 top／hash 後，只做 `SRAM Program`，再實測 HDMI、
  Pin 13/17/18 短按與 Pin 18 長按。

上板腳本預設只做 SRAM Program，不寫入永久 Flash；正式操作前仍須確認所選 `.fs` 是
最新、對應正確 top，且 timing report 通過 25.2 MHz。

## 已納入的完整內容

- 五角色選角：守門員／封測、後衛／設備材料、中場／晶圓代工、前鋒／Fabless、
  隊長／系統整合。
- 60 秒掉落物主賽局，保留正分、負分與加時，加入中文字元與除水海綿。
- 分數每跨 10 分進入 PK；PK 中清空物件並凍結時間、分數及生成。
- 五題 IC 分工題庫、左右候選與所選角色踢球動畫。
- 答對：邊線長傳、VAR 慢動作、門框效應、VAR 翻盤。
- 答錯：球場積水（延賽危機）、紅牌。
- 收集 `IC創造未來` 的隱藏支線。
- 五位角色專屬主動技能：品質把關、設備補給、良率提升、創新突破、系統整合；共同
  冷卻 15 秒，技能與冷卻在 PLAY 以外凍結。
- 接住 5 個 ENERGY 自動啟動 48-frame 輪盤，抽選 11 種共通技能；輪盤與技能在 PK 中
  凍結，同一時間只會有一個輪盤技能生效。
- PK 答對排入一次免費輪盤；若當下正在輪盤或技能生效，會等回到 PLAY 且空閒後
  再啟動，不消耗已收集的 ENERGY。
- 每接住 10 個正分物重抽一個 `+10% / +20% / +50%` COMBO 加成；新加成從下一個正分物
  開始套用，百分比結果無條件進位。
- Browser 與 FPGA 共用相同門檻、時間、題庫及效果規則；Browser 保留完整中文說明，
  FPGA 以有限英文字庫與六個彩蛋字形呈現同一內容。

## 五位角色技能

| 角色 | 主動技能 | 行為 |
|---|---|---|
| 蔡博丞／封裝測試 | 品質把關 | 8 秒內攔下下一個壞物，不扣分；使用後立即結束，且優先於門框效果 |
| 黃彥叡／設備材料 | 設備補給 | 立即時間 +5（最多 99）並排水 32（最低 0） |
| 黃瑋瑄／晶圓代工 | 良率提升 | 6 秒內新生成的正常 `-3/-5` 改成 `+1`；紅牌效果仍優先 |
| 張韶軒／Fabless | 創新突破 | 6 秒內 `+1/+3/+5` 得分加倍，跨過 10 分仍正常觸發 PK |
| 吳育樟／系統整合 | 系統整合 | 立即時間 +3、排水 16，並清除畫面壞物 |

技能只能在 PLAY、冷卻為 15 秒；QUIZ、KICK 與 EFFECT 期間技能時間、冷卻及提示全部
凍結。重新開始、返回選角或 reset 會清除技能狀態。

## ENERGY 輪盤與 COMBO

| 輪盤技能 | 時間 | 行為 |
|---|---:|---|
| MAGNET／磁力 | 15 秒 | 擴大左右接取範圍 |
| DOUBLE SCORE／雙倍分數 | 8 秒 | 正分與未被保護的扣分都 ×2 |
| SPEED BOOST／速度提升 | 12 秒 | 水平移動速度提高 50% |
| GUARD／防守 | 12 秒 | 負面物不扣分，但負面接觸仍中斷 COMBO |
| SHIELD／護盾 | 6 秒 | 負面面值轉為正分，套用當下 COMBO 後再清空 COMBO |
| STAR RAIN／星雨 | 6 秒 | 提高掉落物生成頻率 |
| GAMBLER／賭徒 | 10 秒 | 新生 `+1` 改為 `+3`、`+5` 或 `-5` |
| PORTAL／傳送門 | 10 秒 | 左、右越界都會從另一側進場 |
| SLOW FALL／緩降 | 8 秒 | 掉落速度減半 |
| TRAMPOLINE／彈跳床 | 10 秒 | 每個物件第一次落地往上反彈 |
| LIGHTNING／閃電 | 即時 | 依 slot 次序收集場上所有正分物，然後再處理 PK 門檻 |

輪盤固定顯示 48 frame，每 4 frame 切換候選技能。接滿 ENERGY 或 PK 免費獎勵在既有技能
作用中不會覆蓋它，而是保留到空閒的 PLAY 時段。COMBO 只因「接住正分物」增加；
TIME、ENERGY、海綿與字元都是中性物。最終漏接正分物，或實際接觸負面物（包含 GUARD／
SHIELD 保護）會清空連段、進度與加成。

### 合併效果順序

- 正分為「基礎分 → 角色創新突破 ×2 → 輪盤 DOUBLE SCORE ×2 → COMBO 百分比並無條件
  進位」，因此創新與 DOUBLE 同時時會先疊成 ×4。
- 負面碰撞的保護順序是「角色品質把關 → PK 門框效應 → 輪盤 SHIELD → 輪盤 GUARD
  → 正常扣分」。品質把關用掉後不會中斷 COMBO；GUARD 與 SHIELD 會。
- 紅牌 remap 優先於正常生成轉換。良率提升只把正常生成的 `-3/-5` 轉為 `+1`，不覆蓋
  紅牌或 GAMBLER 自己產生的結果。
- PORTAL 的雙向換邊優先於只有左到右的邊線長傳；SLOW FALL 與 VAR 慢動作不相乘，
  同時存在時以 SLOW FALL 的緩降規則為準。

## 五鍵與右側三鍵

原五鍵版保持相容：

| BTN | Pin | 功能 |
|---|---:|---|
| BTN1 | 19 | LEFT |
| BTN2 | 16 | RIGHT |
| BTN3 | 13 | ACTION |
| BTN4 | 17 | KICK |
| BTN5 | 18 | MENU |

五個 inputs 都是 Bank 3、1.8 V、active-low、internal pull-up；進入遊戲前各自經
2-FF synchronizer，再由共用 debounce 處理。Pin 14 是獨立 reset。

右側三鍵版使用獨立 `top_3btn`：

| 右側按鍵 | Pin | 功能 |
|---|---:|---|
| 左鍵 | 13 | LEFT |
| 中鍵 | 17 | RIGHT |
| 右鍵 | 18 | 短按：情境確認／發動技能／PK 射門；長按約 1 秒：MENU |

三鍵模式忽略 Pin 19、16。Pin 18 長按成立後只送一次 MENU，放開不會再補送短按；短按
會同時送 ACTION/KICK pulse，由目前 FSM 狀態採用有效的一個。

## 實作方向

- `640x480@60` HDMI；內部用 `320x240` logical pixels，再做 2x nearest-neighbor。
- 沒有 framebuffer、CPU 或外部 RAM；每個 pixel 即時計算。
- 五人 idle/kick 使用共用 4bpp palette atlas。
- Browser 使用組員提供的球場背景；FPGA 以程序式球場重現構圖，避免大圖耗盡 BSRAM。
- 掉落物在 frame 後逐 slot 更新，避免把碰撞、效果、計分串成一條長 critical path。
- 五技能共用 PLAY-only cooldown/timer，renderer 顯示技能名稱、READY/ACTIVE/CD 與進度。
- ENERGY 輪盤、當前輪盤技能、COMBO 數、每 10 次進度與百分比加成有獨立 HUD。
- 計分寫入以 `score_op_pending` 序列化；Lightning 逐 slot 收集完才進 PK，`quiz_ready`
  隔離跨狀態的舊按鍵 edge。
- 分數顯示沿用 sequential BCD，Gowin build 會檢查 timing report，不只檢查 `.fs`。
- `fpga/platform/` 內含 reset/synchronizer/debounce/BCD、TMDS 與 Gowin PLL/CLKDIV wrapper；macOS
  shell 與 Windows PowerShell build 都只從本專案取用這些 RTL，不再依賴另一個遊戲專案的原始碼。

## 目錄

```text
docs/                         組員原始企劃與中文交付摘要
art/source/                   原始球場與角色生成來源
sim/                          Browser simulator
fpga/src/game/                狀態、掉落、PK、效果
fpga/src/video/               640x480 timing 與 streaming renderer
fpga/src/common/              小型字型與角色 ROM
fpga/src/assets/              產生的 .mem
fpga/platform/                本專案自含的 common、TMDS 與 Gowin clock RTL
fpga/tests/                   Icarus testbenches 與 frame dump
rtl-sim/                      Verilator + SDL wrapper
README-WINDOWS.md             Windows PowerShell 測試、build、SRAM 與 viewer
PROPOSAL_IMPLEMENTATION.md    企劃逐項實作對照
GAME_GUIDE.md                 玩家操作與規則
ARCHITECTURE.md               FPGA 資料流與資源策略
docs/世界IC盃-合併功能與操作說明.md  中文交付摘要
```

## 來源說明

工作區中的 `T1-B.zip` 是空 ZIP；`T1-B-asset.zip` 只有企劃與圖片，沒有可合併的
T1-B Verilog。這份專案因此另建獨立目錄，保留 `tsic-proj2-coin-original` 與
`tsic-proj2-coin` 不變，並以工作區已通過 timing 的 Coinfall 硬體方法作骨架，而不是
把舊的跑酷玩法留在成品裡。

角色資產如何由組員參考圖整理成可用 sprite，見 [`art/README.md`](art/README.md)。
