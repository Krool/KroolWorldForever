// Builds KroolWorldForever/Features/LootBrowser/TabUpgrades.lua: the candidate gear for Loot Browser's
// Upgrades tab, with each piece's required level, the level it is listed at, slot, kind, class limit and
// where it comes from.
//
//   node tools/lootbrowser-data/gen-upgrades.js <build>
//
// It also writes `equip`: the stats Forever's items give through their on-equip spells (ItemEffect, ItemXItemEffect,
// SpellEffect; equipstats.js), for every item that has one, candidate or not (Upgrades reads them first, so the
// stats do not depend on the client's language). compare-equipstats.js checks them against the English parser.
// And `proc`: what each weapon's "Chance on hit:" gives on average over a fight (procstats.js: Forever's ItemEffect,
// SpellEffect, SpellMisc and SpellDuration; the rate from classic-db's item_template, else 1 a minute).
// And `sets`: each item set's pieces and bonuses (setbonus.js: ForeverDB's GearSets.lua and GearSetBonus.lua, and
// ItemSparse's ItemSet column), so a swap can count the set bonuses it breaks or completes.
//
// Run it after the other Loot Browser generators: it reads Data.lua and the Tab*.lua files they write.
//
// Sources (credited in the file this writes and in README.md's License section):
// - ForeverDB.net (GPL-3.0 with an attribution term): ForeverDB/Data/GearSources.lua (its gear finder's item
//   table: a line per item with where it comes from; read its header comment), Data/Gear.lua's `ns.prof`
//   (which armor and weapon kinds each class may use, from which level in Forever) and `ns.gear` (each item's stats,
//   armor and weapon damage in Forever: Upgrades scores with them at once, 0.71.0) and Data/QuestForever.lua
//   (quest titles and levels). Its QuestQuestie.lua (QuestieDB, GPL-3.0) names the quests the others leave
//   untitled.
// - Forever's own Item and ItemSparse tables (wago.tools CSVs in killvalue-data's cache): names, quality,
//   required level, item level, equip slot, kind, class limit and binding. Items the client lacks come from
//   AllTheThings' item export (MIT), then from cmangos classic-db's item_template (GPL-3.0).
// - Loot Browser's own Data.lua (boss and rare drops) and its catalog tabs (TabCrafting, TabFactions, TabPvP,
//   TabWorld): sources GearSources lacks.
// - AllTheThings' zone files (MIT, cache/att/zones): gear its outdoor creatures drop, rares above all, for items in
//   Forever's ItemSparse or that ATT says Forever added, when they have no better source. And what Forever added
//   (0.61.0): quest rewards, vendors' wares and trades in the zone files and in the dungeon, expansion feature,
//   holiday, PvP, secrets and character folders.
// - cmangos classic-db: quest rewards GearSources lacks (only items Forever's ItemSparse has), each quest's
//   class and faction limit and zone, vendors' factions.
//
// Left out: content Forever has not opened (common.js CLOSED_MAPS, CLOSED_NPCS, CLOSED_CONTAINERS; a quest in a closed zone; the
// Zandalar Tribe and Brood of Nozdormu, whose standing comes only from closed raids; Classic guesses that lead into
// closed raids another way, and the Frozen Rune crafts: "closed content the lists do not name"), classic honor rank gear
// (Forever's quartermasters sell only the Premier versions: ATT's .nyi/pvp gear.lua), random-suffix items (the
// tab scores the base item, which has no stats), quests not yet in the game (<NYI>), and any item left with no
// source.
//
// Nothing is downloaded: everything is read from the local caches (tools/lootbrowser-data/cache and
// killvalue-data's). The downloads are untrusted text, read as text and never run. The generator throws on a
// shape it does not understand and prints its counts.
"use strict";
const fs = require("fs");
const path = require("path");
const { load } = require("../killvalue-data/checked");
const C = require("./common");
const EQUIP = require("./equipstats");
const PROC = require("./procstats");
const SETS = require("./setbonus");
const { readDropTables } = require("./sources");

const build = process.argv[2];
C.checkBuild(build, "gen-upgrades.js");
const { SRC, FEATURE } = C.paths(build);
const OUT = path.join(FEATURE, "TabUpgrades.lua");
const FDB = path.join(SRC, "foreverdb", "ForeverDB", "Data");
const unq = (s) => s.replace(/\\(.)/g, "$1");
const CLOSED_MAPS = C.CLOSED_MAPS;
const CLOSED_NPCS = C.CLOSED_NPCS;
const CLOSED_CONTAINERS = C.CLOSED_CONTAINERS;
// Reputations earned only inside a closed raid: Zul'Gurub's Zandalar Tribe, Ahn'Qiraj's Brood of Nozdormu.
const CLOSED_FACTIONS = new Map([
  [270, "Zandalar Tribe"],
  [910, "Brood of Nozdormu"],
]);
const CLOSED_FACTION_NAMES = new Set(CLOSED_FACTIONS.values());
// Reputations only one faction can earn (their sources are that side's): faction id -> side.
const FACTION_SIDE = new Map([
  [47, "a"], [54, "a"], [69, "a"], [72, "a"], [509, "a"], [589, "a"], [730, "a"], [890, "a"], [2799, "a"],
  [68, "h"], [76, "h"], [81, "h"], [510, "h"], [530, "h"], [729, "h"], [889, "h"], [2798, "h"],
]);
const NYI = /<NYI>|<TXT>|\bNYI\b|\[PH\]|DEPRECATED|\bUNUSED\b|<TEST>/i;
const stats = {};
const bump = (k, n = 1) => (stats[k] = (stats[k] || 0) + n);
// Drop Tables' counts (CC BY-SA 4.0): an outdoor creature its players saw give the item is seen in Forever, whatever
// ForeverDB has (k off). Its rate fills in only where no source gives a chance, over 10 or more corpses (gen-data.js's rule).
const dt = readDropTables(path.join(SRC, "droptables"));
function seenOnCreature(id, s) {
  if ((s.kind !== "m" && s.kind !== "R") || !s.npc) return;
  const m = dt.mobs.get(s.npc), drops = m && m.items.get(id);
  if (!drops) return;
  if (s.k) { s.k = false; bump("creatureSeenByDropTables"); }
  if (!(s.pct > 0) && s.text && m.n >= 10) { s.pct = (100 * drops) / m.n; bump("creatureRateFromDropTables"); }
}

