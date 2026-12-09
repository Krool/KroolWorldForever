// Loot Browser's World Drops tab: KroolWorldForever/Features/LootBrowser/TabWorld.lua.
//
//   node tools/lootbrowser-data/gen-world.js <build, e.g. 1.60.1.71309>
//
// The rare (blue) and epic (purple) items any creature can drop, and the world drops Forever added. Sources, all
// local; nothing is downloaded and nothing from a download is run, only read as text:
//   - classic-db (GPL-3.0): the reference pools named "NPC LOOT (Blue World Drop) - (Item Levels: a-b) - (NPC Levels: c-d)"
//     (and Purple) in reference_loot_template_names: the items in each pool and the creature levels it is for.
//     Uncommon (Green) pools are left out. Creatures that use the pools are counted as a check.
//   - AllTheThings (MIT): "world drops/world drops.lua", parsed as data: world drops classic-db's pools lack (recipes,
//     Darkmoon cards, a few weapons) and the items stamped as added in Forever (TIMELINE.ADDED_1_60_1).
//   - Forever's Item and ItemSparse tables (killvalue-data's CSV cache): names, quality, kind, required level, skill.
//   - the dungeons data (Features/LootBrowser/Data.lua): Forever's own world drops, items 250000+ it flags w.
//   - ATT's ItemDB export for the required level of items the client tables lack.
// The generator throws on a shape it does not know, and prints what it counted.
"use strict";
const fs = require("fs");
const path = require("path");
const { load } = require("../killvalue-data/classicdb");
const { parse, idOf } = require("./luatext");
const C = require("./common");

const build = process.argv[2];
C.checkBuild(build, "gen-world.js");
const { SRC, FEATURE } = C.paths(build);
const OUT = path.join(FEATURE, "TabWorld.lua");
const q = C.luaString;

