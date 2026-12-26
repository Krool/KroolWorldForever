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
//   Where it falls short this file reads the same tables or classic-db itself (it never changes Reagent
//   Uses' or Skill-Up's data, which ship in releases): see "Corrections" below.
// - Specializations (which recipe needs which): Skill-Up Odds' Trainers.lua (the same build), plus the
//   recipe item's RequiredAbility and the classic trainers who teach a recipe.
// - What kind of thing an item is (class, subclass, slot) and its name and quality: Forever's Item and
//   ItemSparse tables (tools/killvalue-data/cache), through common.js.
// - What a recipe makes when Reagent Uses has no item for it (Forever's class sets, which its ItemSparse lacks:
//   the server sends them, and AllTheThings names them), and what an enchant does: Forever's SpellEffect and
//   Spell tables in the same cache. Enchants make no item: they are listed as recipes ("s<spell>"). The reputation a recipe item asks:
//   ItemSparse (MinFactionID, MinReputation), then classic-db's item_template.
// - How a recipe is learned (the recipe item, what Forever changed, where it drops, which quests and
//   reputation, the trainer's fee, Merchant's Favor, Forever's vendors, the station, how many it makes) and
//   which recipes are new in Forever: ForeverDB.net's Recipes.lua (GPL-3.0 with an attribution term). Who
//   sells a recipe item, what drops it, who trains it: cmangos classic-db (GPL-3.0).
// - Items and recipes Forever added, for recipes ForeverDB lacks: AllTheThings' Forever database (MIT):
//   crafted items/01 - Forever Release.lua and the profession files' ADDED_1_60_1 recipes.
// - Content Forever has not opened (common.js CLOSED_MAPS, CLOSED_NPCS, CLOSED_FACTIONS):
//   a recipe whose every source is there gets the item flag x.
//
// The downloads in tools/lootbrowser-data/cache/ are untrusted text: parsed here, never run. Nothing is
// downloaded: a missing file throws.
"use strict";
const fs = require("fs");
const path = require("path");
const C = require("./common");
const G = require("./gen-factions"); // FACTION_IDS and RANKS (its main() runs only from the command line)
const { parse } = require("./luatext");

