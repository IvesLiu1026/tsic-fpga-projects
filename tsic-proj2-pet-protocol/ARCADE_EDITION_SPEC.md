# TSIC PROJECT: ARCADE EDITION 規格

版本：A4，Tang Nano 4K 五鍵實體板版

## 1. 產品目標

把目前的 FPGA 遊戲改成一眼可辨識的 8-bit arcade 作品，同時保留營隊現場最重要的特性：

- 上電後立即可玩，不依賴網路、瀏覽器或 Mac 程式。
- 五顆外接按鍵各自負責移動、跳躍、射擊與技能，板載鍵獨立負責 START/HOME。
- 640x480、60 Hz HDMI 穩定輸出，所有畫面由 FPGA 即時產生。
- 視覺使用硬邊像素、有限色盤、機台式排版，不使用漸層、發光框、柔焦或大量裝飾卡片。
- 每一回合都有不同的吃金幣規則，而不是四次完全相同的倒數。
- 所有新增功能必須通過 RTL 測試、完整 P&R、時序分析及實體 SRAM 燒錄。

## 2. 硬體與資源邊界

目標晶片：`GW1NSR-LV4CQN48PC6/I5`

| 項目 | 晶片容量 | A4 實測 | 驗收要求 |
| --- | ---: | ---: | ---: |
| Logic | 4608 | 4454 (97%) | 完整 P&R 必須成功 |
| CLS | 2304 | 2296 (100%) | 不得有 unplaced cell |
| Register | 3573 | 1129 (32%) | 可用暫存器換組合邏輯 |
| BSRAM | 10 | 9 (90%) | 最多使用 9 塊 |
| Pixel clock | 25.2 MHz | Fmax 29.109 MHz | Fmax 至少 27.7 MHz |

實作原則：

- 不建立 640x480 framebuffer。影像維持逐像素串流渲染。
- 背景由座標位元與小型狀態機程序式產生，消耗 0 BSRAM。
- UI 使用既有 6x12 字型 ROM 與矩形／像素圖案。
- 遊戲事件牌在 PLAY 狀態重用排行榜閒置的同步字型 ROM，避免拉長主 HUD 路徑。
- 角色允許使用一張四姿勢 RGB565 atlas，物件維持 16x16 sprites。
- 碰撞維持每幀逐物件掃描，共用一套比較器。
- 物件繪圖使用 32 px lane equality 與 unsigned relative Y，不建立六套寬位元 AABB。
- 六個 raw inputs 使用各自 2-FF synchronizer，再共用一個取樣計數器做 debounce。

## 3. 視覺系統

### 3.1 美術方向

參考晚期 1980s 與早期 1990s 街機，不模仿特定作品：

- 8x8 基準網格，所有線條落在整數像素。
- 1 至 2 像素硬邊框，不使用 anti-aliasing。
- 主要色盤限制在 10 色內：煤黑、深靛灰、磚紅、芥末黃、青綠、鋼藍、暖白及三個陰影色。
- 深色遊戲場搭配暖色重點，避免整頁只剩藍紫霓虹。
- 資訊像機台面板，使用分隔線、刻度、狀態燈與大號分數，不使用漂浮卡片。

### 3.2 程序式背景

遊戲區由後到前包含：

1. 深色天空與每四列一條的低對比掃描線。
2. 由 X 座標位元產生的稀疏像素星點，僅使用暖白與芥末黃。
3. 遠景像素城市，不同 32/64 像素區塊形成高低建築。
4. 建築上的少量規則窗格，避免隨機噪點感。
5. 玩家附近的磚牆／機台地板帶，使用交錯 16x8 方塊。
6. 左右 8 像素機台邊框與底部實線，讓畫面有實體 cabinet 的框景。

星點與窗格保持靜態；實測移除四位元動畫計數器可讓完整 Top 3 版本維持面積預算，並避免 60 Hz 小物件閃爍。

### 3.3 角色 atlas

四個 32x32 RGB565 frame：

| Frame | 使用時機 | 姿勢 |
| ---: | --- | --- |
| 0 | 靜止／標題 | 正常站姿 |
| 1 | 地面移動 | 跑步跨步 |
| 2 | `player_y != PLAYER_Y` | 收腿跳躍 |
| 3 | Overclock 生效 | 手臂前伸的技能姿勢 |

共同限制：黑色短髮、圓眼鏡、黑外套、白上衣、短小 chibi 比例；16 色以內、透明背景、無文字、無光暈、無影子、無分離特效。

## 4. 遊戲流程

保留五個狀態：

```text
TITLE -> PLAY -> REWARD -> PLAY ... -> RESULT
   |                                     |
   +-------------- BEST -----------------+
```

