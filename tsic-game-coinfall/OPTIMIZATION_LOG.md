# Coinfall Optimization Log

目標裝置：`GW1NSR-LV4CQN48PC6/I5`。

Mandatory gate：

- Pixel Fmax >= 25.2 MHz。
- Setup violations = 0。
- Hold violations = 0。
- Logic / CLS <= 90%。
- BSRAM <= 7。
- DSP <= 4。

30 MHz 是 stretch target；實際 HDMI pixel clock 固定為 25.2 MHz。

## Iteration Summary

| 版本 | Logic | Register | CLS | BSRAM | Fmax | 結果 |
|---|---:|---:|---:|---:|---:|---|
| Legacy compact game | 3517 | 1028 | 2000 | 2 | 29.973 | 舊功能版 |
| E1 expanded mechanics | 3930 | 1008 | 2116 | 2 | 25.257 | reject: CLS 92% |
| E2 packed drop sprite ROM | 4020 | - | 2151 | 3 | 27.912 | reject: area 更差 |
| E3 256x4 drop sprite ROM | 4004 | - | 2124 | 3 | 28.051 | reject: area 更差 |
| E4 20-bit score + 3 descriptors | 3887 | - | 2116 | 2 | 28.563 | reject: CLS 仍 92% |
| E5 fixed-message BSRAM | 3708 | 965 | 2071 | 3 | 25.880 | previous pass |
| E6 route option 2 audit | 3708 | 965 | 2071 | 3 | 25.811 | reject: timing 較差 |
| E7 visible effect types | 3694 | 976 | 2047 | 3 | 30.183 | previous pass |
| E8 no text-index wrap | 3646 | 976 | 2014 | 3 | 25.966 | previous pass |
| E9 energy + denser rain | 3694 | 973 | 2042 | 3 | 26.735 | previous pass |
| E10 mixed-entropy first pass | 3775 | 981 | 2063 | 3 | 27.578 | reject: avoidable XOR area |
| E10 bit-partitioned rain | 3667 | 973 | 2036 | 3 | 27.948 | final pass |
| E10 route option 2 audit | 3667 | 973 | 2036 | 3 | 26.602 | reject: timing 較差 |

`-` 表示該輪只保存了 resource/timing 關鍵值，沒有保留 register 快照。

## Historical Timing Work

較早的 compact 版本曾把 player physics、collision、drop scan 與 ranking
串在同一 frame transaction，Fmax 只有 17.940 MHz 且有 328 個 setup violated
endpoints。

兩個仍保留在目前架構中的關鍵修正：

1. Leaderboard 改成獨立 registered commit。
2. Obstacle collision 與 8-slot drop scan 分散到 frame tick 後的 pixel clocks。

第一個安全版本到 25.483 MHz。之後固定文案改為較短的 glyph path，舊 compact
game 最終達到 29.973 MHz。

曾嘗試把 drop scanner 拆成三階段 pipeline，但 Gowin 對 unpacked arrays 的
dynamic mux 產生重複 decode：

```text
Logic       4148 / 4608   91%
CLS         2173 / 2304   95%
Pixel Fmax  25.348 MHz
```

因此目前仍使用「每 clock 處理一個 slot」的直接 sequential scan。

## E1 - Expanded Mechanics Baseline

加入 flight、landing、四種 penalty、tower、長按 slide、狀態 HUD 與
browser parity 後：

```text
Logic       3930 / 4608   86%
Register    1008 / 3573   29%
CLS         2116 / 2304   92%
BSRAM          2 / 10     20%
Pixel Fmax    25.257 MHz
Setup/Hold     0 / 0
```

Timing 勉強通過，但 CLS 超過 90% 安全線，routing 也只剩約 0.2% Fmax 餘裕，
不能當成最終上板版本。

## E2/E3 - Rejected Drop Sprite BSRAM

嘗試把 coin/gold/flight/penalty 的 8x8 程序圖形搬進 BSRAM：

- E2 將多個 row packed 在同一個 word。
- E3 改為較單純的 `256x4` address layout。

兩個版本都通過 exact pixel comparison，畫面沒有差異，但地址、選擇與同步
控制增加了 LUT/CLS，最差達：

```text
Logic       4020 / 4608
CLS         2151 / 2304
Pixel Fmax  27.912 MHz
```

小型 8x8 幾何在這顆 FPGA 上直接用比較式與 palette 運算反而更省，因此完整
撤回 drop ROM；第三個 BSRAM 應留給真正大型的固定文字 decode。

## E4 - Width and Descriptor Reduction

這輪做兩個不減 gameplay 容量的縮減：

- Score、High Score、Rank 2、Rank 3 由 24 bits 改為 20 bits。
- Shared BCD converter 的 `BIN_BITS` 同步由 24 改為 20。
- Horizontal scanline descriptors 由 4 個減為 3 個。
- 八個 live drop slots 保持不變，descriptor overflow 時保留 penalty priority。

Fmax 提升到 28.563 MHz，Logic 降到 3887，但 CLS 仍為 2116／92%。這表示主要
壓力不只來自 datapath width，還包含固定 UI message 的 combinational tree。

