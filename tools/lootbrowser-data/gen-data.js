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
//   Forever, with measured chances), ForeverDB_Helper's Dungeons.lua (each instance's levels in the Forever client)
//   and Raids.lua (Forever's raids), and AllTheThings' Forever database (MIT: items added on classic bosses and
//   trash, the loot of the 9 dungeons Forever added, its world drop list), names of those dungeons' bosses from
//   EG Link (CC BY 4.0).
// - Drop Tables' shared.json (CC BY-SA 4.0): drop counts per creature. It gives an item's chance where it watched clearly
//   more looted kills than ForeverDB (sources.js joinRows).
// - What Forever dropped: an item of Classic's nobody has seen in Forever, over enough corpses that Classic's chance would
//   have shown it, is left out (GONE below; VMaNGOS says in which patch an item first appeared).
// - Content Forever has not opened (common.js CLOSED_MAPS): those raids are written with closed = true.
// - Item names and quality: Forever's own ItemSparse and Item tables (wago.tools, cached in
//   tools/killvalue-data/cache/<build>). An item Forever's client does not have is left out.
//
// The downloads in tools/lootbrowser-data/cache/ (foreverdb/, att/, eglink/, eglink-loot/, droptables/) are untrusted text: sources.js
// and luatext.js parse them and never execute them.
"use strict";
const fs = require("fs");
const path = require("path");
const { load, SOURCE_NAME, CREDIT } = require("../killvalue-data/checked");
const S = require("./sources");
const IMM = require("../killvalue-data/immunities");
const C = require("./common");

const build = process.argv[2];
C.checkBuild(build, "gen-data.js");
const { REPO, SRC } = C.paths(build);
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
// A door with hand = true is one of Forever's new dungeons (its door placed from OpenMap's map): it counts with
// `missing` here, as before Dungeon Entrances had a door for them.
const doors = [...ent.matchAll(/\{ map = (\d+), name = "([^"]+)"(, raid = true)?[^\n]*/g)].map((m) => ({ map: +m[1], name: m[2], raid: !!m[3], hand: /hand = true/.test(m[0]) }));
const instances = doors.filter((d) => !d.hand).map(({ map, name, raid }) => ({ map, name, raid }));
if (instances.length < 20) throw new Error("expected 20+ instances in Dungeon Entrances' Data.lua, found " + instances.length);
const missing = ((ent.match(/missing = \{([^}]*)\}/) || [])[1] || "").match(/"[^"]+"/g) || [];
const missingNames = missing.map((s) => s.slice(1, -1)).concat(doors.filter((d) => d.hand).map((d) => d.name));

// ---------------------------------------------------------------- Forever's tables (wago.tools CSVs, fetched when missing)
const csv = (name, file) => C.csv(build, name, file, true);
const items = C.loadItems(build, true); // id -> { name, quality, cls, sub, startQuest (undefined: ItemSparse lacks the item), sparse }
const lfg = new Map(); // LFGDungeons ID -> Name_lang
{
  const l = csv("LFGDungeons");
  const jId = l.head.indexOf("ID"), jN = l.head.indexOf("Name_lang");
  if (jId < 0 || jN < 0) throw new Error("LFGDungeons.csv lacks ID or Name_lang");
  for (const r of l.rows) lfg.set(+r[jId], r[jN]);
}

