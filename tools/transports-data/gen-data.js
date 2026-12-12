// Builds KroolWorldForever/Features/Transports/Data.lua from Forever's TaxiPathNode and TaxiNodes
// tables: where every boat and zeppelin stops, how long it waits there, and the flight master
// beside the dock, which names the town and says whose town it is.
//
//   Invoke-WebRequest "https://wago.tools/db2/TaxiPathNode/csv?build=1.60.1.71139" -OutFile tpn.csv
//   Invoke-WebRequest "https://wago.tools/db2/TaxiNodes/csv?build=1.60.1.71139" -OutFile tn.csv
//   node tools/transports-data/gen-data.js tpn.csv 1.60.1.71139 tn.csv
//
// A transport rides a taxi path like a flight does. Its stops are the nodes with the stop flag (2)
// and a Delay: the seconds it waits at the dock. A flight path has none. TaxiPathNode columns
// used: PathID, NodeIndex, ContinentID, Loc_0..2 (world x, y, z), Flags, Delay.
//
// The transports' own TaxiNodes rows say nothing of use ("Transport, Menethil Ships", no faction,
// and Forever's new paths have none). A flight master's row does: Name_lang ("Booty Bay,
// Stranglethorn"), Pos_0..1, ContinentID and Flags (1 Alliance, 2 Horde). A stop takes the town of
// the nearest flight master within TOWN yards. Its side is the one side every flight master in
// that range belongs to; a town with both (Booty Bay, Ratchet) has none.
//
// Round trip (`trip`, seconds): the path's length at a transport's speed, plus every wait. A
// transport's speed is in no client table; it is the server's GameObject template (moveSpeed 30,
// accelRate 1 for all eight classic transports in cmangos classic-db, boats and zeppelins alike).
// The timing is TrinityCore's TransportMgr::GeneratePath: Catmull-Rom lengths (3 steps a segment)
// between nodes, none across a map change; from stop to stop it speeds up at 1 yard/s/s to 30
// yards/s and slows the same way, so a leg of D yards takes D/30 + 30 s (2 * sqrt(D) when it is too
// short to reach full speed). Checked on build 71139: all eight classic paths come within 0.3 s of
// classic-db's `transports.period` (CLASSIC below; the run prints each). Forever's five new paths
// assume the same speed: an estimate until someone times one.
//
// What the tables cannot say: whether the server runs a path, how fast Forever's own transports
// sail, and who may ride. A route that turns out not to exist goes in SKIP below, with the date and
// who saw it.
const fs = require("fs");
const path = require("path");

const [csvPath, build, nodesPath] = process.argv.slice(2);
if (!csvPath || !build || !nodesPath) {
  console.error("usage: node gen-data.js <TaxiPathNode.csv> <build, e.g. 1.60.1.71139> <TaxiNodes.csv>");
  process.exit(1);
}

// Paths left out on purpose: { [PathID]: "why" }.
const SKIP = {
  // Classic's direct Menethil - Auberdine boat. Its docks are 11167's, and the owner rides that
  // boat as one loop, Auberdine - Menethil - Southshore - Auberdine (2026-12-11): 11167 replaced it.
  295: "replaced by 11167, the loop through Southshore (owner, 2026-12-11)",
};

const SAME_STOP = 30; // yards: one dock listed twice on a path (a round trip's start and end)
const TOWN = 550; // yards: a flight master this close names the dock's town
const SPEED = 30; // yards a second, at full speed
const ACCEL = 1; // yards a second, each second
const CLASSIC = { 241: 350818, 285: 303463, 292: 329313, 293: 316251, 295: 295579, 301: 333044, 302: 356284, 303: 317038 }; // classic-db transports.period, ms

// A dock farther than TOWN from its town's flight master: { path, continent, name (TaxiNodes) }.
const TOWN_BY_HAND = [
  // Stormwind's harbor, 884 yards from the flight master. The owner named the route, 2026-11-18.
  { path: 11616, continent: 0, name: "Stormwind, Elwynn" },
];

// A CSV with quoted fields (TaxiNodes names hold commas).
function readCsv(file) {
  const text = fs.readFileSync(file, "utf8");
  const rows = [];
  let row = [];
  let cur = "";
  let quoted = false;
  for (let i = 0; i < text.length; i++) {
    const c = text[i];
    if (quoted) {
      if (c === '"' && text[i + 1] === '"') {
        cur += '"';
        i++;
      } else if (c === '"') quoted = false;
      else cur += c;
    } else if (c === '"') quoted = true;
    else if (c === ",") {
      row.push(cur);
      cur = "";
    } else if (c === "\n") {
      row.push(cur);
      rows.push(row);
      row = [];
      cur = "";
    } else if (c !== "\r") cur += c;
  }
  if (cur !== "" || row.length) {
    row.push(cur);
    rows.push(row);
  }
  const header = rows.shift();
  const col = (name) => {
    const i = header.indexOf(name);
    if (i < 0) throw new Error(path.basename(file) + " has no column " + name);
    return i;
  };
  return { rows: rows.filter((r) => r.length === header.length), col };
}

