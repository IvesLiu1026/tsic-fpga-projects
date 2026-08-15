# BIT NUT RUSH Art Pipeline

## 主視覺方向

主題是「數位森林裡的高風險彼特幣跑酷」，不是既有商業遊戲換皮。

- **角色：** 栗棕色松鼠、奶油色肚皮、大尾巴、青色短圍巾；輪廓在 32×32
  仍能辨識。
- **世界：** 夜色樹冠、發光電路藤蔓、樹洞與像素資料流；危險區以紅紫故障
  裂縫呈現。
- **正向物品：** 金黃彼特幣、青色技能核心、薄荷色回復。
- **危險物：** 深紅、洋紅、尖角與破碎輪廓，不和金幣共用剪影。
- **構圖：** 4:3 title key art，松鼠位於畫面偏下中央躍起，金幣弧線帶出跑酷
  方向，上方保留標題空間；圖片本身不生成文字，標題由 Browser HTML 或 FPGA
  message ROM 疊上。

### Production 16-color palette

| Index | Hex | 用途 |
|---:|---|---|
| 0 | `#0B1026` | 夜色最深 |
| 1 | `#231942` | 紫黑陰影 |
| 2 | `#263B66` | 遠景藍 |
| 3 | `#2DD4BF` | 技能青 |
| 4 | `#8FFFD3` | 回復／高光 |
| 5 | `#F9C74F` | 彼特幣金 |
| 6 | `#F9844A` | 松鼠暖橘 |
| 7 | `#E63946` | 危險紅 |
| 8 | `#FFF1C1` | 奶油高光 |
| 9 | `#7A4930` | 毛色棕 |
| 10 | `#3A241A` | 深棕輪廓 |
| 11 | `#6B7A99` | 金屬灰藍 |
| 12 | `#FFFFFF` | UI 白 |
| 13 | `#B83BFF` | glitch 洋紅 |
| 14 | `#70C65A` | 森林綠 |
| 15 | `#182C42` | 額外深藍 |

這張表已落在 `fpga/src/video/bit_nut_palette.v`。同一個數值 0 在兩層有不同
責任：程序式場景中的 0 會由 palette 顯示為夜色 `#0B1026`；sprite ROM 的
index 0 則先由 `bit_nut_sprite_overlay.v` 解讀為透明，不會送去覆蓋背景。
sprite 的 1..15 才會查同一張 RGB table。這個規則讓背景和三個 atlas 共用
4-bit bus，又不需要額外 alpha ROM。

## v1 像素主視覺生成 prompt

執行模式：built-in image generation。用途分類：`stylized-concept`。

```text
Use case: stylized-concept
Asset type: 4:3 title-screen key art and visual-direction reference for an original FPGA pixel-art game
Primary request: create an original pixel-art key visual for “BIT NUT RUSH”, a squirrel running through a digital forest to collect risky golden coins
Scene/backdrop: nocturnal treetop path with layered forest silhouettes, glowing circuit-like vines, a hollow-tree checkpoint, and a small red-purple glitch storm in the far background
Subject: one original chestnut squirrel with a cream belly, oversized expressive tail, and short cyan scarf, captured mid-jump toward a curved trail of golden B-mark coins; one cyan shield pickup and one red hazard are visible
Style/medium: polished 16-bit arcade pixel art, crisp clusters, strong readable silhouettes, limited cohesive palette, no smooth 3D rendering
Composition/framing: exact 4:3 landscape composition; squirrel near the lower center; clear motion from one side to the other; generous calm negative space across the upper quarter for a title overlay
Lighting/mood: adventurous moonlit atmosphere, warm gold versus cool teal, exciting rather than threatening
Color palette: deep navy and purple forest, chestnut and cream character, gold coins, cyan skills, red-magenta danger
Constraints: original character and world; visually readable at 640x480; no existing game characters or logos; no text; no watermark; no UI; no photorealism
Avoid: Cookie Run characters, generic cryptocurrency trading screens, dense tiny detail, fake transparency, blurry painterly edges
```

## v2 寫實松鼠與比特幣生成 prompt

執行模式：built-in image generation。用途分類：`style-transfer`。v1 只提供
構圖與氣氛參考，生成時明確要求重新建立毛髮、解剖、金屬材質和光線：