// ---------------------------------------------------------------- classic-db
const { columns, rows, raw } = load();
C.fillFromClassic(items, columns, rows);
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
//   a quest in your log (type 9, value1 the quest) keeps it, tagged q: the chance is for those on the quest
//   (Draconic for Dummies, the Red Scepter Shard);
//   an instance script's state (type 18) keeps it: any run can have it (Gordok Tribute);
//   every other condition drops the row: what it needs is not something a list of drops can show. Type 10 is an
//   aura, the Argent Dawn Commission: the Scourgestones drop only for its wearers, from every undead in the
//   Plaguelands and their dungeons, so no boss list carries them; 7 a profession skill; 8 a quest already done
//   (Princess Moira's, A Crumpled Up Note); 12 and 26 an event (Winter Veil hats, a bouquet).
const condRows = new Map();
{
  const c = columns("conditions");
  for (const r of rows("conditions")) condRows.set(+r[c.condition_entry], { type: +r[c.type], a: +r[c.value1], b: +r[c.value2] });
}
const ALLIANCE = 469, HORDE = 67;
const NONE = { fac: "", quest: 0 };
const condMemo = new Map();
function condOf(id) { // null: drop the row; else { fac: "" | "A" | "H", quest: the quest you must be on, 0 for none }
  if (!id) return NONE;
  if (condMemo.has(id)) return condMemo.get(id);
  const c = condRows.get(id);
  let out = null;
  if (c) {
    if (c.type === 6) out = c.a === ALLIANCE ? { fac: "A", quest: 0 } : c.a === HORDE ? { fac: "H", quest: 0 } : null;
    else if (c.type === 9) out = c.a > 0 ? { fac: "", quest: c.a } : null;
    else if (c.type === 18) out = NONE; // an instance script's state (which bosses are dead): any run can have it
    else if (c.type === -1 || c.type === -2) { // AND / OR of two conditions
      const a = condOf(c.a), b = condOf(c.b);
      if (a && b) {
        if (c.type === -1) { // AND: both factions is nobody; a quest on either side is needed
          const fac = a.fac === "" ? b.fac : b.fac === "" || a.fac === b.fac ? a.fac : null;
          out = fac === null ? null : { fac, quest: a.quest || b.quest };
        } else out = { fac: a.fac === b.fac ? a.fac : "", quest: a.quest && b.quest ? a.quest : 0 }; // OR: either will do
      }
    }
  }
  condMemo.set(id, out);
  return out;
}
const condStats = { dropped: 0, faction: 0, quest: 0 };
const condQuest = new Map(); // item -> the quest its row needs you on (condition type 9), for the quest name
function loadLoot(table) { // entry -> [{ item, chance, group, minOrRef, max, cls ("x": dropped, "", "A", "H"), cq (quest needed, 0 none) }]
  const idx = columns(table);
  if (idx.condition_id === undefined) throw new Error(table + " has no condition_id column: classic-db's schema changed");
  const tpl = new Map();
  for (const r of rows(table)) {
    const e = +r[idx.entry];
    const c = condOf(+r[idx.condition_id]);
    const cls = c ? c.fac : "x";
    const cq = c ? c.quest : 0;
    if (!c) condStats.dropped++;
    else if (cls) condStats.faction++;
    if (cq) {
      condStats.quest++;
      if (+r[idx.mincountorref] >= 0 && !condQuest.has(+r[idx.item])) condQuest.set(+r[idx.item], cq);
    }
    const row = {
      item: +r[idx.item], chance: +r[idx.chanceorquestchance], group: +r[idx.groupid],
      minOrRef: +r[idx.mincountorref], max: +r[idx.maxcount], cls, cq,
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
// Bosses, rares and chests the encounter list misses, per map: { c: creature id | go: gameobject entry, after / before:
// the list entry it sits behind / in front of (creature id or "go<entry>"; it joins that entry's wing), rare: listed
// as a rare }. Named creatures with their own loot (ATT lists each with its items) get an entry, so their drops are not
// folded into the Trash list at their own rate. Scorn is not here: he spawns only in the Scourge Invasion event.
const HAND = {
  36: [{ c: 642, before: 643 }], // Deadmines: Sneed's Shredder, Sneed rides it
  189: [ // Scarlet Monastery
    { c: 3976, after: 4542 }, // Scarlet Commander Mograine, Cathedral
  ],
  70: [ // Uldaman: Eric and Olaf are part of The Lost Dwarves beside Baelog
    { c: 6907, after: 6906 },
    { c: 6908, after: 6907 },
    { c: 7023, after: 7228 }, // Obsidian Sentinel (ATT's encounter 748; Forever added items on it)
  ],
  209: [ // Zul'Farrak
    { c: 7604, before: 7796 }, // Sergeant Bly, at the pyramid before Nekrum Gutchewer
    { c: 7797, after: 7267 }, // Ruuzlu, beside Chief Ukorz Sandscalp
  ],
  129: [ // Razorfen Downs
    { c: 7354, rare: true }, // Ragglesnout
    { c: 7356 }, // Plaguemaw the Rotting (no spawn row: ATT ties him to the quest Extinguishing the Idol)
  ],
  109: [ // Sunken Temple
    { c: 5708 }, // Spawn of Hakkar
    { c: 5711, after: 5710 }, // Ogom the Wretched, beside Jammal'an the Prophet
  ],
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
  329: [ // Stratholme
    { c: 11143, after: 10997 }, // Postmaster Malown, Main Gate side
    { c: 16101, after: 10811 }, // Jarien
    { c: 16102, after: 16101 }, // Sothos
    { c: 11058, after: 11143 }, // Fras Siabi, summoned on the Main Gate side
    { c: 11120, before: 10997 }, // Crimson Hammersmith (ATT: in the Hoard on the way to Cannon Master Willey)
    { c: 11121, before: 10436 }, // Black Guard Swordsmith (ATT: outside Baroness Anastari's ziggurat)
  ],
  429: [ // Dire Maul
    { c: 14354, before: 11490 }, // Pusillin, East, met before Zevrim Thornhoof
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
const FOREVER_NEW = S.FOREVER_NEW;

// ---------------------------------------------------------------- the outside sources
const fdb = S.readForeverDB(path.join(SRC, "foreverdb"));
const helper = S.readHelper(path.join(SRC, "foreverdb"));
const raids = S.readRaids(path.join(SRC, "foreverdb"));
const eg = S.readEncounters(path.join(SRC, "eglink"));
const dt = S.readDropTables(path.join(SRC, "droptables"));
const egLoot = S.readEgLoot(path.join(SRC, "eglink-loot"));
const att = S.readAtt(path.join(SRC, "att"));
const attWorld = S.readAttWorld(path.join(SRC, "att")); // item -> added in Forever: ATT's world drop list
const allOver = S.readAttAllOver(path.join(SRC, "att"), items); // Waylaid Crates and Sealed Writs: ATT says they drop all over Azeroth
console.log(`ForeverDB ${fdb.build}, ${fdb.insts.size} instances, ${raids.length} raids; EG Link ${eg.size} encounters; ATT ${att.size} instances, ${attWorld.size} world drops, ${allOver.size} drops all over Azeroth`);
console.log(`Drop Tables of ${dt.built}: ${dt.submissions} submissions, ${dt.mobs.size} creatures; EG Link loot ${egLoot.mobs.size} creatures`);
// classic-db's own items: ForeverDB never adds one of these to a boss (see the ForeverDB pass below).
const classicItem = new Set();
{
  const ii = columns("item_template");
  for (const r of rows("item_template")) classicItem.add(+r[ii.entry]);
}

// ---------------------------------------------------------------- reference pools
// A pool is an instance's own when most of the creatures that use it spawn in that one map (a world pool's
// users are mostly outside, a dungeon's own pool has the odd user that also spawns outside). A pool named
// "<instance> - Zone Drop" belongs to that instance by name and is listed as its Zone Drops, not under any creature.
// Counted over classic-db as it is, not as checked.js leaves it: taking a pool off a creature must not move the pool.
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
  const pools = new Map(); // creature loot template -> the pools it rolls on
  const ci = columns("creature_loot_template");
  for (const r of raw.rows("creature_loot_template")) {
    if (+r[ci.mincountorref] >= 0) continue;
    if (!pools.has(+r[ci.entry])) pools.set(+r[ci.entry], []);
    pools.get(+r[ci.entry]).push({ minOrRef: +r[ci.mincountorref] });
  }
  for (const [id, t] of tpl) if (t.loot && pools.has(t.loot)) note(id, pools.get(t.loot), new Set());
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
// - a quest-only row (negative chance, or a quest-in-log condition) drops only for a player on its quest, at the
//   chance's size: listed so, tagged quest. Inside a group it takes its slice like any row, as does a row whose
//   condition drops it; a conditioned row is decided when the corpse is looked at, after the roll.
// A reference is filtered by where its pool belongs (refHome) at every depth, not only on the creature's own rows.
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
      if (ctx.only && depth === 0) { if (ref !== ctx.only) continue; }
      else if (!ctx.only && ctx.map !== null) { // at every depth: a pool nested in a boss's own pool is filtered the same way
        const home = refHome.get(ref); // undefined: only summoned creatures use it
        if (refZone.has(ref)) continue; // listed as the instance's Zone Drops
        if (home !== undefined && home !== ctx.map) continue; // a world pool, or another map's
      }
      const sub = refLoot.get(ref);
      if (!sub || depth > 8) continue;
      const pass = expand(sub, ctx, depth + 1, new Map(), row.group, "ref " + ref);
      const times = Math.max(1, row.max);
      const c = Math.min(row.chance, 100) / 100;
      for (const [item, q] of pass) combine(out, item, c * (1 - Math.pow(1 - q.p, times)), q.fac || row.cls, q.quest || row.cq > 0);
    } else if (row.group === 0) {
      if (row.chance !== 0 && row.cls !== "x") combine(out, row.item, Math.min(Math.abs(row.chance), 100) / 100, row.cls, row.chance < 0 || row.cq > 0);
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
          if (row.cls !== "x") combine(out, row.item, p, row.cls, row.chance < 0 || row.cq > 0);
        } else equal.push(row);
      }
      if (explicit > 100.0001) groupViolations.push(`${where} group ${gid}: ${explicit}%`);
      const share = equal.filter((r) => r.cls !== "x");
      if (equal.length && used < 1) for (const row of share) combine(out, row.item, (1 - used) / equal.length, row.cls, row.cq > 0);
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
const RECIPE = 9, QUEST = 12, TRADE = 7;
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
const take = (it, r) => { it.p = r.pct / 100; it.kills = r.kills; it.from = r.from; }; // a measured rate
const forNeed = (id, it) => it.flags.has("q") || (items.get(id) || {}).startQuest > 0;
const FLOOR = 0.0005; // 0.05%: the lists leave out anything rarer (Zone Drops excepted)
const MIN_KILLS = S.MIN_KILLS;
const measured = (r) => !!r && r.kills >= MIN_KILLS && r.pct > 0;
// A quest item (class 12, or one that binds as a quest item): Drop Tables never records one.
const BONDING = C.col(items.sparseHead, "Bonding");
const isQuestItem = (id) => { const it = items.get(id); return !!it && (it.cls === QUEST || (!!it.sparse && +it.sparse[BONDING] === 4)); };
// What Forever's players saw a creature drop: ForeverDB's record of it (or none) and Drop Tables' for its creature ids.
const liveRows = (rec, npcs) => S.joinRows(rec ? rec.rows : [], npcs.map((n) => dt.mobs.get(n)).filter(Boolean), isQuestItem);
const isRecipe = (id) => (items.get(id) || {}).cls === RECIPE;
// A world drop (w): an item ATT says drops all over Azeroth (Waylaid Crates, Sealed Writs), or one under 1% that is no
// recipe and that creatures outside the dungeons and raids drop (classic-db) or that is on ATT's world drop list.
const worldTag = (id, it, world) => allOver.has(id) || (!isRecipe(id) && it.p !== null && it.p < 0.01 && !it.fac && (world.has(id) || attWorld.has(id)));
// Owner's call (2026-12-09): a Forever item ATT places in no instance that players saw in 3 or more instances is a
// world drop too, whatever its rate (the Scroll of Imbue drops, Forever's Plans and Patterns). gen-world.js lists them.
const seenInst = S.seenInstances(fdb, dt, att);
const seenWide = (id) => !attKnown.has(id) && (seenInst.get(id) || new Set()).size >= S.SEEN_WIDE;
const wideItems = new Set();
// ForeverDB's row for an item the other sources do not put on this creature: what to list, or a reason to leave it out.
//   A classic-db item: never (ForeverDB credits a boss with what creatures, objects and disenchants nearby give, and
//     with rows classic-db conditions away: the Scourgestones, profession and quest-done drops).
//   A Forever item ATT places elsewhere (another creature, the zone drops): never. ATT does not place it: only on 10+
//     looted kills, and a trade good only when ATT lists it as a world drop (else it is skinning or gathering loot).
//   attHere: ATT lists it on this creature (then ForeverDB only gives its rate).
function fdbAddition(r, attHere) {
  if (classicItem.has(r.item)) return "classic";
  if (!attHere) {
    if (attKnown.has(r.item)) return "elsewhere";
    if (!measured(r)) return "few";
    if ((items.get(r.item) || {}).cls === TRADE && !attWorld.has(r.item) && !allOver.has(r.item)) return "gather";
  }
  const it = { p: null, fac: "", flags: new Set(), kills: 0 };
  if (measured(r) && !forNeed(r.item, it)) take(it, r); else it.flags.add("s");
  return it;
}
const fdbStats = { classic: 0, elsewhere: 0, few: 0, gather: 0, kept: 0, keptAtt: 0, keptAlone: 0, keptWorld: 0, keptWide: 0 };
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
    const quest = starts > 0 ? starts : f.has("q") ? condQuest.get(id) || questFor.get(id) : 0;
    if (quest && questTitle.has(quest)) questOf.set(id, questTitle.get(quest));
    const letters = [...FLAG_ORDER].filter((c) => f.has(c)).join("");
    let s = `${id}:${it.p === null ? "0" : pct(it.p)}`;
    if (letters) s += ":" + letters;
    if (it.kills > 0) s += ":" + it.kills;
    return s;
  }).join(",");
}

