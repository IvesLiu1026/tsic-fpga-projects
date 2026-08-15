# BIT NUT RUSH Optimization Log

目標器件：Tang Nano 4K `GW1NSR-LV4CQN48PC6/I5`。最低 gate 是 Pixel Fmax
≥25.2 MHz、setup/hold=0、TNS=0、reset recovery/removal 為正；
本專案另外採用 Logic/CLS≤90%、Fmax≥30 MHz 的安全目標。

## 正式嘗試

| 版本 | 主要改動 | Logic | CLS | Pixel Fmax | 結果 |
|---|---|---:|---:|---:|---|
| E0 | active pixel 平行比較全部 8 slots | 5889 / 4608 | — | — | 拒絕：超過器件容量 |
| E1 | horizontal blanking 掃 8 slots，只留 3 descriptors | 4113（90%） | 2151（94%） | 18.468 MHz | 拒絕：CLS 與 timing 不合格 |
| E2 | renderer 輸出 4-bit palette index；RGB 與 video metadata 加 pipeline register | 3854（84%） | 2094（91%） | 28.006 MHz | 拒絕：CLS 超過安全目標 |
| E3 | 移除重複 13-bit `time_frames`，共用 `seconds_left + second_phase` | 3685（80%） | 2026（88%） | 30.355 MHz | 當時接受；後續測試發現磁鐵邊界 bug |
| E4 | 磁鐵範圍比較擴成 9/10-bit，修掉 8-bit `y+92` overflow | 3705（81%） | 1997（87%） | 25.498 MHz | 正確但拒絕：未達 30 MHz 安全目標 |
| E5 | pickup type/register boundary，把計分與技能從 slot scan 拆開 | 3586（78%） | 1991（87%） | 29.588 MHz | 正確但拒絕：差 0.412 MHz |
| E6 | 每 slot 拆成移動／碰撞兩拍；鏡像座標先 register，video metadata 同步延遲 | 3621（79%） | 1996（87%） | 31.042 MHz | 五鍵版當時接受 |
| E7 | production 改三鍵：60 Hz short/long chord、方向鎖、BTN3 飛行；保留獨立五鍵 profile | 3697（81%） | 2020（88%） | 32.305 MHz | 當時接受；已由 E8 取代 |
| E8 | 寫實 shared-palette 4-bpp atlases、同步 ROM pipeline、連跳／二段跳 state | 3462（76%） | 1979（86%） | 35.018 MHz | 當時接受；已由 E9 取代 |
| E9a | 密集雨陣、road item、高低／空中障礙、平台、鴻溝第一版 | 4004（87%） | 2149（94%） | 29.183 MHz | 拒絕：CLS 與安全時脈 |
| E9b | road owner index、8px 平台 painter、共用 terrain left | 3907（85%） | 2112（92%） | 30.742 MHz | 拒絕：CLS |
| E9c | 地形寬度 64/48、共用 world speed | 3873（85%） | 2099（92%） | 32.001 MHz | 拒絕：CLS |
| E9d | bank 共用 total score；state/renderer AABB 改 delta | 3789（83%） | 2046（89%） | 25.785 MHz | 資源通過，拒絕：未達 30 MHz 安全時脈 |
| E9 | BTN3 edge 先進 sticky register，再由下一個 frame 消費 | 3716（81%） | 2033（89%） | 33.985 MHz | 接受；目前 production |

最終 E9：

```text
Logic              3716 / 4608  81%
Register            932 / 3573  27%
CLS                 2033 / 2304  89%
BSRAM             4 pROM / 10    40%
DSP                    0 / 16     0%
Pixel Fmax                    33.985 MHz
Setup / hold endpoints         0 / 0
Setup / hold min          +6.259 / +0.552 ns
Recovery / removal min   +0.567 / +2.289 ns
TNS                            0.000 ns
```

## Runner-world 的最後資源／時序收斂

E9 沒有刪掉任何使用者要求的玩法。路面物仍和天空落物共用 8 slots，但同時
最多一枚，所以用 `ground_slot_valid + ground_slot_index` 取代 8-bit
one-hot；平台 top 固定為 144/176 且以 `logical_y[7:3]` 畫 8-pixel row；
terrain left edge 與 world speed 也各只算一次。

最後兩個關鍵改動是：

1. 銀行操作直接重用已存在的 `total_score` 飽和加法結果；障礙碰撞與
   16/32px sprite bounds 用 signed delta/borrow 判斷，atlas local coordinate
   直接取 delta 低位。這把 CLS 壓到 89%，但改變 placement 後 Fmax 暫時只
   有 25.785 MHz。
2. BTN3 的短按 edge 只先進 `jump_pending` sticky register；若 edge 恰好和
   `frame_tick` 同拍，就保留到下一 frame 消費。這切斷
   `jump_sampled -> gameplay priority tree` 長路徑，最終達到 33.985 MHz。
   短按仍不遺失，最壞只多一個 frame latency，state/full-video/full-spec
   contract 都已覆蓋。

