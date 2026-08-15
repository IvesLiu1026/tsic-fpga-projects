# SKY UNLOCK — T3-G08-B

以 Tang Nano 4K 為目標的 2D 俯視飛機射擊遊戲。玩家開局只能閃避；約 3 秒後會出現
黃色技能核心，碰到它才會永久解鎖本局射擊。敵機或敵彈碰到玩家會扣 1 HP，3 HP 歸零
後進入 `OVER`。

目前狀態是 **simulation-ready / board-pending**：

- Browser 版本可以直接玩，並使用六張生成圖像組成寫實高空戰場。
- deterministic RTL unit tests 已通過。
- Verilog renderer 已輸出三張完整 `640 x 480` frame。
- Verilator + SDL full-spec 三鍵虛擬板已通過 800×525 pixel timing 與畫面擷取。
- Gowin synthesis、place-and-route、timing 與 bitstream generation 已通過。
- 因目前沒有實體板，尚未驗證實際 HDMI 螢幕、按鍵手感與 SRAM upload。

## 最快開始

### 1. 玩 Browser 模擬器

```sh
cd /path/to/tsic-fpga-projects/tsic-game-t3-g08-b-sky-unlock
./scripts/run_simulator.sh
```

打開 <http://127.0.0.1:8878/sim/>。

桌機操作：

- `A`／左方向鍵：左鍵
- `D`／右方向鍵：右鍵
- `Space`：ACTION
- `A + Space`：上移
- `D + Space`：下移
- ACTION 單獨按住約 3 frames：射擊；OVER 後重新開始
- `Enter`：Browser 的開發用快速重開

手機或平板畫面下方也只有 LEFT、RIGHT、ACTION 三顆觸控鍵，操作組合與實體板相同。

### 寫實 Browser 視覺層

Browser 目前載入：

- 俯視玩家戰機與敵方攔截機。
- 解鎖武器核心。
- 玩家能量彈與敵方微型飛彈。
- 4:3 高空海雲戰場。
- Canvas 雲層視差、引擎尾焰、開火閃光、命中／爆炸／解鎖效果與航空 HUD。

原始生成圖、去背高解析檔、runtime 最佳化檔、prompt 與處理命令都記在
[`art/IMAGEGEN_ASSETS.md`](art/IMAGEGEN_ASSETS.md)。本次只修改 Browser／art／tests；
Verilog renderer、`.gprj`、P&R report 與 `.fs` 都沒有重建或燒錄。

### 2. 跑快速回歸

```sh
./scripts/run_tests.sh
```

它會依序檢查：

1. 原板右側三鍵 mapper、上下 chord、ACTION 3-frame 防誤觸。
2. active-low、2-FF synchronizer 與 debounce。
3. 移動、邊界、解鎖、射擊、碰撞、HP、無敵幀、計分、敵彈與 restart。
4. Browser 規則 mirror、固定亂數 seed、六張 runtime 素材與 Canvas app boot。
5. 完整 `game_core` 與含 HDMI 的 `top` elaboration。
6. CST／Gowin project／top 的腳位稽核。

### 3. 重新產生 RTL 畫面

```sh
./scripts/render_rtl_frames.sh
```

Icarus 會逐像素輸出三個場景，每張都是 `640 x 480 = 307,200` pixels。這不是 Browser
截圖；資料直接來自 Verilog `game_core` 的 BGR888 stream。macOS 會另外轉成 PNG：

- `art/rtl-preview/01_locked.png`
- `art/rtl-preview/02_unlocked.png`
- `art/rtl-preview/03_game_over.png`

完整 frame simulation 約需數分鐘。

### 4. 跑 Tang Nano 4K 三鍵虛擬板

先產生已自動測試的板子模擬畫面：

```sh
./scripts/capture_rtl_board.sh
```

結果在：

```text
art/rtl-preview/virtual-board-full-spec.png
```

想即時操作則執行：

```sh
./scripts/run_rtl_board_sim.sh
```

鍵盤仍只扮演原板三顆按鍵：`A`／左方向鍵是 LEFT、`D`／右方向鍵是 RIGHT、
`Space`／`Enter` 是 ACTION；也可以直接點視窗右下方三顆虛擬按鍵。`R` 重新 reset，
`Q`／`Esc` 離開。

