"use strict";

const fs = require("node:fs");
const path = require("node:path");
const M = require("../sim/model.js");
const { C } = M;

function check(condition, message) {
  if (!condition) throw new Error(message);
}

function tap(game, name) {
  M.step(game, { [name]: true });
  M.step(game, {});
}

function frames(game, count, input = {}) {
  for (let i = 0; i < count; i += 1) M.step(game, input);
}

function quietGame(seed = 0x1234) {
  const result = M.createGame(seed);
  M.startGame(result);
  result.spawnCounter = 10000;
  result.groundSpawnCounter = 10000;
  result.obstacleGap = 10000;
  result.terrainGap = 10000;
  return result;
}

function terrainRight(left, type) {
  return left + C.TERRAIN_WIDTHS[type & 3];
}

const game = M.createGame(0x1234);
check(game.mode === C.STATE_TITLE, "reset must enter title");
tap(game, "jump");
check(game.mode === C.STATE_PLAY, "jump must start the game");

tap(game, "jump");
check(game.playerVYQ4 < 0 && !game.onSurface && game.jumpStage === 1,
  "jump impulse/stage missing");
frames(game, 70);
check(game.onSurface && game.playerYQ4 === C.GROUND_Q4 &&
  game.jumpStage === 0, "landing clamp/stage reset missing");

const jumpGame = quietGame(0x2201);
M.step(jumpGame, { jump: true });
check(jumpGame.jumpStage === 1 && !jumpGame.onSurface &&
  jumpGame.playerVYQ4 === C.JUMP_V_Q4 + C.GRAVITY_Q4 &&
  jumpGame.playerYQ4 === C.GROUND_Q4 + C.JUMP_V_Q4 + C.GRAVITY_Q4,
  "first jump must apply impulse plus gravity, without same-frame hold boost");
M.step(jumpGame, { jump: true });
check(jumpGame.playerVYQ4 === C.JUMP_V_Q4 + C.GRAVITY_Q4 - 2 +
  C.GRAVITY_Q4, "held jump must preserve variable-height boost");
M.step(jumpGame, {});
M.step(jumpGame, { jump: true });
check(jumpGame.jumpStage === 2 &&
  jumpGame.playerVYQ4 === C.JUMP_V_Q4 + C.GRAVITY_Q4,
  "airborne release/re-press must reset velocity for the second jump");
M.step(jumpGame, {});
check(!jumpGame.jumpHoldActive && jumpGame.playerVYQ4 < 0,
  "releasing BTN3 after jump two must disable variable-height thrust");
const risingThirdVelocity = jumpGame.playerVYQ4;
M.step(jumpGame, { jump: true });
check(jumpGame.jumpStage === 2 &&
  jumpGame.playerVYQ4 === risingThirdVelocity + C.GRAVITY_Q4 &&
  !jumpGame.jumpHoldActive,
  "third airborne press while rising must not restart or extend the jump");
M.step(jumpGame, {});
let thirdGuard = 0;
while (jumpGame.playerVYQ4 <= 0 && !jumpGame.onSurface && thirdGuard < 30) {
  M.step(jumpGame, {});
  thirdGuard += 1;
}
check(!jumpGame.onSurface && jumpGame.playerVYQ4 > 0,
  "double-jump test must reach a descending airborne frame");
const thirdVelocity = jumpGame.playerVYQ4;
M.step(jumpGame, { jump: true });
check(jumpGame.jumpStage === 2 &&
  jumpGame.playerVYQ4 === thirdVelocity + C.GRAVITY_Q4,
  "third airborne press must not restart jump velocity");

const chainGame = quietGame(0x2202);
M.step(chainGame, { jump: true });
let chainGuard = 0;
while (!chainGame.onSurface && chainGuard < 120) {
  M.step(chainGame, { jump: true });
  chainGuard += 1;
}
check(chainGame.onSurface && chainGame.jumpStage === 0 &&
  chainGame.playerYQ4 === C.GROUND_Q4,
  "held jump must still clamp and re-arm on its landing frame");
M.step(chainGame, { jump: true });
check(!chainGame.onSurface && chainGame.jumpStage === 1 &&
  chainGame.playerVYQ4 === C.JUMP_V_Q4 + C.GRAVITY_Q4,
  "holding BTN3 across landing must automatically chain the next first jump");

