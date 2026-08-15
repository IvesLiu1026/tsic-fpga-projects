"use strict";

const assert = require("node:assert/strict");
const fs = require("node:fs");
const path = require("node:path");

const root = path.resolve(__dirname, "..");
const html = fs.readFileSync(path.join(root, "sim/index.html"), "utf8");
const css = fs.readFileSync(path.join(root, "sim/style.css"), "utf8");
const gameSource = fs.readFileSync(path.join(root, "sim/game.js"), "utf8");
const game = require(path.join(root, "sim/game.js"));

const {
  WIDTH,
  HEIGHT,
  GROUND_Y,
  PLAYER_BOTTOM,
  MATCH_SECONDS,
  SKILL_COOLDOWN,
  CHARGE_MAX,
  ROULETTE_FPS,
  ROULETTE_SPIN_FRAMES,
  ROULETTE_STEP_FRAMES,
  EASTER_EGG,
  CHARACTERS,
  ROULETTE_SKILLS,
  QUESTIONS,
  GOOD_EFFECTS,
  BAD_EFFECTS,
  ITEM_TYPES,
  createEngine
} = game;

function tap(engine, command) {
  engine.command(command, true);
  engine.command(command, false);
}

assert.equal(MATCH_SECONDS, 60, "match must last 60 active seconds");
assert.equal(EASTER_EGG, "IC創造未來", "the hidden phrase changed");
assert.deepEqual(
  CHARACTERS.map(character => [character.name, character.position, character.icRole]),
  [
    ["蔡博丞", "守門員", "封裝測試廠（封測）"],
    ["黃彥叡", "後衛", "設備／材料供應商"],
    ["黃瑋瑄", "中場", "晶圓代工廠"],
    ["張韶軒", "前鋒", "IC 設計公司（Fabless）"],
    ["吳育樟", "隊長／教練", "系統整合／品牌商"]
  ],
  "all five team members need the planned football and IC identities"
);
assert.equal(new Set(CHARACTERS.map(character => character.id)).size, 5,
  "each selectable character needs its own sprite identity");
assert.ok(CHARACTERS.every(character => character.idle.endsWith("-idle.png") && character.kick.endsWith("-kick.png")),
  "every character needs idle and kick art");
assert.deepEqual(
  CHARACTERS.map(character => [character.skill.id, character.skill.name]),
  [
    ["quality-guard", "品質把關"],
    ["supply-support", "設備補給"],
    ["yield-boost", "良率提升"],
    ["innovation-burst", "創新突破"],
    ["system-integration", "系統整合"]
  ],
  "all five industry roles need one distinct implemented skill"
);
assert.equal(SKILL_COOLDOWN, 15, "every role skill uses the documented cooldown");
assert.equal(CHARGE_MAX, 5, "five energy pickups must trigger the automatic roulette");
assert.equal(ROULETTE_FPS, 60);
assert.equal(ROULETTE_SPIN_FRAMES, 48, "the roulette must visibly spin for 48 frames");
assert.equal(ROULETTE_STEP_FRAMES, 4, "the displayed roulette candidate must change every four frames");
assert.deepEqual(
  ROULETTE_SKILLS.map(skill => [skill.id, skill.duration]),
  [
    ["magnet", 15],
    ["double-score", 8],
    ["speed-boost", 12],
    ["guard", 12],
    ["shield", 6],
    ["star-rain", 6],
    ["gambler", 10],
    ["portal", 10],
    ["slow-fall", 8],
    ["trampoline", 10],
    ["lightning", 0]
  ],
  "all eleven planned roulette skills and FPGA durations are required"
);
assert.equal(ITEM_TYPES.charge.label, "能量", "energy must be a neutral collectable item");
assert.equal(QUESTIONS.length, 5, "all five IC industry definitions are required");
assert.ok(QUESTIONS.every(question => question.definition && question.correct && question.distractor && question.correct !== question.distractor),
  "quiz definitions need one correct and one different wrong answer");
assert.deepEqual(GOOD_EFFECTS.map(effect => effect.id),
  ["sideline-pass", "var-slow", "goalpost", "var-overturn"],
  "correct answers must cycle through the four planned good effects");
assert.deepEqual(GOOD_EFFECTS.map(effect => effect.name),
  ["邊線長傳", "VAR慢動作", "門框效應", "VAR翻盤"],
  "good effects must use the proposal's final football names");
assert.deepEqual(BAD_EFFECTS.map(effect => effect.id), ["flood", "red-card"],
  "wrong answers must alternate flood and red card");
assert.deepEqual(BAD_EFFECTS.map(effect => effect.name), ["球場積水（延賽危機）", "紅牌"],
  "bad effects must use the proposal's final football names");

