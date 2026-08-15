# 從官方吃金幣專案到 BIT NUT RUSH

## 給第一次接觸 FPGA、Verilog 與 HDMI 遊戲的完整教學

專題 ID：`T3-G01-A`  
官方基底：`tsic-proj2-coin-original`  
官方 commit：`432e9ace9683961aff70fc0005bb98091c9a4419`  
教學版本日期：2026-07-27

---

## 0. 最重要的現況說明

這份教學先分清楚「官方原始專案」和「真正新增的 T3-A 實作」。目前狀態是
**hardware-smoke-pass / buttons+cold-boot pending**：

- Browser gameplay、deterministic smoke、desktop/mobile 畫面都完成。
- T3-A Verilog state、video、三鍵 chord、連跳／二段跳、同步 sprite ROM 與
  HDMI top 都已實作。
- runner-world extension 已加入兩／三枚一組的密集掉落、路面可吃物、
  低／高／空中障礙、低／高平台、窄／寬鴻溝、平台落地與掉坑重生。
- 寫實松鼠、13 種物件和 4 種障礙已由保留的 chroma source，轉成透明
  normalized PNG、Browser atlas 與 FPGA 4bpp `.mem`。
- Icarus unit/full-video tests 已加入短按 pending、二段跳、拒絕三跳、
  sprite ROM 和 overlay pipeline；RTL frame 也新增一段跳／二段跳場景。
- Verilator + SDL 同時保留快速互動版與 full-spec pixel-domain 版；後者會跑
  正式 reset、三路同步、約 4 ms debounce、完整 800×525 timing 與同一份
  production video core。
- 最新 runner-world 已通過 asset、Browser、unit/full-video、13 場景 RTL
  frame、fast/full-spec Verilator 與正式 Gowin P&R：Logic 81%、CLS 89%、
  BSRAM 4/10、Pixel Fmax 33.985 MHz、setup/hold violations 0/0。
- 2026-07-27 實體 Tang Nano 4K 已辨識為 `GW1NSR-4C`／JTAG ID
  `0x100981b`；同一 production `.fs` 經 official run 2 寫入 SRAM 100%，
  並經 run 6 完成 embedded Flash Erase／Program／Verify 100%。
- USB Video 已擷取 640×480 實體 HDMI TITLE，且與 RTL reference 目視一致。
  實體 BTN1–BTN3／chord、真正斷電冷開機 persistence 與長時間 HDMI 尚未
  驗證，所以仍不能標成 `hardware-ready` 或 `final`。

最重要的檔案策略是：**官方基底不直接改，新的 production source 放進
`fpga/`。**

| 區域 | 實際狀態 |
|---|---|
| `src/` 內所有 Verilog、`.mem`、CST、SDC | 完全未改，保留官方逐檔對照 |
| `hdmi_coin.gprj` | 完全未改 |
| `windows/original-baseline/` | 官方 `.vscode`、Gowin project 與 patch runner 的 byte-exact archive |
| 根目錄 `.vscode/` | 依使用者要求改為可攜的 current T3-A build／SRAM／Flash／獨立 monitor workflow |
| `README.md` | 改成 T3-A 專案入口 |
| `fpga/` | 新增 T3-A production RTL、platform、tests、CST/SDC |
| `sim/` | 新增 Browser semantic mirror |
| `rtl-sim/` | 新增 fast 與 full-spec pixel-domain 的 Tang Nano 4K 風格三鍵 RTL 虛擬板 |

`diff -qr tsic-proj2-coin-original/src src` 沒有輸出，證明不是把參考專案
覆蓋成新的「原始碼」。Gowin build 明確只加入 `fpga/platform` 和 `fpga/src`。

### 最終新增的主要 project files

```text
README.md                         執行入口與目前狀態
GAME_DESIGN.md                    玩法、技能、優先序與主視覺策略
ARCHITECTURE.md                   真正硬體資料流
OPTIMIZATION_LOG.md               四輪 P&R 取捨
INTEGRATION_NOTES.md              lineage、參考來源、source/bitstream hash
VERIFICATION.md                   完整測試證據與上板缺口
BEGINNER_FPGA_TUTORIAL.md         本教學
README-WINDOWS.md                 Windows 搬移、Gowin、Run Task 與除錯
RUN_WINDOWS.cmd                   不開 VS Code 的 current build/SRAM 入口
FLASH_WINDOWS.cmd                 明確確認後的 persistent Flash 入口
CHECK_WINDOWS.cmd                 Windows 環境與 package 自我檢查
prebuilt/bit_nut.fs              實板 smoke 通過的三鍵 production image
windows/original-baseline/       官方 Windows workflow 原檔與 SHA-256

sim/index.html                    Browser 結構與三鍵
sim/style.css                     responsive arcade UI
sim/model.js                      可由 Node 測試的規則模型
sim/game.js                       Canvas renderer、鍵盤／觸控與聲音
tests/simulator_smoke.cjs         deterministic Browser 規則測試

fpga/src/top.v                    T3-A production top
fpga/src/top_5btn.v               保留的五鍵 reference top
fpga/src/bit_nut.cst              三鍵與 HDMI production pin profile
fpga/src/bit_nut_5btn.cst         保留的五鍵 reference profile
fpga/src/bit_nut.sdc              27 MHz timing constraint
fpga/src/game/bit_nut_defs.vh     constants / item IDs / dimensions
fpga/src/game/bit_nut_three_button_adapter.v
fpga/src/game/bit_nut_input_mapper.v
fpga/src/game/bit_nut_state.v     完整遊戲 state 與逐 slot datapath
fpga/src/assets/bit_nut_squirrel_8x32_4bpp.mem
fpga/src/assets/bit_nut_items_16x16_4bpp.mem
fpga/src/assets/bit_nut_obstacles_4x32_4bpp.mem
fpga/src/video/bit_nut_video_timing_640x480.v
fpga/src/video/bit_nut_hud_bcd.v
fpga/src/video/bit_nut_index_rom.v
fpga/src/video/bit_nut_renderer.v
fpga/src/video/bit_nut_sprite_overlay.v
fpga/src/video/bit_nut_palette.v
fpga/src/video/bit_nut_video_core.v
fpga/platform/                    自含 reset、debounce、PLL、TMDS
fpga/tests/                       input/state/sprite/video/frame testbenches
fpga/tests/world_gameplay_tb.v    雨陣、路面物、障礙、平台與鴻溝 RTL 契約
fpga/tools/build_sprite_atlases.py

rtl-sim/bit_nut_fast_sim_top.v    production RTL 的快速 raster wrapper
rtl-sim/bit_nut_full_spec_sim_top.v
                                   正式 reset/input/timing 的 pixel-domain wrapper
rtl-sim/bit_nut_sdl.cpp           FPGA 板面、三鍵、chord LEDs、headless smoke
build-rtl-play.sh                 Verilator build
run-rtl-play.sh                   虛擬板入口
build-rtl-play-full-spec.sh       full-spec Verilator build
run-rtl-play-full-spec.sh         full-spec 虛擬板入口
build-fpga.sh                     官方 Gowin build + report gates
fpga/tools/report_summary.py      資源與 timing 自動檢查
Makefile                          初學者統一命令入口

art/source/                       主視覺與綠／洋紅 chroma 生圖原檔
art/generated/                    去背 RGBA、固定順序 atlas、metadata、preview
sim/assets/                       Browser 背景與同源透明 sprite atlases
art/rtl-preview/                  RTL PNG 與 contact sheet
```

### cohort 導覽層新增的檔案

這些檔案在 active project 外面，用來保存原始繳交與建立入口：

```text
cohorts/t3/README.md
cohorts/t3/group-01/README.md
cohorts/t3/group-01/a/README.md
cohorts/t3/group-01/a/SHA256SUMS
cohorts/t3/group-01/a/project
cohorts/t3/group-01/a/submission/brief-2026-07-27.md
cohorts/t3/group-01/a/release/.gitkeep
```

`project` 是 symbolic link，指向唯一的 working project：

```text
tsic-game-t3-g01-a-bit-nut-rush
```

這樣不會同時出現兩份內容不同、卻都自稱最新版的程式。

---

## 1. 這份教學會學到什麼

讀完後，初學者應該能回答：

1. FPGA 和一般電腦程式有什麼不同？
2. Verilog 的 `wire`、`reg`、組合邏輯、循序邏輯是什麼？
3. 為什麼遊戲只在 60 Hz 更新，畫面卻用 25.2 MHz 畫？
4. 按鍵為什麼需要 synchronizer 和 debounce？
5. 為什麼不能把 640×480 圖片整張塞進 FPGA？
6. `.png`、`.mem`、ROM、BSRAM 之間是什麼關係？
7. 為什麼 ROM 輸出晚一拍，其他訊號也要一起 delay？
8. 隨機掉落如何用 LFSR 做成可重現的偽亂數？
9. `.cst`、`.sdc`、synthesis、P&R、timing report 分別做什麼？
10. T3-A 實際新增了哪些檔案、官方檔案哪些完全沒動？
11. 如何證明 Browser、RTL frame 和實體板行為一致？
12. 為什麼短到落在兩個 60 Hz frame 之間的 BTN3 按壓仍不能漏掉？
13. `jump_stage=0/1/2/3` 如何實作連跳、二段跳、拒絕三跳與飛行鎖？
14. 寫實 chroma 生圖如何變成透明 RGBA、共享 16 色、4bpp ROM 與 HDMI pixel？
15. 如何讓 8 個 slots 同時支援天空雨陣和道路可吃物，而不複製一套硬體？
16. 平台為什麼要做 swept landing，鴻溝為什麼要用 signed Q4 判斷？
17. 地形、障礙和掉落生成器同拍到期時，硬體優先序怎麼定？
18. 為什麼程序式平台／鴻溝不增加圖片 BSRAM，卻仍須重跑 P&R？

---

## 2. FPGA 不是「跑程式」，而是在「接電路」

### 2.1 一般軟體的思考方式

JavaScript、Python 或 C 通常由 CPU 依序執行：

```text
讀按鍵
-> 更新角色
-> 更新物件
-> 碰撞
-> 計分
-> 畫畫面
```

一段 `for` 迴圈通常代表 CPU 重複執行同一份指令。

### 2.2 FPGA 的思考方式

Verilog 描述的是硬體：

- `reg` 常會被合成成 flip-flop，也就是能記住一個 clock 到下一個 clock 的狀態。
- 加法、比較、mux 可能變成 LUT、carry chain 或其他邏輯。
- ROM 可能變成 BSRAM，也可能因寫法或大小被合成成大量 LUT。
- 兩個互不相依的 module 會同時工作，不會排隊等前一個「執行完」。

特別注意：

```verilog
for (i = 0; i < 8; i = i + 1)
    if (condition[i])
        result = result + value[i];
```

在軟體裡可能是同一顆 CPU 跑八次；在組合 RTL 裡，綜合器可能展開成八組比較
與一棵加法樹。程式看起來只有幾行，硬體卻可能很大、很慢。

這也是 Coinfall 後來把物件改成「每個 clock 掃一個 slot」的原因：用時間換
硬體面積與 timing。

### 2.3 Clock 是所有狀態共同前進的節拍

典型循序邏輯：

```verilog
always @(posedge clk) begin
    if (!resetn)
        score <= 0;
    else if (collect_coin)
        score <= score + 1;
end
```

意思不是 CPU 進入這個 block，而是：

- 每次 `clk` 上升緣，flip-flop 同時檢查輸入。
- reset 時把 score 寫成 0。
- 收到 coin 事件時，把下一拍的 score 寫成舊 score + 1。

循序邏輯應使用 nonblocking assignment：`<=`。

組合邏輯常用：

```verilog
always @(*) begin
    next_score = score;
    if (collect_coin)
        next_score = score + 1;
end
```

組合 block 常使用 blocking assignment：`=`，而且要先給所有輸出預設值，
否則可能推導出不預期的 latch。

### 2.4 同一個「跳躍與畫 sprite」，軟體逐行和硬體平行到底差在哪裡

Browser 每 1/60 秒呼叫一次 `M.step(game, input)`。JavaScript 大致依序：

```text
讀 pending/held
-> 算 edge
-> 更新 timer
-> updatePlayer
-> updateObstacle
-> for...of 更新 8 個 items
-> render 時依序 draw background/items/squirrel/HUD
```

同一個 JavaScript thread 一次主要執行一段程式。`ctx.drawImage` 先畫障礙，
下一行再畫松鼠，後畫的自然蓋住前面。

FPGA 沒有一顆 CPU 逐行跑以上流程：

- `top.v` 的按鍵 synchronizer、game state、video timing 和 TMDS 同時存在。
- `jump_pending` capture block 每個 pixel clock 都工作；gameplay block 只有
  `frame_tick` 才 commit 一次物理。
- renderer 每個 pixel 都在算 scene color 與三種 ROM address。
- 松鼠、道具、障礙是三個獨立 pROM，可以在同一個 clock 各讀一個 address。
- overlay priority 是 mux，不是 CPU 先後呼叫三次 `drawImage`。
- 三個 slot descriptor 比較若寫成三組條件，就是三套平行比較器；不會自動
  變成同一顆比較器跑三次。

對照表：

| 需求 | JavaScript 軟體 | Production RTL |
|---|---|---|
| 短 BTN3 | event listener 把字串放進 `pending Set` | `jump_sampled` + `jump_pending` flip-flops 在 25.2 MHz 捕捉 |
| 60 Hz 跳躍 | 呼叫一次 `updatePlayer` | `frame_tick` enable 一組 Q4 registers |
| 更新 8 slots | `for...of` 依序跑 | `scan_index` 用 16 個 pixel clocks 重用一份 datapath |
| 選跳躍圖 | `squirrelFrame()` 回傳整數 | `jump_stage/player_falling` 驅動 combinational frame mux |
| 讀 PNG | Canvas/browser decoder | `$readmemh` 初始化同步 4-bit pROM |
| 透明 | PNG alpha blending | `sprite_pixel != 0` 選擇 mux 上層 |
| 畫面 priority | `drawImage` 呼叫順序 | registered hit metadata + combinational priority mux |
| RGB | CSS/Canvas 24/32-bit color | renderer 只送 4-bit index，最後 palette 擴成 RGB888 |

另一個關鍵差異是 nonblocking assignment 讀到的是「clock edge 前的舊值」。
第一跳同拍雖然寫了 `on_surface <= 0`，後面條件仍看見舊的 `on_surface=1`。
本專案用 `jump_started_work` 明確描述同拍是否剛起跳，而不是期待 Verilog
像 JavaScript 一樣改完一行、下一行立刻看到新 register 值。

因此，Browser mirror 要刻意模仿 RTL 的同拍順序；看起來相同不代表天然相同。
`state_gameplay_tb.v` 的精確速度 assertion（正常 `-70`、反轉 `+70`）就是用來
抓這類一拍差異。

---

## 3. 從板子到螢幕的整體資料流

```mermaid
flowchart LR
    OSC["板上 27 MHz clock"] --> PLL["PLL / CLKDIV"]
    PLL --> PIX["25.2 MHz pixel clock"]
    PLL --> FAST["126 MHz serializer clock"]
    BTN["實體 active-low 按鍵"] --> SYNC["2-FF synchronizer"]
    SYNC --> DB["debounce"]
    DB --> CHORD["three-button chord adapter"]
    CHORD --> PEND["BTN3 pixel-clock pending capture"]
    PEND --> GAME["game state / 60 Hz jump_stage"]
    GAME --> BG["background layer"]
    BG --> ADDR["sprite hit / address"]
    MEM["4bpp squirrel/item/obstacle pROM"] --> OBJ["registered transparent overlay"]
    ADDR --> OBJ
    OBJ --> UI["procedural HUD / modal priority"]
    UI --> PAL["4-bit palette → RGB888"]
    PAL --> ENC["video timing + TMDS encode"]
    ENC --> SER["OSER10 serializer"]
    FAST --> SER
    SER --> HDMI["HDMI differential outputs"]
```

原始專案主要串接位置：

| 功能 | 原始檔案 | 基底行號 |
|---|---|---:|
| 最上層 I/O | `src/top.v` | 1–13 |
| PLL / clock divider | `src/top.v` | 31–41 |
| reset synchronizer | `src/top.v` | 43–47 |
| 按鍵同步與 debounce | `src/top.v` | 49–103 |
| 遊戲 core | `src/top.v` | 105–120 |
| HDMI core | `src/top.v` | 122–140 |
| 遊戲與 render layers 串接 | `src/game/game_core.v` | 70–198 |

行號是以官方 commit `432e9ace...` 為準。日後程式增加時行號會移動，所以也要
認 module name 和 block 上方註解，不能只背數字。

---

## 4. 先認識原始專案每個檔案

### 4.1 `src/top.v`：板級接線總管

`top` 是 Gowin 專案的最上層 module。它負責：

- 接收板上 27 MHz `clk`。
- 接收 `resetn` 和四顆按鍵。
- 產生 pixel clock 與 5x serializer clock。
- 把非同步按鍵送進 synchronizer 和 debounce。
- 把整理後的按鍵送給遊戲。
- 把遊戲 pixel stream 送給 HDMI。

初學者常犯的錯，是把所有玩法都塞進 `top.v`。正確做法是讓 `top.v` 只負責
「板子怎麼接」，玩法放進 game state module。

### 4.2 `src/game/game_core.v`：把遊戲與畫面層串起來

重要區段：

- 28–32：物件數量和欄位位寬。
- 49–65：角色、物件、分數、技能等 module 間訊號。
- 68：用畫面第一個 pixel 的 successful handshake 產生 `frame_tick`。
- 70–106：實例化 `game_ctrl`。
- 108–119：背景層。
- 121–150：物件與角色層。
- 152–177：HUD。
- 179–198：結算畫面。

畫面不是先存成一張完整圖片，再一次輸出。它是一條 pixel stream：

```text
background pixel
-> 若這格有物件則蓋物件
-> 若這格有角色則蓋角色
-> 若這格有 HUD 則蓋 HUD
-> 若 game over 則蓋結算面板
```

這種方式稱為 streaming renderer。

### 4.3 `src/game/game_ctrl.v`：原始遊戲規則

重要區段：

