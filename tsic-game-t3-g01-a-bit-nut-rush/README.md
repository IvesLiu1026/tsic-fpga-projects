# BIT NUT RUSH｜松鼠彼特幣大冒險

`T3-G01-A` 的 Tang Nano 4K HDMI 專題。它把橫向跑酷、掉落物與風險管理
重新設計成一款獨立的松鼠遊戲；沒有複製 Cookie Run 角色、美術或完整遊戲。

![BIT NUT RUSH 寫實版主視覺](sim/assets/title-key-art-v2-realistic.png)

## 目前狀態

狀態是 **hardware-smoke-pass / buttons+cold-boot pending**：

- Browser 版可玩，並有固定 seed 的 deterministic smoke test。
- FPGA 版包含 90 秒遊戲、三鍵 chord 操作、3 HP、8 個物件 slots、彼特幣存分與風險、
  防護罩、飛行、磁鐵、回血、分身、障礙無效、2x、加／扣分、鏡像與重力顛倒。
- 跑酷世界擴充加入兩至三枚一組的密集掉落、路面可吃物、低／高／空中障礙、
  可站立的低／高平台，以及會真正墜落、扣血並安全重生的窄／寬鴻溝。
- 松鼠有待機、跑步、第一跳、蜷身二段跳、落下與受傷等八格動畫；13 種掉落物
  與四種障礙也改為新生成、去背、固定 16 色的 sprite atlas。
- BTN3 支援按住落地自動連跳，空中放開再按一次二段跳；第三次空中按壓會被拒絕。
- 最新 runner-world source 已通過 Browser、Icarus RTL units/full video、
  13 場景 RTL frame、fast/full-spec Verilator 虛擬板與正式 Gowin P&R。
- 2026-07-27 已在 Tang Nano 4K 實板辨識到 `GW1NSR-4C`／JTAG ID
  `0x100981b`，官方 Programmer run 2 將本頁列出的 production `.fs`
  寫入 SRAM 至 100% Finished。
- 同一映像已由官方 Programmer run 6 完成 embedded Flash
  Erase／Program／Verify 100%，並顯示 `Verify Success`。
- USB Video 擷取到 640×480 實體 HDMI TITLE，和 RTL reference 目視一致；
  目前仍未驗證 BTN1–BTN3／chord、真正斷電冷開機 persistence 與長時間
  HDMI 穩定度，因此不標示為 `hardware-ready` 或 `final`。

最新 runner-world 正式 P&R（2026-07-27）：

| 項目 | 結果 |
|---|---:|
| Logic | 3716 / 4608（81%） |
| CLS | 2033 / 2304（89%） |
| Register | 932 / 3573（27%） |
| BSRAM / DSP | 4 / 10、0 / 16 |
| Pixel Fmax | 33.985 MHz（需求 25.2 MHz；安全目標 30 MHz） |
| Setup / hold violations | 0 / 0 |
| Recovery / removal 最小 slack | +0.567 ns / +2.289 ns |
| TNS | 0.000 ns |

最新 bitstream：
`build/gowin_bit_nut/impl/pnr/bit_nut.fs`  
SHA-256：
`feb0558b19df354480cae216b5d6cf4a1b7a79d832e1722e0df92803329aca80`

## 搬到 Windows

原本的 VS Code `run` task 名稱仍保留，但現在會建置目前的 T3-A
`fpga/`，不再誤開舊 `hdmi_coin.gprj`。預設流程是：

```text
current fpga source -> Gowin build/report gate -> run 2 SRAM
Run Task -> monitor -> Windows Camera
```

另有環境檢查、只建置、預建 `.fs` 快速 SRAM、明確確認後的 run 6 Flash、
Camera 與 ZIP tasks。可以在 Windows 用 `Ctrl+Shift+B` 跑預設 `run`，或
直接雙擊 `CHECK_WINDOWS.cmd`／`RUN_WINDOWS.cmd`。完整步驟見
[README-WINDOWS.md](README-WINDOWS.md)。

官方原始 `.vscode` 腳本並未消失；逐位元 archive 與 checksum 位於
`windows/original-baseline/`。已在實板通過的 production image 也獨立放在
`prebuilt/bit_nut.fs`，可不重建先測板。

2026-07-27 已用 PowerShell 對腳本、21 個 RTL inputs、三份 ROM、Tcl plan、
SRAM／Flash dry-run 與 ZIP 解壓後的空白／中文路徑做 cross-check；真正的
Windows PowerShell 5.1、Gowin build、JTAG、Camera 仍需到 Windows 電腦
實跑，不能用 macOS cross-check 冒充。

## 實體板 smoke（2026-07-27）

本次實體測試全程使用上述 SHA-256 的三鍵 production bitstream：

