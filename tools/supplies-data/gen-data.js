// Supplies Check data generator (Krool World Forever, feature "supplies").
//
// Bakes Features/Supplies/Data.lua from Forever's own tables:
//   REAGENTS  every class spell that uses up an item (SpellReagents joined with SkillLineAbility's
//             class skill lines, CategoryID 7), grouped by spell name: its ranks in spell id order
//             (rank order for every such spell in this build) and the reagent each rank takes.
//             Rebirth's ranks take five different seeds; Prayer of Fortitude's two, two candles.
//             Engraving's "0 x Blue Dye" rows use nothing and are left out, as are spells no class
//             learns (the Snowball companions).
//   NAMES     the English name of each reagent (the client's own name wins in game).
//   DRINKS    every drink: an item whose use spell applies aura 85 (power regen) for mana, with its
//             required level. Food and drink are item class 0, subclass 5, and subclass 8 ("other")
//             for a few with their own spell (Bottled Alterac Spring Water, Blessed Sunfruit Juice).
//             Scroll of Arcane Recovery is subclass 8 with the same aura and is not a drink: no item
//             named "Scroll of ..." counts.
//   FOODS     every food the same way, aura 84 (health regen). Buff foods are in it too; Food
//             Reminder's Data.lua says which those are.
//             The aura can be on the use spell or on a spell it sets off: many of Forever's foods
//             eat through a trigger aura (Slitherskin Mackerel, Smoked Desert Dumplings).
//   ARROWS, BULLETS  ammunition (item class 6, subclass 2 and 3) with its required level, and
//             AMMO_NAMES their English names. Quivers and ammo pouches are read in game (class 11).
//   PET_FOODS food by ItemPetFood type (Item.ItemPetFoodID 1-6), with required level, and PET_FOOD_ILVL
//             each one's item level: a pet refuses food whose item level is 15 or more below its own
//             level (classic's rule, cmangos-classic Pet::GetCurrentFoodBenefitLevel).
//   BANDAGES  First Aid's bandages (class 0 subclass 7) by the rank they need, not the battleground ones.
//   POISONS   a rogue's poisons (made by the Poisons skill line, rogue-only), by required level.
//   REPAIR_COSTS, REPAIR_QUALITY  what a point of durability costs to repair (DurabilityCosts by item level, then
//             DurabilityQuality's multiplier by quality), for the Spirit Healer's cost (0.68.0).
// Items named "Deprecated ..." are left out.
//
// Source: wago.tools db2 CSVs for the given build, read from tools/killvalue-data/cache/<build>
// (git-ignored, shared with the other generators), or tools/reagents-data/cache/<build> for the
// skill and reagent tables Reagent Uses already fetched. A table in neither is downloaded.
//
// Usage:  node tools\supplies-data\gen-data.js <build>      e.g. 1.60.1.71427
// run.js fails until the build here matches the API allowlist's, like the other generated data.
"use strict";
const fs = require("fs");
const path = require("path");
const { execFileSync } = require("child_process");

const build = process.argv[2];
if (!/^\d+\.\d+\.\d+\.\d+$/.test(build || "")) {
  console.error("usage: node gen-data.js <build>   (e.g. 1.60.1.71427)");
  process.exit(1);
}
const OUT = path.join(__dirname, "..", "..", "KroolWorldForever", "Features", "Supplies", "Data.lua");
const dir = path.join(__dirname, "..", "killvalue-data", "cache", build);
const reagentsDir = path.join(__dirname, "..", "reagents-data", "cache", build);
fs.mkdirSync(dir, { recursive: true });

function splitRow(l) {
  const out = [];
  let cur = "";
  let q = false;
  for (let i = 0; i < l.length; i++) {
    const c = l[i];
    if (q) {
      if (c === '"' && l[i + 1] === '"') {
        cur += '"';
        i++;
      } else if (c === '"') q = false;
      else cur += c;
    } else if (c === '"') q = true;
    else if (c === ",") {
      out.push(cur);
      cur = "";
    } else cur += c;
  }
  out.push(cur);
  return out;
}
function table(name, need) {
  let file = path.join(dir, name + ".csv");
  const other = path.join(reagentsDir, name + ".csv");
  if (!fs.existsSync(file) && fs.existsSync(other)) file = other;
  if (!fs.existsSync(file)) {
    const url = `https://wago.tools/db2/${name}/csv?build=${build}`;
    console.log("downloading " + url);
    execFileSync("curl", ["-sfL", "-o", file, url], { stdio: "inherit" });
  }
  const lines = fs.readFileSync(file, "utf8").split(/\r?\n/).filter(Boolean);
  const head = splitRow(lines.shift());
  for (const n of need) if (!head.includes(n)) throw new Error(`${name}.csv has no ${n} column (wrong build?)`);
  return lines.map((l) => {
    const f = splitRow(l);
    const o = {};
    head.forEach((h, i) => (o[h] = f[i]));
    return o;
  });
}