// Every item ATT lists in an instance (under a boss, a rare or loose creature, the zone drops or the common boss
// drops), and per creature what ATT lists on it.
const attKnown = S.attPlaced(att);
const attOn = new Map(); // creature -> Set(item)
const onCreature = (c, id) => { if (!attOn.has(c)) attOn.set(c, new Set()); attOn.get(c).add(id); };
for (const a of att.values()) {
  for (const b of a.bosses) for (const i of b.items) for (const c of b.crs) onCreature(c, i.id);
  for (const r of a.rares) for (const i of r.items) onCreature(r.npc, i.id);
  for (const g of a.common) for (const i of g.items) for (const c of g.crs) onCreature(c, i.id);
}

// ---------------------------------------------------------------- the classic instances
const out = [];
const stats = { entries: 0, skippedEmpty: 0, fdbMeasured: 0, fdbSeen: 0, less: 0, trashSeen: 0, attAdded: 0, attTrash: 0, attLost: [], world: 0, zone: 0, hand: 0 };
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
    const next = h.after !== undefined ? h.after : h.before;
    if (next !== undefined) {
      const at = list.findIndex((x) => x.id === next || x.id === "go" + next);
      if (at < 0) throw new Error(`${inst.name}: hand entry ${id} goes beside ${next}, which is not in the list`);
      e.wing = list[at].wing;
      list.splice(h.after !== undefined ? at + 1 : at, 0, e);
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

  // What Forever changed: the drops ForeverDB's and Drop Tables' players recorded, by creature id. Where the source with more
  // kills never saw an item the other did (r.less), Classic's chance stays: a drop or two in the smaller count reads high.
  // So does a sure drop of Classic's that Drop Tables saw as often as its windows would show one.
  const fi = fdb.insts.get(inst.map);
  for (const e of list) {
    if (!e.npc) continue; // a chest
    const rowsF = liveRows(fi && fi.bosses.find((b) => b.npc === e.npc), [e.npc]);
    const byItem = new Map(rowsF.map((r) => [r.item, r]));
    for (const [item, it] of e.items) {
      const r = byItem.get(item);
      if (!r) continue;
      const sure = r.from === "d" && it.p >= 0.95 && S.couldBeSure(r.seen, r.kills);
      if (measured(r) && !r.less && !sure && !forNeed(item, it)) { take(it, r); stats.fdbMeasured++; }
      else { it.flags.add("s"); stats.fdbSeen++; if (measured(r) && r.less) stats.less++; }
    }
    const here = attOn.get(e.npc) || new Set();
    for (const r of rowsF) {
      if (e.items.has(r.item) || zoneItems.has(r.item) || !worth(r.item) || world.has(r.item)) continue; // world: classic random drops
      const it = fdbAddition(r, here.has(r.item));
      if (typeof it === "string") { fdbStats[it]++; continue; }
      const wide = !here.has(r.item) && seenWide(r.item);
      it.flags.add(wide || (!here.has(r.item) && worldTag(r.item, it, world)) ? "w" : "n");
      e.items.set(r.item, it);
      fdbStats.kept++;
      if (here.has(r.item)) fdbStats.keptAtt++;
      else if (wide) { fdbStats.keptWide++; wideItems.add(r.item); }
      else if (it.flags.has("w")) fdbStats.keptWorld++;
      else fdbStats.keptAlone++;
    }
  }

  // World drops on a boss or rare (worldTag): Forever's additions were tagged above.
  for (const e of list) {
    for (const [item, it] of e.items) {
      if (!it.flags.has("n") && !it.flags.has("w") && worldTag(item, it, world)) { it.flags.add("w"); stats.world++; }
    }
  }
  return { list, trash, zone };
}

