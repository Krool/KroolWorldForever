// classic-db's loot, checked: classicdb.js's reader with the drops taken out that nothing else backs. Every generator that
// reads creature or object loot loads it through here (owner, 2026-12-27, on Small Thorium Vein's Arcane Crystal: "if its
// not there dont show it. may want to look for other issues from that db").
//
// The check that settled the rule (2026-12-27, 171,673 corpses in Drop Tables and EG Link): drops classic-db alone puts on a
// creature came 155 times where 2,150 were expected; drops VMaNGOS lists too came at about Classic's rate. Swapping the
// databases would be wrong: where both list a drop, the logs fit classic-db's chance better. So here VMaNGOS only takes
// away; Kill Value's gen-data.js adds what classic-db lacks from it (lastPatch below).
//
// Taken out:
//  * A creature's own drop: VMaNGOS has loot for the creature and never names the item there, in any patch.
//  * A pool a creature rolls on (a reference): the same, for every item in the pool. A pool VMaNGOS backs in part stays
//    whole: its items stand in for those of the level range next to it, and cutting it left creatures worth too little.
//  * A herb's, vein's, pool's or chest's drop: VMaNGOS never names it there and AllTheThings, which lists what each
//    gathering node gives in Forever, leaves it off too. An object ATT has no list for keeps its loot.
//  * An object's loot when players opened it so often that seeing none of it is under 1 in 1,000 (Horde Supply Crate: only
//    its quest item, 16 times of 16).
// Never taken out: what any player saw on that creature or object in Forever (Drop Tables, EG Link, ForeverDB's bosses),
// what ATT lists on it, what VMaNGOS puts in a chest of the same dungeon (Jarien and Sothos), and quest items, which Drop
// Tables never records. Nothing is listed by hand: the first sighting puts a drop back at the next run.
//
// Needs lootbrowser-data's cache (att, droptables, eglink-loot, foreverdb) and VMaNGOS's zip (vmangos.js).
//   node tools\killvalue-data\checked.js      prints what goes
"use strict";
const path = require("path");
const classicdb = require("./classicdb");
const vmangos = require("./vmangos");
const S = require("../lootbrowser-data/sources");

const CACHE = path.join(__dirname, "..", "lootbrowser-data", "cache");
const SURE = 0.001;
const WORLD_MAPS = new Set([0, 1]); // Eastern Kingdoms, Kalimdor
const CHEST = 3, FISHING_HOLE = 25;

const put = (map, key, value) => {
  if (!map.has(key)) map.set(key, new Set());
  map.get(key).add(value);
};
const addAll = (to, from) => {
  for (const x of from || []) to.add(x);
};

// Every item each loot template of a database can give, references followed, quest rows and all patches included.
function mentions(db) {
  const read = (table) => {
    const c = db.columns(table), out = new Map();
    for (const r of db.rows(table)) {
      const e = +r[c.entry];
      if (!out.has(e)) out.set(e, []);
      out.get(e).push([+r[c.item], +r[c.mincountorref]]);
    }
    return out;
  };
  const refs = read("reference_loot_template"), known = new Map();
  const ofRef = (id, depth) => {
    if (known.has(id)) return known.get(id);
    const out = new Set();
    if (depth < 9) for (const [item, ref] of refs.get(id) || []) if (ref < 0) addAll(out, ofRef(-ref, depth + 1)); else out.add(item);
    known.set(id, out);
    return out;
  };
  const table = (name) => {
    const out = new Map();
    for (const [e, list] of read(name)) {
      const items = new Set();
      for (const [item, ref] of list) if (ref < 0) addAll(items, ofRef(-ref, 0)); else items.add(item);
      out.set(e, items);
    }
    return out;
  };
  return { ofRef: (id) => ofRef(id, 0), creature: table("creature_loot_template"), object: table("gameobject_loot_template") };
}

