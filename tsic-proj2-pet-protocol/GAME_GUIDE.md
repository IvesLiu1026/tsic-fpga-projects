# TSIC PROJECT 遊戲指南

這是 Tang Nano 4K 實體板上的 640x480、60 Hz 五鍵復古街機遊戲。遊戲邏輯、畫面、排行榜與角色動畫全部在 FPGA 內執行，不需要瀏覽器或 Mac 程式。

## 快速開始

1. 接好 Tang Nano 4K、HDMI 螢幕與五顆外接按鍵。
2. 載入 bitstream 後會停在 `TSIC PROJECT` 首頁。
3. 左右選擇 `PRESS ACTION` 或 `BEST`，按 `JUMP`、`FIRE`、`SKILL` 或板載 `START` 確認。
4. 四關結束後會顯示結果，並把分數插入板端 Top 3。

bitstream 路徑：

```text
build/gowin_pet/impl/pnr/hdmi_pet.fs
```

## 五鍵操作

| 輸入 | 遊戲中 | 選單中 |
| --- | --- | --- |
| `LEFT` | 向左移動，空中可修正 | 切換選項 |
| `RIGHT` | 向右移動，空中可修正 | 切換選項 |
| `JUMP` | 跳躍；按住較高、放開較低 | 確認／繼續 |
| `FIRE` | 發射一發 Pulse | 確認／繼續 |
| `SKILL` | 第四關滿五格時啟動 Overclock | 確認／繼續 |
| 板載 `START/HOME` | 長按約一秒回首頁 | 首頁確認；其他頁短按回首頁 |

五顆外接鍵由玩家看到的左到右排列，全部是 active-low、Bank 3、1.8 V、內部 pull-up：

| 外接鍵 | 功能 | 麵包板欄位 | FPGA pin |
| --- | --- | ---: | ---: |
| `BTN1` | `LEFT` | 22 | 19 |
| `BTN2` | `RIGHT` | 18 | 16 |
| `BTN3` | `JUMP` | 19 | 13 |
| `BTN4` | `FIRE` | 20 | 17 |
| `BTN5` | `SKILL` | 21 | 18 |

板載 pin 15 是獨立 `START/HOME`，板載 pin 14 是 reset；兩者都不屬於五顆外接鍵。完整接線 source of truth 是 [`../TANG_NANO_4K_5BUTTON_SPEC.md`](../TANG_NANO_4K_5BUTTON_SPEC.md)。

## 遊戲流程

```text
TSIC PROJECT
  -> RUSH
  -> STAGE CLEAR: BOUNCE
  -> CHAIN
  -> STAGE CLEAR: COUNTER
  -> CODE
  -> STAGE CLEAR: OVERCLOCK
  -> OVERCLOCK
  -> RESULT / TOP 3
```

- 每局四關，每關基礎 18 秒。
- 關卡間不再選數值 perk，而是自動解鎖新的操作技巧。
- 掉落不是完全亂數，每一關都有可觀察、可記憶的八步路線。
- Top 3 保留到 FPGA reset 或斷電，並非非揮發儲存。

## 技巧系統

### 長短跳

- 按 `JUMP` 起跳。
- 很快放開是短跳，繼續按住 `JUMP` 會延長上升段。
- 空中仍可使用單一方向鍵修正水平位置。
- 跳躍、射擊與技能是三顆獨立按鍵，不需要 chord，也不會和回首頁衝突。

### PEAK

在跳躍最高點附近接到正分金幣會顯示 `PEAK`，並在原面值上額外加 2 分。加成會先計入，再套用 FEVER 或 Overclock 倍率。

### BOUNCE

第二關開始解鎖：

- 只有角色正在下降時，從上方踩中 `-3/-5` 才算成功。
- 成功得到 3 分、增加兩格 Combo，並向上反彈。
- 上升時或從側面撞到仍會扣分，因此不能只靠一直跳來無敵。

### COUNTER

第三關開始解鎖：

- 危險物靠近角色約 96 px 內時才開槍命中，判定為 Counter。
- Counter 得到 5 分、兩格能量與兩格 Combo。
- 提早射擊比較安全，但只有 2 分與一格能量。
- 畫面中央會短暫顯示 `COUNTER`，方便確認時機。

### OVERCLOCK

第四關開始解鎖。能量滿五格時按 `SKILL` 啟動三秒：

