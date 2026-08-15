# Playtest Gate Before RTL Expansion

Concept 02 不再以「功能做完」代替「真的好玩」。第一個 graybox 只允許 30 秒、
12 顆固定來球、三座門與一個敵方核心；通過以下 gate 才能生成素材或擴大 RTL。

## 最小版本

- 三秒倒數後自動開始。
- LEFT／CENTER／RIGHT 永遠只守對應門。
- 一次只有一顆球進入判定區。
- Slow pattern 6 顆，normal pattern 6 顆。
- 判定窗第一版使用 24 frames，再比較 18 frames。
- 只有正確、太早、太晚／漏接、錯 lane 四種可觀察結果。
- 不做技能、道具、combo 倍率、角色移動、Boss AI 或素材 ROM。

## 必須全部成立

1. 玩家看五秒就能說出「哪邊來就按哪邊」。
2. 第一次玩 slow pattern 能擋到至少 70%，不是靠讀說明書。
3. 每次失誤，玩家都能立刻指出是錯 lane 或 timing。
4. 玩家不需要同時追蹤兩顆球，也不需要猜透視深度。
5. 三顆實體位置與三座門的視覺位置完全一致。
6. 一局結束後，玩家願意主動再玩一次或挑戰更快 pattern。

任一條失敗就先調整核心 loop；不得用更多技能、動畫或素材掩蓋問題。

## 自動驗證底線

- 三鍵固定 mapping 與 LEFT+RIGHT 行為有明確測試。
- deterministic pattern 可重現。
- early、window first、perfect、window last、late、wrong lane、miss 都有邊界測試。
- reset、倒數、結果與自動重開不殘留 shield／score／wave state。
- 首次 graybox P&R gate：Logic／CLS <= 65%、Fmax >= 32 MHz、BSRAM=0、DSP=0。