```text
Primary request: create a substantially more realistic, cinematic version of
the squirrel and Bitcoin coins while preserving the readable game-action
composition.
Subject: one anatomically believable red squirrel, detailed individual fur
strands, natural face and paws, large backlit tail; physical gold Bitcoin
coins with ridged edges, centered embossed Bitcoin symbols, consistent
perspective and believable reflections.
Style: premium semi-photorealistic cinematic game concept art, realistic
materials and lighting, still family-friendly; not pixel art and not a pasted
photo collage.
Lighting: cool moonlit rim light plus warm gold bounce from the coins.
Avoid: cartoon or plush-toy proportions, extra limbs or tails, human hands,
duplicated squirrel, warped coins, random letters, illegible symbols, text and
watermarks.
```

可直接重用的完整 prompt、輸入圖角色、檔案 hash 與目視檢查在
[`source/bit-nut-rush-key-art-v2-realistic.md`](source/bit-nut-rush-key-art-v2-realistic.md)。

## v3 production 素材：結構化最終 prompt 摘要

執行模式全部是 **built-in image generation**；沒有呼叫或宣稱外部圖片 API。
下列是這一輪實際意圖的結構化摘要，不冒充逐字 API log。松鼠 source 使用
亮綠 chroma；物件與障礙 source 使用亮洋紅 chroma，避免棕色毛髮和多數道具
顏色被誤刪。背景不需要 alpha。

### A. 八姿勢寫實松鼠

```text
Asset: one 4×2 sheet, exactly 8 isolated full-body frames
Subject: the same original believable red squirrel, warm chestnut fur,
         cream belly, large natural tail and short cyan scarf
Frames: alert idle; run contact; run pass; run airborne; jump rise;
        curled double jump; fall; hurt
Consistency: locked camera, anatomy, scale, lighting and facing direction
Style: realistic/semi-photoreal game sprite source, crisp readable silhouette
Background: flat bright green chroma only
Constraints: no cast shadow, floor, overlap, labels, grid, text or watermark
```

### B. 16 格寫實物件

```text
Asset: one 4×4 sheet, exactly 16 isolated cells
Style: polished realistic game props, consistent camera/material/lighting
Rows:
  coin, gold coin, shield, flight
  magnet, heal, clone, ghost
  double, plus, minus, mirror
  invert, mine, stump, laser gate
Background: flat bright magenta chroma only
Constraints: centered readable silhouette, no floor/shadow/label/grid/text
```

Production gameplay 使用前 13 個 item cells；最後三個 item ROM slots 保留為
透明，因 mine/stump/gate 另由較大的障礙 atlas 提供。這樣 item type ID
0..12 可以直接當 frame number，不需要動態 lookup table。

### C. 四格寫實障礙

```text
Asset: one 4×1 sheet, exactly 4 isolated full-body obstacles
Frames: spiked mine; low electric hurdle; tall broken stump; laser gate
Style: realistic polished game prop, strong hazard silhouette, shared light
Background: flat bright magenta chroma only
Constraints: fully visible, separated, no floor/shadow/label/grid/text
```

### D. 寫實玩法背景

```text
Asset: empty 16:9 gameplay background
Scene: midnight cyber forest; volcano on the left; moon on the right;
       one continuous moss-and-circuit branch platform
Composition: clear central play space and readable foreground surface
Constraints: no squirrel, coin, pickup, obstacle, UI, title, text or watermark
```

這張背景供 Browser 保存細節。FPGA 使用同色彩方向的程序式森林與道路，
因 Tang Nano 4K 不適合存一張 framebuffer。

## 標準分層與轉換

```text
art/source/       不覆寫的 image-generation/chroma 原圖與 prompt 紀錄
art/generated/    去背 RGBA、normalized atlas、preview、metadata
sim/assets/       Browser runtime PNG
fpga/tools/       deterministic image → shared-palette converter
fpga/src/assets/  production 4-bpp `.mem`
art/rtl-preview/  真正 RTL frame PNG／PPM
```

去背使用 imagegen skill 附帶的官方 `remove_chroma_key.py`，每張都保留
input 與 output，並使用 `--edge-contract 1` 收掉 key 色外緣。松鼠從亮綠幕
去背；物件與障礙從亮洋紅幕去背。這一步保留高解析 RGBA；沒有用人工橡皮擦
直接改唯一 source。

