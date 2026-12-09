// Builds KroolWorldForever/Features/LootBrowser/Data.lua: every dungeon and raid Forever's dungeon finder
// lists, its bosses in order, its rares, its trash and zone drops, and what each one drops with the chance
// per kill and where that chance comes from.
//
//   node tools/lootbrowser-data/gen-data.js <build>
//
// Sources (each credited in the file this writes and in README.md's License section):
// - The instance list: Dungeon Entrances' Data.lua (Forever's Map and LFGDungeons tables, same build).
// - Classic bosses, loot and chances: cmangos classic-db (GPL-3.0), read through
//   tools/killvalue-data/classicdb.js. instance_dungeon_encounters gives each instance's encounters in
//   order, instance_encounters the creature each credits and where each wing ends; creature spawns
//   (creature.id, creature_spawn_entry, spawn_group_entry) give the rares and the trash.
// - What Forever changed: ForeverDB.net's Loot.lua (GPL-3.0 with an attribution term: drops players recorded in
//   Forever, with measured chances) and AllTheThings' Forever database (MIT: items added on classic bosses,
//   and the loot of the 9 dungeons Forever added), names of those dungeons' bosses from EG Link (CC BY 4.0).
// - Item names and quality: Forever's own ItemSparse and Item tables (wago.tools, cached in
//   tools/killvalue-data/cache/<build>). An item Forever's client does not have is left out.
//
// The downloads in tools/lootbrowser-data/cache/ (foreverdb/, att/, eglink/) are untrusted text: sources.js
// and luatext.js parse them and never execute them.
"use strict";
const fs = require("fs");
const path = require("path");
const { execFileSync } = require("child_process");
const { load, SOURCE_NAME } = require("../killvalue-data/classicdb");
const S = require("./sources");

const build = process.argv[2];
if (!build || !/^\d+\.\d+\.\d+\.\d+$/.test(build)) {
  console.error("usage: node tools/lootbrowser-data/gen-data.js <build, e.g. 1.60.1.71309>");
  process.exit(1);
}
const REPO = path.join(__dirname, "..", "..");
const CACHE = path.join(REPO, "tools", "killvalue-data", "cache", build);
const SRC = path.join(__dirname, "cache");
const OUT = path.join(REPO, "KroolWorldForever", "Features", "LootBrowser", "Data.lua");

// The drop model below is the pre-2024 cmangos core's (classic-db dump z2815; the Melting Pot v2 loot rules),
// which is what Forever's drops measure close to. classicdb.js downloads the master dump when its cached
// copy is missing: stop if that is no longer the dump this model was checked against.
if (!SOURCE_NAME.includes("ClassicDB_1_12_1_z2815")) {
  throw new Error(`classic-db dump is now "${SOURCE_NAME}": the loot model here was checked against ClassicDB_1_12_1_z2815 only; recheck it`);
}

// ---------------------------------------------------------------- Forever's instances
const ent = fs.readFileSync(path.join(REPO, "KroolWorldForever", "Features", "Entrances", "Data.lua"), "utf8");
const entBuild = (ent.match(/build = "([\d.]+)"/) || [])[1];
if (entBuild !== build) throw new Error(`Dungeon Entrances' Data.lua is for ${entBuild}; regenerate it for ${build} first`);
const instances = [...ent.matchAll(/\{ map = (\d+), name = "([^"]+)"(, raid = true)?/g)].map((m) => ({ map: +m[1], name: m[2], raid: !!m[3] }));
if (instances.length < 20) throw new Error("expected 20+ instances in Dungeon Entrances' Data.lua, found " + instances.length);
const missing = ((ent.match(/missing = \{([^}]*)\}/) || [])[1] || "").match(/"[^"]+"/g) || [];
const missingNames = missing.map((s) => s.slice(1, -1));

// ---------------------------------------------------------------- Forever's tables (wago.tools CSVs, fetched when missing)
function ensureCsv(name) {
  const file = path.join(CACHE, name + ".csv");
  if (!fs.existsSync(file) || fs.statSync(file).size < 100) {
    fs.mkdirSync(CACHE, { recursive: true });
    const url = `https://wago.tools/db2/${name}/csv?build=${build}`;
    console.log("downloading " + url);
    execFileSync("curl", ["-sfL", "-o", file, url], { stdio: "inherit" });
  }
  return file;
}
// RFC 4180: quoted cells may hold commas, doubled quotes and newlines.
function csv(name, file) {
  const t = fs.readFileSync(file || ensureCsv(name), "utf8");
  const rows = [];
  let row = [], cell = "", q = false;
  for (let i = 0; i < t.length; i++) {
    const ch = t[i];
    if (q) {
      if (ch === '"' && t[i + 1] === '"') { cell += '"'; i++; }
      else if (ch === '"') q = false;
      else cell += ch;
    } else if (ch === '"') q = true;
    else if (ch === ",") { row.push(cell); cell = ""; }
    else if (ch === "\n") { row.push(cell.replace(/\r$/, "")); rows.push(row); row = []; cell = ""; }
    else cell += ch;
  }
  if (cell !== "" || row.length) { row.push(cell.replace(/\r$/, "")); rows.push(row); }
  if (q) throw new Error(name + ".csv ends inside a quoted cell");
  return { head: rows[0], rows: rows.slice(1).filter((r) => r.length > 1) };
}
// Item.csv lists every item the client has (32k); ItemSparse.csv only some of them (19k, the rest come
// from the server), so a missing name and quality fall back to classic-db's item_template below.
const items = new Map(); // id -> { name, quality, cls, startQuest (undefined: ItemSparse lacks the item) }
{
  const it = csv("Item");
  const jId = it.head.indexOf("ID"), jC = it.head.indexOf("ClassID");
  if (jId < 0 || jC < 0) throw new Error("Item.csv lacks ID or ClassID");
  for (const r of it.rows) items.set(+r[jId], { name: "", quality: -1, cls: +r[jC] });
  const s = csv("ItemSparse");
  const iId = s.head.indexOf("ID"), iName = s.head.indexOf("Display_lang"), iQ = s.head.indexOf("OverallQualityID");
  const iSq = s.head.indexOf("StartQuestID");
  if (iId < 0 || iName < 0 || iQ < 0 || iSq < 0) throw new Error("ItemSparse.csv lacks ID, Display_lang, OverallQualityID or StartQuestID");
  for (const r of s.rows) {
    const e = items.get(+r[iId]);
    if (e) Object.assign(e, { name: r[iName], quality: +r[iQ], startQuest: +r[iSq] || 0 });
  }
  // The items Forever added are not in ItemSparse (the server sends them): AllTheThings' copy of the build's
  // ItemSearchName table (wago.tools' own export of it lacks them) has their names and quality.
  const isn = path.join(SRC, "att", ".config", ".wago", `ItemSearchName.${build}.csv`);
  if (fs.existsSync(isn)) {
    const n = csv("ItemSearchName", isn);
    const nId = n.head.indexOf("ID"), nName = n.head.indexOf("Display_lang"), nQ = n.head.indexOf("OverallQualityID");
    if (nId < 0 || nName < 0 || nQ < 0) throw new Error("ItemSearchName.csv lacks ID, Display_lang or OverallQualityID");
    let filled = 0;
    for (const r of n.rows) {
      const e = items.get(+r[nId]);
      if (e && !e.name) { Object.assign(e, { name: r[nName], quality: +r[nQ] }); filled++; }
    }
    console.log(`${filled} items named from ATT's ItemSearchName`);
  } else console.warn(`no ${path.relative(REPO, isn)}: Forever's added items will have no names`);
  // Still nameless: ATT's own item export (names and quality of what the server sends), read as text.
  const idb = path.join(SRC, "att", ".config", "exports", "ItemDB.lua");
  if (fs.existsSync(idb)) {
    let filled = 0;
    for (const l of fs.readFileSync(idb, "utf8").split(/\r?\n/)) {
      const m = l.match(/^\[(\d+)\]=\{.*?\bname="((?:[^"\\]|\\.)*)".*?\bq=(\d)/);
      const e = m && items.get(+m[1]);
      if (e && !e.name) { Object.assign(e, { name: m[2].replace(/\\(.)/g, "$1"), quality: +m[3] }); filled++; }
    }
    console.log(`${filled} more items named from ATT's ItemDB`);
  }
}
const lfg = new Map(); // LFGDungeons ID -> Name_lang
{
  const l = csv("LFGDungeons");
  const jId = l.head.indexOf("ID"), jN = l.head.indexOf("Name_lang");
  if (jId < 0 || jN < 0) throw new Error("LFGDungeons.csv lacks ID or Name_lang");
  for (const r of l.rows) lfg.set(+r[jId], r[jN]);
}

