# DINO GAME FPGA 架構

## 目標與介面

```text
Device             GW1NSR-4C / GW1NSR-LV4CQN48PC6/I5
Input oscillator   27 MHz, pin 45
Pixel clock        25.2 MHz
Serializer clock   126 MHz
Video              640×480 @ 60 Hz
Pixel stream        AXIS-like valid/ready/data/user, BGR888
Top                 src/top.v
Constraints         src/hdmi_coin.cst + src/hdmi_coin.sdc
```

`tuser[0]` 只標記一個 frame 的第一個 pixel。所有 renderer layers 都遵守 ready/valid backpressure；同步 ROM 多出的一拍也必須一起延遲 pixel、valid 與 `tuser`。

## Top-level pipeline

```text
27 MHz clk
  └─ Gowin_PLLVR ── 126 MHz clk_p5
       └─ Gowin_CLKDIV ── 25.2 MHz clk_p

raw active-low buttons
  └─ ff_sync ── debounce ── active-high pressed signals

game_core
  ├─ dino_menu
  ├─ dino_game_ctrl ── spawn_queue ── FIFO + two LFSRs
  └─ dino_bg_layer
       └─ dino_sprite_layer ── skin ROM + object ROM
            └─ dino_ui_layer ── message ROM
                 └─ svo_hdmi ── TMDS encoder ── OSER10/ELVDS ── HDMI
```

`game_core` 是遊戲狀態與 renderer 的整合邊界；`svo_hdmi` 不知道玩法，只消費最終 pixel stream。

## Clock 與 reset

`reset_sync` 在 25.2 MHz pixel domain 同步釋放主系統 reset。OSER10 位於 126 MHz serializer domain，因此 `src/hdmi/svo_hdmi.v` 另有四級 fast-clock reset shift register，只有在 `resetn && locked` 穩定後才於 `clk_5x_pixel` domain 釋放 serializer reset。

這個修改來自 T1-G08-A `tsic-game-t1a-coin-rush/src/hdmi/svo_hdmi.v` 的已驗證方法；不可再把 pixel-domain reset 直接接到 OSER10。正式 P&R 仍須另外檢查 recovery 與 removal slack。

## 狀態所有權

主應用狀態只由 `dino_game_ctrl` 擁有：

```text
TITLE ── PLAY request ──> START ── 16 frame ──> PLAY
  │                                                │
  └─ SKIN request ──> SKIN ── confirm/cancel ─────┘(回 TITLE)

PLAY ── SKILL edge ──> PAUSE ── SKILL/START edge ──> PLAY
PLAY ── timer zero ──> OVER_WIPE ── 16 frame ──> OVER
OVER ── START edge ──> START
OVER ── SKILL edge ──> TITLE
```

`dino_menu` 不自行切換 application state；它只保存兩選項 cursor 與 `selected_skin`，並送出 one-cycle `play_request`、`skin_request`、`skin_done`、`skin_cancel`。

## Frame-domain 遊戲邏輯

雖然 registers 都在 pixel clock domain，移動、倒數與碰撞更新只在第一個 accepted pixel 形成的 `frame_tick` 上執行：

- 玩家：每 frame 最多移動 6 pixels。
- 秒計時：累積 60 個 frame ticks 後更新一次。
- Pause：controller 不執行 gameplay branch，因此玩家、物件、spawn、timer、shield 與 feedback 全部凍結。
- 動畫：`animation_phase` 每 frame 加一，提供 cursor、護盾與背景微動。

`spawn_queue` 保留官方基底的 FIFO + position LFSR + type LFSR 結構。controller 依目前難度決定何時 `pop`，找到第一個 free slot 後寫入 lane、y 與 type。進入 Title、Skin 或 Over 時 queue reset，確保 replay 從固定 seed 重啟。

目前 `MAX_OBJ=5`。依最慢 `3 px / 36 frames` 與最快 `5 px / 24 frames` 的 lifetime，未碰撞時也只會同時存在最多 4 個物件，因此仍保留 1 格餘裕。free-slot search、碰撞 priority 與 renderer object lookup 都是固定上限 loop。

物件 AABB 與 priority 結果在 pixel clock 先註冊成 `hit_valid_q`、`hit_index_q`、`hit_type_q`；
frame tick 的 score／timer／high-score path 從這些 registers 開始。這利用物件座標在一個 frame
內保持不變的特性，把碰撞掃描與計分分成兩段，不改變每 frame 的遊戲語意。

## 分數與事件優先度

一個 `frame_tick` 中，controller 先組合出第一個碰撞的結果，再在同一個 sequential update 中套用：

1. 判定物件 type 與 shield block。
2. 分數 clamp 到 `0..999`。
3. Hourglass 把時間加 5 秒並 cap 在 99。
4. Shield pickup 設為 5 秒；hazard 可立即消耗。
5. 清除撞到的 slot，啟動 30-frame feedback。
6. 若同 frame 也是一秒邊界，再做 shield／timer 秒更新與 game-over 判定。

Timer、score 與 high score 各轉為三位 packed BCD 供 UI 使用。若正式 synthesis 顯示組合 BCD 是 timing 或 logic hotspot，可改成共用 sequential datapath，但必須保留同一 display contract。

