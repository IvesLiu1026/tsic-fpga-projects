"use strict";

(() => {
  const canvas = document.querySelector("#game");
  const ctx = canvas.getContext("2d", { alpha: false });
  ctx.imageSmoothingEnabled = false;

  const W = 320, H = 240, HORIZON = 69, HIT_DEPTH = 230;
  const C = {
    void: "#050711", ink: "#eafcf7", muted: "#8790a8", cyan: "#50f2d0",
    cyan2: "#1bb7a2", amber: "#ffce55", magenta: "#ff5d9e", hit: "#ff496d",
    sky0: "#080b18", sky1: "#11172d", sky2: "#1d2940", fog: "#475875",
    road0: "#15192c", road1: "#1d2338", edge: "#31445c", stone: "#283049",
    jungle0: "#0a1820", jungle1: "#102c30", white: "#f4fff8"
  };

  const PATTERNS = [
    [0b000, 0b010, 0], [0b001, 0b110, 0], [0b100, 0b011, 1], [0b010, 0b101, 0],
    [0b011, 0b100, 0], [0b110, 0b001, 1], [0b001, 0b010, 1], [0b100, 0b010, 0],
    [0b010, 0b001, 0], [0b010, 0b100, 1], [0b101, 0b010, 0], [0b001, 0b100, 1],
    [0b100, 0b001, 0], [0b000, 0b111, 0], [0b010, 0b101, 1], [0b001, 0b110, 1]
  ]; // [obstacle mask, safe coin mask, 0 jump / 1 slide]

  const stars = Array.from({ length: 38 }, (_, i) => ({
    x: (i * 83 + 29) % W, y: 8 + ((i * 47) % 54), b: i % 5 === 0
  }));

  const game = {
    state: "title", frame: 0, last: 0, acc: 0, lane: 1, laneVisual: 1,
    jump: 0, slide: 0, phase: 0, jumpBuffer: 0, slideBuffer: 0, phaseBuffer: 0, speed: 1.14,
    distance: 0, score: 0, high: Number(localStorage.getItem("runewayHigh") || 0),
    combo: 0, comboClock: 0, health: 3, invuln: 0, flash: 0, collectFlash: 0,
    phaseEnergy: 8, phaseFlash: 0,
    spawnClock: 0, pattern: 0, rows: [], particles: [], scroll: 0, curve: 0,
    shake: 0, muted: false, demoClock: 0
  };

  const held = { left: false, right: false };
  let audio;

  function ensureAudio() {
    if (!audio) audio = new (window.AudioContext || window.webkitAudioContext)();
    if (audio.state === "suspended") audio.resume();
  }

  function chirp(freq, duration = .05, type = "square", gain = .035, end = freq) {
    if (game.muted) return;
    ensureAudio();
    const o = audio.createOscillator(), g = audio.createGain();
    const now = audio.currentTime;
    o.type = type; o.frequency.setValueAtTime(freq, now); o.frequency.exponentialRampToValueAtTime(end, now + duration);
    g.gain.setValueAtTime(gain, now); g.gain.exponentialRampToValueAtTime(.0001, now + duration);
    o.connect(g).connect(audio.destination); o.start(now); o.stop(now + duration);
  }

  function startGame() {
    Object.assign(game, {
      state: "play", lane: 1, laneVisual: 1, jump: 0, slide: 0, phase: 0, jumpBuffer: 0,
      slideBuffer: 0, phaseBuffer: 0, speed: 1.14, distance: 0, score: 0, combo: 0, comboClock: 0,
      health: 3, invuln: 0, flash: 0, collectFlash: 0, spawnClock: 14,
      phaseEnergy: 8, phaseFlash: 0, pattern: (game.frame >> 3) & 15,
      rows: [], particles: [], scroll: 0, shake: 0
    });
    chirp(220, .16, "square", .05, 660);
  }

  function input(action, down = true) {
    if (action === "mute" && down) { game.muted = !game.muted; return; }
    if (action === "pause" && down) {
      if (game.state === "play") game.state = "pause";
      else if (game.state === "pause") game.state = "play";
      chirp(330, .04); return;
    }
    if (action === "left" || action === "right") held[action] = down;
    if (!down) return;
    if (game.state === "title" || game.state === "over") { startGame(); return; }
    if (game.state === "pause") { game.state = "play"; return; }
    if (game.state !== "play") return;

    if (action === "left" && game.lane > 0) {
      game.lane--; chirp(180, .035, "square", .02, 145);
    } else if (action === "right" && game.lane < 2) {
      game.lane++; chirp(180, .035, "square", .02, 220);
    } else if (action === "jump") {
      game.jumpBuffer = 7;
    } else if (action === "slide") {
      game.slideBuffer = 7;
    } else if (action === "phase") {
      game.phaseBuffer = 7;
    }
  }

  const keymap = {
    ArrowLeft: "left", KeyA: "left", ArrowRight: "right", KeyD: "right",
    ArrowUp: "jump", KeyW: "jump", Space: "jump", Enter: "jump",
    ArrowDown: "slide", KeyS: "slide", ShiftLeft: "slide",
    KeyE: "phase", KeyX: "phase",
    KeyP: "pause", Escape: "pause", KeyM: "mute"
  };

  addEventListener("keydown", e => {
    const action = keymap[e.code]; if (!action) return;
    e.preventDefault(); if (!e.repeat) input(action, true);
  });
  addEventListener("keyup", e => { const action = keymap[e.code]; if (action) input(action, false); });
  addEventListener("blur", () => { held.left = held.right = false; });
  canvas.addEventListener("pointerdown", () => input("jump", true));

  document.querySelectorAll("[data-action]").forEach(button => {
    const action = button.dataset.action;
    const down = e => { e.preventDefault(); button.classList.add("active"); input(action, true); };
    const up = e => { e.preventDefault(); button.classList.remove("active"); input(action, false); };
    button.addEventListener("pointerdown", down); button.addEventListener("pointerup", up);
    button.addEventListener("pointercancel", up); button.addEventListener("pointerleave", up);
  });

  function spawnRow() {
    if (game.rows.length >= 8) return;
    const p = PATTERNS[game.pattern & 15];
    game.rows.push({ depth: 1, previous: 1, blocks: p[0], coins: p[1], kind: p[2], hit: false });
    game.pattern = (game.pattern + 5 + ((game.distance >> 7) & 3)) & 15;
  }

  function burst(x, y, color, count = 7) {
    for (let i = 0; i < count; i++) game.particles.push({
      x, y, vx: ((i * 13) % 9 - 4) * .28, vy: -(.4 + ((i * 7) % 6) * .18),
      life: 16 + (i % 7), color
    });
  }

  function collect(row) {
    const mask = 1 << game.lane;
    if (!(row.coins & mask)) return;
    row.coins &= ~mask;
    game.combo = Math.min(15, game.combo + 1); game.comboClock = 180;
    game.score += 10 * (1 + (game.combo >> 2)); game.collectFlash = 5;
    game.phaseEnergy = Math.min(24, game.phaseEnergy + 1);
    burst(laneX(game.lane, HIT_DEPTH), 188, C.cyan, 9);
    chirp(660 + game.combo * 24, .055, "square", .025, 920 + game.combo * 28);
  }

  function crossObstacle(row) {
    const mask = 1 << game.lane;
    if (row.blocks & mask) {
      const clear = row.kind === 0 ? game.jump > 10 : game.slide > 5;
      if (clear) {
        game.combo = Math.min(15, game.combo + 2); game.comboClock = 180;
        game.score += 35 * (1 + (game.combo >> 2));
        game.phaseEnergy = Math.min(24, game.phaseEnergy + 3);
        burst(laneX(game.lane, HIT_DEPTH), 194, row.kind ? C.magenta : C.amber, 10);
        chirp(row.kind ? 520 : 460, .08, "square", .03, 760);
      } else if (game.phase) {
        game.phase = 0; game.phaseFlash = 8;
        game.combo = Math.min(15, game.combo + 3); game.comboClock = 180;
        game.score += 75 * (1 + (game.combo >> 2));
        burst(laneX(game.lane, HIT_DEPTH), 190, C.cyan, 18);
        chirp(310, .16, "square", .055, 1120);
      } else if (!game.invuln) {
        game.health--; game.invuln = 55; game.flash = 12; game.shake = 10;
        game.combo = 0; game.speed = Math.max(1.1, game.speed - .18);
        chirp(110, .18, "sawtooth", .07, 48);
        if (game.health === 0) {
          game.state = "over"; game.high = Math.max(game.high, game.score);
          localStorage.setItem("runewayHigh", String(game.high));
        }
      }
    } else if (row.blocks && ((row.blocks << 1 | row.blocks >> 1) & mask)) {
      game.combo = Math.min(15, game.combo + 1); game.comboClock = 180;
      game.score += 18 * (1 + (game.combo >> 2));
      game.phaseEnergy = Math.min(24, game.phaseEnergy + 2);
      burst(laneX(game.lane, HIT_DEPTH), 202, C.white, 5);
    }
  }

  function update() {
    game.frame++; game.demoClock++; game.scroll = (game.scroll + (game.state === "play" ? game.speed : .7)) % 1024;
    const curveWave = ((game.distance >> 7) + (game.frame >> 7)) & 7;
    game.curve = [0, 5, 10, 5, 0, -5, -10, -5][curveWave];

    if (game.state !== "play") {
      if (game.state === "title" && game.frame % 90 === 0) game.pattern = (game.pattern + 1) & 15;
      updateParticles(); return;
    }
    if (held.left && held.right && game.frame % 12 === 0) { game.state = "pause"; held.left = held.right = false; return; }

    game.laneVisual += (game.lane - game.laneVisual) * .32;
    if (game.jumpBuffer) game.jumpBuffer--;
    if (game.slideBuffer) game.slideBuffer--;
    if (game.phaseBuffer) game.phaseBuffer--;
    if (game.jump) game.jump--;
    if (game.slide) game.slide--;
    if (game.jumpBuffer && !game.jump && !game.slide) {
      game.jump = 42; game.jumpBuffer = 0; chirp(240, .09, "square", .025, 420);
    } else if (game.slideBuffer && !game.slide && game.jump < 6) {
      game.slide = 30; game.slideBuffer = 0; chirp(190, .07, "square", .025, 125);
    }
    if (game.phaseBuffer && !game.phase && game.phaseEnergy >= 8) {
      game.phase = 18; game.phaseEnergy -= 8; game.phaseBuffer = 0; game.phaseFlash = 3;
      chirp(260, .12, "square", .04, 820);
    }
    if (game.phase) game.phase--;
    if (game.invuln) game.invuln--;
    if (game.flash) game.flash--;
    if (game.collectFlash) game.collectFlash--;
    if (game.phaseFlash) game.phaseFlash--;
    if (game.shake) game.shake--;
    if (game.comboClock) game.comboClock--; else if (game.combo && !(game.frame & 31)) game.combo--;

    game.distance += game.speed;
    game.score += 1 + (game.combo >> 3);
    game.speed = Math.min(2.28, 1.14 + game.distance / 5600);
    game.spawnClock--;
    if (game.spawnClock <= 0) {
      spawnRow();
      game.spawnClock = Math.max(24, 48 - Math.floor(game.distance / 650));
    }

    for (const row of game.rows) {
      row.previous = row.depth; row.depth += game.speed;
      if (row.previous < HIT_DEPTH && row.depth >= HIT_DEPTH) { collect(row); crossObstacle(row); row.hit = true; }
    }
    game.rows = game.rows.filter(row => row.depth < 270);
    updateParticles();
  }

  function updateParticles() {
    for (const p of game.particles) { p.x += p.vx; p.y += p.vy; p.vy += .06; p.life--; }
    game.particles = game.particles.filter(p => p.life > 0).slice(-48);
  }

  function curveAt(y) {
    const r = Math.max(0, y - HORIZON);
    if (r < 22) return game.curve / 8;
    if (r < 48) return game.curve / 4;
    if (r < 82) return game.curve / 2;
    return game.curve;
  }

  function project(depth) {
    const y = HORIZON + depth * depth / 512;
    return { y, spread: 8 + depth / 2, scale: 1 + (depth >> 5) };
  }

  function laneX(lane, depth) {
    const p = project(depth);
    return 160 + (lane - 1) * p.spread + curveAt(p.y);
  }

  function drawWorld() {
    ctx.fillStyle = C.sky0; ctx.fillRect(0, 0, W, H);
    ctx.fillStyle = C.sky1; ctx.fillRect(0, 28, W, 42);
    ctx.fillStyle = C.sky2; ctx.fillRect(0, 55, W, 28);
    for (const s of stars) {
      const x = (s.x - Math.floor(game.scroll * .025) + W) % W;
      ctx.fillStyle = s.b && (game.frame & 32) ? C.cyan : C.fog;
      ctx.fillRect(x, s.y, s.b ? 2 : 1, 1);
    }

    // Echo moon and distant gate.
    ctx.fillStyle = "#263652"; ctx.fillRect(146, 20, 28, 28);
    ctx.fillStyle = C.sky1; ctx.fillRect(150, 24, 20, 20);
    ctx.fillStyle = game.phase && (game.frame & 1) ? C.cyan : C.cyan2;
    ctx.fillRect(159, 27, 2, 16);
    ctx.fillStyle = "#17283a";
    for (let x = -24; x < W + 30; x += 34) {
      const h = 13 + ((x * 7) & 11); ctx.fillRect(x - Math.floor(game.scroll * .08) % 34, HORIZON - h, 25, h);
    }
    ctx.fillStyle = C.jungle1;
    for (let x = -20; x < W + 30; x += 24) {
      const xx = x - Math.floor(game.scroll * .17) % 24;
      ctx.fillRect(xx, 62, 4, 18); ctx.fillRect(xx - 5, 65, 14, 4);
    }

    for (let y = HORIZON; y < H; y++) {
      const r = y - HORIZON;
      const half = 12 + (r * 148 >> 7);
      const center = 160 + curveAt(y);
      const left = Math.floor(center - half), right = Math.floor(center + half);
      ctx.fillStyle = ((y + (game.scroll >> 2)) & 8) ? C.road0 : C.road1;
      ctx.fillRect(left, y, right - left + 1, 1);
      ctx.fillStyle = (y & 4) ? C.edge : C.cyan2;
      ctx.fillRect(left - Math.max(1, r >> 5), y, Math.max(1, r >> 5), 1);
      ctx.fillRect(right + 1, y, Math.max(1, r >> 5), 1);

      const lane = Math.floor(half / 3);
      const dash = ((Math.floor(game.scroll) + r * 2) & 31) < Math.max(2, r >> 3);
      if (dash) {
        ctx.fillStyle = r < 25 ? C.fog : C.amber;
        const thick = Math.max(1, r >> 6);
        ctx.fillRect(Math.floor(center - lane), y, thick, 1);
        ctx.fillRect(Math.floor(center + lane), y, thick, 1);
      }
      if (r > 36 && ((Math.floor(game.scroll) + y * 3) & 63) < 2) {
        ctx.fillStyle = C.stone; ctx.fillRect(Math.floor(center - half * .72), y, Math.max(1, half >> 3), 1);
        ctx.fillRect(Math.floor(center + half * .37), y, Math.max(1, half >> 4), 1);
      }
    }
  }

  function drawCoin(x, y, s) {
    const w = Math.max(1, s * 2), h = Math.max(2, s * 3);
    ctx.fillStyle = "#173d42"; ctx.fillRect(x - w, y - h, w * 2 + 1, h * 2 + 1);
    ctx.fillStyle = C.cyan; ctx.fillRect(x - w, y - h + s, w * 2 + 1, Math.max(1, s));
    ctx.fillRect(x - w, y + h - s, w * 2 + 1, Math.max(1, s));
    ctx.fillRect(x - w, y - h, Math.max(1, s), h * 2 + 1);
    ctx.fillRect(x + w - s + 1, y - h, Math.max(1, s), h * 2 + 1);
    ctx.fillStyle = C.white; ctx.fillRect(x - Math.max(1, s >> 1), y - h + s, Math.max(1, s >> 1), Math.max(1, s));
  }

  function drawObstacle(x, y, s, kind) {
    const w = 4 * s;
    ctx.fillStyle = "#080b13"; ctx.fillRect(x - w - s, y + s * 2, w * 2 + s * 2, Math.max(1, s));
    if (kind === 0) {
      ctx.fillStyle = "#452f32"; ctx.fillRect(x - w, y - s * 4, w * 2, s * 6);
      ctx.fillStyle = C.amber; ctx.fillRect(x - w, y - s * 4, w * 2, Math.max(1, s));
      ctx.fillRect(x - s, y - s * 3, s * 2, s * 4);
      ctx.fillStyle = "#fff1a6"; ctx.fillRect(x - s, y - s * 3, s, s);
    } else {
      ctx.fillStyle = "#3e243d"; ctx.fillRect(x - w - s, y - s * 8, (w + s) * 2, s * 3);
      ctx.fillRect(x - w - s, y - s * 8, s, s * 9);
      ctx.fillRect(x + w, y - s * 8, s, s * 9);
      ctx.fillStyle = C.magenta; ctx.fillRect(x - w, y - s * 7, w * 2, Math.max(1, s));
      ctx.fillRect(x - s, y - s * 8, s * 2, s * 2);
    }
  }

  function drawRows() {
    const rows = [...game.rows].sort((a, b) => a.depth - b.depth);
    for (const row of rows) {
      const p = project(row.depth); if (p.y > 224) continue;
      for (let lane = 0; lane < 3; lane++) {
        const x = laneX(lane, row.depth), mask = 1 << lane;
        if (row.coins & mask) drawCoin(Math.round(x), Math.round(p.y - p.scale * 3), p.scale);
        if (row.blocks & mask) drawObstacle(Math.round(x), Math.round(p.y), p.scale, row.kind);
      }
    }
  }

  function jumpHeight() {
    if (!game.jump) return 0;
    const t = 42 - game.jump;
    return Math.sin(t / 42 * Math.PI) * 39;
  }

  function drawPlayer() {
    const x = Math.round(160 + (game.laneVisual - 1) * 123 + curveAt(205));
    const y = Math.round(207 - jumpHeight() + (game.frame & 1));
    if (game.phase) {
      ctx.save(); ctx.globalAlpha = .42; ctx.fillStyle = game.frame & 1 ? C.cyan : C.cyan2;
      ctx.fillRect(x - 16, y - 24, 4, 24); ctx.fillRect(x + 12, y - 24, 4, 24);
      ctx.globalAlpha = .18; ctx.fillRect(x - 22, y - 19, 3, 18); ctx.fillRect(x + 19, y - 19, 3, 18);
      ctx.restore();
    }
    if (game.invuln && (game.frame & 2)) return;
    ctx.fillStyle = "#080a12"; ctx.fillRect(x - 12, 211, 24, 3);
    if (game.slide) {
      ctx.fillStyle = C.cyan2; ctx.fillRect(x - 10, y - 6, 19, 8);
      ctx.fillStyle = C.white; ctx.fillRect(x + 5, y - 9, 6, 6);
      ctx.fillStyle = C.magenta; ctx.fillRect(x - 8, y + 2, 7, 3);
      return;
    }
    // KITE, the original relic courier: cyan mantle, pale mask, magenta scarf.
    const stride = game.frame & 4 ? 2 : -2;
    ctx.fillStyle = "#112d35"; ctx.fillRect(x - 7, y - 19, 14, 16);
    ctx.fillStyle = C.cyan2; ctx.fillRect(x - 9, y - 16, 4, 12); ctx.fillRect(x + 5, y - 16, 4, 12);
    ctx.fillStyle = C.cyan; ctx.fillRect(x - 5, y - 17, 10, 4); ctx.fillRect(x - 6, y - 11, 12, 3);
    ctx.fillStyle = C.white; ctx.fillRect(x - 5, y - 27, 10, 9);
    ctx.fillStyle = C.void; ctx.fillRect(x - 3, y - 24, 2, 2); ctx.fillRect(x + 2, y - 24, 2, 2);
    ctx.fillStyle = C.amber; ctx.fillRect(x - 1, y - 21, 3, 2);
    ctx.fillStyle = C.magenta; ctx.fillRect(x + 5, y - 19, 8 + (game.frame & 3), 3);
    ctx.fillStyle = C.white; ctx.fillRect(x - 6 + stride, y - 3, 5, 5); ctx.fillRect(x + 1 - stride, y - 3, 5, 5);
  }

  function text(str, x, y, size = 8, color = C.ink, align = "left") {
    ctx.save(); ctx.font = `700 ${size}px ui-monospace, monospace`; ctx.textAlign = align;
    ctx.textBaseline = "top"; ctx.fillStyle = color; ctx.fillText(str, x, y); ctx.restore();
  }

  function panel(x, y, w, h) {
    ctx.fillStyle = "#050711d9"; ctx.fillRect(x, y, w, h);
    ctx.fillStyle = C.edge; ctx.fillRect(x, y, w, 1); ctx.fillRect(x, y + h - 1, w, 1);
  }

  function drawHud() {
    panel(5, 5, 310, 20);
    text(String(game.score).padStart(7, "0"), 11, 9, 9, C.white);
    text(`FLOW x${1 + (game.combo >> 2)}`, 160, 9, 8, game.combo ? C.cyan : C.muted, "center");
    for (let i = 0; i < 3; i++) {
      const charged = game.phaseEnergy >= (i + 1) * 8;
      ctx.fillStyle = charged ? (game.phase ? C.white : C.cyan) : "#243044";
      ctx.fillRect(244 + i * 9, 10, 6, 6);
    }
    for (let i = 0; i < 3; i++) {
      ctx.fillStyle = i < game.health ? C.magenta : "#39223a";
      ctx.fillRect(287 + i * 7, 10, 5, 7); ctx.fillRect(285 + i * 7, 12, 9, 3);
    }
    if (game.combo > 2) text(`${game.combo} CHAIN`, 160, 29, 7, C.amber, "center");
  }

  function drawTitle() {
    panel(35, 31, 250, 84);
    text("TSIC  ARCADE", 160, 40, 8, C.cyan, "center");
    text("RUNEWAY", 160, 55, 25, C.white, "center");
    text("// ECHO VAULT", 160, 83, 11, C.amber, "center");
    text("THREE LANES. ONE LIVING ROAD.", 160, 102, 6, C.muted, "center");
    if ((game.frame & 63) < 44) {
      panel(79, 174, 162, 20); text("PRESS ACTION TO RUN", 160, 180, 8, C.cyan, "center");
    }
    text(`VAULT RECORD  ${String(game.high).padStart(7, "0")}`, 160, 220, 7, C.muted, "center");
  }

  function drawPause() {
    panel(91, 87, 138, 56); text("ECHO HELD", 160, 98, 14, C.white, "center");
    text("ANY ACTION TO RESUME", 160, 122, 7, C.cyan, "center");
  }

  function drawOver() {
    panel(54, 63, 212, 104); text("SIGNAL LOST", 160, 74, 17, C.magenta, "center");
    text(`RUN  ${String(game.score).padStart(7, "0")}`, 160, 105, 9, C.white, "center");
    text(`BEST ${String(game.high).padStart(7, "0")}`, 160, 120, 8, C.amber, "center");
    if ((game.frame & 63) < 44) text("PRESS JUMP TO RE-LINK", 160, 147, 7, C.cyan, "center");
  }

  function render() {
    ctx.save();
    if (game.shake) ctx.translate(((game.frame * 5) % 5) - 2, ((game.frame * 3) % 3) - 1);
    drawWorld(); drawRows(); if (game.state !== "title") drawPlayer();
    for (const p of game.particles) { ctx.globalAlpha = Math.min(1, p.life / 8); ctx.fillStyle = p.color; ctx.fillRect(p.x | 0, p.y | 0, 2, 2); }
    ctx.globalAlpha = 1;
    if (game.state === "title") drawTitle(); else drawHud();
    if (game.state === "pause") drawPause();
    if (game.state === "over") drawOver();
    if (game.flash && (game.frame & 2)) { ctx.fillStyle = "#ff496d55"; ctx.fillRect(0, 0, W, H); }
    if (game.collectFlash) { ctx.fillStyle = "#50f2d018"; ctx.fillRect(0, 0, W, H); }
    if (game.phaseFlash) {
      ctx.strokeStyle = game.phaseFlash & 1 ? C.white : C.cyan;
      ctx.lineWidth = 2; ctx.strokeRect(6 + game.phaseFlash * 2, 6 + game.phaseFlash * 2,
        W - 12 - game.phaseFlash * 4, H - 12 - game.phaseFlash * 4);
    }
    ctx.restore();
  }

  function loop(now) {
    if (!game.last) game.last = now;
    game.acc += Math.min(80, now - game.last); game.last = now;
    while (game.acc >= 1000 / 60) { update(); game.acc -= 1000 / 60; }
    render(); requestAnimationFrame(loop);
  }

  render();
  setTimeout(() => document.querySelector("#boot").classList.add("done"), 520);
  requestAnimationFrame(loop);
})();