// ---------------------------------------------------------------- classic-db
const { columns, rows } = load();
{
  const ii = columns("item_template");
  let filled = 0;
  for (const r of rows("item_template")) {
    const e = items.get(+r[ii.entry]);
    if (e && !e.name) {
      Object.assign(e, { name: r[ii.name], quality: +r[ii.quality] });
      filled++;
    }
    if (e && e.startQuest === undefined) e.startQuest = +r[ii.startquest] || 0; // the server sends it: Classic's
  }
  console.log(`Forever items: ${items.size} (${filled} named from classic-db)`);
}
// Quest names, for the items that start a quest or drop only for one (classic-db's quest_template).
const questTitle = new Map(); // quest -> title
const questFor = new Map(); // item -> the first quest (by id) that asks for it
{
  const qc = columns("quest_template");
  for (const r of rows("quest_template")) {
    const id = +r[qc.entry];
    questTitle.set(id, r[qc.title]);
    for (let n = 1; n <= 4; n++) {
      const item = +r[qc["reqitemid" + n]];
      if (item > 0 && !(questFor.get(item) < id)) questFor.set(item, id);
    }
  }
}

// Loot rows carry condition_id (2,080 creature rows, 129 reference rows, 46 gameobject rows). cmangos checks
// it when the player looks at the corpse, after the roll, so a conditioned row still takes its slice of a group.
//   Team conditions (type 6: race mask 469 Alliance, 67 Horde) keep the row, tagged with the faction;
//   every other condition (a quest, an event, an aura, a skill, an item, an area, a script state) drops the row:
//   what it needs is not something a list of drops can show (the Scourgestone, Winter Veil hats, a bouquet).
const condRows = new Map();
{
  const c = columns("conditions");
  for (const r of rows("conditions")) condRows.set(+r[c.condition_entry], { type: +r[c.type], a: +r[c.value1], b: +r[c.value2] });
}
const ALLIANCE = 469, HORDE = 67;
const condMemo = new Map();
function condClass(id) { // "" none, "A", "H", or "x" (drop the row)
  if (!id) return "";
  if (condMemo.has(id)) return condMemo.get(id);
  const c = condRows.get(id);
  let out = "x";
  if (c) {
    if (c.type === 6) out = c.a === ALLIANCE ? "A" : c.a === HORDE ? "H" : "x";
    else if (c.type === 18) out = ""; // an instance script's state (which bosses are dead): any run can have it (Gordok Tribute)
    else if (c.type === -1 || c.type === -2) { // AND / OR of two conditions
      const a = condClass(c.a), b = condClass(c.b);
      if (a === "x" || b === "x") out = "x";
      else if (c.type === -1) out = a === "" ? b : b === "" || a === b ? a : "x"; // Alliance AND Horde: nobody
      else out = a === b ? a : ""; // Alliance OR Horde: anyone
    }
  }
  condMemo.set(id, out);
  return out;
}
const condStats = { dropped: 0, faction: 0 };
function loadLoot(table) { // entry -> [{ item, chance, group, minOrRef, max, cls }]
  const idx = columns(table);
  if (idx.condition_id === undefined) throw new Error(table + " has no condition_id column: classic-db's schema changed");
  const tpl = new Map();
  for (const r of rows(table)) {
    const e = +r[idx.entry];
    const cls = condClass(+r[idx.condition_id]);
    if (cls === "x") condStats.dropped++;
    else if (cls) condStats.faction++;
    const row = {
      item: +r[idx.item], chance: +r[idx.chanceorquestchance], group: +r[idx.groupid],
      minOrRef: +r[idx.mincountorref], max: +r[idx.maxcount], cls,
    };
    if (!tpl.has(e)) tpl.set(e, []);
    tpl.get(e).push(row);
  }
  return tpl;
}
const creatureLoot = loadLoot("creature_loot_template");
const refLoot = loadLoot("reference_loot_template");
const goLoot = loadLoot("gameobject_loot_template");
const refName = new Map();
{
  const n = columns("reference_loot_template_names");
  for (const r of rows("reference_loot_template_names")) refName.set(+r[n.entry], r[n.name]);
}

const ct = columns("creature_template");
const tpl = new Map();
for (const r of rows("creature_template")) {
  tpl.set(+r[ct.entry], { name: r[ct.name], rank: +r[ct.rank], loot: +r[ct.lootid], lvl: +r[ct.maxlevel] });
}

