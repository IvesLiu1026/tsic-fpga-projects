# Coinfall FPGA Architecture

## 設計目標

目標裝置只有 4608 Logic、2304 CLS、10 BSRAM 與 16 DSP。完整
`640x480x4bpp` framebuffer 需要超過 1.2 Mbit，遠大於可用內部記憶體，
所以 Coinfall 採用 streaming renderer：

- 每個 pixel clock 即時計算一個 palette index。
- 世界狀態只保存角色、1 個障礙與 8 個掉落 slots。
- 城市、雨線、窗戶、道路與障礙使用座標和少量 state 程序生成。
- BSRAM 只保存角色 atlas、通用字型與固定訊息列。
- Logical `320x240` 畫面用 2x2 nearest-neighbor 輸出為 `640x480`。

## Clock 與 HDMI

```text
27 MHz board oscillator
    |
    +-> PLLVR 126 MHz -----------------> OSER10 fast clock
    |
    +-> CLKDIV /5 = 25.2 MHz ----------> pixel/game clock
                                               |
                                               +-> TMDS encoders
                                               +-> OSER10 10-bit symbols
                                               +-> ELVDS_OBUF HDMI pairs
```

Video timing 是精確 `800x525` total、`640x480` active、negative sync。
Renderer 使用 `pixel_x>>1`、`pixel_y>>1` 得到 logical coordinates。

## Input Pipeline

```text
active-low pin
  -> 2-FF synchronizer
  -> shared debounce sample counter
  -> stable active-high BTN1..BTN5
  -> semantic mapping
  -> held level + selected pending edge events
```

LEFT/RIGHT、SLIDE、MAGNET 使用 held level；JUMP 與 start 使用 rising-edge
pending event，避免短按剛好落在兩個 frame ticks 中間。五鍵實體對照由工作區
`TANG_NANO_4K_5BUTTON_SPEC.md` 固定。

## Game State Scheduling

遊戲與 pixel pipeline 共用 25.2 MHz domain，但物理只在 `frame_tick` 以
60 Hz 更新。較長工作分散在 frame 後的 pixel clocks：

```text
frame tick
  -> player physics, status timers, obstacle movement, base score
next pixel clock
  -> obstacle collision or dodge reward
next 8 pixel clocks
  -> one drop slot per clock
final pixel clock
  -> optional spawn into first free slot
```

玩家仍只看到單一 60 Hz frame；額外狀態延遲只有數百 ns。這個排程避免把
physics、collision、drop scan 與 leaderboard comparator 串成一條長路徑。

Leaderboard insertion 是獨立 registered transaction，只在結束或回首頁時
執行。

## Drop Engine

每個 slot 只保存：

```text
valid   1 bit
x       9 bits
y       8 bits
type    3 bits
```

Type 的最高位直接表示 penalty，低兩位就是 penalty kind：

```text
000 coin       001 gold        010 flight      011 energy
100 reverse    101 slow        110 repulse     111 storm
```

因此不需要額外的 per-slot effect register。Renderer 可從同一個 type 畫出
紅色異形圖示，碰撞邏輯也直接用低兩位啟動完全相同的效果。

沒有為每顆物品保存獨立 drift 或 fall speed。八個 slots 共用：

- 由 `frame_id` 產生的全域 wind。
- 一般、飛行與 storm 模式決定的全域下降量。
- 同一份 magnet/repulse movement arithmetic。
- 同一份 bounds、hitbox、combo 與 recycle 邏輯。

這種 sequential scan 只建一套運算器，不會複製八份碰撞和計分硬體。

一般 spawn 使用 16-bit LFSR 決定 x、y、coin/gold/flight/energy/penalty 與
障礙類型。每局 seed 先混入 title frame counter 的低 8 位；x 以高低位元組
XOR，y 直接取高 nibble 做 `24..39` 的初始錯位；
全域 wind 改由 `frame_id[7:6]` 切換，因此不需替八個 slot 增加獨立 drift。

