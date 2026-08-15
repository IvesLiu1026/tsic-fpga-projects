"use strict";

const fs = require("node:fs");
const path = require("node:path");

const root = path.resolve(__dirname, "..");
const game = fs.readFileSync(path.join(root, "sim/game.js"), "utf8");
const html = fs.readFileSync(path.join(root, "sim/index.html"), "utf8");

function check(condition, message) {
  if (!condition) throw new Error(message);
}

const patternIds = [...game.matchAll(/id: "([A-Z ]+)"/g)].map(match => match[1]);

check(patternIds.length === 10, `expected 10 hand-authored patterns, found ${patternIds.length}`);
check(patternIds.includes("DOUBLE TAP"), "double-jump teaching pattern is missing");
check(patternIds.includes("NIGHT GAUNTLET"), "late-game technical gauntlet is missing");
check(game.includes("g.jumps === 1"), "second-jump gate is missing");
check(game.includes("g.jumps = 2"), "second-jump state is missing");
check(game.includes("g.airFrames >= 4"), "second-jump timing gate is missing");
check(game.includes("slideBuffer = 9"), "landing slide buffer is missing");
check(game.includes('["magnet", "shield", "double"]'), "three-item rotation is missing");
check(game.includes('type: "jelly"'), "edible jelly route type is missing");
check(game.includes('type: "food"'), "energy food type is missing");
check(game.includes("drawJelly(object)"), "jelly renderer is missing");
check(game.includes("drawFood(object)"), "food renderer is missing");
check(game.includes("g.energy = Math.max"), "energy drain is missing");
check(!game.includes('object.type === "coin"'), "legacy coin renderer is still active");
check(game.includes('hazard("pit"'), "pit timing obstacle is missing");
check(game.includes('hazard("sign"'), "slide obstacle is missing");
check(game.includes("canvas.dataset.gameState"), "browser state probe is missing");
check(html.includes("SPACE ×2"), "double-jump control copy is missing");

console.log(`pet-runner smoke OK: ${patternIds.length} patterns, jelly/food/power grammar, double jump`);
