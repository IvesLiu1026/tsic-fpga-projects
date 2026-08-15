"use strict";

(() => {
  const LOGICAL_W = 320;
  const LOGICAL_H = 240;
  const GROUND_Q4 = 2656;
  const ENERGY_MAX = 63;
  const MAGNET_MAX = 63;
  const DROP_SLOTS = 8;

  const DROP_COIN = 0;
  const DROP_GOLD = 1;
  const DROP_FLIGHT = 2;
  const DROP_ENERGY = 3;
  const DROP_REVERSE = 4;
  const DROP_SLOW = 5;
  const DROP_REPULSE = 6;
  const DROP_STORM = 7;
  const OBS_CRATE = 0;
  const OBS_SIGN = 1;
  const OBS_SPIKES = 2;
  const OBS_TOWER = 3;
  const PENALTY_REVERSE = 0;
  const PENALTY_SLOW = 1;
  const PENALTY_REPULSE = 2;
  const PENALTY_STORM = 3;
  const FLIGHT_TIME = 420;
  const LANDING_TIME = 90;

  const canvas = document.querySelector("#game");
  const output = canvas.getContext("2d", { alpha: false });
  output.imageSmoothingEnabled = false;
  const logical = document.createElement("canvas");
  logical.width = LOGICAL_W;
  logical.height = LOGICAL_H;
  const ctx = logical.getContext("2d", { alpha: false });
  ctx.imageSmoothingEnabled = false;
  const background = ctx.createImageData(LOGICAL_W, LOGICAL_H);

  const P = {
    ink: "#0d1021",
    sky: "#18213a",
    dusk: "#263757",
    rain: "#4e6274",
    far: "#243043",
    near: "#34434e",
    ground: "#17191f",
    steel: "#59636b",
    cream: "#f4e6c5",
    gold: "#f6c453",
    orange: "#d97a3a",
    cyan: "#69b7a7",
    red: "#c84c4c",
    green: "#7da45c",
    purple: "#785f8d",
    shadow: "#080a12"
  };

  const paletteHex = [
    P.ink, P.sky, P.dusk, P.rain,
    P.far, P.near, P.ground, P.steel,
    P.cream, P.gold, P.orange, P.cyan,
    P.red, P.green, P.purple, P.shadow
  ];
  const paletteRgb = paletteHex.map(hex => [
    Number.parseInt(hex.slice(1, 3), 16),
    Number.parseInt(hex.slice(3, 5), 16),
    Number.parseInt(hex.slice(5, 7), 16)
  ]);
  const petPalette = [
    null, "#181818", "#394139", "#423831",
    "#4a4139", "#524d4a", "#947552", "#94826b",
    "#a55531", "#ada69c", "#bdc3b5", "#c66531",
    "#e79e63", "#efbe94", "#f7efde", "#ffdbad"
  ];
  const dropPatterns = [
    [
      "00FFFF00", "0F9899F0", "F989A99F", "F999A99F",
      "F999A99F", "F999A99F", "0F9999F0", "00FFFF00"
    ],
    [
      "000FF000", "00FAAF00", "FAA99AAF", "0FA98AF0",
      "0FA9AAF0", "00F9AF00", "0FA00AF0", "FF0000FF"
    ],
    [
      "B000000B", "BB0000BB", "BBB00BBB", "0BBBBBB0",
      "00BFFB00", "000BB000", "000BB000", "00BBBB00"
    ],
    [
      "00FFFF00", "00FBBF00", "0FBBBBF0", "FBBBBBBF",
      "FBBBFBBF", "FBBFFFBF", "FBBBFBBF", "0FFFFFF0"
    ],
    [
      "0000C000", "0000CC00", "CCCCCCC0", "0000CC00",
      "00CC0000", "0CCCCCCC", "00CC0000", "000C0000"
    ],
    [
      "0CCCCCC0", "0CFFFFC0", "00CFFC00", "000CC000",
      "000CC000", "00CFFC00", "0CFFFFC0", "0CCCCCC0"
    ],
    [
      "C00CC00C", "0C0CC0C0", "00CFFC00", "CCCFFCCC",
      "CCCFFCCC", "00CFFC00", "0C0CC0C0", "C00CC00C"
    ],
    [
      "000CCC00", "00CCC000", "00CC0000", "0CCCC000",
      "000CCC00", "000CC000", "00CC0000", "00C00000"
    ]
  ];
  const dropColors = {
    8: P.cream,
    9: P.gold,
    A: P.orange,
    B: P.cyan,
    C: P.red,
    F: P.shadow
  };

  let fontRows = new Uint8Array(512);
  let petPixels = new Uint8Array(4096);
  let spriteFrames = [];
  let audioContext;
  let muted = false;

  const held = {
    left: false,
    right: false,
    jump: false,
    slide: false,
    magnet: false
  };
  const pressed = new Set();

  function emptyDrops() {
    return Array.from({ length: DROP_SLOTS }, () => ({
      valid: false,
      x: 0,
      y: 0,
      type: DROP_COIN
    }));
  }

  function loadLeaderboard() {
    try {
      const saved = JSON.parse(localStorage.getItem("coinfallTop3") || "[]");
      return [0, 1, 2].map(index => Number(saved[index] || 0));
    } catch {
      return [0, 0, 0];
    }
  }

  const game = {
    mode: "title",
    frameId: 0,
    playerX: 52,
    playerYQ4: GROUND_Q4,
    playerVyQ4: 0,
    jumpCount: 0,
    slideTimer: 0,
    invTimer: 0,
    flightTimer: 0,
    penaltyTimer: 0,
    penaltyKind: PENALTY_REVERSE,
    flightStep: 0,
    energy: ENERGY_MAX,
    magnetMeter: 38,
    magnetAge: 0,
    homeHold: 0,
    combo: 0,
    comboClock: 0,
    score: 0,
    top3: loadLeaderboard(),
    coins: 0,
    travel: 0,
    scroll: 0,
    collectFlash: 0,
    hitFlash: 0,
    obstacleActive: false,
    obstacleX: 319,
    obstacleType: OBS_CRATE,
    obstacleHit: false,
    obstacleGap: 42,
    rainGap: 10,
    lfsr: 0xb6d5,
    drops: emptyDrops()
  };

  function speed() {
    if (game.travel >= 3600) return 4;
    if (game.travel >= 1200) return 3;
    return 2;
  }

  function wind() {
    const phase = (game.frameId >> 6) & 3;
    if (phase === 0) return -1;
    if (phase === 2) return 1;
    return 0;
  }

  function nextLfsr(value) {
    const feedback =
      ((value >> 15) ^ (value >> 13) ^ (value >> 12) ^ (value >> 10)) & 1;
    return ((value << 1) & 0xffff) | feedback;
  }

  function clamp(value, low, high) {
    return Math.max(low, Math.min(high, value));
  }

  function tone(frequency, duration = 0.05, endFrequency = frequency) {
    if (muted) return;
    audioContext ??= new (window.AudioContext || window.webkitAudioContext)();
    audioContext.resume();
    const oscillator = audioContext.createOscillator();
    const gain = audioContext.createGain();
    const now = audioContext.currentTime;
    oscillator.type = "square";
    oscillator.frequency.setValueAtTime(frequency, now);
    oscillator.frequency.linearRampToValueAtTime(endFrequency, now + duration);
    gain.gain.setValueAtTime(0.024, now);
    gain.gain.exponentialRampToValueAtTime(0.0001, now + duration);
    oscillator.connect(gain).connect(audioContext.destination);
    oscillator.start(now);
    oscillator.stop(now + duration);
  }

  function persistLeaderboard() {
    localStorage.setItem("coinfallTop3", JSON.stringify(game.top3));
  }

  function recordScore(value) {
    const table = game.top3.slice();
    if (value > table[0]) {
      table[2] = table[1];
      table[1] = table[0];
      table[0] = value;
    } else if (value > table[1]) {
      table[2] = table[1];
      table[1] = value;
    } else if (value > table[2]) {
      table[2] = value;
    }
    game.top3 = table;
    persistLeaderboard();
  }

  function startRun() {
    const runSeed = 0xb600 | (0xd5 ^ (game.frameId & 0xff));
    Object.assign(game, {
      mode: "play",
      frameId: 0,
      playerX: 52,
      playerYQ4: GROUND_Q4,
      playerVyQ4: 0,
      jumpCount: 0,
      slideTimer: 0,
      invTimer: 0,
      flightTimer: 0,
      penaltyTimer: 0,
      penaltyKind: PENALTY_REVERSE,
      flightStep: 0,
      energy: ENERGY_MAX,
      magnetMeter: 38,
      magnetAge: 0,
      homeHold: 0,
      combo: 0,
      comboClock: 0,
      score: 0,
      coins: 0,
      travel: 0,
      scroll: 0,
      collectFlash: 0,
      hitFlash: 0,
      obstacleActive: false,
      obstacleX: 319,
      obstacleType: OBS_CRATE,
      obstacleHit: false,
      obstacleGap: 42,
      rainGap: 6,
      lfsr: runSeed,
      drops: emptyDrops()
    });
    tone(220, 0.13, 620);
  }

  function setQaScene(scene) {
    startRun();
    Object.assign(game, {
      frameId: 24,
      playerX: 52,
      playerYQ4: GROUND_Q4,
      invTimer: scene === "hit" ? 40 : 0,
      energy: 47,
      combo: 4,
      travel: 720,
      scroll: 96,
      hitFlash: scene === "hit" ? 10 : 0,
      obstacleActive: true,
      obstacleX: 246,
      obstacleType:
        scene === "hit" ? OBS_CRATE :
        scene === "tower" ? OBS_TOWER : OBS_SPIKES,
      drops: emptyDrops()
    });

    if (scene === "flight" || scene === "landing") {
      Object.assign(game, {
        playerX: scene === "landing" ? 168 : 96,
        playerYQ4: scene === "landing" ? 1984 : 1280,
        flightTimer: scene === "landing" ? 60 : 240,
        obstacleActive: false
      });
    }

    const penaltyScenes = {
      reverse: PENALTY_REVERSE,
      slow: PENALTY_SLOW,
      repulse: PENALTY_REPULSE,
      storm: PENALTY_STORM
    };
    if (Object.hasOwn(penaltyScenes, scene)) {
      game.penaltyTimer = 192;
      game.penaltyKind = penaltyScenes[scene];
    }

    let drops;
    if (scene === "flight" || scene === "landing") {
      drops = [
        [56, 156, DROP_GOLD],
        [96, 138, DROP_COIN],
        [136, 120, DROP_COIN],
        [176, 102, DROP_COIN],
        [216, 84, DROP_GOLD],
        [176, 66, DROP_COIN],
        [136, 48, DROP_COIN]
      ];
    } else if (scene === "readability") {
      drops = [
        [104, 62, DROP_COIN],
        [144, 62, DROP_GOLD],
        [184, 62, DROP_FLIGHT],
        [104, 86, DROP_ENERGY],
        [144, 86, DROP_REVERSE],
        [184, 86, DROP_SLOW],
        [124, 110, DROP_REPULSE],
        [164, 110, DROP_STORM]
      ];
    } else {
      const penaltyType = Object.hasOwn(penaltyScenes, scene)
        ? DROP_REVERSE + penaltyScenes[scene]
        : DROP_REVERSE;
      drops = [
        [132, 62, DROP_COIN],
        [162, 92, DROP_GOLD],
        [192, 122, DROP_FLIGHT],
        [222, 152, penaltyType]
      ];
    }
    drops.forEach(([x, y, type], index) => {
      Object.assign(game.drops[index], { valid: true, x, y, type });
    });
  }

  function endRun() {
    if (game.mode !== "play") return;
    game.mode = "over";
    recordScore(game.score);
    tone(150, 0.2, 55);
  }

  function clearPressed() {
    pressed.clear();
  }

  function setControl(name, down) {
    if (down && !held[name]) pressed.add(name);
    held[name] = down;
    document.querySelectorAll(`[data-control="${name}"]`).forEach(button => {
      button.classList.toggle("active", down);
    });
  }

  const keyMap = {
    ArrowLeft: "left",
    KeyA: "left",
    ArrowRight: "right",
    KeyD: "right",
    ArrowUp: "jump",
    KeyW: "jump",
    Space: "jump",
    ArrowDown: "slide",
    KeyS: "slide",
    KeyM: "magnet",
    ShiftLeft: "magnet",
    ShiftRight: "magnet"
  };

  addEventListener("keydown", event => {
    const control = keyMap[event.code];
    if (!control) return;
    event.preventDefault();
    setControl(control, true);
  });

  addEventListener("keyup", event => {
    const control = keyMap[event.code];
    if (!control) return;
    event.preventDefault();
    setControl(control, false);
  });

  addEventListener("blur", () => {
    Object.keys(held).forEach(name => setControl(name, false));
  });

  document.querySelectorAll("[data-control]").forEach(button => {
    const name = button.dataset.control;
    const down = event => {
      event.preventDefault();
      button.setPointerCapture?.(event.pointerId);
      setControl(name, true);
    };
    const up = event => {
      event.preventDefault();
      setControl(name, false);
    };
    button.addEventListener("pointerdown", down);
    button.addEventListener("pointerup", up);
    button.addEventListener("pointercancel", up);
  });

  document.querySelector("#sound").addEventListener("click", event => {
    muted = !muted;
    event.currentTarget.classList.toggle("muted", muted);
  });

  function startFlight() {
    game.flightTimer = FLIGHT_TIME;
    game.flightStep = 0;
    game.penaltyTimer = 0;
    game.obstacleActive = false;
    game.obstacleGap = 30;
    game.rainGap = 0;
    game.invTimer = 30;
    game.energy = Math.min(ENERGY_MAX, game.energy + 14);
    game.magnetMeter = Math.min(MAGNET_MAX, game.magnetMeter + 12);
    game.drops = emptyDrops();
    tone(330, 0.22, 980);
  }

  function updateDrop(drop, magnetActive) {
    if (!drop.valid) return true;

    let x = drop.x;
    let y = drop.y;
    const playerY = game.playerYQ4 >> 4;
    const playerCenterX = game.playerX + 16;
    const playerCenterY = playerY + 16;
    const repulseActive =
      game.penaltyTimer && game.penaltyKind === PENALTY_REPULSE;
    const stormActive =
      game.penaltyTimer && game.penaltyKind === PENALTY_STORM;

    if (
      magnetActive &&
      (repulseActive || drop.type < DROP_REVERSE) &&
      x >= game.playerX - 88 &&
      x <= game.playerX + 120 &&
      y >= playerY - 72 &&
      y <= playerY + 72
    ) {
      if (repulseActive) {
        x += x < playerCenterX ? -3 : 3;
        y += y < playerCenterY ? -2 : 3;
      } else {
        if (x < playerCenterX) x += 3;
        else if (x > playerCenterX) x -= 3;
        if (y < playerCenterY) y += 3;
        else if (y > playerCenterY) y -= 2;
      }
    } else {
      if (!game.flightTimer) x += wind();
      y += game.flightTimer ? 2 : stormActive ? 3 : 1;
    }

    const playerLeft = game.playerX + 6;
    const playerRight = game.playerX + 27;
    const playerTop = playerY + (game.slideTimer ? 14 : 3);
    const playerBottom = playerY + 31;
    const overlap =
      x + 7 >= playerLeft &&
      x <= playerRight &&
      y + 7 >= playerTop &&
      y <= playerBottom;

    if (overlap) {
      drop.valid = false;
      if (drop.type >= DROP_REVERSE) {
        game.penaltyKind = drop.type & 3;
        game.penaltyTimer = 255;
        game.hitFlash = 8;
        game.combo = 0;
        game.comboClock = 0;
        tone(140, 0.16, 55);
      } else {
        game.combo = Math.min(99, game.combo + 1);
        game.comboClock = 120;
        game.collectFlash = 8;
        let points =
          drop.type === DROP_GOLD ? 50 :
          drop.type === DROP_FLIGHT ? 100 :
          drop.type === DROP_ENERGY ? 25 : 10;
        if (game.combo >= 20) points *= 4;
        else if (game.combo >= 10) points *= 2;
        if (magnetActive && !repulseActive && game.magnetAge <= 10) {
          points += 20;
        }
        game.score += points;

        if (drop.type === DROP_FLIGHT) {
          startFlight();
          return false;
        } else if (drop.type === DROP_ENERGY) {
          game.energy = Math.min(ENERGY_MAX, game.energy + 20);
          tone(420, 0.12, 760);
        } else {
          game.coins += 1;
          game.magnetMeter = Math.min(MAGNET_MAX, game.magnetMeter + 3);
          tone(620 + (game.combo & 7) * 25, 0.045, 880);
        }
      }
      return true;
    }

    if (y > 198 || x < 0 || x > 311) {
      drop.valid = false;
      if (
        !game.flightTimer &&
        (drop.type === DROP_COIN || drop.type === DROP_GOLD)
      ) {
        game.combo = 0;
        game.comboClock = 0;
      }
      return true;
    }

    drop.x = x;
    drop.y = y;
    return true;
  }

  function spawnDrop(random) {
    const slot = game.drops.find(drop => !drop.valid);
    if (!slot) return;

    const normalX =
      24 + ((random & 0xff) ^ ((random >> 8) & 0xff));
    const spawnRoll = (random >> 8) & 0x1f;
    const verticalRoll = (random >> 8) & 0x0f;
    let x;
    let type;
    if (game.flightTimer) {
      const pattern = [56, 96, 136, 176, 216, 176, 136, 96];
      x = pattern[game.flightStep & 7];
      type = game.flightStep === 0 || game.flightStep === 4
        ? DROP_GOLD : DROP_COIN;
      game.flightStep = (game.flightStep + 1) & 7;
    } else if (game.travel < 160) {
      x = normalX;
      type = (spawnRoll & 7) === 0 ? DROP_GOLD : DROP_COIN;
    } else if (
      game.travel < 480 ||
      (game.obstacleActive && game.obstacleX > 72 && game.obstacleX < 232)
    ) {
      x = normalX;
      type = (spawnRoll & 7) === 0 ? DROP_FLIGHT :
        (spawnRoll & 7) === 1 ? DROP_ENERGY :
        (spawnRoll & 7) <= 3 ? DROP_GOLD : DROP_COIN;
    } else {
      x = normalX;
      const penaltyRoll = (random >> 6) & 3;
      type = spawnRoll < 20 ? DROP_COIN :
        spawnRoll < 24 ? DROP_GOLD :
        spawnRoll < 26 ? DROP_FLIGHT :
        spawnRoll < 28 ? DROP_ENERGY : DROP_REVERSE + penaltyRoll;
    }

    Object.assign(slot, {
      valid: true,
      x,
      y: game.flightTimer ? 30 : 24 + verticalRoll,
      type
    });
  }

  function updatePlay() {
    const oldRandom = game.lfsr;
    const runSpeed = speed();
    const comboBefore = game.combo;
    const goHome = held.left && held.right && game.homeHold >= 44;
    const flightActive = game.flightTimer > 0;
    const reverseActive =
      game.penaltyTimer && game.penaltyKind === PENALTY_REVERSE;
    const slowActive =
      game.penaltyTimer && game.penaltyKind === PENALTY_SLOW;
    const stormActive =
      game.penaltyTimer && game.penaltyKind === PENALTY_STORM;
    let spawnDue = false;

    if (held.left && held.right) {
      game.homeHold = Math.min(63, game.homeHold + 1);
    } else {
      game.homeHold = 0;
    }

    if (flightActive) {
      if (held.left && !held.right) {
        game.playerX = Math.max(16, game.playerX - 3);
      } else if (held.right && !held.left) {
        game.playerX = Math.min(272, game.playerX + 3);
      }
      game.slideTimer = 0;
      game.playerVyQ4 = 0;
      game.jumpCount = 0;

      if (game.flightTimer > 330) {
        game.playerYQ4 = Math.max(1280, game.playerYQ4 - 32);
      } else if (game.flightTimer <= LANDING_TIME) {
        game.playerYQ4 = Math.min(GROUND_Q4, game.playerYQ4 + 16);
        if (game.playerX > 112) game.playerX = Math.max(112, game.playerX - 4);
      } else {
        game.playerYQ4 = 1280;
      }
      game.flightTimer -= 1;
      game.penaltyTimer = 0;
      game.obstacleActive = false;
      game.obstacleGap = 30;
      game.magnetAge = 0;
      if ((game.frameId & 7) === 0 && game.magnetMeter < MAGNET_MAX) {
        game.magnetMeter += 1;
      }

      if (!game.rainGap) {
        spawnDue = true;
        game.rainGap = 8;
      } else {
        game.rainGap -= 1;
      }

      if (!game.flightTimer) {
        game.playerYQ4 = GROUND_Q4;
        game.playerX = Math.min(112, game.playerX);
        game.drops = emptyDrops();
      }
    } else {
      if (game.penaltyTimer) game.penaltyTimer -= 1;
      const leftControl = reverseActive ? held.right : held.left;
      const rightControl = reverseActive ? held.left : held.right;
      if (leftControl && !rightControl) {
        game.playerX = Math.max(32, game.playerX - 2);
      } else if (rightControl && !leftControl) {
        game.playerX = Math.min(112, game.playerX + 2);
      }

      const grounded = game.playerYQ4 >= GROUND_Q4;
      game.slideTimer = held.slide && grounded ? 63 : 0;

      if (pressed.has("jump")) {
        if (grounded) {
          game.playerVyQ4 = slowActive ? -64 : -88;
          game.jumpCount = 1;
          game.slideTimer = 0;
          tone(260, 0.06, 390);
        } else if (game.jumpCount === 1) {
          game.playerVyQ4 = slowActive ? -56 : -76;
          game.jumpCount = 2;
          tone(390, 0.07, 650);
        }
      }

      game.playerVyQ4 += slowActive
        ? held.jump && game.playerVyQ4 < 0 ? 2 : 3
        : held.jump && game.playerVyQ4 < 0 ? 3 : 6;
      game.playerVyQ4 = Math.min(112, game.playerVyQ4);
      game.playerYQ4 += game.playerVyQ4;
      if (game.playerYQ4 >= GROUND_Q4) {
        game.playerYQ4 = GROUND_Q4;
        game.playerVyQ4 = 0;
        game.jumpCount = 0;
        game.slideTimer = held.slide ? 63 : 0;
      }

      const magnetAtTick = held.magnet && game.magnetMeter > 0;
      if (magnetAtTick) {
        game.magnetMeter -= 1;
        game.magnetAge = Math.min(31, game.magnetAge + 1);
      } else {
        game.magnetAge = 0;
        if ((game.frameId & 7) === 0 && game.magnetMeter < MAGNET_MAX) {
          game.magnetMeter += 1;
        }
      }

      if (
        (game.frameId & 127) === 127 &&
        game.energy
      ) game.energy -= 1;

      let obstacleCollision = false;
      let obstacleCleared = false;
      const playerY = game.playerYQ4 >> 4;
      const playerTop = playerY + (game.slideTimer ? 15 : 2);
      const playerBottom = playerY + 31;

      if (game.obstacleActive) {
        const oldX = game.obstacleX;
        game.obstacleX = Math.max(0, game.obstacleX - runSpeed);
        if (
          !game.obstacleHit &&
          game.playerX + 27 > game.obstacleX &&
          game.playerX + 5 < game.obstacleX + 24
        ) {
          if (game.obstacleType === OBS_SIGN) {
            obstacleCollision = playerBottom > 140 && playerTop < 178;
          } else if (game.obstacleType === OBS_SPIKES) {
            obstacleCollision = playerBottom > 188;
          } else if (game.obstacleType === OBS_TOWER) {
            obstacleCollision = playerBottom > 126;
          } else {
            obstacleCollision = playerBottom > 172;
          }
        }
        obstacleCleared =
          !game.obstacleHit &&
          oldX >= game.playerX + 5 &&
          game.obstacleX < game.playerX + 5;

        if (game.obstacleX < 4) {
          game.obstacleActive = false;
          game.obstacleGap = 34 + (oldRandom & 7);
        }
      } else if (game.obstacleGap) {
        game.obstacleGap -= 1;
      } else if (game.travel > 80) {
        game.obstacleActive = true;
        game.obstacleX = 319;
        game.obstacleHit = false;
        game.obstacleType = oldRandom & 3;
      }

      if (obstacleCollision && !game.invTimer) {
        game.obstacleHit = true;
        game.invTimer = 54;
        game.hitFlash = 10;
        game.combo = 0;
        game.comboClock = 0;
        game.energy = Math.max(0, game.energy - 14);
        tone(105, 0.12, 42);
      } else if (obstacleCleared) {
        game.score += 100 + comboBefore;
        game.combo = Math.min(99, comboBefore + 1);
        game.comboClock = 120;
        tone(520, 0.08, 900);
      }

      if (!game.rainGap) {
        spawnDue = true;
        const gapRoll = oldRandom & 15;
        game.rainGap = stormActive ? 2 + (gapRoll & 7) :
          game.travel >= 2400 ? 4 + gapRoll :
          game.travel >= 700 ? 6 + gapRoll :
          8 + gapRoll;
      } else {
        game.rainGap -= 1;
      }
    }

    const magnetActive =
      !game.flightTimer && held.magnet && game.magnetMeter > 0;

    if (game.comboClock) game.comboClock -= 1;
    else if (game.combo) game.combo -= 1;
    game.travel += runSpeed;
    game.scroll = (game.scroll + runSpeed) & 0x3ff;
    game.score += flightActive ? 2 : 1;

    game.lfsr = nextLfsr(oldRandom);

    if (game.collectFlash) game.collectFlash -= 1;
    if (game.hitFlash) game.hitFlash -= 1;
    if (game.invTimer) game.invTimer -= 1;

    if (goHome) {
      recordScore(game.score);
      game.mode = "title";
      game.homeHold = 0;
      game.drops = emptyDrops();
      return;
    }
    if (!game.energy) {
      endRun();
      return;
    }

    let dropsContinue = true;
    for (const drop of game.drops) {
      if (!updateDrop(drop, magnetActive)) {
        dropsContinue = false;
        break;
      }
    }
    if (game.mode !== "play") return;
    if (spawnDue && dropsContinue) spawnDrop(game.lfsr);
  }

  function update() {
    if (game.mode === "title" || game.mode === "over") {
      if (pressed.size) {
        startRun();
      } else {
        game.frameId = (game.frameId + 1) & 0xffff;
      }
      clearPressed();
      return;
    }

    updatePlay();
    if (game.mode === "play") {
      game.frameId = (game.frameId + 1) & 0xffff;
    }
    clearPressed();
  }

  function backgroundIndex(x, y) {
    let color = y >= 68 ? 2 : 1;
    if (y >= 198) color = 6;
    if (y === 197) color = 10;

    if (
      y < 195 &&
      (((x + y * 2 + game.frameId) & 63) === 7 ||
       ((x + y + game.frameId) & 127) === 91)
    ) {
      color = 3;
    }
    if (
      game.penaltyTimer &&
      game.penaltyKind === PENALTY_STORM &&
      y < 195 &&
      ((x + y + game.frameId) & 31) === 13
    ) {
      color = 7;
    }

    const farX = (x + (game.scroll >> 3)) & 255;
    const nearX = (x + (game.scroll >> 1)) & 255;
    const farTop = 78 + (farX >> 1 & 31);
    const nearTop = 112 + (nearX & 31);
    if (y >= farTop && y < 145 && (farX & 63) < 51) color = 4;
    if (y >= nearTop && y < 198 && (nearX & 31) < 25) color = 5;
    if (
      y >= 96 && y < 195 &&
      (((farX & 15) === 5 && (y & 15) === 7) ||
       ((nearX & 15) === 11 && (y & 31) === 19))
    ) {
      color = 7;
    }
    if (
      y >= 198 &&
      (((x + game.scroll * 2) & 31) < 13) &&
      (y & 15) === 6
    ) {
      color = 7;
    }
    return color;
  }

  function drawBackground() {
    const pixels = background.data;
    let offset = 0;
    for (let y = 0; y < LOGICAL_H; y += 1) {
      for (let x = 0; x < LOGICAL_W; x += 1) {
        const rgb = paletteRgb[backgroundIndex(x, y)];
        pixels[offset] = rgb[0];
        pixels[offset + 1] = rgb[1];
        pixels[offset + 2] = rgb[2];
        pixels[offset + 3] = 255;
        offset += 4;
      }
    }
    ctx.putImageData(background, 0, 0);
  }

  function glyphSlot(character) {
    const code = character.toUpperCase().charCodeAt(0);
    if (code >= 48 && code <= 57) return 1 + code - 48;
    if (code >= 65 && code <= 90) return 11 + code - 65;
    if (character === "+") return 37;
    if (character === "-") return 38;
    if (character === "/") return 39;
    return 0;
  }

  function drawText(text, x, y, scale, color) {
    ctx.fillStyle = color;
    [...text].forEach((character, index) => {
      const slot = glyphSlot(character);
      for (let row = 0; row < 7; row += 1) {
        const bits = fontRows[slot * 8 + row] || 0;
        for (let column = 0; column < 5; column += 1) {
          if (bits & (1 << (4 - column))) {
            ctx.fillRect(
              x + index * 8 * scale + column * scale,
              y + row * scale,
              scale,
              scale
            );
          }
        }
      }
    });
  }

  function formatScore(value) {
    return String(Math.max(0, value | 0)).padStart(6, "0").slice(-6);
  }

  function drawDrop(drop) {
    const pattern = dropPatterns[drop.type];
    for (let row = 0; row < 8; row += 1) {
      for (let dx = 0; dx < 8; dx += 1) {
        const color = dropColors[pattern[row][dx]];
        if (color) {
          ctx.fillStyle = color;
          ctx.fillRect(Math.round(drop.x) + dx, Math.round(drop.y) + row, 1, 1);
        }
      }
    }
  }

  function drawObstacle() {
    if (!game.obstacleActive || game.mode !== "play") return;
    const x = Math.round(game.obstacleX);
    if (game.obstacleType === OBS_SIGN) {
      ctx.fillStyle = P.shadow;
      ctx.fillRect(x, 138, 26, 42);
      ctx.fillStyle = P.orange;
      ctx.fillRect(x + 1, 140, 24, 38);
      ctx.fillStyle = P.red;
      ctx.fillRect(x + 3, 144, 20, 30);
      ctx.fillStyle = P.cream;
      ctx.fillRect(x + 5, 150, 16, 4);
      ctx.fillRect(x + 11, 154, 4, 8);
    } else if (game.obstacleType === OBS_SPIKES) {
      ctx.fillStyle = P.shadow;
      ctx.fillRect(x, 183, 26, 15);
      ctx.fillStyle = P.cream;
      for (let spike = 0; spike < 3; spike += 1) {
        ctx.fillRect(x + spike * 8 + 4, 183, 1, 1);
      }
      ctx.fillStyle = P.orange;
      for (let spike = 0; spike < 3; spike += 1) {
        ctx.fillRect(x + spike * 8 + 3, 184, 3, 2);
      }
      ctx.fillStyle = P.red;
      for (let spike = 0; spike < 3; spike += 1) {
        ctx.fillRect(x + spike * 8 + 2, 186, 5, 3);
        ctx.fillRect(x + spike * 8 + 1, 189, 7, 4);
      }
      ctx.fillStyle = P.orange;
      ctx.fillRect(x, 193, 26, 3);
      ctx.fillStyle = P.red;
      ctx.fillRect(x, 196, 26, 2);
    } else if (game.obstacleType === OBS_TOWER) {
      ctx.fillStyle = P.shadow;
      ctx.fillRect(x, 122, 26, 76);
      ctx.fillStyle = P.orange;
      ctx.fillRect(x + 1, 124, 24, 74);
      ctx.fillStyle = P.red;
      ctx.fillRect(x + 3, 128, 20, 68);
      ctx.fillStyle = P.cream;
      [136, 158, 180].forEach(y => ctx.fillRect(x + 5, y, 16, 4));
      ctx.fillStyle = P.gold;
      for (let y = 135; y < 192; y += 16) {
        ctx.fillRect(x + 10, y, 6, 4);
      }
    } else {
      ctx.fillStyle = P.shadow;
      ctx.fillRect(x, 171, 26, 27);
      ctx.fillStyle = P.orange;
      ctx.fillRect(x + 1, 173, 24, 25);
      ctx.fillStyle = P.red;
      ctx.fillRect(x + 3, 176, 20, 20);
      ctx.fillStyle = P.gold;
      ctx.fillRect(x + 5, 181, 16, 4);
      ctx.fillStyle = P.cream;
      ctx.fillRect(x + 11, 177, 3, 18);
    }
  }

  function drawMagnetAura() {
    if (
      game.mode !== "play" ||
      game.flightTimer ||
      !held.magnet ||
      !game.magnetMeter
    ) return;
    const py = game.playerYQ4 >> 4;
    ctx.fillStyle =
      game.penaltyTimer && game.penaltyKind === PENALTY_REPULSE
        ? P.red : P.cyan;
    for (let y = Math.max(0, py - 18); y <= Math.min(239, py + 49); y += 1) {
      for (let x = Math.max(0, game.playerX - 18); x <= game.playerX + 49; x += 1) {
        if (((x + y + (game.frameId & 15)) & 15) === 0) {
          ctx.fillRect(x, y, 1, 1);
        }
      }
    }
  }

  function drawEffects() {
    if (game.collectFlash) {
      ctx.fillStyle = P.gold;
      for (let y = 0; y < 240; y += 16) {
        const x = (y * 5 + game.frameId * 7) & 319;
        ctx.fillRect(x, y, 1, 1);
      }
    }
    if (game.mode === "play" && game.invTimer) {
      const y = game.playerYQ4 >> 4;
      ctx.fillStyle = P.cyan;
      ctx.fillRect(game.playerX + 2, y - 2, 8, 1);
      ctx.fillRect(game.playerX + 22, y - 2, 8, 1);
      ctx.fillRect(game.playerX + 2, y + 33, 8, 1);
      ctx.fillRect(game.playerX + 22, y + 33, 8, 1);
    }
    if (game.hitFlash) {
      const x = game.playerX + 34;
      const y = (game.playerYQ4 >> 4) + 10;
      ctx.fillStyle = P.red;
      ctx.fillRect(x - 7, y, 14, 1);
      ctx.fillRect(x, y - 7, 1, 14);
      ctx.fillStyle = P.orange;
      ctx.fillRect(x - 3, y - 3, 1, 1);
      ctx.fillRect(x + 3, y - 3, 1, 1);
      ctx.fillRect(x - 3, y + 3, 1, 1);
      ctx.fillRect(x + 3, y + 3, 1, 1);
      ctx.fillStyle = P.cream;
      ctx.fillRect(x, y, 1, 1);
    }
  }

  function drawSprite(frame, x, y, scale = 1, slide = false) {
    const sprite = spriteFrames[frame];
    if (!sprite) {
      ctx.fillStyle = P.cream;
      ctx.fillRect(x, y, 24 * scale, 30 * scale);
      return;
    }
    if (slide) {
      ctx.drawImage(sprite, 0, 0, 32, 30, x, y + 8, 32, 24);
    } else {
      ctx.drawImage(sprite, x, y, 32 * scale, 32 * scale);
    }
  }

  function drawPlayer() {
    if (game.mode === "title") {
      drawSprite((game.frameId >> 4) & 1, 128, 108, 2);
      return;
    }
    const y = game.playerYQ4 >> 4;
    if (game.slideTimer) {
      drawSprite(3, game.playerX, y, 1, true);
    } else {
      const frame =
        game.flightTimer || game.playerVyQ4 || game.jumpCount ? 2 :
        (game.frameId >> 3) & 1;
      drawSprite(frame, game.playerX, y);
    }
  }

  function drawUi() {
    if (game.mode === "title") {
      drawText("TSIC PROJECT", 64, 24, 2, P.gold);
      drawText("COINFALL", 32, 52, 4, P.cream);
      if ((game.frameId & 63) < 48) {
        drawText("ANY KEY TO RUN", 104, 205, 1, P.gold);
      }
      return;
    }

    if (game.mode === "over") {
      ctx.fillStyle = P.ink;
      ctx.fillRect(56, 48, 208, 130);
      ctx.strokeStyle = P.orange;
      ctx.lineWidth = 1;
      ctx.strokeRect(56.5, 48.5, 207, 129);
      drawText("RUN OVER", 96, 57, 2, P.red);
      drawText("SCORE", 72, 88, 1, P.steel);
      drawText(formatScore(game.score), 128, 88, 1, P.cream);
      drawText("BEST", 72, 106, 1, P.steel);
      drawText(formatScore(game.top3[0]), 128, 106, 1, P.gold);
      drawText(formatScore(game.top3[1]), 128, 122, 1, P.cream);
      drawText(formatScore(game.top3[2]), 128, 138, 1, P.steel);
      drawText("COINS", 72, 156, 1, P.steel);
      drawText(String(game.coins).padStart(3, "0").slice(-3), 128, 156, 1, P.cream);
      if ((game.frameId & 63) < 48) {
        drawText("ANY KEY TO RUN", 104, 188, 1, P.gold);
      }
      return;
    }

    ctx.fillStyle = P.ink;
    ctx.fillRect(0, 0, 320, 27);
    drawText(formatScore(game.score), 8, 5, 1, P.cream);
    drawText("SCORE", 8, 15, 1, P.steel);
    drawText("COINS", 91, 15, 1, P.steel);
    drawText(String(game.coins).padStart(3, "0").slice(-3), 139, 5, 1, P.gold);
    drawText("ENERGY", 222, 4, 1, P.steel);
    drawText("MAGNET", 222, 15, 1, P.steel);

    ctx.fillStyle = P.shadow;
    ctx.fillRect(222, 12, 68, 2);
    ctx.fillRect(222, 23, 68, 2);
    ctx.fillStyle = game.energy > 20 ? P.green : P.red;
    ctx.fillRect(222, 12, game.energy, 2);
    ctx.fillStyle =
      held.magnet &&
      game.magnetMeter &&
      game.penaltyTimer &&
      game.penaltyKind === PENALTY_REPULSE
        ? P.red
        : held.magnet && game.magnetMeter ? P.cream : P.cyan;
    ctx.fillRect(222, 23, game.magnetMeter, 2);

    if (game.combo >= 2) {
      drawText("COMBO", 8, 32, 1, P.cyan);
      ctx.fillStyle = P.cyan;
      const cells = Math.min(8, Math.ceil(game.combo / 3));
      for (let index = 0; index < cells; index += 1) {
        ctx.fillRect(50 + index * 5, 34, 3, 3);
      }
    }
    if (game.flightTimer) {
      const landing = game.flightTimer <= LANDING_TIME;
      drawText(landing ? "LANDING" : "FLIGHT", 224, 32, 1,
        landing ? P.orange : P.cyan);
      ctx.fillStyle = P.shadow;
      ctx.fillRect(224, 41, 64, 2);
      ctx.fillStyle = landing ? P.orange : P.cyan;
      ctx.fillRect(224, 41, game.flightTimer >> 3, 2);
    } else if (game.penaltyTimer) {
      const labels = ["REVERSE", "SLOW", "REPULSE", "STORM"];
      drawText(labels[game.penaltyKind], 224, 32, 1, P.red);
      ctx.fillStyle = P.shadow;
      ctx.fillRect(224, 41, 64, 2);
      ctx.fillStyle = P.red;
      ctx.fillRect(224, 41, game.penaltyTimer >> 2, 2);
    }
  }

  function render() {
    drawBackground();
    drawMagnetAura();
    game.drops.filter(drop => drop.valid).forEach(drawDrop);
    drawObstacle();

    if (game.mode === "play") {
      ctx.fillStyle = P.shadow;
      ctx.fillRect(game.playerX + 3, 200, 26, 3);
    }

    drawEffects();
    drawUi();
    drawPlayer();

    output.clearRect(0, 0, canvas.width, canvas.height);
    output.drawImage(logical, 0, 0, canvas.width, canvas.height);

    const liveDrops = game.drops.filter(drop => drop.valid).length;
    canvas.dataset.gameState = game.mode;
    canvas.dataset.score = String(game.score);
    canvas.dataset.dropSlots = String(liveDrops);
    canvas.dataset.playerX = String(game.playerX);
    canvas.dataset.flightTimer = String(game.flightTimer);
    canvas.dataset.penaltyTimer = String(game.penaltyTimer);
    canvas.dataset.penaltyKind = String(game.penaltyKind);
    const penaltyLabels = ["REVERSE", "SLOW", "REPULSE", "STORM"];
    document.querySelector("#state-readout").textContent =
      game.flightTimer ? (game.flightTimer <= LANDING_TIME ? "LANDING" : "FLIGHT") :
      game.penaltyTimer ? penaltyLabels[game.penaltyKind] :
      game.mode.toUpperCase();
    document.querySelector("#slot-readout").textContent = `SLOTS ${liveDrops}/8`;
    document.querySelector("#frame-readout").textContent =
      String(game.frameId).padStart(5, "0").slice(-5);
    document.querySelector("#energy-readout").textContent = String(game.energy);
    document.querySelector("#magnet-readout").textContent = String(game.magnetMeter);
    document.querySelector("#rank-1").textContent = formatScore(game.top3[0]);
    document.querySelector("#rank-2").textContent = formatScore(game.top3[1]);
    document.querySelector("#rank-3").textContent = formatScore(game.top3[2]);
  }

  async function loadMem(url, expected) {
    const response = await fetch(url);
    if (!response.ok) throw new Error(`${url}: ${response.status}`);
    const values = (await response.text())
      .trim()
      .split(/\s+/)
      .map(value => Number.parseInt(value, 16));
    if (values.length !== expected) {
      throw new Error(`${url}: expected ${expected}, got ${values.length}`);
    }
    return Uint8Array.from(values);
  }

  function buildSprites() {
    spriteFrames = Array.from({ length: 4 }, (_, frame) => {
      const sprite = document.createElement("canvas");
      sprite.width = 32;
      sprite.height = 32;
      const spriteContext = sprite.getContext("2d");
      const image = spriteContext.createImageData(32, 32);
      for (let index = 0; index < 1024; index += 1) {
        const colorIndex = petPixels[frame * 1024 + index];
        const offset = index * 4;
        if (!colorIndex) {
          image.data[offset + 3] = 0;
          continue;
        }
        const hex = petPalette[colorIndex];
        image.data[offset] = Number.parseInt(hex.slice(1, 3), 16);
        image.data[offset + 1] = Number.parseInt(hex.slice(3, 5), 16);
        image.data[offset + 2] = Number.parseInt(hex.slice(5, 7), 16);
        image.data[offset + 3] = 255;
      }
      spriteContext.putImageData(image, 0, 0);
      return sprite;
    });
  }

  let lastTime = 0;
  let accumulator = 0;
  let qaFrozen = false;
  const FRAME_MS = 1000 / 60;
  function loop(now) {
    if (!lastTime) lastTime = now;
    accumulator += Math.min(100, now - lastTime);
    lastTime = now;
    if (qaFrozen) {
      accumulator = 0;
    } else {
      while (accumulator >= FRAME_MS) {
        update();
        accumulator -= FRAME_MS;
      }
    }
    render();
    requestAnimationFrame(loop);
  }

  async function init() {
    try {
      [fontRows, petPixels] = await Promise.all([
        loadMem("../fpga/src/assets/font5x7.mem", 512),
        loadMem("../fpga/src/assets/player_pet_4bpp.mem", 4096)
      ]);
      buildSprites();
      const qaScene = new URLSearchParams(location.search).get("scene");
      if (qaScene === "play") {
        startRun();
        for (let frame = 0; frame < 92; frame += 1) update();
      } else if ([
        "readability", "hit", "tower", "flight", "landing",
        "reverse", "slow", "repulse", "storm"
      ].includes(qaScene)) {
        setQaScene(qaScene);
        qaFrozen = true;
      } else if (qaScene === "over") {
        startRun();
        game.score = 18420;
        game.coins = 87;
        game.top3 = [24560, 18420, 11380];
        game.mode = "over";
      }
      document.querySelector("#boot").classList.add("done");
      canvas.focus();
      requestAnimationFrame(loop);
    } catch (error) {
      console.error(error);
      document.querySelector("#boot").textContent = "ROM LOAD ERROR";
    }
  }

  window.coinfallDebug = {
    game,
    held,
    update,
    render,
    startRun,
    startFlight,
    spawnDrop,
    setControl,
    resetLeaderboard() {
      game.top3 = [0, 0, 0];
      persistLeaderboard();
    }
  };

  init();
})();
