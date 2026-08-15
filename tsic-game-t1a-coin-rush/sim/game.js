(function runCoinRushSimulator() {
  "use strict";

  var api = window.CoinRushModel;
  if (!api) {
    throw new Error("CoinRushModel was not loaded.");
  }

  var GameModel = api.GameModel;
  var CONSTANTS = api.CONSTANTS;
  var TYPES = api.TYPES;

  var canvas = document.getElementById("game-canvas");
  var context = canvas.getContext("2d");
  var viewport = document.getElementById("viewport-shell");
  var overlay = document.getElementById("game-overlay");
  var overlayKicker = document.getElementById("overlay-kicker");
  var overlayTitle = document.getElementById("overlay-title");
  var overlayCopy = document.getElementById("overlay-copy");
  var resultLine = document.getElementById("result-line");
  var resultScore = document.getElementById("result-score");
  var resultHighScore = document.getElementById("result-high-score");
  var startButton = document.getElementById("start-button");
  var touchStart = document.getElementById("touch-start");
  var scoreValue = document.getElementById("score-value");
  var timeValue = document.getElementById("time-value");
  var hpValue = document.getElementById("hp-value");
  var boostStatus = document.getElementById("boost-status");

  var storageKey = "t1a-coin-rush-high-score";
  var initialHighScore = 0;
  try {
    initialHighScore = Math.max(0, Number(window.localStorage.getItem(storageKey)) || 0);
  } catch (error) {
    initialHighScore = 0;
  }

  var model = new GameModel({ initialHighScore: initialHighScore });
  var input = { left: false, right: false };
  var assets = {};
  var effects = [];
  var skySpecks = createSkySpecks(34);
  var accumulator = 0;
  var lastTimestamp = performance.now();
  var displayTime = 0;
  var previousPhase = model.phase;
  var hurtClassTimer = 0;
  var fixedStep = 1000 / CONSTANTS.FPS;
  var reducedMotion = window.matchMedia("(prefers-reduced-motion: reduce)").matches;

  context.imageSmoothingEnabled = false;

  loadAssets();
  bindControls();
  syncOverlay();
  render(0);
  window.requestAnimationFrame(frame);

  function loadImage(source) {
    var image = new Image();
    image.decoding = "async";
    image.src = source;
    return image;
  }

  function loadAssets() {
    assets.background = loadImage("../png/background.png");
    assets.player = [
      loadImage("../png/player_right_32.0.png"),
      loadImage("../png/player_right_32.1.png")
    ];
    assets.playerBoost = [
      loadImage("../png/player_skill_32.0.png"),
      loadImage("../png/player_skill_32.1.png")
    ];
    assets.coins = {
      coin1: loadImage("../png/obj_plus1_16.png"),
      coin3: loadImage("../png/obj_plus3_16.png"),
      coin5: loadImage("../png/obj_plus5_16.png")
    };
  }

  function createSkySpecks(count) {
    var specks = [];
    for (var i = 0; i < count; i += 1) {
      specks.push({
        x: (i * 83 + 29) % CONSTANTS.WIDTH,
        y: (i * 47 + 71) % 350,
        length: 2 + (i * 7) % 15,
        speed: 0.12 + (i % 5) * 0.035,
        alpha: 0.1 + (i % 4) * 0.035
      });
    }
    return specks;
  }

  function bindControls() {
    window.addEventListener("keydown", function onKeyDown(event) {
      var key = event.key.toLowerCase();
      if (key === "a" || event.key === "ArrowLeft") {
        input.left = true;
        event.preventDefault();
      }
      if (key === "d" || event.key === "ArrowRight") {
        input.right = true;
        event.preventDefault();
      }
      if ((event.code === "Space" || event.key === "Enter") && !event.repeat) {
        if (model.phase === "title" || model.phase === "over") {
          beginRound();
        }
        event.preventDefault();
      }
    });

    window.addEventListener("keyup", function onKeyUp(event) {
      var key = event.key.toLowerCase();
      if (key === "a" || event.key === "ArrowLeft") {
        input.left = false;
        event.preventDefault();
      }
      if (key === "d" || event.key === "ArrowRight") {
        input.right = false;
        event.preventDefault();
      }
    });

    window.addEventListener("blur", clearInput);
    document.addEventListener("visibilitychange", function onVisibilityChange() {
      clearInput();
      accumulator = 0;
      lastTimestamp = performance.now();
    });

    startButton.addEventListener("click", beginRound);
    touchStart.addEventListener("click", function onTouchStart() {
      if (model.phase === "title" || model.phase === "over") {
        beginRound();
      }
    });

    var directionButtons = document.querySelectorAll("[data-control]");
    directionButtons.forEach(function bindDirectionButton(button) {
      var control = button.getAttribute("data-control");

      function press(event) {
        event.preventDefault();
        input[control] = true;
        button.classList.add("is-pressed");
        if (button.setPointerCapture && event.pointerId !== undefined) {
          button.setPointerCapture(event.pointerId);
        }
      }

      function release(event) {
        event.preventDefault();
        input[control] = false;
        button.classList.remove("is-pressed");
      }

      button.addEventListener("pointerdown", press);
      button.addEventListener("pointerup", release);
      button.addEventListener("pointercancel", release);
      button.addEventListener("lostpointercapture", release);
      button.addEventListener("contextmenu", function preventMenu(event) {
        event.preventDefault();
      });
    });
  }

  function clearInput() {
    input.left = false;
    input.right = false;
    document.querySelectorAll("[data-control]").forEach(function clearButton(button) {
      button.classList.remove("is-pressed");
    });
  }

  function beginRound() {
    clearInput();
    effects.length = 0;
    model.restart(false);
    model.drainEvents();
    previousPhase = model.phase;
    accumulator = 0;
    syncOverlay();
    canvas.focus({ preventScroll: true });
  }

  function frame(timestamp) {
    var delta = Math.min(50, Math.max(0, timestamp - lastTimestamp));
    lastTimestamp = timestamp;
    displayTime += reducedMotion ? 0 : delta;

    if (model.phase === "playing" || model.phase === "countdown") {
      accumulator += delta;
      while (accumulator >= fixedStep) {
        model.tick(input);
        consumeEvents(model.drainEvents());
        accumulator -= fixedStep;
      }
    }

    if (model.phase !== previousPhase) {
      previousPhase = model.phase;
      syncOverlay();
    } else if (model.phase === "countdown") {
      syncOverlay();
    }

    if (hurtClassTimer > 0) {
      hurtClassTimer -= delta;
      if (hurtClassTimer <= 0) {
        viewport.classList.remove("is-hurt");
      }
    }

    updateEffects(delta);
    updateReadout();
    render(timestamp);
    window.requestAnimationFrame(frame);
  }

  function consumeEvents(events) {
    events.forEach(function consume(event) {
      if (event.type === "coin") {
        effects.push({ type: "label", x: event.x + 10, y: event.y, text: "+" + event.value, life: 600 });
      } else if (event.type === "star") {
        effects.push({ type: "burst", x: event.x + 15, y: event.y + 15, life: 720 });
      } else if (event.type === "hurt") {
        effects.push({ type: "impact", x: event.x, y: event.y, life: 420 });
        viewport.classList.remove("is-hurt");
        void viewport.offsetWidth;
        viewport.classList.add("is-hurt");
        hurtClassTimer = 260;
      } else if (event.type === "deflect") {
        effects.push({ type: "deflect", x: event.x, y: event.y, life: 360 });
      } else if (event.type === "gameover") {
        try {
          window.localStorage.setItem(storageKey, String(event.highScore));
        } catch (error) {
          // Local storage is optional; the current session still retains the score.
        }
      }
    });
  }

  function updateEffects(delta) {
    for (var i = effects.length - 1; i >= 0; i -= 1) {
      effects[i].life -= delta;
      if (effects[i].type === "label") {
        effects[i].y -= delta * 0.028;
      }
      if (effects[i].life <= 0) {
        effects.splice(i, 1);
      }
    }
  }

  function syncOverlay() {
    overlay.classList.remove("is-countdown");
    resultLine.hidden = true;

    if (model.phase === "playing") {
      overlay.hidden = true;
      return;
    }

    overlay.hidden = false;

    if (model.phase === "countdown") {
      overlay.classList.add("is-countdown");
      overlayTitle.textContent = String(model.countdownValue);
      return;
    }

    if (model.phase === "over") {
      overlayKicker.textContent = model.endReason === "time" ? "TIME UP / TAKE A BREATH" : "MISSION ENDED";
      overlayTitle.textContent = model.endReason === "time" ? "時間到！" : "再試一次";
      overlayCopy.textContent = model.endReason === "time" ? "本局完成。休息一下，再挑戰最高分。" : "生命值歸零。抓住下一顆星星逆轉局勢。";
      resultScore.textContent = String(model.score);
      resultHighScore.textContent = String(model.highScore);
      resultLine.hidden = false;
      startButton.textContent = "重新挑戰";
      return;
    }

    overlayKicker.textContent = "T1-A / FLIGHT 01";
    overlayTitle.textContent = "90 秒衝刺";
    overlayCopy.textContent = "收集金幣，閃避炸彈與巡迴障礙。";
    startButton.textContent = "開始遊戲";
  }

  function updateReadout() {
    scoreValue.textContent = String(model.score).padStart(3, "0");
    timeValue.textContent = String(model.timeLeft).padStart(2, "0");
    hpValue.textContent = "◆".repeat(model.hp) + "◇".repeat(CONSTANTS.START_HP - model.hp);
    hpValue.setAttribute("aria-label", model.hp + " 點生命");

    if (model.invincible) {
      boostStatus.classList.add("is-active");
      boostStatus.querySelector("strong").textContent = "STAR " + model.boostSeconds + "s · 12";
    } else {
      boostStatus.classList.remove("is-active");
      boostStatus.querySelector("strong").textContent = "SPEED 8";
    }
  }

  function render(timestamp) {
    context.save();
    context.clearRect(0, 0, CONSTANTS.WIDTH, CONSTANTS.HEIGHT);
    drawSky(timestamp);
    drawWorld(timestamp);
    drawHud();
    context.restore();
  }

  function drawSky(timestamp) {
    var background = assets.background;
    var drift = Math.sin(displayTime * 0.00012) * 4;

    if (background && background.complete && background.naturalWidth) {
      var sourceHeight = background.naturalHeight;
      var sourceWidth = sourceHeight * (CONSTANTS.WIDTH / CONSTANTS.HEIGHT);
      var sourceX = (background.naturalWidth - sourceWidth) / 2 + drift * 3;
      context.drawImage(
        background,
        sourceX,
        0,
        sourceWidth,
        sourceHeight,
        0,
        0,
        CONSTANTS.WIDTH,
        CONSTANTS.HEIGHT
      );
    } else {
      var fallback = context.createLinearGradient(0, 0, 0, CONSTANTS.HEIGHT);
      fallback.addColorStop(0, "#173b68");
      fallback.addColorStop(0.52, "#0a2347");
      fallback.addColorStop(1, "#020a1d");
      context.fillStyle = fallback;
      context.fillRect(0, 0, CONSTANTS.WIDTH, CONSTANTS.HEIGHT);
    }

    context.fillStyle = "rgba(0, 10, 34, 0.58)";
    context.fillRect(0, 0, CONSTANTS.WIDTH, CONSTANTS.HEIGHT);

    context.save();
    for (var i = 0; i < skySpecks.length; i += 1) {
      var speck = skySpecks[i];
      var x = (speck.x + displayTime * speck.speed * 0.02) % (CONSTANTS.WIDTH + 30) - 15;
      context.fillStyle = "rgba(181, 211, 243, " + speck.alpha + ")";
      context.fillRect(Math.round(x), speck.y, speck.length, 1);
    }
    context.restore();

    context.fillStyle = "rgba(1, 8, 26, 0.72)";
    context.fillRect(0, 440, CONSTANTS.WIDTH, 40);
    context.fillStyle = "rgba(140, 177, 220, 0.22)";
    context.fillRect(0, 439, CONSTANTS.WIDTH, 1);

    for (var tile = 0; tile < 40; tile += 1) {
      if (tile % 3 === 0) {
        context.fillStyle = "rgba(120, 155, 199, 0.08)";
        context.fillRect(tile * 16, 456 + (tile % 2) * 7, 8, 2);
      }
    }
  }

  function drawWorld(timestamp) {
    drawObstacle();

    for (var i = 0; i < model.objects.length; i += 1) {
      drawObject(model.objects[i]);
    }

    drawPlayer(timestamp);
    drawEffects();
  }

  function drawObstacle() {
    if (!model.obstacleEnabled) {
      return;
    }

    var obstacle = model.obstacle;
    var x = Math.round(obstacle.x);
    var y = obstacle.y;

    context.fillStyle = "rgba(0, 0, 0, 0.24)";
    context.fillRect(x + 5, y + obstacle.h - 2, obstacle.w, 5);
    context.fillStyle = "#071328";
    context.fillRect(x, y + 5, obstacle.w, obstacle.h - 5);
    context.fillStyle = "#b7c5d8";
    context.fillRect(x + 3, y + 8, obstacle.w - 6, obstacle.h - 11);
    context.fillStyle = "#203958";
    context.fillRect(x + 7, y + 12, obstacle.w - 14, obstacle.h - 19);
    context.fillStyle = "#ffd45a";
    for (var stripe = 0; stripe < 4; stripe += 1) {
      context.fillRect(x + 6 + stripe * 10, y + 9 + (stripe % 2) * 6, 5, 14);
    }
    context.fillStyle = "#020713";
    context.fillRect(x + 5, y + obstacle.h - 5, 9, 5);
    context.fillRect(x + obstacle.w - 14, y + obstacle.h - 5, 9, 5);
  }

  function drawObject(object) {
    if (object.type === TYPES.COIN_1 || object.type === TYPES.COIN_3 || object.type === TYPES.COIN_5) {
      drawCoin(object);
    } else if (object.type === TYPES.STAR) {
      drawStar(object);
    } else {
      drawBomb(object);
    }
  }

  function drawCoin(object) {
    var image = assets.coins[object.type];
    var x = Math.round(object.x);
    var y = Math.round(object.y);

    if (image && image.complete && image.naturalWidth) {
      context.drawImage(image, x, y, object.w, object.h);
      return;
    }

    var value = object.type === TYPES.COIN_1 ? 1 : object.type === TYPES.COIN_3 ? 3 : 5;
    context.fillStyle = "#6d4914";
    context.fillRect(x + 2, y, object.w - 4, object.h);
    context.fillStyle = "#ffd45a";
    context.fillRect(x, y + 3, object.w, object.h - 6);
    context.fillStyle = "#fff2ae";
    context.fillRect(x + 4, y + 6, 3, object.h - 12);
    context.fillStyle = "#15233a";
    context.font = "bold 12px ui-monospace, monospace";
    context.textAlign = "center";
    context.fillText("+" + value, x + object.w / 2, y + object.h / 2 + 4);
  }

  function drawStar(object) {
    var centerX = object.x + object.w / 2;
    var centerY = object.y + object.h / 2;
    var outer = object.w * 0.5;
    var inner = outer * 0.43;

    context.save();
    context.translate(centerX, centerY);
    context.rotate(object.rotation);
    context.shadowColor = "rgba(255, 212, 90, 0.9)";
    context.shadowBlur = 13;
    context.beginPath();
    for (var point = 0; point < 10; point += 1) {
      var radius = point % 2 === 0 ? outer : inner;
      var angle = -Math.PI / 2 + point * Math.PI / 5;
      var px = Math.cos(angle) * radius;
      var py = Math.sin(angle) * radius;
      if (point === 0) {
        context.moveTo(px, py);
      } else {
        context.lineTo(px, py);
      }
    }
    context.closePath();
    context.fillStyle = "#ffd45a";
    context.fill();
    context.shadowBlur = 0;
    context.strokeStyle = "#fff4b4";
    context.lineWidth = 2;
    context.stroke();
    context.fillStyle = "#fff8d2";
    context.fillRect(-2, -8, 4, 4);
    context.restore();
  }

  function drawBomb(object) {
    var x = Math.round(object.x);
    var y = Math.round(object.y);
    var size = object.w;
    var large = object.type === TYPES.LARGE_BOMB;
    var fuseX = x + size * 0.66;

    context.save();
    context.fillStyle = "rgba(0, 0, 0, 0.25)";
    context.fillRect(x + 4, y + size - 1, size - 3, 4);
    context.fillStyle = large ? "#02050c" : "#08101e";
    context.beginPath();
    context.arc(x + size / 2, y + size * 0.58, size * 0.4, 0, Math.PI * 2);
    context.fill();
    context.fillStyle = "#2c405b";
    context.fillRect(x + size * 0.23, y + size * 0.31, size * 0.22, size * 0.11);
    context.strokeStyle = "#a5b4c7";
    context.lineWidth = large ? 4 : 3;
    context.beginPath();
    context.moveTo(fuseX, y + size * 0.25);
    context.lineTo(fuseX + size * 0.08, y + size * 0.08);
    context.stroke();
    context.fillStyle = "#ffd45a";
    context.fillRect(Math.round(fuseX + size * 0.05), y, large ? 5 : 4, large ? 5 : 4);
    if (large) {
      context.strokeStyle = "rgba(255, 212, 90, 0.7)";
      context.lineWidth = 2;
      context.strokeRect(x + 3, y + 3, size - 6, size - 6);
    }
    context.restore();
  }

  function drawPlayer(timestamp) {
    var player = model.player;
    var frameIndex = Math.floor(timestamp / 150) % 2;
    var frames = model.invincible ? assets.playerBoost : assets.player;
    var image = frames[frameIndex];
    var drawWidth = model.invincible ? 52 : 48;
    var drawHeight = model.invincible ? 68 : 72;
    var drawX = player.x + (player.w - drawWidth) / 2;
    var drawY = 440 - drawHeight;
    var flicker = model.hurtCooldown > 0 && Math.floor(model.hurtCooldown / 5) % 2 === 0;

    if (model.invincible) {
      var trailDirection = player.direction > 0 ? -1 : 1;
      context.save();
      context.globalCompositeOperation = "lighter";
      for (var trail = 0; trail < 5; trail += 1) {
        context.globalAlpha = 0.24 - trail * 0.035;
        context.fillStyle = trail % 2 ? "#fff2a8" : "#ffd45a";
        context.fillRect(
          Math.round(drawX + trailDirection * (17 + trail * 13)),
          Math.round(drawY + 18 + (trail % 3) * 11),
          24 - trail * 3,
          3
        );
      }
      context.restore();

      context.save();
      context.globalAlpha = 0.2 + Math.sin(displayTime * 0.012) * 0.07;
      context.strokeStyle = "#ffd45a";
      context.lineWidth = 3;
      context.strokeRect(Math.round(drawX - 6), Math.round(drawY - 4), drawWidth + 12, drawHeight + 8);
      context.restore();
    }

    context.save();
    if (flicker) {
      context.globalAlpha = 0.42;
    }

    if (player.direction < 0) {
      context.translate(drawX + drawWidth, 0);
      context.scale(-1, 1);
      drawX = 0;
    }

    if (image && image.complete && image.naturalWidth) {
      context.drawImage(image, Math.round(drawX), Math.round(drawY), drawWidth, drawHeight);
    } else {
      drawFallbackPlayer(drawX, drawY, drawWidth, drawHeight);
    }
    context.restore();
  }

  function drawFallbackPlayer(x, y, width, height) {
    context.fillStyle = "#f3f5f7";
    context.fillRect(x + 8, y + 7, width - 16, height - 10);
    context.fillRect(x + 4, y + 12, width - 8, 21);
    context.fillStyle = "#f2a134";
    context.fillRect(x + 11, y + 15, width - 22, 14);
    context.fillStyle = "#061126";
    context.fillRect(x + width - 17, y + 18, 4, 4);
    context.fillStyle = "#aee8ff";
    context.fillRect(x + width - 12, y + 38, 7, 13);
  }

  function drawEffects() {
    effects.forEach(function drawEffect(effect) {
      var progress;
      context.save();

      if (effect.type === "label") {
        context.globalAlpha = Math.min(1, effect.life / 200);
        context.fillStyle = "#ffd45a";
        context.font = "900 16px ui-monospace, monospace";
        context.textAlign = "center";
        context.fillText(effect.text, effect.x, effect.y);
      } else if (effect.type === "burst") {
        progress = 1 - effect.life / 720;
        context.globalAlpha = effect.life / 720;
        context.strokeStyle = "#ffd45a";
        context.lineWidth = 3;
        context.beginPath();
        context.arc(effect.x, effect.y, 14 + progress * 55, 0, Math.PI * 2);
        context.stroke();
      } else if (effect.type === "impact") {
        progress = 1 - effect.life / 420;
        context.globalAlpha = effect.life / 420;
        context.strokeStyle = "#f4f7ff";
        context.lineWidth = 3;
        context.beginPath();
        context.moveTo(effect.x - 7 - progress * 12, effect.y - 7);
        context.lineTo(effect.x + 12 + progress * 14, effect.y + 13);
        context.moveTo(effect.x + 12 + progress * 14, effect.y - 7);
        context.lineTo(effect.x - 7 - progress * 12, effect.y + 13);
        context.stroke();
      } else if (effect.type === "deflect") {
        progress = 1 - effect.life / 360;
        context.globalAlpha = effect.life / 360;
        context.strokeStyle = "#ffd45a";
        context.lineWidth = 2;
        context.strokeRect(effect.x - progress * 12, effect.y - progress * 12, 28 + progress * 24, 28 + progress * 24);
      }

      context.restore();
    });
  }

  function drawHud() {
    context.save();
    context.fillStyle = "rgba(1, 8, 26, 0.68)";
    context.fillRect(0, 0, CONSTANTS.WIDTH, 54);
    context.fillStyle = "rgba(183, 211, 244, 0.2)";
    context.fillRect(0, 53, CONSTANTS.WIDTH, 1);

    context.textBaseline = "middle";
    context.fillStyle = "#8fa6c4";
    context.font = "700 10px ui-monospace, monospace";
    context.textAlign = "left";
    context.fillText("SCORE", 20, 15);
    context.fillStyle = "#f7f9ff";
    context.font = "900 23px ui-monospace, monospace";
    context.fillText(String(model.score).padStart(3, "0"), 20, 36);

    context.textAlign = "center";
    context.fillStyle = model.timeLeft <= 10 ? "#ffd45a" : "#f7f9ff";
    context.font = "900 27px ui-monospace, monospace";
    context.fillText(String(model.timeLeft).padStart(2, "0"), CONSTANTS.WIDTH / 2, 29);

    context.textAlign = "right";
    context.fillStyle = "#8fa6c4";
    context.font = "700 10px ui-monospace, monospace";
    context.fillText("HP", CONSTANTS.WIDTH - 20, 15);
    context.fillStyle = "#ffd45a";
    context.font = "900 17px ui-monospace, monospace";
    context.fillText("◆".repeat(model.hp) + "◇".repeat(CONSTANTS.START_HP - model.hp), CONSTANTS.WIDTH - 20, 36);

    if (model.invincible) {
      var meterWidth = Math.round(190 * (model.boostFrames / CONSTANTS.STAR_FRAMES));
      context.fillStyle = "rgba(255, 212, 90, 0.18)";
      context.fillRect(CONSTANTS.WIDTH / 2 - 95, 48, 190, 3);
      context.fillStyle = "#ffd45a";
      context.fillRect(CONSTANTS.WIDTH / 2 - 95, 48, meterWidth, 3);
    }
    context.restore();
  }
})();
