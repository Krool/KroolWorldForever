// Builds KroolWorldForever/Features/LootBrowser/Data.lua: every dungeon and raid Forever's dungeon finder
// lists, its bosses in order, its rares, its trash drops, and what each one drops with the chance per kill.
//
//   node tools/lootbrowser-data/gen-data.js <build>
//
// Sources:
// - The instance list: Dungeon Entrances' Data.lua (Forever's Map and LFGDungeons tables, same build).
// - Bosses, loot and chances: cmangos classic-db (GPL-3.0, credited in README), read through
//   tools/killvalue-data/classicdb.js. instance_dungeon_encounters gives each instance's encounters in
//   order, instance_encounters the creature each one credits; creature spawns give the rares and the trash.
// - Item names and quality: Forever's own ItemSparse and Item tables (wago.tools, cached in
//   tools/killvalue-data/cache/<build>). An item Forever's client does not have is left out.
// The 9 dungeons Forever added are not in classic-db: their loot comes from other sources later.
"use strict";
const fs = require("fs");
const path = require("path");
const { load, SOURCE_NAME } = require("../killvalue-data/classicdb");

const build = process.argv[2];
if (!build || !/^\d+\.\d+\.\d+\.\d+$/.test(build)) {
  console.error("usage: node tools/lootbrowser-data/gen-data.js <build, e.g. 1.60.1.71309>");
  process.exit(1);
}
const REPO = path.join(__dirname, "..", "..");
const CACHE = path.join(REPO, "tools", "killvalue-data", "cache", build);
const OUT = path.join(REPO, "KroolWorldForever", "Features", "LootBrowser", "Data.lua");

// ---------------------------------------------------------------- Forever's instances
const ent = fs.readFileSync(path.join(REPO, "KroolWorldForever", "Features", "Entrances", "Data.lua"), "utf8");
const entBuild = (ent.match(/build = "([\d.]+)"/) || [])[1];
if (entBuild !== build) throw new Error(`Dungeon Entrances' Data.lua is for ${entBuild}; regenerate it for ${build} first`);
const instances = [...ent.matchAll(/\{ map = (\d+), name = "([^"]+)"(, raid = true)?/g)].map((m) => ({ map: +m[1], name: m[2], raid: !!m[3] }));
if (instances.length < 20) throw new Error("expected 20+ instances in Dungeon Entrances' Data.lua, found " + instances.length);
const missing = ((ent.match(/missing = \{([^}]*)\}/) || [])[1] || "").match(/"[^"]+"/g) || [];

// ---------------------------------------------------------------- Forever's items
function csv(file) {
  const lines = fs.readFileSync(path.join(CACHE, file), "utf8").split("\n").filter(Boolean);
  const parse = (l) => {
    const out = [];
    let cell = "", q = false;
    for (let i = 0; i < l.length; i++) {
      const ch = l[i];
      if (q) {
        if (ch === '"' && l[i + 1] === '"') { cell += '"'; i++; }
        else if (ch === '"') q = false;
        else cell += ch;
      } else if (ch === '"') q = true;
      else if (ch === ",") { out.push(cell); cell = ""; }
      else cell += ch;
    }
    out.push(cell.replace(/\r$/, ""));
    return out;
  };
  const head = parse(lines[0]);
  return { head, rows: lines.slice(1).map(parse) };
}
// Item.csv lists every item the client has (32k); ItemSparse.csv only some of them (19k, the rest come
// from the server), so a missing name and quality fall back to classic-db's item_template below.
const items = new Map(); // id -> { name, quality, cls }
{
  const it = csv("Item.csv");
  const jId = it.head.indexOf("ID"), jC = it.head.indexOf("ClassID");
  if (jId < 0 || jC < 0) throw new Error("Item.csv lacks ID or ClassID");
  for (const r of it.rows) items.set(+r[jId], { name: "", quality: -1, cls: +r[jC] });
  const s = csv("ItemSparse.csv");
  const iId = s.head.indexOf("ID"), iName = s.head.indexOf("Display_lang"), iQ = s.head.indexOf("OverallQualityID");
  if (iId < 0 || iName < 0 || iQ < 0) throw new Error("ItemSparse.csv lacks ID, Display_lang or OverallQualityID");
  for (const r of s.rows) {
    const e = items.get(+r[iId]);
    if (e) Object.assign(e, { name: r[iName], quality: +r[iQ] });
  }
}

