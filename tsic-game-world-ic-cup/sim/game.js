"use strict";

(() => {
  const WIDTH = 960;
  const HEIGHT = 540;
  const GROUND_Y = 482;
  const PLAYER_TOP = 392;
  const PLAYER_BOTTOM = 478;
  const MATCH_SECONDS = 60;
  const PK_STEP = 10;
  const EASTER_EGG = "IC創造未來";
  const KICK_DURATION = 0.78;
  const SKILL_COOLDOWN = 15;
  const CHARGE_MAX = 5;
  const ROULETTE_FPS = 60;
  const ROULETTE_SPIN_FRAMES = 48;
  const ROULETTE_STEP_FRAMES = 4;

  const ROULETTE_SKILLS = Object.freeze([
    Object.freeze({ id: "magnet", name: "磁力", code: "MAGNET", duration: 15, detail: "擴大左右接取範圍" }),
    Object.freeze({ id: "double-score", name: "雙倍分數", code: "DOUBLE", duration: 8, detail: "正負分數效果都加倍" }),
    Object.freeze({ id: "speed-boost", name: "速度提升", code: "SPEED", duration: 12, detail: "移動速度提高 50%" }),
    Object.freeze({ id: "guard", name: "防守", code: "GUARD", duration: 12, detail: "負面物件不扣分" }),
    Object.freeze({ id: "shield", name: "護盾", code: "SHIELD", duration: 6, detail: "負面面值轉為正分" }),
    Object.freeze({ id: "star-rain", name: "星雨", code: "STAR RAIN", duration: 6, detail: "掉落物生成加速" }),
    Object.freeze({ id: "gambler", name: "賭徒", code: "GAMBLER", duration: 10, detail: "+1 隨機變成 +3／+5／−5" }),
    Object.freeze({ id: "portal", name: "傳送門", code: "PORTAL", duration: 10, detail: "左右越界都會換邊" }),
    Object.freeze({ id: "slow-fall", name: "緩降", code: "SLOW", duration: 8, detail: "掉落速度減半" }),
    Object.freeze({ id: "trampoline", name: "彈跳床", code: "TRAMPOLINE", duration: 10, detail: "第一次落地向上反彈" }),
    Object.freeze({ id: "lightning", name: "閃電", code: "LIGHTNING", duration: 0, detail: "立即收集所有正分物件" })
  ]);

  const CHARACTERS = Object.freeze([
    Object.freeze({
      id: "goalkeeper",
      name: "蔡博丞",
      position: "守門員",
      icRole: "封裝測試廠（封測）",
      concept: "最後一道防線，把關品質",
      skill: Object.freeze({
        id: "quality-guard",
        name: "品質把關",
        detail: "8 秒內擋下下一個壞物"
      }),
      idle: "assets/players/goalkeeper-idle.png",
      kick: "assets/players/goalkeeper-kick.png"
    }),
    Object.freeze({
      id: "defender",
      name: "黃彥叡",
      position: "後衛",
      icRole: "設備／材料供應商",
      concept: "站穩地基，供應產業資源",
      skill: Object.freeze({
        id: "supply-support",
        name: "設備補給",
        detail: "立即補時 5 秒並排水 32"
      }),
      idle: "assets/players/defender-idle.png",
      kick: "assets/players/defender-kick.png"
    }),
    Object.freeze({
      id: "midfielder",
      name: "黃瑋瑄",
      position: "中場",
      icRole: "晶圓代工廠",
      concept: "承上啟下，串聯設計與封裝",
      skill: Object.freeze({
        id: "yield-boost",
        name: "良率提升",
        detail: "6 秒內新生缺陷轉為 +1"
      }),
      idle: "assets/players/midfielder-idle.png",
      kick: "assets/players/midfielder-kick.png"
    }),
    Object.freeze({
      id: "forward",
      name: "張韶軒",
      position: "前鋒",
      icRole: "IC 設計公司（Fabless）",
      concept: "站在前線，負責創新突破",
      skill: Object.freeze({
        id: "innovation-burst",
        name: "創新突破",
        detail: "6 秒內晶片得分加倍"
      }),
      idle: "assets/players/forward-idle.png",
      kick: "assets/players/forward-kick.png"
    }),
    Object.freeze({
      id: "captain",
      name: "吳育樟",
      position: "隊長／教練",
      icRole: "系統整合／品牌商",
      concept: "統籌全局，整合最終產品",
      skill: Object.freeze({
        id: "system-integration",
        name: "系統整合",
        detail: "清除壞物、補時 3 秒並排水 16"
      }),
      idle: "assets/players/captain-idle.png",
      kick: "assets/players/captain-kick.png"
    })
  ]);

  const QUESTIONS = Object.freeze([
    Object.freeze({
      definition: "專注設計晶片、不自建晶圓廠，將製造交給代工夥伴。",
      correct: "IC 設計公司（Fabless）",
      distractor: "設備／材料供應商"
    }),
    Object.freeze({
      definition: "依照晶片設計圖，在晶圓上製造電路與數十億顆電晶體。",
      correct: "晶圓代工廠",
      distractor: "封裝測試廠（封測）"
    }),
    Object.freeze({
      definition: "把裸晶封裝保護，再測試功能、速度與可靠度。",
      correct: "封裝測試廠（封測）",
      distractor: "系統整合／品牌商"
    }),
    Object.freeze({
      definition: "提供曝光機、矽晶圓、光阻與化學品等製造基礎。",
      correct: "設備／材料供應商",
      distractor: "IC 設計公司（Fabless）"
    }),
    Object.freeze({
      definition: "把晶片、軟體與硬體整合成消費者能使用的產品。",
      correct: "系統整合／品牌商",
      distractor: "晶圓代工廠"
    })
  ]);

  const GOOD_EFFECTS = Object.freeze([
    Object.freeze({ id: "sideline-pass", name: "邊線長傳", detail: "從左邊出界，立即換邊到右側" }),
    Object.freeze({ id: "var-slow", name: "VAR慢動作", detail: "所有掉落物速度暫時放慢" }),
    Object.freeze({ id: "goalpost", name: "門框效應", detail: "壞物第一次碰撞免罰，反彈後才有效" }),
    Object.freeze({ id: "var-overturn", name: "VAR翻盤", detail: "清除場上所有壞物" })
  ]);

  const BAD_EFFECTS = Object.freeze([
    Object.freeze({ id: "flood", name: "球場積水（延賽危機）", detail: "水位持續上升，接海綿才能排水" }),
    Object.freeze({ id: "red-card", name: "紅牌", detail: "現有與新掉落物全變紅牌，每張 −10" })
  ]);

  const ITEM_TYPES = Object.freeze({
    "chip-1": Object.freeze({ points: 1, bad: false, label: "+1" }),
    "chip-3": Object.freeze({ points: 3, bad: false, label: "+3" }),
    "chip-5": Object.freeze({ points: 5, bad: false, label: "+5" }),
    time: Object.freeze({ points: 0, bad: false, label: "+5 秒" }),
    defect: Object.freeze({ points: -3, bad: true, label: "−3" }),
    glitch: Object.freeze({ points: -5, bad: true, label: "−5" }),
    sponge: Object.freeze({ points: 0, bad: false, label: "海綿" }),
    letter: Object.freeze({ points: 0, bad: false, label: "字元" }),
    charge: Object.freeze({ points: 0, bad: false, label: "能量" }),
    "red-card": Object.freeze({ points: -10, bad: true, label: "−10" })
  });

  function clamp(value, low, high) {
    return Math.max(low, Math.min(high, value));
  }

  function createEngine(options = {}) {
    let randomState = (Number(options.seed) || 0x1c2026) >>> 0;
    let nextObjectId = 1;
    const autoSpawn = options.autoSpawn !== false;
    const rouletteSequence = Array.isArray(options.rouletteSequence) ? [...options.rouletteSequence] : [];
    const comboBonusSequence = Array.isArray(options.comboBonusSequence) ? [...options.comboBonusSequence] : [];
    const gamblerSequence = Array.isArray(options.gamblerSequence) ? [...options.gamblerSequence] : [];

    function random() {
      randomState ^= randomState << 13;
      randomState ^= randomState >>> 17;
      randomState ^= randomState << 5;
      randomState >>>= 0;
      return randomState / 0x100000000;
    }

    function baseState(mode, selectedIndex, bestScore) {
      return {
        mode,
        frame: 0,
        selectedIndex,
        playerX: WIDTH / 2,
        score: 0,
        bestScore,
        timeLeft: MATCH_SECONDS,
        nextPkScore: PK_STEP,
        pkCount: 0,
        pkCorrect: 0,
        quizIndex: 0,
        pkCorrectSide: "left",
        pkChoice: null,
        pkPhase: "choose",
        kickTimer: 0,
        kickProgress: 0,
        pkResult: null,
        pkResultTimer: 0,
        objects: [],
        spawnClock: 0.42,
        letterSpawnClock: 3.2,
        spongeSpawnClock: 0.7,
        goodEffectIndex: 0,
        badEffectIndex: 0,
        portalTimer: 0,
        varSlowTimer: 0,
        goalpostTimer: 0,
        redCardTimer: 0,
        floodActive: false,
        waterLevel: 0,
        collectedLetters: [],
        eggComplete: false,
        announcement: "",
        announcementDetail: "",
        announcementTone: "info",
        announcementTimer: 0,
        lastEffect: null,
        resultReason: "",
        skillCooldown: 0,
        skillTimer: 0,
        skillFlash: 0,
        skillCharge: 0,
        rouletteOn: false,
        rouletteSource: null,
        rouletteFramesRemaining: 0,
        rouletteFrameAccumulator: 0,
        rouletteCandidate: 0,
        rouletteSkillId: null,
        rouletteSkillTimer: 0,
        rouletteFlash: 0,
        rewardSpinPending: false,
        comboCount: 0,
        comboProgress: 0,
        comboBonus: 0,
        comboFlash: 0,
        playKickTimer: 0,
        eventSerial: 0,
        lastEvent: "idle",
        input: { left: false, right: false, action: false, kick: false, menu: false }
      };
    }

    const state = baseState(
      "select",
      clamp(Number(options.selectedIndex) || 0, 0, CHARACTERS.length - 1),
      Math.max(0, Number(options.bestScore) || 0)
    );

    function replaceState(fresh) {
      Object.keys(state).forEach(key => delete state[key]);
      Object.assign(state, fresh);
    }

    function emit(eventName) {
      state.lastEvent = eventName;
      state.eventSerial += 1;
    }

    function announce(title, detail = "", tone = "info", seconds = 2.2) {
      state.announcement = title;
      state.announcementDetail = detail;
      state.announcementTone = tone;
      state.announcementTimer = seconds;
    }

    function selectedCharacter() {
      return CHARACTERS[state.selectedIndex];
    }

    function rouletteSkillById(id) {
      return ROULETTE_SKILLS.find(skill => skill.id === id) || null;
    }

    function rouletteSkillIs(id) {
      return state.rouletteSkillTimer > 0 && state.rouletteSkillId === id;
    }

    function applyComboBonus(points, bonus = state.comboBonus) {
      return Math.ceil(points * (1 + bonus / 100));
    }

    function rollComboBonus() {
      const forced = Number(comboBonusSequence.shift());
      if (forced === 10 || forced === 20 || forced === 50) return forced;
      const roll = Math.floor(random() * 4);
      return roll === 0 ? 10 : roll === 1 ? 20 : 50;
    }

    function breakCombo() {
      const hadCombo = state.comboCount > 0 || state.comboBonus > 0;
      state.comboCount = 0;
      state.comboProgress = 0;
      state.comboBonus = 0;
      if (hadCombo) state.comboFlash = 0.5;
      return hadCombo;
    }

    function advanceCombo() {
      state.comboCount = Math.min(255, state.comboCount + 1);
      if (state.comboProgress === 9) {
        state.comboProgress = 0;
        state.comboBonus = rollComboBonus();
        state.comboFlash = 0.7;
        return state.comboBonus;
      }
      state.comboProgress += 1;
      return 0;
    }

    function positiveAward(basePoints, bonusOverride = state.comboBonus) {
      const roleMultiplier = selectedCharacter().skill.id === "innovation-burst" &&
        state.skillTimer > 0 ? 2 : 1;
      const rouletteMultiplier = rouletteSkillIs("double-score") ? 2 : 1;
      return applyComboBonus(basePoints * roleMultiplier * rouletteMultiplier, bonusOverride);
    }

    function scorePositive(basePoints, bonusOverride = state.comboBonus) {
      const points = positiveAward(basePoints, bonusOverride);
      state.score += points;
      const newBonus = advanceCombo();
      return { points, newBonus };
    }

    function applyGambler(kind) {
      if (!rouletteSkillIs("gambler") || kind !== "chip-1") return kind;
      const forced = Number(gamblerSequence.shift());
      const roll = Number.isInteger(forced) ? ((forced % 4) + 4) % 4 : Math.floor(random() * 4);
      return roll === 0 ? "chip-3" : roll === 1 ? "chip-5" : "glitch";
    }

    function chooseRouletteSkill() {
      const forcedId = rouletteSequence.shift();
      const forced = rouletteSkillById(forcedId);
      if (forced) return forced;
      let index = 15;
      while (index >= ROULETTE_SKILLS.length) index = Math.floor(random() * 16);
      return ROULETTE_SKILLS[index];
    }

    function triggerLightning() {
      const latchedBonus = state.comboBonus;
      const positives = state.objects.filter(object => ITEM_TYPES[object.kind]?.points > 0);
      let total = 0;
      for (const object of positives) total += scorePositive(ITEM_TYPES[object.kind].points, latchedBonus).points;
      const positiveIds = new Set(positives.map(object => object.id));
      state.objects = state.objects.filter(object => !positiveIds.has(object.id));
      announce(
        "閃電掃場！",
        positives.length ? `收集 ${positives.length} 個正分物件，共 +${total}` : "場上目前沒有正分物件",
        "good",
        2
      );
      emit("lightning");
      evaluatePkThreshold();
      return { count: positives.length, points: total };
    }

    function activateRouletteSkill(id) {
      const skill = rouletteSkillById(id);
      if (!skill || state.mode !== "play") return false;
      state.rouletteOn = false;
      state.rouletteFramesRemaining = 0;
      state.rouletteFrameAccumulator = 0;
      state.rouletteSource = null;
      state.rouletteCandidate = ROULETTE_SKILLS.indexOf(skill);
      state.rouletteSkillId = skill.id;
      state.rouletteSkillTimer = skill.duration;
      state.rouletteFlash = 0.8;
      if (skill.id === "lightning") {
        triggerLightning();
      } else {
        announce(`${skill.code}｜${skill.name}`, `${skill.duration} 秒・${skill.detail}`, "good", 2.2);
        emit("roulette-skill");
      }
      return skill;
    }

    function startRoulette(source) {
      if (state.mode !== "play" || state.rouletteOn || state.rouletteSkillTimer > 0) return false;
      const actualSource = source || (state.rewardSpinPending ? "reward" : state.skillCharge >= CHARGE_MAX ? "charge" : null);
      if (actualSource !== "reward" && actualSource !== "charge") return false;
      if (actualSource === "reward") state.rewardSpinPending = false;
      state.rouletteOn = true;
      state.rouletteSource = actualSource;
      state.rouletteFramesRemaining = ROULETTE_SPIN_FRAMES;
      state.rouletteFrameAccumulator = 0;
      state.rouletteCandidate %= ROULETTE_SKILLS.length;
      announce("技能輪盤啟動", actualSource === "reward" ? "PK 答對免費抽選" : "ENERGY 已集滿", "info", 1.2);
      emit("roulette-start");
      return true;
    }

    function maybeStartRoulette() {
      if (state.rouletteOn || state.rouletteSkillTimer > 0 || state.mode !== "play") return false;
      if (state.rewardSpinPending) return startRoulette("reward");
      if (state.skillCharge >= CHARGE_MAX) return startRoulette("charge");
      return false;
    }

    function tickRoulette(dt) {
      if (!state.rouletteOn) return;
      state.rouletteFrameAccumulator += dt * ROULETTE_FPS;
      while (state.rouletteOn && state.rouletteFrameAccumulator + 1e-9 >= 1) {
        state.rouletteFrameAccumulator -= 1;
        state.rouletteFramesRemaining -= 1;
        const elapsed = ROULETTE_SPIN_FRAMES - state.rouletteFramesRemaining;
        if (elapsed % ROULETTE_STEP_FRAMES === 0) {
          state.rouletteCandidate = (state.rouletteCandidate + 1) % ROULETTE_SKILLS.length;
        }
        if (state.rouletteFramesRemaining <= 0) {
          const source = state.rouletteSource;
          const skill = chooseRouletteSkill();
          if (source === "charge") state.skillCharge = 0;
          activateRouletteSkill(skill.id);
        }
      }
    }

    function activateSkill() {
      if (state.mode !== "play" || state.skillCooldown > 0) return false;
      const character = selectedCharacter();
      state.skillCooldown = SKILL_COOLDOWN;
      state.skillFlash = 0.7;

      if (character.skill.id === "quality-guard") {
        state.skillTimer = 8;
      } else if (character.skill.id === "supply-support") {
        state.timeLeft = Math.min(99, state.timeLeft + 5);
        state.waterLevel = Math.max(0, state.waterLevel - 32);
      } else if (character.skill.id === "yield-boost") {
        state.skillTimer = 6;
      } else if (character.skill.id === "innovation-burst") {
        state.skillTimer = 6;
      } else if (character.skill.id === "system-integration") {
        state.objects = state.objects.filter(object => !objectIsBad(object));
        state.timeLeft = Math.min(99, state.timeLeft + 3);
        state.waterLevel = Math.max(0, state.waterLevel - 16);
      }

      announce(character.skill.name, character.skill.detail, "good", 2.2);
      emit("skill");
      return true;
    }

    function selectCharacter(index) {
      if (state.mode !== "select") return false;
      const next = clamp(Math.round(index), 0, CHARACTERS.length - 1);
      if (next !== state.selectedIndex) emit("select");
      state.selectedIndex = next;
      return true;
    }

    function startMatch() {
      const selectedIndex = state.selectedIndex;
      const bestScore = state.bestScore;
      replaceState(baseState("play", selectedIndex, bestScore));
      announce("開賽！", "60 秒內收集晶片，每跨 10 分進入 PK", "info", 2.6);
      emit("start");
    }

    function goToSelect() {
      const selectedIndex = state.selectedIndex;
      const bestScore = state.bestScore;
      replaceState(baseState("select", selectedIndex, bestScore));
      emit("menu");
    }

    function releaseAll() {
      Object.keys(state.input).forEach(key => {
        state.input[key] = false;
      });
    }

    function command(name, down = true) {
      if (name === "confirm") {
        command(state.mode === "pk" ? "kick" : "action", down);
        return;
      }
      if (name === "restart") {
        if (down) startMatch();
        return;
      }
      if (name === "escape") {
        if (down && state.mode !== "select") goToSelect();
        return;
      }
      if (!Object.hasOwn(state.input, name)) return;
      const wasDown = state.input[name];
      state.input[name] = down;
      if (!down || wasDown) return;

      if (name === "left" || name === "right") {
        const direction = name === "left" ? -1 : 1;
        if (state.mode === "select") {
          const next = (state.selectedIndex + direction + CHARACTERS.length) % CHARACTERS.length;
          selectCharacter(next);
        } else if (state.mode === "pk" && state.pkPhase === "choose") {
          state.pkChoice = name;
          emit("select");
        }
        return;
      }

      if (name === "action") {
        if (state.mode === "select" || state.mode === "result") {
          startMatch();
        } else if (state.mode === "play") {
          activateSkill();
        }
        return;
      }

      if (name === "kick") {
        if (state.mode === "pk" && state.pkPhase === "choose" && state.pkChoice) {
          state.pkPhase = "kick";
          state.kickTimer = KICK_DURATION;
          state.kickProgress = 0;
          emit("kick");
        } else if (state.mode === "play") {
          state.playKickTimer = 0.28;
          emit("kick");
        }
        return;
      }

      if (name === "menu") {
        if (state.mode === "result") startMatch();
        else if (state.mode !== "select") goToSelect();
      }
    }

    function objectIsBad(object) {
      return Boolean(ITEM_TYPES[object.kind]?.bad);
    }

    function makeRedCard(object) {
      object.kind = "red-card";
      object.glyph = "";
      object.vy = Math.max(118, Math.abs(object.vy || 0));
      object.physics = "fall";
      object.bounced = false;
      object.trampolineBounced = false;
      return object;
    }

    function spawnObject(kind, overrides = {}) {
      if (!Object.hasOwn(ITEM_TYPES, kind)) throw new Error(`Unknown item kind: ${kind}`);
      const actualKind = state.redCardTimer > 0 && !overrides.ignoreRed ? "red-card" : kind;
      const object = {
        id: nextObjectId++,
        kind: actualKind,
        x: clamp(Number(overrides.x ?? (48 + random() * (WIDTH - 96))), 24, WIDTH - 24),
        y: Number(overrides.y ?? -24),
        vy: Number(overrides.vy ?? (118 + random() * 52)),
        radius: Number(overrides.radius ?? 17),
        glyph: actualKind === "letter" ? String(overrides.glyph || EASTER_EGG[0]) : "",
        physics: "fall",
        bounced: false,
        trampolineBounced: Boolean(overrides.trampolineBounced),
        collisionCooldown: Number(overrides.collisionCooldown || 0)
      };
      state.objects.push(object);
      return object;
    }

    function spawnRandomObject() {
      const roll = Math.floor(random() * 32);
      let kind = roll <= 9 || roll === 28 ? "chip-1" :
        roll <= 15 ? "chip-3" :
        roll <= 17 ? "chip-5" :
        roll <= 21 ? "defect" :
        roll <= 23 ? "glitch" :
        roll <= 26 ? "time" :
        roll === 27 ? "letter" : "charge";
      if (selectedCharacter().skill.id === "yield-boost" && state.skillTimer > 0 &&
          (kind === "defect" || kind === "glitch")) {
        kind = "chip-1";
      }
      // Match the FPGA ordering: Yield remaps only the normally generated
      // defects. Gambler then acts on +1, so a deliberate Gambler -5 is not
      // erased by the role skill.
      kind = applyGambler(kind);
      if (kind === "letter") return spawnLetter() || spawnObject("chip-3");
      return spawnObject(kind);
    }

    function nextMissingGlyph() {
      const pending = new Set(
        state.objects.filter(object => object.kind === "letter").map(object => object.glyph)
      );
      return [...EASTER_EGG].find(glyph => !state.collectedLetters.includes(glyph) && !pending.has(glyph)) ||
        [...EASTER_EGG].find(glyph => !state.collectedLetters.includes(glyph)) || null;
    }

    function spawnLetter() {
      const glyph = nextMissingGlyph();
      if (!glyph) return null;
      return spawnObject("letter", { glyph, vy: 106 });
    }

    function spawnSponge() {
      return spawnObject("sponge", { vy: 98 });
    }

    function getPkOptions() {
      const question = QUESTIONS[state.quizIndex];
      if (state.pkCorrectSide === "left") {
        return { left: question.correct, right: question.distractor };
      }
      return { left: question.distractor, right: question.correct };
    }

    function beginPk() {
      if (state.mode !== "play") return false;
      state.objects = [];
      state.mode = "pk";
      state.quizIndex = state.pkCount % QUESTIONS.length;
      state.pkCorrectSide = state.pkCount % 2 === 0 ? "left" : "right";
      state.pkCount += 1;
      state.pkChoice = null;
      state.pkPhase = "choose";
      state.pkResult = null;
      state.kickTimer = 0;
      state.kickProgress = 0;
      state.nextPkScore += PK_STEP;
      announce("PK 大戰：名詞對決", "左右選答案，再按踢球確認", "info", 2.2);
      releaseAll();
      emit("pk");
      return true;
    }

    function evaluatePkThreshold() {
      if (state.mode === "play" && state.score >= state.nextPkScore) return beginPk();
      return false;
    }

    function applyGoodEffect() {
      const effect = GOOD_EFFECTS[state.goodEffectIndex % GOOD_EFFECTS.length];
      state.goodEffectIndex += 1;
      if (effect.id === "sideline-pass") {
        state.portalTimer = 8;
      } else if (effect.id === "var-slow") {
        state.varSlowTimer = 8;
      } else if (effect.id === "goalpost") {
        state.goalpostTimer = 8;
      } else if (effect.id === "var-overturn") {
        state.objects = state.objects.filter(object => !objectIsBad(object));
      }
      state.lastEffect = { ...effect, tone: "good" };
      announce(effect.name, effect.detail, "good", 3.1);
      emit("good");
      return effect;
    }

    function applyBadEffect() {
      const effect = BAD_EFFECTS[state.badEffectIndex % BAD_EFFECTS.length];
      state.badEffectIndex += 1;
      if (effect.id === "flood") {
        state.floodActive = true;
        state.waterLevel = Math.max(7, state.waterLevel);
        state.spongeSpawnClock = Math.min(state.spongeSpawnClock, 0.55);
      } else if (effect.id === "red-card") {
        state.redCardTimer = 6;
        state.objects.forEach(makeRedCard);
      }
      state.lastEffect = { ...effect, tone: "bad" };
      announce(effect.name, effect.detail, "bad", 3.1);
      emit("bad-effect");
      return effect;
    }

    function resolvePk() {
      const correct = state.pkChoice === state.pkCorrectSide;
      state.pkResult = correct ? "correct" : "wrong";
      if (correct) {
        state.pkCorrect += 1;
        state.rewardSpinPending = true;
        applyGoodEffect();
      } else {
        applyBadEffect();
      }
      state.pkPhase = "result";
      state.pkResultTimer = 1.45;
      emit(correct ? "answer-correct" : "answer-wrong");
    }

    function finishMatch(reason) {
      if (state.mode !== "play") return false;
      state.mode = "result";
      state.resultReason = reason;
      state.objects = [];
      state.bestScore = Math.max(state.bestScore, state.score);
      releaseAll();
      emit(reason === "球場積水淹到球員" ? "game-over" : "full-time");
      return true;
    }

    function collectObject(id) {
      const index = state.objects.findIndex(object => object.id === id);
      if (index < 0) return { collected: false };
      const object = state.objects[index];
      const info = ITEM_TYPES[object.kind];

      if (info.bad && selectedCharacter().skill.id === "quality-guard" &&
          state.skillTimer > 0) {
        state.objects.splice(index, 1);
        state.skillTimer = 0;
        announce("品質把關成功", "攔下這一次缺陷，不扣分", "good", 1.8);
        emit("skill-guard");
        return { collected: true, guarded: true, object, points: 0 };
      }

      if (info.bad && state.goalpostTimer > 0 && !object.bounced) {
        object.bounced = true;
        object.physics = "bounce";
        object.y = GROUND_Y - object.radius;
        object.vy = -238;
        object.collisionCooldown = 0.48;
        announce("門框擋出！", "這次免罰；反彈後再碰仍會扣分", "good", 1.8);
        emit("goalpost-save");
        return { collected: false, guarded: true, object };
      }

      state.objects.splice(index, 1);
      if (object.kind === "sponge") {
        const before = state.waterLevel;
        state.waterLevel = Math.max(0, state.waterLevel - 32);
        announce("場地維護員排水", `水位 −${Math.round(before - state.waterLevel)}`, "good", 1.6);
        emit("sponge");
      } else if (object.kind === "time") {
        const gained = Math.min(5, 99 - state.timeLeft);
        state.timeLeft = Math.min(99, state.timeLeft + 5);
        announce("傷停補時", `時間 +${Math.max(0, Math.ceil(gained))} 秒`, "good", 1.6);
        emit("collect");
      } else if (object.kind === "letter") {
        if (!state.collectedLetters.includes(object.glyph)) {
          state.collectedLetters.push(object.glyph);
          state.collectedLetters.sort((a, b) => [...EASTER_EGG].indexOf(a) - [...EASTER_EGG].indexOf(b));
        }
        state.eggComplete = [...EASTER_EGG].every(glyph => state.collectedLetters.includes(glyph));
        announce(
          state.eggComplete ? "彩蛋完成：IC創造未來" : `收集字元「${object.glyph}」`,
          state.eggComplete ? "你找齊了營隊主題句！" : `${state.collectedLetters.length} / ${[...EASTER_EGG].length}`,
          "good",
          state.eggComplete ? 3.5 : 1.5
        );
        emit(state.eggComplete ? "egg-complete" : "letter");
      } else if (object.kind === "charge") {
        state.skillCharge = Math.min(CHARGE_MAX, state.skillCharge + 1);
        announce(
          state.skillCharge >= CHARGE_MAX ? "ENERGY 集滿！" : "技能能量 +1",
          `${state.skillCharge} / ${CHARGE_MAX}${state.rouletteSkillTimer > 0 ? "・目前技能結束後自動抽選" : ""}`,
          "good",
          1.3
        );
        emit("charge");
        maybeStartRoulette();
      } else {
        if (info.points > 0) {
          const appliedBonus = state.comboBonus;
          const result = scorePositive(info.points);
          const details = [];
          if (selectedCharacter().skill.id === "innovation-burst" && state.skillTimer > 0) details.push("創新 ×2");
          if (rouletteSkillIs("double-score")) details.push("DOUBLE ×2");
          if (appliedBonus > 0) details.push(`COMBO +${appliedBonus}%`);
          if (result.newBonus > 0) details.push(`下一顆起 +${result.newBonus}%`);
          announce(`晶片入袋 +${result.points}`, details.join("・"), "good", result.newBonus ? 1.6 : 0.85);
          emit("collect");
          evaluatePkThreshold();
          return { collected: true, object, points: result.points, newBonus: result.newBonus };
        }

        const previousBonus = state.comboBonus;
        let awardedPoints = 0;
        let detail = "COMBO 歸零";
        if (rouletteSkillIs("shield")) {
          awardedPoints = applyComboBonus(Math.abs(info.points), previousBonus);
          state.score += awardedPoints;
          detail = `${info.label} 轉正${previousBonus ? `・套用 +${previousBonus}%` : ""}・COMBO 歸零`;
          announce(`SHIELD +${awardedPoints}`, detail, "good", 1.25);
          emit("shield");
        } else if (rouletteSkillIs("guard")) {
          announce("GUARD 擋下扣分", detail, "good", 1.2);
          emit("guard");
        } else {
          const penalty = Math.abs(info.points) * (rouletteSkillIs("double-score") ? 2 : 1);
          awardedPoints = -penalty;
          state.score = Math.max(0, state.score - penalty);
          announce(`${info.label} 失誤${penalty !== Math.abs(info.points) ? ` → −${penalty}` : ""}`, detail, "bad", 0.9);
          emit("penalty");
        }
        breakCombo();
        evaluatePkThreshold();
        return { collected: true, object, points: awardedPoints };
      }
      evaluatePkThreshold();
      return { collected: true, object, points: info.points };
    }

    function intersectsPlayer(object) {
      const magnetReach = rouletteSkillIs("magnet") ? 24 : 0;
      return Math.abs(object.x - state.playerX) <= 29 + object.radius + magnetReach &&
        object.y + object.radius >= PLAYER_TOP && object.y - object.radius <= PLAYER_BOTTOM;
    }

    function tickTimers(dt) {
      state.portalTimer = Math.max(0, state.portalTimer - dt);
      state.varSlowTimer = Math.max(0, state.varSlowTimer - dt);
      state.goalpostTimer = Math.max(0, state.goalpostTimer - dt);
      state.redCardTimer = Math.max(0, state.redCardTimer - dt);
      state.skillCooldown = Math.max(0, state.skillCooldown - dt);
      state.skillTimer = Math.max(0, state.skillTimer - dt);
      state.skillFlash = Math.max(0, state.skillFlash - dt);
      state.rouletteSkillTimer = Math.max(0, state.rouletteSkillTimer - dt);
      state.rouletteFlash = Math.max(0, state.rouletteFlash - dt);
      state.comboFlash = Math.max(0, state.comboFlash - dt);
      state.playKickTimer = Math.max(0, state.playKickTimer - dt);
      state.announcementTimer = Math.max(0, state.announcementTimer - dt);
    }

    function updatePlay(dt) {
      state.frame += 1;
      state.timeLeft = Math.max(0, state.timeLeft - dt);
      if (state.timeLeft <= 0) {
        finishMatch("60 秒完賽");
        return;
      }

      tickTimers(dt);
      maybeStartRoulette();
      tickRoulette(dt);
      if (state.mode !== "play") return;
      const movement = (state.input.right ? 1 : 0) - (state.input.left ? 1 : 0);
      const moveSpeed = rouletteSkillIs("speed-boost") ? 465 : 310;
      state.playerX += movement * moveSpeed * dt;
      if (rouletteSkillIs("portal") && movement < 0 && state.playerX < 20) {
        state.playerX = WIDTH - 20;
        announce("PORTAL！", "左側越界，傳送到右側", "good", 1.1);
        emit("portal");
      } else if (rouletteSkillIs("portal") && movement > 0 && state.playerX > WIDTH - 20) {
        state.playerX = 20;
        announce("PORTAL！", "右側越界，傳送到左側", "good", 1.1);
        emit("portal");
      } else if (state.portalTimer > 0 && movement < 0 && state.playerX < 22) {
        state.playerX = WIDTH - 30;
        announce("邊線長傳！", "左側出界，換邊到右側", "good", 1.2);
        emit("portal");
      }
      state.playerX = clamp(state.playerX, 20, WIDTH - 20);

      if (autoSpawn) {
        state.spawnClock -= dt;
        while (state.spawnClock <= 0) {
          if (state.objects.length < 18) spawnRandomObject();
          state.spawnClock += rouletteSkillIs("star-rain") ? 8 / ROULETTE_FPS : 0.63 + random() * 0.48;
        }

        state.letterSpawnClock -= dt;
        if (state.letterSpawnClock <= 0) {
          if (state.objects.length < 18) spawnLetter();
          state.letterSpawnClock += 4.7;
        }

        if (state.floodActive) {
          state.spongeSpawnClock -= dt;
          if (state.spongeSpawnClock <= 0) {
            if (state.objects.length < 18) spawnSponge();
            state.spongeSpawnClock += 1.65;
          }
        }
      }

      const fallScale = rouletteSkillIs("slow-fall") ? 0.5 : state.varSlowTimer > 0 ? 0.44 : 1;
      for (const object of [...state.objects]) {
        object.collisionCooldown = Math.max(0, object.collisionCooldown - dt);
        if (object.physics === "bounce") {
          object.vy += 430 * dt * fallScale;
        }
        object.y += object.vy * dt * fallScale;

        if (object.collisionCooldown <= 0 && intersectsPlayer(object)) {
          collectObject(object.id);
          if (state.mode !== "play") return;
          if (!state.objects.some(candidate => candidate.id === object.id)) continue;
        }
        if (object.vy >= 0 && object.y + object.radius >= GROUND_Y) {
          if (rouletteSkillIs("trampoline") && !object.trampolineBounced) {
            object.y = GROUND_Y - object.radius;
            object.vy = -238;
            object.physics = "bounce";
            object.trampolineBounced = true;
            emit("trampoline");
          } else {
            state.objects = state.objects.filter(candidate => candidate.id !== object.id);
            if (ITEM_TYPES[object.kind]?.points > 0 && breakCombo()) {
              announce("COMBO 中斷", "正分物件漏接", "bad", 1.1);
              emit("combo-break");
            }
          }
        }
      }

      if (state.floodActive) {
        state.waterLevel += 5.6 * dt;
        if (HEIGHT - state.waterLevel <= PLAYER_BOTTOM) {
          finishMatch("球場積水淹到球員");
        }
      }
    }

    function updatePk(dt) {
      state.frame += 1;
      if (state.pkPhase === "kick") {
        state.kickTimer = Math.max(0, state.kickTimer - dt);
        state.kickProgress = clamp(1 - state.kickTimer / KICK_DURATION, 0, 1);
        if (state.kickTimer <= 0) resolvePk();
      } else if (state.pkPhase === "result") {
        state.pkResultTimer = Math.max(0, state.pkResultTimer - dt);
        if (state.pkResultTimer <= 0) {
          state.mode = "play";
          state.pkPhase = "choose";
          state.pkChoice = null;
          state.pkResult = null;
          state.kickProgress = 0;
          releaseAll();
          emit("resume");
        }
      }
    }

    function update(seconds) {
      let remaining = Math.max(0, Number(seconds) || 0);
      while (remaining > 0) {
        const dt = Math.min(0.05, remaining);
        if (state.mode === "play") updatePlay(dt);
        else if (state.mode === "pk") updatePk(dt);
        remaining -= dt;
      }
      return state;
    }

    return {
      state,
      update,
      command,
      releaseAll,
      selectedCharacter,
      selectCharacter,
      startMatch,
      goToSelect,
      beginPk,
      evaluatePkThreshold,
      getPkOptions,
      spawnObject,
      spawnRandomObject,
      spawnLetter,
      spawnSponge,
      collectObject,
      applyGoodEffect,
      applyBadEffect,
      finishMatch,
      activateSkill,
      startRoulette,
      activateRouletteSkill,
      applyGambler,
      breakCombo,
      objectIsBad
    };
  }

  const API = Object.freeze({
    WIDTH,
    HEIGHT,
    GROUND_Y,
    PLAYER_TOP,
    PLAYER_BOTTOM,
    MATCH_SECONDS,
    PK_STEP,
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
  });

  if (typeof module !== "undefined" && module.exports) module.exports = API;
  if (typeof globalThis !== "undefined") globalThis.WorldICCup = API;

  if (typeof document === "undefined") return;

  const canvas = document.querySelector("#game");
  if (!canvas) return;
  const ctx = canvas.getContext("2d", { alpha: false });
  ctx.imageSmoothingEnabled = false;
  const boot = document.querySelector("#boot");
  const stateReadout = document.querySelector("#state-readout");
  const modeHint = document.querySelector("#mode-hint");
  const a11yStatus = document.querySelector("#a11y-status");
  const soundToggle = document.querySelector("#sound-toggle");

  let storedBest = 0;
  try {
    storedBest = Math.max(0, Number(localStorage.getItem("worldIcCupBest")) || 0);
  } catch {
    storedBest = 0;
  }
  const engine = createEngine({ bestScore: storedBest });
  const assets = { stadium: null, players: {} };
  let muted = false;
  let audioContext = null;
  let seenEventSerial = engine.state.eventSerial;
  let seenAnnouncement = "";
  let previousMode = engine.state.mode;

  const COLORS = Object.freeze({
    ink: "#03101f",
    navy: "#071b31",
    panel: "#0d2945",
    paper: "#fff8da",
    muted: "#a9c5cf",
    cyan: "#41e6d1",
    lime: "#d8ff54",
    gold: "#ffd03a",
    red: "#f13b4c",
    grass: "#53a941",
    water: "#268de1"
  });

  function loadImage(source) {
    return new Promise(resolve => {
      const image = new Image();
      image.onload = () => resolve(image);
      image.onerror = () => resolve(null);
      image.src = source;
    });
  }

  async function loadAssets() {
    assets.stadium = await loadImage("assets/stadium.png");
    await Promise.all(CHARACTERS.map(async character => {
      const [idle, kick] = await Promise.all([loadImage(character.idle), loadImage(character.kick)]);
      assets.players[character.id] = { idle, kick };
    }));
    boot?.classList.add("is-ready");
    canvas.focus({ preventScroll: true });
  }

  function tone(frequency, duration = 0.06, endFrequency = frequency) {
    if (muted || !(window.AudioContext || window.webkitAudioContext)) return;
    audioContext ??= new (window.AudioContext || window.webkitAudioContext)();
    audioContext.resume();
    const oscillator = audioContext.createOscillator();
    const gain = audioContext.createGain();
    const now = audioContext.currentTime;
    oscillator.type = "square";
    oscillator.frequency.setValueAtTime(frequency, now);
    oscillator.frequency.linearRampToValueAtTime(endFrequency, now + duration);
    gain.gain.setValueAtTime(0.025, now);
    gain.gain.exponentialRampToValueAtTime(0.0001, now + duration);
    oscillator.connect(gain).connect(audioContext.destination);
    oscillator.start(now);
    oscillator.stop(now + duration);
  }

  function playEventSound(eventName) {
    const sounds = {
      select: [360, 0.035, 430],
      start: [190, 0.14, 680],
      collect: [520, 0.055, 760],
      penalty: [170, 0.1, 90],
      kick: [260, 0.08, 120],
      "answer-correct": [420, 0.16, 880],
      "answer-wrong": [180, 0.2, 65],
      "egg-complete": [520, 0.28, 1040],
      skill: [310, 0.16, 920],
      "skill-guard": [620, 0.12, 980],
      charge: [540, 0.08, 840],
      "roulette-start": [260, 0.22, 920],
      "roulette-skill": [420, 0.18, 1080],
      lightning: [980, 0.16, 180],
      guard: [210, 0.1, 740],
      shield: [720, 0.12, 980],
      trampoline: [180, 0.08, 520],
      "combo-break": [240, 0.11, 90],
      "game-over": [160, 0.28, 50],
      "full-time": [330, 0.22, 660],
      portal: [240, 0.09, 760]
    };
    const sound = sounds[eventName];
    if (sound) tone(...sound);
  }

  function drawStadium(darken = 0) {
    if (assets.stadium) {
      const cropHeight = assets.stadium.width * HEIGHT / WIDTH;
      const sourceY = Math.max(0, assets.stadium.height - cropHeight);
      ctx.drawImage(assets.stadium, 0, sourceY, assets.stadium.width, cropHeight, 0, 0, WIDTH, HEIGHT);
    } else {
      const sky = ctx.createLinearGradient(0, 0, 0, HEIGHT);
      sky.addColorStop(0, "#5db7dc");
      sky.addColorStop(0.58, "#38627c");
      sky.addColorStop(0.59, "#58ad43");
      sky.addColorStop(1, "#24682f");
      ctx.fillStyle = sky;
      ctx.fillRect(0, 0, WIDTH, HEIGHT);
    }
    if (darken > 0) {
      ctx.fillStyle = `rgba(3,16,31,${darken})`;
      ctx.fillRect(0, 0, WIDTH, HEIGHT);
    }
  }

  function fillBand(x, y, width, height, color = "rgba(3,16,31,.88)") {
    ctx.fillStyle = color;
    ctx.fillRect(x, y, width, height);
  }

  function setFont(size, weight = 800) {
    ctx.font = `${weight} ${size}px ui-monospace, Menlo, Consolas, "PingFang TC", "Noto Sans TC", monospace`;
    ctx.textBaseline = "middle";
  }

  function text(value, x, y, options = {}) {
    ctx.save();
    setFont(options.size || 18, options.weight || 800);
    ctx.textAlign = options.align || "left";
    ctx.fillStyle = options.color || COLORS.paper;
    if (options.shadow !== false) {
      ctx.shadowColor = "rgba(0,0,0,.75)";
      ctx.shadowOffsetX = Math.max(1, Math.round((options.size || 18) / 12));
      ctx.shadowOffsetY = Math.max(1, Math.round((options.size || 18) / 12));
      ctx.shadowBlur = 0;
    }
    ctx.fillText(String(value), x, y);
    ctx.restore();
  }

  function wrapText(value, centerX, startY, maxWidth, lineHeight, options = {}) {
    ctx.save();
    setFont(options.size || 20, options.weight || 800);
    const characters = [...String(value)];
    const lines = [];
    let current = "";
    for (const character of characters) {
      if (ctx.measureText(current + character).width > maxWidth && current) {
        lines.push(current);
        current = character;
      } else {
        current += character;
      }
    }
    if (current) lines.push(current);
    ctx.restore();
    lines.forEach((line, index) => text(line, centerX, startY + index * lineHeight, { ...options, align: "center" }));
    return lines.length;
  }

  function drawPixelBracket(x, y, width, height, color) {
    ctx.fillStyle = color;
    const thickness = 5;
    const corner = 22;
    ctx.fillRect(x, y, corner, thickness);
    ctx.fillRect(x, y, thickness, corner);
    ctx.fillRect(x + width - corner, y, corner, thickness);
    ctx.fillRect(x + width - thickness, y, thickness, corner);
    ctx.fillRect(x, y + height - thickness, corner, thickness);
    ctx.fillRect(x, y + height - corner, thickness, corner);
    ctx.fillRect(x + width - corner, y + height - thickness, corner, thickness);
    ctx.fillRect(x + width - thickness, y + height - corner, thickness, corner);
  }

  function drawPlayer(character, x, y, kicking = false, scale = 1) {
    const sprites = assets.players[character.id];
    const image = kicking ? sprites?.kick : sprites?.idle;
    const size = 128 * scale;
    if (image) {
      ctx.drawImage(image, Math.round(x - size / 2), Math.round(y - size), Math.round(size), Math.round(size));
    } else {
      ctx.fillStyle = COLORS.red;
      ctx.fillRect(Math.round(x - 16 * scale), Math.round(y - 70 * scale), Math.round(32 * scale), Math.round(70 * scale));
      ctx.fillStyle = COLORS.paper;
      ctx.fillRect(Math.round(x - 10 * scale), Math.round(y - 91 * scale), Math.round(20 * scale), Math.round(20 * scale));
    }
  }

  function drawSelect() {
    const state = engine.state;
    drawStadium(0.34);
    fillBand(0, 0, WIDTH, 110, "rgba(3,16,31,.9)");
    ctx.fillStyle = COLORS.cyan;
    ctx.fillRect(0, 108, WIDTH, 4);
    text("WORLD IC CUP", 40, 31, { size: 14, color: COLORS.cyan });
    text("選擇你的先發球員", 40, 68, { size: 34, color: COLORS.paper });
    text("五位角色各有一項產業技能・選出你的先發", WIDTH - 40, 69, { size: 13, color: COLORS.muted, align: "right" });

    CHARACTERS.forEach((character, index) => {
      const centerX = (index + 0.5) * WIDTH / CHARACTERS.length;
      const selected = state.selectedIndex === index;
      if (selected) {
        ctx.fillStyle = "rgba(255,208,58,.12)";
        ctx.fillRect(centerX - 88, 128, 176, 318);
        drawPixelBracket(centerX - 82, 137, 164, 299, COLORS.gold);
      }
      ctx.save();
      ctx.globalAlpha = selected ? 1 : 0.66;
      drawPlayer(character, centerX, 367, false, selected ? 1.42 : 1.26);
      ctx.restore();
      text(character.name, centerX, 395, { size: selected ? 19 : 16, align: "center", color: selected ? COLORS.gold : COLORS.paper });
      text(character.position, centerX, 421, { size: 12, align: "center", color: selected ? COLORS.paper : COLORS.muted });
    });

    const chosen = CHARACTERS[state.selectedIndex];
    fillBand(0, 458, WIDTH, 82, "rgba(3,16,31,.94)");
    ctx.fillStyle = COLORS.lime;
    ctx.fillRect(0, 458, 8, 82);
    text(`${chosen.position} × ${chosen.icRole}`, 32, 480, { size: 18, color: COLORS.lime });
    text(`技能｜${chosen.skill.name}　${chosen.skill.detail}`, 32, 512, { size: 12, color: COLORS.paper });
    text("確認鍵　開賽", WIDTH - 32, 482, { size: 15, align: "right", color: COLORS.gold });
  }

  function drawChip(object, value) {
    const strong = value > 1;
    const size = value === 5 ? 38 : strong ? 34 : 30;
    ctx.save();
    ctx.translate(Math.round(object.x), Math.round(object.y));
    ctx.fillStyle = "rgba(0,0,0,.35)";
    ctx.fillRect(-size / 2 + 4, -size / 2 + 5, size, size);
    ctx.fillStyle = strong ? COLORS.cyan : COLORS.gold;
    ctx.fillRect(-size / 2, -size / 2, size, size);
    ctx.fillStyle = COLORS.ink;
    ctx.fillRect(-size / 2 + 5, -size / 2 + 5, size - 10, size - 10);
    ctx.fillStyle = strong ? COLORS.cyan : COLORS.gold;
    for (let offset = -10; offset <= 10; offset += 10) {
      ctx.fillRect(-size / 2 - 4, offset - 2, 4, 4);
      ctx.fillRect(size / 2, offset - 2, 4, 4);
    }
    text(`+${value}`, 0, 1, { size: 11, align: "center", color: COLORS.paper, shadow: false });
    ctx.restore();
  }

  function drawBadObject(object, severe) {
    ctx.save();
    ctx.translate(Math.round(object.x), Math.round(object.y));
    if (object.bounced) ctx.rotate(Math.sin(engine.state.frame * 0.5) * 0.2);
    ctx.fillStyle = "rgba(0,0,0,.4)";
    ctx.fillRect(-15, -13, 34, 34);
    ctx.fillStyle = severe ? "#a5153e" : COLORS.red;
    ctx.fillRect(-18, -18, 34, 34);
    ctx.fillStyle = COLORS.paper;
    ctx.fillRect(-10, -10, 5, 5);
    ctx.fillRect(5, -10, 5, 5);
    ctx.fillRect(-8, 3, 16, 4);
    text(severe ? "−5" : "−3", 0, 25, { size: 10, align: "center", color: COLORS.paper });
    ctx.restore();
  }

  function drawRedCard(object) {
    ctx.save();
    ctx.translate(Math.round(object.x), Math.round(object.y));
    ctx.rotate(-0.08);
    ctx.fillStyle = "rgba(0,0,0,.45)";
    ctx.fillRect(-12, -18, 31, 43);
    ctx.fillStyle = COLORS.red;
    ctx.fillRect(-16, -22, 31, 43);
    ctx.fillStyle = COLORS.paper;
    ctx.fillRect(-10, -15, 19, 3);
    text("−10", 0, 3, { size: 10, align: "center", color: COLORS.paper, shadow: false });
    ctx.restore();
  }

  function drawSponge(object) {
    ctx.save();
    ctx.translate(Math.round(object.x), Math.round(object.y));
    ctx.fillStyle = "rgba(0,0,0,.4)";
    ctx.fillRect(-17, -9, 38, 25);
    ctx.fillStyle = COLORS.gold;
    ctx.fillRect(-20, -13, 38, 25);
    ctx.fillStyle = "#c28d22";
    ctx.fillRect(-13, -7, 5, 5);
    ctx.fillRect(4, -5, 6, 4);
    ctx.fillRect(-1, 4, 4, 4);
    ctx.restore();
  }

  function drawTimePickup(object) {
    ctx.save();
    ctx.translate(Math.round(object.x), Math.round(object.y));
    ctx.fillStyle = "rgba(0,0,0,.4)";
    ctx.fillRect(-17, -17, 38, 38);
    ctx.fillStyle = COLORS.cyan;
    ctx.fillRect(-20, -20, 38, 38);
    ctx.fillStyle = COLORS.ink;
    ctx.fillRect(-14, -14, 26, 26);
    ctx.fillStyle = COLORS.paper;
    ctx.fillRect(-2, -10, 4, 11);
    ctx.fillRect(-2, -2, 10, 4);
    text("+5", 0, 24, { size: 10, align: "center", color: COLORS.paper });
    ctx.restore();
  }

  function drawLetter(object) {
    ctx.save();
    ctx.translate(Math.round(object.x), Math.round(object.y));
    const pulse = 2 + Math.round(Math.sin(engine.state.frame * 0.25) * 2);
    ctx.fillStyle = "rgba(65,230,209,.24)";
    ctx.fillRect(-22 - pulse, -22 - pulse, 44 + pulse * 2, 44 + pulse * 2);
    ctx.fillStyle = COLORS.cyan;
    ctx.fillRect(-19, -19, 38, 38);
    ctx.fillStyle = COLORS.ink;
    ctx.fillRect(-15, -15, 30, 30);
    text(object.glyph, 0, 1, { size: 19, align: "center", color: COLORS.gold, shadow: false });
    ctx.restore();
  }

  function drawCharge(object) {
    ctx.save();
    ctx.translate(Math.round(object.x), Math.round(object.y));
    const pulse = 2 + Math.round(Math.sin(engine.state.frame * 0.3) * 2);
    ctx.fillStyle = "rgba(216,255,84,.2)";
    ctx.fillRect(-20 - pulse, -22 - pulse, 40 + pulse * 2, 44 + pulse * 2);
    ctx.fillStyle = COLORS.lime;
    ctx.fillRect(-17, -20, 34, 38);
    ctx.fillStyle = COLORS.ink;
    ctx.fillRect(-12, -15, 24, 28);
    ctx.fillStyle = COLORS.gold;
    ctx.beginPath();
    ctx.moveTo(3, -12);
    ctx.lineTo(-8, 2);
    ctx.lineTo(-1, 2);
    ctx.lineTo(-5, 13);
    ctx.lineTo(9, -4);
    ctx.lineTo(2, -4);
    ctx.closePath();
    ctx.fill();
    text("E", 0, 24, { size: 9, align: "center", color: COLORS.paper });
    ctx.restore();
  }

  function drawObject(object) {
    if (object.kind === "chip-1") drawChip(object, 1);
    else if (object.kind === "chip-3") drawChip(object, 3);
    else if (object.kind === "chip-5") drawChip(object, 5);
    else if (object.kind === "time") drawTimePickup(object);
    else if (object.kind === "defect") drawBadObject(object, false);
    else if (object.kind === "glitch") drawBadObject(object, true);
    else if (object.kind === "red-card") drawRedCard(object);
    else if (object.kind === "sponge") drawSponge(object);
    else if (object.kind === "letter") drawLetter(object);
    else if (object.kind === "charge") drawCharge(object);
  }

  function drawEggProgress(x, y, align = "left", large = false) {
    const state = engine.state;
    const characters = [...EASTER_EGG];
    const progress = characters.map(character => state.collectedLetters.includes(character) ? character : "＿").join(" ");
    text(`彩蛋 ${progress}`, x, y, {
      size: large ? 22 : 13,
      align,
      color: state.eggComplete ? COLORS.gold : COLORS.cyan
    });
  }

  function drawSkillStatus() {
    const state = engine.state;
    const skill = engine.selectedCharacter().skill;
    const active = state.skillTimer > 0;
    const ready = state.skillCooldown <= 0;
    const flashOn = state.skillFlash > 0 && Math.floor(state.skillFlash * 16) % 2 === 0;
    const accent = flashOn ? COLORS.paper : active ? COLORS.lime : ready ? COLORS.gold : COLORS.muted;
    const status = active ? `ACTIVE ${Math.ceil(state.skillTimer)}` : ready ? "READY" : `CD ${Math.ceil(state.skillCooldown)}`;
    const x = 24;
    const y = 78;
    const width = 250;
    fillBand(x, y, width, 40, "rgba(3,16,31,.9)");
    ctx.fillStyle = accent;
    ctx.fillRect(x, y, 4, 40);
    text(`角色｜${skill.name}`, x + 13, y + 12, { size: 10, color: accent, shadow: false });
    text(status, x + width - 10, y + 12, { size: 9, align: "right", color: accent, shadow: false });
    text(skill.detail, x + 13, y + 27, { size: 8, color: COLORS.muted, shadow: false });
    const progress = ready ? 1 : clamp(1 - state.skillCooldown / SKILL_COOLDOWN, 0, 1);
    ctx.fillStyle = "rgba(169,197,207,.28)";
    ctx.fillRect(x + 4, y + 37, width - 4, 3);
    ctx.fillStyle = accent;
    ctx.fillRect(x + 4, y + 37, Math.round((width - 4) * progress), 3);
  }

  function drawRouletteStatus() {
    const state = engine.state;
    const x = 292;
    const y = 78;
    const width = 370;
    const candidate = ROULETTE_SKILLS[state.rouletteCandidate] || ROULETTE_SKILLS[0];
    const active = ROULETTE_SKILLS.find(skill => skill.id === state.rouletteSkillId);
    const display = state.rouletteOn ? candidate : state.rouletteSkillTimer > 0 ? active : null;
    const flashOn = state.rouletteFlash > 0 && Math.floor(state.rouletteFlash * 18) % 2 === 0;
    const accent = flashOn ? COLORS.paper : state.rouletteOn ? COLORS.gold : state.rouletteSkillTimer > 0 ? COLORS.lime : COLORS.cyan;
    const status = state.rouletteOn ? `SPIN ${state.rouletteFramesRemaining}F` :
      state.rouletteSkillTimer > 0 ? `${Math.ceil(state.rouletteSkillTimer)}s` : "AUTO";
    fillBand(x, y, width, 40, "rgba(3,16,31,.9)");
    ctx.fillStyle = accent;
    ctx.fillRect(x, y, 4, 40);
    text(`輪盤｜${display ? `${display.code}・${display.name}` : "等待能量"}`, x + 13, y + 11, {
      size: 10,
      color: accent,
      shadow: false
    });
    text(status, x + width - 10, y + 11, { size: 9, align: "right", color: accent, shadow: false });
    text("ENERGY", x + 13, y + 28, { size: 8, color: COLORS.muted, shadow: false });
    for (let index = 0; index < CHARGE_MAX; index += 1) {
      const cellX = x + 66 + index * 25;
      ctx.fillStyle = index < state.skillCharge ? COLORS.lime : "rgba(169,197,207,.2)";
      ctx.fillRect(cellX, y + 23, 19, 10);
    }
    if (state.rewardSpinPending) {
      text("FREE ×1", x + width - 10, y + 28, { size: 8, align: "right", color: COLORS.gold, shadow: false });
    }
  }

  function drawComboStatus() {
    const state = engine.state;
    const x = 680;
    const y = 78;
    const width = 256;
    const flashOn = state.comboFlash > 0 && Math.floor(state.comboFlash * 18) % 2 === 0;
    const accent = flashOn ? COLORS.paper : state.comboBonus > 0 ? COLORS.gold : COLORS.cyan;
    fillBand(x, y, width, 40, "rgba(3,16,31,.9)");
    ctx.fillStyle = accent;
    ctx.fillRect(x, y, 4, 40);
    text(`COMBO ${String(state.comboCount).padStart(3, "0")}`, x + 13, y + 12, { size: 10, color: accent, shadow: false });
    text(state.comboBonus ? `+${state.comboBonus}%` : "BONUS —", x + width - 10, y + 12, {
      size: 10,
      align: "right",
      color: state.comboBonus ? COLORS.gold : COLORS.muted,
      shadow: false
    });
    for (let index = 0; index < 10; index += 1) {
      ctx.fillStyle = index < state.comboProgress ? accent : "rgba(169,197,207,.2)";
      ctx.fillRect(x + 13 + index * 23, y + 25, 18, 8);
    }
  }

  function drawHud() {
    const state = engine.state;
    fillBand(0, 0, WIDTH, 132, "rgba(3,16,31,.88)");
    ctx.fillStyle = COLORS.cyan;
    ctx.fillRect(0, 130, WIDTH, 3);
    text("SCORE", 24, 20, { size: 10, color: COLORS.muted });
    text(String(state.score).padStart(3, "0"), 24, 47, { size: 28, color: state.score < 0 ? COLORS.red : COLORS.gold });
    text("TIME", WIDTH / 2, 18, { size: 10, align: "center", color: COLORS.muted });
    text(Math.ceil(state.timeLeft).toString().padStart(2, "0"), WIDTH / 2, 47, {
      size: 32,
      align: "center",
      color: state.timeLeft <= 10 ? COLORS.red : COLORS.paper
    });
    text(`PK ${state.pkCorrect}/${state.pkCount}`, WIDTH - 24, 22, { size: 13, align: "right", color: COLORS.paper });
    text(`下一場 ${state.nextPkScore} 分`, WIDTH - 24, 49, { size: 11, align: "right", color: COLORS.muted });
    drawSkillStatus();
    drawRouletteStatus();
    drawComboStatus();
    drawEggProgress(24, 124);

    const effectLabels = [];
    if (state.portalTimer > 0) effectLabels.push(`邊線長傳 ${Math.ceil(state.portalTimer)}`);
    if (state.varSlowTimer > 0) effectLabels.push(`VAR 慢動作 ${Math.ceil(state.varSlowTimer)}`);
    if (state.goalpostTimer > 0) effectLabels.push(`門框效應 ${Math.ceil(state.goalpostTimer)}`);
    if (state.redCardTimer > 0) effectLabels.push(`紅牌 ${Math.ceil(state.redCardTimer)}`);
    if (state.floodActive) effectLabels.push("球場積水");
    if (effectLabels.length) {
      text(effectLabels.join(" ・ "), WIDTH - 24, 124, {
        size: 10,
        align: "right",
        color: state.redCardTimer > 0 || state.floodActive ? COLORS.red : COLORS.lime
      });
    }
  }

  function drawWater() {
    const state = engine.state;
    if (!state.floodActive || state.waterLevel <= 0) return;
    const top = HEIGHT - state.waterLevel;
    ctx.save();
    ctx.globalAlpha = 0.72;
    ctx.fillStyle = COLORS.water;
    ctx.fillRect(0, Math.round(top), WIDTH, HEIGHT - top);
    ctx.fillStyle = "#71d7ff";
    for (let x = -16; x < WIDTH + 32; x += 32) {
      const wave = ((x / 32 + Math.floor(state.frame / 5)) & 1) * 5;
      ctx.fillRect(x, Math.round(top - wave), 22, 5);
    }
    ctx.restore();
    text("積水線", 12, Math.max(220, top - 13), { size: 10, color: COLORS.paper });
  }

  function drawAnnouncement() {
    const state = engine.state;
    if (state.announcementTimer <= 0 || !state.announcement) return;
    const good = state.announcementTone === "good";
    const bad = state.announcementTone === "bad";
    const accent = good ? COLORS.lime : bad ? COLORS.red : COLORS.cyan;
    fillBand(228, 145, 504, state.announcementDetail ? 62 : 45, "rgba(3,16,31,.92)");
    ctx.fillStyle = accent;
    ctx.fillRect(228, 145, 7, state.announcementDetail ? 62 : 45);
    text(state.announcement, WIDTH / 2, state.announcementDetail ? 166 : 167, { size: 19, align: "center", color: accent });
    if (state.announcementDetail) {
      text(state.announcementDetail, WIDTH / 2, 191, { size: 11, align: "center", color: COLORS.paper });
    }
  }

  function drawPlay() {
    const state = engine.state;
    const character = engine.selectedCharacter();
    drawStadium(0.03);
    for (const object of state.objects) drawObject(object);
    ctx.fillStyle = "rgba(0,0,0,.3)";
    ctx.fillRect(Math.round(state.playerX - 27), GROUND_Y - 2, 54, 7);
    drawPlayer(character, state.playerX, GROUND_Y + 3, state.playKickTimer > 0, 1.18);
    drawWater();
    drawHud();
    drawAnnouncement();
  }

  function easeOutCubic(value) {
    return 1 - Math.pow(1 - value, 3);
  }

  function drawGoalOption(side, label, selected, resultState) {
    const x = side === "left" ? 54 : 548;
    const width = 358;
    const y = 242;
    const height = 104;
    const correctReveal = resultState && side === engine.state.pkCorrectSide;
    const wrongReveal = resultState && side === engine.state.pkChoice && side !== engine.state.pkCorrectSide;
    fillBand(x, y, width, height, selected ? "rgba(13,41,69,.96)" : "rgba(3,16,31,.84)");
    ctx.fillStyle = correctReveal ? COLORS.lime : wrongReveal ? COLORS.red : selected ? COLORS.gold : COLORS.muted;
    ctx.fillRect(x, y, 7, height);
    drawPixelBracket(x + 12, y + 11, width - 24, height - 22,
      correctReveal ? COLORS.lime : wrongReveal ? COLORS.red : selected ? COLORS.gold : "rgba(169,197,207,.45)");
    text(side === "left" ? "左球門" : "右球門", side === "left" ? x + 27 : x + width - 27, y + 24, {
      size: 10,
      align: side === "left" ? "left" : "right",
      color: COLORS.muted
    });
    wrapText(label, x + width / 2, y + 58, width - 58, 21, { size: 16, align: "center", color: COLORS.paper });
  }

  function drawPk() {
    const state = engine.state;
    const question = QUESTIONS[state.quizIndex];
    const options = engine.getPkOptions();
    drawStadium(0.5);
    fillBand(0, 0, WIDTH, 194, "rgba(3,16,31,.94)");
    ctx.fillStyle = COLORS.gold;
    ctx.fillRect(0, 191, WIDTH, 4);
    text(`PK 大戰 ${String(state.pkCount).padStart(2, "0")}・名詞對決`, WIDTH / 2, 30, { size: 15, align: "center", color: COLORS.cyan });
    text("這段定義指的是哪一個 IC 產業角色？", WIDTH / 2, 67, { size: 14, align: "center", color: COLORS.muted });
    wrapText(question.definition, WIDTH / 2, 112, 820, 32, { size: 25, align: "center", color: COLORS.paper });

    drawGoalOption("left", options.left, state.pkChoice === "left", state.pkPhase === "result");
    drawGoalOption("right", options.right, state.pkChoice === "right", state.pkPhase === "result");

    const character = engine.selectedCharacter();
    const kicking = state.pkPhase === "kick" || state.pkPhase === "result";
    drawPlayer(character, WIDTH / 2, GROUND_Y + 4, kicking, 1.28);

    const startX = WIDTH / 2 + 31;
    const startY = 449;
    const targetX = state.pkChoice === "right" ? 728 : 232;
    const targetY = 321;
    const progress = state.pkPhase === "choose" ? 0 : easeOutCubic(state.kickProgress);
    const ballX = startX + (targetX - startX) * progress;
    const ballY = startY + (targetY - startY) * progress - Math.sin(progress * Math.PI) * 58;
    ctx.save();
    ctx.translate(ballX, ballY);
    ctx.rotate(progress * 10);
    ctx.fillStyle = COLORS.paper;
    ctx.beginPath();
    ctx.arc(0, 0, 12, 0, Math.PI * 2);
    ctx.fill();
    ctx.fillStyle = COLORS.ink;
    ctx.fillRect(-4, -4, 8, 8);
    ctx.fillRect(-9, 3, 5, 5);
    ctx.fillRect(5, -9, 4, 5);
    ctx.restore();

    if (state.pkPhase === "result") {
      const correct = state.pkResult === "correct";
      fillBand(274, 367, 412, 52, "rgba(3,16,31,.94)");
      text(correct ? "答對！" : "答錯！", 356, 393, { size: 24, align: "center", color: correct ? COLORS.lime : COLORS.red });
      text(state.lastEffect?.name || "", 570, 393, { size: 18, align: "center", color: COLORS.paper });
    } else {
      text(state.pkChoice ? "J / X / BTN 4　踢球確認" : "← → 選擇左或右球門", WIDTH / 2, 505, {
        size: 15,
        align: "center",
        color: state.pkChoice ? COLORS.gold : COLORS.paper
      });
    }
  }

  function drawResult() {
    const state = engine.state;
    const character = engine.selectedCharacter();
    drawStadium(0.7);
    fillBand(0, 0, WIDTH, HEIGHT, "rgba(3,16,31,.67)");
    ctx.fillStyle = state.resultReason === "60 秒完賽" ? COLORS.cyan : COLORS.red;
    ctx.fillRect(0, 0, WIDTH, 8);
    text(state.resultReason === "60 秒完賽" ? "FULL TIME・比賽結束" : "GAME OVER・延賽危機", 52, 52, {
      size: 18,
      color: state.resultReason === "60 秒完賽" ? COLORS.cyan : COLORS.red
    });
    text(state.resultReason, WIDTH - 52, 52, { size: 13, align: "right", color: COLORS.muted });

    drawPlayer(character, 188, 446, false, 1.78);
    text(character.name, 188, 456, { size: 21, align: "center", color: COLORS.gold });
    text(`${character.position}・${character.icRole}`, 188, 486, { size: 11, align: "center", color: COLORS.paper });

    text("FINAL SCORE", 438, 125, { size: 13, color: COLORS.muted });
    text(state.score, 438, 207, { size: 86, color: state.score < 0 ? COLORS.red : COLORS.gold });
    text(`BEST ${state.bestScore}`, 442, 267, { size: 15, color: COLORS.cyan });
    ctx.fillStyle = "rgba(169,197,207,.35)";
    ctx.fillRect(438, 299, 448, 2);
    text(`PK 命中　${state.pkCorrect} / ${state.pkCount}`, 438, 334, { size: 18, color: COLORS.paper });
    text(`答對率　${state.pkCount ? Math.round(state.pkCorrect / state.pkCount * 100) : 0}%`, 690, 334, { size: 18, color: COLORS.paper });
    drawEggProgress(438, 383, "left", true);
    text(state.eggComplete ? "隱藏句完成！" : `還差 ${[...EASTER_EGG].length - state.collectedLetters.length} 個字元`, 438, 416, {
      size: 13,
      color: state.eggComplete ? COLORS.lime : COLORS.muted
    });
    fillBand(410, 455, 500, 58, "rgba(13,41,69,.9)");
    text("SPACE / ENTER / BTN 3　再踢一場", 660, 475, { size: 15, align: "center", color: COLORS.gold });
    text("R 直接重玩・ESC 回選角・BTN 5 重玩", 660, 499, { size: 10, align: "center", color: COLORS.muted });
  }

  function syncDom() {
    const state = engine.state;
    canvas.dataset.gameState = state.mode;
    canvas.dataset.score = String(state.score);
    canvas.dataset.timeLeft = state.timeLeft.toFixed(2);
    canvas.dataset.egg = state.collectedLetters.join("");
    canvas.dataset.energy = String(state.skillCharge);
    canvas.dataset.combo = String(state.comboCount);
    canvas.dataset.comboBonus = String(state.comboBonus);
    canvas.dataset.roulette = state.rouletteOn ? "spinning" : state.rouletteSkillTimer > 0 ? state.rouletteSkillId : "idle";
    const readouts = {
      select: "選角轉播中",
      play: `比賽中・${Math.ceil(state.timeLeft)} 秒`,
      pk: "PK 名詞對決・時間暫停",
      result: "賽後統計"
    };
    const hints = {
      select: "← → 選擇球員・確認鍵開賽",
      play: "← → 移動・短按確認發動角色技能・ENERGY ×5 自動輪盤・長按返回選單",
      pk: "← → 選答案・確認鍵射門",
      result: "確認鍵再玩・長按返回選角"
    };
    if (stateReadout) stateReadout.textContent = readouts[state.mode];
    if (modeHint) modeHint.textContent = hints[state.mode];

    if (state.announcement && state.announcement !== seenAnnouncement) {
      seenAnnouncement = state.announcement;
      if (a11yStatus) a11yStatus.textContent = `${state.announcement} ${state.announcementDetail}`;
    }

    if (state.mode === "result" && previousMode !== "result") {
      try {
        localStorage.setItem("worldIcCupBest", String(state.bestScore));
      } catch {
        // Storage is optional (private browsing / embedded previews may block it).
      }
    }
    previousMode = state.mode;
  }

  function render() {
    ctx.clearRect(0, 0, WIDTH, HEIGHT);
    if (engine.state.mode === "select") drawSelect();
    else if (engine.state.mode === "play") drawPlay();
    else if (engine.state.mode === "pk") drawPk();
    else drawResult();
    syncDom();
  }

  const keyMap = Object.freeze({
    ArrowLeft: "left",
    KeyA: "left",
    ArrowRight: "right",
    KeyD: "right",
    Space: "confirm",
    Enter: "confirm",
    KeyJ: "kick",
    KeyX: "kick",
    Escape: "escape",
    KeyR: "restart"
  });

  addEventListener("keydown", event => {
    const control = keyMap[event.code];
    if (!control) return;
    event.preventDefault();
    engine.command(control, true);
    document.querySelectorAll(`[data-control="${control}"]`).forEach(button => button.classList.add("is-active"));
  });

  addEventListener("keyup", event => {
    const control = keyMap[event.code];
    if (!control) return;
    event.preventDefault();
    engine.command(control, false);
    document.querySelectorAll(`[data-control="${control}"]`).forEach(button => button.classList.remove("is-active"));
  });

  addEventListener("blur", () => {
    engine.releaseAll();
    document.querySelectorAll("[data-control]").forEach(button => button.classList.remove("is-active"));
  });

  document.querySelectorAll("[data-control]").forEach(button => {
    const control = button.dataset.control;
    let longPressTimer = 0;
    let longPressed = false;
    const press = event => {
      event.preventDefault();
      button.setPointerCapture?.(event.pointerId);
      button.classList.add("is-active");
      if (control === "confirm") {
        longPressed = false;
        longPressTimer = window.setTimeout(() => {
          longPressed = true;
          engine.command("menu", true);
          engine.command("menu", false);
          button.classList.add("is-long-press");
        }, 1000);
      } else {
        engine.command(control, true);
      }
      canvas.focus({ preventScroll: true });
    };
    const release = (event, cancelled = false) => {
      event.preventDefault();
      window.clearTimeout(longPressTimer);
      button.classList.remove("is-active");
      button.classList.remove("is-long-press");
      if (control === "confirm") {
        if (!longPressed && !cancelled) {
          engine.command("confirm", true);
          engine.command("confirm", false);
        }
      } else {
        engine.command(control, false);
      }
    };
    button.addEventListener("pointerdown", press);
    button.addEventListener("pointerup", release);
    button.addEventListener("pointercancel", event => release(event, true));
    button.addEventListener("contextmenu", event => event.preventDefault());
  });

  canvas.addEventListener("pointerdown", event => {
    const rect = canvas.getBoundingClientRect();
    const logicalX = (event.clientX - rect.left) * WIDTH / rect.width;
    if (engine.state.mode === "select") {
      engine.selectCharacter(Math.floor(logicalX / (WIDTH / CHARACTERS.length)));
    } else if (engine.state.mode === "pk" && engine.state.pkPhase === "choose") {
      engine.command(logicalX < WIDTH / 2 ? "left" : "right", true);
      engine.command(logicalX < WIDTH / 2 ? "left" : "right", false);
    }
    canvas.focus({ preventScroll: true });
  });

  soundToggle?.addEventListener("click", () => {
    muted = !muted;
    soundToggle.classList.toggle("is-muted", muted);
    soundToggle.textContent = muted ? "×" : "♪";
    soundToggle.setAttribute("aria-label", muted ? "開啟音效" : "關閉音效");
    if (!muted) tone(440, 0.05, 660);
  });

  let previousTime = performance.now();
  function animationFrame(now) {
    const delta = Math.min(0.08, Math.max(0, (now - previousTime) / 1000));
    previousTime = now;
    engine.update(delta);
    if (engine.state.eventSerial !== seenEventSerial) {
      seenEventSerial = engine.state.eventSerial;
      playEventSound(engine.state.lastEvent);
    }
    render();
    requestAnimationFrame(animationFrame);
  }

  loadAssets();
  render();
  requestAnimationFrame(animationFrame);
})();
