# Tang Nano 4K 五鍵控制器接線規格

| 欄位 | 內容 |
|---|---|
| Spec ID | `TSIC-HW-TN4K-5BTN` |
| Revision | `1.0` |
| 日期 | `2026-07-14` |
| FPGA 板 | Sipeed Tang Nano 4K |
| FPGA | Gowin `GW1NSR-4C`, package `GW1NSR-LV4CQN48PC6/I5` |
| 用途 | TSIC Pet、Tetris、Temple Runner 與後續五鍵遊戲 |
| 實機狀態 | `BTN1` 至 `BTN5` 已於 2026-07-14 逐鍵驗證通過 |

這份文件是目前五顆外接按鈕的硬體 source of truth。遊戲可以自行決定每顆
按鈕的功能，但不得自行猜測麵包板欄位或沿用舊專案的 Pin 配置。

## 1. 適用的實體方向

本規格以目前實際接法為準：

- Tang Nano 4K 橫放在麵包板上。
- USB-C 在左邊，HDMI 在右邊。
- 板子下側排針的 FPGA Pin 15 對齊麵包板欄位 9。
- 五顆按鈕在玩家面前由左到右命名為 `BTN1` 至 `BTN5`。
- 實體配置是左側兩顆、右側三顆；按鈕之間的距離不影響編號。

麵包板印刷的 `18`、`19` 等數字只是麵包板欄位，不是 FPGA Physical Pin。
只要開發板在麵包板上移動一格，所有麵包板欄位都會改變；FPGA Pin 才是
RTL/CST 必須遵守的固定識別。

## 2. 正式五鍵對照表

按鈕編號永遠依照玩家看到的實體位置由左到右排列。因為跳線有交叉，板端
欄位本來就不會依序遞增。

| 實體按鈕 | 位置 | 板端麵包板欄位 | FPGA Physical Pin | Gowin Bank Pin | VCCIO | Raw 邏輯 |
|---|---|---:|---:|---|---:|---|
| `BTN1` | 左側第 1 顆／最左 | 22 | 19 | `IOB13B` | 1.8 V | active-low |
| `BTN2` | 左側第 2 顆 | 18 | 16 | `IOB6A` | 1.8 V | active-low |
| `BTN3` | 右側第 1 顆 | 19 | 13 | `IOB4A` | 1.8 V | active-low |
| `BTN4` | 右側第 2 顆 | 20 | 17 | `IOB6B` | 1.8 V | active-low |
| `BTN5` | 右側第 3 顆／最右 | 21 | 18 | `IOB13A` | 1.8 V | active-low |

最短版對照：

```text
玩家看到的順序： BTN1  BTN2  BTN3  BTN4  BTN5
麵包板欄位：       22    18    19    20    21
FPGA Pin：         19    16    13    17    18
```

## 3. 板端欄位換算

目前開發板位置下，相關排針的完整換算如下：

| 麵包板欄位 | FPGA Physical Pin | 本規格用途 |
|---:|---:|---|
| 17 | 9 | 禁用；`FLASH_HOLD/DONE` 共用腳位 |
| 18 | 16 | `BTN2` |
| 19 | 13 | `BTN3` |
| 20 | 17 | `BTN4` |
| 21 | 18 | `BTN5` |
| 22 | 19 | `BTN1` |
| 23 | 20 | 未使用、可保留擴充 |
| 24 | 21 | 未使用、可保留擴充 |

不得將麵包板欄位 17 當成 FPGA Pin 17。目前欄位 17 實際連到 FPGA Pin 9，
該網路與外部 Flash 的 `HOLD`／FPGA `DONE` 功能相關，不得作為遊戲按鈕。

## 4. 電氣規格

每顆按鈕必須只在按下時把對應 FPGA input 接到 GND：

```text
FPGA input ---- tactile switch ---- GND
     |
     +---- internal pull-up to Bank 3 VCCIO (1.8 V)
```

| 狀態 | FPGA raw input | 遊戲內 pressed 訊號 |
|---|---:|---:|
| 放開 | `1` | `0` |
| 按下 | `0` | `1` |

必要規則：