- 每局四個 stage。
- Stage 1 至 3 結束後顯示 `STAGE CLEAR`，依序解鎖 BOUNCE、COUNTER、OVERCLOCK。
- Stage 4 結束後進入結果畫面，並以共享比較器把成績插入板端 Top 3。
- 剛載入 bitstream 時停在 `TSIC PROJECT` 首頁；遊戲中長按板載 START 約一秒可回首頁。

## 5. 四個 Arcade Stage

### Stage 1: RUSH

- 基礎教學與分數攻擊，學習長短跳、空中修正與 Pulse。
- `+1/+3/+5` 使用面值，危險物維持 `-3/-5`。
- 使用可記憶的階梯折返路線；結束後解鎖 BOUNCE。

### Stage 2: CHAIN

- 連續接到正分金幣會把 Chain 從 0 提高到 5。
- 每次正分額外獲得目前 Chain 的平坦加成，最高額外 +4。
- Chain 5 進入 FEVER：正分再乘 2，脈衝彈可貫穿危險物。
- 身體碰到危險物，或正分金幣落地漏接，Chain 歸零。
- HUD 右下顯示五格 Chain 燈。
- 下降踩中危險物得到 +3、兩格 Chain 並反彈；上升或側面碰撞仍受傷。
- 使用左右交錯的 slalom 路線；結束後解鎖 COUNTER。

### Stage 3: CODE

- 目標順序為 `+1 -> +3 -> +5`。
- 依序完成時，最後一枚 `+5` 另外得到 Jackpot +10。
- 接錯正分物件會重置；若接到 `+1`，直接視為新序列第一步。
- HUD 右下用三格燈顯示目前完成步驟。
- 危險物距離角色 96 px 內命中為 COUNTER：+5、兩格能量與兩格 Combo。
- 路線固定提供可學習的 `+1/+3/+5` 三連段；結束後解鎖 OVERCLOCK。

### Stage 4: OVERCLOCK

- 掉落速度從每幀 2 px 提高到 3 px。
- 所有正分金幣自動雙倍，子彈具貫穿效果。
- 五格能量時按 `SKILL` 啟動三秒 Overclock：掉落提高到 4 px/frame、生成加速、所有正分事件再 x2。
- 時間與世界不會暫停；這是玩家主動承擔速度壓力換取高分。
- 路線提高危險物比例，鼓勵以 COUNTER 快速充能。

## 6. 五鍵控制

| 輸入 | 遊戲中 | 選單中 |
| --- | --- | --- |
| `LEFT` | 向左移動 | 上一項 |
| `RIGHT` | 向右移動 | 下一項 |
| `JUMP` | 可變高度跳躍，按住時間決定高度 | 開始／確認 |
| `FIRE` | 發射一發脈衝彈 | 開始／確認 |
| `SKILL` | 第四關滿能量時發動 OVERCLOCK | 開始／確認 |
| 板載 `START/HOME` | 長按約 1 秒回首頁 | 首頁確認；其他頁回首頁 |

外接鍵由左到右固定為 `LEFT / RIGHT / JUMP / FIRE / SKILL`，FPGA pin 是 `19 / 16 / 13 / 17 / 18`；板載 START 是 pin 15。所有主要動作都有獨立按鍵，不使用 chord 或雙擊。

## 7. 戰鬥與技能

### Pulse Shot

- 畫面同時一發，由角色中央向上移動。
- 只摧毀 `-3/-5`；安全距離命中 +2，第四關普通命中 +3。
- 第三關起，96 px 內命中為 COUNTER：+5 且增加兩格能量。

### Jump / Stomp

- 跳躍期間仍可左右修正；放開 `JUMP` 會提早結束高推力上升段。
- 危險物身體 hurtbox 左右各縮 12 px；拾取箱左右各縮 6 px，兼顧公平與接幣手感。
- 正在下降且腳底進入危險物頂端 16 px 內才視為 BOUNCE，得到 +3 並反彈。
- 下降時從側面撞到危險物仍受傷，不能把整段下降當成無敵。
- 在最高點附近接幣觸發 PEAK，面值額外 +2。

### FEVER

- CHAIN stage 的技巧獎勵，不消耗能量。
- Chain 5 時正分翻倍，子彈貫穿；斷鏈立即結束。

### OVERCLOCK

- 第四關解鎖，收集閃電、射中危險物或 COUNTER 可充能。
- 滿五格時按 `SKILL` 啟動三秒；`FIRE` 與技能鍵互不占用。
- 世界與倒數繼續，掉落和生成反而加速，所有正分事件加倍。

