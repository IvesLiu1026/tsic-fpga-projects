# Coinfall Game Guide

## 核心目標

在雨夜城市中維持能量、建立 combo、接住金幣並避開右側障礙。遊戲沒有固定
關卡終點，移動速度與一般掉落密度會隨 travel 提升；高分關鍵是掌握可變高度
跳躍、長按滑行、磁鐵時機、飛行路線與四種懲罰的應對。

## 開始、結束與回首頁

- Title 畫面按任一遊戲鍵開始。
- Energy 歸零時進入 `RUN OVER`，並把分數插入 Top 3。
- Game-over 畫面按任一遊戲鍵立即重來。
- 遊戲中同時按住 LEFT + RIGHT 約 45 frames，可記錄當局分數並回首頁。
- 板載 Pin 14 為完整系統 reset，也會清除 FPGA 內的 volatile Top 3。

## 基本操作

### 水平移動

一般模式每 frame 移動 2 logical pixels，範圍為 `x=32..112`。角色留在畫面
左側，玩家要同時判斷下雨落點與由右方接近的障礙。

飛行模式每 frame 移動 3 logical pixels，範圍放寬為 `x=16..272`，只使用
LEFT/RIGHT。`REVERSE` 生效時，左右控制會暫時交換。

### 跳躍與二段跳

正常物理：

- 地面 jump impulse：`-88/16 pixel per frame`。
- 空中第二跳：`-76/16 pixel per frame`。
- 上升時按住 JUMP，重力為 `+3/16`；放開後為 `+6/16`。
- 下降速度上限為 `112/16 = 7 pixels/frame`。

因此短按可越過 spikes，長按適合 crate；tower 通常需要長按高跳或二段跳。

`SLOW` 懲罰期間：

- 第一跳改為 `-64/16`，第二跳改為 `-56/16`。
- 按住上升時重力為 `+2/16`，其他時間為 `+3/16`。

角色會以比較慢、比較弱的弧線上升，必須更早起跳。

### 長按滑行

滑行沒有固定 timer：

- 角色在地面時按住 SLIDE 就保持低姿勢。
- 放開 SLIDE 立即站起。
- 空中按住不會立刻滑行，但若落地時仍按住，會直接進入滑行。
- 飛行模式忽略 SLIDE。

這讓玩家可以完整穿過 sign，不會因固定倒數在障礙中途自動站起。

### 磁鐵

- 長按 BTN5 啟動，meter 每 frame 減 1。
- 放開或 meter 歸零後，每 8 frames 回復 1 點。
- Coin、gold、flight 與 Energy 補包會朝角色中心移動，紅色懲罰正常不受
  吸引。
- 磁鐵啟動後前 10 frames 內收集物品會額外得到 `+20`。
- 一般 coin/gold 回復 3 meter；flight 回復 12 meter。
- `REPULSE` 期間若按住磁鐵，包含紅色懲罰在內的掉落物都會被推離角色。

磁鐵適合短脈衝修正路線。反磁鐵狀態下持續按住只會消耗 meter 並把獎勵推走。

## 掉落物

| 類型 | 基礎分數 | 效果 |
|---|---:|---|
| Coin | 10 | `coins +1`、magnet `+3` |
| Gold | 50 | `coins +1`、magnet `+3` |
| Flight | 100 | 啟動 420-frame 飛行、energy `+14`、magnet `+12` |
| Energy Pack | 25 | 青色醫療箱；energy `+20`，上限 63 |
| Reverse | 0 | 紅色雙向箭頭；左右交換 255 frames |
| Slow | 0 | 紅色沙漏；慢跳 255 frames |
| Repulse | 0 | 紅色爆散環；反磁鐵 255 frames |
| Storm | 0 | 紅色閃電；高速雨 255 frames |

每局 seed 會把玩家在 title 等待的 frame 數低 8 位混入 LFSR，因此不同時間按下開始，
後續落點、間隔與種類序列也不同。前 160 travel 是短安全區，只有 7/8 coin 與
1/8 gold；`160..479` travel 或障礙位於畫面中段時改用 reward-only pool：50%
coin、25% gold、12.5% flight、12.5% Energy Pack。完整池開啟後，每次一般生成
使用 32 個等機率分支：

| 結果 | 分支數 | 機率 |
|---|---:|---:|
| Coin | 20 | 62.5% |
| Gold | 4 | 12.5% |
| Flight | 2 | 6.25% |
| Energy Pack | 2 | 6.25% |
| 四種懲罰之一 | 4 | 12.5% |

懲罰種類混合 LFSR 兩組位元決定，圖示形狀和實際效果永遠一致。相較前一版，
gold、flight、Energy Pack 與懲罰的比例都加倍，完整池的非普通 coin 比例從
18.75% 提高到 37.5%。

一般雨的初始 x 為
`24 + (lfsr[7:0] XOR lfsr[15:8])`，y 使用高 nibble 成為 `24..39`。全體物件共用風向，依序
左、靜止、右、靜止，每 64 frames 切換，讓落線有變化而不增加每個 slot 的
速度或方向欄位。