// Levels: the Forever client's, from ForeverDB_Helper (lvSrc "f"), else ForeverDB's Loot.lua, else classic-db's instance_template.
const lvOf = (map) => S.levelsOf(helper, fdb, map);
const lvText = (inst) => lvOf(inst.map) || levels.get(inst.map) || [0, 0];
const attAdds = []; // { npcs, item } from ATT, applied after every classic instance is built
const results = [];
for (const inst of instances) {
  const r = classicInstance(inst);
  results.push({ inst, ...r });
}

// ATT's Forever additions on classic creatures (the item node is stamped TIMELINE.ADDED_1_60_1): by creature id. An
// encounter's items go to whichever of its creatures has an entry, a creature's own to it, a common drop to each one.
for (const [id, a] of att) {
  if (FOREVER_NEW.includes(id)) continue;
  for (const b of a.bosses) for (const it of b.items.filter((x) => x.added)) attAdds.push({ npcs: b.crs, item: it.id, from: a.name || id });
  for (const r of a.rares) for (const it of r.items.filter((x) => x.added)) attAdds.push({ npcs: [r.npc], item: it.id, from: a.name || id, a });
  for (const g of a.common) for (const c of g.crs) for (const it of g.items.filter((x) => x.added)) attAdds.push({ npcs: [c], item: it.id, from: a.name || id });
}
const fdbRow = (map, npc, item) => {
  const rec = (fdb.insts.get(map) || { bosses: [] }).bosses.find((b) => b.npc === npc);
  return liveRows(rec, [npc]).find((x) => x.item === item);
};
// The classic instance an ATT instance file is about: the one where any of ATT's bosses or rares has an entry.
const resultOfAtt = (a) => {
  const crs = new Set([...a.bosses.flatMap((b) => b.crs), ...a.rares.map((x) => x.npc)]);
  return results.find((x) => x.list.some((e) => e.npc && crs.has(e.npc)));
};
const toTrash = (r, item, row) => { // an ATT addition the instance's ordinary creatures drop: its Trash list, flagged n
  const it = { p: null, fac: "", flags: new Set(["n"]), kills: 0 };
  if (measured(row) && !forNeed(item, it)) take(it, row); else if (row) it.flags.add("s");
  r.trash.items.set(item, it);
  stats.attTrash++;
};
const trashRowOf = (r, item) => ((fdb.insts.get(r.inst.map) || {}).trash || []).find((x) => x.src === "f" && x.item === item);
for (const add of attAdds) {
  let hit = null;
  for (const r of results) {
    const e = r.list.find((x) => x.npc && add.npcs.includes(x.npc));
    if (e) { hit = { r, e }; break; }
  }
  // An ordinary (rank 0) creature ATT lists with its own item, Scarlet Trainee: the item goes to its instance's Trash.
  const r0 = !hit && add.a && add.npcs.every((c) => (tpl.get(c) || {}).rank === 0) && resultOfAtt(add.a);
  if (r0 && worth(add.item)) {
    if (![...r0.list, r0.trash, r0.zone].some((e) => e.items.has(add.item))) toTrash(r0, add.item, trashRowOf(r0, add.item));
    continue;
  }
  if (!hit || !worth(add.item)) { stats.attLost.push(`${add.item} on ${add.npcs.join("/")} (${add.from}: ${hit ? "item " + JSON.stringify(items.get(add.item) || null) : "no list entry"})`); continue; }
  const { r, e } = hit;
  let it = e.items.get(add.item);
  if (!it) {
    const row = fdbRow(r.inst.map, e.npc, add.item);
    it = { p: null, fac: "", flags: new Set(), kills: 0 };
    if (measured(row) && !forNeed(add.item, it)) take(it, row); else if (row) it.flags.add("s");
    e.items.set(add.item, it);
  }
  it.flags.add("n");
  it.flags.delete("w");
  stats.attAdded++;
}

