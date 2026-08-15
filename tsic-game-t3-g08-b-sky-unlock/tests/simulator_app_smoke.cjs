"use strict";

const assert = require("node:assert/strict");
const fs = require("node:fs");
const path = require("node:path");
const vm = require("node:vm");
const engine = require("../sim/engine.js");

function makeClassList() {
  const values = new Set();
  return {
    add(...names) {
      for (const name of names) values.add(name);
    },
    remove(...names) {
      for (const name of names) values.delete(name);
    },
    toggle(name, force) {
      if (force === undefined) {
        if (values.has(name)) values.delete(name);
        else values.add(name);
      } else if (force) {
        values.add(name);
      } else {
        values.delete(name);
      }
    },
    contains(name) {
      return values.has(name);
    },
  };
}

function makeElement(dataset = {}) {
  return {
    className: "",
    classList: makeClassList(),
    dataset,
    textContent: "",
    addEventListener() {},
    setPointerCapture() {},
  };
}

function makeGradient() {
  return {
    addColorStop() {},
  };
}

const contextTarget = {
  arc() {},
  beginPath() {},
  clearRect() {},
  closePath() {},
  createLinearGradient: makeGradient,
  createRadialGradient: makeGradient,
  drawImage() {},
  fill() {},
  fillRect() {},
  fillText() {},
  lineTo() {},
  moveTo() {},
  quadraticCurveTo() {},
  restore() {},
  rotate() {},
  save() {},
  scale() {},
  setLineDash() {},
  stroke() {},
  translate() {},
};
const canvasContext = new Proxy(contextTarget, {
  get(target, property) {
    if (property in target) return target[property];
    return undefined;
  },
  set(target, property, value) {
    target[property] = value;
    return true;
  },
});

const canvas = makeElement();
canvas.width = 640;
canvas.height = 480;
canvas.getContext = () => canvasContext;

const selectors = {
  "#game": canvas,
  "#screen-frame": makeElement(),
  "#event-banner": makeElement(),
  "#asset-status": makeElement(),
  "#run-state": makeElement(),
  "#weapon": makeElement(),
  "#hp": makeElement(),
  "#score": makeElement(),
  "#time": makeElement(),
  "#enemies": makeElement(),
  "#shots": makeElement(),
  "#restart": makeElement(),
};
const physicalButtons = [
  makeElement({ button: "left" }),
  makeElement({ button: "right" }),
  makeElement({ button: "action" }),
];
const body = makeElement();
const document = {
  body,
  querySelector(selector) {
    return selectors[selector] || null;
  },
  querySelectorAll(selector) {
    return selector === "[data-button]" ? physicalButtons : [];
  },
};

const loadedSources = [];
class FakeImage {
  constructor() {
    this.listeners = {};
    this.width = 1280;
    this.height = 960;
  }

  addEventListener(type, listener) {
    this.listeners[type] = listener;
  }

  set src(value) {
    loadedSources.push(value);
    const diskPath = path.join(__dirname, "../sim", value);
    queueMicrotask(() => {
      if (fs.existsSync(diskPath)) this.listeners.load?.();
      else this.listeners.error?.();
    });
  }
}

const sandbox = {
  Image: FakeImage,
  SkyUnlockEngine: engine,
  console,
  document,
  performance: { now: () => 0 },
  requestAnimationFrame() {
    return 1;
  },
  setTimeout() {
    return 1;
  },
};
sandbox.window = sandbox;
sandbox.window.addEventListener = () => {};
sandbox.window.setTimeout = sandbox.setTimeout;

vm.createContext(sandbox);
vm.runInContext(
  fs.readFileSync(path.join(__dirname, "../sim/app.js"), "utf8"),
  sandbox,
  { filename: "sim/app.js" },
);

setImmediate(() => {
  assert.equal(physicalButtons.length, 3);
  assert.equal(loadedSources.length, 6);
  assert.equal(new Set(loadedSources).size, 6);
  assert.equal(body.classList.contains("assets-ready"), true);
  assert.equal(selectors["#asset-status"].textContent, "IMAGE ASSETS ONLINE");
  assert.equal(selectors["#asset-status"].classList.contains("ready"), true);
  console.log(
    "PASS: realistic Browser app boots, loads 6 generated assets, and keeps exactly 3 controls",
  );
});