// ---------------------------------------------------------------- ForeverDB's quest titles and levels
// ns.qfQuests (Forever's own: "title|level|min level|..."), ns.qqQuests (QuestieDB's: "title|level|min level|...").
function questTable(file, name) {
  const text = fs.readFileSync(path.join(FDB, file), "utf8");
  const a = text.indexOf("ns." + name + " = {");
  if (a < 0) throw new Error(file + " has no ns." + name);
  const b = text.indexOf("\n}", a);
  const out = new Map();
  for (const m of text.slice(a, b).matchAll(/^\[(\d+)\]="((?:[^"\\]|\\.)*)"/gm)) {
    const f = unq(m[2]).split("|");
    out.set(+m[1], { title: f[0] || "", min: +f[2] || 0 });
  }
  if (out.size < 100) throw new Error(`ns.${name} in ${file} not understood`);
  return out;
}
const qfQuests = questTable("QuestForever.lua", "qfQuests");
const qqQuests = questTable("QuestQuestie.lua", "qqQuests");
// Creature names for the ids GearSources leaves as "NPC 123": ns.qfNpcNames ("name"), ns.qqNpc ("name|spots").
const npcNames = new Map();
for (const [file, name] of [["QuestQuestie.lua", "qqNpc"], ["QuestForever.lua", "qfNpcNames"]]) {
  const t = questTable(file, name);
  for (const [id, e] of t) if (e.title && !/^NPC \d+$|^Rare #\d+$/.test(e.title)) npcNames.set(id, e.title);
}
const npcName = (id, text) => (/^NPC \d+$|^Rare #\d+$/.test(text) ? npcNames.get(id) || "" : text);

// ---------------------------------------------------------------- ForeverDB's gear table
const gsText = fs.readFileSync(path.join(FDB, "GearSources.lua"), "utf8");
const credit = gsText.split(/\r?\n/)[0];
if (!credit.startsWith("-- Data: ForeverDB.net (https://foreverdb.net)")) throw new Error("GearSources.lua's first line is not ForeverDB's credit line any more");
const fdbBuild = (credit.match(/build (\d+\.\d+\.\d+\.\d+)/) || [])[1];
if (fdbBuild !== build) console.warn(`note: ForeverDB's GearSources.lua is for build ${fdbBuild}, not ${build}`);

// ns.gfInst / ns.gfVendor: [key]="a^b^c" one per line segment of their single line.
function tableOf(name) {
  const m = gsText.match(new RegExp("^ns\\." + name + " = \\{(.*)\\}\\s*$", "m"));
  if (!m) throw new Error("GearSources.lua has no ns." + name);
  const out = new Map();
  for (const e of m[1].matchAll(/\[(\d+)\]="((?:[^"\\]|\\.)*)"/g)) out.set(+e[1], unq(e[2]).split("^"));
  if (out.size === 0) throw new Error("ns." + name + " is empty or not understood");
  return out;
}
const inst = tableOf("gfInst"); // instance map id -> [name, kind, uiMap, x, y, zone, label, bosses]
const vendor = tableOf("gfVendor"); // npc -> [name, uiMap, x, y]

const a0 = gsText.indexOf("ns.gfItemText = [==[");
if (a0 < 0) throw new Error("GearSources.lua has no ns.gfItemText");
const a1 = gsText.indexOf("]==]", a0);
if (a1 < 0) throw new Error("GearSources.lua's gfItemText is not closed");
const gfLines = gsText.slice(a0 + "ns.gfItemText = [==[".length, a1).split("\n").filter((l) => l.trim());
const STAND = { 4: "Friendly", 5: "Honored", 6: "Revered", 7: "Exalted" }; // ForeverDB's scale: 0 Hated .. 7 Exalted (GearFinder.lua)
const gear = new Map(); // id -> { side, flags, groups, srcs: [ source ] }
for (const l of gfLines) {
  const f = l.split("|");
  if (f.length !== 8) throw new Error("gear line not understood: " + l.slice(0, 100));
  const id = parseInt(f[0], 36);
  if (!(id > 0)) throw new Error("gear id not understood: " + l.slice(0, 100));
  const side = f[4] === "a" || f[4] === "h" ? f[4] : "";
  if (f[4] && !side) throw new Error("gear side not understood: " + l.slice(0, 100));
  const srcs = [];
  for (const raw of f[7].split("~")) {
    if (!raw) continue;
    const s = Source(raw.split("^"), side, f[2]);
    if (s) srcs.push(s);
  }
  gear.set(id, { side, flags: f[3], groups: f[2], srcs });
}
// One source segment -> a source { kind, side, text, map, pct, k (Classic data only), ... } or null.
// Segments are "kind^fields...^label"; labels: s seen in Forever, f Forever client, c clue, k Classic data.
function Source(p, itemSide, groups) {
  const k = p[0];
  const sd = (v) => (v === "a" || v === "h" ? v : itemSide);
  const num = (v) => (v === undefined || v === "" || isNaN(+v) ? 0 : +v);
  const classicOnly = (lab) => lab === "k" || lab === "c";
  switch (k) {
    case "q": {
      if (p.length !== 6 && p.length !== 10) throw new Error("quest source shape: " + p.join("^"));
      const qid = +p[1];
      let t = p[2];
      if (/^Quest \d+$/.test(t)) t = (qfQuests.get(qid) || {}).title || (qqQuests.get(qid) || {}).title || "";
      const min = num(p[3]) || (qfQuests.get(qid) || {}).min || 0;
      return { kind: "q", side: sd(p[4]), text: t, map: p.length === 10 ? num(p[6]) : 0, pct: 0, quest: qid, min, k: classicOnly(p[5]) };
    }
    case "V": {
      if (p.length !== 5) throw new Error("vendor source shape: " + p.join("^"));
      const v = vendor.get(+p[1]);
      const name = v ? npcName(+p[1], v[0]) : "";
      return { kind: "V", side: sd(p[3]), text: name, map: v ? num(v[1]) : 0, pct: 0, npc: +p[1], k: classicOnly(p[4]) };
    }
    case "d": {
      if (p.length !== 6) throw new Error("dungeon source shape: " + p.join("^"));
      // A Classic-only boss chance on a world drop is the boss's share of the world-drop pool: a world drop.
      // (classic: Classic data only, like k, but not written: the window says nothing of it on a world drop.)
      if (classicOnly(p[5]) && groups.includes("w")) return { kind: "w", side: itemSide, text: "", map: 0, pct: 0, classic: true };
      return { kind: "d", side: itemSide, boss: p[2], inst: +p[1], map: 0, pct: num(p[3]), k: classicOnly(p[5]) };
    }
    case "m":
    case "R": {
      if (p.length !== 5) throw new Error("creature source shape: " + p.join("^"));
      return { kind: k, side: itemSide, text: npcName(+p[1], p[2]), map: 0, pct: num(p[3]), npc: +p[1], k: classicOnly(p[4]) };
    }
    case "w":
      if (p.length !== 4) throw new Error("world source shape: " + p.join("^"));
      return { kind: "w", side: itemSide, text: "", map: 0, pct: 0, classic: classicOnly(p[3]) };
    case "x":
      if (p.length !== 4) throw new Error("container source shape: " + p.join("^"));
      return { kind: "x", side: itemSide, text: p[2], map: 0, pct: 0, k: classicOnly(p[3]), closed: CLOSED_CONTAINERS.has(+p[1]) };
    case "o":
      if (p.length !== 4) throw new Error("object source shape: " + p.join("^"));
      return { kind: "o", side: itemSide, text: p[1] === "an object" ? "" : p[1], map: 0, pct: num(p[2]), k: classicOnly(p[3]) };
    case "c":
      if (p.length !== 5) throw new Error("craft source shape: " + p.join("^"));
      return { kind: "c", side: itemSide, text: `${p[1]} ${p[2]}`, prof: p[1], map: 0, pct: 0 };
    case "p":
      if (p.length !== 4) throw new Error("pvp source shape: " + p.join("^"));
      return { kind: "p", side: sd(p[2]), text: "Rank " + p[1], map: 0, pct: 0, rank: true };
    case "r": {
      if (p.length !== 5) throw new Error("reputation source shape: " + p.join("^"));
      if (!STAND[+p[2]]) throw new Error("reputation standing not understood: " + p.join("^"));
      const fac = +p[1];
      return { kind: "r", side: itemSide || FACTION_SIDE.get(fac) || "", text: `${p[3]}, ${STAND[+p[2]]}`, map: 0, pct: 0, faction: fac, closed: CLOSED_FACTIONS.has(fac) };
    }
    default:
      throw new Error("source kind not understood: " + p.join("^"));
  }
}

// ---------------------------------------------------------------- who wears what (ForeverDB's ns.prof)
const gearLua = fs.readFileSync(path.join(FDB, "Gear.lua"), "utf8");
const profLine = gearLua.split(/\r?\n/).find((l) => l.startsWith("ns.prof = {"));
if (!profLine) throw new Error("Gear.lua has no ns.prof");
const prof = {};
for (const m of profLine.matchAll(/(\w+)=\{armor=\{([^}]*)\},weapon=\{([^}]*)\},dw=(\w+)\}/g)) {
  const kinds = (s) => [...s.matchAll(/\[(\d+)\]=(\d+)/g)].map((e) => `${e[1]}:${e[2]}`).sort((a, b) => parseInt(a) - parseInt(b));
  prof[m[1]] = { a: kinds(m[2]).join(","), w: kinds(m[3]).join(","), dw: m[4] === "nil" ? 0 : +m[4] };
}
const CLASSES = ["WARRIOR", "PALADIN", "HUNTER", "ROGUE", "PRIEST", "SHAMAN", "MAGE", "WARLOCK", "DRUID"];
for (const c of CLASSES) if (!prof[c] || !prof[c].a || !prof[c].w) throw new Error("ns.prof lacks " + c);
if (Object.keys(prof).length !== CLASSES.length) throw new Error("ns.prof has classes this generator does not know: " + Object.keys(prof));

// ---------------------------------------------------------------- what each item gives (ForeverDB's ns.gear)
// ns.gear = {[id]="slot;class;subclass;level;stats;dps;armor",...}: stats "7:12,5:8" by the client's ItemSparse stat id
// (GearFinder.lua names them), a weapon's damage a second times ten, armor points.
const gearLine = gearLua.split(/\r?\n/).find((l) => l.startsWith("ns.gear = {"));
if (!gearLine) throw new Error("Gear.lua has no ns.gear");
const GEAR_STAT = {
  3: "agi", 4: "str", 5: "int", 6: "spi", 7: "sta", 12: "def", 13: "avoid", 14: "avoid", 15: "avoid", 31: "hit", 32: "crit", 37: "exp",
  38: "ap", 39: "rap", 41: "heal", 42: "sd", 43: "mp5", 45: "sp", 46: "hp5", 48: "bv", 50: "armor",
  84: "sdHoly", 85: "sdFire", 86: "sdNature", 87: "sdFrost", 88: "sdShadow", 89: "sdArcane",
};
const GEAR_KEYS = ["str", "agi", "sta", "int", "spi", "armor", "ap", "rap", "sp", "sd", "heal", "sdArcane", "sdFire", "sdFrost", "sdHoly", "sdNature", "sdShadow", "mp5", "hp5", "crit", "hit", "def", "avoid", "bv", "exp", "dps"];
const gearStats = new Map(); // id -> { inv, cls, sub, text }
for (const m of gearLine.matchAll(/\[(\d+)\]="([^"]*)"/g)) {
  const g = m[2].split(";");
  if (g.length !== 7) throw new Error("gear stats not understood: " + m[0]);
  const st = {};
  const add = (k, v) => (st[k] = (st[k] || 0) + v);
  for (const p of g[4].split(",").filter(Boolean)) {
    const e = p.match(/^(\d+):(-?\d+)$/);
    if (!e) throw new Error("gear stat not understood: " + m[0]);
    if (GEAR_STAT[e[1]]) add(GEAR_STAT[e[1]], +e[2]);
  }
  if (+g[6] > 0) add("armor", +g[6]);
  if (+g[1] === 2 && +g[5] > 0) st.dps = +g[5] / 10;
  gearStats.set(+m[1], { inv: +g[0], cls: +g[1], sub: +g[2], text: GEAR_KEYS.filter((k) => st[k]).map((k) => `${k}=${st[k]}`).join(",") });
}
if (gearStats.size < 10000) throw new Error("only " + gearStats.size + " items in ns.gear");

// ---------------------------------------------------------------- Forever's items
const items = C.loadItems(build); // Item and ItemSparse; no fetch: the CSVs are cached
const { columns, rows, loadLoot } = load();
C.fillFromClassic(items, columns, rows);
const sh = items.sparseHead;
const jLv = C.col(sh, "RequiredLevel"), jInv = C.col(sh, "InventoryType"), jAC = C.col(sh, "AllowableClass");
const jIL = C.col(sh, "ItemLevel"), jBond = C.col(sh, "Bonding"), jRank = C.col(sh, "RequiredPVPRank");

// ATT's item export (class, subclass, slot, levels, binding): text only.
const att = new Map();
{
  const f = path.join(SRC, "att", ".config", "exports", "ItemDB.lua");
  if (!fs.existsSync(f)) throw new Error("no " + f);
  for (const l of fs.readFileSync(f, "utf8").split(/\r?\n/)) {
    const m = l.match(/^\[(\d+)\]=\{(.*)\},?\s*$/);
    if (!m) continue;
    const body = m[2].replace(/\bname="(?:[^"\\]|\\.)*"/, "");
    const g = (k) => {
      const e = body.match(new RegExp("\\b" + k + "=(\\d+)"));
      return e ? +e[1] : undefined;
    };
    att.set(+m[1], { cls: g("class"), sub: g("subclass"), inv: g("inventoryType"), lv: g("lvl") || 0, ilvl: g("iLvl") || 0, bond: g("b") || 0 });
  }
}
// classic-db item_template.
const classic = new Map();
{
  const c = columns("item_template");
  for (const k of ["class", "subclass", "inventorytype", "requiredlevel", "allowableclass", "itemlevel", "bonding", "randomproperty", "requiredhonorrank"]) if (c[k] === undefined) throw new Error("item_template lacks " + k);
  for (const r of rows("item_template")) classic.set(+r[c.entry], { cls: +r[c.class], sub: +r[c.subclass], inv: +r[c.inventorytype], lv: +r[c.requiredlevel], ac: +r[c.allowableclass], ilvl: +r[c.itemlevel], bond: +r[c.bonding], random: +r[c.randomproperty], rank: +r[c.requiredhonorrank] });
}

