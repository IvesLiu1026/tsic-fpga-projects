#!/usr/bin/env node

"use strict";

const fs = require("node:fs");
const path = require("node:path");

const projectDir = path.resolve(__dirname, "..");
const pnrDir = path.join(projectDir, "impl", "pnr");
const synthDir = path.join(projectDir, "impl", "gwsynthesis");
const reportPath = path.join(pnrDir, "hdmi_coin.rpt.txt");
const timingPath = path.join(pnrDir, "hdmi_coin_tr_content.html");
const pnrLogPath = path.join(pnrDir, "hdmi_coin.log");
const synthPath = path.join(synthDir, "hdmi_coin_syn.rpt.html");
const bitstreamPath = path.join(pnrDir, "hdmi_coin.fs");

function readRequired(filePath) {
  if (!fs.existsSync(filePath)) {
    throw new Error(`missing Gowin output: ${path.relative(projectDir, filePath)}`);
  }
  return fs.readFileSync(filePath, "utf8");
}

function requireMatch(text, regex, label) {
  const match = text.match(regex);
  if (!match) {
    throw new Error(`cannot parse ${label}; report format may have changed`);
  }
  return match;
}

function parseResource(report, label) {
  const escaped = label.replace(/[.*+?^${}()|[\]\\]/g, "\\$&");
  const match = requireMatch(
    report,
    new RegExp(`^\\s*${escaped}\\s*\\|\\s*(\\d+)\\/(\\d+)`, "m"),
    `${label} resource`
  );
  return { used: Number(match[1]), total: Number(match[2]) };
}

function sectionBetween(text, startMarker, endMarker, label) {
  const start = text.indexOf(startMarker);
  const end = text.indexOf(endMarker, start + startMarker.length);
  if (start < 0 || end < 0 || end <= start) {
    throw new Error(`cannot parse ${label}; timing report section is missing`);
  }
  return text.slice(start, end);
}

function firstPathSlack(timing, anchor, nextAnchor, label) {
  const section = sectionBetween(timing, anchor, nextAnchor, label);
  const match = requireMatch(
    section,
    /<tr>\s*<td>1<\/td>\s*<td>(-?\d+(?:\.\d+)?)<\/td>/s,
    `${label} worst slack`
  );
  return Number(match[1]);
}

function gate(condition, message, failures) {
  if (!condition) {
    failures.push(message);
  }
}