## 8. 技巧解鎖

| 關卡完成 | 下一關新增能力 |
| --- | --- |
| RUSH | `BOUNCE` 下降踩踏與反彈 |
| CHAIN | `COUNTER` 近身射擊判定 |
| CODE | `OVERCLOCK` 滿能量高風險加速 |

關卡間沒有游標選擇，`JUMP`、`FIRE` 或 `SKILL` 直接繼續，避免數值 perk 稀釋核心操作。

## 9. HUD 與畫面

### PLAY

- 上方 64 px：stage 名稱／編號、分數、最高分、時間。
- 中間 352 px：程序式城市遊戲場。
- 下方 64 px：OVERCLOCK 五格能量、Combo、CHAIN/CODE 進度燈。
- 中央固定事件牌顯示綠色 `+NN`、紅色 `-NN`、藍色 `T+NN` 或黃色 `E+NN`。
- 加減分時 SCORE 同步變色；受傷時左右機台邊緣短暫紅閃。
- `PEAK / BOUNCE / COUNTER` 名稱與數值事件分開顯示，玩家能辨識碰撞原因。

### TITLE

- 深色 cabinet 面板、大型 `TSIC PROJECT` 像素 marquee、角色機台螢幕。
- 僅保留 `START` 與 `BEST` 兩個操作，不放教學文案。

### REWARD / RESULT / BEST

- 全螢幕深色面板與粗像素框。
- REWARD 改為單一 `STAGE CLEAR / TECH ONLINE` 畫面，不使用 perk 卡片。
- 選取狀態用實心芥末黃／磚紅色條，不使用發光描邊。
- Result 保留 grade、score、best 與 restart。
- BEST 顯示降冪 Top 3；三列共用第二個同步字型 pROM，避免拉長主 UI decoder 的 timing path。
- Top 3 在 reset 或斷電後清除，不宣稱為非揮發儲存。

## 10. MacBook 鍵盤與音訊

### 現有 USB-C 可以做什麼

Tang Nano 4K 的板載 BL702 在官方設計中提供 USB-JTAG。這條線可供電、偵測 JTAG、燒錄 SRAM/Flash，但目前沒有接到遊戲邏輯的 USB HID 或 USB-UART 資料通道。因此：

- MacBook 鍵盤不能透過目前這條 USB-C 直接控制 FPGA 遊戲。
- FPGA 也不能透過目前這條 USB-C 直接命令 MacBook 播放聲音。
- 瀏覽器 simulator 仍可直接使用 MacBook 鍵盤與 Web Audio，但那不是實體板輸入。

### 建議的 Mac Bridge 擴充

需要一個 3.3V USB-UART 轉接器與兩個空閒 3.3V FPGA GPIO：

```text
Mac keyboard -> companion app -> USB-UART TX -> FPGA UART RX
FPGA event -> FPGA UART TX -> USB-UART RX -> companion app -> macOS audio
```

- Mac 傳送按鍵按下／放開 bitmask，FPGA 合併實體鍵與 UART 鍵。
- FPGA 回傳 `SHOT/HIT/COIN/BOUNCE/COUNTER/OVER/RESULT` 單-byte 事件。
- Mac companion 使用系統音訊播放短促 chip sound。
- 目前按鍵所在 Bank 為 1.8V，不可直接接常見 3.3V UART；必須選用排針上的 3.3V Bank GPIO，或加 level shifter。

### 不建議的方案

- 改寫 BL702 並在配置後重用 JTAG 腳：會影響重新燒錄及除錯，營隊風險太高。
- 直接加入 HDMI Audio：目前核心只產生視訊 TMDS，完整 data-island/audio packetizer 會吃掉已很緊的 CLS。

### 最省資源的板端音效

外接被動蜂鳴器到一個 3.3V GPIO，使用約數十個 LUT 的方波音效器。這不會由 MacBook 喇叭出聲，但最適合目前晶片容量。

## 11. 驗收條件

- 九組 RTL 測試全過，包含五鍵、碰撞、事件回饋、stage/combo/sequence、Top 3、reset 與 debounce。
- `git diff --check` 無錯誤。
- 完整 Gowin synthesis、placement、routing 及 bitstream 成功。
- Setup violations = 0；Hold violations = 0。
- Pixel Fmax >= 27.7 MHz。
- Logic 不高於 A4 的 4454，BSRAM 不超過 9/10，且 placement/routing 必須完成。
- JTAG SRAM load 100%，CRC Success。
- 實體螢幕確認標題、背景、四 stage HUD、角色四姿勢、四色事件牌與所有五鍵操作。
