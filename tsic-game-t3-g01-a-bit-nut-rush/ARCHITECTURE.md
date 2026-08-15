# BIT NUT RUSH Hardware Architecture

本文件描述目前真的被 Gowin 編譯的 `fpga/` 實作；不是未來規劃。目標器件是
Tang Nano 4K 的 `GW1NSR-LV4CQN48PC6/I5`，邏輯遊戲畫面為 320×240，再以
2× nearest-neighbor 輸出成 640×480 HDMI。

## 1. 從按鍵到 HDMI

```mermaid
flowchart LR
  BTN["三顆 active-low 實體按鍵"] --> SYNC["兩級 ff_sync"]
  SYNC --> DB["debounce5"]
  DB --> MAP["bit_nut_three_button_adapter<br/>60 Hz short/long chord"]
  MAP --> STATE["bit_nut_state<br/>五個 semantic controls"]
  STATE --> WORLD["terrain descriptor<br/>平台／鴻溝"]
  STATE --> HUD["bit_nut_hud_bcd<br/>共享循序 BCD"]
  STATE --> RENDER["bit_nut_renderer<br/>場景 + sprite hit/address"]
  WORLD --> RENDER
  HUD --> RENDER
  TIMING["640×480 timing<br/>25.2 MHz"] --> STATE
  TIMING --> RENDER
  RENDER --> ROM["3 個同步 4-bpp ROM<br/>松鼠／物件／障礙"]
  ROM --> OVERLAY["bit_nut_sprite_overlay<br/>index 0 透明 + priority"]
  RENDER --> OVERLAY
  OVERLAY --> PAL["4-bit color index<br/>bit_nut_palette"]
  PAL --> PIPE["RGB + DE/HS/VS<br/>同拍 pipeline"]
  PIPE --> TMDS["TMDS encode + OSER10"]
  TMDS --> HDMI["HDMI differential pins"]
```

遊戲沒有 framebuffer。每個 pixel 到來時，renderer 依目前座標、遊戲狀態與
少量 descriptor 即時計算程序式背景，同時產生 sprite hit 和 ROM address。
三個同步 ROM 下一拍讀出 4-bit 色票 index，overlay 以「松鼠 > 物件 > 障礙 >
背景」合成，index 0 代表透明；palette 再轉成 24-bit RGB。鏡像／logical
座標、同步 ROM、RGB output 共形成三拍 pipeline；`de`、`hsync`、`vsync`
也延遲相同三拍，所以透明圖不會向左右偏一格。

### 三顆按鍵如何完成五種操作

同步與 debounce 之後才進入 `bit_nut_three_button_adapter.v`：

| 實體輸入 | semantic output |
|---|---|
| BTN1 | left |
| BTN2 | right |
| BTN3 | jump / start / resume；按住連跳，空中放開再按二段跳；飛行時按住上升 |
| BTN1+BTN2 同按 3–44 frames 後放開 | 一個 frame 的 bank event |
| BTN1+BTN2 同按到第 45 frame | 一次 menu/pause event |

chord 一旦成立，在兩鍵完全放開前會鎖住左右輸出。因此先放開其中一鍵時，
不會多走一步。`chord_frames` 是 6-bit register，以 60 Hz `frame_tick`
累計；45 frames 是 0.75 秒。若用 25.2 MHz pixel clock 計 0.75 秒，
需要約 25-bit counter，資源較多且 pause／frame 語意更難一致。

## 2. Clock 與 reset domains

```text
板上 27 MHz oscillator
        |
        v
Gowin PLL -> 126 MHz clk_5x ------> OSER10 / TMDS serializer
        |
        v
Gowin CLKDIV -> 25.2 MHz clk_pixel -> timing、game、renderer、按鍵
```

- `clk_pixel` 每秒處理 25,200,000 個 pixel-clock cycles。
- 800×525 clocks 構成一個完整 VGA frame；約每秒 60 frames。
- `frame_tick` 每 frame 只脈衝一次，物理、timer、碰撞與生成只在這一拍開始。
- TMDS 每個色彩 channel 每 pixel 要送 10 bits；OSER10 以 126 MHz DDR 序列化。

外部 reset 可以非同步拉低，但解除 reset 必須在每個 clock domain 分別同步。
`u_reset_pixel` 和 `u_reset_5x` 因此各有 release pipeline。擴充前 timing
report 的最小 recovery/removal slack 為 +0.881 ns / +1.984 ns；runner-world
source 的最新數字必須等正式 P&R 重跑後回填。