// ATT's Forever additions to a classic instance's zone drops (it names the trash creature): the instance's Trash list,
// at ForeverDB's trash rate when it has one. The instance is found by any of ATT's bosses having an entry in it.
for (const [id, a] of att) {
  if (FOREVER_NEW.includes(id)) continue;
  const adds = a.zone.filter((x) => x.added && worth(x.id));
  if (!adds.length) continue;
  const r = resultOfAtt(a);
  if (!r) { for (const x of adds) stats.attLost.push(`${x.id} in ${a.name || id}'s zone drops (no instance)`); continue; }
  for (const x of adds) {
    if (![...r.list, r.trash, r.zone].some((e) => e.items.has(x.id))) toTrash(r, x.id, trashRowOf(r, x.id));
  }
}

// The Trash and Zone Drops lists keep Classic's chances (no one creature is theirs to measure), but say when a player saw
// the item drop in that instance: from any creature ForeverDB lists there, or any Drop Tables counts that spawns there.
for (const r of results) {
  const fi = fdb.insts.get(r.inst.map);
  const seen = new Set();
  if (fi) for (const b of [...fi.bosses, { rows: fi.trash }]) for (const x of b.rows) if (x.src === "f") seen.add(x.item);
  for (const c of inMap.get(r.inst.map) || []) for (const item of (dt.mobs.get(c) || { items: new Map() }).items.keys()) seen.add(item);
  for (const e of [r.trash, r.zone]) for (const [item, it] of e.items) if (!it.kills && !it.flags.has("s") && seen.has(item)) { it.flags.add("s"); stats.trashSeen++; }
}

