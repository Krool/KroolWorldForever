// Loot Browser's Sets tab: KroolWorldForever/Features/LootBrowser/TabSets.lua.
//
//   node tools/lootbrowser-data/gen-sets.js <build, e.g. 1.60.1.71309>
//
// Sources (all local; nothing is downloaded and nothing from a download is run, only read as text):
//   - ForeverDB (GPL-3.0 with an attribution term) cache/foreverdb/ForeverDB/Data/GearSets.lua (each set's id, name,
//     kind, class mask, side, level and pieces as item, slot, source index) and GearSetBonus.lua (the bonuses).
//   - Forever's Item and ItemSparse tables (killvalue-data's CSV cache): names, quality, required level, class and
//     race. ItemSparse's ItemSet column is checked against ForeverDB's piece lists (a mismatch is printed).
//   - classic-db (item_template) for the classic items ItemSparse lacks; ATT's names (common.js) for the rest.
//   - the dungeons data (Features/LootBrowser/Data.lua) for which boss or trash drops a piece.
// The generator throws on a set it has no category for, on a piece with no name and on a shape it does not know.
"use strict";
const fs = require("fs");
const path = require("path");
const { load } = require("../killvalue-data/classicdb");
const C = require("./common");

const build = process.argv[2];
C.checkBuild(build, "gen-sets.js");
const { REPO, SRC, FEATURE } = C.paths(build);
const OUT = path.join(FEATURE, "TabSets.lua");
const q = C.luaString;

// ---------------------------------------------------------------- ForeverDB's sets
const setsFile = path.join(SRC, "foreverdb", "ForeverDB", "Data", "GearSets.lua");
const bonusFile = path.join(SRC, "foreverdb", "ForeverDB", "Data", "GearSetBonus.lua");
const gs = fs.readFileSync(setsFile, "utf8");
const gb = fs.readFileSync(bonusFile, "utf8");
const creditLine = gs.split(/\r?\n/)[0];
if (!creditLine.startsWith("-- Data: ForeverDB.net (https://foreverdb.net)")) throw new Error("GearSets.lua's first line is not ForeverDB's credit line any more");
if ((creditLine.match(/build (\d+(?:\.\d+)*)/) || [])[1] !== build) throw new Error(`GearSets.lua is for another build than ${build}: ${creditLine}`);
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
  for (const b of m[2].matchAll(/\{(\d+),"((?:[^"\\]|\\.)*)"\}/g)) list.push({ n: +b[1], text: b[2].replace(/\\(.)/g, "$1") });
  bonuses.set(+m[1], list);
}
if (bonuses.size < 150) throw new Error("only " + bonuses.size + " bonus lists read");

// ---------------------------------------------------------------- items
const items = C.loadItems(build);
const { columns, rows } = load();
C.fillFromClassic(items, columns, rows);
const ii = columns("item_template");
const classic = new Map(); // id -> { cls, race, req }
for (const r of rows("item_template")) classic.set(+r[ii.entry], { cls: +r[ii.allowableclass], race: +r[ii.allowablerace], req: +r[ii.requiredlevel] });
const SH = items.sparseHead;
const jReq = C.col(SH, "RequiredLevel"), jCls = C.col(SH, "AllowableClass"), jRace = C.col(SH, "AllowableRace_0"), jSet = C.col(SH, "ItemSet");
// What an item says about its level, class and race: ItemSparse first, classic-db for what that lacks. -1 or 0: anyone.
function info(id) {
  const it = items.get(id);
  const c = classic.get(id);
  if (it && it.sparse) return { req: +it.sparse[jReq] || 0, cls: +it.sparse[jCls] || 0, race: +it.sparse[jRace] || 0 };
  return { req: c ? c.req : 0, cls: c ? Math.max(0, c.cls) : 0, race: c ? Math.max(0, c.race) : 0 };
}
const CLASSES = [[1, "Warrior"], [2, "Paladin"], [4, "Hunter"], [8, "Rogue"], [16, "Priest"], [64, "Shaman"], [128, "Mage"], [256, "Warlock"], [1024, "Druid"]];
const ALL_CLASSES = 1535, ALLIANCE = 77, HORDE = 178; // vanilla: human 1, dwarf 4, night elf 8, gnome 64; orc 2, undead 16, tauren 32, troll 128
const has = (mask, bit) => Math.floor(mask / bit) % 2 === 1;
const classNames = (mask) => (mask <= 0 || mask >= ALL_CLASSES ? [] : CLASSES.filter(([b]) => has(mask, b)).map(([, n]) => n));
const classRank = (mask) => { const i = CLASSES.findIndex(([b]) => has(mask, b)); return mask > 0 && mask < ALL_CLASSES && i >= 0 ? i : 99; };
const faction = (race) => (race > 0 && race < 255 ? (race % 256 & ~ALLIANCE) === 0 ? "a" : (race % 256 & ~HORDE) === 0 ? "h" : "" : "");