// Flight masters: the rows a faction can fly from. "zzOLD" rows are leftovers.
const tn = readCsv(nodesPath);
const N = { name: tn.col("Name_lang"), x: tn.col("Pos_0"), y: tn.col("Pos_1"), id: tn.col("ID"), continent: tn.col("ContinentID"), flags: tn.col("Flags") };
const masters = tn.rows
  .map((r) => ({ id: +r[N.id], name: r[N.name], continent: +r[N.continent], x: +r[N.x], y: +r[N.y], side: +r[N.flags] & 3 }))
  .filter((n) => n.side !== 0 && !/^zzOLD/i.test(n.name));

const tpn = readCsv(csvPath);
const C = {
  path: tpn.col("PathID"),
  index: tpn.col("NodeIndex"),
  continent: tpn.col("ContinentID"),
  x: tpn.col("Loc_0"),
  y: tpn.col("Loc_1"),
  z: tpn.col("Loc_2"),
  flags: tpn.col("Flags"),
  delay: tpn.col("Delay"),
  arrival: tpn.col("ArrivalEventID"),
  departure: tpn.col("DepartureEventID"),
};

const byPath = new Map();
for (const f of tpn.rows) {
  const node = {
    path: +f[C.path],
    index: +f[C.index],
    continent: +f[C.continent],
    x: +f[C.x],
    y: +f[C.y],
    z: +f[C.z],
    flags: +f[C.flags],
    event: +f[C.arrival] !== 0 || +f[C.departure] !== 0,
    wait: +f[C.delay],
    stop: (+f[C.flags] & 2) !== 0 && +f[C.delay] > 0,
  };
  if (!byPath.has(node.path)) byPath.set(node.path, []);
  byPath.get(node.path).push(node);
}

// One step of a Catmull-Rom spline through p[1]..p[2] (p[0] and p[3] steer it), at t in 0..1.
function catmull(p, t) {
  const w = [(-t * t * t + 2 * t * t - t) / 2, (3 * t * t * t - 5 * t * t + 2) / 2, (-3 * t * t * t + 4 * t * t + t) / 2, (t * t * t - t * t) / 2];
  return [0, 1, 2].map((k) => w[0] * p[0][k] + w[1] * p[1][k] + w[2] * p[2][k] + w[3] * p[3][k]);
}
const dist3 = (a, b) => Math.hypot(a[0] - b[0], a[1] - b[1], a[2] - b[2]);

// The length of each segment of a spline through points, its ends doubled, 3 steps a segment.
function segments(points) {
  const p = [points[0], ...points, points[points.length - 1]];
  const out = [];
  for (let i = 1; i < p.length - 2; i++) {
    const four = [p[i - 1], p[i], p[i + 1], p[i + 2]];
    let at = p[i];
    let length = 0;
    for (let s = 1; s <= 3; s++) {
      const next = catmull(four, s / 3);
      length += dist3(at, next);
      at = next;
    }
    out.push(length);
  }
  return out;
}

// Seconds to sail one leg of D yards from a standstill to a standstill.
function leg(d) {
  const ramp = (0.5 * SPEED * SPEED) / ACCEL; // yards to reach full speed
  return d >= 2 * ramp ? d / SPEED + SPEED / ACCEL : 2 * Math.sqrt(d / ACCEL);
}

// A path's round trip in seconds: TransportMgr::GeneratePath's key frames (a map change drops the
// node at it and the one after, and marks the frame before as a jump of no length), then every leg
// between stops (flag 2) plus every stop's Delay.
function roundTrip(nodes) {
  const frames = [];
  let jumping = false;
  nodes.forEach((n, i) => {
    if (jumping) {
      jumping = false;
      return;
    }
    if (i !== nodes.length - 1 && (n.flags & 1 || n.continent !== nodes[i + 1].continent)) {
      frames[frames.length - 1].jump = true;
      jumping = true;
    } else frames.push({ n, at: [n.x, n.y, n.z], stop: (n.flags & 2) !== 0 });
  });
  if (frames.length >= 2 && !frames[0].stop && !frames[0].n.event) frames.shift();
  if (frames.length >= 2 && !frames[frames.length - 1].stop && !frames[frames.length - 1].n.event) frames.pop();
  frames[frames.length - 1].jump = true; // the last frame back to the first, always
  for (const f of frames) f.d = 0;
  let start = 0;
  for (let i = 1; i < frames.length; i++) {
    if (frames[i - 1].jump || i + 1 === frames.length) {
      const end = frames[i - 1].jump ? i : i + 1;
      const lengths = segments(frames.slice(start, end).map((f) => f.at));
      for (let j = start + 1; j < end; j++) frames[j].d = lengths[j - start - 1];
      start = i;
    }
  }
  const stops = frames.map((f, i) => (f.stop ? i : -1)).filter((i) => i >= 0);
  let total = 0;
  for (let s = 0; s < stops.length; s++) {
    const from = stops[s];
    const to = stops[(s + 1) % stops.length];
    let d = 0;
    for (let j = (from + 1) % frames.length; ; j = (j + 1) % frames.length) {
      d += frames[j].d;
      if (j === to) break;
    }
    total += leg(d) + frames[to].n.wait;
  }
  return total;
}

