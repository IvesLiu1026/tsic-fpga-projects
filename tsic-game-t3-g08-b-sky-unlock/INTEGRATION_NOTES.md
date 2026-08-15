# T3-G08-B Integration Notes

```text
Project ID: T3-G08-B
Project name: SKY UNLOCK
Official baseline repo: https://github.com/czl0706/tsic-proj2-coin.git
Official baseline commit: 432e9ace9683961aff70fc0005bb98091c9a4419
Original submission:
  cohorts/t3/group-08/b/submission/brief-2026-07-27.md
Original submission SHA-256:
  f4ec78d24b11a2422122120c5606a3d1fb58461109c3f901270e80202920d98e
Active project:
  tsic-game-t3-g08-b-sky-unlock
Verification date: 2026-07-27
Status: simulation-ready / board-pending
```

## 組員內容保留

組員提供的是文字企劃，包含 2D 俯視飛機、移動與閃避、敵機與敵方攻擊、碰撞扣生命、
HP 歸零結束、拾取技能後才解鎖射擊，以及反應／操作／成就感的學習目標。

原文保存在 cohort submission，沒有收到可延伸的 Verilog、ZIP、圖片或音效。因此本專案
以官方 coin baseline 建立獨立 working project；新增的數值、名稱、UI 與 RTL 不冒充成
組員原始繳交。

## 本次整合

- 原板右側三顆 active-low buttons：LEFT pin 13、RIGHT pin 17、ACTION pin 18。
- 2-FF synchronizer、200,000-cycle debounce、三鍵 chord mapper 與 3-frame
  ACTION 單鍵 grace counter。
- 四向 32×32 玩家、3 HP、60-frame invulnerability。
- 6 enemy、4 player-shot、4 enemy-shot 與 1 pickup 固定 slots。
- `shoot_unlocked` 開局為 0；180 frames 後保證生成 pickup，錯過後 120 frames retry。
- 玩家彈、敵彈、全域 fire cooldown 與 round-robin enemy shooter。
- time-multiplexed collision scanner；傷害 > pickup > kill。
- score +10、999 saturation、survival 與 high score BCD。
- 程序式背景、物件、HUD 與 `OVER` overlay，不使用 framebuffer 或 sprite BSRAM。
- 可玩的 deterministic Browser semantic mirror；另有 Browser-only 寫實圖像與 Canvas VFX。
- unit tests、top elaboration、RTL frames、full-spec Verilator 三鍵虛擬板、Gowin P&R 與
  timing gates。

## 參考來源與採用範圍

| 來源 | 採用的方法 |
|---|---|
| official coin baseline `src/hdmi/`, `src/ip/`, `src/common/` | HDMI stream、PLL、serializer、reset、FIFO、input primitives |
| official coin `game_core.v`／renderers | AXIS-like valid/ready/data/user pipeline |
| `TANG_NANO_4K_5BUTTON_SPEC.md` | Bank 3 的 pin／1.8 V／active-low 電氣資料；production 只採右側 pins 13、17、18 |
| World IC Cup `fpga/src/game/coinfall_input_mapper.v` | 右側三鍵 profile 與在 60 Hz frame domain 做組合判定的方法 |
| T3-G01 Bit Nut Rush `fpga/src/game/bit_nut_three_button_adapter.v` | chord ownership、重新武裝與 deterministic test 的方法 |
| T3-G01 Bit Nut Rush `rtl-sim/bit_nut_{fast,full_spec}_sim_top.v`、`bit_nut_sdl.cpp` 與 build／run scripts | Verilator half-cycle driver、三鍵 SDL input、full-spec wrapper 分層、RTL framebuffer、虛擬 PCB、screenshot 與 headless contract 結構 |
| Pet Protocol controller/tests | 有限 slots、逐 slot scanner、deterministic combat tests 的方法 |
| TSIC 專案優化紀錄 | frame-time multiplex、local delta、P&R gate 與 reset recovery/removal 檢查 |

沒有複製另一組的完整遊戲。舊 coin modules 與 assets 只作目錄內對照，已從 active `.gprj`
移除。

## 實作中的取捨

### 保證 pickup

完全隨機可能讓玩家整局不能攻擊，違背核心玩法可完成性。第一顆 pickup 因此由 timer
保證；X 位置仍使用固定 seed LFSR。

### 程序式圖形

在未收到正式素材時使用座標比較畫飛機、技能、星空與 UI。這保留全部 10 顆 BSRAM，
也避免不明來源素材與 ROM latency。這段仍是 production FPGA renderer。

