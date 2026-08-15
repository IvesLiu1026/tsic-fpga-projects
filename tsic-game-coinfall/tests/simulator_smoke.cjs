"use strict";

const fs = require("node:fs");
const path = require("node:path");

const root = path.resolve(__dirname, "..");
const game = fs.readFileSync(path.join(root, "sim/game.js"), "utf8");
const html = fs.readFileSync(path.join(root, "sim/index.html"), "utf8");
const css = fs.readFileSync(path.join(root, "sim/style.css"), "utf8");
const renderer = fs.readFileSync(
  path.join(root, "fpga/src/video/coinfall_renderer.v"), "utf8"
);
const messageRows = fs.readFileSync(
  path.join(root, "fpga/src/assets/message5x7.mem"), "utf8"
).trim().split(/\s+/);

function check(condition, message) {
  if (!condition) throw new Error(message);
}

check(game.includes("const DROP_SLOTS = 8"), "eight-slot rain engine is missing");
check(game.includes("slowActive ? -64 : -88"), "variable first jump is missing");
check(game.includes("slowActive ? -56 : -76"), "variable double jump is missing");
check(game.includes("held.slide && grounded ? 63 : 0"),
  "hold-to-slide behavior is missing");
check(game.includes("game.homeHold >= 44"), "L+R home chord is missing");
check(game.includes("magnetActive"), "magnet attraction path is missing");
check(game.includes("spawnDrop(game.lfsr)"), "drop spawn path is missing");
check(game.includes("0xb600 | (0xd5 ^ (game.frameId & 0xff))"),
  "title timing must vary each run's random seed");
check(game.includes("const FLIGHT_TIME = 420"), "flight bonus timer is missing");
check(game.includes("const LANDING_TIME = 90"), "landing warning is missing");
check(game.includes("PENALTY_REVERSE"), "reverse penalty is missing");
check(game.includes("PENALTY_SLOW"), "slow-jump penalty is missing");
check(game.includes("PENALTY_REPULSE"), "repulse penalty is missing");
check(game.includes("PENALTY_STORM"), "storm penalty is missing");
check(game.includes("OBS_TOWER"), "tower obstacle is missing");
check(game.includes("[56, 96, 136, 176, 216, 176, 136, 96]"),
  "bidirectional flight coin pattern is missing");
check(game.includes("const DROP_REVERSE = 4"),
  "visible reverse pickup is missing");
check(game.includes("const DROP_ENERGY = 3"),
  "visible energy pack is missing");
check(game.includes("const DROP_SLOW = 5"),
  "visible slow pickup is missing");
check(game.includes("const DROP_REPULSE = 6"),
  "visible repulse pickup is missing");
check(game.includes("const DROP_STORM = 7"),
  "visible storm pickup is missing");
check(game.includes("game.penaltyKind = drop.type & 3"),
  "pickup shape must identify the applied penalty");
check(game.includes("game.energy + 20"),
  "energy pack refill is missing");
check(game.includes("game.energy + 14"),
  "flight energy refill is missing");
check(game.includes("spawnRoll < 20") && game.includes("spawnRoll < 28"),
  "expanded reward and penalty distribution is missing");
check(game.includes("DROP_REVERSE + penaltyRoll"),
  "mixed four-way penalty selector is missing");
check(game.includes("8 + gapRoll"),
  "wide opening rain interval is missing");
check(game.includes("(random & 0xff) ^ ((random >> 8) & 0xff)"),
  "rain x position must mix both LFSR bytes");
check(game.includes("24 + verticalRoll"),
  "rain y position must use the wider mixed range");
check(game.includes("(game.frameId & 127) === 127"),
  "energy drain must use the longer 128-frame cadence");
check(game.includes("game.energy - 14"),
  "obstacle damage must preserve the longer run length");
check(game.includes("(game.frameId >> 6) & 3"),
  "rain wind must change often enough to vary the opening");

const browserPatternBlock = game.match(
  /const dropPatterns = \[(.*?)\n  \];/s
)?.[1] || "";
const browserRows = [...browserPatternBlock.matchAll(
  /"([0-9A-F]{8})"/g
)].map(match => match[1]);
check(browserRows.length === 64, "browser must define eight 8x8 drop patterns");

const rtlDropFunction = renderer.match(
  /function \[3:0\] drop_pixel_at;(.*?)endfunction/s
)?.[1] || "";
const rtlRows = [...rtlDropFunction.matchAll(
  /pixels=32'h([0-9A-F]{8})/g
)].map(match => match[1]);
check(rtlRows.length === 64, "RTL must define eight live 8x8 drop patterns");
check(renderer.includes("reg [5:0] index_full;"),
  "fixed-message index must not wrap after 256 logical pixels");
check(!renderer.includes("reg [4:0] index_full;"),
  "five-bit fixed-message index reintroduces right-edge text ghosts");

const liveBrowserKinds = [0, 1, 2, 3, 4, 5, 6, 7];
liveBrowserKinds.forEach(kind => {
  const browserPattern = browserRows.slice(kind * 8, kind * 8 + 8);
  const rtlPattern = rtlRows.slice(kind * 8, kind * 8 + 8);
  check(
    browserPattern.join() === rtlPattern.join(),
    `drop pattern ${kind} differs between browser and RTL`
  );
});

const penaltyPatterns = [4, 5, 6, 7].map(kind =>
  browserRows.slice(kind * 8, kind * 8 + 8).join("")
);
check(new Set(penaltyPatterns).size === 4,
  "penalty silhouettes must all be distinct");
check(penaltyPatterns.every(pattern => /^[0CF]+$/.test(pattern)),
  "penalties must share only the red/shadow palette");
check(/^[0BF]+$/.test(browserRows.slice(16, 24).join("")),
  "flight reward must use only the cyan/shadow palette");
check(/^[0BF]+$/.test(browserRows.slice(24, 32).join("")),
  "energy reward must use only the cyan/shadow palette");
check(
  browserRows.slice(16, 24).join("") !==
    browserRows.slice(24, 32).join(""),
  "flight and energy reward silhouettes must be distinct"
);
check(!game.includes("drop.drift"), "per-drop drift should stay shared");
check(!game.includes("drop.fall"), "per-drop fall speed should stay shared");
check(game.includes("recordScore(game.score)"), "top-three insertion is missing");
check(game.includes("player_pet_4bpp.mem"), "shared FPGA pet ROM is not loaded");
check(game.includes("font5x7.mem"), "shared FPGA font ROM is not loaded");
check(messageRows.length === 2048, "fixed message ROM must contain 2048 rows");
check(!game.includes("RAIN RUN RISK"), "title subtitle should stay removed");
check(!game.includes("PRECISION +"), "precision text should stay ROM-free");
check(!game.includes("for (let x = 0; x < 320; x += 32)"),
  "full-screen red hit grid must stay removed");
check(!game.includes("if (game.invTimer && (game.frameId & 2) === 0) return"),
  "invulnerability must not hide the player");
check(game.includes("game.playerX + 34"),
  "localized impact marker is missing");
check(game.includes("canvas.dataset.gameState"), "browser state probe is missing");
check(html.match(/data-control=/g)?.length === 5, "five browser buttons are required");
check(html.includes("LOCAL TABLE"), "leaderboard surface is missing");
check(css.includes("image-rendering: pixelated"), "pixel scaling is missing");
check(!css.includes("border-radius: 999"), "pill styling should not be present");

console.log("coinfall simulator smoke OK: board-parity logic, ROM assets, five controls");