## 為什麼 E0 失敗

Verilog `for` 不是軟體 CPU 免費重複執行。如果在一個組合 block 中對 8 個
slots 同時做 AABB、sprite row 與優先選色，synthesis 會複製比較器與 mux。
原始碼看起來只有一個迴圈，實際電路卻有八份，Logic 直接超出 4608。

## 為什麼 descriptor 還不夠

E1 已把 active-pixel fan-in 從 8 降到 3，但 renderer 仍直接產生 RGB888，
每個 scene branch 都攜帶 24-bit mux。高 fan-out control 和寬色彩 mux 造成
CLS 壓力與 18.468 MHz 長路徑。

## 4-bit palette pipeline

E2 讓 renderer 只決定 4-bit index，下一拍由一個 palette table 轉 RGB888。
這同時建立清楚的 register boundary。因 RGB 晚一拍，`de/hsync/vsync` 也必須
延遲一拍；否則畫面內容會越過 active-video 邊界。這版已達器件最低 timing，
但 CLS 91% 仍太靠近 placement 風險。

## 共用時間狀態

遊戲本來同時保存 5400-frame 倒數與顯示秒數。E3 改為只保存：

```text
seconds_left  7 bits
second_phase  6 bits（59..0）
```

兩者已能表示 90 秒倒數，不需要另一份 13-bit frame counter。這項看似很小的
狀態縮減也讓控制與比較 mux 變窄，當時達到 CLS 88%、Fmax 30.355 MHz。

## 測試抓到的磁鐵 overflow

擴充 deterministic skill test 後，`target_y + 92` 在 8-bit 運算中會於靠近
地面時回捲，造成畫面上很近的金幣沒有被磁鐵吸引。E4 把比較兩側明確擴成
9/10 bits，功能測試通過，但 P&R 揭露這些比較又和 slot collision enable
串成長路徑，Fmax 只剩 25.498 MHz。

E5 增加 `pickup_pending` 與 `pickup_type_pending`：slot 掃描只記錄拾取類型，
下一個 clock 才更新分數、HP、risk 與技能 timer。資源和 timing 明顯改善，
但 29.588 MHz 仍未達自訂 30 MHz 安全目標。曾另外試過 route option 0
（25.751 MHz）、route option 2（27.090 MHz）、place option 1 與
35 MHz synthesis target（後兩者仍為 29.588 MHz）；都保留為拒絕證據，
沒有藉由降低 gate 宣稱完成。

## 最終 register boundaries

E6 將每個 slot 的共享 datapath切成：

```text
move/magnet -> coordinate registers -> collision -> pickup register -> effect
```

一個 frame 只多花約八個 pixel clocks，對 60 Hz 完全無感，卻切斷
`player_y -> slot_valid CE` 長路徑。renderer 也把
`mirror ? 319-x : x` 先存入 `world_x` register，並讓 RGB、DE、HS、VS
一起多延遲一拍，切斷 `mirror_timer -> color_index` 長路徑。完成後重跑
state/full-video、七場景像素輸出、Verilator 虛擬板和正式 P&R，得到
31.042 MHz。

## 三鍵 adapter 的成本與取捨

E7 新增 6-bit frame counter、`chord_active/long_fired/break_seen` 與少量
比較／控制邏輯；預設 top 同時移除兩個實體 input synchronizers，未用的
debounce lanes 由常數高電位餵入。完整 production P&R 不是只合成 adapter
單元，最終相較 E6 為 Logic +76、CLS +24、Register -3；placement 改變後
Fmax 反而由 31.042 提升到 32.305 MHz。CLS 88% 仍低於本專案 90% gate，
但已接近上限，因此後續寫實 sprites 和二段跳仍重新跑完整正式 P&R，沒有
沿用 E7 報告。

## 從程序式角色到 shared-palette sprites

E7 的 FPGA 角色、道具與障礙主要由座標比較和少數 palette 色塊程序式繪製，
優點是 BSRAM 0/10，缺點是外觀只能是簡化符號，而且每增加輪廓、姿勢或物件
細節就會增加 active-pixel 比較器、控制 fan-in 與 LUT mux。Browser 有高品質
PNG 不代表 FPGA 能免費顯示同一張大圖。

E8 保留透明 RGBA source，再 deterministic 轉為三個固定順序 atlas：

```text
squirrel   8 poses × 32 × 32 × 4-bit = 8192 words
items     16 slots × 16 × 16 × 4-bit = 4096 words
obstacles  4 kinds × 32 × 32 × 4-bit = 4096 words
```