// Where each creature spawns. A creature row names its creature (id), or id 0 and its candidates sit in
// creature_spawn_entry; spawn_group_entry adds the candidates of a spawn group to the group's members.
// A spawn whose guid is in game_event_creature (positive event) exists only while that event runs
// (the Scourge invasion's Sever, Lady Falther'ess, Lord Blackwood, Balzaphon, Revanchion): not part of a dungeon's roster.
const eventGuid = new Set();
{
  const g = columns("game_event_creature");
  for (const r of rows("game_event_creature")) if (+r[g.event] > 0) eventGuid.add(+r[g.guid]);
}
const entriesOfGuid = new Map();
{
  const se = columns("creature_spawn_entry");
  for (const r of rows("creature_spawn_entry")) {
    const g = +r[se.guid];
    if (!entriesOfGuid.has(g)) entriesOfGuid.set(g, []);
    entriesOfGuid.get(g).push(+r[se.entry]);
  }
}
const groupEntries = new Map();
{
  const ge = columns("spawn_group_entry");
  for (const r of rows("spawn_group_entry")) {
    const g = +r[ge.id];
    if (!groupEntries.has(g)) groupEntries.set(g, []);
    groupEntries.get(g).push(+r[ge.entry]);
  }
}
const guidGroups = new Map();
{
  const gs = columns("spawn_group_spawn");
  for (const r of rows("spawn_group_spawn")) {
    const g = +r[gs.guid];
    if (!guidGroups.has(g)) guidGroups.set(g, []);
    guidGroups.get(g).push(+r[gs.id]);
  }
}
const inMap = new Map(); // map -> Set(creature) with at least one spawn outside events
const mapsOf = new Map(); // creature -> Map(map -> spawn count), every spawn
{
  const cr = columns("creature");
  for (const r of rows("creature")) {
    const guid = +r[cr.guid], m = +r[cr.map], id = +r[cr.id];
    const who = new Set(id ? [id] : entriesOfGuid.get(guid) || []);
    for (const gid of guidGroups.get(guid) || []) for (const e of groupEntries.get(gid) || []) who.add(e);
    for (const c of who) {
      if (!mapsOf.has(c)) mapsOf.set(c, new Map());
      mapsOf.get(c).set(m, (mapsOf.get(c).get(m) || 0) + 1);
      if (!eventGuid.has(guid)) {
        if (!inMap.has(m)) inMap.set(m, new Set());
        inMap.get(m).add(c);
      }
    }
  }
}

const gt = columns("gameobject_template");
const goName = new Map(), goLootId = new Map(); // chests only: type 3, data1 = the loot template
for (const r of rows("gameobject_template")) {
  if (+r[gt.type] === 3 && +r[gt.data1] > 0) {
    goName.set(+r[gt.entry], r[gt.name]);
    goLootId.set(+r[gt.entry], +r[gt.data1]);
  }
}

