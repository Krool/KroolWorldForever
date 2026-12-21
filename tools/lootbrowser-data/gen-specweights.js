// Loot Browser's spec weights (Upgrades: "From Your Talents" and a row per spec): what a point of each stat is
// worth to each talent tree of each class, from WoWSims for Forever (https://github.com/wowsims/forever, MIT,
// Copyright (c) 2022 wowsims team). Owner, 2026-12-13: "looks at dominant tree and uses ... consensus best stat
// priorities for classes ... weighting for each stat that comes from whatevers considered top dps or top healing or
// top tank". Icy Veins and Wowhead are never a source (their terms forbid bulk copying; repo CLAUDE.md).
//
//   node gen-specweights.js <wowsims/forever commit>
//
// Downloads the spec preset files at that commit into cache/wowsims-<commit>/ (git-ignored), reads every
// makePresetEpWeights(...) block (and the feral files' Stats.fromMap tables), and writes
// KroolWorldForever/Features/LootBrowser/SpecWeights.lua. Pin the commit: the repo changes daily and so do the numbers.
//
// Forever's trees are the classic ones in the classic order (TraitNodeGroupDisplayInfo's OrderIndex 0-2 against
// SkillLine at build 71309: Shaman 375 Elemental Combat, 373 Enhancement, 374 Restoration; Druid 574, 134, 573;
// Hunter 50, 163, 51; Paladin 594, 267, 184; Rogue 253, 38, 39; Mage 237, 8, 6; Priest 613, 56, 78; Warlock 355,
// 354, 593; Warrior 26, 256, 257). TREES below follows that order.
//
// Each spec's weights are divided by its reference stat's (the unit a gain is counted in): Attack Power for melee,
// Agility for hunters, Spell Damage for casters, Healing for healers, Stamina for tanks. Upgrades reads 18 stats
// (health per 5, block value and expertise since 0.65.0: owner, 2026-12-21, "i feel like i should get some weight to
// hp per 5 on protection warrior"); the rest the sim weighs are listed per spec as not counted (haste is on 4 of
// Forever's items, armor penetration on none; ItemSparse 71427). Spell penetration stays out: the sim's raid boss
// resists, so it weighs a point at up to 2.49 spell damage (Shadow), and the mobs a player levels on mostly do not.

"use strict";
const fs = require("fs");
const path = require("path");

const commit = process.argv[2];
if (!commit || !/^[0-9a-f]{7,40}$/.test(commit)) {
  console.error("usage: node gen-specweights.js <wowsims/forever commit>");
  process.exit(1);
}
const FILES = [
  "druid/balance/presets.ts", "druid/feral_ep.ts", "druid/feralbear/ep.ts", "hunter/dps/presets.ts",
  "paladin/retribution/presets.ts", "priest/dps/presets.ts", "priest/healer/presets.ts", "rogue/dps/presets.ts",
  "shaman/elemental/presets.ts", "shaman/enhancement/presets.ts", "warrior/dps/presets.ts",
  "warrior/protection/presets.ts",
];
const cacheDir = path.join(__dirname, "cache", "wowsims-" + commit);
const out = path.join(__dirname, "..", "..", "KroolWorldForever", "Features", "LootBrowser", "SpecWeights.lua");

