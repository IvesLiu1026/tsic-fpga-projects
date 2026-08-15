# DINO GAME Integration Notes

## Lineage 摘要

```text
Project ID: T4-GXX-B（組別待確認）
Official baseline repo: https://github.com/czl0706/tsic-proj2-coin.git
Official baseline commit: 432e9ace9683961aff70fc0005bb98091c9a4419
Original submission path + SHA-256: 不存在；未收到 archive，因此無 SHA-256
Teammate content preserved: 2026-08-05 使用者於 Codex 對話提供的功能清單與 Dino Game 方向
Current status: draft
Verification date: 2026-08-05
```

## 收件事實與界線

2026-08-05 收到的內容只有文字需求：Dino Game、Title／Start、Play、Change Skin、menu navigation、四款以上皮膚、game state integration、collision feedback、score popup、pause、轉場、spawn／fall balance、HDMI 與測試清單。沒有收到：

- ZIP、repository URL 或可辨識的 Git commit。
- Verilog、Gowin project、測試或 build reports。
- 組員原圖、可轉換素材或授權資料。
- 正式組別編號。

使用者同時貼了兩個 VS Live Share session link。2026-08-05 嘗試存取時兩者皆回傳 HTTP 404，不能作為 submission 或 repo lineage；本工作區沒有保存其中的 session token 或完整 URL，只保留「曾提供兩個但已失效」的事實。對話內容整理在 `cohorts/t4/pending-group/b/submission/brief-2026-08-05.md`。

因此本版不是延伸一份不存在的 T4-B Verilog，而是從官方乾淨基底 commit 開出獨立 working project，再依收到的文字企劃完成。正式組別確認前暫用 `T4-GXX-B`，不建立會冒充組別歸屬的 `projects/student/t4-gNN-b-*` alias。

## 官方基底保留與改造

canonical working path：

```text
tsic-game-t4-b-dino-game/
```

它由 `tsic-proj2-coin-original@432e9ace9683961aff70fc0005bb98091c9a4419` 的 tracked files 建立，不在官方 clone 內直接開發。保留／延伸的具體基底模組包括：

| 基底來源 | 本專案用途 |
|---|---|
| `src/common/fifo.v` | spawn queue FIFO |
| `src/common/lfsr32.v` | 可重現位置／type random sequence |
| `src/common/bin2bcd.v` | timer、score、high score 顯示轉換 |
| `src/common/rom.v` | 同步 sprite／message ROM wrapper |
| `src/common/ff_sync.v` + `debounce.v` | active-low raw buttons 的同步與去彈跳 |
| `src/game/spawn_queue.v` | 官方機率、FIFO 與 LFSR 生成 pipeline |
| `src/game/game_core.v` 的 layer pattern | 重寫為 Dino menu／controller／三層 renderer 整合 |
| `src/hdmi/`、`src/ip/`、CST／SDC、`src/top.v` | 板級 clock、TMDS 與 baseline port contract |

Coin 的 player/object/background assets、game controller、skill patches 與 overlays 沒有當成 Dino 原始內容。Dino 使用新的 project-local art、state、renderer、tests 與 Browser mirror。

官方 Windows workflow 先以 byte-identical snapshot 保存於 `windows/original-baseline/`，由 `SHA256SUMS` 覆蓋。active `.vscode/` 改為 Dino 專用 fixed-project workflow；舊的 run mode 5 與 Coin converters 只留在唯讀 snapshot，不出現在 active tasks。

## 跨專案具體參考

### T1-G08-A：serializer fast-domain reset

來源：

```text
tsic-game-t1a-coin-rush/src/hdmi/svo_hdmi.v
```

採用內容：以 `clk_5x_pixel` clocked shift register 同步釋放 OSER10 reset。Dino 的 `src/hdmi/svo_hdmi.v` 依此修改，避免把 25.2 MHz pixel-domain reset 直接驅動 126 MHz serializer reset。正式證明仍以本專案 Gowin recovery／removal report 為準。

### World IC Cup／Coinfall：4bpp shared palette 與固定文案 ROM 方法

方法參考：

```text
tsic-game-world-ic-cup/fpga/tools/build_pet_palette.py
tsic-game-world-ic-cup/fpga/src/common/message_row_rom.v
tsic-game-world-ic-cup/fpga/tools/build_message_rows.py
tsic-game-coinfall/fpga/src/assets/player_pet_4bpp.mem
```

採用的是「透明 index 0、shared 16-color palette、同步 ROM latency pipeline、固定文案預先 rasterize」的資源策略，不是複製上述專案的 atlas 或遊戲。Dino 重新撰寫只用 Python standard library 的 `tools/build_dino_assets.py`，使用自己的 GPT Image 2 sources、固定 palette、frame order、hash gates、preview 與 32-slot message ROM。

### T3-G01-A：Windows programming safety pattern

方法參考：

