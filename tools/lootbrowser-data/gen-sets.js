// Loot Browser's Sets tab: KroolWorldForever/Features/LootBrowser/TabSets.lua.
//
//   node tools/lootbrowser-data/gen-sets.js <build, e.g. 1.60.1.71309>
//
// Run it after gen-data.js, gen-crafting.js, gen-factions.js and gen-pvp.js: it reads what they wrote.
//
// Sources (all local; nothing is downloaded and nothing from a download is run, only read as text):
//   - ForeverDB (GPL-3.0 with an attribution term) cache/foreverdb/ForeverDB/Data/GearSets.lua (each set's id, name,
//     kind, class mask, side, level and pieces as item, slot, source index) and GearSetBonus.lua (the bonuses).
//   - Forever's Item and ItemSparse tables (killvalue-data's CSV cache): names, quality, required level, class and
//     race. ItemSparse's ItemSet column is checked against ForeverDB's piece lists: a named piece it adds is listed.
//   - ATT's item export (.config/exports/ItemDB.lua, MIT): the required level and slot of an item ItemSparse lacks.
//   - ATT's Tier 0.5 file (dungeons & raids/0.5 - dungeon sets.lua, through sources.js readAttForever, 0.61.0): the spec
//     pieces Forever's upgrade quests give, under "Forever's Dungeon Set 2".
//   - classic-db (item_template) for the classic items ItemSparse lacks; ATT's names (common.js) for the rest.
//     Also classic-db's world boss loot and quest rewards, for a piece no other source places.
//   - the dungeons data (Features/LootBrowser/Data.lua) for which boss or trash drops a piece, and the PvP, Factions
//     and Crafting tabs (TabPvP.lua, TabFactions.lua, TabCrafting.lua) for who sells or makes it.
//   - two ATT drop entries by hand (ATT_HAND below), checked against ATT's file each run.
// Content Forever has not opened (common.js CLOSED_MAPS and CLOSED_NPCS, the Scourge Invasion) is kept and marked:
// a piece whose only source is closed gets flag x, a set of such pieces and a group of such sets `closed = true`.
// The generator throws on a set it has no category for, on a piece with no name and on a shape it does not know.
"use strict";
const fs = require("fs");
const path = require("path");
const { load } = require("../killvalue-data/classicdb");
const C = require("./common");

const build = process.argv[2];
C.checkBuild(build, "gen-sets.js");
const { SRC, FEATURE } = C.paths(build);
const OUT = path.join(FEATURE, "TabSets.lua");
const q = C.luaString;

