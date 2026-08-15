# T3-G01-A Integration Notes

## Lineage

```text
Project ID: T3-G01-A
Working project: tsic-game-t3-g01-a-bit-nut-rush
Official baseline repo: https://github.com/czl0706/tsic-proj2-coin.git
Official baseline commit: 432e9ace9683961aff70fc0005bb98091c9a4419
Baseline commit date: 2026-07-09
Original submission path: cohorts/t3/group-01/a/submission/brief-2026-07-27.md
Original submission SHA-256: f3dca4a81b81425231a761db853d2c741f46675acb951a5b76b746822610d718
Reference workspace commit: 0f323312189f5b2f8454f7e45dd9ae2c58efbe24
Current verification date: 2026-07-27
Current status: hardware-smoke-pass / buttons+cold-boot pending
```

## 組員內容保留

- 原始文字企劃全文保存在 submission，不修正「彼特幣／彼特必」等原用詞。
- 跳躍、防護罩、飛行、隨機掉落、高風險、2x、鏡像、顛倒、障礙無效、
  血條、分身、金幣留場、磁鐵、回血、加分與扣分都已落成 Browser 和 RTL。
- 後續口述需求「掉落物更多、障礙有高有低、平台可走、鴻溝、路上有東西
  可以吃」保存為本輪 runner-world extension；沒有用另一組的完整遊戲覆蓋
  T3-A，而是在既有 8-slot、Q4 物理與 renderer pipeline 上最小延伸。
- 截至 2026-07-27，組員沒有另交圖片、RTL、Browser code、ZIP 或音效。
- v1 像素主視覺、v2 寫實松鼠／金屬比特幣主視覺，以及 v3 的八姿勢松鼠、
  16 格物件、四格障礙與午夜森林背景，均為本次依企劃生成的新素材。
  v3 使用內建 image generation 產生 chroma-key source，再以官方去背 helper
  和本專案 deterministic converter 轉成 Browser PNG 與 FPGA ROM；prompt、
  frame order、來源與 SHA 記在 `art/README.md`。v1/v2 紀錄仍保存在
  `art/source/bit-nut-rush-key-art-v1.md` 與
  `art/source/bit-nut-rush-key-art-v2-realistic.md`。

## 官方基底如何保留

官方基底整份複製成獨立 working project 後，原有 `src/`、
`hdmi_coin.gprj`、`skills/`、`png/` 與 `bitmap/` 均保留。原始
`.vscode/` 工作流、`hdmi_coin.gprj` 和 `run_all_patches.ps1` 另以
byte-exact snapshot 保存於 `windows/original-baseline/`；該資料夾的
`SHA256SUMS` 固定十個原始檔案。2026-07-27 以 `diff -qr`／`cmp` 驗證：

```text
src/                 與 tsic-proj2-coin-original/src 完全相同
hdmi_coin.gprj       與 official baseline 完全相同
src/top.v            與 official baseline 完全相同
windows/original-baseline/.vscode/*
                     與 official baseline 完全相同
```

新遊戲沒有直接改官方 `src/`，而是放在具名的 `fpga/` source tree。這樣老師
可以逐檔比較。專案根的 active `.vscode` 現已依使用者要求接到 T3-A；
原始 Windows `.ps1` 不以「仍在 active 位置」冒充未修改，而是透過 archive
與 checksum 保留。

## Windows 可攜工作流（2026-07-27）

原 active `.vscode/run.ps1` 只開啟官方 `hdmi_coin.gprj`、編譯舊 `src/`，
且 Programmer 使用 run 5；直接把它搬到 Windows 會燒錯遊戲。這次保留
`run` task 的使用方式，但最小改接為：