// Zones inside a closed instance (AreaTable's ContinentID is the instance's map): a quest filed there is closed.
const closedAreas = new Set();
{
  const f = path.join(SRC, "att", ".config", ".wago", `AreaTable.${build}.csv`);
  if (!fs.existsSync(f)) throw new Error("no " + f);
  const t = C.csv(build, "AreaTable", f);
  const jId = t.head.indexOf("ID"), jCont = t.head.indexOf("ContinentID");
  if (jId < 0 || jCont < 0) throw new Error("AreaTable.csv lacks ID or ContinentID");
  for (const r of t.rows) if (CLOSED_MAPS.has(+r[jCont])) closedAreas.add(+r[jId]);
  if (closedAreas.size === 0) throw new Error("AreaTable.csv has no zone in a closed map");
}

// classic-db quests: title, levels, class and faction limits, zone, rewards.
const ALLIANCE = 1 | 4 | 8 | 64, HORDE = 2 | 16 | 32 | 128;
const raceSide = (races) => (races && races & ALLIANCE && !(races & HORDE) ? "a" : races && races & HORDE && !(races & ALLIANCE) ? "h" : "");
const quests = new Map();
{
  const qc = columns("quest_template");
  for (const k of ["entry", "title", "minlevel", "requiredraces", "requiredclasses", "zoneorsort", "rewchoiceitemid1", "rewitemid1"]) if (qc[k] === undefined) throw new Error("quest_template lacks " + k);
  for (const r of rows("quest_template")) {
    const choice = [1, 2, 3, 4, 5, 6].map((i) => +r[qc["rewchoiceitemid" + i]]).filter((x) => x > 0);
    const rew = [1, 2, 3, 4].map((i) => +r[qc["rewitemid" + i]]).filter((x) => x > 0);
    quests.set(+r[qc.entry], { title: r[qc.title], min: +r[qc.minlevel], side: raceSide(+r[qc.requiredraces]), classes: +r[qc.requiredclasses], closed: closedAreas.has(+r[qc.zoneorsort]), rewards: [...choice, ...rew] });
  }
}

// ---------------------------------------------------------------- closed content the lists do not name
// CLOSED_MAPS, CLOSED_NPCS and a quest's zone missed other ways into closed content (fixed 0.50.2: the Four
// Horsemen Chest's rings, Molten Core and Ahn'Qiraj trash drops, Zul'Gurub's Paragons of Power, The Perfect
// Poison, The Changing of Paths and the Frozen Rune crafts were listed). So, from classic-db:
// - a creature or chest whose every spawn is in a closed map is closed (closedCreature, closedObject);
// - an item whose every spawned creature or chest drop is closed, and that no vendor sells or container holds, is
//   a closed drop (Frozen Rune, the Primal Hakkari pieces, Venoxis's Venom Sac);
// - a quest is closed when it asks for more standing than a player starts with in a CLOSED_FACTIONS reputation,
//   asks for a closed drop, only closed creatures or chests give it, or it follows such a quest (closedBy);
// - a piece a FROZEN_RUNE_PATTERNS pattern teaches needs Frozen Runes (frozenCrafts).
// The first three close only a source no one has seen in Forever (k): the data's Classic guesses.
const spawnMaps = new Map(); // creature -> Set(map)
const goMaps = new Map(); // gameobject -> Set(map)
{
  const addTo = (m, id, map) => (m.get(id) || m.set(id, new Set()).get(id)).add(map);
  const c = columns("creature");
  const mapOfGuid = new Map();
  for (const r of rows("creature")) {
    mapOfGuid.set(+r[c.guid], +r[c.map]);
    if (+r[c.id]) addTo(spawnMaps, +r[c.id], +r[c.map]);
  }
  const se = columns("creature_spawn_entry");
  for (const r of rows("creature_spawn_entry")) {
    const m = mapOfGuid.get(+r[se.guid]);
    if (m !== undefined) addTo(spawnMaps, +r[se.entry], m);
  }
  const g = columns("gameobject");
  for (const r of rows("gameobject")) addTo(goMaps, +r[g.id], +r[g.map]);
}
const allClosed = (maps) => !!maps && maps.size > 0 && [...maps].every((m) => CLOSED_MAPS.has(m));
const closedCreature = (npc) => CLOSED_NPCS.has(npc) || allClosed(spawnMaps.get(npc));
const chestsByName = new Map(); // chest name -> [entry]
const chestLoot = new Map(); // chest entry -> its loot template
{
  const gt = columns("gameobject_template");
  for (const r of rows("gameobject_template")) {
    if (+r[gt.type] !== 3 || !(+r[gt.data1] > 0)) continue;
    chestLoot.set(+r[gt.entry], +r[gt.data1]);
    (chestsByName.get(r[gt.name]) || chestsByName.set(r[gt.name], []).get(r[gt.name])).push(+r[gt.entry]);
  }
}
const closedObject = (name) => {
  const spawned = (chestsByName.get(name) || []).filter((e) => goMaps.has(e));
  return spawned.length > 0 && spawned.every((e) => allClosed(goMaps.get(e)));
};
const closedDrop = new Set();
{
  const ref = loadLoot("reference_loot_template");
  const dropsOf = (tpl, entry, depth, out) => {
    for (const row of tpl.get(entry) || []) {
      if (row.minOrRef < 0) {
        if (depth < 8) dropsOf(ref, -row.minOrRef, depth + 1, out);
      } else out.add(row.item);
    }
    return out;
  };
  const open = new Set(), shut = new Set();
  const note = (found, closed) => {
    for (const it of found) (closed ? shut : open).add(it);
  };
  const cl = loadLoot("creature_loot_template");
  const ct = columns("creature_template");
  for (const r of rows("creature_template")) {
    const e = +r[ct.entry], lid = +r[ct.lootid];
    if (lid && spawnMaps.has(e)) note(dropsOf(cl, lid, 0, new Set()), closedCreature(e));
  }
  const gl = loadLoot("gameobject_loot_template");
  for (const [e, lid] of chestLoot) if (goMaps.has(e)) note(dropsOf(gl, lid, 0, new Set()), allClosed(goMaps.get(e)));
  const il = loadLoot("item_loot_template");
  for (const entry of il.keys()) note(dropsOf(il, entry, 0, new Set()), false);
  const v = columns("npc_vendor");
  for (const r of rows("npc_vendor")) open.add(+r[v.item]);
  for (const it of shut) if (!open.has(it)) closedDrop.add(it);
  for (const it of [22682, 19717, 22216]) if (!closedDrop.has(it)) throw new Error(`closed drops: ${it} (Frozen Rune, Primal Hakkari Armsplint, Venoxis's Venom Sac) should be one`);
}
// Standing a character starts with in each CLOSED_FACTIONS reputation (Brood of Nozdormu Hated, Zandalar Tribe Neutral).
const FACTION_START = new Map([
  [270, 0],
  [910, -42000],
]);
{
  const qc = columns("quest_template");
  for (const k of ["prevquestid", "requiredminrepfaction", "requiredminrepvalue", "reqitemid1"]) if (qc[k] === undefined) throw new Error("quest_template lacks " + k);
  const why = new Map(), prev = new Map();
  for (const r of rows("quest_template")) {
    const q = +r[qc.entry];
    prev.set(q, Math.abs(+r[qc.prevquestid]));
    const fac = +r[qc.requiredminrepfaction];
    const need = [1, 2, 3, 4].map((i) => +r[qc["reqitemid" + i]]).find((it) => closedDrop.has(it));
    if (CLOSED_FACTIONS.has(fac) && +r[qc.requiredminrepvalue] > FACTION_START.get(fac)) why.set(q, CLOSED_FACTIONS.get(fac) + " standing");
    else if (need) why.set(q, "needs item " + need);
  }
  const givers = new Map(); // quest -> [ Set(map) ]
  for (const [t, maps] of [["creature_questrelation", spawnMaps], ["gameobject_questrelation", goMaps]]) {
    const c = columns(t);
    for (const r of rows(t)) (givers.get(+r[c.quest]) || givers.set(+r[c.quest], []).get(+r[c.quest])).push(maps.get(+r[c.id]));
  }
  for (const [q, g] of givers) if (!why.has(q) && g.every(allClosed)) why.set(q, "given in a closed raid");
  for (let grew = true; grew; ) {
    grew = false;
    for (const [q, p] of prev) {
      if (p && !why.has(q) && why.has(p)) {
        why.set(q, "follows quest " + p);
        grew = true;
      }
    }
  }
  for (const [q, w] of why) if (quests.has(q)) quests.get(q).closedBy = w;
}
const frozenCrafts = new Set();
{
  const byName = new Map();
  for (const [id, it] of items) if (it.name) (byName.get(it.name) || byName.set(it.name, []).get(it.name)).push(id);
  for (const p of C.FROZEN_RUNE_PATTERNS) {
    const m = ((items.get(p) || {}).name || "").match(/^(?:Pattern|Plans): (.+)$/);
    const made = m ? byName.get(m[1]) || [] : [];
    if (made.length === 0) throw new Error(`FROZEN_RUNE_PATTERNS: no item made by ${p} (${(items.get(p) || {}).name})`);
    for (const id of made) frozenCrafts.add(id);
  }
}