| 基底行號 | 內容 |
|---:|---|
| 5–20 | 可調參數：物件數、速度、生成間隔、時間、技能 |
| 51–60 | PLAY/OVER state 與七種掉落物 type |
| 66–76 | 物件 arrays、計數器與 FSM registers |
| 78–93 | 按鍵 edge、生成條件、frame/sec tick |
| 97–111 | 單一技能 slot |
| 113–143 | 亂數 spawn queue 與 postprocess |
| 145–176 | 角色和掉落物 AABB 碰撞 |
| 182–221 | 加分、扣分、加時間、charge |
| 228–240 | binary 轉 BCD |
| 244–260 | 把 arrays pack 成 renderer buses |
| 264–398 | reset、restart、移動、掉落、移除、生成、倒數 |

這個檔案是官方接金幣玩法的核心，但 T3-A 不應直接把十幾個技能全部擠進這個
399 行 module。比較安全的做法是新增 `bit_nut_state.v`，保留此檔作基底對照。

### 4.4 `src/game/skill_slot.v`：單一技能生命週期

它做四件事：

1. 偵測技能鍵 rising edge。
2. 確認 charge 足夠。
3. 啟動 timer。
4. 每秒減 timer。

這個 module 適合「一次只套一個官方 skill patch」。T3-A 有 shield、flight、
magnet、clone、ghost、2x 等多個效果，不能把多份 patch 直接疊起來。應該建立
共同 state、timer 與同拍優先序。

### 4.5 `src/game/spawn_queue.v`：偽亂數候選物件

重要區段：

- 20–26：七種物件 type。
- 28–38：從兩個 LFSR 拿位置、機率與 packed spawn data。
- 40–48：以 0–99 範圍切出生成比例。
- 50–66：兩個不同 seed 的 LFSR。
- 68–81：FIFO 暫存候選物件。

LFSR 是 deterministic pseudo-random：

- 同一 seed、同一 enable 時序，結果永遠一樣。
- 很適合 FPGA，因為主要是 shift 與 XOR。
- 它不是密碼學亂數。
- 測試可以固定 seed，重現同一場遊戲。

### 4.6 `src/game/spawn_postprocess.v`：生成後的小修改點

官方基底第 20–23 行只是 pass-through。官方單技能 patch 可在這裡改 type 或位置。

T3-A 不應在這裡完成所有風險邏輯。它可以做：

- 高風險時調整候選 type。
- 鏡像狀態下改 spawn side。
- reward-only 飛行階段把危險物 remap 成正向物品。

真正的 timer、HP、碰撞與計分仍應由 state module 管理。

### 4.7 `src/overlay/bg_layer.v`：背景 ROM

原始背景：

- source 是 `80×50` RGB565。
- 第 31–37 行把每個 source pixel 放大 8 倍。
- 顯示成 640×400 區域。
- 第 84–93 行用同步 ROM 讀 `background.mem`。

同步 ROM 的輸出晚一個 clock，因此第 53–81 行同時 pipeline：

- `valid`
- `tuser`
- 是否在背景 band

如果只 delay 顏色、沒有 delay 座標或 `tuser`，第一個 pixel、圖案邊界和同步
訊號就會錯位。

### 4.8 `src/overlay/obj_layer.v`：角色與掉落物

重要區段：

| 基底行號 | 內容 |
|---:|---|
| 41–46 | sprite / atlas address width |
| 58–60 | stream handshake 與當前 pixel 座標 |
| 72–76 | lane + x offset 轉畫面 x |
| 78–107 | 每個 pixel 掃描所有物件 |
| 109–115 | 16×16 物件放大為 32×32，組 atlas address |
| 117–128 | 角色 hit、鏡像與 walk frame |
| 134–145 | RGB323 轉 BGR888 |
| 147–160 | transparent pixel 與 layer priority |
| 162–180 | 對齊同步 ROM latency |
| 202–235 | 物件 atlas、普通角色、技能角色 ROM |

`for (obj_i = 0; obj_i < MAX_OBJ; ...)` 位於 combinational block。這表示 renderer
可能在每一個 pixel 同時建立多組物件比較。物件和效果增加後，這條路徑很容易
變大。T3-A 應參考 Coinfall 的 blanking scan descriptor，而不是把 slot 數無限
加大。

### 4.9 `src/overlay/ui_layer.v`：分數、時間與技能 HUD

重要區段：

- 34–65：座標、尺寸與色彩。
- 75–90：拆 BCD digits。
- 92–152：找出 pixel 落在哪個數字或 charge bar。
- 167–230：決定 glyph、數字、source x/y。
- 232–244：讀同步 font ROM。
- 255–310：一拍 pipeline，讓背景、metadata 和 font row 對齊。

T3-A 將來要在這裡或新的 `bit_nut_renderer.v` 顯示：

- HP hearts。
- risk bar。
- score。
- combo / 2x。
- shield、flight、magnet 等狀態 icon 或 timer。

不要一口氣畫大量文字 case tree。固定文案適合預先轉成 message-row ROM。

### 4.10 `src/overlay/res_overlay.v`：結算面板

原始內容包含：

- `TIME UP`
- `SCORE`
- `BEST`

第 95–130 行把字串位置映射成 glyph index；257–266 行讀 font ROM；268–317
行做一拍 pipeline。

T3-A 應改成 TITLE / RESULT 狀態，而不是 reset 後直接進 PLAY。固定英文可以用：

```text
BIT NUT RUSH
PRESS START
RISK MAX
GAME OVER
```

大量固定字串應放 message ROM，不要持續擴充大型 combinational case。

### 4.11 `src/common/`：可重用基礎電路

| 檔案 | 功能 | 初學者重點 |
|---|---|---|
| `reset_sync.v` | reset 同步釋放 | 每個 clock domain 都要自己的 reset release |
| `ff_sync.v` | 兩級 flip-flop 同步器 | 降低非同步按鍵造成 metastability 的風險 |
| `debounce.v` | 按鍵去彈跳 | 輸入是 active-low，內部用 `~in` |
| `rom.v` | `$readmemh` 同步 ROM | `data <= mem[addr]`，輸出晚一拍 |
| `lfsr32.v` | 偽亂數 | shift + XOR，seed 不可為不當鎖死值 |
| `fifo.v` | 小型先進先出 | 同時讀寫時 count 不變 |
| `bin2bcd.v` | binary 轉三位 BCD | combinational double-dabble 可能形成長路徑 |

原始 `bin2bcd.v` 對小設計容易理解，但 T3-A 加入更多邏輯後，建議使用共享、
循序的 BCD converter，避免把多個 combinational converter 放在 pixel timing
路徑附近。

### 4.12 `src/hdmi/`：影像編碼與輸出

初學者通常不需要先修改這裡。

`svo_hdmi.v` 主要工作：

- 接收 24-bit pixel stream。
- 產生 video timing。
- 每個 color channel 轉成 10-bit TMDS symbol。
- 使用 `OSER10` 把 10-bit symbol 高速 serialise。
- 使用 `ELVDS_OBUF` 輸出 HDMI differential pairs。

640×480@60 的標準 total timing 是：

```text
800 total pixels/line × 525 total lines/frame × 60 frames/s
= 25,200,000 pixel clocks/s
= 25.2 MHz
```

TMDS 每個 pixel 需要送 10 bits。Gowin `OSER10` 使用 DDR，因此 fast clock 是
pixel clock 的 5 倍：

```text
25.2 MHz × 5 = 126 MHz
```

這裡存在至少兩個 clock domains：

- 25.2 MHz pixel domain。
- 126 MHz serializer domain。

**reset 必須在每個 domain 各自同步釋放。**不能只把 pixel-domain reset 直接
拿去驅動 fast-domain 的 OSER10 reset，否則可能有 recovery/removal timing
問題。T3-A 正式平台應參考已驗證的 World IC Cup platform/reset 實作並記錄
lineage，不應由初學者憑感覺修改 serializer。

### 4.13 `src/hdmi_coin.cst`：實體 pin 對應

CST 告訴 P&R：

- 哪個 top-level port 接哪顆 FPGA pin。
- I/O voltage、pull-up、drive strength 等。

目前基底：

```text
clk       pin 45
resetn    pin 14
btn_start pin 15
btn_left  pin 13
btn_right pin 17
btn_skill pin 18
```

按鍵設 `PULL_MODE=UP`，所以沒按時是 1，按下接地後是 0，也就是 active-low。

不要猜 pin，不要把麵包板欄位號當 FPGA pin。上表是「官方基底」四鍵，
不是 T3-A production。T3-A 三鍵 production 使用 `fpga/src/bit_nut.cst`
的 pin 19／16／13；保留的五鍵 reference 才另外依工作區
[TANG_NANO_4K_5BUTTON_SPEC.md](../TANG_NANO_4K_5BUTTON_SPEC.md)。

### 4.14 `src/hdmi_coin.sdc`：timing 要求

目前第 6 行：

```tcl
create_clock -name clk_osc -period 37.037 [get_ports {clk}]
```

`37.037 ns` 對應約 27 MHz。SDC 不是「讓 clock 變快」，而是告訴 timing analyzer
這個電路必須在多長時間內把資料從一組 register 傳到下一組 register。

PLL 產生的 clock、generated clock、跨 domain path、reset recovery/removal 都要在正式
report 中確認有被正確分析，不能只看 synthesis 成功。

### 4.15 `hdmi_coin.gprj`：Gowin 專案檔

它記錄：

- device：`GW1NSR-LV4CQN48PC6/I5`
- 所有 Verilog / header。
- CST。
- SDC。

新增 `bit_nut_state.v` 或 renderer 後，如果沒有加進 `FileList`，Gowin 可能根本
沒有編譯那個檔案。程式存在資料夾不代表已進 build。

### 4.16 `.vscode/`：Windows 工具

官方版本逐位元保存在 `windows/original-baseline/.vscode/`；根目錄 active
`.vscode/` 則改接目前 T3-A。重要入口是：

- `.vscode/tasks.json`：保留預設 task 名稱 `run`，並保留獨立 `monitor`。
- `.vscode/run.ps1`：呼叫 current T3-A build，再用 Programmer `run 2`
  寫揮發性 SRAM；完成後停止，不自動開 Camera。
- `.vscode/monitor.ps1`：只開 Windows Camera App，需由使用者在 `run`
  成功後另外執行。
- `.vscode/build-bit-nut.ps1`：建立 disposable project，只加入
  `fpga/platform`、`fpga/src`、三鍵 CST 與 SDC；device 固定為
  `GW1NSR-LV4CQN48PC6/I5`、version `NA`。
- `.vscode/flash.ps1`：是另一個需文字確認的永久寫入入口，不會被 `run`
  自動觸發。

所以 VS Code 的 `run` **不是純編譯**；它會改寫板子目前的 SRAM。板子被
其他人使用時不可直接執行。先用 `build current T3-A` 做純 build、解析
report，再取得共享板使用權；未明確要求不可寫 Flash。

`.vscode/png2mem.ps1`：

- 背景轉 RGB565。
- 角色與物件轉 RGB323。
- alpha=0 才是透明。
- 不透明純黑若量化成 `0x00`，會被改成 `0x01`，避免誤當透明。
- 物件依 type 順序合併成 atlas。

原 script 使用 high-quality bicubic fit。正式 pixel-art 流程應改用獨立 converter
與 nearest-neighbor，並加入 `--check` 或 expected-output comparison；不要直接
改寫原 Windows script，除非課程交付政策明確允許。

---

## 5. 初學者必懂的硬體觀念

### 5.1 訊號寬度不是裝飾

640 個 x 座標需要：

```text
2^9 = 512，不夠
2^10 = 1024，足夠
```

所以基底 x 座標使用 `[9:0]`。

分數 0–999 也需要 10 bits，因為 999 小於 1024。

如果要顯示 0–999999，需要至少 20 bits：

```text
2^19 = 524288，不夠
2^20 = 1048576，足夠
```

位寬太小會 overflow；位寬過大會浪費 registers、比較器與 routing。

### 5.2 Signed 與 unsigned

速度可能向上或向下，因此要 signed：

```verilog
reg signed [8:0] player_vy_q4;
```

座標通常不希望變負數，可以保持 unsigned，但更新前要先用較寬 signed temporary
計算並 clamp。

不要直接混合 signed/unsigned 後相信工具會「自動懂」。明確使用 `$signed(...)`
與足夠的 extra bit。

### 5.3 Q4 fixed-point

跑酷的重力需要比整數 pixel 更細。Q4 表示低 4 bits 是小數：

```text
1 pixel = 16 units
0.5 pixel = 8 units
player_y = player_y_q4 >> 4
```

目前 T3-A source 實際使用 13-bit signed position 和 11-bit signed velocity；
下面縮短成教學版：

```verilog
reg signed [12:0] player_y_q4;
reg signed [10:0] player_vy_q4;

always @(posedge clk) begin
    if (!resetn) begin
        player_y_q4  <= GROUND_Y_Q4;
        player_vy_q4 <= 0;
    end else if (frame_tick && state == S_PLAY) begin
        player_y_q4  <= player_y_q4 + player_vy_q4;
        player_vy_q4 <= player_vy_q4 + GRAVITY_Q4;
    end
end
```

production `bit_nut_state.v` 另外補齊：

- landing clamp。
- ceiling clamp。
- jump edge。
- inversion。
- flight。
- signed temporary。
- 同拍優先序。

### 5.4 60 Hz gameplay 與 25.2 MHz pixels

25.2 MHz 用來準時送 pixel。若每個 pixel clock 都更新角色：

```text
角色每秒更新 25,200,000 次
```

完全不是玩家想要的速度。

基底第 `game_core.v:68` 用每 frame 第一個 accepted pixel 產生 `frame_tick`，
game state 只在這個 pulse 更新，大約每秒 60 次。

長達一秒的技能 timer，應使用 60 個 frame ticks，或先做每秒 tick；不要用
25-bit pixel-clock counter 到處計時。

### 5.5 按鍵同步與 metastability

人按按鍵的時間不會對齊 FPGA clock。若輸入剛好在 flip-flop sampling 邊緣改變，
可能進入 metastable 狀態。

`ff_sync.v` 使用兩級 flip-flop：

```text
外部按鍵 -> 第 1 級 -> 第 2 級 -> 內部邏輯
```

它不能讓物理世界完全沒有 metastability，但大幅降低錯誤傳入內部邏輯的機率。

機械按鍵還會在幾毫秒內 0/1 抖動，所以同步後仍要 debounce。

### 5.6 Level 與 edge

左右移動適合 level：

```text
按住多久，移動多久
```

跳躍或開始適合 rising edge：

```verilog
wire jump_rise = btn_jump && !btn_jump_q;
```

否則按住一顆鍵可能每 frame 都重新跳一次。

極短按鍵若沒有跨過 frame tick，還需要 pending-event latch，把 edge 保存到下一個
game step。

### 5.6.1 只有三顆按鍵時，怎麼做左、右、跳、存幣和暫停

這一版真正的 production 控制不是把 BTN4、BTN5 藏起來，而是新增一個可測試的
硬體轉接層：

```text
三個 physical levels
BTN1  BTN2  BTN3
  |     |     |
  +-- bit_nut_three_button_adapter --+
                                      |
五個 semantic signals                v
left  right  jump  bank  menu -> bit_nut_state
```

實際操作契約：

| 按法 | 結果 |
|---|---|
| BTN1 | 左移 |
| BTN2 | 右移 |
| BTN3 | 跳、開始、暫停後繼續 |
| BTN1+BTN2 同按 3–44 個 frames，然後放開 | 送出一次 `bank` |
| BTN1+BTN2 同按到第 45 個 frame | 送出一次 `menu`，也就是暫停 |
| 飛行時 BTN3 按住／放開 | 上升／自然下降 |

45 frames 的換算是：

```text
45 / 60 Hz = 0.75 秒
```

為什麼不用 25.2 MHz pixel clock 直接數 18,900,000 下？因為那會需要更寬的
counter，而且 PAUSE、frame rate 和玩家感受到的秒數較難維持同一語意。使用
6-bit `chord_frames` 就能數到 63，足以涵蓋 45-frame 門檻。

#### chord 的四個內部狀態觀念

它不是軟體 `sleep(750)`，而是四組 registers：

| Register | 作用 |
|---|---|
| `chord_active` | 曾經同時按下 BTN1+BTN2，方向由 chord 接管 |
| `chord_frames[5:0]` | 已持續幾個 60 Hz frames |
| `long_fired` | 長按 pause 已送過，繼續按住不可重送 |
| `break_seen` | 已處理第一次放開，避免只放一鍵時重複 bank |

短按事件在「離開兩鍵同按狀態」時出現；長按事件在第 45 frame 出現。
`chord_active` 要等兩鍵都放開才清除，所以如果玩家先放 BTN2、BTN1 晚一點才放，
BTN1 不會在中間漏出一個 LEFT movement。

#### 哪些檔案、哪一段真的改了

| 檔案與目前區段 | 改動 |
|---|---|
| `fpga/src/top.v:3–12` | production top-level I/O 只保留 `btn_1..btn_3` |
| `fpga/src/top.v:41–60` | 三鍵各過 2-FF synchronizer；`debounce5` 的另外兩路固定為 `1` |
| `fpga/src/top.v:62–84` | instantiate `bit_nut_three_button_adapter` |
| `fpga/src/top.v:90–108` | 將五個 semantic signals 接進 production video/game core |
| `fpga/src/game/bit_nut_three_button_adapter.v:15–58` | 參數、方向鎖、短／長事件的 combinational outputs |
| `fpga/src/game/bit_nut_three_button_adapter.v:60–92` | reset、60 Hz counter、只觸發一次與重新 armed 的 sequential state |
| `fpga/src/game/bit_nut_state.v:84–111` | `bank/menu` frame edge；BTN3 pixel-clock pending 與 hold ownership |
| `fpga/src/game/bit_nut_state.v:340–407` | BTN3 start/restart、PAUSE-only resume、OVER 清 jump state |
| `fpga/src/game/bit_nut_state.v:430–441` | `bank_edge` 把 unsafe 分數移入 safe 並清 risk |
| `fpga/src/game/bit_nut_state.v:459–542` | flight/invert priority、stage 0/1/2/3、連跳／二段跳、landing |
| `fpga/src/game/bit_nut_state.v:597–649` | FLIGHT/INVERT pickup 如何設定或保留 jump stage |
| `fpga/tests/three_button_adapter_tb.v` | 太短拒絕、短 chord、長 chord、方向鎖、re-arm |
| `sim/model.js:96–147` | Browser 的 frame-accurate semantic mirror |
| `sim/model.js:395–467` | Browser `jumpStage`、flight/invert、連跳／二段跳 mirror |
| `sim/game.js:60–62,447–501` | Browser `pending Set`、60 Hz consumption、keyboard/pointer capture |
| `rtl-sim/bit_nut_fast_sim_top.v:47–68` | 真 RTL 虛擬板也 instantiate 同一個 adapter |