const spellName = new Map(table("SpellName", ["ID", "Name_lang"]).map((r) => [+r.ID, r.Name_lang]));
const sparse = new Map(table("ItemSparse", ["ID", "Display_lang", "RequiredLevel", "RequiredSkill", "RequiredSkillRank", "AllowableClass", "ItemLevel"]).map((r) => [+r.ID, r]));
const itemName = (id) => (sparse.get(id) || {}).Display_lang || "";

// ------------------------------------------------------------------ class reagents

const CLASS = { 1: "WARRIOR", 2: "PALADIN", 4: "HUNTER", 8: "ROGUE", 16: "PRIEST", 64: "SHAMAN", 128: "MAGE", 256: "WARLOCK", 1024: "DRUID" };
const classLines = new Set(
  table("SkillLine", ["ID", "CategoryID"])
    .filter((r) => r.CategoryID === "7")
    .map((r) => +r.ID)
);
const reagentsOf = new Map(); // spell -> [[item, count], ...]
for (const r of table("SpellReagents", ["SpellID", "Reagent_0", "ReagentCount_0"])) {
  const list = [];
  for (let k = 0; k < 8; k++) {
    const item = +r["Reagent_" + k];
    const n = +r["ReagentCount_" + k];
    if (item > 0 && n > 0) list.push([item, n]);
  }
  if (list.length) reagentsOf.set(+r.SpellID, list);
}
const groups = new Map(); // "CLASS\tname" -> { name, cls, ranks: Map(spell -> item) }
for (const r of table("SkillLineAbility", ["SkillLine", "Spell", "ClassMask"])) {
  if (!classLines.has(+r.SkillLine)) continue;
  const spell = +r.Spell;
  const reagents = reagentsOf.get(spell);
  const name = spellName.get(spell);
  if (!reagents || !name) continue;
  const mask = +r.ClassMask;
  for (const [bit, cls] of Object.entries(CLASS)) {
    if (!(mask & +bit)) continue;
    const key = cls + "\t" + name;
    if (!groups.has(key)) groups.set(key, { name, cls, ranks: new Map() });
    // One reagent per spell in this build; the first is the one a warning names.
    groups.get(key).ranks.set(spell, reagents[0][0]);
  }
}
const reagents = [...groups.values()].sort((a, b) => (a.cls + a.name).localeCompare(b.cls + b.name));
// The reagents a vendor sells (0.72.0): the Legacy talent Reagent Economy (spell 1225503, "Your class abilities no longer require
// reagents purchaseable from vendors.") frees those. Classic-db's vendor lists, of creatures that stand in the world: its one
// seller of Soul Shards is a test creature nobody can meet. Fish Oil, Shiny Fish Scales and Light Feathers have no vendor.
const sold = new Set();
{
  const { columns, rows } = require("../killvalue-data/classicdb").load();
  const cr = columns("creature"), nv = columns("npc_vendor"), used = new Set();
  for (const g of reagents) for (const item of g.ranks.values()) used.add(item);
  const spawned = new Set();
  for (const r of rows("creature")) spawned.add(+r[cr.id]);
  for (const r of rows("npc_vendor")) if (used.has(+r[nv.item]) && spawned.has(+r[nv.entry])) sold.add(+r[nv.item]);
  if (!sold.has(17030) || sold.has(6265)) throw new Error("vendor reagents not understood: " + [...sold]);
}
if (spellName.get(1225503) !== "Reagent Economy") throw new Error("spell 1225503 is " + spellName.get(1225503) + ", not Reagent Economy");
const names = new Map();
for (const g of reagents) for (const item of g.ranks.values()) names.set(item, itemName(item));

// ------------------------------------------------------------------ food and drink

