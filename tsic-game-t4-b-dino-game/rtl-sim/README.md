# DINO GAME full-spec RTL virtual board

這裡是 macOS／Linux 用的 Verilator + SDL2 原生虛擬板，不屬於 Browser mirror，也不進入
`dino_game.gprj` 或 FPGA bitstream。

## 執行

```bash
./scripts/run_rtl_board_sim.sh
```

腳本會在 source 較新或 binary 不存在時自動重建。鍵盤與虛擬板按鍵對應：

| 鍵盤／滑鼠 | 板端輸入 |
|---|---|
| `A`／Left | LEFT，pin 13 |
| `D`／Right | RIGHT，pin 17 |
| Enter／Space | START，pin 15 |
| `P`／`Q`／Esc／Backspace | SKILL／BACK，pin 18 |
| 點四顆虛擬按鍵 | 對應的 active-low physical pin |
| `R` | 重新拉低 external reset |
| `X`／關閉視窗 | 離開 simulator |

可重現 headless contract 與虛擬板截圖：

```bash
./scripts/capture_rtl_board.sh
```

輸出 `art/rtl-preview/virtual-board-full-spec.png`。成功條件固定為：

```text
frame       420000 pixel clocks
active      307200 pixels
hsync        50400 clocks
vsync         1600 clocks
buttons        1111
final state    PLAY
```

## 模擬邊界

實際執行：

```text
external reset + pixel-domain synchronized release
4 x active-low pin inversion + 2-FF synchronizer + 200000-cycle debounce
production game_core + all three ROMs + renderer/backpressure/frame tick
production svo_enc + exact 800x525 blanking/HSYNC/VSYNC
```

未執行：

```text
Gowin PLL／CLKDIV analog behavior
126 MHz OSER10 serializer
ELVDS／differential TMDS electrical signaling
HDMI cable／monitor lock
USB-JTAG、SRAM download、Flash
```

因此這是 production pixel-domain RTL 的功能性虛擬板，不能替代實體 SRAM／HDMI／按鍵驗收。
執行 binary 前必須位於 project root，讓三份 `src/assets/*.mem` 相對路徑正確載入。

UI 與 SVO 接法參考 `T3-G08-B SKY UNLOCK` 的
`rtl-sim/sky_unlock_full_spec_sim_top.v`、`sky_unlock_board.cpp` 與 build/run scripts，改為
Dino 的四鍵 profile、狀態/debug contract 與 production source 清單；沒有把另一款遊戲 RTL
帶入本專案。
