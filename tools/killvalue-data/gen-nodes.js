// Kill Value node data generator (Krool World Forever, feature "killvalue").
//
// Bakes Features/KillValue/Nodes.lua: the expected yield of every herb, mining vein, fishing pool and
// loot object (Un'Goro's power crystals and dirt piles, 0.59.0), keyed by the name its world tooltip shows. Loot comes from the cmangos classic-db vanilla
// world database (the same "Era baseline" as Data.lua), less the drops
// nothing else backs (checked.js); the skill a node needs comes from
// Forever's own Lock table for the given build (wago.tools db2 CSV, cached in
// tools/killvalue-data/cache/<build>, git-ignored).
//
// Usage:  node tools\killvalue-data\gen-nodes.js <build>      e.g. 1.60.1.70959
//
// Per node:
//  * gameobject type 3 (chest): data0 lock, data1 loot, data4..data5 successful opens. Veins
//    open 2 to 4 times (cmangos: the minimum is certain, each further mine is a roll), herbs once.
//  * gameobject type 25 (fishing hole): data1 loot, data2..data3 catches, data4 lock.
//  * expected quantity per node = loot expanded (same rules as gen-data.js) x average opens.
//  * Lock rows of type 2 (skill) with index 2 = Herbalism, 3 = Mining give the kind and the
//    skill. A chest whose lock says neither is not a node (lockboxes, quest objects).
//  * Several templates share one name (Copper Vein has five). They are averaged, weighted by
//    their spawns in the world database; a name with no spawns averages its templates evenly.
//  * What Forever added to herbs and veins (0.71.0; Pyrite, Frilled Lichen, herb seeds): AllTheThings' gathering lists say
//    which node gives it, EG Link's logs how many a pick or a mine, over every node ATT lists the item on (one node alone
//    has few logs, and the ones with many agree). Logged under SEEN times: named in Nodes.added, no chance, not valued.
//  * Herbs and veins only Forever has (0.72.0): the same two sources, per open (see foreverNodes below).
//  * Nodes whose loot is only quest items are dropped (quest gatherables such as Doom Weed).
//  * Loot objects (kind O): a chest-type object in the open world (Eastern Kingdoms or Kalimdor) that
//    anyone can open, its lock only Open-type slots with no skill (or no lock at all): no Lockpicking,
//    no key. World tooltips carry no GUID (the 0.50.0 probe: 590 matches by name, 0 with a GUID), so a
//    name must mean one yield: a name whose templates yield different loot (Solid Chest, Battered
//    Chest: one name, many zone levels) is left out. A name a herb, vein or pool has stays that node.
"use strict";
const fs = require("fs");
const path = require("path");
const { execFileSync } = require("child_process");
const { load, SOURCE_NAME, CREDIT } = require("./checked");
const S = require("../lootbrowser-data/sources");

const build = process.argv[2];
if (!/^\d+\.\d+\.\d+\.\d+$/.test(build || "")) {
  console.error("usage: node gen-nodes.js <build>   (e.g. 1.60.1.70959)");
  process.exit(1);
}
const OUT = path.join(__dirname, "..", "..", "KroolWorldForever", "Features", "KillValue", "Nodes.lua");

// ---- Forever's Lock table --------------------------------------------------
function lockTable() {
  const dir = path.join(__dirname, "cache", build);
  fs.mkdirSync(dir, { recursive: true });
  const file = path.join(dir, "Lock.csv");
  if (!fs.existsSync(file)) {
    const url = `https://wago.tools/db2/Lock/csv?build=${build}`;
    console.log("downloading " + url);
    execFileSync("curl", ["-sfL", "-o", file, url], { stdio: "inherit" });
  }
  const lines = fs.readFileSync(file, "utf8").split(/\r?\n/).filter(Boolean);
  const head = lines.shift().split(",");
  if (head[0] !== "ID" || !head.includes("Skill_0")) throw new Error("Lock.csv: unexpected header (wrong build?)");
  const col = (name) => head.indexOf(name);
  const locks = new Map();
  for (const line of lines) {
    const f = line.split(",");
    const slots = [];
    for (let i = 0; i < 8; i++) {
      slots.push({ index: +f[col("_Index_" + i)], skill: +f[col("Skill_" + i)], type: +f[col("Type_" + i)] });
    }
    locks.set(+f[0], slots);
  }
  return locks;
}
const locks = lockTable();
console.log("Lock rows (" + build + "):", locks.size);

