# TSIC FPGA Projects

這是一個經過整理的 TSIC 2026 FPGA 遊戲與硬體實驗作品集。專案以 Tang Nano 4K 為主要目標，內容包含 Verilog RTL、deterministic simulation、Browser mirror、可重現的圖片轉換流程，以及 Gowin implementation 驗證紀錄。

[English](README.md)

Repo 同時包含 Ives 的個人延伸作品與學員／小組專題。組員作品已取得公開同意，並保留專題 ID、官方基底、組員需求、實作界線和實際驗證狀態；不會把所有作品寫成單一個人的原創。

## 取得 Repo

會使用 Git：

```bash
git clone https://github.com/IvesLiu1026/tsic-fpga-projects.git
cd tsic-fpga-projects
```

不會使用 Git：在 GitHub 頁面點 **Code → Download ZIP**，解壓縮後用 VS Code 開啟資料夾即可。

## 建立開發環境

Windows 與 macOS 的一鍵環境請使用 [TSIC FPGA Devkit](https://github.com/IvesLiu1026/tsic-fpga-devkit)。它會安裝並檢查 Gowin、Icarus Verilog、OSS CAD Suite、VS Code、playV 與 waveform viewer。

每個專案自己的 README 都有正確的執行入口，例如：

```bash
cd tsic-game-coinfall
./run-sim.sh
```

有原生 RTL 虛擬板的專案會使用 `make rtl-play` 或 `./run-rtl-play.sh`。Windows-first 專案保留原本的 `.cmd`、PowerShell、Gowin 與 VS Code task workflow。每一個專案的指令和目前狀態整理在 [PROJECTS.md](PROJECTS.md)。

## 作品集

### 個人延伸作品

| 專案 | 內容 |
|---|---|
| [Coinfall / Neon Downpour](tsic-game-coinfall/) | 雨夜落幣、跑跳滑行、技能、獎勵與懲罰 |
| [PET RUN / Moonlit Market Dash](tsic-game-pet-runner/) | 十組手工高難度二段跳與滑行路線 |
| [RUNEWAY / Echo Vault](tsic-game-temple-runner/) | 三跑道 2.5D runner 與共用深度投影器 |
| [Tetris / Stackstorm](tsic-game-tetris/) | 7-bag、Hold、ghost、Marathon 與 Blitz |
| [Pet Protocol: Neon Arcade](tsic-proj2-pet-protocol/) | 四關五鍵街機，包含 Counter、Pulse 與 FEVER |

### 學員與小組專題

| 專題 ID | 專案 | 公開狀態 |
|---|---|---|
| `T1-G08-A` | [Coin Rush](tsic-game-t1a-coin-rush/) | 已記錄 ready release |
| `T1-G08-B` | [World IC Cup](tsic-game-world-ic-cup/) | 合併後的功能版本仍需重新跑正式 implementation 驗證 |
| `T3-G01-A` | [BIT NUT RUSH](tsic-game-t3-g01-a-bit-nut-rush/) | 已有 implementation 證據；實體按鍵與 cold boot 尚待驗證 |
| `T3-G08-B` | [SKY UNLOCK](tsic-game-t3-g08-b-sky-unlock/) | Simulation 與 P&R 通過；實體板待驗 |
| `T4-A` | [SPIDER SURVIVAL](tsic-game-t4-a-spider-survival/) | 組別待補；P&R hard-pass draft；實體板待驗 |
| `T4-GXX-B` | [DINO GAME](tsic-game-t4-b-dino-game/) | 組別待補；P&R safety-pass draft；實體板待驗 |

### 歷史概念

- [LAST SIGNAL](tsic-game-t4-a-last-signal/) 的技術驗證已完成，但實際試玩後認為操作過難，因此停止作為現行方向。
- [TRI-GUARD](tsic-game-t4-a-concept-02/) 已被後續企劃取代，沒有 RTL、模擬器或 bitstream 完成聲明。

## 公開 Repo 的界線

這份公開快照包含 source、tests、runtime assets、文件與可重現的 converter。它刻意排除課程管理資料、評分內容、私人工作紀錄、原始 submission archive、generated build 目錄、release ZIP 與 bitstream。各專案的驗證文件仍保留日期、hash、資源使用量和未完成的實體硬體 gate。

Project 2 的共同官方基底是 [`czl0706/tsic-proj2-coin`](https://github.com/czl0706/tsic-proj2-coin) commit `432e9ace9683961aff70fc0005bb98091c9a4419`，除非專案文件另有說明。作者與素材來源請看 [ATTRIBUTION.md](ATTRIBUTION.md)；重用程式或圖片前請先看 [LICENSE.md](LICENSE.md)。

## 貢獻方式

請保留專案 lineage 並誠實標示驗證結果。沒有可追溯證據時，不要把 `draft` 或 `board-pending` 改成 `ready`，也不要加入 build 產物或未整理的原始繳交。完整規則在 [CONTRIBUTING.md](CONTRIBUTING.md)。