const levels = new Map();
{
  const it = columns("instance_template");
  for (const r of rows("instance_template")) levels.set(+r[it.map], [+r[it.levelmin], +r[it.levelmax]]);
}
const credit = new Map(), wingEnd = new Map(); // encounter -> { type, id }; encounter -> LFG id of the wing it ends
{
  const ei = columns("instance_encounters");
  for (const r of rows("instance_encounters")) {
    credit.set(+r[ei.entry], { type: +r[ei.credittype], id: +r[ei.creditentry] });
    if (+r[ei.lastencounterdungeon] > 0) wingEnd.set(+r[ei.entry], +r[ei.lastencounterdungeon]);
  }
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

// ---------------------------------------------------------------- hand tables (every id is looked up by id and must resolve)
// Encounters that credit no creature with loot: who or what holds it instead (by instance_encounters entry).
const ONE_EACH_RUN = "One of these each run.";
const STAND_IN = {
  230: { creatures: [9031, 9029, 9027, 9028, 9032, 9030], note: ONE_EACH_RUN }, // Ring of Law: Anub'shiah, Eviscerator, Gorosh, Grizzle, Hedrum, Ok'thor
  243: { chest: 169243 }, // The Seven: Chest of The Seven
  671: { chest: 179703 }, // Majordomo Executus: Cache of the Firelord
  788: { creatures: [15082, 15083, 15084, 15085], note: ONE_EACH_RUN }, // Edge of Madness: Gri'lek, Hazza'rah, Renataki, Wushoolay
};
// Bosses, rares and chests the encounter list misses, per map: { c: creature id | go: gameobject entry, after: the
// list entry it sits behind (creature id or "go<entry>"; it joins that entry's wing), rare: listed as a rare }.
const HAND = {
  189: [ // Scarlet Monastery
    { c: 3976, after: 4542 }, // Scarlet Commander Mograine, Cathedral
    { c: 14693, rare: true }, // Scorn
  ],
  70: [ // Uldaman: Eric and Olaf are part of The Lost Dwarves beside Baelog
    { c: 6907, after: 6906 },
    { c: 6908, after: 6907 },
    { c: 7023, after: 7228 }, // Obsidian Sentinel (ATT's encounter 748; Forever added items on it)
  ],
  129: [{ c: 7354, rare: true }], // Razorfen Downs: Ragglesnout
  109: [{ c: 5708 }], // Sunken Temple: Spawn of Hakkar
  230: [ // Blackrock Depths
    { c: 9476, after: 9018 }, // Watchman Doomgrip, the Detention Block
    { go: 181074, after: 9030 }, // Arena Spoils, after the Ring of Law's six
    { c: 8929, after: 9019 }, // Princess Moira Bronzebeard
    { go: 161495, after: 8929 }, // Secret Safe
  ],
  229: [ // Blackrock Spire
    { c: 16080, after: 9568 }, // Mor Grayhoof, Lower
    { c: 10339, after: 10429 }, // Gyth
    { c: 10899, after: 10430 }, // Goraluk Anvilcrack
    { c: 16042, after: 10363 }, // Lord Valthalak, Upper
  ],
  289: [{ c: 16118 }], // Scholomance: Kormok
  329: [ // Stratholme, Main Gate side
    { c: 11143, after: 10997 }, // Postmaster Malown
    { c: 16101, after: 10811 }, // Jarien
    { c: 16102, after: 16101 }, // Sothos
  ],
  429: [ // Dire Maul
    { c: 14349, rare: true }, // Pimgib, East
    { c: 16097, after: 11492 }, // Isalien, East
    { c: 11467, rare: true }, // Tsu'zee, West
    { c: 14506, after: 11496 }, // Lord Hel'nurath, West
    { go: 179501, after: 11486 }, // Knot Thimblejack's Cache, West
    { go: 179548, after: 179501 }, // A Dusty Tome, West (list entry "go179501")
    { go: 179564, after: 11501 }, // Gordok Tribute, North
  ],
};
// Wings: instance_encounters.lastencounterdungeon is the LFG id of the wing an encounter ends. Forever's
// LFGDungeons table has no row for most of those ids (it lists SM, BRD, Strat and Maraudon whole; the dungeon
// finder rows of Dire Maul's and Blackrock Spire's wings sit one id lower), so the names are held here and
// checked against Forever's table where it names the wing.
const WINGS = {
  18: "Scarlet Monastery - Graveyard", 165: "Scarlet Monastery - Library", 163: "Scarlet Monastery - Armory", 164: "Scarlet Monastery - Cathedral",
  34: "Dire Maul - East", 36: "Dire Maul - West", 38: "Dire Maul - North",
  32: "Lower Blackrock Spire", 44: "Upper Blackrock Spire",
  40: "Stratholme - Main Gate", 274: "Stratholme - Service Entrance",
  26: "Maraudon - Foulspore Cavern", 272: "Maraudon - The Wicked Grotto", 273: "Maraudon - Earth Song Falls",
  30: "Blackrock Depths - Prison", 276: "Blackrock Depths - Upper City",
};
for (const id of [34, 36, 38, 32, 44]) {
  if (lfg.get(id - 1) !== WINGS[id]) console.warn(`wing ${id}: Forever's LFGDungeons ${id - 1} is "${lfg.get(id - 1)}", not "${WINGS[id]}"`);
}
const FOREVER_NEW = [2959, 2999, 2998, 3065, 2994, 2974, 2970, 3039, 3001]; // the 9 dungeons Forever added (ATT's instance root = map id)

// ---------------------------------------------------------------- the outside sources
const fdb = S.readForeverDB(path.join(SRC, "foreverdb"));
const helper = S.readHelper(path.join(SRC, "foreverdb"));
const eg = S.readEncounters(path.join(SRC, "eglink"));
const att = S.readAtt(path.join(SRC, "att"));
console.log(`ForeverDB ${fdb.build}, ${fdb.insts.size} instances; EG Link ${eg.size} encounters; ATT ${att.size} instances`);

// ---------------------------------------------------------------- reference pools
// A pool is an instance's own when most of the creatures that use it spawn in that one map (a world pool's
// users are mostly outside, a dungeon's own pool has the odd user that also spawns outside). A pool named
// "<instance> - Zone Drop" belongs to that instance by name and is listed as its Zone Drops, not under any creature.
const refHome = new Map(); // ref -> map id, or 0 when no instance owns it
const refZone = new Set(); // refs that are an instance's Zone Drops
const instanceMaps = new Set(instances.map((i) => i.map));
{
  const users = new Map(); // ref -> Set(creature)
  const note = (creature, entries, seen) => {
    for (const row of entries) {
      if (row.minOrRef >= 0) continue;
      const ref = -row.minOrRef;
      if (!users.has(ref)) users.set(ref, new Set());
      users.get(ref).add(creature);
      if (!seen.has(ref) && refLoot.has(ref)) {
        seen.add(ref);
        note(creature, refLoot.get(ref), seen);
      }
    }
  };
  for (const [id, t] of tpl) if (t.loot && creatureLoot.has(t.loot)) note(id, creatureLoot.get(t.loot), new Set());
  for (const [ref, set] of users) {
    const count = new Map();
    let total = 0;
    for (const c of set) for (const m of (mapsOf.get(c) || new Map()).keys()) { count.set(m, (count.get(m) || 0) + 1); total++; }
    let best = 0, bestN = 0;
    for (const [m, n] of count) if (n > bestN) { best = m; bestN = n; }
    if (total === 0) continue; // only summoned creatures use it: says nothing about where it belongs
    refHome.set(ref, instanceMaps.has(best) && bestN * 2 >= total ? best : 0);
  }
  for (const [ref, name] of refName) {
    const m = name.match(/^(.*?)\s*(?:\([^)]*\))?\s*-\s*Zone Drop\s*$/i);
    if (!m) continue;
    const inst = instances.find((i) => i.name.toLowerCase() === m[1].trim().toLowerCase());
    if (!inst) throw new Error(`pool ${ref} "${name}": no instance named "${m[1]}" in Forever's list`);
    refHome.set(ref, inst.map);
    refZone.add(ref);
  }
}

// ---------------------------------------------------------------- the drop model
// The pre-2024 cmangos core (classic-db dump z2815; the Melting Pot v2 loot rules), LootTemplate::Process:
// - an ungrouped item row rolls on its own at its chance;
// - a group (rows with the same groupid, item rows only) gives at most one item: the explicit chances in row
//   order take their slices of 100%, the rows with chance 0 split what is left evenly;
// - a reference row rolls on its own whatever its group and, on success, processes the referenced template
//   `max` times, only that template's group `row.group` when it is not 0 (all of it when 0). Each pass is
//   independent, so an item that one pass gives with chance q comes with 1-(1-q)^max over the passes
//   (not max*q); the same item from separate rolls combines the same way;
// - a quest-only row (negative chance) drops only for a player on its quest, at the chance's size: listed so,
//   tagged quest. Inside a group it takes its slice like any row, as does a row whose condition drops it; a
//   conditioned row is decided when the corpse is looked at, after the roll.
// expand(): item -> { p: chance of getting it from one kill of this template, fac: "" | "A" | "H", quest: only
// for a player on its quest }.
const groupViolations = [];
function combine(out, item, p, fac, quest) {
  const cur = out.get(item);
  if (!cur) out.set(item, { p, fac, quest: !!quest });
  else {
    cur.p = 1 - (1 - cur.p) * (1 - p);
    if (cur.fac !== fac) cur.fac = "";
    cur.quest = cur.quest && !!quest; // any ordinary roll makes it everyone's
  }
}
// ctx: { map: the instance the list is for (null: no filtering), only: a pool to list on its own (Zone Drops) }
function expand(entries, ctx, depth, out, onlyGroup, where) {
  const groups = new Map();
  for (const row of entries) {
    if (onlyGroup) {
      if (row.minOrRef < 0 || row.group !== onlyGroup) continue; // references live outside the groups
    }
    if (ctx.only && depth === 0 && row.minOrRef >= 0) continue; // listing one pool on its own
    if (row.minOrRef < 0) {
      if (row.chance <= 0 || row.cls === "x") continue;
      const ref = -row.minOrRef;
      if (depth === 0) {
        if (ctx.only) { if (ref !== ctx.only) continue; }
        else if (ctx.map !== null) {
          const home = refHome.get(ref); // undefined: only summoned creatures use it
          if (refZone.has(ref)) continue; // listed as the instance's Zone Drops
          if (home !== undefined && home !== ctx.map) continue; // a world pool, or another map's
        }
      }
      const sub = refLoot.get(ref);
      if (!sub || depth > 8) continue;
      const pass = expand(sub, ctx, depth + 1, new Map(), row.group, "ref " + ref);
      const times = Math.max(1, row.max);
      const c = Math.min(row.chance, 100) / 100;
      for (const [item, q] of pass) combine(out, item, c * (1 - Math.pow(1 - q.p, times)), q.fac || row.cls, q.quest);
    } else if (row.group === 0) {
      if (row.chance !== 0 && row.cls !== "x") combine(out, row.item, Math.min(Math.abs(row.chance), 100) / 100, row.cls, row.chance < 0);
    } else {
      if (!groups.has(row.group)) groups.set(row.group, []);
      groups.get(row.group).push(row);
    }
  }
  if (!ctx.only || depth > 0) {
    for (const [gid, g] of groups) {
      let used = 0, explicit = 0;
      const equal = [];
      for (const row of g) {
        const c = Math.abs(row.chance);
        if (c > 0) {
          explicit += c;
          const p = Math.min(c / 100, Math.max(0, 1 - used));
          used += p;
          if (row.cls !== "x") combine(out, row.item, p, row.cls, row.chance < 0);
        } else equal.push(row);
      }
      if (explicit > 100.0001) groupViolations.push(`${where} group ${gid}: ${explicit}%`);
      const share = equal.filter((r) => r.cls !== "x");
      if (equal.length && used < 1) for (const row of share) combine(out, row.item, (1 - used) / equal.length, row.cls, false);
    }
  }
  return out;
}

