# Game Guide

## 核心節奏

KITE 沿著會彎曲的 Echo Runeway 前進。青色 coin 路線同時是導航：安全 pattern 保證至少一條 coin route 不被當列障礙封住。不要只盯著玩家；在消失點附近提早讀 pattern，才能在速度提高後維持 FLOW。

### 黃色 seal

接地的短牆。用 jump 通過。跳躍 42 frame，碰撞判斷在 depth crossing 時只看 lane 與 jump window，不做逐 pixel collision。

### 洋紅 echo gate

上方橫樑與兩側柱。用 30-frame slide 通過。太早滑會在下一組 pattern 前失去選項，因此輸入 buffer 只保留 7 frame。

### ECHO PHASE

BTN5 啟動 18-frame 相位保險，每次消耗 8 點能量。新 run 先給一次 charge；coin、技巧越障與 near-miss 分別補充 1、3、2 點，最多 24 點／三次。相位不是普通無敵：正確 jump 或 slide 仍算一般技巧並保留 phase；只有錯誤動作即將撞擊時，phase 才清除一個障礙、給 `+3 chain` 與 75 基礎分。這讓玩家可以留作救命，也可以故意貼近高風險 pattern 換取分數。

### FLOW 與 risk/reward

- coin：`+1 chain`，基礎 10 分。
- 正面技巧通過：`+2 chain`，基礎 35 分。
- 隔壁 lane 擦身：`+1 chain`，基礎 18 分。
- phase clear：`+3 chain`，基礎 75 分。
- 約 3 秒沒有事件後，chain 逐步衰減。
- HUD 的 `FLOW x1..x4` 由 chain 高位決定；長 chain 讓所有事件更值錢。

## 建議 smoke journey

1. Title 保持 10 秒，確認道路／星點／parallax 持續動畫，高分列可讀。
2. 按 jump 開始，確認玩家位於中央 lane、三格 health、分數增加。
3. 快速連按左右，確認每次 edge 只移一 lane，不會按住連發。
4. 在 slide 結束前按 jump，確認 buffered jump 在合法 window 接續。
5. 觀察 HUD 初始一格青色 charge；按 BTN5，確認 KITE 變白／遠方 gate 脈動，能量扣一格。
6. phase 中用錯誤動作撞上障礙，確認不扣 health、phase 結束並獲得高 combo；再用正確 jump/slide，確認不消耗 phase。
7. 正確通過黃／洋紅障礙，確認 FLOW 與 phase energy 增加。
8. 無 phase 時讓障礙命中，確認 health 減一、短暫閃爍、combo 清除、速度略降。
9. 左右同按，確認 pause；用 BTN3、BTN4 或 BTN5 繼續。
10. health 歸零，確認 game-over score/high-score；重來後 high-score 保留且恢復一格 phase。
11. 連玩五分鐘，確認 spawn 保有通路、速度與密度逐步提高，沒有卡死 pattern。

## Browser 與 RTL 對應

兩版共用以下規則：16-entry pattern table、3-bit lane mask、`HIT_DEPTH=230`、42-frame jump、30-frame slide、18-frame phase、8/24 phase energy、55-frame hit invulnerability、8 rows、速度／spawn 範圍與 FLOW 事件類型。Browser 的 BTN5 profile 是 `E` / `X`。

Browser 是手感與 art-direction prototype，不是 bit-accurate RTL emulator：它增加了平滑 lane tween、粒子物理、localStorage high score 與 Web Audio；FPGA 版使用 deterministic palette/hash flash 和 register high score。
