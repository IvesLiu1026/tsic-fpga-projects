# 世界 IC 盃 FPGA 架構

## 影像與 clock

```text
27 MHz board oscillator
  -> Gowin PLL 126 MHz -----------------> TMDS 5x serializer
  -> CLKDIV /5 = 25.2 MHz pixel clock
       -> 800x525 timing / 640x480 active
       -> 320x240 logical renderer, nearest-neighbor 2x
       -> 60 Hz game frame tick
```

設計不使用 framebuffer。球場、看台、記分板、掉落圖示、水面、球與 UI 都由座標和
少量狀態即時計算；BSRAM 只保存角色 atlas 和小型文字 ROM。五角色技能、11 技能輪盤、
ENERGY 與 COMBO 合併後的正式資源數字必須以最新 Gowin P&R report 為準，不沿用早期
build 數字。

## Input pipeline

```text
BTN1..BTN5 active-low pins
  -> independent 2-FF synchronizers
  -> shared debounce bank
  -> physical button layer
  -> selectable five-button / right-side three-button mapper
  -> LEFT / RIGHT / ACTION / KICK / MENU
  -> held levels + rising-edge pending events
```

五鍵模式維持 Pin 19/16/13/17/18 對應 LEFT/RIGHT/ACTION/KICK/MENU。三鍵模式只使用
Pin 13/17/18：前兩顆是 held LEFT/RIGHT，Pin 18 短按在放開時送 ACTION 與 KICK pulse，
長按累積 60 個 `frame_tick`（約 1 秒）送一次 MENU；長按放開會抑制短按。使用 6-bit
frame counter 而不是 25-bit pixel counter，可大幅降低 mapper 所需的 LUT／carry chain。FSM 只消費
當前 state 有效的 ACTION 或 KICK，因此同一個短按可安全做情境確認。

## Game FSM

```text
SELECT -> PLAY -> QUIZ -> KICK -> EFFECT -> PLAY
            |                              |
            +-------------> OVER <---------+
```

- `SELECT`：左右瀏覽五位角色，ACTION 確認。
- `PLAY`：60 秒接取、計分、文字支線、PK 效果與角色技能計時；ACTION 在技能 ready 時
  啟動所選角色技能。
- `QUIZ`：凍結世界、顯示定義與左右候選。
- `KICK`：播放所選角色 kick frame，球飛向所選答案。
- `EFFECT`：顯示正誤與正式效果名稱，建立下一段規則。
- `OVER`：結果、最高分與彩蛋完成狀態。

技能狀態由 `skill_cooldown[9:0]`、`skill_timer[9:0]`、`skill_flash[5:0]` 保存。啟動時
cooldown 設為 900 frame；品質把關為 480 frame，良率提升與創新突破為 360 frame，
提示為 60 frame。這三個 counter 只在 PLAY 遞減，所以 QUIZ、KICK、EFFECT 自然凍結。

## 角色 ACTION 技能與自動輪盤

兩套技能使用獨立狀態：

```text
ACTION event
  -> selected-player skill
  -> skill_timer / skill_cooldown / skill_flash

CHARGE pickup x5 ----------------------+
correct-PK reward_spin_pending --------+-> coinfall_skill_roulette
                                           -> 48 frame spin / 4 frame visual step
                                           -> active_skill / roulette_timer
```

`coinfall_skill_roulette` 只在 PLAY 接收 `frame_tick` 和每秒 tick，所以轉盤與有時限的輪盤技能在
QUIZ、KICK、EFFECT 中都會凍結。普通輪盤結算時清空 `skill_charge`；PK 免費輪盤以
`reward_spin_pending` / `reward_spin_inflight` 分辨，不消耗能量。輪盤與輪盤技能不互相覆蓋；
新要求保留到當前技能結束後自動啟動。

輪盤使用 32-bit LFSR；4-bit 結果 11..15 會被 rejection sampling，而不是對 11 取餘數，避免
0..4 被額外偏好。技能編號與秒數為：MAGNET 15、DOUBLE 8、SPEED 12、GUARD 12、
SHIELD 6、STAR RAIN 6、GAMBLER 10、PORTAL 10、SLOW FALL 8、TRAMPOLINE 10、
LIGHTNING 0（即時）。

## COMBO 與 score serialization

`combo_count` 保留總連段、`combo_progress` 保留下一個十次里程碑進度、`combo_bonus` 編碼
none/10/20/50%。里程碑當下的正分仍使用舊 bonus，然後重抽；新 bonus 從下一個
正分起生效。`with_combo_bonus` 以小型 table/shift 計算並向上進位，不合成通用除法器。

計分不在同一個 always branch 內同時寫多次。碰撞或 Lightning 先建立：

```text
score_op_pending
score_op_add
score_op_amount
score_op_quiz_eligible
score_op_lightning
```

下一個 pixel clock 才序列寫入 score 並檢查 PK 門檻。Lightning 以 `effect_sweep_mode=3` 逐 slot 收集正分物；
其 combo bonus 與角色創新狀態在開始 sweep 時鎖存，各 slot 操作不會因途中升到十次里程碑而
改變原本這次閃電的加成。若總分跨過 PK，`lightning_quiz_pending` 等 sweep 完成才清物並進題目。

## Frame scheduling

大量工作不在同一個 60 Hz edge 串接完成：

```text
frame tick
  -> input/FSM/timer/player/roulette/combo snapshot update
next pixel clocks
  -> one drop slot per clock
       -> movement
       -> collision
       -> selected-player skill transform / roulette interaction
       -> one-bounce state
       -> queue score or apply time/letter/water/charge result
  -> optional spawn into first free slot
  -> serialized score write / PK threshold check
```

