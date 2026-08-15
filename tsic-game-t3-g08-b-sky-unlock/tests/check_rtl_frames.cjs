"use strict";

const assert = require("node:assert/strict");
const fs = require("node:fs");
const path = require("node:path");

const projectRoot = path.resolve(__dirname, "..");
const files =
  process.argv.length > 2
    ? process.argv.slice(2).map((item) => path.resolve(item))
    : [
        "01_locked.ppm",
        "02_unlocked.ppm",
        "03_game_over.ppm",
      ].map((name) =>
        path.join(projectRoot, "art", "rtl-preview", name),
      );

const header = Buffer.from("P6\n640 480\n255\n", "ascii");
const expectedPixels = 640 * 480;
const expectedBytes = header.length + expectedPixels * 3;

function inspect(file) {
  const data = fs.readFileSync(file);
  assert.equal(
    data.length,
    expectedBytes,
    `${path.basename(file)} must contain exactly 640x480 RGB pixels`,
  );
  assert.ok(
    data.subarray(0, header.length).equals(header),
    `${path.basename(file)} has an invalid PPM header`,
  );

  const pixels = data.subarray(header.length);
  let brightPixels = 0;
  let coloredPixels = 0;
  for (let i = 0; i < pixels.length; i += 3) {
    const red = pixels[i];
    const green = pixels[i + 1];
    const blue = pixels[i + 2];
    if (red + green + blue > 360) brightPixels += 1;
    if (Math.max(red, green, blue) - Math.min(red, green, blue) > 40) {
      coloredPixels += 1;
    }
  }
  assert.ok(brightPixels > 500, `${path.basename(file)} is unexpectedly blank`);
  assert.ok(coloredPixels > 500, `${path.basename(file)} lost its game colors`);
  return data;
}

const frames = files.map(inspect);
for (let i = 0; i < frames.length; i += 1) {
  for (let j = i + 1; j < frames.length; j += 1) {
    assert.notDeepEqual(
      frames[i],
      frames[j],
      `${path.basename(files[i])} and ${path.basename(files[j])} must differ`,
    );
  }
}

console.log(
  `PASS: ${files.length} RTL frames are complete, nonblank, colored, and distinct`,
);