| 階段 | 實測結果 |
|---|---|
| JTAG | `GW1NSR-4C`，ID `0x100981b` |
| SRAM | official run 2，100% Finished；User Code `0x00007115`；Status `0x0003F020` |
| HDMI | USB Video 640×480 TITLE；與 `art/rtl-preview/bit-nut-title.png` 目視一致 |
| Flash | official run 6；Erase／Program／Verify 皆 100%；`Verify Success`；Status `0x0001F020` |
| 尚待 | BTN1–BTN3／chord、真正斷電冷開機、長時間 HDMI |

實體 TITLE 證據保存在原始驗證工作區；公開 source-only snapshot 不包含實體擷取圖。

截圖 SHA-256：
`5b6dc6e13df962922d82164bdef295af0d30a4f3fbaec08993084005fb2c405f`。
完整操作與證據邊界記在
完整板端紀錄位於原始驗證工作區，公開版保留下列 hash 與 `VERIFICATION.md` 的狀態說明。

擴充前含 `.fs`、resource/timing reports 與 checksums 的封裝只保留在未公開的原始工作區；
它是歷史 draft，不可當成本輪 release。公開 repo 不散布該 release 目錄或 ZIP。

## 直接執行

需求：Node.js、Icarus Verilog、Verilator、SDL2。只有 `make fpga-build` 另外需要
本機官方 Gowin IDE。

```bash
cd /path/to/tsic-fpga-projects/tsic-game-t3-g01-a-bit-nut-rush

make sim              # Browser 版；開啟終端機顯示的網址
make assets           # 從去背來源重建 PNG atlas 與三份 4-bpp ROM
make test             # Browser + RTL units + Verilator 虛擬板
make rtl-frame-all    # 重新產生 13 個真正 RTL 場景
make rtl-play         # 開啟快速互動的三鍵 production-core RTL 虛擬板
make rtl-play-full-spec # 完整 pixel-domain timing/debounce RTL 虛擬板
make fpga-build       # 官方 Gowin 合成、P&R、timing gate、.fs
make verify-build     # 核對 production source 與 .fs SHA-256
./run-physical-capture.sh # 持有專案 board lock 時開啟 USB Video 實體 HDMI
```

`run-physical-capture.sh` 不會燒錄板子；它只接受第一行以
`project=tsic-game-t3-g01-a-bit-nut-rush ` 開頭的
`/tmp/tsic2026-board.lock`，並以 ffplay 開啟 `USB Video:none`。關閉
ffplay 後，腳本只會釋放內容仍和啟動時完全相同的本專案 lock。

兩個 SDL 模式使用相同操作：

| 板上按鍵 | 鍵盤 | 功能 |
|---|---|---|
| BTN1 | A / ← | 左移 |
| BTN2 | D / → | 右移 |
| BTN3 | W / ↑ / Space / Enter | 跳躍／開始／繼續；按住可連跳，空中放開再按可二段跳；飛行時按住上升、放開下降 |
| BTN1 + BTN2 短按 3–44 frames | A + D 後放開 | 存下未保存分數 |
| BTN1 + BTN2 按住 45 frames | A + D 約 0.75 秒 | 暫停 |
| — | R / Q / Esc | 重設／離開虛擬板 |

無桌面環境也能測同一份 RTL：

```bash
./run-rtl-play.sh --headless --smoke --frames 4
make rtl-play-full-spec-smoke
```

`make rtl-play` 是方便實際遊玩的 fast 模式：它執行 production
state/renderer/sprite RTL，但只取 active raster，省略 blanking 與實體按鍵
front-end。`make rtl-play-full-spec` 則從 pixel domain 的正式邊界開始：

```text
reset_sync
-> 3 × ff_sync
-> debounce5（25,200 clocks 取樣 × 4 次一致，約 4 ms）
-> bit_nut_three_button_adapter
-> production bit_nut_video_core
```

full-spec contract smoke 已連跑 12 frames，驗證 reset 同步解除為 4 edges、
第一次按鍵 qualification 恰為 `25,200 × 4 = 100,800` clocks、第一跳／
二段跳成立、三路按鍵 mask 為 `111`，且第三次空中 press 被消費後只套用
正常重力；同時逐 clock 量到每 frame 420,000 clocks、307,200 個
`DE=1` clocks、50,400 個 HSYNC-low clocks 與 1,600 個 VSYNC-low clocks。

## 核心玩法

松鼠在數位森林裡跑酷，玩家移動、跳躍並收集彼特幣。分數先進入
`unbanked`；持有越多、風險越高，倍率和危險事件都會增加。短按
BTN1+BTN2 可將分數存入 `banked` 並把風險歸零。撞到障礙會失去一點 HP 和一半未保存分數，
最多三枚彼特幣重新散落在有限 slots 中，可再追回。

世界不再只有平地：低平台可直接跳上，高平台需要抓準第一跳／二段跳；窄、寬
鴻溝會挖掉真正的地面支撐。低障礙、直立高障礙和空中障礙要求玩家選擇跳過、
壓低路線或留在地面。天空掉落與路面食物共用原本 8 slots，畫面更密集但不讓
register 數量無限制增加；因路面同時最多一枚，只用
`ground_slot_valid + ground_slot_index` 記住唯一 owner，不保存 8-bit
one-hot grounded flags。