## E5 - Fixed-Message ROM and Final Cleanup

固定 UI 文字改由新模組 `message_row_rom` 讀取：

```text
fpga/src/common/message_row_rom.v
fpga/src/assets/message5x7.mem
fpga/tools/build_message_rows.py
```

ROM 保存 16 組固定 arcade 訊息，共 2048 個 5-bit rows。動態分數仍使用通用
font ROM。這輪同時：

- 移除沒有 gameplay 作用的 title subtitle。
- 移除只為 `PRECISION +` 文字閃爍存在的 register/output；精準磁鐵 `+20`
  計分仍保留。
- 修正 message 與 digit index 在窄位元截斷後重複 wrap 的問題。
- Build/test scripts 加入 message ROM regeneration 與 2048-row consistency
  check。

Final default place option 2 / route option 1：

```text
Logic       3708 / 4608   81%
Register     965 / 3573   27%
CLS         2071 / 2304   89.89% (report 四捨五入為 90%)
BSRAM          3 / 10     30%
DSP            0 / 16      0%
Pixel Fmax    25.880 MHz
Required      25.200 MHz
Setup/Hold     0 / 0
```

相較 E1：

- Logic 減少 222。
- Register 減少 43。
- CLS 減少 45，回到安全線內。
- Timing 餘裕由約 0.057 MHz 提升至 0.680 MHz。
- Flight、四種 penalty、tower 與 8 slots 全部保留。

Route option 2 使用相同資源，但 Fmax 只有 25.811 MHz，因此維持 route option 1。

## E7 - Visible Effect Types and Bidirectional Flight

原本所有懲罰共用單一 2-bit `curse` type，碰撞後才用 LFSR 隨機決定效果。
為了讓玩家能在碰撞前做技術判斷，drop type 改為 3 bits：

```text
000 coin       001 gold        010 flight
100 reverse    101 slow        110 repulse    111 storm
```

最高位就是 penalty flag，低兩位直接等於 `penalty_kind`。這個編碼只替每個
slot 增加 1 bit，卻移除了碰撞時的隨機選擇與額外 mapping：

- 四種 penalty 共用紅色，但使用雙向箭頭、沙漏、爆散環、閃電四種 8x8
  程序圖形。
- Flight 使用青色翼形，和金幣及紅色 penalty 分開。
- Status label 與 timer 統一使用紅色。
- Flight x pattern 改為
  `56, 96, 136, 176, 216, 176, 136, 96`，形成可預測的左右折返波。
- Gold 放在左右轉向點，不使用 random x。

Gowin 對最高位分類與低兩位直通的結構最佳化得很好，結果不但沒有增加 CLS，
反而改善 routing：

```text
Logic       3694 / 4608   81%
Register     976 / 3573   28%
CLS         2047 / 2304   88.85% (report 顯示 89%)
BSRAM          3 / 10     30%
DSP            0 / 16      0%
Pixel Fmax    30.183 MHz
Required      25.200 MHz
Setup/Hold     0 / 0
```

相較 E5，Logic 減少 14、CLS 減少 24，Fmax 增加 4.303 MHz；正式超過原本
30 MHz stretch target。

## E8 - RTL Frame Ghosting Fix

RTL frame dump 發現左側 `COMBO` 在右邊重複、`MAGNET` 後方殘留稀疏文字
pixels。這不是 HDMI 或圖片檢視器問題，而是 `offer_message` 的完整字元索引
只有 5 bits：

```text
rx >= 256 -> character index wraps from 32 to 0
```

索引改為 6 bits 後，遠端 label 不會回捲；browser smoke 也會拒絕重新出現
5-bit 宣告。修正後重新產生完整 RTL frame，並驗證原本兩個 ghost 區域的
cyan/steel pixels 都為 0。

```text
Logic       3646 / 4608   80%
Register     976 / 3573   28%
CLS         2014 / 2304   87.41% (report 顯示 88%)
BSRAM          3 / 10     30%
DSP            0 / 16      0%
Pixel Fmax    25.966 MHz
Required      25.200 MHz
Setup/Hold     0 / 0
```

這個 route 的 Fmax 低於 E7，但仍有約 3.0% pixel-clock 餘裕；面積進一步下降，
且真正 HDMI renderer 與 browser 畫面不再有已知文字差異，因此當時接受為
E8 基準版。

## E9 - Energy Pack and Denser Opening Rain

新增 `011 energy`，沿用 3-bit drop type 原本保留的最後一個正面編碼，不增加
slot width。8x8 青色醫療箱和 flight 翅膀共用 palette，但輪廓不同；碰撞後
加 25 基礎分並回復 18 Energy，不增加 coin count 或 magnet。

雨勢變化仍不保存 per-drop drift/fall 欄位：