function creatureChances(id, map, only) {
  const t = tpl.get(id);
  if (!t || !t.loot || !creatureLoot.has(t.loot)) return new Map();
  return expand(creatureLoot.get(t.loot), { map, only: only || 0 }, 0, new Map(), 0, "creature " + id);
}
function chestChances(entry) {
  const loot = goLootId.get(entry);
  if (!loot || !goLoot.has(loot)) return new Map();
  return expand(goLoot.get(loot), { map: null, only: 0 }, 0, new Map(), 0, "chest " + entry);
}

// Items creatures outside the dungeons and raids drop: not anyone's trash loot, and a boss's rare roll of one is a world drop.
let worldCache = null;
function worldItems() {
  if (worldCache) return worldCache;
  worldCache = new Set();
  for (const [id, maps] of mapsOf) {
    if ([...maps.keys()].every((m) => instanceMaps.has(m))) continue;
    for (const item of creatureChances(id, null).keys()) worldCache.add(item);
  }
  return worldCache;
}

// Worth listing: uncommon or better, any recipe (class 9) or quest item (class 12), in Forever's client.
const RECIPE = 9, QUEST = 12;
function worth(id) {
  const it = items.get(id);
  return !!(it && it.name && (it.quality >= 2 || it.cls === RECIPE || it.cls === QUEST));
}

// ---------------------------------------------------------------- list entries
// entry: { id, name, kind, npc, wing, note, items: Map(item -> { p (0..1, null = unknown), fac, flags: Set, kills }) }
function entry(kind, id, name, npc) {
  return { id, name, kind, npc, wing: "", note: "", items: new Map() };
}
const questFlags = (c) => new Set(c.quest ? ["q"] : []);
function setChances(e, chances) {
  for (const [item, c] of chances) e.items.set(item, { p: c.p, fac: c.fac, flags: questFlags(c), kills: 0 });
}
// Whether a measured rate would mislead: ForeverDB counts every looted kill, but an item that starts a quest
// drops only for those who have not done it (one at a time), and a quest item only for those on the quest.
const forNeed = (id, it) => it.flags.has("q") || (items.get(id) || {}).startQuest > 0;
const FLOOR = 0.0005; // 0.05%: the lists leave out anything rarer (Zone Drops excepted)
// The per-item flags of the loot string, documented in Data.lua's header:
//   m measured in Forever (kills follow), s seen dropping in Forever, n a Forever addition, u no chance known,
//   a Alliance only, h Horde only, w a world drop, q drops only while you are on its quest, t starts a quest.
const FLAG_ORDER = "mnsuahwqt";
const questOf = new Map(); // item -> the quest it starts or is for, for the items flagged q or t
function pct(p) {
  const v = Math.min(p, 1) * 100;
  if (v >= 10) return String(Math.round(v));
  if (v >= 1) return String(Math.round(v * 10) / 10);
  return String(Math.round(v * 100) / 100 || 0.01);
}
const used = new Set();
function encode(e, noFloor) {
  const list = [...e.items].filter(([id, it]) => worth(id) && (it.p === null || noFloor || it.p >= FLOOR));
  const q = (id) => items.get(id).quality;
  list.sort((a, b) => q(b[0]) - q(a[0]) || (b[1].p ?? -1) - (a[1].p ?? -1) || a[0] - b[0]);
  for (const [id] of list) used.add(id);
  return list.map(([id, it]) => {
    const f = new Set(it.flags);
    if (it.fac === "A") f.add("a");
    if (it.fac === "H") f.add("h");
    if (it.p === null) f.add("u");
    if (it.kills > 0) f.add("m");
    if (f.has("m") && f.has("s")) f.delete("s");
    const starts = items.get(id).startQuest;
    if (starts > 0) f.add("t");
    const quest = starts > 0 ? starts : f.has("q") ? questFor.get(id) : 0;
    if (quest && questTitle.has(quest)) questOf.set(id, questTitle.get(quest));
    const letters = [...FLAG_ORDER].filter((c) => f.has(c)).join("");
    let s = `${id}:${it.p === null ? "0" : pct(it.p)}`;
    if (letters) s += ":" + letters;
    if (it.kills > 0) s += ":" + it.kills;
    return s;
  }).join(",");
}

// Where ForeverDB saw each item drop (bosses and trash, by instance), and every item ATT lists under a boss, rare or zone.
const fdbSpread = new Map();
for (const [m, i] of fdb.insts) {
  for (const b of [...i.bosses, { rows: i.trash }]) {
    for (const r of b.rows) {
      if (r.src !== "f") continue;
      if (!fdbSpread.has(r.item)) fdbSpread.set(r.item, new Set());
      fdbSpread.get(r.item).add(m);
    }
  }
}
const attKnown = new Set();
for (const a of att.values()) {
  for (const b of [...a.bosses, ...a.rares]) for (const i of b.items) attKnown.add(i.id);
  for (const i of a.zone) attKnown.add(i.id);
}

