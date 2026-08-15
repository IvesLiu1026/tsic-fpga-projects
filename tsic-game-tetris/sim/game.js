(() => {
  "use strict";

  const {
    Engine,
    STATE,
    TYPES,
    shapeCells,
  } = window.TsicTetrisEngine;

  const canvas = document.getElementById("game");
  const ctx = canvas.getContext("2d", { alpha: false });
  ctx.imageSmoothingEnabled = false;

  const WIDTH = 640;
  const HEIGHT = 480;
  const BOARD_X = 176;
  const BOARD_Y = 96;
  const CELL = 16;
  const FRAME_MS = 1000 / 60;

  // Verilog constants are BGR888; these are their displayed RGB equivalents.
  const COLOR = Object.freeze({
    black: "#07090f",
    scan: "#090c13",
    deep: "#0b1017",
    floor: "#0f131e",
    rail: "#131728",
    grid: "#27304b",
    horizon: "#302c49",
    star: "#557f8d",
    white: "#daf3ff",
    cyan: "#35dff5",
    pink: "#ff34c6",
    ghost: "#48606a",
  });

  const PALETTE = Object.freeze([
    COLOR.black,
    "#27e6f2",
    "#4d7cfe",
    "#ff9f43",
    "#ffe66d",
    "#2de2a6",
    "#c95bff",
    "#ff4d6d",
    COLOR.ghost,
    COLOR.white,
    COLOR.cyan,
    COLOR.pink,
    COLOR.grid,
    COLOR.rail,
    COLOR.deep,
    COLOR.black,
  ]);

  const GLYPH_SLOT = Object.freeze({
    "0": 0, "1": 1, "2": 2, "3": 3, "4": 4,
    "5": 5, "6": 6, "7": 7, "8": 8, "9": 9,
    A: 10, B: 11, C: 12, D: 13, E: 14, G: 15,
    H: 16, I: 17, L: 18, M: 19, N: 20, O: 21,
    P: 22, R: 23, S: 24, T: 25, U: 26, V: 27,
    F: 28, X: 29, Z: 30, " ": 31,
  });

  const engine = new Engine();
  const simulator = document.querySelector(".simulator");
  const background = document.createElement("canvas");
  background.width = WIDTH;
  background.height = HEIGHT;
  const bg = background.getContext("2d", { alpha: false });
  let fontRows = Array(256).fill(0);
  let lastState = engine.state;
  let lastTimestamp = performance.now();
  let accumulator = 0;
  const heldKeys = new Map();
  const activePointers = new Map();
  const pendingReleases = new Set();
  const pressedAtTick = Array(6).fill(-1);
  let engineTickSerial = 0;

  function fillRect(target, color, x, y, width, height) {
    target.fillStyle = color;
    target.fillRect(x, y, width, height);
  }

  function buildStaticBackground() {
    for (let y = 0; y < HEIGHT; y += 1) {
      fillRect(bg, (y & 7) === 0 ? COLOR.scan : COLOR.black, 0, y, WIDTH, 1);
    }

    for (let y = 0; y < 430; y += 1) {
      for (let x = 0; x < WIDTH; x += 4) {
        if ((((x >>> 2) & 0x3f) ^ ((y >>> 2) & 0x3f)) === 0x25) {
          fillRect(bg, (x & 0x100) ? COLOR.star : COLOR.pink, x, y, 1, 1);
        }
      }
    }

    for (let y = 430; y < HEIGHT; y += 1) {
      const floorColor = (y & 8) ? COLOR.deep : COLOR.floor;
      fillRect(bg, floorColor, 0, y, WIDTH, 1);
      const perspective = (480 - y) >>> 1;
      for (let x = 0; x < WIDTH; x += 1) {
        if ((y & 15) === 0 || (((x - 320) & perspective) === 0)) {
          fillRect(bg, COLOR.horizon, x, y, 1, 1);
        }
      }
    }

    fillRect(bg, COLOR.rail, 0, 0, 8, HEIGHT);
    fillRect(bg, COLOR.rail, 632, 0, 8, HEIGHT);
    fillRect(bg, COLOR.rail, 0, 0, WIDTH, 8);
    fillRect(bg, COLOR.rail, 0, 472, WIDTH, 8);

    for (let y = 18; y < 68; y += 1) {
      fillRect(bg, (y & 7) === 0 ? COLOR.rail : COLOR.deep, 24, y, 592, 1);
    }
    fillRect(bg, COLOR.cyan, 24, 18, 592, 1);
    fillRect(bg, COLOR.pink, 24, 67, 592, 1);

    fillRect(bg, COLOR.pink, BOARD_X - 8, BOARD_Y - 8, 176, 336);
    fillRect(bg, COLOR.cyan, BOARD_X - 5, BOARD_Y - 5, 170, 330);
    fillRect(bg, COLOR.deep, BOARD_X - 2, BOARD_Y - 2, 164, 324);

    for (let row = 0; row < 20; row += 1) {
      for (let col = 0; col < 10; col += 1) {
        const x = BOARD_X + col * CELL;
        const y = BOARD_Y + row * CELL;
        fillRect(bg, COLOR.scan, x, y, CELL, CELL);
        fillRect(bg, COLOR.rail, x, y, CELL, 1);
        fillRect(bg, COLOR.rail, x, y, 1, CELL);
      }
    }

    strokeSinglePixelPanel(bg, 368, 88, 216, 336);
    strokeSinglePixelPanel(bg, 56, 88, 104, 128);
  }

  function strokeSinglePixelPanel(target, x, y, width, height) {
    fillRect(target, COLOR.horizon, x, y, width, 1);
    fillRect(target, COLOR.horizon, x, y + height - 1, width, 1);
    fillRect(target, COLOR.horizon, x, y, 1, height);
    fillRect(target, COLOR.horizon, x + width - 1, y, 1, height);
  }

  async function loadFont() {
    try {
      const response = await fetch("font5x7.mem", { cache: "no-store" });
      if (!response.ok) throw new Error(`font HTTP ${response.status}`);
      const parsed = (await response.text())
        .trimEnd()
        .split(/\s+/)
        .map((row) => Number.parseInt(row, 2));
      if (parsed.length !== 256 || parsed.some((row) => !Number.isFinite(row))) {
        throw new Error("font row count mismatch");
      }
      fontRows = parsed;
    } catch (error) {
      console.warn("FPGA font ROM could not be loaded; game logic remains available.", error);
    }
  }

  function drawGlyph(character, x, y, scale = 1, color = COLOR.white) {
    const slot = GLYPH_SLOT[character] ?? 31;
    if (slot === 31) return;
    ctx.fillStyle = color;
    for (let row = 0; row < 7; row += 1) {
      const bits = fontRows[slot * 8 + row] || 0;
      for (let col = 0; col < 5; col += 1) {
        if (bits & (1 << (4 - col))) {
          ctx.fillRect(x + col * scale, y + row * scale, scale, scale);
        }
      }
    }
  }

  function drawText(text, x, y, scale = 1, pitch = 8, color = COLOR.white) {
    [...text].forEach((character, index) => {
      drawGlyph(character, x + index * pitch, y, scale, color);
    });
  }

  function fixedDigits(value, count) {
    return String(Math.max(0, Math.floor(value))).padStart(count, "0").slice(-count);
  }

  function settledPalette(x, y) {
    const hash = (x & 7) ^ (y & 7) ^ (((y & 1) << 2) | (x & 3));
    return hash === 0 ? 7 : hash;
  }

  function drawNormalCell(x, y, paletteIndex) {
    fillRect(ctx, PALETTE[paletteIndex], x, y, CELL, CELL);
    fillRect(ctx, COLOR.rail, x, y, CELL, 1);
    fillRect(ctx, COLOR.rail, x, y + 15, CELL, 1);
    fillRect(ctx, COLOR.rail, x, y, 1, CELL);
    fillRect(ctx, COLOR.rail, x + 15, y, 1, CELL);
    fillRect(ctx, COLOR.white, x + 1, y + 1, 14, 1);
    fillRect(ctx, COLOR.white, x + 1, y + 1, 1, 14);
  }

  function drawGhostCell(x, y) {
    fillRect(ctx, COLOR.deep, x, y, CELL, CELL);
    fillRect(ctx, COLOR.ghost, x, y, CELL, 2);
    fillRect(ctx, COLOR.ghost, x, y + 14, CELL, 2);
    fillRect(ctx, COLOR.ghost, x, y, 2, CELL);
    fillRect(ctx, COLOR.ghost, x + 14, y, 2, CELL);
  }

  function drawPreviewCell(x, y, paletteIndex) {
    fillRect(ctx, PALETTE[paletteIndex], x, y, CELL, CELL);
    fillRect(ctx, COLOR.rail, x, y, CELL, 1);
    fillRect(ctx, COLOR.rail, x, y + 15, CELL, 1);
    fillRect(ctx, COLOR.rail, x, y, 1, CELL);
    fillRect(ctx, COLOR.rail, x + 15, y, 1, CELL);
  }

  function coordinateSet(piece, yOverride = null) {
    if (!piece) return new Set();
    const y = yOverride === null ? piece.y : yOverride;
    return new Set(shapeCells(piece.type, piece.rot, piece.x, y).map(([x, row]) => `${x},${row}`));
  }

  function drawPlayfield() {
    const showPiece = engine.state !== STATE.ATTRACT && engine.state !== STATE.GAMEOVER;
    const active = showPiece ? coordinateSet(engine.current) : new Set();
    const ghost = showPiece ? coordinateSet(engine.current, engine.ghostY()) : new Set();
    const clearing = new Set(engine.clearRows);

    for (let row = 0; row < 20; row += 1) {
      for (let col = 0; col < 10; col += 1) {
        const key = `${col},${row}`;
        let cellIndex = engine.state === STATE.ATTRACT || !engine.board[row][col]
          ? 0
          : settledPalette(col, row);
        if (active.has(key)) cellIndex = engine.current.type + 1;
        else if (cellIndex === 0 && ghost.has(key)) cellIndex = 8;
        if (engine.state === STATE.CLEAR && clearing.has(row)) {
          cellIndex = (engine.clearPhase & 1) ? 9 : 10;
        }
        if (cellIndex === 8) drawGhostCell(BOARD_X + col * CELL, BOARD_Y + row * CELL);
        else if (cellIndex !== 0) drawNormalCell(BOARD_X + col * CELL, BOARD_Y + row * CELL, cellIndex);
      }
    }
  }

  function drawPreview(pieceType, originX, originY, dimmed = false) {
    const paletteIndex = dimmed ? 8 : pieceType + 1;
    for (const [x, y] of shapeCells(pieceType, 0, originX / CELL, originY / CELL)) {
      drawPreviewCell(x * CELL, y * CELL, paletteIndex);
    }
  }

  function drawHud() {
    drawText("NEXT", 384, 104);
    drawText("HOLD", 72, 104);
    drawText("SCORE", 384, 216);
    drawText(fixedDigits(engine.score, 7), 384, 232);
    drawText("LEVEL", 384, 264);
    drawText(fixedDigits(engine.level, 2), 384, 280);
    drawText("LINES", 456, 264);
    drawText(fixedDigits(engine.lines, 3), 456, 280);
    drawText("HIGH", 384, 312);
    drawText(fixedDigits(engine.highScore, 7), 384, 328);
    if (engine.blitz) {
      drawText("TIME", 456, 312);
      drawText(fixedDigits(engine.timeSeconds, 3), 456, 328);
    }

    drawPreview(engine.next, 400, 136, false);
    if (engine.hold !== null) drawPreview(engine.hold, 80, 136, engine.holdUsed);
  }

  function drawAttract() {
    if (engine.state !== STATE.ATTRACT) return;
    drawText("TSIC ARCADE", 232, 104, 2, 16, COLOR.white);
    const titleColor = (engine.frameCount & 0x10) ? COLOR.cyan : COLOR.pink;
    drawText("TETRIS", 224, 176, 4, 32, titleColor);
    if (engine.frameCount & 0x20) drawText("PRESS BTN2", 240, 272, 2, 16, titleColor);
    drawText(engine.blitz ? "B1 MODE BLITZ" : "B1 MODE MARATHON", 240, 304, 1, 8, titleColor);
    drawText(
      `DAS${engine.dasSetting} ARR${engine.arrSetting} SDF${engine.sdfSetting}`,
      224,
      328,
      1,
      8,
      titleColor,
    );
  }

  function drawStateOverlay() {
    if (engine.state !== STATE.PAUSE && engine.state !== STATE.GAMEOVER) return;
    for (let x = 192; x < 320; x += 4) {
      fillRect(ctx, (x & 4) ? COLOR.deep : COLOR.rail, x, 224, 4, 64);
    }
    if (engine.state === STATE.PAUSE) {
      drawText("PAUSED", 208, 244, 2, 16, COLOR.white);
    } else {
      drawText("GAME OVER", 192, 244, 2, 16, COLOR.white);
    }
  }

  function render() {
    ctx.drawImage(background, 0, 0);
    drawPlayfield();
    drawHud();
    drawAttract();
    drawStateOverlay();
  }

  function announceState() {
    const names = {
      [STATE.ATTRACT]: "Attract screen",
      [STATE.PLAY]: "Playing",
      [STATE.CLEAR]: "Line clear",
      [STATE.PAUSE]: "Paused",
      [STATE.GAMEOVER]: "Game over",
    };
    if (engine.state !== lastState) {
      lastState = engine.state;
      document.getElementById("runtime-status").textContent = names[engine.state] || engine.state;
    }

    // A non-visual mirror makes the canvas state available to accessibility
    // tools and browser regression tests without creating a second UI.
    simulator.dataset.gameState = engine.state;
    simulator.dataset.score = String(engine.score);
    simulator.dataset.highScore = String(engine.highScore);
    simulator.dataset.lines = String(engine.lines);
    simulator.dataset.level = String(engine.level);
    simulator.dataset.mode = engine.mode;
    simulator.dataset.timeSeconds = String(engine.timeSeconds);
    simulator.dataset.current = engine.current ? String(engine.current.type) : "";
    simulator.dataset.next = String(engine.next);
    simulator.dataset.hold = engine.hold === null ? "" : String(engine.hold);
    simulator.dataset.holdUsed = String(engine.holdUsed);
  }

  function isPhysicallyHeld(buttonNumber) {
    return [...heldKeys.values(), ...activePointers.values()].includes(buttonNumber);
  }

  function flushPendingReleases() {
    for (const buttonNumber of pendingReleases) {
      if (isPhysicallyHeld(buttonNumber)) continue;
      engine.setButton(buttonNumber, false);
      updateButtonVisual(buttonNumber, false);
      pendingReleases.delete(buttonNumber);
    }
  }

  function frame(timestamp) {
    const elapsed = Math.min(100, Math.max(0, timestamp - lastTimestamp));
    lastTimestamp = timestamp;
    accumulator += elapsed;
    while (accumulator >= FRAME_MS) {
      engine.tick();
      engineTickSerial += 1;
      flushPendingReleases();
      accumulator -= FRAME_MS;
    }
    announceState();
    render();
    requestAnimationFrame(frame);
  }

  function updateButtonVisual(buttonNumber, held) {
    document.querySelectorAll(`[data-button="${buttonNumber}"]`).forEach((element) => {
      element.classList.toggle("is-held", held);
      element.setAttribute("aria-pressed", String(held));
    });
  }

  function setButton(buttonNumber, held) {
    if (held) {
      pendingReleases.delete(buttonNumber);
      pressedAtTick[buttonNumber] = engineTickSerial;
      engine.setButton(buttonNumber, true);
      updateButtonVisual(buttonNumber, true);
      return;
    }

    // Physical panel presses span multiple samples, while a mouse click can be
    // shorter than one 60 Hz frame. Defer only that release until one engine
    // tick has observed it; the game still receives FPGA-style button levels.
    if (pressedAtTick[buttonNumber] === engineTickSerial) {
      pendingReleases.add(buttonNumber);
      return;
    }
    engine.setButton(buttonNumber, false);
    updateButtonVisual(buttonNumber, false);
  }

  function releaseAll() {
    engine.releaseButtons();
    pendingReleases.clear();
    pressedAtTick.fill(-1);
    heldKeys.clear();
    activePointers.clear();
    for (let button = 1; button <= 5; button += 1) updateButtonVisual(button, false);
  }

  function bindControls() {
    const keyboardMap = {
      KeyH: 1,
      KeyC: 1,
      ShiftLeft: 1,
      ShiftRight: 1,
      KeyS: 2,
      Space: 2,
      KeyA: 3,
      ArrowLeft: 3,
      KeyK: 4,
      ArrowUp: 4,
      KeyD: 5,
      ArrowRight: 5,
    };

    window.addEventListener("keydown", (event) => {
      const button = keyboardMap[event.code];
      if (!button) return;
      event.preventDefault();
      if (heldKeys.has(event.code)) return;
      heldKeys.set(event.code, button);
      setButton(button, true);
    }, { passive: false });

    window.addEventListener("keyup", (event) => {
      const button = heldKeys.get(event.code) || keyboardMap[event.code];
      if (!button) return;
      event.preventDefault();
      heldKeys.delete(event.code);
      if (!isPhysicallyHeld(button)) setButton(button, false);
    }, { passive: false });

    window.addEventListener("blur", releaseAll);
    document.addEventListener("visibilitychange", () => {
      if (document.hidden) releaseAll();
      lastTimestamp = performance.now();
      accumulator = 0;
    });

    document.querySelectorAll(".control").forEach((buttonElement) => {
      const buttonNumber = Number(buttonElement.dataset.button);
      buttonElement.addEventListener("pointerdown", (event) => {
        event.preventDefault();
        buttonElement.setPointerCapture(event.pointerId);
        activePointers.set(event.pointerId, buttonNumber);
        setButton(buttonNumber, true);
      });
      const release = (event) => {
        const activeButton = activePointers.get(event.pointerId);
        if (!activeButton) return;
        activePointers.delete(event.pointerId);
        if (!isPhysicallyHeld(activeButton)) setButton(activeButton, false);
      };
      buttonElement.addEventListener("pointerup", release);
      buttonElement.addEventListener("pointercancel", release);
      buttonElement.addEventListener("lostpointercapture", release);
      buttonElement.addEventListener("contextmenu", (event) => event.preventDefault());
    });

    canvas.addEventListener("pointerdown", () => canvas.focus());
    document.getElementById("hardware-reset").addEventListener("click", () => {
      releaseAll();
      engine.fullReset();
      lastState = "";
      canvas.focus();
    });
  }

  window.__TSIC_TETRIS__ = {
    engine,
    get state() { return engine.state; },
    get score() { return engine.score; },
    get highScore() { return engine.highScore; },
    get lines() { return engine.lines; },
    get level() { return engine.level; },
    get mode() { return engine.mode; },
    get timeSeconds() { return engine.timeSeconds; },
    get handling() {
      return {
        das: engine.dasSetting,
        arr: engine.arrSetting,
        sdf: engine.sdfSetting,
      };
    },
    setButton,
    reset: () => engine.fullReset(),
    render,
  };

  buildStaticBackground();
  bindControls();
  announceState();
  loadFont().finally(() => {
    render();
    requestAnimationFrame(frame);
  });
})();
