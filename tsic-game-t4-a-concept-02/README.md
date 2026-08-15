# T4-A Concept 02 — TRI-GUARD / 三閘反擊

> Status: `SUPERSEDED CONCEPT`（2026-08-05）。本概念已由使用者後續提交的
> SPIDER SURVIVAL 企劃取代；保留作為決策歷史，沒有建立 RTL、模擬器、素材或 bitstream。

## 一句話玩法

敵方核心會從左、中、右三條線發射能量球；按下同位置的按鈕，對應閘門立即
架盾並把球反彈回去。三顆按鈕永遠只代表左門、中門、右門。

這保留「對戰與反擊」的爽感，但移除 LAST SIGNAL 最難理解的角色換道、跳躍、
透視距離判斷與 context ACTION。

## 固定三鍵

| 實體位置 | 鍵盤 | 永久作用 |
|---|---|---|
| LEFT | `A` / Left | 左門架盾 |
| CENTER（原 ACTION 位置） | Space / Enter / `E` | 中門架盾 |
| RIGHT | `D` / Right | 右門架盾 |

遊戲內不使用 chord、長短按、雙擊、蓄力或同鍵變義。Title 採三秒自動倒數，
Result 顯示五秒後自動回到倒數，避免把任何遊戲鍵臨時改成 START／RETRY。

## 第一版核心循環

1. 敵方核心依 deterministic pattern 選一條 lane。
2. 能量球先用約 60 frames 清楚預告，再進入 18–24 frames 的寬判定區。
3. 玩家按同 lane：閘盾瞬間亮起，球反射並傷害敵方核心。
4. 按錯、過早、過晚或漏接：玩家失去一格防線。
5. 三格防線耗盡就輸；60 秒內擊破核心就贏。

前 20 秒一次只出現一球。後段只縮短間隔、提高球速並更換 lane 序列，
不增加曲球、假球、顏色相剋、同時雙球或新按法。每次失敗都必須能用
「按錯門」或「不在判定窗」一句話解釋。

## 視覺與互動 thesis

- **Visual thesis：** 深黑競技場、三座巨大的冷白／青色閘門，以及上方唯一的
  琥珀色敵方核心；來球是畫面唯一會搶走注意力的物件。
- **Content plan：** 上方只放敵方核心，中段是三條乾淨路徑，下方是三座閘盾；
  HUD 只保留剩餘防線、敵方耐久與時間。
- **Interaction thesis：** 來球具有明確接近軌跡；正確盾擊是短促的整門亮起；
  反射用單一道光返回核心；敵方受擊只做一次大幅 recoil，不堆疊粒子噪音。

## 為什麼先選這個

- 五秒內能看懂，三鍵和畫面位置永久一對一。
- 同一拍只需要判斷「哪一門」，不需要同時判斷位置、動作種類與距離。
- 有直接反擊敵人的對戰感，但敵方 pattern 不需要複雜 AI。
- 可用固定 wave pipeline 實作，不需要 2.5D projector、跳躍 physics 或多物件
  collision tree。
- graybox 可先做到 `BSRAM=0`、`DSP=0`，確認真的好玩後再叫 GPT Image 2
  生成敵方核心與閘門素材。

## 歷史界線

這個資料夾只完成概念與 playtest gate，未進入 30 秒 RTL-first 灰盒。現行 T4-A
專案是 [`../tsic-game-t4-a-spider-survival`](../tsic-game-t4-a-spider-survival)；除非使用者
日後明確重啟 TRI-GUARD，這裡不生成素材、不搬其他遊戲程式，也不跑 Gowin build。

候選比較見 [DECISION_MATRIX.md](DECISION_MATRIX.md)，先玩再擴充的停止條件見
[PLAYTEST_GATE.md](PLAYTEST_GATE.md)，lineage 見
[INTEGRATION_NOTES.md](INTEGRATION_NOTES.md)。