`fpga/tools/build_sprite_atlases.py` 再做 deterministic grid crop、
alpha-weighted downsample、bottom/center alignment 與 fixed-palette match。
它只用 Python standard library，固定輸出：

```text
squirrel:
  alert-idle, run-contact, run-pass, run-air,
  jump-rise, double-jump, fall, hurt
items:
  coin, gold, shield, flight, magnet, heal, clone, ghost,
  double, plus, minus, mirror, invert, reserved-13..15
obstacles:
  mine, electric-hurdle, stump, laser-gate
```

FPGA 的三份 ROM：

```text
8 × 32 × 32 × 4-bit = 8192 words  -> 2 pROM
16 × 16 × 16 × 4-bit = 4096 words -> 1 pROM
4 × 32 × 32 × 4-bit = 4096 words  -> 1 pROM
```

總計 4/10 BSRAM。大型主視覺與寫實背景只供 Browser；FPGA 程序式重畫背景，
但松鼠、物件、障礙確實從這些 `.mem` 載入，不是 Browser-only 假素材。

重建與 freshness：

```bash
make assets
make asset-check
```

`--check` 會重新計算所有 normalized PNG、runtime atlas、preview、metadata
和 `.mem` 的 expected bytes；缺檔或 stale 就失敗。改素材後還要跑
`make rtl-test`、`make rtl-frame-all` 和 `make fpga-build`，因 Browser
透明正常不代表同步 ROM latency 或 Gowin memory initialization 正常。

## 已產生

| 檔案 | 尺寸 | 用途 |
|---|---:|---|
| [`source/bit-nut-rush-key-art-v1.png`](source/bit-nut-rush-key-art-v1.png) | 1448×1086 | 原始主視覺 |
| [`../sim/assets/title-key-art-v1.png`](../sim/assets/title-key-art-v1.png) | 640×480 | Browser title runtime |
| [`source/bit-nut-rush-key-art-v2-realistic.png`](source/bit-nut-rush-key-art-v2-realistic.png) | 1448×1086 | 寫實松鼠／金屬比特幣高解析來源 |
| [`../sim/assets/title-key-art-v2-realistic.png`](../sim/assets/title-key-art-v2-realistic.png) | 640×480 | 目前 Browser title runtime |
| [`source/squirrel-actions-v3-chroma.png`](source/squirrel-actions-v3-chroma.png) | 1536×1024 | 4×2 亮綠幕松鼠 source |
| [`source/object-atlas-v3-chroma.png`](source/object-atlas-v3-chroma.png) | 1254×1254 | 4×4 亮洋紅幕物件 source |
| [`source/obstacle-atlas-v3-chroma.png`](source/obstacle-atlas-v3-chroma.png) | 2172×724 | 4×1 亮洋紅幕障礙 source |
| [`source/bit-nut-rush-gameplay-background-v3.png`](source/bit-nut-rush-gameplay-background-v3.png) | 1448×1086 | 空場景寫實背景 source |
| [`generated/squirrel-actions-v3.png`](generated/squirrel-actions-v3.png) | 1536×1024 | 去背 RGBA 松鼠 |
| [`generated/object-atlas-v3.png`](generated/object-atlas-v3.png) | 1254×1254 | 去背 RGBA 物件 |
| [`generated/obstacle-atlas-v3.png`](generated/obstacle-atlas-v3.png) | 2172×724 | 去背 RGBA 障礙 |
| [`generated/sprite-atlas-v3-preview.png`](generated/sprite-atlas-v3-preview.png) | 1024×384 | 三份 production atlas 放大檢查 |
| [`generated/sprite-atlas-v3-metadata.json`](generated/sprite-atlas-v3-metadata.json) | — | frame order、palette、opaque count、hash |
| [`../sim/assets/gameplay-background-v3.png`](../sim/assets/gameplay-background-v3.png) | 640×480 | Browser gameplay 背景 |
| [`rtl-preview/contact-sheet.png`](rtl-preview/contact-sheet.png) | 2704×2128 | 13 個真正 RTL 場景 |
| [`rtl-preview/virtual-board-realistic-v3.png`](rtl-preview/virtual-board-realistic-v3.png) | 2560×1640 | Verilator + SDL 三鍵虛擬板 |
| [`rtl-preview/virtual-board-full-spec.png`](rtl-preview/virtual-board-full-spec.png) | 1280×820 | 完整 800×525 timing／正式 debounce 的 pixel-domain 虛擬板 |