// ---------------------------------------------------------------- the classic instances
const out = [];
const stats = { fdbWorld: 0, entries: 0, skippedEmpty: 0, fdbMeasured: 0, fdbSeen: 0, fdbAdded: 0, attAdded: 0, attLost: [], world: 0, zone: 0, hand: 0 };
const nameOf = (id) => {
  const t = tpl.get(id);
  if (!t) throw new Error("hand table: creature " + id + " is not in classic-db");
  return t.name;
};

function classicInstance(inst) {
  const list = [];
  const seen = new Set();
  const byId = (id) => list.find((e) => e.id === id);
  const addCreature = (id, kind, name) => {
    if (seen.has(id)) return null;
    seen.add(id);
    const e = entry(kind, id, name || nameOf(id), id);
    setChances(e, creatureChances(id, inst.map));
    return e;
  };
  const addChest = (go) => {
    if (!goName.has(go)) throw new Error("hand table: chest " + go + " is not a chest in classic-db");
    const e = entry("boss", "go" + go, goName.get(go), 0);
    setChances(e, chestChances(go));
    return e;
  };

  // Encounter bosses, in order, with the wing each ends.
  const encs = (encounters.get(inst.map) || []).sort((a, b) => a.idx - b.idx);
  const markers = new Set(encs.map((e) => wingEnd.get(e.id)).filter(Boolean));
  // Only the instances whose wing ends are all in WINGS have wings (Onyxia's two markers and a one-marker
  // dungeon's own id are not wings).
  const known = [...markers].filter((w) => WINGS[w]).length;
  if (known && known !== markers.size) throw new Error(`${inst.name}: wing ends ${[...markers]} are only partly named in WINGS`);
  const wings = known >= 2;
  let pending = [];
  for (const e of encs) {
    const made = [];
    const stand = STAND_IN[e.id];
    if (stand && stand.chest) {
      made.push(addChest(stand.chest));
    } else if (stand) {
      for (const c of stand.creatures) {
        const b = addCreature(c, "boss");
        if (b) { b.note = stand.note || ""; made.push(b); }
      }
    } else {
      const c = credit.get(e.id);
      if (!c || c.type !== 0) throw new Error(`${inst.name}: encounter ${e.id} "${e.name}" credits ${c ? "type " + c.type : "nothing"}: needs a stand-in`);
      if (!tpl.has(c.id)) throw new Error(`${inst.name}: encounter ${e.id} credits creature ${c.id}, not in classic-db`);
      const b = addCreature(c.id, "boss");
      if (b) made.push(b);
      else if (!byId(c.id)) throw new Error(`${inst.name}: encounter ${e.id} produced no entry`);
    }
    list.push(...made);
    pending.push(...made);
    const w = wingEnd.get(e.id);
    if (w && wings) {
      if (!WINGS[w]) throw new Error(`${inst.name}: wing id ${w} has no name in WINGS`);
      const nm = (lfg.get(w) || WINGS[w]).replace(new RegExp("^" + inst.name.replace(/[.*+?^${}()|[\]\\]/g, "\\$&") + " - "), "");
      for (const p of pending) p.wing = nm;
      pending = [];
    }
  }
  if (wings && pending.length) throw new Error(`${inst.name}: ${pending.length} encounter bosses after the last wing end`);

  // The hand table: bosses, rares and chests the encounters miss.
  const tail = [];
  for (const h of HAND[inst.map] || []) {
    const id = h.go ? "go" + h.go : h.c;
    if (h.go ? false : seen.has(h.c)) continue;
    const e = h.go ? addChest(h.go) : addCreature(h.c, h.rare ? "rare" : "boss");
    if (!e) continue;
    stats.hand++;
    if (h.after !== undefined) {
      const at = list.findIndex((x) => x.id === h.after || x.id === "go" + h.after);
      if (at < 0) throw new Error(`${inst.name}: hand entry ${id} goes after ${h.after}, which is not in the list`);
      e.wing = list[at].wing;
      list.splice(at + 1, 0, e);
    } else tail.push(e);
  }
  list.push(...tail.filter((e) => e.kind === "boss"));

  // Rares and bosses neither list has, spawned here, by level.
  const extra = [...(inMap.get(inst.map) || [])]
    .filter((id) => !seen.has(id) && tpl.has(id) && [2, 3, 4].includes(tpl.get(id).rank))
    .sort((a, b) => tpl.get(a).lvl - tpl.get(b).lvl || a - b);
  const rares = [...tail.filter((e) => e.kind === "rare")];
  for (const id of extra) {
    const e = addCreature(id, tpl.get(id).rank === 3 ? "boss" : "rare");
    if (e.items.size) (e.kind === "boss" ? list : rares).push(e);
  }
  list.push(...rares);
  if (wings) {
    // A rank 3 creature the encounters miss joins the last wing's end; one wing header per run keeps the window clean.
    for (const e of list) if (e.kind === "boss" && !e.wing) throw new Error(`${inst.name}: boss ${e.name} (${e.id}) has no wing`);
  }

  // Zone Drops: the instance's own pool(s), at the chance one creature that uses it gives.
  const zone = entry("zone", "zone", "Zone Drops", 0);
  const zoneItems = new Set();
  for (const [ref, home] of refHome) {
    if (!refZone.has(ref) || home !== inst.map) continue;
    for (const c of inMap.get(inst.map) || []) {
      for (const [item, q] of creatureChances(c, inst.map, ref)) {
        const cur = zone.items.get(item);
        if (!cur) zone.items.set(item, { p: q.p, fac: q.fac, flags: questFlags(q), kills: 0 });
        else if (q.p > cur.p) Object.assign(cur, { p: q.p, flags: questFlags(q) });
        zoneItems.add(item);
      }
    }
  }

  // Trash: what the other creatures here drop that nothing outside the dungeons and raids does.
  const trash = entry("trash", "trash", "Trash", 0);
  const world = worldItems();
  for (const id of inMap.get(inst.map) || []) {
    if (seen.has(id)) continue;
    for (const [item, q] of creatureChances(id, inst.map)) {
      const cur = trash.items.get(item);
      if (!cur || q.p > cur.p) trash.items.set(item, { p: q.p, fac: q.fac, flags: questFlags(q), kills: 0 });
    }
  }
  for (const item of [...trash.items.keys()]) if (world.has(item) || zoneItems.has(item)) trash.items.delete(item);

  // What Forever changed: ForeverDB's drops players recorded, on the bosses it names by creature id.
  const fi = fdb.insts.get(inst.map);
  for (const e of list) {
    if (!e.npc) continue; // a chest
    const rec = fi && fi.bosses.find((b) => b.npc === e.npc);
    if (!rec) continue;
    const rowsF = rec.rows.filter((r) => r.src === "f");
    const K = Math.max(0, ...rowsF.map((r) => r.kills)); // the boss's looted kills the chances are measured over
    const byItem = new Map(rowsF.map((r) => [r.item, r]));
    for (const [item, it] of e.items) {
      const r = byItem.get(item);
      if (!r) continue;
      if (K >= 10 && r.kills > 0 && r.pct > 0 && !forNeed(item, it)) { it.p = r.pct / 100; it.kills = r.kills; stats.fdbMeasured++; }
      else { it.flags.add("s"); stats.fdbSeen++; }
    }
    for (const r of rowsF) {
      if (e.items.has(r.item) || zoneItems.has(r.item) || !worth(r.item) || world.has(r.item)) continue;
      // Forever's own random world drops (ids it added, on bosses of two or more instances, in none of ATT's lists) are world drops, not additions.
      const wd = r.item >= 250000 && !attKnown.has(r.item) && (fdbSpread.get(r.item) || new Set()).size >= 2;
      const it = { p: null, fac: "", flags: new Set([wd ? "w" : "n"]), kills: 0 };
      if (r.kills > 0 && r.pct > 0) { it.p = r.pct / 100; it.kills = r.kills; } else it.flags.add("s");
      e.items.set(r.item, it);
      stats.fdbAdded++;
      if (wd) stats.fdbWorld++;
    }
  }

  // World drops: on a boss or rare, an item under 1% that creatures outside the instances also drop.
  for (const e of list) {
    for (const [item, it] of e.items) {
      if (it.p !== null && it.p < 0.01 && !it.fac && it.kills === 0 && world.has(item)) { it.flags.add("w"); stats.world++; }
    }
  }
  return { list, trash, zone };
}