const invertedJumpGame = quietGame(0x2203);
M.applyPickup(invertedJumpGame, C.ITEM_INVERT);
M.step(invertedJumpGame, { jump: true });
check(invertedJumpGame.jumpStage === 1 &&
  invertedJumpGame.playerVYQ4 === -C.JUMP_V_Q4 - C.GRAVITY_Q4 &&
  invertedJumpGame.playerYQ4 === C.CEILING_Q4 - C.JUMP_V_Q4 -
    C.GRAVITY_Q4,
  "inverted first jump must apply the mirrored impulse and gravity");
M.step(invertedJumpGame, {});
M.step(invertedJumpGame, { jump: true });
check(invertedJumpGame.jumpStage === 2 &&
  invertedJumpGame.playerVYQ4 === -C.JUMP_V_Q4 - C.GRAVITY_Q4,
  "inverted double jump must reset velocity away from the ceiling");

const flightLockGame = quietGame(0x2204);
M.applyPickup(flightLockGame, C.ITEM_FLIGHT);
check(flightLockGame.jumpStage === 3 && !flightLockGame.onSurface,
  "flight pickup must lock normal jumps immediately");
flightLockGame.flightTimer = 1;
M.step(flightLockGame, {});
check(flightLockGame.flightTimer === 0 && flightLockGame.jumpStage === 3 &&
  !flightLockGame.onSurface,
  "expired flight must keep the post-flight lock while airborne");
const postFlightVelocity = flightLockGame.playerVYQ4;
M.step(flightLockGame, { jump: true });
check(flightLockGame.jumpStage === 3 &&
  flightLockGame.playerVYQ4 === postFlightVelocity + C.GRAVITY_Q4,
  "post-flight BTN3 press must not become a normal airborne jump");
frames(flightLockGame, 80);
check(flightLockGame.onSurface && flightLockGame.jumpStage === 0,
  "post-flight lock must clear only when the squirrel lands");

const flightInvertGame = quietGame(0x2206);
M.applyPickup(flightInvertGame, C.ITEM_FLIGHT);
const flightLockedY = flightInvertGame.playerYQ4;
M.applyPickup(flightInvertGame, C.ITEM_INVERT);
check(flightInvertGame.jumpStage === 3 && !flightInvertGame.onSurface &&
  flightInvertGame.playerYQ4 === flightLockedY,
  "INVERT pickup must not break an active flight lock");

const pauseJumpGame = quietGame(0x2205);
M.step(pauseJumpGame, { jump: true });
M.step(pauseJumpGame, {});
check(pauseJumpGame.jumpStage === 1 && !pauseJumpGame.onSurface,
  "pause/double-jump setup must be in the first airborne stage");
M.step(pauseJumpGame, { menu: true });
check(pauseJumpGame.mode === C.STATE_PAUSE, "jump test must enter pause");
const pauseJumpSnapshot = {
  y: pauseJumpGame.playerYQ4,
  vy: pauseJumpGame.playerVYQ4,
  stage: pauseJumpGame.jumpStage,
  time: pauseJumpGame.timeFrames
};
frames(pauseJumpGame, 5);
check(pauseJumpGame.playerYQ4 === pauseJumpSnapshot.y &&
  pauseJumpGame.playerVYQ4 === pauseJumpSnapshot.vy &&
  pauseJumpGame.jumpStage === pauseJumpSnapshot.stage &&
  pauseJumpGame.timeFrames === pauseJumpSnapshot.time,
  "pause must freeze jump position, velocity, stage and time");
M.step(pauseJumpGame, { jump: true });
check(pauseJumpGame.mode === C.STATE_PLAY &&
  pauseJumpGame.jumpStage === 1 &&
  pauseJumpGame.playerYQ4 === pauseJumpSnapshot.y &&
  pauseJumpGame.playerVYQ4 === pauseJumpSnapshot.vy,
  "BTN3 resume edge must not be consumed as the second jump");
M.step(pauseJumpGame, {});
M.step(pauseJumpGame, { jump: true });
check(pauseJumpGame.jumpStage === 2,
  "release/re-press after resume must still trigger the second jump");