// ---- Forever's Item table: which items are quest items there (class 12) ------------------------
// Forever made some ores quest items: Incendicite Ore and Indurium Ore are trade goods in 1.12 and
// class 12 at 71139, so their veins read "0c" until 0.28.3.
function foreverQuestItems() {
  const file = path.join(__dirname, "cache", build, "Item.csv");
  if (!fs.existsSync(file)) {
    const url = `https://wago.tools/db2/Item/csv?build=${build}`;
    console.log("downloading " + url);
    execFileSync("curl", ["-sfL", "-A", "Mozilla/5.0", "-o", file, url], { stdio: "inherit" });
  }
  const lines = fs.readFileSync(file, "utf8").split(/\r?\n/).filter(Boolean);
  const head = lines.shift().split(",");
  const iId = head.indexOf("ID"), iC = head.indexOf("ClassID");
  if (iId < 0 || iC < 0) throw new Error("Item.csv: unexpected header (wrong build?)");
  const out = new Set();
  for (const line of lines) {
    const f = line.split(",");
    if (+f[iC] === 12) out.add(+f[iId]);
  }
  return out;
}
const foreverQuest = foreverQuestItems();
console.log("Forever quest items (" + build + "):", foreverQuest.size);

// ---- Forever's ItemSparse: binding and vendor price, for loot objects (0.59.0) ------------------
// Kill Value prices an unbound Quest-class item like any other (0.49.4: the Map Fragments sell at
// auction; Un'Goro's power crystals and soil are Quest-class and unbound too), so a loot object keeps
// such items. A bind-on-pickup item with no vendor price can never be sold, so it is dropped.
function csvFields(line) {
  const out = [];
  let cur = "", quoted = false;
  for (let i = 0; i < line.length; i++) {
    const ch = line[i];
    if (ch === '"') { if (quoted && line[i + 1] === '"') { cur += '"'; i++; } else quoted = !quoted; }
    else if (ch === "," && !quoted) { out.push(cur); cur = ""; }
    else cur += ch;
  }
  out.push(cur);
  return out;
}
function foreverSparse() {
  const file = path.join(__dirname, "cache", build, "ItemSparse.csv");
  if (!fs.existsSync(file)) {
    const url = `https://wago.tools/db2/ItemSparse/csv?build=${build}`;
    console.log("downloading " + url);
    execFileSync("curl", ["-sfL", "-A", "Mozilla/5.0", "-o", file, url], { stdio: "inherit" });
  }
  const lines = fs.readFileSync(file, "utf8").split(/\r?\n/).filter(Boolean);
  const head = csvFields(lines.shift());
  const iId = head.indexOf("ID"), iB = head.indexOf("Bonding"), iS = head.indexOf("SellPrice"), iQ = head.indexOf("OverallQualityID");
  if (iId < 0 || iB < 0 || iS < 0 || iQ < 0) throw new Error("ItemSparse.csv: unexpected header (wrong build?)");
  const out = new Map();
  for (const line of lines) {
    const f = csvFields(line);
    out.set(+f[iId], { bond: +f[iB], sell: +f[iS], quality: +f[iQ] });
  }
  return out;
}
const sparse = foreverSparse();
console.log("Forever ItemSparse rows (" + build + "):", sparse.size);

const LOCK_KIND = { 2: "H", 3: "M" }; // LockType: 2 Herbalism, 3 Mining
function lockKind(lockId) {
  for (const s of locks.get(lockId) || []) {
    if (s.type === 2 && LOCK_KIND[s.index]) return { kind: LOCK_KIND[s.index], skill: s.skill };
  }
  return null;
}
// LockTypes anyone opens with no skill: 5 Open, 6 Treasure, 10 Quick Open, 12 Open Tinkering, 13 Open
// Kneeling, 17 Slow Open. A lock with any other slot (1 Lockpicking, 15 Gahz'ridian, a key) is not open.
const OPEN_TYPES = new Set([5, 6, 10, 12, 13, 17]);
function openLock(lockId) {
  if (lockId === 0) return true;
  const slots = (locks.get(lockId) || []).filter((s) => s.type !== 0);
  return slots.length > 0 && slots.every((s) => s.type === 2 && OPEN_TYPES.has(s.index) && s.skill === 0);
}
const WORLD_MAPS = new Set([0, 1]); // Eastern Kingdoms, Kalimdor

