# DINO GAME 驗證紀錄

| 欄位 | 內容 |
|---|---|
| 暫定專題 ID | `T4-GXX-B`；組別待確認 |
| 驗證日期 | 2026-08-05 |
| 目前狀態 | `draft` |
| Target | Tang Nano 4K `GW1NSR-LV4CQN48PC6/I5` |
| Top／profile | `src/top.v` + `src/hdmi_coin.cst` + `src/hdmi_coin.sdc` |
| 尚缺的 release gate | 實體 SRAM／HDMI／按鍵／長時間；Flash 僅在需要時驗 |

## 目前自動驗證結果

### Asset freshness

指令：

```bash
./scripts/build_assets.sh --check
```

2026-08-05 結果：PASS。

```text
4 skin frames      4096 × 4bpp words
8 object frames    2048 × 4bpp words
32 message slots  32768 × 1bpp words
sprite index 0     transparent
message bit 0      blank/pass-through
```

`--check` 同時核對兩張 GPT Image 2 source、兩張 reviewed alpha intermediate 的 SHA-256 與尺寸，以及 ROM、metadata、atlas、preview freshness；不寫入任何輸出。

### RTL unit 與完整 video stream

指令：

```bash
./scripts/run_rtl_tests.sh
```

2026-08-05 結果：PASS。

| Test | 覆蓋內容 | 結果 |
|---|---|---|
| `dino_menu_tb.v` | Title cursor edge、held-key neutral、Play／Skin pulses、四皮膚 wrap、confirm／cancel | PASS |
| `spawn_queue_tb.v` | 700 個 accepted candidates、lane 只允許 0..6、七 lane／七 type 都可達 | PASS |
| `dino_game_ctrl_tb.v` | Reset／start wipe、移動邊界、pause freeze、七物件效果、score clamp、time cap、shield block、timeout、high score、retry | PASS |
| `full_video_compile_tb.v` | 完整 bg → sprite → message-ROM UI、frame SOF、每 frame pixel count、backpressure payload stability | PASS |

Icarus 對固定上限 unpacked arrays 的 `@*` sensitivity 產生 warning，但測試沒有 X/Z、fatal 或 assertion failure。這些測試不是 timing／placement 證據。

### RTL frame dump

指令：

```bash
./scripts/render_rtl_frames.sh
```

2026-08-05 結果：PASS；產生五張 binary PPM，每張 `640×480`，檔案長度 921,615 bytes：

```text
build/rtl-frames/title.ppm
build/rtl-frames/skin.ppm
build/rtl-frames/play.ppm
build/rtl-frames/pause.ppm
build/rtl-frames/game-over.ppm
```

供文件快速檢視的 PNG 位於 `art/rtl-preview/` 的同名檔案。改動 palette、ROM address、message layout 或 pipeline latency 後必須重跑並人工目視。

### Browser semantic mirror

指令：

```bash
node tests/simulator_smoke.cjs
node tests/simulator_app_smoke.cjs
```

2026-08-05 結果：PASS。

Smoke 覆蓋 60 Hz／60 秒常數、三段 difficulty、七 lanes、五 object 上限、menu／skin edge、移動與 bounds、所有物件效果、shield、pause freeze、timeout／restart、同 seed replay、500 秒 deterministic stress、responsive artifact contract，以及 app 載入兩張 GPT Image 2 alpha atlas 並 render 一 frame。

RTL `spawn_queue.v` 是所有物件機率的唯一 source of truth：`20/20/10/20/15/5/10`。Browser engine 與 smoke expectation 在交付前必須保持相同。

### 原生 full-spec RTL 虛擬板

指令：

```bash
./scripts/capture_rtl_board.sh
./scripts/run_rtl_board_sim.sh
```

2026-08-05 結果：PASS。Verilator 5.038 + SDL2 2.32.10 執行 production pixel-domain
pipeline；52 個完整 frames 的 headless contract 為：

```text
frames:                      52
final state:                 PLAY
debounced buttons observed:  1111 (LEFT/RIGHT/START/SKILL)
player X observed:           264..288
frame clocks:                420000 (800 x 525)
active pixels:               307200 (640 x 480)
HSYNC clocks:                50400 (96 x 525)
VSYNC clocks:                1600 (2 x 800)
distinct framebuffer colors: 33
```

`art/rtl-preview/virtual-board-full-spec.png` 同時顯示 production RTL HDMI framebuffer、Tang
Nano 4K 虛擬板、pin labels、state／timer／score debug 與 timing counters。模型包含 external
reset、四組 active-low pin／2-FF sync／200,000-cycle debounce、`game_core`、三份 ROM、renderer
與 production `svo_enc`；不包含 PLL 類比、OSER10、TMDS 電氣、線材、JTAG／SRAM／Flash，
因此不取代實體板驗收。

## Windows workflow 檢查

active workflow 固定提供：

```text
CHECK_WINDOWS.cmd  environment／project／asset／task safety check
RUN_WINDOWS.cmd    current source → Gowin run all → report gate → SRAM run 2
FLASH_WINDOWS.cmd  current source → Gowin run all → report gate → Flash run 6
```

靜態安全條件已建立：

- fixed `dino_game.gprj` 與 fixed `impl/pnr/dino_game.fs`，不以 timestamp 搜尋任意 bitstream。
- disposable `build/windows/dino_game-stage/`，不覆寫 root source。
- staged ROM absolute paths；拒絕 missing `.mem` 或 initialization error。
- source manifest、root project、bitstream 三方 SHA binding。
- SRAM 只用 `--run 2`。
- Flash 只用 `--run 6`，且 exact confirmation 為 `FLASH T4-B DINO`。
- SRAM 必須看到 `100%` 與 `Finished.`；Flash 另須 `Verify Success`。
- active tasks 不含官方 Coin 的 `--run 5`、prebuilt `.fs` 選擇或舊 Coin converter。
- 官方原始 Windows files 保存在 `windows/original-baseline/`，由 `SHA256SUMS` 驗證。

