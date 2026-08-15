"use strict";

const assert = require("assert");
const fs = require("fs");
const vm = require("vm");

const html = fs.readFileSync("sim/index.html", "utf8");
const source = fs.readFileSync("sim/game.js", "utf8");
const actions = [...html.matchAll(/data-action="([^"]+)"/g)].map(match => match[1]);
assert.deepStrictEqual(actions, ["left", "right", "jump", "slide", "phase"]);

const globalListeners = {};
const frequencies = [];
let nextFrame;

const context2d = new Proxy({}, {
  get(target, property) {
    if (!(property in target)) target[property] = () => {};
    return target[property];
  },
  set(target, property, value) { target[property] = value; return true; }
});

const canvas = {
  getContext: () => context2d,
  addEventListener: () => {},
  classList: { add: () => {} }
};
const buttons = actions.map(action => ({
  dataset: { action },
  classList: { add: () => {}, remove: () => {} },
  addEventListener: () => {}
}));

class FakeAudioContext {
  constructor() { this.state = "running"; this.currentTime = 0; this.destination = {}; }
  resume() {}
  createOscillator() {
    const gainNode = { connect: () => gainNode };
    return {
      type: "square",
      frequency: {
        setValueAtTime: value => frequencies.push(value),
        exponentialRampToValueAtTime: () => {}
      },
      connect: () => gainNode,
      start: () => {},
      stop: () => {}
    };
  }
  createGain() {
    const node = {
      gain: { setValueAtTime: () => {}, exponentialRampToValueAtTime: () => {} },
      connect: () => node
    };
    return node;
  }
}

const sandbox = {
  console,
  window: { AudioContext: FakeAudioContext, webkitAudioContext: FakeAudioContext },
  document: {
    querySelector: selector => selector === "#game" ? canvas : { classList: { add: () => {} } },
    querySelectorAll: () => buttons
  },
  localStorage: { getItem: () => null, setItem: () => {} },
  addEventListener: (type, handler) => { globalListeners[type] = handler; },
  requestAnimationFrame: callback => { nextFrame = callback; },
  setTimeout: callback => { callback(); return 1; }
};
sandbox.globalThis = sandbox;
vm.createContext(sandbox);
vm.runInContext(source, sandbox, { filename: "sim/game.js" });

const key = code => globalListeners.keydown({ code, repeat: false, preventDefault: () => {} });
key("KeyW"); // title -> play
key("KeyE"); // buffer BTN5 profile action
nextFrame(1);
nextFrame(18); // one 60 Hz update; phase activation chirps at 260 Hz
assert(frequencies.includes(260), "E key did not activate ECHO PHASE");

console.log("PASS: simulator exposes five controls and E activates ECHO PHASE");