M.applyPickup(game, C.ITEM_COIN);
M.applyPickup(game, C.ITEM_GOLD);
check(game.unbanked === 6 && game.risk === 8, "coin/gold reward mismatch");
tap(game, "bank");
check(game.banked === 6 && game.unbanked === 0 && game.risk === 0,
  "bank must protect score and clear risk");

M.applyPickup(game, C.ITEM_SHIELD);
const hpBeforeShield = game.hp;
check(M.damagePlayer(game) === "shield", "shield must win collision priority");
check(game.hp === hpBeforeShield && !game.shield, "shield incorrectly changed HP");

M.applyPickup(game, C.ITEM_GHOST);
check(M.damagePlayer(game) === "ignored", "ghost must bypass obstacles");
game.ghostTimer = 0;

game.hp = 1;
M.applyPickup(game, C.ITEM_HEAL);
M.applyPickup(game, C.ITEM_HEAL);
M.applyPickup(game, C.ITEM_HEAL);
check(game.hp === C.HP_MAX, "heal must saturate at three HP");

game.unbanked = 0;
game.banked = 0;
game.risk = 0;
game.doubleTimer = 0;
game.cloneTimer = 0;
M.applyPickup(game, C.ITEM_PLUS);
check(game.unbanked === 10, "plus pickup must add ten unsafe points");
game.unbanked = 7;
game.banked = 3;
M.applyPickup(game, C.ITEM_MINUS);
check(game.unbanked === 0 && game.banked === 0 && game.risk === 8,
  "minus pickup must subtract across unsafe then safe score");

game.risk = 0;
game.obstacleActive = false;
game.obstacleGap = 127;
const magnetSlot = game.slots[0];
magnetSlot.valid = true;
magnetSlot.type = C.ITEM_COIN;
magnetSlot.scattered = false;
magnetSlot.x = game.playerX + 70;
magnetSlot.y = (game.playerYQ4 >> 4) - 50;
const magnetStartX = magnetSlot.x;
const magnetStartY = magnetSlot.y;
M.applyPickup(game, C.ITEM_MAGNET);
M.step(game, {});
check(magnetSlot.x < magnetStartX && magnetSlot.y > magnetStartY,
  "magnet must pull a nearby collectible toward the squirrel");
magnetSlot.valid = false;
game.magnetTimer = 0;

M.applyPickup(game, C.ITEM_DOUBLE);
M.applyPickup(game, C.ITEM_COIN);
check(game.unbanked === 2, "2x pickup must double positive coin score");

game.risk = 64;
M.applyPickup(game, C.ITEM_CLONE);
const beforeEight = game.unbanked;
M.applyPickup(game, C.ITEM_COIN);
check(game.unbanked - beforeEight === 8, "risk + clone + 2x must cap at 8x");

M.applyPickup(game, C.ITEM_FLIGHT);
check(game.flightTimer === C.FLIGHT_TIME && game.playerYQ4 === (80 << 4),
  "flight pickup must enter flight mode");
const flightY = game.playerYQ4;
frames(game, 3, { jump: true });
check(game.playerYQ4 < flightY, "jump must move up during flight");
const flightUpY = game.playerYQ4;
frames(game, 2);
check(game.playerYQ4 > flightUpY, "releasing action must descend during flight");
game.unbanked = 3;
game.risk = 12;
const flightBanked = game.banked;
tap(game, "bank");
check(game.banked === flightBanked + 3 && game.unbanked === 0 &&
  game.risk === 0, "bank chord must remain available during flight");
game.flightTimer = 0;
M.step(game, {});

M.applyPickup(game, C.ITEM_INVERT);
check(game.invertTimer === C.INVERT_TIME &&
  game.playerYQ4 === C.CEILING_Q4, "invert must attach to ceiling");
tap(game, "jump");
check(game.playerVYQ4 > 0, "inverted jump must move down");
game.invertTimer = 1;
M.step(game, {});
check(game.playerYQ4 === C.GROUND_Q4, "invert expiry must return to ground");

game.playerX = 80;
game.mirrorTimer = 30;
frames(game, 1, { left: true });
check(game.playerX > 80, "mirror must swap left/right controls");
game.mirrorTimer = 0;

