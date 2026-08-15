# BIT NUT RUSH Windows 搬移、Run Task 與燒錄教學

這一包是 `T3-G01-A` 目前的 BIT NUT RUSH，不是根目錄
`hdmi_coin.gprj` 裡的舊官方 Coin 專案。Windows 工作流使用專案內的
`fpga/`、三鍵 `top`、`bit_nut.cst`、`bit_nut.sdc` 與三份 sprite ROM。

## 先講最重要的結論

把交付 ZIP 放進隨身碟帶到 Windows 後：

1. 不要直接在 ZIP 裡執行，先完整解壓縮。
2. 建議解壓到短而單純的路徑，例如
   `C:\TSIC\BIT_NUT_RUSH`。PowerShell 腳本能正確處理空白，但 Gowin 本身
   對空白、中文與過長路徑較敏感，第一次上板請先使用這種純英文短路徑。
3. 安裝 Gowin Education（需要 IDE、Programmer 與 JTAG driver）。
4. 雙擊 `CHECK_WINDOWS.cmd`，或在 VS Code 執行
   `check Windows environment`。
5. 接好 Tang Nano 4K、HDMI 擷取器後，在 VS Code 按
   `Ctrl+Shift+B`。預設的 `run` 會重建目前 T3-A，並只寫入 SRAM。
6. Terminal 顯示 `PASS: Build/SRAM Run Task completed.` 後，再執行
   `Terminal > Run Task > monitor` 開啟 Windows Camera。

如果只是想最快確認板子，不想先等 Gowin 重新合成，執行
`run prebuilt (SRAM only)`，完成後再執行 `monitor`。它會使用本包內已
通過實板 smoke 的
`prebuilt\bit_nut.fs`。

## Windows 電腦需要什麼

### 要從 source 重建並寫進板子

- 64-bit Windows 10 或 Windows 11。
- Windows PowerShell 5.1（系統內建即可）。
- VS Code（要使用 Run Task 時需要）。
- Gowin Education IDE 與 Gowin Programmer。
- Gowin／FTDI JTAG driver。
- 一條真的能傳資料的 USB 線。
- Tang Nano 4K。
- 要看 HDMI 畫面時，另需 HDMI 擷取器與 Windows Camera。

本工作流直接使用已提交的 `.mem`，所以 FPGA 建置、SRAM 與 Flash 本身
不需要 Python、Node.js、Icarus、Verilator 或 SDL2。那些工具只在重新生成
圖片、Browser 測試或 RTL 虛擬板測試時才需要。

### 只寫入預建 `.fs`

只需要 Gowin Programmer、JTAG driver、板子與 USB 線，不需要 Gowin IDE
的合成功能，也不需要 Python／Node。

## Gowin 安裝路徑

腳本依下列順序尋找 `gw_sh.exe` 與 `programmer_cli.exe`：

1. `GOWIN_HOME` 環境變數或腳本參數。
2. 官方課程原本使用的
   `C:\Gowin\Gowin_V1.9.11.03_Education_x64`。
3. `C:\Gowin` 底下其他 `Gowin*` 資料夾。
4. 系統 `PATH`，只作最後 fallback。

若安裝在別處，可在 PowerShell 先設定本次終端：

```powershell
$env:GOWIN_HOME = "D:\Tools\Gowin_V1.9.11.03_Education_x64"
```

若要永久保存到自己的 Windows 帳號：

```powershell
[Environment]::SetEnvironmentVariable(
    "GOWIN_HOME",
    "D:\Tools\Gowin_V1.9.11.03_Education_x64",
    "User"
)
```

設定後請重開 VS Code，讓它讀到新的環境變數。

## VS Code 的 Run Task

用 VS Code 開啟「解壓後最外層、看得到 `.vscode` 和 `fpga` 的資料夾」。
不要只開 `fpga` 子資料夾。

按 `Ctrl+Shift+B` 會執行預設 task `run`：

```text
檢查三份 sprite ROM
  -> 建立 disposable Windows Gowin project
  -> 以 top + 三鍵 CST + SDC 合成與 P&R
  -> 檢查 Logic / CLS / BSRAM / timing reports
  -> 產生 build\gowin_bit_nut_windows\impl\pnr\bit_nut.fs
  -> programmer_cli --run 2 寫入 SRAM
```

`run` 不會打開或建置舊的 `hdmi_coin.gprj`，也不會使用舊 `src/`。
它只會使用目前 T3-A 的 `fpga/`。`monitor` 是另一個獨立 task；這和原本
在 VS Code 裡選 `Run Task -> run`、再選 `Run Task -> monitor` 的操作一致。

完整 task 清單：

| Task | 用途 | 是否改板子 |
|---|---|---|
| `run` | 從 source 重建並寫 SRAM | 是，只改揮發性 SRAM |
| `check Windows environment` | 檔案、checksum、Gowin 路徑檢查 | 否 |
| `build current T3-A` | 只做 Gowin build 與 timing gate | 否 |
| `run prebuilt (SRAM only)` | 用已驗證 `.fs` 快速寫 SRAM | 是，只改揮發性 SRAM |
| `flash current T3-A (PERSISTENT - confirmation required)` | 重建後寫 embedded Flash | 是，斷電後仍保留 |
| `monitor` | 只開 Windows Camera | 否 |
| `zip` | 在桌面建立新的 Windows 搬移 ZIP 與 SHA-256 | 否 |
| `png2mem`、`bitmap2mem` | 官方基底原本的素材轉換腳本 | 會改舊 `src/assets`，不是 T3-A sprite 流程 |