生成紀錄與 SHA-256 見
[`source/bit-nut-rush-key-art-v1.md`](source/bit-nut-rush-key-art-v1.md) 與
[`source/bit-nut-rush-key-art-v2-realistic.md`](source/bit-nut-rush-key-art-v2-realistic.md)。

v3 source／normalized／runtime／ROM 可核對 SHA-256：

```text
0208eb16e42a83589dea1029a47be96e0345b7046816aa7550b0f1ea4257011b
  art/source/squirrel-actions-v3-chroma.png
b3ece0603f9aa21839bee0f228dcb0525ef49bc4947f5910da7de2694f69cd7e
  art/source/object-atlas-v3-chroma.png
d77069ded3a20da94e7478fe783afc1b9c87c7657b81731ac2b7e724688d3278
  art/source/obstacle-atlas-v3-chroma.png
52e56a9c3d40f3844110c4a43af78a0ddb44bdd7491d4821061b77ca0908ff98
  art/source/bit-nut-rush-gameplay-background-v3.png
35261527d23fcc3da9b628ffe2e919fb8ee67d7369372753e4b271552c108036
  art/generated/squirrel-actions-v3.png
98bff690706e20deb30f1938545a7aa0e4af6321094c9d75c83172da916ddebe
  art/generated/object-atlas-v3.png
3688bc6e501d80c08abcf5bdbe8ec31671ac9159d5ea43e93cbd59384c22710e
  art/generated/obstacle-atlas-v3.png
01e4f0370013504569b142cf4c04a3a86645ece037ec442701d92fda05179532
  art/generated/sprite-atlas-v3-preview.png
867e87965b0ae6cd7f069f2f783327632eb8a24cb63d42a93628bc050c83d2b3
  art/generated/sprite-atlas-v3-metadata.json
ccdbf8d0e434fa122f20df1e8b9e592057322c38692febc37ebd2141c80bdd49
  sim/assets/gameplay-background-v3.png
4f7f1468d605419528f948efaa1fba0471c079bcd8cab1f2af41b1a2607ea28c
  fpga/src/assets/bit_nut_squirrel_8x32_4bpp.mem
88f122c4e165e5835fb8edbf9d9209de99ef470cc0d1947219ad3a8a69481e05
  fpga/src/assets/bit_nut_items_16x16_4bpp.mem
bd6e81212076d19aebf7fcee1cd9158575d29272935c561c58526e79d24dec94
  fpga/src/assets/bit_nut_obstacles_4x32_4bpp.mem
e04f16692b580f759c4c2e0b9ceb27d5ae9a5d17474fca1f0a852de867f76ddf
  art/rtl-preview/contact-sheet.png
c58fa18528ac484331c2bdb1541a0055cf807e6ae6982985c888c776ff6b6ece
  art/rtl-preview/virtual-board-realistic-v3.png
e9aa049d4541b067e430f3af13d147607cba6bacf8628bf2195ee183e4c23ad2
  art/rtl-preview/virtual-board-full-spec.png
```

主視覺影響 production 的三個具體決策：

1. 深藍森林保留為大面積底色，暖棕松鼠和金色彼特幣成為視線中心。
2. 青色只負責技能、focus 與安全回饋；危險一律紅／洋紅。
3. Browser 保留高品質背景；FPGA 背景用同色票幾何重畫，但角色與物件用
   同源 4-bpp atlas，在 4 顆 BSRAM 內兼顧辨識與 timing。

目前 Browser 標題使用 v2：松鼠採解剖較合理的寫實毛髮、自然肢體與月光
輪廓，彼特幣採有齒邊、浮雕 `₿` 與金屬反射。玩法內使用 v3 寫實背景和
normalized sprite atlases；v1 像素版本仍保留作 lineage 比較。FPGA 不使用
framebuffer，而是只載入縮成 4-bpp 的角色／物件／障礙。