// ---- world database ---------------------------------------------------------
const { columns, rows, loadLoot } = load();
const goLoot = loadLoot("gameobject_loot_template");
const refLoot = loadLoot("reference_loot_template");

// Expected quantity per item for one processing of a template, references flattened.
// Same rules as gen-data.js (cmangos LootMgr).
function expand(entries, depth) {
  const items = new Map();
  const add = (k, v) => items.set(k, (items.get(k) || 0) + v);
  const hit = (row, p) => {
    if (p <= 0) return;
    if (row.minOrRef < 0) {
      const sub = refLoot.get(-row.minOrRef);
      if (!sub || depth > 8) return;
      const times = Math.max(1, row.max);
      for (const [it, q] of expand(sub, depth + 1)) add(it, p * times * q);
    } else add(row.item, p * (row.minOrRef + row.max) / 2);
  };
  const groups = new Map();
  for (const row of entries) {
    if (row.chance < 0) continue; // quest-conditional
    if (row.group === 0) {
      if (row.chance > 0) hit(row, Math.min(row.chance, 100) / 100);
    } else {
      if (!groups.has(row.group)) groups.set(row.group, []);
      groups.get(row.group).push(row);
    }
  }
  for (const g of groups.values()) {
    let used = 0;
    const equal = [];
    for (const row of g) {
      if (row.chance > 0) {
        const p = Math.min(row.chance / 100, Math.max(0, 1 - used));
        used += p;
        hit(row, p);
      } else equal.push(row);
    }
    if (equal.length && used < 1) for (const row of equal) hit(row, (1 - used) / equal.length);
  }
  return items;
}

const spawns = new Map();
const worldSpawns = new Map(); // spawns in the open world only, for loot objects
const gc = columns("gameobject");
for (const r of rows("gameobject")) {
  spawns.set(+r[gc.id], (spawns.get(+r[gc.id]) || 0) + 1);
  if (WORLD_MAPS.has(+r[gc.map])) worldSpawns.set(+r[gc.id], (worldSpawns.get(+r[gc.id]) || 0) + 1);
}

const iti = columns("item_template");
const itemRows = new Map();
for (const r of rows("item_template")) itemRows.set(+r[iti.entry], r);
const isQuest = (id) => {
  const r = itemRows.get(id);
  return !r || +r[iti.class] === 12 || +r[iti.bonding] === 4 || foreverQuest.has(id);
};
// A loot object's item counts when it can be sold or traded: Kill Value's own rule at run time (a
// Quest-class item is a quest item only when bound), read from Forever's tables.
const objectKeeps = (id) => {
  const r = itemRows.get(id), sp = sparse.get(id);
  if (!r || +r[iti.bonding] === 4) return false;
  if (sp) {
    if (foreverQuest.has(id) && sp.bond !== 0) return false;
    if (sp.bond === 1 && sp.sell === 0) return false;
    return true;
  }
  return +r[iti.class] !== 12;
};
const keeps = (kind) => (kind === "O" ? objectKeeps : (id) => !isQuest(id));

const avgOpens = (min, max) => {
  if (max < min) max = min;
  return Math.max(1, (min + max) / 2);
};

// cmangos templates whose loot id is another object's: "School of Fish" (180184) is a fishing pool
// (type 25) pointing at loot 1415, which is Peacebloom's own herb loot (item 2447 only), so it read
// "Peacebloom x20 per pool". The source has no fish loot for it, so it is left out.
const BAD_TEMPLATES = new Set([180184]);