`debounce5` 名稱雖然保留，production top 對它傳入
`{2'b11, button_sync}`。前兩個常數代表未使用的 active-low pin 永遠沒按；
Gowin synthesis 會消除沒有 consumer 的路徑。這樣不用為了少兩路輸入複製一份
幾乎相同的 debounce module，也保留已驗證的取樣方式。

#### 為什麼 bank/menu 用 event，left/right 用 level

- `left/right` 是 level：按住幾個 frames 就移動幾個 frames。
- `bank/menu` 是 event：只准改狀態一次。
- `bit_nut_three_button_adapter` 先產生一段跨 frame 邊緣可見的 level event。
- `bit_nut_state` 再以 `previous_input` 轉成 `bank_edge/menu_edge`。

這個兩層設計很重要。若直接在 top 裡寫 `if (btn1 && btn2) bank=1`，玩家長按
會每 frame 重複存分；若在 debounce 前判 chord，兩顆機械鍵不同步的 bounce
又可能被誤認成左右輸入。

### 5.6.2 BTN3 短按、連跳與二段跳：從 25.2 MHz 到 `jump_stage`

「遊戲每秒只更新 60 次」會帶來一個初學者很容易忽略的問題：一個完整 video
frame 有

```text
800 × 525 = 420,000 個 pixel clocks
```

如果 BTN3 在兩個 `frame_tick` 中間按下又放開，到了下一個 60 Hz 更新點只看
level，會看到「沒按」，整次跳躍就消失。production 的完整路徑是：

```text
實體 active-low BTN3
-> top.v / ff_sync（25.2 MHz 兩級同步）
-> debounce5（仍在 pixel clock domain）
-> bit_nut_three_button_adapter.jump（active-high level）
-> bit_nut_state.jump_sampled（記住前一個 pixel clock level）
-> bit_nut_state.jump_pending（捕捉兩個 frame 之間的 rising edge）
-> jump_press_event
-> frame_tick 時由 jump_stage FSM 消費
```

`bit_nut_state.v` 的三個關鍵訊號：

| 訊號 | 更新時基 | 用途 |
|---|---|---|
| `jump_sampled` | 每個 25.2 MHz pixel clock | 和目前 `btn_jump` 比較，找 rising edge |
| `jump_pending` | 每個 pixel clock 捕捉；edge 優先於 `frame_tick` 清除 | 把短事件保存到下一個 gameplay frame |
| `jump_press_event` | combinational | 只讀 `jump_pending`，不把 raw edge 直接接進寬 gameplay priority tree |

這兩個 capture registers 由一個 `always @(posedge clk)` block 單獨擁有。
gameplay FSM 只讀 `jump_press_event`，不從另一個 always block 搶寫
`jump_pending`。這能避免 multi-driver，也讓 `pulse_jump_between_frames`
test 真正覆蓋「按下與放開都發生在 frame_tick 之前」的情況。
若 rising edge 恰好和 `frame_tick` 同拍，capture 的 edge 優先，因此不會
遺失，只會留到下一個 frame 消費；這個 register boundary 讓正式 P&R 的
Pixel Fmax 從 25.785 MHz 回到 33.985 MHz。

Browser 的 `sim/game.js` 也有一個概念相同但不是電氣模擬的 `pending Set`：
`keydown`／`pointerdown` 先放入 `pending`，下一次 60 Hz model step 將它 OR
進 physical input，再清除。JavaScript 這層能測操作語意；只有
`state_gameplay_tb.v` 才能證明 RTL 的 pixel-clock pending capture。

#### `jump_stage[1:0]` 不是軟體計數器，而是兩顆 flip-flop

| 值 | 意義 | BTN3 新按壓 |
|---:|---|---|
| `0` | 位於目前 surface，跳躍額度已重設 | level 或 pending event 都能開始第一跳 |
| `1` | 第一跳在空中 | 放開後再按一次可開始第二跳 |
| `2` | 第二跳在空中 | 拒絕第三跳，不重設速度 |
| `3` | 飛行中或飛行結束後仍未落地 | 拒絕普通跳，只有落地能解鎖 |

另外還有 `jump_hold_active`。它只在「第一跳或第二跳真的成功啟動」時設為 1；
BTN3 放開就清 0。第三次空中按壓即使產生 `jump_press_event`，因 stage 已是
2，不會重新設 `jump_hold_active`，所以不但不能重置速度，也不能偷偷重新開啟
variable-height thrust。

#### 第一跳、第二跳和長按高度的同拍數學

正常重力常數：

```text
JUMP_V_Q4 = -76
GRAVITY_Q4 = +6
```

起跳那一個 frame 先載入 impulse，再加 gravity，但刻意不加長按的 `-2`：

```text
-76 + 6 = -70 Q4 units/frame
```

二段跳也是同樣做法：無論當下正在上升或下落，stage 1 的新按壓把速度重設成
`-76`，同拍重力後是 `-70`，並進入 stage 2。`jump_started_work` 用來阻止
起跳同拍誤套長按 boost。

後續 frame 若 BTN3 仍按住、`jump_hold_active=1`，而且速度仍朝遠離 surface
的方向，才先加 `-2` 再加重力。例如第一跳下一拍：

```text
-70 - 2 + 6 = -66
```

因此長按跳得稍高，放開則只剩重力。二段跳需要「放開再按」；持續按住第一跳
不會自動在空中花掉第二跳。

上下顛倒時，active surface 變成天花板，所有方向鏡射：

```text
first/double impulse = +76
inverted gravity     = -6
trigger frame        = +70 Q4 units/frame
```

`player_falling` 也不能只看 velocity sign。普通重力下正速度代表朝地面，
反轉重力下負速度才代表朝天花板，所以
`bit_nut_state.v` 依 `invert_timer` 反轉判讀，renderer 才會選對 rise/fall
sprite frame。

#### 為什麼「按住連跳」和「無限空中跳」不是同一件事

落地判斷先 clamp：

```text
player_y_q4 = GROUND_Q4 或 CEILING_Q4
player_vy_q4 = 0
on_surface = 1
jump_stage = 0
```

落地這一拍不會立刻在同一個 always block 又改寫成另一跳。若 BTN3 持續按住，
下一個 `frame_tick` 看到 `on_surface && btn_jump`，才啟動新的 stage 1。
因此玩家感覺是連跳，硬體卻仍有明確的 landing/re-arm 邊界。空中 stage 2
沒有經過 surface，第三按就一定被拒絕。

#### 飛行、反轉、暫停的優先序

垂直 movement 的 production 優先序是：

```text
reset / restart / OVER
> PAUSE branch（只 resume，不跑物理）
> flight_timer > 1
> invert_timer == 1 的到期 clamp
> 普通／反轉 jump_stage 物理
```

- 撿到 FLIGHT 立刻把 `jump_stage=3`、`on_surface=0`、速度清 0；飛行時
  BTN3 level 只控制上升／下降，不消耗普通兩跳。
- flight timer 歸零後 stage 仍是 3；角色靠重力落到 surface 才回 stage 0。
- 飛行中碰到既存 INVERT 可以載入 `invert_timer` 和 risk，但 flight 的位置、
  `on_surface` 和 stage 3 不被覆寫。
- 非飛行狀態取得 INVERT 會 anchor 到 ceiling、清速度並回 stage 0，重新開始
  一套「第一跳／第二跳」額度。
- INVERT 到期那拍先回地面 stage 0；持續按住 BTN3 要到下一拍才正常起跳。
- PAUSE branch 不更新位置、速度、timer 或 `jump_stage`。用 BTN3 短按 resume
  時，那個 event 只改 mode；不會在同一拍偷變成第二跳。回到 PLAY 後必須
  release/re-press 才能使用尚未花掉的第二跳。

`fpga/tests/state_gameplay_tb.v` 對以上各項都有 deterministic assertion：
正常／反轉第一與第二 impulse、上升中第三按拒絕、短按 pending、按住落地連跳、
flight/post-flight stage 3、flight 覆蓋 INVERT、PAUSE freeze/resume，以及
reset/OVER 清除 stage。

### 5.7 AABB collision

兩個矩形重疊的條件：

```text
player_left   < object_right
player_right  > object_left
player_top    < object_bottom
player_bottom > object_top
```

基底在 `game_ctrl.v:145–176` 使用這個方法。

T3-A 需要至少兩種 hitbox：

- 正常跳躍角色。
- 飛行／顛倒時的角色位置。

畫面透明部分不一定等於碰撞形狀。碰撞框應比 sprite 稍小，手感會比較公平。

### 5.8 同拍事件與 nonblocking assignment

錯誤示意：

```verilog
if (coin_hit)
    score <= score + 1;

if (bonus_hit)
    score <= score + 10;
```

兩者同一拍成立時，後面的 assignment 可能覆蓋前面的結果，並不會自動變成 +11。

較安全的方法是先算 next state：

```verilog
always @(*) begin
    next_score = score;
    if (coin_hit)
        next_score = next_score + 1;
    if (bonus_hit)
        next_score = next_score + 10;
end

always @(posedge clk) begin
    if (!resetn)
        score <= 0;
    else if (frame_tick)
        score <= next_score;
end
```

T3-A 已在 [GAME_DESIGN.md](GAME_DESIGN.md) 固定優先序：

```text
reset / restart
> state transition
> ghost
> shield
> HP damage + coin scatter
> heal
> positive collection
> penalty
> spawn
```

先寫 test，再按這個順序寫 next-state logic。

### 5.9 Saturation

分數或 HP 不應自然 overflow：

```text
HP 最大 3
HP 最小 0
score 最大 999999
score 最小 0
```

例如 2-bit HP 的 `3 + 1` 會變 0；所以 heal 不能直接 `hp <= hp + 1`，必須先判斷。

### 5.10 ROM 與 BSRAM

`rom.v`：

```verilog
initial
    $readmemh(INIT_FILE, mem);

always @(posedge clk)
    data <= mem[addr];
```

這種同步讀取容易推導成 BSRAM。注意：

- address 在第 N 拍送入。
- data 在第 N+1 拍才有效。
- sprite hit、local x、背景 pixel、`valid`、`tuser` 都要 delay 一拍。

`.mem` 不是「圖片格式」，而是一行一個 memory word 的初始化資料。

基底目前 word counts：

```text
background.mem       4000 words
font.mem              160 words
obj_atlas.mem        1792 words
player_right_32.mem  2048 words
player_skill_32.mem  2048 words
res_font.mem          512 words
```

### 5.10.1 本輪寫實素材如何真的進入 FPGA

這次不再只用矩形畫松鼠和道具，而是把同一批寫實生圖做成 Browser 與 FPGA
共用語意的透明 sprite。完整資料流是：

```mermaid
flowchart LR
    SRC["art/source/*-chroma.png<br/>保留的 RGB 綠／洋紅幕原圖"]
    CLEAN["art/generated/*.png<br/>去 chroma、RGBA 透明、尺寸不變"]
    TOOL["fpga/tools/build_sprite_atlases.py<br/>crop / normalize / shared palette"]
    PNG["art/generated/*-atlas*.png<br/>sim/assets/*-atlas*.png"]
    MEM["fpga/src/assets/*.mem<br/>一行一個 4-bit index"]
    ROM["bit_nut_index_rom<br/>同步 pROM / BSRAM"]
    ADDR["bit_nut_renderer<br/>hit + address + scene color"]
    OVER["bit_nut_sprite_overlay<br/>透明合成與 tint"]
    PAL["bit_nut_palette<br/>4-bit index → RGB888"]
    HDMI["bit_nut_video_core<br/>RGB + DE/HS/VS pipeline"]
    SRC --> CLEAN --> TOOL
    TOOL --> PNG
    TOOL --> MEM --> ROM
    ADDR --> ROM --> OVER --> PAL --> HDMI
```

每一層的責任不能混在一起：

| 層 | 真實檔案 | 格式與責任 |
|---|---|---|
| 原始生圖 | `art/source/squirrel-actions-v3-chroma.png` | 1536×1024 RGB、4×2 松鼠動作、綠幕仍在 |
| 原始生圖 | `art/source/object-atlas-v3-chroma.png` | 1254×1254 RGB、4×4 道具格、洋紅幕仍在 |
| 原始生圖 | `art/source/obstacle-atlas-v3-chroma.png` | 2172×724 RGB、4×1 障礙格、洋紅幕仍在 |
| normalized source | `art/generated/squirrel-actions-v3.png` | 與原圖同尺寸的 RGBA；背景改成 alpha=0 |
| normalized source | `art/generated/object-atlas-v3.png` | 保留 13 個物件，透明背景 |
| normalized source | `art/generated/obstacle-atlas-v3.png` | 保留 4 個障礙，透明背景 |
| deterministic converter | `fpga/tools/build_sprite_atlases.py` | 解 PNG、逐格 bbox、縮放、量化、固定 frame order、`--check` |
| Browser/preview atlas | `art/generated/*-atlas-v3-*.png`、`sim/assets/*-atlas-v3-*.png` | RGBA strip；Browser 用 `drawImage`，preview 可目視檢查 |
| FPGA 初始化 | `fpga/src/assets/bit_nut_*_4bpp.mem` | 每行一個十六進位 nibble；0 是透明，1..15 是共享色票 |
| ROM | `bit_nut_index_rom.v` | `$readmemh` + registered read，讓 Gowin inference 成 pROM/BSRAM |
| address producer | `bit_nut_renderer.v` | 決定 sprite 是否命中、frame、local x/y 與 ROM address |
| compositor | `bit_nut_sprite_overlay.v` | 把晚一拍的 ROM pixel 與晚一拍的 hit/scene metadata 合成 |
| RGB expansion | `bit_nut_palette.v` | 最後才把 4-bit index 擴成 24-bit RGB888 |
| pipeline owner | `bit_nut_video_core.v` | 將 RGB、`de`、`hsync_n`、`vsync_n` 延遲到同一拍 |

#### 為什麼先保存 chroma 原圖，再做 normalized PNG

生圖工具回傳的是「角色畫在綠色背景上」，不是 FPGA 能直接理解的透明圖。
`*-chroma.png` 永遠保留，不用去背結果覆寫唯一原圖。這樣如果尾巴邊緣被吃掉、
綠色 fringe 太多或某個道具被誤刪，仍能回到 source 重做。

去背後的 `art/generated/squirrel-actions-v3.png`、
`object-atlas-v3.png` 和 `obstacle-atlas-v3.png` 是 **normalized RGBA
輸入邊界**：

- 原格子順序與畫布尺寸不變，converter 才能用固定 4×2、4×4、4×1 切格。
- 背景 alpha 是 0；真正角色／物件保留非零 alpha。
- 半透明毛邊可以保留到縮圖階段，但 chroma spill 必須另外判斷，不能只測
  `alpha==0`。
- 去背與生成原圖分層保存；不能把黑色當透明，因為松鼠眼睛、輪廓和障礙陰影
  都可能是真正的黑色內容。

這次實際保存的 source 使用兩種 key：松鼠是亮綠幕，物件與障礙是亮洋紅幕。
去背 helper 會先依各自畫面邊緣移除 key；converter 接收的已是 RGBA。
`is_green_key_spill(...)` 是針對松鼠半透明毛邊額外清掉殘綠的保險，不是
三張 source 的主要去背器。工程判斷必須以實際 pixel 和 alpha 為準，不能
只信 prompt 文字；若以後更換 key 色或 threshold，應保留新版 source、helper
參數與 metadata，不能悄悄沿用。

目前 deterministic converter 從這三張 normalized RGBA 開始。換句話說，
`make asset-check` 能證明「normalized PNG 到 atlas／mem」是 byte-exact，
但 source chroma 的人工／影像去背品質仍要靠原圖保存、alpha 檢查和 preview
目視驗收，不能假稱單一 checksum 能證明毛髮邊緣一定漂亮。

#### converter 每一格做了什麼

`build_sprite_atlases.py` 不依賴 Pillow，使用 Python standard library 解碼
8-bit、non-interlaced RGB/RGBA PNG。每格依序做：

1. `grid_box(...)` 按固定列／欄取得 cell，不能用檔名排序猜 frame。
2. `subject_box(...)` 以 `alpha >= 24` 找非透明 bounding box。
3. 保持比例縮入固定畫布：松鼠／障礙內框最大 30×30，道具最大 14×14。
4. 松鼠與障礙 bottom-align，道具置中，避免每個動作的腳底上下跳動。
5. 由 source 區塊做 alpha-weighted downsample；高解析寫實毛髮不能直接粗暴
   抽一點，否則細尾巴和圓形技能光會斷裂。
6. 對松鼠，`is_green_key_spill(...)` 再拒絕半透明、綠色佔優的殘留 fringe。
7. `nearest_palette(...)` 使用 RGB 加亮度權重，映射到固定的非透明
   palette index 1..15；index 0 永遠保留給透明。
8. 按固定 frame order 串成一維陣列，再同時輸出 PNG、`.mem`、preview 和
   `sprite-atlas-v3-metadata.json`。

固定 frame order 為：

```text
squirrel 8×32×32:
  alert-idle, run-contact, run-pass, run-air,
  jump-rise, double-jump, fall, hurt

items 16×16×16:
  coin, gold, shield, flight, magnet, heal, clone, ghost,
  double, plus, minus, mirror, invert, reserved-13..15

obstacles 4×32×32:
  mine, electric-hurdle, stump, laser-gate
```

三個 `.mem` 的精確 word 數：

```text
bit_nut_squirrel_8x32_4bpp.mem    8 × 32 × 32 = 8192 words
bit_nut_items_16x16_4bpp.mem    16 × 16 × 16 = 4096 words
bit_nut_obstacles_4x32_4bpp.mem  4 × 32 × 32 = 4096 words
```

總資料量是：

```text
(8192 + 4096 + 4096) × 4 bits = 65,536 bits
```

這和「每行一個字元，所以檔案看起來很大」不同；真正硬體寬度是每 word
4 bits。擴充前正式 Gowin inference 為松鼠 2 顆 pROM、道具 1 顆、障礙
1 顆，合計 `BSRAM 4/10`。runner-world 沒有新增 terrain ROM，但最新
inference 仍須由本輪 synthesis log 確認。

#### freshness 為什麼要在 build 前檢查

```bash
make assets       # 明確重新產生所有 atlas、metadata、Browser PNG 與 .mem
make asset-check  # 不寫檔；byte 不同或缺檔就失敗
```

