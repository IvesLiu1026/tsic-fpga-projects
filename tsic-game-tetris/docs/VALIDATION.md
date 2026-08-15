# 驗證與板端安全

本文件定義 TSIC Tetris 的 RTL、Gowin P&R、timing 與共享實體板驗收流程。

本 task 已完成 RTL/browser 驗證與本專案自己的 Gowin synthesis、P&R、timing、bitstream，並於 2026-07-14 13:00（Asia/Taipei）成功 detect `GW1NSR-4C`、寫入 SRAM 且通過 CRC。**沒有寫入或清除 Flash**；實體 HDMI 與五鍵手感仍等待使用者確認。下方數字全部來自 `tsic-game-tetris` 的同一次 final build，沒有借用參考專案報告。

## 一鍵命令

```bash
cd /path/to/tsic-fpga-projects/tsic-game-tetris

make test      # Icarus Verilog tests
make sim       # http://127.0.0.1:8080
make build     # 官方 Gowin synthesis + P&R + timing + report summary
make report    # 只解析最近一次 Gowin reports
make           # test 後接 build
```

`make clean` 只清除本專案的 `build/test`、`build/gowin_tetris` 與 disposable `build/gowin_tetris_src`。使用前仍應確認沒有其他 task 正在共用本專案 build 目錄。

## RTL testbench

`./run-tests.sh` 使用 `iverilog -g2012 -Wall` 編譯，再以 `vvp` 執行：

| Testbench | 目前涵蓋 |
|---|---|
| `tests/tetris_core_tb.v` | reset/attract、全部 5040 種 Fisher–Yates code 的七袋唯一性、START/restart entropy、spawn、iterative ghost、移動、順時針旋轉、牆邊碰撞、pause freeze/resume、hard drop、落地延遲／調整重置／ground recheck、lock-above-top、drop score、single-line scan/animation/compaction、Hold 空槽／每顆一次限制、2:00 expiry、BCD、game-over restart 與 high-score retention |
| `tests/tetris_board_ram_primitive_tb.v` | 直接以官方 GW1N `prim_sim.v` 驗證兩顆 SDP 的同步寫入、game/video mirrored read 與 row addressing |
| `tests/input_mapper_tb.v` | BTN3/BTN5 DAS/ARR、BTN2 dedicated hard-drop、BTN3+BTN5 SDF soft-drop、BTN1 grace-window Hold、BTN1+BTN4 30-frame pause、ATTRACT-only handling chords 與 action suppression |
| `tests/frame_debounce5_tb.v` | 五鍵共享的連續兩 frame debounce、按下與放開穩定條件 |

成功的最後一行應為：

```text
PASS: all RTL tests
```

除了 board RAM 專用測試會載入官方 SDP simulation model，其餘是規則 regression；它們不涵蓋 PLL、OSER10、差動 I/O、實體按鍵 bounce 波形或 HDMI sink 相容性，也不能取代 timing closure。

## Browser simulator 驗收

執行 `make sim` 後，以 desktop keyboard 與窄螢幕／touch 各跑一次：

1. Title 畫面可用 BTN2/`S`、BTN4/`K`、`Enter` 或 `Space` 開始。
2. 畫面按鈕由左到右是 H/S/A/K/D，對應 BTN1–BTN5；Hold 交換後到下一顆 lock 前不能再用。
3. BTN2/`S` dedicated hard drop、BTN3+BTN5/`A+D` soft drop、BTN1+BTN4/`H+K` 長按 pause/resume 正常且不漏 action。
4. Ghost、NEXT、SCORE、HIGH、LEVEL、LINES、combo/B2B HUD 都可讀。
5. Single/Double/Triple/Tetris 動畫後 board 正確 compaction。
6. MARATHON/BLITZ 可在 title 切換；BLITZ 從 2:00 倒數，pause 不扣秒，歸零後進入 game over。
7. HANDLING drawer 可調 DAS/ARR/SDF、ARR=0 可瞬間靠牆，SAVE/CLOSE 後 reload 仍保留。
8. Game over 可按 BTN2／`S`／Space restart；high score 在 soft restart 後保留，`RESET FPGA` 或 reload 後歸零。
9. 視窗失焦或分頁隱藏時 held input 會清除；遊戲中切走會 pause。

