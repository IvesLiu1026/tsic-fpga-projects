(function (root, factory) {
  const api = factory();
  if (typeof module === "object" && module.exports) module.exports = api;
  root.SkyUnlockEngine = api;
})(typeof globalThis !== "undefined" ? globalThis : this, function () {
  "use strict";

  const C = Object.freeze({
    WIDTH: 640,
    PLAY_TOP: 16,
    PLAY_BOTTOM: 416,
    PLAYER_W: 32,
    PLAYER_H: 32,
    PLAYER_SPEED: 4,
    ENEMY_W: 32,
    ENEMY_H: 32,
    ENEMY_SPEED: 2,
    PSHOT_W: 4,
    PSHOT_H: 12,
    PSHOT_SPEED: 8,
    ESHOT_W: 6,
    ESHOT_H: 10,
    ESHOT_SPEED: 4,
    PICKUP_W: 24,
    PICKUP_H: 24,
    MAX_ENEMY: 6,
    MAX_PSHOT: 4,
    MAX_ESHOT: 4,
    DAMAGE_IFRAMES: 60,
    FIRE_PERIOD: 8,
    ENEMY_SPAWN_FIRST: 30,
    ENEMY_SPAWN_PERIOD: 45,
    ENEMY_FIRE_FIRST: 120,
    ENEMY_FIRE_PERIOD: 90,
    UNLOCK_FIRST: 180,
    UNLOCK_RETRY: 120,
    ACTION_SOLO_DELAY_FRAMES: 3,
  });

  function slots(size) {
    return Array.from({ length: size }, () => null);
  }

  function overlap(a, b) {
    return (
      a.x < b.x + b.w &&
      a.x + a.w > b.x &&
      a.y < b.y + b.h &&
      a.y + a.h > b.y
    );
  }

  function firstFree(items) {
    return items.findIndex((item) => item === null);
  }

  function lfsrNext(value) {
    const feedback =
      ((value >>> 31) ^ (value >>> 21) ^ (value >>> 1) ^ value) & 1;
    return (((value << 1) | feedback) >>> 0);
  }

  function makeThreeButtonAdapter() {
    return {
      soloFrames: 0,
      actionReadyPrevious: false,
    };
  }

  function resetThreeButtonAdapter(adapter) {
    adapter.soloFrames = 0;
    adapter.actionReadyPrevious = false;
    return adapter;
  }

  // Browser mirror of src/game/air_input_mapper.v.  The three physical
  // levels are expanded into the five semantic controls sampled by the game.
  function mapThreeButtons(adapter, buttons = {}) {
    const leftPressed = Boolean(buttons.left);
    const rightPressed = Boolean(buttons.right);
    const actionPressed = Boolean(buttons.action);
    const leftOnly = leftPressed && !rightPressed && !actionPressed;
    const rightOnly = rightPressed && !leftPressed && !actionPressed;
    const upChord = leftPressed && !rightPressed && actionPressed;
    const downChord = rightPressed && !leftPressed && actionPressed;
    const actionSolo = actionPressed && !leftPressed && !rightPressed;
    const actionReady =
      actionSolo &&
      adapter.soloFrames >= C.ACTION_SOLO_DELAY_FRAMES - 1;

    const mapped = {
      left: leftOnly,
      right: rightOnly,
      up: upChord,
      down: downChord,
      fire: actionReady,
      start: actionReady && !adapter.actionReadyPrevious,
    };

    adapter.actionReadyPrevious = actionReady;
    if (actionSolo) {
      adapter.soloFrames = Math.min(
        C.ACTION_SOLO_DELAY_FRAMES,
        adapter.soloFrames + 1,
      );
    } else {
      adapter.soloFrames = 0;
    }
    return mapped;
  }

  function makeState(highScore = 0) {
    return {
      frame: 0,
      gameOver: false,
      player: { x: 304, y: 360, hp: 3, invuln: 0 },
      shootUnlocked: false,
      score: 0,
      highScore,
      survivalSeconds: 0,
      secondFrame: 0,
      pickup: null,
      unlockWait: C.UNLOCK_FIRST,
      enemies: slots(C.MAX_ENEMY),
      playerShots: slots(C.MAX_PSHOT),
      enemyShots: slots(C.MAX_ESHOT),
      fireCooldown: 0,
      enemySpawnCounter: C.ENEMY_SPAWN_FIRST,
      enemyFireCounter: C.ENEMY_FIRE_FIRST,
      enemyFireCursor: 0,
      lfsr: 0x38b22026 >>> 0,
      lastEvent: "BOOT",
      eventFrame: 0,
    };
  }

  function playerHitbox(state) {
    return {
      x: state.player.x + 4,
      y: state.player.y + 4,
      w: 24,
      h: 24,
    };
  }

  function reset(state) {
    const next = makeState(state ? state.highScore : 0);
    if (state) Object.assign(state, next);
    return next;
  }

  function findKill(state) {
    for (let s = 0; s < state.playerShots.length; s += 1) {
      const shot = state.playerShots[s];
      if (!shot) continue;
      for (let e = 0; e < state.enemies.length; e += 1) {
        const enemy = state.enemies[e];
        if (enemy && overlap(shot, enemy)) return { shot: s, enemy: e };
      }
    }
    return null;
  }

  function step(state, input = {}) {
    if (input.start && state.gameOver) {
      reset(state);
      state.lastEvent = "RESTART";
      return state;
    }
    if (state.gameOver) return state;

    const wasUnlocked = state.shootUnlocked;
    const playerOrigin = { ...state.player };
    const fireReadyAtStart = state.fireCooldown === 0;
    const lane = state.lfsr & 0xf;
    const offset = (state.lfsr >>> 4) & 0x3f;
    const freeEnemyAtStart = firstFree(state.enemies);
    const freePlayerShotAtStart = firstFree(state.playerShots);
    const freeEnemyShotAtStart = firstFree(state.enemyShots);
    const fireOrigin =
      state.enemyFireCounter === 0 && state.enemies[state.enemyFireCursor]
        ? { ...state.enemies[state.enemyFireCursor] }
        : null;
    const playerBox = playerHitbox(state);
    const hitEnemyShot = state.enemyShots.findIndex(
      (shot) => shot && overlap(playerBox, shot),
    );
    const hitEnemy = state.enemies.findIndex(
      (enemy) => enemy && overlap(playerBox, enemy),
    );
    const hitPickup =
      state.pickup && overlap(playerBox, state.pickup);
    const kill = findKill(state);
    const hazard = hitEnemyShot >= 0 || hitEnemy >= 0;
    let tookDamage = false;

    if (input.left && !input.right) {
      state.player.x = Math.max(0, state.player.x - C.PLAYER_SPEED);
    } else if (input.right && !input.left) {
      state.player.x = Math.min(
        C.WIDTH - C.PLAYER_W,
        state.player.x + C.PLAYER_SPEED,
      );
    }
    if (input.up && !input.down) {
      state.player.y = Math.max(
        C.PLAY_TOP,
        state.player.y - C.PLAYER_SPEED,
      );
    } else if (input.down && !input.up) {
      state.player.y = Math.min(
        C.PLAY_BOTTOM - C.PLAYER_H,
        state.player.y + C.PLAYER_SPEED,
      );
    }

    if (hazard) {
      if (hitEnemyShot >= 0) {
        state.enemyShots[hitEnemyShot] = null;
      } else if (hitEnemy >= 0) {
        state.enemies[hitEnemy] = null;
      }
      if (state.player.invuln === 0) {
        tookDamage = true;
        state.player.hp -= 1;
        state.player.invuln = C.DAMAGE_IFRAMES;
        state.lastEvent = "HIT";
        state.eventFrame = state.frame;
        if (state.player.hp <= 0) {
          state.player.hp = 0;
          state.gameOver = true;
          state.highScore = Math.max(state.highScore, state.score);
          state.lastEvent = "OVER";
        }
      }
    } else if (hitPickup && !state.shootUnlocked) {
      state.shootUnlocked = true;
      state.pickup = null;
      state.lastEvent = "UNLOCK";
      state.eventFrame = state.frame;
    } else if (kill) {
      state.playerShots[kill.shot] = null;
      state.enemies[kill.enemy] = null;
      state.score = Math.min(999, state.score + 10);
      state.lastEvent = "KILL";
      state.eventFrame = state.frame;
    }

    if (state.player.invuln > 0 && !tookDamage) {
      state.player.invuln -= 1;
    }

    if (!state.shootUnlocked) {
      if (state.pickup) {
        state.pickup.y += C.ENEMY_SPEED;
        if (state.pickup.y >= C.PLAY_BOTTOM) {
          state.pickup = null;
          state.unlockWait = C.UNLOCK_RETRY;
        }
      } else if (state.unlockWait > 0) {
        state.unlockWait -= 1;
      } else {
        state.pickup = {
          x: Math.min(C.WIDTH - C.PICKUP_W, lane * 64 + offset),
          y: C.PLAY_TOP,
          w: C.PICKUP_W,
          h: C.PICKUP_H,
        };
      }
    }

    for (let i = 0; i < state.enemies.length; i += 1) {
      const enemy = state.enemies[i];
      if (!enemy) continue;
      enemy.y += C.ENEMY_SPEED;
      if (enemy.y >= C.PLAY_BOTTOM) state.enemies[i] = null;
    }

    if (state.enemySpawnCounter > 0) {
      state.enemySpawnCounter -= 1;
    } else {
      if (freeEnemyAtStart >= 0 && lane < 10) {
        state.enemies[freeEnemyAtStart] = {
          x: Math.min(C.WIDTH - C.ENEMY_W, lane * 64 + offset),
          y: C.PLAY_TOP,
          w: C.ENEMY_W,
          h: C.ENEMY_H,
        };
        state.enemySpawnCounter = C.ENEMY_SPAWN_PERIOD - 1;
      }
    }

    for (let i = 0; i < state.playerShots.length; i += 1) {
      const shot = state.playerShots[i];
      if (!shot) continue;
      shot.y -= C.PSHOT_SPEED;
      if (shot.y <= C.PLAY_TOP) state.playerShots[i] = null;
    }
    if (state.fireCooldown > 0) state.fireCooldown -= 1;
    if (wasUnlocked && input.fire && fireReadyAtStart) {
      if (freePlayerShotAtStart >= 0) {
        state.playerShots[freePlayerShotAtStart] = {
          x: playerOrigin.x + 14,
          y: Math.max(C.PLAY_TOP, playerOrigin.y - C.PSHOT_H),
          w: C.PSHOT_W,
          h: C.PSHOT_H,
        };
        state.fireCooldown = C.FIRE_PERIOD - 1;
        state.lastEvent = "FIRE";
      }
    }

    for (let i = 0; i < state.enemyShots.length; i += 1) {
      const shot = state.enemyShots[i];
      if (!shot) continue;
      shot.y += C.ESHOT_SPEED;
      if (shot.y >= C.PLAY_BOTTOM) state.enemyShots[i] = null;
    }
    if (state.enemyFireCounter > 0) {
      state.enemyFireCounter -= 1;
    } else {
      const shooterStillValid = state.enemies[state.enemyFireCursor];
      if (
        fireOrigin &&
        shooterStillValid &&
        freeEnemyShotAtStart >= 0
      ) {
        state.enemyShots[freeEnemyShotAtStart] = {
          x: fireOrigin.x + 13,
          y: fireOrigin.y + C.ENEMY_H,
          w: C.ESHOT_W,
          h: C.ESHOT_H,
        };
        state.enemyFireCounter = C.ENEMY_FIRE_PERIOD - 1;
      }
      state.enemyFireCursor =
        (state.enemyFireCursor + 1) % C.MAX_ENEMY;
    }

    state.secondFrame += 1;
    if (state.secondFrame >= 60) {
      state.secondFrame = 0;
      state.survivalSeconds = Math.min(999, state.survivalSeconds + 1);
    }
    state.lfsr = lfsrNext(state.lfsr);
    state.frame = (state.frame + 1) & 0xffff;
    return state;
  }

  function snapshot(state) {
    return JSON.parse(JSON.stringify(state));
  }

  return {
    C,
    makeState,
    reset,
    step,
    overlap,
    snapshot,
    lfsrNext,
    makeThreeButtonAdapter,
    resetThreeButtonAdapter,
    mapThreeButtons,
  };
});