const gi = columns("gameobject_template");
const byName = new Map(); // name -> { kind, skill, templates: [{entry, weight, opens, items}] }
const objects = new Map(); // loot objects by name, joined below
let skipped = 0;
for (const r of rows("gameobject_template")) {
  if (BAD_TEMPLATES.has(+r[gi.entry])) continue;
  const type = +r[gi.type];
  const d = (i) => +r[gi["data" + i]];
  let kind, skill, lootId, opens;
  if (type === 3) {
    const k = lockKind(d(0));
    if (k) {
      kind = k.kind; skill = k.skill;
    } else if (openLock(d(0)) && worldSpawns.get(+r[gi.entry])) {
      kind = "O"; skill = 0;
    } else continue;
    lootId = d(1); opens = avgOpens(d(4), d(5));
  } else if (type === 25) {
    kind = "F"; skill = 0; lootId = d(1); opens = avgOpens(d(2), d(3));
  } else continue;
  const loot = goLoot.get(lootId);
  if (!loot) continue;
  const items = expand(loot, 0);
  if (![...items.keys()].some(keeps(kind))) { skipped++; continue; }
  const name = r[gi.name];
  if (kind === "O") {
    if (!objects.has(name)) objects.set(name, []);
    objects.get(name).push({ entry: +r[gi.entry], spawns: worldSpawns.get(+r[gi.entry]), opens, items });
    continue;
  }
  if (!byName.has(name)) byName.set(name, { kind, skill, templates: [] });
  const n = byName.get(name);
  if (n.kind !== kind) throw new Error(name + ": templates of two kinds (" + n.kind + ", " + kind + ")");
  n.skill = Math.max(n.skill, skill);
  n.templates.push({ entry: +r[gi.entry], spawns: spawns.get(+r[gi.entry]) || 0, opens, items });
}

// Loot objects: one yield per name, and never a herb's, vein's or pool's name.
const sameYield = (a, b) => {
  const ka = [...a.items].filter(([id]) => objectKeeps(id)), kb = [...b.items].filter(([id]) => objectKeeps(id));
  if (ka.length !== kb.length) return false;
  return ka.every(([id, q]) => Math.abs(q * a.opens - (b.items.get(id) || 0) * b.opens) <= 1e-6 * Math.max(1, q));
};
// A quest object that only now and then gives something sellable (Death Cap, Iron Coral) would read
// about 0c: one needs a sellable item at least 1 time in 20.
const MIN_OBJECT_QTY = 0.05;
let mixed = 0, rare = 0;
for (const [name, templates] of objects) {
  if (byName.has(name)) continue;
  if (!templates.every((t) => sameYield(t, templates[0]))) { mixed++; continue; }
  const t0 = templates[0];
  const sellable = [...t0.items].filter(([id]) => objectKeeps(id)).reduce((sum, [, q]) => sum + q * t0.opens, 0);
  if (sellable < MIN_OBJECT_QTY) { rare++; continue; }
  byName.set(name, { kind: "O", skill: 0, templates });
}

// ---- what Forever added to herbs and veins (0.71.0) ----------------------------------------------
// Owner, 2026-12-27: "Yea fix those first", on "herb and vein tooltips don't show" Forever's new gathering items.
const SEEN = 3; // times an item must be in the logs before it gets a chance
const ATT_CACHE = path.join(__dirname, "..", "lootbrowser-data", "cache");
const attNode = S.readAttGather(path.join(ATT_CACHE, "att")), opened = S.readEgObjects(path.join(ATT_CACHE, "eglink-loot"));
const isNew = (id) => !itemRows.has(id) && sparse.has(id) && !foreverQuest.has(id) && sparse.get(id).bond !== 4;
const rates = new Map(); // item -> { opens, times, amount } over every node ATT lists it on
for (const [object, list] of attNode) {
  const o = opened.get(object);
  for (const id of list) {
    if (!isNew(id)) continue;
    if (!rates.has(id)) rates.set(id, { opens: 0, times: 0, amount: 0 });
    if (!o) continue;
    const r = rates.get(id);
    r.opens += o.n; r.times += o.items.get(id) || 0; r.amount += o.amount.get(id) || 0;
  }
}

