"use strict";

/*
 * Browser/Node semantic model for T3-G01-A BIT NUT RUSH.
 *
 * Keep the base numeric gameplay constants aligned with:
 *   fpga/src/game/bit_nut_defs.vh
 *   fpga/src/game/bit_nut_state.v
 *
 * Browser-only world extensions are deliberately expressed as small,
 * fixed-size pools and scalar terrain state so they can be ported to RTL
 * without introducing an unbounded object list.
 */
(function expose(factory) {
  const api = factory();
  if (typeof module !== "undefined" && module.exports) {
    module.exports = api;
  } else {
    globalThis.BitNutModel = api;
  }
})(function buildModel() {
  const C = Object.freeze({
    W: 320,
    H: 240,
    HUD_H: 20,
    PLAYER_W: 20,
    PLAYER_H: 24,
    PLAYER_MIN_X: 16,
    PLAYER_MAX_X: 184,
    GROUND_Y: 184,
    CEILING_Y: 32,
    GROUND_Q4: 184 << 4,
    CEILING_Q4: 32 << 4,
    MOVE_SPEED: 3,
    JUMP_V_Q4: -76,
    GRAVITY_Q4: 6,
    GAME_FRAMES: 90 * 60,
    SLOT_COUNT: 8,
    RAIN_BURST_MIN: 2,
    RAIN_BURST_MAX: 3,
    RAIN_GAP_BASE: 16,
    RAIN_GAP_MASK: 15,
    RAIN_DROP_GAP: 2,
    INITIAL_SPAWN: 6,
    GROUND_ITEM_Y: 192,
    GROUND_ITEM_GAP_BASE: 42,
    GROUND_ITEM_GAP_MASK: 31,
    WORLD_SPEED: 2,
    TERRAIN_PLATFORM_LOW: 0,
    TERRAIN_PLATFORM_HIGH: 1,
    TERRAIN_GAP_NARROW: 2,
    TERRAIN_GAP_WIDE: 3,
    TERRAIN_GAP_BASE: 90,
    TERRAIN_GAP_MASK: 63,
    WORLD_RETRY_GAP: 12,
    TERRAIN_WIDTHS: Object.freeze([64, 64, 48, 64]),
    PLATFORM_LOW_Y: 176,
    PLATFORM_HIGH_Y: 144,
    FALL_DAMAGE_Y: 224,
    HP_MAX: 3,
    RISK_MAX: 127,
    SHIELD_TIME: 1,
    FLIGHT_TIME: 300,
    MAGNET_TIME: 240,
    CLONE_TIME: 240,
    GHOST_TIME: 180,
    DOUBLE_TIME: 240,
    MIRROR_TIME: 180,
    INVERT_TIME: 180,
    INV_TIME: 60,
    CHORD_SHORT_FRAMES: 3,
    CHORD_LONG_FRAMES: 45,
    ITEM_COIN: 0,
    ITEM_GOLD: 1,
    ITEM_SHIELD: 2,
    ITEM_FLIGHT: 3,
    ITEM_MAGNET: 4,
    ITEM_HEAL: 5,
    ITEM_CLONE: 6,
    ITEM_GHOST: 7,
    ITEM_DOUBLE: 8,
    ITEM_PLUS: 9,
    ITEM_MINUS: 10,
    ITEM_MIRROR: 11,
    ITEM_INVERT: 12,
    STATE_TITLE: "title",
    STATE_PLAY: "play",
    STATE_PAUSE: "pause",
    STATE_OVER: "over"
  });

  const ITEM_NAMES = Object.freeze([
    "COIN", "GOLD", "SHIELD", "FLIGHT", "MAGNET", "HEAL", "CLONE",
    "GHOST", "2X", "PLUS", "MINUS", "MIRROR", "INVERT"
  ]);

  function clamp(value, low, high) {
    return Math.max(low, Math.min(high, value));
  }

  function worldSpeed(game) {
    return game.risk >= 96 ? 3 : C.WORLD_SPEED;
  }

  function nextLfsr(value) {
    const feedback =
      ((value >> 15) ^ (value >> 13) ^ (value >> 12) ^ (value >> 10)) & 1;
    return ((value << 1) & 0xffff) | feedback;
  }

  function emptySlots(count = C.SLOT_COUNT, source = "rain") {
    return Array.from({ length: count }, () => ({
      valid: false,
      x: 0,
      y: 0,
      type: C.ITEM_COIN,
      scattered: false,
      source
    }));
  }

  function blankInput() {
    return { left: false, right: false, jump: false, bank: false, menu: false };
  }

  function blankPhysicalInput() {
    return { btn1: false, btn2: false, btn3: false };
  }

  function createThreeButtonAdapter() {
    return {
      chordActive: false,
      chordFrames: 0,
      longFired: false,
      breakSeen: false
    };
  }

  // Frame-accurate semantic mirror of bit_nut_three_button_adapter.v.
  function stepThreeButtonAdapter(adapter, input = blankPhysicalInput()) {
    const btn1 = !!input.btn1;
    const btn2 = !!input.btn2;
    const btn3 = !!input.btn3;
    const both = btn1 && btn2;
    const any = btn1 || btn2;
    const semantic = {
      left: btn1 && !btn2 && !adapter.chordActive,
      right: btn2 && !btn1 && !adapter.chordActive,
      jump: btn3,
      bank: adapter.chordActive && !both && !adapter.longFired &&
        !adapter.breakSeen && adapter.chordFrames >= C.CHORD_SHORT_FRAMES,
      menu: adapter.chordActive && both && !adapter.longFired &&
        adapter.chordFrames >= C.CHORD_LONG_FRAMES - 1
    };

    if (!adapter.chordActive) {
      if (both) {
        adapter.chordActive = true;
        adapter.chordFrames = 1;
        adapter.longFired = false;
        adapter.breakSeen = false;
      }
    } else if (both) {
      adapter.chordFrames = Math.min(63, adapter.chordFrames + 1);
      if (adapter.chordFrames >= C.CHORD_LONG_FRAMES) {
        adapter.longFired = true;
      }
    } else if (any) {
      adapter.breakSeen = true;
    } else {
      adapter.chordActive = false;
      adapter.chordFrames = 0;
      adapter.longFired = false;
      adapter.breakSeen = false;
    }
    return semantic;
  }

  function createGame(seed = 0xa5c3) {
    return {
      mode: C.STATE_TITLE,
      frame: 0,
      timeFrames: C.GAME_FRAMES,
      lfsr: seed & 0xffff || 1,
      playerX: 52,
      playerYQ4: C.GROUND_Q4,
      playerVYQ4: 0,
      onSurface: true,
      // 0=surface, 1=first jump, 2=double jump,
      // 3=flight/post-flight lock until the next landing.
      jumpStage: 0,
      // Only a successfully started first/second jump may extend its height.
      // A released button or rejected third press keeps this latch off.
      jumpHoldActive: false,
      hp: C.HP_MAX,
      banked: 0,
      unbanked: 0,
      risk: 0,
      combo: 0,
      shield: false,
      flightTimer: 0,
      magnetTimer: 0,
      cloneTimer: 0,
      ghostTimer: 0,
      doubleTimer: 0,
      mirrorTimer: 0,
      invertTimer: 0,
      invTimer: 0,
      collectFlash: 0,
      hitFlash: 0,
      bankFlash: 0,
      lastPickup: -1,
      lastPickupTimer: 0,
      obstacleActive: false,
      obstacleX: 319,
      obstacleType: 0,
      obstacleGap: 60,
      spawnCounter: C.INITIAL_SPAWN,
      rainBurstRemaining: 0,
      rainBurstIndex: 0,
      rainBurstBaseX: 0,
      rainBurstRoll: 0,
      rainDropGap: 0,
      groundSpawnCounter: 24,
      scatterRemaining: 0,
      slots: emptySlots(),
      terrainActive: false,
      terrainType: C.TERRAIN_GAP_WIDE,
      terrainNextType: C.TERRAIN_PLATFORM_LOW,
      terrainX: 0,
      terrainGap: C.TERRAIN_GAP_BASE,
      surfaceKind: "ground",
      fallCount: 0,
      respawnFlash: 0,
      previousInput: blankInput()
    };
  }

  function totalScore(game) {
    return game.banked + game.unbanked;
  }

  function currentMultiplier(game, coinLike = true) {
    let multiplier = 1;
    if (game.doubleTimer > 0) multiplier *= 2;
    if (game.risk >= 64) multiplier *= 2;
    if (coinLike && game.cloneTimer > 0) multiplier *= 2;
    return Math.min(multiplier, 8);
  }

  function startGame(game) {
    const seed = (game.lfsr ^ ((game.frame & 0xff) << 8) ^ 0x6d2b) & 0xffff;
    const fresh = createGame(seed || 1);
    fresh.mode = C.STATE_PLAY;
    Object.assign(game, fresh);
    return game;
  }

  function finishGame(game) {
    game.mode = C.STATE_OVER;
    game.unbanked = 0;
    game.risk = 0;
    game.flightTimer = 0;
    game.magnetTimer = 0;
    game.cloneTimer = 0;
    game.ghostTimer = 0;
    game.doubleTimer = 0;
    game.mirrorTimer = 0;
    game.invertTimer = 0;
    game.jumpStage = 0;
    game.jumpHoldActive = false;
    game.surfaceKind = "none";
  }

  function overlaps(ax, ay, aw, ah, bx, by, bw, bh) {
    return ax < bx + bw && ax + aw > bx && ay < by + bh && ay + ah > by;
  }

  function terrainRect(game) {
    if (!game.terrainActive) return null;
    const width = C.TERRAIN_WIDTHS[game.terrainType & 3];
    // terrainX has the same meaning as RTL terrain_x: the right edge.
    // Keep the derived left edge signed while entering/leaving the screen.
    const left = game.terrainX - width;
    if (game.terrainType === C.TERRAIN_GAP_NARROW ||
        game.terrainType === C.TERRAIN_GAP_WIDE) {
      return {
        kind: "gap",
        x: left,
        y: C.GROUND_Y + C.PLAYER_H,
        w: width,
        h: C.H - (C.GROUND_Y + C.PLAYER_H)
      };
    }
    const high = game.terrainType === C.TERRAIN_PLATFORM_HIGH;
    return {
      kind: "platform",
      x: left,
      y: high ? C.PLATFORM_HIGH_Y : C.PLATFORM_LOW_Y,
      w: width,
      h: 10
    };
  }

  function obstacleRect(game) {
    const type = game.obstacleType & 3;
    const widths = [18, 20, 14, 28];
    const heights = [18, 12, 30, 14];
    const w = widths[type];
    const h = heights[type];
    let y;
    if (game.invertTimer > 0) {
      y = C.CEILING_Y + C.PLAYER_H - 2;
    } else if (type === 3) {
      // A hanging hazard: harmless while running low, dangerous to a jump.
      y = 148;
    } else {
      y = C.GROUND_Y + C.PLAYER_H - h;
    }
    return { x: game.obstacleX, y, w, h, type, airborne: type === 3 };
  }

  function subtractScore(game, amount) {
    let remaining = amount;
    const fromUnbanked = Math.min(game.unbanked, remaining);
    game.unbanked -= fromUnbanked;
    remaining -= fromUnbanked;
    game.banked = Math.max(0, game.banked - remaining);
  }

  function addPositive(game, base, coinLike) {
    const value = base * currentMultiplier(game, coinLike);
    game.unbanked = Math.min(999999, game.unbanked + value);
    return value;
  }

  function applyPickup(game, type) {
    game.lastPickup = type;
    game.lastPickupTimer = 50;
    game.collectFlash = 8;

    switch (type) {
      case C.ITEM_COIN:
        addPositive(game, 1, true);
        game.risk = clamp(game.risk + 2, 0, C.RISK_MAX);
        game.combo = Math.min(63, game.combo + 1);
        break;
      case C.ITEM_GOLD:
        addPositive(game, 5, true);
        game.risk = clamp(game.risk + 6, 0, C.RISK_MAX);
        game.combo = Math.min(63, game.combo + 2);
        break;
      case C.ITEM_SHIELD:
        game.shield = true;
        break;
      case C.ITEM_FLIGHT:
        game.flightTimer = C.FLIGHT_TIME;
        game.playerYQ4 = 80 << 4;
        game.playerVYQ4 = 0;
        game.onSurface = false;
        game.surfaceKind = "none";
        game.jumpStage = 3;
        game.jumpHoldActive = false;
        break;
      case C.ITEM_MAGNET:
        game.magnetTimer = C.MAGNET_TIME;
        break;
      case C.ITEM_HEAL:
        game.hp = Math.min(C.HP_MAX, game.hp + 1);
        break;
      case C.ITEM_CLONE:
        game.cloneTimer = C.CLONE_TIME;
        break;
      case C.ITEM_GHOST:
        game.ghostTimer = C.GHOST_TIME;
        break;
      case C.ITEM_DOUBLE:
        game.doubleTimer = C.DOUBLE_TIME;
        break;
      case C.ITEM_PLUS:
        addPositive(game, 10, false);
        break;
      case C.ITEM_MINUS:
        subtractScore(game, 10);
        game.combo = 0;
        game.risk = clamp(game.risk + 8, 0, C.RISK_MAX);
        break;
      case C.ITEM_MIRROR:
        game.mirrorTimer = C.MIRROR_TIME;
        game.risk = clamp(game.risk + 10, 0, C.RISK_MAX);
        break;
      case C.ITEM_INVERT:
        game.invertTimer = C.INVERT_TIME;
        // Flight owns vertical movement.  An INVERT collected during flight
        // still starts its timer/risk, but cannot break the stage-3 lock.
        if (game.flightTimer === 0) {
          game.playerYQ4 = C.CEILING_Q4;
          game.playerVYQ4 = 0;
          game.onSurface = true;
          game.surfaceKind = "ceiling";
          game.jumpStage = 0;
          game.jumpHoldActive = false;
        }
        game.risk = clamp(game.risk + 12, 0, C.RISK_MAX);
        break;
      default:
        break;
    }
  }

  function spawnTypeFromRoll(roll) {
    if (roll < 14) return C.ITEM_COIN;
    if (roll < 18) return C.ITEM_GOLD;
    if (roll === 18) return C.ITEM_SHIELD;
    if (roll === 19) return C.ITEM_FLIGHT;
    if (roll === 20) return C.ITEM_MAGNET;
    if (roll === 21) return C.ITEM_HEAL;
    if (roll === 22) return C.ITEM_CLONE;
    if (roll === 23) return C.ITEM_GHOST;
    if (roll === 24) return C.ITEM_DOUBLE;
    if (roll === 25) return C.ITEM_PLUS;
    if (roll === 26) return C.ITEM_MINUS;
    if (roll === 27) return C.ITEM_MIRROR;
    if (roll === 28) return C.ITEM_INVERT;
    return roll === 29 ? C.ITEM_GOLD : C.ITEM_COIN;
  }

  function firstFreeSlot(slots) {
    return slots.findIndex(slot => !slot.valid);
  }

  function beginRainBurst(game) {
    game.lfsr = nextLfsr(game.lfsr);
    game.rainBurstBaseX = 70 + (game.lfsr & 127);
    game.lfsr = nextLfsr(game.lfsr);
    game.rainBurstRoll = game.lfsr;
    game.rainBurstRemaining = C.RAIN_BURST_MIN +
      ((game.rainBurstRoll >> 9) &
        (C.RAIN_BURST_MAX - C.RAIN_BURST_MIN));
    game.rainBurstIndex = 0;
    game.rainDropGap = 0;
    return game.rainBurstRemaining;
  }

  function spawnRainBurst(game) {
    if (game.rainBurstRemaining <= 0) beginRainBurst(game);
    const index = firstFreeSlot(game.slots);
    if (index < 0) {
      game.rainBurstRemaining = 0;
      game.spawnCounter = C.RAIN_GAP_BASE +
        ((game.rainBurstRoll >> 5) & C.RAIN_GAP_MASK);
      return false;
    }

    const burstIndex = game.rainBurstIndex;
    const rollShift = (burstIndex * 5) % 11;
    const roll = (game.rainBurstRoll >> rollShift) & 31;
    const slot = game.slots[index];
    slot.valid = true;
    // Drops in one burst arrive two frames apart in a shallow diagonal.
    slot.x = game.rainBurstBaseX + burstIndex * 22;
    slot.y = 22 - burstIndex * 8;
    slot.type = game.flightTimer > 0
      ? ((roll & 3) === 0 ? C.ITEM_GOLD : C.ITEM_COIN)
      : spawnTypeFromRoll(roll);
    slot.scattered = false;
    slot.source = "rain";
    game.rainBurstRemaining -= 1;
    game.rainBurstIndex += 1;
    if (game.rainBurstRemaining > 0) {
      game.rainDropGap = C.RAIN_DROP_GAP;
    } else {
      game.spawnCounter = C.RAIN_GAP_BASE +
        ((game.rainBurstRoll >> 5) & C.RAIN_GAP_MASK);
    }
    return true;
  }

  function spawnNormal(game) {
    return spawnRainBurst(game);
  }

  function spawnGroundItem(game) {
    if (game.slots.some(slot => slot.valid && slot.source === "ground")) {
      game.groundSpawnCounter = 8;
      return false;
    }
    const index = firstFreeSlot(game.slots);
    if (index < 0) {
      game.groundSpawnCounter = 4;
      return false;
    }
    game.lfsr = nextLfsr(game.lfsr);
    const roll = game.lfsr;
    game.groundSpawnCounter = C.GROUND_ITEM_GAP_BASE +
      ((roll >> 5) & C.GROUND_ITEM_GAP_MASK);
    if (index < 0) return false;

    const slot = game.slots[index];
    const kind = roll & 15;
    slot.valid = true;
    slot.x = C.W - 2;
    slot.y = C.GROUND_ITEM_Y;
    slot.type = kind < 12
      ? C.ITEM_COIN
      : kind < 15
        ? C.ITEM_GOLD
        : C.ITEM_PLUS;
    slot.scattered = false;
    slot.source = "ground";
    return true;
  }

  function spawnScatter(game) {
    const index = firstFreeSlot(game.slots);
    if (index < 0 || game.scatterRemaining <= 0) return false;
    const slot = game.slots[index];
    slot.valid = true;
    slot.x = clamp(game.playerX + 6 + game.scatterRemaining * 9, 8, C.W - 10);
    slot.y = clamp((game.playerYQ4 >> 4) - game.scatterRemaining * 5, C.HUD_H + 4, 202);
    slot.type = C.ITEM_COIN;
    slot.scattered = true;
    slot.source = "rain";
    game.scatterRemaining -= 1;
    return true;
  }

  function damagePlayer(game, source = "obstacle") {
    if (game.flightTimer > 0 ||
        (source !== "pit" && game.ghostTimer > 0) ||
        game.invTimer > 0) {
      return "ignored";
    }
    if (game.shield) {
      game.shield = false;
      game.hitFlash = 10;
      return "shield";
    }

    const lost = Math.floor(game.unbanked / 2);
    game.unbanked -= lost;
    game.scatterRemaining = Math.min(3, lost);
    game.hp = Math.max(0, game.hp - 1);
    game.combo = 0;
    game.risk = Math.max(0, game.risk - 24);
    game.invTimer = C.INV_TIME;
    game.hitFlash = 18;
    if (game.hp === 0) finishGame(game);
    return "damage";
  }

  function tickTimers(game) {
    const timers = [
      "flightTimer", "magnetTimer", "cloneTimer", "ghostTimer",
      "doubleTimer", "mirrorTimer", "invTimer", "collectFlash",
      "hitFlash", "bankFlash", "lastPickupTimer", "respawnFlash"
    ];
    const invertWasOn = game.invertTimer > 0;
    for (const key of timers) {
      if (game[key] > 0) game[key] -= 1;
    }
    if (game.invertTimer > 0) game.invertTimer -= 1;
    const invertExpired =
      invertWasOn && game.invertTimer === 0 && game.flightTimer === 0;
    if (invertExpired) {
      game.playerYQ4 = C.GROUND_Q4;
      game.playerVYQ4 = 0;
      game.onSurface = true;
      game.surfaceKind = "ground";
      game.jumpStage = 0;
      game.jumpHoldActive = false;
    }
    return { invertExpired };
  }

  function groundUnderPlayer(game) {
    const terrain = terrainRect(game);
    if (!terrain || terrain.kind !== "gap") return true;
    const footX = game.playerX + (C.PLAYER_W >> 1);
    return footX < terrain.x || footX >= terrain.x + terrain.w;
  }

  function playerOverPlatform(game, terrain) {
    return !!terrain && terrain.kind === "platform" &&
      game.playerX + C.PLAYER_W - 3 > terrain.x &&
      game.playerX + 3 < terrain.x + terrain.w;
  }

  function respawnFromFall(game) {
    const result = damagePlayer(game, "pit");
    game.fallCount += 1;
    game.respawnFlash = 18;
    if (game.mode === C.STATE_PLAY) {
      game.playerX = C.PLAYER_MIN_X + 8;
      game.playerYQ4 = C.GROUND_Q4;
      game.playerVYQ4 = 0;
      game.onSurface = true;
      game.surfaceKind = "ground";
      game.jumpStage = 0;
      game.jumpHoldActive = false;
    }
    // Retire the current chasm so the respawn point is guaranteed safe.
    game.terrainActive = false;
    game.terrainX = 0;
    game.terrainGap = C.TERRAIN_GAP_BASE;
    return result;
  }

  function updatePlayer(game, input, edge, timerEvents) {
    const mirror = game.mirrorTimer > 0;
    const left = mirror ? input.right : input.left;
    const right = mirror ? input.left : input.right;
    if (left && !right) game.playerX -= C.MOVE_SPEED;
    if (right && !left) game.playerX += C.MOVE_SPEED;
    game.playerX = clamp(game.playerX, C.PLAYER_MIN_X, C.PLAYER_MAX_X);

    // Match the RTL's dedicated invert-expiry branch: clamp this frame, then
    // allow a held BTN3 to start the next jump on the following frame.
    if (timerEvents.invertExpired) return;

    if (game.flightTimer > 0) {
      if (input.jump) game.playerYQ4 -= 2 << 4;
      else game.playerYQ4 += 2 << 4;
      game.playerYQ4 = clamp(game.playerYQ4, 40 << 4, 154 << 4);
      game.playerVYQ4 = 0;
      game.onSurface = false;
      game.surfaceKind = "none";
      game.jumpStage = 3;
      game.jumpHoldActive = false;
      return;
    }

    const inverted = game.invertTimer > 0;
    const terrain = inverted ? null : terrainRect(game);

    if (!inverted && game.onSurface && game.surfaceKind === "platform") {
      if (playerOverPlatform(game, terrain)) {
        game.playerYQ4 = (terrain.y - C.PLAYER_H) << 4;
      } else {
        game.onSurface = false;
        game.surfaceKind = "none";
        game.jumpStage = 1;
        game.jumpHoldActive = false;
      }
    } else if (!inverted && game.onSurface && game.surfaceKind === "ground" &&
        !groundUnderPlayer(game)) {
      game.onSurface = false;
      game.surfaceKind = "none";
      game.jumpStage = 1;
      game.jumpHoldActive = false;
    }

    let jumpStarted = false;
    if (input.jump && game.onSurface && game.jumpStage === 0) {
      game.playerVYQ4 = inverted ? -C.JUMP_V_Q4 : C.JUMP_V_Q4;
      game.onSurface = false;
      game.surfaceKind = "none";
      game.jumpStage = 1;
      game.jumpHoldActive = true;
      jumpStarted = true;
    } else if (edge.jump && !game.onSurface && game.jumpStage === 1) {
      game.playerVYQ4 = inverted ? -C.JUMP_V_Q4 : C.JUMP_V_Q4;
      game.jumpStage = 2;
      game.jumpHoldActive = true;
      jumpStarted = true;
    }

    if (!input.jump) game.jumpHoldActive = false;

    // The RTL evaluates the first/double-jump impulse and gravity in the
    // trigger frame, but deliberately starts the variable-height boost on
    // the following held frame.
    if (!jumpStarted && !game.onSurface && input.jump &&
        game.jumpHoldActive) {
      if (!inverted && game.playerVYQ4 < 0) game.playerVYQ4 -= 2;
      if (inverted && game.playerVYQ4 > 0) game.playerVYQ4 += 2;
    }

    const previousYQ4 = game.playerYQ4;
    game.playerVYQ4 += inverted ? -C.GRAVITY_Q4 : C.GRAVITY_Q4;
    game.playerYQ4 += game.playerVYQ4;

    if (!inverted) {
      const previousBottomQ4 = previousYQ4 + (C.PLAYER_H << 4);
      const currentBottomQ4 = game.playerYQ4 + (C.PLAYER_H << 4);
      const descendingOntoPlatform =
        game.playerVYQ4 >= 0 &&
        playerOverPlatform(game, terrain) &&
        previousBottomQ4 <= (terrain.y << 4) &&
        currentBottomQ4 >= (terrain.y << 4);

      if (descendingOntoPlatform) {
        game.playerYQ4 = (terrain.y - C.PLAYER_H) << 4;
        game.playerVYQ4 = 0;
        game.onSurface = true;
        game.surfaceKind = "platform";
        game.jumpStage = 0;
        game.jumpHoldActive = false;
      } else if (game.playerYQ4 >= C.GROUND_Q4 && groundUnderPlayer(game)) {
        game.playerYQ4 = C.GROUND_Q4;
        game.playerVYQ4 = 0;
        game.onSurface = true;
        game.surfaceKind = "ground";
        game.jumpStage = 0;
      } else if (game.playerYQ4 >= (C.FALL_DAMAGE_Y << 4)) {
        respawnFromFall(game);
      }
    } else if (inverted && game.playerYQ4 <= C.CEILING_Q4) {
      game.playerYQ4 = C.CEILING_Q4;
      game.playerVYQ4 = 0;
      game.onSurface = true;
      game.surfaceKind = "ceiling";
      game.jumpStage = 0;
    }
  }

  function updateTerrain(game) {
    if (!game.terrainActive) {
      if (game.terrainGap > 0) {
        game.terrainGap -= 1;
        return;
      }
      if (game.obstacleActive) {
        game.terrainGap = C.WORLD_RETRY_GAP;
        return;
      }
      game.terrainType = game.terrainNextType;
      game.terrainNextType = (game.terrainNextType + 1) & 3;
      game.terrainActive = true;
      game.terrainX = C.W - 1 +
        C.TERRAIN_WIDTHS[game.terrainType & 3];
      return;
    }

    const speed = worldSpeed(game);
    if (game.terrainX <= speed) {
      game.terrainActive = false;
      game.terrainX = 0;
      game.terrainGap = C.TERRAIN_GAP_BASE;
    } else {
      game.terrainX -= speed;
    }
  }

  function updateObstacle(game) {
    if (!game.obstacleActive) {
      if (game.obstacleGap > 0) {
        game.obstacleGap -= 1;
      } else if (game.terrainActive) {
        game.obstacleGap = C.WORLD_RETRY_GAP;
      } else {
        game.lfsr = nextLfsr(game.lfsr);
        game.obstacleActive = true;
        game.obstacleX = 319;
        game.obstacleType = game.lfsr & 3;
      }
      return;
    }

    const speed = worldSpeed(game);
    if (game.obstacleX <= speed) {
      game.obstacleActive = false;
      game.lfsr = nextLfsr(game.lfsr);
      game.obstacleGap = 60 + (game.lfsr & 63);
    } else {
      game.obstacleX -= speed;
    }
  }

  function updateItems(game) {
    const playerY = game.playerYQ4 >> 4;
    for (const slot of game.slots) {
      if (!slot.valid) continue;

      const collectible =
        slot.type <= C.ITEM_PLUS || slot.type === C.ITEM_COIN || slot.type === C.ITEM_GOLD;
      if (slot.source === "ground") {
        slot.x -= worldSpeed(game);
        const terrain = terrainRect(game);
        if (terrain && terrain.kind === "gap" &&
            slot.x + 4 >= terrain.x && slot.x + 4 < terrain.x + terrain.w) {
          // Road loot loses support at a chasm and joins the ordinary falling
          // pipeline instead of hovering over a visually empty floor.
          slot.source = "rain";
          slot.y += 2;
        }
      } else if (game.magnetTimer > 0 && collectible) {
        const targetX = game.playerX + (C.PLAYER_W >> 1);
        const targetY = playerY + (C.PLAYER_H >> 1);
        if (Math.abs(slot.x - targetX) < 92 && Math.abs(slot.y - targetY) < 92) {
          slot.x += Math.sign(targetX - slot.x) * 2;
          slot.y += Math.sign(targetY - slot.y) * 2;
        } else {
          slot.y += 1;
        }
      } else {
        slot.y += slot.scattered ? 1 : 2;
      }
      if (slot.source !== "ground" && (game.frame & 1) === 0) slot.x -= 1;

      if (overlaps(
        game.playerX, playerY, C.PLAYER_W, C.PLAYER_H,
        slot.x, slot.y, 8, 8
      )) {
        applyPickup(game, slot.type);
        slot.valid = false;
      } else if ((slot.source !== "ground" && slot.y > 208) || slot.x < -8) {
        if (slot.type === C.ITEM_COIN || slot.type === C.ITEM_GOLD) {
          game.combo = 0;
        }
        slot.valid = false;
      }
    }
  }

  function collideObstacle(game) {
    if (!game.obstacleActive || game.mode !== C.STATE_PLAY) return;
    const playerY = game.playerYQ4 >> 4;
    const obstacle = obstacleRect(game);
    if (overlaps(
      game.playerX + 2, playerY + 2, C.PLAYER_W - 4, C.PLAYER_H - 3,
      obstacle.x, obstacle.y, obstacle.w, obstacle.h
    )) {
      const result = damagePlayer(game);
      if (result !== "ignored") game.obstacleActive = false;
    }
  }

  function step(game, input = blankInput()) {
    const normalized = {
      left: !!input.left,
      right: !!input.right,
      jump: !!input.jump,
      bank: !!input.bank,
      menu: !!input.menu
    };
    const edge = {
      jump: normalized.jump && !game.previousInput.jump,
      bank: normalized.bank && !game.previousInput.bank,
      menu: normalized.menu && !game.previousInput.menu
    };
    game.previousInput = normalized;

    if (game.mode === C.STATE_TITLE) {
      game.frame += 1;
      game.lfsr = nextLfsr(game.lfsr);
      if (edge.jump || edge.menu) startGame(game);
      return game;
    }
    if (game.mode === C.STATE_OVER) {
      game.frame += 1;
      if (edge.jump || edge.menu) startGame(game);
      return game;
    }
    if (game.mode === C.STATE_PAUSE) {
      if (edge.jump || edge.menu) game.mode = C.STATE_PLAY;
      return game;
    }
    if (edge.menu) {
      game.mode = C.STATE_PAUSE;
      return game;
    }

    game.frame += 1;
    game.timeFrames = Math.max(0, game.timeFrames - 1);
    if (game.timeFrames === 0) {
      finishGame(game);
      return game;
    }

    const timerEvents = tickTimers(game);

    if (edge.bank && game.unbanked > 0) {
      game.banked = Math.min(999999, game.banked + game.unbanked);
      game.unbanked = 0;
      game.risk = 0;
      game.combo = 0;
      game.bankFlash = 18;
    }

    updateTerrain(game);
    updatePlayer(game, normalized, edge, timerEvents);
    if (game.mode !== C.STATE_PLAY) return game;
    updateObstacle(game);
    updateItems(game);
    collideObstacle(game);
    if (game.mode !== C.STATE_PLAY) return game;

    let spawnedThisFrame = spawnScatter(game);
    if (!spawnedThisFrame) {
      if (game.rainBurstRemaining > 0) {
        if (game.rainDropGap > 1) game.rainDropGap -= 1;
        else {
          game.rainDropGap = 0;
          spawnedThisFrame = spawnRainBurst(game);
        }
      } else if (game.spawnCounter > 0) {
        game.spawnCounter -= 1;
      } else {
        beginRainBurst(game);
        spawnedThisFrame = spawnRainBurst(game);
      }
    }
    if (game.groundSpawnCounter > 0) game.groundSpawnCounter -= 1;
    else if (!spawnedThisFrame) spawnGroundItem(game);
    return game;
  }

  return {
    C,
    ITEM_NAMES,
    createGame,
    startGame,
    finishGame,
    step,
    nextLfsr,
    totalScore,
    currentMultiplier,
    worldSpeed,
    applyPickup,
    damagePlayer,
    spawnNormal,
    spawnRainBurst,
    spawnGroundItem,
    spawnScatter,
    terrainRect,
    obstacleRect,
    overlaps,
    blankInput,
    blankPhysicalInput,
    createThreeButtonAdapter,
    stepThreeButtonAdapter
  };
});
