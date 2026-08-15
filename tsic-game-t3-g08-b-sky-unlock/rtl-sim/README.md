# SKY UNLOCK RTL Virtual Board

這個目錄只放不進入 `hdmi_coin.gprj` 的 Verilator simulation wrapper。它不會改變或燒錄
FPGA bitstream。

## 檔案

| 檔案 | 工作 |
|---|---|
| `sky_unlock_full_spec_sim_top.v` | 把 SDL pressed-high 三鍵轉成 active-low raw pins，串接正式 reset、三份 conditioner、mapper、game core 與 SVO encoder |
| `sky_unlock_board.cpp` | 產生 pixel clock、收集 RTL RGB framebuffer、操作 SDL 三鍵、畫虛擬板、擷取 BMP 並檢查 timing |

## 執行

```sh
./scripts/capture_rtl_board.sh
```

這會編譯 Verilator 模型、跑 48 個完整 frames、驗證三鍵與 timing，最後輸出：

```text
art/rtl-preview/virtual-board-full-spec.png
```

可互動版本：

```sh
./scripts/run_rtl_board_sim.sh
```

| 鍵盤／滑鼠 | 虛擬實體鍵 |
|---|---|
| `A`／Left | LEFT，pin 13 |
| `D`／Right | RIGHT，pin 17 |
| `Space`／Enter | ACTION，pin 18 |
| 點三顆按鍵 | 對應 LEFT／RIGHT／ACTION |
| `R` | 重新拉低 virtual external reset |
| `Q`／Esc | 離開 |

## 模擬界線

有執行：

```text
pixel-domain reset release
active-low pin inversion
3 x 2-FF synchronizer
3 x 200,000-cycle debounce
air_input_mapper
air_game_ctrl + four renderer layers
svo_enc blanking / HSYNC / VSYNC
```

沒有執行：

```text
Gowin PLL analog behavior
126 MHz OSER10 serializer
TMDS differential electrical signaling
HDMI cable / monitor lock
USB-JTAG, SRAM download, Flash
```

因此它是比 Browser mirror 更接近板子的 functional／pixel-domain 模擬，但不是實機或
bitstream emulator。虛擬板螢幕只顯示 RTL framebuffer；Browser ImageGen 素材不會被
載入。

## Headless contract

成功輸出必須包含：

```text
frame       420000 clocks
active      307200 clocks
hsync        50400 clocks
vsync         1600 clocks
buttons        111
player X   280..304
player Y   336..360
```

任何數字不同，程式會以 non-zero exit code 結束，不會產生「看起來有畫面就算通過」的
假成功。
