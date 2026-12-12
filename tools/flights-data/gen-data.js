// Flight Times data generator (Krool World Forever, feature "flights").
//
// Bakes Features/FlightTimes/Data.lua from Forever's own tables: the length in yards of every
// flight path between two flight masters, and each flight master's name, place and side (for the
// flight points a character has not discovered yet).
//
//   TaxiPath      ID, FromTaxiNode, ToTaxiNode: one hop of a flight, master to master.
//   TaxiPathNode  PathID, NodeIndex, ContinentID, Loc_0..2 (world x, y, z), Flags, Delay: the points
//                 the gryphon flies through.
//   TaxiNodes     ID, Name_lang, Flags (1 Alliance, 2 Horde): who can fly from a master;
//                 ContinentID, Pos_0, Pos_1: where it stands; CharacterBitNumber: its bit in the
//                 player's known flight points (0: one nobody discovers, such as the Plaguelands
//                 towers' flights, the druids' Nighthaven and Alterac Valley's); ConditionID and
//                 VisibilityConditionID: a player condition the game checks (none on a master in
//                 71309; one that has them is never shown as undiscovered, since only the game can
//                 check it).
//
// Only what Forever flies: a master with no side flag or no flight path is left out entirely. In
// 71309 that drops Forever's unfinished ones (Tidegear Coast and the two Powderfuse Port masters:
// a bit, a mount, no side and no path), the "zzOLD" Riverglades masters, the zeppelins' generic
// target and Zephras Isle's one quest path.
//
// A hop's length is the Catmull-Rom spline through its points (3 steps a segment, as the boats'
// generator measures Boats And Zeppelins' routes), nothing across a map change. The server flies a
// player along that spline at one speed: TrinityCore's FlightPathMovementGenerator smooths the
// path and sets PLAYER_FLIGHT_SPEED, 32 yards a second (warcraft.wiki.gg gives live flights 434%
// of run speed, 30.4). The feature turns yards into seconds with SPEED and then corrects it with
// each character's own timed flights, which also catches Forever's Frequent Flier talent (20%
// faster). A multi-hop flight is the sum of its hops.
//
// Left out: transports (a stop with a Delay), quest and scripted paths (a node that is not a
// flight master either side, or one that flies to itself), and "zzOLD" masters.
//
// Source: wago.tools db2 CSVs for the given build, cached in tools/killvalue-data/cache/<build>
// (git-ignored, shared with the other generators).
//
// Usage:  node tools\flights-data\gen-data.js <build>      e.g. 1.60.1.71309
// run.js fails until the build here matches the API allowlist's, like Skill-Up's data.
"use strict";
const fs = require("fs");
const path = require("path");
const { execFileSync } = require("child_process");

const build = process.argv[2];
if (!/^\d+\.\d+\.\d+\.\d+$/.test(build || "")) {
  console.error("usage: node gen-data.js <build>   (e.g. 1.60.1.71309)");
  process.exit(1);
}
const OUT = path.join(__dirname, "..", "..", "KroolWorldForever", "Features", "FlightTimes", "Data.lua");
const dir = path.join(__dirname, "..", "killvalue-data", "cache", build);
fs.mkdirSync(dir, { recursive: true });

const SPEED = 32; // yards a second: TrinityCore's PLAYER_FLIGHT_SPEED

function splitRow(l) {
  const out = [];
  let cur = "";
  let q = false;
  for (let i = 0; i < l.length; i++) {
    const c = l[i];
    if (q) {
      if (c === '"' && l[i + 1] === '"') {
        cur += '"';
        i++;
      } else if (c === '"') q = false;
      else cur += c;
    } else if (c === '"') q = true;
    else if (c === ",") {
      out.push(cur);
      cur = "";
    } else cur += c;
  }
  out.push(cur);
  return out;
}
function table(name, need) {
  const file = path.join(dir, name + ".csv");
  if (!fs.existsSync(file)) {
    const url = `https://wago.tools/db2/${name}/csv?build=${build}`;
    console.log("downloading " + url);
    execFileSync("curl", ["-sfL", "-o", file, url], { stdio: "inherit" });
  }
  const lines = fs.readFileSync(file, "utf8").split(/\r?\n/).filter(Boolean);
  const head = splitRow(lines.shift());
  for (const n of need) if (!head.includes(n)) throw new Error(`${name}.csv has no ${n} column (wrong build?)`);
  return lines.map((l) => {
    const f = splitRow(l);
    const o = {};
    head.forEach((h, i) => (o[h] = f[i]));
    return o;
  });
}

// Flight masters a faction can use.
const masters = new Map();
for (const r of table("TaxiNodes", ["ID", "Name_lang", "Flags", "ContinentID", "Pos_0", "Pos_1", "CharacterBitNumber", "ConditionID", "VisibilityConditionID"])) {
  if ((+r.Flags & 3) !== 0 && !/^zzOLD/i.test(r.Name_lang)) {
    const learn = +r.CharacterBitNumber > 0 && +r.ConditionID === 0 && +r.VisibilityConditionID === 0;
    masters.set(+r.ID, { name: r.Name_lang, map: +r.ContinentID, x: +r.Pos_0, y: +r.Pos_1, side: +r.Flags & 3, learn });
  }
}

