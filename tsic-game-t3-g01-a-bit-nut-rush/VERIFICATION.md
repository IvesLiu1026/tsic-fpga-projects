# T3-G01-A Verification

最後更新：2026-07-27  
狀態：**hardware-smoke-pass / buttons+cold-boot pending**

## 0. Runner-world 本輪驗證狀態

本輪 source 已增加密集雨陣、路面物、低／高／空中障礙、低／高平台與
窄／寬鴻溝；以下結果均綁定 2026-07-27 最新 runner-world source。

| Gate | 最新 runner-world 結果 |
|---|---|
| `make asset-check` | PASS；三份 4-bpp atlas byte-exact current |
| `make browser-test` | PASS；密集雨陣、路面物、障礙、平台、鴻溝、二段跳 |
| `world_gameplay_tb.v` | PASS |
| 其他 RTL units + `full_video_tb.v` | PASS |
| runner-world RTL frames + 目視檢查 | PASS；13/13 場景、640×480、0 black |
| fast Verilator + SDL | PASS；4 frames、PLAY、3 HP |
| full-spec pixel-domain contract | PASS；12 frames、reset/input/raster/jump contract |
| Gowin synthesis / P&R / timing | PASS；Logic 81%、CLS 89%、Fmax 33.985 MHz |
| source hash / bitstream SHA-256 | `BUILD_SHA256SUMS` PASS；`.fs` = `feb0558b…ca80` |
| 實體 JTAG / SRAM | PASS；`0x100981b`、official run 2、100% Finished |
| 實體 HDMI TITLE | PASS；USB Video 640×480，與 RTL reference 目視一致 |
| embedded Flash | PASS；official run 6 Erase／Program／Verify 100%，`Verify Success` |
| Windows portable workflow | CROSS-CHECK PASS；PowerShell dry-run、Tcl 21-source、ZIP relocate |
| Windows PowerShell 5.1 / Gowin / JTAG / Camera | 尚未在 Windows 實跑 |
| BTN1–BTN3 / chord / cold boot / 長時間 HDMI | 尚未執行 |

`world_gameplay_tb.v` 和 Browser smoke 的本輪契約包括：

- 2/3 枚雨陣與組內空 frame。
- `ground_slot_valid/index` 同時最多指向一枚 road item，且可收集、可被
  磁鐵拉離道路；owner 失效時必須正確清除。
- 路面物進入 gap 後失去支撐。
- 低／高地面障礙會命中地面玩家；空中障礙地面安全、跳躍危險。
- terrain width/top 契約為 `[64,64,48,64]` 與 `176/144`；renderer 平台為
  8-pixel row、鴻溝為紅 rim 加深色 void。
- 低／高平台的 one-way swept landing、走下平台與空中補救跳。
- signed Q4 鴻溝墜落、重生、shield/inv/ghost 優先序。
- terrain/obstacle 同拍生成仲裁與固定四種 terrain 循環。

## 1. Lineage 與來源

| 檢查 | 結果 |
|---|---|
| 官方 repo/commit | `tsic-proj2-coin-original@432e9ace9683961aff70fc0005bb98091c9a4419` |
| submission checksum | `submission/brief-2026-07-27.md: OK` |
| cohort project link | 指向唯一 canonical working project |
| 官方 `src/` binary comparison | 完全相同 |
| 官方 `hdmi_coin.gprj` comparison | 完全相同 |
| T3-A runtime source | 獨立在 `fpga/`，不編譯兄弟專案 |

重現：

```bash
diff -qr \
  /path/to/tsic-fpga-projects/tsic-proj2-coin-original/src \
  /path/to/tsic-fpga-projects/tsic-game-t3-g01-a-bit-nut-rush/src

cd /path/to/tsic-fpga-projects/cohorts/t3/group-01/a
shasum -a 256 -c SHA256SUMS
```

第一個命令預期沒有輸出，第二個命令預期顯示 `OK`。

## 2. Browser semantic mirror

命令：

```bash
make browser-test
```

結果：

