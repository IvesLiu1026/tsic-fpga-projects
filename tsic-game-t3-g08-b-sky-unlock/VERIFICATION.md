# T3-G08-B Verification

最後更新：2026-07-27  
狀態：**simulation-ready / board-pending**

## 已通過

### Lineage

- 官方 baseline commit：
  `432e9ace9683961aff70fc0005bb98091c9a4419`
- 原始 brief SHA-256：
  `f4ec78d24b11a2422122120c5606a3d1fb58461109c3f901270e80202920d98e`
- active project 是獨立 archive，不含 baseline `.git`。

### 快速回歸

命令：

```sh
./scripts/run_tests.sh
```

通過項目：

- `air_input_mapper_tb`：三鍵全部組合、上下 chord、ACTION 延遲、取消與重新武裝。
- `button_conditioner_tb`：active-low、2-FF、bounce 與 release。
- `air_game_ctrl_tb`：移動、邊界、BCD time、unlock、fire、collision、HP、
  invulnerability、priority、score saturation、enemy fire、OVER、freeze、restart。
- Browser `node --check`、deterministic engine smoke 與 Canvas app／asset boot smoke。
- 完整 `game_core` elaboration。
- 含 Gowin primitive stubs 的完整 `top` elaboration。
- pin audit：原板右側三鍵 profile `13 / 17 / 18`，且 production top 不依賴 pins 19／16。

Icarus array sensitivity 與 IP inherited-timescale 訊息是 warning；沒有 compile error 或 test
failure。

### Browser

- deterministic seed 的兩次 240-frame run 完全一致。
- HTML 仍恰好只有 LEFT／RIGHT／ACTION 三顆 physical controls。
- `simulator_app_smoke.cjs` 以 mock Canvas 啟動完整 `sim/app.js`，六張素材全數載入，沒有
  missing selector、ReferenceError 或第四顆按鍵相依。
- 六張 runtime asset 都存在且大於 1 KiB；玩家／敵機／核心／兩種彈藥的透明邊緣、
  朝向與 bounding box 已逐張目視檢查。
- 本機 server 對 `sim/`、`sim/app.js` 與六張 runtime assets 全部回傳 HTTP 200。
- 這次視覺更新後，Browser automation 因本機 URL policy 無法擷取整合畫面與 console；
  因此 desktop／390×844 的新版整體視覺仍列為人工 refresh 驗收，不沿用更新前的截圖結論。

### RTL frame

命令：

```sh
./scripts/render_rtl_frames.sh
```

通過場景：

1. locked + pickup + enemies。
2. unlocked + player/enemy shots。
3. game over overlay。

每張 `640 x 480`，307,200 pixels；自動檢查 header、byte count、非空白、色彩與場景差異。
PNG 證據在 `art/rtl-preview/`。

### Verilator + SDL full-spec 三鍵虛擬板

命令：

```sh
./scripts/capture_rtl_board.sh
```

這個 wrapper 沒有繞過三鍵前端。SDL 的 LEFT／RIGHT／ACTION 先轉成 active-low raw pins，
再依序執行 production `reset_sync`、三份 `button_conditioner`、`air_input_mapper`、
`game_core` 與 `svo_enc`。headless smoke 讓三顆實體角色都實際通過 debounce，並以兩個
chord 讓玩家上下移動。

通過結果：

```text
PASS: SKY UNLOCK full-spec RTL board frames=48 hp=3 score=0
      colors=14 buttons=111 x=280..304 y=336..360
PASS: 800x525 frame=420000 active=307200
      hsync=50400 vsync=1600
      reset + 3x 200000-cycle conditioner + mapper
```

產物：

```text
art/rtl-preview/virtual-board-full-spec.png
```

板框是 SDL 的操作介面；板框內螢幕的 640×480 pixels 全部來自 production RTL，不載入
Browser 的 PNG／WebP。這層能證明 pixel-domain reset、按鍵同步／debounce、三鍵 mapper、
遊戲 state、renderer 與完整 SVO blank／HS／VS；不模擬 Gowin PLL 類比、126 MHz OSER10、
TMDS 差分電氣、HDMI 線材／螢幕 lock 或 USB-JTAG。

### Gowin synthesis／P&R／timing

命令：

```sh
./scripts/build_gowin.sh
```

建置完成後，`scripts/check_gowin_reports.cjs` 會自動解析正式報告；Logic／CLS／BSRAM
安全上限、30 MHz Fmax、setup／hold／TNS、recovery／removal、P&R 完成狀態或 bitstream
任一不合格，腳本都會回傳失敗，不會只因為產生 `.fs` 就誤判通過。

工具與 target：

```text
Gowin V1.9.11.03 Education
Device GW1NSR-4C
Part GW1NSR-LV4CQN48PC6/I5
Top top
CST src/hdmi_coin.cst
SDC src/hdmi_coin.sdc
```

最新結果：

| Gate | 結果 |
|---|---:|
| Logic | 3334 / 4608 = 73% |
| LUT / ALU | 2735 / 599 |
| Register | 1291 / 3573 = 37% |
| CLS | 2006 / 2304 = 88%（Gowin 報告值） |
| BSRAM | 0 / 10 |
| IOLOGIC | 6 / 53；含 3 OSER10 |
| Pixel clock | 25.2 MHz |
| Post-route Fmax | 31.121 MHz |
| Setup violated endpoints | 0 |
| Hold violated endpoints | 0 |
| TNS | 0.000 ns |
| Recovery worst slack | +1.023 ns |
| Removal worst slack | +0.948 ns |
| Unplaced cells | 0；placement/routing completed |

這次寫實視覺與虛擬板更新沒有修改 production `src/`、CST、SDC 或 Gowin project，也沒有
重新產生或燒錄 `.fs`；新增的 `rtl-sim/` wrapper 只供 Verilator。上表仍是目前 production
RTL 的有效 board-candidate 結果，但不是 Browser 寫實圖像已進入 FPGA 的證據。

主要報告：

```text
impl/pnr/hdmi_coin.rpt.txt
impl/pnr/hdmi_coin.tr.html
impl/pnr/hdmi_coin.fs
```

## 尚未通過／尚不可聲稱

- 未在 Tang Nano 4K 寫入 SRAM。
- 未用實體 HDMI monitor 驗證 lock、色彩與畫面穩定。
- 未驗證 pins 13／17／18 三鍵的實際排列、接線、chord 與 ACTION grace 手感。
- 未做不同 HDMI 螢幕相容性與長時間 soak test。
- 未寫 Flash；在使用者明確要求前也不應寫 Flash。

因此 `.fs` 是已通過 build/timing 的 **board candidate**，不是已實機驗收的 final release。

## 拿到板子的驗收表

- [ ] 型號與 part number 正確。
- [ ] 三鍵只接 LEFT pin 13、RIGHT pin 17、ACTION pin 18 與 GND。
- [ ] Bank 3 沒有外加 3.3 V／5 V。
- [ ] 三鍵 diagnostic 逐顆通過；LEFT+ACTION 與 RIGHT+ACTION 組合都可辨識。
- [ ] SRAM upload 成功。
- [ ] HDMI 640×480 穩定顯示。
- [ ] locked FIRE 不發射。
- [ ] pickup 可取得且 READY 後可射。
- [ ] 敵機／敵彈扣血，無敵閃爍合理。
- [ ] ACTION 單按約 3 frames 後才射擊，垂直 chord 不會先誤射。
- [ ] PLAY 中 ACTION 不會 restart；OVER 後放開再按 ACTION 可 restart。
- [ ] 記錄板號、螢幕、接線、日期與 `.fs` SHA-256。