try {
  const report = readRequired(reportPath);
  const timing = readRequired(timingPath);
  const pnrLog = readRequired(pnrLogPath);
  const synth = readRequired(synthPath);
  readRequired(bitstreamPath);

  const logic = parseResource(report, "Logic");
  const registers = parseResource(report, "Register");
  const cls = parseResource(report, "CLS");
  const ioLogic = parseResource(report, "IOLOGIC");

  const bsramMatch = requireMatch(
    synth,
    /<td class="label">BSRAM<\/td>\s*<td>(\d+)\s*\/\s*(\d+)<\/td>/s,
    "BSRAM resource"
  );
  const bsram = { used: Number(bsramMatch[1]), total: Number(bsramMatch[2]) };

  const setupViolated = Number(
    requireMatch(
      timing,
      /Numbers of Setup Violated Endpoints<\/td>\s*<td>(\d+)<\/td>/s,
      "setup violated endpoints"
    )[1]
  );
  const holdViolated = Number(
    requireMatch(
      timing,
      /Numbers of Hold Violated Endpoints<\/td>\s*<td>(\d+)<\/td>/s,
      "hold violated endpoints"
    )[1]
  );

  const fmaxSection = sectionBetween(
    timing,
    'name="Max_Frequency_Report"',
    'name="Total_Negative_Slack_Report"',
    "maximum frequency"
  );
  const fmaxMatch = requireMatch(
    fmaxSection,
    /<td>(\d+(?:\.\d+)?)\(MHz\)<\/td>\s*<td>(\d+(?:\.\d+)?)\(MHz\)<\/td>/s,
    "pixel-clock constraint and Fmax"
  );
  const clockConstraint = Number(fmaxMatch[1]);
  const fmax = Number(fmaxMatch[2]);

  const tnsSection = sectionBetween(
    timing,
    'name="Total_Negative_Slack_Report"',
    'name="Detail"',
    "total negative slack"
  );
  const tnsRows = [
    ...tnsSection.matchAll(
      /<tr>\s*<td>[^<]+<\/td>\s*<td>(Setup|Hold)<\/td>\s*<td>(-?\d+(?:\.\d+)?)<\/td>\s*<td>\d+<\/td>\s*<\/tr>/gs
    ),
  ];
  if (tnsRows.length === 0) {
    throw new Error("cannot parse TNS rows; report format may have changed");
  }
  const worstTns = Math.min(...tnsRows.map((row) => Number(row[2])));

  const recoverySlack = firstPathSlack(
    timing,
    'name="Recovery_Slack_Table"',
    'name="Removal_Slack_Table"',
    "recovery"
  );
  const removalSlack = firstPathSlack(
    timing,
    'name="Removal_Slack_Table"',
    'name="Setup_Analysis"',
    "removal"
  );

  const failures = [];
  gate(logic.total === 4608 && logic.used <= 4147, `Logic safety gate failed: ${logic.used}/${logic.total}`, failures);
  gate(cls.total === 2304 && cls.used <= 2073, `CLS safety gate failed: ${cls.used}/${cls.total}`, failures);
  gate(bsram.total === 10 && bsram.used <= 8, `BSRAM safety gate failed: ${bsram.used}/${bsram.total}`, failures);
  gate(clockConstraint >= 25.2, `pixel-clock constraint is too low: ${clockConstraint.toFixed(3)} MHz`, failures);
  gate(fmax >= 30, `post-route Fmax safety gate failed: ${fmax.toFixed(3)} MHz`, failures);
  gate(setupViolated === 0, `setup violated endpoints: ${setupViolated}`, failures);
  gate(holdViolated === 0, `hold violated endpoints: ${holdViolated}`, failures);
  gate(worstTns === 0, `TNS is not zero: ${worstTns.toFixed(3)} ns`, failures);
  gate(recoverySlack >= 0, `negative recovery slack: ${recoverySlack.toFixed(3)} ns`, failures);
  gate(removalSlack >= 0, `negative removal slack: ${removalSlack.toFixed(3)} ns`, failures);
  gate(
    pnrLog.includes("Placement and routing completed"),
    "PnR log does not confirm completed placement and routing",
    failures
  );
  gate(
    pnrLog.includes("Bitstream generation completed"),
    "PnR log does not confirm completed bitstream generation",
    failures
  );
  gate(!/\b(?:ERROR|FATAL)\b/i.test(pnrLog), "PnR log contains ERROR or FATAL", failures);

  console.log(
    [
      `Logic ${logic.used}/${logic.total}`,
      `CLS ${cls.used}/${cls.total}`,
      `Register ${registers.used}/${registers.total}`,
      `BSRAM ${bsram.used}/${bsram.total}`,
      `IOLOGIC ${ioLogic.used}/${ioLogic.total}`,
    ].join(" | ")
  );
  console.log(
    [
      `constraint ${clockConstraint.toFixed(3)} MHz`,
      `Fmax ${fmax.toFixed(3)} MHz`,
      `setup ${setupViolated}`,
      `hold ${holdViolated}`,
      `TNS ${worstTns.toFixed(3)} ns`,
      `recovery ${recoverySlack.toFixed(3)} ns`,
      `removal ${removalSlack.toFixed(3)} ns`,
    ].join(" | ")
  );

  if (failures.length > 0) {
    for (const failure of failures) {
      console.error(`FAIL: ${failure}`);
    }
    process.exitCode = 1;
  } else {
    console.log("PASS: Gowin resource, timing, P&R, and bitstream gates");
  }
} catch (error) {
  console.error(`FAIL: ${error.message}`);
  process.exitCode = 1;
}