// creature or object -> its loot templates (VMaNGOS keeps a row per patch).
function lootIds(db, kind) {
  const out = new Map();
  if (kind === "creature") {
    const c = db.columns("creature_template"), loot = c.lootid !== undefined ? c.lootid : c.loot_id;
    if (loot === undefined) throw new Error("creature_template has no loot id column");
    for (const r of db.rows("creature_template")) if (+r[loot]) put(out, +r[c.entry], +r[loot]);
  } else {
    const c = db.columns("gameobject_template");
    for (const r of db.rows("gameobject_template")) if ((+r[c.type] === CHEST || +r[c.type] === FISHING_HOLE) && +r[c.data1]) put(out, +r[c.entry], +r[c.data1]);
  }
  return out;
}
const mapsOf = (db, table) => {
  const c = db.columns(table), out = new Map();
  for (const r of db.rows(table)) put(out, +r[c.id], +r[c.map]);
  return out;
};

// VMaNGOS's loot as of the last patch, in loadLoot's shape: entry -> [{ item, chance, group, minOrRef, max }]. A row with a
// condition (a faction, a quest, an event) gives nothing here: a grouped one keeps its slice of the roll, as item 0.
const LAST_PATCH = 10; // 1.12: VMaNGOS counts from 0, patch 1.2
function lastPatch(vm, table) {
  const c = vm.columns(table), out = new Map();
  if (c.patch_min === undefined || c.patch_max === undefined) throw new Error(table + ": VMaNGOS's patch columns are gone");
  for (const r of vm.rows(table)) {
    if (+r[c.patch_min] > LAST_PATCH || +r[c.patch_max] < LAST_PATCH) continue;
    const row = { item: +r[c.item], chance: +r[c.chanceorquestchance], group: +r[c.groupid], minOrRef: +r[c.mincountorref], max: +r[c.maxcount] };
    if (+r[c.condition_id]) {
      if (row.minOrRef < 0 || row.group === 0) continue;
      Object.assign(row, { item: 0, minOrRef: 1, max: 1 });
    }
    if (!out.has(+r[c.entry])) out.set(+r[c.entry], []);
    out.get(+r[c.entry]).push(row);
  }
  return out;
}
// creature -> { loot, coin: [min, max] }, its row of the last patch.
function lastCreatures(vm) {
  const c = vm.columns("creature_template"), out = new Map(), at = new Map();
  if (c.gold_min === undefined || c.gold_max === undefined || c.loot_id === undefined) throw new Error("VMaNGOS's creature_template columns changed");
  for (const r of vm.rows("creature_template")) {
    const e = +r[c.entry], p = +r[c.patch];
    if (p > LAST_PATCH || at.get(e) > p) continue;
    at.set(e, p);
    out.set(e, { loot: +r[c.loot_id], coin: [+r[c.gold_min], +r[c.gold_max]] });
  }
  return out;
}

function evidence() {
  const dt = S.readDropTables(path.join(CACHE, "droptables")), eg = S.readEgLoot(path.join(CACHE, "eglink-loot"));
  const seenOn = new Map(); // creature -> Set(item)
  for (const mobs of [dt.mobs, eg.mobs]) for (const [npc, m] of mobs) for (const item of m.items.keys()) put(seenOn, npc, item);
  for (const inst of S.readForeverDB(path.join(CACHE, "foreverdb")).insts.values()) {
    for (const b of inst.bosses) if (b.npc) for (const r of b.rows) if (r.src === "f") put(seenOn, b.npc, r.item);
  }
  const attOn = new Map(); // creature -> Set(item)
  for (const a of S.readAtt(path.join(CACHE, "att")).values()) {
    for (const b of a.bosses) for (const npc of new Set([b.npc, ...b.crs])) for (const it of b.items) put(attOn, npc, it.id);
    for (const r of a.rares) for (const it of r.items) put(attOn, r.npc, it.id);
    for (const g of a.common) for (const npc of g.crs) for (const it of g.items) put(attOn, npc, it.id);
  }
  for (const z of S.readAttZones(path.join(CACHE, "att")).zones) for (const it of z.items) if (it.npc && !it.vendor) put(attOn, it.npc, it.id);
  const logged = new Map(dt.mobs); // creature -> { n: corpses, items: Map(item -> corpses it was on) }, the larger log
  for (const [npc, m] of eg.mobs) if (!logged.has(npc) || m.n > logged.get(npc).n) logged.set(npc, m);
  return { logged, whole: eg.mobs, seenOn, attOn, attNode: S.readAttGather(path.join(CACHE, "att")), opened: S.readEgObjects(path.join(CACHE, "eglink-loot")) };
}