- 五個 inputs 都屬於 Bank 3，CST 必須設定 `BANK_VCCIO=1.8` 與內部 pull-up。
- 按鈕另一端只接共同 GND，不接紅色 `+` rail。
- 不得把 5 V、3.3 V 或外部電源直接送進這五個 inputs。
- 移動跳線前先拔除 USB-C 電源。
- 麵包板電源軌可能在中央斷開；共同 GND rail 必須確實連回 Tang Nano GND。
- 內部 pull-up 已足夠目前短跳線使用，不需要另接外部上拉電阻。

一般四腳 tactile switch 的同一側兩腳在內部永久相通，按下時才會把左右兩側
接通。只插兩腳可以使用，但兩腳必須各自來自不同 contact group；未按時應為
開路，按下時才接近 0 ohm。若不確定方向，讓按鈕跨過麵包板中央溝槽，或在
斷電時使用電表 continuity mode 確認。

## 5. Gowin CST 標準

跨遊戲的 canonical port 名稱為 `btn_1` 至 `btn_5`，對應實體由左到右。
可直接參考 `tools/tang-nano-4k-five-button.cst`：

```tcl
IO_LOC "btn_1" 19;
IO_PORT "btn_1" PULL_MODE=UP BANK_VCCIO=1.8;
IO_LOC "btn_2" 16;
IO_PORT "btn_2" PULL_MODE=UP BANK_VCCIO=1.8;
IO_LOC "btn_3" 13;
IO_PORT "btn_3" PULL_MODE=UP BANK_VCCIO=1.8;
IO_LOC "btn_4" 17;
IO_PORT "btn_4" PULL_MODE=UP BANK_VCCIO=1.8;
IO_LOC "btn_5" 18;
IO_PORT "btn_5" PULL_MODE=UP BANK_VCCIO=1.8;
```

若遊戲 top module 使用 `btn_left`、`btn_jump` 等語意名稱，可以更名 CST signal，
但 Physical Pin 與實體順序仍必須依照本規格。例如把 `BTN1` 定義為 LEFT：

```tcl
IO_LOC "btn_left" 19;
IO_PORT "btn_left" PULL_MODE=UP BANK_VCCIO=1.8;
```

Tang Nano 4K 板載按鈕可另外使用：

| 功能 | FPGA Pin | 備註 |
|---|---:|---|
| `resetn` / `USR_KEY_1` | 14 | 建議保留為系統 reset |
| `USR_KEY_2` | 15 | 板載按鈕；不屬於五顆外接按鈕 |

新遊戲不得把 Pin 15 說成五鍵控制器中的其中一顆。它是開發板上的獨立按鈕。

## 6. RTL 輸入合約

CST input 是非同步且 active-low。每個遊戲必須先做 2-FF synchronization，
再 debounce，最後才交給遊戲狀態機。禁止直接用 raw pin 驅動遊戲狀態。

建議命名：

```verilog
input  wire btn_1;          // raw: released=1, pressed=0
wire        btn_1_sync;     // synchronized raw level
wire        btn_1_pressed;  // debounced: released=0, pressed=1

ff_sync u_btn_1_sync (
    .clk(clk_pixel),
    .resetn(resetn_pixel),
    .in(btn_1),
    .out(btn_1_sync)
);

debounce u_btn_1_debounce (
    .clk(clk_pixel),
    .resetn(resetn_pixel),
    .in(btn_1_sync),
    .out(btn_1_pressed)
);
```

目前 Pet diagnostic 在 25.2 MHz 使用 `DEBOUNCE_CYCLES=200000`，約 7.94 ms。
新遊戲可使用約 4-8 ms，但五顆鍵應採用相同 debounce 參數。需要單次觸發的
動作應在 debounced level 後另做 rising-edge detection；需要長按連發的動作則
保留 level，再由遊戲 input mapper 實作 repeat rate。

Pet Arcade A4 為節省 Tang Nano 4K 邏輯，六個輸入共用 `debounce_bank`：
`SAMPLE_CYCLES=50000`，同一狀態連續取樣兩次才採用。在 25.2 MHz 下每次取樣
約 1.98 ms，實際穩定確認約 2-4 ms；六個 input 在進入共享 bank 前仍各自有
2-FF synchronizer。

## 7. 遊戲功能配置

