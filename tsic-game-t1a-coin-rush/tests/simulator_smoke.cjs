"use strict";

const assert = require("node:assert/strict");
const {
  GameModel,
  CONSTANTS,
  TYPES,
  SPAWN_THRESHOLDS,
  classifyRoll
} = require("../sim/model.js");

function freshGame(options = {}) {
  const game = new GameModel({
    autoSpawn: false,
    obstacleEnabled: false,
    random: () => 0.5,
    ...options
  });
  game.start(true);
  game.drainEvents();
  return game;
}

function collide(game, type, overrides = {}) {
  game.injectObject(type, {
    x: game.player.x + 10,
    y: game.player.y + 10,
    vy: 0,
    ...overrides
  });
  game.tick({});
}

function testConstants() {
  assert.equal(CONSTANTS.FPS, 60);
  assert.equal(CONSTANTS.ROUND_SECONDS, 90);
  assert.equal(CONSTANTS.ROUND_FRAMES, 5400);
  assert.equal(CONSTANTS.START_HP, 3);
  assert.equal(CONSTANTS.BASE_SPEED, 8);
  assert.equal(CONSTANTS.BOOST_SPEED, 12);
  assert.equal(CONSTANTS.STAR_FRAMES, 480);
  assert.equal(CONSTANTS.HURT_COOLDOWN_FRAMES, 90);
  assert.equal(CONSTANTS.SPAWN_PERIOD_FRAMES, 24);
  assert.equal(CONSTANTS.OBSTACLE_MIN_X, 32);
  assert.equal(CONSTANTS.OBSTACLE_MAX_X, 560);
  assert.equal(CONSTANTS.OBSTACLE_SPEED, 3);
  assert.deepEqual(
    SPAWN_THRESHOLDS.map(({ below }) => below),
    [45, 75, 90, 106, 124, 128]
  );
}

function testSpawnThresholds() {
  const boundaries = [
    [0, TYPES.COIN_1],
    [44, TYPES.COIN_1],
    [45, TYPES.COIN_3],
    [74, TYPES.COIN_3],
    [75, TYPES.COIN_5],
    [89, TYPES.COIN_5],
    [90, TYPES.SMALL_BOMB],
    [105, TYPES.SMALL_BOMB],
    [106, TYPES.LARGE_BOMB],
    [123, TYPES.LARGE_BOMB],
    [124, TYPES.STAR],
    [127, TYPES.STAR]
  ];

  boundaries.forEach(([roll, expected]) => {
    assert.equal(classifyRoll(roll), expected, `roll ${roll}`);
  });

  const counts = {};
  for (let roll = 0; roll < 128; roll += 1) {
    const type = classifyRoll(roll);
    counts[type] = (counts[type] || 0) + 1;
  }
  assert.deepEqual(counts, {
    coin1: 45,
    coin3: 30,
    coin5: 15,
    smallBomb: 16,
    largeBomb: 18,
    star: 4
  });

  const randomValues = [124 / 128, 0.5, 0.25];
  const game = new GameModel({
    autoSpawn: true,
    obstacleEnabled: false,
    random: () => randomValues.shift() ?? 0.5
  });
  game.start(true);
  game.drainEvents();
  game.step({}, 23);
  assert.equal(game.objects.length, 0);
  game.tick({});
  assert.equal(game.objects.length, 1);
  assert.equal(game.objects[0].type, TYPES.STAR);
}

function testCoinsAndMovement() {
  const game = freshGame();
  const startX = game.player.x;
  game.tick({ right: true });
  assert.equal(game.player.x, startX + 8);

  game.injectObject(TYPES.COIN_1, { x: game.player.x + 10, y: game.player.y + 10, vy: 0 });
  game.injectObject(TYPES.COIN_3, { x: game.player.x + 10, y: game.player.y + 10, vy: 0 });
  game.injectObject(TYPES.COIN_5, { x: game.player.x + 10, y: game.player.y + 10, vy: 0 });
  game.tick({});
  assert.equal(game.score, 9);
  assert.equal(game.objects.length, 0);
}

