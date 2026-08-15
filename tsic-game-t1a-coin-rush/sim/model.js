(function attachCoinRushModel(root, factory) {
  "use strict";

  var api = factory();

  if (typeof module === "object" && module.exports) {
    module.exports = api;
  }

  if (root) {
    root.CoinRushModel = api;
  }
})(typeof globalThis !== "undefined" ? globalThis : this, function createCoinRushModel() {
  "use strict";

  var TYPES = Object.freeze({
    COIN_1: "coin1",
    COIN_3: "coin3",
    COIN_5: "coin5",
    SMALL_BOMB: "smallBomb",
    LARGE_BOMB: "largeBomb",
    STAR: "star"
  });

  var CONSTANTS = Object.freeze({
    WIDTH: 640,
    HEIGHT: 480,
    FPS: 60,
    ROUND_SECONDS: 90,
    ROUND_FRAMES: 90 * 60,
    START_HP: 3,
    BASE_SPEED: 8,
    BOOST_SPEED: 12,
    STAR_SECONDS: 8,
    STAR_FRAMES: 8 * 60,
    HURT_COOLDOWN_FRAMES: 90,
    SPAWN_PERIOD_FRAMES: 24,
    FALL_SPEED: 3,
    PLAYER_WIDTH: 48,
    PLAYER_HEIGHT: 64,
    PLAYER_Y: 376,
    OBSTACLE_MIN_X: 32,
    OBSTACLE_MAX_X: 560,
    OBSTACLE_SPEED: 3,
    COUNTDOWN_FRAMES: 3 * 60
  });

  var TYPE_DEFS = Object.freeze({
    coin1: Object.freeze({ kind: "coin", value: 1, size: 24, fallSpeed: 2.8 }),
    coin3: Object.freeze({ kind: "coin", value: 3, size: 26, fallSpeed: 3.0 }),
    coin5: Object.freeze({ kind: "coin", value: 5, size: 28, fallSpeed: 3.2 }),
    smallBomb: Object.freeze({ kind: "hazard", damage: 1, size: 28, fallSpeed: 3.5 }),
    largeBomb: Object.freeze({ kind: "hazard", damage: 2, size: 40, fallSpeed: 2.9 }),
    star: Object.freeze({ kind: "powerup", size: 30, fallSpeed: 2.7 })
  });

  var SPAWN_THRESHOLDS = Object.freeze([
    Object.freeze({ below: 45, type: TYPES.COIN_1 }),
    Object.freeze({ below: 75, type: TYPES.COIN_3 }),
    Object.freeze({ below: 90, type: TYPES.COIN_5 }),
    Object.freeze({ below: 106, type: TYPES.SMALL_BOMB }),
    Object.freeze({ below: 124, type: TYPES.LARGE_BOMB }),
    Object.freeze({ below: 128, type: TYPES.STAR })
  ]);

  function clamp(value, minimum, maximum) {
    return Math.max(minimum, Math.min(maximum, value));
  }

  function classifyRoll(roll) {
    var normalized = clamp(Math.floor(Number(roll) || 0), 0, 127);

    for (var i = 0; i < SPAWN_THRESHOLDS.length; i += 1) {
      if (normalized < SPAWN_THRESHOLDS[i].below) {
        return SPAWN_THRESHOLDS[i].type;
      }
    }

    return TYPES.STAR;
  }

  function overlaps(a, b) {
    return (
      a.x < b.x + b.w &&
      a.x + a.w > b.x &&
      a.y < b.y + b.h &&
      a.y + a.h > b.y
    );
  }

  function safeRandom(randomFn) {
    var value = Number(randomFn());
    if (!Number.isFinite(value)) {
      return 0;
    }
    return clamp(value, 0, 0.999999999999);
  }

  function GameModel(options) {
    options = options || {};

    this.random = typeof options.random === "function" ? options.random : Math.random;
    this.autoSpawn = options.autoSpawn !== false;
    this.obstacleEnabled = options.obstacleEnabled !== false;
    this.highScore = Math.max(0, Math.floor(Number(options.initialHighScore) || 0));
    this._nextObjectId = 1;
    this.eventQueue = [];
    this.runId = 0;

    this._resetRound("title");
  }

  GameModel.prototype._resetRound = function _resetRound(phase) {
    this.phase = phase;
    this.endReason = null;
    this.score = 0;
    this.hp = CONSTANTS.START_HP;
    this.elapsedFrames = 0;
    this.spawnCounter = 0;
    this.boostFrames = 0;
    this.hurtCooldown = 0;
    this.countdownFrames = phase === "countdown" ? CONSTANTS.COUNTDOWN_FRAMES : 0;
    this.objects = [];
    this.player = {
      x: Math.floor((CONSTANTS.WIDTH - CONSTANTS.PLAYER_WIDTH) / 2),
      y: CONSTANTS.PLAYER_Y,
      w: CONSTANTS.PLAYER_WIDTH,
      h: CONSTANTS.PLAYER_HEIGHT,
      direction: 1
    };
    this.obstacle = {
      x: CONSTANTS.OBSTACLE_MIN_X,
      y: 404,
      w: 48,
      h: 36,
      vx: CONSTANTS.OBSTACLE_SPEED
    };
    this.eventQueue.length = 0;
  };

  GameModel.prototype.start = function start(skipCountdown) {
    this.runId += 1;
    this._resetRound(skipCountdown === true ? "playing" : "countdown");
    this._emit("start", { runId: this.runId });
    return this.getState();
  };

  GameModel.prototype.restart = function restart(skipCountdown) {
    return this.start(skipCountdown);
  };

  GameModel.prototype.endGame = function endGame(reason) {
    if (this.phase === "over") {
      return this.getState();
    }

    this.phase = "over";
    this.endReason = reason || "manual";
    this.highScore = Math.max(this.highScore, this.score);
    this._emit("gameover", {
      reason: this.endReason,
      score: this.score,
      highScore: this.highScore
    });
    return this.getState();
  };

  GameModel.prototype._emit = function _emit(type, payload) {
    this.eventQueue.push(Object.assign({ type: type }, payload || {}));
  };

  GameModel.prototype.drainEvents = function drainEvents() {
    var events = this.eventQueue.slice();
    this.eventQueue.length = 0;
    return events;
  };

  GameModel.prototype._playerHitbox = function _playerHitbox() {
    return {
      x: this.player.x + 7,
      y: this.player.y + 7,
      w: this.player.w - 14,
      h: this.player.h - 8
    };
  };

  GameModel.prototype._updateObstacle = function _updateObstacle() {
    if (!this.obstacleEnabled) {
      return;
    }

    this.obstacle.x += this.obstacle.vx;

    if (this.obstacle.x >= CONSTANTS.OBSTACLE_MAX_X) {
      this.obstacle.x = CONSTANTS.OBSTACLE_MAX_X;
      this.obstacle.vx = -CONSTANTS.OBSTACLE_SPEED;
    } else if (this.obstacle.x <= CONSTANTS.OBSTACLE_MIN_X) {
      this.obstacle.x = CONSTANTS.OBSTACLE_MIN_X;
      this.obstacle.vx = CONSTANTS.OBSTACLE_SPEED;
    }
  };

  GameModel.prototype._movePlayer = function _movePlayer(input) {
    var left = Boolean(input && input.left);
    var right = Boolean(input && input.right);
    var movement = 0;

    if (left && !right) {
      movement = -this.playerSpeed;
      this.player.direction = -1;
    } else if (right && !left) {
      movement = this.playerSpeed;
      this.player.direction = 1;
    }

    this.player.x = clamp(
      this.player.x + movement,
      0,
      CONSTANTS.WIDTH - this.player.w
    );
  };

  GameModel.prototype._takeHit = function _takeHit(damage, source, x, y) {
    if (this.invincible || this.hurtCooldown > 0 || this.phase !== "playing") {
      if (this.invincible) {
        this._emit("deflect", { source: source, x: x, y: y });
      }
      return false;
    }

    this.hp = Math.max(0, this.hp - damage);
    this.hurtCooldown = CONSTANTS.HURT_COOLDOWN_FRAMES;
    this._hurtStartedThisFrame = true;
    this._emit("hurt", { damage: damage, source: source, hp: this.hp, x: x, y: y });

    if (this.hp <= 0) {
      this.endGame("hp");
    }

    return true;
  };

  GameModel.prototype._resolveObjects = function _resolveObjects() {
    var hitbox = this._playerHitbox();
    var survivors = [];
    var hazards = [];

    for (var i = 0; i < this.objects.length; i += 1) {
      var object = this.objects[i];

      if (object.y > CONSTANTS.HEIGHT + object.h) {
        continue;
      }

      if (!overlaps(hitbox, object)) {
        survivors.push(object);
        continue;
      }

      var definition = TYPE_DEFS[object.type];

      if (definition.kind === "coin") {
        this.score += definition.value;
        this._emit("coin", {
          value: definition.value,
          score: this.score,
          x: object.x,
          y: object.y
        });
      } else if (definition.kind === "powerup") {
        this.boostFrames = CONSTANTS.STAR_FRAMES;
        this._boostStartedThisFrame = true;
        this._emit("star", { duration: CONSTANTS.STAR_FRAMES, x: object.x, y: object.y });
      } else {
        hazards.push(object);
      }
    }

    for (var j = 0; j < hazards.length; j += 1) {
      var hazard = hazards[j];
      var hazardDefinition = TYPE_DEFS[hazard.type];
      this._takeHit(hazardDefinition.damage, hazard.type, hazard.x, hazard.y);
    }

    this.objects = survivors;
  };

  GameModel.prototype._spawnObject = function _spawnObject(type) {
    var chosenType = type;

    if (!TYPE_DEFS[chosenType]) {
      var roll = Math.floor(safeRandom(this.random) * 128);
      chosenType = classifyRoll(roll);
    }

    var definition = TYPE_DEFS[chosenType];
    var margin = 24;
    var available = CONSTANTS.WIDTH - definition.size - margin * 2;
    var x = margin + Math.floor(safeRandom(this.random) * (available + 1));
    var object = {
      id: this._nextObjectId,
      type: chosenType,
      x: x,
      y: -definition.size,
      w: definition.size,
      h: definition.size,
      vy: definition.fallSpeed,
      rotation: safeRandom(this.random) * Math.PI * 2
    };

    this._nextObjectId += 1;
    this.objects.push(object);
    this._emit("spawn", { object: Object.assign({}, object) });
    return object;
  };

  GameModel.prototype.spawnFromRoll = function spawnFromRoll(roll) {
    return this._spawnObject(classifyRoll(roll));
  };

  GameModel.prototype.injectObject = function injectObject(type, overrides) {
    if (!TYPE_DEFS[type]) {
      throw new Error("Unknown object type: " + type);
    }

    var definition = TYPE_DEFS[type];
    var object = Object.assign({
      id: this._nextObjectId,
      type: type,
      x: this.player.x,
      y: this.player.y,
      w: definition.size,
      h: definition.size,
      vy: 0,
      rotation: 0
    }, overrides || {});

    this._nextObjectId += 1;
    this.objects.push(object);
    return object;
  };

  GameModel.prototype.tick = function tick(input) {
    if (this.phase === "countdown") {
      this.countdownFrames = Math.max(0, this.countdownFrames - 1);
      if (this.countdownFrames === 0) {
        this.phase = "playing";
        this._emit("go");
      }
      return this.getState();
    }

    if (this.phase !== "playing") {
      return this.getState();
    }

    this._boostStartedThisFrame = false;
    this._hurtStartedThisFrame = false;

    this._movePlayer(input || {});
    this._updateObstacle();

    for (var i = 0; i < this.objects.length; i += 1) {
      this.objects[i].y += this.objects[i].vy;
      this.objects[i].rotation += this.objects[i].type === TYPES.STAR ? 0.045 : 0.018;
    }

    this.spawnCounter += 1;
    if (this.autoSpawn && this.spawnCounter >= CONSTANTS.SPAWN_PERIOD_FRAMES) {
      this.spawnCounter = 0;
      this._spawnObject();
    }

    this._resolveObjects();

    if (
      this.phase === "playing" &&
      this.obstacleEnabled &&
      overlaps(this._playerHitbox(), this.obstacle)
    ) {
      this._takeHit(1, "obstacle", this.obstacle.x, this.obstacle.y);
    }

    this.elapsedFrames = Math.min(CONSTANTS.ROUND_FRAMES, this.elapsedFrames + 1);

    if (!this._boostStartedThisFrame && this.boostFrames > 0) {
      this.boostFrames -= 1;
    }

    if (!this._hurtStartedThisFrame && this.hurtCooldown > 0) {
      this.hurtCooldown -= 1;
    }

    if (this.phase === "playing" && this.elapsedFrames >= CONSTANTS.ROUND_FRAMES) {
      this.endGame("time");
    }

    return this.getState();
  };

  GameModel.prototype.step = function step(input, frames) {
    var count = Math.max(1, Math.floor(Number(frames) || 1));
    for (var i = 0; i < count; i += 1) {
      this.tick(input || {});
    }
    return this.getState();
  };

  GameModel.prototype.getState = function getState() {
    return {
      phase: this.phase,
      endReason: this.endReason,
      score: this.score,
      highScore: this.highScore,
      hp: this.hp,
      elapsedFrames: this.elapsedFrames,
      remainingFrames: this.remainingFrames,
      timeLeft: this.timeLeft,
      countdownValue: this.countdownValue,
      boostFrames: this.boostFrames,
      boostSeconds: this.boostSeconds,
      hurtCooldown: this.hurtCooldown,
      playerSpeed: this.playerSpeed,
      invincible: this.invincible,
      player: Object.assign({}, this.player),
      obstacle: Object.assign({}, this.obstacle),
      objects: this.objects.map(function cloneObject(object) {
        return Object.assign({}, object);
      })
    };
  };

  Object.defineProperties(GameModel.prototype, {
    remainingFrames: {
      get: function getRemainingFrames() {
        return Math.max(0, CONSTANTS.ROUND_FRAMES - this.elapsedFrames);
      }
    },
    timeLeft: {
      get: function getTimeLeft() {
        return Math.ceil(this.remainingFrames / CONSTANTS.FPS);
      }
    },
    countdownValue: {
      get: function getCountdownValue() {
        return this.phase === "countdown"
          ? Math.max(1, Math.ceil(this.countdownFrames / CONSTANTS.FPS))
          : 0;
      }
    },
    boostSeconds: {
      get: function getBoostSeconds() {
        return Math.ceil(this.boostFrames / CONSTANTS.FPS);
      }
    },
    playerSpeed: {
      get: function getPlayerSpeed() {
        return this.boostFrames > 0 ? CONSTANTS.BOOST_SPEED : CONSTANTS.BASE_SPEED;
      }
    },
    invincible: {
      get: function getInvincible() {
        return this.boostFrames > 0;
      }
    }
  });

  return Object.freeze({
    GameModel: GameModel,
    CONSTANTS: CONSTANTS,
    TYPES: TYPES,
    TYPE_DEFS: TYPE_DEFS,
    SPAWN_THRESHOLDS: SPAWN_THRESHOLDS,
    classifyRoll: classifyRoll,
    overlaps: overlaps
  });
});