## 3. 60 Hz gameplay state

`fpga/src/game/bit_nut_state.v` 保存：

- `TITLE / PLAY / PAUSE / OVER` FSM。
- Q4 fixed-point 的角色 x/y、速度、地面／天花板狀態與
  `jump_stage`（0 地面、1 第一跳、2 二段跳、3 飛行／落地前鎖定）。
- 3 HP、banked/unbanked score、risk、combo。
- shield 及七個 60 Hz 技能 timers。
- 8 個 independent valid slots：每格保存 valid、x、y、type、scattered。
  路面同時最多一枚，因此只另存 `ground_slot_valid + ground_slot_index`，
  不為八格各放一個 grounded flag。
- 一個全域障礙、單一 terrain descriptor、密集掉落 burst 狀態、
  16-bit deterministic LFSR、90 秒倒數。

一個 frame 的處理不是用八份碰撞器平行完成，而是：

```text
frame_tick
  -> 更新角色、timer、障礙
  -> slot 0 移動
  -> slot 0 碰撞
  -> slot 1 移動
  -> slot 1 碰撞
  -> ...
  -> slot 7 移動
  -> slot 7 碰撞
  -> 解決障礙或墜坑傷害
  -> 生成一個散落、天空或路面物件
  -> 等下一個 frame_tick
```

這約 19 個 pixel-clock cycles 只佔一個 frame 的極小部分。硬體只需要一份
座標、碰撞與計分 datapath，卻能服務 8 個 slots，這就是 time-multiplexing。
移動和碰撞之間的 register boundary 也阻止磁鐵運算與 `slot_valid` enable
串成一條過長路徑；pickup 再用獨立一拍處理計分與技能。

障礙碰撞優先序固定：

```text
flight / ghost / invulnerability
  > shield（消耗，不扣 HP）
  > HP 傷害、一半 unbanked 掉落、risk -24
```

鴻溝另用 `flight > invulnerability > shield > damage`；`ghost` 只讓障礙
無效，不讓地形消失。

正分倍率為 `double × high-risk × clone-for-coin`，最高 8×。扣分不套倍率，
分數限制為 0..999999。

### BTN3 的連跳與二段跳

BTN3 不只在 60 Hz 被讀取。實體短按可能完全發生在兩個 frame 之間，
`jump_pending` 會在 25.2 MHz pixel clock domain 捕捉上升沿，直到下一個
`frame_tick` 才消耗。若上升沿與 `frame_tick` 同拍，edge 優先留在 sticky
register，下一 frame 再消費；raw edge 不直接餵進 gameplay priority tree：

```text
地面 stage 0 + BTN3 按住／pending -> 第一跳，stage 1
stage 1 + 放開後再按            -> 重設垂直速度，stage 2
stage 2 + 再按                   -> 拒絕，不產生第三跳
落地                            -> stage 0
BTN3 一直按住跨過落地            -> 下一 frame 自動再起跳
flight                           -> stage 3，必須落地才重新取得跳躍額度
```

`jump_hold_active` 只有「成功開始第一／第二跳」才會設為 1；放開後清除。
因此被拒絕的第三次按壓不能偷偷取得可變高度推力。正常重力與上下顛倒共用
同一套 stage，只把 impulse、gravity 與 surface clamp 的符號對調。PAUSE
分支不更新物理或 stage，resume 同拍也不會吃掉二段跳。

### 密集掉落與路面可吃物

天空物與道路物共用同一組 8 slots，沒有新增第二個物件 pool：

```text
slot_valid[7:0]
slot_x[8 × 9 bits]
slot_y[8 × 8 bits]
slot_type[8 × 4 bits]
slot_scattered[7:0]
ground_slot_valid
ground_slot_index[2:0]  <- 指向唯一的路面 owner
```

天空掉落以兩枚或三枚為一組；組內兩枚之間保留一個空 frame，整組結束後
等待 16..31 frames。這讓畫面看起來像短雨陣，卻仍只在每次
`spawn_pending` 找一個 free slot、寫一次座標。空中物每 frame 下落 2 logical
pixels，隔 frame 左飄 1 pixel。

掃描時以
`scan_slot_grounded = ground_slot_valid && scan_index == ground_slot_index`
判斷目前 slot 是否是唯一 owner。它固定在 logical y=192，隨世界向左捲動。
這個 1-bit valid 加 3-bit index 取代 8-bit one-hot flags 與 OR-reduction tree，
也自然保證同時最多一枚路面物，避免三個 scanline descriptors 全被同高度物件
塞滿。磁鐵拉動、物件被吃／回收或進入鴻溝時清
`ground_slot_valid`；進洞者從 y=194 開始按一般掉落規則墜落。