// Gone from Forever (owner's OK, 2026-12-22): a Classic drop no player has seen anywhere in Forever, though one source alone
// watched so many corpses of the creatures that drop it in Classic that all of them missing it is under 1 in 1,000: by
// itself, or with its kind, the items of its class that first appeared in the same patch (VMaNGOS's item_template), when
// nobody has seen any of them. By itself: the Argent Dawn turn-ins of patch 1.11 (Bone Fragments, Core of Elements...: 634
// expected over EG Link's corpses, none seen, while other quest items came at 0.87 of Classic's rate). With its kind: the
// class books patches 1.11 and 1.12 put on dungeon bosses (Book of Ferocious Bite V). A whole patch would be too coarse:
// players have seen 1.11's idols, totems and librams. Nothing is listed by hand: the first sighting puts an item (and its
// kind) back at the next run. Left alone: closed raids (nobody has been in), world drops, drops only one faction or a
// quest's takers get, and anything any source saw.
const GONE = 0.001;
const attWorldNew = (i) => attWorld.get(i) === true; // ATT stamps it added in Forever
const firstPatch = new Map(); // item -> the content patch it first appeared in (VMaNGOS counts from 0, patch 1.2)
{
  const v = require("../killvalue-data/vmangos").load();
  const vi = v.columns("item_template");
  if (vi.patch === undefined) throw new Error("VMaNGOS's item_template has no patch column");
  for (const r of v.rows("item_template")) { const i = +r[vi.entry], p = +r[vi.patch]; if (!(firstPatch.get(i) <= p)) firstPatch.set(i, p); }
}
const kindOf = (i) => { const e = items.get(i); return e && firstPatch.has(i) ? `1.${firstPatch.get(i) + 2} ${e.cls}.${e.sub}` : ""; };
const everSeen = S.readForeverSeen(path.join(SRC, "foreverdb"));
for (const i of fdb.insts.values()) for (const b of [...i.bosses, { rows: i.trash }]) for (const r of b.rows) if (r.src === "f") everSeen.add(r.item);
for (const m of dt.mobs.values()) for (const i of m.items.keys()) everSeen.add(i);
for (const i of egLoot.items) everSeen.add(i);
const fdbMobs = new Map(); // ForeverDB's bosses as the other two: creature -> { n: its best-watched row's kills }
for (const i of fdb.insts.values()) for (const b of i.bosses) if (b.npc) fdbMobs.set(b.npc, { n: Math.max(0, ...b.rows.filter((r) => r.src === "f").map((r) => r.kills)) });
const seenKinds = new Set([...everSeen].map(kindOf)); // the kinds with a member someone saw
// An item's id, or its kind's name -> { log: the best source's log chance of missing it all, expected, source, creatures }
const missed = new Map();
for (const [source, mobs] of [["ForeverDB", fdbMobs], ["Drop Tables", dt.mobs], ["EG Link", egLoot.mobs]]) {
  const here = new Map();
  for (const [npc, m] of mobs) {
    if (!m.n) continue;
    for (const [item, c] of creatureChances(npc, null)) {
      if (c.quest || c.fac || everSeen.has(item) || (source === "Drop Tables" && isQuestItem(item))) continue;
      const kind = kindOf(item), p = Math.min(c.p, 0.9999) * (source === "Drop Tables" ? S.DT_KEEP : 1);
      for (const key of kind && !seenKinds.has(kind) ? [item, kind] : [item]) {
        const x = here.get(key) || { log: 0, expected: 0, source, creatures: 0 };
        x.log += m.n * Math.log(1 - p);
        x.expected += m.n * p;
        x.creatures++;
        here.set(key, x);
      }
    }
  }
  for (const [item, x] of here) if (!missed.has(item) || x.log < missed.get(item).log) missed.set(item, x);
}
const isGone = (key) => missed.has(key) && Math.exp(missed.get(key).log) < GONE;
// Every item the test calls gone, on a list here or not: written to Data.lua's header, which gen-world.js reads.
const goneAll = [...missed.keys()].filter((k) => typeof k === "number" && worth(k) && !attWorldNew(k) && (isGone(k) || isGone(kindOf(k)))).sort((a, b) => a - b);
const goneItems = new Map(); // item -> rows taken out
for (const r of results) {
  if (C.CLOSED_MAPS.has(r.inst.map)) continue;
  for (const e of [...r.list, r.trash, r.zone]) {
    for (const [item, it] of [...e.items]) {
      if (it.kills || it.p === null || it.fac || ["s", "n", "w", "q"].some((f) => it.flags.has(f)) || everSeen.has(item)) continue;
      if (!worth(item) || it.p < FLOOR || !(isGone(item) || isGone(kindOf(item)))) continue;
      e.items.delete(item);
      goneItems.set(item, (goneItems.get(item) || 0) + 1);
    }
  }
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
  // Every item ForeverDB saw anywhere in this instance: an ATT item it saw only on another list is still marked seen.
  const seenHere = new Set();
  if (fi) for (const b of [...fi.bosses, { rows: fi.trash }]) for (const r of b.rows) if (r.src === "f") seenHere.add(r.item);
  for (const c of new Set([...a.bosses.flatMap((b) => [b.npc, ...b.crs]), ...a.rares.map((r) => r.npc)])) for (const item of (dt.mobs.get(c) || { items: new Map() }).items.keys()) seenHere.add(item);
  const noWorld = new Set(); // no classic-db creature outside drops a Forever item: only ATT's world list and allOver tag w here
  // ATT's items for the entry, at ForeverDB's or Drop Tables' rate where its row has 10+ looted kills; then their own rows
  // that ATT lacks (fdbAddition: Forever's items only, 10+ kills, not placed elsewhere by ATT, not gathering loot).
  const lootOf = (rec, npcs, itemList) => {
    const byItem = new Map(liveRows(rec, npcs).map((r) => [r.item, r]));
    const m = new Map();
    for (const x of itemList) {
      if (m.has(x.id)) continue;
      const r = byItem.get(x.id);
      const it = { p: null, fac: "", flags: new Set(), kills: 0 };
      if (measured(r) && !forNeed(x.id, it)) take(it, r); else if (r || seenHere.has(x.id)) it.flags.add("s");
      m.set(x.id, it);
    }
    for (const r of byItem.values()) {
      if (m.has(r.item) || !worth(r.item)) continue;
      const it = fdbAddition(r, false);
      if (typeof it === "string") { fdbStats[it]++; continue; }
      if (seenWide(r.item)) { it.flags.add("w"); fdbStats.keptWide++; wideItems.add(r.item); }
      else if (worldTag(r.item, it, noWorld)) { it.flags.add("w"); fdbStats.keptWorld++; } else fdbStats.keptAlone++;
      fdbStats.kept++;
      m.set(r.item, it);
    }
    return m;
  };
  const fdbRec = (names, npc) => fi && fi.bosses.find((x) => (npc && x.npc === npc) || names.includes(x.name));
  const commonOf = (crs) => a.common.filter((g) => g.crs.some((c) => crs.includes(c))).flatMap((g) => g.items);
  const ids = new Set();
  for (const b of a.bosses) {
    const egName = (eg.get(b.enc) || {}).name;
    const bossName = egName || b.name;
    if (!bossName) throw new Error(`${name}: encounter ${b.enc} has no name`);
    if (!b.npc) throw new Error(`${name}: encounter ${b.enc} (${bossName}) has no creature id`);
    const helperName = hp && hp.enc.get(b.enc);
    const e = entry("boss", b.npc, bossName, b.npc);
    const inside = a.rares.filter((r) => r.enc === b.enc).flatMap((r) => r.items); // creatures ATT lists inside the encounter
    e.items = lootOf(fdbRec([helperName, bossName, b.name], 0), [...new Set([b.npc, ...b.crs])], [...b.items, ...inside, ...commonOf(b.crs)]);
    if (ids.has(e.id)) throw new Error(`${name}: creature ${e.id} twice`);
    ids.add(e.id);
    list.push(e);
  }
  // ATT's other creatures with loot: one under its RARES header or described as a rare spawn is a rare; one listed
  // loose in the instance (Deathless Marrow, Bossman Toof) is a boss, after the encounters.
  const rares = [];
  for (const r of a.rares) {
    if (!r.name || ids.has(r.npc) || r.enc) continue;
    const own = [...r.items, ...commonOf([r.npc])];
    if (!own.length) continue;
    const e = entry(r.loose && !r.rareSpawn ? "boss" : "rare", r.npc, r.name, r.npc);
    e.items = lootOf(fdbRec([r.name], r.npc), [r.npc], own);
    ids.add(r.npc);
    (e.kind === "boss" ? list : rares).push(e);
  }
  list.push(...rares);
  const trash = entry("trash", "trash", "Trash", 0);
  trash.items = lootOf({ rows: fi ? fi.trash : [] }, [], a.zone);
  const lv = lvOf(map) || a.levels || [a.lvl, 0];
  return { inst: { map, name, raid: false }, min: lv[0], max: lv[1], list, trash, zone: null, isNew: true };
}
for (const map of FOREVER_NEW) results.push(foreverInstance(map));

