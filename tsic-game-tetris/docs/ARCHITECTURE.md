# RTL 架構

本專案把遊戲規則與 active-pixel renderer 放在 25.2 MHz pixel domain，僅 TMDS `OSER10` serializer 位於 126 MHz domain。棋盤只保存 200-bit occupancy；640×480 畫面逐像素由座標、棋盤狀態、tetromino mask、glyph 與 16 色 palette 組合，不配置 framebuffer。

## 系統資料流

```mermaid
flowchart LR
    OSC["27 MHz oscillator"] --> PLL["Gowin_PLLVR\n126 MHz"]
    PLL --> DIV["Gowin_CLKDIV /5\n25.2 MHz"]
    PLL --> R5["126 MHz reset_sync"]
    DIV --> RP["25.2 MHz reset_sync"]
    BTN["5 active-low buttons"] --> SYNC["2-FF sync + debounce"]
    SYNC --> MAP["input_mapper\n60 Hz actions/chords"]
    MAP --> CORE["tetris_core\nrules + 200-bit occupancy"]
    CORE --> VIDEO["tetris_video\n640x480 BGR888 stream"]
    VIDEO --> SVO["svo_enc\nblanking + sync"]
    SVO --> TMDS["3x svo_tmds"]
    TMDS --> SER["3x OSER10 @126 MHz"]
    SER --> LVDS["ELVDS_OBUF\nHDMI differential pairs"]
    R5 --> SER
    RP --> MAP
    RP --> CORE
    RP --> VIDEO
    RP --> SVO
```

## 模組與介面

| 模組 | Clock | 職責 |
|---|---|---|
| `top` | 27 / 126 / 25.2 MHz | 實體 pin、PLL/CLKDIV、雙 reset domain、五鍵、game/video/HDMI 接線 |
| `ff_sync` | 25.2 MHz | 每顆 async 實體鍵的 2-FF level synchronizer |
| `debounce` | 25.2 MHz | active-low raw button 轉 active-high stable level；預設 100000 cycles，約 3.97 ms |
| `input_mapper` | 25.2 MHz | 只在 `frame_tick` 解讀 held level，產生單-cycle action、Hold、DAS/ARR/SDF 與 chords |
| `tetris_core` | 25.2 MHz | 棋盤、piece queue/Hold、模式倒數、碰撞、旋轉、ghost、lock/clear/spawn、score/HUD BCD |
| `tetris_video` | 25.2 MHz | active-pixel AXIS-like source；程序式背景、board、piece、HUD 與 overlays |
| `svo_enc` | 25.2 MHz | 將 640×480 active pixels 插入 VGA blanking、hsync、vsync |
| `svo_tmds` | 25.2 MHz | 三條色彩 channel 的 8b/10b-like TMDS video coding 與 running disparity |
| `OSER10` / `ELVDS_OBUF` | 126 MHz / I/O | 10-bit DDR serialization 與四組差動輸出 |

## Clock 與 reset

板上 `clk` pin 45 是 27 MHz。`tetris.sdc` 對它宣告 37.037 ns period；PLL/CLKDIV generated clocks 由 Gowin timing engine 自動推導。

`Gowin_PLLVR` 的主要參數是 `IDIV_SEL=2`、`FBDIV_SEL=13`、`ODIV_SEL=8`，輸出 `clk_pixel_5x=126 MHz`。`Gowin_CLKDIV` 使用 `DIV_MODE="5"` 產生 `clk_pixel=25.2 MHz`。

640×480V timing 為：

| 項目 | Active | Front porch | Sync | Back porch | Total |
|---|---:|---:|---:|---:|---:|
| Horizontal | 640 | 16 | 96 | 48 | 800 |
| Vertical | 480 | 10 | 2 | 33 | 525 |

因此 `25.2 MHz / (800 × 525) = 60 Hz`。`OSER10` 以 126 MHz fast clock 的雙邊緣輸出每 pixel 的 10-bit TMDS symbol，每條 data lane 是 252 Mb/s。

Reset 採 asynchronous assertion、destination-domain synchronous release：

