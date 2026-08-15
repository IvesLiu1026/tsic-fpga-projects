# TSIC PROJECT: ARCADE EDITION

Tang Nano 4K (`GW1NSR-LV4CQN48PC6/I5`) 的 640x480@60 HDMI 五鍵街機遊戲。遊戲、UI、Top 3 與影像全部在 FPGA 上執行，不使用 framebuffer。

完整玩法與燒錄步驟見 [`GAME_GUIDE.md`](GAME_GUIDE.md)，視覺與硬體規格見 [`ARCADE_EDITION_SPEC.md`](ARCADE_EDITION_SPEC.md)，每輪 P&R 數據見 [`OPTIMIZATION_LOG.md`](OPTIMIZATION_LOG.md)。

## 已實作

- 四個規則不同的 Stage：`RUSH`、`CHAIN`、`CODE`、`OVERCLOCK`
- 長短跳、下降踩踏反彈、PEAK 接幣、近身 Counter、Pulse 與 FEVER
- 五顆外接鍵獨立控制 `LEFT / RIGHT / JUMP / FIRE / SKILL`，板載鍵負責 START/HOME
- 寬鬆拾取箱、緊縮傷害箱、真正頂部踩踏與完整子彈 AABB
- `+NN / -NN / T+NN / E+NN` 復古事件牌、HUD 變色與受傷邊框
- 關卡間自動解鎖 `BOUNCE -> COUNTER -> OVERCLOCK`，不再選數值 perk
- 每關一套可學習的八步掉落路線
- `TSIC PROJECT` 首頁、技巧解鎖、結果與板端 Top 3 頁面
- 8-bit 程序式城市／磚牆背景，不占背景 BSRAM
- Codex pet 四姿勢 atlas：idle、run、jump、purge
- 九組 RTL 測試，加上完整 Gowin synthesis、P&R 與 timing 驗證

## 快速指令

```bash
cd /path/to/tsic-fpga-projects/tsic-proj2-pet-protocol

# RTL 測試
./run-rtl-tests.sh

# 從 RTL 像素串流輸出七張 UI 預覽
./render-rtl-preview.sh

# 完整 FPGA build
./build-fpga.sh

# SRAM 燒錄
cd ..
./tools/tsic-upload.sh \
  tsic-proj2-pet-protocol/build/gowin_pet/impl/pnr/hdmi_pet.fs
```

最終驗收門檻：

```text
Logic       4454 / 4608 (97%)
CLS         2296 / 2304 (100%)
Registers   1129 / 3573 (32%)
BSRAM          9 / 10   (90%)
Pixel Fmax  29.109 MHz (required 25.200 MHz)
Setup violations 0
Hold violations  0
```

## nvim

從專案根目錄開啟即可讓 include path 與相對資產路徑保持一致：

```bash
cd /path/to/tsic-fpga-projects/tsic-proj2-pet-protocol
nvim .
```

建議終端工作流：

```text
<leader>ff / :Telescope find_files   找檔案
:grep pattern src tests              搜尋 RTL
:make                                若 nvim 已把 makeprg 設為測試腳本
:terminal ./run-rtl-tests.sh         跑快速測試
:terminal ./build-fpga.sh            跑完整 P&R
```

專案是標準 Verilog/SystemVerilog 文字檔，不依賴 VS Code 或 PowerShell。原課程的 `.ps1` 腳本仍保留作參考；macOS 使用 repo 根目錄的 shell 腳本即可。

## 架構

```text
top
  -> reset_sync / ff_sync / debounce_bank
  -> game_core
       -> game_ctrl       狀態、碰撞、技巧、四模式、Top 3
       -> bg_layer        程序式 8-bit 背景
       -> obj_layer       掉落物、Pulse、四姿勢角色 atlas
       -> theme_overlay   HUD、標題、技巧解鎖、結果、排行榜
  -> svo_hdmi
       -> svo_enc -> svo_tmds -> OSER10 -> HDMI
```

影像採 AXIS-like 串流：

```verilog
output        out_axis_tvalid;
input         out_axis_tready;
output [23:0] out_axis_tdata;  // BGR888
output [0:0]  out_axis_tuser;  // frame start
```

每個 pixel 即時計算並逐層疊合，不配置 640x480 framebuffer。

## 目錄