```text
BIT NUT RUSH browser smoke PASS:
chained/double jump, skills, risk, pause, deterministic spawn
```

測試涵蓋：

- TITLE 開始、按住 BTN3 落地後下一 frame 連跳。
- 第一跳與二段跳各自重設離地速度；正常／上下顛倒重力皆有測試。
- 第一跳放開再按才觸發二段跳；第二跳後的第三次按壓在上升中與下降中
  都只保留正常重力，不會重設速度或延長跳躍。
- BTN1+BTN2 3–44 frame chord 放開時 bank、risk 清零。
- BTN1+BTN2 45-frame chord 只 pause 一次；兩鍵完全放開才重新 armed。
- ghost > shield > damage 的碰撞優先序。
- 2x、high-risk 與 clone 疊加最高 8x。
- flight、invert、mirror input。
- heal 飽和在 3 HP、PLUS/MINUS 先扣 unsafe 再扣 safe。
- magnet 在玩家上下 92 logical pixels 內確實往玩家拉近。
- risk ≥96 時障礙速度由 2 提升為 3。
- 受傷掉一半 unbanked、最多三枚散落。
- PAUSE 時 frame、物理、spawn 和 timers 凍結。
- 相同 16-bit seed 產生相同掉落序列。

2026-07-27 另以 Browser 實際檢查：

| Viewport | 結果 |
|---|---|
| 1280×900 desktop | canvas、右側 score panel、三鍵完整且無 overflow |
| 375×812 mobile | 4:3 canvas 與三鍵完整置入 375 px，score panel 正確隱藏 |
| Console | 0 errors、0 warnings |
| 互動 | mobile BTN3 可由 TITLE 進入 PLAY |

證據圖保存在 `art/browser-preview/desktop-1280x900.png` 與
`art/browser-preview/mobile-375x812.png`。寫實 v2 主視覺整合後另以
1280×720 實際 Browser 畫面檢查，證據為
`art/browser-preview/title-realistic-v2.png`；圖片回應 200、console
0 errors／0 warnings，松鼠尾巴、金幣弧線與 TITLE overlay 均未被裁切。

## 3. RTL unit 與 full video

素材先做 byte-exact freshness check：

```bash
make asset-check
```

結果：

```text
PASS: 8x32 squirrel + 16x16 item + 4x32 obstacle
shared-palette atlases are current
```

這項檢查會從保留的 RGBA source 重新計算裁切、alpha downsample、固定 frame
順序和共同 16 色 palette，確認 Browser PNG、metadata 與三份 FPGA `.mem`
沒有過期；透明像素固定為 index 0。production 資產為 8 個 32×32 松鼠姿勢、
16 個 16×16 道具槽（目前使用 13 個）及 4 個 32×32 障礙姿勢。

命令：

```bash
make rtl-test
```

| Testbench | 驗證內容 | 結果 |
|---|---|---|
| `input_mapper_tb.v` | 保留的五鍵 reference 語意 | PASS |
| `three_button_adapter_tb.v` | 左右鎖定、短 chord、45-frame 長 chord、re-arm | PASS |
| `bin2bcd_seq_tb.v` | 共用循序 binary-to-BCD | PASS |
| `video_timing_tb.v` | 800×525 total、640×480 active、sync 寬度、每 frame 一個 tick | PASS |
| `sprite_rom_tb.v` | 三個同步 4-bpp ROM 的已知非透明／透明地址與一拍 latency | PASS |
| `state_gameplay_tb.v` | `jump_stage`、pending BTN3、連跳／二段跳／第三次拒絕、flight lock、invert、pause | PASS |
| `full_video_tb.v` | state + BCD + timing + renderer + 三 ROM overlay + palette 完整編譯／執行 | PASS |

`video_timing_tb` 實際計數每 frame 307,200 個 active pixels。

`state_gameplay_tb` 對 `jump_stage` 的定義與生命週期做 deterministic 檢查：

```text
0 surface
1 first jump
2 second jump
3 flight / post-flight lock
```