`Makefile` 的 `make test`、`build-rtl-play.sh` 和 `build-fpga.sh` 都先執行
`build_sprite_atlases.py --check`。正式 FPGA build 還會把
`bit_nut_sprite_overlay.v` 複製到 disposable staged source，將三個相對
`.mem` 路徑改成絕對路徑。這是因 Gowin 對 working directory 與相對
`$readmemh` 路徑較敏感；若 log 出現 `Cannot open file`，即使 synthesis
繼續跑也必須判失敗。

實際程式位置索引：

| 檔案與目前區段 | 應閱讀的內容 |
|---|---|
| `fpga/tools/build_sprite_atlases.py:33–100` | normalized inputs、所有 outputs、frame order、共享 palette |
| `fpga/tools/build_sprite_atlases.py:216–274` | perceptual palette distance、cell/bbox、綠幕 spill 判斷 |
| `fpga/tools/build_sprite_atlases.py:277–374` | alpha-weighted fit、bottom/center alignment、frame flatten |
| `fpga/tools/build_sprite_atlases.py:440–516` | 三種 atlas 尺寸 assertion、metadata、PNG/`.mem` outputs |
| `fpga/tools/build_sprite_atlases.py:519–549` | `--check` byte comparison 與明確 regenerate |
| `fpga/src/video/bit_nut_index_rom.v:7–25` | parameterized depth、`$readmemh`、同步 registered read |
| `fpga/src/video/bit_nut_renderer.v:76–100` | logical 2× scale、mirror/world coordinate register |
| `fpga/src/video/bit_nut_renderer.v:408–470` | horizontal blanking slot descriptors |
| `fpga/src/video/bit_nut_renderer.v:589–758` | TITLE sprite、三種 address、jump frame、invert/clone |
| `fpga/src/video/bit_nut_renderer.v:941–949` | HUD/modal 清 sprite hit，維持 overlay priority |
| `fpga/src/video/bit_nut_sprite_overlay.v:29–63` | 8192/4096/4096 三個同步 ROM instances |
| `fpga/src/video/bit_nut_sprite_overlay.v:65–118` | scene/hit metadata register、透明、flash、clone tint、priority |
| `fpga/src/video/bit_nut_video_core.v:140–215` | renderer request 接到 sprite overlay |
| `fpga/src/video/bit_nut_video_core.v:217–255` | palette 與 RGB/DE/HS/VS pipeline |
| `build-fpga.sh:7,62–80` | build 前 freshness gate、absolute `.mem` staged source |
| `Makefile:42–48,58–100` | assets/check targets、sprite ROM/full-video tests 與依賴 |

### 5.11 為什麼不使用 framebuffer

即使只用 4 bits 表示 640×480 每個 pixel：

```text
640 × 480 × 4 = 1,228,800 bits
```

遠超過 Tang Nano 4K 適合拿來做這個遊戲的內部 BSRAM。更不用說 24-bit RGB。

所以 T3-A：

- Browser 保留完整主視覺和寫實森林背景 PNG。
- FPGA 仍用座標、矩形、線條與小型 palette 程序式畫大型背景。
- 只有松鼠、16 格物件 atlas 和 4 個障礙使用 4bpp BSRAM。
- 不把 1448×1086 主視覺轉成一整張 FPGA ROM。

### 5.12 320×240 logical pixels

官方基底內部使用 640×480 座標。Coinfall／PET RUN 的參考架構使用：

```text
logical 320×240
-> 每個 logical pixel 複製成 2×2
-> HDMI 640×480
```

優點：

- 座標比較器較窄。
- sprite 尺寸較小。
- 程序式 renderer 比較容易達 timing。

最大陷阱是混用兩套座標。基底 `PLAYER_Y=352` 是 640×480 座標；若照抄到
320×240 logical renderer，角色會跑出畫面。

T3-A 正式 gameplay 開始前，要先固定：

```text
game state 和 renderer 都使用 320×240 logical coordinates
只有 video output 最後做 2× nearest-neighbor
```

### 5.13 Time-multiplexing

8 個掉落 slots 不代表一定要做 8 套完整運算器。

建議排程：

```text
frame_tick：角色物理、timer、基本分數
下一拍：障礙碰撞
接下來 16 拍：每個 drop slot 各用一拍移動、一拍碰撞
最後一拍：在第一個 free slot spawn
```

玩家仍看到 60 FPS，但 FPGA 只重用一套 slot 運算。
把移動和碰撞拆成兩拍，還能讓磁鐵的距離／方向計算先寫入座標 register，
下一拍才用新座標決定碰撞；這就是用 latency 換取較短 critical path。

### 5.14 Blanking scan renderer

active video 前，可以利用 horizontal blanking：

1. 逐一檢查 8 個 gameplay slots。
2. 找出下一條 scanline 會相交的物件。
3. 保存少量 descriptor：x、type、sprite row。
4. active pixels 只和 descriptor 比較。

這比每個 active pixel 都掃 8 個 slots 更省 timing。T3-A 已參考
[Coinfall ARCHITECTURE.md](../tsic-game-coinfall/ARCHITECTURE.md) 的方法，
再以自己的 module、三個 descriptor、危險物優先和 frame tests 重寫。

---

## 6. T3-A 實際改了哪些檔案、哪個部分

這一節是最終 source map，不是計畫。

### 6.1 官方 RTL／Gowin 原檔不改；active Windows 入口另行延伸

| 官方基底檔案 | 是否修改 | 最終用途 |
|---|---:|---|
| `README.md` | 是 | 改成 T3-A 執行入口與真實狀態 |
| `src/top.v` | 否 | 保留官方 top 對照，不進 T3-A build |
| `src/game/*.v` | 否 | 保留官方 game control/skill/spawn 對照 |
| `src/overlay/*.v` | 否 | 保留官方 ROM renderer 對照 |
| `src/common/*.v` | 否 | 保留官方工具電路 |
| `src/hdmi/*.v`、`src/ip/*.v` | 否 | 保留官方 HDMI/PLL 對照 |
| `src/hdmi_coin.cst`、`.sdc` | 否 | 保留官方 pin/timing profile |
| `hdmi_coin.gprj` | 否 | 保留官方 Gowin project |
| `windows/original-baseline/.vscode/*` | 否 | 官方 Windows workflow 的 byte-exact archive |
| 根目錄 `.vscode/run.ps1`、`tasks.json` | 是 | 保留 `run` 用法，但改接 current T3-A 與 SRAM run 2；Camera 保留為獨立 `monitor` |
| 根目錄 `.vscode/build-bit-nut.ps1` 等 | 新增 | 可攜 source build、report gate、明確 Flash、環境／ZIP 檢查 |

為什麼不直接改 `src/top.v`？因為這個小組沒有交 RTL，若在官方檔案裡大幅
覆寫，很難讓老師看出「官方原本有什麼」和「本組新增什麼」。因此另建
`fpga/src/top.v`。Windows 的 active Run Task 必須改，否則會成功建置並
燒入舊 `src/`；所以先把原版完整 archive，再讓 current task 只編譯
`fpga/`。修改入口不等於改寫官方 RTL。

### 6.2 Gameplay 檔案

| 新檔案 | 實際新增的部分 | 對應硬體觀念 |
|---|---|---|
| `fpga/src/game/bit_nut_defs.vh` | FSM IDs、13 個 item IDs、角色／場景尺寸、四個 terrain IDs | compile-time constants，不占 registers |
| `fpga/src/game/bit_nut_three_button_adapter.v` | 三鍵轉五種語意、3-frame short filter、45-frame long press、chord direction lock | frame-domain FSM、窄 counter、level/event 分層 |
| `fpga/src/game/bit_nut_input_mapper.v` | 保留 BTN1..BTN5 直接 mapping | 可選五鍵 reference profile |
| `fpga/src/game/bit_nut_state.v` | TITLE/PLAY/PAUSE/OVER、pixel-clock jump pending、`jump_stage` 0/1/2/3、Q4 物理、HP、score/risk、技能 timers、8 slots、雨陣／路面物、低高空障礙、平台／鴻溝、LFSR | event capture + register state + 共用循序 datapath |

`bit_nut_state.v` 內部不是一個大軟體函式，可分成七段理解：

1. **宣告與 functions：** `next_lfsr`、saturating risk/score、掉落種類、
   障礙尺寸和倍率；這些是 combinational logic。
2. **pixel-clock BTN3 capture：** `jump_sampled` 找 edge，`jump_pending`
   保存短按；它獨立於 60 Hz gameplay block。
3. **reset branch：** 每個 register 的開機值，包括 TITLE、HP=3、90 秒、
   seed=`16'hA5C3` 和 8 個 invalid slots。
4. **`frame_tick` branch：** 每 1/60 秒處理 FSM、`jump_stage`、timer、Q4
   物理、bank、障礙／terrain 移動與仲裁，再啟動 slot scan。
5. **`scan_active` branch：** 每格 slot 用兩個 pixel clocks；第一拍做磁鐵
   與移動並把新座標寫入 register，第二拍才用已註冊座標做 AABB。8 格共
   16 clocks，但整個 frame 有 420,000 clocks，玩家完全感覺不到。
6. **`pickup_pending` branch：** 碰到物件時先記住 type，下一拍才加扣分、
   回血或載入技能 timer。這個 register boundary 避免 slot selector、碰撞、
   大量 score/state enable 全串在同一條 critical path。
7. **`resolve_pending` / `spawn_pending`：** 解決障礙或墜坑，再生成一枚
   散落幣、天空雨陣物或路面物。這個優先序避免同一 register 在同一拍被
   多條規則搶寫。

### 6.3 Video 檔案

| 新檔案 | 實際新增的部分 | 對應硬體觀念 |
|---|---|---|
| `bit_nut_video_timing_640x480.v` | 800×525 counters、active area、HS/VS、frame tick | pixel clock 和 60 Hz frame 的關係 |
| `bit_nut_hud_bcd.v` | 依序送 score/risk/time 給一份 `bin2bcd_seq` | 共用 datapath，避免 `/10` |
| `bit_nut_renderer.v` | blanking scan、forest/HUD、程序式平台／鴻溝、高低障礙、sprite hit/address/frame、effects、overlays | streaming renderer、address generation、layer priority |
| `bit_nut_index_rom.v` | parameterized 4-bit synchronous ROM | `$readmemh`、一拍 latency、BSRAM inference |
| `bit_nut_sprite_overlay.v` | 三張 atlas 同步讀取、透明、flash、clone tint、priority | registered metadata 與 ROM data 對齊 |
| `bit_nut_palette.v` | 4-bit index 對 16 組 RGB888 | 縮窄 scene mux |
| `bit_nut_video_core.v` | instantiate timing/state/BCD/renderer/palette，延遲 RGB 與 sync | module composition、pipeline alignment |

`bit_nut_renderer.v` 最關鍵的兩個區塊：

- **循序 blanking scan：** logical x=320..327 時，每 clock 看一個 slot，保存
  下一條 scanline 最多三個 descriptor。
- **組合 pixel layer：** active area 只比較 descriptor，再依
  modal/HUD > effect > sprite address/hit > background 產生程序式 scene
  color 和 ROM request。
- **鏡像座標 register：** `mirror ? 319-x : x` 先在 clock edge 存成
  `world_x`，下一拍才進 priority painter。
- **sprite overlay：** ROM pixel 晚一拍，因此 `scene_color`、三種 hit、
  clone/flash metadata 也一起 delay；最後才依 squirrel > item > obstacle >
  scene 合成。
- **video metadata：** `bit_nut_video_core.v` 將 `de/hsync/vsync` 延遲和
  renderer coordinate、ROM、RGB registers 相同的總拍數，不讓 HDMI active
  window 與 sprite 偏移。

第一版在每個 active pixel 平行比較 8 slots，Logic 5889 超過器件。這個改動
不是純粹整理程式，而是把八份平行硬體改成一份時間共用硬體。

加入三個同步 atlas 及 runner-world 後，最新正式 P&R 為
Logic 3716/4608（81%）、CLS 2033/2304（89%）、BSRAM 4/10、
Pixel Fmax 33.985 MHz。同步 ROM 不只是
「讓圖能出現」；它同時把 memory read 變成 register boundary，避免把巨大
combinational lookup 塞回 LUT/CLS critical path。road-owner、terrain
判斷、程序式地形與 delta/AABB 化簡都已包含在上述正式 P&R。

### 6.4 Board/platform 檔案

| 新檔案 | 實際新增的部分 | 為什麼需要 |
|---|---|---|
| `fpga/src/top.v` | PLL、CLKDIV、兩個 reset synchronizers、三組 input synchronizers、debounce、chord adapter、game core、TMDS | 預設真正接三鍵板子的最上層 |
| `fpga/src/top_5btn.v` | 原五鍵 direct mapper 接線 | 保留 reference profile，不污染三鍵 top |
| `fpga/src/bit_nut.cst` | oscillator、reset、BTN1..3、四對 HDMI differential pins | production P&R 實體 pin |
| `fpga/src/bit_nut_5btn.cst` | BTN1..5 reference pins | 明確選 `BIT_NUT_PROFILE=5btn` 時才使用 |
| `fpga/src/bit_nut.sdc` | 27 MHz base clock | 告訴 STA 外部時間要求 |
| `fpga/platform/common/ff_sync.v` | 每鍵兩級 synchronizer | 降低 metastability 傳播風險 |
| `fpga/platform/common/debounce5.v` | 低頻取樣、連續四次一致才改狀態 | 去除機械 bounce |
| `fpga/platform/common/reset_sync.v` | 非同步 assert、同步 release | 保護每個 clock domain |
| `fpga/platform/common/bin2bcd_seq.v` | shift/add-3 | 一份電路輪流轉十進位 |
| `fpga/platform/ip/*.v` | 27 MHz -> 126 MHz -> 25.2 MHz | HDMI serializer/pixel clocks |
| `fpga/platform/hdmi/*.v` | TMDS 8b/10b-like encode、OSER10、ELVDS output | 把 RGB/sync 送到 HDMI pins |

platform 的方法與 verified copy 來自 World IC Cup，來源寫在
`INTEGRATION_NOTES.md`；本專案保存自己的 copy，不會在 build 時跨目錄
`source` 兄弟專案。

### 6.5 Browser 檔案

| 新檔案 | 修改部分 |
|---|---|
| `sim/model.js` | 和 RTL 共用數值語意的 state、LFSR、`jumpStage`、physics、pickup、damage、雨陣／路面物、平台／鴻溝與 scheduler priority |
| `sim/game.js` | Canvas scene、程序式地形、同源 RGBA atlases、動作 frame selection、三鍵 physical input、keyboard/pointer pending input、HUD、simple WebAudio |
| `sim/index.html` | topbar、640×480 canvas、score panel、三顆可點按鍵 |
| `sim/style.css` | desktop 右側資訊、mobile 隱藏 sidebar、三鍵自動縮放 |
| `tests/simulator_smoke.cjs` | 不開瀏覽器也能跑的雨陣、路面物、障礙幾何、平台／鴻溝、連跳／二段跳、技能與暫停 deterministic 規則測試 |

Browser 是為了快速調規則與讓尚未連接實板的人先玩；production Verilog 不會
執行 JavaScript。兩邊的常數與 LFSR 演算法刻意寫成可逐項比較。

### 6.6 虛擬板檔案

| 新檔案 | 修改部分 |
|---|---|
| `rtl-sim/bit_nut_fast_sim_top.v` | instantiate production three-button adapter/state/BCD/renderer/sprite ROM/overlay/palette，依 320×240 raster 產生 `pixel_valid/rgb` |
| `rtl-sim/bit_nut_full_spec_sim_top.v` | 串接 production pixel-domain reset、三路同步、正式 debounce、三鍵 adapter 與完整 `bit_nut_video_core` |
| `rtl-sim/bit_nut_sdl.cpp` | fast/full-spec 共用的 Verilator driver、framebuffer、Tang Nano 4K 風格 PCB、三顆 switch、鍵盤／滑鼠、BMP screenshot 與 contract assertions |
| `build-rtl-play.sh` | 編譯快速 active-raster Verilator + SDL2 binary |
| `run-rtl-play.sh` | 執行快速 binary 並轉交 CLI arguments |
| `build-rtl-play-full-spec.sh` | 用 `BIT_NUT_FULL_SPEC=1` 編譯 full-spec wrapper、platform common modules 與 production video core |
| `run-rtl-play-full-spec.sh` | 執行 full-spec binary；不存在時先自動 build |
| `Makefile` | `rtl-play`／`rtl-play-smoke` 與 `rtl-play-full-spec`／`rtl-play-full-spec-smoke` 四個入口 |

#### 6.6.1 為什麼保留 fast 和 full-spec 兩種模式

`make rtl-play` 的 fast wrapper 沒有走 800×525 blanking，也沒有等待真實
4 ms debounce；它只取 active raster，所以操作回應快，適合反覆試跑玩法。
但遊戲 state、BCD、renderer、sprite ROM、overlay 與 palette 仍是 production
modules，不是另一份 C++ 或 JavaScript 假遊戲。

`make rtl-play-full-spec` 則用較慢的 cycle-accurate 方式，每個 Verilator
clock edge 代表一個 **nominal 25.2 MHz pixel-clock edge**。新增 wrapper
刻意沿用 `top.v` 在 Gowin PLL 下方的正式數位路徑：

```text
SDL BTN1/BTN2/BTN3（介面用 pressed-high）
  -> 反相成板上 active-low raw pins
  -> reset_sync
  -> 3 × ff_sync
  -> debounce5
  -> bit_nut_three_button_adapter
  -> production bit_nut_video_core
  -> RGB、DE、HSYNC、VSYNC
```

每一段都有不能省略的硬體原因：

| 模組 | 為什麼 full-spec 要真的執行 |
|---|---|
| `reset_sync` | 外部 reset 可非同步拉低，但 pixel domain 要同步解除；contract smoke 確認放開後第 4 個 edge 才解除 |
| `3 × ff_sync` | 三顆機械按鍵都不是跟 pixel clock 同步；每鍵用兩級 flip-flop 降低 metastability 傳播風險 |
| `debounce5` | 使用 production 預設 `SAMPLE_COUNT=25200`，每 25,200 clocks 取樣一次，連續四次一致才改狀態，即約 4 ms；沒有為了讓模擬快而縮小參數 |
| `three_button_adapter` | 只有 debounce 後的 level 才能進方向、短 chord 存分與 45-frame 長 chord 暫停 |
| `bit_nut_video_core` | 執行正式 800×525 timing、game state、BCD、renderer、三份 sprite ROM、overlay 與 palette |