function check(db) {
  const vm = vmangos.load();
  const V = mentions(vm), C = mentions(db);
  const vmCreature = lootIds(vm, "creature"), vmObject = lootIds(vm, "object");
  const { logged, whole, seenOn, attOn, attNode, opened } = evidence();
  const ci = db.columns("item_template"), quest = new Set(), names = new Map();
  for (const r of db.rows("item_template")) {
    names.set(+r[ci.entry], r[ci.name]);
    if (+r[ci.class] === 12 || +r[ci.bonding] === 4) quest.add(+r[ci.entry]);
  }

  // What VMaNGOS puts in each dungeon's chests: a boss's loot may lie in one.
  const chests = new Map();
  for (const [object, maps] of mapsOf(vm, "gameobject")) {
    for (const map of maps) if (!WORLD_MAPS.has(map)) for (const id of vmObject.get(object) || []) for (const item of V.object.get(id) || []) put(chests, map, item);
  }

  const owners = { creature: new Map(), object: new Map() }; // loot template -> its creatures or objects
  for (const kind of ["creature", "object"]) for (const [e, ids] of lootIds(db, kind)) for (const id of ids) put(owners[kind], id, e);
  const spawnMaps = mapsOf(db, "creature");

  // Per template: null when the other sources cannot speak for it, else what they back.
  const backed = {
    creature: (template) => {
      const out = new Set();
      let known = false;
      for (const npc of owners.creature.get(template) || []) {
        for (const id of vmCreature.get(npc) || []) if (V.creature.has(id)) { known = true; addAll(out, V.creature.get(id)); }
        addAll(out, seenOn.get(npc));
        addAll(out, attOn.get(npc));
        for (const map of spawnMaps.get(npc) || []) addAll(out, chests.get(map));
      }
      return known ? out : null;
    },
    object: (template) => {
      const out = new Set();
      let known = false;
      for (const o of owners.object.get(template) || []) {
        addAll(out, (opened.get(o) || { items: new Map() }).items.keys());
        if (!attNode.has(o)) return null;
        addAll(out, attNode.get(o));
        for (const id of vmObject.get(o) || []) if (V.object.has(id)) { known = true; addAll(out, V.object.get(id)); }
      }
      return known ? out : null;
    },
  };

  const gone = { creature_loot_template: new Set(), gameobject_loot_template: new Set() }; // row numbers
  const report = [];
  for (const [table, kind] of [["creature_loot_template", "creature"], ["gameobject_loot_template", "object"]]) {
    const c = db.columns(table), cache = new Map();
    const byTemplate = new Map(); // for the objects' second test
    let n = -1;
    for (const r of db.rows(table)) {
      n++;
      const template = +r[c.entry], ref = +r[c.mincountorref], chance = +r[c.chanceorquestchance];
      if (!owners[kind].has(template) || chance < 0) continue;
      const items = (ref < 0 ? [...C.ofRef(-ref)] : [+r[c.item]]).filter((i) => !quest.has(i));
      if (!items.length) continue;
      if (!byTemplate.has(template)) byTemplate.set(template, []);
      byTemplate.get(template).push({ n, items, chance, group: +r[c.groupid] });
      if (!cache.has(template)) cache.set(template, backed[kind](template));
      const ok = cache.get(template);
      if (!ok || items.some((i) => ok.has(i))) continue;
      gone[table].add(n);
      report.push({ kind, template, owners: [...owners[kind].get(template)], ref: ref < 0 ? -ref : 0, items, chance, why: "nothing backs it" });
    }
    if (kind !== "object") continue;
    // Opened often, and none of its loot ever seen: not that object's loot in Forever.
    for (const [template, list] of byTemplate) {
      let opens = 0, seen = false, none = 1;
      for (const o of owners.object.get(template)) {
        const x = opened.get(o);
        if (!x) continue;
        opens += x.n;
        for (const row of list) if (row.items.some((i) => x.items.has(i))) seen = true;
      }
      for (const row of list) if (row.group === 0) none *= 1 - Math.min(row.chance, 100) / 100;
      if (seen || !opens || Math.pow(none, opens) >= SURE) continue;
      for (const row of list) gone[table].add(row.n);
      report.push({ kind, template, owners: [...owners.object.get(template)], ref: 0, items: list.flatMap((x) => x.items), chance: 0, why: `none in ${opens} opens` });
    }
  }
  return { gone, report, names, logged, whole, seenOn, vm };
}

