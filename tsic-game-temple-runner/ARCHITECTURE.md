# Architecture

## 為何是 streaming 2.5D

Tang Nano 4K 只有 4608 Logic、2304 CLS、10 BSRAM 與 16 DSP。完整 `640×480×4bpp` framebuffer 已超過內部 RAM，更不用說 Z-buffer。Runeway 把世界表示成少量 rows，投影與 scanline composition 都在空白期或 frame 間隙 time-multiplex，active video 維持一個 pixel clock 一個 pixel。

## 時脈與 reset

- 27 MHz board oscillator。
- `PLLVR`: 126 MHz serialization clock。
- `CLKDIV /5`: 25.2 MHz pixel clock。
- pixel 與 5× domain 各自使用 asynchronous assert、4-cycle synchronous release。
- 五個 canonical active-low `btn_1..btn_5` 依 Physical Pin `19/16/13/17/18` 各自經 2-FF synchronizer。同步後共用一個 1 ms counter，每鍵要求四次一致取樣，約 4 ms debounce；`runner_input_mapper` 再映射成 left/right/jump/slide/phase。

## World state

每個 row：

```text
valid         1 bit
depth_fp     17 bit, Q9.8
coin_mask     3 bit
obstacle_mask 3 bit
kind          1 bit (jump/slide)
```

碰撞只在 `(old_depth < 230 && new_depth >= 230)` 發生。coin collection、style clear、phase clear、near miss 和 crash 都是 lane mask 運算；沒有 sprite overlap collision。`ECHO PHASE` 使用 5-bit 飽和能量、5-bit timer 和單一 pending event；正確 jump/slide 優先，不會浪費技能。

## Projection

唯一的 `projection_engine` 在 frame tick 後循序跑 8 rows：

```text
z2          = depth × depth
screen_y    = 70 + (z2 >> 9) + (z2 >> 11)
lane_spread = 8 + (depth >> 1)
scale       = 1 + depth[7:5]
```

乘法器只存在一份，官方 P&R 已確認映射到 1 個 `MULT9X9` DSP。投影 rows 的 reduction bit 也會驅動遠方 echo gate 的微弱 glint，確保共享投影器是最終畫面的真實 consumer，不會被綜合器誤刪。離散 `scale=1..8` 讓所有程序式 sprite 只需 shift/add。

## Scanline painter

`pixel_x=641..648` 位於 horizontal blanking。renderer 在這 8 clocks 依序檢查 rows 是否覆蓋下一條 logical scanline，並保留 `screen_y` 最大者。`pixel_x=650` commit command：

```text
line_valid, line_y, line_spread, line_scale,
line_coin[2:0], line_obstacle[2:0], line_kind
```

下一條 active line 只檢查三 lane。這是 deterministic far-to-near painter priority；沒有 8×3 per-pixel parallel compare，也沒有 Z-buffer。

## Pixel pipeline

1. Physical coordinate 右移一位，得到 logical `lx/ly`。
2. Stage 1 register：程序式 sky、ruins、parallax、curved road、lane dashes、scroll texture。
3. Stage 2 register：scanline row 的 billboard，以及 KITE、shadow、hit/collect effects。
4. Stage 3 register：title/HUD/state overlay 的文字與 palette index decode。
5. Stage 4 register：5×7 glyph composition 與 4-bit palette 展開成 RGB888。
6. `de/hsync/vsync` 以三級 shift register 對齊同一來源 pixel。
7. 三通道 TMDS encode、OSER10、ELVDS output。

## State update

State machine：`TITLE -> PLAY <-> PAUSE -> OVER -> PLAY`。runner speed、spawn、rows 與五鍵 input buffers 每 frame 更新；coin/style/near/phase/crash 先鎖入窄 event registers，接著用兩個 pixel clocks 依序更新 combo/health/phase energy 與 score，切斷 speed→collision→score 的長組合路徑。BCD 使用 24-cycle double-dabble converter，不把 binary division 放在 pixel path。

## 最終實作數據

```text
Pixel clock       25.200 MHz
Post-route Fmax   30.487 MHz
Setup/Hold        0 / 0 violations
Logic / CLS       84% / 90%
BSRAM / DSP       0 / 10, 1 / 16
```
