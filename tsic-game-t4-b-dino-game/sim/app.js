(function () {
  "use strict";

  const Engine = window.DinoGameEngine;
  if (!Engine) throw new Error("DinoGameEngine must load before app.js");

  const { C, PHASE, TYPE, TYPE_INFO } = Engine;
  const canvas = document.querySelector("#game");
  const ctx = canvas.getContext("2d", { alpha: false, desynchronized: true });
  const stage = document.querySelector("#stage");
  const assetStatus = document.querySelector("#asset-status");
  const srStatus = document.querySelector("#sr-status");
  const touchButtons = Array.from(document.querySelectorAll("[data-input]"));

  const ASSET_PATHS = Object.freeze({
    skins: "../art/generated/dino-skins-alpha-v1.png",
    objects: "../art/generated/dino-objects-alpha-v1.png",
  });

  const SKIN_NAMES = Object.freeze(["FERN", "EMBER", "TIDE", "BONE"]);
  const OBJECT_LABELS = Object.freeze({
    [TYPE.BERRY]: "+1",
    [TYPE.EGG]: "+3",
    [TYPE.FOSSIL]: "+5",
    [TYPE.ROCK]: "-3",
    [TYPE.METEOR]: "-5",
    [TYPE.HOURGLASS]: "+5 SEC",
    [TYPE.SHIELD]: "SHIELD",
  });
  const OBJECT_FALLBACK = Object.freeze({
    [TYPE.BERRY]: "#c7523c",
    [TYPE.EGG]: "#d29b43",
    [TYPE.FOSSIL]: "#cb7e31",
    [TYPE.ROCK]: "#817467",
    [TYPE.METEOR]: "#b54d2c",
    [TYPE.HOURGLASS]: "#d9c2a0",
    [TYPE.SHIELD]: "#f4a62a",
  });

  const held = {
    left: false,
    right: false,
    up: false,
    down: false,
    select: false,
    pause: false,
    escape: false,
  };
  const queued = {
    left: false,
    right: false,
    up: false,
    down: false,
    select: false,
    pause: false,
    escape: false,
  };
  const assets = {};
  const popups = [];
  let assetsReady = false;
  let state = Engine.makeState();
  let visualFrame = 0;
  let phaseFade = 0;
  let shakeFrames = 0;
  let lastTime = performance.now();
  let accumulator = 0;

  ctx.imageSmoothingEnabled = false;

  function loadImage(src) {
    return new Promise((resolve, reject) => {
      const image = new Image();
      image.decoding = "async";
      image.addEventListener("load", () => resolve(image), { once: true });
      image.addEventListener("error", () => reject(new Error(`Unable to load ${src}`)), {
        once: true,
      });
      image.src = src;
    });
  }

  async function loadAssets() {
    try {
      const entries = await Promise.all(
        Object.entries(ASSET_PATHS).map(async ([name, src]) => [name, await loadImage(src)]),
      );
      for (const [name, image] of entries) assets[name] = image;
      assetsReady = true;
      document.body.classList.add("assets-ready");
      assetStatus.textContent = "GPT IMAGE 2 ART ONLINE";
      assetStatus.classList.add("is-ready");
    } catch (error) {
      console.warn(error);
      assetStatus.textContent = "ART FALLBACK ACTIVE";
    }
  }

  function polygon(points, fillStyle) {
    ctx.fillStyle = fillStyle;
    ctx.beginPath();
    ctx.moveTo(points[0][0], points[0][1]);
    for (let index = 1; index < points.length; index += 1) {
      ctx.lineTo(points[index][0], points[index][1]);
    }
    ctx.closePath();
    ctx.fill();
  }

  function drawPixelSun() {
    ctx.fillStyle = "#d58a27";
    ctx.fillRect(476, 82, 72, 8);
    ctx.fillRect(464, 90, 96, 12);
    ctx.fillRect(456, 102, 112, 38);
    ctx.fillRect(464, 140, 96, 12);
    ctx.fillRect(476, 152, 72, 8);
  }

  function drawWorld() {
    const sky = ctx.createLinearGradient(0, 0, 0, C.HEIGHT);
    sky.addColorStop(0, "#2b1828");
    sky.addColorStop(0.46, "#6b342c");
    sky.addColorStop(0.74, "#2b2021");
    sky.addColorStop(1, "#101012");
    ctx.fillStyle = sky;
    ctx.fillRect(0, 0, C.WIDTH, C.HEIGHT);

    drawPixelSun();

    polygon(
      [
        [0, 235],
        [66, 180],
        [110, 216],
        [172, 142],
        [243, 226],
        [310, 166],
        [372, 231],
        [438, 173],
        [498, 222],
        [560, 157],
        [640, 218],
        [640, 332],
        [0, 332],
      ],
      "#352127",
    );

    polygon(
      [
        [0, 286],
        [75, 231],
        [136, 267],
        [205, 208],
        [280, 278],
        [360, 221],
        [430, 280],
        [515, 230],
        [588, 270],
        [640, 244],
        [640, 380],
        [0, 380],
      ],
      "#211a1e",
    );

    ctx.fillStyle = "#151316";
    ctx.fillRect(0, 347, C.WIDTH, C.HEIGHT - 347);
    polygon(
      [
        [0, 364],
        [54, 345],
        [118, 367],
        [192, 348],
        [264, 371],
        [343, 346],
        [411, 368],
        [492, 350],
        [558, 369],
        [640, 346],
        [640, 420],
        [0, 420],
      ],
      "#181517",
    );

    // Chunky foreground cycads and ferns.
    ctx.fillStyle = "#0d0d0f";
    for (const x of [20, 126, 238, 408, 538, 610]) {
      const height = 22 + ((x * 7) % 26);
      ctx.fillRect(x, 350 - height, 5, height + 18);
      ctx.fillRect(x - 12, 342 - height, 16, 5);
      ctx.fillRect(x + 3, 350 - height, 18, 5);
      ctx.fillRect(x - 19, 352 - height, 22, 5);
      ctx.fillRect(x + 3, 360 - height, 14, 5);
    }

    ctx.fillStyle = "rgba(240, 226, 193, 0.12)";
    for (let index = 0; index < 18; index += 1) {
      const x = (index * 97 + visualFrame * (index % 3 === 0 ? 1 : 0.35)) % C.WIDTH;
      const y = 78 + ((index * 61 + Math.floor(visualFrame * 0.17)) % 245);
      ctx.fillRect(Math.floor(x), y, index % 4 === 0 ? 3 : 2, 2);
    }

    // Tiny pterosaur silhouettes establish depth without adding UI chrome.
    ctx.strokeStyle = "rgba(15, 13, 16, 0.72)";
    ctx.lineWidth = 3;
    for (let index = 0; index < 3; index += 1) {
      const x = 90 + index * 105 + Math.sin((visualFrame + index * 40) * 0.012) * 15;
      const y = 108 + index * 29;
      ctx.beginPath();
      ctx.moveTo(x - 12, y + 3);
      ctx.lineTo(x, y - 3);
      ctx.lineTo(x + 12, y + 3);
      ctx.stroke();
    }
  }

  function drawSkinSprite(index, x, y, width, height, alpha = 1) {
    if (!assetsReady) {
      const colors = ["#4bb66b", "#d98b27", "#4286c6", "#d9d5c9"];
      ctx.save();
      ctx.globalAlpha = alpha;
      ctx.fillStyle = colors[index] || colors[0];
      ctx.fillRect(x + width * 0.3, y + height * 0.2, width * 0.45, height * 0.55);
      ctx.fillRect(x + width * 0.16, y + height * 0.52, width * 0.44, height * 0.18);
      ctx.fillRect(x + width * 0.42, y + height * 0.68, width * 0.12, height * 0.2);
      ctx.restore();
      return;
    }

    const cell = 627;
    const sourceX = (index % 2) * cell;
    const sourceY = Math.floor(index / 2) * cell;
    ctx.save();
    ctx.globalAlpha = alpha;
    ctx.imageSmoothingEnabled = false;
    ctx.drawImage(assets.skins, sourceX, sourceY, cell, cell, x, y, width, height);
    ctx.restore();
  }

  function drawObjectSprite(object) {
    const info = TYPE_INFO[object.type];
    if (!info) return;

    if (!assetsReady) {
      ctx.fillStyle = OBJECT_FALLBACK[object.type] || "#f0e2c1";
      ctx.fillRect(object.x, object.y, object.w, object.h);
      return;
    }

    const cellWidth = 384;
    const cellHeight = 512;
    const cell = info.assetCell;
    const sourceX = (cell % 4) * cellWidth;
    const sourceY = Math.floor(cell / 4) * cellHeight;
    const drawWidth = 92;
    const drawHeight = 122;
    ctx.save();
    ctx.imageSmoothingEnabled = false;
    ctx.drawImage(
      assets.objects,
      sourceX,
      sourceY,
      cellWidth,
      cellHeight,
      object.x - 24,
      object.y - 40,
      drawWidth,
      drawHeight,
    );
    ctx.restore();
  }

  function titleText(text, x, y, size, color = "#f0e2c1", align = "left") {
    ctx.fillStyle = color;
    ctx.font = `900 ${size}px Impact, Haettenschweiler, 'Arial Narrow Bold', sans-serif`;
    ctx.textAlign = align;
    ctx.textBaseline = "alphabetic";
    ctx.fillText(text, x, y);
  }

  function monoText(text, x, y, size = 12, color = "#f0e2c1", align = "left") {
    ctx.fillStyle = color;
    ctx.font = `700 ${size}px 'Courier New', monospace`;
    ctx.textAlign = align;
    ctx.textBaseline = "alphabetic";
    ctx.fillText(text, x, y);
  }

  function drawMenuChoice(label, index, y) {
    const selected = state.menuIndex === index;
    const pulse = 0.68 + Math.sin(visualFrame * 0.09) * 0.22;
    if (selected) {
      ctx.save();
      ctx.globalAlpha = pulse;
      ctx.fillStyle = "#f4a62a";
      ctx.fillRect(62, y - 17, 8, 8);
      ctx.fillRect(54, y - 13, 8, 8);
      ctx.fillRect(62, y - 9, 8, 8);
      ctx.restore();
    }
    monoText(label, 82, y, 18, selected ? "#f4a62a" : "rgba(240, 226, 193, 0.62)");
  }

  function drawTitle() {
    monoText("T4-B / PREHISTORIC CATCH SYSTEM", 54, 55, 11, "rgba(240, 226, 193, 0.64)");
    titleText("DINO", 50, 143, 86);
    titleText("GAME", 50, 214, 86, "#f4a62a");
    monoText("CATCH THE GOOD. OUTRUN THE END.", 55, 244, 11, "rgba(240, 226, 193, 0.7)");

    drawSkinSprite(state.skinIndex, 350, 95, 270, 270);
    monoText(SKIN_NAMES[state.skinIndex], 498, 340, 11, "rgba(240, 226, 193, 0.66)", "center");

    ctx.fillStyle = "rgba(12, 10, 12, 0.58)";
    ctx.fillRect(43, 282, 236, 112);
    ctx.fillStyle = "rgba(240, 226, 193, 0.13)";
    ctx.fillRect(43, 282, 236, 1);
    drawMenuChoice("PLAY / 60 SEC", 0, 324);
    drawMenuChoice("CHANGE SKIN", 1, 366);

    monoText("ARROWS / WASD  ·  ENTER / SPACE", 53, 430, 10, "rgba(240, 226, 193, 0.5)");
  }

  function drawSelectionCorners(x, y, width, height) {
    const length = 14;
    ctx.strokeStyle = "#f4a62a";
    ctx.lineWidth = 3;
    ctx.beginPath();
    ctx.moveTo(x, y + length);
    ctx.lineTo(x, y);
    ctx.lineTo(x + length, y);
    ctx.moveTo(x + width - length, y);
    ctx.lineTo(x + width, y);
    ctx.lineTo(x + width, y + length);
    ctx.moveTo(x, y + height - length);
    ctx.lineTo(x, y + height);
    ctx.lineTo(x + length, y + height);
    ctx.moveTo(x + width - length, y + height);
    ctx.lineTo(x + width, y + height);
    ctx.lineTo(x + width, y + height - length);
    ctx.stroke();
  }

  function drawSkinSelect() {
    monoText("DINO GAME / LOADOUT", 42, 50, 11, "rgba(240, 226, 193, 0.62)");
    titleText("CHANGE SKIN", 40, 110, 52);
    monoText("CHOOSE A DINO · CONFIRM TO RETURN", 42, 137, 11, "rgba(240, 226, 193, 0.62)");

    for (let index = 0; index < C.SKIN_COUNT; index += 1) {
      const x = 24 + index * 153;
      const selected = state.skinIndex === index;
      if (selected) {
        ctx.fillStyle = "rgba(244, 166, 42, 0.08)";
        ctx.fillRect(x, 178, 132, 184);
        drawSelectionCorners(x, 178, 132, 184);
      }
      drawSkinSprite(index, x - 4, 186, 140, 140, selected ? 1 : 0.48);
      monoText(
        SKIN_NAMES[index],
        x + 66,
        340,
        12,
        selected ? "#f4a62a" : "rgba(240, 226, 193, 0.46)",
        "center",
      );
      monoText(
        `0${index + 1}`,
        x + 66,
        358,
        9,
        selected ? "rgba(244, 166, 42, 0.72)" : "rgba(240, 226, 193, 0.28)",
        "center",
      );
    }

    monoText("← / → / ↑ / ↓  CYCLE", 42, 421, 11, "rgba(240, 226, 193, 0.56)");
    monoText("ENTER / SPACE  CONFIRM", 598, 421, 11, "#f4a62a", "right");
  }

  function padScore(value) {
    return String(value).padStart(3, "0");
  }

  function drawHud() {
    ctx.fillStyle = "rgba(12, 10, 12, 0.72)";
    ctx.fillRect(0, 0, C.WIDTH, C.PLAY_TOP);
    ctx.fillStyle = "rgba(240, 226, 193, 0.18)";
    ctx.fillRect(0, C.PLAY_TOP - 1, C.WIDTH, 1);

    monoText("SCORE", 22, 20, 9, "rgba(240, 226, 193, 0.5)");
    titleText(padScore(state.score), 20, 44, 26);

    monoText("TIME", C.WIDTH / 2, 20, 9, "rgba(240, 226, 193, 0.5)", "center");
    const seconds = Math.ceil(state.timeFrames / C.FPS);
    titleText(String(seconds).padStart(2, "0"), C.WIDTH / 2, 44, 28, seconds <= 10 ? "#f4a62a" : "#f0e2c1", "center");

    monoText("SKIN", 510, 20, 9, "rgba(240, 226, 193, 0.5)");
    monoText(SKIN_NAMES[state.skinIndex], 510, 40, 13);

    const shieldSeconds = Math.ceil(state.shieldFrames / C.FPS);
    monoText("SHIELD", 618, 20, 9, "rgba(240, 226, 193, 0.5)", "right");
    monoText(shieldSeconds > 0 ? `${shieldSeconds} SEC` : "OFF", 618, 40, 13, shieldSeconds > 0 ? "#f4a62a" : "rgba(240, 226, 193, 0.4)", "right");
  }

  function drawPlayer() {
    if (state.shieldFrames > 0) {
      const pulse = 0.58 + Math.sin(visualFrame * 0.16) * 0.18;
      ctx.save();
      ctx.globalAlpha = pulse;
      ctx.strokeStyle = "#f4a62a";
      ctx.lineWidth = 4;
      ctx.beginPath();
      ctx.arc(state.player.x + state.player.w / 2, state.player.y + 30, 58, 0, Math.PI * 2);
      ctx.stroke();
      ctx.restore();
    }
    drawSkinSprite(state.skinIndex, state.player.x - 34, state.player.y - 60, 140, 140);
  }

  function drawPopups() {
    for (const popup of popups) {
      const progress = popup.age / popup.life;
      ctx.save();
      ctx.globalAlpha = Math.max(0, 1 - Math.max(0, progress - 0.52) / 0.48);
      monoText(
        popup.text,
        popup.x,
        popup.y - progress * 38,
        popup.large ? 16 : 13,
        popup.accent ? "#f4a62a" : "#f0e2c1",
        "center",
      );
      ctx.restore();
    }
  }

  function drawPlay() {
    drawHud();
    for (const object of state.objects) drawObjectSprite(object);
    drawPlayer();
    drawPopups();

    if (state.paused) {
      ctx.fillStyle = "rgba(9, 8, 10, 0.76)";
      ctx.fillRect(0, C.PLAY_TOP, C.WIDTH, C.HEIGHT - C.PLAY_TOP);
      titleText("PAUSED", C.WIDTH / 2, 238, 58, "#f4a62a", "center");
      monoText("Q / P TO RESUME · ESC TO TITLE", C.WIDTH / 2, 272, 11, "#f0e2c1", "center");
    }
  }

  function drawGameOver() {
    drawPlay();
    const reveal = Math.min(1, (24 - phaseFade) / 18);
    ctx.save();
    ctx.globalAlpha = Math.max(0, reveal);
    ctx.fillStyle = "rgba(9, 8, 10, 0.82)";
    ctx.fillRect(0, 0, C.WIDTH, C.HEIGHT);
    monoText("THE SUN HAS SET", C.WIDTH / 2, 126, 11, "rgba(240, 226, 193, 0.62)", "center");
    titleText("TIME'S UP", C.WIDTH / 2, 214, 72, "#f4a62a", "center");
    monoText("FINAL SCORE", C.WIDTH / 2, 260, 10, "rgba(240, 226, 193, 0.52)", "center");
    titleText(padScore(state.score), C.WIDTH / 2, 315, 48, "#f0e2c1", "center");
    monoText(`BEST ${padScore(state.highScore)}`, C.WIDTH / 2, 344, 11, "rgba(240, 226, 193, 0.62)", "center");
    monoText("ENTER / SPACE  RUN AGAIN", C.WIDTH / 2, 400, 12, "#f4a62a", "center");
    monoText("ESC  TITLE", C.WIDTH / 2, 427, 10, "rgba(240, 226, 193, 0.5)", "center");
    ctx.restore();
  }

  function render() {
    ctx.clearRect(0, 0, C.WIDTH, C.HEIGHT);
    drawWorld();

    if (state.phase === PHASE.TITLE) drawTitle();
    else if (state.phase === PHASE.SKIN) drawSkinSelect();
    else if (state.phase === PHASE.PLAYING) drawPlay();
    else drawGameOver();

    if (phaseFade > 0 && state.phase !== PHASE.OVER) {
      ctx.fillStyle = `rgba(9, 8, 10, ${Math.min(0.66, phaseFade / 18)})`;
      ctx.fillRect(0, 0, C.WIDTH, C.HEIGHT);
    }
  }

  function addPopup(text, x, y, accent = false, large = false) {
    popups.push({ text, x: x + C.OBJECT_W / 2, y, accent, large, age: 0, life: 46 });
    if (popups.length > 12) popups.shift();
  }

  function announce(text) {
    srStatus.textContent = text;
  }

  function handleEvents(events) {
    for (const event of events) {
      if (event.type === "menu-move") {
        announce(event.menuIndex === 0 ? "Play selected." : "Change Skin selected.");
      } else if (event.type === "skin-open") {
        phaseFade = 10;
        announce(`${SKIN_NAMES[event.skinIndex]} skin selected. Use arrows to change.`);
      } else if (event.type === "skin-change") {
        announce(`${SKIN_NAMES[event.skinIndex]} skin selected.`);
      } else if (event.type === "skin-confirm") {
        phaseFade = 10;
        announce(`${SKIN_NAMES[event.skinIndex]} confirmed. Play selected.`);
      } else if (event.type === "run-start") {
        popups.length = 0;
        phaseFade = 12;
        announce("60 second run started.");
      } else if (event.type === "score") {
        const requested = event.requestedDelta;
        addPopup(
          `${requested > 0 ? "+" : ""}${requested}`,
          event.x,
          event.y,
          requested < 0,
          Math.abs(requested) >= 5,
        );
        if (requested < 0) shakeFrames = 10;
      } else if (event.type === "time-bonus") {
        addPopup(`+${event.seconds} SEC`, event.x, event.y, true, true);
      } else if (event.type === "shield-start") {
        addPopup("SHIELD", event.x, event.y, true, true);
        announce("Shield active for five seconds.");
      } else if (event.type === "shield-block") {
        addPopup("BLOCK", event.x, event.y, true, true);
        shakeFrames = 4;
      } else if (event.type === "pause") {
        announce("Paused. All gameplay timers are frozen.");
      } else if (event.type === "resume") {
        announce("Run resumed.");
      } else if (event.type === "game-over") {
        phaseFade = 24;
        announce(`Game over. Score ${event.score}. Press Enter to restart.`);
      } else if (event.type === "title") {
        phaseFade = 10;
        announce("Title menu. Play selected.");
      }
    }
  }

  function update() {
    visualFrame += 1;
    const frameInput = {};
    for (const key of Object.keys(held)) frameInput[key] = held[key] || queued[key];
    Engine.step(state, frameInput);
    for (const key of Object.keys(queued)) queued[key] = false;
    handleEvents(Engine.drainEvents(state));

    if (!state.paused) {
      for (const popup of popups) popup.age += 1;
      for (let index = popups.length - 1; index >= 0; index -= 1) {
        if (popups[index].age >= popups[index].life) popups.splice(index, 1);
      }
      if (shakeFrames > 0) shakeFrames -= 1;
    }
    if (phaseFade > 0) phaseFade -= 1;
    stage.classList.toggle("is-shaking", shakeFrames > 0);
  }

  function animationLoop(now) {
    const delta = Math.min(100, Math.max(0, now - lastTime));
    lastTime = now;
    accumulator += delta;
    const frameDuration = 1000 / C.FPS;
    while (accumulator >= frameDuration) {
      update();
      accumulator -= frameDuration;
    }
    render();
    window.requestAnimationFrame(animationLoop);
  }

  function keyToInput(event) {
    const code = event.code;
    if (code === "ArrowLeft" || code === "KeyA") return "left";
    if (code === "ArrowRight" || code === "KeyD") return "right";
    if (code === "ArrowUp" || code === "KeyW") return "up";
    if (code === "ArrowDown" || code === "KeyS") return "down";
    if (code === "Enter" || code === "Space") return "select";
    if (code === "KeyQ" || code === "KeyP") return "pause";
    if (code === "Escape") return "escape";
    return null;
  }

  function clearHeld() {
    for (const key of Object.keys(held)) {
      held[key] = false;
      queued[key] = false;
    }
    for (const button of touchButtons) button.setAttribute("aria-pressed", "false");
  }

  window.addEventListener("keydown", (event) => {
    const input = keyToInput(event);
    if (!input) return;
    event.preventDefault();
    if (!held[input]) queued[input] = true;
    held[input] = true;
  });

  window.addEventListener("keyup", (event) => {
    const input = keyToInput(event);
    if (!input) return;
    event.preventDefault();
    held[input] = false;
  });

  window.addEventListener("blur", clearHeld);

  for (const button of touchButtons) {
    const input = button.dataset.input;
    const press = (event) => {
      event.preventDefault();
      button.setPointerCapture?.(event.pointerId);
      if (!held[input]) queued[input] = true;
      held[input] = true;
      button.setAttribute("aria-pressed", "true");
      canvas.focus({ preventScroll: true });
    };
    const release = (event) => {
      event.preventDefault();
      held[input] = false;
      button.setAttribute("aria-pressed", "false");
    };
    button.addEventListener("pointerdown", press);
    button.addEventListener("pointerup", release);
    button.addEventListener("pointercancel", release);
    button.addEventListener("lostpointercapture", release);
  }

  window.DinoGameApp = Object.freeze({
    assetPaths: ASSET_PATHS,
    getState: () => state,
    getAssetsReady: () => assetsReady,
    held,
    render,
    update,
  });

  render();
  loadAssets();
  window.requestAnimationFrame(animationLoop);
})();