- 遊戲不暫停，掉落由每幀 3 px 加速到 4 px。
- 生成間隔縮短，畫面上的壓力會增加。
- 所有正分事件再乘 2，包含金幣、PEAK、BOUNCE、射擊與 Counter。
- 第四關原本已有金幣 x2，因此 Overclock 期間金幣最高為 x4。
- 倒數照常進行，這是主動提高風險換分數，不是保命無敵技。

## 四個關卡

### 1. RUSH

- 練習左右移動、長短跳與 Pulse。
- 路線以逐步上升再折返的金幣階梯為主。
- `+1/+3/+5` 依面值計分；直接碰到 `-3/-5` 依面值扣分。
- 完成後解鎖 BOUNCE。

### 2. CHAIN

- 連續接到正分物件會把 Combo 提高到 5。
- 每次正分額外得到接取前的 Combo 加成，最高額外 +4。
- Combo 5 進入 FEVER：正分再乘 2，Pulse 可貫穿危險物。
- 漏接正分或直接撞上危險物會歸零。
- 路線左右交錯，要求玩家在接幣、射擊與踩踏之間切換。
- 完成後解鎖 COUNTER。

### 3. CODE

- 依序接到 `+1 -> +3 -> +5`，最後一枚額外得到 Jackpot +10。
- 接錯正分會重置；接到新的 `+1` 會重新開始序列。
- 關卡路線會重複提供可辨識的 `+1/+3/+5` 三連段。
- 此關首次開放近身 Counter。
- 完成後解鎖 OVERCLOCK。

### 4. OVERCLOCK

- 基礎掉落速度提高為每幀 3 px，正分金幣自動 x2。
- Pulse 可貫穿危險物。
- 路線有較多 `-3/-5`，適合用 Counter 建立能量。
- 五格滿後啟動 Overclock，嘗試在更快的三秒內衝高分。

## 掉落物

| 圖示 | 效果 |
| --- | --- |
| `+1` | 基礎分數 +1 |
| `+3` | 基礎分數 +3 |
| `+5` | 基礎分數 +5 |
| `-3` | 身體碰撞時 -3 |
| `-5` | 身體碰撞時 -5 |
| 時鐘 | 當前關卡 +3 秒 |
| 閃電 | 能量 +1，最多五格 |

## 碰撞與分數提示

- 正分金幣使用較寬鬆的拾取箱，角色左右各縮 6 px、上方縮 4 px、下方縮 4 px。
- `-3/-5` 使用較窄的受傷箱，角色左右各縮 12 px、上方縮 8 px、下方縮 4 px，透明 sprite 邊緣不會輕易誤傷。
- BOUNCE 必須處於下降段，而且角色腳底進入危險物頂端 16 px 內；下降時從側面撞到仍算受傷。
- Pulse 使用完整 `6x14` AABB，不再只用單點判定，因此擦到危險物也能穩定命中。
- 每次事件會在畫面中央顯示固定像素牌：綠色 `+05` 是加分、紅色 `-03` 是扣分、藍色 `T+03` 是加時間、黃色 `E+01` 是加能量。
- 發生加減分時上方 SCORE 同步變色；受傷時左右 cabinet 邊緣會短暫變紅。
- `PEAK`、`BOUNCE`、`COUNTER` 會另外顯示技巧名稱，所以能區分普通碰撞與技術動作。

## 建議打法

1. 短跳用來快速回到地面接下一枚，高跳用來提早搶位置。
2. 安全時提早射擊，想衝分時等危險物進入 Counter 距離。
3. BOUNCE 後立刻修正方向，可以把踩怪反彈接到下一枚高空金幣。
4. CHAIN 不要只追高面值，維持 Combo 5 的 FEVER 通常更重要。
5. CODE 先辨識完整三連段；路線不對時可以放掉 `+3/+5`，等下一個 `+1`。
6. 第四關先存滿五格，再挑畫面仍有金幣與障礙的時機啟動 Overclock。

## 畫面

