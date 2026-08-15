# SKY UNLOCK ImageGen Assets

生成日期：2026-07-27  
用途：Browser-only 寫實視覺層；未加入 `hdmi_coin.gprj`，未燒錄 SRAM／Flash。

## 執行模式與模型界線

使用者指定 GPT Image 2。本機沒有 `OPENAI_API_KEY`，因此不能透過 bundled CLI 留下可稽核的
`model=gpt-image-2` API payload；本次實際使用不需 API key 的 built-in `image_gen` 路徑，
該工具不回報可驗證的 model ID。沒有改用或宣稱使用 GPT Image 1.5。

若日後必須以 API 明確重生 GPT Image 2 素材，設定 `OPENAI_API_KEY` 後使用：

```text
$HOME/.codex/skills/.system/imagegen/scripts/image_gen.py
```

並沿用本文件的 prompt。不要覆寫這批原始輸出；請建立 versioned sibling。

## 檔案分層

| 主題 | 原始輸出 | 高解析去背 | Browser runtime |
|---|---|---|---|
| 玩家戰機 | `art/source/imagegen/player-fighter-chroma.png` | `art/generated/imagegen/player-fighter-alpha.png` | `sim/assets/realistic/player-fighter.png`，256×256 RGBA |
| 敵方戰機 | `art/source/imagegen/enemy-fighter-chroma.png` | `art/generated/imagegen/enemy-fighter-alpha.png` | `sim/assets/realistic/enemy-fighter.png`，256×256 RGBA |
| 解鎖核心 | `art/source/imagegen/unlock-core-chroma.png` | `art/generated/imagegen/unlock-core-alpha.png` | `sim/assets/realistic/unlock-core.png`，192×192 RGBA |
| 玩家能量彈 | `art/source/imagegen/player-bolt-chroma.png` | `art/generated/imagegen/player-bolt-alpha.png` | `sim/assets/realistic/player-bolt.png`，64×192 RGBA |
| 敵方飛彈 | `art/source/imagegen/enemy-missile-chroma.png` | `art/generated/imagegen/enemy-missile-alpha.png` | `sim/assets/realistic/enemy-missile.png`，80×192 RGBA |
| 高空戰場 | `art/source/imagegen/battlefield-ocean.png` | 不需去背 | `sim/assets/realistic/battlefield-ocean.webp`，1280×960 |

## 共同生成限制

五個 sprite prompts 共用：

```text
perfectly flat solid #00ff00 chroma-key background;
exact orthographic top-down view;
one fully visible centered subject with generous padding;
no cast/contact shadow, floor, reflection, haze, text, logo, watermark, or extra object;
do not use #00ff00 in the subject;
crisp silhouette for local alpha extraction.
```

## 最終 prompt set

### 玩家戰機

```text
Use case: stylized-concept
Asset type: top-down game fighter sprite for SKY UNLOCK
Primary request: a single modern fictional player fighter jet, viewed perfectly from directly
overhead, nose pointing straight upward, for a realistic cinematic 2D aerial combat game
Subject: compact agile twin-engine stealth fighter, cool gunmetal blue-gray titanium panels,
cyan cockpit glass, subtle contained cyan engine glow, believable panel lines and airframe wear,
strong readable arrow-like silhouette
Style: photorealistic high-end game asset, military aviation realism
Avoid: perspective or side view, cropped wings, blur, smoke, clouds, runway, green paint
```

### 敵方戰機

```text
Use case: stylized-concept
Asset type: top-down enemy fighter sprite for SKY UNLOCK
Primary request: a single fictional hostile interceptor, exact overhead view, nose pointing down
Subject: aggressive compact twin-engine interceptor with angular swept wings, dark graphite and
oxidized crimson armor, amber-red cockpit, contained orange engine glow, battle wear, silhouette
clearly different from the player
Style: photorealistic high-end game asset, military aviation realism
Avoid: perspective or side view, cropped wings, blur, smoke, clouds, runway, green paint
```

### 解鎖核心

```text
Use case: stylized-concept
Asset type: collectible weapon-unlock core sprite for SKY UNLOCK
Primary request: a compact futuristic aerial weapons authorization core, exact overhead view
Subject: hexagonal mechanical core with brushed dark titanium casing, luminous amber crystal,
concentric precision details, small cyan status elements, strong circular silhouette
Style: photorealistic premium sci-fi game prop with believable metal and crystal
Avoid: particles, broad transparent glow, smoke, perspective, pedestal, green light, typography
```

### 玩家能量彈

```text
Use case: stylized-concept
Asset type: player projectile sprite for SKY UNLOCK
Primary request: a compact futuristic aircraft cannon energy bolt travelling straight upward
Subject: narrow cyan-white plasma penetrator, bright solid core, short metallic nose, tightly
contained electric-blue halo, readable at about 10×30 logical pixels
Style: photorealistic high-end game VFX sprite with a hard-edged core
Avoid: broad bloom, long fading trail, explosion, diagonal view, green light, typography
```

### 敵方飛彈

```text
Use case: stylized-concept
Asset type: enemy projectile sprite for SKY UNLOCK
Primary request: a compact hostile aircraft micro-missile travelling straight downward
Subject: dark graphite guided missile, oxidized crimson fins, amber-orange seams, contained
orange exhaust core, readable at about 14×28 logical pixels
Style: photorealistic high-end game asset with believable metal
Avoid: diagonal view, perspective, explosion, clouds, long smoke trail, green paint
```

### 高空戰場

```text
Use case: stylized-concept
Asset type: full-screen 4:3 aerial combat game background for SKY UNLOCK
Primary request: realistic cinematic straight-down extreme-altitude view over a storm-dark ocean
and fractured cloud deck, suitable for a vertically scrolling top-down shooter
Scene: slate-blue ocean, atmospheric haze, broken white and steel-gray cloud banks at the edges,
subtle light shafts and distant coastline fragments, darker open central flight corridor
Style: photorealistic cinematic environment plate with aerial-photography realism
Lighting: cold late-afternoon sunlight breaking through storm clouds
Constraints: environment only; no aircraft, missiles, explosions, HUD, text, logos, watermark,
border, horizon or dense central clutter
```

## 去背與最佳化

去背使用 Codex bundled Python 與官方 imagegen helper：

```sh
python3 $HOME/.codex/skills/.system/imagegen/scripts/remove_chroma_key.py \
  --input <chroma-source.png> \
  --out <alpha-output.png> \
  --auto-key border \
  --soft-matte \
  --transparent-threshold 12 \
  --opaque-threshold 220 \
  --despill
```

驗證結果：

- 五張 alpha output 都是 RGBA。
- 四角透明，subject bounding box 合理。
- runtime sprites 經 alpha trim、Lanczos resize、置中 transparent extent 與 metadata strip。
- 背景裁成 1280×960 WebP，quality 84。
- runtime 素材合計 319,910 bytes（約 312 KiB）；高解析 source／alpha 全數保留。