game.obstacleActive = true;
game.obstacleX = 200;
game.obstacleType = 0;
game.risk = 0;
M.step(game, {});
check(game.obstacleX === 198, "low-risk obstacle speed must be two");
game.risk = 96;
M.step(game, {});
check(game.obstacleX === 195, "high-risk obstacle speed must be three");
game.obstacleActive = false;

const obstacleShapeGame = quietGame(0x3301);
obstacleShapeGame.obstacleX = 160;
obstacleShapeGame.obstacleType = 0;
const lowObstacle = M.obstacleRect(obstacleShapeGame);
obstacleShapeGame.obstacleType = 2;
const tallObstacle = M.obstacleRect(obstacleShapeGame);
obstacleShapeGame.obstacleType = 3;
const hangingObstacle = M.obstacleRect(obstacleShapeGame);
check(lowObstacle.y + lowObstacle.h === C.GROUND_Y + C.PLAYER_H &&
  tallObstacle.h > lowObstacle.h,
  "ground obstacles must include clearly low and tall collision profiles");
check(hangingObstacle.airborne &&
  hangingObstacle.y + hangingObstacle.h < C.GROUND_Y,
  "high obstacle must leave a readable run-under lane");
obstacleShapeGame.invertTimer = 1;
const invertedHangingObstacle = M.obstacleRect(obstacleShapeGame);
check(invertedHangingObstacle.y === C.CEILING_Y + C.PLAYER_H - 2,
  "all inverted obstacle profiles must share the RTL ceiling anchor");

check(JSON.stringify(C.TERRAIN_WIDTHS) === JSON.stringify([64, 64, 48, 64]) &&
  C.PLATFORM_LOW_Y === 176 && C.PLATFORM_HIGH_Y === 144,
  "Browser terrain geometry must match the shared RTL contract");

const terrainCoordinateGame = quietGame(0x3302);
terrainCoordinateGame.terrainGap = 0;
M.step(terrainCoordinateGame, {});
const terrainSpawnRight = C.W - 1 +
  C.TERRAIN_WIDTHS[C.TERRAIN_PLATFORM_LOW];
check(terrainCoordinateGame.terrainActive &&
  terrainCoordinateGame.terrainType === C.TERRAIN_PLATFORM_LOW &&
  terrainCoordinateGame.terrainX === terrainSpawnRight &&
  M.terrainRect(terrainCoordinateGame).x === C.W - 1,
  "terrainX must store the RTL right edge and spawn at 319 + width");
M.step(terrainCoordinateGame, {});
check(terrainCoordinateGame.terrainX === terrainSpawnRight - 2,
  "low-risk terrain right edge must move left by two");
terrainCoordinateGame.risk = 96;
M.step(terrainCoordinateGame, {});
check(terrainCoordinateGame.terrainX === terrainSpawnRight - 5,
  "high-risk terrain right edge must move left by three");
terrainCoordinateGame.terrainX = 40;
check(M.terrainRect(terrainCoordinateGame).x ===
  40 - C.TERRAIN_WIDTHS[C.TERRAIN_PLATFORM_LOW],
  "derived terrain left edge must remain negative while leaving the screen");
terrainCoordinateGame.terrainX = 3;
M.step(terrainCoordinateGame, {});
check(!terrainCoordinateGame.terrainActive &&
  terrainCoordinateGame.terrainX === 0,
  "terrain must retire when its right edge reaches the current world speed");

const burstGame = quietGame(0x4401);
burstGame.spawnCounter = 0;
const burstSpawnFrames = [];
for (let frameIndex = 0; frameIndex < 8; frameIndex += 1) {
  const beforeCount = burstGame.slots.filter(slot => slot.valid).length;
  M.step(burstGame, {});
  const afterCount = burstGame.slots.filter(slot => slot.valid).length;
  if (afterCount > beforeCount) burstSpawnFrames.push(frameIndex);
}
const firstRain = burstGame.slots.filter(slot => slot.valid);
check(firstRain.length >= C.RAIN_BURST_MIN &&
  firstRain.length <= C.RAIN_BURST_MAX &&
  firstRain.every(slot => slot.source === "rain") &&
  new Set(firstRain.map(slot => `${slot.x}:${slot.y}`)).size === firstRain.length,
  "rain burst must use distinct readable diagonal positions");
