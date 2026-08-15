"use strict";

const assert = require("node:assert/strict");
const fs = require("node:fs");
const path = require("node:path");
const {
  C,
  PHASE,
  TYPE,
  SPAWN_TABLE,
  classifyRoll,
  makeState,
  startRun,
  step,
  spawnObject,
  injectObject,
  drainEvents,
  currentDifficulty,
  snapshot,
} = require("../sim/engine.js");

function frames(state, count, inputForFrame = () => ({})) {
  for (let frame = 0; frame < count; frame += 1) {
    step(state, inputForFrame(frame));
  }
}

function release(state) {
  step(state, {});
}

function tap(state, input) {
  step(state, { [input]: true });
  release(state);
}

function freshGame(options = {}) {
  const state = makeState({ autoSpawn: false, ...options });
  startRun(state);
  drainEvents(state);
  return state;
}

function collide(state, type, overrides = {}) {
  injectObject(state, type, {
    x: state.player.x + 12,
    y: state.player.y + 12,
    vy: 0,
    ...overrides,
  });
  step(state, {});
  return drainEvents(state);
}

function testConstantsAndDifficulty() {
  assert.equal(C.WIDTH, 640);
  assert.equal(C.HEIGHT, 480);
  assert.equal(C.FPS, 60);
  assert.equal(C.ROUND_SECONDS, 60);
  assert.equal(C.ROUND_FRAMES, 3600);
  assert.equal(C.MAX_OBJECTS, 5);
  assert.equal(C.LANE_COUNT, 7);
  assert.equal(C.PLAYER_W, 64);
  assert.equal(C.PLAYER_H, 64);
  assert.equal(C.PLAYER_Y, 352);
  assert.equal(C.PLAYER_SPEED, 6);
  assert.equal(C.OBJECT_W, 32);
  assert.equal(C.OBJECT_H, 32);
  assert.equal(C.OBJECT_START_Y, 0);
  assert.equal(C.OBJECT_GROUND_Y, 384);
  assert.equal(C.TIME_BONUS_SECONDS, 5);
  assert.equal(C.SHIELD_SECONDS, 5);

  const state = freshGame();
  state.timeFrames = 41 * C.FPS;
  assert.deepEqual(currentDifficulty(state), { tier: 0, spawnPeriod: 36, fallSpeed: 3 });
  state.timeFrames = 40 * C.FPS;
  assert.deepEqual(currentDifficulty(state), { tier: 1, spawnPeriod: 30, fallSpeed: 4 });
  state.timeFrames = 21 * C.FPS;
  assert.deepEqual(currentDifficulty(state), { tier: 1, spawnPeriod: 30, fallSpeed: 4 });
  state.timeFrames = 20 * C.FPS;
  assert.deepEqual(currentDifficulty(state), { tier: 2, spawnPeriod: 24, fallSpeed: 5 });
}

function testSpawnDistributionAndLanes() {
  assert.deepEqual(
    SPAWN_TABLE.map((entry) => entry.below),
    [20, 40, 50, 70, 85, 90, 100],
  );
  const counts = {};
  for (let roll = 0; roll < 100; roll += 1) {
    const type = classifyRoll(roll);
    counts[type] = (counts[type] || 0) + 1;
  }
  assert.deepEqual(counts, {
    berry: 20,
    egg: 20,
    fossil: 10,
    rock: 20,
    meteor: 15,
    hourglass: 5,
    shield: 10,
  });

  for (let lane = 0; lane < C.LANE_COUNT; lane += 1) {
    const lanes = freshGame();
    const object = spawnObject(lanes, { type: TYPE.BERRY, lane });
    assert.equal(object.x, 24 + lane * 88);
  }

  const cadence = makeState({ autoSpawn: true });
  startRun(cadence);
  drainEvents(cadence);
  frames(cadence, 35);
  assert.equal(cadence.objects.length, 0);
  step(cadence, {});
  assert.equal(cadence.objects.length, 1, "opening difficulty must spawn every 36 frames");
  assert.equal(cadence.objects[0].y, C.OBJECT_START_Y);
}