const lvText = (inst) => levels.get(inst.map) || [0, 0];
const attAdds = []; // { npcs, item } from ATT, applied after every classic instance is built
const results = [];
for (const inst of instances) {
  const r = classicInstance(inst);
  results.push({ inst, ...r });
}

// ATT's Forever additions on classic bosses (the item node is stamped TIMELINE.ADDED_1_60_1): by creature id.
for (const [id, a] of att) {
  if (FOREVER_NEW.includes(id)) continue;
  for (const b of a.bosses) {
    for (const it of b.items.filter((x) => x.added)) attAdds.push({ npcs: b.crs, item: it.id, from: a.name || id });
  }
}
for (const add of attAdds) {
  let hit = null;
  for (const r of results) {
    const e = r.list.find((x) => x.npc && add.npcs.includes(x.npc));
    if (e) { hit = { r, e }; break; }
  }
  if (!hit || !worth(add.item)) { stats.attLost.push(`${add.item} on ${add.npcs.join("/")} (${add.from}: ${hit ? "item " + JSON.stringify(items.get(add.item) || null) : "no list entry"})`); continue; }
  const { r, e } = hit;
  let it = e.items.get(add.item);
  if (!it) {
    const rec = (fdb.insts.get(r.inst.map) || { bosses: [] }).bosses.find((b) => b.npc === e.npc);
    const row = rec && rec.rows.find((x) => x.src === "f" && x.item === add.item);
    it = { p: null, fac: "", flags: new Set(), kills: 0 };
    if (row && row.kills > 0 && row.pct > 0) { it.p = row.pct / 100; it.kills = row.kills; } else if (row) it.flags.add("s");
    e.items.set(add.item, it);
  }
  it.flags.add("n");
  stats.attAdded++;
}

// ---------------------------------------------------------------- the 9 dungeons Forever added
function foreverInstance(map) {
  const a = att.get(map);
  if (!a) throw new Error(`ATT has no instance ${map}`);
  const norm = (s) => s.toLowerCase().replace(/^the\s+/, "");
  const name = missingNames.find((n) => norm(n) === norm(a.name));
  if (!name) throw new Error(`Forever's dungeon finder has no "${a.name}" (ATT ${map}) in Dungeon Entrances' missing list`);
  const fi = fdb.insts.get(map);
  const hp = helper.get(map);
  const list = [];
  const lootOf = (rec, itemList, kind) => {
    const byItem = new Map(((rec && rec.rows) || []).filter((r) => r.src === "f").map((r) => [r.item, r]));
    const m = new Map();
    for (const x of itemList) {
      const r = byItem.get(x.id);
      const it = { p: null, fac: "", flags: new Set(), kills: 0 };
      if (r && r.kills > 0 && r.pct > 0) { it.p = r.pct / 100; it.kills = r.kills; } else if (r) it.flags.add("s");
      m.set(x.id, it);
    }
    return m;
  };
  const ids = new Set();
  for (const b of a.bosses) {
    const egName = (eg.get(b.enc) || {}).name;
    const bossName = egName || b.name;
    if (!bossName) throw new Error(`${name}: encounter ${b.enc} has no name`);
    if (!b.npc) throw new Error(`${name}: encounter ${b.enc} (${bossName}) has no creature id`);
    const helperName = hp && hp.enc.get(b.enc);
    const rec = fi && fi.bosses.find((x) => [helperName, bossName, b.name].includes(x.name));
    const e = entry("boss", b.npc, bossName, b.npc);
    e.items = lootOf(rec, b.items);
    if (ids.has(e.id)) throw new Error(`${name}: creature ${e.id} twice`);
    ids.add(e.id);
    list.push(e);
  }
  for (const r of a.rares.filter((x) => !x.loose)) {
    if (!r.name || !r.items.length || ids.has(r.npc)) continue;
    const e = entry("rare", r.npc, r.name, r.npc);
    e.items = lootOf(null, r.items);
    ids.add(r.npc);
    list.push(e);
  }
  const trash = entry("trash", "trash", "Trash", 0);
  trash.items = lootOf({ rows: fi ? fi.trash : [] }, a.zone);
  const lv = fi && /^(\d+)-(\d+)$/.test(fi.lv) ? fi.lv.split("-").map(Number) : a.levels || [a.lvl, 0];
  return { inst: { map, name, raid: false }, min: lv[0], max: lv[1], list, trash, zone: null, isNew: true };
}
for (const map of FOREVER_NEW) results.push(foreverInstance(map));