const pk = createEngine({ seed: 7, autoSpawn: false });
assert.equal(pk.state.mode, "select", "game should open on character select");
pk.command("kick", true);
pk.command("kick", false);
assert.equal(pk.state.mode, "select", "KICK cannot replace ACTION on character select");
pk.command("left", true);
pk.command("left", false);
assert.equal(pk.state.selectedIndex, 4, "character selection should wrap across all five players");
pk.command("action", true);
pk.command("action", false);
assert.equal(pk.state.mode, "play", "action must start the selected character's match");
assert.equal(pk.state.timeLeft, 60);

pk.state.score = 9;
const thresholdChip = pk.spawnObject("chip-1", { x: pk.state.playerX, y: 420, vy: 0 });
pk.collectObject(thresholdChip.id);
assert.equal(pk.state.score, 10);
assert.equal(pk.state.mode, "pk", "crossing 10 points must enter PK");
assert.equal(pk.state.objects.length, 0, "PK must clear every falling object");
assert.equal(pk.state.nextPkScore, 20, "the next PK threshold must advance by ten");
assert.equal(pk.state.pkCorrectSide, "left", "the first deterministic answer side is left");
assert.equal(pk.getPkOptions().left, QUESTIONS[0].correct);
pk.command("action", true);
pk.command("action", false);
assert.equal(pk.state.pkPhase, "choose", "PK answers must be confirmed only by KICK");

const frozen = {
  time: pk.state.timeLeft,
  score: pk.state.score,
  spawn: pk.state.spawnClock
};
pk.update(2);
assert.equal(pk.state.timeLeft, frozen.time, "time must pause while choosing a PK answer");
assert.equal(pk.state.score, frozen.score, "score must pause during PK");
assert.equal(pk.state.spawnClock, frozen.spawn, "generation clocks must pause during PK");

pk.command("left", true);
pk.command("left", false);
pk.command("kick", true);
pk.command("kick", false);
assert.equal(pk.state.pkPhase, "kick", "kick confirmation needs an animation phase");
pk.update(0.35);
assert.ok(pk.state.kickProgress > 0 && pk.state.kickProgress < 1,
  "the football must visibly travel before resolving");
assert.equal(pk.state.timeLeft, frozen.time, "kick animation must also pause match time");
pk.update(0.5);
assert.equal(pk.state.pkResult, "correct");
assert.equal(pk.state.lastEffect.id, "sideline-pass", "first correct answer starts the good-effect cycle");
assert.equal(pk.state.rewardSpinPending, true, "a correct PK must queue one free roulette spin");
pk.update(1.5);
assert.equal(pk.state.mode, "play", "play must resume after the PK result reveal");

pk.state.score = 20;
assert.equal(pk.evaluatePkThreshold(), true);
assert.equal(pk.state.quizIndex, 1, "questions must rotate through the five definitions");
assert.equal(pk.state.pkCorrectSide, "right", "correct answers must swap left/right on the next PK");
assert.equal(pk.getPkOptions().right, QUESTIONS[1].correct);

const good = createEngine({ seed: 11, autoSpawn: false });
good.startMatch();
good.state.timeLeft = 98;
const timePickup = good.spawnObject("time", { x: 100, y: 100, vy: 0 });
good.collectObject(timePickup.id);
assert.equal(good.state.timeLeft, 99, "TIME pickup must add five seconds without exceeding 99");
assert.equal(good.applyGoodEffect().id, "sideline-pass");
assert.equal(good.state.portalTimer, 8, "sideline pass must last eight seconds");
good.state.playerX = 21;
good.command("left", true);
good.update(0.05);
good.command("left", false);
assert.ok(good.state.playerX > WIDTH - 60, "sideline pass must wrap only left-to-right");

assert.equal(good.applyGoodEffect().id, "var-slow");
assert.equal(good.state.varSlowTimer, 8, "VAR slow motion must last eight seconds");
const slowDrop = good.spawnObject("chip-1", { x: 100, y: 100, vy: 100 });
good.update(1);
assert.ok(slowDrop.y > 140 && slowDrop.y < 150,
  "VAR slow motion must reduce falling distance for every drop");

assert.equal(good.applyGoodEffect().id, "goalpost");
assert.equal(good.state.goalpostTimer, 8, "goalpost protection must last eight seconds");
const scoreBeforeSave = good.state.score;
const guarded = good.spawnObject("defect", { x: good.state.playerX, y: 420, vy: 0 });
const firstHit = good.collectObject(guarded.id);
assert.equal(firstHit.guarded, true, "goalpost effect must forgive the first bad collision");
assert.equal(good.state.score, scoreBeforeSave, "the first collision cannot deduct points");
assert.equal(guarded.bounced, true, "the saved item must bounce from the ground");
guarded.collisionCooldown = 0;
const secondHit = good.collectObject(guarded.id);
assert.equal(secondHit.points, -3, "the rebounded bad item must become effective again");