// Vendors' sides: classic-db creature_template's faction, Forever's FactionTemplate (2 Alliance, 4 Horde).
const vendorSide = new Map();
{
  const ft = C.csv(build, "FactionTemplate");
  const h = ft.head, jF = h.indexOf("ID"), jG = h.indexOf("FactionGroup"), jFr = h.indexOf("FriendGroup"), jEn = h.indexOf("EnemyGroup");
  if (jF < 0 || jG < 0 || jFr < 0 || jEn < 0) throw new Error("FactionTemplate.csv lacks a column this reads");
  const tmpl = new Map();
  for (const r of ft.rows) tmpl.set(+r[jF], { g: +r[jG], fr: +r[jFr], en: +r[jEn] });
  const cc = columns("creature_template");
  if (cc.faction === undefined) throw new Error("creature_template lacks faction");
  for (const r of rows("creature_template")) {
    const t = tmpl.get(+r[cc.faction]);
    if (!t) continue;
    let side = "";
    if (t.en & 2 && !(t.en & 4)) side = "h";
    else if (t.en & 4 && !(t.en & 2)) side = "a";
    else if ((t.g | t.fr) & 2 && !((t.g | t.fr) & 4)) side = "a";
    else if ((t.g | t.fr) & 4 && !((t.g | t.fr) & 2)) side = "h";
    if (side) vendorSide.set(+r[cc.entry], side);
  }
}

// ---------------------------------------------------------------- Loot Browser's own data files
// A file's top-level table block ("\t<name> = {" .. "\t},"), as lines.
function block(text, name, file) {
  const a = text.search(new RegExp("^\\t" + name + " = \\{\\s*$", "m"));
  if (a < 0) throw new Error(`${file} has no ${name} table`);
  const b = text.indexOf("\n\t}", a);
  return text.slice(a, b).split(/\r?\n/).slice(1);
}
const named = new Set(); // items another Loot Browser file names (ns.Item finds them there)
function namesOf(text, file) {
  for (const l of block(text, "items", file)) {
    const m = l.match(/^\t\t\[(\d+)\] = "\d/);
    if (m) named.add(+m[1]);
  }
}

// Data.lua: boss and rare drops ("item:chance[:flags[:kills]]").
const dataText = fs.readFileSync(path.join(FEATURE, "Data.lua"), "utf8");
if ((dataText.match(/build = "([\d.]+)"/) || [])[1] !== build) throw new Error(`Data.lua is not for ${build}: regenerate it first (gen-data.js)`);
namesOf(dataText, "Data.lua");
const instName = new Map(); // map -> the Dungeons tab's name for it
const drops = new Map(); // item -> [ source ]
{
  let cur = null;
  let entries = 0, bad = 0;
  for (const l of dataText.split(/\r?\n/)) {
    let m = l.match(/^\t\t\{ map = (\d+), name = "((?:[^"\\]|\\.)*)"(.*?), list = \{\s*$/);
    if (m) {
      cur = { map: +m[1], name: unq(m[2]), closed: /closed = true/.test(m[3]) || CLOSED_MAPS.has(+m[1]) };
      instName.set(cur.map, cur.name);
      continue;
    }
    m = l.match(/^\t\t\t\{ id = [^,]+, name = "((?:[^"\\]|\\.)*)", kind = "(\w+)"(.*?)loot = "([^"]*)"/);
    if (!m || !cur || (m[2] !== "boss" && m[2] !== "rare")) continue;
    const npc = +((m[3].match(/npc = (\d+)/) || [])[1] || 0);
    const closed = cur.closed || CLOSED_NPCS.has(npc) || /closed = true/.test(m[3]);
    for (const part of m[4].split(",")) {
      if (!part) continue; // a boss with no loot listed
      entries++;
      const e = part.match(/^(\d+):([\d.]+)(?::([a-z]*))?(?::\d+)?$/);
      if (!e) {
        bad++;
        continue;
      }
      const fl = e[3] || "";
      if (fl.includes("q") || fl.includes("t") || fl.includes("x")) continue; // quest drops; closed (x)
      const arr = drops.get(+e[1]) || [];
      const side = fl.includes("a") ? "a" : fl.includes("h") ? "h" : "";
      if (fl.includes("w")) arr.push({ kind: "w", side, text: "", map: 0, pct: 0 });
      else arr.push({ kind: "d", side, boss: unq(m[1]), inst: cur.map, map: 0, pct: +e[2], k: !/[msn]/.test(fl), closed });
      drops.set(+e[1], arr);
    }
  }
  if (drops.size < 500) throw new Error("Data.lua's drops not understood: only " + drops.size + " items");
  if (bad > 0) throw new Error(`Data.lua: ${bad} of ${entries} loot entries not understood`);
}

// The catalog tabs: groups (a header, or a group with lists), a list's items "id:col[:flags]".
function catalog(file) {
  const text = fs.readFileSync(path.join(FEATURE, file), "utf8");
  if ((text.match(/build = "([\d.]+)"/) || [])[1] !== build) throw new Error(`${file} is not for ${build}: regenerate it first`);
  namesOf(text, file);
  const out = []; // { head, group, gtip, gclosed, lhead, list, lclosed, id, col, flags }
  let head = "", group = null, lhead = "";
  for (const l of block(text, "groups", file)) {
    let m = l.match(/^\t\t\{ head = "((?:[^"\\]|\\.)*)"/);
    if (m) {
      head = unq(m[1]);
      group = null;
      continue;
    }
    m = l.match(/^\t\t\{ name = "((?:[^"\\]|\\.)*)"(.*)$/);
    if (m) {
      const tip = (m[2].match(/tip = "((?:[^"\\]|\\.)*)"/) || [])[1] || "";
      group = { name: unq(m[1]), tip: unq(tip), closed: /closed = true/.test(m[2]) };
      lhead = "";
      continue;
    }
    m = l.match(/^\t\t\t\{ head = "((?:[^"\\]|\\.)*)"/);
    if (m) {
      lhead = unq(m[1]);
      continue;
    }
    m = l.match(/^\t\t\t\{ name = "((?:[^"\\]|\\.)*)"(.*?)items = "([^"]*)"(.*)$/);
    if (!m || !group) continue;
    const lclosed = /closed = true/.test(m[2]) || /closed = true/.test(m[4]);
    for (const part of m[3].split(",")) {
      if (/^s\d+:/.test(part)) continue; // Crafting's enchants ("s<spell>:<col>[:flags]", 0.46.0): a spell, not an item to wear
      const e = part.match(/^(\d+):([^:]*)(?::([a-z]*))?$/);
      if (!e) throw new Error(`${file}: item entry not understood: ${part}`);
      out.push({ head, group: group.name, gtip: group.tip, gclosed: group.closed, lhead, list: unq(m[1]), lclosed, id: +e[1], col: e[2], flags: e[3] || "" });
    }
  }
  if (out.length < 50) throw new Error(file + "'s groups not understood");
  return out;
}
const fromTabs = new Map(); // item -> [ source ]
const tabAdd = (id, s) => {
  const arr = fromTabs.get(id) || [];
  arr.push(s);
  fromTabs.set(id, arr);
};
const sideOfFlags = (fl) => (fl.includes("a") ? "a" : fl.includes("h") ? "h" : "");
const premier = new Set(); // Premier PvP gear (honor and marks, no rank)
const rankGear = new Set(); // classic honor rank gear the PvP tab lists
{
  const PROFS = new Set(["Alchemy", "Blacksmithing", "Engineering", "Leatherworking", "Tailoring", "Enchanting"]);
  for (const e of catalog("TabCrafting.lua")) {
    if (!PROFS.has(e.group) || e.gclosed || e.lclosed || e.flags.includes("x")) continue;
    const skill = (e.col.match(/\d+/) || [""])[0];
    tabAdd(e.id, { kind: "c", side: sideOfFlags(e.flags), text: skill ? `${e.group} ${skill}` : e.group, prof: e.group, map: 0, pct: 0 });
  }
  for (const e of catalog("TabFactions.lua")) {
    if (e.gclosed || e.lclosed || e.flags.includes("x") || CLOSED_FACTION_NAMES.has(e.group)) continue;
    tabAdd(e.id, { kind: "r", side: sideOfFlags(e.flags), text: `${e.group}, ${e.list}`, map: 0, pct: 0 });
  }
  for (const e of catalog("TabPvP.lua")) {
    if (e.gclosed || e.lclosed || e.flags.includes("x")) continue;
    if (e.head === "Rank Gear") {
      rankGear.add(e.id);
      continue;
    }
    const honor = /^\d+$/.test(e.col) ? `, ${e.col} honor` : "";
    if (e.head === "Honor Gear" || e.lhead === "Marks of Honor") {
      premier.add(e.id);
      tabAdd(e.id, { kind: "p", side: sideOfFlags(e.flags), text: "Premier gear" + honor, map: 0, pct: 0 });
    } else if (e.lhead === "Reputation") {
      const fac = e.gtip.match(/Alliance: ([^.\n]+)\. Horde: ([^.\n]+)\./);
      const standing = e.list === "Any Standing" ? "any standing" : e.list;
      const sides = e.flags.includes("a") ? ["a"] : e.flags.includes("h") ? ["h"] : ["a", "h"];
      for (const s of sides) tabAdd(e.id, { kind: "r", side: s, text: `${fac ? (s === "a" ? fac[1] : fac[2]) : e.group}, ${standing}`, map: 0, pct: 0 });
    }
  }
  for (const e of catalog("TabWorld.lua")) {
    if (e.gclosed || e.lclosed || e.flags.includes("x") || e.head === "Recipes And More") continue;
    // Added To Zones (0.60.0), Added To Dungeons and Added Elsewhere (0.61.0) are vendors', quests' and rares' items as
    // well as drops: not world drops. ATT's files give Upgrades those sources directly (attDrops and attForever, below).
    if (e.group === "Added To Zones" || e.group === "Added To Dungeons" || e.group === "Added Elsewhere") continue;
    tabAdd(e.id, { kind: "w", side: "", text: "", map: 0, pct: 0 });
  }
  catalog("TabSets.lua"); // its names only: a set piece's source is its boss, vendor or recipe, read above
}