check(burstSpawnFrames.every((frameIndex, index) =>
  index === 0 || frameIndex - burstSpawnFrames[index - 1] === C.RAIN_DROP_GAP),
  "drops inside one rain burst must arrive exactly two frames apart");
for (let i = 0; i < 20; i += 1) M.spawnRainBurst(burstGame);
check(burstGame.slots.filter(slot => slot.valid).length === C.SLOT_COUNT,
  "rain pool must saturate at the fixed RTL-sized slot count");

const densityGame = quietGame(0x4404);
densityGame.spawnCounter = C.INITIAL_SPAWN;
densityGame.groundSpawnCounter = 24;
frames(densityGame, C.INITIAL_SPAWN);
check(densityGame.slots.every(slot => !slot.valid),
  "rain must respect the six-frame initial spawn countdown");
M.step(densityGame, {});
const firstWeatherSlot = densityGame.slots.find(slot => slot.valid);
check(firstWeatherSlot && firstWeatherSlot.source === "rain",
  "initial countdown must open a real rain burst");
const firstWeatherY = firstWeatherSlot.y;
M.step(densityGame, {});
check(firstWeatherSlot.y === firstWeatherY + 2,
  "ordinary rain must fall exactly two logical pixels per frame");
let maxLineDescriptors = 0;
let sawGroundedItem = false;
for (let weatherFrame = 0; weatherFrame < 900; weatherFrame += 1) {
  M.step(densityGame, {});
  const groundedCount = densityGame.slots.filter(
    slot => slot.valid && slot.source === "ground"
  ).length;
  sawGroundedItem ||= groundedCount === 1;
  check(groundedCount <= 1,
    "shared pool must never contain two grounded items");
  for (let logicalY = C.HUD_H; logicalY < C.H; logicalY += 1) {
    const rowCount = densityGame.slots.filter(slot =>
      slot.valid && logicalY + 4 >= slot.y && logicalY < slot.y + 12
    ).length;
    maxLineDescriptors = Math.max(maxLineDescriptors, rowCount);
  }
}
check(maxLineDescriptors <= 3,
  "spawn lanes must fit the renderer's three item descriptors per scanline");
check(sawGroundedItem,
  "dense weather run must still schedule a road-level collectible");

const roadPoolGame = quietGame(0x4402);
for (let i = 0; i < 20; i += 1) M.spawnGroundItem(roadPoolGame);
const groundedItems = roadPoolGame.slots.filter(
  slot => slot.valid && slot.source === "ground"
);
check(groundedItems.length === 1 &&
  groundedItems[0].y === C.GROUND_ITEM_Y &&
  [C.ITEM_COIN, C.ITEM_GOLD, C.ITEM_PLUS].includes(groundedItems[0].type),
  "shared eight-slot pool must allow at most one road coin/gold/plus");

const roadPickupGame = quietGame(0x4403);
const roadCoin = roadPickupGame.slots[0];
roadCoin.valid = true;
roadCoin.source = "ground";
roadCoin.type = C.ITEM_COIN;
roadCoin.x = roadPickupGame.playerX + 2;
roadCoin.y = C.GROUND_ITEM_Y;
M.step(roadPickupGame, {});
check(!roadCoin.valid && roadPickupGame.unbanked === 1,
  "a road-level coin must move with the course and be collectible");

const roadSpeedGame = quietGame(0x4405);
const fastRoadCoin = roadSpeedGame.slots[0];
fastRoadCoin.valid = true;
fastRoadCoin.source = "ground";
fastRoadCoin.type = C.ITEM_COIN;
fastRoadCoin.x = 250;
fastRoadCoin.y = C.GROUND_ITEM_Y;
roadSpeedGame.risk = 96;
M.step(roadSpeedGame, {});
check(fastRoadCoin.x === 247,
  "high-risk road item must share the RTL three-pixel world speed");