1. `resetn` pin 14 或 `pll_lock=0` 時，`resetn & pll_lock` 立即清除兩個 4-stage release pipe。
2. `u_pixel_reset` 在 25.2 MHz domain 連續四拍後釋放 `pixel_resetn`。
3. `u_serdes_reset` 在 126 MHz domain 連續四拍後釋放 `serdes_resetn`。
4. `svo_hdmi` 內另以 pixel clock 做一次 4-stage `resetn && locked` release，供 `svo_enc` 與三個 TMDS encoder。
5. `OSER10.RESET` 只由 126 MHz domain 的 `serdes_resetn` 控制；不得改接 pixel-domain reset。

雙 domain reset 是 timing correctness 的一部分；P&R 除 setup/hold 外也要人工檢查 reset recovery/removal slack。

## 按鍵 pipeline

實體按鍵均為 pull-up、按下為 0。路徑如下：

```text
button pin -> ff_sync -> debounce(active-high held) -> input_mapper -> action pulses
```

`input_mapper` 在每個 `frame_tick` 執行一次：

- BTN3/BTN5 第一次按下立即 LEFT/RIGHT pulse；DAS 與 ARR 各有四段，由單一 countdown 實作 initial delay 與 repeat cadence。
- BTN2 rising edge 立即產生一次 `hard_drop`；同一 pulse 也負責 ATTRACT start 與 GAMEOVER restart。
- BTN3+BTN5 同時 held 時抑制水平移動，改依四段 SDF countdown 產生 `soft_drop`。
- BTN4 rising edge 產生一次 `rotate_cw`。
- BTN1 先進入兩個 frame 的 grace window，再產生一次 `hold_action`；核心限制每顆 active piece 只能成功一次。
- 非 ATTRACT 時 BTN1+BTN4 連續 30 frames 產生一次 `pause_toggle`，並取消 pending Hold／Rotate。
- ATTRACT 中 BTN1+BTN3／BTN5／BTN4 依序切換 DAS／ARR／SDF，BTN1+BTN3+BTN5 回預設；設定 chord 會抑制 gameplay action。

`top` 使用硬體規格的 neutral `btn_1..btn_5` ports，再依 profile 映射成 Hold、Hard Drop、Left、Rotate、Right。BTN2 hard-drop pulse在核心介面重建為 simultaneous ROTATE+DROP；pause pulse則重建為 simultaneous LEFT+RIGHT。handling 設定直接送 renderer，attract 畫面顯示目前 0–3 段位。

## 遊戲核心

### 棋盤與 piece 表示

棋盤是 20 列、每列 10-bit occupancy。GW1NSR-4C 沒有可用的 true-dual-port BSRAM，因此 `tetris_board_ram` 將每次寫入同步鏡像到兩顆 SDP BSRAM：一顆 read port 給 sequential game FSM，另一顆給 renderer。這取代 200 個棋盤 FF 與兩組寬 dynamic mux。Active piece 仍依 I/J/L/O/S/T/Z 使用固定 palette；locked cell 的 1..7 色彩由 `(x,y)` 小型座標 hash 穩定產生，因此不需要額外 600-bit persistent color plane。

Renderer 送出窄的 `board_read_x/y`，核心由同步 video BSRAM row 回傳單一 `board_read_data[3:0]`。`board_flat[799:0]` 僅為舊介面相容的常數輸出；top 不連接，正式 synthesis 沒有 flatten network。

每顆 tetromino 的四種旋轉是固定 4×4、16-bit mask。碰撞 engine 對每個 mask cell 使用同步 row read 的 request/check 兩相流程，約 32 clocks 完成一個 candidate；它允許 piece 在畫面上緣有負 y，但拒絕左右越界、底部越界與 occupied cell。Owner/candidate/result 都註冊，ghost 工作可被按鍵 request preempt，因此短 action pulse 不會遺失，也避免 16 路平行 dynamic board lookup。

### 公平 7-bag

`bag_seed[13:0]` 直接編碼 Fisher–Yates 的六個 swap index `j6..j1`。合法範圍分別是 0..6、0..5、0..4、0..3、0..2、0..1，因此恰有 `7×6×5×4×3×2 = 5040` 種 code，完整涵蓋全部 `7!` 排列。`bag_piece` 將 swap 反向解碼成指定位置的 piece ID，不需要七路 shuffle array。

16-bit maximal-length LFSR free-run；不合法的 swap code 在背景丟棄，START 與每個 bag boundary 取最近一次合法 code。人類按鍵 timing 讓各局與各袋實際順序改變，同時仍保證每七顆恰好 I/J/L/O/S/T/Z 各一次。這是遊戲用 pseudo-random 7-bag，不是密碼學 RNG；Browser simulator 則用 JavaScript `Math.random()` 的 Fisher–Yates。