也可以不用 VS Code，直接雙擊：

- `CHECK_WINDOWS.cmd`：檢查環境。
- `RUN_WINDOWS.cmd`：重建並寫 SRAM。
- `RUN_WINDOWS.cmd -UsePrebuilt`：用預建 `.fs` 寫 SRAM。
- `FLASH_WINDOWS.cmd`：明確確認後才寫 Flash。

使用 `.cmd` 完成上傳後，可回 VS Code 執行 `monitor`，或直接開 Windows
Camera App。

## SRAM 與 Flash 是什麼

SRAM 是 FPGA 目前正在跑的暫存設定。`run` 固定使用 Gowin
`--run 2`：

- 寫入快；
- 適合測試；
- 拔電後會消失；
- 原本 Flash 裡的映像仍保留。

Flash 是板上的非揮發儲存。Flash task 固定使用 `--run 6`：

- 會 Erase、Program、Verify embedded Flash；
- 拔電重插仍會啟動這個遊戲；
- 執行前必須在 terminal 精確輸入 `FLASH T3-A`；
- 腳本還必須看到 `100%`、`Verify Success` 與 `Finished.` 才會回報成功。

一般測試先用 `run`。只有 SRAM 與 HDMI 都正常、而且你確定要讓板子永久
啟動這版時，才執行 Flash task。

## 三顆按鍵

| 板上按鍵 | 遊戲功能 |
|---|---|
| BTN1 | 左移 |
| BTN2 | 右移 |
| BTN3 | 開始／跳躍；落地按住連跳；空中放開再按一次二段跳 |
| BTN1 + BTN2 短按後放開 | 儲存未保存彼特幣 |
| BTN1 + BTN2 按住約 0.75 秒 | 暫停／繼續 |

## Camera 開了卻沒有畫面

`monitor` 只是請 Windows 開啟 Camera App，無法自動保證選到哪一台攝影機。
請依序檢查：

1. Tang Nano 4K 的 HDMI 線是否接到擷取器輸入。
2. 擷取器 USB 是否接到 Windows。
3. Camera 右上角切換攝影機，選到 `USB Video` 或擷取器名稱。
4. 等待數秒讓 640×480 訊號 lock。
5. `monitor` 不會替你檢查 `run` 是否成功；請先確認 run terminal 有綠色
   `PASS`。

## 常見錯誤

### `gw_sh.exe was not found`

Gowin IDE 沒裝好或路徑不同。設定 `GOWIN_HOME`，重開 VS Code，再執行
`check Windows environment`。

### `programmer_cli.exe was not found`

Gowin Programmer 未安裝、安裝路徑不對，或只裝了 IDE 的一部分。

### `The target device does not have device version`

這是部分 Gowin 版本在沒有明寫 device version 時顯示的提示，不等於找不到
板子。Tang Nano 4K 的完整 part 是 `GW1NSR-LV4CQN48PC6/I5`，device
version 應使用 `NA`。若後面仍出現
`current device: GW1NSR-4C GW1NSR-LV4CQN48PC6/I5` 且工作繼續執行，
它不是失敗。

本包目前的 build Tcl 已在 `create_project` 與 `set_device` 明寫
`-device_version NA`，並由 `check Windows environment` 確認所選 Gowin
安裝的 device database 確實含有這個 part。若工作真正停在
`RUN FAILED:`，請保留該行往上約 20 行；那才是要處理的實際錯誤。

### 找不到板子／cable

- 關閉已開著的 Gowin Programmer GUI，避免它占用 JTAG。
- 換一條可傳資料的 USB 線。
- 直接接電腦，不要先經過不穩定的 Hub。
- 確認 Gowin／FTDI driver 已安裝。
- 拔掉板子，等幾秒再插回。

### Build 找不到 `.mem`

不要只複製 `fpga/src`；應使用完整 ZIP。三份 ROM 必須在
`fpga\src\assets`，word 數分別為 8192、4096、4096。

### 不小心開了 `hdmi_coin.gprj`

它是官方原始基底的對照檔，完整保留供老師比較；它不是目前 T3-A。關閉它，
回到 VS Code 執行 task `run`。

## 原始 Windows 腳本放在哪裡

官方原本的 `.vscode`、`hdmi_coin.gprj` 與
`skills\run_all_patches.ps1` 已逐位元保存於：

```text
windows\original-baseline\
```

`windows\original-baseline\SHA256SUMS` 可以證明它們沒有被偷偷改寫。專案根
目錄現在使用的是 T3-A 可攜版腳本；原版 archive 只供追溯，不應拿來燒
BIT NUT RUSH。

## 驗證邊界

macOS 上可以用 PowerShell 做語法、路徑、Tcl plan、checksum 與 ZIP
解壓驗證，但不能冒充 Windows Gowin 已實跑。交付到 Windows 後，仍應完成：

1. `check Windows environment`。
2. `build current T3-A`。
3. `run prebuilt (SRAM only)` 或 `run`。
4. `monitor`。
5. 目視確認 640×480 TITLE 與 BTN1–BTN3。
6. 若真的要永久保存，再做 Flash 與拔電冷開機。

Windows 實跑結果應補記 `.fs` SHA-256、Gowin report、SRAM／Flash輸出與
實機畫面；不同作業系統重新建出的 `.fs` 不強迫與 macOS hash 完全相同，
但 source、top、profile 與 timing gate 必須相同。
