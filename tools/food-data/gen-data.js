// Food Reminder data generator (Krool World Forever, feature "food").
//
// Bakes Features/FoodReminder/Data.lua from Forever's own tables:
//   BUFFS   every food buff: each spell named "Well Fed", plus
//           - what a food's use spell sets off through a periodic trigger aura (EffectAura 23, 226
//             or 227): the buff that lands after you have eaten for a few seconds. This adds Dirge's
//             Kickin' Chimaerok Chops' "Increased Stamina".
//           - a stat buff (EffectAura 29) that a food or drink sets off the moment you start
//             (Effect 64) while its use spell is the eating or drinking aura itself (EffectAura 84
//             or 85): Blessed Sunfruit, Blessed Sunfruit Juice, Windblossom Berries, Bottled Alterac
//             Spring Water. Drinks of this kind are item subclass 8 ("other"), so 8 counts here
//             too. Alcohol (Rumsey Rum) and Dragonbreath Chili buff without eating: not food buffs.
//   EATING  the use spells of buff foods: the aura while you eat one (the buff is on its way).
//   FOODS   each buff food item: its required level and English name (the client's own name wins
//           in game; this one is the fallback while the item is not cached).
//
// Food items are item class 0 (consumable), subclass 5 (food and drink), and subclass 8 for the
// eaten-or-drunk stat buffs above.
// Source: wago.tools db2 CSVs for the given build, cached in tools/killvalue-data/cache/<build>
// (git-ignored, shared with the other generators).
//
// Usage:  node tools\food-data\gen-data.js <build>      e.g. 1.60.1.71139
// run.js fails until the build here matches the API allowlist's, like Skill-Up's data.
"use strict";
const fs = require("fs");
const path = require("path");
const { execFileSync } = require("child_process");

const build = process.argv[2];
if (!/^\d+\.\d+\.\d+\.\d+$/.test(build || "")) {
  console.error("usage: node gen-data.js <build>   (e.g. 1.60.1.71139)");
  process.exit(1);
}
const OUT = path.join(__dirname, "..", "..", "KroolWorldForever", "Features", "FoodReminder", "Data.lua");
const dir = path.join(__dirname, "..", "killvalue-data", "cache", build);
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
  const file = path.join(dir, name + ".csv");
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
const sparse = new Map(table("ItemSparse", ["ID", "Display_lang", "RequiredLevel"]).map((r) => [+r.ID, r]));
const itemEffect = new Map(table("ItemEffect", ["ID", "SpellID", "TriggerType"]).map((r) => [+r.ID, r]));
const effects = new Map();
for (const r of table("SpellEffect", ["SpellID", "Effect", "EffectAura", "EffectTriggerSpell"])) {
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

const WELL_FED = "Well Fed";
const buffs = new Map(); // spell -> name
for (const [id, name] of spellName) if (name === WELL_FED) buffs.set(id, name);
const namedWellFed = buffs.size;

const APPLY_AURA = 6;
const TRIGGER_SPELL = 64;
const TRIGGER_AURAS = new Set([23, 226, 227]); // periodic trigger spell, periodic dummy, trigger with a value
const EAT_AURAS = new Set([84, 85]); // health and mana regen: the eating and drinking auras
const MOD_STAT = 29;
const applies = (spell, aura) => (effects.get(spell) || []).some((e) => +e.Effect === APPLY_AURA && +e.EffectAura === aura);
const foods = new Map(); // item -> { level, name, buff }
const eating = new Set();
const food = table("Item", ["ID", "ClassID", "SubclassID"]).filter((r) => r.ClassID === "0" && (r.SubclassID === "5" || r.SubclassID === "8"));
for (const it of food) {
  const id = +it.ID;
  for (const s of useSpells.get(id) || []) {
    const effs = effects.get(s) || [];
    const eats = effs.some((e) => +e.Effect === APPLY_AURA && EAT_AURAS.has(+e.EffectAura));
    let buff = 0;
    for (const e of effs) {
      const t = +e.EffectTriggerSpell;
      if (t <= 0) continue;
      const later = it.SubclassID === "5" && +e.Effect === APPLY_AURA && TRIGGER_AURAS.has(+e.EffectAura);
      const atOnce = eats && +e.Effect === TRIGGER_SPELL && applies(t, MOD_STAT);
      if (later || atOnce) {
        buff = t;
        if (!buffs.has(t)) buffs.set(t, spellName.get(t) || "?");
      }
    }
    const sp = sparse.get(id);
    if (buff && sp && sp.Display_lang) {
      foods.set(id, { level: sp ? +sp.RequiredLevel || 0 : 0, name: sp ? sp.Display_lang : "", buff });
      eating.add(s);
    }
  }
}
if (namedWellFed < 10 || foods.size < 30) {
  throw new Error(`only ${namedWellFed} Well Fed spells and ${foods.size} buff foods: wrong tables?`);
}

const lua = (s) => '"' + String(s).replace(/\\/g, "\\\\").replace(/"/g, '\\"') + '"';
const ids = (set) => [...set].sort((a, b) => a - b);
function rows(list, per, fmt) {
  let out = "";
  for (let i = 0; i < list.length; i += per) out += "\t\t" + list.slice(i, i + per).map(fmt).join(" ") + "\n";
  return out;
}

let out = "";
out += "-- Generated by tools/food-data/gen-data.js from Forever's tables (wago.tools, build " + build + ").\n";
out += "-- Do not edit; rerun the generator when a new build drops.\n\n";
out += "local _, root = ...\n";
out += 'local ns = root.Feature("food")\n\n';
out += "ns.Data = {\n";
out += '\tbuild = "' + build + '",\n';
out += "\t-- Every food buff: the \"Well Fed\" spells and what else a food sets off after a few seconds.\n";
out += "\tBUFFS = {\n";
out += rows(ids(buffs.keys()), 1, (id) => `[${id}] = ${lua(buffs.get(id))},`);
out += "\t},\n";
out += "\t-- A spell whose name the client gives back localized: every Well Fed buff shares it.\n";
out += "\tWELL_FED = " + Math.min(...[...buffs].filter(([, n]) => n === WELL_FED).map(([id]) => id)) + ",\n";
out += "\t-- The aura while you eat a buff food: the buff is on its way.\n";
out += "\tEATING = {\n";
out += rows(ids(eating), 10, (id) => `[${id}]=1,`);
out += "\t},\n";
out += "\t-- Buff foods: required level and English name (the fallback while the item is not cached).\n";
out += "\tFOODS = {\n";
out += rows(ids(foods.keys()), 1, (id) => `[${id}] = { ${foods.get(id).level}, ${lua(foods.get(id).name)} },`);
out += "\t},\n";
out += "}\n";
fs.writeFileSync(OUT, out);
console.log(
  `wrote ${path.relative(process.cwd(), OUT)}: ${buffs.size} buffs (${namedWellFed} named Well Fed), ` +
    `${foods.size} buff foods, ${eating.size} eating spells`
);
for (const [id, n] of buffs) if (n !== WELL_FED) console.log(`  also a food buff: ${id} ${n}`);