### 平台、鴻溝與 Q4 物理

大型地形不使用 tile map，而是單一 descriptor：

| 訊號 | 意義 |
|---|---|
| `terrain_active` | 目前是否有大型地形通過畫面 |
| `terrain_type[1:0]` | 低平台、高平台、窄鴻溝、寬鴻溝 |
| `terrain_x[9:0]` | 地形的右邊界，不是左上角 |
| `terrain_left[9:0]` | 由 state 共用計算並截在 0 的左邊界 |

四種幾何固定為低平台 `64 px / top 176`、高平台 `64 px / top 144`、
窄鴻溝 `48 px`、寬鴻溝 `64 px`。也就是寬度只有「64」和「64-16」兩種，
不需要四路寬 mux。右邊界生成在 `319 + width`，之後每 frame 左移 2 pixels；
risk ≥ 96 時改為 3 pixels。用右邊界表示，地形尾端能完整離開 x=0 才失效，
不會突然消失。`terrain_left = max(0, terrain_x - width)` 只在 state 形成
一次，再同時給 physics 與 renderer；這避免兩邊各合成一個 variable-width
subtractor。

平台是 one-way surface。玩家向下移動時，硬體同時比較上一 frame 的腳底與
這一 frame 的腳底：

```text
水平 hitbox 與平台重疊
AND vy >= 0
AND previous_bottom_q4 <= platform_top_q4
AND current_bottom_q4  >= platform_top_q4
```

成立才把玩家 top 對齊 `platform_top - 24`、速度清零、`on_platform=1`、
`jump_stage=0`。這種 swept landing 可抓到一個 frame 內跨過平台表面的情況，
也允許松鼠從平台下方穿過，不會撞到看不見的側牆。

鴻溝則讓 `surface_available_work=0`。若松鼠沒有起跳，角色保留 signed Q4
位置繼續向下；到 `y_q4 >= 224 × 16 = 3584` 才設 `fall_pending`。判斷必須在
截成 8-bit `player_y` 以前完成，否則 256 以上會 wrap 回畫面上方。resolver
再把松鼠安全放回 x=52、地面 top=184，並依 `inv > shield > normal damage`
處理保護、扣一點 HP、一半未保存分數與最多三枚散落幣。`ghost` 只讓障礙
無效，不保護鴻溝。

走下平台或踏入鴻溝的當 frame 仍保留一次空中補救跳，之後 stage 進入 1；
這是刻意的 coyote-like 設計。左右移動後的 `player_x_work` 直接參與同拍
地形判斷，避免 Browser 看起來已經離開平台、RTL 卻慢一 frame 才掉落。

### 地形與障礙仲裁

障礙仍只保存一份 active/x/type。type 0..2 是地面低／中／高輪廓，
type 3 固定在 y=148，是「地面安全、跳高危險」的空中障礙。state 和 renderer
都透過同一個 `obstacle_y_for` 幾何契約決定碰撞與畫面位置。

地形與障礙不能在同一段道路互相穿插。若兩者同拍都到期，地形優先，障礙
等待 12 frames；若障礙仍 active，地形也等待 12 frames。天空與路面物件可
繼續生成，因為它們使用另一個有限 pool。這個 arbitration 避免地面障礙生成
在平台內或橫跨鴻溝，也讓 test 可以 deterministic 地檢查優先序。

## 4. Horizontal-blanking descriptor renderer

如果 active pixel 每一點都平行比較 8 個物件，第一版 P&R 需要 5889 Logic，
超過器件的 4608。最終 renderer 利用每條 scanline 右側的 horizontal blanking：

1. 在 logical x=320..327 逐 slot 查看下一列是否與物件相交。
2. 保存最多三個可見 descriptor：x、sprite row、item type。
3. descriptor 滿時，危險物或 y≥190 的路面物會取代第三格，避免關鍵物件
   被同一列的普通天空幣遮掉。
4. active x=0..319 只比較這三個 descriptor。

這不是漏掉 gameplay slot；全部 8 格仍照常移動與碰撞，只把「同一條掃描線
實際要畫的物件」壓成三格。再把鏡像座標 register 化，避免鏡像減法餵進
整棵 priority painter。runner-world 再把固定 16/32px AABB 改成一次
delta/borrow 判斷，低位直接當 atlas local coordinate，移除重複加法與減法。
最新 production P&R 為 Logic 3716（81%）、CLS 2033（89%）、Pixel Fmax
33.985 MHz。

