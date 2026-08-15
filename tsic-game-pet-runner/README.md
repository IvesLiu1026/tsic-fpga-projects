# PET RUN // 月夜市集

使用現有 `tsic-proj2-pet-protocol` 角色圖格的高難度橫向跑酷遊戲。包含二連跳、滑行、10 組手工技術關卡、Jelly 路線、能量食物與三種道具，並有可直接載入 Tang Nano 4K 的完整 HDMI FPGA 版本。

```bash
chmod +x run-sim.sh
./run-sim.sh
```

開啟 `http://127.0.0.1:8890/tsic-game-pet-runner/sim/`。

修改玩法或 RTL 後可執行 `make test`，檢查遊戲語法、10 組手工 pattern、二段跳、滑行緩衝、字型 ROM 與完整 video core。

## RTL 畫面輸出

沒有 HDMI 線時，可以直接執行真正的 Verilog game/video core，把送進 TMDS
encoder 前的 `640×480` active pixels 輸出成圖片。這不是 browser simulator
重畫的畫面：

```bash
make rtl-frame
make rtl-frame SCENE=play
make rtl-frame SCENE=jump
make rtl-frame SCENE=slide
make rtl-frame SCENE=pause
make rtl-frame SCENE=over
```

一次產生所有場景：

```bash
make rtl-frame-all
```

輸出位於：

```text
build/rtl-frames/pet-run-<scene>.ppm
build/rtl-frames/pet-run-<scene>.png
```

PPM 是 testbench 逐 pixel 寫出的原始 RTL frame；PNG 只是方便預覽的無損轉檔。
這條流程能檢查 renderer、ROM latency、sprite、字型、HUD、palette 與 active
video 對齊，但不模擬 Gowin PLL、OSER10、TMDS 電氣訊號或實體螢幕相容性。

## 操作

Tang Nano 4K：

- `BTN1` / `BTN3`：跳躍；離地至少 4 幀後再按一次可二段跳。
- `BTN2` / `BTN4`：滑行。
- `BTN5`：開始／暫停／繼續。

瀏覽器：

- `Space` / `W` / `↑`：跳躍；空中至少 4 幀後再按一次可二段跳，按住可跳得稍高。
- `S` / `↓`：滑行。
- `P` / `Esc`：暫停。
- `M`：靜音。

## 技術關卡

- 短箱、尖刺：一段跳即可，但太早起跳會破壞下一個動作的節奏。
- 高牆、長坑：需要保留第二跳；空中會顯示剩餘跳躍提示。
- 低招牌：必須滑行，部分組合要求落地後立刻滑行。
- 手工 pattern 會從單一教學逐步進入「跳→二跳」、「跳→落地滑行」與三段 gauntlet。

## 道具

- 星引力：青色光泡中的 U 形磁鐵，一段時間內吸引附近 Jelly。
- 月光罩：青色光泡中的盾形圖示，抵擋一次失誤。
- 雙倍燈：青色光泡中的雙星，一段時間內 Jelly 與里程分數加倍。

## 物件辨識

- Jelly：莓果、星糖、月滴三種柔軟剪影，無容器、成串漂浮，用來提示安全路線。
- 食物：單顆暖色月餅，沒有光泡，吃下後回復 ENERGY。
- POWER：約 Jelly 兩倍大，固定使用青色八角光泡與繞行亮點。
- DANGER：暗紅紫、接地、不漂浮，使用紅色警示紋；不使用 Jelly 的金、藍、薄荷色。

ENERGY 會隨時間下降，撞擊也會大量扣除；歸零結束。這讓食物不只是分數圖示，而是路線取捨的一部分。

## FPGA build

```bash
make test
./build-fpga.sh
../tools/tsic-upload.sh build/gowin_pet_run/impl/pnr/pet_run.fs
```

預設上傳到 SRAM，不會覆寫永久 Flash。RTL 使用 `320×240` logical-pixel renderer，輸出 `640×480` HDMI；角色與字型各使用一顆 BSRAM，世界與 UI 使用緊湊色票及三段 pixel pipeline。

2026-07-16 驗證結果：Logic `3654/4608`、CLS `1990/2304`、Pixel Fmax `25.422 MHz`，setup/hold violations 均為 `0`。