硬體規格只固定 `BTN1..BTN5`，不固定遊戲功能。建議所有遊戲先保留 neutral
physical button layer，再在 input mapper 內指定語意。

| 實體鍵 | Pet 建議 | Tetris 建議 | Runner 建議 |
|---|---|---|---|
| `BTN1` | LEFT | LEFT | LEFT |
| `BTN2` | RIGHT | RIGHT | RIGHT |
| `BTN3` | JUMP | SOFT DROP | JUMP |
| `BTN4` | SHOOT / ACTION | ROTATE | SLIDE |
| `BTN5` | SKILL / MENU | HOLD | SKILL |

這張表是軟體 profile，不是電氣接線要求。更換遊戲功能不需要修改本規格版本；
只要 Physical Pin 或接線位置改變，才必須更新本文件 revision。

Pet Arcade A4 已採用上述 Pet profile，另以板載 pin 15 作 `START/HOME`、pin 14
作 reset。外接 `BTN1..BTN5` 不會與板載 START 合併，也沒有任何雙鍵 chord。

## 8. 五鍵診斷程式

目前 canonical diagnostic 位於：

```text
tsic-proj2-pet-protocol/tools/button-check/
tsic-proj2-pet-protocol/build-button-check.sh
```

建置：

```sh
cd /path/to/tsic-fpga-projects/tsic-proj2-pet-protocol
./build-button-check.sh
```

bitstream：

```text
build/button_check/impl/pnr/button_check.fs
```

檢測畫面由左到右應顯示：

```text
Slot:       1   2   3   4   5
FPGA Pin:  19  16  13  17  18
```

- 按住：對應格變黃色。
- 放開：測過的格保持綠色。
- 五顆都曾成功按下：外框變綠色。
- 板載 Pin 14 可清除測試紀錄／reset。

2026-07-14 的已知建置結果：

| 項目 | 結果 |
|---|---|
| Pin assignment | `19, 16, 13, 17, 18`，全部 Bank 3 / LVCMOS18 / pull-up |
| Logic | 1173 / 4608，26% |
| CLS | 920 / 2304，40% |
| JTAG IDCODE | `0x100981b` |
| SRAM upload | 成功，CRC Success |
| 五鍵 continuity | `BTN1 / BTN2 / BTN3 / BTN4 / BTN5` 全部通過 |
| SHA-256 | `fabb67f69b35c12b253bc26dc763607e9ecfdac6bd2e7f0abdb2022e65d88357` |

此處的 SRAM bitstream 在斷電後會消失；它不會改寫板上 Flash。

## 9. 跨遊戲整合檢查表

把任一遊戲交給這組五鍵控制器前，逐項確認：

- [ ] top module 有五個獨立 raw button inputs。
- [ ] CST 的實體順序是 `19, 16, 13, 17, 18`。
- [ ] inputs 設為 Bank 3、1.8 V、pull-up。
- [ ] raw inputs 以 active-low 解讀。
- [ ] 每顆 input 都經過 synchronizer 與 debounce。
- [ ] Pin 14 reset 與五顆 gameplay buttons 分開。
- [ ] 沒有把 Pin 15 板載鍵誤認成外接五鍵之一。
- [ ] 沒有使用 Pin 9 / `FLASH_HOLD/DONE`。
- [ ] 遊戲功能對照寫在該遊戲的 README 或 input mapper。
- [ ] 上板前先跑五鍵 diagnostic，五格皆可變綠。
- [ ] 多個 Codex task 共用板子時，燒錄前取得 `/tmp/tsic2026-board.lock`。

舊專案即使已經有 `btn_left`、`btn_right` 等 inputs，也不代表它符合本規格。
移植時必須實際檢查該專案 `.cst`，不可只看 Verilog signal 名稱。

## 10. 版本變更規則

以下變更需要升級本規格 revision：

- 任一按鈕改接到不同 FPGA Physical Pin。
- Tang Nano 在麵包板上的位置或方向改變，導致欄位換算不同。
- button-to-GND 改成不同電氣拓撲。
- 新增第六顆按鈕或外接控制器。

以下變更不需要修改硬體 revision：

- 遊戲內按鍵功能更換。
- browser simulator 的鍵盤 mapping 更換。
- debounce 時間在合理範圍內調整。
- UI、技能或遊戲規則變更。