三者共用 `bit_nut_palette.v` 的 16 色；index 0 固定透明。松鼠八姿勢包含
idle、三個跑步 frame、第一跳、二段跳、下落與受傷；clone、閃爍與技能狀態
優先用 palette tint 重用同一份像素，而不是再複製 atlas。代價是使用 4/10
BSRAM：8192-word 松鼠占兩顆 pROM，兩個 4096-word atlas 各占一顆。

這次 E7 → E8 同時包含素材 pipeline 和少量二段跳狀態，因此不能把所有差異
單獨歸因於 ROM；完整設計的淨變化仍可量化：

```text
Logic      3697 -> 3462   -235
CLS        2020 -> 1979    -41
Register    885 ->  903    +18
BSRAM         0 ->    4     +4
Fmax      32.305 -> 35.018 +2.713 MHz
```

也就是用仍在 10 顆上限內的 4 顆 BSRAM，換得更真實的角色／物件與更多動作，
同時降低程序式圖形的 Logic/CLS 壓力。這是 Tang Nano 4K 上比 framebuffer
合理的取捨；大型場景與 HUD 仍維持程序式繪製。

## 為什麼 sprite ROM 必須同步 pipeline

若把 16,384 個 4-bit atlas words 當非同步 combinational array 讀取，Gowin
可能將它展開成大量 LUT/mux，既浪費 Logic 又把 ROM address 拉進 pixel
critical path。`bit_nut_index_rom.v` 因此只在 `posedge clk` 讀取，讓 Gowin
穩定 inference 成 pROM BSRAM。

同步讀取會晚一拍，所以不能只延遲像素。`bit_nut_sprite_overlay.v` 同拍保存
scene color、squirrel/item/obstacle hit、clone 和 flash metadata；ROM index
回來後才依「障礙 < 道具 < 松鼠」合成透明像素。palette RGB output 又有一個
register，因此 `de/hsync/vsync` 全部跟著延遲兩拍。若少任何一拍，角色會向
背景偏移一 pixel，最右邊也可能越過 active-video 邊界。`sprite_rom_tb`、
`full_video_tb` 和 13 個 RTL frame 專門交叉檢查這個 latency。

## 連跳／二段跳的硬體成本

二段跳沒有增加另一套 physics datapath；仍共用原本一組 Q4
`player_y/player_vy` 加法器，只新增 2-bit `jump_stage`、BTN3 pending edge
latch 和 variable-height hold ownership。stage 0/1/2/3 分別代表 surface、
第一跳、第二跳與 flight/post-flight lock。空中第二次合法 press 只重新載入
同一個垂直速度 register，第三次 press 不產生新的 datapath。

BTN3 edge 在 pixel clock domain 先保存到下一個 60 Hz `frame_tick`，避免很短
的實體按鍵事件剛好落在兩個 frame 之間。PAUSE 不更新 stage/physics；flight
覆寫普通跳躍，且到期後維持 stage 3 直到落地。這些狀態雖增加少量 Register，
而 E9 完整 P&R 仍為 Register 27%、Logic 81%、CLS 89%。

## 保留的警告

Gowin synthesis/P&R 仍顯示已核對警告：

- 31 個 `EX3791`：其中 29 個是 renderer 對已有 range guard 的局部座標／
  glyph row 做低位截取，2 個是既有 TMDS disparity 算術；輸出尺寸已由
  unit、full-video 和 RTL frame tests 驗證。
- 保留的 `bit_nut_input_mapper`／`top_5btn` 不在預設三鍵 hierarchy；只有
  `BIT_NUT_PROFILE=5btn` 才會成為 active design。三鍵 adapter 有獨立 test。

Gowin 也會指出 CLKDIV output 被辨識為 generated clock 但未由 SDC 顯式建立；
正式 STA 報告仍列出該 25.2 MHz clock、Fmax 33.985 MHz、TNS 0 和 0 個違反。
這項工具警告保留在已知事項，實體板驗證時仍需確認 HDMI。

## 接受與拒絕原則

只有 Browser 或 RTL simulation 看起來正常不能接受版本；每一次資源重構都重跑：

1. state/unit tests；
2. full video compile；
3. 13 個 RTL frames（含第一跳／二段跳、平台、鴻溝與密集雨陣）與 contact sheet；
4. 官方 Gowin synthesis + P&R；
5. resource、setup、hold、TNS、recovery、removal 報告。

最終 bitstream SHA-256：
`feb0558b19df354480cae216b5d6cf4a1b7a79d832e1722e0df92803329aca80`。

以上「接受」只代表 asset、Browser、RTL、Verilator、synthesis、P&R 與
bitstream gates 完成。目前沒有 Tang Nano 4K 實體板，尚未驗證 Programmer
寫入 SRAM、真實 HDMI monitor lock/畫質，以及 BTN1–BTN3 的 bounce、方向和
長按手感；虛擬板畫面不能被記為實機證據。
