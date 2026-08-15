"use strict";

const fs = require("node:fs");

const paths = process.argv.slice(2);
if (!paths.length) {
  throw new Error("usage: node tests/verify_rtl_frame.cjs frame.ppm [...]");
}

function countColor(pixels, width, height, roi, expected) {
  const x0 = Math.max(0, roi.x);
  const y0 = Math.max(0, roi.y);
  const x1 = Math.min(width, roi.x + roi.width);
  const y1 = Math.min(height, roi.y + roi.height);
  let count = 0;
  for (let y = y0; y < y1; y += 1) {
    for (let x = x0; x < x1; x += 1) {
      const index = (y * width + x) * 3;
      const color =
        (pixels[index] << 16) |
        (pixels[index + 1] << 8) |
        pixels[index + 2];
      if (color === expected) count += 1;
    }
  }
  return count;
}

function countForeground(pixels, width, height, roi, backgrounds) {
  const x0 = Math.max(0, roi.x);
  const y0 = Math.max(0, roi.y);
  const x1 = Math.min(width, roi.x + roi.width);
  const y1 = Math.min(height, roi.y + roi.height);
  let count = 0;
  for (let y = y0; y < y1; y += 1) {
    for (let x = x0; x < x1; x += 1) {
      const index = (y * width + x) * 3;
      const color =
        (pixels[index] << 16) |
        (pixels[index + 1] << 8) |
        pixels[index + 2];
      if (!backgrounds.has(color)) count += 1;
    }
  }
  return count;
}

function requireColor(path, pixels, width, height, label, roi, color, minimum) {
  const count = countColor(pixels, width, height, roi, color);
  if (count < minimum) {
    throw new Error(
      `${path}: ${label} has ${count} #${color
        .toString(16)
        .padStart(6, "0")} pixels; expected at least ${minimum}`
    );
  }
}

for (const path of paths) {
  const data = fs.readFileSync(path);
  const headerText = data.subarray(0, 80).toString("ascii");
  const match = /^P6\s+(\d+)\s+(\d+)\s+255\s/.exec(headerText);
  if (!match) throw new Error(`${path}: invalid binary PPM header`);
  const width = Number(match[1]);
  const height = Number(match[2]);
  if (width !== 640 || height !== 480) {
    throw new Error(`${path}: ${width}x${height}, expected 640x480`);
  }
  const offset = Buffer.byteLength(match[0], "ascii");
  const pixels = data.subarray(offset);
  if (pixels.length !== width * height * 3) {
    throw new Error(
      `${path}: ${pixels.length} RGB bytes, expected ${width * height * 3}`
    );
  }
  const colors = new Set();
  let black = 0;
  for (let i = 0; i < pixels.length; i += 3) {
    const color = (pixels[i] << 16) | (pixels[i + 1] << 8) | pixels[i + 2];
    colors.add(color);
    if (color === 0) black += 1;
  }
  if (colors.size < 9) {
    throw new Error(`${path}: only ${colors.size} colors; renderer looks empty`);
  }
  if (black > width * height * 0.1) {
    throw new Error(`${path}: ${black} black pixels; active video looks blank`);
  }

  // World scenes need structural evidence, not only a whole-frame color count.
  // Coordinates are physical 640x480 pixels (2x the 320x240 game world).
  const lowerPath = path.toLowerCase();
  if (lowerPath.includes("course")) {
    const lowPlatform = { x: 306, y: 344, width: 160, height: 36 };
    requireColor(
      path,
      pixels,
      width,
      height,
      "low-platform top",
      lowPlatform,
      0x8fffd3,
      450
    );
    requireColor(
      path,
      pixels,
      width,
      height,
      "low-platform body",
      lowPlatform,
      0x7a4930,
      900
    );
  } else if (lowerPath.includes("platform")) {
    const highPlatform = { x: 260, y: 280, width: 132, height: 36 };
    requireColor(
      path,
      pixels,
      width,
      height,
      "high-platform y=144 top",
      highPlatform,
      0x8fffd3,
      350
    );
    requireColor(
      path,
      pixels,
      width,
      height,
      "high-platform body",
      highPlatform,
      0x7a4930,
      700
    );
  } else if (lowerPath.includes("gap")) {
    const wideGap = { x: 304, y: 404, width: 144, height: 76 };
    requireColor(
      path,
      pixels,
      width,
      height,
      "wide-gap void",
      wideGap,
      0x0b1026,
      5000
    );
    requireColor(
      path,
      pixels,
      width,
      height,
      "wide-gap red rim",
      wideGap,
      0xe63946,
      700
    );
  } else if (lowerPath.includes("rain-road")) {
    const backgrounds = new Set([0x0b1026, 0x231942, 0x263b66, 0x182c42]);
    const rainRegions = [
      { x: 568, y: 64, width: 40, height: 40 },
      { x: 80, y: 112, width: 40, height: 40 },
      { x: 172, y: 160, width: 40, height: 40 },
      { x: 260, y: 208, width: 40, height: 40 },
      { x: 352, y: 256, width: 40, height: 40 },
      { x: 444, y: 304, width: 40, height: 40 },
      { x: 484, y: 96, width: 40, height: 40 },
    ];
    const occupiedRain = rainRegions.filter(
      (roi) =>
        countForeground(pixels, width, height, roi, backgrounds) >= 100
    ).length;
    if (occupiedRain < 6) {
      throw new Error(
        `${path}: only ${occupiedRain}/7 rain-item ROIs contain sprite pixels`
      );
    }
    requireColor(
      path,
      pixels,
      width,
      height,
      "road plus collectible",
      { x: 532, y: 380, width: 80, height: 30 },
      0x70c65a,
      40
    );
    requireColor(
      path,
      pixels,
      width,
      height,
      "28x14 aerial obstacle",
      { x: 438, y: 252, width: 80, height: 56 },
      0x6b7a99,
      150
    );
  }

  console.log(
    `PASS: ${path} ${width}x${height}, ${colors.size} colors, ${black} black`
  );
}