// ---------------------------------------------------------------- classic-db
const { columns, rows, loadLoot } = load();
{
  const ii = columns("item_template");
  let filled = 0;
  for (const r of rows("item_template")) {
    const e = items.get(+r[ii.entry]);
    if (e && !e.name) {
      Object.assign(e, { name: r[ii.name], quality: +r[ii.quality] });
      filled++;
    }
  }
  console.log(`Forever items: ${items.size} (${filled} named from classic-db)`);
}
const creatureLoot = loadLoot("creature_loot_template");
const refLoot = loadLoot("reference_loot_template");
const goLoot = loadLoot("gameobject_loot_template");

const ct = columns("creature_template");
const tpl = new Map();
for (const r of rows("creature_template")) {
  tpl.set(+r[ct.entry], { name: r[ct.name], rank: +r[ct.rank], loot: +r[ct.lootid], lvl: +r[ct.maxlevel] });
}
const byName = new Map();
for (const [id, t] of tpl) if (!byName.has(t.name)) byName.set(t.name, id);

// Where each creature spawns: map -> Set(creature), creature -> Set(map).
const cr = columns("creature");
const inMap = new Map(), mapsOf = new Map();
for (const r of rows("creature")) {
  const id = +r[cr.id], m = +r[cr.map];
  if (!inMap.has(m)) inMap.set(m, new Set());
  inMap.get(m).add(id);
  if (!mapsOf.has(id)) mapsOf.set(id, new Set());
  mapsOf.get(id).add(m);
}

const gt = columns("gameobject_template");
const chestByName = new Map(); // name -> loot id (chests only: type 3, data1 = loot)
for (const r of rows("gameobject_template")) {
  if (+r[gt.type] === 3 && +r[gt.data1] > 0 && !chestByName.has(r[gt.name])) chestByName.set(r[gt.name], +r[gt.data1]);
}

const levels = new Map();
{
  const it = columns("instance_template");
  for (const r of rows("instance_template")) levels.set(+r[it.map], [+r[it.levelmin], +r[it.levelmax]]);
}
const credit = new Map();
{
  const ei = columns("instance_encounters");
  for (const r of rows("instance_encounters")) credit.set(+r[ei.entry], { type: +r[ei.credittype], id: +r[ei.creditentry] });
}
const encounters = new Map(); // map -> [{ id, idx, name }]
{
  const di = columns("instance_dungeon_encounters");
  for (const r of rows("instance_dungeon_encounters")) {
    const m = +r[di.mapid];
    if (!encounters.has(m)) encounters.set(m, []);
    encounters.get(m).push({ id: +r[di.id], idx: +r[di.encounterindex], name: r[di.encountername] });
  }
}

// Encounters that credit no creature with loot: who or what holds it instead.
const STAND_IN = {
  "Ring of Law": { creatures: ["Anub'shiah", "Eviscerator", "Gorosh the Dervish", "Grizzle", "Hedrum the Creeper", "Ok'thor the Breaker"] },
  "The Seven": { chest: "Chest of The Seven" },
  "Majordomo Executus": { chest: "Cache of the Firelord" },
  "Edge of Madness": { creatures: ["Gri'lek", "Hazza'rah", "Renataki", "Wushoolay"] },
};

// ---------------------------------------------------------------- loot
// A reference pool is the instance's own when every creature that uses it spawns in that one map.
// Shared pools (the world's random greens and blues) are left out: they are not this boss's loot.
const refHome = new Map(); // ref -> map id, or 0 when shared
function noteRefs(creature, entries, depth) {
  for (const row of entries) {
    if (row.minOrRef >= 0) continue;
    const ref = -row.minOrRef;
    const maps = mapsOf.get(creature);
    if (!maps) continue; // never spawned (a summoned boss): says nothing about where the pool belongs
    const home = maps.size === 1 ? [...maps][0] : 0;
    if (!refHome.has(ref)) refHome.set(ref, home);
    else if (refHome.get(ref) !== home) refHome.set(ref, 0);
    if (depth < 8 && refLoot.has(ref)) noteRefs(creature, refLoot.get(ref), depth + 1);
  }
}
for (const [id, t] of tpl) if (t.loot && creatureLoot.has(t.loot)) noteRefs(id, creatureLoot.get(t.loot), 0);

