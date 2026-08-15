(function (root, factory) {
  "use strict";
  const api = factory();
  if (typeof module === "object" && module.exports) module.exports = api;
  root.TsicTetrisEngine = api;
})(typeof globalThis !== "undefined" ? globalThis : this, function () {
  "use strict";

  const COLS = 10;
  const ROWS = 20;
  const TYPES = Object.freeze(["I", "J", "L", "O", "S", "T", "Z"]);
  const TYPE_INDEX = Object.freeze(Object.fromEntries(TYPES.map((type, index) => [type, index])));
  const STATE = Object.freeze({
    ATTRACT: "attract",
    PLAY: "play",
    CLEAR: "clear",
    PAUSE: "pause",
    GAMEOVER: "gameover",
  });

  // Exact 4x4 masks from src/game/tetris_core.v, bit (row * 4 + column).
  const MASKS = Object.freeze([
    Object.freeze([0x00f0, 0x4444, 0x0f00, 0x2222]),
    Object.freeze([0x0071, 0x0226, 0x0470, 0x0322]),
    Object.freeze([0x0074, 0x0622, 0x0170, 0x0223]),
    Object.freeze([0x0066, 0x0066, 0x0066, 0x0066]),
    Object.freeze([0x0036, 0x0462, 0x0360, 0x0231]),
    Object.freeze([0x0072, 0x0262, 0x0270, 0x0232]),
    Object.freeze([0x0063, 0x0264, 0x0630, 0x0132]),
  ]);

  const KICKS = Object.freeze([
    Object.freeze([0, 0]),
    Object.freeze([-1, 0]),
    Object.freeze([1, 0]),
    Object.freeze([-2, 0]),
    Object.freeze([2, 0]),
    Object.freeze([0, -1]),
  ]);
  const DAS_FRAMES = Object.freeze([6, 9, 12, 16]);
  const ARR_FRAMES = Object.freeze([1, 2, 4, 6]);
  const SDF_FRAMES = Object.freeze([8, 4, 2, 1]);
  const LOCK_DELAY_FRAMES = 30;
  const LOCK_RESET_LIMIT = 8;
  const CLEAR_FRAMES = 20;

  function makeBoard() {
    return Array.from({ length: ROWS }, () => Array(COLS).fill(false));
  }

  function pieceIndex(piece) {
    return typeof piece === "number" ? piece : TYPE_INDEX[piece];
  }

  function shapeCells(piece, rot, baseX = 0, baseY = 0) {
    const mask = MASKS[pieceIndex(piece)][rot & 3];
    const cells = [];
    for (let index = 0; index < 16; index += 1) {
      if ((mask >>> index) & 1) {
        cells.push([baseX + (index & 3), baseY + (index >>> 2)]);
      }
    }
    return cells;
  }

  class Engine {
    constructor(options = {}) {
      this.random = typeof options.random === "function" ? options.random : Math.random;
      this.buttons = [false, false, false, false, false];
      this.prevButtons = [false, false, false, false, false];
      this.fullReset();
    }

    fullReset() {
      this.state = STATE.ATTRACT;
      this.board = makeBoard();
      this.current = { type: 0, rot: 0, x: 3, y: 0 };
      this.next = 1;
      this.hold = null;
      this.holdUsed = false;
      this.blitz = false;
      this.timeSeconds = 120;
      this.secondDivider = 0;
      this.score = 0;
      this.highScore = 0;
      this.lines = 0;
      this.level = 0;
      this.combo = 0;
      this.b2b = false;
      this.frameCount = 0;
      this.gravityCounter = 0;
      this.grounded = false;
      this.lockDelayCounter = 0;
      this.lockResetCount = 0;
      this.clearRows = [];
      this.clearFramesRemaining = 0;
      this.bag = TYPES.map((_type, index) => index);
      this.bagPosition = 2;
      this.dasSetting = 2;
      this.arrSetting = 2;
      this.sdfSetting = 3;
      this.leftCount = 0;
      this.rightCount = 0;
      this.softRepeat = 0;
      this.pauseAge = 0;
      this.pauseFired = false;
      this.configSeen = false;
      this.holdPending = false;
      this.holdWait = false;
      this.buttons.fill(false);
      this.prevButtons.fill(false);
    }

    get mode() {
      return this.blitz ? "blitz" : "marathon";
    }

    get clearPhase() {
      return (this.clearFramesRemaining >>> 2) & 7;
    }

    get gravityPeriod() {
      return this.level >= 14 ? 2 : 30 - this.level * 2;
    }

    setButton(buttonNumber, held) {
      if (buttonNumber < 1 || buttonNumber > 5) return;
      this.buttons[buttonNumber - 1] = Boolean(held);
    }

    releaseButtons() {
      this.buttons.fill(false);
    }

    shuffledBag() {
      const bag = TYPES.map((_type, index) => index);
      for (let index = 6; index > 0; index -= 1) {
        const swap = Math.floor(this.random() * (index + 1));
        [bag[index], bag[swap]] = [bag[swap], bag[index]];
      }
      return bag;
    }

    startGame() {
      const preservedHigh = this.highScore;
      const preservedMode = this.blitz;
      const preservedHandling = [this.dasSetting, this.arrSetting, this.sdfSetting];
      this.board = makeBoard();
      this.score = 0;
      this.highScore = preservedHigh;
      this.lines = 0;
      this.level = 0;
      this.combo = 0;
      this.b2b = false;
      this.hold = null;
      this.holdUsed = false;
      this.blitz = preservedMode;
      this.timeSeconds = 120;
      this.secondDivider = 0;
      this.gravityCounter = 0;
      this.grounded = false;
      this.lockDelayCounter = 0;
      this.lockResetCount = 0;
      this.clearRows = [];
      this.clearFramesRemaining = 0;
      [this.dasSetting, this.arrSetting, this.sdfSetting] = preservedHandling;
      this.bag = this.shuffledBag();
      this.bagPosition = 2;
      this.current = { type: this.bag[0], rot: 0, x: 3, y: 0 };
      this.next = this.bag[1];
      this.state = this.collides(this.current) ? STATE.GAMEOVER : STATE.PLAY;
    }

    tick() {
      this.frameCount = (this.frameCount + 1) & 0xff;
      const actions = this.sampleInputs();

      if (this.blitz && (this.state === STATE.PLAY || this.state === STATE.CLEAR)) {
        if (this.secondDivider === 59) {
          this.secondDivider = 0;
          if (this.timeSeconds > 0) this.timeSeconds -= 1;
          if (this.timeSeconds === 0) {
            this.state = STATE.GAMEOVER;
            this.grounded = false;
            this.updateHighScore();
            return;
          }
        } else {
          this.secondDivider += 1;
        }
      }

      switch (this.state) {
        case STATE.ATTRACT:
          if (actions.hold) this.blitz = !this.blitz;
          else if (actions.left) this.blitz = false;
          else if (actions.right) this.blitz = true;
          else if (actions.rotate || actions.hardDrop) this.startGame();
          break;
        case STATE.PLAY:
          this.tickPlay(actions);
          break;
        case STATE.CLEAR:
          this.tickClear();
          break;
        case STATE.PAUSE:
          if (actions.pause) this.state = STATE.PLAY;
          break;
        case STATE.GAMEOVER:
          if (actions.hardDrop) this.startGame();
          break;
        default:
          this.state = STATE.ATTRACT;
      }
      this.updateHighScore();
    }

    tickPlay(actions) {
      // The RTL gives lock expiry priority over a new movement request.
      if (this.grounded) {
        this.lockDelayCounter += 1;
        if (this.lockDelayCounter >= LOCK_DELAY_FRAMES) {
          this.lockPiece();
          return;
        }
      }

      this.gravityCounter += 1;
      const gravityDue = this.gravityCounter >= this.gravityPeriod;
      if (gravityDue) this.gravityCounter = 0;

      if (actions.pause) {
        this.state = STATE.PAUSE;
        return;
      }
      if (actions.hardDrop) {
        this.hardDrop();
        return;
      }
      if (actions.hold) {
        this.holdPiece();
        return;
      }

      let actionConsumed = false;
      if (actions.rotate) {
        this.rotateClockwise();
        actionConsumed = true;
      } else if (actions.left) {
        this.moveHorizontal(-1);
        actionConsumed = true;
      } else if (actions.right) {
        this.moveHorizontal(1);
        actionConsumed = true;
      } else if (actions.softDrop) {
        this.dropOne(true);
        actionConsumed = true;
      }

      if (gravityDue && !actionConsumed) this.dropOne(false);
    }

    tickClear() {
      if (this.clearFramesRemaining > 1) {
        this.clearFramesRemaining -= 1;
        return;
      }
      this.clearFramesRemaining = 0;
      const rows = new Set(this.clearRows);
      this.board = this.board.filter((_row, index) => !rows.has(index));
      while (this.board.length < ROWS) this.board.unshift(Array(COLS).fill(false));
      this.clearRows = [];
      this.spawn(this.next, true, false);
    }

    sampleInputs() {
      const [holdHeld, dropHeld, leftHeld, rotateHeld, rightHeld] = this.buttons;
      const [prevHold, prevDrop, prevLeft, prevRotate, prevRight] = this.prevButtons;
      const actions = {
        left: false,
        right: false,
        softDrop: false,
        rotate: false,
        hardDrop: false,
        hold: false,
        pause: false,
      };
      const configMode = this.state === STATE.ATTRACT;

      if (configMode && holdHeld && (leftHeld || rightHeld || rotateHeld)) {
        this.leftCount = 0;
        this.rightCount = 0;
        this.softRepeat = 0;
        this.pauseAge = 0;
        this.pauseFired = false;
        this.holdPending = false;
        if (!this.configSeen) {
          if (leftHeld && rightHeld) {
            this.dasSetting = 2;
            this.arrSetting = 2;
            this.sdfSetting = 3;
          } else if (leftHeld) {
            this.dasSetting = (this.dasSetting + 1) & 3;
          } else if (rightHeld) {
            this.arrSetting = (this.arrSetting + 1) & 3;
          } else {
            this.sdfSetting = (this.sdfSetting + 1) & 3;
          }
          this.configSeen = true;
        }
      } else if (!configMode && holdHeld && rotateHeld) {
        this.leftCount = 0;
        this.rightCount = 0;
        this.softRepeat = 0;
        this.configSeen = false;
        this.holdPending = false;
        if (!this.pauseFired) {
          if (this.pauseAge === 29) {
            actions.pause = true;
            this.pauseFired = true;
          } else {
            this.pauseAge += 1;
          }
        }
      } else {
        this.configSeen = false;
        this.pauseAge = 0;
        this.pauseFired = false;

        if (leftHeld && rightHeld) {
          this.leftCount = 0;
          this.rightCount = 0;
          if (!configMode) {
            if (!(prevLeft && prevRight) || this.softRepeat + 1 >= SDF_FRAMES[this.sdfSetting]) {
              actions.softDrop = true;
              this.softRepeat = 0;
            } else {
              this.softRepeat += 1;
            }
          } else {
            this.softRepeat = 0;
          }
        } else {
          this.softRepeat = 0;
          if (leftHeld) {
            if (!prevLeft) {
              actions.left = true;
              this.leftCount = DAS_FRAMES[this.dasSetting] - 1;
            } else if (this.leftCount === 0) {
              actions.left = true;
              this.leftCount = ARR_FRAMES[this.arrSetting] - 1;
            } else {
              this.leftCount -= 1;
            }
          } else {
            this.leftCount = 0;
          }

          if (rightHeld) {
            if (!prevRight) {
              actions.right = true;
              this.rightCount = DAS_FRAMES[this.dasSetting] - 1;
            } else if (this.rightCount === 0) {
              actions.right = true;
              this.rightCount = ARR_FRAMES[this.arrSetting] - 1;
            } else {
              this.rightCount -= 1;
            }
          } else {
            this.rightCount = 0;
          }
        }

        if (dropHeld && !prevDrop) actions.hardDrop = true;
        if (rotateHeld && !prevRotate) actions.rotate = true;

        if (holdHeld && !prevHold) {
          this.holdPending = true;
          this.holdWait = true;
        } else if (this.holdPending) {
          if (!holdHeld || !this.holdWait) {
            actions.hold = true;
            this.holdPending = false;
          } else {
            this.holdWait = false;
          }
        }
      }

      this.prevButtons = this.buttons.slice();
      return actions;
    }

    collides(piece, x = piece.x, y = piece.y, rot = piece.rot) {
      return shapeCells(piece.type, rot, x, y).some(([cellX, cellY]) => (
        cellX < 0 || cellX >= COLS || cellY >= ROWS ||
        (cellY >= 0 && this.board[cellY][cellX])
      ));
    }

    ghostY() {
      if (!this.current) return 0;
      let target = this.current.y;
      while (!this.collides(this.current, this.current.x, target + 1, this.current.rot)) target += 1;
      return target;
    }

    moveHorizontal(delta) {
      if (!this.current) return false;
      const wasGrounded = this.grounded;
      const nextX = this.current.x + delta;
      if (this.collides(this.current, nextX, this.current.y, this.current.rot)) return false;
      this.current.x = nextX;
      this.afterGroundedAdjustment(wasGrounded);
      return true;
    }

    rotateClockwise() {
      if (!this.current) return false;
      const wasGrounded = this.grounded;
      const nextRotation = (this.current.rot + 1) & 3;
      for (const [kickX, kickY] of KICKS) {
        const nextX = this.current.x + kickX;
        const nextY = this.current.y + kickY;
        if (!this.collides(this.current, nextX, nextY, nextRotation)) {
          this.current.x = nextX;
          this.current.y = nextY;
          this.current.rot = nextRotation;
          this.afterGroundedAdjustment(wasGrounded);
          return true;
        }
      }
      return false;
    }

    afterGroundedAdjustment(wasGrounded) {
      if (!wasGrounded) return;
      if (this.lockResetCount < LOCK_RESET_LIMIT) {
        this.lockDelayCounter = 0;
        this.lockResetCount += 1;
      }
      this.grounded = this.collides(
        this.current,
        this.current.x,
        this.current.y + 1,
        this.current.rot,
      );
      if (!this.grounded) this.lockDelayCounter = 0;
    }

    dropOne(scored) {
      if (!this.current) return false;
      if (!this.collides(this.current, this.current.x, this.current.y + 1, this.current.rot)) {
        this.current.y += 1;
        if (scored) this.score += 1;
        this.grounded = false;
        this.lockDelayCounter = 0;
        return true;
      }
      this.grounded = true;
      return false;
    }

    hardDrop() {
      if (!this.current) return;
      let distance = 0;
      while (!this.collides(this.current, this.current.x, this.current.y + 1, this.current.rot)) {
        this.current.y += 1;
        distance += 1;
      }
      this.score += distance * 2;
      this.lockPiece();
    }

    holdPiece() {
      if (!this.current || this.holdUsed) return false;
      const outgoing = this.current.type;
      this.holdUsed = true;
      if (this.hold === null) {
        this.hold = outgoing;
        this.spawn(this.next, true, true);
      } else {
        const incoming = this.hold;
        this.hold = outgoing;
        this.spawn(incoming, false, true);
      }
      return true;
    }

    lockPiece() {
      if (!this.current) return;
      let aboveTop = false;
      for (const [cellX, cellY] of shapeCells(
        this.current.type,
        this.current.rot,
        this.current.x,
        this.current.y,
      )) {
        if (cellY < 0) aboveTop = true;
        else if (cellY < ROWS && cellX >= 0 && cellX < COLS) this.board[cellY][cellX] = true;
      }
      this.grounded = false;
      this.lockDelayCounter = 0;
      if (aboveTop) {
        this.state = STATE.GAMEOVER;
        return;
      }

      const rows = [];
      for (let row = 0; row < ROWS; row += 1) {
        if (this.board[row].every(Boolean)) rows.push(row);
      }
      if (!rows.length) {
        this.combo = 0;
        this.spawn(this.next, true, false);
        return;
      }

      const count = rows.length;
      const base = [0, 100, 300, 500, 800][count];
      let award = base * (this.level + 1);
      if (count === 4 && this.b2b) award += Math.floor(base * (this.level + 1) / 2);
      if (this.combo !== 0) award += 50 * this.combo * (this.level + 1);
      this.score += award;
      this.lines += count;
      if (this.level < 99 && this.lines >= (this.level + 1) * 10) this.level += 1;
      this.combo = Math.min(31, this.combo + 1);
      this.b2b = count === 4;
      this.clearRows = rows;
      this.clearFramesRemaining = CLEAR_FRAMES;
      this.state = STATE.CLEAR;
    }

    spawn(pieceType, advanceBag, fromHold) {
      this.current = { type: pieceType, rot: 0, x: 3, y: 0 };
      this.gravityCounter = 0;
      this.grounded = false;
      this.lockDelayCounter = 0;
      this.lockResetCount = 0;
      if (advanceBag) this.advanceNext();
      if (!fromHold) this.holdUsed = false;
      this.state = this.collides(this.current) ? STATE.GAMEOVER : STATE.PLAY;
    }

    advanceNext() {
      if (this.bagPosition < 7) {
        this.next = this.bag[this.bagPosition];
        this.bagPosition += 1;
      } else {
        this.bag = this.shuffledBag();
        this.next = this.bag[0];
        this.bagPosition = 1;
      }
    }

    updateHighScore() {
      if (this.score > this.highScore) this.highScore = this.score;
    }

    debugLoad({ board, current, state, score, lines, level, combo, b2b } = {}) {
      if (board) this.board = board.map((row) => row.map(Boolean));
      if (current) this.current = { ...current, type: pieceIndex(current.type) };
      if (state) this.state = state;
      if (Number.isFinite(score)) this.score = score;
      if (Number.isFinite(lines)) this.lines = lines;
      if (Number.isFinite(level)) this.level = level;
      if (Number.isFinite(combo)) this.combo = combo;
      if (typeof b2b === "boolean") this.b2b = b2b;
      this.grounded = false;
      this.lockDelayCounter = 0;
      this.lockResetCount = 0;
    }
  }

  return Object.freeze({
    Engine,
    STATE,
    TYPES,
    MASKS,
    KICKS,
    DAS_FRAMES,
    ARR_FRAMES,
    SDF_FRAMES,
    LOCK_DELAY_FRAMES,
    LOCK_RESET_LIMIT,
    CLEAR_FRAMES,
    COLS,
    ROWS,
    makeBoard,
    shapeCells,
  });
});