- 首頁：`TSIC PROJECT` marquee、像素機台、角色螢幕、`PRESS ACTION` 與 `BEST`。
- 上方 HUD：關卡、分數、最高分與倒數。
- 下方 HUD：Overclock 五格能量、Combo 與 CODE 進度。
- 技巧提示：`PEAK`、`BOUNCE`、`COUNTER` 會短暫出現在遊戲場。
- 事件提示：中央像素牌顯示實際 `+/-` 分數、時間或能量變化。
- 關卡結束：`STAGE CLEAR`、即將上線的新技巧與四格進度。
- BEST：板端 Top 3，斷電或 reset 後清除。

## macOS 測試、預覽與重建

### 瀏覽器等價模擬器

沒有板子時可直接啟動目前 A4 遊戲的網頁版：

```bash
cd /path/to/tsic-fpga-projects/tsic-proj2-pet-protocol
./run-sim.sh 8877
```

開啟 `http://127.0.0.1:8877/sim/`。網頁版使用 640x480 canvas 與固定 60 Hz step，並同步 FPGA 的五個遊戲狀態、四組八步掉落路線、六個物件槽、碰撞盒、長短跳、Pulse、Combo/FEVER、CODE、COUNTER、Overclock、事件牌與 Top 3。

| 網頁輸入 | 功能 |
| --- | --- |
| `A` / `←` | `LEFT` |
| `D` / `→` | `RIGHT` |
| `W` / `↑` / `Space` | `JUMP` |
| `J` / `X` | `FIRE` |
| `K` / `C` | `SKILL` |
| `Enter` / `Esc` | `START/HOME` |

畫面下方六顆按鈕可用滑鼠或觸控按住。短於一個 frame 的網頁點按會鎖存成一次有效輸入，避免瀏覽器在兩次 60 Hz 取樣間漏鍵；長按跳躍高度與方向移動仍依照原本 frame 邏輯。

這是 FPGA 遊戲狀態與 renderer 的瀏覽器移植，不會模擬 Gowin PLL、TMDS serialization、HDMI 電氣訊號或 FPGA timing closure。排行榜和板端一樣是 volatile；重新整理或按 reset 會清除。

### RTL 與 bitstream

```bash
cd /path/to/tsic-fpga-projects/tsic-proj2-pet-protocol

# 九組規則測試
./run-rtl-tests.sh

# 從 RTL 像素串流擷取首頁、關卡結束、遊戲 HUD 與四種事件牌
./render-rtl-preview.sh

# Gowin synthesis、P&R、timing 與 bitstream
./build-fpga.sh
```

RTL 預覽輸出：

```text
art/rtl-preview/title.png
art/rtl-preview/stage-clear.png
art/rtl-preview/gameplay.png
art/rtl-preview/collision-plus.png
art/rtl-preview/collision-damage.png
art/rtl-preview/collision-time.png
art/rtl-preview/collision-energy.png
```

## 燒錄 SRAM

實體板是共享資源。燒錄前先確認 `/tmp/tsic2026-board.lock` 不存在，且沒有其他 task 正在使用板子。

```bash
cd /path/to/tsic-fpga-projects
./tools/tsic-upload.sh \
  tsic-proj2-pet-protocol/build/gowin_pet/impl/pnr/hdmi_pet.fs
```

看到以下內容才算完成：

```text
Load SRAM: 100.00%
CRC check: Success
```

SRAM 版本斷電後消失。非揮發 Flash 應在實體畫面與五鍵都驗證完成後才寫入。

## MacBook 鍵盤與音訊

- 板載 USB-C 目前是供電與 USB-JTAG，不是遊戲可讀的 HID/UART。
- 現有 HDMI RTL 只輸出影像，不含 HDMI audio packet。
- Mac 鍵盤與 Mac 喇叭若要接到實體遊戲，需要外接 3.3V USB-UART 與可用的 3.3V bank GPIO。
- 按鍵 bank 是 1.8V，不可把常見 3.3V UART 直接接到按鍵 pin。
- 瀏覽器 simulator 可直接使用 Mac 鍵盤；目前未加入音效，且不會把鍵盤事件送進實體 FPGA。

## 角色與字型資產

角色 atlas：

```text
png/player_arcade_4x32.png
src/assets/player_arcade_4x32.mem
src/assets/player_arcade_idle_32.mem
```

重建資產：

```bash
python3 tools/build_arcade_sprites.py
python3 tools/build_font.py
```

角色 frame 順序為 `idle, run, jump, overclock`；圖片使用 nearest-neighbor、最多 16 色與 RGB565，透明像素固定為 `0000`。
