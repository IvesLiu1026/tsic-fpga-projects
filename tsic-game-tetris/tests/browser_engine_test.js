"use strict";

const assert = require("node:assert/strict");
const {
  Engine,
  STATE,
  TYPES,
  makeBoard,
  shapeCells,
  LOCK_DELAY_FRAMES,
} = require("../sim/tetris-engine.js");

function pass(message) {
  process.stdout.write(`PASS: ${message}\n`);
}

function pulse(engine, button) {
  engine.setButton(button, true);
  engine.tick();
  engine.setButton(button, false);
  engine.tick();
}

{
  const engine = new Engine({ random: () => 0.25 });
  assert.equal(engine.state, STATE.ATTRACT);
  assert.equal(engine.level, 0);
  assert.equal(engine.mode, "marathon");
  assert.deepEqual([engine.dasSetting, engine.arrSetting, engine.sdfSetting], [2, 2, 3]);
  pass("browser mirror powers up with FPGA attract defaults");

  for (let count = 0; count < 100; count += 1) {
    assert.equal(new Set(engine.shuffledBag()).size, 7);
  }
  pass("browser mirror produces fair seven-piece bags");

  pulse(engine, 2);
  assert.equal(engine.state, STATE.PLAY);
  assert.equal(engine.current.x, 3);
  assert.equal(engine.current.y, 0);
  assert.equal(engine.level, 0);
  pass("BTN2 starts at the FPGA spawn coordinate and zero-based level");

  const outgoing = engine.current.type;
  pulse(engine, 1);
  assert.equal(engine.hold, outgoing);
  assert.equal(engine.holdUsed, true);
  const afterFirstHold = engine.current.type;
  pulse(engine, 1);
  assert.equal(engine.current.type, afterFirstHold);
  pass("BTN1 Hold is limited to once per active piece");
}

{
  const engine = new Engine({ random: () => 0.4 });
  engine.startGame();
  engine.debugLoad({
    current: { type: "T", rot: 1, x: -1, y: 4 },
    state: STATE.PLAY,
  });
  assert.equal(engine.rotateClockwise(), true);
  assert.equal(engine.current.rot, 2);
  assert.equal(engine.current.x, 0);
  pass("clockwise rotation follows the RTL 0,-1,+1,-2,+2,up kick order");
}

{
  const engine = new Engine({ random: () => 0.1 });
  engine.startGame();
  engine.debugLoad({
    current: { type: "I", rot: 0, x: 3, y: 18 },
    state: STATE.PLAY,
  });
  assert.equal(engine.dropOne(false), false);
  assert.equal(engine.grounded, true);
  for (let frame = 1; frame < LOCK_DELAY_FRAMES; frame += 1) engine.tick();
  assert.equal(engine.state, STATE.PLAY);
  engine.tick();
  assert.equal(engine.state, STATE.PLAY);
  assert.equal(engine.board[19].slice(3, 7).every(Boolean), true);
  pass("grounded piece waits 30 frames before locking and spawning");
}

{
  const engine = new Engine({ random: () => 0.7 });
  engine.startGame();
  const board = makeBoard();
  board[19].fill(true);
  for (let x = 3; x <= 6; x += 1) board[19][x] = false;
  engine.debugLoad({
    board,
    current: { type: "I", rot: 0, x: 3, y: 18 },
    state: STATE.PLAY,
  });
  engine.lockPiece();
  assert.equal(engine.state, STATE.CLEAR);
  assert.equal(engine.score, 100);
  assert.equal(engine.lines, 1);
  assert.equal(engine.level, 0);
  assert.equal(engine.clearFramesRemaining, 20);
  for (let frame = 0; frame < 20; frame += 1) engine.tick();
  assert.equal(engine.state, STATE.PLAY);
  assert.equal(engine.board[19].some(Boolean), false);
  pass("single-line scoring, 20-frame flash and compaction match RTL");
}

{
  const engine = new Engine({ random: () => 0.2 });
  engine.startGame();
  engine.setButton(1, true);
  engine.setButton(4, true);
  for (let frame = 0; frame < 30; frame += 1) engine.tick();
  assert.equal(engine.state, STATE.PAUSE);
  engine.releaseButtons();
  engine.tick();
  engine.setButton(1, true);
  engine.setButton(4, true);
  for (let frame = 0; frame < 30; frame += 1) engine.tick();
  assert.equal(engine.state, STATE.PLAY);
  pass("BTN1+BTN4 30-frame chord pauses and resumes");
}

{
  const engine = new Engine({ random: () => 0.3 });
  engine.setButton(1, true);
  engine.setButton(3, true);
  engine.tick();
  assert.equal(engine.dasSetting, 3);
  engine.tick();
  assert.equal(engine.dasSetting, 3);
  engine.releaseButtons();
  engine.tick();
  engine.setButton(5, true);
  engine.tick();
  assert.equal(engine.mode, "blitz");
  pass("attract-only handling chord and BTN5 BLITZ selection match mapper");
}

{
  const engine = new Engine({ random: () => 0.6 });
  engine.startGame();
  engine.debugLoad({
    current: { type: "I", rot: 1, x: 3, y: -2 },
    state: STATE.PLAY,
  });
  assert.ok(shapeCells(engine.current.type, engine.current.rot, engine.current.x, engine.current.y)
    .some(([, y]) => y < 0));
  engine.lockPiece();
  assert.equal(engine.state, STATE.GAMEOVER);
  engine.score = 321;
  engine.updateHighScore();
  pulse(engine, 2);
  assert.equal(engine.highScore, 321);
  assert.equal(engine.score, 0);
  pass("above-top lock ends the game and soft restart preserves high score");
}

assert.deepEqual(TYPES, ["I", "J", "L", "O", "S", "T", "Z"]);
process.stdout.write("ALL BROWSER FPGA-MIRROR TESTS PASSED\n");
