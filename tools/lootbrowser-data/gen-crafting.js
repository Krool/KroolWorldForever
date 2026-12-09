// Builds KroolWorldForever/Features/LootBrowser/TabCrafting.lua: Loot Browser's Crafting tab, what each
// profession makes, by category, with the skill it is learned at and how.
//
//   node tools/lootbrowser-data/gen-crafting.js <build>          e.g. 1.60.1.71309
//   node tools/lootbrowser-data/gen-crafting.js <build> --hist    also prints what the categories hold
//
// Sources (credited in the file this writes and in README.md's License section):
// - Which recipes exist, what each makes, its yellow skill, its learn skill and reagents: Reagent Uses'
//   Data.lua (Forever's own SkillLineAbility, SpellEffect, SpellReagents... tables for the same build,
//   see tools/reagents-data/gen-data.js). That is the authority; it is checked against the build here.
// - Specializations (which recipe needs which): Skill-Up Odds' Trainers.lua (the same build).
// - What kind of thing an item is (class, subclass, slot) and its name and quality: Forever's Item and
//   ItemSparse tables (tools/killvalue-data/cache), through common.js.
// - How a recipe is learned (the recipe item, what Forever changed, where it drops, which quests and
//   reputation, the trainer's fee) and which recipes are new in Forever: ForeverDB.net's Recipes.lua
//   (GPL-3.0 with an attribution term). Who sells a recipe item: cmangos classic-db (GPL-3.0).
// - Items and recipes Forever added: AllTheThings' Forever database (MIT): crafted items/01 - Forever
//   Release.lua and the profession files' ADDED_1_60_1 recipes.
//
// The downloads in tools/lootbrowser-data/cache/ are untrusted text: parsed here, never run. Nothing is
// downloaded: a missing file throws.
"use strict";
const fs = require("fs");
const path = require("path");
const C = require("./common");
const { parse } = require("./luatext");

const build = process.argv[2];
C.checkBuild(build, "gen-crafting.js");
const HIST = process.argv.includes("--hist");
const { REPO, SRC, FEATURE } = C.paths(build);
const OUT = path.join(FEATURE, "TabCrafting.lua");
const read = (...p) => fs.readFileSync(path.join(...p), "utf8");
const num = (v) => Number(v) || 0;

// ---------------------------------------------------------------- Reagent Uses' Data.lua (Forever's tables)
const ruText = read(REPO, "KroolWorldForever", "Features", "ReagentUses", "Data.lua");
if ((ruText.match(/build = "([\d.]+)"/) || [])[1] !== build) throw new Error(`Reagent Uses' Data.lua is not for ${build}: regenerate it first`);
function section(text, start, end) {
  const a = text.indexOf(start);
  if (a < 0) throw new Error("section not found: " + start);
  const b = end ? text.indexOf(end, a + start.length) : text.length;
  if (b < 0) throw new Error("section end not found: " + end);
  return text.slice(a + start.length, b);
}
const lineNames = new Map(); // profession skill line -> name
for (const m of section(ruText, "\tlines = {", "\trecipes = {").matchAll(/^\t\t\[(\d+)\] = \{ "([^"]+)", \d+ \},$/gm)) lineNames.set(+m[1], m[2]);
const recipes = new Map(); // spell -> { line, yellow, grey, result, src, learn, name }
for (const l of section(ruText, "\trecipes = {", "\tuses = {").split("\n")) {
  if (!l.trim() || /^\t\},?$/.test(l)) continue;
  const m = l.match(/^\t\t\[(\d+)\] = \{ (\d+), (\d+), (\d+), (\d+), "([A-Z]*)", (\d+) \},(?: -- (.*))?$/);
  if (!m) throw new Error("Reagent Uses recipe line not understood: " + l.slice(0, 100));
  recipes.set(+m[1], { spell: +m[1], line: +m[2], yellow: +m[3], grey: +m[4], result: +m[5], src: m[6], learn: +m[7], name: m[8] || "" });
}
const reagentsOf = new Map(); // spell -> [[item, count]]
for (const l of section(ruText, "\tuses = {", "\tteaches = {").split("\n")) {
  const m = l.match(/^\t\t\[(\d+)\] = \{ ([\d, ]+) \},$/);
  if (!m) continue;
  const nums = m[2].split(", ").map(Number);
  for (let i = 0; i < nums.length; i += 2) {
    if (!reagentsOf.has(nums[i])) reagentsOf.set(nums[i], []);
    reagentsOf.get(nums[i]).push([+m[1], nums[i + 1]]);
  }
}
const recipeItemOf = new Map(); // recipe -> a recipe item that teaches it (the one-to-one ones)
for (const m of section(ruText, "\tteaches = {", "\n}").matchAll(/^\t\t\[(\d+)\] = (\d+),$/gm)) {
  if (!recipeItemOf.has(+m[2])) recipeItemOf.set(+m[2], []);
  recipeItemOf.get(+m[2]).push(+m[1]);
}
if (recipes.size < 1000 || !reagentsOf.size || lineNames.size < 8) throw new Error("Reagent Uses' Data.lua has a shape this generator does not know");