它同時驗證 BTN3 在兩個 60 Hz frame tick 之間短按、放開也不會遺失；flight
拾取立即進 stage 3，技能到期後仍禁止第三跳，直到真正落地才回 stage 0。
PAUSE 凍結 y、timer 與 stage；用 BTN3 繼續的同一拍不會順便起跳。

擴充 magnet test 時曾抓到真實 RTL bug：靠近地面的 `target_y + 92` 原先以
8-bit 計算而 overflow。最終版先把磁鐵範圍比較擴成 9/10 bits，再把每個
slot 拆成「移動拍／碰撞拍」、pickup 另用一拍處理；測試通過後重新跑完整
video、13 場景、Verilator 與 P&R，而不是只改 Browser。

## 4. 真正 RTL frame

命令：

```bash
make rtl-frame-all
```

每個場景由 Icarus 執行 production `bit_nut_video_core`，包含同步 sprite
ROM/compositor，逐一把 `de=1` 的 RGB
pixel 寫成 640×480 PPM，再檢查 header、byte count、顏色數和黑畫面比例。
不是 Browser screenshot。

| Scene | Active pixels | Unique colors | Black active pixels | 結果 |
|---|---:|---:|---:|---|
| title | 307,200 | 15 | 0 | PASS |
| play | 307,200 | 16 | 0 | PASS |
| jump1 | 307,200 | 16 | 0 | PASS |
| jump2 | 307,200 | 16 | 0 | PASS |
| skills | 307,200 | 16 | 0 | PASS |
| invert | 307,200 | 16 | 0 | PASS |
| mirror | 307,200 | 16 | 0 | PASS |
| pause | 307,200 | 16 | 0 | PASS |
| over | 307,200 | 16 | 0 | PASS |

Contact sheet：`art/rtl-preview/contact-sheet.png`。已人工檢查角色上下顛倒、
左右鏡像、第一跳／二段跳不同松鼠姿勢、透明邊界、障礙與道具 atlas、
技能 outline、HUD、PAUSE 和 RUN OVER overlay。

## 5. Verilator + SDL 虛擬板

### 5.1 Fast 互動模式

build 與互動：

```bash
make rtl-play
```

無視窗 smoke：

```bash
make rtl-play-smoke
```

結果：

```text
PASS: Verilator three-button board frames=4 mode=PLAY
hp=3 score=0 risk=0 colors=15
```

另以 `./run-rtl-play.sh --smoke --frames 3 --screenshot ...` 驗證 SDL
window/texture/Tang Nano 4K 風格 PCB／三鍵 control 路徑能初始化、畫三個
frame、輸出 2560×1640 Retina screenshot 並正常退出。證據在
`art/rtl-preview/virtual-board-realistic-v3.png`。

fast 虛擬板使用 production `bit_nut_three_button_adapter`、
`bit_nut_state`、`bit_nut_hud_bcd`、
`bit_nut_renderer`、三份 sprite ROM/compositor 與 `bit_nut_palette`；
smoke 也確認三鍵可由 TITLE 進 PLAY，4 frames 有 15 種顏色。它只省略耗時的
blanking、正式 debounce front-end 與 TMDS 序列化，因此適合作為快速 RTL
操作測試；2026-07-27 的實體 TITLE smoke 不會取代這些 deterministic tests。

### 5.2 Full-spec pixel-domain 模式

build 與互動：

```bash
make rtl-play-full-spec
```

無視窗 contract smoke：

```bash
make rtl-play-full-spec-smoke
# 等價入口：
./run-rtl-play-full-spec.sh --contract-smoke
```

`rtl-sim/bit_nut_full_spec_sim_top.v` 不使用簡化輸入或只掃 active raster；
它以每個 Verilator clock edge 對應一個 nominal 25.2 MHz pixel-clock edge，
依序串接：

```text
reset_sync
-> 3 × ff_sync
-> debounce5（SAMPLE_COUNT=25,200；連續四次一致，約 4 ms）
-> bit_nut_three_button_adapter
-> production bit_nut_video_core
```