```text
.
|-- README.md
|-- GAME_GUIDE.md
|-- ARCADE_EDITION_SPEC.md
|-- OPTIMIZATION_LOG.md
|-- build-fpga.sh
|-- run-rtl-tests.sh
|-- render-rtl-preview.sh
|-- run-sim.sh
|-- tests/
|-- tools/
|   `-- build_arcade_sprites.py
|-- art/generated/
|-- png/
|-- sim/
|-- skills/                  原課程技能文件與 patch
`-- src/
    |-- top.v
    |-- hdmi_coin.cst
    |-- hdmi_coin.sdc
    |-- common/
    |-- game/
    |-- hdmi/
    |-- ip/
    |-- overlay/
    `-- assets/
```

## 主要 RTL

### `src/game/game_ctrl.v`

- 五狀態流程：title、play、reward、result、best
- 六個獨立物件 slot 與逐 slot 共用碰撞掃描器
- 四個 Stage 規則、固定路線與 CHAIN/CODE 狀態
- 長短跳、PEAK、BOUNCE、COUNTER、Pulse、OVERCLOCK
- 分離拾取／受傷 hitbox、頂部 stomp window 與碰撞事件資料
- 三拍共享比較器更新 Top 3

### `src/overlay/bg_layer.v`

- 天空掃描線、像素星點、三層城市輪廓、窗格與交錯磚牆
- 只使用座標位元與固定色盤，背景本身使用 0 BSRAM

### `src/overlay/obj_layer.v`

- 七種 16x16 掉落物以 2x nearest-neighbor 顯示
- 32 px lane equality 與 unsigned relative Y 取代六組完整像素 AABB
- 角色使用 128x32 RGB565 atlas，以 2x 顯示為 64x64
- 角色面向左時鏡射 ROM address，不複製圖片

### `src/overlay/theme_overlay.v`

- 共用 6x12 字型 ROM
- `TSIC PROJECT` marquee、深色 cabinet UI 與硬像素框，不使用漸層或 glow
- 固定 128x32 事件牌顯示分數、時間與能量變化，傷害另有紅色邊框警示
- 關卡間顯示新技巧上線，不使用 perk 卡片
- Top 3 使用第二個同步字型讀取埠（獨立 pROM）避免拉長主 UI timing path

## 資產格式

所有 sprite `.mem` 為 row-major RGB565：

```text
每像素一個 4 hex token
透明像素 = 0000
```

角色 atlas：

```text
png/player_arcade_4x32.png
src/assets/player_arcade_4x32.mem
src/assets/player_arcade_idle_32.mem
```

重新轉換：

```bash
python3 tools/build_arcade_sprites.py
```

## 測試

`run-rtl-tests.sh` 執行：

```text
game_ctrl_tb          title、技巧解鎖與 Overclock gating
boot_auto_start_tb    上電停在 TSIC PROJECT 首頁
object_slots_tb       slot 移除、補位與生成
combat_controls_tb    五鍵、傷害／踩踏碰撞、Pulse、Counter、回首頁與事件提示
arcade_modes_tb       CHAIN、FEVER、CODE、Counter、Overclock
leaderboard_tb        Top 3 降冪插入
spawn_queue_tb        可學習的關卡路線生成器
reset_sync_tb         非同步 reset assertion／同步 release
debounce_bank_tb      六鍵共享取樣、bounce rejection 與按鍵順序
```

## Mac 輸入與音訊限制

Tang Nano 4K 板載 USB-C 在目前硬體路徑中是 USB-JTAG，不是遊戲可讀的 USB HID/UART。現有 HDMI 核心也是視訊輸出，不含 audio packetizer。

若要讓 Mac 鍵盤控制實體板並由 Mac 喇叭播放事件音效，需要外接 3.3V USB-UART，使用 3.3V bank GPIO；按鍵 bank 是 1.8V，不可直接接常見 3.3V UART。細節見 [`GAME_GUIDE.md`](GAME_GUIDE.md#macbook-鍵盤與音訊)。

## 瀏覽器模擬器

```bash
./run-sim.sh 8877
```

開啟 `http://127.0.0.1:8877/sim/`。這份 640x480、固定 60 Hz 的網頁版同步目前 A4 FPGA 遊戲的狀態機、四關路線、碰撞、計分、技能、畫面資產與 Top 3，可在沒有板子時直接測試。

鍵盤使用 `A/D/W/J/K` 對應 `LEFT/RIGHT/JUMP/FIRE/SKILL`，`Enter` 是 `START/HOME`；畫面下方也有可按住的六顆測試鍵。它不模擬 PLL、TMDS 與 HDMI 電氣訊號，因此不是 gate-level 或 HDMI signal simulator。
