// Loot Browser's World Drops tab: KroolWorldForever/Features/LootBrowser/TabWorld.lua.
//
//   node tools/lootbrowser-data/gen-world.js <build, e.g. 1.60.1.71309>
//
// The rare (blue) and epic (purple) items any creature can drop, the recipes (uncommon and better), and the world drops
// Forever added. Sources, all local; nothing is downloaded and nothing from a download is run, only read as text:
//   - classic-db (GPL-3.0): the reference pools named "NPC LOOT (Blue World Drop) - (Item Levels: a-b) - (NPC Levels: c-d)"
//     (and Purple) in reference_loot_template_names: the items in each pool and the creature levels it is for; and the
//     recipe and book pools ("LOOT (World Drop) - (RequiredSkillRank: a-b (Profession Recipes)) - (NPC Levels ~c)",
//     "... - NPC Levels 52+"), whose levels are rough ("~") or open-ended ("+") and are shown so.
//     Uncommon (Green) gear pools are left out. Creatures that use the gear pools are counted as a check.
//   - AllTheThings (MIT): "world drops/world drops.lua" (sources.js readAttWorld, parsed as data): world drops
//     classic-db's pools lack (recipes, Darkmoon cards, a few weapons) and the items stamped as added in Forever
//     (TIMELINE.ADDED_1_60_1); its pickpocketing and Lockpicking (junkbox) sections and exchange items are not drops.
//     Its expansion features name the Sealed Writs as dropping all over Azeroth (sources.js readAttAllOver).
//     Its zone files (sources.js readAttZones): what Forever added to each zone (rares' new drops, quest rewards,
//     trades), listed under "Added To Zones" with where each comes from; zone names from Forever's UiMap table.
//     Its dungeon, expansion feature, holiday, PvP, secrets and character files (sources.js readAttForever, 0.61.0):
//     what Forever added there that no other tab lists, under "Added To Dungeons" and "Added Elsewhere".
//   - This addon's Data.lua and Crafting, Factions, PvP and Sets tabs (their names tables): what they list stays off
//     those two groups. Run this after gen-sets.js.
//   - ForeverDB (GPL-3.0 with an attribution term, NOTICE.txt): Loot.lua, what its players saw drop in each instance.
//     A Forever item AllTheThings places in no instance that ForeverDB saw in 3 or more instances is a world drop
//     (owner's call, 2026-12-09; gen-data.js flags its boss rows w): listed under "Seen In Several Dungeons".
//   - Forever's Item and ItemSparse tables (killvalue-data's CSV cache): names, quality, kind, required level, skill.
//   - ATT's ItemDB export for the required level of items the client tables lack.
// The generator throws on a shape it does not know, and prints what it counted.
"use strict";
const fs = require("fs");
const path = require("path");
const { load } = require("../killvalue-data/classicdb");
const S = require("./sources");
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
const rough = new Map(); // recipe and book pools: entry -> { lo, hi (0: and up), items: [id] }
let green = 0;
for (const r of rows("reference_loot_template_names")) {
	const name = r[nm.name];
	if (!/World Drop/.test(name)) continue;
	const m = name.match(/^NPC LOOT \((Blue|Purple) World Drop\) - \(Item Levels: (\d+)-(\d+)\) - \(NPC Levels:? (\d+)(?:-(\d+))?\)/);
	const rec = name.match(/^LOOT \(World Drop\) - \(RequiredSkillRank: \d+-\d+ \(Profession Recipes\)\) - \(NPC Levels ~(\d+)(?:-(\d+))?\)/);
	const book = name.match(/^NPC LOOT \(World Drop\) - .*\bNPC Levels (\d+)\+/);
	if (m) pools.set(+r[nm.entry], { color: m[1], lo: +m[4], hi: +(m[5] || m[4]), items: [] });
	else if (rec) rough.set(+r[nm.entry], { lo: +rec[1], hi: +(rec[2] || rec[1]), items: [] });
	else if (book) rough.set(+r[nm.entry], { lo: +book[1], hi: 0, items: [] });
	else if (/^NPC LOOT \((Green|Grey|White) World Drop\)/.test(name)) green++;
	else if (/^(NPC )?LOOT \((Blue|Purple|Epic|Rare|World Drop)/.test(name)) throw new Error("world drop pool name not understood: " + name);
}
if (pools.size < 100) throw new Error("only " + pools.size + " blue and purple world drop pools");
if (rough.size < 9) throw new Error("only " + rough.size + " recipe and book world drop pools");
for (const r of rows("reference_loot_template")) {
	const p = pools.get(+r[rl.entry]) || rough.get(+r[rl.entry]);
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
const roughRange = new Map(); // item -> { lo, hi (0: and up) } over the recipe and book pools, for what the gear pools lack
for (const [into, from] of [[range, pools], [roughRange, rough]]) {
	for (const p of from.values()) {
		for (const id of p.items) {
			const a = into.get(id) || { lo: 999, hi: -1 };
			a.lo = Math.min(a.lo, p.lo);
			a.hi = a.hi === 0 || p.hi === 0 ? 0 : Math.max(a.hi, p.hi);
			into.set(id, a);
		}
	}
}

// ---------------------------------------------------------------- AllTheThings' world drop list
const att = S.readAttWorld(path.join(SRC, "att")); // item -> added in Forever (stamped)
const allOver = S.readAttAllOver(path.join(SRC, "att"), items); // ATT: these drop all over Azeroth (Sealed Writs; the crates are uncommon)

// ---------------------------------------------------------------- Forever's items players saw in several instances
// ForeverDB's sightings and Drop Tables' (sources.js seenInstances, as gen-data.js reads them).
// classic-db items are left out: ForeverDB credits bosses with what creatures and objects nearby give.
const fdb = S.readForeverDB(path.join(SRC, "foreverdb"));
const dt = S.readDropTables(path.join(SRC, "droptables"));
const attInst = S.readAtt(path.join(SRC, "att"));
const placed = S.attPlaced(attInst);
const wide = new Map(); // item -> Set(map) where players saw it
for (const [id, maps] of S.seenInstances(fdb, dt, attInst)) if (maps.size >= S.SEEN_WIDE && !placed.has(id) && !classic.has(id) && items.get(id)) wide.set(id, maps);
const seenIn = (maps) => {
	const raids = [...maps].filter((m) => (fdb.insts.get(m) || {}).kind === "raid").length;
	return raids ? `${maps.size} dungeons and raids` : `${maps.size} dungeons`;
};

// ---------------------------------------------------------------- what is listed
const quality = (id) => (items.get(id) || {}).quality;
const listed = new Map(); // item -> { forever, att, pool, allOver }
const gone = C.goneItems(build); // Classic drops nobody has seen in Forever (gen-data.js GONE)
let goneLeft = 0;
// Rare and epic items; recipes (class 9) from uncommon up.
const add = (id, how) => {
	if (!items.get(id)) throw new Error("item " + id + " is not in Forever's Item table");
	if (!(quality(id) >= 3 || (quality(id) === 2 && items.get(id).cls === 9))) return;
	if (gone.has(id)) { if (how === "pool") goneLeft++; return; }
	const e = listed.get(id) || { forever: false, att: false, pool: false, allOver: false, wide: false };
	e[how] = true;
	listed.set(id, e);
};
for (const id of range.keys()) add(id, "pool");
for (const id of roughRange.keys()) add(id, "pool");
for (const [id, added] of att) { add(id, "att"); if (added && listed.has(id)) listed.get(id).forever = true; }
for (const id of allOver) add(id, "allOver");
for (const id of wide.keys()) add(id, "wide");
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
const wideLists = new Map(); // list name -> [entry]: the items ForeverDB saw in several instances
const toWide = (name, ent) => { if (!wideLists.has(name)) wideLists.set(name, []); wideLists.get(name).push(ent); };
const names = new Map(), tips = new Map();
const stats = { pool: 0, attOnly: 0, forever: 0, gear: 0, recipes: 0, other: 0, wide: 0, wideOnly: 0, noLevel: [] };
const lvText = (r) => (r.lo === r.hi ? `level ${r.lo}` : `levels ${r.lo} to ${r.hi}`);
const roughText = (r) => (r.hi === 0 ? `level ${r.lo} and up` : r.lo === r.hi ? `about level ${r.lo}` : `about levels ${r.lo} to ${r.hi}`);

for (const [id, e] of [...listed].sort((a, b) => a[0] - b[0])) {
	const it = items.get(id);
	if (!it.name) throw new Error("no name for item " + id);
	names.set(id, String(it.quality) + it.name);
	const inf = info(id);
	const lines = [];
	const r = range.get(id);
	const rr = roughRange.get(id);
	if (r) lines.push(`Dropped by creatures of ${lvText(r)}.`);
	else if (rr) lines.push(`Dropped by creatures of ${roughText(rr)}.`);
	else if (e.allOver) lines.push("Drops from creatures all over Azeroth.");
	else if (e.att) lines.push("On AllTheThings' world drop list. Creature levels are not in the data.");
	else lines.push("Creature levels are not in the data.");
	if (e.wide) lines.push(`Players saw it drop in ${seenIn(wide.get(id))}.`);
	if (e.forever) lines.push("Added in Forever.");
	if (it.cls === 9 && inf.skill > 0 && PROFESSION[it.sub]) lines.push(`Needs ${PROFESSION[it.sub]} ${inf.skill}.`);
	tips.set(id, lines.join("\n"));
	if (r || rr) stats.pool++; else if (e.att || e.allOver) stats.attOnly++;
	if (e.wide) { stats.wide++; if (!r && !rr && !e.att && !e.allOver) stats.wideOnly++; }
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
		if (e.wide) toWide(pr + " Recipes", ent);
		stats.recipes++;
	} else if (it.cls === 2 || it.cls === 4) {
		// The band is the level you must be; with none, the lowest creature level that drops it (the column stays empty then).
		let lvl = inf.req || (r ? r.lo : 0);
		if (!lvl) { stats.noLevel.push(id); lvl = 1; }
		const b = BANDS.findIndex(([lo, hi]) => lvl >= lo && lvl <= hi);
		if (b < 0) throw new Error(`item ${id} needs level ${lvl}: no band`);
		const kind = kindOf(id);
		if (!gear[b].has(kind)) gear[b].set(kind, []);
		const ent = { id, q: it.quality, key: lvl, text: `${inf.req > 0 ? inf.req : ""}${flag}`, name: it.name };
		gear[b].get(kind).push(ent);
		if (e.wide) toWide("Gear", ent);
		stats.gear++;
	} else {
		const ent = { id, q: it.quality, key: inf.req, text: `${inf.req > 0 ? inf.req : ""}${flag}`, name: it.name };
		others.push(ent);
		if (e.forever) foreverOthers.push(ent);
		if (e.wide) toWide("Other Items", ent);
		stats.other++;
	}
}
// ---------------------------------------------------------------- what Forever added to the zones
// Owner, 2026-12-20: "i dont see malignant root anywhere". ATT's zone files hold what Forever added outdoors: rares'
// new drops, quest rewards, trades (Malignant Root: Rotheap Innards to Rethiel the Greenwarden). Listed by the tab's
// rule (rare and epic, recipes from uncommon up), stamped as added in Forever or with Forever's ids, one list per zone
// under its continent, its recipes in a list of their own ("Wetlands Recipes"). An item already on the tab keeps its tip
// and gains the zone's line.
const uiMap = C.csv(build, "UiMap");
const jMapName = C.col(uiMap.head, "Name_lang"), jMapId = C.col(uiMap.head, "ID");
const mapName = new Map(uiMap.rows.map((r) => [+r[jMapId], r[jMapName]]));
const { zones: attZones, names: attNames } = S.readAttZones(path.join(SRC, "att"));
const titleCase = (s) => s.replace(/^\d+ - /, "").replace(/(^|[\s-])([a-z])/g, (m, a, b) => a + b.toUpperCase());
const zoneLists = new Map(); // continent name -> Map(zone name -> { gear: [entry], recipes: [entry] })
const zoneStats = { items: 0, onTab: 0, notInGame: 0 };
const zoneSeen = new Set(); // zone name + item
function zoneLine(it, zone) {
	const at = it.coord ? ` At ${it.coord[0]}, ${it.coord[1]} in ${zone}${it.coord[2] > 1 ? `, one of ${it.coord[2]} spots` : ""}.` : "";
	if (it.desc) return it.desc.replace(/\s*\n+\s*/g, " ").trim() + at;
	const name = (k) => attNames.get(k) || "";
	if (it.quest) return name("q:" + it.quest) ? `Reward from the quest "${name("q:" + it.quest)}" in ${zone}.` : `A quest reward in ${zone}.`;
	if (it.object) return (name("o:" + it.object) ? `Found in ${name("o:" + it.object)}.` : `Found in ${zone}.`) + at;
	const pay = it.costItem && items.get(it.costItem) && items.get(it.costItem).name;
	if (it.provider) return (name("n:" + it.provider) ? `Traded by ${name("n:" + it.provider)}${pay ? ` for ${pay}` : ""}.` : `A trade in ${zone}.`) + at;
	if (it.vendor || (it.npc && it.cost)) return (name("n:" + it.npc) ? `Sold by ${name("n:" + it.npc)}.` : `Sold in ${zone}.`) + at;
	if (it.npc) return (name("n:" + it.npc) ? `Dropped by ${name("n:" + it.npc)}${it.rare ? ", a rare" : ""}.` : `Dropped in ${zone}.`) + at;
	if (it.zoneDrop) return `Drops from creatures in ${zone}.`;
	return `In ${zone}: on AllTheThings' list of what Forever added there.`;
}
for (const z of attZones) {
	const zone = mapName.get(z.map) || titleCase(z.file);
	const cont = z.continent ? mapName.get(z.continent) || "Elsewhere" : "Elsewhere";
	for (const it of z.items) {
		if (!(it.added || it.id >= 250000)) continue;
		const row = items.get(it.id);
		if (!row) { zoneStats.notInGame++; continue; }
		if (!(row.quality >= 3 || (row.quality === 2 && row.cls === 9))) continue;
		if (zoneSeen.has(zone + ":" + it.id)) continue;
		zoneSeen.add(zone + ":" + it.id);
		if (!row.name) throw new Error("no name for item " + it.id);
		const line = zoneLine(it, zone);
		if (tips.has(it.id)) {
			if (!tips.get(it.id).split("\n").includes(line)) tips.set(it.id, tips.get(it.id) + "\n" + line);
			if (listed.has(it.id)) zoneStats.onTab++;
		} else {
			tips.set(it.id, line + "\nAdded in Forever.");
			names.set(it.id, String(row.quality) + row.name);
		}
		const inf = info(it.id);
		const side = faction(inf.race);
		const isRecipe = row.cls === 9;
		const ent = { id: it.id, q: row.quality, key: isRecipe ? inf.skill : inf.req, text: `${isRecipe ? (inf.skill > 0 ? "Skill " + inf.skill : "") : inf.req > 0 ? inf.req : ""}${side ? ":" + side : ""}`, name: row.name };
		if (!zoneLists.has(cont)) zoneLists.set(cont, new Map());
		const zl = zoneLists.get(cont);
		if (!zl.has(zone)) zl.set(zone, { gear: [], recipes: [] });
		zl.get(zone)[isRecipe ? "recipes" : "gear"].push(ent);
		zoneStats.items++;
	}
}

// ---------------------------------------------------------------- what Forever added to dungeons and elsewhere
// Owner, 2026-12-20, "Do it all", after a sweep found Blackmaw Hold's quest rings, the Undermine Trader's relics and
// the library books on no list (0.61.0). ATT's other folders (sources.js readAttForever): the dungeons' quest rewards and
// what no boss list has, under "Added To Dungeons", one list per dungeon; the expansion features, holidays, PvP, secrets
// and character files under "Added Elsewhere", one list per file. The item carries Forever's ids (200000 and up) or an
// ADDED stamp of its own: a battleground or vendor Forever brought back stamps the classic items under it. Gear and mounts
// rare and up, recipes uncommon and up, none another tab lists (Tier 0.5's spec pieces are on Sets).
const { items: attOther, names: otherNames } = S.readAttForever(path.join(SRC, "att"));
const onOtherTabs = new Set();
for (const f of ["Data.lua", "TabCrafting.lua", "TabFactions.lua", "TabPvP.lua", "TabSets.lua"]) {
	const before = onOtherTabs.size;
	for (const m of fs.readFileSync(path.join(FEATURE, f), "utf8").matchAll(/^\s*\[(\d+)\]\s*=\s*"\d/gm)) onOtherTabs.add(+m[1]);
	if (onOtherTabs.size - before < 50 && f !== "TabCrafting.lua") throw new Error(f + "'s item names not understood");
}
const CLASS_NAME = { WARRIOR: "Warrior", PALADIN: "Paladin", HUNTER: "Hunter", ROGUE: "Rogue", PRIEST: "Priest", SHAMAN: "Shaman", MAGE: "Mage", WARLOCK: "Warlock", DRUID: "Druid" };
// A file's name as a list's: "feast of the winter veil" -> "Feast of the Winter Veil".
const fileTitle = (f) => titleCase(f).replace(/(?<=.) (Of|The|And|In|For)(?= )/g, (m) => m.toLowerCase());
function otherLine(it, where) {
	const name = (k) => otherNames.get(k) || "";
	const tradeFor = it.costItem && items.get(it.costItem) && items.get(it.costItem).name;
	let line;
	if (it.desc) line = it.desc.replace(/\s*\n+\s*/g, " ").trim();
	else if (it.quest) {
		const qa = name("q:" + it.quest), qh = it.questH ? name("q:" + it.questH) : "";
		const pair = qa && qh && qh !== qa;
		const title = pair ? `"${qa}" (Alliance) or "${qh}" (Horde)` : qa ? `"${qa}"` : qh ? `"${qh}"` : "";
		line = title ? `Reward from the quest${pair ? "s" : ""} ${title}${it.inst ? ` in ${where}` : ""}.` : `A quest reward${it.inst ? ` in ${where}` : ""}.`;
	}
	else if (it.provider) line = name("n:" + it.provider) ? `Traded by ${name("n:" + it.provider)}${tradeFor ? ` for ${tradeFor}` : ""}.` : `A trade in ${where}.`;
	else if (it.vendor || (it.npc && it.cost)) line = name("n:" + it.npc) ? `Sold by ${name("n:" + it.npc)}${tradeFor ? ` for ${tradeFor}` : ""}.` : `Sold in ${where}.`;
	else if (it.object) line = name("o:" + it.object) ? `Found in ${name("o:" + it.object)}.` : `Found in ${where}.`;
	else if (it.npc) line = name("n:" + it.npc) ? `Dropped by ${name("n:" + it.npc)}${it.rare ? ", a rare" : ""}${it.inst ? ` in ${where}` : ""}.` : `Dropped in ${where}.`;
	else line = `In ${where}: on AllTheThings' list of what Forever added there.`;
	const cls = (it.classes || []).map((c) => CLASS_NAME[c]).filter(Boolean);
	return cls.length ? `${line} ${cls.join(", ")} only.` : line;
}
const otherLists = { dungeons: new Map(), elsewhere: new Map() }; // list name -> { gear: [entry], recipes: [entry] }
const otherStats = { items: 0, onTab: 0, onOtherTab: 0, classic: 0 };
const otherSeen = new Set();
for (const it of attOther) {
	if (it.head === "TIER_ZERO_POINT_FIVE_SETS") continue;
	if (!(it.own || it.id >= 200000)) { if (it.added) otherStats.classic++; continue; }
	const row = items.get(it.id);
	if (!row || !row.name) continue;
	const mount = row.cls === 15 && row.sub === 5;
	if (!(((row.cls === 2 || row.cls === 4 || mount) && row.quality >= 3) || (row.cls === 9 && row.quality >= 2))) continue;
	if (onOtherTabs.has(it.id)) { otherStats.onOtherTab++; continue; }
	const dungeon = it.folder === "dungeons & raids" && it.inst > 0;
	const where = dungeon ? otherNames.get("instanceroot:" + it.inst) || titleCase(it.file) : fileTitle(it.file);
	const key = (dungeon ? "d:" : "e:") + where + ":" + it.id;
	if (otherSeen.has(key)) continue;
	otherSeen.add(key);
	const line = otherLine(it, where);
	if (tips.has(it.id)) {
		if (!tips.get(it.id).split("\n").includes(line)) tips.set(it.id, tips.get(it.id) + "\n" + line);
		if (listed.has(it.id)) otherStats.onTab++;
	} else {
		tips.set(it.id, line + "\nAdded in Forever.");
		names.set(it.id, String(row.quality) + row.name);
	}
	const inf = info(it.id);
	const side = it.side || faction(inf.race);
	const isRecipe = row.cls === 9;
	const ent = { id: it.id, q: row.quality, key: isRecipe ? inf.skill : inf.req, text: `${isRecipe ? (inf.skill > 0 ? "Skill " + inf.skill : "") : inf.req > 0 ? inf.req : ""}${side ? ":" + side : ""}`, name: row.name };
	const lists = otherLists[dungeon ? "dungeons" : "elsewhere"];
	if (!lists.has(where)) lists.set(where, { gear: [], recipes: [] });
	lists.get(where)[isRecipe ? "recipes" : "gear"].push(ent);
	otherStats.items++;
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
	groups.push({ name: "Recipes", right: String(recipeLists.reduce((s, l) => s + l.n, 0)), tip: "Recipes any creature can drop, uncommon and better, by profession. The column is the skill each needs.", lists: recipeLists });
}
if (others.length) groups.push({ name: "Cards And Other", right: String(others.length), tip: "Other rare world drops, such as Darkmoon Faire cards.", lists: [{ name: "Cards And Other", items: str(others), n: others.length }] });
const fl = [...foreverRecipes.keys()].sort().map((p) => ({ name: p + " Recipes", items: str(foreverRecipes.get(p)), n: foreverRecipes.get(p).length }));
if (foreverOthers.length) fl.push({ name: "Other Items", items: str(foreverOthers), n: foreverOthers.length });
// The zones' lists: Eastern Kingdoms, then Kalimdor, then the rest, each continent's zones by name.
const CONTINENTS = ["Eastern Kingdoms", "Kalimdor"];
const contRank = (c) => (CONTINENTS.includes(c) ? CONTINENTS.indexOf(c) : CONTINENTS.length);
const zl = [];
for (const cont of [...zoneLists.keys()].sort((a, b) => contRank(a) - contRank(b) || a.localeCompare(b))) {
	zl.push({ head: cont });
	const zs = zoneLists.get(cont);
	for (const zone of [...zs.keys()].sort()) {
		const { gear: zg, recipes: zr } = zs.get(zone);
		if (zg.length) zl.push({ name: zone, items: str(zg), n: zg.length });
		if (zr.length) zl.push({ name: zone + " Recipes", items: str(zr), n: zr.length });
	}
}
// Dungeons' and the other files' lists, by name, each with its recipes after it.
const otherGroup = (lists) => {
	const out = [];
	for (const name of [...lists.keys()].sort()) {
		const { gear: g, recipes: r } = lists.get(name);
		if (g.length) out.push({ name, items: str(g), n: g.length });
		if (r.length) out.push({ name: name + " Recipes", items: str(r), n: r.length });
	}
	return out;
};
const dl = otherGroup(otherLists.dungeons), el = otherGroup(otherLists.elsewhere);
const otherTotal = (prefix) => new Set([...otherSeen].filter((k) => k.startsWith(prefix)).map((k) => k.slice(k.lastIndexOf(":") + 1))).size;
const zoneTotal = new Set([...zoneSeen].map((k) => k.slice(k.lastIndexOf(":") + 1))).size;
const wl = [...wideLists.keys()].sort((a, b) => (a === "Other Items") - (b === "Other Items") || a.localeCompare(b)).map((k) => ({ name: k, items: str(wideLists.get(k)), n: wideLists.get(k).length }));
if (fl.length || zl.length || dl.length || el.length || wl.length) groups.push({ head: "Forever" });
if (fl.length) groups.push({ name: "Added In Forever", right: String(fl.reduce((s, l) => s + l.n, 0)), tip: "World drops Forever added, from AllTheThings' list of what the build added.", lists: fl });
if (zl.length) groups.push({ name: "Added To Zones", right: String(zoneTotal), tip: "What Forever added to each zone: rares' new drops, quest rewards and trades, from AllTheThings' zone lists. Rare and epic items and recipes only. Hover one for where it comes from.", lists: zl });
if (dl.length) groups.push({ name: "Added To Dungeons", right: String(otherTotal("d:")), tip: "What Forever added to each dungeon that no boss list has: quest rewards above all, from AllTheThings' dungeon lists. Rare and epic items and recipes only. The bosses' drops are on the Dungeons tab. Hover one for where it comes from.", lists: dl });
if (el.length) groups.push({ name: "Added Elsewhere", right: String(otherTotal("e:")), tip: "What Forever added outside the zones and dungeons: the Undermine Trader, library books, holidays, battlegrounds and more, from AllTheThings' lists. Rare and epic items and recipes only, none another tab lists. Hover one for where it comes from.", lists: el });
if (wl.length) groups.push({ name: "Seen In Several Dungeons", right: String(wl.reduce((s, l) => s + l.n, 0)), tip: "Items Forever added that players saw drop in 3 or more dungeons, and that AllTheThings puts on no boss: world drops, not boss drops. Hover one for the count.", lists: wl });
if (!groups.some((g) => g.lists && g.name.startsWith("Level"))) throw new Error("no gear band");

// ---------------------------------------------------------------- the file
const mit = fs.readFileSync(path.join(SRC, "att", "_repo-root-LICENSE"), "utf8").replace(/\r/g, "").trim().split("\n");
const L = [];
L.push(`-- Loot Browser's World Drops tab: GENERATED by tools/lootbrowser-data/gen-world.js ${build} - do not edit by hand.`);
L.push(fdb.line);
L.push("-- Data from ForeverDB.net (https://foreverdb.net): the Forever items its players saw drop in 3 or more dungeons (GPL-3.0 with an attribution term, NOTICE.txt).");
L.push(`-- Which dungeons they dropped in, too: ${dt.credit} (data of ${dt.built}), CC BY-SA 4.0`);
L.push("--   (https://creativecommons.org/licenses/by-sa/4.0/), its imports' notices in NOTICE.txt; shared here under GPL-3.0.");
L.push("-- World drop pools, creature levels and classic items: cmangos classic-db Full_DB/ClassicDB_1_12_1_z2815 (vanilla 1.12 world db), GPL-3.0, credited to the cmangos project.");
L.push("-- Item names, quality, kinds and levels: Forever's ItemSparse and Item tables (wago.tools).");
L.push("-- The world drop list and what Forever added: AllTheThings' Forever database (MIT License):");
for (const l of mit) L.push(l ? "--   " + l : "--");
L.push("--");
L.push("-- Shape: Catalog.lua's contract. Each group is a level band of rare and epic gear (then recipes from uncommon up, cards,");
L.push("-- what Forever added, what it added to each zone (AllTheThings' zone files), and what players saw in several dungeons);");
L.push("-- each list a kind of item. An item is \"id:col[:a|h]\": the column is the level you must be (a recipe: its skill).");
L.push("-- tips[id] holds the creature levels that drop it (\"about\" for the recipe pools' rough levels) and \"Added in Forever.\"");
L.push("-- where it applies, how many dungeons players saw it in, and for a zone's item what gives it there (a rare, a quest,");
L.push("-- a trade: AllTheThings' text). Uncommon items are left out, recipes excepted.");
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
L.push('\tnote = "Rare and epic items, and recipes, any creature can drop, and what Forever added to the zones, dungeons and elsewhere. Hover one for where it comes from.",');
L.push("\tcredits = {");
L.push('\t\t"World drop pools and creature levels: CMaNGOS classic-db (GPL-3.0).",');
L.push('\t\t"World drop list, the items Forever added and what it added to each zone: AllTheThings (MIT License).",');
L.push('\t\t"Data from ForeverDB.net (https://foreverdb.net): the Forever items its players saw drop in several dungeons.",');
L.push('\t\t"The same from Forever Drop Tables contributors (https://github.com/valcheffnet/DropTables), CC BY-SA 4.0.",');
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
console.log(`${goneLeft} left out: nobody has seen them in Forever`);
console.log(`${listed.size} items: ${stats.gear} gear in ${groups.filter((g) => g.name && g.name.startsWith("Level")).length} bands, ${stats.recipes} recipes, ${stats.other} other; ${stats.pool} from classic-db's pools, ${stats.attOnly} only on ATT's list; ${stats.forever} added in Forever; ${stats.wide} seen in 3+ instances by ForeverDB (${stats.wideOnly} on no other list)`);
console.log(`pools: ${pools.size} blue and purple (${green} uncommon or lower left out), ${range.size} items; ${creaturesUsing} creatures use them; ${poolsOutsideNames} pools have creatures more than 3 levels outside the name's range`);
console.log(`recipe and book pools: ${rough.size}, ${roughRange.size} items; ATT's list: ${att.size} items; Forever ids 250000+ with no ATT stamp: ${unstamped}; drops all over Azeroth: ${allOver.size}`);
console.log(`zones: ${attZones.length} files, ${zoneTotal} items Forever added (${zoneStats.items} zone rows, ${zoneStats.onTab} already on the tab), ${zoneStats.notInGame} not in Forever's Item table`);
console.log(`dungeons and elsewhere: ${otherTotal("d:")} items in ${dl.length} dungeon lists, ${otherTotal("e:")} in ${el.length} other lists; skipped ${otherStats.onOtherTab} another tab lists, ${otherStats.classic} classic items under a Forever stamp`);
console.log(`gear with no level (put in Level 1-9): ${stats.noLevel.join(", ") || "none"}`);
