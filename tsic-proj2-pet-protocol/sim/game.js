(() => {
  "use strict";

  const canvas = document.getElementById("game");
  const ctx = canvas.getContext("2d", { alpha: false });
  const statusEl = document.getElementById("sim-status");
  const modeEl = document.getElementById("mode-readout");
  const runEl = document.getElementById("run-readout");
  const homeHoldFill = document.getElementById("home-hold-fill");
  const controlButtons = [...document.querySelectorAll("[data-control]")];
  const QA_MODE = new URLSearchParams(window.location.search).get("qa") === "1";

  const W = 640;
  const H = 480;
  const FPS = 60;
  const STEP_MS = 1000 / FPS;
  const MAX_OBJECTS = 6;
  const TIMER_START = 18;
  const PLAYER_Y = 352;
  const PLAYER_W = 64;
  const PLAYER_H = 64;
  const PLAYER_SPEED = 8;
  const OBJECT_W = 32;
  const OBJECT_H = 32;
  const OBJECT_GROUND_Y = 384;
  const BULLET_W = 6;
  const BULLET_H = 14;
  const BULLET_SPEED = 12;
  const SPAWN_PERIOD = 24;
  const SKILL_CHARGE_MAX = 5;
  const SKILL_DURATION = 3;

  const MODE = Object.freeze({
    TITLE: "title",
    PLAY: "play",
    REWARD: "reward",
    RESULT: "result",
    BOARD: "board",
  });

  const TYPE = Object.freeze({
    COIN_1: 0,
    COIN_3: 1,
    COIN_5: 2,
    MINUS_3: 3,
    MINUS_5: 4,
    TIME: 5,
    CHARGE: 6,
  });

  const COLORS = Object.freeze({
    PAPER: "#e7e4d7",
    PAPER_DEEP: "#c4baa8",
    INK: "#141115",
    PANEL: "#29242b",
    MUTED: "#7b8076",
    RED: "#693c3c",
    YELLOW: "#d4a84f",
    MINT: "#6f9b78",
    BLUE: "#4e759c",
    WHITE: "#f1efe8",
    SKY: "#1a1821",
  });

  const BACKGROUND_RGB = Object.freeze({
    SKY: [0x1a, 0x18, 0x21],
    SKY_SCAN: [0x17, 0x14, 0x1c],
    GOLD: [0xd4, 0xa8, 0x4f],
    CITY: [0x2c, 0x24, 0x31],
    CITY_ALT: [0x37, 0x2b, 0x3b],
    WINDOW: [0xb0, 0x8f, 0x63],
    BRICK: [0x69, 0x3c, 0x3c],
    BRICK_DARK: [0x50, 0x2b, 0x2b],
    CABINET: [0x14, 0x11, 0x15],
  });

  const GLYPH = Object.freeze({
    "0": 0, "1": 1, "2": 2, "3": 3, "4": 4,
    "5": 5, "6": 6, "7": 7, "8": 8, "9": 9,
    " ": 10,
    A: 11, B: 12, C: 13, D: 14, E: 15, F: 16,
    G: 17, H: 18, I: 19, K: 20, L: 21, M: 22,
    N: 23, O: 24, P: 25, R: 26, S: 27, T: 28,
    U: 29, V: 30, J: 31,
  });

  const STAGE_NAMES = ["", "RUSH", "CHAIN", "CODE", "OVERCLOCK"];
  const TECH_NAMES = ["", "BOUNCE", "COUNTER", "OVERCLOCK"];
  const MODE_NAMES = Object.freeze({
    [MODE.TITLE]: "TITLE",
    [MODE.PLAY]: "PLAY",
    [MODE.REWARD]: "STAGE CLEAR",
    [MODE.RESULT]: "RESULT",
    [MODE.BOARD]: "BEST RUNS",
  });

  const ROUTES = Object.freeze({
    1: [
      [2, TYPE.COIN_1], [4, TYPE.COIN_1], [6, TYPE.COIN_3], [8, TYPE.COIN_1],
      [10, TYPE.COIN_5], [8, TYPE.MINUS_3], [6, TYPE.COIN_3], [4, TYPE.CHARGE],
    ],
    2: [
      [3, TYPE.COIN_1], [11, TYPE.COIN_3], [4, TYPE.MINUS_3], [10, TYPE.COIN_1],
      [5, TYPE.COIN_5], [9, TYPE.MINUS_5], [6, TYPE.COIN_3], [8, TYPE.TIME],
    ],
    3: [
      [3, TYPE.COIN_1], [6, TYPE.COIN_3], [9, TYPE.COIN_5], [12, TYPE.MINUS_3],
      [9, TYPE.COIN_1], [6, TYPE.COIN_3], [3, TYPE.COIN_5], [7, TYPE.CHARGE],
    ],
    4: [
      [5, TYPE.MINUS_3], [9, TYPE.MINUS_5], [5, TYPE.COIN_3], [9, TYPE.MINUS_3],
      [7, TYPE.CHARGE], [3, TYPE.COIN_5], [11, TYPE.MINUS_5], [7, TYPE.COIN_5],
    ],
  });

  const OBJECT_ASSETS = [
    "../png/obj_plus1_16.png",
    "../png/obj_plus3_16.png",
    "../png/obj_plus5_16.png",
    "../png/obj_minus3_16.png",
    "../png/obj_minus5_16.png",
    "../png/obj_time_16.png",
    "../png/obj_charge_16.png",
  ];

  const KEY_TO_CONTROL = Object.freeze({
    ArrowLeft: "left",
    KeyA: "left",
    ArrowRight: "right",
    KeyD: "right",
    ArrowUp: "jump",
    KeyW: "jump",
    Space: "jump",
    KeyJ: "fire",
    KeyX: "fire",
    KeyK: "skill",
    KeyC: "skill",
    Enter: "start",
    Escape: "start",
  });

  const held = new Set();
  const pressed = new Set();
  const objectImages = [];
  let playerAtlas = null;
  let fontRows = [];
  let fontReady = false;
  let backgroundCanvas = null;
  let resourcesReady = false;
  let accumulator = 0;
  let lastFrameTime = Date.now();

  ctx.imageSmoothingEnabled = false;

  function clamp(value, min, max) {
    return Math.max(min, Math.min(max, value));
  }

  function pad2(value) {
    return String(Math.max(0, Math.floor(value)) % 100).padStart(2, "0");
  }

  function pad3(value) {
    return String(Math.max(0, Math.floor(value)) % 1000).padStart(3, "0");
  }

  function createGame(ranks = [0, 0, 0]) {
    return {
      mode: MODE.TITLE,
      titleCursor: 0,
      sector: 1,
      timer: TIMER_START,
      score: 0,
      ranks: [...ranks],
      playerX: 288,
      playerY: PLAYER_Y,
      playerDir: 1,
      jumpPhase: 0,
      jumpArmed: true,
      bullet: null,
      objects: Array(MAX_OBJECTS).fill(null),
      spawnCounter: SPAWN_PERIOD,
      routeStep: 0,
      frameCounter: 0,
      skillCharge: 0,
      skillTimer: 0,
      combo: 0,
      codeStep: 0,
      event: null,
      homeHold: 0,
      jumpCount: 0,
      shotCount: 0,
      skillCount: 0,
      frame: 0,
    };
  }

  let game = createGame();

  function isHazard(type) {
    return type === TYPE.MINUS_3 || type === TYPE.MINUS_5;
  }

  function isCoin(type) {
    return type >= TYPE.COIN_1 && type <= TYPE.COIN_5;
  }

  function feverOn() {
    return game.mode === MODE.PLAY && game.sector === 2 && game.combo === 5;
  }

  function skillOn() {
    return game.skillTimer > 0;
  }

  function objectX(object) {
    return 64 + object.lane * 32;
  }

  function releaseAllControls() {
    held.clear();
    pressed.clear();
    controlButtons.forEach((button) => {
      button.classList.remove("is-down");
      button.setAttribute("aria-pressed", "false");
    });
  }

  function setControl(control, isDown) {
    if (!control) return;

    if (isDown) {
      if (!held.has(control)) {
        held.add(control);
        pressed.add(control);
      }
    } else {
      held.delete(control);
    }

    controlButtons
      .filter((button) => button.dataset.control === control)
      .forEach((button) => {
        button.classList.toggle("is-down", isDown);
        button.setAttribute("aria-pressed", isDown ? "true" : "false");
      });
  }

  function setMode(mode) {
    game.mode = mode;
    game.homeHold = 0;
    updateReadouts();
  }

  function resetSimulator() {
    releaseAllControls();
    game = createGame();
    accumulator = 0;
    setMode(MODE.TITLE);
    canvas.focus({ preventScroll: true });
  }

  function returnToTitle() {
    const ranks = game.ranks;
    game = createGame(ranks);
    setMode(MODE.TITLE);
  }

  function startNewRun() {
    const ranks = game.ranks;
    game = createGame(ranks);
    game.mode = MODE.PLAY;
    updateReadouts();
    canvas.focus({ preventScroll: true });
  }

  function continueRun() {
    game.mode = MODE.PLAY;
    game.sector += 1;
    game.timer = TIMER_START;
    game.playerX = 288;
    game.playerY = PLAYER_Y;
    game.playerDir = 1;
    game.jumpPhase = 0;
    game.jumpArmed = true;
    game.bullet = null;
    game.objects.fill(null);
    game.spawnCounter = SPAWN_PERIOD;
    game.routeStep = 0;
    game.frameCounter = 0;
    game.skillTimer = 0;
    game.combo = 0;
    game.codeStep = 0;
    game.event = null;
    updateReadouts();
  }

  function insertScore(score) {
    game.ranks.push(clamp(Math.floor(score), 0, 999));
    game.ranks.sort((a, b) => b - a);
    game.ranks.length = 3;
  }

  function finishStage() {
    game.timer = 0;
    game.objects.fill(null);
    game.playerY = PLAYER_Y;
    game.jumpPhase = 0;
    game.bullet = null;
    game.combo = 0;
    game.codeStep = 0;
    game.event = null;
    game.homeHold = 0;

    if (game.sector < 4) {
      setMode(MODE.REWARD);
    } else {
      insertScore(game.score);
      setMode(MODE.RESULT);
    }
  }

  function setEvent(kind, value, options = {}) {
    game.event = {
      kind,
      value: Math.abs(Math.floor(value)),
      negative: Boolean(options.negative),
      style: options.style || "",
      timer: 30,
    };
  }

  function applyScore(delta, style = "") {
    game.score = clamp(game.score + delta, 0, 1023);
    setEvent("score", delta, { negative: delta < 0, style });
  }

  function findBulletHit() {
    if (!game.bullet) return -1;
    const bullet = game.bullet;

    return game.objects.findIndex((object) => {
      if (!object || !isHazard(object.type)) return false;
      const x = objectX(object);
      return bullet.x < x + OBJECT_W &&
        bullet.x + BULLET_W > x &&
        bullet.y < object.y + OBJECT_H &&
        bullet.y + BULLET_H > object.y;
    });
  }

  function findBodyHit() {
    return game.objects.findIndex((object) => {
      if (!object) return false;
      const hazard = isHazard(object.type);
      const sidePad = hazard ? 12 : 6;
      const topPad = hazard ? 8 : 4;
      const playerLeft = game.playerX + sidePad;
      const playerRight = game.playerX + PLAYER_W - sidePad;
      const playerTop = game.playerY + topPad;
      const playerBottom = game.playerY + PLAYER_H - 4;
      const x = objectX(object);

      return playerLeft < x + OBJECT_W && playerRight > x &&
        playerTop < object.y + OBJECT_H && playerBottom > object.y;
    });
  }

  function findGroundHit() {
    return game.objects.findIndex((object) => object && object.y >= OBJECT_GROUND_Y);
  }

  function handleBulletHit(object) {
    const counter = game.sector >= 3 && object.y >= Math.max(0, game.playerY - 96);
    let delta = counter ? 5 : game.sector === 4 ? 3 : 2;

    if (counter) {
      game.skillCharge = clamp(game.skillCharge + 2, 0, SKILL_CHARGE_MAX);
      game.combo = clamp(game.combo + 2, 0, 5);
    } else {
      game.skillCharge = clamp(game.skillCharge + 1, 0, SKILL_CHARGE_MAX);
    }

    if (skillOn()) delta *= 2;
    applyScore(delta, counter ? "COUNTER" : "");

    if (!skillOn() && !feverOn() && game.sector !== 4) {
      game.bullet = null;
    }
  }

  function handleBodyHit(object) {
    const oldCombo = game.combo;
    const oldCode = game.codeStep;
    const wasFever = game.sector === 2 && oldCombo === 5;
    const descending = game.jumpPhase >= 13;
    const playerBottom = game.playerY + PLAYER_H - 4;
    const stomp = isHazard(object.type) && game.sector >= 2 && descending &&
      playerBottom <= object.y + 16;
    const apex = isCoin(object.type) && game.jumpPhase >= 10 && game.jumpPhase <= 15;
    let delta = 0;
    let coinScore = false;
    let style = "";

    switch (object.type) {
      case TYPE.COIN_1:
        delta = apex ? 3 : 1;
        coinScore = true;
        break;
      case TYPE.COIN_3:
        delta = apex ? 5 : 3;
        coinScore = true;
        break;
      case TYPE.COIN_5:
        delta = apex ? 7 : 5;
        coinScore = true;
        break;
      case TYPE.MINUS_3:
      case TYPE.MINUS_5:
        if (stomp) {
          delta = 3;
          game.combo = clamp(oldCombo + 2, 0, 5);
          style = "BOUNCE";
          game.playerY = Math.max(0, game.playerY - 16);
          game.jumpPhase = 9;
        } else {
          delta = object.type === TYPE.MINUS_3 ? -3 : -5;
          game.combo = 0;
          game.codeStep = 0;
        }
        break;
      case TYPE.TIME:
        game.timer += 3;
        setEvent("time", 3);
        return { stomped: false };
      case TYPE.CHARGE: {
        const before = game.skillCharge;
        game.skillCharge = clamp(game.skillCharge + 1, 0, SKILL_CHARGE_MAX);
        setEvent("energy", game.skillCharge - before);
        return { stomped: false };
      }
      default:
        return { stomped: false };
    }

    if (coinScore && game.sector !== 2 && oldCombo < 5) {
      game.combo = oldCombo + 1;
    }

    if (coinScore && game.sector === 2) {
      delta += oldCombo === 5 ? 4 : oldCombo;
      if (oldCombo < 5) game.combo = oldCombo + 1;
    }

    if (coinScore && game.sector === 3) {
      if (object.type === TYPE.COIN_1) {
        game.codeStep = 1;
      } else if (object.type === TYPE.COIN_3) {
        game.codeStep = oldCode === 1 ? 2 : 0;
      } else if (object.type === TYPE.COIN_5) {
        if (oldCode === 2) delta += 10;
        game.codeStep = 0;
      }
    }

    if (coinScore && (wasFever || game.sector === 4)) delta *= 2;
    if (skillOn() && delta > 0) delta *= 2;
    if (apex) style = "PEAK";
    applyScore(delta, style);
    return { stomped: stomp };
  }

  function spawnObject() {
    const slot = game.objects.findIndex((object) => object === null);
    if (slot < 0) return false;

    const route = ROUTES[game.sector];
    const [lane, type] = route[game.routeStep % route.length];
    game.objects[slot] = { lane, type, y: 0 };
    game.routeStep = (game.routeStep + 1) & 7;
    return true;
  }

  function updatePlayer(stomped) {
    const left = held.has("left") || pressed.has("left");
    const right = held.has("right") || pressed.has("right");

    if (left && !right) {
      game.playerX = Math.max(0, game.playerX - PLAYER_SPEED);
      game.playerDir = 0;
    } else if (right && !left) {
      game.playerX = Math.min(W - PLAYER_W, game.playerX + PLAYER_SPEED);
      game.playerDir = 1;
    }

    if (stomped) return;

    if ((held.has("jump") || pressed.has("jump")) && game.jumpArmed && game.jumpPhase === 0) {
      game.playerY = PLAYER_Y - 8;
      game.jumpPhase = 1;
      game.jumpArmed = false;
      game.jumpCount += 1;
    } else if (game.jumpPhase !== 0) {
      if (game.jumpPhase < 9 && held.has("jump")) {
        game.playerY -= 8;
        game.jumpPhase += 1;
      } else if (game.jumpPhase < 9) {
        game.playerY -= 4;
        game.jumpPhase = 9;
      } else if (game.jumpPhase < 13) {
        game.playerY -= 4;
        game.jumpPhase += 1;
      } else if (game.jumpPhase < 17) {
        game.playerY += 4;
        game.jumpPhase += 1;
      } else if (game.playerY + 8 >= PLAYER_Y || game.jumpPhase === 31) {
        game.playerY = PLAYER_Y;
        game.jumpPhase = 0;
      } else {
        game.playerY += 8;
        game.jumpPhase += 1;
      }
    }
  }

  function updateBullet(wasActiveAtFrameStart) {
    if (game.bullet) {
      if (game.bullet.y <= BULLET_SPEED) {
        game.bullet = null;
      } else {
        game.bullet.y -= BULLET_SPEED;
      }
    }

    if (pressed.has("fire") && !wasActiveAtFrameStart && !game.bullet) {
      game.bullet = {
        x: game.playerX + 29,
        y: Math.max(0, game.playerY - BULLET_H),
      };
      game.shotCount += 1;
    }
  }

  function stepPlay() {
    if (!held.has("jump")) game.jumpArmed = true;

    if (game.event) {
      game.event.timer -= 1;
      if (game.event.timer <= 0) game.event = null;
    }

    if (held.has("start")) {
      game.homeHold += 1;
      if (game.homeHold >= FPS) {
        returnToTitle();
        return;
      }
    } else {
      game.homeHold = 0;
    }

    let skillStarted = false;
    if (pressed.has("skill") && game.sector === 4 &&
      game.skillCharge >= SKILL_CHARGE_MAX && !skillOn()) {
      game.skillCharge = 0;
      game.skillTimer = SKILL_DURATION;
      game.skillCount += 1;
      skillStarted = true;
    }

    const bulletWasActive = Boolean(game.bullet);
    const bulletHit = findBulletHit();
    const bodyHit = findBodyHit();
    const groundHit = findGroundHit();
    let removeIndex = -1;
    let stomped = false;

    if (bulletHit >= 0) {
      removeIndex = bulletHit;
      handleBulletHit(game.objects[bulletHit]);
    } else if (bodyHit >= 0) {
      removeIndex = bodyHit;
      stomped = handleBodyHit(game.objects[bodyHit]).stomped;
    } else if (groundHit >= 0) {
      removeIndex = groundHit;
      if (isCoin(game.objects[groundHit].type)) game.combo = 0;
    }

    if (removeIndex >= 0) game.objects[removeIndex] = null;

    updatePlayer(stomped);
    updateBullet(bulletWasActive);

    const fallStep = 2 + (game.sector === 4 ? 1 : 0) + (skillOn() ? 1 : 0);
    game.objects.forEach((object) => {
      if (object) object.y += fallStep;
    });

    if (game.spawnCounter === 0) {
      if (spawnObject()) game.spawnCounter = SPAWN_PERIOD - (skillOn() ? 8 : 1);
    } else {
      game.spawnCounter -= 1;
    }

    game.frameCounter += 1;
    if (game.frameCounter >= FPS) {
      game.frameCounter = 0;

      if (!skillStarted && game.skillTimer > 0) game.skillTimer -= 1;

      if (game.timer > 1) {
        game.timer -= 1;
      } else {
        finishStage();
      }
    }
  }

  function stepMenu() {
    const gameplayAction = pressed.has("jump") || pressed.has("fire") || pressed.has("skill");
    const action = gameplayAction || pressed.has("start");

    if (game.mode === MODE.TITLE) {
      if (pressed.has("left") || pressed.has("right")) {
        game.titleCursor = game.titleCursor === 0 ? 1 : 0;
      }
      if (action) {
        if (game.titleCursor === 0) startNewRun();
        else setMode(MODE.BOARD);
      }
      return;
    }

    if (game.mode === MODE.BOARD) {
      if (action) returnToTitle();
      return;
    }

    if (game.mode === MODE.REWARD) {
      if (pressed.has("start")) returnToTitle();
      else if (gameplayAction) continueRun();
      return;
    }

    if (game.mode === MODE.RESULT) {
      if (pressed.has("start")) returnToTitle();
      else if (gameplayAction) startNewRun();
    }
  }

  function step() {
    game.frame += 1;
    if (game.mode === MODE.PLAY) stepPlay();
    else stepMenu();
    pressed.clear();
  }

  function measurePixelText(text, scale) {
    if (!text.length) return 0;
    return text.length * 7 * scale - scale;
  }

  function drawPixelText(text, x, y, scale, color) {
    const normalized = String(text).toUpperCase();
    ctx.fillStyle = color;

    if (!fontReady) {
      ctx.save();
      ctx.font = `900 ${Math.max(8, 11 * scale)}px monospace`;
      ctx.textBaseline = "top";
      ctx.fillText(normalized, x, y);
      ctx.restore();
      return;
    }

    for (let index = 0; index < normalized.length; index += 1) {
      const glyph = GLYPH[normalized[index]] ?? GLYPH[" "];
      for (let row = 0; row < 12; row += 1) {
        const bits = fontRows[glyph * 16 + row] || 0;
        for (let column = 0; column < 6; column += 1) {
          if (bits & (1 << (5 - column))) {
            ctx.fillRect(
              Math.floor(x + index * 7 * scale + column * scale),
              Math.floor(y + row * scale),
              scale,
              scale,
            );
          }
        }
      }
    }
  }

  function drawCenteredText(text, centerX, y, scale, color) {
    drawPixelText(text, Math.floor(centerX - measurePixelText(text, scale) / 2), y, scale, color);
  }

  function fill(color, x, y, width, height) {
    ctx.fillStyle = color;
    ctx.fillRect(Math.floor(x), Math.floor(y), Math.floor(width), Math.floor(height));
  }

  function drawBorderedPanel(x, y, width, height, fillColor, borderColor, borderWidth = 4) {
    fill(borderColor, x, y, width, height);
    fill(fillColor, x + borderWidth, y + borderWidth, width - borderWidth * 2, height - borderWidth * 2);
  }

  function drawTopStripe() {
    for (let x = 0; x < W; x += 32) {
      fill(x & 32 ? COLORS.YELLOW : COLORS.RED, x, 0, 16, 12);
      fill(COLORS.PANEL, x + 16, 0, 16, 12);
    }
  }

  function drawTitleButton(x, y, width, height, label, selected) {
    fill(COLORS.INK, x + 6, y + 6, width, height);
    drawBorderedPanel(
      x,
      y,
      width,
      height,
      selected ? COLORS.YELLOW : COLORS.PANEL,
      selected ? COLORS.RED : COLORS.MUTED,
      4,
    );
    drawCenteredText(label, x + width / 2, y + 20, 2, selected ? COLORS.INK : COLORS.PAPER);
  }

  function drawPlayerSprite(x, y, size, frame, direction = 1) {
    if (!playerAtlas) {
      fill(COLORS.PAPER, x + size * 0.35, y + size * 0.2, size * 0.3, size * 0.65);
      fill(COLORS.INK, x + size * 0.28, y + size * 0.1, size * 0.44, size * 0.25);
      return;
    }

    ctx.save();
    ctx.imageSmoothingEnabled = false;
    if (direction) {
      ctx.drawImage(playerAtlas, frame * 32, 0, 32, 32, x, y, size, size);
    } else {
      ctx.translate(x + size, 0);
      ctx.scale(-1, 1);
      ctx.drawImage(playerAtlas, frame * 32, 0, 32, 32, 0, y, size, size);
    }
    ctx.restore();
  }

  function drawTitle() {
    fill(COLORS.INK, 0, 0, W, H);
    drawTopStripe();
    fill(COLORS.PANEL, 0, 424, W, 56);
    fill(COLORS.YELLOW, 0, 0, 4, H);
    fill(COLORS.YELLOW, 636, 0, 4, H);
    fill(COLORS.YELLOW, 0, 476, W, 4);

    fill(COLORS.RED, 34, 42, 380, 190);
    drawBorderedPanel(24, 32, 380, 190, COLORS.PANEL, COLORS.YELLOW, 4);
    fill(COLORS.RED, 44, 182, 160, 36);

    drawPixelText("TSIC", 52, 58, 4, COLORS.PAPER);
    drawPixelText("PROJECT", 52, 118, 4, COLORS.YELLOW);
    drawPixelText("SKILL RUN", 58, 190, 2, COLORS.PAPER);
    drawPixelText("26", 536, 24, 4, COLORS.YELLOW);

    fill(COLORS.RED, 450, 94, 170, 244);
    drawBorderedPanel(440, 84, 170, 244, COLORS.PANEL, COLORS.YELLOW, 4);
    drawBorderedPanel(458, 132, 134, 154, COLORS.INK, COLORS.BLUE, 4);
    drawPlayerSprite(462, 144, 128, 0, 1);
    fill(COLORS.YELLOW, 492, 298, 16, 16);
    fill(COLORS.MINT, 522, 298, 16, 16);

    drawTitleButton(44, 340, 196, 64, "PRESS ACTION", game.titleCursor === 0);
    drawTitleButton(260, 340, 120, 64, "BEST", game.titleCursor === 1);
  }

  function drawObjects() {
    game.objects.forEach((object) => {
      if (!object) return;
      const image = objectImages[object.type];
      const x = objectX(object);
      if (image) {
        ctx.drawImage(image, x, Math.floor(object.y), OBJECT_W, OBJECT_H);
      } else {
        const fallback = isHazard(object.type) ? COLORS.RED : COLORS.YELLOW;
        drawBorderedPanel(x, object.y, OBJECT_W, OBJECT_H, COLORS.PANEL, fallback, 3);
      }
    });
  }

  function drawBullet() {
    if (!game.bullet) return;
    fill("#edbd48", game.bullet.x, game.bullet.y, BULLET_W, BULLET_H);
    fill("#fffaf0", game.bullet.x + 2, game.bullet.y, 2, BULLET_H);
  }

  function drawPlayer() {
    const moving = held.has("left") !== held.has("right");
    const frame = skillOn() ? 3 :
      game.playerY !== PLAYER_Y ? 2 :
      moving && ((game.playerX >> 4) & 1) ? 1 : 0;
    drawPlayerSprite(game.playerX, game.playerY, PLAYER_W, frame, game.playerDir);
  }

  function drawProgressSlots() {
    const visibleSlots = game.sector === 3 ? 3 : 5;
    for (let index = 0; index < visibleSlots; index += 1) {
      const x = 256 + index * 64;
      const active = game.sector === 3 ? game.codeStep > index : game.combo > index;
      const activeColor = game.sector === 3 ? COLORS.MINT : game.combo === 5 ? COLORS.RED : COLORS.YELLOW;
      drawBorderedPanel(x, 450, 60, 18, active ? activeColor : COLORS.PANEL, COLORS.MUTED, 4);
    }
  }

  function feedbackColor(event) {
    if (event.kind === "time") return COLORS.BLUE;
    if (event.kind === "energy") return COLORS.YELLOW;
    return event.negative ? COLORS.RED : COLORS.MINT;
  }

  function drawEventPlate() {
    const event = game.event;
    if (!event) return;
    const color = feedbackColor(event);

    drawBorderedPanel(256, 128, 128, 32, COLORS.INK, color, 4);

    if (event.kind === "time") drawPixelText("T", 288, 132, 2, color);
    if (event.kind === "energy") drawPixelText("E", 288, 132, 2, color);

    fill(color, 307, 142, 10, 4);
    if (!event.negative) fill(color, 310, 137, 4, 14);
    drawPixelText(pad2(event.value), 320, 132, 2, color);

    if (event.style) {
      drawBorderedPanel(250, 70, 140, 36, COLORS.INK, COLORS.RED, 4);
      drawCenteredText(event.style, 320, 76, 2, COLORS.YELLOW);
    }

    if (event.kind === "score" && event.negative && event.timer > 24) {
      fill(COLORS.RED, 0, 64, 6, 352);
      fill(COLORS.RED, 634, 64, 6, 352);
    }
  }

  function drawSkillBorder() {
    if (!skillOn()) return;
    for (let x = 0; x < W; x += 16) {
      fill((x >> 4) & 1 ? COLORS.YELLOW : COLORS.RED, x, 64, 16, 8);
      fill((x >> 4) & 1 ? COLORS.RED : COLORS.YELLOW, x, 408, 16, 8);
    }
    fill(COLORS.RED, 0, 64, 8, 352);
    fill(COLORS.YELLOW, 632, 64, 8, 352);
  }

  function drawPlayHud() {
    const scoreFlash = game.event && game.event.timer > 24 && game.event.kind === "score";
    const scoreColor = scoreFlash ? feedbackColor(game.event) : COLORS.YELLOW;

    fill(COLORS.INK, 0, 0, W, 64);
    fill(COLORS.YELLOW, 0, 60, W, 4);
    fill(COLORS.INK, 0, 416, W, 64);
    fill(COLORS.YELLOW, 0, 416, W, 4);
    [132, 302, 472].forEach((x) => fill(COLORS.MUTED, x, 0, 1, 60));

    drawPixelText(STAGE_NAMES[game.sector], 16, 7, 1, game.sector === 2 && feverOn() ? COLORS.YELLOW : COLORS.PAPER);
    drawPixelText(String(game.sector), 16, 27, 2, COLORS.MINT);
    drawPixelText("SCORE", 150, 7, 1, COLORS.MUTED);
    drawPixelText(pad3(game.score), 150, 27, 2, scoreColor);
    drawPixelText("BEST", 320, 7, 1, COLORS.MUTED);
    drawPixelText(pad3(game.ranks[0]), 320, 27, 2, COLORS.PAPER);
    drawPixelText("TIME", 500, 7, 1, COLORS.MUTED);
    drawPixelText(pad3(game.timer), 500, 27, 2, COLORS.PAPER);

    drawBorderedPanel(16, 428, 608, 14, COLORS.PANEL, COLORS.MUTED, 3);
    for (let index = 0; index < game.skillCharge; index += 1) {
      fill(COLORS.MINT, 22 + index * 119, 432, 110, 6);
    }

    drawBorderedPanel(12, 446, 92, 28, skillOn() ? COLORS.YELLOW : COLORS.RED, COLORS.MUTED, 2);
    drawPixelText("OVER", 18, 452, 1, skillOn() ? COLORS.INK : COLORS.PAPER);
    drawPixelText("COMBO", 116, 452, 1, COLORS.MUTED);
    drawPixelText(String(game.combo), 158, 452, 1, COLORS.YELLOW);
    drawProgressSlots();
  }

  function drawPlay() {
    if (backgroundCanvas) ctx.drawImage(backgroundCanvas, 0, 0);
    else fill(COLORS.SKY, 0, 0, W, H);
    drawObjects();
    drawBullet();
    drawPlayer();
    drawPlayHud();
    drawSkillBorder();
    drawEventPlate();
  }

  function drawReward() {
    const tech = TECH_NAMES[game.sector] || "OVERCLOCK";
    fill(COLORS.INK, 0, 0, W, H);
    drawTopStripe();
    fill(COLORS.YELLOW, 0, 0, 4, H);
    fill(COLORS.YELLOW, 636, 0, 4, H);
    fill(COLORS.YELLOW, 0, 476, W, 4);

    drawCenteredText("STAGE CLEAR", 320, 48, 4, COLORS.PAPER);
    fill(COLORS.RED, 122, 146, 416, 184);
    drawBorderedPanel(112, 136, 416, 184, COLORS.PANEL, COLORS.YELLOW, 4);
    drawCenteredText("TECH ONLINE", 320, 168, 2, COLORS.MINT);
    drawCenteredText(tech, 320, 232, 4, COLORS.YELLOW);

    for (let index = 0; index < 4; index += 1) {
      fill(game.sector > index ? COLORS.MINT : COLORS.PANEL, 190 + index * 68, 344, 52, 16);
    }

    fill(COLORS.RED, 254, 396, 144, 52);
    drawBorderedPanel(248, 390, 144, 52, COLORS.YELLOW, COLORS.PAPER, 4);
    drawCenteredText("CONTINUE", 320, 408, 2, COLORS.INK);
  }

  function gradeForScore(score) {
    if (score >= 200) return "S";
    if (score >= 120) return "A";
    if (score >= 70) return "B";
    if (score >= 30) return "C";
    return "D";
  }

  function drawResult() {
    const grade = gradeForScore(game.score);
    const gradeColor = game.score >= 200 ? COLORS.RED :
      game.score >= 120 ? COLORS.MINT :
      game.score >= 70 ? COLORS.BLUE :
      game.score >= 30 ? COLORS.PANEL : COLORS.RED;

    fill(COLORS.INK, 0, 0, W, H);
    fill(COLORS.YELLOW, 0, 0, 4, H);
    fill(COLORS.YELLOW, 636, 0, 4, H);
    fill(COLORS.YELLOW, 0, 476, W, 4);
    drawBorderedPanel(28, 36, 190, 326, gradeColor, COLORS.YELLOW, 4);
    drawCenteredText("GRADE", 123, 82, 2, COLORS.PAPER);
    drawCenteredText(grade, 123, 150, 8, COLORS.PAPER);

    drawPixelText("RUN COMPLETE", 248, 54, 4, COLORS.PAPER);
    drawPixelText("SCORE", 258, 154, 1, COLORS.MUTED);
    drawPixelText(pad3(game.score), 258, 178, 4, COLORS.YELLOW);
    drawPixelText("BEST", 258, 260, 1, COLORS.MUTED);
    drawPixelText(pad3(game.ranks[0]), 258, 284, 4, COLORS.PAPER);

    fill(COLORS.INK, 286, 386, 182, 46);
    drawBorderedPanel(280, 380, 182, 46, COLORS.RED, COLORS.YELLOW, 3);
    drawCenteredText("PRESS ACTION", 371, 394, 2, COLORS.PAPER);
  }

  function drawBoard() {
    fill(COLORS.INK, 0, 0, W, H);
    fill(COLORS.RED, 0, 0, 16, 136);
    fill(COLORS.YELLOW, 0, 0, 4, H);
    fill(COLORS.YELLOW, 636, 0, 4, H);
    fill(COLORS.YELLOW, 0, 476, W, 4);
    drawCenteredText("BEST RUN", 320, 70, 4, COLORS.PAPER);

    const rowColors = [COLORS.YELLOW, COLORS.PAPER, COLORS.RED];
    game.ranks.forEach((score, index) => {
      const y = 136 + index * 64;
      drawPixelText(String(index + 1), 192, y, 4, rowColors[index]);
      drawPixelText(pad3(score), 256, y, 4, rowColors[index]);
    });

    fill(COLORS.INK, 238, 358, 188, 46);
    drawBorderedPanel(232, 352, 188, 46, COLORS.RED, COLORS.YELLOW, 3);
    drawCenteredText("PRESS ACTION", 326, 366, 2, COLORS.PAPER);
  }

  function drawLoading() {
    fill(COLORS.INK, 0, 0, W, H);
    fill(COLORS.YELLOW, 0, 0, W, 8);
    ctx.fillStyle = COLORS.PAPER;
    ctx.font = "900 28px monospace";
    ctx.textBaseline = "top";
    ctx.fillText("TSIC PROJECT", 32, 48);
    ctx.fillStyle = COLORS.MINT;
    ctx.font = "700 16px monospace";
    ctx.fillText("LOADING FPGA MODEL", 32, 92);
  }

  function render() {
    ctx.imageSmoothingEnabled = false;
    if (!resourcesReady) {
      drawLoading();
      return;
    }

    switch (game.mode) {
      case MODE.PLAY:
        drawPlay();
        break;
      case MODE.REWARD:
        drawReward();
        break;
      case MODE.RESULT:
        drawResult();
        break;
      case MODE.BOARD:
        drawBoard();
        break;
      default:
        drawTitle();
        break;
    }

    updateReadouts();
  }

  function updateReadouts() {
    modeEl.textContent = MODE_NAMES[game.mode] || "TITLE";
    runEl.textContent = `S${game.sector} / ${pad3(game.timer)} / ${pad3(game.score)}`;
    statusEl.textContent = resourcesReady ? "MODEL / 60 HZ" : "LOADING";
    homeHoldFill.style.width = `${clamp(game.homeHold / FPS, 0, 1) * 100}%`;
    Object.assign(canvas.dataset, {
      mode: game.mode,
      sector: String(game.sector),
      timer: String(game.timer),
      score: String(game.score),
      playerX: String(game.playerX),
      playerY: String(game.playerY),
      jumpPhase: String(game.jumpPhase),
      bullet: game.bullet ? "1" : "0",
      objectCount: String(game.objects.filter(Boolean).length),
      skillCharge: String(game.skillCharge),
      skillTimer: String(game.skillTimer),
      combo: String(game.combo),
      codeStep: String(game.codeStep),
      jumpCount: String(game.jumpCount),
      shotCount: String(game.shotCount),
      skillCount: String(game.skillCount),
      frame: String(game.frame),
      frameCounter: String(game.frameCounter),
      ranks: game.ranks.join(","),
    });
  }

  function createBackground() {
    const offscreen = document.createElement("canvas");
    offscreen.width = W;
    offscreen.height = H;
    const backgroundContext = offscreen.getContext("2d", { alpha: false });
    const image = backgroundContext.createImageData(W, H);

    for (let y = 0; y < H; y += 1) {
      for (let x = 0; x < W; x += 1) {
        const cityHigh = (x & 0xe0) === 0xe0 ||
          Boolean((x & 0x80) && !(x & 0x40) && (x & 0x20));
        const cityMid = Boolean(((x >> 6) & 1) ^ ((x >> 5) & 1));
        const inCity = y < 352 && (y >= 288 || (y >= 240 && cityMid) || (y >= 192 && cityHigh));
        const cityEdge = inCity && (x & 31) === 0;
        const cityWindow = inCity && !cityEdge &&
          ((((x >> 2) & 7) === 2) || (((x >> 2) & 7) === 5)) &&
          (((y >> 2) & 7) === 3) && Boolean(((x >> 8) & 1) ^ ((y >> 5) & 1));
        const star = !inCity && y < 352 && (x & 63) === 13 && (y & 63) === 17 && Boolean(x & 0x100);
        const inFloor = y >= 352 && y < 416;
        const brickRow = Boolean(y & 8);
        const brickMortarY = (y & 7) === 0;
        const brickMortarX = brickRow ? (x & 31) === 0 : (x & 31) === 16;
        const cabinetEdge = x < 8 || x >= 632 || y === 415;
        let color = (y & 7) === 0 ? BACKGROUND_RGB.SKY_SCAN : BACKGROUND_RGB.SKY;

        if (star) color = BACKGROUND_RGB.GOLD;
        if (inCity) {
          color = x & 32 ? BACKGROUND_RGB.CITY_ALT : BACKGROUND_RGB.CITY;
          if (cityEdge) color = BACKGROUND_RGB.CABINET;
          else if (cityWindow) color = BACKGROUND_RGB.WINDOW;
        }
        if (inFloor) {
          color = Boolean(brickRow ^ Boolean(x & 32)) ? BACKGROUND_RGB.BRICK : BACKGROUND_RGB.BRICK_DARK;
          if (brickMortarY || brickMortarX) color = BACKGROUND_RGB.CABINET;
        }
        if (cabinetEdge) color = BACKGROUND_RGB.CABINET;

        const offset = (y * W + x) * 4;
        image.data[offset] = color[0];
        image.data[offset + 1] = color[1];
        image.data[offset + 2] = color[2];
        image.data[offset + 3] = 255;
      }
    }

    backgroundContext.putImageData(image, 0, 0);
    backgroundCanvas = offscreen;
  }

  function loadImage(path) {
    return new Promise((resolve) => {
      const image = new Image();
      image.onload = () => resolve(image);
      image.onerror = () => resolve(null);
      image.src = path;
    });
  }

  async function loadResources() {
    createBackground();

    const fontPromise = fetch("../src/assets/theme_font.mem")
      .then((response) => {
        if (!response.ok) throw new Error("font fetch failed");
        return response.text();
      })
      .then((text) => {
        const rows = text
          .split(/\s+/)
          .filter((value) => /^[0-9a-f]+$/i.test(value))
          .map((value) => Number.parseInt(value, 16));
        if (rows.length >= 512) {
          fontRows = rows;
          fontReady = true;
        }
      })
      .catch(() => {
        fontReady = false;
      });

    const loadedObjects = await Promise.all(OBJECT_ASSETS.map(loadImage));
    loadedObjects.forEach((image, index) => {
      objectImages[index] = image;
    });
    playerAtlas = await loadImage("../png/player_arcade_4x32.png");
    await fontPromise;
    resourcesReady = true;
    updateReadouts();
  }

  function tapControl(control) {
    setControl(control, true);
    step();
    setControl(control, false);
  }

  function canvasCoordinates(event) {
    const rect = canvas.getBoundingClientRect();
    return {
      x: (event.clientX - rect.left) * W / rect.width,
      y: (event.clientY - rect.top) * H / rect.height,
    };
  }

  function handleCanvasPointer(event) {
    canvas.focus({ preventScroll: true });
    const point = canvasCoordinates(event);

    if (game.mode === MODE.TITLE && point.y >= 330 && point.y <= 414) {
      if (point.x >= 36 && point.x <= 248) {
        game.titleCursor = 0;
        tapControl("jump");
      } else if (point.x >= 252 && point.x <= 390) {
        game.titleCursor = 1;
        tapControl("jump");
      }
    } else if (game.mode === MODE.REWARD && point.y >= 382 && point.y <= 452) {
      tapControl("jump");
    } else if (game.mode === MODE.RESULT && point.y >= 370 && point.y <= 442) {
      tapControl("jump");
    } else if (game.mode === MODE.BOARD) {
      tapControl("jump");
    }
  }

  function bindInputs() {
    window.addEventListener("keydown", (event) => {
      if (QA_MODE && (event.code === "F7" || event.code === "F8")) {
        event.preventDefault();
        let guard = event.code === "F7" ? FPS : FPS * 60 * 10;
        do {
          step();
          guard -= 1;
        } while (game.mode === MODE.PLAY && guard > 0);
        render();
        return;
      }

      const control = KEY_TO_CONTROL[event.code];
      if (!control) return;
      event.preventDefault();
      setControl(control, true);
    });

    window.addEventListener("keyup", (event) => {
      const control = KEY_TO_CONTROL[event.code];
      if (!control) return;
      event.preventDefault();
      setControl(control, false);
    });

    window.addEventListener("blur", releaseAllControls);
    document.addEventListener("visibilitychange", () => {
      if (document.hidden) releaseAllControls();
    });

    controlButtons.forEach((button) => {
      const control = button.dataset.control;
      const release = () => setControl(control, false);

      button.addEventListener("pointerdown", (event) => {
        event.preventDefault();
        button.setPointerCapture(event.pointerId);
        setControl(control, true);
        canvas.focus({ preventScroll: true });
      });
      button.addEventListener("pointerup", release);
      button.addEventListener("pointercancel", release);
      button.addEventListener("lostpointercapture", release);
    });

    canvas.addEventListener("pointerdown", handleCanvasPointer);
    document.getElementById("reset-button").addEventListener("click", resetSimulator);
  }

  function loop() {
    const now = Date.now();
    const elapsed = Math.min(100, now - lastFrameTime);
    lastFrameTime = now;
    accumulator += elapsed;

    while (accumulator >= STEP_MS) {
      step();
      accumulator -= STEP_MS;
    }

    render();
    requestAnimationFrame(loop);
  }

  window.__TSIC_SIM__ = {
    snapshot() {
      return {
        mode: game.mode,
        sector: game.sector,
        timer: game.timer,
        score: game.score,
        ranks: [...game.ranks],
        playerX: game.playerX,
        playerY: game.playerY,
        jumpPhase: game.jumpPhase,
        bullet: game.bullet ? { ...game.bullet } : null,
        objectCount: game.objects.filter(Boolean).length,
        skillCharge: game.skillCharge,
        skillTimer: game.skillTimer,
        combo: game.combo,
        codeStep: game.codeStep,
        event: game.event ? { ...game.event } : null,
      };
    },
    press(control) {
      setControl(control, true);
    },
    release(control) {
      setControl(control, false);
    },
    tap(control) {
      tapControl(control);
    },
    advance(frames = 1) {
      for (let index = 0; index < frames; index += 1) step();
      render();
      return this.snapshot();
    },
    startStage(sector) {
      startNewRun();
      game.sector = clamp(Math.floor(sector), 1, 4);
      game.routeStep = 0;
      render();
      return this.snapshot();
    },
    setState(patch) {
      Object.assign(game, patch);
      render();
      return this.snapshot();
    },
    spawn(type, lane, y = 0) {
      const slot = game.objects.findIndex((object) => object === null);
      if (slot >= 0) game.objects[slot] = { type, lane, y };
      render();
      return slot;
    },
    reset: resetSimulator,
  };

  bindInputs();
  drawLoading();
  loadResources().finally(() => {
    lastFrameTime = Date.now();
    if (QA_MODE) render();
    else requestAnimationFrame(loop);
  });
})();