// Chance per kill (0..1) of each item from one template, as cmangos' LootTemplate::Process rolls it:
// a reference row rolls on its own whatever its group, and on success processes the referenced
// template max times, only that template's group `row.group` when it is not 0. Ungrouped item rows
// roll on their own; a group gives one item, by its chances, the rest split evenly.
function expand(entries, map, depth, out, scale, onlyGroup) {
  const add = (item, p) => out.set(item, (out.get(item) || 0) + p);
  const hit = (row, p) => add(row.item, scale * p);
  const groups = new Map();
  for (const row of entries) {
    if (row.chance < 0) continue; // only while on a quest
    if (onlyGroup && row.group !== onlyGroup) continue;
    if (row.minOrRef < 0) {
      if (row.chance <= 0) continue;
      const ref = -row.minOrRef;
      const home = refHome.get(ref); // undefined: only summoned creatures use it
      if (map !== null && depth === 0 && home !== undefined && home !== map) continue; // shared, or another map's
      const sub = refLoot.get(ref);
      if (!sub || depth > 8) continue;
      expand(sub, map, depth + 1, out, scale * (Math.min(row.chance, 100) / 100) * Math.max(1, row.max), row.group);
    } else if (row.group === 0) {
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
  return out;
}

// Worth listing: uncommon or better, any recipe (class 9) or quest item (class 12), in Forever's client.
const RECIPE = 9, QUEST = 12;
function worth(id) {
  const it = items.get(id);
  return it && it.name && (it.quality >= 2 || it.cls === RECIPE || it.cls === QUEST);
}
const used = new Set();
function encode(chances) {
  const list = [...chances].filter(([id, p]) => p >= 0.0005 && worth(id));
  list.sort((a, b) => items.get(b[0]).quality - items.get(a[0]).quality || b[1] - a[1] || a[0] - b[0]);
  for (const [id] of list) used.add(id);
  return list.map(([id, p]) => `${id}:${pct(p)}`).join(",");
}
function pct(p) {
  const v = Math.min(p, 1) * 100;
  if (v >= 10) return String(Math.round(v));
  if (v >= 1) return String(Math.round(v * 10) / 10);
  return String(Math.round(v * 100) / 100 || 0.01);
}
function creatureChances(id, map) {
  const t = tpl.get(id);
  if (!t || !t.loot || !creatureLoot.has(t.loot)) return new Map();
  return expand(creatureLoot.get(t.loot), map, 0, new Map(), 1);
}

// Items creatures outside the dungeons and raids drop: not anyone's trash loot.
const inAnyInstance = new Set(instances.map((i) => i.map));
let worldCache = null;
function worldItems() {
  if (worldCache) return worldCache;
  worldCache = new Set();
  for (const [id, maps] of mapsOf) {
    if ([...maps].every((m) => inAnyInstance.has(m))) continue;
    for (const item of creatureChances(id, null).keys()) worldCache.add(item);
  }
  return worldCache;
}

// ---------------------------------------------------------------- per instance
const out = [];
let sources = 0;
for (const inst of instances) {
  const list = [];
  const seen = new Set();
  const push = (name, kind, npc, chances) => {
    const loot = encode(chances);
    if (!loot) return;
    list.push({ name, kind, npc, loot });
    sources++;
  };
  for (const e of (encounters.get(inst.map) || []).sort((a, b) => a.idx - b.idx)) {
    const stand = STAND_IN[e.name];
    if (stand && stand.chest) {
      const loot = chestByName.get(stand.chest);
      if (loot && goLoot.has(loot)) push(e.name, "boss", 0, expand(goLoot.get(loot), null, 0, new Map(), 1));
      continue;
    }
    if (stand && stand.creatures) {
      for (const n of stand.creatures) {
        const id = byName.get(n);
        if (id && !seen.has(id)) {
          seen.add(id);
          push(n, "boss", id, creatureChances(id, inst.map));
        }
      }
      continue;
    }
    const c = credit.get(e.id);
    if (!c || c.type !== 0 || seen.has(c.id)) continue;
    seen.add(c.id);
    push(e.name, "boss", c.id, creatureChances(c.id, inst.map));
  }
  // Rares and bosses the encounter list leaves out, spawned here, by level.
  const extra = [...(inMap.get(inst.map) || [])]
    .filter((id) => !seen.has(id) && tpl.has(id) && [2, 3, 4].includes(tpl.get(id).rank))
    .sort((a, b) => tpl.get(a).lvl - tpl.get(b).lvl || a - b);
  for (const id of extra) {
    seen.add(id);
    push(tpl.get(id).name, tpl.get(id).rank === 3 ? "boss" : "rare", id, creatureChances(id, inst.map));
  }
  // Trash: what the other creatures here drop that nothing outside the dungeons and raids does.
  const trash = new Map();
  for (const id of inMap.get(inst.map) || []) {
    if (seen.has(id)) continue;
    for (const [item, p] of creatureChances(id, inst.map)) trash.set(item, Math.max(trash.get(item) || 0, p));
  }
  for (const item of [...trash.keys()]) if (worldItems().has(item)) trash.delete(item);
  if (trash.size) push("Trash", "trash", 0, trash);
  const lv = levels.get(inst.map) || [0, 0];
  out.push({ ...inst, min: lv[0], max: lv[1], list });
}

// ---------------------------------------------------------------- write
const q = (s) => '"' + s.replace(/\\/g, "\\\\").replace(/"/g, '\\"') + '"';
const L = [];
L.push(`-- Loot Browser's data: GENERATED by tools/lootbrowser-data/gen-data.js ${build} - do not edit by hand.`);
L.push(`-- Instances: Forever's dungeon finder (Dungeon Entrances' Data.lua, build ${build}).`);
L.push(`-- Bosses, rares, trash and chances: ${SOURCE_NAME}, GPL-3.0, credited to the cmangos project.`);
L.push("-- Item names and quality: Forever's ItemSparse and Item tables (wago.tools); items the client lacks are left out.");
L.push("-- instances[n] = { map, name, min, max, raid, list = { { name, kind, npc, loot }, ... } }");
L.push("--   kind: \"boss\", \"rare\" or \"trash\"; npc: the creature (0 for a chest or the trash list)");
L.push("--   loot = \"item:chance,...\", chance in percent per kill, best quality first, then likeliest");
L.push("-- items[id] = quality .. name (one digit, then the name). newer: Forever's added dungeons, no loot here yet.");
L.push("");
L.push("local _, root = ...");
L.push('local ns = root.Feature("lootbrowser")');
L.push("");
L.push("ns.Data = {");
L.push(`\tbuild = ${q(build)},`);
L.push("\tinstances = {");
for (const i of out) {
  L.push(`\t\t{ map = ${i.map}, name = ${q(i.name)}, min = ${i.min}, max = ${i.max}${i.raid ? ", raid = true" : ""}, list = {`);
  for (const s of i.list) L.push(`\t\t\t{ name = ${q(s.name)}, kind = "${s.kind}", npc = ${s.npc}, loot = "${s.loot}" },`);
  L.push("\t\t} },");
}
L.push("\t},");
L.push(`\tnewer = { ${missing.join(", ")} },`);
L.push("\titems = {");
for (const id of [...used].sort((a, b) => a - b)) {
  const it = items.get(id);
  L.push(`\t\t[${id}] = ${q(String(Math.max(0, Math.min(9, it.quality))) + it.name)},`);
}
L.push("\t},");
L.push("}");
fs.mkdirSync(path.dirname(OUT), { recursive: true });
fs.writeFileSync(OUT, L.join("\n") + "\n");
console.log(`${out.length} instances, ${sources} loot lists, ${used.size} items -> ${path.relative(REPO, OUT)} (${Math.round(fs.statSync(OUT).size / 1024)} KB)`);