const itemEffect = new Map(table("ItemEffect", ["ID", "SpellID", "TriggerType"]).map((r) => [+r.ID, r]));
const effects = new Map();
for (const r of table("SpellEffect", ["SpellID", "Effect", "EffectAura", "EffectMiscValue_0", "EffectTriggerSpell", "EffectItemType"])) {
  const s = +r.SpellID;
  if (!effects.has(s)) effects.set(s, []);
  effects.get(s).push(r);
}
const useSpells = new Map(); // item -> [spell] (TriggerType 0: on use)
for (const x of table("ItemXItemEffect", ["ItemID", "ItemEffectID"])) {
  const e = itemEffect.get(+x.ItemEffectID);
  if (!e || +e.TriggerType !== 0 || +e.SpellID <= 0) continue;
  const id = +x.ItemID;
  if (!useSpells.has(id)) useSpells.set(id, []);
  useSpells.get(id).push(+e.SpellID);
}
const APPLY_AURA = 6;
const HEALTH_REGEN = 84;
const POWER_REGEN = 85;
const MANA = 0;
const applies = (spell, aura, mana) =>
  (effects.get(spell) || []).some(
    (e) => +e.Effect === APPLY_AURA && +e.EffectAura === aura && (!mana || +e.EffectMiscValue_0 === MANA)
  );
// The use spell itself, or a spell it sets off (Forever's buff foods eat through a trigger aura:
// Slitherskin Mackerel's use spell is aura 227, whose spell is the eating one).
const has = (spell, aura, mana) =>
  applies(spell, aura, mana) ||
  (effects.get(spell) || []).some((e) => +e.EffectTriggerSpell > 0 && applies(+e.EffectTriggerSpell, aura, mana));
const edible = table("Item", ["ID", "ClassID", "SubclassID"]).filter(
  (r) => r.ClassID === "0" && (r.SubclassID === "5" || r.SubclassID === "8")
);
const found = []; // { id, sub, drink, food }
for (const it of edible) {
  const id = +it.ID;
  const name = itemName(id);
  if (!name || /^Deprecated/.test(name)) continue;
  for (const s of useSpells.get(id) || []) {
    const drink = has(s, POWER_REGEN, true);
    const food = has(s, HEALTH_REGEN, false);
    if (drink || food) found.push({ id, sub: it.SubclassID, drink, food });
  }
}
const drinks = new Map();
const foods = new Map();
for (const f of found) {
  if (f.sub === "8" && /^Scroll of /.test(itemName(f.id))) continue;
  const level = +((sparse.get(f.id) || {}).RequiredLevel || 0);
  if (f.drink) drinks.set(f.id, level);
  if (f.food) foods.set(f.id, level);
}
// ------------------------------------------------------------------ ammunition

// Projectiles (item class 6): subclass 2 arrows, 3 bullets, each with its required level. Test and
// creature-only rows ("Test Arrow", "Monster - Fire Arrow", "Fast Test Ammo") and the deprecated ones
// (spelled "Depricated" on two) are left out.
const arrows = new Map();
const bullets = new Map();
for (const it of table("Item", ["ID", "ClassID", "SubclassID"])) {
  if (it.ClassID !== "6") continue;
  const id = +it.ID;
  const name = itemName(id);
  if (!name || /^(Deprecated|Depricated|Monster)\b|\bTest\b/.test(name)) continue;
  const level = +((sparse.get(id) || {}).RequiredLevel || 0);
  if (it.SubclassID === "2") arrows.set(id, level);
  else if (it.SubclassID === "3") bullets.set(id, level);
}

// ------------------------------------------------------------------ pet food, bandages, poisons

const dropped = (name) => !name || /^(Deprecated|Depricated|Monster)\b|\bTest\b/.test(name);
const allItems = table("Item", ["ID", "ClassID", "SubclassID", "ItemPetFoodID"]);
const levelOf = (id) => +((sparse.get(id) || {}).RequiredLevel || 0);

// Pet food by ItemPetFood type: 1 Meat, 2 Fish, 3 Cheese, 4 Bread, 5 Fungus, 6 Fruit (cooked and raw alike;
// type 7 is only junk: Chunk of Flesh, Rabbit's Foot).
const petFoods = new Map([1, 2, 3, 4, 5, 6].map((t) => [t, new Map()]));
for (const it of allItems) {
  const t = +it.ItemPetFoodID;
  const id = +it.ID;
  if (petFoods.has(t) && !dropped(itemName(id))) petFoods.get(t).set(id, levelOf(id));
}

// Bandages: item class 0 subclass 7 (or 8 and named so) needing First Aid (skill 2942 in Forever, 129 in classic), by the rank
// they need. The battleground ones (Warsong Gulch, Arathi Basin, Alterac, Darkspear Islands) heal only in
// their own zone (their spell's RequiredAreasID) and are left out.
const areaOf = new Map(
  table("SpellCastingRequirements", ["SpellID", "RequiredAreasID"]).map((r) => [+r.SpellID, +r.RequiredAreasID])
);
const bandages = new Map();
for (const it of allItems) {
  const id = +it.ID;
  // Forever's Dense Runecloth Bandage (232433) is filed under subclass 8, other.
  if (it.ClassID !== "0" || !(it.SubclassID === "7" || (it.SubclassID === "8" && / Bandage$/.test(itemName(id))))) continue;
  const s = sparse.get(id) || {};
  if (dropped(itemName(id)) || !["2942", "129"].includes(s.RequiredSkill)) continue;
  if ((useSpells.get(id) || []).some((spell) => (areaOf.get(spell) || 0) > 0)) continue;
  bandages.set(id, +s.RequiredSkillRank || 0);
}