function testMenuAndSkinEdges() {
  const state = makeState({ autoSpawn: false });
  assert.equal(state.phase, PHASE.TITLE);
  assert.equal(state.menuIndex, 0);

  step(state, { down: true });
  assert.equal(state.menuIndex, 1);
  step(state, { down: true });
  assert.equal(state.menuIndex, 1, "held direction must move the cursor only once");
  release(state);
  step(state, { left: true });
  assert.equal(state.menuIndex, 0, "left/right and up/down share menu navigation");
  release(state);

  tap(state, "right");
  assert.equal(state.menuIndex, 1);
  step(state, { select: true });
  assert.equal(state.phase, PHASE.SKIN);
  release(state);

  step(state, { right: true });
  assert.equal(state.skinIndex, 1);
  step(state, { right: true });
  assert.equal(state.skinIndex, 1, "held skin direction must cycle only once");
  release(state);
  tap(state, "up");
  assert.equal(state.skinIndex, 0);
  tap(state, "left");
  assert.equal(state.skinIndex, 3, "skin selection must wrap across all four skins");

  step(state, { select: true });
  assert.equal(state.phase, PHASE.TITLE);
  assert.equal(state.skinIndex, 3);
  assert.equal(state.menuIndex, 0);
}

function testPlayMovementAndNavigation() {
  const state = makeState({ autoSpawn: false });
  step(state, { select: true });
  assert.equal(state.phase, PHASE.PLAYING);
  assert.equal(state.player.x, 288);
  release(state);

  const afterRelease = state.player.x;
  step(state, { left: true });
  assert.equal(state.player.x, afterRelease - 6);
  step(state, { left: true, right: true });
  assert.equal(state.player.x, afterRelease - 6);

  state.player.x = 1;
  step(state, { left: true });
  assert.equal(state.player.x, 0);
  state.player.x = C.WIDTH - C.PLAYER_W - 1;
  step(state, { right: true });
  assert.equal(state.player.x, C.WIDTH - C.PLAYER_W);

  release(state);
  step(state, { escape: true });
  assert.equal(state.phase, PHASE.TITLE);
  assert.equal(state.objects.length, 0);
}

function testScoringAndUtilities() {
  const state = freshGame();
  collide(state, TYPE.BERRY);
  collide(state, TYPE.EGG);
  collide(state, TYPE.FOSSIL);
  assert.equal(state.score, 9);

  collide(state, TYPE.ROCK);
  assert.equal(state.score, 6);
  collide(state, TYPE.METEOR);
  assert.equal(state.score, 1);
  collide(state, TYPE.METEOR);
  assert.equal(state.score, 0, "negative score must saturate at zero");

  const time = freshGame();
  time.timeFrames = 10 * C.FPS;
  const before = time.timeFrames;
  const timeEvents = collide(time, TYPE.HOURGLASS);
  assert.equal(time.timeFrames, before - 1 + 5 * C.FPS);
  assert.ok(timeEvents.some((event) => event.type === "time-bonus" && event.seconds === 5));
  time.timeFrames = 98 * C.FPS + 59;
  collide(time, TYPE.HOURGLASS);
  assert.equal(time.timeFrames, 99 * C.FPS, "hourglass must cap time at 99 seconds");

  const shield = freshGame();
  shield.score = 12;
  collide(shield, TYPE.SHIELD);
  assert.equal(shield.shieldFrames, 5 * C.FPS);
  const shieldEvents = collide(shield, TYPE.METEOR);
  assert.equal(shield.score, 12);
  assert.equal(shield.shieldFrames, 0, "shield must be consumed by one hazard");
  assert.ok(shieldEvents.some((event) => event.type === "shield-block"));
  collide(shield, TYPE.ROCK);
  assert.equal(shield.score, 9, "the next hazard must apply after shield consumption");

  const expiry = freshGame();
  collide(expiry, TYPE.SHIELD);
  frames(expiry, C.SHIELD_FRAMES - 1);
  assert.equal(expiry.shieldFrames, 1);
  step(expiry, {});
  assert.equal(expiry.shieldFrames, 0);
}

function testPauseFreezesEveryGameplayTimer() {
  const state = freshGame();
  state.timeFrames = 47 * C.FPS;
  state.shieldFrames = 173;
  injectObject(state, TYPE.EGG, { lane: 2 });
  drainEvents(state);

  step(state, { pause: true });
  assert.equal(state.paused, true);
  const frozen = snapshot(state);
  release(state);
  frames(state, 240, (frame) => ({ right: frame % 2 === 0 }));
  const afterWait = snapshot(state);
  assert.equal(afterWait.frame, frozen.frame);
  assert.equal(afterWait.timeFrames, frozen.timeFrames);
  assert.equal(afterWait.shieldFrames, frozen.shieldFrames);
  assert.equal(afterWait.spawnCounter, frozen.spawnCounter);
  assert.equal(afterWait.player.x, frozen.player.x);
  assert.deepEqual(afterWait.objects, frozen.objects);

  step(state, { pause: true });
  assert.equal(state.paused, false);
  const beforeResumeTick = state.timeFrames;
  release(state);
  assert.equal(state.timeFrames, beforeResumeTick - 1);
}

