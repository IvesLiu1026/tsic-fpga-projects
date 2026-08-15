# 世界 IC 盃建置紀錄

## 基線選擇

課程原始 `tsic-proj2-coin` 雖能產生 bitstream，但現有官方報告的 pixel Fmax 低於
25.2 MHz，且有 setup violations；它也已使用 9/10 BSRAM。`tsic-game-coinfall`
已有正確五鍵、逐 slot 更新、4bpp palette、sequential BCD 與 timing-clean P&R，
因此世界 IC 盃只借用這些硬體方法，刪除舊跑酷玩法後重新建立 T1-B FSM。

## 已先固定的資源策略

- 不把 1448x1086 球場圖片放進 FPGA；改為程序式球場。
- 五人兩姿勢共用一張 4bpp palette atlas。
- 負面物 one-bounce flag 與移動／碰撞採逐 slot 掃描。
- 只保存 `IC創造未來` 的六個有限字形，不載入中文字庫。
- 分數先轉成註冊 BCD snapshot，再進文字 renderer。
- build 完成後一定解析 timing report；`.fs` 存在不等於通過。

## 驗證紀錄

- `make test` 的當前 gate：五鍵／右側三鍵、800x525 timing、sequential BCD、完整玩法 FSM、
  font/message/player ROM、full video core 與 browser deterministic smoke。
- RTL frame dump：scene 0..9 共十張、每張 307,200 個 active pixels；已目視涵蓋
  選角、主賽局、PK、射門、正誤效果、兩種結算及洪水混合狀態，無越界或遮擋。
- Verilator + SDL：真正的 state/renderer 可持續執行，dummy video driver 實測約
  79.4–80.3 FPS。
- Browser：桌面實際完成選角、開賽、10 分 PK、KICK 判定與回場；390x844 viewport
  沒有水平 overflow，五鍵完整，console 無 error/warn。
- Renderer scene 0..9 優化前後逐像素比對均為 AE=0；shared text／player／slogan
  descriptor 讓 renderer cells 由 1967 降到 1196，整體 core 由 3041 降到 2270。
- Gowin inference 曾因 `drop_bounced` 被寫成 8x1 unpacked memory 而嘗試推導 RAM、長時間
  卡住；改成 packed 8-bit state 後，inference、P&R 與 bitstream 都正常完成。
- 五角色技能有 900-frame cooldown、未 ready 不重觸、QUIZ/KICK/EFFECT 凍結、創新突破跨
  PK 門檻與五鍵／三鍵 mapper 的 deterministic coverage。
- 合併版將 `skill_roulette_tb`、`skill_combo_tb`、`bin2bcd_seq_tb` 加入 macOS 與 Windows gate，
  覆蓋 5 ENERGY、48-frame 輪盤、11 技能、PK 免費排隊、COMBO 里程碑／中斷、Lightning 逐 slot
  計分，以及創新 × DOUBLE × COMBO 的運算順序。
- 右側三鍵版採參數化 mapper 與獨立 `top_3btn`，沒有複製 state／renderer；Pin 18 的
  短按 ACTION+KICK pulse 與一秒長按 MENU 在輸入層互斥。長按已改用 60-frame、6-bit
  counter，不再合成 25-bit pixel-clock counter。
- Windows 以 PowerShell 重建相同 gate；Gowin build 由 `GOWIN_HOME` 找 `gw_sh.exe`，
  upload 固定 SRAM-only，USB viewer 改用 FFmpeg DirectShow。
- macOS/Windows 的 test/build 共用專案內 `fpga/platform/`（common、TMDS、Gowin clock wrapper），
  不再從其他遊戲專案取 RTL。

## 技能加入前 Gowin P&R 基準

下表是角色技能、技能 HUD 與 `top_3btn` 加入**之前**的五鍵版本，僅供資源與時序比較；
不得把這組數字當成目前交付版的正式結果。

| 項目 | 結果 |
|---|---:|
| Pixel Fmax | 31.464 MHz |
| Required / stretch target | 25.2 / 30 MHz，皆通過 |
| Setup violated endpoints | 0 |
| Hold violated endpoints | 0 |
| Logic | 3489/4608（76%） |
| Registers | 997/3573（28%） |
| CLS | 1997/2304（87%） |
| BSRAM | 8/10（80%） |
| DSP | 0/16（0%） |

當時 BSRAM 由 player atlas 4 顆、message ROM 3 顆、font ROM 1 顆組成；當時 `.fs` 為
1.7 MiB，SHA-256 是
`2fccd2bc3d8a5cf5ba832c8ed80b23f8744957cbadd51e3b5d6949450b02998b`。目前 build 目錄可能
已被新 build 更新，因此不能用這個 hash 驗證目前檔案。

## 合併版五鍵／三鍵 P&R

| 項目 | 五鍵合併版 | 右側三鍵合併版 |
|---|---|---|
| Pixel Fmax | 待最新官方 report | 待最新官方 report |
| Setup／hold | 待最新官方 report | 待最新官方 report |
| Logic／Register／CLS | 待最新官方 report | 待最新官方 report |
| BSRAM／DSP | 待最新官方 report | 待最新官方 report |
| Bitstream SHA-256 | 待正式 build 固定後填入 | 待正式 build 固定後填入 |
| 實體板 SRAM／HDMI | 尚未驗證合併版 | 尚未驗證合併版 |

合併版指同時包含五角色 ACTION 技能、5 ENERGY / 48-frame / 11-skill 輪盤、PK 免費排隊與
COMBO。填表前需先確認 report parser 找到 pixel clock、Fmax ≥ 25.2 MHz、setup/hold 皆 0、BSRAM
≤ 10、unplaced cell 為 0，並確認 `.fs` 對應 `top` 或 `top_3btn`。不能以 bitstream 存在
或舊截圖代替。

## 歷史實機驗證（技能加入前）

- 2026-07-17 以官方 Programmer 對 `GW1NSR-4C` 執行 `SRAM Program`，進度 100%、
  `Status Code 0x0003F020`、Finished。
- 從名為 `USB Video` 的 HDMI 擷取器取得 640x480 PNG；實機顯示 `WORLD IC CUP`、
  五位角色及選角資訊，沒有黑畫面或舊 Coinfall 內容。
- 驗證 frame 保存在原始驗證工作區；公開 source-only snapshot 不包含實體擷取圖。
- `run-usb-capture.sh` 的 SDL viewer 可持續顯示 60 Hz stream；擷取日誌無錯誤。

這些紀錄證明 HDMI/JTAG 流程和板子曾可用，但**不代表目前五技能 + 輪盤 + COMBO
合併版已經上板**。合併版完成 timing gate 後仍須重新做 SRAM Program、三鍵操作與 HDMI 擷取驗收。