// Rogue poisons: what the Poisons skill line's spells make (SpellEffect 24, create item) that only a rogue
// can use (AllowableClass 8), by required level. Blinding Powder is Blind's reagent, not a poison.
const poisonSpells = new Set(
  table("SkillLineAbility", ["SkillLine", "Spell"])
    .filter((r) => r.SkillLine === "40")
    .map((r) => +r.Spell)
);
const poisons = new Map();
for (const spell of poisonSpells) {
  for (const e of effects.get(spell) || []) {
    const id = +e.EffectItemType;
    if (+e.Effect !== 24 || id <= 0 || dropped(itemName(id))) continue;
    if (+((sparse.get(id) || {}).AllowableClass || 0) !== 8) continue;
    poisons.set(id, levelOf(id));
  }
}
const reagentCount = names.size;
for (const id of [...bandages.keys(), ...poisons.keys()]) names.set(id, itemName(id));

const petCount = [...petFoods.values()].reduce((n, m) => n + m.size, 0);
if (
  reagents.length < 20 || drinks.size < 15 || foods.size < 60 || arrows.size < 8 || bullets.size < 8 ||
  petCount < 200 || bandages.size < 8 || poisons.size < 15
) {
  throw new Error(
    `only ${reagents.length} reagent spells, ${drinks.size} drinks, ${foods.size} foods, ${arrows.size} arrows, ` +
      `${bullets.size} bullets, ${petCount} pet foods, ${bandages.size} bandages and ${poisons.size} poisons: wrong tables?`
  );
}

// ------------------------------------------------------------------ write

