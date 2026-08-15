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
      } else if (force) values.add(name);
      else values.delete(name);
    },
    contains(name) {
      return values.has(name);
    },
  };
}

function makeElement(dataset = {}) {
  return {
    classList: makeClassList(),
    dataset,
    textContent: "",
    addEventListener() {},
    setAttribute() {},
    setPointerCapture() {},
    focus() {},
  };
}

function makeGradient() {
  return { addColorStop() {} };
}

const contextMethods = {
  arc() {},
  beginPath() {},
  clearRect() {},
  closePath() {},
  createLinearGradient: makeGradient,
  drawImage() {},
  fill() {},
  fillRect() {},
  fillText() {},
  lineTo() {},
  moveTo() {},
  restore() {},
  save() {},
  stroke() {},
};
const context = new Proxy(contextMethods, {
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
canvas.getContext = () => context;

const stage = makeElement();
const assetStatus = makeElement();
const srStatus = makeElement();
const buttons = ["pause", "escape", "left", "down", "select", "up", "right"].map(
  (input) => makeElement({ input }),
);
const body = makeElement();
const selectors = {
  "#game": canvas,
  "#stage": stage,
  "#asset-status": assetStatus,
  "#sr-status": srStatus,
};
const document = {
  body,
  querySelector(selector) {
    return selectors[selector] || null;
  },
  querySelectorAll(selector) {
    return selector === "[data-input]" ? buttons : [];
  },
};

const simDir = path.join(__dirname, "../sim");
const loadedSources = [];
class FakeImage {
  constructor() {
    this.listeners = {};
    this.width = 1254;
    this.height = 1254;
  }

  addEventListener(type, listener) {
    this.listeners[type] = listener;
  }

  set src(value) {
    loadedSources.push(value);
    queueMicrotask(() => {
      const diskPath = path.resolve(simDir, value);
      if (fs.existsSync(diskPath)) this.listeners.load?.();
      else this.listeners.error?.();
    });
  }
}

const sandbox = {
  console,
  document,
  Image: FakeImage,
  DinoGameEngine: engine,
  performance: { now: () => 0 },
  requestAnimationFrame() {
    return 1;
  },
};
sandbox.window = sandbox;
sandbox.window.addEventListener = () => {};
sandbox.window.requestAnimationFrame = sandbox.requestAnimationFrame;

vm.createContext(sandbox);
vm.runInContext(fs.readFileSync(path.join(simDir, "app.js"), "utf8"), sandbox, {
  filename: "sim/app.js",
});

setImmediate(() => {
  assert.deepEqual(loadedSources, [
    "../art/generated/dino-skins-alpha-v1.png",
    "../art/generated/dino-objects-alpha-v1.png",
  ]);
  assert.equal(buttons.length, 7);
  assert.equal(body.classList.contains("assets-ready"), true);
  assert.equal(assetStatus.classList.contains("is-ready"), true);
  assert.equal(assetStatus.textContent, "GPT IMAGE 2 ART ONLINE");
  assert.equal(sandbox.DinoGameApp.getAssetsReady(), true);
  assert.equal(sandbox.DinoGameApp.getState().phase, engine.PHASE.TITLE);
  sandbox.DinoGameApp.update();
  sandbox.DinoGameApp.render();
  console.log("PASS: Dino Game app boots, loads both GPT Image 2 atlases, and renders one frame.");
});