// ---------------------------------------------------------------- Skill-Up's Trainers.lua: specializations
const trText = read(REPO, "KroolWorldForever", "Features", "SkillUp", "Trainers.lua");
if ((trText.match(/build = "([\d.]+)"/) || [])[1] !== build) throw new Error(`Skill-Up's Trainers.lua is not for ${build}: regenerate it first`);
const specOf = new Map(); // recipe -> spec spell
for (const m of section(trText, "\ttaught = {", "\tspecs = {").matchAll(/^\t\t\[(\d+)\] = \{[^}]*\bspec = (\d+) \},/gm)) specOf.set(+m[1], +m[2]);
const specs = new Map(); // spec spell -> { name, who, line }
for (const m of section(trText, "\tspecs = {", "\tcosts = {").matchAll(/^\t\t\[(\d+)\] = \{ "([^"]+)", who = "([^"]+)", line = (\d+),/gm)) specs.set(+m[1], { name: m[2], who: m[3], line: +m[4] });
if (!specs.size || !specOf.size) throw new Error("Trainers.lua has no specializations in the shape this generator knows");
for (const sp of new Set(specOf.values())) if (!specs.has(sp)) throw new Error("a recipe names an unknown specialization " + sp);
// The weaponsmith masters are not in Skill-Up's list (a quest teaches them, no trainer sells them), but
// Forever's recipe items ask for them (ItemSparse RequiredAbility): Blacksmithing's 17039-17041.
{
  const sn = C.csv(build, "SpellName", path.join(REPO, "tools", "reagents-data", "cache", build, "SpellName.csv"));
  const iI = C.col(sn.head, "ID"), iN = C.col(sn.head, "Name_lang");
  for (const r of sn.rows) {
    if (![17039, 17040, 17041].includes(+r[iI])) continue;
    specs.set(+r[iI], { name: r[iN], who: r[iN], line: 164 });
  }
  if (specs.size < 10) throw new Error("the Master Swordsmith, Hammersmith and Axesmith spells are not in SpellName.csv");
}

// ---------------------------------------------------------------- Forever's items
const items = C.loadItems(build);
const jAbility = C.col(items.sparseHead, "RequiredAbility");
const itemTab = C.csv(build, "Item");
const jInv = C.col(itemTab.head, "InventoryType"), jId = C.col(itemTab.head, "ID");
for (const r of itemTab.rows) {
  const e = items.get(+r[jId]);
  if (e) e.inv = +r[jInv];
}
const { load } = require("../killvalue-data/classicdb");
const db = load();
C.fillFromClassic(items, db.columns, db.rows);

// ---------------------------------------------------------------- ForeverDB.net's Recipes.lua
const fdbFile = path.join(SRC, "foreverdb", "ForeverDB", "Data", "Recipes.lua");
const fdbLines = read(fdbFile).split(/\r?\n/);
const fdbHead = fdbLines[0];
if (!fdbHead.startsWith("-- Data: ForeverDB.net (https://foreverdb.net)")) throw new Error("Recipes.lua's first line is not ForeverDB's credit line any more");
const fdbBuild = (fdbHead.match(/build (\d+(?:\.\d+)+)/) || [])[1];
if (fdbBuild !== build) console.warn(`ForeverDB's Recipes.lua is for build ${fdbBuild}, not ${build}`);
const fdbRecipesLine = fdbLines.find((l) => l.startsWith("ns.recipes = "));
const fdbInfoLine = fdbLines.find((l) => l.startsWith("ns.recipeInfo = "));
if (!fdbRecipesLine || !fdbInfoLine) throw new Error("Recipes.lua lacks ns.recipes or ns.recipeInfo");
const plain = (v) => (v && typeof v === "object" && v.map ? (v.arr.length || !Object.keys(v.map).length ? v.arr.map(plain) : Object.fromEntries(Object.entries(v.map).map(([k, x]) => [k, plain(x)]))) : v);
const fdb = new Map(); // spell -> { skill, newF, learned, ...info }
{
  const tb = parse(fdbRecipesLine.replace(/^ns\.recipes = /, ""))[0];
  const info = parse(fdbInfoLine.replace(/^ns\.recipeInfo = /, ""))[0].map;
  for (const [prof, list] of Object.entries(tb.map)) {
    for (const row of list.arr) {
      const a = row.arr;
      if (a.length < 13 || typeof a[0] !== "number") throw new Error("ForeverDB recipe row not understood in " + prof);
      const inf = info["[" + a[0] + "]"];
      const o = { prof, skill: num(a[2]), yellow: num(a[3]), result: num(a[6]), learned: String(a[9] || ""), newF: num(a[11]) === 1 };
      if (inf) for (const [k, v] of Object.entries(inf.map)) o[k] = plain(v);
      if (!fdb.has(a[0])) fdb.set(a[0], o);
    }
  }
}

// ---------------------------------------------------------------- AllTheThings: what Forever added
const attNewItems = new Set();
for (const m of read(SRC, "att", "crafted items", "01 - Forever Release.lua").matchAll(/\bi\((\d+)\)/g)) attNewItems.add(+m[1]);
const attNewRecipes = new Set();
const profDir = path.join(SRC, "att", "professions");
for (const f of fs.readdirSync(profDir)) {
  for (const m of read(profDir, f).matchAll(/\br\((\d+),\s*\{\s*timeline\s*=\s*\{\s*TIMELINE\.ADDED_1_60_1\s*\}/g)) attNewRecipes.add(+m[1]);
}
if (attNewItems.size < 100 || attNewRecipes.size < 20) throw new Error(`ATT's Forever lists look wrong (${attNewItems.size} items, ${attNewRecipes.size} recipes)`);

// ---------------------------------------------------------------- classic-db: who sells a recipe item, what spells exist
const spellsInClassic = new Set();
{
  const c = db.columns("spell_template");
  for (const r of db.rows("spell_template")) spellsInClassic.add(+r[c.id]);
}
const npcName = new Map(), vendorTemplate = new Map();
{
  const c = db.columns("creature_template");
  for (const r of db.rows("creature_template")) {
    npcName.set(+r[c.entry], r[c.name]);
    if (+r[c.vendortemplateid]) vendorTemplate.set(+r[c.entry], +r[c.vendortemplateid]);
  }
}
const sellers = new Map(); // item -> Set(npc names)
{
  const direct = db.columns("npc_vendor"), tmpl = db.columns("npc_vendor_template");
  const byTemplate = new Map();
  for (const r of db.rows("npc_vendor_template")) {
    if (!byTemplate.has(+r[tmpl.entry])) byTemplate.set(+r[tmpl.entry], []);
    byTemplate.get(+r[tmpl.entry]).push(+r[tmpl.item]);
  }
  const add = (item, npc) => {
    if (!sellers.has(item)) sellers.set(item, new Set());
    sellers.get(item).add(npcName.get(npc) || "#" + npc);
  };
  for (const r of db.rows("npc_vendor")) add(+r[direct.item], +r[direct.entry]);
  for (const [npc, t] of vendorTemplate) for (const item of byTemplate.get(t) || []) add(item, npc);
}
const recipeItemReq = new Map(); // item -> { faction, rank } from classic's item_template
{
  const c = db.columns("item_template");
  for (const r of db.rows("item_template")) {
    if (+r[c.requiredreputationfaction]) recipeItemReq.set(+r[c.entry], { faction: +r[c.requiredreputationfaction], rank: +r[c.requiredreputationrank] });
  }
}
// Vanilla faction ids for the reputations recipes ask: checked against the ids ForeverDB's rp field holds.
const FACTIONS = {
  21: "Booty Bay", 47: "Ironforge", 54: "Gnomeregan Exiles", 59: "Thorium Brotherhood", 68: "Undercity", 69: "Darnassus",
  72: "Stormwind", 76: "Orgrimmar", 81: "Thunder Bluff", 270: "Zandalar Tribe", 369: "Gadgetzan", 529: "Argent Dawn",
  530: "Darkspear Trolls", 576: "Timbermaw Hold", 609: "Cenarion Circle", 749: "Hydraxian Waterlords", 910: "Brood of Nozdormu",
  470: "Ratchet", 577: "Everlook", 87: "Bloodsail Buccaneers",
};
const RANKS = ["Hated", "Hostile", "Unfriendly", "Neutral", "Friendly", "Honored", "Revered", "Exalted"];

// ---------------------------------------------------------------- the professions and their categories
// Left pane order. Poisons and Mining are small: Mining is smelting (bars and stones), Poisons the rogue's.
const PROFS = [
  { line: 171, name: "Alchemy" },
  { line: 164, name: "Blacksmithing" },
  { line: 202, name: "Engineering" },
  { line: 165, name: "Leatherworking" },
  { line: 197, name: "Tailoring" },
  { line: 333, name: "Enchanting" },
  { head: "Secondary And Gathering" },
  { line: 185, name: "Cooking" },
  { line: 129, name: "First Aid" },
  { line: 40, name: "Poisons" },
  { line: 186, name: "Mining" },
];
for (const p of PROFS) if (p.line && !lineNames.has(p.line)) throw new Error("Reagent Uses lacks profession line " + p.line);

const SLOT = { 1: "Head", 3: "Shoulders", 5: "Chest", 20: "Chest", 10: "Hands", 6: "Waist", 7: "Legs", 8: "Feet", 9: "Wrists" };
const SLOT_ORDER = ["Head", "Shoulders", "Chest", "Wrists", "Hands", "Waist", "Legs", "Feet"];
const ARMOR = { 1: "Cloth", 2: "Leather", 3: "Mail", 4: "Plate" };
const WEAPON = {
  0: "Axes", 1: "Axes", 4: "Maces", 5: "Maces", 7: "Swords", 8: "Swords", 15: "Daggers", 10: "Staves", 6: "Polearms", 13: "Fist Weapons",
  2: "Bows, Guns And Crossbows", 3: "Bows, Guns And Crossbows", 18: "Bows, Guns And Crossbows", 16: "Thrown Weapons", 19: "Wands", 20: "Fishing Poles",
};
// A category: { sec: header it sits under, name, order }. Sections in display order.
const SECTIONS = ["Armor", "Weapons", "Consumables", "Bags And Ammunition", "Tools And Devices", "Materials And Reagents", "Other"];
const CONSUME = { 1: "Potions", 2: "Elixirs And Flasks", 3: "Elixirs And Flasks", 4: "Scrolls", 5: "Food And Drink", 6: "Item Enhancements", 7: "Bandages" };

function categorize(profName, id) {
  const e = items.get(id);
  if (!e) throw new Error("item " + id + " is not in Forever's Item table");
  const { cls, sub, inv } = e;
  if (cls === 4) {
    if (inv === 16) return { sec: "Armor", name: "Cloaks" };
    if (inv === 14 || sub === 6) return { sec: "Armor", name: "Shields" };
    if (inv === 4) return { sec: "Armor", name: "Shirts" };
    if (ARMOR[sub] && SLOT[inv]) return { sec: "Armor", name: ARMOR[sub] + " " + SLOT[inv], armor: ARMOR[sub], slot: SLOT[inv] };
    if (inv === 12) return { sec: "Armor", name: "Trinkets" };
    if (inv === 23) return { sec: "Armor", name: "Off-Hand Items" };
    if (inv === 28) return { sec: "Armor", name: "Librams, Idols And Totems" };
    return { sec: "Armor", name: "Other Armor" };
  }
  if (cls === 2) return { sec: "Weapons", name: WEAPON[sub] || "Other Weapons" };
  if (cls === 1 || cls === 11) return { sec: "Bags And Ammunition", name: "Bags And Pouches" };
  if (cls === 6) return { sec: "Bags And Ammunition", name: "Ammunition" };
  if (cls === 0) {
    if (profName === "Poisons") return { sec: "Consumables", name: "Poisons" };
    if (CONSUME[sub]) return { sec: "Consumables", name: CONSUME[sub] };
    return { sec: "Consumables", name: "Other Consumables" };
  }
  if (cls === 7 || cls === 5) return { sec: "Materials And Reagents", name: profName === "Mining" ? "Bars And Stones" : "Materials And Reagents" };
  if (cls === 15) return { sec: "Tools And Devices", name: "Gadgets, Toys And Tools" };
  if (cls === 9) return { sec: "Other", name: "Recipes" };
  return { sec: "Other", name: "Other Items" };
}

// ---------------------------------------------------------------- build the recipe records
const money = (cp) => {
  const g = Math.floor(cp / 10000), s = Math.floor((cp % 10000) / 100), c = cp % 100;
  return [g && g + "g", s && s + "s", c && c + "c"].filter(Boolean).join(" ") || "free";
};
const qdigit = (id) => {
  const e = items.get(id);
  return e && e.quality >= 0 ? e.quality : 1;
};
const iname = (id) => (items.get(id) && items.get(id).name) || "";

const stats = { recipes: 0, noResult: 0, unnamed: 0, unknownLearn: 0, fromFdbLearn: 0, spec: 0, forever: 0, foreverBy: { fdb: 0, attItem: 0, attRecipe: 0, noClassic: 0 }, changed: 0 };
const noResultBy = {}, unknownNames = [];
const byProf = new Map(); // line -> [rec]
for (const rec of recipes.values()) {
  const p = PROFS.find((x) => x.line === rec.line);
  if (!p) continue;
  if (!rec.result) { stats.noResult++; noResultBy[p.name] = (noResultBy[p.name] || 0) + 1; continue; }
  const e = items.get(rec.result);
  if (!e || !e.name) { stats.unnamed++; continue; }
  const f = fdb.get(rec.spell);
  const starter = rec.src.includes("S");
  let learn = rec.learn;
  if (!learn && !starter && f && f.skill > 1 && (!rec.yellow || f.skill <= rec.yellow)) { learn = f.skill; stats.fromFdbLearn++; }
  const known = starter || learn > 0;
  if (!known) { stats.unknownLearn++; unknownNames.push(e.name + " (" + p.name + ", " + (rec.src || "no source") + ")"); }
  rec.learnShown = starter ? 1 : learn;
  rec.known = known;
  rec.sortKey = known ? rec.learnShown : rec.yellow || 1;
  rec.f = f || null;
  // The recipe items that teach it (ForeverDB's, then Reagent Uses').
  rec.rItems = [];
  const lm = f && f.learned.match(/^i(\d+)$/);
  if (lm) rec.rItems.push(+lm[1]);
  for (const i of recipeItemOf.get(rec.spell) || []) if (!rec.rItems.includes(i)) rec.rItems.push(i);
  // A specialization: the trainers' (Skill-Up's), or the ability a recipe item asks for (the Masters').
  rec.spec = specOf.get(rec.spell) || 0;
  for (const i of rec.rItems) {
    const it = items.get(i);
    const ab = it && it.sparse ? num(it.sparse[jAbility]) : 0;
    if (!rec.spec && specs.has(ab)) rec.spec = ab;
  }
  if (rec.spec) stats.spec++;
  rec.isNew = false;
  const why = [];
  if (f && f.newF) why.push("fdb");
  if (attNewItems.has(rec.result)) why.push("attItem");
  if (attNewRecipes.has(rec.spell)) why.push("attRecipe");
  if (!spellsInClassic.has(rec.spell)) why.push("noClassic");
  if (why.length) {
    rec.isNew = true;
    stats.forever++;
    for (const w of why) stats.foreverBy[w]++;
  }
  rec.cat = categorize(p.name, rec.result);
  if (!byProf.has(rec.line)) byProf.set(rec.line, []);
  byProf.get(rec.line).push(rec);
  stats.recipes++;
}

// ---------------------------------------------------------------- tooltips
const unmappedFactions = new Set();
function recipeLines(rec, withProf) {
  const L = [];
  const pname = lineNames.get(rec.line);
  const f = rec.f;
  // The skill is the column; the tip repeats it only where the column cannot say it.
  if (withProf) L.push(pname + (rec.known ? ", skill " + rec.learnShown : "") + ":");
  if (!rec.known) L.push("The skill it is learned at is not recorded.");
  if (rec.spec) L.push("Needs the " + specs.get(rec.spec).name + " specialization.");
  if (rec.isNew) L.push("Added in Forever.");
  else if (f && f.c) L.push("Forever changed this recipe: " + f.c.replace(/,/g, ", ") + ".");
  // How it is learned.
  const rItems = rec.rItems;
  const src = rec.src;
  if (src.includes("T")) {
    const fee = f && f.tc ? ` (${money(f.tc)})` : "";
    L.push((rec.spec ? "Taught by " + specs.get(rec.spec).who + " trainers" : "Taught by trainers") + fee);
  }
  if (src.includes("S")) L.push("Known from the start.");
  for (const i of rItems.slice(0, 2)) {
    const nm = iname(i);
    const sold = [...(sellers.get(i) || [])].sort();
    // "Recipe: Caustic Smog Potion" makes the potion: say only the kind of recipe item it is.
    const kind = nm.match(/^([A-Za-z]+): (.*)$/);
    L.push(!nm ? "Learned from a recipe item not in the client yet" : kind && kind[2] === iname(rec.result) ? "Learned from its " + kind[1] : "Learned from " + nm);
    if (sold.length) L.push("Sold by " + sold.slice(0, 2).join(", ") + (sold.length > 2 ? ` and ${sold.length - 2} more` : ""));
    const req = recipeItemReq.get(i);
    if (req && FACTIONS[req.faction]) L.push(`Needs ${RANKS[req.rank] || "standing"} with ${FACTIONS[req.faction]}`);
  }
  if (f && f.rp && !rItems.some((i) => recipeItemReq.has(i) && FACTIONS[recipeItemReq.get(i).faction])) {
    if (FACTIONS[f.rp]) L.push("Reputation: " + FACTIONS[f.rp]);
    else unmappedFactions.add(f.rp);
  }
  if (f && f.dr) {
    const names = String(f.dr).split(/,\s*/).filter(Boolean).map((n) => n.replace(/\s+[\d.]+%$/, ""));
    const total = Math.max(num(f.dn), names.length);
    L.push("Drops from " + names.slice(0, 2).join(", ") + (total > 2 ? ` and ${total - 2} more` : ""));
  } else if (f && f.dn) L.push(`Drops from ${f.dn} creatures`);
  if (f && f.q) L.push("Quest: " + String(f.q).replace(/,\s*/g, ", "));
  if (f && f.v && !rItems.some((i) => (sellers.get(i) || new Set()).size)) L.push(`Sold by ${f.v} vendor${f.v === 1 ? "" : "s"}`);
  if (src.includes("Q") && !(f && f.q)) L.push("Taught by a quest");
  // Reagents.
  const rg = reagentsOf.get(rec.spell) || [];
  if (rg.length) {
    const parts = rg.map(([i, n]) => `${n} ${iname(i) || "item " + i}`);
    for (let i = 0; i < parts.length; i += 3) L.push((i === 0 ? "Uses " : "") + parts.slice(i, i + 3).join(", "));
  }
  return L;
}

// ---------------------------------------------------------------- assemble the groups
const itemNames = new Map(); // id -> "<q><name>"
const tips = new Map();
const groups = [];
const counts = { items: 0, lists: 0, groups: 0 };
// Lists sit under their section; armor by type then slot, the rest in this order (unlisted names after, A to Z).
const NAME_ORDER = [
  "Cloaks", "Shirts", "Shields", "Trinkets", "Off-Hand Items", "Librams, Idols And Totems", "Other Armor",
  "Swords", "Axes", "Maces", "Daggers", "Fist Weapons", "Polearms", "Staves", "Bows, Guns And Crossbows", "Thrown Weapons", "Wands", "Fishing Poles", "Other Weapons",
  "Potions", "Elixirs And Flasks", "Food And Drink", "Bandages", "Scrolls", "Item Enhancements", "Poisons", "Other Consumables",
];
const catOrderIn = (c) => {
  const si = SECTIONS.indexOf(c.sec);
  if (c.armor) return [si, ["Cloth", "Leather", "Mail", "Plate"].indexOf(c.armor), SLOT_ORDER.indexOf(c.slot)];
  const ni = NAME_ORDER.indexOf(c.name);
  return [si, 9, ni < 0 ? 99 : ni];
};
const cmp = (a, b) => a < b ? -1 : a > b ? 1 : 0;
const itemSeg = (r) => `${r.result}:${r.known ? r.learnShown : "?"}${r.spec ? "*" : ""}`;
const tipFor = new Map(); // item -> [recs]
for (const p of PROFS) {
  if (p.head) { groups.push({ head: p.head }); continue; }
  const recs = (byProf.get(p.line) || []).slice();
  if (!recs.length) throw new Error("no recipes for " + p.name);
  recs.sort((a, b) => a.sortKey - b.sortKey || cmp(iname(a.result), iname(b.result)) || a.spell - b.spell);
  const cats = new Map(); // name -> { cat, recs }
  const specLists = new Map();
  for (const r of recs) {
    const c = cats.get(r.cat.name) || { cat: r.cat, recs: [] };
    cats.set(r.cat.name, c);
    c.recs.push(r);
    if (r.spec) {
      const s = specLists.get(r.spec) || [];
      specLists.set(r.spec, s);
      s.push(r);
    }
    if (!tipFor.has(r.result)) tipFor.set(r.result, []);
    tipFor.get(r.result).push(r);
  }
  const lists = [];
  const ordered = [...cats.values()].sort((a, b) => {
    const x = catOrderIn(a.cat), y = catOrderIn(b.cat);
    return x[0] - y[0] || x[1] - y[1] || x[2] - y[2] || cmp(a.cat.name, b.cat.name);
  });
  let sec = null;
  for (const c of ordered) {
    if (c.cat.sec !== sec) { sec = c.cat.sec; lists.push({ head: sec }); }
    const seen = new Set();
    const segs = c.recs.filter((r) => !seen.has(r.result) && seen.add(r.result)).map(itemSeg);
    lists.push({ name: c.cat.name, items: segs.join(","), n: segs.length, tip: "" });
    counts.lists++;
    counts.items += segs.length;
  }
  if (specLists.size) {
    lists.push({ head: "Specializations" });
    for (const [sp, rs] of [...specLists].sort((a, b) => cmp(specs.get(a[0]).name, specs.get(b[0]).name))) {
      if (specs.get(sp).line !== p.line) throw new Error("specialization " + sp + " sits under another profession");
      const seen = new Set();
      const segs = rs.filter((r) => !seen.has(r.result) && seen.add(r.result)).map(itemSeg);
      lists.push({ name: specs.get(sp).name, items: segs.join(","), n: segs.length, tip: `Recipes that need the ${specs.get(sp).name} specialization. They are also listed under their category, marked *.` });
      counts.lists++;
    }
  }
  const total = new Set(recs.map((r) => r.result)).size;
  const newN = new Set(recs.filter((r) => r.isNew).map((r) => r.result)).size;
  groups.push({
    name: p.name, right: String(total), lists,
    tip: `${total} items. ${newN} added in Forever.` + (p.name === "Mining" ? "\nSmelting only." : p.name === "Enchanting" ? "\nOnly the items it makes: rods, oils and wands. Enchants themselves are not listed." : ""),
  });
  counts.groups++;
}
// tips and names, one per listed item.
const multi = { items: 0 };
for (const [id, recs] of tipFor) {
  const uniq = [];
  const seenSpell = new Set();
  for (const r of recs) if (!seenSpell.has(r.spell) && seenSpell.add(r.spell)) uniq.push(r);
  const withProf = new Set(uniq.map((r) => r.line)).size > 1;
  if (uniq.length > 1) multi.items++;
  const L = [];
  uniq.forEach((r, i) => {
    if (i > 0) L.push("Also made by:");
    L.push(...recipeLines(r, withProf));
  });
  tips.set(id, L.join("\n"));
  itemNames.set(id, qdigit(id) + iname(id));
}

// ---------------------------------------------------------------- write
if (HIST) {
  for (const p of PROFS) {
    if (!p.line) continue;
    const h = new Map();
    for (const r of byProf.get(p.line) || []) {
      const e = items.get(r.result);
      const k = `${r.cat.sec}/${r.cat.name} [cls ${e.cls} sub ${e.sub} inv ${e.inv}]`;
      const o = h.get(k) || { n: 0, ex: [] };
      o.n++;
      if (o.ex.length < 2) o.ex.push(e.name);
      h.set(k, o);
    }
    console.log("== " + p.name);
    for (const [k, o] of [...h].sort()) console.log(`  ${k}: ${o.n}  e.g. ${o.ex.join("; ")}`);
  }
}

const lua = C.luaString;
const credits = [
  "Data from ForeverDB.net (https://foreverdb.net): how recipes are learned, what Forever changed.",
  "Recipes, skills and reagents: Forever's own client tables.",
  "AllTheThings (MIT License): the recipes and items Forever added.",
  "Recipe sellers: CMaNGOS classic-db (GPL-3.0).",
];
let out = `-- Loot Browser's Crafting tab: GENERATED by tools/lootbrowser-data/gen-crafting.js ${build} - do not edit by hand.\n`;
out += fdbHead + "\n";
out += "-- Data from ForeverDB.net (https://foreverdb.net): how its players' recipes are learned (recipe items, drops, quests, reputation, trainer fees) and what Forever changed (GPL-3.0 with an attribution term, NOTICE.txt).\n";
out += "-- Recipes, what they make, skills and reagents: Forever's own tables (wago.tools, build " + build + ") through Reagent Uses' Data.lua; specializations from Skill-Up Odds' Trainers.lua.\n";
out += "-- Recipe sellers: cmangos classic-db Full_DB/ClassicDB_1_12_1_z2815 (vanilla 1.12 world db), GPL-3.0, credited to the cmangos project.\n";
out += "-- The recipes and items Forever added: AllTheThings' Forever database (MIT License, Copyright (c) 2026 AllTheThings WoW Addon; the full notice is in Data.lua's header).\n";
out += "-- Shape: groups are professions, their lists categories (armor by type and slot, weapons by kind, consumables...), items \"id:skill[*]\"\n";
out += "-- sorted by the skill the recipe is learned at (* needs a specialization; ? the skill is not recorded). tips[id] says how it is learned and what it uses.\n\n";
out += "local _, root = ...\nlocal ns = root.Feature(\"lootbrowser\")\n\nns.TabData = ns.TabData or {}\n\n";
out += "ns.TabData.crafting = {\n";
out += `\tbuild = ${lua(build)},\n`;
out += `\tlabel = "Crafting",\n\ttitle = "Professions",\n\tcol = "Skill",\n`;
out += `\tcolTip = ${lua("The profession skill the recipe is learned at, then what it makes. A * means a specialization is needed.")},\n`;
out += `\tsearch = "Search professions and items",\n`;
out += `\tnote = ${lua("Hover an item for how its recipe is learned and what it uses.")},\n`;
out += "\tcredits = {\n" + credits.map((c) => "\t\t" + lua(c) + ",\n").join("") + "\t},\n";
out += "\tgroups = {\n";
for (const g of groups) {
  if (g.head) { out += `\t\t{ head = ${lua(g.head)} },\n`; continue; }
  out += `\t\t{ name = ${lua(g.name)}, right = ${lua(g.right)}, tip = ${lua(g.tip)}, lists = {\n`;
  for (const l of g.lists) {
    if (l.head) out += `\t\t\t{ head = ${lua(l.head)} },\n`;
    else out += `\t\t\t{ name = ${lua(l.name)}${l.tip ? ", tip = " + lua(l.tip) : ""}, items = ${lua(l.items)} },\n`;
  }
  out += "\t\t} },\n";
}
out += "\t},\n\titems = {\n";
for (const [id, n] of [...itemNames].sort((a, b) => a[0] - b[0])) out += `\t\t[${id}]=${lua(n)},\n`;
out += "\t},\n\ttips = {\n";
for (const [id, t] of [...tips].sort((a, b) => a[0] - b[0])) out += `\t\t[${id}]=${lua(t)},\n`;
out += "\t},\n}\n";
if (/[^\x09\x0a\x20-\x7e]/.test(out)) {
  const bad = out.match(/[^\x09\x0a\x20-\x7e]+/g).slice(0, 5);
  console.warn("non-ASCII text in the file (kept):", bad.join(" "));
}
fs.writeFileSync(OUT, out);

console.log(`TabCrafting.lua: ${(out.length / 1024).toFixed(0)} KB, ${counts.groups} professions, ${counts.lists} lists, ${counts.items} list entries, ${itemNames.size} distinct items (${multi.items} made by 2+ recipes)`);
console.log("recipes kept " + stats.recipes + "; skipped with no created item " + stats.noResult + ", with an unnamed item " + stats.unnamed);
console.log(`learn skill: ${stats.fromFdbLearn} filled from ForeverDB, ${stats.unknownLearn} not recorded; ${stats.spec} need a specialization`);
console.log("recipes with no created item (enchants and the like), by profession: " + JSON.stringify(noResultBy));
if (HIST) console.log("learn skill not recorded: " + unknownNames.join("; "));
console.log("faction ids ForeverDB names that this file cannot: " + ([...unmappedFactions].join(", ") || "none"));
console.log(`added in Forever: ${stats.forever} recipes (by ${JSON.stringify(stats.foreverBy)}); ForeverDB rows ${fdb.size}`);