2026-08-05 以 macOS 上的 PowerShell 7.6.3 對 Windows workflow 做 current-source read-only
cross-check；這不是 Windows 板端執行，但能驗證 portable path、PowerShell parser、task 與安全守門：

```text
Cross-check host/version:         macOS / PowerShell 7.6.3
check-windows.ps1 -DryRun:        PASS
build-dino.ps1 -DryRun:           PASS; no .fs produced
run.ps1 -DryRun (SRAM run 2):     PASS
flash.ps1 -DryRun (Flash run 6):  PASS; exact-confirm rejection also PASS
zip.ps1 portable staging:         PASS
Current staged RTL count:         22
Current referenced ROM count:     3
CURRENT_SOURCE_SHA256SUMS SHA-256: 3328c21f8411fc051cc80d5de0959d35c7b3db1c27cfd015618e3add4f2e6e0d
```

`DryRun` 不會啟動 Gowin 或改變板端記憶體，不能算 hardware test。

## 正式 Gowin synthesis + P&R gate

以下結果來自 current MAX_OBJ=5 source 的正式 Gowin synthesis + P&R，不是舊 Coin `.fs` 或
Yosys 估算。`DINO_STRICT_SAFETY=1 ./scripts/build_gowin.sh check` 亦通過。

```text
Build date/time:                  2026-08-05 04:06:26 +0800
Gowin version:                    V1.9.11.03 Education
Device/part:                      GW1NSR-4C / GW1NSR-LV4CQN48PC6/I5
Top:                              top
Place option / route option:      2 / 2
Staged source manifest SHA-256:   b0b50d7cbaa28f327095a04595f449cd725db8f0109a13a484887ed81278d425
Root dino_game.gprj SHA-256:      fa68bed133052da04338d2fb2c6b44c0b0b20dae2e22ef7603a5fc03c1e26a7e
Production dino_game.fs path:     build/macos/dino_game/impl/pnr/dino_game.fs
Production dino_game.fs SHA-256:  78ca9c8ffa12e5c0c5f52380a4a560f5dae13aa213fae75c64d4260f81464e33

Logic used / 4608:                3647 / 4608 (80%)
Register used / 3573:             1068 / 3573 (30%)
CLS used / 2304:                  2048 / 2304 (89%)
BSRAM used / 10:                  4 / 10 (40%; 4 pROM)
DSP reported:                     1.25 / 8 (16%; 5 MULT9X9)

Pixel requested frequency:        25.200 MHz
Pixel Fmax:                       32.354 MHz
Setup violated endpoints:         0
Hold violated endpoints:          0
TNS:                              0.000 ns
Minimum recovery slack:           0.881 ns
Minimum removal slack:            1.984 ns
Unplaced / unrouted:              0 / 0
ROM load/hash binding:             3 / 3 PASS
RTL/constraint source binding:     24 / 24 current/staged/hash PASS
ROM open/init errors:              none
Unconstrained clock errors:        none
```

嚴格安全目標已全部通過：Logic／CLS ≤ 90%、BSRAM ≤ 8、Pixel Fmax ≥ 30 MHz。這仍只是
toolchain evidence；沒有實體板證據時不能直接寫 `ready`。

## 實體板驗收

尚未執行，狀態全部為 TODO：

| Gate | 驗收方式 | 狀態 |
|---|---|---|
| SRAM program | current bound `.fs`，run 2，確認 100% + Finished | TODO |
| HDMI cold start | 插電／reset 後穩定顯示 640×480 Title | TODO |
| LEFT／RIGHT | 長按、單按、同時按，邊界不越界 | TODO |
| START | Title select、Skin confirm、Pause resume、Game Over retry | TODO |
| SKILL／BACK | Skin cancel、Play pause、Pause resume、Game Over menu | TODO |
| 四款皮膚 | 板上逐一切換，palette、透明與 mirror 正確 | TODO |
| 七種物件 | 圖像、碰撞、分數、沙漏、護盾均正確 | TODO |
| HDMI stability | 至少 30 分鐘，無黑屏、閃爍、失鎖或色彩錯位 | TODO |
| 長時間玩法 | 多輪／壓力測試，無 slot 卡住、timer 錯亂或 restart 殘留 | TODO |
| Flash verify | 僅使用者需要 persistent boot 時執行 run 6 | NOT REQUESTED／TODO if authorized |
| Flash cold boot | 完全斷電後重新上電，確認同一 production hash 開機 | NOT REQUESTED／TODO if authorized |

第一次上板應先用 SRAM；本次文件工作沒有執行任何 programming。未經明確授權，不寫 Flash。

## 已知缺口與 release 判定

- 正式組別未確認，因此 ID 仍為 `T4-GXX-B`，也尚未建立正式 student alias。
- 正式 Gowin P&R、timing、resource 與 `.mem` inference 已通過 hard gate 與安全目標。
- 實體 HDMI、按鍵、手感、長時間與 reset／cold-start 尚未驗證。
- 音效與背景音樂是 optional，未實作。
- Google Sheets reflection 與 slideshow 不屬於本次 FPGA source deliverable，未建立。

結論：目前只有 `draft`。只有當正式 implementation gates 與必要板測全部有可追溯證據後，才能升為 `ready`；`final` 還必須綁定 clean release、source manifest、production bitstream SHA、top/profile、reports 與日期。