| 檔案 | 本次責任 |
|---|---|
| `.vscode/build-bit-nut.ps1` | 從本包 `fpga/platform` + `fpga/src` 建立 disposable Gowin project；固定三鍵 `top`／CST／SDC |
| `.vscode/bit-nut-common.ps1` | 固定 Tang Nano 4K part `GW1NSR-LV4CQN48PC6/I5` 與 device version `NA`；優先解析同一套 `GOWIN_HOME` |
| `.vscode/check-gowin-reports.ps1` | 在 PowerShell 內 gate resource、Fmax、setup/hold、TNS、recovery/removal |
| `.vscode/program-bit-nut.ps1` | 固定明確 bitstream；SRAM run 2，Flash run 6；不猜 newest `.fs` |
| `.vscode/run.ps1` | build → SRAM；保留 task label `run`，Camera 由獨立 `monitor` task 開啟 |
| `.vscode/flash.ps1` | 要求精確輸入 `FLASH T3-A` 才能進入 persistent Flash |
| `.vscode/check-windows.ps1` | 檔案、ROM words、prebuilt SHA、21-source、tasks、original snapshot 與 Gowin 工具檢查 |
| `.vscode/zip.ps1` | 排除 Mac build／`.git`，強制保留 `.vscode`、prebuilt、self-contained platform 與原始 archive |
| `RUN_WINDOWS.cmd` 等 | 不開 VS Code 也能進入相同 PowerShell workflow |

Tcl 與 staged overlay 都在 Windows 執行時以 `$PSScriptRoot` 推導目前解壓
路徑；script source 沒有寫死 `/Users/example` 這類本機絕對路徑，也不引用兄弟專案。
三份 `.mem` 在 staged Verilog 轉為當次 Windows 絕對路徑，避免 Gowin
相對 ROM path 失效。

`prebuilt/bit_nut.fs` 是已通過本專案正式 P&R、實體 run 2、run 6 verify
與 HDMI TITLE smoke 的同一份 production image，SHA-256
`feb0558b…ca80`。它讓 Windows 可先測 Programmer/JTAG/HDMI；source rebuild
仍是另一條獨立 gate。

目前已在 macOS 的 PowerShell 7.6.3 做語法／實際 dry-run、含空白與中文路徑
的 ZIP expand、Tcl 21-source／top／CST／SDC／三 ROM 檢查。這只是
cross-check；Windows PowerShell 5.1、Windows Gowin P&R、JTAG、Camera 尚未
實跑，所以不標示 Windows-ready/final。

## 參考專案與實際採用範圍

以下參考檔在 workspace commit
`0f323312189f5b2f8454f7e45dd9ae2c58efbe24` 為乾淨版本；沒有複製任何兄弟
專案的完整遊戲目錄。

| 來源 | 實際採用或改寫的方法 | T3-A 落點 |
|---|---|---|
| `tsic-game-pet-runner/fpga/src/game/pet_run_state.v` | 只參考 60 Hz 跑酷物理、Q4 y/velocity 與 pause freeze 的思考方式 | 重新實作於 `fpga/src/game/bit_nut_state.v` |
| `tsic-game-coinfall/fpga/src/video/coinfall_renderer.v` | 參考 horizontal-blanking 逐 slot scan descriptor；T3-A 改為 8 slots、3 descriptors、危險物優先保留 | `fpga/src/video/bit_nut_renderer.v` |
| `tsic-game-coinfall/fpga/src/game/coinfall_state.v` | 參考 frame-timer、LFSR 分割與有限 slots；沒有搬它的玩法數值或 state layout | `fpga/src/game/bit_nut_state.v` |
| World IC Cup `build_pet_palette.py`、Pet Protocol sprite pipeline | 參考 shared-palette 4bpp、index 0 透明、固定 frame order、preview/metadata/check 的方法；素材、crop/downsample 與 palette matcher皆為 T3-A 重寫 | `fpga/tools/build_sprite_atlases.py`、`fpga/src/assets/` |
| `tsic-proj2-coin-original/skills/` | 閱讀 magnet、double score、invincible 單技能 patch 的介面與限制；沒有直接疊 patch | T3-A 統一 timer/priority state |
| `tsic-game-world-ic-cup/fpga/platform/common/` | vendored 並按 T3-A 寬度／格式整理的 synchronizer、debounce、reset、sequential BCD | `fpga/platform/common/` |
| `tsic-game-world-ic-cup/fpga/platform/hdmi/`、`ip/` | vendored 已驗證 TMDS、PLL、CLKDIV；只做可讀性整理，`reset_sync.v` byte-identical | `fpga/platform/hdmi/`、`fpga/platform/ip/` |

