# SKY UNLOCK 實作版初學者教學

這份文件對應目前已經能跑、能測、能正式 P&R 的 T3-G08-B source，不是只有概念的草稿。
日期是 2026-07-27。行號會隨後續修改改變，因此每一節同時提供：

1. 檔名。
2. 目前行號。
3. 可搜尋的 module、parameter 或 signal 名稱。
4. 這段 RTL 在真實硬體裡代表什麼。

如果行號對不上，先搜尋標記，不要把程式貼到「看起來差不多」的位置。

## 1. 先建立正確的硬體心智模型

### 1.1 FPGA 不是逐行執行的 CPU

Verilog 是在描述電路：

| Verilog 寫法 | 合成後的硬體 | 本專案例子 |
|---|---|---|
| `reg` 在 `always @(posedge clk)` 更新 | flip-flop，可保留上一拍狀態 | HP、座標、score、cooldown |
| `wire`、`assign`、`always @(*)` | 邏輯閘，輸入改變就重新計算 | hit test、priority、free slot |
| `for` 放在 combinational block | 多份平行硬體，通常不是慢慢迴圈 | renderer 同時檢查 6 個敵機 |
| array 的 `valid/x/y` | 固定數量 registers 或小 RAM | 6 個 enemy slots |

例如：

```verilog
always @(posedge clk) begin
	if (frame_tick)
		player_x <= player_x + 4;
end
```

`player_x` 是 10 個 flip-flops。只有 `frame_tick=1` 的 clock edge 才加 4。若拿掉
`frame_tick`，它會在 25.2 MHz 下更新，而不是 60 Hz；飛機會快到看不見。

### 1.2 本專案有四個重要時間尺度

| 時間尺度 | 大約頻率 | 做什麼 |
|---|---:|---|
| 板上 oscillator | 27 MHz | PLL 的來源 |
| serializer | 126 MHz | OSER10 將 TMDS bits 串行送出 |
| pixel clock | 25.2 MHz | 每拍處理一個 640×480 video pixel |
| game `frame_tick` | 約 60 Hz | 每張畫面只更新一次遊戲狀態 |

遊戲的一秒 timer 應數 60 個 frame，不應數 25,200,000 個 pixel clocks。前者需要很小的
counter，也讓遊戲速度和螢幕更新同步。

## 2. Lineage：哪些是官方基底，哪些是本組新增

官方基底：

```text
repository: https://github.com/czl0706/tsic-proj2-coin.git
commit: 432e9ace9683961aff70fc0005bb98091c9a4419
```

active project 是從該 commit 用 `git archive` 建立的獨立目錄：

```text
tsic-game-t3-g08-b-sky-unlock
```

官方 HDMI、PLL、reset、FIFO 與 debounce 方法保留；coin-catching 的完整玩法沒有被冒充成
飛機遊戲原始提交。組員只提供文字企劃，所以所有實作假設都記錄在 `INTEGRATION_NOTES.md`。

## 3. 完整改檔地圖

### 3.1 新增的 RTL

| 檔案 | 搜尋標記 | 改動目的 |
|---|---|---|
| `src/common/button_conditioner.v` | `module button_conditioner` | 將 2-FF 與 debounce 包成一個按鍵輸入元件 |
| `src/game/air_input_mapper.v` | `module air_input_mapper` | 將 LEFT、RIGHT、ACTION 三鍵組合成四向與射擊 |
| `src/game/air_game_ctrl.v` | `module air_game_ctrl` | 完整玩法、slots、碰撞、技能、HP、score |
| `src/overlay/air_bg_layer.v` | `module air_bg_layer` | 不使用 framebuffer 的程序式星空 |
| `src/overlay/air_obj_layer.v` | `module air_obj_layer` | 程序式飛機、技能與子彈 |
| `src/overlay/air_ui_layer.v` | `module air_ui_layer` | HP、武器狀態與 3 位數 HUD |
| `src/overlay/air_result_overlay.v` | `module air_result_overlay` | `OVER` panel |

### 3.2 替換或修改的整合檔

