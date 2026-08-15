# DINO GAME

T4 第四梯次 B 題型的恐龍接物遊戲，從官方 Project 2 乾淨基底獨立延伸。玩家在 60 秒內左右移動恐龍，接住莓果、蛋與化石加分，閃避岩石與隕石，並利用沙漏和護盾延長生存機會。

| 欄位 | 內容 |
|---|---|
| 暫定專題 ID | `T4-GXX-B`；組別待確認 |
| 正式名稱 | DINO GAME |
| 目標板 | Tang Nano 4K，`GW1NSR-LV4CQN48PC6/I5` |
| 影像 | HDMI `640×480 @ 60 Hz`，24-bit BGR888 stream |
| 目前狀態 | `draft`；正式 Gowin P&R／安全餘裕已通過，實體板驗收待完成 |
| 官方基底 | [`czl0706/tsic-proj2-coin`](https://github.com/czl0706/tsic-proj2-coin.git) `432e9ace9683961aff70fc0005bb98091c9a4419` |

本專案收到的是 2026-08-05 的文字企劃，沒有 ZIP、Verilog 或組員素材檔。四款恐龍皮膚與七種物件依使用者要求以 GPT Image 2 生成；原圖、完整 prompt、SHA-256、去背中間檔與 deterministic ROM 轉換規則都保存在 [`art/README.md`](art/README.md)。

![Dino Game title RTL preview](art/rtl-preview/title.png)

## 已完成內容

- Title 選單：`PLAY`、`CHANGE SKIN`、游標回饋與 Enter 選擇。
- 四款皮膚：Green、Orange、Blue、White，可循環切換並立即預覽。
- 完整狀態：Title、Skin、Start wipe、Play、Pause、Game Over wipe、Game Over。
- 60 秒接物玩法、三段難度、五個 object slots、碰撞、分數、最高分、沙漏與護盾。
- 受傷閃紅、畫面邊框回饋、分數／道具 popup、護盾閃爍圈。
- 程序式史前黃昏背景，不使用 framebuffer 或大型背景 ROM。
- 4bpp shared-palette 恐龍與物件 atlas，以及共用 1bpp message ROM。
- 可離線執行的 Browser semantic mirror、RTL unit tests 與 RTL frame dump。
- Windows VS Code workflow，以及分開的 volatile SRAM 與 persistent Flash 腳本。

聲音與背景音樂列在原企劃的 optional 項目，本版未做；官方基底與目前 top 也沒有既定 audio output path。

## 操作方式

板端 raw input 為 active-low，先經 2-FF synchronizer 與 debounce，遊戲模組收到的是 active-high pressed level。

| 輸入 | Physical Pin | Title | Skin | Play | Pause | Game Over |
|---|---:|---|---|---|---|---|
| LEFT | 13 | 切換選項 | 上一款皮膚 | 向左移動 | — | — |
| RIGHT | 17 | 切換選項 | 下一款皮膚 | 向右移動 | — | — |
| START / ENTER | 15 | 選擇 | 確認皮膚 | — | 繼續 | 重玩 |
| SKILL / BACK | 18 | — | 取消 | 暫停 | 繼續 | 回 Title |
| RESET | 14 | 系統 reset | 系統 reset | 系統 reset | 系統 reset | 系統 reset |

Pin 15 是板載 `USR_KEY_2`，不是五鍵外接控制器中的其中一鍵；目前 CST 是本遊戲自己的四控制鍵 profile。

## 快速試玩與檢查

需要 Python 3、Node.js、Icarus Verilog；原生板級模擬另需 Verilator 與 SDL2。素材 converter
本身只使用 Python standard library。

```bash
cd /path/to/tsic-game-t4-b-dino-game

# 素材與 ROM freshness，不寫檔
./scripts/build_assets.sh --check

# 選單、controller 與完整 video stream
./scripts/run_rtl_tests.sh

# 產生 640×480 title／skin／play／pause／game-over PPM
./scripts/render_rtl_frames.sh

# 開啟 production RTL 驅動的原生 Tang Nano 4K／HDMI 虛擬板
./scripts/run_rtl_board_sim.sh

# headless 驗證完整 800×525 timing、四顆按鍵並產生虛擬板 PNG
./scripts/capture_rtl_board.sh

# Browser 規則與 app boot smoke
node tests/simulator_smoke.cjs
node tests/simulator_app_smoke.cjs

# macOS 正式 Gowin build；只產生 bitstream，不燒錄
./scripts/build_gowin.sh build
DINO_STRICT_SAFETY=1 ./scripts/build_gowin.sh check

# 開啟本機 Browser mirror
./scripts/run_simulator.sh 8000
```

Browser 開啟 `http://127.0.0.1:8000/sim/`。鍵盤支援方向鍵或 WASD、Enter／Space、Q／P 暫停與 Escape 回主選單；行動版有螢幕按鍵。

原生虛擬板不是 Web：它執行 active-low pin、四組 synchronizer／200,000-cycle debounce、
production `game_core`、三份 ROM 與 production `svo_enc`。畫面與精確 `800×525` blanking／sync
都由 Verilog 產生；只排除 PLL 類比、OSER10／TMDS 電氣、線材與 JTAG。操作與模擬界線見
[`rtl-sim/README.md`](rtl-sim/README.md)。

## Windows：建置、SRAM 與 Flash

在 Windows 先安裝 Gowin Education 與 Python 3，並把此目錄當成 VS Code workspace root。腳本固定使用 `dino_game.gprj`，正式輸出固定為：

```text
build/windows/dino_game-stage/impl/pnr/dino_game.fs
```

先做唯讀環境檢查：

```bat
CHECK_WINDOWS.cmd
```

建置目前 source、檢查 P&R reports，然後只寫入 volatile SRAM：

```bat
RUN_WINDOWS.cmd
```

SRAM 使用 Gowin Programmer `--run 2`；拔電後會恢復板上原本的 Flash image。

只有確定要改變斷電後的開機內容時，才執行：

```bat
FLASH_WINDOWS.cmd
```

Flash 使用 `--run 6`，必須手動輸入完全相同的確認字串 `FLASH T4-B DINO`。腳本只在 Programmer 同時回報 `100%`、`Verify Success` 與 `Finished.` 時才算成功。兩種 programming path 都會先核對 current-source manifest、project SHA 與固定 bitstream SHA，拒絕燒錄來源已改變的舊 `.fs`。

也可由 VS Code 執行 `Terminal → Run Task`：預設 `run` 是 build + SRAM；persistent Flash 是另一個有明確警告的 task。現在沒有任何自動 Flash 動作。

## 專案結構

```text
art/                    GPT Image 2 原圖、deterministic 中間檔與 RTL preview
sim/                    無套件依賴的 Browser semantic mirror
rtl-sim/                Verilator + SDL2 production pixel-domain 虛擬板
src/common/             baseline 共用 FIFO、LFSR、ROM、BCD、sync、debounce
src/game/               menu、主狀態機、spawn queue 與 game_core
src/overlay/            程序式背景、sprite atlas 與 message-ROM UI
src/hdmi/               TMDS encoder／serializer
src/assets/             由 converter 產生的 runtime .mem
tests/                  deterministic RTL、frame dump 與 Browser smoke
tools/                  可重現的資產轉換器
.vscode/                Windows build／report gate／SRAM／Flash workflow
windows/original-baseline/
                        官方 Windows workflow 的唯讀 checksum snapshot
```

更完整的規則與證據：

- [`GAME_DESIGN.md`](GAME_DESIGN.md)：玩法、數值、畫面與 UX。
- [`ARCHITECTURE.md`](ARCHITECTURE.md)：clock、狀態、renderer、ROM 與 build pipeline。
- [`OPTIMIZATION_LOG.md`](OPTIMIZATION_LOG.md)：正式 P&R critical path、候選取捨與 safety 收斂。
- [`INTEGRATION_NOTES.md`](INTEGRATION_NOTES.md)：官方基底、submission 邊界與跨專案 lineage。
- [`VERIFICATION.md`](VERIFICATION.md)：自動測試、P&R gate、板測欄位與 release 狀態。

目前正式 Gowin synthesis + P&R 已通過 hard gate 與建議安全目標，production bitstream SHA-256 為
`78ca9c8ffa12e5c0c5f52380a4a560f5dae13aa213fae75c64d4260f81464e33`。但 SRAM 實跑、
HDMI／按鍵／長時間板測與（若需要）Flash cold boot 尚未完成，因此仍只能標為 `draft`，不得
宣稱 `ready` 或 `final`。