## 本次新增的獨立實作

### Gameplay

- `bit_nut_defs.vh`：狀態、物品種類、角色尺寸、地面座標，以及低／高平台、
  窄／寬鴻溝的 terrain IDs。
- `bit_nut_three_button_adapter.v`：BTN1／BTN2 direction、短按存幣、
  45-frame 長按暫停，以及 chord 期間鎖方向。
- `bit_nut_input_mapper.v`：保留的 BTN1..BTN5 reference profile。
- `bit_nut_state.v`：FSM、Q4 物理、`jump_pending`、`jump_stage`、
  `jump_hold_active`、連跳／二段跳／第三跳拒絕、90 秒、3 HP、bank/risk、
  13 種掉落物、8-slot sequential scan、密集雨陣、
  `ground_slot_valid/index` 唯一路面 owner、
  低／高／空中障礙、單一 terrain scheduler、平台 swept landing、
  signed 鴻溝墜落、碰撞、LFSR、所有技能。
- `sim/model.js`：同常數、terrain 右邊界語意、同拍 post-input x、平台、
  鴻溝、路面物與風險仲裁規則的 Browser semantic mirror。
- `sim/game.js`：Browser 以程序式圖形畫平台、洞口與洞底，並沿用同一批
  sprite atlas 畫天空／路面物件。

### Video 與硬體

- `bit_nut_video_timing_640x480.v`：800×525 timing 和每 frame 一次 tick。
- `bit_nut_hud_bcd.v`：共用 shift/add-3 BCD datapath。
- `bit_nut_renderer.v`：procedural forest、平台／鴻溝、低高空障礙 y、
  sprite hit/address、姿勢選擇、scanline 三 descriptors、危險／路面物保留、
  技能、HUD 與 modal overlay。
- `bit_nut_index_rom.v`：同步 4-bpp ROM，讓 Gowin inference pROM BSRAM。
- `bit_nut_sprite_overlay.v`：三 ROM 並行讀取、index 0 透明、clone tint、
  hit flash 與固定 priority。
- `bit_nut_palette.v`：16 色 index 到 RGB888。
- `bit_nut_video_core.v`：state、`terrain_active/x/type/left` descriptor、
  BCD、renderer、
  RGB/sync pipeline。
- `fpga/src/top.v`：預設三鍵、雙 clock reset、production core 和 TMDS。
- `fpga/src/top_5btn.v`：保留五鍵 reference，不取代三鍵預設 top。
- `bit_nut.cst`／`bit_nut.sdc`：Tang Nano 4K 三鍵與 HDMI production profile；
  `bit_nut_5btn.cst` 保留 reference pins。

### 模擬與驗證

- `sim/`：Browser 可玩版。
- `rtl-sim/bit_nut_fast_sim_top.v`：instantiate production
  state/BCD/renderer/palette 的快速 active-raster wrapper。
- `rtl-sim/bit_nut_full_spec_sim_top.v`：在 nominal 25.2 MHz pixel domain
  串接正式 `reset_sync`、三組 `ff_sync`、預設 `debounce5`
  （25,200 clocks 取樣、四次一致約 4 ms）、三鍵 adapter 與 production
  `bit_nut_video_core`；保留完整 800×525 blanking 與 sync。
- `rtl-sim/bit_nut_sdl.cpp`：Tang Nano 4K 風格 PCB、三顆實體開關、
  chord/semantic LEDs、鍵盤／滑鼠、reset、截圖、fast smoke 與 full-spec
  contract assertions。
- `build-rtl-play.sh`／`run-rtl-play.sh`：快速互動版 Verilator + SDL 入口。
- `build-rtl-play-full-spec.sh`／`run-rtl-play-full-spec.sh`：完整 pixel-domain
  Verilator + SDL build/run 入口；Make targets 為 `rtl-play-full-spec` 與
  `rtl-play-full-spec-smoke`。