const badForClear = good.spawnObject("glitch", { x: 100, y: 100, vy: 0 });
const goodForClear = good.spawnObject("chip-3", { x: 200, y: 100, vy: 0 });
assert.equal(good.applyGoodEffect().id, "var-overturn");
assert.equal(good.state.objects.some(object => object.id === badForClear.id), false,
  "VAR overturn must clear bad objects");
assert.equal(good.state.objects.some(object => object.id === goodForClear.id), true,
  "VAR overturn must preserve good objects");

const hazards = createEngine({ seed: 19, autoSpawn: false });
hazards.startMatch();
assert.equal(hazards.applyBadEffect().id, "flood");
assert.equal(hazards.state.floodActive, true);
hazards.state.waterLevel = 50;
const levelBeforeSponge = hazards.state.waterLevel;
const sponge = hazards.spawnObject("sponge", { x: 100, y: 100, vy: 0 });
hazards.collectObject(sponge.id);
assert.ok(hazards.state.waterLevel < levelBeforeSponge, "sponges must lower flood water");
assert.equal(hazards.state.waterLevel, Math.max(0, levelBeforeSponge - 32),
  "sponges must lower exactly 32 water units");

const existing = hazards.spawnObject("chip-3", { x: 100, y: 100, vy: 0 });
assert.equal(hazards.applyBadEffect().id, "red-card");
assert.equal(hazards.state.redCardTimer, 6, "red-card mode must last six seconds");
assert.equal(hazards.state.floodActive, true, "red-card mode must not cancel persistent flooding");
assert.equal(existing.kind, "red-card", "red-card hazard converts every existing object");
const newlySpawned = hazards.spawnObject("letter", { glyph: "I", x: 200, y: 100, vy: 0 });
assert.equal(newlySpawned.kind, "red-card", "red-card hazard converts every new object too");
hazards.state.score = 15;
const scoreBeforeCard = hazards.state.score;
hazards.collectObject(existing.id);
assert.equal(hazards.state.score, scoreBeforeCard - 10, "each red card deducts ten points");
hazards.update(6.1);
assert.equal(hazards.state.redCardTimer, 0, "red-card mode must end after six seconds");
assert.equal(hazards.state.floodActive, true, "flooding must persist after red-card mode ends");

const scoring = createEngine({ autoSpawn: false });
scoring.startMatch();
const fivePointChip = scoring.spawnObject("chip-5", { x: 100, y: 100, vy: 0 });
scoring.collectObject(fivePointChip.id);
assert.equal(scoring.state.score, 5, "+5 chip must score five points");
const severePenalty = scoring.spawnObject("glitch", { x: 100, y: 100, vy: 0 });
scoring.collectObject(severePenalty.id);
assert.equal(scoring.state.score, 0, "score cannot fall below zero");

const keeper = createEngine({ selectedIndex: 0, autoSpawn: false });
keeper.startMatch();
tap(keeper, "action");
assert.equal(keeper.state.skillTimer, 8, "quality guard must arm for eight seconds");
assert.equal(keeper.state.skillCooldown, SKILL_COOLDOWN);
keeper.state.score = 12;
keeper.state.goalpostTimer = 8;
const guardedDefect = keeper.spawnObject("defect", { x: 100, y: 100, vy: 0 });
const qualityGuardResult = keeper.collectObject(guardedDefect.id);
assert.equal(qualityGuardResult.points, 0, "quality guard must cancel the next penalty");
assert.equal(keeper.state.score, 12);
assert.equal(keeper.state.skillTimer, 0, "quality guard is consumed after one bad object");
assert.equal(keeper.state.objects.includes(guardedDefect), false,
  "quality guard removes the defect before goalpost bounce handling");
assert.equal(keeper.activateSkill(), false, "a cooling skill cannot immediately retrigger");

const supply = createEngine({ selectedIndex: 1, autoSpawn: false });
supply.startMatch();
supply.state.timeLeft = 97;
supply.state.waterLevel = 40;
tap(supply, "action");
assert.equal(supply.state.timeLeft, 99, "equipment supply time bonus must cap at 99");
assert.equal(supply.state.waterLevel, 8, "equipment supply must drain exactly 32 water units");