const platformGame = quietGame(0x5501);
platformGame.terrainActive = true;
platformGame.terrainType = C.TERRAIN_PLATFORM_LOW;
platformGame.terrainX = terrainRight(36, platformGame.terrainType);
platformGame.playerX = 62;
platformGame.playerYQ4 = (C.PLATFORM_LOW_Y - C.PLAYER_H - 24) << 4;
platformGame.playerVYQ4 = 0;
platformGame.onSurface = false;
platformGame.surfaceKind = "none";
platformGame.jumpStage = 1;
let platformGuard = 0;
while (platformGame.surfaceKind !== "platform" && platformGuard < 30) {
  M.step(platformGame, {});
  platformGuard += 1;
}
check(platformGame.onSurface && platformGame.surfaceKind === "platform" &&
  platformGame.playerYQ4 ===
    ((C.PLATFORM_LOW_Y - C.PLAYER_H) << 4),
  "descending squirrel must land on the scrolling platform top");
const platformWalkX = platformGame.playerX;
M.step(platformGame, { right: true });
check(platformGame.playerX === platformWalkX + C.MOVE_SPEED &&
  platformGame.surfaceKind === "platform",
  "left/right movement must remain active while standing on a platform");

const lowReachGame = quietGame(0x5504);
lowReachGame.terrainActive = true;
lowReachGame.terrainType = C.TERRAIN_PLATFORM_LOW;
lowReachGame.terrainX = terrainRight(40, lowReachGame.terrainType);
let lowReachGuard = 0;
while (lowReachGame.surfaceKind !== "platform" && lowReachGuard < 80) {
  M.step(lowReachGame, { left: true, jump: true });
  lowReachGuard += 1;
}
check(lowReachGame.surfaceKind === "platform" &&
  lowReachGame.playerYQ4 === ((C.PLATFORM_LOW_Y - C.PLAYER_H) << 4),
  "held first jump must be able to reach the low platform");

const highReachGame = quietGame(0x5505);
highReachGame.terrainActive = true;
highReachGame.terrainType = C.TERRAIN_PLATFORM_HIGH;
highReachGame.terrainX = terrainRight(60, highReachGame.terrainType);
let highReachGuard = 0;
while (highReachGame.surfaceKind !== "platform" && highReachGuard < 90) {
  const jump = highReachGuard < 6 || highReachGuard >= 7;
  M.step(highReachGame, { left: true, jump });
  highReachGuard += 1;
}
check(highReachGame.surfaceKind === "platform" &&
  highReachGame.playerYQ4 === ((C.PLATFORM_HIGH_Y - C.PLAYER_H) << 4),
  "release/re-press double jump must be able to reach the high platform");

const coyoteGame = quietGame(0x5506);
coyoteGame.terrainActive = true;
coyoteGame.terrainType = C.TERRAIN_PLATFORM_LOW;
coyoteGame.terrainX = coyoteGame.playerX + 4;
coyoteGame.playerYQ4 = (C.PLATFORM_LOW_Y - C.PLAYER_H) << 4;
coyoteGame.playerVYQ4 = 0;
coyoteGame.onSurface = true;
coyoteGame.surfaceKind = "platform";
coyoteGame.jumpStage = 0;
M.step(coyoteGame, { jump: true });
check(!coyoteGame.onSurface && coyoteGame.jumpStage === 2 &&
  coyoteGame.playerVYQ4 === C.JUMP_V_Q4 + C.GRAVITY_Q4,
  "ledge-exit frame must grant one captured coyote/double-jump rescue");

const gapGame = quietGame(0x5502);
gapGame.terrainActive = true;
gapGame.terrainType = C.TERRAIN_GAP_NARROW;
gapGame.terrainX = terrainRight(
  gapGame.playerX + 8, gapGame.terrainType
);
gapGame.hp = C.HP_MAX;
gapGame.unbanked = 12;
let gapGuard = 0;
while (gapGame.fallCount === 0 && gapGuard < 50) {
  M.step(gapGame, {});
  gapGuard += 1;
}
check(gapGame.fallCount === 1 && gapGame.hp === C.HP_MAX - 1,
  "entering a real chasm must fall below the floor and cost one HP");
check(gapGame.onSurface && gapGame.surfaceKind === "ground" &&
  gapGame.playerYQ4 === C.GROUND_Q4 && !gapGame.terrainActive,
  "chasm damage must respawn the squirrel on a safe ground surface");

