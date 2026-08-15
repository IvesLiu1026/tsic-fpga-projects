(function (root, factory) {
  "use strict";

  const api = factory();
  if (typeof module === "object" && module.exports) module.exports = api;
  if (root) root.DinoGameEngine = api;
})(typeof globalThis !== "undefined" ? globalThis : this, function () {
  "use strict";

  const C = Object.freeze({
    WIDTH: 640,
    HEIGHT: 480,
    FPS: 60,
    ROUND_SECONDS: 60,
    ROUND_FRAMES: 3600,
    PLAY_TOP: 52,
    PLAY_BOTTOM: 416,
    PLAYER_W: 64,
    PLAYER_H: 64,
    PLAYER_Y: 352,
    PLAYER_SPEED: 6,
    OBJECT_W: 32,
    OBJECT_H: 32,
    OBJECT_START_Y: 0,
    OBJECT_GROUND_Y: 384,
    MAX_OBJECTS: 5,
    LANE_COUNT: 7,
    LANE_X0: 24,
    LANE_STEP: 88,
    SPAWN_PERIOD_START: 36,
    SPAWN_PERIOD_MID: 30,
    SPAWN_PERIOD_MIN: 24,
    FALL_SPEED_START: 3,
    FALL_SPEED_MID: 4,
    FALL_SPEED_MAX: 5,
    TIME_BONUS_SECONDS: 5,
    TIME_BONUS_FRAMES: 300,
    TIME_CAP_SECONDS: 99,
    SHIELD_SECONDS: 5,
    SHIELD_FRAMES: 300,
    SCORE_MAX: 999,
    SKIN_COUNT: 4,
    DEFAULT_SEED: 0x6d2b79f5,
  });

  const PHASE = Object.freeze({
    TITLE: "title",
    SKIN: "skin",
    PLAYING: "playing",
    OVER: "over",
  });

  const TYPE = Object.freeze({
    BERRY: "berry",
    EGG: "egg",
    FOSSIL: "fossil",
    ROCK: "rock",
    METEOR: "meteor",
    HOURGLASS: "hourglass",
    SHIELD: "shield",
  });

  const TYPE_ORDER = Object.freeze([
    TYPE.BERRY,
    TYPE.EGG,
    TYPE.FOSSIL,
    TYPE.ROCK,
    TYPE.METEOR,
    TYPE.HOURGLASS,
    TYPE.SHIELD,
  ]);

  const TYPE_INFO = Object.freeze({
    [TYPE.BERRY]: Object.freeze({ score: 1, assetCell: 0 }),
    [TYPE.EGG]: Object.freeze({ score: 3, assetCell: 1 }),
    [TYPE.FOSSIL]: Object.freeze({ score: 5, assetCell: 2 }),
    [TYPE.ROCK]: Object.freeze({ score: -3, assetCell: 3 }),
    [TYPE.METEOR]: Object.freeze({ score: -5, assetCell: 4 }),
    [TYPE.HOURGLASS]: Object.freeze({ time: C.TIME_BONUS_SECONDS, assetCell: 5 }),
    [TYPE.SHIELD]: Object.freeze({ shield: C.SHIELD_SECONDS, assetCell: 6 }),
  });

  // Match the RTL spawn_queue exactly: 50% rewards, 35% hazards,
  // and 15% utility (hourglass/shield).
  const SPAWN_TABLE = Object.freeze([
    Object.freeze({ below: 20, type: TYPE.BERRY }),
    Object.freeze({ below: 40, type: TYPE.EGG }),
    Object.freeze({ below: 50, type: TYPE.FOSSIL }),
    Object.freeze({ below: 70, type: TYPE.ROCK }),
    Object.freeze({ below: 85, type: TYPE.METEOR }),
    Object.freeze({ below: 90, type: TYPE.HOURGLASS }),
    Object.freeze({ below: 100, type: TYPE.SHIELD }),
  ]);

  const INPUT_KEYS = Object.freeze([
    "left",
    "right",
    "up",
    "down",
    "select",
    "pause",
    "escape",
  ]);

  function blankInput() {
    return {
      left: false,
      right: false,
      up: false,
      down: false,
      select: false,
      pause: false,
      escape: false,
    };
  }

  function normalizeInput(input) {
    const normalized = blankInput();
    for (const key of INPUT_KEYS) normalized[key] = Boolean(input && input[key]);
    return normalized;
  }

  function classifyRoll(roll) {
    const normalized = ((Math.trunc(roll) % 100) + 100) % 100;
    for (const entry of SPAWN_TABLE) {
      if (normalized < entry.below) return entry.type;
    }
    return TYPE.SHIELD;
  }

  function sanitizeSeed(seed) {
    const value = Number(seed) >>> 0;
    return value === 0 ? C.DEFAULT_SEED : value;
  }

  function makeState(options = {}) {
    const roundSeconds = Math.max(
      1,
      Math.trunc(Number(options.roundSeconds) || C.ROUND_SECONDS),
    );
    return {
      phase: PHASE.TITLE,
      paused: false,
      menuIndex: 0,
      skinIndex: 0,
      score: 0,
      highScore: 0,
      timeFrames: roundSeconds * C.FPS,
      roundFrames: roundSeconds * C.FPS,
      shieldFrames: 0,
      frame: 0,
      spawnCounter: 0,
      rng: sanitizeSeed(options.seed),
      initialSeed: sanitizeSeed(options.seed),
      autoSpawn: options.autoSpawn !== false,
      player: {
        x: Math.floor((C.WIDTH - C.PLAYER_W) / 2),
        y: C.PLAYER_Y,
        w: C.PLAYER_W,
        h: C.PLAYER_H,
      },
      objects: [],
      input: blankInput(),
      events: [],
      nextObjectId: 1,
    };
  }

  function emit(state, type, detail = {}) {
    state.events.push({ type, frame: state.frame, ...detail });
  }

  function drainEvents(state) {
    return state.events.splice(0, state.events.length);
  }

  function rngNext(state) {
    let value = state.rng >>> 0;
    value ^= value << 13;
    value ^= value >>> 17;
    value ^= value << 5;
    state.rng = value >>> 0;
    return state.rng;
  }

  function currentDifficulty(state) {
    const seconds = Math.ceil(state.timeFrames / C.FPS);
    if (seconds > 40) {
      return { tier: 0, spawnPeriod: C.SPAWN_PERIOD_START, fallSpeed: C.FALL_SPEED_START };
    }
    if (seconds > 20) {
      return { tier: 1, spawnPeriod: C.SPAWN_PERIOD_MID, fallSpeed: C.FALL_SPEED_MID };
    }
    return {
      tier: 2,
      spawnPeriod: C.SPAWN_PERIOD_MIN,
      fallSpeed: C.FALL_SPEED_MAX,
    };
  }

  function startRun(state) {
    state.phase = PHASE.PLAYING;
    state.paused = false;
    state.score = 0;
    state.timeFrames = state.roundFrames;
    state.shieldFrames = 0;
    state.frame = 0;
    state.spawnCounter = 0;
    state.rng = state.initialSeed;
    state.player.x = Math.floor((C.WIDTH - C.PLAYER_W) / 2);
    state.player.y = C.PLAYER_Y;
    state.objects.length = 0;
    state.nextObjectId = 1;
    emit(state, "run-start", { skinIndex: state.skinIndex });
  }

  function returnToTitle(state) {
    state.phase = PHASE.TITLE;
    state.paused = false;
    state.objects.length = 0;
    state.menuIndex = 0;
    emit(state, "title");
  }

  function endRun(state) {
    if (state.phase === PHASE.OVER) return;
    state.phase = PHASE.OVER;
    state.paused = false;
    state.timeFrames = 0;
    state.highScore = Math.max(state.highScore, state.score);
    emit(state, "game-over", { score: state.score, highScore: state.highScore });
  }

  function spawnObject(state, overrides = {}) {
    if (state.objects.length >= C.MAX_OBJECTS) return null;
    const type = overrides.type || classifyRoll(rngNext(state) % 100);
    const lane = overrides.lane ?? rngNext(state) % C.LANE_COUNT;
    const object = {
      id: state.nextObjectId,
      type,
      x: overrides.x ?? C.LANE_X0 + lane * C.LANE_STEP,
      y: overrides.y ?? C.OBJECT_START_Y,
      w: overrides.w ?? C.OBJECT_W,
      h: overrides.h ?? C.OBJECT_H,
      // A null velocity follows the global RTL difficulty step; tests may inject
      // an explicit velocity to hold an object still for a collision frame.
      vy: overrides.vy ?? null,
    };
    state.nextObjectId += 1;
    state.objects.push(object);
    emit(state, "spawn", { objectId: object.id, objectType: object.type });
    return object;
  }

  function injectObject(state, type, overrides = {}) {
    return spawnObject(state, { type, ...overrides });
  }

  function overlaps(a, b) {
    return (
      a.x < b.x + b.w &&
      a.x + a.w > b.x &&
      a.y < b.y + b.h &&
      a.y + a.h > b.y
    );
  }

  function clampScore(score) {
    return Math.max(0, Math.min(C.SCORE_MAX, score));
  }

  function resolveCatch(state, object) {
    const info = TYPE_INFO[object.type];
    if (!info) return;

    if (typeof info.score === "number") {
      const isHazard = info.score < 0;
      if (isHazard && state.shieldFrames > 0) {
        state.shieldFrames = 0;
        emit(state, "shield-block", {
          objectType: object.type,
          x: object.x,
          y: object.y,
        });
        return;
      }

      const before = state.score;
      state.score = clampScore(state.score + info.score);
      emit(state, "score", {
        objectType: object.type,
        requestedDelta: info.score,
        delta: state.score - before,
        x: object.x,
        y: object.y,
      });
      return;
    }

    if (info.time) {
      const cap = C.TIME_CAP_SECONDS * C.FPS;
      const before = state.timeFrames;
      state.timeFrames = Math.min(cap, state.timeFrames + C.TIME_BONUS_FRAMES);
      emit(state, "time-bonus", {
        seconds: Math.floor((state.timeFrames - before) / C.FPS),
        x: object.x,
        y: object.y,
      });
      return;
    }

    if (info.shield) {
      state.shieldFrames = C.SHIELD_FRAMES;
      emit(state, "shield-start", {
        seconds: C.SHIELD_SECONDS,
        x: object.x,
        y: object.y,
      });
    }
  }

  function updateObjects(state) {
    const survivors = [];
    const globalFallSpeed = currentDifficulty(state).fallSpeed;
    for (const object of state.objects) {
      if (overlaps(object, state.player)) {
        resolveCatch(state, object);
      } else if (object.y < C.OBJECT_GROUND_Y) {
        object.y += object.vy === null ? globalFallSpeed : object.vy;
        survivors.push(object);
      }
    }
    state.objects = survivors;
  }

  function updateInputEdges(state, input) {
    const current = normalizeInput(input);
    const previous = state.input;
    const edges = {};
    for (const key of INPUT_KEYS) edges[key] = current[key] && !previous[key];
    state.input = current;
    return { current, edges };
  }

  function menuDirection(edges) {
    const negative = edges.left || edges.up;
    const positive = edges.right || edges.down;
    if (negative === positive) return 0;
    return positive ? 1 : -1;
  }

  function step(state, input = {}) {
    const { current, edges } = updateInputEdges(state, input);

    if (edges.escape && state.phase !== PHASE.TITLE) {
      returnToTitle(state);
      return state;
    }

    if (state.phase === PHASE.TITLE) {
      const direction = menuDirection(edges);
      if (direction !== 0) {
        state.menuIndex = (state.menuIndex + 1) % 2;
        emit(state, "menu-move", { menuIndex: state.menuIndex });
      }
      if (edges.select) {
        if (state.menuIndex === 0) {
          startRun(state);
        } else {
          state.phase = PHASE.SKIN;
          emit(state, "skin-open", { skinIndex: state.skinIndex });
        }
      }
      return state;
    }

    if (state.phase === PHASE.SKIN) {
      const direction = menuDirection(edges);
      if (direction !== 0) {
        state.skinIndex = (state.skinIndex + direction + C.SKIN_COUNT) % C.SKIN_COUNT;
        emit(state, "skin-change", { skinIndex: state.skinIndex });
      }
      if (edges.select) {
        state.phase = PHASE.TITLE;
        state.menuIndex = 0;
        emit(state, "skin-confirm", { skinIndex: state.skinIndex });
      }
      return state;
    }

    if (state.phase === PHASE.OVER) {
      if (edges.select) startRun(state);
      return state;
    }

    if (edges.pause) {
      state.paused = !state.paused;
      emit(state, state.paused ? "pause" : "resume");
      return state;
    }
    if (state.paused) return state;

    if (current.left !== current.right) {
      const delta = current.right ? C.PLAYER_SPEED : -C.PLAYER_SPEED;
      state.player.x = Math.max(0, Math.min(C.WIDTH - C.PLAYER_W, state.player.x + delta));
    }

    state.frame += 1;
    state.timeFrames = Math.max(0, state.timeFrames - 1);
    if (state.shieldFrames > 0) state.shieldFrames -= 1;

    updateObjects(state);

    if (state.autoSpawn) {
      state.spawnCounter += 1;
      const { spawnPeriod } = currentDifficulty(state);
      if (state.spawnCounter >= spawnPeriod) {
        state.spawnCounter = 0;
        spawnObject(state);
      }
    }

    if (state.timeFrames <= 0) endRun(state);
    return state;
  }

  function snapshot(state) {
    return {
      phase: state.phase,
      paused: state.paused,
      menuIndex: state.menuIndex,
      skinIndex: state.skinIndex,
      score: state.score,
      highScore: state.highScore,
      timeFrames: state.timeFrames,
      shieldFrames: state.shieldFrames,
      frame: state.frame,
      spawnCounter: state.spawnCounter,
      rng: state.rng,
      player: { ...state.player },
      objects: state.objects.map((object) => ({ ...object })),
    };
  }

  return Object.freeze({
    C,
    PHASE,
    TYPE,
    TYPE_ORDER,
    TYPE_INFO,
    SPAWN_TABLE,
    classifyRoll,
    makeState,
    startRun,
    returnToTitle,
    spawnObject,
    injectObject,
    step,
    drainEvents,
    currentDifficulty,
    snapshot,
  });
});