實體 `top.v` 還會用 `pll_lock` gate 外部 reset；full-spec 把數位 PLL lock
視為已成立，從 pixel-domain 邊界開始。這是刻意寫清楚的模型界線，不是漏寫。

#### 6.6.2 如何執行與看懂 PASS

開啟 full-spec 可點虛擬板：

```bash
cd /path/to/tsic-fpga-projects/tsic-game-t3-g01-a-bit-nut-rush
make rtl-play-full-spec
```

第一次執行會透過 `build-rtl-play-full-spec.sh`：

1. 先跑 `build_sprite_atlases.py --check`，防止 ROM 與 PNG 過期。
2. 把 `reset_sync.v`、`ff_sync.v`、`debounce5.v`、三鍵 adapter、production
   state/video/sprite modules 和 full-spec wrapper 一起交給 Verilator。
3. 使用同一份 `rtl-sim/bit_nut_sdl.cpp`，但加上
   `-DBIT_NUT_FULL_SPEC=1`，使 framebuffer 改收 640×480 active RGB。

無視窗自動驗證：

```bash
make rtl-play-full-spec-smoke
# 等價：
./run-rtl-play-full-spec.sh --contract-smoke
```

成功時會看到：

```text
PASS: Verilator three-button board frames=12 mode=PLAY hp=3 score=0 risk=0 colors=15
PASS: full-spec contract reset=4 edges frame=420000 clocks active=307200 hsync-low=50400 vsync-low=1600 debounce=100800 clocks buttons=111 presses=3 jump=1+2 third=blocked
```

不要只看最後一個 `PASS`，每個數字都有硬體意義：

```text
800 total clocks/line × 525 total lines/frame = 420,000 clocks/frame
640 active pixels/line × 480 active lines      = 307,200 DE clocks
96 HSYNC-low clocks/line × 525 lines           = 50,400 clocks
2 VSYNC-low lines × 800 clocks/line             = 1,600 clocks
25,200 clocks/sample × 4 equal samples          ≈ 4 ms debounce
```

12-frame input sequence 會讓 BTN1、BTN2、BTN3 都通過真 debounce，並用
BTN3 按住起第一跳、放開再按形成第二跳，最後在空中再試一次。assertions
必須量到 reset 解除至第一次 qualification 恰為 100,800 clocks、三個獨立
BTN3 press、`buttons=111`、`jump_stage=1/2`，
並在第三次 press 被下一個 `frame_tick` 消費後確認 stage 仍為 2、垂直速度
只增加正常重力 `+6`，沒有錯誤重載 `-70` 跳躍衝量。`--contract-smoke`
至少會跑 12 frames；fast binary 會拒絕這個 full-spec 專用參數。

#### 「板子模擬」到底模擬到哪一層

目前沒有官方軟體能直接載入 Tang Nano 4K 的 `.fs`，同時提供可點的完整 PCB、
USB-JTAG 和 HDMI monitor。這裡把不同工具分工，不用一個畫面假裝涵蓋全部硬體：

| 工具／層 | 本專案真的執行什麼 | 能抓到 | 抓不到 |
|---|---|---|---|
| Browser | `sim/model.js` + normalized atlas PNG | 規則、動作選圖、UI、手機操作 | Verilog、ROM inference、RTL pipeline |
| Icarus full video | timing + state + BCD + renderer + sprite ROM/overlay + palette | `.mem` 載入、307,200 active pixels、sync、pipeline | 可即時遊玩、vendor BSRAM primitive |
| fast Verilator + SDL | 三鍵 adapter + production game/render/sprite RTL，只取 active raster | 快速真 RTL 操作、二段跳、ROM 畫面 | 正式 debounce、blanking、Gowin primitives、HDMI 電氣 |
| full-spec Verilator + SDL | pixel reset + 三路 2-FF + 正式 debounce + adapter + 完整 800×525 production video core | 4-edge reset release、按鍵 front-end、timing/sync、640×480 active RGB、第一／二／第三跳 contract | PLL 類比、126 MHz OSER10/TMDS 差動電氣 |
| Gowin EDA | production top、PLL、TMDS、pins 的 synth/P&R/STA | resource、placement、Fmax、violations、`.fs` | 真螢幕是否 lock |
| 實體 Tang Nano 4K | `.fs` 寫 SRAM／embedded Flash、HDMI cable、三顆按鍵 | JTAG、SRAM、Flash verify 與 640×480 TITLE 已通過 | BTN1–BTN3/chord、冷開機、長時間 HDMI 尚待 |

SDL 視窗右側畫的是 **Tang Nano 4K 風格** PCB，目的在讓初學者看懂資料流與
三顆實體開關，不宣稱是電氣或機構 1:1 模型。full-spec 左側的 active
RGB pixels 來自 production video core；25.2 MHz target、33.985 MHz Fmax
與 4/10 BSRAM 則來自綁定目前 runner-world source 的 Gowin P&R 報告，
不是 SDL 即時計量。

模擬器仍不包含 PLL 類比行為、126 MHz OSER10/TMDS serializer、差動輸出
電氣、HDMI cable／display lock、USB-JTAG／Programmer 與機械按鍵真實
bounce。這些只能由獨立的實板證據補上：2026-07-27 已確認 USB-JTAG、
SRAM、Flash verify 與短時間 640×480 TITLE；實體按鍵、冷開機與長時間
HDMI 仍待驗證。full-spec 沒有讀取或解釋 `.fs`，因此仍是 pixel-domain
RTL simulator，不是整板或 bitstream emulator。Wokwi 的原生支援清單目前
也沒有 Gowin FPGA 或 Tang Nano 4K，所以本專案不把一般 MCU 模擬器當成
板級驗證。

產生可重現的虛擬板截圖：

```bash
./run-rtl-play.sh \
  --smoke \
  --frames 3 \
  --screenshot build/rtl-board-three-button.bmp
```

無桌面環境則跑：

```bash
./run-rtl-play.sh --headless --smoke --frames 4
./run-rtl-play-full-spec.sh --contract-smoke
```

### 6.7 測試與 build 檔案

| 新檔案 | 檢查內容 |
|---|---|
| `fpga/tests/input_mapper_tb.v` | 保留的五鍵 reference mapping |
| `fpga/tests/three_button_adapter_tb.v` | 三鍵 level、短 chord、長 chord、方向鎖、re-arm |
| `fpga/tests/bin2bcd_seq_tb.v` | BCD 數值與 busy/done |
| `fpga/tests/video_timing_tb.v` | active pixels、HS/VS width、frame tick |
| `fpga/tests/sprite_rom_tb.v` | 三張 `.mem` 同步讀、透明角、固定非透明 sample、reserved frame |
| `fpga/tests/state_gameplay_tb.v` | short pending、連跳、二段跳、拒絕三跳、flight/invert/pause、技能、risk、damage、reset |
| `fpga/tests/world_gameplay_tb.v` | 密集雨陣、grounded road item、高低／空中障礙、平台 swept landing、鴻溝 signed fall、保護與 scheduler priority |
| `fpga/tests/full_video_tb.v` | 所有 production video + sprite ROM/overlay modules 一起 compile/run |
| `fpga/tests/rtl_frame_dump_tb.v` | title/play/jump1/jump2/skills/invert/mirror/pause/over PPM |
| `tests/verify_rtl_frame.cjs` | 640×480、RGB byte count、色彩數、黑畫面 |
| `build-fpga.sh` | disposable official Gowin project、P&R、bitstream hash |
| `fpga/tools/report_summary.py` | resources、Fmax、setup/hold、TNS、recovery/removal gates |
| `Makefile` | 把上述命令整理成 `make test` 等入口 |

### 6.8 Renderer 如何把 frame、x/y 變成 ROM address

converter 的 frame order 和 Verilog address bit packing 必須完全一致。若只
交換兩張 PNG 的位置，程式仍會 compile，但「金幣」會讀到防護罩或「二段跳」
會顯示受傷姿勢。

#### 松鼠：8 frames × 32 rows × 32 columns

`bit_nut_renderer.v` 先依 state 選 `squirrel_frame[2:0]`：

```text
hit_flash                       -> frame 7 hurt
flight_timer != 0 / stage 3    -> frame 3 run-air
player_falling                 -> frame 6 fall
jump_stage == 2                -> frame 5 double-jump
jump_stage == 1                -> frame 4 jump-rise
surface                        -> frame 1/2/3 run animation
TITLE                          -> frame 0 alert-idle，2× 放大顯示
```

角色 sprite 是 32×32，但 gameplay hitbox 仍是 20×24。renderer 以
`player_x-6`、`player_y-8` 對齊美術；碰撞模組不因尾巴的透明／不透明 pixel
改變公平性。正常 local row 是 `logical_y-squirrel_top`；INVERT 時改為
`31-local_y`，所以同一張圖可上下翻轉，不再存第二份 atlas。

address：

```verilog
sprite_squirrel_address = {
    squirrel_frame[2:0],
    sprite_local_y[4:0],
    sprite_local_x[4:0]
};
```

等價十進位公式：

```text
frame × 1024 + local_y × 32 + local_x
```

13-bit address 剛好涵蓋 0..8191。

#### 道具：16 frames × 16 rows × 16 columns

blanking scanner 先從 8 個 gameplay slots，選出當前 scanline 最多三個
descriptor：`line_x`、`line_type`、`line_row`、`line_scattered`。active
pixel 不再平行掃 8 格，只對三個 descriptor 找 `item_hit`。命中時：

```verilog
sprite_item_address = {
    item_type_draw[3:0],
    item_row_draw[3:0],
    item_local_x[3:0]
};
```

等價：

```text
type × 256 + row × 16 + x
```

`type` 0..12 直接和 `bit_nut_defs.vh` item ID 對齊；13..15 保留為透明。
散落彼特幣可用 `sprite_item_flash` 閃白，不需另一份圖。

#### 障礙：4 frames × 32 rows × 32 columns

```verilog
sprite_obstacle_address = {
    obstacle_type[1:0],
    obstacle_local_y[4:0],
    obstacle_local_x[4:0]
};
```

等價：

```text
type × 1024 + local_y × 32 + local_x
```

碰撞寬高仍依 type 使用 18×18、20×12、14×30、22×22；32×32 sprite 以
hitbox 中心／底部對齊。這再次說明「美術外框」不等於「碰撞框」。

#### hit、ROM data 和 scene color 為什麼全部要 delay

在 clock N，renderer 產生：

```text
scene_color
squirrel_hit/address/clone/flash
item_hit/address/flash
obstacle_hit/address
```

`bit_nut_index_rom.v` 在 clock edge 收 address，`data <= memory[address]`，
所以對應 sprite pixel 到 clock N+1 才出現。`bit_nut_sprite_overlay.v`
同拍將 `scene_color`、hit、clone 和 flash 存到 `*_d`，讓 metadata 和三張
ROM pixel 在 N+1 對齊。

compositor priority：

```text
scene_color_d
-> 非透明 obstacle_pixel
-> 非透明 item_pixel
-> 非透明 squirrel_pixel
```

後畫者優先，所以角色永遠在物件上。sprite ROM 的 index 0 在此代表透明：
若 pixel 是 0，就保留下層顏色。這不代表 palette index 0 全域不存在；
程序式 scene 的 index 0 仍會由 `bit_nut_palette.v` 顯示成 `#0B1026`
深夜藍。

clone 沒有第四張 ROM。`squirrel_clone_d` 讓 `clone_tint(...)` 把棕／橘色
映成紫／青色；受傷和無敵閃爍也將非透明 pixel 改成白色。這種「重用 index，
只改 palette/tint」比複製整套 frame 省 BSRAM。

HUD 和 PAUSE/OVER modal 是程序式 scene，必須在 ROM sprite 之上。
`bit_nut_renderer.v` 在 HUD band 或 modal rectangle 將三個 sprite hit 清 0，
因此下一拍 overlay 不會把角色尾巴蓋到文字上。

完整 raw timing pipeline 可看成：

```text
clock N+1: renderer register logical_x/logical_y/world_x/paint_de
clock N+2: synchronous ROM data + delayed scene/hit metadata
clock N+3: palette RGB 寫入 output register
```

`bit_nut_video_core.v` 同時用 `de_q/de_d/de`、`hsync_q/hsync_d/hsync_n`、
`vsync_q/vsync_d/vsync_n` 延遲三拍。只加 ROM、不加 metadata delay，
會讓 sprite 向右偏；只 delay `de` 不 delay sync，又會讓 active window
和 HDMI 邊界錯位。

---

## 7. 實作順序：一次只增加一個可驗證觀念

下面也是這次實際採用的分層順序；目前 Step 1–10 均已完成。初學者重做時，
不要一開始就把所有技能和 renderer 一起打開。

### Step 1：先讓官方基底在目標環境可重現

確認：

- repo / commit。
- top module。
- device。
- CST / SDC。
- `.mem` 能被載入。
- build log 沒有 memory initialization error。
- 目前 `.fs` 是從目前 source 產生，不是舊 build。

不要一開始就按 VS Code `run`，因為官方 `run.ps1` 會在 build 後呼叫 Programmer。

### Step 2：新增三鍵 adapter test

先只做語意按鍵：

```text
BTN1 -> left
BTN2 -> right
BTN3 -> jump / start / resume / flight up
BTN1+BTN2 short -> bank
BTN1+BTN2 long  -> pause
```

這就是目前 CST、top、three-button adapter、Browser 與 SDL 虛擬板共同使用的
production mapping；`bit_nut_input_mapper.v` 只保留給明確選擇的五鍵 reference。
測試至少包含：

- 沒按鍵時輸出全 0。
- active-low 經 top 整理後是 active-high semantic signal。
- 同時按兩鍵未滿 3 frames 不觸發。
- 3–44 frames 放開只產生一次 bank。
- 45 frames 只產生一次 pause，繼續按住不重複。
- chord 破開但未全放時不漏出 left/right。
- reset 後 pending edge 被清除。
- 短按至少保存到一個 frame。

### Step 3：只做 TITLE / PLAY / RESULT FSM

先不要有金幣和技能。

```text
reset -> TITLE
TITLE + start edge -> PLAY
PLAY + HP==0 -> RESULT
RESULT + start edge -> TITLE 或 PLAY
```

測試每個 state transition 和 reset。

### Step 4：只做地面與跳躍

加入：

- `player_y_q4`
- `player_vy_q4`
- `on_surface`
- `jump_stage[1:0]`
- `jump_sampled` / `jump_pending`
- `jump_hold_active`

測試：

- 短按完全落在 frame ticks 之間仍能第一跳。
- stage 1 放開再按會重設速度並進 stage 2。
- stage 2 的第三按不重設速度，也不重新開 variable-height。
- BTN3 按住越過 landing，下一個 frame 自動 stage 1 連跳。
- 普通地面與反轉天花板 landing clamp 都回 stage 0。
- flight/post-flight stage 3 只在落地解鎖。
- TITLE / PAUSE / RESULT 不更新物理。
- PAUSE resume event 不同拍偷用第二跳。
- reset / restart 回地面、stage 0，並清 pending/hold state。

### Step 5：加入一個障礙和 3 HP

先只用一個障礙，讓碰撞與 invulnerability window 正確：

- 同一障礙不能連續每 frame 扣血。
- HP 3 -> 2 -> 1 -> 0。
- HP=0 進 RESULT。
- shield 同拍碰撞時先消耗 shield，不扣 HP。

### Step 6：加入一個彼特幣 slot

先驗證：

- 生成。
- 移動。
- 撿取。
- 離場回收。
- 加分。
- reset 清除。

再擴充成 8 個 independent valid slots，不使用 shift-on-remove queue。

### Step 7：加入風險與未保存彼特幣

建議 registers：

```text
risk             7 bits，0..127
banked           20 bits，已保存
unbanked         20 bits，受傷可能掉落
combo            6 bits，連續收集顯示
double_timer     9 bits，60 Hz 倒數
```

同一 frame 的 score pipeline 必須只算一次：

```text
base positive
-> 2x
-> risk >= 64
-> clone（只套彼特幣）
-> multiplier cap 8x
-> saturation
```

負分獨立扣，最低 0。

### Step 8：依序加入技能

推薦順序：

1. heal：最簡單的 saturation。
2. shield：一次性狀態與碰撞優先序。
3. ghost：碰撞 bypass timer。
4. 2x：計分 pipeline。
5. magnet：逐 slot position update。
6. flight：物理模式切換、stage 3 鎖、post-flight landing 與 INVERT 優先序。
7. mirror：renderer / spawn side。
8. gravity invert：最容易產生座標與碰撞 bug。
9. clone：重用 sprite，不新增完整 ROM。

每加一項就補：

- activate。
- 未 ready 重觸。
- duration。
- expiry。
- reset。
- pause freeze。
- collision conflict。
- Browser parity。

### Step 9：最後才接 renderer

先用 state test 證明規則，再畫畫面。

Renderer 順序建議：

```text
procedural forest background
-> path / blanking drop descriptors
-> player/item/obstacle ROM address + hit
-> synchronous 4bpp ROM
-> transparent overlay / clone tint / flash
-> shield / magnet / flight effects
-> HP / risk / score HUD
-> TITLE / RESULT message
-> 4-bit palette to RGB888
```

每加入同步 ROM，都重新檢查 pipeline delay。

### Step 10：決定素材要 ROM 還是程序式

素材規格見 [art/README.md](art/README.md)。硬規則：

- 大型 key art 不進 FPGA。
- 大型 gameplay 背景仍由 Browser 用 PNG、FPGA 用程序式 320×240 scene。
- 本版已把松鼠、13 種物件和 4 種障礙做成共享 16 色 4bpp `.mem`。
- source chroma 不覆寫；去背 normalized RGBA 和 fixed-size atlas 分層保存。
- index 0 固定透明，frame order 和 source SHA-256 寫入 metadata。
- converter 必須支援 `--check`，Python/Verilog palette 必須逐 index 同步。
- source 是高解析寫實毛髮，因此使用 alpha-weighted deterministic downsample；
  不把縮小演算法含糊寫成「隨便 nearest-neighbor」。
- 正式 P&R 必須看到三份 logical ROM 確實載入；擴充前曾 inference 成四顆
  pROM／BSRAM（松鼠 2、道具 1、障礙 1），合計 BSRAM 4/10。本輪須重新
  核對實際 inference，且 log 不能有 `.mem` open/initialization error。
- 無論是否使用 ROM，都要產生 RTL frame，不能只看 Browser PNG。

---

## 8. 測試不是最後一關，而是開發方法