const build = process.argv[2];
C.checkBuild(build, "gen-crafting.js");
const HIST = process.argv.includes("--hist");
const { REPO, SRC, FEATURE } = C.paths(build);
const OUT = path.join(FEATURE, "TabCrafting.lua");
const read = (...p) => fs.readFileSync(path.join(...p), "utf8");
const num = (v) => Number(v) || 0;
const RU_CACHE = path.join(REPO, "tools", "reagents-data", "cache");
const ERA_BUILD = "1.15.9.70576"; // Classic Era's thresholds, the build Reagent Uses shifts trainer levels by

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
const recipeItemOf = new Map(); // recipe -> the recipe items that teach it (the one-to-one ones)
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
const specs = new Map(); // spec spell -> { name, who, line, givers: Set(npc) }
{
  const block = section(trText, "\tspecs = {", "\tcosts = {");
  let cur = null;
  for (const l of block.split("\n")) {
    const m = l.match(/^\t\t\[(\d+)\] = \{ "([^"]+)", who = "([^"]+)", line = (\d+),/);
    if (m) { cur = { name: m[2], who: m[3], line: +m[4], givers: new Set() }; specs.set(+m[1], cur); continue; }
    const g = l.match(/^\t\t\t\{ (\d+), \d+, \d+, "/);
    if (g && cur) cur.givers.add(+g[1]);
  }
}
if (!specs.size || !specOf.size) throw new Error("Trainers.lua has no specializations in the shape this generator knows");
for (const sp of new Set(specOf.values())) if (!specs.has(sp)) throw new Error("a recipe names an unknown specialization " + sp);
// The weaponsmith masters are not in Skill-Up's list (a quest teaches them, no trainer sells them), but
// Forever's recipe items ask for them (ItemSparse RequiredAbility): Blacksmithing's 17039-17041.
{
  const sn = C.csv(build, "SpellName", path.join(RU_CACHE, build, "SpellName.csv"));
  const iI = C.col(sn.head, "ID"), iN = C.col(sn.head, "Name_lang");
  for (const r of sn.rows) {
    if (![17039, 17040, 17041].includes(+r[iI])) continue;
    specs.set(+r[iI], { name: r[iN], who: r[iN], line: 164, givers: new Set() });
  }
  if (specs.size < 10) throw new Error("the Master Swordsmith, Hammersmith and Axesmith spells are not in SpellName.csv");
}

// ---------------------------------------------------------------- Forever's items and recipe table
const items = C.loadItems(build);
const jAbility = C.col(items.sparseHead, "RequiredAbility"), jRank = C.col(items.sparseHead, "RequiredSkillRank");
const jMinFaction = C.col(items.sparseHead, "MinFactionID"), jMinRep = C.col(items.sparseHead, "MinReputation");
const jBuy = C.col(items.sparseHead, "BuyPrice"), jPer = C.col(items.sparseHead, "VendorStackCount");
const itemTab = C.csv(build, "Item");
const jInv = C.col(itemTab.head, "InventoryType"), jId = C.col(itemTab.head, "ID");
for (const r of itemTab.rows) {
  const e = items.get(+r[jId]);
  if (e) e.inv = +r[jInv];
}
// SpellEffect: the item a recipe creates (effect 24), whether it enchants (effect 53), and every spell's numbers by
// effect index, for an enchant description's $s1/$M1 and $7419s1 (another spell's). Spell: the description.
const CREATE_ITEM = 24, ENCHANT_ITEM = 53;
const createOf = new Map(), enchantSpells = new Set(), basePoints = new Map(); // spell -> item; spells; spell -> [points]
{
  const t = C.csv(build, "SpellEffect");
  const jS = C.col(t.head, "SpellID"), jE = C.col(t.head, "Effect"), jI = C.col(t.head, "EffectIndex");
  const jT = C.col(t.head, "EffectItemType"), jB = C.col(t.head, "EffectBasePointsF"), jD = C.col(t.head, "DifficultyID");
  for (const r of t.rows) {
    const sp = num(r[jS]);
    if (num(r[jD]) !== 0) continue;
    const eff = num(r[jE]), idx = num(r[jI]);
    if (recipes.has(sp) && eff === CREATE_ITEM && num(r[jT]) > 0 && (!createOf.has(sp) || idx === 0)) createOf.set(sp, num(r[jT]));
    if (recipes.has(sp) && eff === ENCHANT_ITEM) enchantSpells.add(sp);
    if (!basePoints.has(sp)) basePoints.set(sp, []);
    basePoints.get(sp)[idx] = Number(r[jB]) || 0;
  }
}
const spellDesc = new Map(); // spell -> description
{
  const t = C.csv(build, "Spell");
  const jI = C.col(t.head, "ID"), jD = C.col(t.head, "Description_lang");
  for (const r of t.rows) if (recipes.has(num(r[jI])) && r[jD]) spellDesc.set(num(r[jI]), r[jD]);
}
// What an enchant does, short, from its description: "Permanently enchant a 2H Weapon to add $M1 Spell Power."
// -> "Add 65 Spell Power". Empty when a number cannot be filled in.
function enchantEffect(spell) {
  let d = String(spellDesc.get(spell) || "").replace(/\$(\d*)[sSmM](\d)/g, (m, other, n) => {
    const v = (basePoints.get(other ? +other : spell) || [])[n - 1];
    return v !== undefined && v !== 0 ? String(Math.abs(v)) : m;
  });
  if (!d || d.includes("$")) return "";
  d = d.replace(/\s+/g, " ").trim().replace(/\.$/, "");
  // The object is at most four words ("a two-handed melee weapon"), then "to" or "so that (it)".
  const m = d.match(/^Permanently enchants? (?:an? |your |the )?(?:[\w'-]+ ){0,3}?[\w'-]+ (?:so that it |so that |so they |to )(.+)$/i);
  if (m) d = m[1];
  d = d.split(/\. (?=[A-Z])/)[0]; // the first sentence: the row is one line, the game's tooltip has the rest
  return d.charAt(0).toUpperCase() + d.slice(1);
}
// SkillLineAbility: a recipe only one side's races may learn (RaceMasks), and Classic Era's yellow skill.
const ALLIANCE_RACES = 1 + 4 + 8 + 64, HORDE_RACES = 2 + 16 + 32 + 128; // human dwarf night elf gnome; orc undead tauren troll
const raceSide = new Map(); // recipe -> "a" or "h"
{
  const t = C.csv(build, "SkillLineAbility", path.join(RU_CACHE, build, "SkillLineAbility.csv"));
  const jS = C.col(t.head, "Spell"), j0 = C.col(t.head, "RaceMasks_0");
  for (const r of t.rows) {
    const mask = num(r[j0]) >>> 0;
    if (!mask) continue;
    const a = mask & ALLIANCE_RACES, h = mask & HORDE_RACES;
    if (a && !h) raceSide.set(+r[jS], "a");
    else if (h && !a) raceSide.set(+r[jS], "h");
  }
}
const eraYellow = new Map(), eraLine = new Map(); // Classic Era's yellow skill and profession line, by spell
{
  const file = path.join(RU_CACHE, ERA_BUILD, "SkillLineAbility.csv");
  if (!fs.existsSync(file)) throw new Error("Classic Era's SkillLineAbility.csv is not cached: " + file);
  const t = C.csv(ERA_BUILD, "SkillLineAbility", file);
  const jS = C.col(t.head, "Spell"), jY = C.col(t.head, "TrivialSkillLineRankLow"), jL = C.col(t.head, "SkillLine");
  for (const r of t.rows) {
    if (num(r[jY]) > 0 && !eraYellow.has(+r[jS])) eraYellow.set(+r[jS], num(r[jY]));
    if (!eraLine.has(+r[jS])) eraLine.set(+r[jS], num(r[jL]));
  }
}

// ---------------------------------------------------------------- classic-db
const { load } = require("../killvalue-data/classicdb");
const db = load();
C.fillFromClassic(items, db.columns, db.rows);
const spellsInClassic = new Set();
const learnTargets = new Map(); // a learn spell -> every recipe it teaches (one learn spell may teach two)
const classicMakers = new Map(); // item -> classic spells that create it
{
  const c = db.columns("spell_template");
  for (const r of db.rows("spell_template")) {
    const id = +r[c.id];
    spellsInClassic.add(id);
    for (const n of [1, 2, 3]) {
      const eff = +r[c["effect" + n]];
      if (eff === 36) {
        if (!learnTargets.has(id)) learnTargets.set(id, []);
        learnTargets.get(id).push(+r[c["effecttriggerspell" + n]]);
      } else if (eff === 24 && +r[c["effectitemtype" + n]] > 0) {
        const it = +r[c["effectitemtype" + n]];
        if (!classicMakers.has(it)) classicMakers.set(it, []);
        classicMakers.get(it).push(id);
      }
    }
  }
}
const recipesOfSpell = (spell) => [spell, ...(learnTargets.get(spell) || [])];
const creatures = new Map(); // entry -> { name, subname, faction, trainerspell, lootid }
const byName = new Map(); // creature name -> [entry]
const vendorTemplate = new Map(), trainerTemplateUsers = new Map(), lootOwners = new Map();
{
  const c = db.columns("creature_template");
  for (const r of db.rows("creature_template")) {
    const e = +r[c.entry];
    creatures.set(e, { name: r[c.name], subname: r[c.subname], faction: +r[c.faction], trainerspell: +r[c.trainerspell] });
    if (!byName.has(r[c.name])) byName.set(r[c.name], []);
    byName.get(r[c.name]).push(e);
    if (+r[c.vendortemplateid]) vendorTemplate.set(e, +r[c.vendortemplateid]);
    if (+r[c.trainertemplateid]) {
      if (!trainerTemplateUsers.has(+r[c.trainertemplateid])) trainerTemplateUsers.set(+r[c.trainertemplateid], []);
      trainerTemplateUsers.get(+r[c.trainertemplateid]).push(e);
    }
    const lootid = +r[c.lootid];
    if (lootid) {
      if (!lootOwners.has(lootid)) lootOwners.set(lootid, []);
      lootOwners.get(lootid).push(e);
    }
  }
}
const spawnMaps = new Map(); // creature -> Set(map)
{
  const c = db.columns("creature");
  for (const r of db.rows("creature")) {
    const e = +r[c.id];
    if (!spawnMaps.has(e)) spawnMaps.set(e, new Set());
    spawnMaps.get(e).add(+r[c.map]);
  }
}
// A creature only content Forever has not opened holds: a closed world boss, or every spawn in a closed map.
const closedCreature = (e) => C.CLOSED_NPCS.has(e) || (spawnMaps.has(e) && [...spawnMaps.get(e)].every((m) => C.CLOSED_MAPS.has(m)));

// Trainers: who teaches a recipe (classic), and the lowest skill they ask (what Reagent Uses shifts).
const teachersOf = new Map(), trainerLevel = new Map();
for (const t of ["npc_trainer", "npc_trainer_template"]) {
  const c = db.columns(t);
  for (const r of db.rows(t)) {
    const lvl = +r[c.reqskillvalue] || 1;
    const npcs = t === "npc_trainer" ? [+r[c.entry]] : trainerTemplateUsers.get(+r[c.entry]) || [];
    for (const rec of recipesOfSpell(+r[c.spell])) {
      if (!recipes.has(rec)) continue;
      if (!trainerLevel.has(rec) || lvl < trainerLevel.get(rec)) trainerLevel.set(rec, lvl);
      if (!teachersOf.has(rec)) teachersOf.set(rec, new Set());
      for (const n of npcs) teachersOf.get(rec).add(n);
    }
  }
}
// A specialization's own trainers: its quest givers (Skill-Up's specs), a trainer that asks for it
// (trainerspell), and any trainer that shares a title with one of those.
const specTrainers = new Map(); // spec -> Set(npc)
for (const [sp, s] of specs) {
  const own = new Set(s.givers);
  for (const [e, cr] of creatures) if (cr.trainerspell === sp) own.add(e);
  const titles = new Set([...own].map((e) => creatures.get(e) && creatures.get(e).subname).filter((t) => t && t !== "NULL"));
  for (const [e, cr] of creatures) if (titles.has(cr.subname)) own.add(e);
  specTrainers.set(sp, own);
}
function trainerSpecOf(rec) {
  const t = teachersOf.get(rec);
  if (!t || !t.size) return 0;
  const fits = [...specTrainers].filter(([sp, own]) => specs.get(sp).line === recipes.get(rec).line && [...t].every((n) => own.has(n))).map(([sp]) => sp);
  return fits.length === 1 ? fits[0] : 0;
}

// Vendors: who sells a recipe item, how many (maxcount > 0 is a limited supply), and their side.
const factionTemplates = new Map();
{
  const t = C.csv(build, "FactionTemplate");
  const jI = C.col(t.head, "ID"), jE = C.col(t.head, "EnemyGroup");
  for (const r of t.rows) factionTemplates.set(+r[jI], num(r[jE]));
}
const sideOf = (npc) => {
  const cr = creatures.get(npc);
  const en = cr ? factionTemplates.get(cr.faction) : undefined;
  if (en === undefined) return "ah";
  const hostA = (en & 2) !== 0, hostH = (en & 4) !== 0;
  return hostA && !hostH ? "h" : hostH && !hostA ? "a" : "ah";
};
const sellers = new Map(); // item -> [{ npc, name, limited, side }]
{
  const direct = db.columns("npc_vendor"), tmpl = db.columns("npc_vendor_template");
  const byTemplate = new Map();
  for (const r of db.rows("npc_vendor_template")) {
    if (!byTemplate.has(+r[tmpl.entry])) byTemplate.set(+r[tmpl.entry], []);
    byTemplate.get(+r[tmpl.entry]).push([+r[tmpl.item], +r[tmpl.maxcount]]);
  }
  const add = (item, npc, maxcount) => {
    if (!sellers.has(item)) sellers.set(item, []);
    const cr = creatures.get(npc);
    sellers.get(item).push({ npc, name: (cr && cr.name) || "#" + npc, limited: maxcount > 0, side: sideOf(npc) });
  };
  for (const r of db.rows("npc_vendor")) add(+r[direct.item], +r[direct.entry], +r[direct.maxcount]);
  for (const [npc, t] of vendorTemplate) for (const [item, max] of byTemplate.get(t) || []) add(item, npc, max);
}
// Loot: the creatures that drop an item (through reference tables too), the containers it is found in, fishing.
const dropsOf = new Map(), containersOf = new Map(), objectsOf = new Map(), fished = new Set();
{
  const refHolders = new Map(); // reference id -> [{ table, entry }]
  const itemRefs = new Map(); // item -> [reference id]
  const push = (m, k, v) => { if (!m.has(k)) m.set(k, []); m.get(k).push(v); };
  const LOOT = ["creature_loot_template", "reference_loot_template", "gameobject_loot_template", "item_loot_template", "fishing_loot_template"];
  for (const t of LOOT) {
    const c = db.columns(t);
    for (const r of db.rows(t)) {
      const entry = +r[c.entry], item = +r[c.item], ref = +r[c.mincountorref];
      if (ref < 0) { push(refHolders, -ref, { t, entry }); continue; }
      if (t === "reference_loot_template") push(itemRefs, item, entry);
      else if (t === "creature_loot_template") for (const e of lootOwners.get(entry) || []) push(dropsOf, item, e);
      else if (t === "item_loot_template") push(containersOf, item, entry);
      else if (t === "gameobject_loot_template") push(objectsOf, item, entry);
      else fished.add(item);
    }
  }
  // An item in a reference table drops wherever that reference is used (references nest).
  for (const [item, refs] of itemRefs) {
    const seen = new Set(), queue = [...refs];
    while (queue.length) {
      const ref = queue.shift();
      if (seen.has(ref)) continue;
      seen.add(ref);
      for (const h of refHolders.get(ref) || []) {
        if (h.t === "reference_loot_template") queue.push(h.entry);
        else if (h.t === "creature_loot_template") for (const e of lootOwners.get(h.entry) || []) push(dropsOf, item, e);
        else if (h.t === "item_loot_template") push(containersOf, item, h.entry);
        else if (h.t === "gameobject_loot_template") push(objectsOf, item, h.entry);
        else fished.add(item);
      }
    }
  }
}
// Quests by title (ForeverDB names them): the side their races allow ("a", "h", or "ah").
const questSides = new Map();
{
  const c = db.columns("quest_template");
  for (const k of ["title", "requiredraces"]) if (c[k] === undefined) throw new Error("quest_template lacks " + k);
  for (const r of db.rows("quest_template")) {
    const mask = num(r[c.requiredraces]);
    const side = mask && !(mask & HORDE_RACES) ? "a" : mask && !(mask & ALLIANCE_RACES) ? "h" : "ah";
    const was = questSides.get(r[c.title]);
    questSides.set(r[c.title], was && was !== side ? "ah" : side);
  }
}
const classicItem = new Map(); // item -> { faction, rank, skill }
{
  const c = db.columns("item_template");
  for (const r of db.rows("item_template")) classicItem.set(+r[c.entry], { faction: +r[c.requiredreputationfaction], rank: +r[c.requiredreputationrank], skill: +r[c.requiredskill] });
}
// The profession a classic recipe spell belonged to: its trainers' skill, or its recipe item's.
const classicLineOf = new Map();
for (const t of ["npc_trainer", "npc_trainer_template"]) {
  const c = db.columns(t);
  for (const r of db.rows(t)) if (+r[c.reqskill]) for (const rec of recipesOfSpell(+r[c.spell])) if (!classicLineOf.has(rec)) classicLineOf.set(rec, +r[c.reqskill]);
}
{
  const c = db.columns("item_template");
  for (const r of db.rows("item_template")) {
    if (+r[c.class] !== 9 || !+r[c.requiredskill]) continue;
    for (const n of [1, 2]) for (const rec of recipesOfSpell(+r[c["spellid_" + n]])) if (!classicLineOf.has(rec)) classicLineOf.set(rec, +r[c.requiredskill]);
  }
}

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
// spell -> { skill, yellow, result, count, fewest, most, learned, camp, newF, classicTrainer, ...info }
const fdb = new Map();
{
  const tb = parse(fdbRecipesLine.replace(/^ns\.recipes = /, ""))[0];
  const info = parse(fdbInfoLine.replace(/^ns\.recipeInfo = /, ""))[0].map;
  for (const [prof, list] of Object.entries(tb.map)) {
    for (const row of list.arr) {
      const a = row.arr;
      if (a.length < 13 || typeof a[0] !== "number") throw new Error("ForeverDB recipe row not understood in " + prof);
      const inf = info["[" + a[0] + "]"];
      const o = {
        prof, skill: num(a[2]), yellow: num(a[3]), result: num(a[6]), count: num(a[7]), learned: String(a[9] || ""),
        camp: num(a[10]), newF: num(a[11]) === 1, classicTrainer: num(a[12]) === 1, fewest: num(a[13]), most: num(a[14]),
      };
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
// Every item AllTheThings' Forever database places anywhere (its .config exports are copies of the client tables, not places).
const attPlaced = new Set();
(function walk(dir) {
  for (const d of fs.readdirSync(dir, { withFileTypes: true })) {
    if (d.isDirectory()) { if (!d.name.startsWith(".")) walk(path.join(dir, d.name)); }
    else if (d.name.endsWith(".lua")) for (const m of read(dir, d.name).matchAll(/\bi\((\d+)/g)) attPlaced.add(+m[1]);
  }
})(path.join(SRC, "att"));
if (attPlaced.size < 5000) throw new Error(`ATT places only ${attPlaced.size} items: its Forever database looks incomplete`);

// ---------------------------------------------------------------- reputation names
// gen-factions.js's ids (Forever's own factions among them), plus the city and other vanilla factions
// recipe items ask for that the Factions tab does not list.
const FACTIONS = {
  47: "Ironforge", 54: "Gnomeregan Exiles", 68: "Undercity", 69: "Darnassus", 72: "Stormwind", 76: "Orgrimmar",
  81: "Thunder Bluff", 530: "Darkspear Trolls", 87: "Bloodsail Buccaneers",
  ...G.FACTION_IDS,
};
const RANKS = G.RANKS;
const closedFaction = (id) => C.CLOSED_FACTIONS.has(id); // its rewards need a raid Forever has not opened

// ---------------------------------------------------------------- the professions and their categories
// Left pane order. Poisons is the rogue's; Mining is smelting and camp items; the gathering professions
// make camp items in Forever.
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
  { line: 182, name: "Herbalism" },
  { line: 393, name: "Skinning" },
  { line: 356, name: "Fishing" },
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
const SECTIONS = ["Enchants", "Armor", "Weapons", "Consumables", "Bags And Ammunition", "Tools And Devices", "Materials And Reagents", "Other"];
const CONSUME = { 1: "Potions", 2: "Elixirs And Flasks", 3: "Elixirs And Flasks", 4: "Scrolls", 5: "Food And Drink", 6: "Item Enhancements", 7: "Bandages" };

// Enchants by the slot their name starts with ("Enchant 2H Weapon - Spellblasting"), in this order.
const ENCHANT_SLOTS = [
  ["Weapon", "Weapon Enchants"], ["2H Weapon", "Two-Hand Weapon Enchants"], ["Off-Hand", "Off-Hand Enchants"], ["Shield", "Shield Enchants"],
  ["Chest", "Chest Enchants"], ["Cloak", "Cloak Enchants"], ["Bracer", "Bracer Enchants"], ["Gloves", "Glove Enchants"],
  ["Boots", "Boot Enchants"], ["Necklace", "Necklace Enchants"],
];
function enchantCat(name) {
  const slot = (name.match(/^Enchant (.+?) - /) || [])[1];
  const hit = ENCHANT_SLOTS.find((x) => x[0] === slot);
  return { sec: "Enchants", name: hit ? hit[1] : "Other Enchants" };
}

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
const sparseOf = (id) => (items.get(id) && items.get(id).sparse) || null;
// Blizzard's markers for what is not in the game: "NYI" (not yet implemented), "OLD", "Deprecated".
const RETIRED = /\bNYI\b|\bOLD\b|\bDeprecated\b/;
// Something places the item: AllTheThings' Forever database, or a classic-db seller, drop, container, object or pool.
const placed = (i) => attPlaced.has(i) || sellers.has(i) || dropsOf.has(i) || containersOf.has(i) || objectsOf.has(i) || fished.has(i);

const stats = {
  recipes: 0, noResult: 0, fromServer: [], enchants: 0, unnamed: 0, unknownLearn: 0, spec: 0, forever: 0, moved: [], estimated: 0, closed: 0, notInClientItem: 0,
  learnBy: {}, fromFdbResult: 0, notInClient: {}, retired: [], speculation: [], noEvidence: [], sides: { a: 0, h: 0 }, specFix: [], specOpen: [],
};
const noResultBy = {}, unknownNames = [];
const bump = (o, k) => (o[k] = (o[k] || 0) + 1);
const byProf = new Map(); // line -> [rec]
for (const rec of recipes.values()) {
  const p = PROFS.find((x) => x.line === rec.line);
  if (!p) continue;
  const f = fdb.get(rec.spell) || null;
  // What it makes: Reagent Uses', or ForeverDB's when Reagent Uses lost it and Forever's ItemSparse has it.
  let result = rec.result;
  if (!result && f && f.result) {
    if (sparseOf(f.result) && iname(f.result)) { result = f.result; stats.fromFdbResult++; }
    else bump(stats.notInClient, p.name);
  }
  // Forever's class sets (Grovekeeper, Justice, Manaflare...): Reagent Uses drops an item its ItemSparse lacks, but
  // the recipe still creates it and the server sends it; AllTheThings names it.
  if (!result && createOf.has(rec.spell) && iname(createOf.get(rec.spell))) { result = createOf.get(rec.spell); stats.fromServer.push(iname(result)); }
  // An enchant makes no item: listed as the recipe itself.
  const isEnchant = !result && enchantSpells.has(rec.spell) && Boolean(rec.name);
  if (!result && !isEnchant) { stats.noResult++; bump(noResultBy, p.name); continue; }
  rec.result = result;
  rec.key = result || "s" + rec.spell;
  if (isEnchant) stats.enchants++;
  const e = result ? items.get(result) : { name: rec.name };
  if (!e || !e.name) { stats.unnamed++; continue; }
  if (RETIRED.test(e.name)) { stats.retired.push(e.name); continue; }
  // ForeverDB's speculation (a Season of Discovery leftover Forever has not touched, an event item, an old
  // copy) with nothing that shows Forever sells, trains or gives it: left out.
  if (f && f.sp && !f.fav && !f.vf && !f.tf) { stats.speculation.push(`${e.name} (${f.sp})`); continue; }
  // No source anywhere, no ForeverDB row and not a classic spell: nothing says it is in the game.
  if (!f && !rec.src && !spellsInClassic.has(rec.spell)) { stats.noEvidence.push(e.name); continue; }
  rec.f = f;
  const starter = rec.src.includes("S");
  // The recipe items that teach it: ForeverDB's when it names one, else Reagent Uses' (retired copies out).
  const lm = f && f.learned.match(/^i(\d+)$/);
  rec.rItems = lm ? [+lm[1]] : (recipeItemOf.get(rec.spell) || []).filter((i) => !RETIRED.test(iname(i)));
  // The skill it is learned at: known from the start; the recipe item's (Forever's ItemSparse); Reagent
  // Uses' (a trainer level, shifted when Forever moved the recipe's colors); a trainer at skill 1; ForeverDB's.
  let learn = 0, how = "";
  const itemRanks = rec.rItems.map((i) => num((sparseOf(i) || [])[jRank])).filter((x) => x > 0);
  if (starter) { learn = 1; how = "start"; }
  else if (itemRanks.length) { learn = Math.min(...itemRanks); how = "item"; }
  else if (rec.learn) { learn = rec.learn; how = "reagents"; }
  else if (trainerLevel.get(rec.spell) === 1) { learn = 1; how = "trainer"; }
  else if (f && f.skill > 1 && (!rec.yellow || f.skill <= rec.yellow)) { learn = f.skill; how = "foreverdb"; }
  bump(stats.learnBy, how || "none");
  // An estimate: a Classic trainer level, when Forever moved the recipe's yellow skill.
  const eraY = eraYellow.get(rec.spell);
  const moved = eraY && rec.yellow && eraY !== rec.yellow;
  const tl = trainerLevel.get(rec.spell);
  rec.estimated = Boolean(moved && ((how === "reagents" && tl && learn === Math.max(1, tl - (eraY - rec.yellow))) || (how === "foreverdb" && f.classicTrainer)));
  if (rec.estimated) stats.estimated++;
  rec.known = learn > 0;
  if (!rec.known) { stats.unknownLearn++; unknownNames.push(e.name + " (" + p.name + ", " + (rec.src || "no source") + ")"); }
  rec.learnShown = learn;
  rec.sortKey = rec.known ? learn : rec.yellow || 1;
  // A specialization: the trainers' (Skill-Up's), the ability a recipe item asks for (the Masters'), or
  // every classic trainer who teaches it being that specialization's own.
  rec.spec = specOf.get(rec.spell) || 0;
  for (const i of rec.rItems) {
    const ab = num((sparseOf(i) || [])[jAbility]);
    if (!rec.spec && specs.has(ab)) rec.spec = ab;
  }
  if (!rec.spec) {
    const ts = trainerSpecOf(rec.spell);
    if (ts) { rec.spec = ts; stats.specFix.push(`${e.name} (${rec.src}${rec.rItems.length ? ", item " + rec.rItems.join("/") : ""})`); }
  }
  // A recipe item that asks for no specialization lets anyone learn it: no *, and the specialization's trainers
  // "teach it too". Only an item Forever's ItemSparse has and something places (AllTheThings' Forever database, or
  // a classic-db seller, drop or container) counts: a Season of Discovery copy still in the client files does not.
  rec.alsoSpec = 0;
  if (rec.spec && !(f && f.mi)) {
    const open = rec.rItems.find((i) => sparseOf(i) && !specs.has(num(sparseOf(i)[jAbility])) && placed(i));
    if (open) { rec.alsoSpec = rec.spec; rec.spec = 0; stats.specOpen.push(`${e.name} (item ${open})`); }
  }
  if (rec.spec) stats.spec++;
  // New in Forever: ForeverDB's flag when it has the recipe; else AllTheThings' lists or a spell classic-db lacks.
  rec.isNew = f ? f.newF : attNewItems.has(result) || attNewRecipes.has(rec.spell) || !spellsInClassic.has(rec.spell);
  // ...unless Classic made the same item with another profession's recipe that Forever no longer has.
  rec.movedFrom = "";
  if (f && f.wp) rec.movedFrom = f.wp;
  else if (rec.isNew) {
    for (const s of classicMakers.get(result) || []) {
      const was = eraLine.get(s) || classicLineOf.get(s);
      if (!recipes.has(s) && was && was !== rec.line && lineNames.has(was)) { rec.movedFrom = lineNames.get(was); break; }
    }
  }
  if (rec.movedFrom) { rec.isNew = false; stats.moved.push(`${e.name} (${rec.movedFrom})`); }
  if (rec.isNew) stats.forever++;
  rec.cat = isEnchant ? enchantCat(rec.name) : categorize(p.name, result);
  if (!byProf.has(rec.line)) byProf.set(rec.line, []);
  byProf.get(rec.line).push(rec);
  stats.recipes++;
}

// ---------------------------------------------------------------- how a recipe is learned, and the tooltip
// ForeverDB's c (what Forever changed); "profession" is said by the "Moved from" line.
const CHANGED = { reagents: "its reagents", skill: "its skill colors", product: "what it makes" };
const andList = (xs) => (xs.length < 2 ? xs.join("") : xs.slice(0, -1).join(", ") + " and " + xs[xs.length - 1]);
const unmappedFactions = new Set();
const factionName = (id) => {
  if (FACTIONS[id]) return FACTIONS[id];
  unmappedFactions.add(id);
  return "";
};
const plural = (n, w) => `${n} ${w}${n === 1 ? "" : "s"}`;
const names2 = (list, total) => list.slice(0, 2).join(", ") + (total > 2 ? ` and ${total - 2} more` : "");
// Every way to learn it, with each way's side ("a", "h" or "ah") and whether only closed content has it.
function recipeLines(rec, withProf) {
  const L = [];
  const pname = lineNames.get(rec.line);
  const f = rec.f;
  const ways = []; // { side, closed }
  const skillText = rec.known ? (rec.estimated ? "about " : "") + rec.learnShown : "";
  // The skill is the column; the tip repeats it only where the column cannot say it.
  if (withProf) L.push(pname + (rec.known ? ", skill " + skillText : "") + ":");
  if (!rec.known) L.push("The skill it is learned at is not recorded.");
  if (rec.estimated) L.push("The skill is an estimate: Classic's trainer level, moved as far as Forever moved the recipe's colors.");
  if (rec.spec) L.push("Needs the " + specs.get(rec.spec).name + " specialization.");
  if (rec.isNew) L.push("Added in Forever.");
  if (rec.movedFrom) L.push(`Moved from ${rec.movedFrom} in Forever.`);
  const changed = f && f.c ? String(f.c).split(",").filter((k) => k !== "profession").map((k) => CHANGED[k] || "its " + k) : [];
  if (!rec.isNew && changed.length) L.push("Forever changed " + andList(changed) + ".");
  // How it is learned.
  const src = rec.src;
  let alsoLine = "";
  if (src.includes("T") || (f && (f.tf || f.learned === "t"))) {
    const fee = f && f.tc ? ` (${money(f.tc)})` : "";
    // A specialization's trainers teach a recipe anyone can learn from its recipe item: said after that item.
    if (rec.alsoSpec) alsoLine = specs.get(rec.alsoSpec).who + " trainers teach it too" + fee;
    else L.push((rec.spec && trainerSpecOf(rec.spell) === rec.spec ? "Taught by " + specs.get(rec.spec).who + " trainers" : "Taught by trainers") + fee);
    // ForeverDB counts the trainers each side has (tn = { Alliance, Horde }).
    const tn = f && Array.isArray(f.tn) ? f.tn : null;
    ways.push({ side: tn && tn[0] > 0 && !(tn[1] > 0) ? "a" : tn && tn[1] > 0 && !(tn[0] > 0) ? "h" : "ah", closed: false });
  }
  if (src.includes("S")) { L.push("Known from the start."); ways.push({ side: "ah", closed: false }); }
  let repShown = false, repClosed = false;
  for (const i of rec.rItems.slice(0, 2)) {
    const nm = iname(i);
    const sold = sellers.get(i) || [];
    // "Recipe: Caustic Smog Potion" makes the potion: say only the kind of recipe item it is.
    const kind = nm.match(/^([A-Za-z]+): (.*)$/);
    const what = !nm ? "a recipe item" : kind && kind[2] === (rec.result ? iname(rec.result) : rec.name) ? "its " + kind[1] : nm;
    // ForeverDB's mi: the recipe item is not in Forever's client yet, so nobody can learn it from that item.
    if (f && f.mi) { L.push("Learned from " + what + ", which is not in Forever's client yet"); ways.push({ side: "ah", closed: true }); stats.notInClientItem++; continue; }
    L.push(!nm ? "Learned from a recipe item not in the client yet" : "Learned from " + what);
    // The standing it asks: Forever's ItemSparse, else classic-db's.
    const sp = sparseOf(i);
    const ci = classicItem.get(i);
    const fac = sp && num(sp[jMinFaction]) ? num(sp[jMinFaction]) : ci && ci.faction ? ci.faction : 0;
    const rank = sp && num(sp[jMinFaction]) ? num(sp[jMinRep]) : ci ? ci.rank : 0;
    if (fac && factionName(fac)) { L.push(`Needs ${RANKS[rank] || "standing"} with ${factionName(fac)}`); repShown = true; }
    if (fac && closedFaction(fac)) repClosed = true;
    if (sold.length) {
      const names = [...new Set(sold.map((s) => s.name))].sort();
      L.push("Sold by " + names2(names, names.length) + (sold.every((s) => s.limited) ? " (limited supply)" : ""));
      const sides = new Set(sold.map((s) => s.side).join("").split(""));
      ways.push({ side: [...sides].join(""), closed: repClosed });
    }
  }
  if (alsoLine) L.push(alsoLine);
  if (f && f.rp && !repShown) {
    const n = factionName(f.rp);
    if (n) L.push("Needs reputation with " + n);
    if (closedFaction(f.rp)) repClosed = true;
  }
  const soldNamed = rec.rItems.some((i) => (sellers.get(i) || []).length);
  if (f && f.fav) {
    L.push((f.vf ? `Sold by ${plural(f.vf, "vendor")} in Forever for ` : "Costs ") + `${f.fav} Merchant's Favor`);
    ways.push({ side: "ah", closed: repClosed });
  } else if (f && f.vf && !soldNamed) {
    L.push(`Sold by ${plural(f.vf, "vendor")} in Forever`);
    ways.push({ side: "ah", closed: repClosed });
  } else if (f && f.v && !soldNamed) {
    L.push(`Sold by ${plural(f.v, "vendor")}`);
    ways.push({ side: "ah", closed: repClosed });
  }
  // Drops: ForeverDB's names (Classic data), else classic-db's loot tables.
  const droppers = new Set();
  for (const i of rec.rItems) for (const c of dropsOf.get(i) || []) droppers.add(c);
  let unknownDropper = false;
  if (f && f.dr) {
    const all = String(f.dr).split(/,\s*/).filter(Boolean).map((n) => n.replace(/\s+[\d.]+%$/, ""));
    const names = all.filter((n) => !/^NPC \d+$/.test(n)); // a creature ForeverDB has no name for
    const total = Math.max(num(f.dn), all.length);
    L.push(names.length ? "Drops from " + names2(names, total) : `Drops from ${plural(total, "creature")}`);
    if (names.length < all.length) unknownDropper = true;
    for (const n of names) {
      const es = byName.get(n);
      if (es) for (const c of es) droppers.add(c);
      else unknownDropper = true;
    }
    if (total > names.length && !rec.rItems.some((i) => dropsOf.has(i))) unknownDropper = true;
  } else if (f && f.dn) {
    L.push(`Drops from ${plural(f.dn, "creature")}`);
    if (!droppers.size) unknownDropper = true;
  } else if (droppers.size) {
    const names = [...new Set([...droppers].map((c) => creatures.get(c).name))].sort();
    L.push(names.length > 20 ? `Drops from ${names.length} kinds of creature` : "Drops from " + names2(names, names.length));
  }
  if (droppers.size || unknownDropper) ways.push({ side: "ah", closed: !unknownDropper && [...droppers].every(closedCreature) });
  const boxes = [...new Set(rec.rItems.flatMap((i) => containersOf.get(i) || []))].map(iname).filter(Boolean).sort();
  if (boxes.length) { L.push("Found in " + names2(boxes, boxes.length)); ways.push({ side: "ah", closed: false }); }
  if (rec.rItems.some((i) => fished.has(i))) { L.push("Fished up"); ways.push({ side: "ah", closed: false }); }
  if (rec.rItems.some((i) => objectsOf.has(i)) && !boxes.length && !droppers.size) { L.push("Found in chests or objects"); ways.push({ side: "ah", closed: false }); }
  if (f && f.q) {
    const qs = String(f.q).split(/,\s*/);
    L.push("Quest: " + qs.join(", "));
    for (const q of qs) ways.push({ side: questSides.get(q) || "ah", closed: repClosed });
  }
  else if (src.includes("Q")) { L.push("Taught by a quest"); ways.push({ side: "ah", closed: false }); }
  // Where and how many.
  if (f && f.fo && !["Anvil", "Forge", "Cooking Fire"].includes(f.fo)) L.push("Station: " + f.fo); // the everyday ones go unsaid
  if (f && f.fewest && f.most && f.fewest !== f.most) L.push(`Makes ${f.fewest} to ${f.most}.`);
  else if (f && f.count > 1) L.push(`Makes ${Number.isInteger(f.count) ? f.count : f.count.toFixed(1)}.`);
  // Reagents: "@item:count,...", which the window writes out with what each costs now (Catalog.lua, ns.MatLines).
  const rg = reagentsOf.get(rec.spell) || [];
  if (rg.length) {
    for (const [i] of rg) materials.add(i);
    L.push("@" + rg.map(([i, n]) => i + ":" + n).join(","));
  }
  return { lines: L, ways };
}

// What a vendor asks for one of a material, in copper (0 when none sells it freely): Forever's own price (ItemSparse
// BuyPrice, for VendorStackCount of them) where a vendor has an endless supply: one classic-db puts out in the open
// world, or two that ForeverDB's players saw in Forever at that very price (Mote of Magic). One vendor with a few in
// stock (Strange Dust) does not set what a craft costs, nor one that asks more (the Black Market's Black Lotus).
const fdbShops = G.readFdb({ SRC });
function vendorPrice(id) {
  const r = sparseOf(id);
  if (!r || !(num(r[jBuy]) > 0)) return 0;
  const each = num(r[jBuy]) / Math.max(1, num(r[jPer]));
  const classic = sellers.get(id) || [];
  if (!classic.some((s) => !s.limited && spawnMaps.has(s.npc) && !closedCreature(s.npc))) {
    // ForeverDB writes 0 for a limited supply that was sold out too: any count seen, or classic's word, says limited.
    const shops = (fdbShops.sold.get(id) || []).filter((s) => (fdbShops.npcs.get(s.npc) || {}).seen);
    if (classic.length || shops.length < 2 || shops.some((s) => s.stock !== 0 || s.price / s.stack !== each)) return 0;
  }
  return Math.round(each * 100) / 100;
}

// ---------------------------------------------------------------- assemble the groups
const materials = new Set(); // every item a listed recipe uses (recipeLines adds them)
const itemNames = new Map(); // id (or "s<spell>") -> "<q><name>"
const tips = new Map();
const subs = new Map(); // "s<spell>" -> what the enchant does
const nameOf = (r) => (r.result ? iname(r.result) : r.name);
const groups = [];
const counts = { items: 0, lists: 0, groups: 0, closedLists: 0 };
// Lists sit under their section; armor by type then slot, the rest in this order (unlisted names after, A to Z).
const NAME_ORDER = [
  ...ENCHANT_SLOTS.map((x) => x[1]), "Other Enchants",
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
// Each listed item's tooltip and flags come from every recipe that makes it (filled before the lists are written).
const tipFor = new Map(); // item or "s<spell>" -> [recs]
for (const p of PROFS) for (const r of p.line ? byProf.get(p.line) || [] : []) {
  if (!tipFor.has(r.key)) tipFor.set(r.key, []);
  tipFor.get(r.key).push(r);
}
const flagsOf = new Map(); // item -> "a", "h", "x", "" ...
const multi = { items: 0 };
for (const [id, recs] of tipFor) {
  const uniq = [];
  const seenSpell = new Set();
  for (const r of recs) if (!seenSpell.has(r.spell) && seenSpell.add(r.spell)) uniq.push(r);
  const withProf = new Set(uniq.map((r) => r.line)).size > 1;
  if (uniq.length > 1) multi.items++;
  const L = [];
  const ways = [];
  const sides = new Set();
  uniq.forEach((r, i) => {
    if (i > 0) L.push("Also made by:");
    const out = recipeLines(r, withProf);
    L.push(...out.lines);
    ways.push(...out.ways);
    // One side's races only (SkillLineAbility), else the side every way to learn it serves.
    const raced = raceSide.get(r.spell);
    if (raced) sides.add(raced);
    else if (out.ways.length) for (const s of out.ways.map((w) => w.side).join("")) sides.add(s);
    else { sides.add("a"); sides.add("h"); }
  });
  let flags = sides.size === 1 ? [...sides][0] : "";
  if (flags) stats.sides[flags]++;
  if (ways.length && ways.every((w) => w.closed)) { flags += "x"; stats.closed++; }
  flagsOf.set(id, flags);
  tips.set(id, L.join("\n"));
  if (typeof id === "number") itemNames.set(id, qdigit(id) + iname(id));
  else {
    itemNames.set(id, "1" + recs[0].name); // an enchant: the recipe's name, white
    const what = enchantEffect(recs[0].spell);
    if (what) subs.set(id, what);
  }
}
// "id:skill[*][:flags]": ~ marks an estimated skill, ? one not recorded, * a specialization.
const itemSeg = (r) => {
  const col = (r.known ? (r.estimated ? "~" : "") + r.learnShown : "?") + (r.spec ? "*" : "");
  const fl = flagsOf.get(r.key) || "";
  return `${r.key}:${col}${fl ? ":" + fl : ""}`;
};
const listOut = (segs) => ({ items: segs.join(","), closed: segs.every((s) => /:[ah]?x$/.test(s)) });
for (const p of PROFS) {
  if (p.head) { groups.push({ head: p.head }); continue; }
  const recs = (byProf.get(p.line) || []).slice();
  if (!recs.length) throw new Error("no recipes for " + p.name);
  recs.sort((a, b) => a.sortKey - b.sortKey || cmp(nameOf(a), nameOf(b)) || a.spell - b.spell);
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
    const segs = c.recs.filter((r) => !seen.has(r.key) && seen.add(r.key)).map(itemSeg);
    lists.push({ name: c.cat.name, ...listOut(segs), tip: c.cat.sec === "Enchants" ? "Hover an enchant for what it does, how it is learned and what its materials cost." : "" });
    counts.lists++;
    counts.items += segs.length;
  }
  if (specLists.size) {
    lists.push({ head: "Specializations" });
    for (const [sp, rs] of [...specLists].sort((a, b) => cmp(specs.get(a[0]).name, specs.get(b[0]).name))) {
      if (specs.get(sp).line !== p.line) throw new Error("specialization " + sp + " sits under another profession");
      const seen = new Set();
      const segs = rs.filter((r) => !seen.has(r.key) && seen.add(r.key)).map(itemSeg);
      lists.push({ name: specs.get(sp).name, ...listOut(segs), tip: `Recipes that need the ${specs.get(sp).name} specialization. They are also listed under their category, marked *.` });
      counts.lists++;
    }
  }
  for (const l of lists) if (l.closed) counts.closedLists++;
  const total = new Set(recs.map((r) => r.key)).size;
  const newN = new Set(recs.filter((r) => r.isNew).map((r) => r.key)).size;
  const nEnch = new Set(recs.filter((r) => !r.result).map((r) => r.key)).size;
  const camp = recs.every((r) => r.f && r.f.camp > 0);
  groups.push({
    name: p.name, right: String(total), lists,
    tip: (nEnch ? `${total - nEnch} items and ${nEnch} enchants.` : `${total} items.`) + ` ${newN} added in Forever.` + (camp ? "\nCamp items only." : ""),
  });
  counts.groups++;
}

// ---------------------------------------------------------------- write
if (HIST) {
  for (const p of PROFS) {
    if (!p.line) continue;
    const h = new Map();
    for (const r of byProf.get(p.line) || []) {
      const e = r.result ? items.get(r.result) : { name: r.name };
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
  "Recipe sellers, drops and trainers: CMaNGOS classic-db (GPL-3.0).",
];
let out = `-- Loot Browser's Crafting tab: GENERATED by tools/lootbrowser-data/gen-crafting.js ${build} - do not edit by hand.\n`;
out += fdbHead + "\n";
out += "-- Data from ForeverDB.net (https://foreverdb.net): how its players' recipes are learned (recipe items, drops, quests, reputation, trainer fees, Merchant's Favor, Forever's vendors, stations, yields) and what Forever changed (GPL-3.0 with an attribution term, NOTICE.txt).\n";
out += "-- Recipes, what they make, skills and reagents: Forever's own tables (wago.tools, build " + build + ") through Reagent Uses' Data.lua; specializations from Skill-Up Odds' Trainers.lua.\n";
out += "-- Recipe sellers, drops and trainers: cmangos classic-db Full_DB/ClassicDB_1_12_1_z2815 (vanilla 1.12 world db), GPL-3.0, credited to the cmangos project.\n";
out += "-- The recipes and items Forever added: AllTheThings' Forever database (MIT License, Copyright (c) 2026 AllTheThings WoW Addon; the full notice is in Data.lua's header).\n";
out += "-- Shape: groups are professions, their lists categories (enchants by slot, armor by type and slot, weapons by kind, consumables...), items \"id:skill[*][:flags]\"\n";
out += "-- sorted by the skill the recipe is learned at (~ an estimate; * needs a specialization; ? the skill is not recorded; flags a/h one side only,\n";
out += "-- x only from content Forever has not opened). An enchant is \"s<recipe spell>\": it makes no item. tips[id] says how it is learned and, in a line\n";
out += "-- \"@item:count,...\", what it uses; mats[item] is a material's \"name\" or \"name;copper\", what a vendor with an endless supply asks for one\n";
out += "-- (Forever's ItemSparse price; classic-db's vendors, and ForeverDB's); subs[id] what an enchant does, from its spell's description.\n\n";
out += "local _, root = ...\nlocal ns = root.Feature(\"lootbrowser\")\n\nns.TabData = ns.TabData or {}\n\n";
out += "ns.TabData.crafting = {\n";
out += `\tbuild = ${lua(build)},\n`;
out += `\tlabel = "Crafting",\n\ttitle = "Professions",\n\tcol = "Skill",\n`;
out += `\tcolTip = ${lua("The profession skill the recipe is learned at, then what it makes. ~ means an estimate, * a specialization is needed.")},\n`;
out += `\tsearch = "Search professions, items and enchants",\n`;
out += `\tnote = ${lua("Hover an item or enchant for how its recipe is learned and what its materials cost.")},\n`;
out += "\tcredits = {\n" + credits.map((c) => "\t\t" + lua(c) + ",\n").join("") + "\t},\n";
out += "\tgroups = {\n";
for (const g of groups) {
  if (g.head) { out += `\t\t{ head = ${lua(g.head)} },\n`; continue; }
  out += `\t\t{ name = ${lua(g.name)}, right = ${lua(g.right)}, tip = ${lua(g.tip)}, lists = {\n`;
  for (const l of g.lists) {
    if (l.head) out += `\t\t\t{ head = ${lua(l.head)} },\n`;
    else out += `\t\t\t{ name = ${lua(l.name)}${l.closed ? ", closed = true" : ""}${l.tip ? ", tip = " + lua(l.tip) : ""}, items = ${lua(l.items)} },\n`;
  }
  out += "\t\t} },\n";
}
// Items by id, then enchants by spell.
const byKey = (a, b) => (typeof a[0] === "number") - (typeof b[0] === "number") ? (typeof a[0] === "number" ? -1 : 1) : (typeof a[0] === "number" ? a[0] - b[0] : +a[0].slice(1) - +b[0].slice(1));
const keyLua = (k) => (typeof k === "number" ? String(k) : lua(k));
out += "\t},\n\titems = {\n";
for (const [id, n] of [...itemNames].sort(byKey)) out += `\t\t[${keyLua(id)}]=${lua(n)},\n`;
out += "\t},\n\ttips = {\n";
for (const [id, t] of [...tips].sort(byKey)) out += `\t\t[${keyLua(id)}]=${lua(t)},\n`;
out += "\t},\n\tsubs = {\n";
for (const [id, t] of [...subs].sort(byKey)) out += `\t\t[${keyLua(id)}]=${lua(t)},\n`;
out += "\t},\n\tmats = {\n";
let vendorMats = 0;
for (const id of [...materials].sort((a, b) => a - b)) {
  const v = vendorPrice(id);
  if (v) vendorMats++;
  const n = iname(id) || "Item " + id;
  if (/;/.test(n)) throw new Error("a material's name has a semicolon: " + n);
  out += `\t\t[${id}]=${lua(n + (v ? ";" + v : ""))},\n`;
}
out += "\t},\n}\n";
if (/[^\x09\x0a\x20-\x7e]/.test(out)) {
  const bad = out.match(/[^\x09\x0a\x20-\x7e]+/g).slice(0, 5);
  console.warn("non-ASCII text in the file (kept):", bad.join(" "));
}
fs.writeFileSync(OUT, out);

console.log(`TabCrafting.lua: ${(out.length / 1024).toFixed(0)} KB, ${counts.groups} professions, ${counts.lists} lists (${counts.closedLists} closed), ${counts.items} list entries, ${itemNames.size} distinct items (${multi.items} made by 2+ recipes)`);
console.log(`  materials: ${materials.size}, ${vendorMats} with a vendor's price`);
console.log("recipes kept " + stats.recipes + "; skipped with no created item " + stats.noResult + " (" + JSON.stringify(noResultBy) + "), with an unnamed item " + stats.unnamed);
console.log(`  enchants listed: ${stats.enchants} (${subs.size} with what they do); made item the server sends (class sets): ${stats.fromServer.length} (${stats.fromServer.join("; ")})`);
console.log(`  made item taken from ForeverDB: ${stats.fromFdbResult}; its item not in Forever's ItemSparse: ${JSON.stringify(stats.notInClient)}`);
console.log(`  left out: retired names ${stats.retired.length} (${stats.retired.join("; ")}); ForeverDB speculation ${stats.speculation.length} (${stats.speculation.join("; ")}); no evidence ${stats.noEvidence.length} (${stats.noEvidence.join("; ")})`);
console.log(`learn skill by ${JSON.stringify(stats.learnBy)}; ${stats.estimated} estimated, ${stats.unknownLearn} not recorded`);
console.log(`specializations: ${stats.spec} (from classic trainers: ${stats.specFix.join("; ") || "none"}); dropped, a recipe item asks none: ${stats.specOpen.length} (${stats.specOpen.join("; ")}); recipe items not in the client (ForeverDB mi): ${stats.notInClientItem}`);
console.log(`added in Forever: ${stats.forever}; moved from another profession: ${stats.moved.length} (${stats.moved.join("; ")}); one side only: ${JSON.stringify(stats.sides)}; only from closed content: ${stats.closed}`);
if (HIST) console.log("learn skill not recorded: " + unknownNames.join("; "));
console.log("faction ids with no name: " + ([...unmappedFactions].join(", ") || "none") + `; ForeverDB rows ${fdb.size}`);
