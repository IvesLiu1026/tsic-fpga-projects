# DINO GAME FPGA 優化紀錄

所有數字都來自 Gowin Education `V1.9.11.03`、part
`GW1NSR-LV4CQN48PC6/I5`、place／route option `2/2` 的正式 P&R；Browser、Icarus 或 Yosys
不作為資源與 timing 結論。build 產物保存在本機 `build/macos/candidates/`，production 結果以
[`VERIFICATION.md`](VERIFICATION.md) 為準。

| 版本 | 核心改動 | Logic | CLS | BSRAM | Pixel Fmax | Timing | 判定 |
|---|---|---:|---:|---:|---:|---|---|
| pre-pipeline MAX8 | message ROM UI；碰撞 priority、type、score、high score 同一長路徑 | 3988/4608 (87%) | 2170/2304 (95%) | 4/10 | 25.226 MHz | setup/hold 0/0、TNS 0 | hard-pass；安全餘裕不足，拒絕作最終版 |
| registered MAX6 | frame 內先註冊 hit slot/type；6 slots | 3868/4608 (84%) | 2098/2304 (92%) | 4/10 | 30.313 MHz | setup/hold 0/0、TNS 0 | Fmax safety-pass；CLS 仍高於 90% |
| registered MAX5 | 依 lifetime 上限保留 5 slots | 3647/4608 (80%) | 2048/2304 (89%) | 4/10 | 32.354 MHz | setup/hold 0/0、TNS 0 | 採用；hard gate 與全部安全目標通過 |

## Critical path 與修改理由

第一版的正式 timing path 從 `obj_lane` 經多 slot AABB priority、dynamic object type mux、score
clamp，一路到 high-score control。物件位置只在 60 Hz `frame_tick` 更新，整個 frame 期間保持
穩定，因此可在 pixel clock 先保存 `hit_valid_q`、`hit_index_q`、`hit_type_q`，下一個 frame tick
再套用計分。這把幾何掃描與事件 datapath 分段，沒有把 timer 放到錯誤 domain，也沒有改變
同 frame 的碰撞優先順序。

依 RTL 的三段組合計算最大並存數：

```text
slow:  384 px / 3 px per frame, spawn every 36 frames -> at most 4
mid:   384 px / 4 px per frame, spawn every 30 frames -> at most 4
fast:  384 px / 5 px per frame, spawn every 24 frames -> at most 4
```

`MAX_OBJ=5` 因此仍保留一個完整 free slot；Browser 的 500 秒 deterministic stress 也斷言觀察
到的並存數不超過 4。若未來改 spawn cadence、start y、ground y 或 fall speed，必須重新計算並
重跑 stress、RTL、frame dump 與 P&R，不能只提高 `MAX_OBJ`。

## Place／route bounded sweep

pre-pipeline 版另外試過：

- place 1／route 2：Fmax 同為 25.226 MHz，無改善。
- place 0／route 2：Fmax 24.111 MHz、setup violated endpoints 10、TNS -13.119 ns，拒絕。

因此優化採 RTL pipeline／縮小實際不需要的固定上限，而不是把失敗結果隱藏在不同 route
option。最終 production bitstream SHA-256：

```text
78ca9c8ffa12e5c0c5f52380a4a560f5dae13aa213fae75c64d4260f81464e33
```

這些都是 toolchain evidence；尚未執行 SRAM、HDMI、按鍵或長時間實體板驗收。