- `fpga/tests/`：input、BCD、timing、sprite ROM、double-jump state、
  `world_gameplay_tb.v` 的雨陣／路面物／障礙／平台／鴻溝契約、
  full video、frame dump。
- `build-fpga.sh`：每次建立 disposable Gowin project 並 gate reports。
- `fpga/tools/report_summary.py`：資源、Fmax、setup/hold、TNS、
  recovery/removal 自動檢查。

## 需求解讀與取捨

- 「跑跑薑餅人什麼 coinfall」解讀成跑酷節奏加掉落物／技能方法，不引用
  Cookie Run 的角色、商標或美術。
- 「彼特必風險高」解讀成彼特幣的高風險／高報酬：64 risk 起 2×，96 risk
  起障礙加速。
- 「金幣可留在場上」實作為 8 個有限 slots；受傷最多散落三枚，避免狀態
  無限成長。
- 「掉落物更多」實作為兩／三枚短 burst 與 16..31-frame 喘息窗，不增加
  slot 數量或複製八套 collision hardware。
- 「路上有東西可以吃」重用相同 8 slots；因同時最多一枚，只新增
  `ground_slot_valid + ground_slot_index[2:0]` 指向唯一 owner，取代
  8-bit one-hot grounded flags 與 reduction tree。進入鴻溝或受磁鐵吸引後
  清 owner，物件轉回普通空中物。
- 「障礙有高有低」保留單一 obstacle state，由 type 決定 y/width/height；
  type 3 是空中障礙，地面安全但跳躍路線危險。
- 「平台可以走、還有鴻溝」實作為單一 terrain descriptor，循環低平台、
  高平台、窄鴻溝、寬鴻溝；平台只接受由上往下的 swept landing，鴻溝以
  signed Q4 threshold 判定墜落並安全重生。
- 「分身」重用同一個松鼠 ROM，以偏移與 tint 顯示，不增加另一份 sprite ROM。
- 左右操作保留；世界仍以障礙向左移動呈現自動跑酷。
- 音效與排行榜不在本次硬體 MVP。
- Browser 的大型背景 PNG 不塞進 FPGA；FPGA 背景使用程序式 16 色畫面，
  但松鼠／物件／障礙會轉成三份 4-bpp `.mem`，確實進入 bitstream。

## Runner-world extension 逐檔紀錄

| 檔案 | 修改的 module／部分 | 為什麼這樣做 |
|---|---|---|
| `fpga/src/game/bit_nut_defs.vh` | 新增四個 `BN_TERRAIN_*` IDs | 2 bits 能區分低平台、高平台、窄洞、寬洞；屬 compile-time 常數 |
| `fpga/src/game/bit_nut_state.v` | ports 增加 `terrain_active/x/type/left`；新增 `rain_burst_remaining`、`terrain_gap`、`fall_pending`、`on_platform`、`ground_slot_valid/index`；terrain width 收斂為 `[64,64,48,64]` | 用少量 scalar state 延伸現有 datapath；唯一 owner 比 8-bit one-hot flags 更窄；三種普通 feature 同寬、窄洞只做 `64-16`；左邊界只算一次供 physics/renderer 共用 |
| `fpga/src/game/bit_nut_state.v` | frame branch 的 post-input `player_x_work`、`surface_available_work`、one-way swept landing、signed `y_work >= 3584` | 讓左右移動、踩空、落平台與掉坑在同一 frame 有明確語意，避免 8-bit y wrap |
| `fpga/src/game/bit_nut_state.v` | obstacle/terrain scheduler arbitration | 地形同拍優先；另一方等待 12 frames，禁止地面障礙生成在平台或洞中 |
| `fpga/src/game/bit_nut_state.v` | slot scan 的 owner-index motion、magnet detach、gap fall；spawn 的 2/3-item burst 與 road item | 保留逐 slot time-multiplex；只多 1-bit valid + 3-bit index，不為八格各存 grounded |
| `fpga/src/video/bit_nut_video_core.v` | 把四個 terrain signals 從 state 接到 renderer | state 是規則真相，renderer 不自行推測地形時間或重算左邊界 |
| `fpga/src/video/bit_nut_renderer.v` | terrain ports/functions、8-pixel 程序式平台、紅 rim／深色洞、空中障礙 y、第三 descriptor replacement | top 都是 8 的倍數，以 `logical_y[7:3]` row equality 取代動態上下界；不增加地形 BSRAM；密集同列時優先保留危險物與路面物 |
| `sim/model.js` | 對齊 terrain type/`[64,64,48,64]` width/top、右邊界、平台／洞物理、單一道路物語意、scheduler priority | Browser 是 semantic mirror，可先調手感，但不能代替 RTL |
| `sim/game.js` | 程序式平台、洞口與洞底 | Browser 和 FPGA 使用同一幾何語意，不把 Browser PNG 當板上 framebuffer |
| `tests/simulator_smoke.cjs`、`fpga/tests/world_gameplay_tb.v` | burst 密度、道路物、不同障礙 AABB、平台 landing、coyote、鴻溝、保護優先序、仲裁 | 以固定 seed／直接 state setup 驗證邊界；最新 PASS 結果由本輪驗證紀錄填寫 |