2026-07-27 contract smoke 結果：

```text
PASS: Verilator three-button board frames=12 mode=PLAY hp=3 score=0 risk=0 colors=15
PASS: full-spec contract reset=4 edges frame=420000 clocks active=307200 hsync-low=50400 vsync-low=1600 debounce=100800 clocks buttons=111 presses=3 jump=1+2 third=blocked
```

contract assertions 直接觀察 wrapper 和 production core 的數位訊號：

| 檢查 | 實測 | 預期／意義 |
|---|---:|---|
| pixel reset release | 4 edges | `reset_sync` 四級同步解除 |
| frame period | 420,000 clocks | 800 total × 525 total |
| `DE=1` | 307,200 clocks | 640 active × 480 active |
| HSYNC low | 50,400 clocks | 96 clocks × 525 lines |
| VSYNC low | 1,600 clocks | 2 lines × 800 clocks |
| 第一次 debounce qualification | 100,800 clocks | `25,200 × 4`，沒有縮短 production 參數 |
| debounced button mask | `111` | BTN1、BTN2、BTN3 三路 raw active-low／2-FF／debounce 都曾有效 |
| BTN3 debounced rising | 3 次 | start／第一跳、二段跳、第三次空中嘗試均經真 front-end |
| jump stages | 1、2 observed | 第一跳與二段跳都真的發生 |
| third airborne press | blocked | 第三次 press 在 stage 2 被下一個 frame 消費；stage 仍 2，`vy` 只受正常 `+6` 重力，沒有重載 `-70` |

### 5.3 證據邊界

| 層 | 已確認 | 尚未確認 |
|---|---|---|
| full-spec Verilator | pixel-domain reset/input/timing/game/renderer/sprite RTL | PLL 類比、126 MHz serializer、差動 pin |
| 最新 Gowin P&R | 25.2 MHz target、33.985 MHz Pixel Fmax、Logic/CLS 81%/89%、4/10 BSRAM、setup/hold 0/0 | 真實 HDMI sink 與線材 |
| 實體板 smoke | JTAG、SRAM、Flash verify、USB Video 640×480 TITLE | BTN1–BTN3/chord、冷開機 persistence、長時間 HDMI |

因此 full-spec 能證明完整 800×525 pixel-domain contract，仍不是 Tang Nano
4K 整板或 `.fs` bitstream emulator，也不能替代 HDMI 電氣、實際按鍵或
Programmer。反過來，本次實體 TITLE smoke 只確認一張短時間畫面，也不能
取代 deterministic gameplay 與完整按鍵測試。

### 5.4 2026-07-27 實體 SRAM、Flash 與 HDMI smoke

本輪持有共享板 lock，使用與 `BUILD_SHA256SUMS` 相同的 production `.fs`：

```text
device             GW1NSR-4C
JTAG ID            0x100981b
bitstream SHA-256  feb0558b19df354480cae216b5d6cf4a1b7a79d832e1722e0df92803329aca80
```

官方 Programmer run 2：

```text
SRAM Program       100% Finished
User Code          0x00007115
Status             0x0003F020
```

USB Video 成功擷取 640×480 實體 HDMI TITLE，並與
`art/rtl-preview/bit-nut-title.png` 目視比對一致：

```text
build/physical-board/bit-nut-flash-title.png
SHA-256 5b6dc6e13df962922d82164bdef295af0d30a4f3fbaec08993084005fb2c405f
```

使用者明確要求寫入非揮發記憶體後，官方 Programmer run 6：

```text
embedded Flash Erase    100%
embedded Flash Program  100%
embedded Flash Verify   100%
result                  Verify Success
Status                  0x0001F020
```

`run-physical-capture.sh` 已以 ffplay 開啟 `USB Video:none` 的
640×480 live capture。腳本要求 board lock 第一行屬於本專案，不會執行
programming，關閉時也只移除內容仍完全相同的本專案 lock。

