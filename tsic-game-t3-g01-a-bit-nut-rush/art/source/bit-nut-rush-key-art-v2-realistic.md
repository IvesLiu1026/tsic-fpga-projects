# BIT NUT RUSH Key Art v2 — Realistic Squirrel and Bitcoin

生成日期：2026-07-27  
生成方式：Codex built-in image generation  
用途分類：`style-transfer`

## Files

```text
art/source/bit-nut-rush-key-art-v2-realistic.png
SHA-256 004fbff34b83c2a029d908215733a24e4df0f34ee85b1ae53d3e27b9b6fc9daf
Size 1448x1086 PNG

sim/assets/title-key-art-v2-realistic.png
SHA-256 74b18fb45d02dce7fde1858e1baa18bb0d7778f350c0f771fe08f1812d6fcc15
Size 640x480 PNG
```

640×480 runtime 版本由 ImageMagick 以 Lanczos 等比例縮放並移除 metadata；
原始高解析 PNG 完整保留，沒有覆寫 v1。

## Input image role

`bit-nut-rush-key-art-v1.png` 只作構圖、午夜森林與色彩氣氛參考。v2 重新生成
松鼠解剖、毛髮、金幣材質、背景細節與光線，並不是在 v1 上用濾鏡放大。

## Final prompt

```text
Use case: style-transfer
Asset type: 4:3 game title key art for BIT NUT RUSH
Input image: the provided v1 key art is a composition and mood reference, not
an identity that must be copied pixel-for-pixel.
Primary request: create a substantially more realistic, cinematic version of
the squirrel and Bitcoin coins while preserving the readable game-action
composition.
Scene/backdrop: midnight digital forest with layered conifers, moonlight, a
distant magenta volcanic glow, an ancient hollow tree on the right, subtle cyan
circuitry embedded in roots.
Subject: one anatomically believable red squirrel leaping from left to right,
detailed individual fur strands, expressive but natural face, correct paws and
limbs, large realistic backlit tail; the squirrel reaches toward a rising arc
of physical gold Bitcoin coins. Each coin should look like heavy minted metal
with ridged edges and one clean centered embossed Bitcoin symbol, consistent
perspective and believable reflections.
Style/medium: premium semi-photorealistic cinematic game concept art, realistic
materials and lighting, still slightly heightened for a family-friendly arcade
game; not pixel art, not a photograph pasted onto a background.
Composition/framing: 4:3 landscape, squirrel as the main focal point slightly
left of center, coins form a clear upward motion arc to the tree opening,
enough negative space around the silhouette; retain a small cyan shield pickup
in the lower-left and a red hazard in the lower-right as secondary elements.
Lighting/mood: cool moonlit rim light, warm gold bounce light from the coins
across the squirrel's face and paws, cinematic depth, exciting and adventurous.
Color palette: deep navy, teal and violet environment; warm russet fur; rich
metallic gold coins; restrained cyan and magenta accents.
Constraints: exactly one squirrel; physically plausible anatomy; accurate
Bitcoin symbols; clean readable silhouette; no title text; no captions; no
watermark; no logos other than the Bitcoin symbol on the coins.
Avoid: cartoon proportions, plush-toy look, flat vector shapes, pixel art,
extra limbs or tails, human hands, duplicated squirrel, warped coins, random
letters, illegible symbols, excessive bloom, cluttered foreground.
```

## Visual check

- 4:3 framing、單一松鼠、由左向右跳躍：通過。
- 松鼠毛髮、尾巴逆光、眼睛與四肢比例：通過。
- 金幣有齒邊、浮雕符號、透視與暖色反光：通過。
- 青色護盾、紅色危險物、樹洞與數位根系：通過。
- 沒有標題文字、浮水印或額外角色：通過。
- 640×480 runtime 縮圖仍可辨識毛髮與金屬材質：通過。
- FPGA conversion：不適用；寫實圖只供 Browser TITLE 與視覺方向，板上仍
  使用程序式 16 色 renderer。