目前可以直接重跑：

```bash
cd /path/to/tsic-fpga-projects/tsic-game-t3-g01-a-bit-nut-rush

make asset-check      # normalized PNG → atlas/.mem byte-exact freshness
make test             # Browser + RTL units + fast/full-spec Verilator smoke
make rtl-frame-all    # 13 個 640×480 RTL scenes，含世界與一／二段跳
make fpga-build       # 官方 Gowin 三鍵 production P&R + timing + bitstream
make fpga-build-5btn  # 可選；保留的五鍵 reference profile
make rtl-play         # 快速可互動的三鍵 production-core RTL 虛擬板
make rtl-play-full-spec       # 完整 800×525 + 正式 debounce 虛擬板
make rtl-play-full-spec-smoke # 12-frame pixel/input/jump contract
```

2026-07-27 runner-world 最新實際結果：

```text
8-pose squirrel / 16-item / 4-obstacle freshness       PASS
Browser chained/double-jump deterministic smoke        PASS
three-button adapter / sequential BCD                  PASS / PASS
sprite pROM / 640×480 timing / state gameplay          PASS / PASS / PASS
complete video core with synchronous overlay           PASS
13 scenes × 307,200 active RTL pixels                  PASS
Verilator fast 3-button production-core board          PASS
full-spec 12-frame/reset/debounce/timing/jump contract PASS
full-spec frame/active/HS-low/VS-low clocks            420000 / 307200 / 50400 / 1600
Gowin Logic / Register / CLS                           81% / 27% / 89%
Gowin BSRAM / DSP                                      4/10 / 0/16
Pixel / serializer Fmax                                33.985 / 596.019 MHz
setup / hold endpoints / TNS                           0 / 0 / 0.000 ns
worst setup / hold slack                               +6.259 / +0.552 ns
recovery / removal                                     +0.567 / +2.289 ns
unplaced cells                                         0
```

### 8.1 Unit test 順序

```text
input mapper
-> state/FSM
-> pixel-clock jump pending
-> chained/double-jump stage physics
-> collision
-> skill timers
-> score priority
-> spawn distribution
-> BCD
-> video timing
-> synchronous sprite ROM samples
-> sprite overlay/full video
-> full video compile
```

### 8.2 每個技能的 deterministic tests

以 shield 為例：

1. pickup 後 shield=1。
2. 無碰撞時保持。
3. 碰撞時 shield 清除、HP 不變。
4. shield 與 heal 同拍的規則。
5. ghost 開啟時碰撞不消耗 shield。
6. reset / restart 清除。
7. TITLE / RESULT 不觸發。

### 8.3 Browser test

Browser 是 semantic mirror，不是硬體證據。

要測：

- JavaScript syntax。
- 固定 seed。
- 角色物理常數和 RTL 相同。
- hitbox 和 RTL 相同。
- score priority 相同。
- 桌面和 mobile viewport。

本版已在 1280×900 與 375×812 viewport 檢查；mobile 三鍵沒有 overflow，
BTN3 可以從 TITLE 進 PLAY，console 為 0 errors / 0 warnings。

### 8.4 RTL frame

RTL frame dump 會抓到 Browser 不會有的問題：

- ROM latency。
- sprite 向右偏一 pixel。
- 透明色錯誤。
- palette table 不同步。
- HUD ghost。
- `tuser` / valid pipeline 錯位。

本版實際輸出：

```text
title
play
jump1
jump2
skills
mirror
invert
course
platform
gap
rain-road
pause
over
```

13 張都必須恰好有 307,200 active pixels；`jump1`、`jump2` 另外讓人目視
確認 frame 4/5 沒有因 address 或 ROM latency 互換。`skills` 同時顯示
shield、flight、magnet、clone、ghost 與 2x；`course/platform/gap/rain-road`
則檢查低高平台、洞口和密集落物／路面物；
contact sheet 在 `art/rtl-preview/contact-sheet.png`。

### 8.5 Synthesis 與 P&R

三個名詞：

- **Synthesis：** 把 RTL 轉成 LUT、register、RAM 等邏輯網路。
- **Placement：** 決定每個 cell 放在晶片哪裡。
- **Routing：** 決定 cell 之間用哪些實體線路。

RTL simulation 通過，不代表 P&R 一定放得下或跑得夠快。

### 8.6 Timing report

至少確認：

```text
pixel Fmax >= 25.2 MHz
setup violated endpoints = 0
hold violated endpoints = 0
TNS = 0
recovery/removal 沒有負 slack
unplaced cells = 0
所有 clocks 有被約束
```

建議安全目標：

```text
pixel Fmax >= 30 MHz
Logic / CLS <= 90%
BSRAM <= 8
```

Logic 未滿不代表 placement 一定成功；CLS、register、BSRAM、DSP 和 routing
壓力都要看。

runner-world 最新報告為 Logic 3716/4608（81%，其中 3174 LUT + 542 ALU）、
CLS 2033/2304（89%）、Register 932/3573（27%）、BSRAM 4/10 pROM、
DSP 0/16。Pixel Fmax 33.985 MHz；126 MHz serializer domain 的報告 Fmax
為 596.019 MHz。setup/hold violated endpoints 都是 0，最差 setup/hold
slack 為 +6.259/+0.552 ns，TNS=0，recovery/removal 為
+0.567/+2.289 ns，unplaced cells=0。

四顆 pROM 的來源也必須能從 synthesis report 追回：

```text
squirrel 8192×4  -> 2 BSRAM
items    4096×4  -> 1 BSRAM
obstacles4096×4  -> 1 BSRAM
```

更舊程序式素材版的 `BSRAM 0/10`、Logic 3697、Fmax 32.305 MHz，以及上述
sprite/double-jump 報告都不是 runner-world source 的最新報告，不能貼回
新版 release。第一版 renderer 曾因 5889 Logic
放不下，第二版曾只有 18.468 MHz；詳細演進見 `OPTIMIZATION_LOG.md`。

### 8.7 實體板

上板前：

1. 確認沒有人使用共享 Tang Nano 4K。
2. 取得 `/tmp/tsic2026-board.lock`。
3. 先寫可逆的 SRAM。
4. 不明確要求時不要寫 Flash。
5. 驗收 HDMI、按鍵、長按、短按、reset 和實際手感。

Browser、RTL frame、實體板三種驗證不能互相取代。

2026-07-27 實際依此順序完成 official run 2 SRAM smoke，再在使用者明確
要求永久保存後執行 official run 6 embedded Flash Erase／Program／Verify：

```text
GW1NSR-4C / JTAG ID 0x100981b
SRAM 100% Finished
User Code 0x00007115 / Status 0x0003F020
Flash Erase / Program / Verify 100%
Verify Success / Status 0x0001F020
```

USB Video 的 640×480 TITLE 與 RTL reference 目視一致，實體證據位於
`build/physical-board/bit-nut-flash-title.png`，SHA-256 是
`5b6dc6e13df962922d82164bdef295af0d30a4f3fbaec08993084005fb2c405f`。
持有本專案 `/tmp/tsic2026-board.lock` 時可執行：

```bash
./run-physical-capture.sh
```

這個 helper 只用 ffplay 開啟 `USB Video:none` 的 640×480 live capture，
不會燒錄；它會拒絕其他專案的 lock，並只在關閉時釋放內容仍完全相同的
本專案 lock。本輪 live physical capture 已開啟。這次仍未操作
BTN1–BTN3／chord，也沒有真正斷電冷開機或跑長時間 HDMI，因此狀態只能是
`hardware-smoke-pass / buttons+cold-boot pending`。

### 8.8 從模擬到實板，應該照哪一層測？每層又不能證明什麼？

不要只寫「模擬通過」。請在驗證紀錄中明確指出是哪一層：

| 層與命令 | 這一層真的執行 | 可以證明 | 仍不能證明 |
|---|---|---|---|
| `make asset-check` | 重算 normalized RGBA 的 crop、palette、PNG、metadata、`.mem` expected bytes | atlas frame order、word count、source hash、輸出沒有 stale | 去背是否美觀、Gowin 是否 inference BSRAM |
| `make browser-test` | Node 執行 `sim/model.js` deterministic state | 連跳／二段跳／飛行／反轉／暫停等規則 mirror | Verilog pending latch、nonblocking 同拍語意、ROM latency |
| `make rtl-test` | Icarus 執行 adapter、state、BCD、timing、sprite ROM、full video testbenches | 短按跨 frame capture、`jump_stage`、`.mem` sample、同步 ROM 功能、module 能一起跑 | Gowin cell mapping、placement、HDMI 電氣 |
| `make rtl-frame-all` | production video core 逐 pixel 產 13 張 640×480 PPM/PNG | 真 RTL address、透明 index、overlay priority、RGB/sync pipeline、jump/world frame selection | 即時操作手感、實體 monitor lock |
| `make rtl-play-smoke` | Verilator 執行 production adapter/state/renderer/ROM/overlay | 真 RTL 能互動、reset、三鍵、framebuffer 不黑畫面 | vendor PLL/OSER10、差動輸出、實體 bounce |
| `make rtl-play` | 同上，加 SDL Tang Nano 4K 風格可點板面 | 玩家可先試 BTN1/2/3、連跳、二段跳、chord | 它的 PCB 圖不是 SPICE／電氣模型，也沒有真的執行 `.fs` |
| `make rtl-play-full-spec-smoke` | Verilator 逐一執行 reset_sync、3×ff_sync、production 約 4 ms debounce、adapter 與完整 800×525 video core | 4-edge reset release、420,000 clocks/frame、307,200 active、HS/VS width、第一／二跳與第三跳拒絕 | PLL 類比、126 MHz OSER10/TMDS 差動電氣、線材/螢幕 lock |
| `make rtl-play-full-spec` | 同一 full-spec pixel-domain RTL 加上可點 SDL 板面 | 真實 front-end latency 下的三鍵操作與完整 active RGB | 仍不是整板或 `.fs` bitstream emulator；USB-JTAG 也未模擬 |
| `make fpga-build` | 官方 Gowin synthesis、P&R、STA、bitstream | 4 顆 pROM inference、CLS/Logic 放得下、Fmax/slack、pins/top、產生 `.fs` | `.fs` 寫進真 SRAM 後一定能開機、HDMI cable/螢幕一定相容 |
| 實體 SRAM／Flash + HDMI + buttons | Tang Nano 4K、Programmer、線材、螢幕、三顆機械鍵 | JTAG、SRAM、Flash verify、640×480 TITLE 已通過 | BTN1–BTN3/chord、冷開機、長時間 HDMI 尚待 |

特別注意三個常見誤解：

1. Icarus/Verilator 的 `$readmemh` 成功，只證明 functional memory contents；
   Gowin report 顯示 4 顆 pROM，才證明它沒有被展開成大量 LUT。
2. Gowin timing 全綠，只證明靜態時序模型；不能模擬 HDMI 線材品質、螢幕
   tolerance 或按鍵實際 bounce。
3. full-spec SDL 左側 active RGB 來自 production RTL，且確實跑完整 800×525
   pixel-domain timing；右側可點 PCB 仍只是操作介面，不是 Tang Nano 4K 的
   USB-JTAG、PLL analog behavior、126 MHz OSER10 或 pin 電氣模擬。

上板仍要先寫可逆 SRAM，不要因為有新 `.fs` 就自動寫 Flash；本輪是在
SRAM 與 TITLE smoke 通過、且使用者明確要求後才寫 Flash。完整實體驗收仍
至少包含：冷 reset、TITLE、短 BTN3、按住連跳、空中 release/re-press
二段跳、第三跳拒絕、飛行 stage 3、INVERT、PAUSE resume、三鍵 chord、
HDMI 長時間穩定和所有 sprite atlas frame。

---

## 9. 初學者最常見的錯誤

### 錯誤 1：只要畫面看得到就算完成

可能只有 Browser 正確，RTL 的 ROM latency、HDMI 或按鍵仍有問題。

### 錯誤 2：把另一個完整遊戲複製後改名字

這會失去官方基底、組員內容和參考方法之間的 lineage。T3-A 只移植最小方法，
並重新命名、重接 state、renderer 和 tests。

### 錯誤 3：一次套所有官方 skill patches

原 patches 是單技能示範，不保證可疊。多技能需要共同 timer、score pipeline 和
priority。

### 錯誤 4：在 pixel clock 更新遊戲

會讓角色以數百萬次／秒更新。遊戲使用 frame tick。

### 錯誤 5：ROM address 對了，圖卻偏一格

同步 ROM 晚一拍；hit、local coordinate、背景和 metadata 必須一起 pipeline。

### 錯誤 6：同一個 register 在一個 always block 被寫很多次

同拍事件可能互相覆蓋。先算 next state，再只 commit 一次。

### 錯誤 7：把 `for` 當成免費的軟體迴圈

combinational `for` 可能複製大量硬體。用 slot scanner/time-multiplex。

### 錯誤 8：混用 640×480 和 320×240

座標、速度、hitbox 和 sprite 大小全部會錯。T3-A gameplay 固定用 logical
320×240。

### 錯誤 9：直接手改 `.mem`

下一次 converter 重跑就會消失，也無法證明來源。應改 source PNG 或 converter。

### 錯誤 10：Gowin 顯示成功就相信 `.fs`

還要檢查 log：

- ERROR。
- `Cannot open file`。
- memory initialization failure。
- unconstrained clock。
- unplaced cells。
- setup / hold / recovery / removal。

### 錯誤 11：按 VS Code Run 只想測試編譯

官方 `run.ps1` 會接著呼叫 Programmer。共享板未取得使用權時不要執行。

### 錯誤 12：修改 CST pin 來「試看看」

pin constraint 錯誤可能造成按鍵失效、電壓設定錯誤或 I/O 衝突。只使用正式
硬體規格。

### 錯誤 13：只在 `frame_tick` 看 BTN3 level

短按可能整段發生在兩個 frame ticks 中間。要在 pixel clock 用
`jump_sampled/jump_pending` 捕捉，再由 60 Hz FSM 消費；Browser 的 event
listener 不能代替 RTL test。

### 錯誤 14：用 `jump_count++` 就以為完成二段跳

還要定義 release/re-press、第三按拒絕、landing re-arm、按住連跳、
variable-height ownership、飛行後鎖定、INVERT surface 和 PAUSE resume
優先序。`jump_stage` 是規格，不只是計數值。

### 錯誤 15：看到透明 PNG 就直接送進 `$readmemh`

PNG 是壓縮影像檔，RTL ROM 需要固定 word order。必須經 deterministic
converter 變成 4-bit indices，固定 index 0 透明，並用 metadata/hash、
`make asset-check` 和 `sprite_rom_tb` 證明 frame/address 沒漂移。

---

## 10. 每次修改都要留下的 change record

建議在 `INTEGRATION_NOTES.md` 追加：

```text
Date:
Requirement:
Baseline/reference:
Files changed:
Exact module/block:
Why hardware needed:
State/registers added:
Priority and reset behavior:
Browser parity change:
Tests added:
Resource/timing result:
Known gaps:
```

範例：

```text
Date: YYYY-MM-DD
Requirement: 加入一次性防護罩
Reference: official invincible patch lifecycle；未直接套 patch
Files changed:
  - fpga/src/game/bit_nut_defs.vh: 新增 BN_ITEM_SHIELD type
  - fpga/src/game/bit_nut_state.v: collision priority
  - fpga/src/video/bit_nut_renderer.v: cyan outline
  - fpga/tests/state_gameplay_tb.v: shield collision/reset tests
Hardware reason:
  - 只增加 1-bit shield register
  - renderer 用程序式 outline，不增加 sprite ROM
Priority:
  ghost > shield > HP damage
Verification:
  [執行後填入 unit test 與 Gowin P&R 結果]
```

這次連跳／二段跳的 record 應寫成：

```text
Requirement:
  BTN3 短按不漏；按住落地連跳；release/re-press 二段跳；拒絕三跳
Files/modules/signals:
  - fpga/src/game/bit_nut_state.v:
      jump_sampled, jump_pending, jump_press_event,
      jump_stage[1:0], jump_hold_active, jump_started_work
  - fpga/src/video/bit_nut_video_core.v:
      jump_stage / player_falling 接到 renderer
  - fpga/src/video/bit_nut_renderer.v:
      stage 1/2/3 選 frame 4/5/3，fall 選 frame 6
  - sim/model.js + sim/game.js:
      jumpStage semantic mirror + Browser pending Set
  - fpga/tests/state_gameplay_tb.v + tests/simulator_smoke.cjs:
      short pulse、first/second/third、held landing、invert、flight、pause
Priority:
  PAUSE > flight > invert expiry > ordinary jump physics
Resource/timing:
  runner-world 最新結果：Logic 81%、CLS 89%、Pixel Fmax 33.985 MHz
  setup/hold 0/0、TNS 0、recovery/removal +0.567/+2.289 ns
Known gap:
  尚未以實體按鍵驗證短按手感與 debounce threshold
```

素材 record 應寫到「哪個 source 變成哪顆 ROM」：

```text
Requirement:
  寫實松鼠、彼特幣/技能物件、障礙透明 sprite
Files/data:
  - art/source/*-v3-chroma.png: 不覆寫的 RGB 綠／洋紅幕 source
  - art/generated/*.png: normalized RGBA
  - fpga/tools/build_sprite_atlases.py: deterministic conversion
  - fpga/src/assets/*.mem: 8192 + 4096 + 4096 個 4-bit words
  - bit_nut_index_rom.v: synchronous pROM
  - bit_nut_sprite_overlay.v: delayed hit/scene + transparent priority
  - bit_nut_video_core.v: RGB/DE/HS/VS alignment
Verification:
  make asset-check；sprite_rom_tb；full_video；RTL frame；Gowin P&R
Resource/timing:
  runner-world BSRAM 4/10（squirrel 2 + items 1 + obstacles 1）
  CLS 89%；Pixel Fmax 33.985 MHz；setup/hold 0/0
Known gap:
  640×480 實體 TITLE 已與 RTL reference 目視一致；完整 gameplay sprites、
  真正斷電 cold boot 與長時間 HDMI 仍待驗證
```

這樣報告中的「改了哪裡」會有可核對的工程證據，而不是只寫「加入防護罩」。

---

## 11. 目前可重現的差異檢查

在 workspace root：

