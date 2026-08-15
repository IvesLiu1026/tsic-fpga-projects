(function () {
  "use strict";

  const {
    C,
    makeState,
    reset,
    step,
    makeThreeButtonAdapter,
    resetThreeButtonAdapter,
    mapThreeButtons,
  } = window.SkyUnlockEngine;

  const canvas = document.querySelector("#game");
  const ctx = canvas.getContext("2d", {
    alpha: false,
    desynchronized: true,
  });
  const frameEl = document.querySelector("#screen-frame");
  const banner = document.querySelector("#event-banner");
  const assetStatus = document.querySelector("#asset-status");
  const buttons = { left: false, right: false, action: false };
  const inputAdapter = makeThreeButtonAdapter();

  const ASSET_PATHS = Object.freeze({
    background: "./assets/realistic/battlefield-ocean.webp",
    player: "./assets/realistic/player-fighter.png",
    enemy: "./assets/realistic/enemy-fighter.png",
    pickup: "./assets/realistic/unlock-core.png",
    playerBolt: "./assets/realistic/player-bolt.png",
    enemyMissile: "./assets/realistic/enemy-missile.png",
  });

  const assets = {};
  const effects = [];
  let assetsReady = false;
  let state = makeState();
  let lastTime = performance.now();
  let accumulator = 0;
  let lastEventFrame = -1;

  const ui = {
    run: document.querySelector("#run-state"),
    weapon: document.querySelector("#weapon"),
    hp: document.querySelector("#hp"),
    score: document.querySelector("#score"),
    time: document.querySelector("#time"),
    enemies: document.querySelector("#enemies"),
    shots: document.querySelector("#shots"),
  };

  function loadImage(src) {
    return new Promise((resolve, reject) => {
      const image = new Image();
      image.decoding = "async";
      image.addEventListener("load", () => resolve(image), { once: true });
      image.addEventListener(
        "error",
        () => reject(new Error(`Unable to load ${src}`)),
        { once: true },
      );
      image.src = src;
    });
  }

  async function loadAssets() {
    const entries = Object.entries(ASSET_PATHS);
    const loaded = await Promise.all(
      entries.map(async ([name, src]) => [name, await loadImage(src)]),
    );
    for (const [name, image] of loaded) assets[name] = image;
    assetsReady = true;
    document.body.classList.add("assets-ready");
    assetStatus.textContent = "IMAGE ASSETS ONLINE";
    assetStatus.classList.add("ready");
    window.setTimeout(() => assetStatus.classList.remove("visible"), 900);
  }

  function pad3(value) {
    return String(value).padStart(3, "0");
  }

  function roundedRect(x, y, width, height, radius) {
    const r = Math.min(radius, width / 2, height / 2);
    ctx.beginPath();
    ctx.moveTo(x + r, y);
    ctx.lineTo(x + width - r, y);
    ctx.quadraticCurveTo(x + width, y, x + width, y + r);
    ctx.lineTo(x + width, y + height - r);
    ctx.quadraticCurveTo(
      x + width,
      y + height,
      x + width - r,
      y + height,
    );
    ctx.lineTo(x + r, y + height);
    ctx.quadraticCurveTo(x, y + height, x, y + height - r);
    ctx.lineTo(x, y + r);
    ctx.quadraticCurveTo(x, y, x + r, y);
    ctx.closePath();
  }

  function drawFallbackBackground() {
    const fallback = ctx.createLinearGradient(0, C.PLAY_TOP, 0, C.PLAY_BOTTOM);
    fallback.addColorStop(0, "#172a39");
    fallback.addColorStop(0.5, "#0a1722");
    fallback.addColorStop(1, "#050b10");
    ctx.fillStyle = fallback;
    ctx.fillRect(0, C.PLAY_TOP, C.WIDTH, C.PLAY_BOTTOM - C.PLAY_TOP);
  }

  function drawBackground() {
    if (!assetsReady) {
      drawFallbackBackground();
      return;
    }

    const image = assets.background;
    const sourceWidth = image.width;
    const sourceHeight = sourceWidth * 0.625;
    const travel = Math.max(0, image.height - sourceHeight);
    const sourceY =
      travel * (0.5 + Math.sin(state.frame * 0.0065) * 0.38);

    ctx.save();
    ctx.filter = "saturate(0.82) brightness(0.64) contrast(1.12)";
    ctx.drawImage(
      image,
      0,
      sourceY,
      sourceWidth,
      sourceHeight,
      0,
      C.PLAY_TOP,
      C.WIDTH,
      C.PLAY_BOTTOM - C.PLAY_TOP,
    );
    ctx.restore();

    const atmosphericShade = ctx.createLinearGradient(
      0,
      C.PLAY_TOP,
      0,
      C.PLAY_BOTTOM,
    );
    atmosphericShade.addColorStop(0, "rgba(3, 12, 20, 0.48)");
    atmosphericShade.addColorStop(0.38, "rgba(1, 9, 15, 0.12)");
    atmosphericShade.addColorStop(1, "rgba(1, 6, 10, 0.52)");
    ctx.fillStyle = atmosphericShade;
    ctx.fillRect(0, C.PLAY_TOP, C.WIDTH, C.PLAY_BOTTOM - C.PLAY_TOP);

    ctx.save();
    ctx.globalCompositeOperation = "screen";
    for (let i = 0; i < 14; i += 1) {
      const x = (i * 109 + 41) % C.WIDTH;
      const y =
        C.PLAY_TOP + ((i * 71 + state.frame * (4 + (i % 3))) % 400);
      const length = 16 + (i % 4) * 8;
      const alpha = 0.035 + (i % 3) * 0.015;
      const streak = ctx.createLinearGradient(x, y, x, y + length);
      streak.addColorStop(0, "rgba(190, 225, 244, 0)");
      streak.addColorStop(0.5, `rgba(190, 225, 244, ${alpha})`);
      streak.addColorStop(1, "rgba(190, 225, 244, 0)");
      ctx.fillStyle = streak;
      ctx.fillRect(x, y, 1, length);
    }
    ctx.restore();
  }

  function drawEngineWake(x, y, color, length, width) {
    ctx.save();
    ctx.globalCompositeOperation = "screen";
    const plume = ctx.createLinearGradient(0, y, 0, y + length);
    plume.addColorStop(0, color);
    plume.addColorStop(0.35, "rgba(77, 220, 255, 0.28)");
    plume.addColorStop(1, "rgba(77, 220, 255, 0)");
    ctx.fillStyle = plume;
    ctx.beginPath();
    ctx.moveTo(x - width / 2, y);
    ctx.lineTo(x + width / 2, y);
    ctx.lineTo(x + width * 0.16, y + length);
    ctx.lineTo(x - width * 0.16, y + length);
    ctx.closePath();
    ctx.fill();
    ctx.restore();
  }

  function drawAsset(image, x, y, width, height, glowColor, glowBlur = 0) {
    ctx.save();
    if (glowColor && glowBlur) {
      ctx.shadowColor = glowColor;
      ctx.shadowBlur = glowBlur;
    }
    ctx.drawImage(image, x, y, width, height);
    ctx.restore();
  }

  function drawFallbackPlane(x, y, color, down = false) {
    ctx.save();
    ctx.translate(x + 16, y + 16);
    if (down) ctx.rotate(Math.PI);
    ctx.translate(-16, -16);
    ctx.fillStyle = color;
    ctx.fillRect(13, 7, 6, 25);
    ctx.fillRect(4, 14, 24, 9);
    ctx.fillRect(9, 24, 14, 6);
    ctx.beginPath();
    ctx.moveTo(16, 0);
    ctx.lineTo(7, 15);
    ctx.lineTo(25, 15);
    ctx.closePath();
    ctx.fill();
    ctx.restore();
  }

  function drawPlayer() {
    const visible =
      state.player.invuln === 0 || ((state.frame >> 2) & 1) === 0;
    if (!visible) return;

    const centerX = state.player.x + C.PLAYER_W / 2;
    drawEngineWake(centerX - 7, state.player.y + 30, "rgba(86, 240, 255, 0.8)", 30, 7);
    drawEngineWake(centerX + 7, state.player.y + 30, "rgba(86, 240, 255, 0.8)", 30, 7);

    if (assetsReady) {
      drawAsset(
        assets.player,
        state.player.x - 16,
        state.player.y - 16,
        64,
        64,
        state.shootUnlocked ? "#48efff" : "#79b8d4",
        state.shootUnlocked ? 13 : 7,
      );
    } else {
      drawFallbackPlane(state.player.x, state.player.y, "#54caff");
    }

    if (!state.shootUnlocked) {
      ctx.save();
      ctx.strokeStyle = "rgba(255, 113, 85, 0.65)";
      ctx.lineWidth = 1.5;
      ctx.setLineDash([4, 4]);
      ctx.beginPath();
      ctx.arc(centerX, state.player.y + 16, 24, 0, Math.PI * 2);
      ctx.stroke();
      ctx.restore();
    }
  }

  function drawEnemy(enemy, index) {
    const bob = Math.sin((state.frame + index * 17) * 0.045) * 1.4;
    if (assetsReady) {
      drawAsset(
        assets.enemy,
        enemy.x - 16,
        enemy.y - 16 + bob,
        64,
        64,
        "rgba(255, 84, 44, 0.76)",
        8,
      );
    } else {
      drawFallbackPlane(enemy.x, enemy.y, "#ff5866", true);
    }
  }

  function drawPickup(item) {
    const centerX = item.x + C.PICKUP_W / 2;
    const centerY = item.y + C.PICKUP_H / 2;
    const pulse = 1 + Math.sin(state.frame * 0.08) * 0.08;

    ctx.save();
    ctx.translate(centerX, centerY);
    ctx.rotate(state.frame * 0.018);
    ctx.scale(pulse, pulse);
    if (assetsReady) {
      drawAsset(assets.pickup, -25, -25, 50, 50, "#ffc24c", 18);
    } else {
      ctx.fillStyle = "#ffd85a";
      ctx.rotate(Math.PI / 4);
      ctx.fillRect(-9, -9, 18, 18);
    }
    ctx.restore();

    ctx.save();
    ctx.strokeStyle = `rgba(255, 205, 91, ${0.28 + pulse * 0.12})`;
    ctx.lineWidth = 1.5;
    ctx.beginPath();
    ctx.arc(centerX, centerY, 28 + pulse * 3, 0, Math.PI * 2);
    ctx.stroke();
    ctx.restore();
  }

  function drawProjectiles() {
    for (const shot of state.enemyShots) {
      if (!shot) continue;
      if (assetsReady) {
        drawAsset(
          assets.enemyMissile,
          shot.x - 7,
          shot.y - 11,
          20,
          40,
          "#ff6b2c",
          8,
        );
      } else {
        ctx.fillStyle = "#ff8c38";
        ctx.fillRect(shot.x, shot.y, shot.w, shot.h);
      }
    }

    for (const shot of state.playerShots) {
      if (!shot) continue;
      if (assetsReady) {
        drawAsset(
          assets.playerBolt,
          shot.x - 5,
          shot.y - 16,
          14,
          42,
          "#67f3ff",
          10,
        );
      } else {
        ctx.fillStyle = "#a0f0ff";
        ctx.fillRect(shot.x, shot.y, shot.w, shot.h);
      }
    }
  }

  function drawObjects() {
    if (state.pickup) drawPickup(state.pickup);
    state.enemies.forEach((enemy, index) => {
      if (enemy) drawEnemy(enemy, index);
    });
    drawProjectiles();
    drawPlayer();
  }

  function spawnEffect(type, x, y) {
    const durations = {
      muzzle: 8,
      hit: 24,
      unlock: 42,
      explosion: 34,
    };
    effects.push({
      type,
      x,
      y,
      age: 0,
      duration: durations[type] || 24,
    });
  }

  function detectEffects(
    beforeEnemies,
    beforePlayerShots,
    beforeUnlocked,
    beforeHp,
    beforeEventFrame,
  ) {
    if (state.player.hp < beforeHp) {
      spawnEffect(
        "hit",
        state.player.x + C.PLAYER_W / 2,
        state.player.y + C.PLAYER_H / 2,
      );
    }

    if (!beforeUnlocked && state.shootUnlocked) {
      spawnEffect(
        "unlock",
        state.player.x + C.PLAYER_W / 2,
        state.player.y + C.PLAYER_H / 2,
      );
    }

    for (let i = 0; i < state.playerShots.length; i += 1) {
      if (!beforePlayerShots[i] && state.playerShots[i]) {
        spawnEffect(
          "muzzle",
          state.player.x + C.PLAYER_W / 2,
          state.player.y - 3,
        );
      }
    }

    if (state.eventFrame !== beforeEventFrame && state.lastEvent === "KILL") {
      for (let i = 0; i < state.enemies.length; i += 1) {
        if (beforeEnemies[i] && !state.enemies[i]) {
          spawnEffect(
            "explosion",
            beforeEnemies[i].x + C.ENEMY_W / 2,
            beforeEnemies[i].y + C.ENEMY_H / 2,
          );
          break;
        }
      }
    }
  }

  function advanceEffects() {
    for (const effect of effects) effect.age += 1;
    for (let i = effects.length - 1; i >= 0; i -= 1) {
      if (effects[i].age >= effects[i].duration) effects.splice(i, 1);
    }
  }

  function drawEffects() {
    ctx.save();
    ctx.globalCompositeOperation = "screen";

    for (const effect of effects) {
      const progress = effect.age / effect.duration;
      const fade = 1 - progress;

      if (effect.type === "muzzle") {
        const flash = ctx.createRadialGradient(
          effect.x,
          effect.y,
          0,
          effect.x,
          effect.y,
          18,
        );
        flash.addColorStop(0, `rgba(255, 255, 255, ${fade})`);
        flash.addColorStop(0.25, `rgba(77, 239, 255, ${fade * 0.85})`);
        flash.addColorStop(1, "rgba(77, 239, 255, 0)");
        ctx.fillStyle = flash;
        ctx.fillRect(effect.x - 18, effect.y - 18, 36, 36);
      } else if (effect.type === "hit") {
        ctx.strokeStyle = `rgba(255, 91, 58, ${fade * 0.9})`;
        ctx.lineWidth = 3 * fade + 0.5;
        ctx.beginPath();
        ctx.arc(effect.x, effect.y, 12 + progress * 45, 0, Math.PI * 2);
        ctx.stroke();
      } else if (effect.type === "unlock") {
        ctx.strokeStyle = `rgba(92, 242, 255, ${fade})`;
        ctx.lineWidth = 4 * fade + 1;
        ctx.beginPath();
        ctx.arc(effect.x, effect.y, 18 + progress * 92, 0, Math.PI * 2);
        ctx.stroke();
        ctx.strokeStyle = `rgba(255, 205, 91, ${fade * 0.72})`;
        ctx.beginPath();
        ctx.arc(effect.x, effect.y, 8 + progress * 62, 0, Math.PI * 2);
        ctx.stroke();
      } else if (effect.type === "explosion") {
        const radius = 8 + progress * 44;
        const blast = ctx.createRadialGradient(
          effect.x,
          effect.y,
          0,
          effect.x,
          effect.y,
          radius,
        );
        blast.addColorStop(0, `rgba(255, 255, 235, ${fade})`);
        blast.addColorStop(0.2, `rgba(255, 184, 47, ${fade * 0.95})`);
        blast.addColorStop(0.56, `rgba(255, 72, 28, ${fade * 0.62})`);
        blast.addColorStop(1, "rgba(255, 60, 20, 0)");
        ctx.fillStyle = blast;
        ctx.fillRect(
          effect.x - radius,
          effect.y - radius,
          radius * 2,
          radius * 2,
        );

        for (let spark = 0; spark < 9; spark += 1) {
          const angle = spark * 2.399 + effect.x * 0.01;
          const distance = progress * (28 + (spark % 3) * 10);
          const x = effect.x + Math.cos(angle) * distance;
          const y = effect.y + Math.sin(angle) * distance;
          ctx.fillStyle = `rgba(255, 208, 92, ${fade})`;
          ctx.fillRect(x - 1, y - 1, 2, 2);
        }
      }
    }
    ctx.restore();
  }

  function drawHudText(text, x, y, size, color, align = "left", weight = 600) {
    ctx.fillStyle = color;
    ctx.font = `${weight} ${size}px ui-monospace, SFMono-Regular, Menlo, monospace`;
    ctx.textAlign = align;
    ctx.textBaseline = "middle";
    ctx.fillText(text, x, y);
  }

  function drawHud() {
    const topShade = ctx.createLinearGradient(0, 0, 0, 48);
    topShade.addColorStop(0, "rgba(2, 7, 11, 0.96)");
    topShade.addColorStop(1, "rgba(2, 7, 11, 0)");
    ctx.fillStyle = topShade;
    ctx.fillRect(0, 0, C.WIDTH, 48);

    drawHudText("HULL", 18, 12, 8, "rgba(204, 224, 234, 0.72)");
    for (let i = 0; i < 3; i += 1) {
      ctx.fillStyle =
        state.player.hp > i ? "rgba(94, 234, 255, 0.94)" : "rgba(86, 45, 42, 0.72)";
      roundedRect(18 + i * 30, 20, 24, 7, 2);
      ctx.fill();
    }

    drawHudText(
      state.shootUnlocked ? "FIRE CONTROL · ONLINE" : "FIRE CONTROL · LOCKED",
      622,
      19,
      9,
      state.shootUnlocked ? "#66efff" : "#ff775b",
      "right",
      700,
    );
    ctx.fillStyle = state.shootUnlocked
      ? "rgba(102, 239, 255, 0.82)"
      : "rgba(255, 119, 91, 0.76)";
    ctx.fillRect(498, 29, 124, 2);

    const bottomShade = ctx.createLinearGradient(0, C.PLAY_BOTTOM - 8, 0, 480);
    bottomShade.addColorStop(0, "rgba(2, 7, 11, 0)");
    bottomShade.addColorStop(0.22, "rgba(2, 7, 11, 0.88)");
    bottomShade.addColorStop(1, "rgba(2, 7, 11, 0.99)");
    ctx.fillStyle = bottomShade;
    ctx.fillRect(0, C.PLAY_BOTTOM - 8, C.WIDTH, 72);

    const fields = [
      { label: "MISSION TIME", value: pad3(state.survivalSeconds), x: 22 },
      { label: "SCORE", value: pad3(state.score), x: 265 },
      { label: "BEST", value: pad3(state.highScore), x: 530 },
    ];

    for (const field of fields) {
      drawHudText(field.label, field.x, 438, 8, "rgba(170, 195, 207, 0.64)");
      drawHudText(field.value, field.x, 460, 25, "#eaf8ff", "left", 700);
    }

    ctx.strokeStyle = "rgba(102, 239, 255, 0.22)";
    ctx.lineWidth = 1;
    ctx.beginPath();
    ctx.moveTo(0, 416.5);
    ctx.lineTo(C.WIDTH, 416.5);
    ctx.stroke();
  }

  function drawVignette() {
    const vignette = ctx.createRadialGradient(320, 230, 120, 320, 230, 420);
    vignette.addColorStop(0, "rgba(0, 0, 0, 0)");
    vignette.addColorStop(0.72, "rgba(0, 3, 7, 0.08)");
    vignette.addColorStop(1, "rgba(0, 3, 7, 0.62)");
    ctx.fillStyle = vignette;
    ctx.fillRect(0, C.PLAY_TOP, C.WIDTH, C.PLAY_BOTTOM - C.PLAY_TOP);
  }

  function drawGameOver() {
    if (!state.gameOver) return;

    const shade = ctx.createLinearGradient(0, C.PLAY_TOP, 0, C.PLAY_BOTTOM);
    shade.addColorStop(0, "rgba(3, 6, 9, 0.7)");
    shade.addColorStop(0.5, "rgba(3, 6, 9, 0.94)");
    shade.addColorStop(1, "rgba(3, 6, 9, 0.78)");
    ctx.fillStyle = shade;
    ctx.fillRect(0, C.PLAY_TOP, C.WIDTH, C.PLAY_BOTTOM - C.PLAY_TOP);

    ctx.strokeStyle = "rgba(255, 99, 72, 0.72)";
    ctx.lineWidth = 1;
    ctx.beginPath();
    ctx.moveTo(126, 157);
    ctx.lineTo(514, 157);
    ctx.moveTo(126, 315);
    ctx.lineTo(514, 315);
    ctx.stroke();

    drawHudText("MISSION LOST", 320, 214, 48, "#f5f7f8", "center", 800);
    drawHudText(
      "HULL INTEGRITY 0%  ·  AIRFRAME OFFLINE",
      320,
      254,
      10,
      "#ff7356",
      "center",
      700,
    );
    drawHudText(
      "HOLD ACTION TO REDEPLOY",
      320,
      291,
      11,
      "rgba(194, 232, 244, 0.82)",
      "center",
      600,
    );
  }

  function render() {
    ctx.clearRect(0, 0, canvas.width, canvas.height);
    ctx.imageSmoothingEnabled = true;
    ctx.imageSmoothingQuality = "high";
    drawBackground();
    drawObjects();
    drawEffects();
    drawVignette();
    drawHud();
    drawGameOver();
  }

  function updateReadout() {
    document.body.classList.toggle("ready", state.shootUnlocked);
    ui.run.textContent = state.gameOver
      ? "AIRFRAME OFFLINE"
      : `60 HZ · ${state.shootUnlocked ? "WEAPON ONLINE" : "WEAPON LOCKED"}`;
    ui.weapon.textContent = state.shootUnlocked ? "ONLINE" : "LOCKED";
    ui.hp.textContent = `${state.player.hp} / 3`;
    ui.score.textContent = pad3(state.score);
    ui.time.textContent = pad3(state.survivalSeconds);
    ui.enemies.textContent = `${state.enemies.filter(Boolean).length} / 6`;
    ui.shots.textContent = `${state.playerShots.filter(Boolean).length} / 4`;
  }

  function announceEvent() {
    if (state.eventFrame === lastEventFrame) return;
    lastEventFrame = state.eventFrame;
    if (state.lastEvent === "UNLOCK") {
      banner.textContent = "FIRE CONTROL ONLINE";
      banner.className = "event-banner visible unlock";
      frameEl.classList.remove("unlock-pulse");
      void frameEl.offsetWidth;
      frameEl.classList.add("unlock-pulse");
      window.setTimeout(() => banner.classList.remove("visible"), 1150);
    } else if (state.lastEvent === "HIT") {
      banner.textContent = "HULL DAMAGE";
      banner.className = "event-banner visible";
      frameEl.classList.remove("damage");
      void frameEl.offsetWidth;
      frameEl.classList.add("damage");
      window.setTimeout(() => banner.classList.remove("visible"), 650);
    } else if (state.lastEvent === "OVER") {
      banner.classList.remove("visible");
    }
  }

  function simulateFrame() {
    const beforeEnemies = state.enemies.map((enemy) =>
      enemy ? { ...enemy } : null,
    );
    const beforePlayerShots = state.playerShots.map(Boolean);
    const beforeUnlocked = state.shootUnlocked;
    const beforeHp = state.player.hp;
    const beforeEventFrame = state.eventFrame;

    step(state, mapThreeButtons(inputAdapter, buttons));
    detectEffects(
      beforeEnemies,
      beforePlayerShots,
      beforeUnlocked,
      beforeHp,
      beforeEventFrame,
    );
    advanceEffects();
  }

  function tick(now) {
    accumulator += Math.min(100, now - lastTime);
    lastTime = now;
    while (accumulator >= 1000 / 60) {
      simulateFrame();
      accumulator -= 1000 / 60;
    }
    render();
    updateReadout();
    announceEvent();
    requestAnimationFrame(tick);
  }

  const keyMap = {
    ArrowLeft: "left",
    a: "left",
    A: "left",
    ArrowRight: "right",
    d: "right",
    D: "right",
    " ": "action",
  };

  function restartSimulation() {
    reset(state);
    resetThreeButtonAdapter(inputAdapter);
    effects.length = 0;
    buttons.left = false;
    buttons.right = false;
    buttons.action = false;
    for (const button of document.querySelectorAll("[data-button]")) {
      button.classList.remove("active");
    }
  }

  window.addEventListener("keydown", (event) => {
    if (event.key === "Enter") {
      restartSimulation();
      event.preventDefault();
      return;
    }
    const action = keyMap[event.key];
    if (action) {
      buttons[action] = true;
      event.preventDefault();
    }
  });

  window.addEventListener("keyup", (event) => {
    const action = keyMap[event.key];
    if (action) {
      buttons[action] = false;
      event.preventDefault();
    }
  });

  window.addEventListener("blur", () => {
    buttons.left = false;
    buttons.right = false;
    buttons.action = false;
  });

  document
    .querySelector("#restart")
    .addEventListener("click", restartSimulation);

  for (const button of document.querySelectorAll("[data-button]")) {
    const action = button.dataset.button;
    const setPressed = (pressed) => {
      buttons[action] = pressed;
      button.classList.toggle("active", pressed);
    };
    button.addEventListener("pointerdown", (event) => {
      button.setPointerCapture(event.pointerId);
      setPressed(true);
    });
    button.addEventListener("pointerup", () => setPressed(false));
    button.addEventListener("pointercancel", () => setPressed(false));
  }

  banner.classList.add("visible");
  assetStatus.classList.add("visible");
  window.setTimeout(() => banner.classList.remove("visible"), 1300);

  loadAssets().catch((error) => {
    console.error(error);
    assetStatus.textContent = "PROCEDURAL FALLBACK ACTIVE";
    assetStatus.classList.add("error");
  });

  render();
  updateReadout();
  requestAnimationFrame(tick);
})();