// ---------------------------------------------------------------- items
const items = C.loadItems(build);
const { columns, rows } = load();
C.fillFromClassic(items, columns, rows);
const ii = columns("item_template");
const classic = new Map();
for (const r of rows("item_template")) classic.set(+r[ii.entry], { req: +r[ii.requiredlevel], skill: +r[ii.requiredskillrank], race: +r[ii.allowablerace] });
const SH = items.sparseHead;
const jReq = C.col(SH, "RequiredLevel"), jSkill = C.col(SH, "RequiredSkillRank"), jRace = C.col(SH, "AllowableRace_0");
const itemCsv = C.csv(build, "Item");
const jInv = C.col(itemCsv.head, "InventoryType"), jItemId = C.col(itemCsv.head, "ID");
const invOf = new Map(itemCsv.rows.map((r) => [+r[jItemId], +r[jInv]]));
const itemDb = new Map(); // ATT's export: id -> required level (lvl)
for (const l of fs.readFileSync(path.join(SRC, "att", ".config", "exports", "ItemDB.lua"), "utf8").split(/\r?\n/)) {
	const m = l.match(/^\[(\d+)\]=\{.*\blvl=(\d+)/);
	if (m) itemDb.set(+m[1], +m[2]);
}
function info(id) {
	const it = items.get(id);
	const c = classic.get(id);
	if (it && it.sparse) return { req: +it.sparse[jReq] || 0, skill: +it.sparse[jSkill] || 0, race: +it.sparse[jRace] || 0 };
	return { req: (c && c.req) || itemDb.get(id) || 0, skill: c ? c.skill : 0, race: c ? Math.max(0, c.race) : 0 };
}
const ALLIANCE = 77, HORDE = 178; // vanilla race masks: human, dwarf, night elf, gnome; orc, undead, tauren, troll
const faction = (race) => (race > 0 && race < 255 ? ((race & ~ALLIANCE) === 0 ? "a" : (race & ~HORDE) === 0 ? "h" : "") : "");

// ---------------------------------------------------------------- classic-db's world drop pools
const nm = columns("reference_loot_template_names"), rl = columns("reference_loot_template");
const pools = new Map(); // pool entry -> { color, lo, hi (creature levels), items: [id] }
let green = 0;
for (const r of rows("reference_loot_template_names")) {
	const name = r[nm.name];
	if (!/World Drop/.test(name)) continue;
	const m = name.match(/^NPC LOOT \((Blue|Purple) World Drop\) - \(Item Levels: (\d+)-(\d+)\) - \(NPC Levels:? (\d+)(?:-(\d+))?\)/);
	if (m) pools.set(+r[nm.entry], { color: m[1], lo: +m[4], hi: +(m[5] || m[4]), items: [] });
	else if (/^NPC LOOT \((Green|Grey|White) World Drop\)/.test(name)) green++;
	else if (/^NPC LOOT \((Blue|Purple|Epic|Rare)/.test(name)) throw new Error("world drop pool name not understood: " + name);
}
if (pools.size < 100) throw new Error("only " + pools.size + " blue and purple world drop pools");
for (const r of rows("reference_loot_template")) {
	const p = pools.get(+r[rl.entry]);
	if (p) p.items.push(+r[rl.item]);
}
// The creatures that use the pools (a check on the names' level ranges, printed at the end).
const cl = columns("creature_loot_template"), ct = columns("creature_template");
const lootRefs = new Map();
for (const r of rows("creature_loot_template")) {
	const ref = -(+r[cl.mincountorref]);
	if (pools.has(ref)) {
		const e = +r[cl.entry];
		if (!lootRefs.has(e)) lootRefs.set(e, []);
		lootRefs.get(e).push(ref);
	}
}
let creaturesUsing = 0;
const poolCreatures = new Map();
for (const r of rows("creature_template")) {
	const refs = lootRefs.get(+r[ct.lootid]);
	if (!refs) continue;
	creaturesUsing++;
	for (const p of new Set(refs)) {
		const o = poolCreatures.get(p) || { lo: 999, hi: 0 };
		o.lo = Math.min(o.lo, +r[ct.minlevel]);
		o.hi = Math.max(o.hi, +r[ct.maxlevel]);
		poolCreatures.set(p, o);
	}
}
let poolsOutsideNames = 0;
for (const [id, p] of pools) {
	const c = poolCreatures.get(id);
	if (!c || c.lo < p.lo - 3 || c.hi > p.hi + 3) poolsOutsideNames++;
}
const range = new Map(); // item -> { lo, hi } creature levels over the pools it is in
for (const p of pools.values()) {
	for (const id of p.items) {
		const a = range.get(id) || { lo: 999, hi: 0 };
		a.lo = Math.min(a.lo, p.lo);
		a.hi = Math.max(a.hi, p.hi);
		range.set(id, a);
	}
}

// ---------------------------------------------------------------- AllTheThings' world drop list
const attFile = path.join(SRC, "att", "world drops", "world drops.lua");
const attText = fs.readFileSync(attFile, "utf8");
const att = new Map(); // item -> added in Forever (stamped)
const ADDED = "TIMELINE.ADDED_1_60_1";
function stamped(node) {
	for (const a of node.args || []) {
		const t = a && a.map && a.map.timeline;
		if (t && (t.arr || []).some((x) => idOf(x) === ADDED)) return true;
	}
	return false;
}
(function walk(n, added) {
	if (!n || typeof n !== "object") return;
	const a = added || stamped(n);
	if (n.fn === "i" && typeof n.args[0] === "number") att.set(n.args[0], (att.get(n.args[0]) || false) || a);
	for (const x of n.args || []) walk(x, a);
	for (const x of n.arr || []) walk(x, a);
	if (n.map) for (const x of Object.values(n.map)) walk(x, a);
})(parse(attText)[0], false);
if (att.size < 1000) throw new Error("ATT's world drop list has only " + att.size + " items");

// ---------------------------------------------------------------- Forever's own (Data.lua's w flag, items 250000+)
const dungeons = fs.readFileSync(path.join(FEATURE, "Data.lua"), "utf8");
if ((dungeons.match(/build = "([\d.]+)"/) || [])[1] !== build) throw new Error("Data.lua is for another build: run gen-data.js first");
const foreverSeen = new Set();
for (const m of dungeons.matchAll(/(\d+):[\d.]+:([a-z]*w[a-z]*)(?::\d+)?[,"]/g)) if (+m[1] >= 250000) foreverSeen.add(+m[1]);

// ---------------------------------------------------------------- what is listed
const quality = (id) => (items.get(id) || {}).quality;
const listed = new Map(); // item -> { forever, atlist }
const add = (id, how) => {
	if (!items.get(id)) throw new Error("item " + id + " is not in Forever's Item table");
	if (!(quality(id) >= 3)) return;
	const e = listed.get(id) || { forever: false, att: false, pool: false, seen: false };
	e[how] = true;
	listed.set(id, e);
};
for (const id of range.keys()) add(id, "pool");
for (const [id, added] of att) { add(id, "att"); if (added && listed.has(id)) listed.get(id).forever = true; }
for (const id of foreverSeen) { add(id, "seen"); if (listed.has(id)) listed.get(id).forever = true; }
// Forever's ids with no ATT stamp: counted.
let unstamped = 0;
for (const [id, e] of listed) if (id >= 250000 && !e.forever) { unstamped++; e.forever = true; } // Forever's own ids: added in Forever too

// ---------------------------------------------------------------- kinds
const PROFESSION = { 0: "Books", 1: "Leatherworking", 2: "Tailoring", 3: "Engineering", 4: "Blacksmithing", 5: "Cooking", 6: "Alchemy", 7: "First Aid", 8: "Enchanting", 9: "Fishing", 10: "Jewelcrafting" };
const TWO_HAND = [1, 5, 6, 8, 10], RANGED = [2, 3, 16, 18, 19];
function kindOf(id) {
	const it = items.get(id), inv = invOf.get(id);
	if (it.cls === 2) return RANGED.includes(it.sub) ? "Ranged" : TWO_HAND.includes(it.sub) ? "Two-Handed" : "One-Handed";
	if (it.cls === 4) {
		if (it.sub === 1 && inv === 16) return "Cloaks";
		if (it.sub === 0 && [2, 11, 12].includes(inv)) return "Jewelry";
		if (it.sub === 0 && inv === 23) return "Off Hands";
		return { 1: "Cloth", 2: "Leather", 3: "Mail", 4: "Plate", 6: "Shields", 7: "Relics", 8: "Relics", 9: "Relics" }[it.sub] || "Other Gear";
	}
	return "Other Gear";
}
const HEADS = [
	["Armor", ["Cloth", "Leather", "Mail", "Plate", "Shields"]],
	["Weapons", ["One-Handed", "Two-Handed", "Ranged"]],
	["Other", ["Cloaks", "Jewelry", "Off Hands", "Relics", "Other Gear"]],
];
const LISTNAME = { "One-Handed": "One-Handed Weapons", "Two-Handed": "Two-Handed Weapons", Ranged: "Ranged Weapons" };

// ---------------------------------------------------------------- the lists
const BANDS = [[1, 9], [10, 19], [20, 29], [30, 39], [40, 49], [50, 59], [60, 60]];
const bandName = ([a, b]) => (a === b ? "Level " + a : `Levels ${a}-${b}`);
const gear = BANDS.map(() => new Map()); // band -> kind -> [entry]
const recipes = new Map(), others = [], foreverRecipes = new Map(), foreverOthers = [];
const names = new Map(), tips = new Map();
const stats = { pool: 0, attOnly: 0, forever: 0, gear: 0, recipes: 0, other: 0, noLevel: [] };
const lvText = (r) => (r.lo === r.hi ? `level ${r.lo}` : `levels ${r.lo} to ${r.hi}`);

for (const [id, e] of [...listed].sort((a, b) => a[0] - b[0])) {
	const it = items.get(id);
	if (!it.name) throw new Error("no name for item " + id);
	names.set(id, String(it.quality) + it.name);
	const inf = info(id);
	const lines = [];
	const r = range.get(id);
	if (r) lines.push(`Dropped by creatures of ${lvText(r)}.`);
	else if (e.att) lines.push("On AllTheThings' world drop list. Creature levels are not in the data.");
	else lines.push("Creature levels are not in the data.");
	if (e.forever) lines.push("Added in Forever.");
	if (e.seen && !e.att) lines.push("Seen on bosses in two or more instances in Forever.");
	if (it.cls === 9 && inf.skill > 0 && PROFESSION[it.sub]) lines.push(`Needs ${PROFESSION[it.sub]} ${inf.skill}.`);
	tips.set(id, lines.join("\n"));
	if (r) stats.pool++; else stats.attOnly++;
	if (e.forever) stats.forever++;
	const side = faction(inf.race);
	const flag = side ? ":" + side : "";
	if (it.cls === 9) {
		if (!PROFESSION[it.sub]) throw new Error(`recipe ${id} has subclass ${it.sub}`);
		const ent = { id, q: it.quality, key: inf.skill, text: `${inf.skill > 0 ? "Skill " + inf.skill : ""}${flag}`, name: it.name };
		const pr = PROFESSION[it.sub];
		if (!recipes.has(pr)) recipes.set(pr, []);
		recipes.get(pr).push(ent);
		if (e.forever) { if (!foreverRecipes.has(pr)) foreverRecipes.set(pr, []); foreverRecipes.get(pr).push(ent); }
		stats.recipes++;
	} else if (it.cls === 2 || it.cls === 4 || (r && !(it.cls === 12))) {
		let lvl = inf.req || (r ? r.lo : 0);
		if (!lvl) { stats.noLevel.push(id); lvl = 1; }
		const b = BANDS.findIndex(([lo, hi]) => lvl >= lo && lvl <= hi);
		if (b < 0) throw new Error(`item ${id} needs level ${lvl}: no band`);
		const kind = kindOf(id);
		if (!gear[b].has(kind)) gear[b].set(kind, []);
		gear[b].get(kind).push({ id, q: it.quality, key: lvl, text: `${lvl}${flag}`, name: it.name });
		stats.gear++;
	} else {
		const ent = { id, q: it.quality, key: inf.req, text: `${inf.req > 0 ? inf.req : ""}${flag}`, name: it.name };
		others.push(ent);
		if (e.forever) foreverOthers.push(ent);
		stats.other++;
	}
}
const sortEnts = (a) => a.sort((x, y) => y.q - x.q || y.key - x.key || x.name.localeCompare(y.name) || x.id - y.id);
const str = (a) => sortEnts(a).map((e) => `${e.id}:${e.text}`).join(",");

const groups = [];
groups.push({ head: "Gear By Level" });
BANDS.forEach((b, i) => {
	const lists = [];
	for (const [head, kinds] of HEADS) {
		const have = kinds.filter((k) => gear[i].has(k));
		if (!have.length) continue;
		lists.push({ head });
		for (const k of have) lists.push({ name: LISTNAME[k] || k, items: str(gear[i].get(k)), n: gear[i].get(k).length });
	}
	if (!lists.length) return;
	const n = lists.reduce((s, l) => s + (l.n || 0), 0);
	groups.push({ name: bandName(b), right: String(n), tip: "Rare and epic gear for these required levels.", lists });
});
const recipeLists = [...recipes.keys()].sort().map((p) => ({ name: p, right: String(recipes.get(p).length), items: str(recipes.get(p)), n: recipes.get(p).length }));
if (recipeLists.length) {
	groups.push({ head: "Recipes And More" });
	groups.push({ name: "Recipes", right: String(recipeLists.reduce((s, l) => s + l.n, 0)), tip: "Rare and epic recipes any creature can drop, by profession. The column is the skill each needs.", lists: recipeLists });
}
if (others.length) groups.push({ name: "Cards And Other", right: String(others.length), tip: "Other rare world drops, such as Darkmoon Faire cards.", lists: [{ name: "Cards And Other", items: str(others), n: others.length }] });
const fl = [...foreverRecipes.keys()].sort().map((p) => ({ name: p + " Recipes", items: str(foreverRecipes.get(p)), n: foreverRecipes.get(p).length }));
if (foreverOthers.length) fl.push({ name: "Other Items", items: str(foreverOthers), n: foreverOthers.length });
if (fl.length) {
	groups.push({ head: "Forever" });
	groups.push({ name: "Added In Forever", right: String(fl.reduce((s, l) => s + l.n, 0)), tip: "World drops Forever added, from AllTheThings' list of what the build added.", lists: fl });
}
if (!groups.some((g) => g.lists && g.name.startsWith("Level"))) throw new Error("no gear band");

// ---------------------------------------------------------------- the file
const mit = fs.readFileSync(path.join(SRC, "att", "_repo-root-LICENSE"), "utf8").replace(/\r/g, "").trim().split("\n");
const fdbLine = fs.readFileSync(path.join(SRC, "foreverdb", "ForeverDB", "Data", "Loot.lua"), "utf8").split(/\r?\n/)[0];
if (!fdbLine.startsWith("-- Data: ForeverDB.net (https://foreverdb.net)")) throw new Error("Loot.lua's first line is not ForeverDB's credit line any more");
const L = [];
L.push(`-- Loot Browser's World Drops tab: GENERATED by tools/lootbrowser-data/gen-world.js ${build} - do not edit by hand.`);
L.push(fdbLine);
L.push("-- Data from ForeverDB.net (https://foreverdb.net): the items Forever added that players saw on bosses of several instances (GPL-3.0 with an attribution term, NOTICE.txt).");
L.push("-- World drop pools, creature levels and classic items: cmangos classic-db Full_DB/ClassicDB_1_12_1_z2815 (vanilla 1.12 world db), GPL-3.0, credited to the cmangos project.");
L.push("-- Item names, quality, kinds and levels: Forever's ItemSparse and Item tables (wago.tools).");
L.push("-- The world drop list and what Forever added: AllTheThings' Forever database (MIT License):");
for (const l of mit) L.push(l ? "--   " + l : "--");
L.push("--");
L.push("-- Shape: Catalog.lua's contract. Each group is a level band of rare and epic gear (then recipes, cards, and what Forever added);");
L.push("-- each list a kind of item. An item is \"id:col[:a|h]\": the column is the level you must be (a recipe: its skill).");
L.push("-- tips[id] holds the creature levels that drop it and \"Added in Forever.\" where it applies. Uncommon items are left out.");
L.push("");
L.push("local _, root = ...");
L.push('local ns = root.Feature("lootbrowser")');
L.push("");
L.push("ns.TabData = ns.TabData or {}");
L.push("");
L.push("ns.TabData.world = {");
L.push(`\tbuild = ${q(build)},`);
L.push('\tlabel = "World Drops",');
L.push('\ttitle = "World Drops",');
L.push('\tcol = "Level",');
L.push('\tcolTip = "The level you must be to use it. A recipe shows the skill it needs.",');
L.push('\tsearch = "Search world drops",');
L.push('\tnote = "Rare and epic items any creature can drop. Hover one for the creature levels.",');
L.push("\tcredits = {");
L.push('\t\t"World drop pools and creature levels: CMaNGOS classic-db (GPL-3.0).",');
L.push('\t\t"World drop list and the items Forever added: AllTheThings (MIT License).",');
L.push('\t\t"Items seen on bosses in Forever: ForeverDB.net (https://foreverdb.net).",');
L.push("\t},");
L.push("\tgroups = {");
for (const g of groups) {
	if (g.head) { L.push(`\t\t{ head = ${q(g.head)} },`); continue; }
	L.push(`\t\t{ name = ${q(g.name)}, right = ${q(g.right)}, tip = ${q(g.tip)}, lists = {`);
	for (const l of g.lists) {
		if (l.head) L.push(`\t\t\t{ head = ${q(l.head)} },`);
		else L.push(`\t\t\t{ name = ${q(l.name)}, items = ${q(l.items)} },`);
	}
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
console.log(`${listed.size} items: ${stats.gear} gear in ${groups.filter((g) => g.name && g.name.startsWith("Level")).length} bands, ${stats.recipes} recipes, ${stats.other} other; ${stats.pool} from classic-db's pools, ${stats.attOnly} only on ATT's list; ${stats.forever} added in Forever`);
console.log(`pools: ${pools.size} blue and purple (${green} uncommon or lower left out), ${range.size} items; ${creaturesUsing} creatures use them; ${poolsOutsideNames} pools have creatures more than 3 levels outside the name's range`);
console.log(`ATT's list: ${att.size} items; Forever ids 250000+ with no ATT stamp: ${unstamped}; Data.lua's Forever world drops: ${foreverSeen.size}`);
console.log(`gear with no level (put in Level 1-9): ${stats.noLevel.join(", ") || "none"}`);
