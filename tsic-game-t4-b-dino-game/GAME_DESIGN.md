# DINO GAME 玩法設計

## 核心概念

DINO GAME 是一款 60 秒的橫向接物反應遊戲。玩家只需左右移動一隻小恐龍，判斷落下物是獎勵、危險或 utility，再決定要接住或閃避。規則保持容易理解，但透過逐步加快的落下速度與生成頻率，在最後 20 秒形成明顯壓力。

視覺主題是「史前黃昏探險」：深色山谷與植被剪影提供穩定背景，恐龍與物件使用高彩度 pixel-art palette，唯一主要 UI accent 是暖黃色／青色。背景由座標程序式繪製，讓有限 BSRAM 留給可辨識的角色與文字。

## 一輪遊戲

1. 開機進入 Title，預設游標停在 `PLAY`。
2. 玩家可直接開始，或進入 `CHANGE SKIN` 選擇四款外觀。
3. Start wipe 結束後開始 60 秒倒數；恐龍在底部左右移動。
4. 接住正分物件、避開負分物件，並視情況接沙漏與護盾。
5. 時間歸零後進入 Game Over wipe，顯示本輪與最高分。
6. START 重玩；SKILL／BACK 回 Title。

## 狀態與轉場

| RTL state | 畫面／行為 | 離開條件 |
|---|---|---|
| `TITLE` | Logo、恐龍預覽、Play／Change Skin | ENTER 選擇 |
| `SKIN` | 大型角色預覽與皮膚名稱 | ENTER 確認；BACK 取消 |
| `START` | 16-frame dither wipe；本輪資料已 reset | wipe 完成 |
| `PLAY` | 倒數、生成、落下、移動、碰撞、計分 | SKILL 暫停；時間歸零 |
| `PAUSE` | gameplay 全部凍結，畫面 dim + panel | SKILL 或 START 繼續 |
| `OVER_WIPE` | 16-frame Game Over 過場 | wipe 完成 |
| `OVER` | Score、Best、Retry／Menu 提示 | START 重玩；SKILL 回 Title |

選單採 edge-trigger：按鍵長按只觸發一次游標或皮膚切換；遊戲移動採 level-trigger，每個 `frame_tick` 移動一次。左右同時按下定義為 neutral。

## 角色與場地

- 畫面：`640×480`。
- 玩家：`64×64`，固定 `y=352`，起始 `x=288`。
- 移動：每 frame 6 pixels，範圍 `x=0..576`。
- 物件：`32×32`，最多 5 個獨立 slots。依三段速度／生成週期，畫面同時最多 4 個，另留 1 格餘裕。
- 七條 lane 的 x 座標：`24 + 88 × lane`，lane 為 `0..6`。
- 物件落到 playfield 底部或碰撞後，對應 slot 獨立清除；不做 shift queue。

四款皮膚共用相同碰撞盒與玩法，不提供數值優勢：

| Skin ID | 名稱 |
|---:|---|
| 0 | Green |
| 1 | Orange |
| 2 | Blue |
| 3 | White |

## 物件、效果與機率

以下機率由 RTL `spawn_queue.v` 定義，Browser mirror 也應以它為 source of truth：

| Type | 圖像 | 機率 | 碰撞效果 |
|---:|---|---:|---|
| 0 | Berry | 20% | `+1` 分 |
| 1 | Egg | 20% | `+3` 分 |
| 2 | Fossil | 10% | `+5` 分 |
| 3 | Rock | 20% | `-3` 分；有護盾時只消耗護盾 |
| 4 | Meteor | 15% | `-5` 分；有護盾時只消耗護盾 |
| 5 | Hourglass | 5% | `+5` 秒，總時間上限 99 秒 |
| 6 | Shield star | 10% | 取得 5 秒護盾 |

分數使用 `0..999` saturation；負分不會低於 0。沙漏不改分數，護盾不改分數。護盾遇到第一個 hazard 立即歸零；若沒有撞到 hazard，則以 60 Hz frame counter 每秒遞減。

## 難度曲線

| 剩餘時間 | 生成週期 | 每 frame 落下速度 |
|---|---:|---:|
| `41..99` 秒 | 36 frames | 3 px |
| `21..40` 秒 | 30 frames | 4 px |
| `0..20` 秒 | 24 frames | 5 px |

一輪預設從 60 秒開始，因此前 20 秒是教學區，中間 20 秒提高密度，最後 20 秒同時加速與縮短生成間隔。`spawn_queue` 使用固定 seed，讓相同 reset 與輸入序列可重現。

## 碰撞與回饋

碰撞採 axis-aligned bounding box。玩家上緣保留 10-pixel tolerance，避免恐龍頭部透明區造成看似沒碰到卻被判定命中的挫折感。同一 frame 只處理掃描順序中第一個碰撞 slot。

碰撞後提供 30-frame 回饋：

- 正分：綠色 `+1`、`+3` 或 `+5` popup。
- 扣分：紅色 `-3`／`-5` popup、恐龍間歇紅色 tint 與畫面邊框 flash。
- Hourglass：`TIME +5` popup。
- Shield：護盾文字與恐龍外圈閃爍；擋下 hazard 時顯示 shield feedback。

Title 游標會脈動；Skin 畫面左右箭頭有選擇回饋；PLAY 中按左右時畫面邊緣顯示短暫 accent。Start 與 Game Over 都使用低成本 dither transition，不需要 alpha compositor。

## HUD

PLAY 畫面上方顯示：

- `TIME`：三位 BCD。
- `SCORE`：三位 BCD。
- `BEST`：三位 BCD。

護盾啟用時在底部顯示 `SHIELD`。Pause 與 Game Over 使用中央 panel，固定文字與動態數字都由同一個 1bpp message ROM 輸出。

## Browser mirror

`sim/` 是可操作的 semantic mirror，不是 FPGA synthesis source。它需同步以下規則：60 Hz、60 秒、物件機率、三段難度、七 lanes、五 slots、碰撞效果、護盾、pause freeze、四款皮膚與最高分。

Browser 額外提供鍵盤、觸控、ARIA status、responsive layout 與 Escape 回 Title；這些是桌面／行動裝置 UX，不改變 RTL 的板端控制 profile。

## 本版刻意不做

- Sound effects 與 background music：原需求列為 optional，且現有 top 沒有音訊輸出介面。
- Framebuffer 背景：Tang Nano 4K BSRAM 不適合保存 `640×480` 全畫面。
- 皮膚能力差異：避免外觀選擇改變碰撞或分數平衡。
- Flash 自動燒錄：persistent programming 必須使用獨立腳本與明確確認。

這些項目若未來要加入，必須先定義硬體介面、資源成本、reset／pause 行為與 deterministic tests，不能只在 Browser 版本加入。