const yieldBoost = createEngine({ selectedIndex: 2, seed: 23, autoSpawn: false });
yieldBoost.startMatch();
tap(yieldBoost, "action");
assert.equal(yieldBoost.state.skillTimer, 6, "yield boost must last six seconds");
const boostedKinds = Array.from({ length: 32 }, () => yieldBoost.spawnRandomObject().kind);
assert.equal(boostedKinds.some(kind => kind === "defect" || kind === "glitch"), false,
  "yield boost must remap every newly generated normal defect to +1");
yieldBoost.state.redCardTimer = 1;
assert.equal(yieldBoost.spawnRandomObject().kind, "red-card",
  "yield boost must not override an active red-card punishment");

const innovation = createEngine({ selectedIndex: 3, autoSpawn: false });
innovation.startMatch();
tap(innovation, "action");
assert.equal(innovation.state.skillTimer, 6, "innovation burst must last six seconds");
const innovationChip = innovation.spawnObject("chip-3", { x: 100, y: 100, vy: 0 });
assert.equal(innovation.collectObject(innovationChip.id).points, 6,
  "innovation burst must double positive chip points");
assert.equal(innovation.state.score, 6);

const captain = createEngine({ selectedIndex: 4, autoSpawn: false });
captain.startMatch();
captain.state.timeLeft = 60;
captain.state.waterLevel = 30;
const captainBad = captain.spawnObject("glitch", { x: 100, y: 100, vy: 0 });
const captainGood = captain.spawnObject("chip-5", { x: 200, y: 100, vy: 0 });
tap(captain, "action");
assert.equal(captain.state.timeLeft, 63, "system integration must add three seconds");
assert.equal(captain.state.waterLevel, 14, "system integration must drain sixteen water units");
assert.equal(captain.state.objects.includes(captainBad), false, "system integration clears bad objects");
assert.equal(captain.state.objects.includes(captainGood), true, "system integration preserves good objects");

const frozenSkill = createEngine({ selectedIndex: 0, autoSpawn: false });
frozenSkill.startMatch();
tap(frozenSkill, "action");
frozenSkill.beginPk();
const frozenSkillCooldown = frozenSkill.state.skillCooldown;
const frozenSkillTimer = frozenSkill.state.skillTimer;
frozenSkill.update(2);
assert.equal(frozenSkill.state.skillCooldown, frozenSkillCooldown, "PK must freeze skill cooldown");
assert.equal(frozenSkill.state.skillTimer, frozenSkillTimer, "PK must freeze active skill duration");

const energyRoulette = createEngine({
  rouletteSequence: ["magnet"],
  autoSpawn: false
});
energyRoulette.startMatch();
energyRoulette.state.nextPkScore = 999;
for (let index = 0; index < CHARGE_MAX; index += 1) {
  const charge = energyRoulette.spawnObject("charge", { x: 100, y: 100, vy: 0 });
  energyRoulette.collectObject(charge.id);
  assert.equal(energyRoulette.state.comboCount, 0, "energy must remain neutral to combo");
  if (index < CHARGE_MAX - 1) assert.equal(energyRoulette.state.rouletteOn, false);
}
assert.equal(energyRoulette.state.skillCharge, CHARGE_MAX,
  "charge stays full while the 48-frame selection is in progress");
assert.equal(energyRoulette.state.rouletteOn, true, "the fifth energy pickup starts roulette automatically");
const firstCandidate = energyRoulette.state.rouletteCandidate;
energyRoulette.update(ROULETTE_STEP_FRAMES / ROULETTE_FPS);
assert.notEqual(energyRoulette.state.rouletteCandidate, firstCandidate,
  "the visible candidate advances after four roulette frames");
energyRoulette.update((ROULETTE_SPIN_FRAMES - ROULETTE_STEP_FRAMES) / ROULETTE_FPS);
assert.equal(energyRoulette.state.rouletteOn, false);
assert.equal(energyRoulette.state.rouletteSkillId, "magnet");
assert.ok(energyRoulette.state.rouletteSkillTimer > 14.9,
  "the selected 15-second skill starts only after all 48 spin frames");
assert.equal(energyRoulette.state.skillCharge, 0, "a normal roulette consumes the five stored energy");

