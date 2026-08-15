# T1-A Integration Notes

## 整合來源

- 乾淨基線：`tsic-proj2-coin-original`，commit `432e9ac`。
- 組員交付：工作區根目錄的 `T1-A.zip`。
- 保留的組員內容：星星原圖、atlas slot 7、90 秒方向、`8 -> 12` 跑速與 8 秒持續時間。
- `tsic-proj2-coin-original` 和 `upstream-tsic-proj2-coin` 實際上是同一 commit、追蹤內容完全相同，不需要彼此合併。
- `tsic-game-coinfall` 是另一個獨立重製遊戲，規則與企劃不同，沒有冒充成這份 T1-A 整合版。

## 組員版找到並修正的問題

1. `spawn_queue` 會生成 type 7 星星，但 `spawn_postprocess` 又把 type 7 改成 type 5，導致 `game_ctrl` 永遠收不到真正的星星碰撞。
2. 星星剛好在每秒 tick 被拾取時，兩個 nonblocking assignments 會競爭；舊值 0 可能被減成 255，讓無敵時間異常延長。
3. 舊碰撞程式在掃描陣列後才用共用 `hit_obj_type` 判斷，型別和命中的 index 可能不同步。
4. 原版技能只有充能、換 sprite 和倒數，沒有真正加速或無敵效果。
5. 原版只有 -3 / -5 分物件，沒有炸彈傷害、HP 或水平障礙。
6. README 寫 60 秒／16 物件／錯誤 start pin；實際 core 使用 8 slots，CST 的 start 是 pin 15。
7. 原版未註冊的 BCD 路徑造成 25.2 MHz setup timing failure。
8. 原 Mac Gowin 建置在 internal process directory 找不到相對 `.mem`，仍可能回傳 exit 0 並產生不含素材的無效結果。

## 最終取捨

- 為了可玩性採用 3 HP，而不是第一次碰炸彈立即結束。
- type 3 / 4 重用既有 atlas slots，但 FPGA 畫面以 procedural bomb 覆蓋，避免再增加 BSRAM。
- 左右障礙使用一份獨立 `x + direction` 狀態，不替每個落物增加水平速度欄位。
- 星星拾取在同一 frame 立刻保護玩家；即使當下也和障礙重疊，不會先扣血。
- 原案的第二套技能角色 ROM 在此器件需要 2 個 BSRAM，超過剩餘容量且會被 Gowin sweep；硬體版改為共用正常角色 ROM 並程序式金色閃爍，browser 版仍使用完整技能 Sprite Sheet。最終 BSRAM 為 8 / 10。
- 結算依原因顯示 `TIME UP` 或 `GAME OVER`，並顯示 `REST THEN START`。

## 最終驗證

- RTL：`game_ctrl_tb` 35 項檢查通過；`spawn_queue_tb` 512 筆抽樣通過。
- Browser model：7 項 smoke test 通過，並完成桌面與 390 px 寬手機版實際操作檢查。
- Gowin：成功產生 `t1a_coin_rush.fs`；pixel Fmax 30.859 MHz（需求 25.200 MHz），setup / hold violation 皆為 0。
- HDMI：serializer reset 改在 126 MHz fast-clock domain 同步釋放，消除三條 OSER10 recovery violation。
- 實體板：正式 `.fs` 已於 2026-07-17 以官方 Programmer 的 SRAM mode 2 寫入，USB HDMI 成功取得 640×480 結算畫面；未改寫永久 Flash。