### Hold 與模式

`hold_piece/hold_valid/hold_used` 是獨立的小型狀態，不配置第二個 queue。空 Hold 第一次使用時，核心保存目前方塊、從 NEXT 取新方塊並推進 7-bag；非空 Hold 則交換目前方塊與 Hold，不推進 bag。兩條路徑都重用既有的 sequential spawn collision scanner，成功 lock 並 spawn 下一顆後才清掉 `hold_used`。

Attract 畫面可選 MARATHON 或 BLITZ。BLITZ 的 `time_seconds` 從 120 開始，60 個 `frame_tick` 減一秒；只在 PLAY、HARD_DROP、LOCK_SCAN、CLEAR、SPAWN 等實際 gameplay state 計數，PAUSE 不計。歸零時直接進 GAMEOVER。TIME、SCORE、HIGH、LINES、LEVEL 以 round-robin 共用同一個 23-bit sequential double-dabble engine，沒有五份 last-value comparator 或寬除法器。

### 旋轉與 wall kick

實體控制只做 clockwise rotation。每次旋轉共享上述 sequential collision scanner，依序嘗試六個 offset：

```text
(0,0), (-1,0), (+1,0), (-2,0), (+2,0), (0,-1)
```

第一個合法候選立即 commit；六個候選全失敗則保留原姿勢。這個策略能處理常見牆邊與地面卡位，成本低於平行六路碰撞，但不是 Guideline SRS，I piece 也沒有獨立 kick table。

### Ghost、hard drop 與 BCD

- Ghost 使用 `ghost_work_y` 每 25.2 MHz clock 向下測一格，避免 20 層 combinational collision chain；piece 移動或旋轉後重新計算。
- Hard drop 進入 `TET_STATE_HARD_DROP`，每 system clock 下一格並加 2 分，到底後 lock。這段 latency 遠小於一個 video frame。
- SCORE、HIGH、LINES、LEVEL、TIME 以 round-robin 共用一個 23-bit double-dabble converter，避免五組寬 `/10`、`%10`、last-value register 與 comparator networks。

### 狀態機

```text
ATTRACT(mode select) -> PLAY -> LOCK_SCAN -> CLEAR -> SPAWN -> PLAY
             |          |                   |
             |          +------ no line ---+
             +-> HARD_DROP -> LOCK_SCAN
             +-> PAUSE <-> PLAY
BLITZ time=0 or SPAWN collision -> GAMEOVER -> restart -> PLAY
```

`LOCK_SCAN` 先用 16-cycle writer 鎖定 occupied cells，再逐 clock 掃描一列並 shift 累積 20-bit full-row mask/count。若鎖定 mask 有任何 occupied cell 仍位於 row 0 上方，直接進入 top-out；否則註冊完成後才計分，切斷 `board_occ → award/high-score` 的長組合路徑。有消行時 `CLEAR_FRAMES=20`，由 `clear_phase` 驅動閃爍；動畫結束後以 bottom-up sequential compaction 搬移 row、清空頂部，再 spawn 下一顆。

Gravity tick 或 soft drop 發現下一格 blocked 時只設 `grounded`，再由 `LOCK_DELAY_FRAMES=30` 的 frame counter 提供約 0.5 秒調整時間。已落地時成功左右移動或旋轉會排入一個循序 ground probe；若新位置仍被支撐便重新計時，若離開支撐則取消 grounded。單顆最多 `LOCK_RESET_LIMIT=8` 次重置，避免無限 stalling；到期後才進 `LOCK_SCAN`。Hard drop 維持抵達後立即 lock。

### 計分與速度

內部 level 0-based，每 10 lines 加 1；畫面目前顯示該內部數值。Line clear 基礎分為 100/300/500/800，再乘 `level+1`。Hard/soft drop 分別每格 +2/+1。

連續消行的第二次開始加 `50 × combo × (level+1)`。Tetris 後設 `b2b=1`；下一次仍為 Tetris 時獎勵 50%，1–3 行消除會清掉 B2B，沒有消行則保留。

Gravity period 是 `max(2, 30 - 2×level)` frame ticks。

## Framebuffer-free renderer

`tetris_video` 只維護 10-bit active coordinate、少量 pipeline registers 與 `frame_count`。每個座標即時計算：