```bash
baseline=/path/to/tsic-fpga-projects/tsic-proj2-coin-original
project=/path/to/tsic-fpga-projects/tsic-game-t3-g01-a-bit-nut-rush

git -C "$baseline" show -s \
  --format='%H %cs %s' \
  432e9ace9683961aff70fc0005bb98091c9a4419

while IFS= read -r tracked_file; do
  if ! cmp -s "$baseline/$tracked_file" "$project/$tracked_file"; then
    printf '%s\n' "$tracked_file"
  fi
done < <(git -C "$baseline" ls-files)
```

本教學版本預期只輸出：

```text
README.md
```

因為迴圈只比較「官方原本追蹤的檔案」，新建的 `fpga/`、`sim/`、`rtl-sim/`
不會列出；它的目的正是證明官方檔案沒有暗中被換掉。

原始 submission checksum：

```bash
cd /path/to/tsic-fpga-projects/cohorts/t3/group-01/a
shasum -a 256 -c SHA256SUMS
```

預期：

```text
submission/brief-2026-07-27.md: OK
```

這些命令只能證明檔案 lineage；不能取代 gameplay test、P&R 或上板。

要為目前 production source 重新計算 SHA，可用：

```bash
cd /path/to/tsic-fpga-projects/tsic-game-t3-g01-a-bit-nut-rush
shasum -a 256 \
  fpga/tools/build_sprite_atlases.py \
  fpga/src/top.v \
  fpga/src/game/bit_nut_state.v \
  fpga/src/assets/bit_nut_squirrel_8x32_4bpp.mem \
  fpga/src/assets/bit_nut_items_16x16_4bpp.mem \
  fpga/src/assets/bit_nut_obstacles_4x32_4bpp.mem \
  fpga/src/video/bit_nut_index_rom.v \
  fpga/src/video/bit_nut_renderer.v \
  fpga/src/video/bit_nut_sprite_overlay.v \
  fpga/src/video/bit_nut_palette.v \
  build/gowin_bit_nut/impl/pnr/bit_nut.fs
```

擴充前 bitstream 最後一行曾是：

```text
935d791a6dd5b45a3563eb4ffec65c1838b08be26934a633756c503e0ad8ccb2
```

runner-world extension 已修改 state/renderer，所以這個 SHA 只可拿來辨認
舊 draft。最新 bitstream SHA-256 是：

```text
feb0558b19df354480cae216b5d6cf4a1b7a79d832e1722e0df92803329aca80
```

---

## 12. 完成定義與現在的位置

| Gate | 目前狀態 |
|---|---|
| 組員原始內容與 SHA-256 | 完成 |
| Chroma source、normalized RGBA 與 metadata lineage | 完成 |
| runner-world Browser 規則與 deterministic smoke | PASS |
| input/jump/skills/world/BCD/sprite/video tests | PASS |
| 含同步 ROM/overlay/terrain 的 full video core | PASS |
| runner-world RTL scenes | 13/13 PASS 並已目視檢查 |
| 三張 `.mem` byte-exact freshness | 完成；`make asset-check` |
| fast Verilator + SDL production-core 虛擬板 | PASS；4 frames |
| full-spec pixel-domain reset/debounce/800×525 contract | PASS；12 frames |
| Gowin synthesis、P&R、timing | PASS |
| Logic/CLS/BSRAM/DSP gate | 81% / 89% / 4/10 / 0/16，PASS |
| Pixel Fmax、setup/hold/TNS/recovery/removal | 33.985 MHz、0/0、0、+0.567/+2.289 ns |
| top、CST、SDC、source/bitstream hash | `BUILD_SHA256SUMS` PASS |
| Windows 實跑（若第三梯次要求） | 尚待確認／尚未執行 |
| 實體 JTAG、SRAM、Flash verify | PASS；`0x100981b`、run 2／run 6 100% |
| 實體 HDMI TITLE | PASS；USB Video 640×480，與 RTL reference 目視一致 |
| BTN1–BTN3/chord、冷開機、長時間 HDMI | 尚未執行 |

所以目前正確狀態是：

```text
hardware-smoke-pass
/ buttons+cold-boot pending
```

這表示玩法、RTL 接線、Browser、RTL unit/full-video/frame、fast/full-spec
Verilator、正式 P&R，以及 JTAG／SRAM／Flash verify／HDMI TITLE smoke 都
已完成。仍要補實體 BTN1–BTN3／chord、真正斷電冷開機與長時間 HDMI；
全部通過後才能改成 `hardware-ready / final`。

---

## 13. Runner-world 擴充完整實作導讀

這一章專門回答：「為了讓掉落更多、道路有東西吃、障礙有高有低、能站平台、
會掉進鴻溝，究竟改了哪個檔案的哪一部分？為什麼硬體要這樣設計？」

先看需求如何翻成硬體：

| 使用者說法 | 遊戲規格 | RTL 表示 |
|---|---|---|
| 下雨物件更多 | 兩／三枚一組，組內隔一個空 frame，組後休息 16..31 frames | `rain_burst_remaining` + 既有 `spawn_counter` |
| 路上有東西可以吃 | 同時最多一枚 coin/gold/plus 沿 y=192 向左 | `ground_slot_valid + ground_slot_index` 唯一 owner |
| 障礙有高有低 | 低矮、直立高物、空中危險有不同 AABB | 仍只有一份 `obstacle_active/x/type`；functions 依 type 給 y/w/h |
| 有平台可以走 | 低、高平台只從上方承接下降中的松鼠 | `terrain_active/x/type/left` + swept landing |
| 有鴻溝 | 洞內沒有地面支撐，掉到底扣血後安全重生 | gap overlap + signed Q4 `fall_pending` |
| 像跑跑薑餅人加瑪利歐 | 自動捲動、掉落收集、地面／高空路線與跳台 | Q4 二段跳 + terrain/obstacle arbitration |

最重要的硬體取捨是：**增加世界變化，不等於無限制增加物件數或圖片 ROM。**
本輪重用原來 8-slot time-multiplex datapath、單一障礙 state、單一地形
descriptor 和程序式 renderer。

### 13.1 官方基底到底改了什麼

官方基底 commit 仍是：

```text
tsic-proj2-coin-original
432e9ace9683961aff70fc0005bb98091c9a4419
```

官方 `src/` 與 `hdmi_coin.gprj` 沒有為這次需求被改寫；官方 Windows
`.vscode/*.ps1` 則以 byte-exact 形式保存在
`windows/original-baseline/`。根目錄 active `.vscode` 依使用者後續要求
改接 current T3-A。T3-A production source 仍在自己的 `fpga/`，Browser
mirror 在 `sim/`。也就是說，「相對原始專案的修改」是新增一條獨立
production tree 與可攜入口，不是把官方 `game_ctrl.v` 改到看不出原貌。

本輪 runner-world 實際涉及：

```text
fpga/src/game/bit_nut_defs.vh
fpga/src/game/bit_nut_state.v
fpga/src/video/bit_nut_video_core.v
fpga/src/video/bit_nut_renderer.v
sim/model.js
sim/game.js
tests/simulator_smoke.cjs
fpga/tests/world_gameplay_tb.v
```

本章只說明這些 production／mirror／test 檔案的責任；美術 atlas、三份
`.mem`、palette、CST、SDC、PLL 和 TMDS 沒有因地形多一張新圖。

### 13.2 `bit_nut_defs.vh`：先固定共同語言

這個 header 新增四個 2-bit terrain IDs：

```text
0 低平台
1 高平台
2 窄鴻溝
3 寬鴻溝
```

為什麼只需要 2 bits？四種狀態剛好是 `2^2`。這些 `define` 是 compile-time
常數，本身不會合成成四個 registers；真正保存目前種類的是 state 裡的
`terrain_type[1:0]`。

幾何契約固定為：

| 類型 | 寬度 | top |
|---|---:|---:|
| 低平台 | 64 logical pixels | y=176 |
| 高平台 | 64 logical pixels | y=144 |
| 窄鴻溝 | 48 logical pixels | 不適用 |
| 寬鴻溝 | 64 logical pixels | 不適用 |

寬度不是隨便取整：三種普通 feature 都是 64，窄洞是 `64-16=48`。
`terrain_width_for` 因此只需判斷「是不是窄洞」，不用四路寬度 mux。

角色 gameplay hitbox 是 `20×24`，一般地面上的角色 top 是 y=184，地面視覺
從 y=206 附近開始。這些全部是 320×240 logical 座標；HDMI 最後才 2× 放大。

### 13.3 `bit_nut_state.v` 新增了哪些 state

module output 新增：

```verilog
output reg        terrain_active;
output reg [9:0] terrain_x;
output reg [1:0] terrain_type;
output wire [9:0] terrain_left;
```

內部新增的主要 registers：

| register | 寬度 | 功能 | reset/restart |
|---|---:|---|---|
| `rain_burst_remaining` | 2 bits | 本組還剩幾枚雨滴 | 0 |
| `terrain_gap` | 8 bits | 距下一個大型地形的 frame 數 | base value |
| `fall_pending` | 1 bit | signed Q4 已低於畫面，等待 hazard resolver | 0 |
| `on_platform` | 1 bit | 目前 surface 是平台而非主地面 | 0 |
| `ground_slot_valid` | 1 bit | 目前是否有唯一道路 owner | 0 |
| `ground_slot_index` | 3 bits | 指向 8 slots 其中一格 | 0 |

road owner 是很典型的硬體節省方式。若另外建立
`road_valid/road_x/road_y/road_type`，就會多出另一套生成、移動、碰撞與
renderer 接線。若為每格加 grounded flag，則需要 8-bit one-hot flags 加
reduction tree。因規格已保證同時最多一枚路面物，現在只需 1-bit valid 加
3-bit index，其他座標、種類、valid、磁鐵與碰撞都重用既有 slots。

掃到每格時只比較：

```verilog
scan_slot_grounded =
    ground_slot_valid && scan_index == ground_slot_index;
```

`has_grounded` 可直接等於 `ground_slot_valid`，不必再 OR-reduce 八個 bits。
只要 valid 為 1，新物件就不再成為道路 owner。

### 13.4 25.2 MHz pixel clock 和 60 Hz `frame_tick`

初學者很容易把兩種時間混在一起：

```text
25.2 MHz clk_pixel：
  掃 HDMI pixel
  捕捉 BTN3 短 edge
  跑 slot 0..7 的多拍 FSM
  讀同步 sprite ROM

60 Hz frame_tick：
  玩家物理前進一格
  terrain/obstacle 左移 2 或 3 pixels
  timer 減一
  開始一輪 slot scan
  spawn counter 減一
```

一個 VGA frame 有：

```text
800 clocks/line × 525 lines = 420,000 pixel clocks
```

而掃 8 slots 每格兩拍只需要 16 clocks，再加 pickup/resolve/spawn 幾拍。
因此可以在兩個 `frame_tick` 之間用同一份 datapath 逐格工作；不必把八個
AABB、八個磁鐵和八個計分器全部平行展開。

PAUSE 的規格也因此清楚：pixel timing 不能停，否則螢幕失去同步；但 gameplay
在 PAUSE 不啟動物理、terrain、obstacle、slot scan、spawn 或技能 timer。

### 13.5 Q4 重力、第一跳、二段跳和連跳

Q4 表示「整數座標乘 16」：

```text
ground top = 184 × 16 = 2944
ceiling top =  32 × 16 =  512
gravity     = +6 Q4/frame = 0.375 pixel/frame²
jump vy     = -76 Q4/frame = -4.75 pixels/frame
```

畫面 y 向下增加，所以正常跳躍速度是負數，重力是正數。每 frame：

```text
vy_next = vy + 6
y_next  = y + vy_next
```

`jump_stage` 不是單純的「跳了幾次」：

| stage | 意義 |
|---:|---|
| 0 | 在有效 surface，第一跳可用 |
| 1 | 已離地／第一跳已花掉，release 後可二段跳 |
| 2 | 二段跳已花掉，第三次空中按壓拒絕 |
| 3 | 飛行或飛行結束後鎖定，落地才恢復 |

BTN3 一直按住跨過落地會在下一個 frame 自動第一跳，所以有連跳；第一跳後
必須放開再按才是第二跳。短 press 可能完全落在兩個 60 Hz ticks 之間，因此
`jump_pending` 要在 pixel clock 捕捉 edge，再交給 frame-domain 物理消費。

平台 landing 把 `jump_stage` 清回 0，因為平台是真 surface。走下平台或踏入
洞口時，如果玩家尚未在同拍起跳，stage 由 0 變 1，仍留下二段跳那一次空中
補救。這是遊戲手感的刻意選擇，不是硬體自動產生的行為。

### 13.6 更密的「物件雨」仍只有 8 slots

初始 `spawn_counter` 縮短為 6 frames，之後使用 burst：

```text
第一枚
-> 等一個空 frame
-> 第二枚
-> 某些 burst 再等一個空 frame
-> 第三枚
-> 休息 16..31 frames
```

`rain_burst_remaining` 只有 2 bits，因為最大只需要表示 0、1、2。每次
`spawn_pending` 仍只寫一個 `free_index`；如果 pool 已滿，就不覆寫有效格。
這保留了固定資源上限：

```text
最多 8 個有效物件
不因遊戲跑久而增加 registers
不因畫面更密就新增第 9、10、11 個 collision unit
```

天空物每 frame y+2，並在交錯 frame x-1，形成斜向雨；burst 中的初始 x/y
也稍微錯開，避免三枚完全重疊。相同 LFSR seed 仍應產生相同序列，方便
Browser 和 RTL deterministic comparison。

### 13.7 路面可吃物的生命週期

生成時若：

```text
沒有既有 grounded item
AND random 選中道路分支
```

就把 free slot 設成：

```text
ground_slot_valid = 1
ground_slot_index = free_index
x = 310
y = 192
type = coin / gold / plus
```

逐 slot 移動拍按以下優先序：

```text
magnet 命中
  -> x/y 朝玩家移動
  -> ground_slot_valid 清 0
else if scan_index 是 ground_slot_index
  -> y 固定 192
  -> x 隨道路左移
  -> 若中心進入 gap：ground_slot_valid 清 0，y 改 194
else
  -> 一般天空／下墜物：y + 2，交錯 frame x - 1
```

若 owner 被吃掉、移出畫面或 slot 被回收，也必須清
`ground_slot_valid`；否則 index 仍指向已無效的格子，後續永遠生成不了新的
路面物。reset/restart 則同時把 valid 清 0、index 回 0。

第二拍再用 registered 新座標做 AABB。如果第一拍移動和第二拍碰撞沒有拆開，
magnet mux、座標加減、slot select、AABB 和 `slot_valid` clock-enable 可能
串成很長的 combinational path。

### 13.8 高、低與空中障礙

障礙沒有變成四個同時存在的 modules。state 仍只有：

```text
obstacle_active
obstacle_x
obstacle_type[1:0]
```

`obstacle_width_for`、`obstacle_height_for`、`obstacle_y_for` 依 type 產生
幾何；state 用它做碰撞，renderer 用相同規格畫 sprite。這能避免「看起來在
y=148，碰撞卻仍在地面」的視覺／規則分裂。

設計意圖：

- 低障礙：要提早小跳。
- 高障礙：需要較完整的第一跳或二段修正。
- 空中障礙：地面路線安全，跳得太高才危險。

上下顛倒時 `obstacle_y_for` 也要依 active surface 轉換，不能只把 sprite
上下翻轉而碰撞盒不動。

### 13.9 單一 terrain descriptor 怎麼表示整段世界

`terrain_x` 的語意是「右邊界」，不是常見的左上角：

```text
width = terrain_width_for(type)
left  = max(0, terrain_x - width)
有效範圍 = [left, terrain_x)
```

RTL 把這個 clipped left edge 直接輸出為 `terrain_left[9:0]`。physics 與
renderer 都讀同一條 wire，不在兩個 module 各做一次 variable-width
subtract；這是最新 P&R 優化後的共享 datapath。

生成時：

```text
terrain_x = 319 + width
```

所以整段 terrain 起初位於畫面右外側。每 frame 減少 2；高風險減少 3。
只有右邊界走到 0 附近、整段尾巴完全離開畫面後才清 active。

為什麼同時只放一段大型地形？Tang Nano 4K 不適合為任意長 tile map 保存
大量 per-tile state；單一 descriptor 已能建立高低路線與跳躍節奏，也讓平台
支撐、洞口、renderer 和 scheduler 都可用少量比較器共享。

### 13.10 平台落地不能只寫「y 大於平台 top」

錯誤寫法：

```text
if player_bottom >= platform_top:
    land
```

它會讓玩家從平台下方上升時被吸到平台頂，也可能在高速下降時穿過平台。
正確的 one-way swept landing 同時看前後兩個位置：

```text
水平重疊
AND 正在下降
AND previous_bottom <= platform_top
AND current_bottom  >= platform_top
```

`previous_bottom` 使用 register 中上一 frame 的 `player_y_q4`；
`current_bottom` 使用加入 gravity/velocity 後的 `y_work`。成立後：

```text
player_y_q4 = (platform_top - 24) << 4
player_vy_q4 = 0
on_surface = 1
on_platform = 1
jump_stage = 0
```

平台向左移，松鼠仍可能從右端走下去。因此每 frame 還要以 post-input
`player_x_work` 重算水平 overlap。若上一 frame 在平台、這一 frame 已離開，
就清 `on_surface/on_platform`，不能讓角色浮在空中。

### 13.11 鴻溝最容易發生的 signed/width bug

鴻溝內不能套一般地面 clamp：

```text
if y >= ground and NOT gap_under_player:
    clamp to ground
```

踩空後 y 會超過 239。如果先把 Q4 y 截成 8-bit pixel y：

```text
256 -> 0
```

角色就可能從畫面頂端冒回來。因此 state 保留較寬的 signed `y_work`，在
截斷前比較：

```verilog
y_work >= 14'sd3584
```

3584 是 `224 << 4`。達到後只先設 `fall_pending`；真正扣血、散落分數與
重生放在 shared resolver，與障礙傷害共用清楚優先序。

掉坑的保護規則：

```text
flight：不會落入一般掉坑分支
inv_timer != 0：只重生，不扣 HP
shield == 1：消耗 shield，只重生
普通狀態：HP - 1，unbanked 掉一半，risk - 24，最多散落三枚
ghost：不保護洞
```

`ghost` 若同時保護鴻溝，就會變成「障礙無效 + 地形無效」兩種技能，違反
原本規格。技能名字、priority 與 test 必須一致。

### 13.12 地形與障礙為什麼需要 arbitration

障礙生成倒數和 terrain 生成倒數可能同一 frame 歸零。如果兩邊各自看到
「目前沒有 active」，nonblocking assignments 可能讓兩者同時生成，造成：

