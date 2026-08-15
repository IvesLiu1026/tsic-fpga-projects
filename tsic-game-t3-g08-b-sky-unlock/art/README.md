# Art and RTL Preview

目前沒有收到 T3-G08-B 組員圖片素材。active FPGA renderer 仍使用自行實作的程序式
幾何圖形；Browser visual layer 已加入本專案生成的寫實戰機、彈藥、技能核心與高空背景。
這些 PNG／WebP 不在 `hdmi_coin.gprj` 中，所以不會改變目前 FPGA bitstream。

## 分層

```text
art/source/imagegen/       ImageGen 原始輸出；chroma source 與背景
art/generated/imagegen/    去背後的高解析 RGBA 中間產物
sim/assets/realistic/      Browser runtime 最佳化 PNG／WebP
art/rtl-preview/           Verilog frame dump 與 full-spec 虛擬板驗證畫面
```

完整生成模式、prompt、去背命令、尺寸與檔案對照見
[`IMAGEGEN_ASSETS.md`](IMAGEGEN_ASSETS.md)。

`rtl-preview/*.ppm` 可由 `scripts/render_rtl_frames.sh` 重生並被 `.gitignore` 忽略；
對應 PNG 保留作可快速目視的證據。

## 三個 deterministic 場景

| 檔案 | 場景 |
|---|---|
| `01_locked.png` | 武器未解鎖、pickup 與三架敵機 |
| `02_unlocked.png` | READY、玩家彈與敵彈 |
| `03_game_over.png` | HP 0 與 `OVER` overlay |
| `virtual-board-full-spec.png` | Verilator 執行 active-low 三鍵前端、game core 與完整 800×525 SVO timing 後的 Tang Nano 4K 風格操作畫面 |

## Browser 與 FPGA 的界線

- Browser 直接載入 `sim/assets/realistic/`，Canvas 可使用 RGBA、WebP、soft glow 與高解析縮放。
- active Verilog renderer 沒有載入這些檔案，仍維持 BSRAM 0 的程序式版本。
- 虛擬板的 PCB／按鍵外框由 SDL 畫出，但螢幕內 640×480 內容只接受 production RTL
  framebuffer，不混用 Browser 素材。
- 本次沒有執行 SRAM 或 Flash upload，也沒有把 Browser 畫面冒充成 RTL frame。
- 未來要上板時，必須另做 shared-palette atlas／ROM converter、同步 ROM latency pipeline、
  RTL frame、BSRAM、P&R、timing 與實體 HDMI 驗證。

## 未來把 sprites 放進 FPGA 的規則

1. 原圖與來源／授權放在 `art/source/` 並記錄。
2. pixel art 縮放用 nearest-neighbor。
3. 統一 frame size、frame order、palette 與 transparent index 0。
4. converter 必須 deterministic 並提供 `--check` 或 expected-output comparison。
5. runtime `.mem` 放 `src/assets/`，不要直接手改。
6. Verilog palette 與 converter palette 必須同步。
7. 同步 ROM 有一拍 latency；座標、hit、color、`de/hsync/vsync` 或 stream metadata
   必須一起 pipeline。
8. 改圖後重新跑 RTL frame、Gowin P&R、BSRAM、timing 與實體 HDMI。

官方 baseline 的 `png/`、`bitmap/` 與 `src/assets/` 只保留作 lineage 參考，未被 active
`hdmi_coin.gprj` 編譯。