async function load(rel) {
  const file = path.join(cacheDir, rel.replace(/\//g, "_"));
  if (fs.existsSync(file)) return fs.readFileSync(file, "utf8");
  const url = `https://raw.githubusercontent.com/wowsims/forever/${commit}/ui/specs/${rel}`;
  const res = await fetch(url);
  if (!res.ok) throw new Error(url + ": " + res.status);
  const text = await res.text();
  fs.mkdirSync(cacheDir, { recursive: true });
  fs.writeFileSync(file, text);
  return text;
}

// "<file> | <preset name>" -> { Stat: weight }. Feral's files name their tables (CatEp, HybridBearEp, BearEp).
function presets(rel, text) {
  const found = {};
  const stats = (body) => {
    const w = {};
    for (const m of body.matchAll(/\[(?:Stat|PseudoStat)\.(\w+)\]\s*:\s*(-?[\d.]+)/g)) w[m[1].replace(/^(Pseudo)?Stat/, "")] = Number(m[2]);
    return w;
  };
  for (const m of text.matchAll(/makePresetEpWeights\(\s*'([^']+)'\s*,\s*Stats\.fromMap\(([\s\S]*?)\)\s*,?\s*\);/g)) found[rel + " | " + m[1]] = stats(m[2]);
  for (const m of text.matchAll(/(?:export )?const (\w+) = Stats\.fromMap\(([\s\S]*?)\)\s*;/g)) found[rel + " | " + m[1]] = stats(m[2]);
  return found;
}

// The sim's stats -> Upgrades' (Upgrades.lua STATS). dpsOff and dpsRanged: weapon damage in those hands.
const MAP = {
  Strength: "str", Agility: "agi", Stamina: "sta", Intellect: "int", Spirit: "spi", AttackPower: "ap",
  SpellDamage: "sd", HealingPower: "heal", MP5: "mp5", HitRating: "hit", CritRating: "crit", DefenseRating: "def",
  DodgeRating: "avoid", Armor: "armor", MainHandDps: "dps", OffHandDps: "dpsOff", RangedDps: "dpsRanged",
  HP5: "hp5", BlockValue: "bv", ExpertiseRating: "exp",
  // One school's spell damage, in the same units as Spell Damage (Elemental: Fire 0.31 + Nature 0.69 = Spell
  // Damage 1). Upgrades reads them from "Increases damage done by Fire spells ..." lines.
  ArcaneDamage: "sdArcane", FireDamage: "sdFire", FrostDamage: "sdFrost", HolyDamage: "sdHoly",
  NatureDamage: "sdNature", ShadowDamage: "sdShadow",
};
const SCHOOL_KEYS = ["sdArcane", "sdFire", "sdFrost", "sdHoly", "sdNature", "sdShadow"];
// The specs whose weights are borrowed (the caster average has no schools): the schools their spells are, each
// at a full point of spell damage. A Fire mage's nukes are Fire, a Frost mage's Frost; Affliction and Demonology
// cast Shadow; Destruction Shadow Bolt and its Fire spells. Owner's report, 2026-12-13: Shadoweave Mask's Shadow
// damage counted for a Shaman.
const HAND_SCHOOLS = {
  arcane: ["sdArcane"], fire: ["sdFire"], frost: ["sdFrost"],
  affliction: ["sdShadow"], demonology: ["sdShadow"], destruction: ["sdShadow", "sdFire"],
};
// Weighed by the sim, not read by Upgrades: said in the spec's tooltip.
const NOT_READ = {
  HasteRating: "haste", ArmorPenetration: "armor penetration", SpellPiercing: "spell penetration",
  FeralCombatSkill: "feral combat skill", PhysicalDamage: "weapon damage bonuses",
};
const UNIT = { ap: "Attack Power", agi: "Agility", sd: "Spell Damage", heal: "Healing", sta: "Stamina" };

// Turns a sim preset into Upgrades' weights: { w, skip, schoolNote }.
function convert(sim, unit, hunter) {
  const w = {};
  const skip = [];
  for (const [k, v] of Object.entries(sim)) {
    if (MAP[k]) w[MAP[k]] = (w[MAP[k]] || 0) + v;
    else if (k === "RangedAttackPower" && hunter) w.ap = (w.ap || 0) + v; // Upgrades counts a hunter's ranged AP as AP
    else if (NOT_READ[k] && v > 0 && !skip.includes(NOT_READ[k])) skip.push(NOT_READ[k]);
  }
  // Parry and block ratings are one stat here (Dodge, Parry, Block); dodge's weight stands for it.
  const ref = w[unit];
  if (!(ref > 0)) throw new Error("reference stat " + unit + " has no weight");
  const r = {};
  for (const [k, v] of Object.entries(w)) {
    const n = Math.round((v / ref) * 1000) / 1000;
    if (n !== 0) r[k] = n;
  }
  if ((r.dpsOff || r.dpsRanged) && !r.dps) r.dps = 0; // Score finds weapon damage by its "dps" key
  return { w: r, skip };
}

function average(list, keys) {
  const w = {};
  for (const k of keys) w[k] = list.reduce((s, p) => s + (p[k] || 0), 0) / list.length;
  return w;
}

(async () => {
  const all = {};
  for (const rel of FILES) Object.assign(all, presets(rel, await load(rel)));
  const P = (rel, name) => {
    const p = all[rel + " | " + name];
    if (!p) throw new Error("no preset " + name + " in " + rel + " (found: " + Object.keys(all).filter((k) => k.startsWith(rel)).join(", ") + ")");
    return p;
  };
  const bear = P("druid/feralbear/ep.ts", "BearEp");
  const cat = P("druid/feral_ep.ts", "CatEp");
  const casters = [P("druid/balance/presets.ts", "Pre-BiS"), P("shaman/elemental/presets.ts", "Default"), P("priest/dps/presets.ts", "Shadow")];
  const healers = [P("priest/healer/presets.ts", "Disc Single-Target"), P("priest/healer/presets.ts", "Holy Single-Target")];
  const caster = average(casters, ["Intellect", "Spirit", "SpellDamage", "HitRating", "CritRating", "MP5"]);
  const healer = average(healers, ["HealingPower", "Intellect", "Spirit", "CritRating", "MP5", "HasteRating"]);
  const HANDSET = "Its weights were set by hand in WoWSims, not measured by its healing sim.";
  const CASTER = (cls) => `WoWSims has no ${cls} weights yet: these are the other casters' (Balance, Elemental and Shadow Priest), averaged.`;
  const HEALER = (cls) => `WoWSims has no ${cls} weights yet: these are the priests' single-target healing weights (Discipline and Holy), averaged, which were set by hand.`;

  // key -> [name, role, unit, sim preset, from text, note, two-hander preset?]
  const S = {
    arms: ["Arms", "Damage", "ap", P("warrior/dps/presets.ts", "Pre-BiS - Arms"), "WoWSims' Pre-BiS Arms weights."],
    fury: ["Fury", "Damage", "ap", P("warrior/dps/presets.ts", "Pre-BiS - Fury"), "WoWSims' Pre-BiS Fury weights (dual wield).", null, P("warrior/dps/presets.ts", "Pre-BiS - Fury 2H")],
    protwarrior: ["Protection", "Tank", "sta", P("warrior/protection/presets.ts", "Pre-BiS - Balanced"), "WoWSims' Pre-BiS Protection weights (Balanced: threat and survival)."],
    holypaladin: ["Holy", "Healing", "heal", healer, "Healing weights.", HEALER("Holy Paladin")],
    protpaladin: ["Protection", "Tank", "sta", P("warrior/protection/presets.ts", "Pre-BiS - Balanced"), "Tank weights.", "WoWSims has no Protection Paladin weights yet: these are Protection Warrior's (Balanced)."],
    retribution: ["Retribution", "Damage", "ap", P("paladin/retribution/presets.ts", "Unsealed Wrath"), "WoWSims' Unsealed Wrath Retribution weights (its default)."],
    beastmastery: ["Beast Mastery", "Damage", "agi", P("hunter/dps/presets.ts", "Turret"), "WoWSims' Turret hunter weights (its BM, MM and Survival builds on the ranged set)."],
    marksmanship: ["Marksmanship", "Damage", "agi", P("hunter/dps/presets.ts", "Turret"), "WoWSims' Turret hunter weights (measured on its Marksmanship build)."],
    survival: ["Survival", "Damage", "agi", P("hunter/dps/presets.ts", "Weave"), "WoWSims' Weave hunter weights (measured on its Survival weave build; its default)."],
    assassination: ["Assassination", "Damage", "ap", P("rogue/dps/presets.ts", "Assassination"), "WoWSims' Assassination weights."],
    combat: ["Combat", "Damage", "ap", P("rogue/dps/presets.ts", "Combat Sinister"), "WoWSims' Combat (Sinister Strike) weights, its default."],
    subtlety: ["Subtlety", "Damage", "ap", P("rogue/dps/presets.ts", "Subtlety"), "WoWSims' Subtlety weights."],
    arcane: ["Arcane", "Damage", "sd", caster, "Caster weights.", CASTER("Mage")],
    fire: ["Fire", "Damage", "sd", caster, "Caster weights.", CASTER("Mage")],
    frost: ["Frost", "Damage", "sd", caster, "Caster weights.", CASTER("Mage")],
    discipline: ["Discipline", "Healing", "heal", P("priest/healer/presets.ts", "Disc Single-Target"), "WoWSims' Discipline single-target healing weights.", HANDSET],
    holypriest: ["Holy", "Healing", "heal", P("priest/healer/presets.ts", "Holy Single-Target"), "WoWSims' Holy single-target healing weights.", HANDSET],
    shadow: ["Shadow", "Damage", "sd", P("priest/dps/presets.ts", "Shadow"), "WoWSims' Shadow weights."],
    elemental: ["Elemental", "Damage", "sd", P("shaman/elemental/presets.ts", "Default"), "WoWSims' Elemental weights."],
    enhancement: ["Enhancement", "Damage", "ap", P("shaman/enhancement/presets.ts", "Pre-BiS"), "WoWSims' Pre-BiS Enhancement weights."],
    restoshaman: ["Restoration", "Healing", "heal", healer, "Healing weights.", HEALER("Restoration Shaman")],
    affliction: ["Affliction", "Damage", "sd", caster, "Caster weights.", CASTER("Warlock")],
    demonology: ["Demonology", "Damage", "sd", caster, "Caster weights.", CASTER("Warlock")],
    destruction: ["Destruction", "Damage", "sd", caster, "Caster weights.", CASTER("Warlock")],
    balance: ["Balance", "Damage", "sd", P("druid/balance/presets.ts", "Pre-BiS"), "WoWSims' Pre-BiS Balance weights."],
    feralcat: ["Feral Cat", "Damage", "ap", cat, "WoWSims' Feral Cat weights."],
    feralbear: ["Feral Bear", "Tank", "sta", bear, "WoWSims' Feral Bear weights."],
    restodruid: ["Restoration", "Healing", "heal", healer, "Healing weights.", HEALER("Restoration Druid")],
  };
  // Each class's trees in the game's order; a tree's first spec is the one its talents pick.
  const TREES = {
    WARRIOR: [["arms"], ["fury"], ["protwarrior"]],
    PALADIN: [["holypaladin"], ["protpaladin"], ["retribution"]],
    HUNTER: [["beastmastery"], ["marksmanship"], ["survival"]],
    ROGUE: [["assassination"], ["combat"], ["subtlety"]],
    PRIEST: [["discipline"], ["holypriest"], ["shadow"]],
    SHAMAN: [["elemental"], ["enhancement"], ["restoshaman"]],
    MAGE: [["arcane"], ["fire"], ["frost"]],
    WARLOCK: [["affliction"], ["demonology"], ["destruction"]],
    DRUID: [["balance"], ["feralcat", "feralbear"], ["restodruid"]],
  };

  const lua = (s) => '"' + String(s).replace(/\\/g, "\\\\").replace(/"/g, '\\"') + '"';
  const weights = (w) => "{ " + Object.keys(w).sort().map((k) => `${k} = ${w[k]}`).join(", ") + " }";
  const lines = [];
  lines.push("-- Generated by tools/lootbrowser-data/gen-specweights.js " + commit + ". Do not edit by hand.");
  lines.push("-- What a point of each stat is worth to each talent tree, for Upgrades' weights (Upgrades.lua). From WoWSims for");
  lines.push("-- Forever (https://github.com/wowsims/forever at " + commit.slice(0, 7) + "), MIT License, Copyright (c) 2022 wowsims team.");
  lines.push("-- w: per point, in the spec's unit (its reference stat is 1); dps, dpsOff, dpsRanged: per point of weapon DPS in");
  lines.push("-- the main hand, off hand and ranged slot. skip: what the sim weighs that Upgrades does not read.");
  lines.push("");
  lines.push("local _, root = ...");
  lines.push('local ns = root.Feature("lootbrowser")');
  lines.push("");
  lines.push("ns.SpecWeights = {");
  lines.push("\tcommit = " + lua(commit.slice(0, 7)) + ",");
  lines.push("\tcredit = " + lua("Spec weights: WoWSims for Forever (https://wowsims.com/forever), MIT License, Copyright (c) 2022 wowsims team.") + ",");
  lines.push("\tclasses = {");
  for (const [cls, trees] of Object.entries(TREES)) {
    lines.push(`\t\t${cls} = { ` + trees.map((t) => "{ " + t.map(lua).join(", ") + " }").join(", ") + " },");
  }
  lines.push("\t},");
  lines.push("\tspecs = {");
  const report = [];
  for (const [key, [name, role, unit, sim, from, note, twoHand]] of Object.entries(S)) {
    const hunter = TREES.HUNTER.flat().includes(key);
    const c = convert(sim, unit, hunter);
    const parts = [`name = ${lua(name)}`, `role = ${lua(role)}`, `unit = ${lua(UNIT[unit])}`, `from = ${lua(from)}`];
    if (note) parts.push(`note = ${lua(note)}`);
    if (c.skip.length) parts.push(`skip = ${lua(c.skip.join(", "))}`);
    if (HAND_SCHOOLS[key]) {
      if (SCHOOL_KEYS.some((k) => c.w[k])) throw new Error(key + ": has measured schools and hand-set ones");
      for (const k of HAND_SCHOOLS[key]) c.w[k] = c.w.sd;
    }
    // The schools its spells are (the stats pane counts these when Spell Damage is ticked).
    const schools = SCHOOL_KEYS.filter((k) => c.w[k] > 0);
    if (schools.length) parts.push(`schools = { ${schools.map(lua).join(", ")} }`);
    parts.push(`w = ${weights(c.w)}`);
    if (twoHand) {
      const t = convert(twoHand, unit, hunter);
      parts.push(`twoHand = { from = ${lua("With a two-handed weapon: WoWSims' Pre-BiS Fury 2H weights.")}, w = ${weights(t.w)} }`);
    }
    lines.push(`\t\t${key} = { ${parts.join(", ")} },`);
    report.push(`${key.padEnd(14)} ${UNIT[unit].padEnd(13)} ${weights(c.w)}`);
  }
  lines.push("\t},");
  lines.push("}");
  fs.writeFileSync(out, lines.join("\n") + "\n");
  console.log(report.join("\n"));
  console.log(`wrote ${path.relative(process.cwd(), out)}: ${Object.keys(S).length} specs, 9 classes`);
})().catch((e) => {
  console.error(e.message);
  process.exit(1);
});