- 樹樁在洞中央懸空。
- 地面障礙塞入平台內。
- 玩家沒有可理解的安全路線。
- Browser 和 RTL 因更新順序不同而分歧。

目前規則：

```text
terrain due 與 obstacle due 同拍 -> terrain 優先
terrain active                   -> obstacle retry 12 frames
obstacle active                  -> terrain retry 12 frames
items                            -> 可與兩者共存
```

這個 priority 應由 deterministic test 直接讓兩個 counter 同時為 0，再檢查
輸出；不能只玩幾局「好像沒看過重疊」就算通過。

### 13.13 Renderer 每條 scanline 只留三個物件

gameplay 可以有 8 個 valid slots，但 Tang Nano 4K 的 active pixel path 不適合
每 pixel 平行比較八套：

```text
pixel_x = 641..648（physical horizontal blanking）
-> 每 clock 掃一個 slot
-> 判斷它是否碰到下一條 logical scanline
-> 最多保存三個 descriptor
```

descriptor 只需保存：

```text
x
sprite row
item type
```

active x=0..319 時只比較這三個。若罕見地有第四個同列物件，危險 type
（minus/mirror/invert 等）或道路 y≥190 的物件可以取代第三格。這是顯示
priority，不會刪掉 gameplay slot：沒被本列 descriptor 選中的物件仍會移動、
碰撞和在其他 scanline 顯示。

密集雨陣為什麼不直接把 descriptor 改成 8？那會把已經省下來的 active-pixel
比較器又加回去。設計改以斜向 y、同時最多一枚 grounded item 和保留關鍵物件
來維持三格 budget。

### 13.14 平台與鴻溝為什麼不需要新 BSRAM

renderer 不是讀一張 terrain PNG，而是比較座標：

```text
若 world_x 在 gap 範圍：
  y >= ground line 時不畫原道路
  y=206..209 畫紅色 rim，之後畫深色 void

若 world_x 在 platform 範圍：
  y 在 platform_top .. platform_top+7
  依 row 畫頂面、木／石材與陰影
```

平台 top 144 和 176 都是 8 的倍數，因此 renderer 直接比較
`logical_y[7:3] == 18/22`，不用做 `top+height` 的動態加法與上下界比較；
row 內色帶再用低位 `logical_y[2:1]` 選。這會增加少量 scene mux，但不直接
增加圖片記憶體。三份 4-bpp atlas 仍是松鼠、物件和障礙。必須注意：

```text
「沒有新增 ROM」不等於「資源一定不變」
```

terrain comparisons 仍可能影響 Logic、CLS 和 critical path；road owner
雖已縮成 valid+index，也會增加少量 registers、compare 和 enables。因此
最新 BSRAM、Logic、CLS 和 Fmax 都只能由 runner-world P&R 報告確認。

### 13.15 `state -> renderer -> ROM` 的每拍資料流

這條 pipeline 是理解「Browser 看起來對，RTL 圖卻偏一格」的關鍵：

```text
第 N 拍
  state 提供 player/slots/obstacle/terrain
  renderer 依 logical x/y 算程序式 scene color
  renderer 產生 sprite hit + ROM address

第 N+1 拍
  synchronous ROM 輸出 4-bit sprite index
  overlay 同時收到延遲一拍的 hit/scene metadata
  index 0 透明；否則依 squirrel > item > obstacle > scene 合成

後續拍
  palette 把 4-bit index 轉 RGB888
  DE/HS/VS 延遲相同總拍數
```

terrain 是程序式 scene，不需要等 ROM；但它的 scene color 必須和 sprite hit、
`de/hsync/vsync` 一起走相同 pipeline，否則洞口、物件和 HDMI active window
會水平錯位。

### 13.16 Browser mirror 可以證明什麼、不能證明什麼

`sim/model.js` 應和 RTL 對齊：

- terrain type 順序、width/top。
- `terrainX` 同樣表示右邊界。
- 左右輸入後的 x 在同一 frame 用於平台／洞判斷。
- 2/3 枚 burst、路面最多一枚、路面物進洞會下墜。
- 平台 swept landing、掉坑 threshold、shield/inv/ghost priority。
- terrain 與 obstacle 同拍時 terrain 優先。

Browser 可以快速驗證手感、主視覺、鍵盤和手機；它仍是 JavaScript，不會
證明 Verilog width、signedness、nonblocking priority、ROM latency 或 Gowin
timing。最少要分成：

| 層 | 本輪應檢查 |
|---|---|
| Browser deterministic smoke | 同 seed、雨陣密度、道路物、平台／洞、技能 priority |
| RTL unit | `world_gameplay_tb.v` 直接檢查 width/top、AABB、swept landing、signed fall、仲裁 |
| Full video / RTL frame | 地形 ports 接通、洞真的遮掉路面、平台與 sprite pipeline 對齊 |
| fast Verilator + SDL | 用三鍵操作 production state/renderer，檢查手感 |
| full-spec Verilator + SDL | 正式 reset、2-FF、debounce、800×525 pixel timing |
| Gowin P&R | 最新 source 放得下且 25.2 MHz timing 成立 |
| 實體板 | SRAM、真 HDMI、三鍵 bounce/手感 |

### 13.17 三顆按鍵在新地形裡怎麼玩

硬體接線沒有因平台增加新按鍵：

| 板上按鍵 | 新世界中的用途 |
|---|---|
| BTN1 | 左移，調整落平台／避空中障礙的水平位置 |
| BTN2 | 右移，提早進入平台或跨過洞口 |
| BTN3 | 第一跳；放開再按二段跳；按住跨落地可連跳 |
| BTN1+BTN2 短 chord | bank 未保存分數 |
| BTN1+BTN2 45-frame chord | pause |

新增地形更凸顯為什麼 BTN3 edge 要在 pixel clock 捕捉：窄洞前的短按若只在
60 Hz level 取樣而漏掉，玩家會無法理解地掉坑。2026-07-27 已完成實體
SRAM／Flash／TITLE smoke，但還沒有按 BTN1–BTN3；所以正式 debounce 的
數位契約仍由 full-spec 模擬證明，機械按鍵真的彈跳多久、三鍵位置是否好按
與 chord 手感仍待實測。

### 13.18 初學者應照什麼順序閱讀與修改

若要自己重做，不要一次打開整個 `bit_nut_state.v`：

1. 先讀 `bit_nut_defs.vh`，畫出四種 terrain 的 width/top。
2. 在 `bit_nut_state.v` 找 module ports，確認 state 輸出
   `terrain_active/x/type/left`，其中 left 是共用組合結果。
3. 找 `terrain_width_for`、`terrain_top_for`、`obstacle_y_for`，確認 state
   和 renderer 的幾何契約一致。
4. 找 reset、TITLE restart 和 OVER restart，逐一確認新增 registers 都清除。
5. 找 `frame_tick`，依序看 post-input x、Q4 物理、平台 landing、signed fall。
6. 再看 obstacle/terrain scheduler 和 12-frame retry priority。
7. 看 `scan_active` 的 movement/collision 兩拍，追
   `ground_slot_valid/index` 與 `scan_slot_grounded`。
8. 看 `spawn_pending`，追 burst、grounded item 和 free slot。
9. 到 `bit_nut_video_core.v` 確認三個 terrain wires 真的接到 renderer。
10. 到 `bit_nut_renderer.v` 看程序式 terrain，再看 horizontal blanking 的
    三 descriptor replacement。
11. 對照 `sim/model.js`，不要用 JavaScript 寫出 RTL 沒有的任意陣列或物件。
12. 最後讀 deterministic tests；若看不懂規則，先從 test 的 setup/expected
    反推，而不是先猜大 always block。

### 13.19 本輪最容易犯的錯

1. **只畫洞，state 仍把 y clamp 到 ground。** 看起來是洞，實際走過去不掉。
2. **先把 y 截成 8 bits 才判死亡。** y=256 wrap 成 0，松鼠從天空重生。
3. **平台只看 current bottom。** 從下方穿越時被吸上去，或高速下降穿透。
4. **renderer 與 state 各寫一套尺寸。** 畫面障礙高，碰撞盒卻低。
5. **道路物另建一套 pool。** register、碰撞、renderer 和 priority 全部倍增。
6. **雨陣把 8 slots 同時 parallel render。** Logic/CLS 和 timing 可能再次爆掉。
7. **地形和障礙各自生成。** 同拍 nonblocking update 讓兩者重疊。
8. **ghost 也保護洞。** 技能語意從障礙無效偷偷擴成地形無效。
9. **Browser PASS 就宣稱 FPGA PASS。** JavaScript 抓不到 signed width 和 ROM latency。
10. **沿用擴充前 P&R。** `.fs`、resource 和 Fmax 必須綁定目前 source hash。

### 13.20 完整驗證清單與實體 smoke 結果

本輪應依序執行，但文件不預先填 PASS：

```bash
make asset-check
make browser-test
make rtl-test
make rtl-frame-all
make rtl-play-smoke
make rtl-play-full-spec-smoke
make fpga-build
make verify-build
```

本輪實際回填：

```text
Browser/world smoke result: PASS
world_gameplay_tb result: PASS
full_video result: PASS
RTL frame scenes + visual check: 13/13 PASS
fast/full-spec Verilator result: PASS（4 / 12 frames）
Logic / CLS / Register / BSRAM / DSP: 3716 / 2033 / 932 / 4 / 0
Pixel Fmax: 33.985 MHz
setup / hold violations: 0 / 0
TNS: 0.000 ns
recovery / removal: +0.567 / +2.289 ns
unplaced cells: 0
state / renderer source hash:
  450741ab…d2ac / 2e14f195…b3d2
bitstream SHA-256:
  feb0558b19df354480cae216b5d6cf4a1b7a79d832e1722e0df92803329aca80
physical JTAG:
  GW1NSR-4C / ID 0x100981b
physical SRAM:
  official run 2 / 100% Finished
  User Code 0x00007115 / Status 0x0003F020
physical HDMI:
  USB Video 640×480 TITLE / RTL reference 目視一致
physical Flash:
  official run 6 / Erase + Program + Verify 100%
  Verify Success / Status 0x0001F020
```

Tang Nano 4K gate 仍是：

```text
Logic <= 4608
CLS <= 2304
BSRAM <= 10
DSP <= 16
Pixel Fmax >= 25.2 MHz
setup/hold violated endpoints = 0
TNS = 0
recovery/removal 無負 slack
unplaced cells = 0
所有 .mem 確實載入
```

建議安全目標是 Pixel Fmax ≥30 MHz、Logic/CLS ≤90%、BSRAM ≤8；本輪
33.985 MHz、81%/89%、4/10 均已達成。

2026-07-27 的實體 smoke 已證明同一 `.fs` 能經 USB-JTAG 寫入 SRAM，
embedded Flash erase/program/verify 成功，USB Video 也能鎖定 640×480
TITLE。它仍不能證明：

- BTN1–BTN3 bounce、方向、連跳／二段跳與長按手感。
- BTN1+BTN2 的短／長 chord。
- 真正拔除電源再上電後會由 Flash 自動載入目前遊戲。
- HDMI 長時間運作與所有 gameplay/sprite 場景都穩定。

所以「虛擬板用相同規格」的精確說法是：它可執行同一份 pixel-domain
production RTL、正式 800×525 timing、同步/debounce 和三鍵 adapter；它不是
Tang Nano 4K bitstream、封裝、PCB 或 HDMI 電氣 emulator。實體 TITLE smoke
是另一層獨立證據，兩者不能互相取代。

## 14. 把完整專案搬到 Windows：初學者逐步版

這一節專門回答「原本 Run Task 還在嗎？整包放隨身碟，換 Windows 可以
跑嗎？」完整安裝與除錯畫面另見 `README-WINDOWS.md`。

### 14.1 原本檔案與目前檔案的界線

官方原始 Windows workflow 並沒有被刪掉。它逐位元保存在：

```text
windows/original-baseline/.vscode/
windows/original-baseline/hdmi_coin.gprj
windows/original-baseline/run_all_patches.ps1
windows/original-baseline/SHA256SUMS
```

但原始 `run.ps1` 的硬體工作是「開官方 `hdmi_coin.gprj`、編譯舊 `src/`、
programmer run 5」。目前遊戲的 RTL 在 `fpga/`，所以若 active Run Task
完全不改，Windows 會成功地燒入錯的舊遊戲。

因此根目錄 `.vscode/run.ps1` 保留同名入口，內容改接目前 T3-A；original
byte-exact 版本則留在上面的 archive。這是「保留原始」與「目前可以跑」
同時成立的方法。

### 14.2 為什麼不能把 Mac build 資料夾整包拿去 Windows

既有 Mac Gowin build 的 generated project 內含當時的
`/Users/example/...` 絕對 ROM 路徑。直接搬過去，Windows 不可能找到該
路徑。新的 `build-bit-nut.ps1` 每次在 Windows 現場重新做：

```text
專案目前路徑
  -> 找 21 個 fpga/platform + fpga/src 的 .v/.vh
  -> 把三個 .mem 轉成當次 Windows 絕對路徑
  -> 寫入 UTF-8 no-BOM Tcl / staged Verilog
  -> 建立 build\gowin_bit_nut_windows
```

`build/` 不放進 USB ZIP；真正要帶的是可重建 source 與
`prebuilt/bit_nut.fs`。

### 14.3 初學者在 Windows 應照的順序

1. 把 ZIP 從隨身碟複製到 Windows 本機。
2. 完整解壓到 `C:\TSIC\BIT_NUT_RUSH`；不要在 ZIP 裡直接點檔案，也先避免
   空白、中文與過長路徑。
3. 安裝 Gowin Education、Programmer、JTAG driver。
4. 雙擊 `CHECK_WINDOWS.cmd`。檢查三份 ROM、prebuilt hash、21 個 source、
   tasks、original archive 與 Gowin tools。
5. 第一次先執行 `RUN_WINDOWS.cmd -UsePrebuilt`。這只用 run 2 寫 SRAM，
   能把「source build 問題」和「USB/JTAG/HDMI 問題」分開。
6. SRAM 顯示 PASS 後，在 VS Code 執行 `Run Task -> monitor`，再從 Camera
   選取 HDMI 擷取器。
7. 預建版能看到 TITLE 後，再用 VS Code `Ctrl+Shift+B` 跑完整 source build，
   完成後再次執行 `monitor`。
8. 實測 BTN1、BTN2、BTN3、連跳、二段跳與 BTN1+BTN2 chord。
9. 只有確定要斷電保留時才執行 Flash task，並輸入 `FLASH T3-A`。
10. Flash verify 後真正拔除板子電源，再插回做 cold boot。

### 14.4 每個 active Windows 檔案改了哪裡

| 檔案 | 相對官方原版的改動 | 硬體原因 |
|---|---|---|
| `.vscode/tasks.json` | `run` 名稱與預設快捷鍵保留；新增 check/build/prebuilt SRAM/Flash | 避免學生記新的主要入口，同時把揮發／永久操作分開 |
| `.vscode/run.ps1` | 不再 open `hdmi_coin.gprj`；改呼叫 current build 與 run 2 | run 2 只改 SRAM，適合反覆測試；畫面由獨立 `monitor` 開啟 |
| `.vscode/bit-nut-common.ps1` | 固定 device `GW1NSR-4C`、完整 part `GW1NSR-LV4CQN48PC6/I5`、version `NA`；優先使用 `GOWIN_HOME` 指定的完整安裝 | device family、封裝、速度等級或資料庫版本選錯，產生的 bitstream 就不是這塊 Tang Nano 4K 的設定 |
| `.vscode/build-bit-nut.ps1` | 新增自含 source discovery、staged ROM paths、P&R gate；`create_project` 與 `set_device` 都明寫 `-device_version NA` | FPGA 沒有作業系統，所有 RTL/ROM 必須在 bitstream 建立時確實載入；明寫 `NA` 可避免 Gowin 把「此器件沒有另一版 device version」印成容易誤解的提示 |
| `.vscode/program-bit-nut.ps1` | 不再找 newest `.fs`；固定 source-build 或 prebuilt 路徑 | stale `.fs` 也能成功燒錄，固定路徑才能證明跑的是哪一版 |
| `.vscode/flash.ps1` | run 6 前要求精確文字確認 | Flash 斷電保留，錯燒比 SRAM 影響大 |
| `.vscode/check-windows.ps1` | 除了 package checksum，也檢查選到的 Gowin device database 是否真的含有完整 part，並避免 IDE／Programmer 混用兩套安裝 | `PATH` 指到舊版工具時，光看 exe 存在仍可能在選器件或 JTAG 階段失敗 |
| `.vscode/check-gowin-reports.ps1` | 新增 Logic/CLS/BSRAM/Fmax/timing 自動 gate | Verilog 能編譯不代表能放進 4608 Logic 或跑到 25.2 MHz |
| `.vscode/monitor.ps1` | 保留 Camera URI，新增 dry-run 與錯誤處理 | Camera 是 HDMI 擷取畫面，不是 FPGA 模擬器 |
| `.vscode/zip.ps1` | 排除 Mac build，強制驗證 `.vscode`、source、prebuilt、archive | ZIP 若漏 hidden `.vscode`，Run Task 到 Windows 就會消失 |
| `.vscode/settings.json` | lint path 從舊 `src/` 改為 current `fpga/` | 編輯器提示也必須對準實際 synthesis source |

`png2mem.ps1`、`bitmap2mem.ps1` 與 `launch.json` 仍保留原入口；前兩者是舊
官方素材流程，不會生成 T3-A 的三份 4-bpp atlas。T3-A runtime 已帶好
`.mem`，Windows 建置不需要先跑它們。

### 14.5 Windows 上看到成功，要分成哪幾層

```text
check PASS
  != Gowin build PASS
  != SRAM/JTAG PASS
  != HDMI TITLE PASS
  != buttons PASS
  != Flash cold boot PASS
```

- `check` 只證明檔案與工具存在。
- `build` 才證明 Windows Gowin 能把 current RTL 做成 `.fs`，且 timing
  過門檻。
- `run 2` 才證明 JTAG 能把 `.fs` 寫進當下的 FPGA SRAM。
- Camera 裡看到 640×480 TITLE，才證明 TMDS、線材、擷取器至少能 lock。
- 按過三顆鍵，才證明 pin、active-low、同步、debounce 與手感。
- run 6 Verify Success 再加拔電重插，才證明 Flash cold boot。

macOS 的 PowerShell dry-run 與含空白／中文路徑 ZIP 測試只能先抓 portability
錯誤；它不能取代上述 Windows/實板層級。