這不是把 Browser 截圖塞進板框。螢幕內容依序通過：

```text
pressed-high SDL buttons
  -> active-low virtual pins
  -> reset_sync
  -> 3 x button_conditioner（2-FF + 200,000-cycle debounce）
  -> air_input_mapper
  -> production game_core / renderer
  -> svo_enc
  -> 640 x 480 active RGB + blank / HS / VS
```

headless smoke 會用三顆按鍵走過左、右、上 chord、下 chord 與 ACTION，並自動驗證
每 frame 420,000 clocks、307,200 active pixels、50,400 HSYNC clocks、1,600 VSYNC
clocks。它仍不模擬 PLL 類比、126 MHz OSER10、TMDS 差分電氣、線材、螢幕 lock 或 JTAG。

### 5. 正式 Gowin build

```sh
./scripts/build_gowin.sh
```

成功後主要輸出：

- bitstream：`impl/pnr/hdmi_coin.fs`
- P&R report：`impl/pnr/hdmi_coin.rpt.txt`
- timing report：`impl/pnr/hdmi_coin.tr.html`

這個命令只 build，不會寫入 SRAM 或 Flash。

## 實際玩法參數

| 項目 | 數值 |
|---|---:|
| 畫面 | 640 x 480 @ 60 Hz |
| 遊戲區 | X 0–639、Y 16–415 |
| 玩家 | 32 x 32、每 frame 4 px、3 HP |
| 敵機 | 6 slots、32 x 32、向下 2 px/frame |
| 玩家彈 | 4 slots、4 x 12、向上 8 px/frame |
| 敵彈 | 4 slots、6 x 10、向下 4 px/frame |
| 解鎖道具 | 1 slot、24 x 24、首次等待 180 frames |
| 受傷保護 | 60 frames |
| 射擊 cooldown | 8 frames |
| 擊落分數 | +10，999 飽和 |

同一 frame 的事件優先序是：

```text
敵彈／敵機傷害 > 技能道具 > 玩家彈擊落
```

因此同一拍同時碰到危險與技能時會先受傷；不會因多個 combinational event 同時成立而
對同一 register 做互相覆蓋的更新。

## 原板右側三鍵硬體 profile

production top 只宣告原板右側三顆 gameplay buttons。它們都是 **active-low**，鬆開靠
FPGA internal pull-up 維持 1，按下接 GND 變成 0。

| Pin | top port | 單按功能 | 與 ACTION 組合 |
|---:|---|---|
| 13 | `btn_left` | 向左 | `LEFT + ACTION` 向上 |
| 17 | `btn_right` | 向右 | `RIGHT + ACTION` 向下 |
| 18 | `btn_action` | 延遲 3 frames 後射擊；OVER 後重開 | 作為上下移動 modifier |

Bank 3 是 1.8 V I/O。按鍵只需要把 pin 與 GND 短接；不要把外部 3.3 V 或 5 V 送入
這些 pins。Pin 14 是 active-low reset。Pin 19、16 不屬於本版輸入，production
bitstream 完全不依賴它們。

`LEFT+RIGHT` 與三鍵全按都是 neutral。ACTION 單鍵先等 3 個 60 Hz frames，才送出
FIRE level；這約 50 ms 的 grace period 可避免玩家本來要按 `LEFT+ACTION`，但兩個按鍵
debounce 完成時間不同而先誤射。

輸入路徑：

```text
raw active-low pin
  -> two-flop synchronizer
  -> 200,000-cycle debounce
  -> active-high pressed
  -> three-button chord mapper / 60 Hz grace counter
  -> game controller
```

## RTL 架構

```text
27 MHz board clock
  -> PLL 126 MHz
  -> CLKDIV 25.2 MHz pixel clock
  -> reset synchronizer
  -> three button conditioners
  -> three-button chord mapper
  -> game_core
       -> air_game_ctrl
       -> air_bg_layer
       -> air_obj_layer
       -> air_ui_layer
       -> air_result_overlay
  -> svo_hdmi
       -> TMDS encoders
       -> OSER10
       -> differential HDMI pins
```