- 一般 x 改為 `24 + (lfsr[7:0] XOR lfsr[15:8])`。
- 一般 y 由固定 30 改為 `26..33`。
- 共享 wind 由 `frame_id[10:9]` 改為 `[7:6]`，約每 64 frames 換相位。
- 開場 scheduler 由 16-23 frames 改為 14-21 frames。
- 特殊生成的 penalty 由 1/32 提高到 2/32。
- 前 260 travel 與障礙中段的 coin/gold 安全規則維持不變。

這些改動只增加一個 8x8 combinational sprite case、補包碰撞分支，以及少量
LFSR selection logic。完整 P&R：

```text
Logic       3694 / 4608   81%
Register     973 / 3573   28%
CLS         2042 / 2304   89%
BSRAM          3 / 10     30%
DSP            0 / 16      0%
Pixel Fmax    26.735 MHz
Required      25.200 MHz
Setup/Hold     0 / 0
```

相較 E8，Logic 增加 48、CLS 增加 28，但 Register 減少 3，Fmax 提高
0.769 MHz。Pixel clock 餘裕約 1.535 MHz／6.1%，仍在 90% CLS gate 內。

## E10 - Varied Rain, Richer Items, and Longer Runs

玩法調整：

- 每局把 title 等待 frame 的低 8 位 XOR 進 LFSR seed，重玩不再重播同一序列。
- 初始 scheduler 改為 9-24 frames，中期 7-22、後期 5-20；storm 為 3-10，
  平均密度略增但 burst 與喘息段的差距更明顯。
- 前 160 travel 僅 coin/gold；之後到 479 travel 使用 reward-only pool。
- 完整 32 分支改為 20 coin、4 gold、2 flight、2 energy、4 penalty，所有特殊
  類別的機率都比 E9 加倍。
- Energy 自然消耗由每 64 frames 改為每 128，碰撞傷害 18 降為 14，Energy
  Pack 回復 20，Flight 回復 14；自然生存時間由約 67 秒增為約 134 秒。

第一版把 frame counter 與多組 LFSR bits 都做 XOR mixing。功能與測試通過，
但 P&R 顯示這些 combinational entropy 花了不必要的面積：

```text
Logic       3775 / 4608   82%
Register     981 / 3573   28%
CLS         2063 / 2304   90%
BSRAM          3 / 10     30%
DSP            0 / 16      0%
Pixel Fmax    27.578 MHz
Required      25.200 MHz
Setup/Hold     0 / 0
```

最終改成 bit-partitioned randomness：LFSR 低 nibble 管 scheduler、高 nibble 管
y、`[12:8]` 管 type、`[7:6]` 管 penalty kind；只有 x 保留高低 byte XOR。
LFSR 本身已提供 pseudo-random sequence，因此統計分布與每局變化不受影響，
但移除了 11 個 XOR 與 16-bit nonzero compare。最終 P&R：

```text
Logic       3667 / 4608   80%
Register     973 / 3573   28%
CLS         2036 / 2304   89%
BSRAM          3 / 10     30%
DSP            0 / 16      0%
Pixel Fmax    27.948 MHz
Required      25.200 MHz
Setup/Hold     0 / 0
```

相較 E9，功能與掉落密度增加，但 Logic 減少 27、CLS 減少 6，Fmax 增加
1.213 MHz。實際 25.2 MHz pixel clock 有 2.748 MHz／10.9% 餘裕。另做
route option 2 audit，Fmax 只有 26.602 MHz，因此保留 place 2 / route 1。

## Final Validation

```text
make test
  PASS canonical five-button mapping
  PASS exact 800x525 video timing
  PASS shared 20-bit score/best/rank/coin BCD engine
  PASS normal/slow jump, double jump and held slide
  PASS 128-frame Energy cadence and 14-point obstacle damage
  PASS Energy pack +20 and Flight +14 without incorrect coin count
  PASS flight, landing, bidirectional positive-drop wave
  PASS shape-identified reverse, slow, repulse and storm pickups
  PASS title-timed run seeds differ across runs
  PASS reward-only opening and all full-pool item categories
  PASS wider x/y rain, burst intervals, and four-way penalty selection parity
  PASS crate, sign, spikes and tower collision
  PASS generated pet, font and fixed-message ROM checks
  PASS fixed-message index cannot wrap at the right edge
  PASS full video core compile
  PASS browser simulator syntax and parity smoke

make build
  PASS synthesis
  PASS place-and-route
  PASS setup/hold 0/0
  PASS Logic/CLS/BSRAM/DSP safety gates
```

Final bitstream：

```text
build/gowin_coinfall/impl/pnr/coinfall.fs
SHA-256 af7f6baf2a61f0e89551358007081c06d51b011b958300081ed738ac758d71c0
```

2026-07-17 在持有 `/tmp/tsic2026-board.lock` 時完成實機驗證：JTAG detect 為
`GW1NSR-4C`／IDCODE `0x100981b`，最終 bitstream SRAM load 100%，CRC Success。
重新開啟指定的 `USB Video:none` 擷取來源後，確認實體 HDMI 顯示新的
`TSIC PROJECT / COINFALL` title。這次只寫 SRAM，沒有覆寫板上 Flash。