// ATT's zone files (cache/att/zones): the gear ATT lists on an outdoor creature, rares above all (Zephras Isle's
// are only here). Only a creature in a RARES, WORLD_BOSSES or SPECIAL header, or the one creature (cr) or few
// (crs) a ZONE_DROPS item names; never a vendor's, trainer's or quest's list. luatext drops comments, so ATT's
// commented-out content never reaches here; a node stamped REMOVED, or CREATED but not ADDED, is skipped, and so
// are CLOSED_NPCS. -> Map(item -> [ source ]) with the creature's uiMap for the zone.
const attDrops = new Map();
const attStats = { files: 0, creatures: 0, entries: 0 };
{
  const { parse, idOf } = require("./luatext");
  const ATT = path.join(SRC, "att");
  const mapIds = new Map();
  for (const m of fs.readFileSync(path.join(ATT, ".config", "constants", "maps.lua"), "utf8").matchAll(/^\s*(\w+)\s*=\s*(\d+);/gm)) mapIds.set("MAP." + m[1], +m[2]);
  if (mapIds.size < 50) throw new Error("ATT's constants/maps.lua not understood");
  const DROP_HEADS = new Set(["RARES", "WORLD_BOSSES", "SPECIAL"]);
  const files = [];
  const walkDir = (d) => {
    for (const e of fs.readdirSync(d, { withFileTypes: true })) {
      if (e.isDirectory()) walkDir(path.join(d, e.name));
      else if (e.name.endsWith(".lua") && !e.name.startsWith(".") && e.name !== "common vendor items.lua") files.push(path.join(d, e.name));
    }
  };
  walkDir(path.join(ATT, "zones"));
  const tableOf = (v) => [...v.args].reverse().find((a) => a && (a.map || a.arr));
  const timeline = (m) => ((m && m.timeline && m.timeline.arr) || []).map(idOf);
  const gone = (m) => {
    const t = timeline(m);
    return t.some((x) => /REMOVED_/.test(x)) || (t.some((x) => /CREATED_/.test(x)) && !t.some((x) => /ADDED_/.test(x)));
  };
  const addedIn = (m, added) => added || timeline(m).some((x) => /ADDED_1_60_1$/.test(x)); // Forever added it
  const sideOf = (m, side) => {
    const r = idOf(m && m.races);
    return /^ALLIANCE/.test(r) ? "a" : /^HORDE/.test(r) ? "h" : side;
  };
  const add = (id, s) => {
    attStats.entries++;
    const arr = attDrops.get(id) || [];
    const old = arr.find((x) => x.npc === s.npc);
    if (!old) arr.push(s);
    else if (s.added) old.added = true;
    attDrops.set(id, arr);
  };
  for (const f of files) {
    const text = fs.readFileSync(f, "utf8");
    const names = new Map(); // creature -> ATT's comment after it ("Aean Swiftriver <Alliance Outrunner>" -> "Aean Swiftriver")
    for (const m of text.matchAll(/\bn\((\d+),\s*\{[ \t]*--[ \t]*([^\r\n]*)/g)) names.set(+m[1], m[2].replace(/\s*<.*$/, "").trim());
    for (const m of text.matchAll(/\bcr = (\d+),[ \t]*--[ \t]*([^\r\n]*)/g)) if (!names.has(+m[1])) names.set(+m[1], m[2].trim());
    const nameOf = (npc) => names.get(npc) || npcNames.get(npc) || "";
    const root = parse(text).find((x) => x && x.fn === "maproot");
    if (!root) continue;
    const key = idOf(root.args.filter((a) => idOf(a)).pop());
    const zone = mapIds.get(key) || mapIds.get("MAP." + key);
    if (!zone) {
      // Deeprun Tram's root is a header constant, not a map: no outdoor creature to read.
      attStats.unknownMap = [...(attStats.unknownMap || []), key];
      if (attStats.unknownMap.length > 2) throw new Error("ATT zone files without a known map: " + attStats.unknownMap.join(", "));
      continue;
    }
    if (CLOSED_MAPS.has(zone)) continue;
    attStats.files++;
    // Items directly on a creature (or under a plain header inside it; never inside a quest or another item).
    const itemsOn = (t, added) => {
      const out = []; // [{ id, added }]
      const m = t && t.map;
      for (const g of ((m && m.groups) || { arr: t ? t.arr : [] }).arr || []) {
        if (!g || !g.fn) continue;
        const gt = tableOf(g);
        if (g.fn === "i" && typeof g.args[0] === "number") {
          if (!gone(gt && gt.map)) out.push({ id: g.args[0], added: addedIn(gt && gt.map, added) });
        } else if (g.fn === "n" && typeof g.args[0] !== "number" && !gone(gt && gt.map)) out.push(...itemsOn(gt, addedIn(gt && gt.map, added)));
      }
      return out;
    };
    const creature = (npc, t, rare, side, added) => {
      if (CLOSED_NPCS.has(npc) || gone(t && t.map)) return;
      attStats.creatures++;
      side = sideOf(t && t.map, side);
      for (const e of itemsOn(t, addedIn(t && t.map, added))) add(e.id, { kind: rare ? "R" : "m", side, text: nameOf(npc), map: zone, pct: 0, npc, att: true, added: e.added });
    };
    const walk = (v, head, side, added) => {
      if (!v || typeof v !== "object") return;
      if (v.arr && !v.fn) {
        for (const x of v.arr) walk(x, head, side, added);
        return;
      }
      if (!v.fn) return;
      const t = tableOf(v);
      const m = t && t.map;
      if (gone(m)) return;
      const s = sideOf(m, side);
      const ad = addedIn(m, added);
      if (v.fn === "n" && typeof v.args[0] === "number") {
        if (DROP_HEADS.has(head)) creature(v.args[0], t, head === "RARES", s, ad);
        return; // a creature anywhere else is a vendor, trainer, quest giver or flight master
      }
      if (v.fn === "n") {
        const h = idOf(v.args[0]);
        if (head === "" && h === "ZONE_DROPS") {
          for (const g of ((m && m.groups) || t).arr || []) {
            if (!g || g.fn !== "i" || typeof g.args[0] !== "number") continue;
            const o = tableOf(g) && tableOf(g).map;
            if (!o || gone(o)) continue;
            const crs = typeof o.cr === "number" ? [o.cr] : ((o.crs && o.crs.arr) || []).filter((x) => typeof x === "number");
            if (crs.length === 0 || crs.length > 3) continue; // a whole zone's creatures is a zone drop, not a creature's
            for (const npc of crs) if (!CLOSED_NPCS.has(npc)) add(g.args[0], { kind: "m", side: sideOf(o, s), text: nameOf(npc), map: zone, pct: 0, npc, att: true, added: addedIn(o, ad) });
          }
          return;
        }
        // A top-level header names the section; a header inside one (Alliance Outrunners in RARES) keeps it.
        if (t) walk((m && m.groups) || { arr: t.arr }, head === "" ? h : head, s, ad);
        return;
      }
      if (v.fn === "maproot" && t) walk((m && m.groups) || { arr: t.arr }, "", s, ad);
    };
    walk(root, "", "", false);
  }
  if (attStats.files < 40 || attDrops.size < 50) throw new Error(`ATT's zone files not understood: ${attStats.files} files, ${attDrops.size} items`);
}

// classic-db quest rewards GearSources lacks (Forever's ItemSparse has the item): Classic data, unconfirmed.
const questRewards = new Map(); // item -> [ source ]
for (const [qid, q] of quests) {
  if (NYI.test(q.title) || /[<>[\]]/.test(q.title)) continue;
  for (const id of q.rewards) {
    const it = items.get(id);
    if (!it || !it.sparse) continue;
    const arr = questRewards.get(id) || [];
    arr.push({ kind: "q", side: q.side, text: q.title, map: 0, pct: 0, quest: qid, min: q.min, k: true });
    questRewards.set(id, arr);
  }
}

// ATT's Forever additions (0.61.0; owner, 2026-12-20, "Do it all", after 108 such items were found on no list): the
// quest rewards, vendors' wares, objects' and zone drops of the zone files (readAttZones) and of the dungeon, expansion
// feature, holiday, PvP, secrets and character folders (readAttForever), for an item stamped as added in Forever (on it
// or a node above it, so a battleground Forever brought back counts) or with Forever's ids. Creatures' drops come from
// attDrops above. A quest that names its class (Tier 0.5's, cl(PALADIN)) limits
// the reward to it, ForeverDB's copy of the quest too.
const CLASS_BIT = { WARRIOR: 1, PALADIN: 2, HUNTER: 4, ROGUE: 8, PRIEST: 16, SHAMAN: 64, MAGE: 128, WARLOCK: 256, DRUID: 1024 };
const attForever = new Map(); // item -> [ source ]
const attQuestClasses = new Map(); // "quest:item" -> class mask (per reward: a quest's other rewards may be open)
const attForeverStats = { items: 0, sources: 0, zone: 0, other: 0 };
{
  const S = require("./sources");
  const ATT = path.join(SRC, "att");
  const { zones, names: zn } = S.readAttZones(ATT);
  const { items: other, names: on } = S.readAttForever(ATT);
  const nameOf = (k) => on.get(k) || zn.get(k) || "";
  const questTitle = (q) => (qfQuests.get(q) || {}).title || (qqQuests.get(q) || {}).title || nameOf("q:" + q);
  const add = (id, s) => {
    const arr = attForever.get(id) || [];
    if (arr.some((x) => x.kind === s.kind && x.side === s.side && (s.quest ? x.quest === s.quest : x.text === s.text))) return;
    if (!arr.length) attForeverStats.items++;
    attForeverStats.sources++;
    arr.push(s);
    attForever.set(id, arr);
  };
  const one = (it, map, where) => {
    if (!(it.added || it.id >= 250000)) return;
    const mask = (it.classes || []).reduce((m, c) => m | (CLASS_BIT[c] || 0), 0);
    if (it.quest) {
      for (const [q, side] of it.questH ? [[it.quest, "a"], [it.questH, "h"]] : [[it.quest, it.side || ""]]) {
        if (mask) attQuestClasses.set(q + ":" + it.id, mask);
        add(it.id, { kind: "q", side, text: questTitle(q), map: 0, pct: 0, quest: q, min: it.lvl || 0, classes: mask, att: true });
      }
    } else if (it.provider || it.vendor || (it.npc && it.cost)) {
      // A trade (Malignant Root for Rotheap Innards) or a vendor's ware; "for <item>" when it costs an item, not gold.
      const npc = it.provider || it.npc;
      const who = nameOf("n:" + npc) || npcNames.get(npc) || "";
      const pay = it.costItem && items.get(it.costItem) && items.get(it.costItem).name;
      add(it.id, { kind: "V", side: it.side || "", text: who && pay ? `${who}, for ${pay}` : who, map, pct: 0, npc, att: true });
    } else if (it.object) {
      add(it.id, { kind: "o", side: it.side || "", text: nameOf("o:" + it.object), map: 0, pct: 0, att: true });
    } else if (it.zoneDrop && !it.npc && map) {
      add(it.id, { kind: "m", side: "", text: "", map, pct: 0, npc: 0, att: true }); // "Drops from creatures in <zone>"
    } else return;
    attForeverStats[where]++;
  };
  for (const z of zones) if (!CLOSED_MAPS.has(z.map)) for (const it of z.items) one(it, z.map, "zone");
  for (const it of other) one(it, 0, "other");
  if (attForeverStats.items < 500) throw new Error("ATT's Forever additions not understood: " + JSON.stringify(attForeverStats));
}

// ---------------------------------------------------------------- one record per candidate
const INV =new Set([1, 2, 3, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 20, 21, 22, 23, 25, 26, 28]);
const ALL_MASK = 1503; // the nine classes' bits (warrior 1 ... druid 1024): a limit that lists all of them is no limit
const ORDER = "qVcpdmRxorw";
const gone = C.goneItems(build); // Classic drops nobody has seen in Forever (gen-data.js GONE)
const record = new Map();
const instText = (map) => instName.get(map) || (inst.get(map) || [])[0] || "a dungeon";

// An ATT creature drop counts for an item in Forever's ItemSparse, or for one ATT says Forever added (the client's
// Item table has it; ItemSparse never has Forever's own items: the server sends them).
const inSparse = (id) => !!(items.get(id) || {}).sparse;
const attFor = (id) => (attDrops.get(id) || []).filter((a) => inSparse(id) || (items.has(id) && (a.added || id >= 250000)));
const ids = new Set([...gear.keys(), ...drops.keys(), ...fromTabs.keys(), ...questRewards.keys(), ...attForever.keys(), ...[...attDrops.keys()].filter((id) => attFor(id).length)]);
const attExamples = [];
for (const id of [...ids].sort((a, b) => a - b)) {
  bump("candidates");
  const it = items.get(id);
  if (!it || !it.name || it.quality < 2) {
    bump("poorOrUnnamed");
    continue;
  }
  let inv, lv, ilvl = 0, cls = it.cls, sub = it.sub, ac = 0, bond = 0, from;
  const cl = classic.get(id);
  if (it.sparse) {
    inv = +it.sparse[jInv];
    lv = +it.sparse[jLv];
    ac = +it.sparse[jAC];
    ilvl = +it.sparse[jIL];
    bond = +it.sparse[jBond];
    from = "fromSparse";
  } else if (att.has(id) && att.get(id).inv !== undefined) {
    const a = att.get(id);
    inv = a.inv;
    lv = a.lv;
    ilvl = a.ilvl || (cl ? cl.ilvl : 0);
    bond = a.bond || (cl ? cl.bond : 0);
    from = "fromATT";
    if (a.cls !== undefined) cls = a.cls;
    if (a.sub !== undefined) sub = a.sub;
    if (cl) ac = cl.ac;
  } else if (cl) {
    inv = cl.inv;
    lv = cl.lv;
    ilvl = cl.ilvl;
    ac = cl.ac;
    bond = cl.bond;
    cls = cl.cls;
    sub = cl.sub;
    from = "fromClassic";
  } else {
    bump("noLevel");
    continue;
  }
  if (!INV.has(inv) || (cls !== 2 && cls !== 4)) {
    bump("notGear");
    continue;
  }
  const g = gear.get(id) || { side: "", flags: "", groups: "", srcs: [] };
  if (g.flags.includes("r") || (cl && cl.random > 0)) {
    bump("randomSuffix");
    continue;
  }
  const isRank = (it.sparse && +it.sparse[jRank] > 0) || (cl && cl.rank > 0) || rankGear.has(id);

  // Every source, then the ones a player can use.
  let srcs = [...g.srcs, ...(drops.get(id) || []), ...(fromTabs.get(id) || [])];
  const gqs = new Set(srcs.filter((s) => s.kind === "q").map((s) => s.quest));
  for (const s of questRewards.get(id) || []) if (!gqs.has(s.quest)) srcs.push(s), gqs.add(s.quest);
  for (const s of attForever.get(id) || []) {
    if (s.kind === "q" && gqs.has(s.quest)) continue;
    if (s.kind === "V" && srcs.some((x) => x.kind === "V" && x.npc === s.npc)) continue;
    srcs.push({ ...s });
    if (s.kind === "q") gqs.add(s.quest);
    bump("attForeverSource");
  }
  for (const s of srcs) seenOnCreature(id, s);
  srcs = srcs.filter((s) => {
    if (s.kind === "q") {
      const q = quests.get(s.quest);
      if (q && q.closed) return bump("closedQuest"), false;
      if (q && q.closedBy && s.k) return bump("closedQuestNeeds"), false;
      if (NYI.test(s.text)) return bump("nyiQuest"), false;
      if (q && !s.side && q.side) s.side = q.side;
      if (q && q.classes) s.classes = q.classes;
      if (!s.classes && attQuestClasses.has(s.quest + ":" + id)) s.classes = attQuestClasses.get(s.quest + ":" + id);
      if (!s.min && q) s.min = q.min;
    }
    if (s.kind === "d" && (CLOSED_MAPS.has(s.inst) || s.closed)) return bump("closedBoss"), false;
    if (gone.has(id) && (("dmR".includes(s.kind) && (s.k || (s.att && !s.added))) || (s.kind === "w" && s.classic))) return bump("goneFromForever"), false;
    if ((s.kind === "m" || s.kind === "R") && CLOSED_NPCS.has(s.npc)) return bump("closedCreature"), false;
    // A creature no spawn row places (a summon: Molten Core's Flamewaker Elite) is closed when the item is a closed drop.
    if ((s.kind === "m" || s.kind === "R") && s.k && (closedCreature(s.npc) || (!spawnMaps.has(s.npc) && closedDrop.has(id)))) return bump("closedCreatureSpawns"), false;
    if (s.kind === "o" && s.k && closedObject(s.text)) return bump("closedObject"), false;
    if (s.kind === "w" && s.classic && closedDrop.has(id)) return bump("closedWorldDrop"), false;
    if (s.kind === "c" && frozenCrafts.has(id)) return bump("frozenRuneCraft"), false;
    if (s.kind === "r" && s.closed) return bump("closedReputation"), false;
    if (s.kind === "x" && s.closed) return bump("closedContainer"), false;
    // Forever sells no honor rank gear: a rank (ForeverDB's guess from the name, or Classic's vendor) is no source.
    if (s.kind === "p" && s.rank) return bump("rankSource"), false;
    if (isRank && s.kind === "V") return bump("rankVendor"), false;
    if (s.kind === "V" && !s.side && vendorSide.has(s.npc)) s.side = vendorSide.get(s.npc), bump("vendorSided");
    return true;
  });
  // ATT's outdoor creature drops, for an item in Forever's ItemSparse: only when nothing better (a quest, vendor,
  // recipe, boss, reputation, PvP, container or object) has it. The same creature already listed gains ATT's zone
  // and rare mark instead of a second line.
  const attList = attFor(id);
  if (attList.length) {
    const better = srcs.some((s) => "qVcpdrxo".includes(s.kind));
    if (better) bump("attSkippedForBetter");
    else {
      const isNew = !gear.has(id) && !drops.has(id) && !fromTabs.has(id) && !questRewards.has(id) && !attForever.has(id);
      for (const a of attList) {
        const same = srcs.find((s) => (s.kind === "m" || s.kind === "R") && s.npc === a.npc);
        if (same) {
          if (!same.map) same.map = a.map;
          if (a.kind === "R") same.kind = "R";
          if (!same.text) same.text = a.text;
          bump("attSameCreature");
          continue;
        }
        const own = { ...a };
        seenOnCreature(id, own);
        srcs.push(own);
        bump("attSource");
        if (isNew && attExamples.length < 400) attExamples.push(`${id} ${it.name}: ${a.kind === "R" ? "rare " : ""}${a.text} (${a.map})`);
      }
      if (isNew) bump("attNewItem");
    }
  }
  for (const s of srcs) {
    if (s.kind === "d") s.text = s.boss ? `${s.boss}, ${instText(s.inst)}` : instText(s.inst);
    if (!s.side) s.side = g.side;
  }
  // One source per kind, side and text; at most 4, a quest or vendor first (cheapest to get), and each
  // faction that has a source keeps one.
  const sorted = srcs
    .map((s, i) => ({ s, i }))
    .sort((a, b) => ORDER.indexOf(a.s.kind) - ORDER.indexOf(b.s.kind) || a.i - b.i)
    .map((e) => e.s);
  const seen = new Map(), uniq = [];
  for (const s of sorted) {
    const key = s.kind + s.side + s.text;
    const same = seen.get(key);
    if (same) {
      // One source says Classic data, the other (Data.lua, with Drop Tables' counts) saw it in Forever: the sighting wins.
      if (same.k && !s.k) { same.k = false; if (s.pct > 0) same.pct = s.pct; bump("seenBySecondSource"); }
      continue;
    }
    seen.set(key, s);
    uniq.push(s);
  }
  const keep = uniq.slice(0, 4);
  for (const side of ["a", "h"]) {
    if (keep.some((s) => s.side === side || s.side === "")) continue;
    const want = uniq.find((s) => s.side === side);
    if (want) keep[keep.length - 1] = want;
  }
  if (keep.length === 0) {
    bump(isRank ? "rankGearDropped" : g.srcs.length || drops.has(id) ? "allSourcesClosed" : "noSource");
    continue;
  }
  bump(from);
  for (const s of keep) if (s.att) bump("attSourceKept");

  // The level the band uses: the required level, else the quest's start level, else the item level less 5.
  let band = lv;
  if (lv === 0) {
    const mins = uniq.filter((s) => s.kind === "q" && s.min > 0).map((s) => s.min);
    band = mins.length ? Math.min(...mins) : Math.max(1, Math.min(60, ilvl - 5));
    bump(mins.length ? "bandFromQuest" : "bandFromItemLevel");
  }
  // A reward of class-only quests is that class's, whatever the item says.
  let mask = ac > 0 && (ac & ALL_MASK) !== ALL_MASK ? ac & ALL_MASK || ac : 0;
  if (uniq.every((s) => s.kind === "q" && s.classes > 0)) {
    const qm = uniq.reduce((m, s) => m | s.classes, 0) & ALL_MASK;
    mask = mask ? mask & qm || mask : qm;
    bump("classQuestLimited");
  }
  const flags = bond === 1 ? "b" : "";
  record.set(id, { q: it.quality, name: it.name, lv, band, inv, kind: cls * 100 + sub, mask, flags, srcs: keep });
}

// ---------------------------------------------------------------- the source strings, once each
const clean = (t) => String(t).replace(/[\^\r\n\t]/g, " ").replace(/\s+/g, " ").trim();
const pctText = (p) => (p >= 1 ? String(+p.toFixed(1)) : String(+p.toPrecision(2)));
function srcString(s) {
  const f = [clean(s.text || ""), s.map ? String(s.map) : "", s.pct > 0 ? pctText(s.pct) : "", s.k ? "k" : ""];
  while (f.length > 1 && f[f.length - 1] === "") f.pop();
  return (s.side || "-") + s.kind + f.join("^");
}
// Most-used strings first, so the common ones get the short indices.
const srcIndex = new Map(), srcList = [];
{
  const use = new Map();
  for (const r of record.values()) for (const s of r.srcs) use.set(srcString(s), (use.get(srcString(s)) || 0) + 1);
  for (const [str] of [...use].sort((a, b) => b[1] - a[1])) {
    srcList.push(str);
    srcIndex.set(str, srcList.length);
  }
}
const encode = (s) => srcIndex.get(srcString(s));

// ---------------------------------------------------------------- write
const mit = fs.readFileSync(path.join(SRC, "att", "_repo-root-LICENSE"), "utf8").replace(/\r/g, "").trim().split("\n");
if (!/MIT License/.test(mit[0] || "")) throw new Error("ATT's _repo-root-LICENSE is not the MIT license text");
const out = [];
out.push(`-- Loot Browser's Upgrades data: GENERATED by tools/lootbrowser-data/gen-upgrades.js ${build} - do not edit by hand.`);
out.push(credit);
out.push("-- Gear, where it comes from and which classes wear what: ForeverDB.net's gear finder (GearSources.lua), its class table and item stats (Gear.lua) and quest data (QuestForever.lua), GPL-3.0 with an attribution term (NOTICE.txt).");
out.push("-- Quest titles ForeverDB's own data lacks: QuestieDB (https://github.com/Questie/QuestieDB), GPL-3.0, from ForeverDB's QuestQuestie.lua.");
out.push("-- Names, quality, levels, slot, kind, class limit and binding: Forever's ItemSparse and Item tables (wago.tools); items the client lacks: AllTheThings (MIT, below) and cmangos classic-db (GPL-3.0).");
out.push("-- Quest rewards ForeverDB lacks, quests' class and faction limits, vendors' factions: cmangos classic-db (GPL-3.0).");
out.push("-- Item sets and their bonuses: ForeverDB.net's list of the client's sets (GearSets.lua, GearSetBonus.lua), ItemSparse's ItemSet column, and the");
out.push("--   client's ItemSet and ItemSetSpell tables (wago.tools) for the sets ForeverDB leaves out; which quest pieces those hold: AllTheThings (MIT, below).");
out.push("-- Boss drops, recipes, reputation and PvP gear: Loot Browser's own Data.lua and Tab*.lua (their headers credit their sources).");
out.push(`-- Which outdoor creatures were seen giving an item in Forever: ${dt.credit} (data of ${dt.built}),`);
out.push("--   CC BY-SA 4.0 (https://creativecommons.org/licenses/by-sa/4.0/), its imports' notices in NOTICE.txt; shared here under GPL-3.0.");
out.push("-- AllTheThings' item export and zone files (outdoor creature drops), MIT License:");
for (const l of mit) out.push(l ? "--   " + l : "--");
out.push("--");
out.push("-- ns.TabData.upgrades = {");
out.push("--   build, col, colTip, search, note, credits: as the catalog tabs (Catalog.lua), no groups (Upgrades.lua fills the panes).");
out.push("--   items[id] = quality digit .. name, only for items no other Loot Browser file names (ns.Item looks in every file).");
out.push("--   src[n] = a source: <side><kind><text>[^<uiMap>[^<chance %>[^k]]]. side a, h or - (both); kind q quest, V vendor,");
out.push("--     c crafted (\"Tailoring 295\"), p Premier PvP gear, d dungeon or raid boss (\"Boss, Instance\"), m creature drop, R rare,");
out.push("--     x container, o object, r reputation (\"Faction, Standing\"), w world drop. An empty text: the game did not");
out.push("--     name it. k: Classic data only, not seen in Forever yet.");
out.push("--   info[id] = \"level;band;slot;kind;mask;flags;sources\": the level the item needs (0: none), the level the bands");
out.push("--     list it at when that differs (a quest reward: the quest's start level; else the item level less 5),");
out.push("--     its InventoryType, class * 100 + subclass, the class bitmask when it limits the item (else 0), flags");
out.push("--     (b binds on pickup), then up to 4 src indices joined by \",\". An eighth field, \"key=value,...\": what the item gives");
out.push("--     (ForeverDB's Gear.lua): str, agi, sta, int, spi, armor, ap, rap, sp (spell power: sd and heal), sd, heal, sdArcane..sdShadow,");
out.push("--     mp5, hp5, crit, hit, def, avoid, bv, exp (ratings as the item has them) and dps; empty: no such stat. Left out: not known, the game says.");
out.push("--   count = how many items info has.");
out.push("--   equip[id] = \"key=value,...\": stats an item gives through its on-equip spells (Forever's ItemEffect and SpellEffect tables): ap, rap (ranged attack");
out.push("--     power, a hunter's), sd, heal, school damage sdArcane..sdShadow, mp5, def, and percents critp, hitp, rhitp (ranged hit, a hunter's), dodgep, parryp, blockp.");
out.push("--   proc[id] = \"key=value,...\": what a weapon's \"Chance on hit:\" gives on average over a fight (procstats.js): dps (damage a second), haste");
out.push("--     (melee haste in percent, extra attacks too), a buff's str, agi, sta, int, spi, ap, rap, sd, heal, sdArcane..sdShadow, critp times its uptime,");
out.push("--     and ppm, the procs a minute used (classic-db's rate, else 1). Forever's ItemEffect, SpellEffect, SpellMisc and SpellDuration tables.");
out.push("--   speed[seconds] = \"item,item,...\": the melee weapons that swing at that speed (ItemSparse's ItemDelay, else classic-db's).");
out.push("--   sets[id] = { name, \"item,item,...\", \"pieces;stats;text\", ... }: an item set, its pieces and its bonuses by how many pieces they take. stats:");
out.push("--     as equip, with sta, str, agi, int, spi, armor, hp5 and bv too; empty when the bonus is not a flat stat (setbonus.js).");
out.push("--   prof[CLASS] = { a = \"armor subclass:level,...\", w = \"weapon subclass:level,...\", dw = level it can dual wield (0 never) }.");
out.push("-- }");
out.push("");
out.push("local _, root = ...");
out.push("local ns = root.Feature(\"lootbrowser\")");
out.push("");
out.push("ns.TabData = ns.TabData or {}");
out.push("");
const L = [];
L.push(`ns.TabData.upgrades = { build = ${C.luaString(build)},`);
L.push(`\tcol = "Gain",`);
L.push(`\tcolTip = "How much better this is than what you wear in the slot, for the stats you picked. In grey brackets: the gain with no hit cap, when the cap changes it.",`);
L.push(`\tsearch = "Search this slot's items",`);
L.push(`\tnote = "Gear that fits your class, scored on the stats you pick.",`);
L.push(`\tcredits = { "Gear lists, item stats, class rules and quests: ForeverDB.net (https://foreverdb.net), GPL-3.0 with an attribution term; QuestieDB (GPL-3.0).", "Item data: Forever's own tables; AllTheThings (MIT) and cmangos classic-db (GPL-3.0) fill what the client lacks. Outdoor creature drops: AllTheThings (MIT); seen in Forever by Forever Drop Tables contributors, https://github.com/valcheffnet/DropTables (CC BY-SA 4.0).", "A gain is a guess from the stats you pick: check an item's tooltip." },`);
L.push("\tprof = {");
for (const c of CLASSES) L.push(`\t\t${c} = { a = ${C.luaString(prof[c].a)}, w = ${C.luaString(prof[c].w)}, dw = ${prof[c].dw} },`);
L.push("\t},");
L.push("\tsrc = {");
for (const s of srcList) L.push(`\t\t${C.luaString(s)},`);
L.push("\t},");
const ids2 = [...record.keys()].sort((a, b) => a - b);
L.push("\titems = {");
let ownNames = 0;
for (const id of ids2) {
  if (named.has(id)) continue;
  ownNames++;
  L.push(`\t\t[${id}] = ${C.luaString(record.get(id).q + record.get(id).name)},`);
}
L.push("\t},");
L.push("\tequip = {");
const equip = EQUIP.load(build);
const KEYS = ["ap", "rap", "sd", "heal", "sdArcane", "sdFire", "sdFrost", "sdHoly", "sdNature", "sdShadow", "mp5", "def", "critp", "hitp", "rhitp", "dodgep", "parryp", "blockp"];
for (const id of [...equip.stats.keys()].sort((a, b) => a - b)) {
  const s = equip.stats.get(id);
  const parts = KEYS.filter((k) => s[k] > 0).map((k) => `${k}=${+s[k].toFixed(2)}`);
  if (parts.length) L.push(`\t\t[${id}] = "${parts.join(",")}",`);
}
L.push("\t},");
// Every melee weapon's speed (0.72.0), worn ones Upgrades does not list too: ItemSparse's ItemDelay, in thousandths of a second,
// else classic-db's (the client's table lacks most of Classic's weapons; where a real weapon is in both, few differ: the count
// is printed). In neither: the weapons only the server knows, whose speed Upgrades.lua reads off the game's tooltip.
{
  const jDelay = C.col(sh, "ItemDelay"), MELEE = new Set([13, 17, 21, 22]), bySpeed = new Map();
  const ci = columns("item_template"), old = new Map();
  for (const r of rows("item_template")) if (MELEE.has(+r[ci.inventorytype]) && +r[ci.delay] > 0) old.set(+r[ci.entry], +r[ci.delay]);
  let count = 0, both = 0;
  const changed = [];
  for (const id of new Set([...items.keys(), ...old.keys()])) {
    const it = items.get(id);
    const now = it && it.sparse && MELEE.has(+it.sparse[jInv]) ? +it.sparse[jDelay] : 0;
    if (now > 0 && old.has(id)) {
      both++;
      if (now !== old.get(id)) changed.push(`${id} ${it.name} ${old.get(id) / 1000} to ${now / 1000}`);
    }
    const delay = now > 0 ? now : it && it.sparse ? 0 : old.get(id) || 0;
    if (!(delay > 0)) continue;
    if (!bySpeed.has(delay)) bySpeed.set(delay, []);
    bySpeed.get(delay).push(id);
    count++;
  }
  if (count < 2000) throw new Error("only " + count + " melee weapons have a speed");
  L.push("\tspeed = {");
  for (const [delay, ids] of [...bySpeed].sort((a, b) => a[0] - b[0])) L.push(`\t\t["${delay / 1000}"] = "${ids.sort((a, b) => a - b).join(",")}",`);
  L.push("\t},");
  console.log("weapon speeds:", count, "melee weapons,", bySpeed.size, "speeds;", both, "in both tables, changed by Forever:", changed.length, changed.slice(0, 12).join("; "));
}
L.push("\tproc = {");
const proc = PROC.load(build, { columns, rows });
const PKEYS = ["dps", "haste", "str", "agi", "sta", "int", "spi", "ap", "rap", "sd", "heal", "sdArcane", "sdFire", "sdFrost", "sdHoly", "sdNature", "sdShadow", "critp"];
for (const id of [...proc.procs.keys()].sort((a, b) => a - b)) {
  const p = proc.procs.get(id);
  const parts = PKEYS.filter((k) => p[k] >= 0.005).map((k) => `${k}=${+p[k].toFixed(2)}`);
  if (parts.length) L.push(`\t\t[${id}] = "${parts.join(",")},ppm=${+p.ppm.toFixed(3)}",`);
}
L.push("\t},");
console.log("chance on hit:", proc.counts.items, "items,", proc.counts.valued, "with a value; rates", proc.counts.classicRate, "from classic-db,", proc.counts.defaultRate, "at 1 a minute");
// Item sets: ForeverDB's pieces, and those ItemSparse's ItemSet column adds.
L.push("\tsets = {");
{
  const S = SETS.load(build);
  const jSet = C.col(items.sparseHead, "ItemSet");
  const list = new Map(S.sets.map((s) => [s.id, { name: s.name, ids: new Set(s.pieces.map((p) => p.id).filter((id) => id > 0)) }]));
  const setOf = new Map();
  for (const [sid, s] of list) for (const id of s.ids) {
    if (setOf.has(id)) throw new Error(`item ${id} is in sets ${setOf.get(id)} and ${sid}`);
    setOf.set(id, sid);
  }
  const sparseSets = new Set();
  for (const [id, it] of items) {
    const sid = it.sparse ? +it.sparse[jSet] : 0;
    if (!sid) continue;
    if (setOf.has(id) && setOf.get(id) !== sid) throw new Error(`item ${id} is in set ${sid} by ItemSparse and ${setOf.get(id)} by ForeverDB`);
    sparseSets.add(sid);
    if (!list.has(sid)) list.set(sid, { name: "", ids: new Set() });
    list.get(sid).ids.add(id);
  }
  // Forever's Dungeon Set 2 quest pieces (TabSets.lua, from ATT), which ItemSparse lacks: each class's list goes with the
  // client's set of its name, as on the Sets tab.
  let quest = 0;
  {
    const tab = fs.readFileSync(path.join(FEATURE, "TabSets.lua"), "utf8");
    const at = tab.indexOf('{ name = "Forever\'s Dungeon Set 2"');
    const block = tab.slice(at, tab.indexOf("\n\t\t} },", at));
    const lists = [...block.matchAll(/^\t\t\t\{ name = "([^"]*)".* items = "([^"]*)" \},$/gm)];
    if (at < 0 || lists.length !== 9) throw new Error(`TabSets.lua: ${lists.length} lists under Forever's Dungeon Set 2, want 9`);
    for (const [, name, pieces] of lists) for (const seg of pieces.split(",")) {
      const id = +seg.split(":")[0];
      if (setOf.has(id)) throw new Error(`quest piece ${id} is already in set ${setOf.get(id)}`);
      const sid = S.questSet(name, sparseSets);
      setOf.set(id, sid);
      list.get(sid).ids.add(id);
      quest++;
    }
  }
  const SKEYS = ["str", "agi", "sta", "int", "spi", "armor", "ap", "sd", "heal", "sdArcane", "sdFire", "sdFrost", "sdHoly", "sdNature", "sdShadow", "mp5", "hp5", "bv", "def", "critp", "hitp", "dodgep", "parryp", "blockp"];
  const count = { sets: 0, pieces: 0, questPieces: quest, bonuses: 0, scored: 0, noBonuses: [] };
  for (const [sid, s] of [...list].sort((a, b) => a[0] - b[0])) {
    if (!s.ids.size) continue;
    const own = !s.name && S.clientSet(sid);
    if (own) s.name = own.name;
    const bonuses = own ? own.bonuses : S.bonuses.get(sid) || [];
    const parts = bonuses.map((b) => {
      const st = b.stats || {};
      for (const k of Object.keys(st)) if (!SKEYS.includes(k)) throw new Error(`set ${sid}: Upgrades does not know the stat ${k}`);
      if (b.stats) count.scored++;
      return C.luaString(`${b.n};${SKEYS.filter((k) => st[k] > 0).map((k) => `${k}=${st[k]}`).join(",")};${b.text}`);
    });
    count.sets++, (count.pieces += s.ids.size), (count.bonuses += bonuses.length);
    if (!bonuses.length) count.noBonuses.push(`${sid} ${s.name}`.trim());
    L.push(`\t\t[${sid}] = { ${[C.luaString(s.name), C.luaString([...s.ids].sort((a, b) => a - b).join(",")), ...parts].join(", ")} },`);
  }
  if (count.scored < 250) throw new Error("only " + count.scored + " set bonuses read as stats: did ForeverDB's wording change?");
  console.log("item sets:", count);
}
L.push("\t},");
L.push(`\tcount = ${ids2.length},`);
L.push("\tinfo = {");
const statCount = { known: 0, noStat: 0, unknown: 0, otherSlot: [] };
for (const id of ids2) {
  const r = record.get(id);
  const idx = r.srcs.map(encode).join(",");
  // Its stats, when ForeverDB's row is for the same slot (a robe is a chest) and kind.
  let g = gearStats.get(id);
  const slot = (inv) => (inv === 20 ? 5 : inv);
  if (g && (slot(g.inv) !== slot(r.inv) || g.cls * 100 + g.sub !== r.kind)) statCount.otherSlot.push(id), (g = null);
  if (!g) statCount.unknown++;
  else g.text ? statCount.known++ : statCount.noStat++;
  L.push(`\t\t[${id}] = "${r.lv};${r.band === r.lv ? "" : r.band};${r.inv};${r.kind};${r.mask};${r.flags};${idx}${g ? ";" + g.text : ""}",`);
}
if (statCount.known < ids2.length * 0.9) throw new Error("ForeverDB's Gear.lua has stats for only " + statCount.known + " of " + ids2.length + " items");
console.log("stats:", statCount);
L.push("\t},");
L.push("}");
const text = out.join("\n") + "\n" + L.join("\n") + "\n";
if (!/^ns\.TabData\.upgrades = \{ build = "/m.test(text)) throw new Error("the data line is not in the form run.js checks");
fs.writeFileSync(OUT, text);
const recs = [...record.values()];
const by = (f) => recs.filter(f).length;
console.log(`wrote ${OUT}: ${record.size} items (${ownNames} named here), ${srcList.length} source strings, ${(Buffer.byteLength(text) / 1024).toFixed(0)} KB`);
console.log(stats);
console.log({
  byQuality: [2, 3, 4, 5].map((q) => by((r) => r.q === q)),
  byBand: [1, 20, 40, 60].map((n, i, a) => by((r) => r.band >= n && r.band < (a[i + 1] || 999))),
  noLevelNeeded: by((r) => r.lv === 0),
  classLimited: by((r) => r.mask !== 0),
  bindOnPickup: by((r) => r.flags.includes("b")),
  bySourceKind: Object.fromEntries([...ORDER].map((k) => [k, by((r) => r.srcs.some((s) => s.kind === k))])),
  classicOnly: by((r) => r.srcs.every((s) => s.k)),
});
{
  const why = {};
  for (const id of attDrops.keys()) {
    const k = !attFor(id).length ? "notInItemSparseNorAddedByForever" : !record.has(id) ? "notUpgradeGear" : record.get(id).srcs.some((s) => s.att) ? "listed" : "betterSourceOrSameCreature";
    why[k] = (why[k] || 0) + 1;
  }
  console.log("ATT zone files:", attStats, `${attDrops.size} items on creatures:`, why);
}
console.log("ATT Forever additions:", attForeverStats, `${[...attForever.keys()].filter((id) => record.has(id)).length} of them listed`);
if (process.argv.includes("--att-examples")) console.log(attExamples.join("\n"));