// The town a stop stands in, and whose it is.
function townOf(stop) {
  const near = masters
    .filter((m) => m.continent === stop.continent)
    .map((m) => ({ m, d: Math.hypot(m.x - stop.x, m.y - stop.y) }))
    .sort((a, b) => a.d - b.d);
  const hand = TOWN_BY_HAND.find((h) => h.path === stop.path && h.continent === stop.continent);
  if (hand) {
    const m = masters.find((n) => n.name === hand.name);
    if (!m) throw new Error("TOWN_BY_HAND: TaxiNodes has no flight master named " + hand.name);
    return { node: m.id, name: m.name, side: masters.filter((n) => n.name === hand.name).reduce((s, n) => s | n.side, 0) };
  }
  const close = near.filter((o) => o.d <= TOWN);
  if (close.length === 0) return null;
  return { node: close[0].m.id, name: close[0].m.name, side: close.reduce((s, o) => s | o.m.side, 0) };
}

const routes = [];
for (const id of [...byPath.keys()].sort((a, b) => a - b)) {
  if (SKIP[id]) continue;
  const nodes = byPath.get(id).sort((a, b) => a.index - b.index);
  const trip = roundTrip(nodes); // before the merge below adds one wait into another
  const stops = [];
  for (const n of nodes) {
    if (!n.stop) continue;
    const seen = stops.find((s) => s.continent === n.continent && Math.hypot(s.x - n.x, s.y - n.y) < SAME_STOP);
    if (seen) seen.wait += n.wait; // a round trip's start and end: one wait, split in two
    else stops.push(n);
  }
  if (stops.length >= 2) routes.push({ id, stops, trip: Math.round(trip) }); // one stop is not a trip (Naxxramas' path)
}

// The check on the timing: the classic paths against the classic server's own round trips.
for (const r of routes) {
  if (!CLASSIC[r.id]) continue;
  const classic = CLASSIC[r.id] / 1000;
  const off = Math.abs(r.trip - classic);
  console.log(`path ${r.id}: round trip ${r.trip} s, classic server ${classic.toFixed(1)} s${off > 2 ? "  <-- differs: did the path change?" : ""}`);
}

const num = (v) => String(Math.round(v * 10) / 10);
const str = (v) => '"' + v.replace(/\\/g, "\\\\").replace(/"/g, '\\"') + '"';
const SIDE = { 1: "A", 2: "H" };
const out = [];
out.push("-- Generated by tools/transports-data/gen-data.js from Forever's TaxiPathNode and TaxiNodes");
out.push(`-- (wago.tools, build ${build}). Do not edit by hand.`);
out.push("-- routes[n] = { path = the taxi path the transport rides, trip = its round trip in seconds,");
out.push("--   stops = { { continent, x, y, z, wait =, node =, town =, side = }, ... } }");
out.push("-- trip: the path at the classic transports' speed (30 yards a second, gaining and losing 1 yard");
out.push("-- a second each second) plus every wait. The classic paths match the classic server's own.");
out.push("-- A stop is where it waits at a dock, in world coordinates. z is the deck's height: sea level");
out.push("-- for a boat, a tower's for a zeppelin. wait: the seconds it stays. node: the flight master");
out.push("-- beside the dock (TaxiNodes id), town: that flight master's town in English, for when the");
out.push('-- client names none. side: "A" or "H" when every flight master there is that side\'s.');
out.push("");
out.push("local _, root = ...");
out.push('local ns = root.Feature("transports")');
out.push("");
out.push("ns.Data = {");
out.push(`\tbuild = "${build}",`);
out.push("\troutes = {");
let towns = 0;
for (const r of routes) {
  out.push(`\t\t{ path = ${r.id}, trip = ${r.trip}, stops = {`);
  for (const s of r.stops) {
    const fields = [s.continent, num(s.x), num(s.y), num(s.z), `wait = ${s.wait}`];
    const town = townOf(s);
    if (town) {
      towns++;
      fields.push(`node = ${town.node}`, `town = ${str(town.name.split(",")[0].trim())}`);
      if (SIDE[town.side]) fields.push(`side = "${SIDE[town.side]}"`);
    }
    out.push(`\t\t\t{ ${fields.join(", ")} },`);
  }
  out.push("\t\t} },");
}
out.push("\t},");
out.push("}");
out.push("");

const target = path.join(__dirname, "..", "..", "KroolWorldForever", "Features", "Transports", "Data.lua");
fs.mkdirSync(path.dirname(target), { recursive: true });
fs.writeFileSync(target, out.join("\n"));
const total = routes.reduce((n, r) => n + r.stops.length, 0);
console.log(`wrote ${routes.length} routes, ${total} stops (${towns} with a town) to ${target}`);
