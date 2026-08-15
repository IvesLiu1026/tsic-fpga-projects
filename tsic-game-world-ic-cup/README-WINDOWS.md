# 世界 IC 盃：Windows 10/11

Windows 可以原生執行 Browser simulator、Icarus RTL tests、官方 Gowin build、SRAM upload 與
USB HDMI viewer，不需要 WSL。PowerShell 腳本都以自己的所在目錄解析路徑，因此專案路徑
可以包含空格或中文字。

專案所需的 reset/synchronizer/debounce/BCD、TMDS 與 Gowin clock RTL 已收在
`fpga\platform\`；PowerShell build/test 不需要存取任何兄弟遊戲專案。這不代表將商用工具包進
repository：Python、Node、Icarus、FFmpeg 與 Gowin EDA/Programmer 仍需在 Windows 安裝。

五角色 ACTION 技能 + ENERGY 的 11 技能輪盤 + COMBO 合併版在 Windows 實機交付時，必須重新
完成 Gowin P&R、SRAM 與 HDMI 全流程驗證。過去任何版本的 report、`.fs` 或截圖不能當作
這一版的驗收結果。

## 最快開始

安裝 Python 3 後，在 PowerShell 執行：

```powershell
.\run-sim.ps1
```

瀏覽器會開啟 `http://127.0.0.1:8892/sim/`。如果目前的執行政策阻擋本地腳本，只對這個
PowerShell 視窗暫時允許：

```powershell
Set-ExecutionPolicy -Scope Process Bypass
```

## 右側三鍵

三鍵 bitstream 只使用原板右側三顆：

| 實體 pin | 功能 |
|---:|---|
| 13 | LEFT |
| 17 | RIGHT |
| 18 | 短按確認／發動技能／PK 射門；長按 1 秒返回選單 |

長按成立後，放開不會再誤送一次短按。原本五鍵 top 與 bitstream build 仍保留。
Pin 14 仍是獨立 reset；三鍵模式不依賴 Pin 19、16。

## 五位角色技能

在 PLAY 中短按確認鍵發動；每項技能冷卻 15 秒，PK 與效果提示期間凍結：

1. 品質把關：8 秒內攔下下一個壞物。
2. 設備補給：立即補時 5 秒並排水 32。
3. 良率提升：6 秒內新生的 `-3/-5` 轉為 `+1`。
4. 創新突破：6 秒內 `+1/+3/+5` 得分加倍。
5. 系統整合：清除壞物、補時 3 秒並排水 16。

技能只在 PLAY 可發動；15 秒冷卻與技能持續時間在 PK、射門動畫及效果提示期間凍結。
畫面會顯示 READY／ACTIVE／CD。

## ENERGY 輪盤與 COMBO

這是和 ACTION 彼此獨立的第二套技能系統：

- 接住 5 個 ENERGY 後自動轉 48 frame，每 4 frame 更新候選項。
- 11 種結果是 MAGNET、DOUBLE SCORE、SPEED BOOST、GUARD、SHIELD、STAR RAIN、
  GAMBLER、PORTAL、SLOW FALL、TRAMPOLINE 與即時 LIGHTNING。
- PK 答對排入一次不消耗 ENERGY 的免費輪盤；若當下有輪盤技能，會等它結束。
- 每 10 個連續正分接取重抽 `+10% / +20% / +50%` COMBO 加成，從下一個正分物開始。
- 漏接正分或接觸負面物會清空 COMBO。GUARD 與 SHIELD 雖保護分數，負面接觸仍會中斷。
- 正分順序是「基礎分 → 創新突破×2 → DOUBLE×2 → COMBO 百分比並無條件進位」。
- 負面碰撞保護順序是「品質把關 → 門框效應 → SHIELD → GUARD → 正常扣分」。

完整 11 技能時間與特殊優先度見 [`GAME_GUIDE.md`](GAME_GUIDE.md)。

## 測試工具

將以下工具加入 `PATH`：

- Node.js
- Python 3（`py` 或 `python`）
- Icarus Verilog（`iverilog`、`vvp`）

接著執行：

```powershell
.\run-tests.ps1
```

測試腳本會執行五鍵／三鍵 mapper、video timing、BCD、五角色技能與 PK、
`skill_roulette_tb`、`skill_combo_tb`、完整 video core compile、JavaScript syntax 與 Browser smoke。
ENERGY x5、48-frame 輪盤、11 技能 hook、PK 免費排隊、COMBO 加成／中斷都屬於這個 gate。

## Gowin build

安裝支援 GW1NSR-4C 的 Windows 版 Gowin EDA，並把 `GOWIN_HOME` 指向含有
`IDE\bin\gw_sh.exe` 的 Gowin EDA 根目錄：

```powershell
$env:GOWIN_HOME = "C:\Gowin\你的版本\Gowin"

# 右側三鍵版（交付給三鍵硬體）
.\build-fpga.ps1 -ThreeButton

# 保留的原五鍵版
.\build-fpga.ps1
```

三鍵 bitstream 會位於：

```text
build\gowin_world_ic_cup_3btn\impl\pnr\world_ic_cup_3btn.fs
```

五鍵 bitstream 則位於：

```text
build\gowin_world_ic_cup\impl\pnr\world_ic_cup.fs
```

build 後仍必須確認 BSRAM 不超過 10、setup/hold violations 為 0、pixel Fmax 不低於
25.2 MHz，並檢查 unplaced cell 為 0；只有 `.fs` 存在不代表通過。合併版的數字請以當次
`build\gowin_world_ic_cup*\impl\pnr\` 內的報告為準，不抄用舊版數字。

## SRAM 上板

接好 Gowin USB cable／驅動後執行：

```powershell
.\upload-sram.ps1
```

腳本固定使用 `SRAM Program`，不會寫入 Flash。也可以指定檔案：

```powershell
.\upload-sram.ps1 -Bitstream "D:\builds\world_ic_cup_3btn.fs"
```

預設檔案是三鍵版；上板前先確認該 build 的 Fmax ≥ 25.2 MHz、setup/hold 皆 0、BSRAM
≤ 10，並確認路徑指向 `world_ic_cup_3btn.fs` 而不是五鍵或舊 build。`programmer_cli.exe`
回報成功後，仍要實測 Pin 13/17 移動、Pin 18 短按 ACTION／射門、Pin 18 長按 MENU 與
HDMI 畫面。SRAM 內容斷電後消失；這個流程不是永久 Flash 燒錄。

## USB HDMI viewer

安裝包含 `ffmpeg.exe` 與 `ffplay.exe` 的 FFmpeg，並加入 `PATH`。先列出 DirectShow
裝置名稱：

```powershell
.\run-usb-capture.ps1 -ListDevices
```

再用輸出中的完整名稱開啟，例如：

```powershell
.\run-usb-capture.ps1 -DeviceName "USB Video"
```

預設為 640x480、60 FPS、低延遲顯示；實際遊戲仍由板上三顆實體按鈕控制。