這一輪尚未按實體 BTN1–BTN3，也未測 chord、真正斷電再上電或長時間 HDMI；
因此 Flash 的 programmer verify 已通過，但 cold-boot persistence 尚未完成。

## 6. 最新官方 Gowin synthesis / P&R

命令：

```bash
make fpga-build
```

Build profile：

```text
device       GW1NSR-LV4CQN48PC6/I5
top          top
Verilog      v2001
synth freq   30 MHz
place        option 1
route        option 1
```

runner-world 最終報告：

| Gate | 結果 | 判定 |
|---|---:|---|
| Logic | 3716/4608（81%） | PASS，≤90% |
| CLS | 2033/2304（89%） | PASS，≤90% |
| Register | 932/3573（27%） | PASS |
| BSRAM | 4/10 pROM（40%） | PASS |
| DSP | 0/16 | PASS |
| Pixel Fmax | 33.985 MHz | PASS，≥30 MHz stretch target |
| Setup violated endpoints | 0 | PASS |
| Hold violated endpoints | 0 | PASS |
| TNS minimum | 0.000 ns | PASS |
| Setup minimum | +6.259 ns | PASS |
| Hold minimum | +0.552 ns | PASS |
| Recovery minimum | +0.567 ns | PASS |
| Removal minimum | +2.289 ns | PASS |
| Unplaced cells | 0 | PASS |
| Bitstream generated | yes | PASS |

`build-fpga.sh` 也會拒絕 `Cannot open file`、`ERROR` 與非零 unplaced-cell
訊息。2026-07-27 的 synthesis log 逐一顯示三個 absolute `.mem` 路徑和
`Extracting RAM for identifier 'memory'`：

| Atlas | Words | Gowin inference |
|---|---:|---:|
| squirrel 8×32×32 | 8192×4-bit | 2 pROM |
| items 16×16×16 | 4096×4-bit | 1 pROM |
| obstacles 4×32×32 | 4096×4-bit | 1 pROM |

合計正好 4 顆 BSRAM；log 沒有 `Cannot open file`、memory initialization
failure、ERROR、unconstrained path 或 unplaced cell。正式報告：

```text
build/gowin_bit_nut/impl/gwsynthesis/bit_nut_syn.rpt.html
build/gowin_bit_nut/impl/pnr/bit_nut.rpt.html
build/gowin_bit_nut/impl/pnr/bit_nut.rpt.txt
build/gowin_bit_nut/impl/pnr/bit_nut_tr_content.html
```

Bitstream：

```text
build/gowin_bit_nut/impl/pnr/bit_nut.fs
SHA-256 feb0558b19df354480cae216b5d6cf4a1b7a79d832e1722e0df92803329aca80
```

保留的 Gowin warnings 沒有被隱藏：

- 31 個 `EX3791` width-truncation warnings：29 個是 renderer 已受範圍
  guard 限制的局部座標／glyph index，2 個是既有 TMDS disparity 算術。
- 1 個 `TA1132` CLKDIV generated-clock warning；正式 clock summary 仍列出
  25.200 MHz pixel clock，並分析到 33.985 MHz Fmax、TNS 0。

以上 warning 已由 unit/full-video/13 場景與 STA 交叉檢查，但最終仍須用
實體 HDMI 畫面確認。舊的 pre-runner-world simulation-draft ZIP 不代表這份
source／bitstream；目前 `BUILD_SHA256SUMS` 已綁定上述 SHA-256。

## 7. 三鍵 production 與保留的五鍵 profile

預設 `BIT_NUT_PROFILE=3btn` 使用：

```text
BTN1 pin 19   BTN2 pin 16   BTN3 pin 13
reset pin 14  clock pin 45
```

`top_5btn.v` 與 `bit_nut_5btn.cst` 保留 BTN4 pin 17、BTN5 pin 18 的
reference profile，可用 `make fpga-build-5btn` 明確選擇；預設 production
bitstream 不會要求這兩個 pin。