```text
tsic-game-t3-g01-a-bit-nut-rush/.vscode/build-bit-nut.ps1
tsic-game-t3-g01-a-bit-nut-rush/.vscode/program-bit-nut.ps1
tsic-game-t3-g01-a-bit-nut-rush/.vscode/check-gowin-reports.ps1
```

Dino 重新命名並收緊為固定 `dino_game.gprj`／固定 `.fs`：預設 SRAM run 2；Flash run 6 需要 exact confirmation；programming 前後核對 current source／project／bitstream hashes；Flash 必須同時看到 `100%`、`Verify Success`、`Finished.`。Dino scripts 不直接 source 兄弟專案。

## GPT Image 2 素材

使用者明確要求 assets 由 GPT Image 2 生成。本專案產生兩張 immutable source sheet：四款恐龍皮膚與七種 gameplay objects。完整 prompt、source／alpha SHA-256、frame order、palette、ROM address 與視覺 preview 在 [`art/README.md`](art/README.md)。

這些圖不是組員原始繳交；文件一律標記為本次新生成內容。converter 只讀 reviewed alpha intermediate，不直接以可變的 background-removal 結果覆蓋 source。

## 新增整合工作

- 新增 `dino_menu.v`：兩選項 Title cursor、四皮膚 wrap、confirm／cancel one-cycle pulses。
- 新增 `dino_game_ctrl.v`：七 application states、60 秒 round、三段難度、五 slots、註冊式碰撞結果、分數、沙漏、護盾、pause freeze、high score 與 feedback。
- 重接 `game_core.v`：menu → controller → procedural background → sprites → UI。
- 新增 `dino_bg_layer.v`、`dino_sprite_layer.v`、`dino_ui_layer.v`。
- 新增 deterministic asset pipeline、4bpp skin/object ROM、1bpp message ROM。
- 新增 Browser semantic mirror、responsive／touch UX 與 deterministic long-run smoke。
- 新增 menu、controller、完整 video stream 與 640×480 RTL frame tests。
- 新增 Verilator + SDL2 full-spec 原生虛擬板：四組 production sync／debounce、`game_core`、
  三份 ROM 與 `svo_enc` 的 800×525 timing 均實際執行。
- 建立固定 `dino_game.gprj` 與 Windows environment/build/report/SRAM/Flash/zip tasks。

原生虛擬板的 SVO／SDL 方法具體參考
`tsic-game-t3-g08-b-sky-unlock/rtl-sim/sky_unlock_full_spec_sim_top.v`、
`sky_unlock_board.cpp` 與其 build/run scripts；本專案重接成四鍵 Dino production hierarchy，
重新定義 UI、debug、smoke contract 與 source list，沒有移入 SKY UNLOCK 的遊戲 RTL。

第一輪正式 timing report 顯示 critical path 從 object lane 經 AABB priority、type mux、score 一路到
high score。因物件座標整個 frame 都不變，本版把碰撞 slot/type 先用 pixel clock 註冊，再於
`frame_tick` 套用計分；同時依最壞 lifetime 將永遠不會同時用滿的 8 slots 收斂成 5。舊版
passing report 保留在 `build/macos/candidates/legacy-pre-pipeline/` 作取捨證據。

## 假設與取捨

- `T4-B` 是使用者對題型／小組支線的稱呼；因正式組別不明，不推定 `G08` 或其他組號。
- 原需求未定義 Dino Gameplay 細節，因此採用與官方 Coin 基底接近的落物／接物模型，保留七種 type 的分數語意，再把 charge 改成 shield。
- 四款皮膚只改外觀，避免平衡與碰撞盒分歧。
- 背景程序式繪製，避免 framebuffer 與大型背景 ROM。
- Sound effects／music 為 optional，未實作；若未來加入必須先指定音訊 pin、DAC／PWM 路徑與 board profile。
- Google Sheets reflection 與 slideshow 是課程交付工作，不屬於 FPGA runtime；本次未建立或寫入外部文件。

## 驗證與 release 狀態

2026-08-05 已完成 asset freshness、RTL unit/full-video、Browser deterministic smoke、五狀態 RTL
frame generation、full-spec Verilator／SDL2 原生虛擬板，以及 current-source 正式 Gowin
synthesis + P&R；逐項結果見
[`VERIFICATION.md`](VERIFICATION.md)。

正式 P&R 已達 Logic `3647/4608`、CLS `2048/2304`、BSRAM `4/10`、Pixel Fmax
`32.354 MHz`，setup／hold `0/0`、TNS `0`，production `.fs` SHA-256 為
`78ca9c8ffa12e5c0c5f52380a4a560f5dae13aa213fae75c64d4260f81464e33`。

目前仍為 `draft`，因實體 SRAM、HDMI、按鍵、長時間與（若使用）Flash cold-boot 證據尚未完成。

任何一項未完成時，不得把 release 標為 `ready` 或 `final`。
