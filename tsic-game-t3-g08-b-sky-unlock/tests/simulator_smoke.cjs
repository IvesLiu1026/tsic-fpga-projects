"use strict";

const assert = require("node:assert/strict");
const fs = require("node:fs");
const path = require("node:path");
const {
  C,
  makeState,
  reset,
  step,
  snapshot,
  makeThreeButtonAdapter,
  mapThreeButtons,
} = require("../sim/engine.js");

function frames(state, count, input = {}) {
  for (let i = 0; i < count; i += 1) step(state, input);
}

const adapter = makeThreeButtonAdapter();
assert.deepEqual(mapThreeButtons(adapter, { left: true }), {
  left: true,
  right: false,
  up: false,
  down: false,
  fire: false,
  start: false,
});
assert.equal(mapThreeButtons(adapter, { left: true, action: true }).up, true);
assert.equal(mapThreeButtons(adapter, { right: true, action: true }).down, true);
assert.deepEqual(
  mapThreeButtons(adapter, { left: true, right: true, action: true }),
  {
    left: false,
    right: false,
    up: false,
    down: false,
    fire: false,
    start: false,
  },
);
assert.equal(mapThreeButtons(adapter, { action: true }).fire, false);
assert.equal(mapThreeButtons(adapter, { action: true }).fire, false);
const firstAction = mapThreeButtons(adapter, { action: true });
assert.equal(firstAction.fire, true);
assert.equal(firstAction.start, true);
const heldAction = mapThreeButtons(adapter, { action: true });
assert.equal(heldAction.fire, true);
assert.equal(heldAction.start, false);
assert.equal(mapThreeButtons(adapter, {}).fire, false);

const html = fs.readFileSync(path.join(__dirname, "../sim/index.html"), "utf8");
const css = fs.readFileSync(path.join(__dirname, "../sim/style.css"), "utf8");
assert.equal(
  html.match(/data-button=/g)?.length,
  3,
  "Browser controls must expose exactly the original three physical buttons",
);
assert.match(
  css,
  /grid-template-columns:\s*repeat\(3,\s*1fr\)/,
  "touch controls must use a three-column layout",
);
assert.match(
  css,
  /@media\s*\(max-width:\s*900px\)[\s\S]*?\.touch-controls\s*\{[\s\S]*?display:\s*grid/,
  "touch controls must become visible in the mobile layout",
);

const realisticAssets = [
  "battlefield-ocean.webp",
  "player-fighter.png",
  "enemy-fighter.png",
  "unlock-core.png",
  "player-bolt.png",
  "enemy-missile.png",
];
for (const asset of realisticAssets) {
  const assetPath = path.join(
    __dirname,
    "../sim/assets/realistic",
    asset,
  );
  assert.ok(fs.existsSync(assetPath), `missing realistic Browser asset: ${asset}`);
  assert.ok(
    fs.statSync(assetPath).size > 1024,
    `realistic Browser asset is unexpectedly small: ${asset}`,
  );
}

const state = makeState();
assert.equal(state.player.x, 304);
assert.equal(state.player.y, 360);
assert.equal(state.player.hp, 3);
assert.equal(state.shootUnlocked, false);
assert.equal(state.playerShots.filter(Boolean).length, 0);

step(state, { left: true, up: true });
assert.equal(state.player.x, 300);
assert.equal(state.player.y, 356);
step(state, { start: true });
assert.equal(state.player.x, 300, "ACTION start edge must not reset during PLAY");
assert.equal(state.player.y, 356, "ACTION start edge must not reset during PLAY");
step(state, { left: true, right: true, up: true, down: true });
assert.equal(state.player.x, 300);
assert.equal(state.player.y, 356);

step(state, { fire: true });
assert.equal(state.playerShots.filter(Boolean).length, 0);

reset(state);
frames(state, C.UNLOCK_FIRST + 1);
assert.ok(state.pickup, "unlock pickup must be guaranteed");
state.pickup.x = state.player.x + 4;
state.pickup.y = state.player.y + 4;
step(state, { fire: true });
assert.equal(state.shootUnlocked, true);
assert.equal(state.playerShots.filter(Boolean).length, 0);
step(state, { fire: true });
assert.equal(state.playerShots.filter(Boolean).length, 1);

state.playerShots[0] = { x: 200, y: 200, w: C.PSHOT_W, h: C.PSHOT_H };
state.enemies[0] = { x: 200, y: 200, w: C.ENEMY_W, h: C.ENEMY_H };
step(state);
assert.equal(state.score, 10);
assert.equal(state.playerShots[0], null);
assert.equal(state.enemies[0], null);

state.enemies[1] = {
  x: state.player.x + 4,
  y: state.player.y + 4,
  w: C.ENEMY_W,
  h: C.ENEMY_H,
};
step(state);
assert.equal(state.player.hp, 2);
state.enemies[2] = {
  x: state.player.x + 4,
  y: state.player.y + 4,
  w: C.ENEMY_W,
  h: C.ENEMY_H,
};
step(state);
assert.equal(state.player.hp, 2, "invulnerability must block repeated damage");

state.player.invuln = 0;
state.player.hp = 1;
state.enemyShots[0] = {
  x: state.player.x + 4,
  y: state.player.y + 4,
  w: C.ESHOT_W,
  h: C.ESHOT_H,
};
step(state);
assert.equal(state.gameOver, true);
assert.equal(state.player.hp, 0);
assert.equal(state.highScore, 10);

const frozen = snapshot(state);
frames(state, 10, { right: true, fire: true });
assert.equal(state.player.x, frozen.player.x);
assert.equal(state.score, frozen.score);

const restartAdapter = makeThreeButtonAdapter();
step(state, mapThreeButtons(restartAdapter, { action: true }));
step(state, mapThreeButtons(restartAdapter, { action: true }));
assert.equal(state.gameOver, true, "short ACTION hold must not restart yet");
step(state, mapThreeButtons(restartAdapter, { action: true }));
assert.equal(state.gameOver, false);
assert.equal(state.player.hp, 3);
assert.equal(state.shootUnlocked, false);
assert.equal(state.score, 0);
assert.equal(state.highScore, 10);

const a = makeState();
const b = makeState();
frames(a, 240, { left: false });
frames(b, 240, { left: false });
assert.deepEqual(snapshot(a), snapshot(b), "same seed must reproduce the same run");

console.log(
  "PASS: three-button Browser mirror, chords, delayed ACTION, lock, fire, HP, restart, deterministic seed",
);