for (const skill of ROULETTE_SKILLS) {
  const lifecycle = createEngine({ autoSpawn: false });
  lifecycle.startMatch();
  lifecycle.state.nextPkScore = 999;
  const selected = lifecycle.activateRouletteSkill(skill.id);
  assert.equal(selected.id, skill.id, `${skill.id} must be directly selectable by roulette`);
  assert.equal(lifecycle.state.rouletteSkillId, skill.id);
  assert.equal(lifecycle.state.rouletteSkillTimer, skill.duration);
  if (skill.duration > 0) {
    lifecycle.update(skill.duration - 0.1);
    assert.ok(lifecycle.state.rouletteSkillTimer > 0, `${skill.id} ended too early`);
    lifecycle.update(0.2);
    assert.equal(lifecycle.state.rouletteSkillTimer, 0, `${skill.id} must expire at its documented duration`);
  } else {
    assert.equal(lifecycle.state.rouletteSkillTimer, 0, "lightning is an instant skill without a countdown");
  }
}

const queuedReward = createEngine({ rouletteSequence: ["guard"], autoSpawn: false });
queuedReward.startMatch();
queuedReward.activateRouletteSkill("magnet");
queuedReward.state.rewardSpinPending = true;
queuedReward.update(1);
assert.equal(queuedReward.state.rouletteOn, false, "a free spin must wait while another roulette skill is active");
assert.equal(queuedReward.state.rewardSpinPending, true);
queuedReward.update(14.1);
assert.equal(queuedReward.state.rouletteOn, true, "the queued PK reward starts after the active skill ends");
assert.equal(queuedReward.state.rewardSpinPending, false, "starting the free spin consumes the one queued reward");

const frozenRoulette = createEngine({ autoSpawn: false });
frozenRoulette.startMatch();
for (let index = 0; index < CHARGE_MAX; index += 1) {
  const charge = frozenRoulette.spawnObject("charge", { x: 100, y: 100, vy: 0 });
  frozenRoulette.collectObject(charge.id);
}
frozenRoulette.update(0.2);
const frozenSpinFrames = frozenRoulette.state.rouletteFramesRemaining;
frozenRoulette.beginPk();
frozenRoulette.update(2);
assert.equal(frozenRoulette.state.rouletteFramesRemaining, frozenSpinFrames,
  "PK must freeze the 48-frame roulette animation");
const frozenActiveRoulette = createEngine({ autoSpawn: false });
frozenActiveRoulette.startMatch();
frozenActiveRoulette.activateRouletteSkill("guard");
const frozenRouletteTimer = frozenActiveRoulette.state.rouletteSkillTimer;
frozenActiveRoulette.beginPk();
frozenActiveRoulette.update(2);
assert.equal(frozenActiveRoulette.state.rouletteSkillTimer, frozenRouletteTimer,
  "PK must also freeze the selected roulette skill duration");

const magnet = createEngine({ autoSpawn: false });
magnet.startMatch();
magnet.state.nextPkScore = 999;
magnet.activateRouletteSkill("magnet");
const distantChip = magnet.spawnObject("chip-1", {
  x: magnet.state.playerX + 60,
  y: 420,
  vy: 0
});
magnet.update(0.01);
assert.equal(magnet.state.objects.includes(distantChip), false,
  "magnet must collect a chip outside the normal horizontal reach");

const combinedDouble = createEngine({ selectedIndex: 3, autoSpawn: false });
combinedDouble.startMatch();
combinedDouble.state.nextPkScore = 999;
tap(combinedDouble, "action");
combinedDouble.activateRouletteSkill("double-score");
combinedDouble.state.comboBonus = 20;
const combinedChip = combinedDouble.spawnObject("chip-3", { x: 100, y: 100, vy: 0 });
assert.equal(combinedDouble.collectObject(combinedChip.id).points, 15,
  "role x2, roulette x2, then ceil(+20%) must award ceil(3×2×2×1.2)=15");

const doubledPenalty = createEngine({ autoSpawn: false });
doubledPenalty.startMatch();
doubledPenalty.state.score = 20;
doubledPenalty.state.comboCount = 4;
doubledPenalty.activateRouletteSkill("double-score");
const doubledDefect = doubledPenalty.spawnObject("defect", { x: 100, y: 100, vy: 0 });
assert.equal(doubledPenalty.collectObject(doubledDefect.id).points, -6,
  "double score must double negative risk as well as positive reward");
assert.equal(doubledPenalty.state.score, 14);
assert.equal(doubledPenalty.state.comboCount, 0);

const normalSpeed = createEngine({ autoSpawn: false });
normalSpeed.startMatch();
normalSpeed.command("right", true);
normalSpeed.update(0.1);
normalSpeed.command("right", false);
const normalDistance = normalSpeed.state.playerX - WIDTH / 2;
const boostedSpeed = createEngine({ autoSpawn: false });
boostedSpeed.startMatch();
boostedSpeed.activateRouletteSkill("speed-boost");
boostedSpeed.command("right", true);
boostedSpeed.update(0.1);
boostedSpeed.command("right", false);
assert.ok(Math.abs((boostedSpeed.state.playerX - WIDTH / 2) / normalDistance - 1.5) < 0.001,
  "speed boost must move the player exactly 50% faster");