function testStarBoostAndInvincibility() {
  const game = freshGame();
  collide(game, TYPES.STAR);

  assert.equal(game.boostFrames, 480);
  assert.equal(game.playerSpeed, 12);
  assert.equal(game.invincible, true);

  const beforeMove = game.player.x;
  game.tick({ right: true });
  assert.equal(game.player.x, beforeMove + 12);

  collide(game, TYPES.LARGE_BOMB);
  assert.equal(game.hp, 3, "large bomb is deflected while the star is active");

  const exactDuration = freshGame();
  collide(exactDuration, TYPES.STAR);
  exactDuration.step({}, 479);
  assert.equal(exactDuration.boostFrames, 1);
  assert.equal(exactDuration.invincible, true);
  exactDuration.tick({});
  assert.equal(exactDuration.boostFrames, 0);
  assert.equal(exactDuration.playerSpeed, 8);
  assert.equal(exactDuration.invincible, false);
}

function testBombDamageAndCooldown() {
  const small = freshGame();
  collide(small, TYPES.SMALL_BOMB);
  assert.equal(small.hp, 2);
  assert.equal(small.hurtCooldown, 90);

  const large = freshGame();
  collide(large, TYPES.LARGE_BOMB);
  assert.equal(large.hp, 1);
  assert.equal(large.hurtCooldown, 90);

  collide(large, TYPES.SMALL_BOMB);
  assert.equal(large.hp, 1, "cooldown blocks a second hit");

  large.step({}, 89);
  assert.equal(large.hurtCooldown, 0);
  collide(large, TYPES.SMALL_BOMB);
  assert.equal(large.hp, 0);
  assert.equal(large.phase, "over");
  assert.equal(large.endReason, "hp");
}

function testMovingObstacle() {
  const game = freshGame({ obstacleEnabled: true });
  assert.equal(game.obstacle.x, 32);
  game.player.x = 32;
  game.tick({});
  assert.equal(game.obstacle.x, 35);
  assert.equal(game.hp, 2);
  assert.equal(game.hurtCooldown, 90);

  game.player.x = CONSTANTS.WIDTH - game.player.w;
  game.step({}, 400);
  assert.ok(game.obstacle.x >= 32 && game.obstacle.x <= 560);
  assert.equal(Math.abs(game.obstacle.vx), 3);
}

function testTimeoutAndRestart() {
  const game = freshGame();
  game.score = 17;
  game.step({}, CONSTANTS.ROUND_FRAMES - 1);
  assert.equal(game.phase, "playing");
  assert.equal(game.timeLeft, 1);
  game.tick({});
  assert.equal(game.phase, "over");
  assert.equal(game.endReason, "time");
  assert.equal(game.timeLeft, 0);
  assert.equal(game.highScore, 17);

  game.restart(true);
  assert.equal(game.phase, "playing");
  assert.equal(game.score, 0);
  assert.equal(game.hp, 3);
  assert.equal(game.timeLeft, 90);
  assert.equal(game.boostFrames, 0);
  assert.equal(game.hurtCooldown, 0);
  assert.equal(game.objects.length, 0);
  assert.equal(game.highScore, 17, "restart keeps the session high score");
}

const tests = [
  ["constants", testConstants],
  ["spawn thresholds and cadence", testSpawnThresholds],
  ["coin scoring and base movement", testCoinsAndMovement],
  ["star boost and invincibility", testStarBoostAndInvincibility],
  ["bomb damage and hurt cooldown", testBombDamageAndCooldown],
  ["moving obstacle", testMovingObstacle],
  ["90-second timeout and restart", testTimeoutAndRestart]
];

for (const [name, test] of tests) {
  test();
  console.log(`✓ ${name}`);
}

console.log(`Simulator smoke passed (${tests.length} checks).`);