目前 canonical BTN1–BTN5 版已通過 Node `--check`、獨立 engine regression、本機 HTTP 載入、in-app browser accessibility snapshot、pointer BTN2 start／hard-drop smoke 與 console error 檢查；另以 desktop 與 mobile viewport 檢查固定 4:3 畫面、五鍵 deck 與 chord 說明不互相遮擋。

Simulator 驗收只代表 browser companion 可玩；規則差異見 [ARCHITECTURE.md](ARCHITECTURE.md#browser-simulator-的邊界)。

## 官方 Gowin build

`./build-fpga.sh` 會：

1. 載入上層 `tools/gowin-env.sh` 與 Gowin macOS dynamic-library paths。
2. 只重建本專案 `build/gowin_tetris` 與 disposable source stage；stage 只把字型 `.mem` reference 轉為絕對路徑，不修改 checked-in RTL。
3. 以 sorted 順序加入 staged `src/**/*.v`、`src/**/*.vh`，再加入 `src/tetris.cst` 與 `src/tetris.sdc`。
4. 對 `GW1NSR-LV4CQN48PC6/I5` 建立專案，top module 設為 `top`，執行 `run all`。
5. 確認 bitstream 存在，再執行 `tools/report-summary.sh`。

主要產物：

```text
build/gowin_tetris/impl/gwsynthesis/tsic_tetris.log
build/gowin_tetris/impl/gwsynthesis/tsic_tetris.vg
build/gowin_tetris/impl/gwsynthesis/tsic_tetris_syn.rpt.html
build/gowin_tetris/impl/pnr/tsic_tetris.rpt.txt
build/gowin_tetris/impl/pnr/tsic_tetris_tr_content.html
build/gowin_tetris/impl/pnr/tsic_tetris.fs
```

## 驗收門檻

每個重要 RTL／renderer 里程碑都應重新跑 `make test` 與 `make build`。候選 bitstream 必須同時符合：

| 項目 | 必要條件 | 目標 |
|---|---:|---:|
| 25.2 MHz pixel-domain setup violations | 0 | 0 |
| 25.2 MHz pixel-domain hold violations | 0 | 0 |
| 126 MHz serializer/reset-domain violations | 0 | 0 |
| Reset recovery/removal negative slack | 0 paths | 0 paths |
| Pixel-domain Fmax | ≥ 25.2 MHz | ≥ 30.0 MHz |
| Logic utilization | 必須能 place/route | ≤ 90% |
| CLS utilization | 必須能 place/route | ≤ 90% |
| BSRAM | ≤ 10/10 | ≤ 8/10 |
| Bitstream | `.fs` 存在 | 可重現 build |

即使 Fmax 高於 25.2 MHz，只要 setup、hold、recovery 或 removal 有任何 violation，都不能列為候選 bitstream。126 MHz generated clock 也必須在 timing report 內受到分析；不能只看 pixel Fmax 一行。

## 最終 P&R 結果

以下欄位來自 2026-07-14 13:10:16（Asia/Taipei）的同一次 `./build-fpga.sh`：

```text
Build status:                PASS — synthesis, P&R, timing, .fs
Build time:                  2026-07-14 13:10:16 +0800
Gowin version:               V1.9.11.03 Education
Source/test/sim SHA-256:     1759af38cab2095c046db3e50edfdfff5a4ae773939c81e1cd0c5d99660f38f6
Bitstream SHA-256:           869c63c0cc725cd7d789db420479dd31b556866166f70ae2f41d67b8b35f721d

Logic:                       2871 / 4608 = 62.30% (report: 63%)
CLS:                         1907 / 2304 = 82.77% (report: 83%)
Registers:                   1169 / 3573 = 32.72% (report: 33%)
BSRAM:                       3 / 10 = 30%

Pixel constraint:            25.200 MHz
Pixel Fmax:                  35.436 MHz
Pixel worst setup slack:     +11.463 ns
Global worst setup slack:    +5.633 ns (126 MHz reset pipeline)
Worst hold slack:            +0.552 ns
Worst recovery slack:        +0.855 ns
Worst removal slack:         +1.920 ns
Setup violated endpoints:    0
Hold violated endpoints:     0
Recovery/removal violations: 0

SRAM/JTAG tested:            YES — 2026-07-14 13:13 SRAM 100%, CRC Success
Physical HDMI verified:      PENDING — 等待本版畫面確認
Physical controls verified:  PENDING — 等待 lock-delay 手感驗收
```

所有資源與 timing 目標均達成。五個獨立 clock-rate debounce 換成共享 frame debounce；glyph 直接使用 compact index；SCORE/HIGH/LINES/LEVEL/TIME round-robin 共用 BCD datapath；mutable board 則以兩顆 mirrored SDP BSRAM 取代 200 FF 與寬 mux。完整 5040-permutation 7-bag、frame-based lock delay 與循序 ground probe 完成後，仍有 37% Logic、17% CLS 與 7 顆 BSRAM 的實作餘裕。

### 重要 P&R 里程碑

| 版本 | 改動 | Logic / CLS | Pixel Fmax | Setup/Hold | 結果 |
|---|---|---:|---:|---:|---|
| A0 | 初始 parallel collision/color plane | synthesis 7760 logic，超過 4608 | — | — | 拒絕 |
| A1 | sequential collision、200-bit occupancy | 4375 / 2269 | 24.304 MHz | 64 / 0 | 拒絕 |
| A2 | registered one-row line scan | 4535 / 2296 | 28.332 MHz | 0 / 0 | timing clean，餘裕不足 |
| A3 | glyph 搬入 1 BSRAM | 4256 / 2236 | 32.179 MHz | 0 / 0 | 達 timing，繼續縮減 |
| A4 | 加入 Hold、2:00 BLITZ、handling 與第五鍵 | 4438 / 2281 | 30.214 MHz | 0 / 0 | timing clean，CLS 過緊 |
| A5 | 水平 repeat 合併為單 countdown | 4333 / 2267 | 33.682 MHz | 0 / 0 | 舊 pin profile 候選 |
| A6 | shared debounce、compact glyph/BCD、56-order random bag | 3932 / 2166 | 30.866 MHz | 0 / 0 | fabric board 安全候選 |
| A7 | mutable board 搬入 2 mirrored SDP BSRAM | 2775 / 1841 | 36.376 MHz | 0 / 0 | 大幅釋放 fabric |
| A8 | 完整 5040-order Fisher–Yates code、BSRAM primitive regression | 2785 / 1850 | 35.549 MHz | 0 / 0 | 隨機性候選 |
| Final | 30-frame lock delay、8 次 reset cap、ground recheck、above-top 判定 | 2871 / 1907 | 35.436 MHz | 0 / 0 | 候選 bitstream |

每次 RTL 改動後均重跑規則／輸入 testbench；表內每一列均來自正式 Gowin mapping 或完整 P&R，不以 generic Yosys 估算代替 final 數字。

## 解析 reports

先用專案腳本：

```bash
./tools/report-summary.sh
```

它會從 `tsic_tetris.rpt.txt` 列出 Logic、Register、CLS、BSRAM，並從 timing HTML 列出 violated-endpoint 與 clock-frequency rows；若辨識到 setup/hold violation 會失敗，pixel Fmax 看起來低於 30 MHz 時會警告。

仍需人工交叉檢查。資源與 pinout 在 P&R text report：

```bash
PNR=build/gowin_tetris/impl/pnr/tsic_tetris.rpt.txt
sed -n '/3. Resource Usage Summary/,/4. I\/O Bank Usage Summary/p' "$PNR"
sed -n '/7. Pinout by Port Name/,/8. All Package Pins/p' "$PNR"
```

Timing HTML 的 `Max Frequency Summary`、`Total Negative Slack Summary`、setup/hold/recovery/removal path tables 是最終依據：

```bash
TIMING=build/gowin_tetris/impl/pnr/tsic_tetris_tr_content.html
grep -n -E 'Max Frequency Summary|Total Negative Slack Summary|Setup Paths Table|Hold Paths Table|Recovery Paths Table|Removal Paths Table' "$TIMING"
```

若 HTML 不便閱讀，可用 browser 開啟 `tsic_tetris.tr.html`。還要檢查：

- 25.200 MHz constraint 對應的是 `u_clkdiv/...CLKOUT` generated clock。
- Actual Fmax 是同一 pixel clock，而不是 126 MHz PLL clock或無關 clock。
- Setup/hold TNS 為 0，violated endpoints 為 0。
- Recovery/removal path slack 沒有負值，尤其是兩個 reset synchronizer 與 `OSER10.RESET`。
- `rpt.txt` 的實際 pinout與 `src/tetris.cst` 一致。
- Synthesis/P&R log 沒有被摘要腳本忽略的 ERROR、unconstrained clock 或 memory inference 異常。

## 共享實體板規範

Tang Nano 4K 的 JTAG／實體螢幕是共享且獨占資源。`openFPGALoader --detect`、任何 upload、SRAM/Flash programming 與實體 HDMI/按鍵測試都算占用板子；detect 也不能在未取得 lock 時執行。

### 取得板子前

1. 先用 Codex thread/task 工具查詢其他 task 狀態，確認沒有 task 正在 detect、upload、燒錄或看實體螢幕。
2. 唯讀檢查 `/tmp/tsic2026-board.lock`。存在時顯示 owner 後停止；不得刪除、覆寫或搶鎖。
3. 只有「其他 task 明確沒在用板」且 lock 不存在時，才用原子方式建立 lock，內容至少包含 task 名稱、時間與 PID。
4. 建立 lock 後再 detect／upload。優先用 SRAM；Flash 是非揮發操作，必須有明確需求。
5. 無論成功、失敗或中斷，結束時只移除自己建立且內容仍相符的 lock。

以下 shell 片段只負責 lock；執行前仍必須先完成第 1 步的 Codex task 狀態確認：

```bash
LOCK=/tmp/tsic2026-board.lock
OWNER="tsic-game-tetris task=$$ time=$(date '+%Y-%m-%dT%H:%M:%S%z')"

if [[ -e "$LOCK" ]]; then
    printf '%s\n' 'Board is busy; current lock:' >&2
    sed -n '1,4p' "$LOCK" >&2
    exit 1
fi

if ! ( set -o noclobber; printf '%s\n' "$OWNER" > "$LOCK" ) 2>/dev/null; then
    printf '%s\n' 'Lost board-lock race; do not access JTAG.' >&2
    exit 1
fi

cleanup_board_lock() {
    if [[ -f "$LOCK" ]] && [[ "$(sed -n '1p' "$LOCK")" == "$OWNER" ]]; then
        rm -f "$LOCK"
    fi
}
trap cleanup_board_lock EXIT INT TERM

# 取得 lock 後才可執行；預設 SRAM，不寫 Flash：
../tools/tsic-upload.sh build/gowin_tetris/impl/pnr/tsic_tetris.fs

# 在這裡完成實體 HDMI 與五鍵 smoke test。
```

若板子忙碌，繼續 simulator、RTL tests、P&R、timing、文件或素材工作，不得等待時持有一個沒有實際使用的 lock，也不得以「只 detect 一下」為由繞過規範。

### 實體 smoke checklist

取得 lock 且 SRAM upload 成功後，至少驗證：

1. 螢幕能鎖定 640×480@60，沒有反覆黑屏、偏色或 sync loss。
2. Attract 畫面、TETRIS marquee、HUD 與棋盤 frame 完整可見，沒有裁切。
3. BTN1–BTN5 依序對應 Pin `19,16,13,17,18`，功能是 Hold、Hard Drop、Left、Rotate、Right；Pin 15 不得列入外接五鍵。
4. BTN1 每顆只能 Hold 一次；BTN2 只 hard drop 一次；BTN3+BTN5 按住 soft drop；BTN1+BTN4 約 0.5 秒 pause，再次 held 可 resume。
5. Attract 能切換 MARATHON/BLITZ；BLITZ 顯示 120 秒並在 pause 時停住，歸零進 game over。
6. ATTRACT 中 BTN1+BTN3/BTN5/BTN4 能切換 DAS/ARR/SDF，BTN1+BTN3+BTN5 回預設，且不會漏出移動／旋轉 action。
7. Ghost、hold/next、line-clear flash、combo/B2B 計分、game over 與 restart 可觀察。
8. Reset 後遊戲回 attract；high score 與 handling 清除符合目前 volatile 設計。
9. 記錄 bitstream SHA-256、upload mode、時間、顯示器與實際觀察結果，然後釋放 lock。

在這些步驟實際完成並留下證據以前，README 與本文件都應維持「實體板未驗證」狀態。