// ---------------------------------------------------------------- write
// What each boss and rare is immune to (0.66.0, owner: immunities "applies to bosses and raids too"): VMaNGOS's
// creature data through killvalue-data/immunities.js, the letters Core/Immunity.lua names.
const immune = IMM.build();
stats.immune = 0;
stats.immuneNamed = []; // a creature VMaNGOS names otherwise: printed to check the ids are the same creature
// Forever's launch raids (0.66.1, owner's OK 2026-12-21). Its developers: "no bosses in any of the three launch raids
// will have damage immunities, though trash mobs might be another story" (WoW Forever Podcast episode 9, 2026-12-03,
// about 16:30, as Warcraft Tavern and Gamingcy reported it; Gamingcy: no bleed or poison immunities). Their bosses
// lose the damage schools, Bleed and Poison; trash and rares keep VMaNGOS's letters. Onyxia also loses Taunt:
// Warcraft Tavern's Forever Onyxia guide says Classic's taunt immunity is "not the case in Forever". A raid Forever
// opens later keeps VMaNGOS's letters until Forever says otherwise.
const LAUNCH_RAIDS = new Map([[3052, "The Barrow Deeps"], [2981, "Hyjal Summit"], [249, "Onyxia's Lair"]]);
const LAUNCH_DROP = "phfnosaBQ"; // the damage schools (immunities.js SCHOOLS), Bleed, Poison
const ONYXIA = 10184;
for (const [map, name] of LAUNCH_RAIDS) {
  if (!raids.some((x) => x.map === map && x.name === name)) throw new Error(`launch raid ${map} ${name} is not in ForeverDB_Helper's Raids.lua: check the list`);
}
stats.launchDropped = [];
const launchLetters = (map, e, imm) => {
  if (!imm || e.kind !== "boss" || !LAUNCH_RAIDS.has(map)) return imm;
  const drop = LAUNCH_DROP + (e.npc === ONYXIA ? "G" : "");
  const kept = [...imm].filter((ch) => !drop.includes(ch)).join("");
  if (kept !== imm) stats.launchDropped.push(`${e.name} ${[...imm].filter((ch) => drop.includes(ch)).join("")}`);
  return kept;
};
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
    const imm = launchLetters(r.inst.map, e, e.npc && immune.letters.get(e.npc));
    if (imm) { s += `, imm = "${imm}"`; stats.immune++; }
    if (imm && immune.names.get(e.npc) !== e.name) stats.immuneNamed.push(e.npc + " " + e.name + " / " + immune.names.get(e.npc));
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
  const closed = C.CLOSED_MAPS.has(r.inst.map) ? ", closed = true" : "";
  body.push(`\t\t{ map = ${r.inst.map}, name = ${q(r.inst.name)}, min = ${lv[0]}, max = ${lv[1]}${r.inst.raid ? ", raid = true" : ""}${closed}, list = {`);
  body.push(...parts);
  body.push("\t\t} },");
}
const closedAbsent = [...C.CLOSED_MAPS.keys()].filter((m) => !results.some((r) => r.inst.map === m)); // not in Forever's dungeon finder
// newer: Forever's raids (ForeverDB_Helper's Raids.lua) whose map has no instance here, so no loot yet.
const newer = raids.filter((x) => !results.some((r) => r.inst.map === x.map)).map((x) => x.name);
if (groupViolations.length) {
  console.warn(`${groupViolations.length} loot groups over 100%:\n  ` + groupViolations.slice(0, 20).join("\n  "));
  throw new Error("a loot group exceeds 100%: classic-db's data changed, recheck the model");
}