`game_core` 使用 AXIS-like 的 `valid / ready / data / user` pixel stream；`tuser[0]` 代表
一張 frame 的第一個 pixel。遊戲狀態只在約 60 Hz 的 `frame_tick` 更新，renderer 則在
25.2 MHz 下逐 pixel 計算顏色。

## 主要檔案

| 檔案 | 責任 |
|---|---|
| `src/top.v` | clock、reset、原板右側三鍵、game core、HDMI |
| `src/hdmi_coin.cst` | 實體 pin 與電氣設定 |
| `src/game/game_defs.vh` | 尺寸與 playfield |
| `src/game/air_input_mapper.v` | 三顆實體鍵、上下 chord 與 ACTION grace counter |
| `src/game/air_game_ctrl.v` | 所有 gameplay state、slots、scanner、priority |
| `src/game/game_core.v` | controller 與四層 renderer 接線 |
| `src/overlay/air_bg_layer.v` | 程序式星空背景 |
| `src/overlay/air_obj_layer.v` | 玩家、敵機、技能與子彈 |
| `src/overlay/air_ui_layer.v` | HP、武器狀態、秒數、分數、高分 |
| `src/overlay/air_result_overlay.v` | `OVER` 畫面 |
| `sim/engine.js` | 可測試的 Browser 規則 mirror |
| `sim/app.js` | 寫實 Canvas renderer、素材載入、VFX、鍵盤與觸控 |
| `sim/assets/realistic/` | 六張最佳化 Browser runtime 素材 |
| `art/IMAGEGEN_ASSETS.md` | 生成 prompt、來源分層、去背與模型界線 |
| `rtl-sim/sky_unlock_full_spec_sim_top.v` | active-low 三鍵前端、production core 與完整 SVO timing 虛擬板 wrapper |
| `rtl-sim/sky_unlock_board.cpp` | Verilator clock driver、RTL framebuffer、SDL 板面、三鍵與 headless assertions |
| `scripts/capture_rtl_board.sh` | 一鍵跑 full-spec board smoke 並產生虛擬板 PNG |
| `tests/` | RTL、Browser 與 frame 驗證 |
| `docs/BEGINNER_GUIDE.md` | 實作版逐檔案初學者教學 |

官方 coin baseline 的舊 `game_ctrl`、skill modules、舊 overlay、PNG 與 `.mem` 仍保留在
目錄中作 lineage／教學對照，但已從 `hdmi_coin.gprj` 移除，不會進入目前 bitstream。

## 最新正式 build 結果

Gowin `V1.9.11.03 Education`，device `GW1NSR-LV4CQN48PC6/I5`：

| Gate | 結果 |
|---|---:|
| Logic | 3334 / 4608 = 73% |
| Register | 1291 / 3573 = 37% |
| CLS | 2006 / 2304 = 88%（Gowin 報告值） |
| BSRAM | 0 / 10 |
| Pixel constraint | 25.2 MHz |
| Post-route Fmax | 31.121 MHz |
| Setup violated endpoints | 0 |
| Hold violated endpoints | 0 |
| TNS | 0.000 ns |
| OSER10 recovery worst slack | +1.023 ns |
| OSER10 removal worst slack | +0.948 ns |

## 沒有板子時能證明與不能證明的事

現在已能證明 RTL 規則、三顆 active-low 輸入的同步／debounce／chord、完整 800×525
pixel-domain video timing、逐像素畫面、FPGA 容量、placement、routing 與靜態 timing
成立，也已產生目前 production source 對應的 `.fs`。

仍不能只靠模擬證明：

- 實際螢幕是否能鎖定 HDMI。
- Pin 13／17／18 三顆按鍵的排列、chord 與 ACTION grace 手感是否符合實體接線。
- 線材、供電、焊接與 1.8 V bank 是否正確。
- bitstream 經 programmer 寫入 SRAM 後的真實行為。

拿到板子後請先使用 SRAM 模式驗證；未明確決定前不要寫 Flash。完整證據與上板 checklist
見 `VERIFICATION.md`。