// Herbs and veins only Forever has (0.72.0; owner, 2026-12-30: "didnt see a expected value on heavy thorium veins"). ATT's
// profession files name them and list their items, EG Link's logs say how many an open gave. An item needs SEEN sightings on
// the node to be valued; the rest of ATT's list is named without a chance. No source says how often such a vein can be mined
// or the skill it needs: opens 0 (the numbers are for one mine) and skill 0. One whose name Classic has keeps that yield.
const GATHER_FILES = { "herbalism.lua": "H", "mining.lua": "M" };
const classicObject = new Set(rows("gameobject_template").map((r) => +r[gi.entry]));
const sameName = []; // [entry, name]: another object of a node already here
const foreverNodes = [];
for (const [file, kind] of Object.entries(GATHER_FILES)) {
  const text = fs.readFileSync(path.join(ATT_CACHE, "att", "professions", file), "utf8");
  for (const m of text.matchAll(/\bo\((\d+),\s*\{[ \t]*--[ \t]*([^\r\n(\[]+)/g)) {
    const entry = +m[1], name = m[2].trim(), list = attNode.get(entry), log = opened.get(entry);
    if (!name || !list || classicObject.has(entry)) continue;
    if (byName.has(name)) {
      if (byName.get(name).kind === kind) sameName.push([entry, name]);
      continue;
    }
    const items = new Map(), unsure = [];
    for (const id of list) {
      if (foreverQuest.has(id) || !sparse.has(id) || sparse.get(id).bond === 4) continue;
      if (log && (log.items.get(id) || 0) >= SEEN) items.set(id, log.amount.get(id) / log.n);
      else unsure.push(id);
    }
    if (!items.size) continue;
    byName.set(name, { kind, skill: 0, forever: true, unsure, templates: [{ entry, spawns: 0, opens: 1, items }] });
    foreverNodes.push(`${name} (${log.n} logged)`);
  }
}
const newOn = (n) => { // the new items of a node, its templates' lists together
  const out = new Set();
  if (!n.forever && (n.kind === "H" || n.kind === "M")) for (const t of n.templates) for (const id of attNode.get(t.entry) || []) if (isNew(id)) out.add(id);
  return [...out].sort((a, b) => a - b);
};

// ---- assemble ----------------------------------------------------------------
function fmt(n) {
  if (n >= 1) return String(Math.round(n * 10000) / 10000);
  return n.toPrecision(4).replace(/\.?0+$/, "").replace(/e-(\d)$/, "e-0$1");
}
const MIN_Q = 1e-6;
const nodeLines = [], idLines = [], addedLines = [];
const newItems = new Set();
const usedItems = new Set();
const counts = { H: 0, M: 0, F: 0, O: 0 };
const lua = (s) => '"' + s.replace(/\\/g, "\\\\").replace(/"/g, '\\"') + '"';
for (const [name, n] of [...byName].sort((a, b) => (a[0] < b[0] ? -1 : 1))) {
  const total = n.templates.reduce((s, t) => s + t.spawns, 0);
  const weight = (t) => (total > 0 ? t.spawns / total : 1 / n.templates.length);
  const qty = new Map();
  let opens = 0;
  for (const t of n.templates) {
    const w = weight(t);
    if (w === 0) continue;
    opens += w * t.opens;
    for (const [id, q] of t.items) qty.set(id, (qty.get(id) || 0) + w * q * t.opens);
  }
  const unknown = [];
  for (const id of newOn(n)) {
    const r = rates.get(id);
    if (r.times < SEEN) { unknown.push(id); continue; }
    qty.set(id, (r.amount / r.opens) * opens);
    newItems.add(id);
  }
  if (n.forever) {
    unknown.push(...n.unsure.sort((a, b) => a - b));
    for (const id of qty.keys()) newItems.add(id);
    if (n.kind === "M") opens = 0;
  }
  if (unknown.length) addedLines.push("[" + lua(name) + "]=\"" + unknown.join(",") + "\",");
  const parts = [];
  for (const [id, q] of [...qty].sort((a, b) => b[1] - a[1] || a[0] - b[0])) {
    if (q >= MIN_Q && (newItems.has(id) || keeps(n.kind)(id))) { parts.push(id + ":" + fmt(q)); usedItems.add(id); }
  }
  counts[n.kind]++;
  nodeLines.push("[" + lua(name) + "]=\"" + n.kind + ":" + n.skill + ":" + fmt(opens) + "|" + parts.join(",") + "\",");
  for (const t of n.templates.sort((a, b) => a.entry - b.entry)) idLines.push("[" + t.entry + "]=" + lua(name) + ",");
}

for (const [entry, name] of sameName.sort((a, b) => a[0] - b[0])) idLines.push("[" + entry + "]=" + lua(name) + ",");

const sellLines = [], metaLines = [];
for (const id of [...usedItems].sort((a, b) => a - b)) {
  const r = itemRows.get(id), sp = sparse.get(id); // (an item Forever added is in its own table only)
  const sell = r ? +r[iti.sellprice] : sp.sell;
  if (sell) sellLines.push("[" + id + "]=" + sell + ",");
  metaLines.push("[" + id + "]=" + (r ? +r[iti.quality] * 16 + +r[iti.bonding] : sp.quality * 16 + sp.bond) + ",");
}

const header = [
  "-- Kill Value node baseline: GENERATED by tools/killvalue-data/gen-nodes.js - do not edit by hand.",
  "-- Loot: " + SOURCE_NAME + ". Skills: Forever's Lock table, build " + build + " (wago.tools).",
  ...CREDIT,
  "-- Nodes.node[name] = \"kind:skill:opens|item:expQty,...\"  kind H herb, M vein, F fishing pool,",
  "--   O loot object (anyone opens it: power crystals, dirt piles);",
  "--   skill = Herbalism or Mining needed (0 = none); opens = average loots per node (veins 2 to 4,",
  "--   pools by their catches; 0 a vein only Forever has: how many is not known, expQty is for one mine);",
  "--   expQty = expected quantity per node, all opens counted.",
  "-- Nodes.id[gameobjectEntry] = name, for a GameObject GUID's 6th field.",
  "-- Nodes.sell / Nodes.meta: vendor price and quality * 16 + bonding for every node item.",
  "-- Nodes.added[name] = \"item,...\": what Forever added to the node and too few logs show to give it a chance.",
  "-- What Forever added: AllTheThings' gathering lists (MIT License, Copyright (c) 2026 AllTheThings WoW Addon: NOTICE.txt)",
  "--   say where, EG Link's logs how often. Data from Efficient Games (https://efficient.games), licensed under CC BY 4.0",
  "--   (https://creativecommons.org/licenses/by/4.0/). Changed: added up into a chance per item over the nodes that give it.",
  "-- " + counts.H + " herbs, " + counts.M + " veins, " + counts.F + " pools, " + counts.O + " loot objects, " +
    usedItems.size + " items.",
  "",
  "local _, root = ...",
  "local ns = root.Feature(\"killvalue\")",
  "",
];
const out = header.join("\n") +
  "local node = {\n" + nodeLines.join("\n") + "\n}\n" +
  "local id = {\n" + idLines.join("\n") + "\n}\n" +
  "local sell = {\n" + sellLines.join("\n") + "\n}\n" +
  "local meta = {\n" + metaLines.join("\n") + "\n}\n" +
  "local added = {\n" + addedLines.join("\n") + "\n}\n" +
  "ns.Nodes = { node = node, id = id, sell = sell, meta = meta, added = added, build = \"" + build + "\", herbs = " + counts.H +
  ", veins = " + counts.M + ", pools = " + counts.F + ", objects = " + counts.O + " }\n";
if (!foreverNodes.some((s) => s.startsWith("Heavy Thorium Vein"))) throw new Error("Heavy Thorium Vein not read from ATT and EG Link");
console.log("only Forever has: " + foreverNodes.join(", ") + "; more objects of nodes here: " + sameName.map((s) => s.join(" ")).join(", "));
if (newItems.size < 5 || !newItems.has(249391)) throw new Error("Forever's gathering items not understood: " + [...newItems]);
console.log("Forever's gathering items, a pick or mine: " + [...rates].filter(([id, r]) => newItems.has(id) && r.times >= SEEN).map(([id, r]) => `${id} ${(100 * r.amount / r.opens).toFixed(1)}% (${r.times} in ${r.opens})`).join(", ") +
  "; no chance yet on " + addedLines.length + " nodes");
fs.writeFileSync(OUT, out);
console.log("wrote " + OUT + ": " + counts.H + " herbs, " + counts.M + " veins, " + counts.F + " pools, " + counts.O +
  " loot objects, " + usedItems.size + " items (" + skipped + " quest-only templates skipped, " + mixed +
  " object names with more than one yield and " + rare + " that rarely give a sellable item left out), " + (out.length / 1024).toFixed(1) + " KB");