const lua = (s) => '"' + String(s).replace(/\\/g, "\\\\").replace(/"/g, '\\"') + '"';
const ids = (m) => [...m.keys()].sort((a, b) => a - b);
function rows(list, per, fmt) {
  let out = "";
  for (let i = 0; i < list.length; i += per) out += "\t\t" + list.slice(i, i + per).map(fmt).join(" ") + "\n";
  return out;
}

let out = "";
out += "-- Generated by tools/supplies-data/gen-data.js from Forever's tables (wago.tools, build " + build + ").\n";
out += "-- Do not edit; rerun the generator when a new build drops.\n\n";
out += "local _, root = ...\n";
out += 'local ns = root.Feature("supplies")\n\n';
out += "ns.Data = {\n";
out += '\tbuild = "' + build + '",\n';
out += "\t-- Class spells that use up an item: { spell name, class, { spell, reagent, spell, reagent, ... } },\n";
out += "\t-- the ranks in order.\n";
out += "\tREAGENTS = {\n";
for (const g of reagents) {
  const pairs = [...g.ranks.entries()].sort((a, b) => a[0] - b[0]);
  out += `\t\t{ ${lua(g.name)}, "${g.cls}", { ${pairs.map(([s, i]) => s + ", " + i).join(", ")} } },\n`;
}
out += "\t},\n";
out += "\t-- The English names of the reagents, bandages and poisons (the fallback while an item is not cached).\n";
out += "\tNAMES = {\n";
out += rows(ids(names), 1, (id) => `[${id}] = ${lua(names.get(id))},`);
out += "\t},\n";
out += "\t-- Drinks (mana) and foods (health): item = required level.\n";
out += "\tDRINKS = {\n";
out += rows(ids(drinks), 8, (id) => `[${id}]=${drinks.get(id)},`);
out += "\t},\n";
out += "\tFOODS = {\n";
out += rows(ids(foods), 8, (id) => `[${id}]=${foods.get(id)},`);
out += "\t},\n";
out += "\t-- Ammunition: item = required level. Arrows for bows and crossbows, bullets for guns.\n";
out += "\tARROWS = {\n";
out += rows(ids(arrows), 8, (id) => `[${id}]=${arrows.get(id)},`);
out += "\t},\n";
out += "\tBULLETS = {\n";
out += rows(ids(bullets), 8, (id) => `[${id}]=${bullets.get(id)},`);
out += "\t},\n";
out += "\t-- Pet food by type (1 Meat, 2 Fish, 3 Cheese, 4 Bread, 5 Fungus, 6 Fruit): item = required level.\n";
out += "\tPET_FOODS = {\n";
for (const [t, m] of petFoods) {
  out += `\t\t[${t}] = {\n`;
  out += rows(ids(m), 8, (id) => `[${id}]=${m.get(id)},`).replace(/^\t\t/gm, "\t\t\t");
  out += "\t\t},\n";
}
out += "\t},\n";
out += "\t-- Each pet food's item level: a pet refuses food 15 or more levels below its own.\n";
out += "\tPET_FOOD_ILVL = {\n";
const petIds = [...petFoods.values()].flatMap((m) => [...m.keys()]).sort((a, b) => a - b);
out += rows(petIds, 8, (id) => `[${id}]=${+((sparse.get(id) || {}).ItemLevel || 0)},`);
out += "\t},\n";
out += "\t-- Bandages: item = the First Aid rank it needs. Poisons (a rogue's): item = required level.\n";
out += "\tBANDAGES = {\n";
out += rows(ids(bandages), 8, (id) => `[${id}]=${bandages.get(id)},`);
out += "\t},\n";
out += "\tPOISONS = {\n";
out += rows(ids(poisons), 8, (id) => `[${id}]=${poisons.get(id)},`);
out += "\t},\n";
// What a point of durability costs to repair (0.68.0, the Spirit Healer's cost): DurabilityCosts by item level, the
// copper per point for weapon subclasses 0-20 then armor subclasses 0-7, and DurabilityQuality's multiplier, row
// (quality + 1) * 2 as the server reads it (VMaNGOS Player::DurabilityRepair).
const WEAPON_COLS = 21, ARMOR_COLS = 8;
const costCols = [...Array(WEAPON_COLS).keys()].map((i) => "WeaponSubClassCost_" + i).concat([...Array(ARMOR_COLS).keys()].map((i) => "ArmorSubClassCost_" + i));
const durCosts = table("DurabilityCosts", ["ID", ...costCols]).map((r) => [+r.ID, costCols.map((c) => +r[c] || 0)]).sort((a, b) => a[0] - b[0]);
const durQuality = new Map(table("DurabilityQuality", ["ID", "Data"]).map((r) => [+r.ID, r.Data]));
if (durCosts.length < 60) throw new Error("DurabilityCosts has " + durCosts.length + " item levels: its shape changed");
out += "\t-- The reagents a vendor sells (cmangos classic-db, GPL-3.0): Reagent Economy, a Legacy talent, frees them.\n";
out += "\tSOLD = { " + [...sold].sort((a, b) => a - b).map((id) => `[${id}] = true`).join(", ") + " },\n";
out += "\t-- Repairs: per item level, the copper a point of durability costs before quality, weapon subclasses 0-20 then\n";
out += "\t-- armor subclasses 0-7 (DurabilityCosts); per item quality, the multiplier (DurabilityQuality row (quality + 1) * 2).\n";
out += "\tREPAIR_COSTS = {\n";
for (const [lv, c] of durCosts) out += `\t\t[${lv}] = { ${c.join(", ")} },\n`;
out += "\t},\n";
out += "\tREPAIR_QUALITY = {\n";
const qualities = [];
for (let q = 0; q <= 7; q++) {
  const v = durQuality.get((q + 1) * 2);
  if (v === undefined) throw new Error("DurabilityQuality has no row " + (q + 1) * 2 + " (quality " + q + ")");
  qualities.push(`[${q}]=${v}`);
}
if (+durQuality.get(6) !== 1) throw new Error("DurabilityQuality row 6 (uncommon) is " + durQuality.get(6) + ", not 1: its shape changed");
out += "\t\t" + qualities.join(", ") + ",\n";
out += "\t},\n";
out += "\t-- The ammunition's English names (the fallback while the item is not cached).\n";
out += "\tAMMO_NAMES = {\n";
out += rows([...ids(arrows), ...ids(bullets)], 1, (id) => `[${id}] = ${lua(itemName(id))},`);
out += "\t},\n";
out += "}\n";
fs.mkdirSync(path.dirname(OUT), { recursive: true });
fs.writeFileSync(OUT, out);
console.log(
  `wrote ${path.relative(process.cwd(), OUT)}: ${reagents.length} reagent spells (${reagentCount} reagents), ` +
    `${drinks.size} drinks, ${foods.size} foods, ${arrows.size} arrows, ${bullets.size} bullets, ` +
    `${petCount} pet foods, ${bandages.size} bandages, ${poisons.size} poisons`
);