function testTimeoutOverAndRestart() {
  const state = freshGame();
  state.score = 27;
  frames(state, C.ROUND_FRAMES - 1);
  assert.equal(state.phase, PHASE.PLAYING);
  assert.equal(state.timeFrames, 1);
  step(state, {});
  assert.equal(state.phase, PHASE.OVER);
  assert.equal(state.timeFrames, 0);
  assert.equal(state.highScore, 27);

  step(state, { select: true });
  assert.equal(state.phase, PHASE.PLAYING);
  assert.equal(state.score, 0);
  assert.equal(state.timeFrames, C.ROUND_FRAMES);
  assert.equal(state.highScore, 27);
}

function testDeterministicSeedAndLongRun() {
  const a = makeState({ seed: 0x12345678, roundSeconds: 180 });
  const b = makeState({ seed: 0x12345678, roundSeconds: 180 });
  startRun(a);
  startRun(b);
  drainEvents(a);
  drainEvents(b);
  const scriptedInput = (frame) => ({
    left: frame % 240 < 80,
    right: frame % 240 >= 120 && frame % 240 < 200,
  });
  frames(a, 7200, scriptedInput);
  frames(b, 7200, scriptedInput);
  assert.deepEqual(snapshot(a), snapshot(b), "same seed and inputs must reproduce the same run");

  const stress = makeState({ seed: 0xcafef00d, roundSeconds: 600 });
  startRun(stress);
  stress.player.y = 1000; // Keep the stress run focused on spawn/removal lifetime.
  let maxConcurrentObjects = 0;
  for (let frame = 0; frame < 30000; frame += 1) {
    step(stress, {
      left: frame % 360 < 120,
      right: frame % 360 >= 180 && frame % 360 < 300,
    });
    maxConcurrentObjects = Math.max(maxConcurrentObjects, stress.objects.length);
  }
  assert.equal(stress.phase, PHASE.PLAYING);
  assert.ok(stress.objects.length <= C.MAX_OBJECTS);
  assert.ok(maxConcurrentObjects <= 4, "configured cadence/lifetime must need at most four slots");
  assert.ok(stress.objects.every((object) => Number.isFinite(object.x) && Number.isFinite(object.y)));
  assert.ok(stress.score >= 0 && stress.score <= C.SCORE_MAX);
}

function testBrowserArtifactContract() {
  const simDir = path.join(__dirname, "../sim");
  const html = fs.readFileSync(path.join(simDir, "index.html"), "utf8");
  const css = fs.readFileSync(path.join(simDir, "style.css"), "utf8");
  const app = fs.readFileSync(path.join(simDir, "app.js"), "utf8");

  assert.equal(html.match(/data-input=/g)?.length, 7);
  assert.match(css, /@keyframes\s+boot-wipe/);
  assert.match(css, /@keyframes\s+collision-shake/);
  assert.match(css, /@media\s*\(max-width:\s*900px\)[\s\S]*?\.touch-controls\s*\{[\s\S]*?display:\s*grid/);
  assert.match(app, /dino-skins-alpha-v1\.png/);
  assert.match(app, /dino-objects-alpha-v1\.png/);
  assert.doesNotMatch(app, /\bimport\s|\brequire\s*\(/, "browser runtime must have no package dependency");

  for (const asset of ["dino-skins-alpha-v1.png", "dino-objects-alpha-v1.png"]) {
    const assetPath = path.join(__dirname, "../art/generated", asset);
    const bytes = fs.readFileSync(assetPath);
    assert.ok(bytes.length > 100_000, `${asset} is unexpectedly small`);
    assert.deepEqual(Array.from(bytes.subarray(0, 8)), [137, 80, 78, 71, 13, 10, 26, 10]);
  }
}

const tests = [
  ["RTL-aligned constants and three difficulty tiers", testConstantsAndDifficulty],
  ["balanced deterministic spawn table, cadence, and seven lanes", testSpawnDistributionAndLanes],
  ["edge-triggered title menu and four-skin selector", testMenuAndSkinEdges],
  ["play movement, bounds, and Escape navigation", testPlayMovementAndNavigation],
  ["score, hourglass, and one-hit five-second shield", testScoringAndUtilities],
  ["pause freezes timer, shield, spawn, motion, and player", testPauseFreezesEveryGameplayTimer],
  ["60-second timeout, game over, and Enter restart", testTimeoutOverAndRestart],
  ["same-seed replay and 500-second stress run", testDeterministicSeedAndLongRun],
  ["self-contained responsive Browser artifact and GPT art", testBrowserArtifactContract],
];

for (const [name, test] of tests) {
  test();
  console.log(`✓ ${name}`);
}

console.log(`PASS: Dino Game simulator smoke (${tests.length} deterministic checks).`);