重設、restart、回 TITLE 都會清除 terrain、`fall_pending`、`on_platform`、
`ground_slot_valid/index` 與 rain-burst 進度。PAUSE 不推進 Q4 物理、terrain/obstacle
位置、slot scan、spawn counter 或技能 timer。

地形傷害優先序是：

```text
flight（不會進入掉坑狀態）
  > 已有 invulnerability（只安全重生）
  > shield（消耗一次並安全重生）
  > HP - 1、一半 unbanked 散落、risk - 24
```

`ghost` 的定義是「障礙無效」，不是飛行或地形無效，所以不保護鴻溝。

## P&R 取捨與本輪狀態

第一版 active-pixel 平行掃 8 slots 需要 5889 Logic，無法放入 4608 Logic
器件。blanking descriptor 版可 P&R，但只有 18.468 MHz 且 CLS 94%。經
4-bit palette pipeline、同步 sprite ROM、時間狀態共享和二段跳後，擴充前
最後一次正式結果為：

```text
Logic 3462/4608 (76%)   CLS 1979/2304 (86%)
BSRAM 4/10              DSP 0/16
Pixel Fmax 35.018 MHz   setup/hold 0/0
TNS 0.000 ns            recovery/removal +0.881/+1.984 ns
```

完整拒絕理由見 `OPTIMIZATION_LOG.md`。

上列數字和 bitstream 都早於密集雨陣、路面物、平台與鴻溝，**只能作歷史
基準**。最新 runner-world 正式 P&R 已實測為 Logic 3716/4608（81%）、
CLS 2033/2304（89%）、Register 932/3573（27%）、BSRAM 4/10、
DSP 0/16、Pixel Fmax 33.985 MHz；setup/hold violations 0/0、TNS 0，
recovery/removal 最小 slack +0.567/+2.289 ns、unplaced cells 0。

full-spec contract smoke 另以 12 frames 檢查 production pixel-domain 邊界：

```text
reset release            4 pixel-clock edges
frame period             420000 clocks = 800 × 525
DE active                307200 clocks = 640 × 480
HSYNC low                50400 clocks = 96 × 525
VSYNC low                1600 clocks = 2 × 800
debounce                 100800 clocks = 25200 × 4；BTN mask 111；三個 BTN3 press
jump contract            stage 1 + stage 2；第三次空中按壓後 vy 只受 +6 重力
```

這份模擬證據只涵蓋 pixel-domain RTL；另有綁定目前 source 的正式 Gowin
P&R 證明 25.2 MHz target、33.985 MHz Fmax 與 4/10 BSRAM。模擬本身仍不
包含 PLL 類比、126 MHz OSER10/TMDS 差動電氣、線材／螢幕 lock 或
USB-JTAG；2026-07-27 的實體 smoke 另行提供 JTAG、SRAM／Flash 與
640×480 HDMI TITLE 證據。

## 擴充前證據、最新證據與缺口

下列 SHA-256 是 2026-07-27 runner-world extension **之前**的歷史證據。
其中 state、renderer 與 bitstream 已不再代表目前 source；保留它們是為了
lineage，不是宣稱本輪已驗證：

