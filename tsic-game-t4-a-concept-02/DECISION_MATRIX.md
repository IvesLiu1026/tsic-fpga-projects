# Concept 02 Decision Matrix

## 評分原則

| 條件 | 權重 |
|---|---:|
| 三顆按鍵語意永遠不變 | 25 |
| 同一拍只做一個判斷 | 20 |
| 按鍵、畫面回饋與錯誤位置一致 | 20 |
| 前十秒能自我教學且判定寬容 | 15 |
| 只靠速度與序列就能增加深度 | 10 |
| 相對現有 workspace 玩法有新鮮感 | 10 |

任何需要 context ACTION、chord、長短按、雙擊、同時辨識兩種威脅，或無法用
一句話解釋失敗原因的方案直接淘汰。

## Shortlist

| 順位 | 方向 | 分數 | 優點 | 主要風險／結論 |
|---:|---|---:|---|---|
| 1 | **TRI-GUARD／三閘反擊** | 94 | 左中右直接守門；反射攻擊帶來對戰感 | 需用 pattern 與強回饋避免單調；首選 |
| 2 | SIGNAL SYNC／三線視覺節拍 | 87 | 三鍵映射最直接，timeline RTL 最小 | 沒有音訊時較像反應測試；可作底層節奏方法 |
| 3 | 極簡 Ring-out Sumo | 80 | 對戰感最強、只有場上位置一項資源 | AI 公平性、碰撞與手感風險較高 |
| 4 | Crane Catch／吊車接取 | 74 | LEFT／GRAB／RIGHT 容易理解 | 同時判斷水平位置與落爪 timing，且與既有接物遊戲重複 |

若 TRI-GUARD 試玩仍顯得重複，最低風險 fallback 是 `PATCH PANIC／三窗搶修`：
同樣使用左中右直接反應，但把來球換成三個大型故障面板。它的 RTL 更小，
代價是對戰感較弱。

## 預估硬體風險

以下是規劃區間，不是實測 P&R：

| 項目 | TRI-GUARD graybox 目標 |
|---|---:|
| Dynamic threat entries | 0；使用 4-stage 固定 wave pipeline |
| Logic / CLS | <= 65% / <= 65% |
| BSRAM / DSP | 0 / 0 |
| Pixel Fmax | >= 32 MHz |
| 美術整合後上限 | Logic／CLS <= 70%、BSRAM <= 4、Fmax >= 30 MHz |

第一版以 deterministic case ROM、共用 wave phase、固定三 lane 與程序式盾光完成；
不先加入 LFSR、CPU AI、sprite ROM 或大型 HUD。