這個排程讓八個物件共用比較器，避免「八組碰撞 + effect + score + BCD + font ROM」成為
一條長 combinational path。分數送入 sequential BCD snapshot，再交給 renderer。

## Drop representation

每個 slot 保存：

```text
valid          1 bit
x              9 bits
y              8 bits
type           4 bits
letter index   3 bits
bounce state   small per-slot state
```

類型涵蓋 `+1/+3/+5/-3/-5/TIME/LETTER/SPONGE/RED_CARD/CHARGE`。紅牌效果會 remap 現有
slot，spawn 端也在作用期間直接產生紅牌。門框效應的免罰／反彈標記屬於各 slot，
因此同一顆只能免除第一次碰撞。

逐 slot scan 也鎖存本 frame 的技能狀態：品質把關的 collision branch 位於門框 branch
之前；良率提升只在 normal spawn 後把 `-3/-5` 改為 `+1`，紅牌 remap 仍先執行；創新
突破在寫入 score 前把正分增量乘二。GAMBLER 只改寫正常流程中的 `+1`，良率提升不覆蓋
GAMBLER 所決定的 `-5`。系統整合沿用既有 clear-bad sweep，不另外複製八組比較器。

碰撞優先度是：

```text
QUALITY GUARD
  -> GOAL FRAME first bounce
  -> roulette SHIELD
  -> roulette GUARD
  -> normal penalty (DOUBLE SCORE may double it)
```

QUALITY GUARD 在接觸成立前移除壞物，不中斷 combo。GOAL FRAME 的第一次反彈也不結算
接觸。SHIELD 與 GUARD 都會先處理分數、再清空 combo；SHIELD 用負面的絕對面值及當前
combo bonus 轉成正分。正分計算順序則為 role INNOVATION ×2、roulette DOUBLE ×2，最後套
combo 百分比。

## PK 與效果

`next_quiz_score` 以 10 分遞增。判定使用 `score >= next_quiz_score`，所以一次得到
3 或 5 分跨過門檻仍會觸發；進入 PK 後先增加下一門檻，避免扣分再加分造成重複。

題目 index 同時決定 IC 定義；左右正解由題號交錯。答對效果按四種循環，答錯效果
按兩種交替，讓 browser 與 RTL test 都能重現完整序列。答對時並行設定
`reward_spin_pending`，回 PLAY 且輪盤空閒後自動開啟免費抽選。`quiz_ready` 在進入 QUIZ 後先吃掉
一個 frame 的跨狀態 pending edge，避免造成剛進題目就自動選答／射門。

## Renderer pipeline

Renderer 維持三段：

1. logical coordinate、程序式場景、ROM address 與文字 request。
2. 註冊場景、同步讀取角色／字型 ROM。
3. alpha／palette 合成後輸出 RGB888。

選角頁會顯示角色技能；PLAY HUD 顯示角色技能名稱、`READY/ACTIVE/CD` 與冷卻進度條，
`skill_flash` 在啟動時提供短暫色彩提示。另一個 HUD 顯示 0..5 ENERGY、輪盤候選／目前技能、
剩餘秒數、COMBO count、十次進度與 +10/+20/+50% bonus。`roulette_flash` 與 `combo_flash`
分別標示抽選結束和里程碑／中斷。

角色 atlas 是 `5 players x 2 poses x 32 x 32 x 4bpp`。透明 index 為 0；所有人
共用一組固定色盤。Browser 的 1448x1086 球場不進 FPGA，FPGA 使用程序式近似場景。

## 驗證 gate

```bash
make test       # input, timing, BCD, gameplay/effects, ROM, full core, browser
make rtl-play   # Verilator runs the real state and renderer
make build      # official Gowin synth/P&R/bitstream; hard gate is 25.2 MHz
make build-3btn # same design with top_3btn and right-side three-button mapper
make report     # parse latest five-button report
make report-3btn # parse latest three-button report
make perf       # additionally test the optional 30 MHz stretch target
```

最終可跑條件：BSRAM 不超過 10、沒有 unplaced cell、setup/hold violated endpoints 都是
0、pixel Fmax 至少 25.2 MHz。`.fs` 產生但 timing fail 不算通過。

`make test` 已納入 `skill_roulette_tb`、`skill_combo_tb` 和 `bin2bcd_seq_tb`，除了五角色技能與
PK／hazard，還覆蓋 ENERGY x5、48-frame 輪盤、11 技能 hook、PK 免費排隊、COMBO 里程碑、中斷
規則與合併加成順序。

Windows 原生流程由 `run-tests.ps1` 重做 Icarus／Browser gate，`build-fpga.ps1` 依
`-ThreeButton` 選擇 `top` 或 `top_3btn`，`upload-sram.ps1` 固定 SRAM-only；擷取器使用
FFmpeg DirectShow，而不是 macOS AVFoundation。

`fpga/platform/` 是這兩套 build/test 的專案內 RTL 依賴，含 common、HDMI/TMDS 與 Gowin PLL/CLKDIV。
「自含」指不依賴其他遊戲 repository 的 RTL；Node/Python/Icarus/Verilator/SDL2、FFmpeg 與官方
Gowin EDA/Programmer 仍是各平台必須安裝的外部工具。

任何過去的 P&R 數據都只是歷史基準。五角色技能 + 11 技能輪盤 + COMBO 合併版的數字必須
從最新的五鍵與三鍵正式 P&R report 重新擷取；本文件不以舊數字代表合併版已通過。