遊戲使用 16-bit LFSR 產生可重現掉落；所有玩法只在 60 Hz `frame_tick`
更新，PAUSE 時物理、掉落與技能 timer 都會凍結。

## 專案界線

```text
src/              官方基底原檔，完整保留作逐檔對照，沒有拿來冒充新作
fpga/src/         T3-A 自己的 top、game state、video timing、renderer
fpga/platform/    已記錄來源的 PLL、reset、debounce、TMDS 板級模組
fpga/tests/       input、BCD、timing、state、full video、frame dump
sim/              可玩的 Browser semantic mirror
rtl-sim/          fast 與 full-spec pixel-domain Verilator + SDL 三鍵虛擬板
art/source/       原始主視覺
art/generated/    去背圖、normalized atlas、metadata 與可重現 preview
fpga/src/assets/  真正由 Gowin 載入的 4-bpp sprite ROM
art/browser-preview/ Browser desktop/mobile 實測截圖
art/rtl-preview/  由 Verilog 逐像素輸出的畫面證據
build/            可重建的測試、P&R 與 bitstream 產物
prebuilt/         實板驗證過、供 Windows 快速 SRAM 的 production .fs
windows/original-baseline/ 官方原始 Windows scripts 的 byte-exact archive
```

官方基底為
`tsic-proj2-coin-original@432e9ace9683961aff70fc0005bb98091c9a4419`；
`src/` 與 `hdmi_coin.gprj` 經 binary comparison 仍和基底相同。新玩法全部放在
`fpga/`，避免污染基底與混淆 lineage。

## 文件

- [BEGINNER_FPGA_TUTORIAL.md](BEGINNER_FPGA_TUTORIAL.md)：給初學者的完整教學，
  包含原始檔案與最終檔案逐一對照、clock、reset、按鍵、Q4 二段跳、
  8-slot 掃描、平台 swept landing、signed 鴻溝墜落、RTL、HDMI 與 P&R。
- [ARCHITECTURE.md](ARCHITECTURE.md)：實際硬體資料流與 clock domains。
- [OPTIMIZATION_LOG.md](OPTIMIZATION_LOG.md)：四版 renderer/P&R 取捨。
- [GAME_DESIGN.md](GAME_DESIGN.md)：約 200 字介紹、特色、技能理由與巧思。
- [INTEGRATION_NOTES.md](INTEGRATION_NOTES.md)：基底、submission、參考檔案與
  lineage。
- [VERIFICATION.md](VERIFICATION.md)：所有已跑測試、實體 smoke 與尚待驗證項目。
- [art/README.md](art/README.md)：主視覺、生圖 prompt、色票與 FPGA 表現方式。
- [README-WINDOWS.md](README-WINDOWS.md)：從隨身碟搬到 Windows、Gowin
  環境、Run Task、SRAM／Flash、Camera 與除錯教學。

## 虛擬板與實體板各能證明什麼

![Tang Nano 4K 風格 full-spec pixel-domain RTL 虛擬板](art/rtl-preview/virtual-board-full-spec.png)

目前沒有可直接執行整份 Tang Nano 4K bitstream、又提供寫實板面與 HDMI
螢幕的官方整板模擬器。這個專案嚴格分成三層：

1. **full-spec simulator 真正模擬：** 25.2 MHz nominal pixel-domain RTL，
   包含 reset 同步釋放、三路兩級按鍵同步、正式約 4 ms debounce、三鍵
   adapter、production video core，以及完整 800×525 掃描。active area 是
   640×480，目標更新率為 60 Hz。這不是 Browser JavaScript 遊戲。
2. **Gowin P&R 的證據已綁目前 source：** 正式 top 通過 25.2 MHz target；
   Pixel Fmax 33.985 MHz、Logic/CLS 81%/89%、三份 sprite ROM inference
   為 4/10 BSRAM，setup/hold violations 與 TNS 都是 0。
3. **實板 smoke 已交叉確認：** USB-JTAG 能辨識目標、同一 `.fs` 可寫入
   SRAM 與 embedded Flash，USB Video 能鎖定 640×480 TITLE，且實體畫面
   與 RTL reference 目視一致。這仍只是一張 TITLE 的短時間 smoke；
   BTN1–BTN3／chord、真正斷電冷開機與長時間 HDMI 仍待驗證。

因此 full-spec 是 **pixel-domain RTL simulator**，不是整板、bitstream、
SPICE 或 HDMI 電氣 emulator。2026-07-27 的實體 SRAM／Flash／TITLE smoke
補上了這一層的第一份證據，但不能反過來取代按鍵、冷開機與長時間 HDMI
驗收。Wokwi 目前沒有原生 Gowin／Tang Nano 4K board，因此不拿它冒充這顆
FPGA。