// ---------------------------------------------------------------- write
const q = (s) => '"' + s.replace(/\\/g, "\\\\").replace(/"/g, '\\"') + '"';
const idLua = (id) => (typeof id === "number" ? String(id) : q(id));
let sources = 0, flaggedItems = 0;
const body = [];
for (const r of results) {
  const lv = r.isNew ? [r.min, r.max] : lvText(r.inst);
  const parts = [];
  const emit = (e, noFloor, keepEmpty) => {
    const loot = encode(e, noFloor);
    if (!loot && !keepEmpty) { stats.skippedEmpty++; return; }
    let s = `{ id = ${idLua(e.id)}, name = ${q(e.name)}, kind = "${e.kind}", npc = ${e.npc}`;
    if (e.wing) s += `, wing = ${q(e.wing)}`;
    if (e.note) s += `, note = ${q(e.note)}`;
    s += `, loot = "${loot}" },`;
    parts.push("\t\t\t" + s);
    flaggedItems += (loot.match(/:[a-z]/g) || []).length;
    sources++;
  };
  for (const e of r.list) emit(e, false, e.kind === "boss");
  if (r.trash && r.trash.items.size) emit(r.trash, false, false);
  if (r.zone && r.zone.items.size) { emit(r.zone, true, false); stats.zone++; }
  const uid = new Set();
  for (const e of r.list) { if (uid.has(e.id)) throw new Error(`${r.inst.name}: id ${e.id} twice`); uid.add(e.id); }
  body.push(`\t\t{ map = ${r.inst.map}, name = ${q(r.inst.name)}, min = ${lv[0]}, max = ${lv[1]}${r.inst.raid ? ", raid = true" : ""}, list = {`);
  body.push(...parts);
  body.push("\t\t} },");
}
if (groupViolations.length) {
  console.warn(`${groupViolations.length} loot groups over 100%:\n  ` + groupViolations.slice(0, 20).join("\n  "));
  throw new Error("a loot group exceeds 100%: classic-db's data changed, recheck the model");
}

const mit = fs.readFileSync(path.join(SRC, "att", "_repo-root-LICENSE"), "utf8").replace(/\r/g, "").trim().split("\n");
const L = [];
L.push(`-- Loot Browser's data: GENERATED by tools/lootbrowser-data/gen-data.js ${build} - do not edit by hand.`);
L.push(fdb.line);
L.push("-- Data from ForeverDB.net (https://foreverdb.net): drops its players recorded in WoW Forever, with measured chances (GPL-3.0 with an attribution term, NOTICE.txt).");
L.push("-- Data from Efficient Games (https://efficient.games), licensed under CC BY 4.0 (https://creativecommons.org/licenses/by/4.0/).");
L.push("--   Changed: joined with other sources (EG Link's boss names for the dungeons Forever added).");
L.push(`-- Bosses, rares, trash and chances: ${SOURCE_NAME}, GPL-3.0, credited to the cmangos project.`);
L.push("-- The dungeons Forever added, and the items it added on classic bosses: AllTheThings' Forever database (MIT License):");
for (const l of mit) L.push(l ? "--   " + l : "--");
L.push("-- Instances: Forever's dungeon finder (Dungeon Entrances' Data.lua, build " + build + ").");
L.push("-- Item names and quality: Forever's ItemSparse and Item tables (wago.tools); items the client lacks are left out.");
L.push("--");
L.push("-- instances[n] = { map, name, min, max, raid, list = { { id, name, kind, npc, wing, note, loot }, ... } }");
L.push("--   kind: \"boss\", \"rare\", \"trash\" or \"zone\" (what any creature in the instance can drop); id: the creature id,");
L.push("--   \"go<entry>\" for a chest, \"trash\" or \"zone\" (stable: the window and search pages key on it); npc: the creature");
L.push("--   (0 for a chest and the trash and zone lists); wing: the wing the boss is in (Dire Maul, Scarlet Monastery...);");
L.push("--   note: shown in the boss's tooltip.");
L.push("--   loot = \"item:chance[:flags[:kills]],...\", chance in percent per kill, best quality first, then likeliest;");
L.push("--     flags (letters): m measured in Forever (the number after is its looted kills), s seen dropping in Forever");
L.push("--     (the chance is Classic's), n a Forever addition, u no chance known (chance is 0), a Alliance only, h Horde only,");
L.push("--     w a world drop (a boss's or rare's drop under 1% that creatures outside dungeons and raids also drop),");
L.push("--     q drops only while you are on its quest (the chance is for those on it), t starts a quest (drops only for");
L.push("--     those who have not done it, one at a time). A measured rate is never used for q or t on a classic drop:");
L.push("--     ForeverDB counts every looted kill, those who did not need it too.");
L.push("-- items[id] = quality .. name (one digit, then the name). quests[id] = the quest a q or t item is for or starts");
L.push("-- (classic-db's quest_template). newer: Forever's added dungeons with no loot here yet.");
L.push("");
L.push("local _, root = ...");
L.push('local ns = root.Feature("lootbrowser")');
L.push("");
L.push("ns.Data = {");
L.push(`\tbuild = ${q(build)},`);
L.push("\tinstances = {");
L.push(...body);
L.push("\t},");
L.push("\tnewer = {},");
L.push("\titems = {");
for (const id of [...used].sort((a, b) => a - b)) {
  const it = items.get(id);
  L.push(`\t\t[${id}] = ${q(String(Math.max(0, Math.min(9, it.quality))) + it.name)},`);
}
L.push("\t},");
L.push("\tquests = {");
for (const id of [...questOf.keys()].sort((a, b) => a - b)) L.push(`\t\t[${id}] = ${q(questOf.get(id))},`);
L.push("\t},");
L.push("}");
fs.mkdirSync(path.dirname(OUT), { recursive: true });
fs.writeFileSync(OUT, L.join("\n") + "\n");
console.log(`conditions: ${condStats.dropped} rows dropped, ${condStats.faction} faction rows kept`);
console.log(`ForeverDB: ${stats.fdbMeasured} measured chances, ${stats.fdbSeen} seen, ${stats.fdbAdded} additions (${stats.fdbWorld} of them Forever's world drops); ATT: ${stats.attAdded} additions, ${stats.attLost.length} not placed`);
if (stats.attLost.length) console.log("  not placed: " + stats.attLost.join("; "));
console.log(`hand entries ${stats.hand}, zone lists ${stats.zone}, world drops tagged ${stats.world}, empty lists skipped ${stats.skippedEmpty}`);
console.log(`quest items named: ${questOf.size}`);
console.log(`${results.length} instances, ${sources} loot lists, ${used.size} items -> ${path.relative(REPO, OUT)} (${Math.round(fs.statSync(OUT).size / 1024)} KB)`);