const points = new Map(); // path -> [node]
for (const r of table("TaxiPathNode", ["PathID", "NodeIndex", "ContinentID", "Loc_0", "Loc_1", "Loc_2", "Flags", "Delay"])) {
  const id = +r.PathID;
  if (!points.has(id)) points.set(id, []);
  points.get(id).push({ i: +r.NodeIndex, map: +r.ContinentID, p: [+r.Loc_0, +r.Loc_1, +r.Loc_2], stop: (+r.Flags & 2) !== 0 && +r.Delay > 0 });
}
for (const list of points.values()) list.sort((a, b) => a.i - b.i);

// One step of a Catmull-Rom spline through p[1]..p[2] (p[0] and p[3] steer it), at t in 0..1.
function catmull(p, t) {
  const w = [(-t * t * t + 2 * t * t - t) / 2, (3 * t * t * t - 5 * t * t + 2) / 2, (-3 * t * t * t + 4 * t * t + t) / 2, (t * t * t - t * t) / 2];
  return [0, 1, 2].map((k) => w[0] * p[0][k] + w[1] * p[1][k] + w[2] * p[2][k] + w[3] * p[3][k]);
}
const dist3 = (a, b) => Math.hypot(a[0] - b[0], a[1] - b[1], a[2] - b[2]);

// The spline's length through one map's run of points, its ends doubled, 3 steps a segment.
function splineLength(run) {
  if (run.length < 2) return 0;
  const p = [run[0], ...run, run[run.length - 1]];
  let length = 0;
  for (let i = 1; i < p.length - 2; i++) {
    const four = [p[i - 1], p[i], p[i + 1], p[i + 2]];
    let at = p[i];
    for (let s = 1; s <= 3; s++) {
      const next = catmull(four, s / 3);
      length += dist3(at, next);
      at = next;
    }
  }
  return length;
}

// A path's length: each run of points on one map, nothing across a map change.
function pathLength(list) {
  let total = 0;
  let run = [];
  for (const n of list) {
    if (run.length && n.map !== run[run.length - 1].map) {
      total += splineLength(run.map((x) => x.p));
      run = [];
    }
    run.push(n);
  }
  return total + splineLength(run.map((x) => x.p));
}

const paths = new Map(); // from -> Map(to -> yards)
const used = new Set();
let kept = 0;
const skipped = { notMaster: 0, transport: 0, self: 0, empty: 0 };
for (const r of table("TaxiPath", ["ID", "FromTaxiNode", "ToTaxiNode"])) {
  const from = +r.FromTaxiNode;
  const to = +r.ToTaxiNode;
  const list = points.get(+r.ID) || [];
  if (from === to) skipped.self++;
  else if (!masters.has(from) || !masters.has(to)) skipped.notMaster++;
  else if (list.some((n) => n.stop)) skipped.transport++;
  else if (list.length < 2) skipped.empty++;
  else {
    const yards = Math.round(pathLength(list));
    if (!paths.has(from)) paths.set(from, new Map());
    const prev = paths.get(from).get(to);
    // Two rows for one hop: keep the shorter (the server takes the first; they match where seen).
    if (prev === undefined || yards < prev) paths.get(from).set(to, yards);
    used.add(from);
    used.add(to);
    kept++;
  }
}

const q = (s) => '"' + s.replace(/\\/g, "\\\\").replace(/"/g, '\\"') + '"';
const lines = [];
lines.push(`-- Generated by tools/flights-data/gen-data.js from Forever's TaxiPath, TaxiPathNode and TaxiNodes`);
lines.push(`-- tables (wago.tools, build ${build}). Do not edit by hand: rerun it for a new build.`);
lines.push(`-- paths[from][to] = yards of one flight hop, master to master (TaxiNodes ids). nodes[id] = { name,`);
lines.push(`-- map (continent), x, y (world), side (1 Alliance, 2 Horde, 3 both), learn (a flight point a`);
lines.push(`-- player discovers) }. speed = yards a second, before each character's own timed flights.`);
lines.push(`local _, root = ...`);
lines.push(`local ns = root.Feature("flights")`);
lines.push(``);
lines.push(`ns.data = {`);
lines.push(`\tbuild = "${build}",`);
lines.push(`\tspeed = ${SPEED},`);
lines.push(`\tpaths = {`);
for (const from of [...paths.keys()].sort((a, b) => a - b)) {
  const hops = [...paths.get(from).entries()].sort((a, b) => a[0] - b[0]).map(([to, y]) => `[${to}] = ${y}`);
  lines.push(`\t\t[${from}] = { ${hops.join(", ")} },`);
}
lines.push(`\t},`);
lines.push(`\tnodes = {`);
for (const id of [...used].sort((a, b) => a - b)) {
  const m = masters.get(id);
  lines.push(`\t\t[${id}] = { name = ${q(m.name)}, map = ${m.map}, x = ${m.x.toFixed(1)}, y = ${m.y.toFixed(1)}, side = ${m.side}, learn = ${m.learn} },`);
}
lines.push(`\t},`);
lines.push(`}`);
fs.mkdirSync(path.dirname(OUT), { recursive: true });
fs.writeFileSync(OUT, lines.join("\n") + "\n");
console.log(`wrote ${path.relative(process.cwd(), OUT)}: ${kept} hops from ${paths.size} flight masters, ${used.size} named`);
console.log(`left out: ${JSON.stringify(skipped)}`);