## 5. Renderer、sprite ROM 與色票

`bit_nut_renderer.v` 先畫程序式場景並產生三類 atlas address；
`bit_nut_sprite_overlay.v` 等同步 ROM 一拍後再依優先序合成：

```text
overlay（TITLE / PAUSE / OVER）
  > HUD、HP、risk bar、文字
  > shield / magnet / clone effects
  > squirrel atlas（8 × 32 × 32）
  > item atlas（16 × 16 × 16）
  > obstacle atlas（4 × 32 × 32）
  > path / digital forest / night sky
```

`fpga/tools/build_sprite_atlases.py` 把去背 RGBA source 以固定 frame order、
alpha-aware crop/downsample 和同一張 16 色 palette 轉成 normalized PNG 與
一像素一個 hex nibble 的 `.mem`。index 0 永遠透明；1..15 必須和
`bit_nut_palette.v` 完全對應。三份 ROM word 數為 8192、4096、4096，
最新 Gowin 分別 inference 成 2、1、1 顆 pROM，共用 4/10 BSRAM。
runner-world 沒有新增 terrain ROM；最新 synthesis log 已核對三份 `.mem`
都以 absolute path 載入。

背景仍以座標／色票程序式畫出，不把 Browser 的 16:9 寫實 PNG 塞進 FPGA；
這讓小板子保有即時 HDMI 與可接受 timing。松鼠、道具與障礙則真正由
`.mem` 進入 bitstream，不是只存在 Browser。

低／高平台與窄／寬鴻溝也不新增圖片 ROM。renderer 由
`terrain_active/type/x/left` 算出平台 top 或 gap 範圍，再用少量色票畫
8-pixel 厚的平台、紅色洞口 rim 與深色 void。平台 top 都是 8 的倍數，
renderer 以 `logical_y[7:3]` 的 row equality 取代多組動態加法／範圍比較。
這種程序式地形不直接增加 BSRAM；runner-world P&R 仍是 4/10 BSRAM。

完整影像 pipeline 是：

```text
bit_nut_state
  -> player / obstacle / 8 slots / terrain descriptor
  -> bit_nut_renderer
       程序式 scene color + sprite hit/address
  -> bit_nut_index_rom（同步，一拍）
  -> bit_nut_sprite_overlay（index 0 透明與 priority）
  -> bit_nut_palette（4-bit index 轉 RGB888）
  -> RGB / DE / HS / VS 同拍輸出
```

## 6. 共享 BCD

HUD 要顯示 score、risk、seconds。若直接在 pixel path 使用 `/10` 和 `%10`，
會造成昂貴且慢的除法組合邏輯。`bit_nut_hud_bcd.v` 讓一份
`bin2bcd_seq.v` 依序轉換數值，結果存在窄 registers，renderer 再查 5×7
程序式 glyph。BCD 不需要在一個 pixel clock 內完成，因為顯示數值只需在
下一個 frame 前更新。

## 7. Browser、fast 與 full-spec RTL 虛擬板

六個驗證層各有不同用途：

| 層 | 執行內容 | 能證明 | 不能證明 |
|---|---|---|---|
| Browser | JavaScript semantic mirror | 規則、手感、responsive UI | Verilog、timing、HDMI |
| fast Verilator + SDL | production adapter/state/BCD/renderer/sprite RTL；只取 active raster | 三鍵/chord、真 RTL 快速互動、逐 frame 畫面 | 正式 debounce、800×525 blanking、OSER10、實體 pin |
| full-spec Verilator + SDL | reset、input front-end、production video core 的完整 pixel-domain RTL | reset release、同步/debounce、800×525 timing、640×480 active RGB、連跳／二段跳 contract | PLL 類比、126 MHz OSER10/TMDS 差動電氣 |
| Full video RTL frame | timing + state + renderer | 640×480、pipeline、像素結果 | 實體螢幕相容性 |
| Gowin P&R | top + platform + TMDS | 特定 source 是否放得下、路由與 timing、可產 `.fs` | 真板 HDMI/按鍵 |
| 實體板 | SRAM + HDMI + buttons | 完整端到端 | 目前尚未執行 |

