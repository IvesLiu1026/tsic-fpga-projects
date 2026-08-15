"use strict";

(() => {
  const canvas = document.querySelector("#game");
  const ctx = canvas.getContext("2d", { alpha: false });
  ctx.imageSmoothingEnabled = false;

  const W = 384;
  const H = 216;
  const GROUND = 178;
  const PLAYER_X = 64;
  const PLAYER_GROUND_Y = GROUND - 30;
  const pet = new Image();
  pet.src = "/tsic-proj2-pet-protocol/png/player_arcade_4x32.png";
  const petMask = document.createElement("canvas");
  petMask.width = 32;
  petMask.height = 32;
  const petMaskCtx = petMask.getContext("2d");
  petMaskCtx.imageSmoothingEnabled = false;

  const C = {
    sky: "#262349", sky2: "#3b315b", cream: "#f6e8c8",
    gold: "#ffc84a", orange: "#f09a45", coral: "#ff735e",
    plum: "#442b52", deep: "#17152c", ink: "#101020",
    mint: "#75d6ba", smoke: "#8c7f9a", blue: "#76b9e5",
    berry: "#ff6680", grape: "#9d7be8", hazard: "#a94755",
    hazardDark: "#352033", glass: "#9ef3df"
  };

  const stars = Array.from({ length: 28 }, (_, i) => ({
    x: (i * 71 + 19) % W,
    y: 10 + (i * 37) % 66
  }));

  const lanterns = Array.from({ length: 11 }, (_, i) => ({
    x: i * 47 + 12,
    h: 19 + (i * 13) % 18
  }));

  const g = {
    state: "title", frame: 0, last: 0, acc: 0,
    score: 0, jellies: 0, energy: 1000,
    best: Number(localStorage.getItem("petRunBest") || 0),
    speed: 2.25, travel: 0, y: PLAYER_GROUND_Y, vy: 0,
    jumps: 0, airFrames: 0, jumpHeld: false, spin: 0, slide: 0, slideBuffer: 0,
    inv: 0, shield: false, magnet: 0, doubleScore: 0,
    combo: 0, comboClock: 0,
    spawn: 42, patternIndex: 0, lastPattern: "", patternName: "", callout: 0,
    pickupText: "", pickupTimer: 0,
    objects: [], particles: [], shake: 0, flash: 0, flashKind: "damage", muted: false
  };

  let audio;

  function tone(frequency, duration = 0.06, end = frequency, type = "square", gain = 0.025) {
    if (g.muted) return;
    audio ??= new (window.AudioContext || window.webkitAudioContext)();
    audio.resume();
    const oscillator = audio.createOscillator();
    const volume = audio.createGain();
    const now = audio.currentTime;
    oscillator.type = type;
    oscillator.frequency.setValueAtTime(frequency, now);
    oscillator.frequency.exponentialRampToValueAtTime(Math.max(30, end), now + duration);
    volume.gain.setValueAtTime(gain, now);
    volume.gain.exponentialRampToValueAtTime(0.0001, now + duration);
    oscillator.connect(volume).connect(audio.destination);
    oscillator.start(now);
    oscillator.stop(now + duration);
  }

  function isGrounded() {
    return g.y >= PLAYER_GROUND_Y - 0.01;
  }

  function reset() {
    Object.assign(g, {
      state: "play", score: 0, jellies: 0, energy: 1000, speed: 2.25, travel: 0,
      y: PLAYER_GROUND_Y, vy: 0, jumps: 0, airFrames: 0, jumpHeld: false, spin: 0,
      slide: 0, slideBuffer: 0, inv: 0,
      shield: false, magnet: 0, doubleScore: 0, combo: 0, comboClock: 0,
      spawn: 34, patternIndex: 0, lastPattern: "", patternName: "WARM UP",
      callout: 80, pickupText: "", pickupTimer: 0,
      objects: [], particles: [], shake: 0, flash: 0, flashKind: "damage"
    });
    tone(220, 0.15, 660);
  }

  function action(name, down = true) {
    if (name === "mute" && down) {
      g.muted = !g.muted;
      document.querySelector("#sound").classList.toggle("off", g.muted);
      return;
    }
    if (name === "pause" && down) {
      if (g.state === "play") g.state = "pause";
      else if (g.state === "pause") g.state = "play";
      return;
    }
    if ((g.state === "title" || g.state === "over") && down) {
      reset();
      return;
    }
    if (g.state !== "play") return;

    if (name === "jump") {
      g.jumpHeld = down;
      if (!down) return;
      if (isGrounded()) {
        g.jumps = 1;
        g.vy = -5.55;
        g.slide = 0;
        burst(PLAYER_X, GROUND - 2, C.smoke, 5);
        tone(250, 0.08, 390);
      } else if (g.jumps === 1 && g.airFrames >= 4) {
        g.jumps = 2;
        g.vy = -5.05;
        g.spin = 22;
        burst(PLAYER_X, g.y + 17, C.gold, 10);
        tone(390, 0.1, 720);
      }
    }

    if (name === "slide" && down) {
      g.slideBuffer = 9;
    }
  }

  const keys = {
    Space: "jump", KeyW: "jump", ArrowUp: "jump",
    KeyS: "slide", ArrowDown: "slide",
    KeyP: "pause", Escape: "pause", KeyM: "mute"
  };

  addEventListener("keydown", event => {
    const name = keys[event.code];
    if (!name) return;
    event.preventDefault();
    if (!event.repeat) action(name, true);
  });

  addEventListener("keyup", event => {
    const name = keys[event.code];
    if (name) action(name, false);
  });

  canvas.addEventListener("pointerdown", () => action("jump", true));
  canvas.addEventListener("pointerup", () => action("jump", false));
  document.querySelector("#sound").addEventListener("click", () => action("mute"));

  document.querySelectorAll("[data-action]").forEach(button => {
    const name = button.dataset.action;
    const down = event => {
      event.preventDefault();
      button.classList.add("active");
      action(name, true);
    };
    const up = event => {
      event.preventDefault();
      button.classList.remove("active");
      action(name, false);
    };
    button.addEventListener("pointerdown", down);
    button.addEventListener("pointerup", up);
    button.addEventListener("pointercancel", up);
    button.addEventListener("pointerleave", up);
  });

  function jelly(x, y, flavor) {
    const flavors = ["berry", "star", "drop"];
    const kind = flavor || flavors[Math.abs(Math.round(x / 17 + y / 11)) % flavors.length];
    return { type: "jelly", kind, x, y, got: false };
  }

  function hazard(kind, x, y, w, h) {
    return { type: "hazard", kind, x, y, w, h, hit: false };
  }

  function item(kind, x, y) {
    return { type: "item", kind, x, y, got: false };
  }

  function food(kind, x, y) {
    return { type: "food", kind, x, y, got: false };
  }

  function arc(x, count, spacing, centerY, lift) {
    return Array.from({ length: count }, (_, i) => {
      const progress = count === 1 ? 0 : i / (count - 1);
      return jelly(x + i * spacing, centerY - Math.sin(progress * Math.PI) * lift);
    });
  }

  function line(x, count, spacing, y) {
    return Array.from({ length: count }, (_, i) => jelly(x + i * spacing, y));
  }

  // Hand-authored chunks: each one teaches or combines an exact movement phrase.
  const PATTERNS = [
    {
      id: "JELLY ARC", label: "沿軟糖起跳", min: 0, width: 128,
      build: base => [...arc(base + 12, 7, 17, 151, 31)]
    },
    {
      id: "QUICK HOP", label: "短跳", min: 0, width: 150,
      build: base => [
        hazard("crate", base + 64, 153, 19, 25),
        ...arc(base + 29, 7, 18, 151, 36)
      ]
    },
    {
      id: "DUCK LINE", label: "滑行", min: 0, width: 166,
      build: base => [
        hazard("sign", base + 68, 121, 32, 36),
        ...line(base + 46, 6, 18, 164)
      ]
    },
    {
      id: "DOUBLE TAP", label: "二段跳", min: 1, width: 205,
      build: base => [
        hazard("wall", base + 93, 120, 26, 58),
        ...arc(base + 44, 8, 18, 143, 58)
      ]
    },
    {
      id: "TWO BEAT", label: "連續短跳", min: 1, width: 218,
      build: base => [
        hazard("crate", base + 48, 153, 19, 25),
        hazard("spikes", base + 143, 168, 30, 10),
        ...arc(base + 22, 5, 16, 151, 28),
        ...arc(base + 116, 5, 16, 151, 28)
      ]
    },
    {
      id: "SNAP DOWN", label: "跳後立刻滑行", min: 2, width: 252,
      build: base => [
        hazard("crate", base + 48, 153, 20, 25),
        hazard("sign", base + 157, 121, 34, 36),
        ...arc(base + 22, 6, 16, 151, 31),
        ...line(base + 136, 5, 17, 164)
      ]
    },
    {
      id: "MOON GAP", label: "長距離二段跳", min: 2, width: 240,
      build: base => [
        hazard("pit", base + 72, 174, 94, 42),
        ...arc(base + 48, 8, 18, 149, 66)
      ]
    },
    {
      id: "LATE SECOND", label: "延遲第二跳", min: 2, width: 270,
      build: base => [
        hazard("crate", base + 58, 153, 19, 25),
        hazard("wall", base + 151, 120, 27, 58),
        ...arc(base + 28, 9, 18, 150, 58)
      ]
    },
    {
      id: "NIGHT GAUNTLET", label: "跳・二跳・滑行", min: 3, width: 345,
      build: base => [
        hazard("spikes", base + 42, 168, 30, 10),
        hazard("wall", base + 142, 120, 27, 58),
        hazard("sign", base + 267, 121, 35, 36),
        ...arc(base + 18, 4, 17, 151, 24),
        ...arc(base + 103, 7, 18, 145, 56),
        ...line(base + 247, 5, 17, 164)
      ]
    },
    {
      id: "NEEDLE ROUTE", label: "精準落地", min: 3, width: 330,
      build: base => [
        hazard("pit", base + 42, 174, 74, 42),
        hazard("crate", base + 151, 153, 20, 25),
        hazard("sign", base + 246, 121, 34, 36),
        ...arc(base + 21, 7, 17, 148, 54),
        ...arc(base + 129, 5, 16, 151, 29),
        ...line(base + 225, 6, 16, 164)
      ]
    }
  ];

  const ITEM_ORDER = ["magnet", "shield", "double"];

  function difficultyTier() {
    if (g.travel > 2500) return 3;
    if (g.travel > 1250) return 2;
    if (g.travel > 460) return 1;
    return 0;
  }

  function spawnPattern() {
    const tier = difficultyTier();
    const eligible = PATTERNS.filter(pattern => pattern.min <= tier);
    let pattern = eligible[(g.patternIndex * 5 + Math.floor(g.travel / 170)) % eligible.length];
    if (eligible.length > 1 && pattern.id === g.lastPattern) {
      pattern = eligible[(eligible.indexOf(pattern) + 1) % eligible.length];
    }

    const base = W + 8;
    g.objects.push(...pattern.build(base));
    g.patternIndex++;
    g.lastPattern = pattern.id;
    g.patternName = `${pattern.id}  /  ${pattern.label}`;
    g.callout = 72;

    if (g.patternIndex % 3 === 0) {
      const kind = ITEM_ORDER[(Math.floor(g.patternIndex / 3) - 1) % ITEM_ORDER.length];
      g.objects.push(item(kind, base + pattern.width + 22, 132));
      pattern = { ...pattern, width: pattern.width + 45 };
    }

    if (g.patternIndex % 4 === 0) {
      g.objects.push(food("mooncake", base + pattern.width + 24, 148));
      pattern = { ...pattern, width: pattern.width + 48 };
    }

    g.spawn = Math.ceil((pattern.width + 72) / g.speed);
  }

  function burst(x, y, color, count = 8) {
    for (let i = 0; i < count; i++) {
      g.particles.push({
        x, y,
        vx: (i % 5 - 2) * 0.45,
        vy: -0.5 - (i % 4) * 0.35,
        life: 14 + i % 8,
        color
      });
    }
  }

  function scoreMultiplier() {
    return g.doubleScore > 0 ? 2 : 1;
  }

  function jellyColor(kind) {
    if (kind === "berry") return C.berry;
    if (kind === "drop") return C.blue;
    return C.gold;
  }

  function collectJelly(object) {
    if (object.got) return;
    object.got = true;
    g.jellies++;
    g.energy = Math.min(1000, g.energy + 1.5);
    g.combo = Math.min(99, g.combo + 1);
    g.comboClock = 150;
    g.score += 100 * scoreMultiplier() * (1 + Math.floor(g.combo / 12));
    burst(object.x, object.y, jellyColor(object.kind), 9);
    tone(610 + (g.combo % 8) * 36, 0.055, 980);
  }

  function collectItem(object) {
    if (object.got) return;
    object.got = true;
    if (object.kind === "magnet") g.magnet = 420;
    if (object.kind === "shield") g.shield = true;
    if (object.kind === "double") g.doubleScore = 360;
    g.pickupText = object.kind === "magnet" ? "星引力" : object.kind === "shield" ? "月光罩" : "甜度 ×2";
    g.pickupTimer = 75;
    g.score += 350 * scoreMultiplier();
    burst(object.x, object.y, object.kind === "shield" ? C.mint : C.gold, 16);
    tone(330, 0.2, 1180, "square", 0.04);
  }

  function collectFood(object) {
    if (object.got) return;
    object.got = true;
    g.energy = Math.min(1000, g.energy + 220);
    g.score += 250 * scoreMultiplier();
    g.pickupText = "月餅  ENERGY +";
    g.pickupTimer = 75;
    burst(object.x, object.y, C.orange, 18);
    tone(280, 0.18, 860, "triangle", 0.04);
  }

  function takeHit(object) {
    if (object.hit || g.inv) return;
    object.hit = true;
    g.combo = 0;
    if (g.shield) {
      g.shield = false;
      g.inv = 45;
      g.flash = 8;
      g.flashKind = "shield";
      burst(PLAYER_X, g.y + 16, C.mint, 20);
      tone(270, 0.17, 870);
      return;
    }

    g.energy = Math.max(0, g.energy - 240);
    g.inv = 70;
    g.shake = 10;
    g.flash = 8;
    g.flashKind = "damage";
    g.speed = Math.max(2.25, g.speed - 0.3);
    burst(PLAYER_X, g.y + 18, C.coral, 13);
    tone(120, 0.16, 45, "sawtooth", 0.05);
    if (g.energy <= 0) {
      g.state = "over";
      g.best = Math.max(g.best, g.score);
      localStorage.setItem("petRunBest", String(g.best));
    }
  }

  function playerBox() {
    return {
      left: 52,
      right: 78,
      top: g.y + (g.slide ? 15 : 2),
      bottom: g.y + 31
    };
  }

  function overlaps(a, b) {
    return a.right > b.x && a.left < b.x + b.w && a.bottom > b.y && a.top < b.y + b.h;
  }

  function updateObjects() {
    for (const object of g.objects) object.x -= g.speed;

    // Collectibles resolve before hazards so a shield picked up on the same beat is fair.
    for (const object of g.objects) {
      if (object.type === "jelly") {
        if (g.magnet && object.x > 12 && object.x < 205) {
          object.x += (PLAYER_X - object.x) * 0.085;
          object.y += (g.y + 15 - object.y) * 0.085;
        }
        if (!object.got && Math.abs(object.x - PLAYER_X) < 15 && Math.abs(object.y - (g.y + 15)) < 21) {
          collectJelly(object);
        }
      }

      if (object.type === "item" && !object.got &&
          Math.abs(object.x - PLAYER_X) < 19 && Math.abs(object.y - (g.y + 15)) < 27) {
        collectItem(object);
      }

      if (object.type === "food" && !object.got &&
          Math.abs(object.x - PLAYER_X) < 18 && Math.abs(object.y - (g.y + 15)) < 25) {
        collectFood(object);
      }
    }

    const box = playerBox();
    for (const object of g.objects) {
      if (object.type === "hazard" && !object.hit) {
        if (object.kind === "pit") {
          if (box.right > object.x && box.left < object.x + object.w && g.y > PLAYER_GROUND_Y - 12) {
            takeHit(object);
          }
        } else if (overlaps(box, object)) {
          takeHit(object);
        }
      }
    }

    g.objects = g.objects.filter(object => object.x > -110 && !object.got);
  }

  function updateParticles() {
    for (const particle of g.particles) {
      particle.x += particle.vx;
      particle.y += particle.vy;
      particle.vy += 0.08;
      particle.life--;
    }
    g.particles = g.particles.filter(particle => particle.life > 0).slice(-70);
  }

  function update() {
    g.frame++;
    g.travel += g.state === "play" ? g.speed : 0.35;

    if (g.state !== "play") {
      updateParticles();
      return;
    }

    g.score += scoreMultiplier();
    g.speed = Math.min(4.85, 2.25 + g.travel / 3300);
    if (g.slide) g.slide--;
    if (g.slideBuffer) g.slideBuffer--;
    if (g.inv) g.inv--;
    if (g.spin) g.spin--;
    if (g.shake) g.shake--;
    if (g.flash) g.flash--;
    if (g.magnet) g.magnet--;
    if (g.doubleScore) g.doubleScore--;
    if (g.callout) g.callout--;
    if (g.pickupTimer) g.pickupTimer--;
    if (g.comboClock) g.comboClock--;
    else if (g.combo && !(g.frame & 31)) g.combo--;

    g.energy = Math.max(0, g.energy - (0.22 + g.speed * 0.018));
    if (g.energy <= 0) {
      g.state = "over";
      g.best = Math.max(g.best, g.score);
      localStorage.setItem("petRunBest", String(g.best));
      return;
    }

    const wasAirborne = !isGrounded();
    g.vy = Math.min(7.2, g.vy + (g.jumpHeld && g.vy < 0 ? 0.2 : 0.38));
    g.y += g.vy;
    if (g.y >= PLAYER_GROUND_Y) {
      if (wasAirborne && g.vy > 2.2) burst(PLAYER_X, GROUND - 1, C.smoke, 6);
      g.y = PLAYER_GROUND_Y;
      g.vy = 0;
      g.jumps = 0;
      g.airFrames = 0;
    } else g.airFrames++;

    if (g.slideBuffer && isGrounded()) {
      g.slide = 32;
      g.slideBuffer = 0;
      tone(190, 0.06, 125);
    }

    if (--g.spawn <= 0) spawnPattern();
    updateObjects();
    updateParticles();
  }

  function rect(x, y, width, height, color) {
    ctx.fillStyle = color;
    ctx.fillRect(Math.round(x), Math.round(y), Math.round(width), Math.round(height));
  }

  function text(value, x, y, size = 8, color = C.cream, align = "left") {
    ctx.save();
    ctx.font = `800 ${size}px ui-monospace, monospace`;
    ctx.textAlign = align;
    ctx.textBaseline = "top";
    ctx.fillStyle = color;
    ctx.fillText(value, x, y);
    ctx.restore();
  }

  function drawWorld() {
    rect(0, 0, W, H, C.sky);
    rect(0, 72, W, 78, C.sky2);

    for (const star of stars) {
      const x = (star.x - g.travel * 0.018 + W) % W;
      rect(x, star.y, (star.x & 3) ? 1 : 2, 1, (g.frame + star.x) & 64 ? C.cream : C.smoke);
    }

    // Hand-pixelled crescent.
    rect(288, 17, 19, 2, "#f2c873");
    rect(283, 19, 28, 5, "#f2c873");
    rect(280, 24, 34, 20, "#f2c873");
    rect(284, 44, 26, 5, "#f2c873");
    rect(289, 49, 17, 2, "#f2c873");
    rect(278, 15, 22, 29, C.sky);

    for (let i = -1; i < 9; i++) {
      const x = i * 58 - (g.travel * 0.07 % 58);
      const height = 22 + (i * 9 & 15);
      rect(x, 94 - height, 45, height, "#30294b");
      rect(x + 7, 88 - height, 4, 4, "#80606f");
    }

    for (let i = -1; i < 12; i++) {
      const x = i * 39 - (g.travel * 0.16 % 39);
      const height = 24 + (i * 11 & 23);
      rect(x, 126 - height, 32, height, "#3a3150");
      rect(x + 5, 116 - height, 3, 8, "#8e5e60");
      rect(x + 20, 111 - height, 5, 13, "#62506d");
    }

    for (const lantern of lanterns) {
      const x = (lantern.x - g.travel * 0.31 + W + 50) % (W + 50) - 25;
      rect(x, 113, 1, lantern.h, C.plum);
      rect(x - 3, 113 + lantern.h, 7, 8, "#855460");
      rect(x - 2, 114 + lantern.h, 5, 5, "#b57955");
    }

    rect(0, 150, W, 29, "#29223d");
    for (let x = -(g.travel % 32); x < W; x += 32) {
      rect(x, 150, 25, 2, "#75556b");
      rect(x + 4, 159, 20, 2, "#46334d");
    }
    rect(0, 179, W, 37, C.deep);
    for (let x = -(g.travel * 1.8 % 28); x < W; x += 28) {
      rect(x, 183, 20, 3, "#302943");
      rect(x + 6, 199, 15, 2, "#242039");
    }
    rect(0, 178, W, 2, C.coral);
  }

  function drawJelly(object) {
    const x = Math.round(object.x);
    const y = Math.round(object.y) + (((g.frame + x) >> 3) & 1 ? -1 : 0);
    const color = jellyColor(object.kind);

    ctx.save();
    ctx.globalAlpha = 0.18;
    rect(x - 7, y - 7, 14, 14, color);
    ctx.restore();

    if (object.kind === "berry") {
      rect(x - 2, y - 8, 3, 3, C.mint);
      rect(x + 1, y - 9, 4, 2, C.mint);
      rect(x - 5, y - 4, 4, 7, "#c33e65");
      rect(x - 2, y - 6, 6, 10, C.berry);
      rect(x + 3, y - 3, 3, 6, "#e14d72");
      rect(x - 1, y - 4, 2, 2, C.cream);
    } else if (object.kind === "drop") {
      rect(x - 1, y - 8, 3, 3, C.cream);
      rect(x - 4, y - 5, 9, 3, "#4f82bd");
      rect(x - 5, y - 2, 11, 5, C.blue);
      rect(x - 3, y + 3, 7, 3, "#5f96cb");
      rect(x - 2, y - 2, 2, 3, C.cream);
    } else {
      rect(x - 2, y - 7, 5, 14, C.orange);
      rect(x - 7, y - 2, 15, 5, C.orange);
      rect(x - 5, y - 5, 4, 4, C.gold);
      rect(x + 2, y - 5, 4, 4, C.gold);
      rect(x - 4, y + 2, 3, 4, C.gold);
      rect(x + 2, y + 2, 3, 4, C.gold);
      rect(x - 1, y - 2, 3, 3, C.cream);
    }
  }

  function drawHazard(object) {
    if (object.kind === "crate" || object.kind === "wall") {
      rect(object.x - 2, object.y - 2, object.w + 4, object.h + 2, C.ink);
      rect(object.x, object.y, object.w, object.h, C.hazardDark);
      rect(object.x + 2, object.y + 2, object.w - 4, object.h - 4, "#65303f");
      rect(object.x, object.y, object.w, 4, C.hazard);
      for (let dx = 2; dx < object.w - 3; dx += 9) {
        rect(object.x + dx, object.y + 1, 4, 2, "#d05a5a");
      }
      rect(object.x + object.w * 0.42, object.y + 5, 3, object.h - 7, "#2b1b2c");
      if (object.kind === "wall") rect(object.x - 3, object.y - 5, object.w + 6, 4, C.hazard);
    }

    if (object.kind === "sign") {
      rect(object.x - 2, object.y - 2, object.w + 4, object.h + 2, C.ink);
      rect(object.x, object.y, object.w, object.h - 3, C.hazardDark);
      rect(object.x, object.y, object.w, 7, C.hazard);
      for (let dx = 3; dx < object.w - 3; dx += 9) {
        rect(object.x + dx, object.y + 8, 4, object.h - 13, "#713241");
        rect(object.x + dx, object.y + object.h - 5, 4, 5, C.hazard);
      }
    }

    if (object.kind === "spikes") {
      for (let x = 0; x < object.w; x += 8) {
        rect(object.x + x + 3, object.y, 3, 3, "#b94755");
        rect(object.x + x + 1, object.y + 3, 7, 7, C.hazardDark);
      }
    }

    if (object.kind === "pit") {
      rect(object.x, object.y, object.w, H - object.y, "#090916");
      rect(object.x - 3, object.y, 5, 4, C.hazard);
      rect(object.x + object.w - 2, object.y, 5, 4, C.hazard);
      for (let x = 7; x < object.w - 5; x += 15) rect(object.x + x, object.y + 11, 6, 2, "#242039");
    }

    if (object.hit) {
      ctx.save();
      ctx.globalAlpha = 0.35;
      rect(object.x, object.y, object.w, object.h, C.smoke);
      ctx.restore();
    }
  }

  function drawItem(object) {
    const x = Math.round(object.x);
    const y = Math.round(object.y) + (((g.frame + x) >> 4) & 1 ? -2 : 0);
    const pulse = (g.frame >> 3) & 1;

    ctx.save();
    ctx.globalAlpha = 0.16 + pulse * 0.06;
    rect(x - 13 - pulse, y - 13 - pulse, 26 + pulse * 2, 26 + pulse * 2, C.glass);
    ctx.restore();
    rect(x - 7, y - 12, 14, 2, C.glass);
    rect(x - 11, y - 8, 2, 16, C.glass);
    rect(x + 9, y - 8, 2, 16, C.glass);
    rect(x - 7, y + 10, 14, 2, C.glass);
    rect(x - 10, y - 10, 3, 3, C.blue);
    rect(x + 7, y + 8, 3, 3, C.blue);
    const orbit = (g.frame >> 2) & 3;
    const orbitX = [0, 13, 0, -13][orbit];
    const orbitY = [-13, 0, 13, 0][orbit];
    rect(x + orbitX - 1, y + orbitY - 1, 3, 3, C.cream);

    if (object.kind === "magnet") {
      rect(x - 6, y - 5, 4, 9, C.coral);
      rect(x + 2, y - 5, 4, 9, C.coral);
      rect(x - 3, y + 2, 6, 4, C.coral);
      rect(x - 6, y - 6, 4, 3, C.blue);
      rect(x + 2, y - 6, 4, 3, C.blue);
    } else if (object.kind === "shield") {
      rect(x - 2, y - 7, 5, 2, C.cream);
      rect(x - 5, y - 5, 11, 5, C.mint);
      rect(x - 4, y, 9, 4, C.mint);
      rect(x - 2, y + 4, 5, 3, C.blue);
    } else {
      rect(x - 6, y - 5, 5, 5, C.gold);
      rect(x + 2, y, 5, 5, C.gold);
      rect(x - 3, y - 2, 6, 4, C.orange);
      rect(x + 1, y - 6, 3, 3, C.cream);
    }
  }

  function drawFood(object) {
    const x = Math.round(object.x);
    const y = Math.round(object.y) + (((g.frame + x) >> 3) & 1 ? -1 : 0);
    ctx.save();
    ctx.globalAlpha = 0.15;
    rect(x - 10, y - 9, 20, 18, C.orange);
    ctx.restore();
    rect(x - 5, y - 12, 2, 3, C.cream);
    rect(x + 3, y - 11, 2, 2, C.orange);
    rect(x - 6, y - 8, 12, 2, "#8a493b");
    rect(x - 9, y - 6, 18, 12, C.orange);
    rect(x - 6, y + 6, 12, 2, "#8a493b");
    rect(x - 8, y - 3, 2, 6, C.gold);
    rect(x + 6, y - 3, 2, 6, C.gold);
    rect(x - 6, y - 5, 12, 10, C.gold);
    // Crescent stamp, never a medical cross.
    rect(x - 3, y - 4, 5, 8, "#bd683d");
    rect(x - 1, y - 4, 4, 6, C.gold);
    rect(x + 3, y - 3, 2, 2, C.cream);
  }

  function drawPlayer() {
    if (g.inv && (g.frame & 3) < 2) return;

    if (g.shield) {
      ctx.save();
      ctx.globalAlpha = 0.38 + ((g.frame & 7) / 30);
      ctx.strokeStyle = C.mint;
      ctx.lineWidth = 2;
      ctx.strokeRect(47, g.y - 3, 36, 38);
      ctx.restore();
    }

    if (g.magnet) {
      ctx.save();
      ctx.globalAlpha = 0.24;
      ctx.strokeStyle = C.coral;
      ctx.strokeRect(42, g.y - 8, 46, 46);
      ctx.restore();
    }

    const sourceX = g.slide ? 96 : g.vy < -0.5 ? 64 : g.vy > 0.7 ? 96 : ((g.frame >> 3) & 1) * 32;
    const drawY = g.y + (g.slide ? 8 : 0);
    const drawHeight = g.slide ? 24 : 32;

    if (g.spin) {
      ctx.save();
      ctx.globalAlpha = 0.18;
      ctx.drawImage(pet, sourceX, 0, 32, 32, 43, drawY + 2, 32, drawHeight);
      ctx.globalAlpha = 0.1;
      ctx.drawImage(pet, sourceX, 0, 32, 32, 37, drawY + 4, 32, drawHeight);
      ctx.restore();
    }

    ctx.save();
    if (g.spin) {
      ctx.translate(PLAYER_X, drawY + 16);
      ctx.rotate(((22 - g.spin) >> 2) * Math.PI / 2);
      drawOutlinedPet(sourceX, -16, -16, 32, drawHeight);
    } else {
      drawOutlinedPet(sourceX, 48, drawY, 32, drawHeight);
    }
    ctx.restore();

    if (!isGrounded()) {
      for (let i = 0; i < 2; i++) {
        rect(53 + i * 9, g.y - 7, 5, 5, i >= g.jumps ? C.gold : "#594d68");
      }
    }
    rect(52, GROUND + 2, 27, 3, "#0d0c1b88");
  }

  function drawOutlinedPet(sourceX, x, y, width, height) {
    petMaskCtx.clearRect(0, 0, 32, 32);
    petMaskCtx.globalCompositeOperation = "source-over";
    petMaskCtx.drawImage(pet, sourceX, 0, 32, 32, 0, 0, 32, 32);
    petMaskCtx.globalCompositeOperation = "source-in";
    petMaskCtx.fillStyle = C.cream;
    petMaskCtx.fillRect(0, 0, 32, 32);
    petMaskCtx.globalCompositeOperation = "source-over";
    ctx.drawImage(petMask, x - 1, y, width, height);
    ctx.drawImage(petMask, x + 1, y, width, height);
    ctx.drawImage(petMask, x, y - 1, width, height);
    ctx.drawImage(petMask, x, y + 1, width, height);
    ctx.drawImage(pet, sourceX, 0, 32, 32, x, y, width, height);
  }

  function activeItemLabel() {
    if (g.magnet) return `磁  ${Math.ceil(g.magnet / 60)}s`;
    if (g.doubleScore) return `×2  ${Math.ceil(g.doubleScore / 60)}s`;
    if (g.shield) return "盾  READY";
    return "";
  }

  function drawHud() {
    text(String(g.score).padStart(7, "0"), 13, 12, 9, C.cream);
    text("SCORE", 13, 24, 5, C.smoke);

    rect(137, 9, 76, 16, "#17152ccc");
    drawJelly({ x: 146, y: 17, kind: "berry" });
    text(`× ${String(g.jellies).padStart(2, "0")}`, 160, 13, 8, C.cream);

    const itemLabel = activeItemLabel();
    if (itemLabel) {
      rect(218, 9, 71, 16, "#17152ccc");
      text(itemLabel, 253, 13, 7, g.shield ? C.mint : C.gold, "center");
    }

    text("ENERGY", 300, 7, 4, C.smoke);
    rect(299, 13, 73, 8, C.deep);
    rect(301, 15, 69, 4, "#403852");
    rect(301, 15, Math.ceil(69 * g.energy / 1000), 4, g.energy > 280 ? C.mint : C.coral);

    if (g.combo >= 5) text(`${g.combo} CHAIN`, 16, 34, 6, C.gold);
    if (g.callout) {
      const alpha = Math.min(1, g.callout / 12);
      ctx.save();
      ctx.globalAlpha = alpha;
      rect(101, 31, 182, 14, "#17152ccc");
      text(g.patternName, 192, 35, 6, C.cream, "center");
      ctx.restore();
    }
    if (g.pickupTimer) {
      const alpha = Math.min(1, g.pickupTimer / 12);
      ctx.save();
      ctx.globalAlpha = alpha;
      text(g.pickupText, PLAYER_X, g.y - 17, 6, C.cream, "center");
      ctx.restore();
    }
  }

  function drawOverlay() {
    if (g.state === "title") {
      rect(0, 0, W, H, "#17152c55");
      text("PET RUN", 192, 39, 27, C.cream, "center");
      text("SWEET ROUTE  /  月 夜 市 集", 192, 70, 7, C.gold, "center");
      text("沿著 Jelly 讀路線；找光泡、躲警示紋", 192, 88, 6, C.cream, "center");
      rect(45, 100, 294, 35, "#17152cb8");
      drawJelly({ x: 82, y: 113, kind: "berry" });
      drawFood({ x: 151, y: 113, kind: "mooncake" });
      drawItem({ x: 228, y: 113, kind: "magnet" });
      drawHazard({ x: 292, y: 108, w: 24, h: 10, kind: "spikes", hit: false });
      text("吃分", 82, 124, 5, C.cream, "center");
      text("補 ENERGY", 151, 124, 5, C.orange, "center");
      text("拿 POWER", 228, 129, 5, C.mint, "center");
      text("躲危險", 304, 124, 5, C.coral, "center");
      if ((g.frame & 63) < 48) {
        rect(125, 148, 134, 22, C.deep);
        text("SPACE  開始挑戰", 192, 155, 8, C.gold, "center");
      }
      text("ENERGY 下降中 · 找月餅補充", 192, 177, 5, C.orange, "center");
      text(`BEST  ${String(g.best).padStart(7, "0")}`, 192, 190, 6, C.smoke, "center");
    }

    if (g.state === "pause") {
      rect(126, 81, 132, 48, C.deep);
      text("夜風暫停", 192, 91, 13, C.cream, "center");
      text("按 P 繼續", 192, 113, 7, C.gold, "center");
    }

    if (g.state === "over") {
      rect(108, 53, 168, 105, C.deep);
      text("路線中斷", 192, 65, 14, C.cream, "center");
      text(String(g.score).padStart(7, "0"), 192, 91, 16, C.gold, "center");
      text(`JELLY ${g.jellies}  /  BEST ${String(g.best).padStart(7, "0")}`, 192, 117, 6, C.smoke, "center");
      if ((g.frame & 63) < 48) text("SPACE  再跑一次", 192, 140, 7, C.coral, "center");
    }
  }

  function render() {
    canvas.dataset.gameState = JSON.stringify(debugState());
    ctx.save();
    if (g.shake) ctx.translate((g.frame * 3) % 5 - 2, (g.frame * 5) % 3 - 1);
    drawWorld();
    for (const object of g.objects) if (object.type === "hazard") drawHazard(object);
    for (const object of g.objects) if (object.type === "food") drawFood(object);
    for (const object of g.objects) if (object.type === "item") drawItem(object);
    for (const object of g.objects) if (object.type === "jelly") drawJelly(object);
    if (g.state !== "title") drawPlayer();
    for (const particle of g.particles) {
      ctx.globalAlpha = Math.min(1, particle.life / 6);
      rect(particle.x, particle.y, 2, 2, particle.color);
    }
    ctx.globalAlpha = 1;
    if (g.state !== "title") drawHud();
    drawOverlay();
    if (g.flash) rect(0, 0, W, H, g.flashKind === "shield" ? "#75d6ba2b" : "#ff496d33");
    ctx.restore();
  }

  function loop(timestamp) {
    if (!g.last) g.last = timestamp;
    g.acc += Math.min(80, timestamp - g.last);
    g.last = timestamp;
    while (g.acc >= 1000 / 60) {
      update();
      g.acc -= 1000 / 60;
    }
    render();
    requestAnimationFrame(loop);
  }

  function debugState() {
    return {
    state: g.state, jumps: g.jumps, airFrames: g.airFrames, y: Math.round(g.y), slide: g.slide,
    score: g.score, jellies: g.jellies, energy: Math.round(g.energy),
    shield: g.shield, magnet: g.magnet, doubleScore: g.doubleScore,
    tier: difficultyTier(), pattern: g.lastPattern,
    objectTypes: [...new Set(g.objects.map(object => object.type === "hazard" ? object.kind : object.type))]
    };
  }

  // Read-only state hook used by the simulator smoke test.
  window.__petRunDebug = debugState;

  pet.addEventListener("load", () => {
    setTimeout(() => document.querySelector("#boot").classList.add("done"), 300);
  });
  pet.addEventListener("error", () => {
    document.querySelector("#boot").textContent = "找不到 PET 圖格";
  });
  requestAnimationFrame(loop);
})();