// ---------------------------------------------------------------- where the dungeons data has each piece
const dungeons = fs.readFileSync(path.join(FEATURE, "Data.lua"), "utf8");
if ((dungeons.match(/build = "([\d.]+)"/) || [])[1] !== build) throw new Error("Data.lua is for another build: run gen-data.js first");
const dropAt = new Map(); // item -> [{ inst, boss, kind }]
const dungeonName = new Map(); // item -> "<quality digit><name>" Data.lua already carries
{
  let inst = null;
  for (const line of dungeons.split("\n")) {
    let m = line.match(/^\t\t\{ map = \d+, name = "((?:[^"\\]|\\.)*)"/);
    if (m) { inst = m[1]; continue; }
    m = line.match(/^\t\t\t\{ id = "?\w+"?, name = "((?:[^"\\]|\\.)*)", kind = "(\w+)".*loot = "([^"]*)"/);
    if (m && inst) {
      for (const seg of m[3].split(",")) {
        const id = +seg.split(":")[0];
        if (!dropAt.has(id)) dropAt.set(id, []);
        dropAt.get(id).push({ inst, boss: m[1], kind: m[2] });
      }
      continue;
    }
    m = line.match(/^\t\t\[(\d+)\] = "(\d)(.*)",$/);
    if (m) dungeonName.set(+m[1], m[2] + m[3]);
  }
}
const andList = (a) => (a.length < 2 ? a.join("") : a.slice(0, -1).join(", ") + " and " + a[a.length - 1]);
function dropText(id) {
  const list = dropAt.get(id);
  if (!list) return "";
  const byInst = new Map();
  for (const d of list) {
    const name = d.kind === "trash" ? "trash" : d.kind === "zone" ? "any creature" : d.boss;
    if (!byInst.has(d.inst)) byInst.set(d.inst, []);
    if (!byInst.get(d.inst).includes(name)) byInst.get(d.inst).push(name);
  }
  const parts = [...byInst].slice(0, 4).map(([inst, names]) => andList(names.slice(0, 3)) + (names.length > 3 ? " and others" : "") + " in " + inst);
  return "Drops from " + parts.join("; ") + (byInst.size > 4 ? "; and other places" : "") + ".";
}
// ForeverDB's own source for a piece ("d~Name~seen"): used when the dungeons data has none.
function whereText(idx) {
  const w = idx > 0 ? where[idx - 1] : null;
  if (!w) return "";
  const m = w.match(/^(\w)~([^~]*)~(\d)$/);
  if (!m) throw new Error("source not understood: " + w);
  const [, k, text, seen] = m;
  const name = text.replace(/ \(level \d+\)$/, "").replace(/ \(\d+\)$/, "");
  if ((k === "b" || k === "d") && /^NPC \d+$/.test(name)) return "";
  const line = { b: "Drops from " + name + ".", d: "Drops from " + name + ".", v: "Sold by " + name + ".", q: "Quest: " + name + ".", c: "Made with " + name + ".", o: "Found in " + name + "." }[k];
  if (!line) throw new Error("source kind not understood: " + w);
  return line + (seen === "0" && "bdvo".includes(k) ? " Not seen in Forever yet." : "");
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
put("other", [221, 241, 261, 492, 533, 534, 535, 536, 1963, 1969, 2071, 2130, 2132]);
// The class of a set ForeverDB gives none and whose pieces any class may wear (by hand: the sets' names and bonuses).
const HAND_CLASS = new Map([
	[181, 128], [182, 16], [183, 256], [184, 8], [185, 1024], [186, 4], [187, 64], [188, 2], [189, 1],
	[511, 1], [512, 8], [513, 1024], [514, 16], [515, 4], [516, 2], [517, 128], [518, 256], [519, 64],
	[201, 128], [203, 256], [208, 2], [209, 1], [212, 256], [213, 8], [216, 64], [217, 2], [218, 1],
]);
const SKIP = new Set([1576, 1593, 1662, 1663]); // no pieces in ForeverDB's list (its bonuses only)
const KIND = { t1: "t1", t2: "t2", t3: "t3", forever: "forever", pvp: "pvp" };

const GROUPS = [
	{ head: "Dungeons" },
	{ key: "d1", name: "Dungeon Set 1", tip: "The level 58 class sets of Blackrock Spire, Scholomance and Stratholme." },
	{ key: "d2", name: "Dungeon Set 2", tip: "The level 60 upgrades of Dungeon Set 1." },
	{ key: "dx", name: "Other Dungeon Sets", tip: "Sets of single dungeons, for any class." },
	{ head: "Raids" },
	{ key: "t1", name: "Tier 1" },
	{ key: "t2", name: "Tier 2" },
	{ key: "t3", name: "Tier 3" },
	{ key: "forever", name: "Forever Tier", tip: "Forever's own class sets, as ForeverDB lists them.\nNo table here names their pieces: the game names each once it has loaded it." },
	{ key: "zg", name: "Zul'Gurub" },
	{ key: "aq", name: "Ahn'Qiraj" },
	{ head: "PvP" },
	{ key: "pvp55", name: "Lieutenant Commander and Champion" },
	{ key: "pvp60", name: "Field Marshal and Warlord" },
	{ key: "pvpx", name: "Lieutenant Commander and Champion, Level 60" },
	{ key: "ab", name: "Arathi Basin" },
	{ head: "Other" },
	{ key: "craft", name: "Crafted Sets", tip: "Made by a profession." },
	{ key: "other", name: "Other Sets" },
];

function categoryOf(s) {
	if (CAT.has(s.id)) {
		if (KIND[s.kind] && s.kind !== "other") throw new Error("set " + s.id + " has a hand category but kind " + s.kind);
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

// ---------------------------------------------------------------- the slots
const SLOT = { 1: "Head", 2: "Neck", 3: "Shoulder", 5: "Chest", 20: "Chest", 6: "Waist", 7: "Legs", 8: "Feet", 9: "Wrist", 10: "Hands", 11: "Finger", 12: "Trinket", 13: "One-Hand", 14: "Off Hand", 15: "Ranged", 16: "Back", 17: "Two-Hand", 21: "Main Hand", 22: "Off Hand", 23: "Off Hand", 26: "Ranged" };
const SLOT_ORDER = ["Head", "Neck", "Shoulder", "Back", "Chest", "Wrist", "Hands", "Waist", "Legs", "Feet", "Finger", "Trinket", "Main Hand", "One-Hand", "Two-Hand", "Off Hand", "Ranged"];
const slotOf = (inv, set, id) => {
	if (!SLOT[inv]) throw new Error(`piece ${id} of ${set.name} has slot ${inv}`);
	return SLOT[inv];
};

// ---------------------------------------------------------------- build the lists
const byGroup = new Map(GROUPS.filter((g) => g.key).map((g) => [g.key, { ...g, sets: [] }]));
const names = new Map(); // item -> "<q><name>"
const tips = new Map();
const stats = { sets: 0, pieces: 0, skipped: [], placeholders: 0, sparseMismatch: [], noSource: 0, unnamed: [], emptySets: [] };
const sparseOf = new Map(); // ItemSet -> [item]
for (const [id, it] of items) if (it.sparse && +it.sparse[jSet]) { const k = +it.sparse[jSet]; if (!sparseOf.has(k)) sparseOf.set(k, []); sparseOf.get(k).push(id); }

for (const s of sets) {
	if (SKIP.has(s.id)) {
		if (s.pieces.length) throw new Error("set " + s.id + " has pieces now: take it off SKIP");
		stats.skipped.push(s.id);
		continue;
	}
	if (!s.pieces.length || s.pieces.some((p) => p.id <= 0)) throw new Error("set " + s.id + " has no pieces or an item 0: add it to SKIP");
	const cat = categoryOf(s);
	// ItemSparse's ItemSet column against ForeverDB's list (only for items the table has).
	const ours = new Set(s.pieces.map((p) => p.id));
	const extra = (sparseOf.get(s.id) || []).filter((i) => !ours.has(i));
	if (extra.length) stats.sparseMismatch.push(`${s.id} ${s.name}: ItemSparse also has ${extra.join(",")}`);
	let classMask = s.mask;
	if (!classMask) for (const p of s.pieces) classMask |= info(p.id).cls > 0 && info(p.id).cls < ALL_CLASSES ? info(p.id).cls : 0;
	if (!classMask) classMask = HAND_CLASS.get(s.id) || 0;
	const cn = classNames(classMask);
	// The level shown for the set: ForeverDB's, else its pieces' highest required level.
	const lvl = s.level || Math.max(0, ...s.pieces.map((p) => info(p.id).req));
	const side = s.side === "A" ? "a" : s.side === "H" ? "h" : "";
	const pieces = s.pieces.map((p) => {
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
		const lines = [];
		if (inf.req > 0 && inf.req !== lvl) lines.push(`Requires level ${inf.req}.`);
		const src = dropText(p.id) || whereText(p.where);
		if (src) lines.push(src); else stats.noSource++;
		if (lines.length) tips.set(p.id, lines.join("\n"));
		return { id: p.id, slot, side: side || faction(inf.race) };
	}).filter(Boolean);
	if (!pieces.length) { stats.emptySets.push(`${s.id} ${s.name}`); continue; } // nothing to show without a name
	pieces.sort((a, b) => SLOT_ORDER.indexOf(a.slot) - SLOT_ORDER.indexOf(b.slot) || a.id - b.id);
	if (pieces.some((p) => SLOT_ORDER.indexOf(p.slot) < 0)) throw new Error("slot not in SLOT_ORDER");
	const tip = [];
	const who = [cn.join(", "), lvl > 0 ? "Level " + lvl : ""].filter(Boolean);
	if (s.side) who.push(s.side === "A" ? "Alliance" : "Horde");
	if (who.length) tip.push(who.join(". ") + ".");
	for (const b of bonuses.get(s.id) || []) tip.push(`${b.n} pieces: ${b.text}`);
	if (pieces.length < s.pieces.length) tip.push(`${s.pieces.length - pieces.length} of ${s.pieces.length} pieces have no name in the data yet and are not listed.`);
	byGroup.get(cat).sets.push({
		id: s.id, name: s.name, level: lvl, rank: classRank(classMask), cn, side: s.side, tip: tip.join("\n"),
		items: pieces.map((p) => `${p.id}:${p.slot}${p.side ? ":" + p.side : ""}`).join(","),
	});
	stats.sets++;
	stats.pieces += pieces.length;
}
if (stats.skipped.length !== SKIP.size) throw new Error("a skipped set is gone from ForeverDB: update SKIP");

// ---------------------------------------------------------------- the file
const ordered = [];
for (const g of GROUPS) {
	if (g.head) { ordered.push(g); continue; }
	const grp = byGroup.get(g.key);
	if (!grp.sets.length) continue;
	if (["t1", "t2", "t3", "zg", "aq", "pvp55", "pvp60", "pvpx", "ab", "forever"].includes(g.key)) grp.sets.sort((a, b) => a.rank - b.rank || b.level - a.level || a.id - b.id);
	else grp.sets.sort((a, b) => a.level - b.level || a.id - b.id);
	// A list is saved by name: two sets with one name in a group get their level added.
	const count = new Map();
	for (const s of grp.sets) count.set(s.name, (count.get(s.name) || 0) + 1);
	for (const s of grp.sets) if (count.get(s.name) > 1) s.name += ` (Level ${s.level})`;
	if (new Set(grp.sets.map((s) => s.name)).size !== grp.sets.length) throw new Error("duplicate list names in " + g.name);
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
L.push("-- Where a piece drops: this addon's Loot Browser data (ForeverDB.net, Efficient Games CC BY 4.0, AllTheThings, cmangos classic-db).");
L.push("-- Item names, quality and levels: Forever's ItemSparse and Item tables (wago.tools); classic items they lack: " + "cmangos classic-db (GPL-3.0).");
L.push("-- Names of items Forever added: AllTheThings' Forever database (MIT License):");
for (const l of mit) L.push(l ? "--   " + l : "--");
L.push("--");
L.push("-- Shape: Catalog.lua's contract. Each group is a kind of set, each list a set; an item is \"id:slot[:a|h]\" in slot order");
L.push("-- (the column is the slot). tips[id] holds the required level and where the piece comes from; a list's tip, the class,");
L.push("-- level and set bonuses. Forever Tier pieces with no name in any table have none here (the game names them).");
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
L.push('\tcol = "Slot",');
L.push('\tcolTip = "Where the piece is worn.",');
L.push('\tsearch = "Search sets and pieces",');
L.push('\tnote = "Sets and bonuses as the Forever client lists them. Hover a piece for its level and where it comes from.",');
L.push("\tcredits = {");
L.push('\t\t"Item sets and set bonuses from ForeverDB.net (https://foreverdb.net): its list of the client\'s sets.",');
L.push('\t\t"Where pieces drop: this browser\'s dungeon data (ForeverDB.net, Efficient Games CC BY 4.0, AllTheThings MIT, CMaNGOS classic-db GPL-3.0).",');
L.push("\t},");
L.push("\tgroups = {");
for (const g of groups) {
	if (g.head) { L.push(`\t\t{ head = ${q(g.head)} },`); continue; }
	L.push(`\t\t{ name = ${q(g.name)}, right = ${q(String(g.sets.length))},${g.tip ? " tip = " + q(g.tip) + "," : ""} lists = {`);
	for (const s of g.sets) L.push(`\t\t\t{ name = ${q(s.name)}, right = ${q(right(s))},${s.tip ? " tip = " + q(s.tip) + "," : ""} items = ${q(s.items)} },`);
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
fs.writeFileSync(OUT, L.join("\n") + "\n");

console.log(`${OUT}: ${(fs.statSync(OUT).size / 1024).toFixed(1)} KB`);
console.log(`${stats.sets} sets in ${groups.filter((g) => !g.head).length} groups, ${stats.pieces} pieces (${names.size} distinct), ${stats.placeholders} Forever Tier pieces without a name, ${stats.noSource} pieces with no known source`);
console.log(`left out, no name anywhere: ${stats.unnamed.join(", ") || "none"}`);
console.log(`sets left out, no piece has a name: ${stats.emptySets.join(", ") || "none"}`);
console.log(`skipped sets (no pieces): ${stats.skipped.join(", ")}`);
console.log(`ItemSparse's ItemSet differs from ForeverDB for ${stats.sparseMismatch.length}:` + stats.sparseMismatch.map((x) => "\n  " + x).join(""));