2026-07-27 在寫實 sprites／二段跳整合前曾完成五鍵 reference profile cross-check：
Logic 3656/4608（80%）、CLS 2010/2304（88%）、Pixel Fmax 33.807 MHz，
setup/hold violated endpoints 為 0，bitstream SHA-256 為
`f8cb721a557cbf3543bf2a06a4a0b43c76d46ee46e3f743633b77043af8a0f4e`。
這是歷史證據，只驗證當時保留 profile 可建置；若要交付目前 sprite 版五鍵
bitstream 必須重跑，且不會取代上述預設三鍵 production 報告。

三顆按鍵都在 1.8 V bank、pull-up、active-low；在 top 中先兩級同步，再
debounce，最後才進 60 Hz chord adapter。兩個未用的 `debounce5` inputs
固定為高電位，synthesis 可消除無用路徑。靜態接線和 P&R 已通過，但實體
按鍵的方向、bounce 和 0.75 秒長按手感仍需真板確認。

## 8. 實體 smoke 之後仍不能宣稱的項目

2026-07-27 已確認 JTAG、SRAM programming、embedded Flash
erase/program/verify，以及 USB Video 640×480 TITLE。以下仍**尚未驗證**：

- BTN1–BTN3 在使用者手上是否對應正確，以及 bounce、連跳、二段跳手感。
- BTN1+BTN2 的短 chord bank 與約 0.75 秒長 chord pause。
- 真正拔除電源後重新上電，embedded Flash 是否自動載入目前遊戲。
- 長時間 HDMI 是否無雪花、偏色、邊界裁切或 sync loss。
- Windows PowerShell 5.1、Windows Gowin build/run、JTAG 與 Camera 尚未實跑。

目前交付狀態是
`hardware-smoke-pass / buttons+cold-boot pending`。它比先前的
simulation-only 狀態多了可追溯的實板證據，
但仍不是 `hardware-ready` 或 `final release`。

## 9. Windows 搬移工作流 cross-check

Active VS Code `run` 已由舊 `hdmi_coin.gprj` 改接到目前 T3-A `fpga/`。
官方原始十個 Windows 檔案在 `windows/original-baseline/` 保留 byte-exact
snapshot，manifest 全部通過 SHA-256。

已執行：

```text
pwsh -File .vscode/check-windows.ps1 -DryRun
pwsh -File .vscode/build-bit-nut.ps1 -DryRun
pwsh -File .vscode/run.ps1 -DryRun
pwsh -File .vscode/monitor.ps1 -DryRun
pwsh -File .vscode/flash.ps1 -UsePrebuilt -DryRun
pwsh -File .vscode/check-gowin-reports.ps1 \
  -BuildDirectory build/gowin_bit_nut -StrictTarget
pwsh -File .vscode/zip.ps1 -OutputPath <release ZIP>
Expand-Archive <release ZIP> <path with spaces and Chinese>
<expanded>\.vscode\check-windows.ps1 -DryRun
<expanded>\.vscode\run.ps1 -DryRun
<expanded>\.vscode\monitor.ps1 -DryRun
```

Cross-check 結果：

```text
prebuilt SHA-256             feb0558b…ca80
RTL .v/.vh inputs            21
build profile                top / GW1NSR-4C
device part/version          GW1NSR-LV4CQN48PC6/I5 / NA
constraints                  bit_nut.cst + bit_nut.sdc
staged ROM references        squirrel + items + obstacles absolute paths
SRAM plan                    --run 2 only
Flash plan                   exact confirmation + --run 6 only
active run mode 5            absent
ZIP top-level folders        1
.vscode after Expand-Archive present
relocated dry-run            PASS
Mac build report parser      Logic 81%, CLS 89%, Fmax 33.985 MHz,
                              setup/hold 0/0, recovery/removal positive, TNS 0
```

這些證據能證明路徑不是寫死、封裝沒有漏 `.vscode`、current source selection
與安全 program mode 正確；不能證明 Windows Gowin binary、driver、真實
JTAG 或 Camera。交付到 Windows 後必須補跑
`README-WINDOWS.md` 的五階段驗收，並記錄 Windows build 的 `.fs` SHA。