const mit = fs.readFileSync(path.join(SRC, "att", "_repo-root-LICENSE"), "utf8").replace(/\r/g, "").trim().split("\n");
const L = [];
L.push(`-- Loot Browser's data: GENERATED by tools/lootbrowser-data/gen-data.js ${build} - do not edit by hand.`);
L.push(fdb.line);
L.push("-- Data from ForeverDB.net (https://foreverdb.net): drops its players recorded in WoW Forever, with measured chances,");
L.push("--   each instance's levels and Forever's raids (GPL-3.0 with an attribution term, NOTICE.txt).");
L.push(`-- Drop counts: ${dt.credit} (data of ${dt.built}),`);
L.push("--   licensed under CC BY-SA 4.0 (https://creativecommons.org/licenses/by-sa/4.0/), its imports' notices in NOTICE.txt.");
L.push("--   Changed: turned into chances per looted kill, used only where they rest on clearly more kills than ForeverDB's; shared");
L.push("--   here under GPL-3.0, a license CC BY-SA 4.0 names as compatible.");
L.push("-- Data from Efficient Games (https://efficient.games), licensed under CC BY 4.0 (https://creativecommons.org/licenses/by/4.0/).");
L.push("--   Changed: joined with other sources (EG Link's boss names for the dungeons Forever added; which items it ever saw).");
L.push(`-- Bosses, rares, trash and chances: ${SOURCE_NAME}, GPL-3.0, credited to the cmangos project.`);
L.push(...CREDIT);
L.push(`-- What bosses and rares are immune to, and the patch an item first appeared in: the ${immune.sourceName},`);
L.push("--   GPL-2.0-or-later, credited to the VMaNGOS project.");
L.push("--   Changed: bosses of Forever's launch raids have no damage, Bleed or Poison immunity, and Onyxia none to Taunt");
L.push("--   (Forever's developers, WoW Forever Podcast episode 9, 2026-12-03; Warcraft Tavern's Forever Onyxia guide).");
L.push("-- The dungeons Forever added, the items it added on classic bosses and trash, and its world drop list: AllTheThings'");
L.push("-- Forever database (MIT License):");
for (const l of mit) L.push(l ? "--   " + l : "--");
L.push("-- Instances: Forever's dungeon finder (Dungeon Entrances' Data.lua, build " + build + ").");
L.push("-- Item names and quality: Forever's ItemSparse and Item tables (wago.tools); items the client lacks are left out.");
L.push("--");
L.push("-- instances[n] = { map, name, min, max, raid, closed, list = { { id, name, kind, npc, wing, note, imm, loot }, ... } }");
L.push("--   min, max: the levels the Forever client gives (ForeverDB_Helper), else classic-db's; closed: Forever has not");
L.push("--   opened it yet (common.js CLOSED_MAPS).");
L.push("--   kind: \"boss\", \"rare\", \"trash\" or \"zone\" (what any creature in the instance can drop); id: the creature id,");
L.push("--   \"go<entry>\" for a chest, \"trash\" or \"zone\" (stable: the window and search pages key on it); npc: the creature");
L.push("--   (0 for a chest and the trash and zone lists); wing: the wing the boss is in (Dire Maul, Scarlet Monastery...);");
L.push("--   note: shown in the boss's tooltip; imm: what the creature is immune to, a letter each (Core/Immunity.lua).");
L.push("--   loot = \"item:chance[:flags[:kills]],...\", chance in percent per kill, best quality first, then likeliest;");
L.push("--     flags (letters): m measured in Forever over 10 or more looted kills of the item's row (the number after),");
L.push("--     s seen dropping in Forever (the chance is Classic's), n a Forever addition (ATT says so, or players saw a");
L.push("--     Forever item ATT places nowhere else over 10+ looted kills), u no chance known (chance is 0), a Alliance only,");
L.push("--     h Horde only, w a world drop (an item ATT says drops all over Azeroth, the Waylaid Crates and Sealed Writs; a");
L.push("--     drop under 1%, never a recipe, that creatures outside dungeons and raids or ATT's world drop list also have; or");
L.push("--     a Forever item ATT places in no instance that players saw in 3 or more instances),");
L.push("--     q drops only while you are on its quest (the chance is for those on it), t starts a quest (drops only for");
L.push("--     those who have not done it, one at a time). A measured rate is never used for q or t:");
L.push("--     the counts take every looted kill, those who did not need it too.");
L.push("--   Left out: Classic drops nobody has seen in Forever over enough corpses to tell (gen-data.js GONE):");
L.push("--   gone: " + goneAll.map((i) => `${i} ${items.get(i).name}`).join(", "));
L.push("-- items[id] = quality .. name (one digit, then the name). quests[id] = the quest a q or t item is for or starts");
L.push("-- (classic-db's quest_template). newer: Forever's raids with no loot here yet (ForeverDB_Helper's Raids.lua).");
L.push("");
L.push("local _, root = ...");
L.push('local ns = root.Feature("lootbrowser")');
L.push("");
L.push("ns.Data = {");
L.push(`\tbuild = ${q(build)},`);
L.push("\tinstances = {");
L.push(...body);
L.push("\t},");
L.push(`\tnewer = {${newer.length ? " " + newer.map(q).join(", ") + " " : ""}},`);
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
console.log(`conditions: ${condStats.dropped} rows dropped, ${condStats.faction} faction rows kept, ${condStats.quest} quest-in-log rows kept as q`);
console.log(`Seen in Forever: ${stats.fdbMeasured} Classic drops measured, ${stats.fdbSeen} seen; additions kept ${fdbStats.kept} (${fdbStats.keptAtt} on ATT's list, ${fdbStats.keptAlone} players' counts alone over 10+ kills, ${fdbStats.keptWorld} world drops, ${fdbStats.keptWide} seen in 3+ instances (${wideItems.size} items) as world drops), left out: ${fdbStats.classic} classic items, ${fdbStats.elsewhere} ATT places elsewhere, ${fdbStats.few} under 10 kills, ${fdbStats.gather} gathering loot`);
{
  const all = results.flatMap((r) => [...r.list, r.trash, r.zone].filter(Boolean).map((e) => ({ r, e })));
  const by = { f: 0, d: 0 };
  for (const { e } of all) for (const it of e.items.values()) if (it.kills) by[it.from]++;
  console.log(`measured by: ForeverDB ${by.f}, Drop Tables ${by.d}; kept at Classic's chance because the larger count never saw it: ${stats.less}; trash and zone rows marked seen: ${stats.trashSeen}`);
  if (process.argv.includes("--additions")) for (const { r, e } of all) for (const [id, it] of e.items) if (it.from === "d" && (it.flags.has("n") || it.flags.has("w")) && !(attOn.get(e.npc) || new Set()).has(id)) console.log(`  Drop Tables adds: ${r.inst.name} / ${e.name}: ${id} ${items.get(id).name} ${pct(it.p)}% of ${it.kills} ${[...it.flags].join("")}${attKnown.has(id) ? " (ATT knows it)" : ""}`);
}
console.log(`gone (nobody saw it in Forever, under ${GONE}):\n` + (goneAll.map((i) => { const k = isGone(i) ? i : kindOf(i), x = missed.get(k); return `  ${i} ${items.get(i).name}: ${goneItems.get(i) || 0} rows taken out; ${k === i ? "" : `with its kind (patch, class) ${k}: `}${x.source} expected ${x.expected.toFixed(1)} on ${x.creatures} creatures`; }).join("\n") || "  none"));
console.log(`ATT: ${stats.attAdded} additions on creatures, ${stats.attTrash} on classic trash, ${stats.attLost.length} not placed`);
if (stats.attLost.length) console.log("  not placed: " + stats.attLost.join("; "));
console.log(`closed: ${results.filter((r) => C.CLOSED_MAPS.has(r.inst.map)).length} instances (not in the dungeon finder: ${closedAbsent.map((m) => C.CLOSED_MAPS.get(m)).join(", ") || "none"}); newer: ${newer.join(", ") || "none"}`);
console.log(`hand entries ${stats.hand}, zone lists ${stats.zone}, world drops tagged ${stats.world}, empty lists skipped ${stats.skippedEmpty}`);
console.log(`quest items named: ${questOf.size}`);
console.log(`immunities: ${stats.immune} bosses and rares` + (stats.immuneNamed.length ? "; named otherwise in VMaNGOS: " + stats.immuneNamed.join("; ") : ""));
console.log(`launch raid bosses, dropped: ${stats.launchDropped.join("; ") || "none"}`);
console.log(`${results.length} instances, ${sources} loot lists, ${used.size} items -> ${path.relative(REPO, OUT)} (${Math.round(fs.statSync(OUT).size / 1024)} KB)`);