| 檔案 | 搜尋標記 | 改動目的 |
|---|---|---|
| `src/top.v` | `module top` | 原板右側三鍵、clock/reset、game core、HDMI |
| `src/game/game_core.v` | `frame_tick_out` | 串接 controller、四層 renderer，並把 60 Hz tick 提供給三鍵 mapper |
| `src/game/game_defs.vh` | `` `define PLAY_X0 `` | 新遊戲所有幾何常數 |
| `src/hdmi_coin.cst` | `IO_LOC "btn_left"` | pins 13／17／18 與 1.8 V pull-up |
| `hdmi_coin.gprj` | `<FileList>` | 只編譯 active air modules |
| `.gitignore` | `art/rtl-preview/*.ppm` | 忽略大型可重生的 PPM 與 build |

### 3.3 Browser 與驗證檔

| 檔案 | 用途 |
|---|---|
| `sim/engine.js` | 無 DOM 相依的 deterministic gameplay mirror |
| `sim/app.js` | 寫實 Canvas、六張素材載入、VFX、keyboard、touch 與 telemetry |
| `sim/index.html`、`sim/style.css` | 可玩的模擬器介面 |
| `sim/assets/realistic/` | Browser runtime 的戰機、道具、兩種彈藥與背景 |
| `art/IMAGEGEN_ASSETS.md` | 原圖／alpha／runtime 分層、prompt 與去背紀錄 |
| `tests/air_input_mapper_tb.v` | 三鍵真值表、ACTION 延遲、取消與重新武裝 |
| `tests/button_conditioner_tb.v` | active-low、同步、bounce、release |
| `tests/air_game_ctrl_tb.v` | gameplay deterministic regression |
| `tests/simulator_smoke.cjs` | Browser mirror regression |
| `tests/simulator_app_smoke.cjs` | mock Canvas 啟動 app、載入六張素材且維持三鍵 |
| `tests/rtl_frame_dump_tb.v` | 從 Verilog pixel stream 輸出 PPM |
| `tests/check_rtl_frames.cjs` | 檢查尺寸、非空白、色彩與場景差異 |
| `scripts/run_tests.sh` | 一鍵快速回歸 |
| `scripts/render_rtl_frames.sh` | 一鍵產生三張 RTL frame |
| `rtl-sim/sky_unlock_full_spec_sim_top.v` | 把 SDL 三鍵接成 active-low pins，跑正式 conditioner／mapper／game／SVO timing |
| `rtl-sim/sky_unlock_board.cpp` | Verilator clock、RTL framebuffer、虛擬板 UI、三鍵與 timing assertions |
| `scripts/build_rtl_board_sim.sh` | 用 Verilator + SDL2 編譯虛擬板 |
| `scripts/run_rtl_board_sim.sh` | 開啟可用鍵盤／滑鼠操作的三鍵虛擬板 |
| `scripts/capture_rtl_board.sh` | 跑 48-frame headless smoke 並輸出虛擬板 PNG |
| `scripts/run_simulator.sh` | 啟動本機 Browser server |
| `scripts/build_gowin.sh` | 官方 Gowin synthesis + P&R，不上板 |

舊的 `game_ctrl.v`、skill modules、coin overlays 與 assets 仍留在目錄作 baseline 對照，但
已從 `hdmi_coin.gprj` 移除，所以不會進入 bitstream。

## 4. 實體按鍵：電壓、active-low、同步與消抖

### 4.1 先看接線，不要先寫遊戲

`src/hdmi_coin.cst` 的 production gameplay pins 只有三個：

| FPGA pin | top signal | 單獨按住 | 與 ACTION 同按 |
|---:|---|---|---|
| 13 | `btn_left` | LEFT | UP |
| 17 | `btn_right` | RIGHT | DOWN |
| 18 | `btn_action` | 延遲後 FIRE；OVER 後 restart | modifier |

每個 `IO_PORT` 都有：

```tcl
PULL_MODE=UP BANK_VCCIO=1.8
```

意思是鬆開時由 FPGA pull-up 讀到邏輯 1；按下時按鍵只把 pin 接到 GND，讀到 0。

重要安全觀念：

- Bank 3 是 1.8 V I/O。
- 簡單按鍵只接「pin ↔ switch ↔ GND」。
- 不要把 3.3 V 或 5 V 主動灌進 pin 13、17、18。
- Pin 14 是 active-low reset。
- Pins 19、16 沒有出現在 production top 與 CST；本版 bitstream 不需要它們。
- 在沒有實體板與接線圖可核對時，不可聲稱 pinout 已實機驗證。

### 4.2 為什麼需要 two-flop synchronizer

外部按鍵不會剛好在 FPGA clock edge 之間穩定切換。若它在 edge 附近改變，第一顆
flip-flop 可能短暫進入 metastability。`src/common/ff_sync.v` 用兩級 flip-flop，讓這種
不確定狀態在進入遊戲邏輯前有一拍時間收斂。

它不能保證物理世界完全沒有 metastability，但能把風險降到工程上可接受。

### 4.3 為什麼還需要 debounce

機械接點按下時會彈跳，幾毫秒內可能出現：

```text
1 0 1 0 0 1 0 0 0
```

`src/common/debounce.v` 只有在輸入連續維持新狀態 `DEBOUNCE_CYCLES` 拍後才改 output。
`src/common/button_conditioner.v:3–29` 先同步、再 debounce：

```text
raw_n -> ff_sync -> debounce -> pressed
```

正式 top 使用 25.2 MHz pixel clock 與 `DEBOUNCE_CYCLES=200000`，所以穩定時間約為：

```text
200,000 / 25,200,000 = 0.00794 秒 ≈ 7.94 ms
```

這個 7.94 ms 是每顆鍵各自的接點消抖；後面的 ACTION 3-frame grace 約 50 ms 是另一層
「組合鍵判定」，兩者用途不同，不能互相取代。

順序不能反過來。debounce counter 不應直接吃 asynchronous pin。

### 4.4 active-low 只反相一次

`debounce.v` 內已使用：

```verilog
wire in_active = ~in;
```

所以 `button_conditioner` 直接把 `raw_n` 傳入，不在 top 再做一次 `~btn`。輸出
`pressed=1` 才代表玩家真的按住。

### 4.5 三鍵怎麼表示五種遊戲命令

`src/game/air_input_mapper.v:35–50` 是完整的組合真值表：

| LEFT | RIGHT | ACTION | 輸出 |
|---:|---:|---:|---|
| 0 | 0 | 0 | neutral |
| 1 | 0 | 0 | move left |
| 0 | 1 | 0 | move right |
| 0 | 0 | 1 | 前 2 frames 等待；第 3 frame 起 fire |
| 1 | 0 | 1 | move up |
| 0 | 1 | 1 | move down |
| 1 | 1 | 0 | neutral |
| 1 | 1 | 1 | neutral |

這裡不是同時輸出 LEFT 和 UP。只要 ACTION 加入，LEFT 就被 chord「擁有」並轉成 UP；
RIGHT+ACTION 同理轉成 DOWN。相反鍵和三鍵全按刻意定義為 neutral，避免不確定優先序。

### 4.6 為什麼 ACTION 要等 3 frames

三顆按鍵各自通過自己的 debounce。玩家雖然想同時按 LEFT+ACTION，兩個機械接點與兩個
debounce counter 卻不會保證同一拍完成。如果 ACTION 一穩定就直接 FIRE，可能在 LEFT
還沒穩定前誤射一次。

`air_input_mapper.v:52–62` 因此只在 `frame_tick` 增加 `solo_frames`。ACTION 必須連續保持
單鍵 3 個 gameplay frames，約 `3 / 60 = 50 ms`，FIRE 才成立；一旦 LEFT 或 RIGHT 加入，
counter 立即歸零。這個短暫等待用 3-bit frame counter 即可，不必為 25.2 MHz 建一個很大的
毫秒 counter。

### 4.7 top 的實際位置

`src/top.v`：

- 第 3–14 行：只宣告 `btn_left`、`btn_right`、`btn_action` 三顆 gameplay buttons。
- 第 34–44 行：PLL 126 MHz 與 CLKDIV 25.2 MHz。
- 第 46–50 行：pixel-domain reset synchronizer。
- 第 52–63 行：三個 `button_conditioner`。
- 第 65–77 行：三鍵 `air_input_mapper`，並接收 `frame_tick`。
- 第 79–96 行：把 mapper 的四向輸出接入 `game_core`；ACTION 單鍵結果同時接
  `btn_fire` 與 `btn_start`。
- 第 98–113 行：HDMI encoder／serializer。

`frame_tick` 在 `game_core.v:48–49` 由一張畫面的第一個有效 pixel 產生，再透過
`frame_tick_out` 回到 mapper。這是刻意的小 feedback connection：它不是組合迴路，
mapper 只在 clock edge 使用 tick 更新 register。

FIRE 與 restart 共用 ACTION 結果時，controller 必須限制 restart 只在 `S_OVER`。目前
`air_game_ctrl.v:95–100` 同時檢查 `frame_tick`、`state == S_OVER` 與 rising edge；所以
PLAY 中第一次射擊不會重置整局。玩家死亡時若 ACTION 仍按住，需先放開再按，才會形成
新的 rising edge。

### 4.8 這次「五個語意命令改成三顆實體鍵」逐檔索引

若要在另一份官方 baseline 重做相同改動，依這個順序找檔案；不要只改畫面上的按鍵名稱：

| 檔案與目前位置 | 必須改什麼 | 不改會發生什麼 |
|---|---|---|
| `src/hdmi_coin.cst:15–20` | 只保留 `btn_left` pin 13、`btn_right` pin 17、`btn_action` pin 18，三者 pull-up／1.8 V | top port 與實體 pin 不一致，或誤以為還需要 pins 19／16 |
| `src/top.v:3–14` | top input 只宣告三鍵 | bitstream 仍要求不存在的按鍵 |
| `src/top.v:52–77` | 三個 conditioner 後接 stateful chord mapper | raw active-low／bounce 直接進玩法 |
| `src/top.v:79–96` | mapper 輸出接四向；`fire_pressed` 同接 FIRE／START；接回 `frame_tick_out` | 無法共用 ACTION，或 grace counter 沒有 60 Hz tick |
| `src/game/air_input_mapper.v:15–64` | 寫出五個語意輸出、互斥真值表與 3-frame counter | 垂直 chord 可能同時水平移動或誤射 |
| `src/game/game_core.v:22,48–49` | 新增 `frame_tick_out` | top 的 mapper 無法使用和 controller 相同的 frame 邊界 |
| `src/game/air_game_ctrl.v:95–100,401–404` | restart 限定 `S_OVER`，且 previous level 只在 frame tick 更新 | PLAY 第一次 ACTION 可能把整局 reset |
| `tests/air_input_mapper_tb.v:18–112` | 驗證八種組合、延遲、取消、重新武裝 | chord priority 或 off-by-one 可能悄悄回歸 |
| `tests/air_game_ctrl_tb.v:170–202` | FIRE／START 共線時，locked 與 unlocked PLAY 都不得 restart | 只測 mapper，抓不到 controller 跨模組錯誤 |
| `sim/engine.js:37,63–109` | Browser 實作相同三鍵 adapter | Browser 手感和板上 RTL 不同 |
| `sim/app.js:677–742` | 鍵盤／touch 只維護 LEFT、RIGHT、ACTION，blur 時全部放開 | 網頁仍偷偷依賴第四或第五鍵，或切換視窗後卡鍵 |
| `sim/index.html:50–52,69–75` | 畫面只放三顆 touch buttons，列出兩個 chord | 使用者不知道如何上下移動 |
| `sim/style.css:362–411,459–467` | 三欄 touch grid、按下回饋與 mobile 顯示 | 手機按鍵排列不對或看不到 |
| `tests/simulator_smoke.cjs:20–89,164–179` | 驗證 mapping、HTML 恰好三鍵、六張素材存在與延遲 restart | Browser UI／engine 改壞時沒有自動告警 |
| `tests/simulator_app_smoke.cjs:84–175` | 啟動完整 app、mock Canvas／Image，驗證六張素材與三個 controls | 只有檔案存在，但 app 實際 boot 時才出錯 |
| `scripts/run_tests.sh:19–48,68–91` | 把 mapper、controller、Browser、top 與 pin audit 都放進一鍵回歸 | 只跑局部 test 就誤以為整合完成 |

這張表中的 `btn_up`、`btn_down`、`btn_fire`、`btn_start` 是 controller 內部的「語意訊號」，
不是四顆額外的實體 pin。三鍵 mapper 正是把三個 physical pressed levels 轉成這五個語意
levels 的硬體介面。

## 5. Clock 與 reset：為什麼不是一條線到處接

### 5.1 clock tree

`src/top.v` 中：

```text
clk pin 45 / 27 MHz
  -> Gowin_PLLVR / 126 MHz
  -> Gowin_CLKDIV / 25.2 MHz pixel
```

25.2 MHz 驅動遊戲與 video pixel pipeline；126 MHz 驅動 HDMI OSER10。

### 5.2 reset 必須同步釋放

reset 可以非同步拉低，讓硬體立即進 reset；但解除 reset 必須對 clock 同步。否則不同
flip-flops 可能在不同 edge 離開 reset，造成偶發開機錯誤。

`reset_sync` 等待 pixel clock 穩定後才產生 `sys_resetn`。HDMI module 內也會針對 serializer
處理 reset。正式 timing report 不只看 setup／hold，還要看 OSER10 的 recovery／removal。

本版 post-route 最差值：

```text
recovery slack = +1.023 ns
removal slack  = +0.948 ns
```

正值才是通過。

## 6. 遊戲幾何：集中在 `game_defs.vh`

`src/game/game_defs.vh:1–18`：

```text
PLAY_X0=0, PLAY_X1=640
PLAY_Y0=16, PLAY_Y1=416
PLAYER=32x32, start=(304,360)
ENEMY=32x32
PICKUP=24x24
PLAYER_SHOT=4x12
ENEMY_SHOT=6x10
```

`X1`、`Y1` 採 exclusive upper bound，所以有效 pixel 是 `0..639` 與 `16..415`。
玩家最大 X 不是 640，而是：

```verilog
PLAYER_MAX_X = PLAY_X1 - PLAYER_W = 608
```

不減物件寬度，就會讓飛機右半部跑出畫面。

第 20–26 行是讓未編譯的 baseline teaching modules 仍可 parse 的 aliases；active air RTL
不依賴舊 `OBJ_W` 規則。

## 7. Controller：先看 parameters，再看 state

### 7.1 所有可調數值

`src/game/air_game_ctrl.v:4–20`：

```text
MAX_ENEMY=6
MAX_PSHOT=4
MAX_ESHOT=4
FPS=60
PLAYER_SPEED=4
ENEMY_SPEED=2
PSHOT_SPEED=8
ESHOT_SPEED=4
DAMAGE_IFRAMES=60
FIRE_PERIOD=8
ENEMY_SPAWN_FIRST=30
ENEMY_SPAWN_PERIOD=45
ENEMY_FIRE_FIRST=120
ENEMY_FIRE_PERIOD=90
UNLOCK_FIRST=180
UNLOCK_RETRY=120
```

初學者想調難度，先改這些 parameter，不要在 gameplay block 裡搜尋一堆魔法數字。

### 7.2 FSM 與持久狀態

`air_game_ctrl.v:62–97`：

```text
S_PLAY -> HP 歸零 -> S_OVER
S_OVER -> delayed ACTION rising edge -> S_PLAY
```

狀態包含：

- 玩家座標、HP、`shoot_unlocked`。
- 受傷 timer、射擊 cooldown、敵機生成與開火 counter。
- 一個固定 seed LFSR。
- 6 enemy、4 player shot、4 enemy shot slots。
- score、high score 與 survival BCD。

`shoot_unlocked` 是本局永久 1-bit state，不是 ROM，也不是軟體物件。reset 或 restart 清 0；
碰到 pickup 後設 1。

### 7.3 reset 與 restart

`air_game_ctrl.v:360–440` 有兩份看似相近的清理：

- `!resetn`：全部回初值，連 high score 都清除。
- `btn_start_rise`：開始新一局，但保留 `high_score_bcd`。

每個 slot 的 `valid/x/y` 都要清。只清 `valid` 在功能上可能夠，但清 x/y 讓 waveform、
simulation 與重新上電行為更容易閱讀。

### 7.4 為什麼共用 ACTION 的 restart 要做 frame-domain rising edge

`air_game_ctrl.v:95–100`：

```verilog
wire btn_start_rise =
	frame_tick && state == S_OVER && btn_start && !btn_start_q;
```

一顆按鍵按住 100 ms，在 25.2 MHz 下涵蓋約 252 萬個 clock edges。若用 `if (btn_start)`
直接 restart，controller 會反覆清空；使用 `0 -> 1` edge 只做一次。

三鍵版還多兩個必要條件：

- `state == S_OVER`：同一條 ACTION 訊號在 PLAY 是射擊，絕不能 restart。
- `frame_tick`：`btn_start_q` 也只在 `air_game_ctrl.v:401–402` 於 frame edge 取樣，edge detector
  的現在值與前值使用同一個時間尺度。

若把 `state == S_OVER` 拿掉，玩家本局第一次解鎖後按 ACTION，可能同時被當成 START 而清空
遊戲。`tests/air_game_ctrl_tb.v` 有專門測試「PLAY 中 FIRE+START 共用為 1，不得 restart」。

## 8. Slots：FPGA 沒有 `new Enemy()`

`air_game_ctrl.v:83–93`：

```verilog
reg enemy_valid [0:5];
reg [9:0] enemy_x [0:5];
reg [9:0] enemy_y [0:5];
```

每個 slot 都是固定硬體。`valid=0` 表示空位；`valid=1` 表示 x/y 有一個活物件。

`air_game_ctrl.v:120–160` 的三個 combinational blocks 找第一個 free slot。當 slots 全滿：

- 不覆蓋仍在畫面上的物件。
- 暫時不生成。
- 下一次 scheduler 再試。

這就是有限硬體資源的遊戲設計；Browser 可以無限 `push()`，FPGA 不可以。

## 9. 亂數：LFSR 是可重現的硬體序列

`air_game_ctrl.v:99–118` 使用 seed：

```verilog
32'h38B2_2026
```

每個 PLAY frame 更新一次。低 4 bits 決定 lane，接下來 6 bits 當 offset。固定 seed 的好處：

- 同樣 reset 後得到同樣序列。
- RTL test 與 Browser test 能 deterministic 重現。
- 發現「第幾 frame 有問題」時可以重跑。

它不是密碼學亂數；遊戲生成不需要密碼學安全。

## 10. 碰撞：AABB 與逐 slot scanner

### 10.1 AABB 公式

`air_game_ctrl.v:162–178` 的 `rect_overlap`：

```text
ax < bx+bw
ax+aw > bx
ay < by+bh
ay+ah > by
```

四條都成立才重疊。使用 `<` 與 `>` 代表只碰到邊界不算重疊。

玩家 sprite 是 32×32，但 hitbox 內縮 4 px，實際為 `(x+4,y+4,24,24)`，讓閃避手感較公平。

### 10.2 為什麼不要一拍比較所有組合

4 顆玩家彈 × 6 架敵機 = 24 組碰撞，再加玩家對 6 敵機、4 敵彈與 pickup。若全部在同一
combinational tree 平行做，LUT、CLS 與 timing 會很差。

`air_game_ctrl.v:180–273` 在兩張 frame 之間快速輪流掃：

- 一次檢查一個 enemy index。
- player-shot index 在 enemy index 繞完後才前進。
- enemy-shot 有自己的 index。
- 找到事件後 latch event bit 與 slot index。
- 下一個 `frame_tick` 消費事件並清 scanner。

pixel clock 約 25.2 MHz，而一 frame 約 16.7 ms，兩張 frame 之間有數十萬 clock cycles；
掃 24 個組合綽綽有餘。

## 11. 同拍 priority：明確比「程式順序猜結果」安全

`air_game_ctrl.v:275–287`：

```verilog
hazard_event = player_eshot_event || player_enemy_event;
take_damage = hazard_event && damage_timer == 0;
take_pickup = !hazard_event && pickup_event && !shoot_unlocked;
take_kill = !hazard_event && !take_pickup && pshot_enemy_event;
```

優先序：

```text
敵彈／敵機 > pickup > 玩家彈命中
```

敵彈又比敵機優先消費。這能避免同一 frame 多個 `always` 或多段 nonblocking assignment
同時寫 `player_hp`、`enemy_valid`、`score`，最後只剩「原始碼比較下面的那一行」生效。

## 12. 一張 frame 的更新順序

`air_game_ctrl.v:435–592`：

| 行號 | 更新 |
|---:|---|
| 439–445 | 每 60 frames 讓 survival BCD +1 |
| 447–469 | 四向移動與邊界 |
| 471–483 | 傷害、HP、無敵 timer、OVER、高分 |
| 485–503 | pickup、保證重生與 unlock |
| 505–513 | 擊落 +10、999 飽和 |
| 515–536 | 敵機移動、離場、生成 |
| 538–560 | 玩家彈移動、離場、開火 cooldown |
| 562–591 | 敵彈移動與 round-robin 開火 |

nonblocking assignment 在這個 clock edge 都讀「更新前的舊值」，最後一起寫入。這也是
取得技能的同一 frame 不會立刻射出子彈、要下一個 frame 才能開火的原因。

## 13. 為什麼 score／time 直接存 BCD

### 13.1 BCD 是什麼

`12'h170` 不是一般二進位 0x170 的遊戲數值語意，而是三個 4-bit decimal digits：

```text
0001 0111 0000 = 顯示「170」
```

### 13.2 初版遇到的 timing 問題

初版把 10-bit binary 秒數送進 combinational `bin2bcd`，再送七段 HUD。雖然 25.2 MHz
constraint 有過，post-route Fmax 只有 29.065 MHz，低於專案建議的 30 MHz 安全目標。

`air_game_ctrl.v:289–324` 改成：

- `bcd_increment()`：時間 +1。
- `bcd_add_ten()`：擊落分數 +10。
- 最大值 999 飽和。

因此 BCD 直接存在 registers，renderer 不再同拍穿過 binary-to-BCD 長路徑。

### 13.3 第二個 timing 問題：`tuser` 高扇出

初版 renderer 寫：

```verilog
pixel_x = in_axis_tuser[0] ? 0 : hcursor;
```

`tuser` 因而進入每一個物件比較與 pixel color tree，成為高扇出長路徑。cursor 在上一張
frame 最後一個 pixel 後本來就會 wrap 到 `(0,0)`，所以 active renderer 改成直接使用
`hcursor/vcursor`。

renderer 變更當時的結果是 Fmax 34.123 MHz。加入有狀態的三鍵 adapter、重新做正式
synthesis 與 P&R 後，目前 production 結果是：

```text
post-route Fmax: 31.121 MHz
Logic:           73%
CLS:             88%（Gowin report）
```

仍高於 25.2 MHz 必要值和 30 MHz 專案安全目標。這是「RTL 短不短不重要，register
boundary、fanout 與每次整合後重新 P&R 才重要」的實例。

## 14. Renderer：不使用 framebuffer

Tang Nano 4K 只有 10 顆 BSRAM。一張 640×480×24-bit framebuffer 約需：

```text
640 × 480 × 24 = 7,372,800 bits
```

遠大於可用 on-chip RAM。因此四層 renderer 都是「看到當前 pixel 座標，立刻決定顏色」。

### 14.1 pipeline

`src/game/game_core.v`：

```text
air_bg_layer
  -> air_obj_layer
  -> air_ui_layer
  -> air_result_overlay
  -> svo_hdmi
```

每一層都傳遞：

```text
tvalid：這拍有有效 pixel
tready：下游可以接
tdata：24-bit BGR888
tuser[0]：frame 第一個 pixel
```

若一層把 pixel color 延遲一拍，`tvalid`、`tuser` 也必須同樣延遲；否則圖像會偏一格或
frame start 錯位。

### 14.2 BGR888 不是 RGB888

內部 `24'h6658ff` 按 `{B,G,R}` 解讀，所以螢幕看到 RGB 約為 `#ff5866`。PPM dump 時
testbench 以：

```verilog
out_data[7:0], out_data[15:8], out_data[23:16]
```

輸出 R、G、B。順序寫反會整張畫面紅藍交換。

### 14.3 四層分工

- `air_bg_layer.v`：星點、lane、horizon，全是座標比較。
- `air_obj_layer.v:68–215`：先算 local delta，再畫玩家、敵機、技能、兩種子彈。
- `air_ui_layer.v:49–175`：七段顯示、HP 三格、LOCKED／READY border。
- `air_result_overlay.v:36–101`：畫暗色 panel、`OVER` 字母與 pulse line。

active Verilog 的程序式圖形不需要 `.mem`，所以正式 build 的 BSRAM usage 是 0。
Browser 的 PNG／WebP 不會被 Gowin 自動看見，也不會改變這個數字。未來把 sprite 放進
FPGA ROM 時，才需要重新驗證 BSRAM、ROM latency、palette 與 frame。

## 15. Browser 為什麼不是 FPGA 證據，仍然值得做

`sim/engine.js` mirror 相同的：

- constants。
- `makeThreeButtonAdapter()`、`mapThreeButtons()` 的 chord 與 3-frame ACTION 規則。
- slot 上限。
- LFSR seed。
- collision priority。
- cooldown。
- unlock 與 restart。

它讓沒有板子的人能玩、調手感，也能用 Node deterministic test。但 Canvas 並沒有執行
Verilog renderer、TMDS 或 OSER10，所以 Browser 正確不能證明 FPGA 畫面正確。

### 15.1 寫實 Browser 視覺層怎麼分工

`sim/app.js` 不改 gameplay state，只讀 `engine.js` 產生的座標與 slots：

| 位置 | 工作 |
|---|---|
| `sim/app.js:25–76` | 宣告六張 runtime path，等全部 `Image` load 後才切換 `assetsReady` |
| `sim/app.js:112–184` | 高空背景 crop／緩慢平移、色調與速度 streak |
| `sim/app.js:216–332` | 玩家、敵機、核心與兩種彈藥；視覺尺寸可大於 hitbox |
| `sim/app.js:334–481` | muzzle、hit、unlock、explosion 的 Browser-only VFX |
| `sim/app.js:493–593` | 航空 HUD、vignette 與 GAME OVER |
| `sim/app.js:644–675` | 每個 60 Hz step 前後比較 state，只產生視覺效果，不改規則 |

素材分三層保存：

```text
art/source/imagegen/       生成原始 PNG；sprite 是 chroma source
art/generated/imagegen/    去背後高解析 RGBA
sim/assets/realistic/      trim／resize／壓縮後的 Browser runtime
```

完整 prompt 與處理命令見 `art/IMAGEGEN_ASSETS.md`。五個 sprite 用 flat green chroma source，
再以 `remove_chroma_key.py` 做 soft matte 和 despill；背景轉成 1280×960 WebP。這些檔案
沒有加入 `.gprj`，所以只是 semantic simulator 的視覺提升。

本專案另外做 RTL frame dump，兩種驗證用途不同：

| Browser | RTL frame |
|---|---|
| 操作與玩法快 | 真正逐 pixel Verilog |
| 易做手機 UI | 可抓 pipeline、BGR、tuser 錯位 |
| 不證明 synthesis | 能和目前 RTL 綁定 |

Browser 鍵盤也只映射三顆物理角色：A／左方向鍵是 LEFT、D／右方向鍵是 RIGHT、Space 是
ACTION；畫面上的觸控區也只有 LEFT、RIGHT、ACTION。Enter 是 Browser 開發用快速重開，
不屬於 production FPGA pin。

## 16. 測試：每層各證明什麼

### 16.1 快速回歸

```sh
./scripts/run_tests.sh
```

預期最後一行：

```text
PASS: three-button chords, 6-asset Browser visual layer, complete game core, top-level elaboration, and pin audit
```

Icarus 的 array sensitivity warning 是在告知 `always @(*)` 會對 array 全元素敏感，不是 test
failure。任何 `error:`、`FATAL` 或 non-zero exit code 都不能忽略。

### 16.2 按鍵測試

`tests/button_conditioner_tb.v` 把 debounce parameter 縮成 3 cycles，否則模擬 200,000
cycles 只是在浪費時間。它檢查：

1. 鬆開時 `pressed=0`。
2. 一拍 bounce 不會變成按下。
3. 穩定 active-low 才變 `pressed=1`。
4. 穩定 release 才回 0。

縮短 test parameter 不會改正式 top 的 200,000 cycles。

### 16.3 三鍵 mapper 測試

`tests/air_input_mapper_tb.v` 把三個 physical pressed levels 的八種組合全部固定下來，並檢查：

1. LEFT／RIGHT 單鍵是水平移動。
2. LEFT+ACTION／RIGHT+ACTION 分別只輸出 UP／DOWN。
3. ACTION 前兩個 frame 不 FIRE，controller 在第 3 個 gameplay frame 才看見 FIRE。
4. 放開 ACTION、切換成 chord 或遇到相反鍵時會取消並重新武裝 grace counter。
5. LEFT+RIGHT 與三鍵全按都是 neutral。

### 16.4 Controller 測試

`tests/air_game_ctrl_tb.v` 把 FPS、timers、slot 數縮短，然後 deterministic 驗證：

- 四向與相反方向抵消。
- 四邊 clamp。
- locked FIRE 不配置子彈。
- guaranteed pickup。
- unlock 同拍不能射、下一 frame 可以。
- 子彈速度與 launch position。
- kill +10 與 binary／BCD 999 saturation。
- 敵機／敵彈傷害、無敵幀、同拍 priority。
- HP 0、OVER、高分、freeze、restart。
- ACTION 的 FIRE／START 共線在 PLAY 不得 restart；只有 OVER 的新 frame-domain edge 可重開。
- round-robin enemy fire。

### 16.5 RTL frame

```sh
./scripts/render_rtl_frames.sh
```

`tests/rtl_frame_dump_tb.v` 對 controller 內部注入三個 deterministic 場景，再捕捉從
`game_core` 出來的一張完整 frame。`check_rtl_frames.cjs` 驗證每個 PPM：

```text
header: P6
size:   640 x 480
bytes:  15 + 640*480*3
```

並檢查不是空白、有足夠彩色 pixels、三個場景內容不同。

### 16.6 Full-spec 虛擬板：不是在板框裡貼 Browser 截圖

產生已驗證的板子模擬畫面：

```sh
./scripts/capture_rtl_board.sh
```

可互動版本：

```sh
./scripts/run_rtl_board_sim.sh
```

虛擬板仍只有 LEFT、RIGHT、ACTION 三顆按鍵。鍵盤的 `A`／左方向鍵、`D`／右方向鍵與
`Space`／`Enter` 分別扮演這三顆 pin；兩個垂直方向仍必須使用
LEFT+ACTION／RIGHT+ACTION chord。

#### 為什麼還要多一個 Verilog wrapper

實體 `top.v` 會連到 Gowin PLL、CLKDIV、OSER10 與差分 HDMI pins。電腦上的 Verilator
不能模擬 PLL 的類比鎖定或真實差分電壓，所以
`rtl-sim/sky_unlock_full_spec_sim_top.v` 從 25.2 MHz pixel domain 開始，並把範圍寫清楚：

```text
SDL pressed-high
  -> 反相成 active-low raw_n
  -> reset_sync
  -> button_conditioner
       -> ff_sync（兩級 flip-flop）
       -> debounce（正式 200,000 cycles）
  -> air_input_mapper（三鍵組合與 3-frame ACTION grace）
  -> game_core（production controller + renderer）
  -> svo_enc（blanking、HSYNC、VSYNC）
  -> Verilator 的 rgb / pixel_valid
```

`button_conditioner` 沒有為了快而縮短成 3 cycles；虛擬板真的跑正式 200,000-cycle
參數。因此一次按鍵至少要穩定跨過這段時間，`debug_pressed` 才會改變。SDL 輸入是
pressed-high 只為了程式介面方便，進 wrapper 後立即反相，後半段與板上 active-low
電路相同。

#### 一張畫面為什麼不是只有 640×480 clocks

HDMI 640×480 的每一列、每一 frame 都包含螢幕看不到的 front porch、sync pulse 與
back porch。full-spec smoke 逐 clock 計數：

| 項目 | 算法 | 實測 |
|---|---:|---:|
| 完整 frame | 800 × 525 | 420,000 clocks |
| 可見 RGB | 640 × 480 | 307,200 clocks |
| HSYNC active | 96 × 525 | 50,400 clocks |
| VSYNC active | 2 × 800 | 1,600 clocks |

任何一個數字錯誤，常見結果是螢幕無法 lock、畫面偏移或偶爾撕裂；所以只檢查
307,200 個彩色 pixels 還不夠。

#### 48-frame smoke 做了什麼

headless driver 只透過三個按鍵 inputs，依序按：

1. LEFT。
2. RIGHT。
3. LEFT+ACTION，玩家往上。
4. RIGHT+ACTION，玩家往下。
5. ACTION。

正式 debounce 後三鍵 mask 必須是 `111`；玩家 X 必須走過 `280..304`，Y 必須走過
`336..360`，HP 不能歸零，最後 framebuffer 至少要有 8 種顏色。本版實測 14 種顏色。
完成後 SDL 把真正的 RTL framebuffer 放進 Tang Nano 4K 風格操作面板，輸出：

```text
art/rtl-preview/virtual-board-full-spec.png
```

板框、LED 與按鍵是模擬器介面；螢幕內不載入 `sim/assets/realistic/`，所以不能把 Browser
的 ImageGen 戰機誤稱成 FPGA 畫面。

#### 它仍然沒有模擬什麼

- 27 MHz oscillator 與 Gowin PLL 的類比 jitter／lock。
- 126 MHz OSER10 serializer。
- TMDS 差分輸出電壓、走線、線材與 EMI。
- HDMI 螢幕能否真正 lock。
- USB-JTAG、SRAM download 與 Flash。
- 機械按鍵在真實 PCB 上的彈跳波形與手感。

因此 full-spec 虛擬板比 Browser 與靜態 frame dump 更接近硬體，但仍然不能取代實體板。

## 17. 正式 Gowin build 與報告怎麼看

```sh
./scripts/build_gowin.sh
```

腳本設定 Gowin macOS 所需的 `DYLD_LIBRARY_PATH` 與 `DYLD_FRAMEWORK_PATH`，開啟
`hdmi_coin.gprj` 後執行 `run all`。它不會 upload。

### 17.1 不能只看「有 `.fs`」

請至少檢查：

| Gate | 本版結果 | 必要判斷 |
|---|---:|---|
| Logic | 3334 / 4608，73% | 未超過 |
| Register | 1291 / 3573，37% | 未超過 |
| CLS | 2006 / 2304，88%（Gowin report） | 低於 90% 建議值 |
| BSRAM | 0 / 10 | 未超過 |
| Pixel Fmax | 31.121 MHz | ≥ 25.2，且 ≥ 30 建議值 |
| Setup endpoints | 0 | 必須 0 |
| Hold endpoints | 0 | 必須 0 |
| TNS | 0.000 ns | 必須 0 |
| Recovery slack | +1.023 ns | 必須非負 |
| Removal slack | +0.948 ns | 必須非負 |

報告位置：

```text
impl/pnr/hdmi_coin.rpt.txt
impl/pnr/hdmi_coin.tr.html
impl/pnr/hdmi_coin.fs
```

不要只抄百分比；本版 `hdmi_coin.rpt.txt` 的 Logic 細項是 2735 LUT、599 ALU，CLS 顯示
88%。修改三鍵 counter 或 chord priority 後，即使 unit test 通過，仍要重新 P&R，因為
新增 register 與控制路徑可能改變 placement 和 Fmax。

## 18. 沒有板子時，這次模擬到哪裡

已驗證：

- input mapping 與 active-low conditioner。
- 所有主要 gameplay 規則。
- Browser 可操作版本。
- 完整 game core 與 top elaboration。
- 三張 640×480 RTL frame。
- full-spec Verilator 虛擬板：active-low 三鍵、正式 debounce、mapper、game、renderer、
  800×525 blanking／HS／VS 與 RTL framebuffer。
- official Gowin synthesis、placement、routing、timing、bitstream。
- 原板右側三鍵 CST profile：LEFT pin 13、RIGHT pin 17、ACTION pin 18。

尚未驗證：

- 實際 HDMI monitor lock。
- 三顆實體按鍵順序、bounce、chord 與 ACTION grace 手感。
- programmer／USB／供電。
- SRAM download 後的遊戲。
- 長時間運行與不同螢幕相容性。

所以目前標記是 `simulation-ready / board-pending`，不是 physical final。

## 19. 拿到板子後的最小安全流程

1. 先確認型號是 Tang Nano 4K 與 part number 相符。
2. 板子斷電時核對三鍵只接 pin 13／17／18 與 GND。
3. 用萬用表確認沒有把 3.3 V／5 V 接到 Bank 3 input。
4. 先跑三鍵 diagnostic bitstream，逐顆驗證 LEFT／RIGHT／ACTION，再測兩個垂直 chord。
5. 接 HDMI，確認螢幕能顯示 640×480。
6. 只用 SRAM download，斷電可恢復。
7. 驗收水平移動、上下 chord、垂直 chord 不誤射、locked fire、pickup、ACTION 射擊、
   傷害、PLAY 不誤 restart、OVER restart。
8. 記錄螢幕型號、板號、接線、日期、bitstream SHA-256。
9. 未經明確決定不要寫 Flash。

## 20. 初學者最安全的修改方式

### 20.1 想改速度

修改 `air_game_ctrl.v:9–12` parameters，並同步改 `sim/engine.js:14–23` constants，再跑：

```sh
./scripts/run_tests.sh
./scripts/render_rtl_frames.sh
./scripts/build_gowin.sh
```

### 20.2 想改敵人數量

同時修改 `game_core.v:28–30` 與 Browser constants。增加 slot 會增加：

- state registers。
- renderer parallel comparisons。
- collision scan時間。
- packed bus 寬度。

一定重新看 Logic、CLS 與 Fmax。

### 20.3 想換圖片

FPGA 圖形仍是程序式；Browser 已經使用生成 sprites。要更換 Browser 圖片：

1. 新生成原圖放 `art/source/imagegen/`，不要覆寫唯一來源。
2. 去背高解析檔放 `art/generated/imagegen/`。
3. runtime PNG／WebP 放 `sim/assets/realistic/`，同步修改 `ASSET_PATHS`。
4. 更新 `art/IMAGEGEN_ASSETS.md` 與 `tests/simulator_app_smoke.cjs`。
5. 跑 `./scripts/run_tests.sh`，再人工檢查 desktop／mobile。

若要把同一批圖片加入 FPGA：

1. 原圖放 `art/source/`。
2. converter 放 `fpga/tools/` 或專案 `tools/`。
3. runtime `.mem` 放 `src/assets/`。
4. index 0 固定透明。
5. 記錄 frame order、尺寸、palette。
6. 同步 ROM 有一拍 latency；同步延遲座標、hit、`tvalid/tuser`。
7. 重新跑 RTL frame、P&R、BSRAM、timing。

不要直接手改 `.mem`，也不要把唯一高品質原圖覆蓋成縮小版本。

### 20.4 想加新技能

先回答：

- 哪個 state 可取得／啟動？
- 永久還是有 timer？
- restart 是否清除？
- 和受傷、pickup、kill 同拍時優先序？
- Browser 與 RTL 是否同步？
- 至少有哪些啟動、到期、reset、衝突 tests？
- Logic、CLS、BSRAM、Fmax 成本？

先改 controller state 與 tests，再改 renderer；不要先畫一個圖示就宣稱技能完成。