1. 程序式 deep-space／scanline／panel 背景。
2. 10×20 board frame 與 16×16 cell grid。
3. Settled cell、ghost、active piece 和 line-clear palette override。
4. 共用 shape datapath 的 4×4 HOLD/NEXT preview。
5. 1-cycle BSRAM 5×7 glyph HUD、BLITZ TIME、mode/handling attract marquee、pause/game-over overlay。

輸出介面是：

```verilog
out_axis_tvalid       // active pixel available
out_axis_tready       // downstream accepts it
out_axis_tdata[23:0]  // BGR888: {blue, green, red}
out_axis_tuser[0]     // start of active frame
```

Renderer 只有在 `!tvalid || tready` 時推進 active coordinate；SVO core 會依需要 backpressure，並自行產生 blanking。字型 row lookup 與 scene/text metadata 多加一級 pipeline 對齊；`frame_tick` 來自 active 座標 `(0,0)`，用來同步遊戲速度與按鍵 repeat。

由於畫面只經窄 board read port 取得 occupancy，而非 640×480×24 framebuffer，不需要約 7.4 Mbit frame storage。最終 Gowin mapping 使用 3/10 BSRAM：兩顆 mirrored playfield SDP 與一顆字型 ROM；資源與 timing 數字見 [VALIDATION.md](VALIDATION.md)。

## TMDS 與 pins

五顆外接鍵遵守 `TSIC-HW-TN4K-5BTN` revision 1.0，全部是 Bank 3、1.8 V、internal pull-up、active-low：

| Port | Physical order / function | FPGA pin |
|---|---|---:|
| `btn_1` | BTN1 / Hold | 19 |
| `btn_2` | BTN2 / Hard Drop | 16 |
| `btn_3` | BTN3 / Left | 13 |
| `btn_4` | BTN4 / Rotate | 17 |
| `btn_5` | BTN5 / Right | 18 |

Pin 15 是板載 `USR_KEY_2`，不屬於這五顆外接鍵；Pin 9 的 `FLASH_HOLD/DONE` 網路禁止使用。

三個 `svo_tmds` channel 分別編碼 B、G、R，`OSER10` 後由 `ELVDS_OBUF` 送到：

| Signal | Tang Nano 4K package pins |
|---|---|
| TMDS clock P/N | 28 / 27 |
| TMDS data 0 P/N | 30 / 29 |
| TMDS data 1 P/N | 32 / 31 |
| TMDS data 2 P/N | 35 / 34 |

所有差動輸出由 CST 設成 `DRIVE=8`、`PULL_MODE=NONE`；Gowin 以 P/N location pair 自動關聯 `_p` 與 `_n` ports。

## Browser simulator 的邊界

Browser 版是現行 FPGA gameplay 的固定 60 Hz mirror，而不是另一套「相近玩法」。`sim/tetris-engine.js` 逐項對齊 4×4 masks、spawn、六候選順時針 kick、7-bag、Hold、ghost、gravity、30-frame lock delay、8 次 reset、20-frame clear、計分、MARATHON／BLITZ、pause 與 title handling chords。`sim/game.js` 則使用 640×480 固定 canvas、相同邏輯座標、BGR 轉換後的 16 色 palette，以及從 RTL asset 複製並由測試比對的 `font5x7.mem`。

刻意保留的邊界只有：

- Browser 的 Fisher–Yates 使用 `Math.random()`；FPGA 使用人類時點取樣的 free-running LFSR swap code。兩者都維持每袋七種各一顆。
- Browser 直接把鍵盤／pointer level 送進 60 Hz mapper；實體鍵在此之前另有 2-FF synchronizer 與兩次相同 sample 的 debounce。極短 mouse click 會被延長到至少一個 tick，以免 UI event 落在兩個 frame 之間。
- Canvas renderer 是畫面結果的座標／palette mirror，不模擬 BSRAM 讀取 latency、AXIS backpressure、TMDS encoder、serializer 或 clock-domain crossing。
- High score、mode 與 handling 都只存於當前頁面 session，reset／reload 後消失，對應 FPGA reset／斷電；沒有 Browser-only localStorage 排行榜。

因此 simulator 很適合規則、五鍵 UX 與畫面驗收，但不應用來代替 RTL testbench、timing analysis 或實體 HDMI 驗證。