掉落物離開底部或左右邊界會釋放 slot。一般模式漏掉 coin/gold 會破 combo；
飛行模式漏掉獎勵不會。

## 飛行模式

Flight pickup 會清除現有掉落、懲罰與障礙，接著進入 420 frames，約 7 秒的
正向獎勵關卡：

1. 前 90 frames 自動上升到飛行高度。
2. 中間 240 frames 保持高度。
3. 最後 90 frames 顯示 `LANDING`，自動下降並把角色帶回一般活動範圍。

飛行期間：

- 只需要 LEFT/RIGHT，jump、slide、magnet 不參與控制。
- 障礙停用，所有新掉落都是 coin 或 gold。
- 生成位置依 `56, 96, 136, 176, 216, 176, 136, 96` 循環排列。
- 路線先向右斜行，再平順折返向左，不使用隨機 x。
- 最左與最右轉向點為 gold，其餘為 coin。
- 約每 9 frames 生成一個，下降速度為 2 logical pixels/frame。
- 每 frame 生存分為 `+2`，一般模式則為 `+1`。
- Energy 不自然衰減；magnet meter 每 8 frames 回復 1。

右上狀態先顯示 `FLIGHT`，進入最後 90 frames 後切換成橘色 `LANDING` 與
倒數條。倒數結束會清除飛行物件並確實回到地面，不會停在半空。

## 懲罰圖示與效果

四種懲罰都使用同一個紅色警示色，但形狀在碰撞前就公開效果。命中後持續
255 frames，約 4.25 秒，右上角會用相同紅色顯示英文名稱與剩餘條：

| 圖示 | 狀態 | 效果 | 應對 |
|---|---|---|---|
| 雙向箭頭 | `REVERSE` | LEFT/RIGHT 交換 | 先用小幅按鍵重新建立方向感 |
| 沙漏 | `SLOW` | 跳躍 impulse 與重力變弱 | 提早起跳，tower 優先用二段跳 |
| 爆散環 | `REPULSE` | 磁鐵把所有物品往外推 | 暫時放開 BTN5 |
| 閃電 | `STORM` | 掉落速度由 1 變 3，生成也加快 | 保守維持安全線，不強追 gold |

一般掉落間隔：

- Travel `<700`：9-24 frames 一個。
- Travel `700..2399`：7-22 frames 一個。
- Travel `>=2400`：5-20 frames 一個。
- `STORM`：3-10 frames 一個。

間隔平均值只小幅縮短，但範圍變寬，所以會出現可辨認的密集 burst 與喘息段，
不再像固定節拍器。

飛行會取消目前懲罰，飛行期間也不會生成紅色懲罰。

## Combo 與分數

- 一般生存分：每 frame `+1`，每秒約 `+60`。
- 飛行生存分：每 frame `+2`。
- 成功越過障礙：`+100 + current combo`，combo 再加 1。
- 每次安全收集物品：combo `+1`，上限 99。
- 第 10 次收集起，物品基礎分數 2x。
- 第 20 次收集起，物品基礎分數 4x。
- Combo timer 為 120 frames；歸零後 combo 每 frame 下降 1。
- 漏掉一般 coin/gold、撞障礙或吃到紅色懲罰：combo 清零。
- 磁鐵啟動前 10 frames 的精準收集仍有 `+20`，但為節省 FPGA UI 邏輯，
  不另外顯示文字。

## 障礙物

| 障礙 | 特徵 | 正確處理 | 碰撞傷害 |
|---|---|---|---:|
| Crate | 地面中型箱 | Jump | energy `-14` |
| Sign | 低空橫向招牌 | Hold slide | energy `-14` |
| Spikes | 地面尖刺 | Short jump | energy `-14` |
| Tower | 明顯高牆 | Long jump / double jump | energy `-14` |

障礙在 80 travel 後開始生成，從右側以目前 world speed 接近。碰撞後有
54-frame invulnerability，combo 歸零；成功讓障礙通過角色中心線會得到
dodge 獎勵。

World speed：

- Travel `<1200`：2 logical pixels/frame。
- Travel `1200..3599`：3 logical pixels/frame。
- Travel `>=3600`：4 logical pixels/frame。

## Energy 與遊戲時間

- 初始與最大 energy：63。
- 一般模式從第 128 frame 起，每 128 frames 自然減 1，約每 2.13 秒減 1。
- 只靠自然消耗約可維持 134 秒。
- 障礙碰撞扣 14。
- 懲罰物本身不直接扣 energy。
- Energy Pack 回復 20，超過上限時封頂為 63；不增加 coins 或 magnet。
- Flight pickup 回復 14，飛行期間停止自然消耗。
- Energy 歸零後進入排行榜。

## 排行榜與 Browser 差異

FPGA 內維護 Top 3，結束遊戲或 L+R 回首頁時執行一次 registered insertion。
排行榜只存於 registers，reset 或斷電會清除。

Browser 版使用 `localStorage["coinfallTop3"]`，重新整理仍會保留，並以固定
60 Hz 執行同一套 gameplay 常數。Browser 額外提供 Web Audio cue 與可點擊
控制；FPGA HDMI 核心目前只送視訊，沒有 audio packetizer。