const rouletteGuard = createEngine({ autoSpawn: false });
rouletteGuard.startMatch();
rouletteGuard.state.score = 20;
rouletteGuard.state.comboCount = 7;
rouletteGuard.state.comboProgress = 7;
rouletteGuard.state.comboBonus = 50;
rouletteGuard.activateRouletteSkill("guard");
const guardGlitch = rouletteGuard.spawnObject("glitch", { x: 100, y: 100, vy: 0 });
assert.equal(rouletteGuard.collectObject(guardGlitch.id).points, 0);
assert.equal(rouletteGuard.state.score, 20, "roulette guard prevents the deduction");
assert.equal(rouletteGuard.state.comboCount, 0, "guarded negative contact must still break combo");
assert.equal(rouletteGuard.state.comboBonus, 0);

const rouletteShield = createEngine({ autoSpawn: false });
rouletteShield.startMatch();
rouletteShield.state.nextPkScore = 999;
rouletteShield.state.comboCount = 6;
rouletteShield.state.comboProgress = 6;
rouletteShield.state.comboBonus = 50;
rouletteShield.activateRouletteSkill("shield");
const shieldDefect = rouletteShield.spawnObject("defect", { x: 100, y: 100, vy: 0 });
assert.equal(rouletteShield.collectObject(shieldDefect.id).points, 5,
  "shield converts −3 to ceil(3×1.5)=+5 using the existing combo bonus");
assert.equal(rouletteShield.state.score, 5);
assert.equal(rouletteShield.state.comboCount, 0, "shielded negative contact must still reset combo");
assert.equal(rouletteShield.state.comboBonus, 0);

const qualityFirst = createEngine({ selectedIndex: 0, autoSpawn: false });
qualityFirst.startMatch();
qualityFirst.state.score = 12;
qualityFirst.state.comboCount = 3;
qualityFirst.state.comboProgress = 3;
tap(qualityFirst, "action");
qualityFirst.activateRouletteSkill("shield");
const qualityFirstBad = qualityFirst.spawnObject("glitch", { x: 100, y: 100, vy: 0 });
assert.equal(qualityFirst.collectObject(qualityFirstBad.id).guarded, true,
  "the role quality guard must intercept before roulette shield or guard");
assert.equal(qualityFirst.state.score, 12);
assert.equal(qualityFirst.state.skillTimer, 0, "quality guard is consumed first");
assert.ok(qualityFirst.state.rouletteSkillTimer > 0, "the roulette shield remains active");
assert.equal(qualityFirst.state.comboCount, 3, "quality interception is not a roulette guard/shield contact");

const starRain = createEngine({ seed: 31 });
starRain.startMatch();
starRain.state.nextPkScore = 999;
starRain.state.spawnClock = 0;
starRain.activateRouletteSkill("star-rain");
starRain.update(0.5);
assert.ok(starRain.state.objects.length >= 4,
  "star rain must use the FPGA eight-frame spawn interval");

const gambler = createEngine({ gamblerSequence: [0, 1, 2, 3], autoSpawn: false });
gambler.startMatch();
gambler.activateRouletteSkill("gambler");
assert.deepEqual(
  Array.from({ length: 4 }, () => gambler.applyGambler("chip-1")),
  ["chip-3", "chip-5", "glitch", "glitch"],
  "gambler must map +1 to +3, +5, or −5 with the FPGA 1/4, 1/4, 1/2 buckets"
);

const yieldWithGambler = createEngine({
  selectedIndex: 2,
  seed: 41,
  autoSpawn: false,
  gamblerSequence: Array(96).fill(2)
});
yieldWithGambler.startMatch();
tap(yieldWithGambler, "action");
yieldWithGambler.activateRouletteSkill("gambler");
const coexistKinds = Array.from({ length: 96 }, () => yieldWithGambler.spawnRandomObject().kind);
assert.equal(coexistKinds.includes("defect"), false,
  "role yield boost must remap normally generated defects before Gambler");
assert.equal(coexistKinds.includes("glitch"), true,
  "role yield boost must not erase the roulette Gambler's deliberate -5 result");

const fullPortal = createEngine({ autoSpawn: false });
fullPortal.startMatch();
fullPortal.activateRouletteSkill("portal");
fullPortal.state.playerX = 21;
fullPortal.command("left", true);
fullPortal.update(0.05);
fullPortal.command("left", false);
assert.ok(fullPortal.state.playerX > WIDTH - 60, "roulette portal wraps left-to-right");
fullPortal.state.playerX = WIDTH - 21;
fullPortal.command("right", true);
fullPortal.update(0.05);
fullPortal.command("right", false);
assert.ok(fullPortal.state.playerX < 60, "roulette portal also wraps right-to-left");

