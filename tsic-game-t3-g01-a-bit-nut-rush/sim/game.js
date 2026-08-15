"use strict";

(() => {
  const M = globalThis.BitNutModel;
  const { C, ITEM_NAMES } = M;
  const canvas = document.querySelector("#game");
  const output = canvas.getContext("2d", { alpha: false });
  output.imageSmoothingEnabled = false;
  const logical = document.createElement("canvas");
  logical.width = C.W;
  logical.height = C.H;
  const ctx = logical.getContext("2d", { alpha: false });
  ctx.imageSmoothingEnabled = false;
  const titleArt = new Image();
  titleArt.src = "assets/title-key-art-v2-realistic.png";
  const gameplayBackground = new Image();
  gameplayBackground.src = "assets/gameplay-background-v3.png";
  const squirrelAtlas = new Image();
  squirrelAtlas.src = "assets/squirrel-atlas-v3-8x32.png";
  const itemAtlas = new Image();
  itemAtlas.src = "assets/item-atlas-v3-16x16.png";
  const obstacleAtlas = new Image();
  obstacleAtlas.src = "assets/obstacle-atlas-v3-4x32.png";

  const SQUIRREL_FRAME = Object.freeze({
    IDLE: 0,
    RUN_CONTACT: 1,
    RUN_PASS: 2,
    RUN_AIR: 3,
    JUMP: 4,
    DOUBLE_JUMP: 5,
    FALL: 6,
    HURT: 7
  });
  const RUN_FRAMES = Object.freeze([
    SQUIRREL_FRAME.RUN_CONTACT,
    SQUIRREL_FRAME.RUN_PASS,
    SQUIRREL_FRAME.RUN_AIR,
    SQUIRREL_FRAME.RUN_PASS
  ]);

  const P = {
    ink: "#0b1026",
    shadow: "#231942",
    sky: "#263b66",
    cyan: "#2dd4bf",
    mint: "#8fffd3",
    gold: "#f9c74f",
    orange: "#f9844a",
    red: "#e63946",
    cream: "#fff1c1",
    brown: "#7a4930",
    darkBrown: "#3a241a",
    steel: "#6b7a99",
    white: "#ffffff",
    glitch: "#b83bff",
    green: "#70c65a"
  };

  const held = M.blankPhysicalInput();
  const threeButton = M.createThreeButtonAdapter();
  const pending = new Set();
  let game = M.createGame();
  let muted = false;
  let audio;
  let lastTime = performance.now();
  let accumulator = 0;
  let playerFacingRight = true;

  function tone(frequency, duration = 0.05) {
    if (muted) return;
    audio ??= new (window.AudioContext || window.webkitAudioContext)();
    audio.resume();
    const oscillator = audio.createOscillator();
    const gain = audio.createGain();
    oscillator.type = "square";
    oscillator.frequency.value = frequency;
    gain.gain.setValueAtTime(0.025, audio.currentTime);
    gain.gain.exponentialRampToValueAtTime(0.0001, audio.currentTime + duration);
    oscillator.connect(gain).connect(audio.destination);
    oscillator.start();
    oscillator.stop(audio.currentTime + duration);
  }

  function pixelRect(x, y, w, h, color) {
    ctx.fillStyle = color;
    ctx.fillRect(Math.round(x), Math.round(y), Math.round(w), Math.round(h));
  }

  function drawText(text, x, y, size = 6, color = P.cream, align = "left") {
    ctx.save();
    ctx.fillStyle = color;
    ctx.font = `700 ${size}px ui-monospace, monospace`;
    ctx.textAlign = align;
    ctx.textBaseline = "top";
    ctx.fillText(text, x, y);
    ctx.restore();
  }

  function imageReady(image) {
    return image.complete && image.naturalWidth > 0;
  }

  function drawForest() {
    if (imageReady(gameplayBackground)) {
      // Crop the source's lower forest so its moss surface meets the player's
      // 20x24 collision box at y=208 without changing gameplay coordinates.
      ctx.drawImage(
        gameplayBackground,
        0, 0, gameplayBackground.naturalWidth, 396,
        0, 0, C.W, C.H
      );
      ctx.fillStyle = "#06142b20";
      ctx.fillRect(0, 0, C.W, C.H);
    } else {
      const gradient = ctx.createLinearGradient(0, 0, 0, C.H);
      gradient.addColorStop(0, P.ink);
      gradient.addColorStop(0.55, P.sky);
      gradient.addColorStop(1, P.shadow);
      ctx.fillStyle = gradient;
      ctx.fillRect(0, 0, C.W, C.H);

      pixelRect(244, 30, 18, 18, "#b9e9ff");
      pixelRect(248, 34, 10, 10, "#dff8ff");

      const scroll = game.frame % 64;
      ctx.fillStyle = "#182c42";
      for (let x = -64; x < C.W + 64; x += 32) {
        const px = x - (scroll >> 2);
        ctx.beginPath();
        ctx.moveTo(px, 184);
        ctx.lineTo(px + 16, 112 - ((x >> 5) & 1) * 12);
        ctx.lineTo(px + 32, 184);
        ctx.fill();
      }

      ctx.fillStyle = "#17352f";
      for (let x = -40; x < C.W + 40; x += 24) {
        const px = x - (scroll >> 1);
        ctx.beginPath();
        ctx.moveTo(px, 205);
        ctx.lineTo(px + 12, 145 - ((x >> 4) & 7));
        ctx.lineTo(px + 24, 205);
        ctx.fill();
      }

      pixelRect(0, 206, C.W, 34, P.darkBrown);
      pixelRect(0, 206, C.W, 5, P.brown);
      pixelRect(0, 211, C.W, 2, P.green);
      for (let x = -(scroll % 28); x < C.W; x += 28) {
        pixelRect(x, 214, 16, 2, P.cyan);
        pixelRect(x + 14, 214, 2, 8, P.cyan);
      }
    }

    const stormWidth = Math.floor(game.risk * 0.7);
    if (stormWidth > 0) {
      ctx.globalAlpha = 0.2 + game.risk / 220;
      pixelRect(0, 22, stormWidth, 3, P.glitch);
      for (let i = 0; i < 7; i += 1) {
        const sx = (game.frame * (i + 3) + i * 41) % Math.max(1, stormWidth);
        pixelRect(sx, 30 + i * 19, 10 + (i & 3) * 4, 2, i & 1 ? P.red : P.glitch);
      }
      ctx.globalAlpha = 1;
    }
  }

  function drawSquirrelFallback(x, y, upsideDown = false, tint = null, alpha = 1) {
    ctx.save();
    ctx.globalAlpha = alpha;
    ctx.translate(Math.round(x), Math.round(y));
    if (upsideDown) {
      ctx.translate(0, C.PLAYER_H);
      ctx.scale(1, -1);
    }
    const fur = tint || P.brown;
    pixelRect(-7, 1, 9, 9, P.darkBrown);
    pixelRect(-10, 4, 9, 13, fur);
    pixelRect(-8, 0, 8, 5, fur);
    pixelRect(2, 6, 13, 15, fur);
    pixelRect(11, 2, 8, 10, fur);
    pixelRect(14, 1, 3, 3, P.darkBrown);
    pixelRect(16, 7, 2, 2, P.ink);
    pixelRect(7, 12, 7, 8, P.cream);
    pixelRect(3, 20, 7, 3, P.darkBrown);
    pixelRect(12, 19, 8, 3, P.darkBrown);
    pixelRect(8, 9, 11, 2, P.cyan);
    ctx.globalAlpha = 1;
    ctx.restore();
  }

  function squirrelFrame() {
    if (game.hitFlash > 0) return SQUIRREL_FRAME.HURT;

    const inverted = game.invertTimer > 0;
    const relativeVelocity = inverted ? -game.playerVYQ4 : game.playerVYQ4;
    const fallbackStage = game.flightTimer > 0 ? 3 : (game.onSurface ? 0 : 1);
    const stage = Number.isInteger(game.jumpStage)
      ? Math.max(0, Math.min(3, game.jumpStage))
      : fallbackStage;

    if (stage === 3) {
      if (relativeVelocity > 12) return SQUIRREL_FRAME.FALL;
      return SQUIRREL_FRAME.DOUBLE_JUMP;
    }
    if (stage === 2) {
      if (relativeVelocity > 12) return SQUIRREL_FRAME.FALL;
      return SQUIRREL_FRAME.DOUBLE_JUMP;
    }
    if (stage === 1 || !game.onSurface) {
      return relativeVelocity < 0 ? SQUIRREL_FRAME.JUMP : SQUIRREL_FRAME.FALL;
    }

    const input = game.previousInput || {};
    if (!!input.left !== !!input.right) {
      return RUN_FRAMES[(game.frame >> 2) & 3];
    }
    return SQUIRREL_FRAME.IDLE;
  }

  function drawSquirrel(x, y, upsideDown = false, tint = null, alpha = 1) {
    if (!imageReady(squirrelAtlas)) {
      drawSquirrelFallback(x, y, upsideDown, tint, alpha);
      return;
    }

    const drawX = x + ((C.PLAYER_W - 32) >> 1);
    const drawY = upsideDown ? y : y + C.PLAYER_H - 32;
    ctx.save();
    ctx.globalAlpha = alpha;
    ctx.translate(Math.round(drawX + 16), Math.round(drawY + 16));
    ctx.scale(playerFacingRight ? 1 : -1, upsideDown ? -1 : 1);
    ctx.drawImage(
      squirrelAtlas,
      squirrelFrame() * 32, 0, 32, 32,
      -16, -16, 32, 32
    );
    if (tint) {
      ctx.globalCompositeOperation = "source-atop";
      ctx.globalAlpha = alpha * 0.58;
      ctx.fillStyle = tint;
      ctx.fillRect(-16, -16, 32, 32);
    }
    ctx.restore();
  }

  function drawItemFallback(slot) {
    const x = slot.x;
    const y = slot.y;
    const type = slot.type;
    const colors = [
      P.gold, P.orange, P.cyan, P.mint, P.cyan, P.mint, P.glitch,
      P.cyan, P.gold, P.green, P.red, P.glitch, P.red
    ];
    const color = colors[type] || P.white;
    pixelRect(x + 1, y, 6, 8, P.darkBrown);
    pixelRect(x, y + 1, 8, 6, color);
    pixelRect(x + 2, y + 2, 4, 4, P.ink);
    const mark = ["B", "G", "S", "F", "M", "+", "C", "O", "2", "+", "-", "R", "I"][type];
    drawText(mark, x + 4, y + 2, 4, P.white, "center");
  }

  function drawItem(slot) {
    if (!imageReady(itemAtlas)) {
      drawItemFallback(slot);
      return;
    }
    const frame = Math.max(0, Math.min(15, slot.type | 0));
    ctx.drawImage(
      itemAtlas,
      frame * 16, 0, 16, 16,
      Math.round(slot.x - 4),
      Math.round(slot.y - 4 +
        (slot.source === "ground" ? Math.sin((game.frame + slot.x) / 8) : 0)),
      16, 16
    );
  }

  function drawRainTrail(slot) {
    if (slot.source !== "rain" || slot.scattered) return;
    ctx.save();
    ctx.globalAlpha = 0.26;
    ctx.strokeStyle = slot.type === C.ITEM_COIN ? P.gold : P.cyan;
    ctx.lineWidth = 1;
    ctx.beginPath();
    ctx.moveTo(Math.round(slot.x + 3), Math.round(slot.y - 13));
    ctx.lineTo(Math.round(slot.x), Math.round(slot.y - 3));
    ctx.stroke();
    ctx.restore();
  }

  function drawObstacleFallback(x, y, w, h) {
    pixelRect(x, y, w, h, P.darkBrown);
    pixelRect(x + 2, y + 2, w - 4, h - 4, P.red);
    for (let i = 2; i < w - 2; i += 5) {
      pixelRect(x + i, y, 2, h, P.gold);
    }
  }

  function drawObstacle() {
    if (!game.obstacleActive) return;
    const obstacle = M.obstacleRect(game);
    const { type, x, y, w, h } = obstacle;
    const inverted = game.invertTimer > 0;
    if (obstacle.airborne) {
      ctx.save();
      ctx.strokeStyle = "#4c7456";
      ctx.lineWidth = 2;
      ctx.beginPath();
      ctx.moveTo(x + 5, C.HUD_H);
      ctx.lineTo(x + 8, y);
      ctx.moveTo(x + w - 5, C.HUD_H);
      ctx.lineTo(x + w - 8, y);
      ctx.stroke();
      ctx.restore();
    }
    if (!imageReady(obstacleAtlas)) {
      drawObstacleFallback(x, y, w, h);
      return;
    }

    ctx.save();
    ctx.translate(Math.round(x + w / 2), Math.round(y + h / 2));
    ctx.scale(1, inverted ? -1 : 1);
    ctx.drawImage(
      obstacleAtlas,
      type * 32, 0, 32, 32,
      Math.round(-w / 2 - 3), Math.round(-h / 2 - 3), w + 6, h + 6
    );
    ctx.restore();
  }

  function drawTerrain() {
    const terrain = M.terrainRect(game);
    if (!terrain) return;
    if (terrain.kind === "gap") {
      const lipY = C.GROUND_Y + C.PLAYER_H - 4;
      ctx.fillStyle = "#02050b";
      ctx.beginPath();
      ctx.moveTo(terrain.x - 4, C.H);
      ctx.lineTo(terrain.x, lipY + 4);
      ctx.lineTo(terrain.x + 7, lipY);
      ctx.lineTo(terrain.x + terrain.w - 7, lipY);
      ctx.lineTo(terrain.x + terrain.w, lipY + 4);
      ctx.lineTo(terrain.x + terrain.w + 4, C.H);
      ctx.closePath();
      ctx.fill();
      pixelRect(terrain.x + 7, lipY, terrain.w - 14, 2, "#254348");
      return;
    }

    pixelRect(terrain.x, terrain.y, terrain.w, terrain.h, P.darkBrown);
    pixelRect(terrain.x + 2, terrain.y + 2, terrain.w - 4, 3, "#70a85b");
    pixelRect(terrain.x + 5, terrain.y + 6, terrain.w - 10, 3, P.brown);
    for (let x = terrain.x + 8; x < terrain.x + terrain.w - 4; x += 16) {
      pixelRect(x, terrain.y + 5, 3, terrain.h + 8, "#3d2d24");
      pixelRect(x + 2, terrain.y + 11, 2, 6, "#5a8651");
    }
  }

  function drawWorld() {
    ctx.save();
    if (game.mirrorTimer > 0) {
      ctx.translate(C.W, 0);
      ctx.scale(-1, 1);
    }
    drawTerrain();
    drawObstacle();
    for (const slot of game.slots) if (slot.valid) drawRainTrail(slot);
    for (const slot of game.slots) if (slot.valid) drawItem(slot);
    const playerY = game.playerYQ4 >> 4;
    const input = game.previousInput || {};
    const logicalLeft = game.mirrorTimer > 0 ? input.right : input.left;
    const logicalRight = game.mirrorTimer > 0 ? input.left : input.right;
    if (logicalLeft && !logicalRight) playerFacingRight = false;
    if (logicalRight && !logicalLeft) playerFacingRight = true;
    if (game.cloneTimer > 0) {
      drawSquirrel(game.playerX - 15, playerY, game.invertTimer > 0, P.glitch, 0.5);
    }
    drawSquirrel(
      game.playerX,
      playerY,
      game.invertTimer > 0,
      game.invTimer > 0 && (game.frame & 2) ? P.white : null
    );
    if (game.shield) {
      ctx.strokeStyle = P.cyan;
      ctx.lineWidth = 2;
      ctx.strokeRect(game.playerX - 3, playerY - 3, C.PLAYER_W + 6, C.PLAYER_H + 6);
    }
    if (game.magnetTimer > 0) {
      ctx.strokeStyle = P.mint;
      ctx.globalAlpha = 0.35;
      ctx.strokeRect(game.playerX - 18, playerY - 18, C.PLAYER_W + 36, C.PLAYER_H + 36);
      ctx.globalAlpha = 1;
    }
    if (game.respawnFlash > 0) {
      ctx.globalAlpha = Math.min(0.52, game.respawnFlash / 24);
      pixelRect(0, C.HUD_H, C.W, C.H - C.HUD_H, P.red);
      ctx.globalAlpha = 1;
    }
    ctx.restore();
  }

  function timerSeconds(timer) {
    return Math.ceil(timer / 60);
  }

  function drawHud() {
    pixelRect(0, 0, C.W, C.HUD_H, "#080d1b");
    for (let i = 0; i < C.HP_MAX; i += 1) {
      drawText(i < game.hp ? "♥" : "·", 5 + i * 9, 5, 8, i < game.hp ? P.red : P.steel);
    }
    drawText(String(M.totalScore(game)).padStart(6, "0"), 38, 5, 7, P.gold);
    drawText(`SAFE ${String(game.banked).padStart(4, "0")}`, 87, 5, 6, P.mint);
    drawText(`RISK ${String(game.risk).padStart(3, "0")}`, 156, 5, 6, P.glitch);
    pixelRect(213, 6, 52, 7, P.shadow);
    pixelRect(214, 7, Math.floor(game.risk * 50 / C.RISK_MAX), 5,
      game.risk >= 96 ? P.red : game.risk >= 64 ? P.glitch : P.cyan);
    drawText(String(Math.ceil(game.timeFrames / 60)).padStart(2, "0"), 274, 4, 8, P.white);
    drawText(`${M.currentMultiplier(game)}X`, 296, 5, 7, P.gold);

    const statuses = [];
    if (game.shield) statuses.push("SHIELD");
    if (game.flightTimer) statuses.push(`FLY ${timerSeconds(game.flightTimer)}`);
    if (game.magnetTimer) statuses.push(`MAG ${timerSeconds(game.magnetTimer)}`);
    if (game.cloneTimer) statuses.push(`CLONE ${timerSeconds(game.cloneTimer)}`);
    if (game.ghostTimer) statuses.push(`GHOST ${timerSeconds(game.ghostTimer)}`);
    if (game.doubleTimer) statuses.push(`2X ${timerSeconds(game.doubleTimer)}`);
    if (game.mirrorTimer) statuses.push(`MIRROR ${timerSeconds(game.mirrorTimer)}`);
    if (game.invertTimer) statuses.push(`INVERT ${timerSeconds(game.invertTimer)}`);
    drawText(statuses.slice(0, 4).join("  "), 6, 225, 5, P.cream);

    if (game.unbanked > 0) {
      drawText(`UNSAFE +${game.unbanked}  BTN1+BTN2 BANK`, 160, 214, 6, P.gold, "center");
    }
    if (game.lastPickupTimer > 0) {
      drawText(ITEM_NAMES[game.lastPickup] || "", 315, 214, 6,
        game.lastPickup >= C.ITEM_MINUS ? P.red : P.mint, "right");
    }
  }

  function drawTitle() {
    if (titleArt.complete && titleArt.naturalWidth) {
      ctx.drawImage(titleArt, 0, 0, C.W, C.H);
    } else {
      drawForest();
    }
    const shade = ctx.createLinearGradient(0, 0, 0, 100);
    shade.addColorStop(0, "#071025e8");
    shade.addColorStop(1, "#07102500");
    ctx.fillStyle = shade;
    ctx.fillRect(0, 0, C.W, 110);
    drawText("BIT NUT RUSH", 160, 22, 21, P.cream, "center");
    drawText("HIGH RISK, HIGH REWARD", 160, 49, 7, P.gold, "center");
    drawText("BTN3 / SPACE TO START", 160, 75, 7, P.cyan, "center");
    drawText("MOVE  JUMP  BANK  SURVIVE", 160, 90, 5, P.white, "center");
  }

  function drawOverlay(title, subtitle) {
    ctx.fillStyle = "#071025c8";
    ctx.fillRect(65, 76, 190, 86);
    ctx.strokeStyle = P.cyan;
    ctx.lineWidth = 2;
    ctx.strokeRect(65, 76, 190, 86);
    drawText(title, 160, 92, 17, P.cream, "center");
    drawText(subtitle, 160, 122, 7, P.gold, "center");
    drawText("BTN3 / W", 160, 141, 6, P.cyan, "center");
  }

  function render() {
    if (game.mode === C.STATE_TITLE) {
      drawTitle();
    } else {
      drawForest();
      drawWorld();
      drawHud();
      if (game.mode === C.STATE_PAUSE) drawOverlay("PAUSED", "TIMERS FROZEN");
      if (game.mode === C.STATE_OVER) {
        drawOverlay("RUN OVER", `SAFE SCORE ${String(game.banked).padStart(6, "0")}`);
      }
    }
    output.drawImage(logical, 0, 0, canvas.width, canvas.height);
    canvas.dataset.gameState = game.mode;
    canvas.dataset.risk = String(game.risk);
    canvas.dataset.hp = String(game.hp);
    document.querySelector("#state-readout").textContent = game.mode.toUpperCase();
    document.querySelector("#score-readout").textContent =
      String(M.totalScore(game)).padStart(6, "0");
    document.querySelector("#safe-readout").textContent =
      String(game.banked).padStart(6, "0");
    document.querySelector("#risk-readout").textContent =
      String(game.risk).padStart(3, "0");
  }

  function updateSounds(before) {
    if (game.collectFlash > before.collectFlash) tone(780, 0.04);
    if (game.hitFlash > before.hitFlash) tone(130, 0.1);
    if (game.bankFlash > before.bankFlash) tone(1040, 0.08);
  }

  function frame(now) {
    accumulator += Math.min(100, now - lastTime);
    lastTime = now;
    while (accumulator >= 1000 / 60) {
      const before = {
        collectFlash: game.collectFlash,
        hitFlash: game.hitFlash,
        bankFlash: game.bankFlash
      };
      const physicalInput = { ...held };
      for (const control of pending) physicalInput[control] = true;
      M.step(game, M.stepThreeButtonAdapter(threeButton, physicalInput));
      pending.clear();
      updateSounds(before);
      accumulator -= 1000 / 60;
    }
    render();
    requestAnimationFrame(frame);
  }

  const keyMap = new Map([
    ["KeyA", "btn1"], ["ArrowLeft", "btn1"],
    ["KeyD", "btn2"], ["ArrowRight", "btn2"],
    ["KeyW", "btn3"], ["ArrowUp", "btn3"], ["Space", "btn3"],
    ["Enter", "btn3"]
  ]);

  window.addEventListener("keydown", event => {
    const control = keyMap.get(event.code);
    if (!control) return;
    event.preventDefault();
    if (!held[control]) pending.add(control);
    held[control] = true;
    document.querySelector(`[data-control="${control}"]`)?.classList.add("active");
  });
  window.addEventListener("keyup", event => {
    const control = keyMap.get(event.code);
    if (!control) return;
    event.preventDefault();
    held[control] = false;
    document.querySelector(`[data-control="${control}"]`)?.classList.remove("active");
  });
  window.addEventListener("blur", () => {
    Object.assign(held, M.blankPhysicalInput());
    pending.clear();
    document.querySelectorAll("[data-control]").forEach(button => button.classList.remove("active"));
  });

  for (const button of document.querySelectorAll("[data-control]")) {
    const control = button.dataset.control;
    const press = event => {
      event.preventDefault();
      if (!held[control]) pending.add(control);
      held[control] = true;
      button.classList.add("active");
      canvas.focus();
    };
    const release = event => {
      event.preventDefault();
      held[control] = false;
      button.classList.remove("active");
    };
    button.addEventListener("pointerdown", press);
    button.addEventListener("pointerup", release);
    button.addEventListener("pointercancel", release);
    button.addEventListener("pointerleave", release);
  }

  document.querySelector("#sound").addEventListener("click", () => {
    muted = !muted;
    document.querySelector("#sound").classList.toggle("muted", muted);
  });

  globalThis.bitNutDebug = {
    get game() { return game; },
    reset(seed = 0xa5c3) {
      game = M.createGame(seed);
      Object.assign(threeButton, M.createThreeButtonAdapter());
    },
    start() { M.startGame(game); },
    pickup(type) { M.applyPickup(game, type); },
    damage() { return M.damagePlayer(game); },
    constants: C,
    get adapter() { return threeButton; }
  };

  titleArt.addEventListener("load", () => document.querySelector("#boot").classList.add("done"));
  titleArt.addEventListener("error", () => document.querySelector("#boot").classList.add("done"));
  setTimeout(() => document.querySelector("#boot").classList.add("done"), 800);
  canvas.focus();
  requestAnimationFrame(frame);
})();