### Browser-only 寫實素材

2026-07-27 新增玩家／敵機、技能核心、兩種彈藥與高空背景，共六張 Browser runtime
PNG／WebP。來源、prompt、chroma source、alpha 中間產物與縮圖規格記在
`art/IMAGEGEN_ASSETS.md`。本機沒有 `OPENAI_API_KEY`，因此使用 built-in `image_gen`；
工具沒有回報可稽核的 model ID，也沒有改用或宣稱 GPT Image 1.5。

這批素材只由 `sim/app.js` 載入，沒有加入 `hdmi_coin.gprj`。因此目前 `.fs`、BSRAM 0、
P&R 與 RTL frame 仍對應原本程序式 FPGA 畫面。若要把寫實圖上板，必須另做 palette
atlas／ROM pipeline，並重新驗證 frame、BSRAM、P&R、timing 與 HDMI；不能因 Browser
看起來正確就直接沿用舊 bitstream。

### Full-spec 三鍵虛擬板

新增的 `rtl-sim/sky_unlock_full_spec_sim_top.v` 與 `sky_unlock_board.cpp` 只移植
T3-G01-A 已驗證的「模擬方法」，沒有複製它的遊戲 state、角色、renderer、跳躍規則或
telemetry。SKY wrapper 依自己的 production interface 重接：

```text
SDL pressed-high LEFT / RIGHT / ACTION
  -> active-low raw virtual pins
  -> SKY reset_sync
  -> SKY 3 x button_conditioner（正式 200,000 cycles）
  -> SKY air_input_mapper
  -> SKY game_core / renderer
  -> baseline svo_enc
```

`scripts/capture_rtl_board.sh` 的 48-frame smoke 量到 420,000 clocks/frame、
307,200 active pixels、50,400 HSYNC clocks、1,600 VSYNC clocks，三個 debounced buttons
mask 為 `111`，玩家 X 走過 280..304、Y 走過 336..360。虛擬板的外框與按鍵只是 SDL
操作介面；螢幕內容完全是 RTL pixels，沒有混入 Browser ImageGen 素材。

這個 pixel-domain model 不包含 PLL 類比、126 MHz serializer、TMDS 差分電氣、線材、
螢幕 lock 或 USB-JTAG，所以仍維持 `board-pending`，不能把它寫成實機證據。

### 直接保存 BCD

初版 combinational binary-to-BCD 讓 post-route Fmax 只有 29.065 MHz。score/time 改成
直接維護 BCD registers，避免 HUD 同拍穿越轉換長路徑。

### 三鍵組合與 ACTION 防誤觸

實體輸入只有 LEFT、RIGHT、ACTION。LEFT／RIGHT 單按水平移動，LEFT+ACTION 向上，
RIGHT+ACTION 向下，ACTION 單獨連續 3 個 gameplay frames 才成為 FIRE。LEFT+RIGHT
與三鍵全按都定義為 neutral。

三個實體按鍵各自 debounce，兩顆鍵不可能保證在同一個 pixel clock 完成穩定判定。如果
ACTION 一穩定就立即開火，玩家想按垂直 chord 時可能先誤射一次。因此 grace counter 放在
60 Hz `frame_tick` domain，不使用 25.2 MHz 的大型毫秒 counter。ACTION 在 PLAY 同時接到
`btn_fire` 與 `btn_start`，但 controller 只允許 `state == OVER` 的 frame-domain rising edge
restart；遊戲途中第一次射擊不會重置整局。

### 移除 renderer 的 `tuser` 高扇出

初版 `pixel_x = tuser ? 0 : hcursor` 讓 frame marker 進入所有 object comparisons。
cursor 本來會在 frame 尾 wrap，因此直接使用 cursor；當時 renderer 版本的 post-route
Fmax 從 29.065 提升到 34.123 MHz。加入有狀態的三鍵 adapter 後，production build 的
Fmax 是 31.121 MHz，Logic 73%、CLS 88%（Gowin 報告值），仍通過 25.2 MHz 必要值與
30 MHz 安全目標。

## 未納入

- Boss、多武器、關卡選單、音效、爆炸粒子與大型 sprites。
- 每個敵機獨立 timer；目前共享一個 enemy fire scheduler。
- framebuffer。
- Flash programming。

## 尚缺

- 實體 Tang Nano 4K 的 HDMI、pins 13／17／18 三鍵、chord 手感、SRAM programmer
  與長時間操作驗證。
- 正式組員圖片若後續提供，需另做 source/license/converter/ROM lineage。