const slowFall = createEngine({ autoSpawn: false });
slowFall.startMatch();
slowFall.state.varSlowTimer = 8;
slowFall.activateRouletteSkill("slow-fall");
const slowFallDrop = slowFall.spawnObject("chip-1", { x: 100, y: 100, vy: 100 });
slowFall.update(1);
assert.ok(slowFallDrop.y > 149 && slowFallDrop.y < 151,
  "roulette slow fall takes precedence and halves speed even while VAR slow is active");

const trampoline = createEngine({ autoSpawn: false });
trampoline.startMatch();
trampoline.state.comboCount = 4;
trampoline.state.comboProgress = 4;
trampoline.state.comboBonus = 20;
trampoline.activateRouletteSkill("trampoline");
const bouncingChip = trampoline.spawnObject("chip-1", { x: 100, y: 460, vy: 100 });
trampoline.update(0.05);
assert.equal(bouncingChip.trampolineBounced, true, "the first landing must bounce upward");
assert.ok(bouncingChip.vy < 0);
assert.equal(trampoline.state.comboCount, 4, "the first trampoline landing is not a miss");
bouncingChip.y = GROUND_Y - bouncingChip.radius;
bouncingChip.vy = 100;
trampoline.update(0.01);
assert.equal(trampoline.state.objects.includes(bouncingChip), false, "the second landing removes the object");
assert.equal(trampoline.state.comboCount, 0, "a positive second landing finally breaks combo");

const lightning = createEngine({
  selectedIndex: 3,
  comboBonusSequence: [50],
  autoSpawn: false
});
lightning.startMatch();
lightning.state.nextPkScore = 999;
tap(lightning, "action");
lightning.state.comboCount = 9;
lightning.state.comboProgress = 9;
lightning.state.comboBonus = 10;
lightning.spawnObject("chip-1", { x: 100, y: 100, vy: 0 });
lightning.spawnObject("chip-3", { x: 200, y: 100, vy: 0 });
lightning.spawnObject("glitch", { x: 300, y: 100, vy: 0 });
lightning.spawnObject("time", { x: 400, y: 100, vy: 0 });
lightning.activateRouletteSkill("lightning");
assert.equal(lightning.state.score, 10,
  "lightning must sequentially award ceil(1×2×1.1)=3 and ceil(3×2×1.1)=7 with its latched bonus");
assert.equal(lightning.state.comboCount, 11, "every lightning-collected positive increments combo");
assert.equal(lightning.state.comboBonus, 50, "a lightning milestone still rolls the next combo bonus");
assert.deepEqual(lightning.state.objects.map(object => object.kind), ["glitch", "time"],
  "lightning preserves negative and neutral objects");
assert.equal(lightning.state.rouletteSkillTimer, 0, "lightning remains instant");

const combo = createEngine({ comboBonusSequence: [10, 20, 50], autoSpawn: false });
combo.startMatch();
combo.state.nextPkScore = 999;
for (let index = 0; index < 10; index += 1) {
  const chip = combo.spawnObject("chip-1", { x: 100, y: 100, vy: 0 });
  assert.equal(combo.collectObject(chip.id).points, 1,
    "the tenth catch still uses the previous no-bonus state");
}
assert.equal(combo.state.comboCount, 10);
assert.equal(combo.state.comboProgress, 0);
assert.equal(combo.state.comboBonus, 10);
const eleventh = combo.spawnObject("chip-3", { x: 100, y: 100, vy: 0 });
assert.equal(combo.collectObject(eleventh.id).points, 4, "the new +10% bonus starts on catch eleven");
for (let index = 0; index < 9; index += 1) {
  const chip = combo.spawnObject("chip-1", { x: 100, y: 100, vy: 0 });
  combo.collectObject(chip.id);
}
assert.equal(combo.state.comboBonus, 20, "the twentieth positive replaces +10% with +20%");
for (let index = 0; index < 10; index += 1) {
  const chip = combo.spawnObject("chip-1", { x: 100, y: 100, vy: 0 });
  combo.collectObject(chip.id);
}
assert.equal(combo.state.comboBonus, 50, "the thirtieth positive replaces the bonus with +50%");
const afterFifty = combo.spawnObject("chip-3", { x: 100, y: 100, vy: 0 });
assert.equal(combo.collectObject(afterFifty.id).points, 5, "percentage scoring must always round upward");
const neutralComboSnapshot = [combo.state.comboCount, combo.state.comboProgress, combo.state.comboBonus];
for (const kind of ["time", "sponge", "charge", "letter"]) {
  const neutral = combo.spawnObject(kind, { glyph: "I", x: 100, y: 100, vy: 0 });
  combo.collectObject(neutral.id);
}
assert.deepEqual([combo.state.comboCount, combo.state.comboProgress, combo.state.comboBonus], neutralComboSnapshot,
  "TIME, sponge, energy, and letters must not change combo");