安全限制解除後，32 個 type 分支配置為 20 coin、4 gold、2 flight、
2 energy、4 penalty。Energy pack 沿用正面物件類別，碰撞時回復 20 Energy；
penalty 仍可直接由最高位判斷。生成間隔直接取 LFSR 低 nibble，不保存
額外亂數器或 per-slot timing。

飛行模式則改用八步 pattern：

```text
x = 56, 96, 136, 176, 216, 176, 136, 96
```

這是一個循環的左右三角波，不是 random walk；左右轉向點放置 gold，其餘
為 coin。Browser 使用相同規則與 seed 更新。

## Scanline Renderer

Active video 若每 pixel 同時檢查 8 個掉落物，會產生大型 mux 和比較樹。
Renderer 改用每條 horizontal blanking 的 160 clocks：

1. `x=640` 鎖定下一條 logical scanline。
2. `x=641..648` 逐一掃描 8 個 slots。
3. 保存最多 3 個與該列相交的 compact descriptors：
   `x + type + sprite row`。
4. Active video 只比較 3 個 descriptors。
5. 若極少數同列超過 3 個，penalty 會取代最後一個 collectible，確保危險物
   不會因 overflow 隱形。

八個 gameplay slots 仍全部存在；descriptor 數量只限制同一條 8-pixel 高
sprite row 的同時顯示數。由於 spawn 有時間與 x 間距，正常遊戲很少碰到
overflow。

Pet、文字、scene palette、`de/hsync/vsync` 依同步 ROM latency 做 register
對齊後送進 TMDS。

## ROM 與文字

| ROM | 大小 | BSRAM | 用途 |
|---|---:|---:|---|
| Pet atlas | 4096 x 4 bit | 1 | 4 個 32x32 player frames |
| Font | 512 x 5 bit | 1 | 數字與動態 glyph |
| Fixed messages | 2048 x 5 bit | 1 | 16 組、每組最多 16 字的 UI 列 |

固定訊息由 `fpga/tools/build_message_rows.py` 使用同一份 5x7 font 生成，包括
`TSIC PROJECT`、`COINFALL`、`FLIGHT`、`LANDING` 與四種 penalty。這取代原本
大型 combinational message case tree。

Score 與 Top 3 使用 20-bit registers，完整涵蓋六位十進位顯示範圍。Score、
三筆 ranking 與 coin count 共用一個 sequential double-dabble BCD engine，
不配置平行轉換器。

## Resource Strategy

- No framebuffer.
- No CPU and no DSP.
- Three BSRAM: pet, font, fixed messages.
- One obstacle and eight time-multiplexed drop slots.
- Three scanline descriptors。
- Shared debounce timebase。
- Shared 20-bit BCD converter。
- Shared wind/fall behavior instead of per-slot fields。
- Registered leaderboard transaction。
- Collision work deferred outside frame physics。
- Synthesis target 30 MHz，Gowin place option 2、route option 1。

Final P&R：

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

## Browser Parity

`sim/game.js` 不是錄影或靜態 mockup，而是以固定 60 Hz 重新實作相同：

- Q4 vertical physics、normal/slow jump。
- Held slide 與 double jump。
- Flight ascent/cruise/landing pattern。
- 每局可變 seed、混合 LFSR x/y spawn、寬間隔雨、共享 wind 與 storm。
- Reverse、slow、repulse、storm penalties。
- Obstacle/drop hitboxes。
- Score、combo、Energy pack、energy、magnet 與 Top 3。
- Title、play、over state machine。

Browser 直接讀取相同的 pet/font assets，並提供 deterministic QA scenes。
`tests/simulator_smoke.cjs` 會檢查關鍵常數與 ROM 長度；RTL frame dumper 會產生
完整 `640x480` active frame，驗證同步 ROM latency、狀態畫面與 video alignment。