let done = null;
function load() {
  if (done) return done;
  const db = classicdb.load();
  const { gone, report, names, logged, whole, seenOn, vm } = check(db);
  function* rows(table) {
    const out = gone[table];
    if (!out) { yield* db.rows(table); return; }
    let n = -1;
    for (const r of db.rows(table)) if (!out.has(++n)) yield r;
  }
  const taken = { creature: report.filter((x) => x.kind === "creature"), object: report.filter((x) => x.kind === "object") };
  if (!taken.creature.length || !taken.object.length) throw new Error("the check took nothing out of classic-db: a source changed its layout");
  console.log(`classic-db checked: ${gone.creature_loot_template.size} creature loot rows and ${gone.gameobject_loot_template.size} object loot rows nothing else backs, left out`);
  done = { columns: db.columns, rows, loadLoot: classicdb.lootReader(db.columns, rows), report, names, raw: db, // raw: unchecked
    logged, seenOn, // creature -> what players saw on it, any log
    whole, // EG Link's corpses alone: its windows are whole, quest items too (Drop Tables leaves those out)
    vmangos: { creatures: lastCreatures(vm), creature: lastPatch(vm, "creature_loot_template"), reference: lastPatch(vm, "reference_loot_template") } };
  return done;
}

// For the header of every file made from it.
const CREDIT = [
  "-- Left out: Classic drops nothing else backs (tools/killvalue-data/checked.js), checked against the VMaNGOS world",
  "--   database (github.com/vmangos/core, GPL-2.0-or-later); AllTheThings' Forever database (MIT);",
  "--   Data from ForeverDB.net (https://foreverdb.net); Forever Drop Tables contributors,",
  "--   https://github.com/valcheffnet/DropTables (CC BY-SA 4.0); Data from Efficient Games (https://efficient.games, CC BY 4.0).",
  "--   Their terms: NOTICE.txt.",
];
module.exports = { load, SURE, SOURCE_NAME: classicdb.SOURCE_NAME, VMANGOS_NAME: vmangos.sourceName, CREDIT };

if (require.main === module) {
  const { report, names, rows, columns } = load();
  const c = columns("creature_template"), g = columns("gameobject_template"), who = { creature: new Map(), object: new Map() };
  for (const r of rows("creature_template")) who.creature.set(+r[c.entry], r[c.name]);
  for (const r of rows("gameobject_template")) who.object.set(+r[g.entry], r[g.name]);
  for (const x of report) {
    const on = x.owners.slice(0, 3).map((o) => `${who[x.kind].get(o)} (${o})`).join(", ") + (x.owners.length > 3 ? ` and ${x.owners.length - 3} more` : "");
    const what = x.ref ? `pool ${x.ref} (${x.items.length} items: ${x.items.slice(0, 3).map((i) => names.get(i) || i).join(", ")}${x.items.length > 3 ? "..." : ""})` : x.items.map((i) => names.get(i) || i).join(", ");
    console.log(`${x.kind} ${on}: ${what} ${x.chance}%, ${x.why}`);
  }
}