const groundFallsGame = quietGame(0x5507);
groundFallsGame.playerX = C.PLAYER_MIN_X;
groundFallsGame.terrainActive = true;
groundFallsGame.terrainType = C.TERRAIN_GAP_WIDE;
groundFallsGame.terrainX = terrainRight(100, groundFallsGame.terrainType);
const unsupportedRoadItem = groundFallsGame.slots[0];
unsupportedRoadItem.valid = true;
unsupportedRoadItem.source = "ground";
unsupportedRoadItem.type = C.ITEM_COIN;
unsupportedRoadItem.x = 110;
unsupportedRoadItem.y = C.GROUND_ITEM_Y;
M.step(groundFallsGame, {});
check(unsupportedRoadItem.valid && unsupportedRoadItem.source === "rain" &&
  unsupportedRoadItem.y === C.GROUND_ITEM_Y + 2,
  "road item over a chasm must lose grounded support and start falling");

const ghostPitGame = quietGame(0x5508);
ghostPitGame.ghostTimer = 100;
ghostPitGame.terrainActive = true;
ghostPitGame.terrainType = C.TERRAIN_GAP_WIDE;
ghostPitGame.terrainX = terrainRight(
  ghostPitGame.playerX + 8, ghostPitGame.terrainType
);
let ghostPitGuard = 0;
while (ghostPitGame.fallCount === 0 && ghostPitGuard < 50) {
  M.step(ghostPitGame, {});
  ghostPitGuard += 1;
}
check(ghostPitGame.hp === C.HP_MAX - 1,
  "ghost may cross obstacles but must not make a chasm harmless");

const shieldPitGame = quietGame(0x5509);
shieldPitGame.shield = true;
shieldPitGame.terrainActive = true;
shieldPitGame.terrainType = C.TERRAIN_GAP_WIDE;
shieldPitGame.terrainX = terrainRight(
  shieldPitGame.playerX + 8, shieldPitGame.terrainType
);
let shieldPitGuard = 0;
while (shieldPitGame.fallCount === 0 && shieldPitGuard < 50) {
  M.step(shieldPitGame, {});
  shieldPitGuard += 1;
}
check(shieldPitGame.hp === C.HP_MAX && !shieldPitGame.shield &&
  shieldPitGame.onSurface,
  "shield must absorb pit HP loss but still respawn on safe ground");

const invPitGame = quietGame(0x5510);
invPitGame.invTimer = 100;
invPitGame.terrainActive = true;
invPitGame.terrainType = C.TERRAIN_GAP_WIDE;
invPitGame.terrainX = terrainRight(
  invPitGame.playerX + 8, invPitGame.terrainType
);
let invPitGuard = 0;
while (invPitGame.fallCount === 0 && invPitGuard < 50) {
  M.step(invPitGame, {});
  invPitGuard += 1;
}
check(invPitGame.hp === C.HP_MAX && invPitGame.onSurface,
  "invulnerability must prevent pit HP loss without leaving the player below ground");

const terrainCycleGame = quietGame(0x5503);
const terrainKinds = [];
for (let expected = 0; expected < 4; expected += 1) {
  terrainCycleGame.terrainGap = 0;
  M.step(terrainCycleGame, {});
  terrainKinds.push(terrainCycleGame.terrainType);
  terrainCycleGame.terrainX = 1;
  M.step(terrainCycleGame, {});
}
check(JSON.stringify(terrainKinds) === JSON.stringify([
  C.TERRAIN_PLATFORM_LOW,
  C.TERRAIN_PLATFORM_HIGH,
  C.TERRAIN_GAP_NARROW,
  C.TERRAIN_GAP_WIDE
]), "terrain scheduler must cycle low, high, narrow gap, wide gap");

const arbitrationGame = quietGame(0x5511);
arbitrationGame.terrainGap = 0;
arbitrationGame.obstacleGap = 0;
M.step(arbitrationGame, {});
check(arbitrationGame.terrainActive && !arbitrationGame.obstacleActive &&
  arbitrationGame.obstacleGap === C.WORLD_RETRY_GAP,
  "same-frame scheduler tie must give terrain priority and delay obstacle");