## Renderer

### `dino_bg_layer`

以 `x/y` 比較、色票、ridge 與 stripe pattern 繪製天空、太陽、山稜、地面與植物剪影。沒有大型 bitmap、framebuffer 或 background ROM。

### `dino_sprite_layer`

- 四款玩家皮膚：`4 × 32 × 32 × 4bpp`，顯示時 2×；選單 preview 4×。
- 八格物件 atlas：`8 × 16 × 16 × 4bpp`，顯示時 2×；最後一格保留透明。
- index 0 固定透明；opaque black 會映射到非零 palette index。
- player 與 object palette 使用常數 BGR888 case table。
- 同步 ROM latency 為一拍；hit flag、背景 pixel 與 AXIS metadata 同步 pipeline。
- 玩家方向用 address mirror，不複製另一套 sprite。
- 受傷 tint 與 shield ring 程序式疊加，不增加角色 frame。

### `dino_ui_layer`

固定文字與 `0..9/+/-` 都放在 `32 × 128 × 8` 的 1bpp message ROM。一個 ROM port 由畫面座標選擇 message ID、row 與 x；每個 UI field 只負責 bounds、scale 和顏色。Panels、cursor、方向回饋與 dither transitions 使用座標比較式。

這個架構避免為每個字串複製 font/string decoder，代價是預期兩顆 BSRAM。message ID 是 RTL interface；新增文字只能 append 或同步修改 renderer 與 converter。

## 資產與 BSRAM 預算

| ROM | Payload | 預期 BSRAM |
|---|---:|---:|
| Skin atlas | 16,384 bits | 1 |
| Object atlas | 8,192 bits | 1 |
| Message ROM | 32,768 bits | 2 |
| 合計 | 57,344 bits | 4 / 10 |

正式 Gowin P&R 已確認 BSRAM 為 `4/10`，三份 `.mem` 都有 synthesis load evidence 並與 asset
manifest hash 綁定；payload 預估與實際 inference 一致。

資產只由 `tools/build_dino_assets.py` 生成；`--check` 會核對 source SHA、尺寸、alpha intermediate、word count、palette、preview 與 metadata freshness，不會改寫輸出。詳細格式見 [`art/README.md`](art/README.md)。

## Build pipeline

`dino_game.gprj` 固定列出 active source、CST 與 SDC，top 固定為 `top`。Windows `build-dino.ps1`：

1. 驗證固定 project、target part 與所有 current source。
2. 把 `src/` 複製到 disposable `build/windows/dino_game-stage/`。
3. 產生 current-source SHA-256 manifest。
4. 只在 staged Verilog 中把 `src/assets/*.mem` 改為絕對路徑。
5. 執行 Gowin `run all`，輸出固定 `impl/pnr/dino_game.fs`。
6. 檢查 synthesis／P&R／timing reports、memory-load error、unplaced cell 與 bitstream。
7. 綁定 root project SHA、source manifest SHA 與 bitstream SHA。

Staging 不改 root RTL，也不覆寫其他平台的 build 產物。SRAM 與 Flash programmer 只接受這個固定、仍與 current source 綁定的 `.fs`。

## 原生 RTL 虛擬板

`rtl-sim/dino_full_spec_sim_top.v` 是 simulation-only wrapper，不進入 `dino_game.gprj`：

```text
SDL pressed-high buttons
  → active-low physical-pin model
  → reset_sync + 4 x ff_sync + 4 x debounce(200000)
  → production game_core + ROMs
  → production svo_enc
  → 800x525 timing / 640x480 active SDL framebuffer
```

`rtl-sim/dino_board.cpp` 以 frame-start 對齊後逐 clock 統計 frame、active、HSYNC 與 VSYNC，
並只把 `enc_tvalid && !blank` 的 BGR888 pixels 轉成 SDL ARGB8888。Headless smoke 固定檢查
`420000/307200/50400/1600` timing contract、四鍵 debounce、PLAY state、玩家位移與非空色票。

這個 seam 與 production `svo_hdmi` 的 pixel-domain input 相同，但刻意不編譯 Gowin PLL、
CLKDIV、OSER10、ELVDS 與 TMDS serializer；因此比 Browser mirror 更接近板端功能，仍不能取代
實體 HDMI electrical／monitor lock／JTAG 驗證。

## 必須通過的 implementation gates

- Pixel Fmax ≥ 25.2 MHz；安全目標 ≥ 30 MHz。
- Setup／hold violated endpoints = 0；TNS = 0。
- Reset recovery／removal 無負 slack。
- Unplaced cells = 0。
- Logic／CLS 安全目標 ≤ 90%。
- BSRAM ≤ 10，安全目標 ≤ 8；DSP ≤ 16。
- 所有 `.mem` 無 open／initialization error。
- `.fs` 與 current source、`top`、CST／SDC、project SHA 完整綁定。

這些欄位的正式結果集中記在 [`VERIFICATION.md`](VERIFICATION.md)。Yosys 或 Icarus 只能作 cross-check，不能取代 Gowin synthesis + P&R。