// ---------------------------------------------------------------- ForeverDB's sets
const setsFile = path.join(SRC, "foreverdb", "ForeverDB", "Data", "GearSets.lua");
const bonusFile = path.join(SRC, "foreverdb", "ForeverDB", "Data", "GearSetBonus.lua");
const gs = fs.readFileSync(setsFile, "utf8");
const gb = fs.readFileSync(bonusFile, "utf8");
const creditLine = gs.split(/\r?\n/)[0];
if (!creditLine.startsWith("-- Data: ForeverDB.net (https://foreverdb.net)")) throw new Error("GearSets.lua's first line is not ForeverDB's credit line any more");
// ForeverDB extracts a build some days after it ships (0.91.0 carried 71346 on the day 71427 went live), so an
// older export is taken with a warning, as gen-trainers.js takes its Recipes.lua; the file keeps ForeverDB's own
// credit line, which names the build its sets came from. A newer one means the wrong build was asked for.
{
  const fdb = (creditLine.match(/build (\d+(?:\.\d+)*)/) || [])[1];
  const num = (b) => +String(b).split(".").pop();
  if (!fdb) throw new Error("GearSets.lua's credit line names no build: " + creditLine);
  if (num(fdb) > num(build)) throw new Error(`GearSets.lua is for a newer build (${fdb}) than ${build}: ${creditLine}`);
  if (fdb !== build) console.warn(`ForeverDB's GearSets.lua is for build ${fdb}, not ${build}: its sets are used, and the file says so`);
}
const body = gs.slice(gs.indexOf("ns.gearSets="));
if (body.includes("\\")) throw new Error("GearSets.lua holds an escape this reader does not know");
const whereAt = body.indexOf(",where={");
if (whereAt < 0) throw new Error("GearSets.lua has no where list");
const where = [...body.slice(whereAt).matchAll(/"([^"]*)"/g)].map((m) => m[1]);
const sets = [];
for (const m of body.slice(0, whereAt).matchAll(/\{(\d+),"([^"]*)","(\w+)",(\d+),"(\w*)",(\d+),\{([\d,]*)\}\}/g)) {
  const f = m[7] === "" ? [] : m[7].split(",").map(Number);
  if (f.length % 3) throw new Error("set " + m[1] + " pieces are not item, slot, source triples");
  const pieces = [];
  for (let i = 0; i < f.length; i += 3) pieces.push({ id: f[i], inv: f[i + 1], where: f[i + 2] });
  sets.push({ id: +m[1], name: m[2], kind: m[3], mask: +m[4], side: m[5], level: +m[6], pieces });
}
const opened = (body.slice(0, whereAt).match(/\{\d+,"/g) || []).length;
if (sets.length !== opened || sets.length < 200) throw new Error(`read ${sets.length} sets of ${opened}`);
const bonuses = new Map(); // set id -> [{ n, text }]
for (const m of gb.matchAll(/\[(\d+)\]=\{((?:\{\d+,"(?:[^"\\]|\\.)*"\},?)+)\}/g)) {
  const list = [];
  for (const b of m[2].matchAll(/\{(\d+),"((?:[^"\\]|\\.)*)"\}/g)) {
    // The client leaves a number it computes as "?" ("absorbing ? damage"): say so in words.
    const text = b[2].replace(/\\(.)/g, "$1").replace(/ \? /g, " an unknown amount of ");
    if (text.includes("?")) throw new Error(`set ${m[1]}'s bonus holds a "?" this reader does not know: ${text}`);
    list.push({ n: +b[1], text });
  }
  bonuses.set(+m[1], list);
}
if (bonuses.size < 150) throw new Error("only " + bonuses.size + " bonus lists read");

// ---------------------------------------------------------------- items
const items = C.loadItems(build);
const { columns, rows, loadLoot } = load();
C.fillFromClassic(items, columns, rows);
const ii = columns("item_template");
const classic = new Map(); // id -> { cls, race, req }
for (const r of rows("item_template")) classic.set(+r[ii.entry], { cls: +r[ii.allowableclass], race: +r[ii.allowablerace], req: +r[ii.requiredlevel] });
const SH = items.sparseHead;
const jReq = C.col(SH, "RequiredLevel"), jCls = C.col(SH, "AllowableClass"), jRace = C.col(SH, "AllowableRace_0"), jSet = C.col(SH, "ItemSet"), jInv = C.col(SH, "InventoryType");
// ATT's item export: the required level (lvl) of the items it lists. Read as text, the name string taken out first.
const attLvl = new Map(), attInv = new Map(); // ATT's required level and slot (inventoryType) of each item
{
  const f = path.join(SRC, "att", ".config", "exports", "ItemDB.lua");
  if (!fs.existsSync(f)) throw new Error("no " + f);
  for (const l of fs.readFileSync(f, "utf8").split(/\r?\n/)) {
    const m = l.match(/^\[(\d+)\]=\{(.*)\},?\s*$/);
    if (!m) continue;
    const lv = m[2].replace(/"(?:[^"\\]|\\.)*"/g, '""').match(/\blvl=(\d+)/);
    if (lv && +lv[1] > 0) attLvl.set(+m[1], +lv[1]);
    const inv = m[2].replace(/"(?:[^"\\]|\\.)*"/g, '""').match(/\binventoryType=(\d+)/);
    if (inv) attInv.set(+m[1], +inv[1]);
  }
  if (attLvl.size < 1000) throw new Error("only " + attLvl.size + " levels read from ATT's ItemDB");
}
// What an item says about its level, class and race: ItemSparse first; the level from ATT's export next (what
// Forever's server sends), classic-db for the rest. -1 or 0: anyone.
function info(id) {
  const it = items.get(id);
  const c = classic.get(id);
  if (it && it.sparse) return { req: +it.sparse[jReq] || 0, cls: +it.sparse[jCls] || 0, race: +it.sparse[jRace] || 0 };
  return { req: attLvl.get(id) || (c ? Math.max(0, c.req) : 0), cls: c ? Math.max(0, c.cls) : 0, race: c ? Math.max(0, c.race) : 0 };
}
const CLASSES = [[1, "Warrior"], [2, "Paladin"], [4, "Hunter"], [8, "Rogue"], [16, "Priest"], [64, "Shaman"], [128, "Mage"], [256, "Warlock"], [1024, "Druid"]];
const ALL_CLASSES = 1535, ALLIANCE = 77, HORDE = 178; // vanilla: human 1, dwarf 4, night elf 8, gnome 64; orc 2, undead 16, tauren 32, troll 128
const has = (mask, bit) => Math.floor(mask / bit) % 2 === 1;
const classNames = (mask) => (mask <= 0 || mask >= ALL_CLASSES ? [] : CLASSES.filter(([b]) => has(mask, b)).map(([, n]) => n));
const classRank = (mask) => { const i = CLASSES.findIndex(([b]) => has(mask, b)); return mask > 0 && mask < ALL_CLASSES && i >= 0 ? i : 99; };
const faction = (race) => (race > 0 && race < 255 ? (race % 256 & ~ALLIANCE) === 0 ? "a" : (race % 256 & ~HORDE) === 0 ? "h" : "" : "");
const andList = (a, and = "and") => (a.length < 2 ? a.join("") : a.slice(0, -1).join(", ") + ` ${and} ` + a[a.length - 1]);

// ---------------------------------------------------------------- where the dungeons data has each piece
const dungeons = fs.readFileSync(path.join(FEATURE, "Data.lua"), "utf8");
if ((dungeons.match(/build = "([\d.]+)"/) || [])[1] !== build) throw new Error("Data.lua is for another build: run gen-data.js first");
// A drop is closed when its instance is one Forever has not opened (common.js, or Data.lua's own mark) or its
// creature is a closed world boss. A Forever addition (flag n) logged from under WEAK_KILLS kills is a thin credit:
// left out when the piece has a better one, else said.
const WEAK_KILLS = 10;
const dropAt = new Map(); // item -> [{ inst, boss, kind, npc, closed, kills, weak }]
const closedBoss = new Set(C.CLOSED_NPCS.values()); // names of what drops only in closed content
{
  let inst = null;
  for (const line of dungeons.split("\n")) {
    let m = line.match(/^\t\t\{ map = (\d+), name = "((?:[^"\\]|\\.)*)"/);
    if (m) { inst = { map: +m[1], name: m[2], closed: C.CLOSED_MAPS.has(+m[1]) || /\bclosed = true\b/.test(line) }; continue; }
    m = line.match(/^\t\t\t\{ id = "?\w+"?, name = "((?:[^"\\]|\\.)*)", kind = "(\w+)", npc = (\d+).*loot = "([^"]*)"/);
    if (m && inst) {
      const npc = +m[3];
      const closed = inst.closed || C.CLOSED_NPCS.has(npc);
      if (closed && m[2] !== "trash" && m[2] !== "zone") closedBoss.add(m[1]);
      for (const seg of m[4] ? m[4].split(",") : []) {
        const [id, , flags = "", kills = ""] = seg.split(":");
        if (!/^\d+$/.test(id) || !/^[a-z]*$/.test(flags) || !/^\d*$/.test(kills)) throw new Error(`loot row not understood in ${inst.name}: ${seg}`);
        if (!dropAt.has(+id)) dropAt.set(+id, []);
        dropAt.get(+id).push({ inst: inst.name, boss: m[1], kind: m[2], npc, closed, kills: +kills || 0, weak: flags.includes("n") && kills !== "" && +kills < WEAK_KILLS });
      }
      continue;
    }
    if (/^\t\t\t\{ id = /.test(line) && inst) throw new Error("Data.lua boss line not understood: " + line.slice(0, 120));
  }
}
if (dropAt.size < 1000) throw new Error("only " + dropAt.size + " items read from Data.lua");
function dropText(recs, stat) {
  const solid = recs.filter((r) => !r.weak);
  if (solid.length && solid.length < recs.length) stat.weakDropped++;
  const use = solid.length ? solid : recs;
  const byInst = new Map();
  for (const d of use) {
    const name = d.kind === "trash" ? "trash" : d.kind === "zone" ? "any creature" : d.boss;
    if (!byInst.has(d.inst)) byInst.set(d.inst, []);
    if (!byInst.get(d.inst).includes(name)) byInst.get(d.inst).push(name);
  }
  const parts = [...byInst].slice(0, 4).map(([inst, names]) => andList(names.length > 3 ? [...names.slice(0, 3), "others"] : names) + " in " + inst);
  let text = "Drops from " + parts.join("; ") + (byInst.size > 4 ? "; and other places" : "");
  if (!solid.length) { text += `, logged from only ${Math.max(...use.map((r) => r.kills))} kills`; stat.weakSaid++; }
  return text + ".";
}
// ForeverDB's own source for a piece ("d~Name~seen"): { text, kind, seen, name }, or null.
function whereOf(idx) {
  const w = idx > 0 ? where[idx - 1] : null;
  if (!w) return null;
  const m = w.match(/^(\w)~([^~]*)~(\d)$/);
  if (!m) throw new Error("source not understood: " + w);
  const [, k, text, seen] = m;
  const name = text.replace(/ \(level \d+\)$/, "").replace(/ \(\d+\)$/, "");
  if ((k === "b" || k === "d") && /^NPC \d+$/.test(name)) return null;
  const line = { b: "Drops from " + name + ".", d: "Drops from " + name + ".", v: "Sold by " + name + ".", q: "Quest: " + name + ".", c: "Made with " + name + ".", o: "Found in " + name + "." }[k];
  if (!line) throw new Error("source kind not understood: " + w);
  return { text: line + (seen === "0" && "bdvo".includes(k) ? " Not seen in Forever yet." : ""), kind: k, seen: seen === "1", name };
}

// ---------------------------------------------------------------- the other tabs (read as data)
// A generated tab file: which group and list hold each item (with its flags) and the item's tip.
function readTab(file) {
  const text = fs.readFileSync(path.join(FEATURE, file), "utf8");
  if ((text.match(/build = "([\d.]+)"/) || [])[1] !== build) throw new Error(`${file} is for another build: regenerate it first`);
  const at = new Map(), tips = new Map();
  let group = null, section = null;
  for (const line of text.split(/\r?\n/)) {
    let m = line.match(/^\t\t\{ name = "((?:[^"\\]|\\.)*)"/);
    if (m && section === null) { group = m[1].replace(/\\(.)/g, "$1"); continue; }
    m = line.match(/^\t\t\t\{ name = "((?:[^"\\]|\\.)*)".*\bitems = "([^"]*)"/);
    if (m && section === null) {
      for (const seg of m[2].split(",")) {
        const [id, col = "", flags = ""] = seg.split(":");
        if (!at.has(+id)) at.set(+id, []);
        at.get(+id).push({ group, list: m[1].replace(/\\(.)/g, "$1"), col, flags });
      }
      continue;
    }
    if (/^\titems = \{/.test(line)) section = "items";
    else if (/^\ttips = \{/.test(line)) section = "tips";
    m = line.match(/^\t\t\[(\d+)\]\s*=\s*"((?:[^"\\]|\\.)*)",?\s*$/);
    if (m && section === "tips") tips.set(+m[1], m[2].replace(/\\n/g, "\n").replace(/\\(.)/g, "$1"));
  }
  if (at.size < 50) throw new Error(`only ${at.size} items read from ${file}`);
  return { at, tips };
}
const pvpTab = readTab("TabPvP.lua"), factionsTab = readTab("TabFactions.lua"), craftingTab = readTab("TabCrafting.lua");
// Who sells a piece, from the PvP or Factions tab: { text, side }, or null. Their "Part of the ... set" line is
// this tab's own list; a tip that does not say who sells it gets the tab and group it is listed under.
function tabSource(id) {
  for (const [tab, label] of [[pvpTab, "PvP"], [factionsTab, "Factions"]]) {
    const at = tab.at.get(id);
    if (!at) continue;
    const lines = (tab.tips.get(id) || "").split("\n").filter((l) => l && !/^Part of the /.test(l));
    if (!lines.some((l) => /^(Sold by|Quest reward|Quest:)/.test(l))) lines.unshift(`On the ${label} tab under ${at[0].group}.`);
    const flags = at.map((a) => a.flags).join("");
    return { text: lines.join("\n"), side: flags.includes("a") && !flags.includes("h") ? "a" : flags.includes("h") && !flags.includes("a") ? "h" : "" };
  }
  return null;
}
function craftSource(id) {
  const at = craftingTab.at.get(id);
  return at ? `Made with ${at[0].group}.` : null;
}

// ---------------------------------------------------------------- the last sources: ATT by hand, classic-db
// Pieces Forever added that ATT places and no table here does yet (Data.lua lacks them). Each run reads ATT's file
// and takes the creature the item sits under, so a change there stops the generator.
const ATT_HAND = [
  [277117, "dungeons & raids/blackrock depths.lua", "Blackrock Depths"], // Savage Gladiator Shoulders
  [285331, "zones/kalimdor/the barrens.lua", "The Barrens"], // Mark of the Pack Leader
];
const attHand = new Map();
for (const [id, rel, place] of ATT_HAND) {
  const lines = fs.readFileSync(path.join(SRC, "att", ...rel.split("/")), "utf8").split(/\r?\n/);
  const at = lines.findIndex((l) => new RegExp("^\\t*i\\(" + id + "\\b").test(l));
  if (at < 0) throw new Error(`ATT's ${rel} no longer lists item ${id}: check ATT_HAND`);
  let indent = lines[at].match(/^\t*/)[0].length, npc = null;
  for (let k = at - 1; k >= 0 && !npc; k--) {
    const ind = lines[k].match(/^\t*/)[0].length;
    if (ind >= indent || !lines[k].trim()) continue;
    indent = ind; // an enclosing line: the first n() above is the creature
    const m = lines[k].match(/^\t*n\((\d+), \{\s*-- (.+?)\s*$/);
    if (m) npc = m[2];
  }
  if (!npc) throw new Error(`no creature encloses item ${id} in ATT's ${rel}`);
  attHand.set(id, `Drops from ${npc} in ${place}.`);
}
// classic-db: what the closed world bosses drop (references followed) and which quests reward an item.
const creatureLoot = loadLoot("creature_loot_template"), refLoot = loadLoot("reference_loot_template");
const ct = columns("creature_template");
const lootIdOf = new Map();
for (const r of rows("creature_template")) lootIdOf.set(+r[ct.entry], +r[ct.lootid]);
const worldBossDrop = new Map(); // item -> [boss name]
for (const [npc, name] of C.CLOSED_NPCS) {
  const seen = new Set();
  const walk = (list, depth) => {
    for (const row of list || []) {
      if (row.minOrRef < 0) { if (depth < 4) walk(refLoot.get(-row.minOrRef), depth + 1); continue; }
      if (seen.has(row.item)) continue;
      seen.add(row.item);
      if (!worldBossDrop.has(row.item)) worldBossDrop.set(row.item, []);
      worldBossDrop.get(row.item).push(name);
    }
  };
  walk(creatureLoot.get(lootIdOf.get(npc)), 0);
  if (!seen.size) throw new Error(`classic-db has no loot for ${name} (${npc})`);
}
const qt = columns("quest_template");
const questReward = new Map(); // item -> [title]
for (const r of rows("quest_template")) {
  for (const k of ["rewitemid1", "rewitemid2", "rewitemid3", "rewitemid4", "rewchoiceitemid1", "rewchoiceitemid2", "rewchoiceitemid3", "rewchoiceitemid4", "rewchoiceitemid5", "rewchoiceitemid6"]) {
    if (qt[k] === undefined) throw new Error("quest_template lacks " + k);
    const item = +r[qt[k]];
    if (!item) continue;
    if (!questReward.has(item)) questReward.set(item, []);
    if (!questReward.get(item).includes(r[qt.title])) questReward.get(item).push(r[qt.title]);
  }
}

// ---------------------------------------------------------------- categories
// Hand table: set id -> group. A set with no entry stops the generator, so a new build's new sets get looked at.
const range = (a, b) => Array.from({ length: b - a + 1 }, (_, i) => a + i);
const CAT = new Map();
const put = (key, ids) => ids.forEach((id) => { if (CAT.has(id)) throw new Error("set " + id + " is in two categories"); CAT.set(id, key); });
put("d1", range(181, 189));
put("d2", range(511, 519));
put("dx", [1, 41, 65, 81, 121, 122, 123, 124, 161, 162, 163, 520, 2131, 2133, 2134, 2135, 2136]);
put("zg", [461, 462, 463, 464, 465, 466, ...range(474, 482)]);
put("aq", range(493, 510));
put("ab", [...range(467, 473), ...range(483, 488)]);
put("craft", [141, 142, 143, 144, 321, 421, 441, 442, 443, 444, 489, 490, 491, 1968, 1972]);
put("other", [221, 241, 261, 492, 533, 534, 535, 536, 1969, 2071, 2130, 2132]);
// Forever's own class sets (Manaflare Regalia to Grovekeeper Ferocity): ForeverDB 0.89.0 gave them the kind
// "forever", 0.91.0 (data of 71346) "other" with level 60, and 0.92.6 (71542) "forever" again, so they are placed by id.
put("forever", range(2098, 2115));
// Sets left out, and why (printed each run).
const LEFT_OUT = new Map([
	[1963, "Inquisition Shockplate: a Season of Discovery set (ATT lists its pieces with Season of Discovery's item levels); no Forever source"],
]);
// The class of a set ForeverDB gives none and whose pieces any class may wear (by hand: the sets' names and bonuses).
const HAND_CLASS = new Map([
	[181, 128], [182, 16], [183, 256], [184, 8], [185, 1024], [186, 4], [187, 64], [188, 2], [189, 1],
	[511, 1], [512, 8], [513, 1024], [514, 16], [515, 4], [516, 2], [517, 128], [518, 256], [519, 64],
]);
const SKIP = new Set([1576, 1593, 1662, 1663]); // no pieces in ForeverDB's list (its bonuses only)
const KIND = { t1: "t1", t2: "t2", t3: "t3", forever: "forever", pvp: "pvp" };
// Groups whose every piece comes from a raid Forever has not opened (common.js CLOSED_MAPS): a piece there is
// closed unless the dungeons data drops it somewhere open. The text is the source of a piece nothing else places.
const CLOSED_GROUP = { t1: "Molten Core", t3: "Naxxramas", zg: "Zul'Gurub", aq: "Ahn'Qiraj" };
// Sets from events Forever has not run (ATT's Forever data comments them out): set id -> the source text.
const CLOSED_SETS = new Map([533, 534, 535, 536].map((id) => [id, "From the Scourge Invasion."]));

const GROUPS = [
	{ head: "Dungeons" },
	{ key: "d1", name: "Dungeon Set 1", tip: "The level 58 class sets of Blackrock Spire, Scholomance and Stratholme." },
	{ key: "d2", name: "Dungeon Set 2", tip: "Classic's level 60 upgrades of Dungeon Set 1. No Forever source is known for them: Forever's upgrade quests give the spec pieces under Forever's Dungeon Set 2 instead." },
	{ key: "d2f", name: "Forever's Dungeon Set 2", tip: "Forever's upgrades of Dungeon Set 1: four quests per class each take Dungeon Set 1 pieces and offer a choice of spec pieces. From AllTheThings' Forever lists. Hover a piece for its quest and choice." },
	{ key: "dx", name: "Other Dungeon Sets", tip: "Other sets that drop in dungeons." },
	{ head: "Raids" },
	{ key: "t1", name: "Tier 1", tip: "The class sets of Molten Core." },
	{ key: "t2", name: "Tier 2", tip: "The class sets of Blackwing Lair. The helms drop from Onyxia, the legs from Ragnaros in Molten Core." },
	{ key: "t3", name: "Tier 3", tip: "The class sets of Naxxramas." },
	{ key: "zg", name: "Zul'Gurub", tip: "Sets from Zul'Gurub." },
	{ key: "aq", name: "Ahn'Qiraj", tip: "Sets from the Ruins and the Temple of Ahn'Qiraj." },
	{ head: "PvP" },
	{ key: "pvp55", name: "Lieutenant Commander and Champion" },
	{ key: "pvp60", name: "Field Marshal and Warlord" },
	{ key: "pvpx", name: "Lieutenant Commander and Champion, Level 60" },
	{ key: "ab", name: "Arathi Basin" },
	{ head: "Other" },
	{ key: "forever", name: "Forever Tier", tip: "Class sets Forever added, as ForeverDB lists them. Where the pieces come from is not known yet.\nA piece listed without a name shows the game's name once the game has loaded it." },
	{ key: "craft", name: "Crafted Sets", tip: "Made by a profession." },
	{ key: "other", name: "Other Sets" },
];

function categoryOf(s) {
	if (CAT.has(s.id)) {
		if (KIND[s.kind] && KIND[s.kind] !== CAT.get(s.id)) throw new Error("set " + s.id + " has a hand category but kind " + s.kind);
		return CAT.get(s.id);
	}
	if (s.kind === "pvp") {
		const rare = /^(Champion's|Lieutenant Commander's) /.test(s.name), epic = /^(Warlord's|Field Marshal's) /.test(s.name);
		if (!rare && !epic) throw new Error("PvP set not understood: " + s.name);
		return epic ? "pvp60" : s.level >= 60 ? "pvpx" : "pvp55";
	}
	if (s.kind === "t1" || s.kind === "t2" || s.kind === "t3" || s.kind === "forever") return s.kind;
	throw new Error(`no category for set ${s.id} ${s.name} (${s.kind}): add it to gen-sets.js`);
}
const PVP_GROUPS = new Set(["pvp55", "pvp60", "pvpx"]);

// ---------------------------------------------------------------- the slots
const SLOT = { 1: "Head", 2: "Neck", 3: "Shoulder", 5: "Chest", 20: "Chest", 6: "Waist", 7: "Legs", 8: "Feet", 9: "Wrist", 10: "Hands", 11: "Finger", 12: "Trinket", 13: "One-Hand", 14: "Off Hand", 15: "Ranged", 16: "Back", 17: "Two-Hand", 21: "Main Hand", 22: "Off Hand", 23: "Off Hand", 26: "Ranged" };
const SLOT_ORDER = ["Head", "Neck", "Shoulder", "Back", "Chest", "Wrist", "Hands", "Waist", "Legs", "Feet", "Finger", "Trinket", "Main Hand", "One-Hand", "Two-Hand", "Off Hand", "Ranged"];
const slotOf = (inv, set, id) => {
	if (!SLOT[inv]) throw new Error(`piece ${id} of ${set.name} has slot ${inv}`);
	return SLOT[inv];
};

// ---------------------------------------------------------------- where a piece comes from
// { text, closed, side, from }: the first source that places it, in this order. A PvP set's piece takes only the
// PvP tab's word: Forever's quartermasters sell the Premier pieces, and ForeverDB's classic sellers are unseen.
function sourceOf(p, s, cat, stat) {
	const closedGroup = CLOSED_GROUP[cat];
	const recs = dropAt.get(p.id) || [];
	const tab = tabSource(p.id);
	let r = null;
	if (recs.length) r = { text: dropText(recs, stat), closed: recs.every((d) => d.closed), from: "dungeons" };
	else if (tab) r = { text: tab.text, closed: !!closedGroup, side: tab.side, from: "tab" };
	else {
		const w = PVP_GROUPS.has(cat) ? null : whereOf(p.where);
		if (w) r = { text: w.text, closed: !!closedGroup || ((w.kind === "b" || w.kind === "d") && closedBoss.has(w.name)), from: "foreverdb" };
		else if (craftSource(p.id)) r = { text: craftSource(p.id), closed: false, from: "crafting" };
		else if (attHand.has(p.id)) r = { text: attHand.get(p.id), closed: false, from: "att" };
		else if (worldBossDrop.has(p.id)) r = { text: `Drops from ${andList(worldBossDrop.get(p.id))}.`, closed: true, from: "world boss" };
		else if (questReward.has(p.id)) r = { text: `Quest: ${andList(questReward.get(p.id).slice(0, 2), "or")}.`, closed: !!closedGroup, from: "classic quest" };
		else if (closedGroup) r = { text: `From ${closedGroup}.`, closed: true, from: "closed group" };
	}
	if (tab && r && !r.side) r.side = tab.side;
	// Classic's Dungeon Set 2 comes from classic's quests: Forever's quests of those names give the spec pieces (0.61.0).
	if (cat === "d2" && r && (r.from === "foreverdb" || r.from === "classic quest")) r = { ...r, text: r.text + "\nThat is classic's reward: Forever's quest of that name gives the pieces under Forever's Dungeon Set 2.", closed: true };
	if (CLOSED_SETS.has(s.id)) r = { text: r ? r.text : CLOSED_SETS.get(s.id), closed: true, side: r && r.side, from: r ? r.from : "closed set" };
	return r || { text: "Where it comes from is not known yet.", closed: false, from: "none" };
}

// ---------------------------------------------------------------- build the lists
const byGroup = new Map(GROUPS.filter((g) => g.key).map((g) => [g.key, { ...g, sets: [] }]));
const names = new Map(); // item -> "<q><name>"
const tips = new Map();
const stats = {
	sets: 0, pieces: 0, skipped: [], placeholders: 0, sparseAdded: [], noSource: 0, unnamed: [], emptySets: [], leftOut: [], pvpOut: [],
	from: {}, closedPieces: 0, closedSets: [], weakDropped: 0, weakSaid: 0, lateSources: [],
};
const sparseOf = new Map(); // ItemSet -> [item]
for (const [id, it] of items) if (it.sparse && +it.sparse[jSet]) { const k = +it.sparse[jSet]; if (!sparseOf.has(k)) sparseOf.set(k, []); sparseOf.get(k).push(id); }

for (const s of sets) {
	if (SKIP.has(s.id)) {
		if (s.pieces.length) throw new Error("set " + s.id + " has pieces now: take it off SKIP");
		stats.skipped.push(s.id);
		continue;
	}
	if (LEFT_OUT.has(s.id)) { stats.leftOut.push(`${s.id} ${LEFT_OUT.get(s.id)}`); continue; }
	if (!s.pieces.length || s.pieces.some((p) => p.id <= 0)) throw new Error("set " + s.id + " has no pieces or an item 0: add it to SKIP");
	const cat = categoryOf(s);
	// A PvP set Forever does not sell: none of its pieces is on the PvP tab (the classic rank pieces; Forever's
	// quartermasters sell the Premier ones).
	if (PVP_GROUPS.has(cat) && !s.pieces.some((p) => pvpTab.at.has(p.id))) { stats.pvpOut.push(`${s.id} ${s.name}`); continue; }
	// ItemSparse's ItemSet column against ForeverDB's list: a named item it adds is a piece too.
	const ours = new Set(s.pieces.map((p) => p.id));
	const all = [...s.pieces];
	for (const id of (sparseOf.get(s.id) || []).filter((i) => !ours.has(i))) {
		const it = items.get(id);
		if (!it || !it.name) throw new Error(`ItemSparse puts unnamed item ${id} in set ${s.id}`);
		all.push({ id, inv: +it.sparse[jInv], where: 0 });
		stats.sparseAdded.push(`${id} ${it.name} (${s.id} ${s.name})`);
	}
	let classMask = s.mask;
	if (!classMask) for (const p of all) classMask |= info(p.id).cls > 0 && info(p.id).cls < ALL_CLASSES ? info(p.id).cls : 0;
	if (!classMask) classMask = HAND_CLASS.get(s.id) || 0;
	const cn = classNames(classMask);
	// The level shown for the set: ForeverDB's, else its pieces' highest required level.
	const lvl = s.level || Math.max(0, ...all.map((p) => info(p.id).req));
	const pieces = all.map((p) => {
		const it = items.get(p.id);
		if (!it) throw new Error(`item ${p.id} of ${s.name} is not in Forever's Item table`);
		const slot = slotOf(p.inv, s, p.id);
		let name = it.name, quality = it.quality;
		if (!name) {
			// Forever's own tier pieces (28xxxx) have no name in any table yet: listed without one, the window
			// asks the game for it (ns.Item). Any other unnamed piece is left out.
			if (s.kind !== "forever") { stats.unnamed.push(`${p.id} (${s.name})`); return null; }
			stats.placeholders++;
		} else names.set(p.id, String(Math.max(0, Math.min(9, quality))) + name);
		const inf = info(p.id);
		const src = sourceOf(p, s, cat, stats);
		stats.from[src.from] = (stats.from[src.from] || 0) + 1;
		if (src.from === "none") stats.noSource++;
		if (["crafting", "att", "world boss", "classic quest"].includes(src.from) || (src.from === "tab" && !PVP_GROUPS.has(cat) && cat !== "ab")) stats.lateSources.push(`${p.id} ${name || "?"}: ${src.text.replace(/\n/g, " // ")}`);
		tips.set(p.id, src.text);
		const side = s.side === "A" ? "a" : s.side === "H" ? "h" : src.side || faction(inf.race);
		if (src.closed) stats.closedPieces++;
		return { id: p.id, slot, side, req: inf.req, closed: src.closed };
	}).filter(Boolean);
	if (!pieces.length) { stats.emptySets.push(`${s.id} ${s.name}`); continue; } // nothing to show without a name
	pieces.sort((a, b) => SLOT_ORDER.indexOf(a.slot) - SLOT_ORDER.indexOf(b.slot) || a.id - b.id);
	if (pieces.some((p) => SLOT_ORDER.indexOf(p.slot) < 0)) throw new Error("slot not in SLOT_ORDER");
	// The set's side: ForeverDB's, else the side every piece shares (Arathi Basin's, from the PvP tab).
	const sides = new Set(pieces.map((p) => p.side));
	const side = s.side || (sides.size === 1 && !sides.has("") ? (sides.has("a") ? "A" : "H") : "");
	const closed = pieces.every((p) => p.closed);
	if (closed) stats.closedSets.push(s.id);
	const tip = [];
	const who = [cn.join(", "), lvl > 0 ? "Level " + lvl : ""].filter(Boolean);
	if (side) who.push(side === "A" ? "Alliance" : "Horde");
	if (who.length) tip.push(who.join(". ") + ".");
	for (const b of bonuses.get(s.id) || []) tip.push(`${b.n} pieces: ${b.text}`);
	const missing = all.length - pieces.length;
	if (missing) tip.push(`${missing} of ${all.length} pieces ${missing === 1 ? "has" : "have"} no name in the data yet and ${missing === 1 ? "is" : "are"} not listed.`);
	byGroup.get(cat).sets.push({
		id: s.id, name: s.name, level: lvl, rank: classRank(classMask), cn, side, closed, tip: tip.join("\n"),
		items: pieces.map((p) => `${p.id}:${p.req > 0 ? p.req : ""}${p.side || p.closed ? ":" + p.side + (p.closed ? "x" : "") : ""}`).join(","),
	});
	stats.sets++;
	stats.pieces += pieces.length;
}
// ---------------------------------------------------------------- Forever's Tier 0.5 (0.61.0)
// Owner, 2026-12-20, "Do it all": Forever's upgrade quests for Dungeon Set 1 (An Earnest Proposition, Just Compensation,
// Anthion's Parting Words, Saving the Best for Last, both factions' copies) give a choice of spec pieces (226xxx and
// 227xxx), not classic's Dungeon Set 2. ATT lists them in "dungeons & raids/0.5 - dungeon sets.lua" (TIER_ZERO_POINT_FIVE_SETS),
// each under its class and quest, most in a choice of set ("Radiant Helm and Chestpiece Set"); ForeverDB's set list
// has none. One list per class, named after its classic set, in slot order.
{
	const S = require("./sources");
	const { items: attItems, names: attNames } = S.readAttForever(path.join(SRC, "att"));
	const CLASS_BIT = { WARRIOR: 1, PALADIN: 2, HUNTER: 4, ROGUE: 8, PRIEST: 16, SHAMAN: 64, MAGE: 128, WARLOCK: 256, DRUID: 1024 };
	const byClass = new Map(); // bit -> Map(item -> { quests: Set(title), bundle })
	// bit + quest title (+ slot for a piece outside a bundle) -> Set(the choices): a quest with several bundles offers one
	// of them; pieces outside a bundle are all given (Sorcerer's Sandals, Leggings and Mantle) unless they share a slot
	// (Soulforge Wristguards, Bindings or Bracers: one of 3).
	const options = new Map();
	const invOf = (id) => (items.get(id) && items.get(id).sparse ? +items.get(id).sparse[jInv] : attInv.get(id));
	for (const it of attItems) {
		if (it.head !== "TIER_ZERO_POINT_FIVE_SETS" || !it.quest) continue;
		const row = items.get(it.id);
		if (!row || !row.name || !(row.cls === 2 || row.cls === 4)) continue; // the choice bundles (class 15) are not pieces
		if (!it.classes.length) continue; // the questline's own rewards (Beads of Ogre Might): no class, not a piece
		const bit = CLASS_BIT[it.classes[0]];
		if (!bit || it.classes.length !== 1) throw new Error(`Tier 0.5 piece ${it.id} has classes ${it.classes.join(",")}`);
		if (!byClass.has(bit)) byClass.set(bit, new Map());
		const m = byClass.get(bit);
		if (!m.has(it.id)) m.set(it.id, { quests: new Set(), bundle: "" });
		const e = m.get(it.id);
		const title = attNames.get("q:" + it.quest);
		if (!title) throw new Error("no name for Tier 0.5 quest " + it.quest);
		e.quests.add(title);
		if (it.bundle) e.bundle = attNames.get("i:" + it.bundle) || (items.get(it.bundle) || {}).name || "";
		const ok = bit + ":" + title + (it.bundle ? "" : ":" + SLOT[invOf(it.id)]);
		if (!options.has(ok)) options.set(ok, new Set());
		options.get(ok).add(it.bundle ? "b" + it.bundle : "i" + it.id);
	}
	// "Radiant Helm and Chestpiece Set" -> "Radiant"
	const setWord = (b) => b.replace(/ (Helm|Boots|Gloves|Belt|Bracers)\b.*$/, "");
	if (byClass.size !== 9) throw new Error(`Tier 0.5: ${byClass.size} classes in ATT's list, not 9`);
	const d2 = byGroup.get("d2").sets;
	for (const [bit, m] of byClass) {
		const classic = d2.find((x) => classRank(bit) === x.rank);
		if (!classic) throw new Error("no Dungeon Set 2 for class " + bit);
		const pieces = [...m].map(([id, e]) => {
			const it = items.get(id);
			const inv = invOf(id);
			const slot = slotOf(inv, { name: classic.name }, id);
			const n = Math.max(...[...e.quests].map((t) => options.get(bit + ":" + t + (e.bundle ? "" : ":" + slot)).size));
			const choice = e.bundle && n > 1 ? ` (in the ${e.bundle.replace(/ Set$/, "")} choice)` : !e.bundle && n > 1 ? ` (one of ${n} to choose)` : "";
			names.set(id, String(it.quality) + it.name);
			tips.set(id, `Quest: ${andList([...e.quests], "or")}${choice}.\n${classNames(bit).join(", ")} only.`);
			return { id, slot, req: info(id).req };
		});
		pieces.sort((a, b) => SLOT_ORDER.indexOf(a.slot) - SLOT_ORDER.indexOf(b.slot) || a.id - b.id);
		const choices = [...new Set([...m.values()].map((e) => setWord(e.bundle)).filter(Boolean))];
		byGroup.get("d2f").sets.push({
			id: 100000 + bit, name: classic.name, level: 58, rank: classRank(bit), cn: classNames(bit), side: "", closed: false,
			tip: `${classNames(bit).join(", ")}. Level 58.\n${choices.length > 1 ? `The quests offer a choice of pieces: ${andList(choices, "or")}.` : "The quests give these pieces."} No set bonuses are known for them.`,
			items: pieces.map((p) => `${p.id}:${p.req > 0 ? p.req : ""}`).join(","),
		});
		stats.sets++;
		stats.pieces += pieces.length;
	}
}
if (stats.skipped.length !== SKIP.size) throw new Error("a skipped set is gone from ForeverDB: update SKIP");
if (stats.leftOut.length !== LEFT_OUT.size) throw new Error("a left-out set is gone from ForeverDB: update LEFT_OUT");

// ---------------------------------------------------------------- the file
const ordered = [];
for (const g of GROUPS) {
	if (g.head) { ordered.push(g); continue; }
	const grp = byGroup.get(g.key);
	if (!grp.sets.length) continue;
	if (["d1", "d2", "d2f", "t1", "t2", "t3", "zg", "aq", "pvp55", "pvp60", "pvpx", "ab", "forever"].includes(g.key)) grp.sets.sort((a, b) => a.rank - b.rank || b.level - a.level || a.id - b.id);
	else grp.sets.sort((a, b) => a.level - b.level || a.id - b.id);
	// A list is saved by name: two sets with one name in a group get their level added.
	const count = new Map();
	for (const s of grp.sets) count.set(s.name, (count.get(s.name) || 0) + 1);
	for (const s of grp.sets) if (count.get(s.name) > 1) s.name += ` (Level ${s.level})`;
	if (new Set(grp.sets.map((s) => s.name)).size !== grp.sets.length) throw new Error("duplicate list names in " + g.name);
	grp.closed = grp.sets.every((s) => s.closed);
	ordered.push(grp);
}
// Headers with no group under them go.
const groups = ordered.filter((g, i) => !g.head || (ordered[i + 1] && !ordered[i + 1].head));

const mit = fs.readFileSync(path.join(SRC, "att", "_repo-root-LICENSE"), "utf8").replace(/\r/g, "").trim().split("\n");
const right = (s) => [s.cn.join(", ") || (s.level > 0 ? "Level " + s.level : ""), s.side ? (s.side === "A" ? "Alliance" : "Horde") : ""].filter(Boolean).join(", ");
const L = [];
L.push(`-- Loot Browser's Sets tab: GENERATED by tools/lootbrowser-data/gen-sets.js ${build} - do not edit by hand.`);
L.push(creditLine);
L.push("-- Data from ForeverDB.net (https://foreverdb.net): the client's item sets, their pieces and bonuses (GPL-3.0 with an attribution term, NOTICE.txt).");
L.push("-- Where a piece comes from: this addon's Loot Browser data and its PvP, Factions and Crafting tabs (ForeverDB.net, Efficient Games");
L.push("-- CC BY 4.0, AllTheThings, cmangos classic-db), and classic-db's world boss loot and quest rewards.");
L.push("-- Item names, quality and levels: Forever's ItemSparse and Item tables (wago.tools); classic items they lack: " + "cmangos classic-db (GPL-3.0).");
L.push("-- Names and levels of items Forever added, and two drops: AllTheThings' Forever database (MIT License):");
for (const l of mit) L.push(l ? "--   " + l : "--");
L.push("--");
L.push("-- Shape: Catalog.lua's contract. Each group is a kind of set, each list a set; an item is \"id:level[:flags]\" in slot");
L.push("-- order (the column is the level the piece needs; flags a Alliance, h Horde, x only from content Forever has not");
L.push("-- opened). tips[id] says where the piece comes from; a list's tip, the class, level and set bonuses. A set or group");
L.push("-- with `closed = true` is all closed content. Forever Tier pieces with no name in any table have none here.");
L.push("");
L.push("local _, root = ...");
L.push('local ns = root.Feature("lootbrowser")');
L.push("");
L.push("ns.TabData = ns.TabData or {}");
L.push("");
L.push("ns.TabData.sets = {");
L.push(`\tbuild = ${q(build)},`);
L.push('\tlabel = "Sets",');
L.push('\ttitle = "Sets",');
L.push('\tcol = "Level",');
L.push('\tcolTip = "The level a piece needs. Blank: none, or not known yet.",');
L.push('\tsearch = "Search sets and pieces",');
L.push('\tnote = "Sets and bonuses from ForeverDB\'s list of the client\'s sets. Hover a piece for where it comes from.",');
L.push("\tcredits = {");
L.push('\t\t"Item sets and set bonuses from ForeverDB.net (https://foreverdb.net): its list of the client\'s sets.",');
L.push('\t\t"Where pieces come from: this browser\'s dungeon, PvP, Factions and Crafting data (ForeverDB.net, Efficient Games CC BY 4.0, AllTheThings MIT, CMaNGOS classic-db GPL-3.0).",');
L.push("\t},");
L.push("\tgroups = {");
for (const g of groups) {
	if (g.head) { L.push(`\t\t{ head = ${q(g.head)} },`); continue; }
	L.push(`\t\t{ name = ${q(g.name)}, right = ${q(String(g.sets.length))},${g.closed ? " closed = true," : ""}${g.tip ? " tip = " + q(g.tip) + "," : ""} lists = {`);
	for (const s of g.sets) L.push(`\t\t\t{ name = ${q(s.name)}, right = ${q(right(s))},${s.closed ? " closed = true," : ""}${s.tip ? " tip = " + q(s.tip) + "," : ""} items = ${q(s.items)} },`);
	L.push("\t\t} },");
}
L.push("\t},");
L.push("\titems = {");
for (const id of [...names.keys()].sort((a, b) => a - b)) L.push(`\t\t[${id}] = ${q(names.get(id))},`);
L.push("\t},");
L.push("\ttips = {");
for (const id of [...tips.keys()].sort((a, b) => a - b)) L.push(`\t\t[${id}] = ${q(tips.get(id))},`);
L.push("\t},");
L.push("}");
const outText = L.join("\n") + "\n";
if (outText.includes(String.fromCharCode(0x2014))) throw new Error("an em dash got into the Sets tab");
fs.writeFileSync(OUT, outText);

const nGroups = groups.filter((g) => !g.head);
console.log(`${OUT}: ${(fs.statSync(OUT).size / 1024).toFixed(1)} KB`);
console.log(`${stats.sets} sets in ${nGroups.length} groups, ${stats.pieces} pieces (${names.size} distinct names), ${stats.placeholders} Forever Tier pieces without a name, ${stats.noSource} pieces with no known source`);
console.log(`sources: ${Object.entries(stats.from).map(([k, v]) => k + " " + v).join(", ")}`);
console.log(`closed: ${stats.closedPieces} pieces, ${stats.closedSets.length} sets, groups ${nGroups.filter((g) => g.closed).map((g) => g.name).join(", ") || "none"}`);
console.log(`thin credits (Forever additions logged from under ${WEAK_KILLS} kills): left out beside a better one for ${stats.weakDropped} pieces, said for ${stats.weakSaid}`);
console.log(`left out: ${stats.leftOut.join("; ") || "none"}`);
console.log(`PvP sets left out, none of their pieces on the PvP tab: ${stats.pvpOut.join(", ") || "none"}`);
console.log(`pieces ItemSparse adds to a set: ${stats.sparseAdded.join(", ") || "none"}`);
console.log(`left out, no name anywhere: ${stats.unnamed.join(", ") || "none"}`);
console.log(`sets left out, no piece has a name: ${stats.emptySets.join(", ") || "none"}`);
console.log(`skipped sets (no pieces): ${stats.skipped.join(", ")}`);
console.log(`placed by a later source (crafting, ATT, classic-db, the Factions tab):` + stats.lateSources.map((x) => "\n  " + x).join(""));