const blockedTerrainGame = quietGame(0x5512);
blockedTerrainGame.terrainGap = 0;
blockedTerrainGame.obstacleActive = true;
blockedTerrainGame.obstacleX = 260;
M.step(blockedTerrainGame, {});
check(!blockedTerrainGame.terrainActive &&
  blockedTerrainGame.terrainGap === C.WORLD_RETRY_GAP,
  "active obstacle must delay a new terrain feature by twelve frames");

game.unbanked = 20;
game.invTimer = 0;
const hpBeforeHit = game.hp;
check(M.damagePlayer(game) === "damage", "unprotected collision must damage");
check(game.hp === hpBeforeHit - 1 && game.unbanked === 10 &&
  game.scatterRemaining === 3, "damage must lose half unsafe score and queue scatter");
M.spawnScatter(game);
check(game.slots.some(slot => slot.valid && slot.scattered),
  "scattered coin must remain in a gameplay slot");

game.mode = C.STATE_PLAY;
game.previousInput = M.blankInput();
tap(game, "menu");
check(game.mode === C.STATE_PAUSE, "menu must pause");
const frozen = game.timeFrames;
frames(game, 30);
check(game.timeFrames === frozen, "pause must freeze gameplay timers");
tap(game, "jump");
check(game.mode === C.STATE_PLAY, "BTN3 action must resume");

const adapter = M.createThreeButtonAdapter();
let semantic;
for (let i = 0; i < 3; i += 1) {
  semantic = M.stepThreeButtonAdapter(adapter, { btn1: true, btn2: true });
}
check(!semantic.bank && !semantic.menu && !semantic.left && !semantic.right,
  "active chord must suppress directions");
semantic = M.stepThreeButtonAdapter(adapter, {});
check(semantic.bank && !semantic.menu, "three-frame chord must bank on release");
M.stepThreeButtonAdapter(adapter, {});
for (let i = 0; i < 45; i += 1) {
  semantic = M.stepThreeButtonAdapter(adapter, { btn1: true, btn2: true });
}
check(semantic.menu && !semantic.bank, "45-frame chord must pause once");
semantic = M.stepThreeButtonAdapter(adapter, { btn1: true, btn2: true });
check(!semantic.menu, "held long chord must not retrigger");

const gameA = M.createGame(0xbeef);
const gameB = M.createGame(0xbeef);
M.startGame(gameA);
M.startGame(gameB);
frames(gameA, 400);
frames(gameB, 400);
check(JSON.stringify(gameA.slots) === JSON.stringify(gameB.slots) &&
  gameA.terrainType === gameB.terrainType &&
  gameA.terrainNextType === gameB.terrainNextType &&
  gameA.terrainX === gameB.terrainX &&
  gameA.lfsr === gameB.lfsr, "fixed seed must be deterministic");

const root = path.resolve(__dirname, "..");
const html = fs.readFileSync(path.join(root, "sim/index.html"), "utf8");
const css = fs.readFileSync(path.join(root, "sim/style.css"), "utf8");
const gameSource = fs.readFileSync(path.join(root, "sim/game.js"), "utf8");
check((html.match(/data-control=/g) || []).length === 3,
  "browser must expose exactly three board buttons");
check(html.includes("model.js") && html.includes("game.js"),
  "browser must load model before renderer");
check(css.includes("image-rendering: pixelated"), "pixel scaling missing");
check(gameSource.includes("canvas.dataset.gameState"), "state probe missing");
const titleAsset = "title-key-art-v2-realistic.png";
const titleAssetPath = path.join(root, "sim/assets", titleAsset);
check(gameSource.includes(titleAsset) &&
  fs.existsSync(titleAssetPath) &&
  fs.statSync(titleAssetPath).size > 100000,
  "generated realistic title art missing");
check(gameSource.includes("const pending = new Set()") &&
  gameSource.includes("for (const control of pending)"),
  "short browser button taps must latch until a model frame");
check(gameSource.includes("stepThreeButtonAdapter"),
  "browser must pass physical controls through the three-button adapter");

console.log("BIT NUT RUSH browser smoke PASS: dense rain, road pickups, high/low hazards, platform landing, chasm respawn, double jump, skills, deterministic seed");