```text
fpga/src/top.v
  49e518e673d416c19db8497315635ebc1b60f887635ae2fa666b3efff233889b
fpga/src/game/bit_nut_three_button_adapter.v
  e13f76e5b6ee16a0eb09f8ae7757457a7ed5981d9a8bd31985867b060cf42755
fpga/src/game/bit_nut_state.v
  9cd83185a07850857d4a641f15329f1fe4b42c4a949075890b004386f1d1d870
fpga/src/video/bit_nut_renderer.v
  fff38fcdb58cc2ded14e89c950e365097615398d0ba5ce2dee81a1d2ed1e0533
fpga/src/video/bit_nut_index_rom.v
  cb4e9227704dc34837b5850da915fd9236d8d77e61e73ad2a06ead9f17961a0b
fpga/src/video/bit_nut_sprite_overlay.v
  86c1dc4b03b660b23249d9776981e36bc7c2a19ab6853a78718182e22025129f
fpga/src/video/bit_nut_palette.v
  765e7179fe52dedb2f12dd880496429a32eeb628debf1bbf862ec8abfc740109
fpga/src/assets/bit_nut_squirrel_8x32_4bpp.mem
  4f7f1468d605419528f948efaa1fba0471c079bcd8cab1f2af41b1a2607ea28c
fpga/src/assets/bit_nut_items_16x16_4bpp.mem
  88f122c4e165e5835fb8edbf9d9209de99ef470cc0d1947219ad3a8a69481e05
fpga/src/assets/bit_nut_obstacles_4x32_4bpp.mem
  bd6e81212076d19aebf7fcee1cd9158575d29272935c561c58526e79d24dec94
```

擴充前 bitstream：

```text
build/gowin_bit_nut/impl/pnr/bit_nut.fs
935d791a6dd5b45a3563eb4ffec65c1838b08be26934a633756c503e0ad8ccb2
```

本輪最新 runner-world 證據：

```text
state source:
  450741ab9aeada2915a9e372ee2e9cea59f0af991f686f2929c5ab660c53d2ac
renderer source:
  2e14f195679d1911fb225641f44bc25f7053bb44e4729f4e0dfa10f8ea8eb3d2
unit/browser/full-video/frame/Verilator:
  PASS；13/13 RTL scenes；fast 4 frames；full-spec 12 frames
Logic / CLS / Register / BSRAM / DSP:
  3716 / 2033 / 932 / 4 / 0
Pixel Fmax:
  33.985 MHz
setup / hold / TNS / recovery / removal / unplaced:
  0 / 0 / 0.000 ns / +0.567 ns / +2.289 ns / 0
bitstream path + SHA-256:
  build/gowin_bit_nut/impl/pnr/bit_nut.fs
  feb0558b19df354480cae216b5d6cf4a1b7a79d832e1722e0df92803329aca80
verification date:
  2026-07-27
```

本輪最新實體證據：

```text
JTAG:
  GW1NSR-4C；ID 0x100981b
SRAM:
  official Programmer run 2；100% Finished
  User Code 0x00007115；Status 0x0003F020
HDMI:
  USB Video 640×480 TITLE；與 RTL reference 目視一致
  build/physical-board/bit-nut-flash-title.png
  SHA-256 5b6dc6e13df962922d82164bdef295af0d30a4f3fbaec08993084005fb2c405f
Flash:
  official Programmer run 6
  Erase / Program / Verify 100%；Verify Success；Status 0x0001F020
capture:
  run-physical-capture.sh；live ffplay physical capture 已開啟
```

full-spec 仍是正式 reset/input/video core 的 pixel-domain simulation，不是
整板或 `.fs` bitstream emulator；實體 TITLE smoke 補上了部分端到端證據，
但尚未驗證 BTN1–BTN3／chord、真正斷電冷開機 persistence 與長時間 HDMI。
若第三梯次最後要求 Windows-first，也仍需在 Windows 跑正式入口。因此目前
狀態是 `hardware-smoke-pass / buttons+cold-boot pending`，仍不可稱
`hardware-ready` 或 `final`。