const missedPositive = combo.spawnObject("chip-1", { x: 100, y: GROUND_Y - 17, vy: 100 });
combo.update(0.01);
assert.equal(combo.state.objects.includes(missedPositive), false);
assert.deepEqual([combo.state.comboCount, combo.state.comboProgress, combo.state.comboBonus], [0, 0, 0],
  "a positive final miss clears combo, progress, and bonus");

const flooded = createEngine({ autoSpawn: false });
flooded.startMatch();
flooded.applyBadEffect();
flooded.state.waterLevel = HEIGHT - PLAYER_BOTTOM - 0.1;
flooded.update(0.1);
assert.equal(flooded.state.mode, "result", "water reaching the player must end the game");
assert.equal(flooded.state.resultReason, "球場積水淹到球員");

const egg = createEngine({ autoSpawn: false });
egg.startMatch();
for (const glyph of [...EASTER_EGG]) {
  const letter = egg.spawnObject("letter", { glyph, x: 100, y: 100, vy: 0 });
  egg.collectObject(letter.id);
}
assert.equal(egg.state.collectedLetters.join(""), EASTER_EGG,
  "collected Chinese/Latin glyphs must retain phrase order");
assert.equal(egg.state.eggComplete, true, "collecting IC創造未來 must reveal completion");

const timer = createEngine({ autoSpawn: false });
timer.startMatch();
timer.update(59.9);
assert.equal(timer.state.mode, "play");
timer.update(0.2);
assert.equal(timer.state.mode, "result", "the match must finish after 60 active seconds");
assert.equal(timer.state.resultReason, "60 秒完賽");
timer.command("action", true);
timer.command("action", false);
assert.equal(timer.state.mode, "play", "the full result screen must support replay");
timer.command("menu", true);
timer.command("menu", false);
assert.equal(timer.state.mode, "select", "BTN5/Escape behavior must return active matches to selection");
timer.startMatch();
timer.command("escape", true);
timer.command("escape", false);
assert.equal(timer.state.mode, "select", "Escape must always open the character menu");

assert.equal(html.match(/data-control=/g)?.length, 3, "the browser must mirror the right-side three-button controller");
for (const control of ["left", "right", "confirm"]) {
  assert.ok(html.includes(`data-control="${control}"`), `missing ${control} touch control`);
}
assert.ok(html.includes("短按確認／長按選單"), "the context button must document short and long press behavior");
assert.ok(html.includes("ENERGY ×5") && html.includes("每 10 COMBO 抽加成"),
  "the responsive control strip must explain automatic roulette and combo bonuses");
assert.ok(html.includes('canvas id="game" width="960" height="540"'), "the broadcast canvas must be 16:9");
assert.ok(css.includes("image-rendering: pixelated"), "pixel art needs nearest-neighbor scaling");
assert.ok(css.includes("@media (max-width: 760px)"), "the simulator must adapt to phones");
assert.ok(css.includes("@media (max-width: 1040px)"), "the expanded HUD legend must collapse before it overflows");
assert.ok(gameSource.includes('"assets/stadium.png"'), "the provided stadium must be used");
assert.ok(gameSource.includes("drawRouletteStatus") && gameSource.includes("drawComboStatus") && gameSource.includes("drawCharge"),
  "canvas HUD and energy pickup rendering must ship with the roulette engine");
assert.ok(gameSource.includes("ArrowLeft") && gameSource.includes("KeyA") && gameSource.includes("KeyD"));
assert.ok(gameSource.includes("Space") && gameSource.includes("Enter"), "keyboard confirm mapping is missing");
assert.ok(gameSource.includes("KeyJ") && gameSource.includes("KeyX"), "BTN4 kick confirmation mapping is missing");
assert.ok(gameSource.includes("Escape") && gameSource.includes("KeyR"), "menu/restart keyboard mappings are missing");
assert.ok(!/https?:\/\//.test(html + css + gameSource), "browser simulator must not depend on external services");

console.log("world IC cup simulator smoke OK: roles + 11 roulette skills, combo bonuses, PK queue, hazards, controls");