`rtl-sim/bit_nut_fast_sim_top.v` 刻意省略 800×525 blanking 與 TMDS 序列化，
但 instantiate 的 state、BCD、renderer、三個 sprite ROM、overlay 與 palette
都是 production modules。
因此互動速度適合桌面操作，同時不是另一套假遊戲。

需要檢查正式 pixel-domain contract 時，使用
`rtl-sim/bit_nut_full_spec_sim_top.v`：

```text
SDL 的 pressed-high BTN1..3
  -> 轉回板上 active-low raw pins
  -> reset_sync（解除 reset 的 4-edge pipeline）
  -> 3 × ff_sync（每鍵兩級同步）
  -> debounce5（SAMPLE_COUNT=25,200；四次一致，約 4 ms）
  -> bit_nut_three_button_adapter
  -> production bit_nut_video_core
  -> RGB / DE / HSYNC / VSYNC
```

一個 full-spec frame 真正執行 `800 × 525 = 420,000` 個 pixel clocks。contract
smoke 逐 clock 量得：

| 訊號／區間 | 每 frame clocks | 由來 |
|---|---:|---|
| frame period | 420,000 | 800 total × 525 total |
| `DE=1` | 307,200 | 640 active × 480 active |
| HSYNC low | 50,400 | 96 clocks × 525 lines |
| VSYNC low | 1,600 | 2 lines × 800 clocks |

12-frame contract smoke 也確認 pixel reset 在外部 reset 放開後第 4 個 edge
解除、BTN3 第一次 qualification 恰為 100,800 clocks、`jump_stage` 確實
走過 1 和 2；第三次空中按壓被下一個 frame 消費後，stage 仍為 2 且 `vy`
只增加正常重力 `+6`，沒有重載 `-70`。入口為：

```bash
make rtl-play-full-spec
make rtl-play-full-spec-smoke
```

這裡必須分清楚三種證據：

- **full-spec simulator 真的執行：** 上述 pixel-domain reset/input/timing/game/
  renderer/sprite RTL。
- **最新 Gowin P&R 報告驗證：** 25.2 MHz target、Pixel Fmax
  33.985 MHz、Logic/CLS 81%/89%、4/10 BSRAM、setup/hold 0/0、
  TNS 0、recovery/removal +0.567/+2.289 ns、unplaced cells 0。
- **仍待實板：** PLL 類比行為、126 MHz OSER10/TMDS serializer、差動 pin
  電氣、線材／螢幕 lock、USB-JTAG 及實際機械按鍵。

full-spec wrapper 沒有載入或解釋 `.fs`，也沒有建立 Tang Nano 4K 的 SPICE、
封裝或 HDMI sink 模型；所以它是 cycle-accurate pixel-domain simulator，
不是整板或 bitstream emulator。

## 8. 最終板級檔案

| 檔案 | 硬體責任 |
|---|---|
| `fpga/src/top.v` | 預設三鍵 profile：PLL、reset domains、adapter、video core、TMDS |
| `fpga/src/top_5btn.v` | 保留的五鍵 reference profile，不是預設 build |
| `fpga/src/bit_nut.cst` | 27 MHz、reset、BTN1–BTN3、HDMI pins |
| `fpga/src/bit_nut_5btn.cst` | 五鍵 reference constraints |
| `fpga/src/bit_nut.sdc` | 27 MHz oscillator timing constraint |
| `fpga/platform/ip/*.v` | Gowin PLL/CLKDIV primitives |
| `fpga/platform/common/*.v` | synchronizer、debounce、reset、shared BCD |
| `fpga/platform/hdmi/*.v` | TMDS encode 與 OSER10 differential output |
| `fpga/src/game/*.v*` | 三鍵 chord、五鍵 reference mapping、constants、Q4 二段跳、8-slot 雨陣／路面物、平台／鴻溝與完整遊戲狀態 |
| `fpga/src/video/bit_nut_index_rom.v` | 可 inference BSRAM 的同步 4-bpp ROM |
| `fpga/src/video/bit_nut_sprite_overlay.v` | 等待 ROM latency、透明與 sprite priority |
| `fpga/src/video/*.v` | timing、HUD BCD、三-descriptor renderer、程序式地形、palette、video core |
| `fpga/src/assets/*.mem` | 8-frame 松鼠、16-slot 物件、4-frame 障礙的 production ROM |

`build-fpga.sh` 每次新建 disposable Gowin project，自動加入以上本專案內的
source，再用報告 gate 檢查資源、Fmax、setup/hold、TNS 和
recovery/removal。它不依賴正在變動的兄弟專案 RTL。
