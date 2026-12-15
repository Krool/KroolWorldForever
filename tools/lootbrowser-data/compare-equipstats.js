// Dev check, not shipped: what equipstats.js gives each item against what Upgrades.lua's English "Equip:" parser
// reads from the same spell's English description (Spell.csv, $s1 filled in). node compare-equipstats.js <build>
"use strict";
const C = require("./common");
const E = require("./equipstats");
const build = process.argv[2];
C.checkBuild(build, "compare-equipstats.js");
const { stats, skipped } = E.load(build);

// A port of Upgrades.lua's EquipLine, for a hunter (ranged counts), percent kept as percent: critp, hitp, ...
function english(text) {
  text = text.toLowerCase().trim();
  const N = "(\\d+\\.?\\d*)";
  const out = {};
  const add = (k, v) => (out[k] = (out[k] || 0) + +v);
  let m;
  const T = (re) => (m = text.match(new RegExp("^" + re)));
  if (T("\\+" + N + " attack power\\.")) add("ap", m[1]);
  else if (T("increases melee and ranged attack power by " + N + "\\.")) add("ap", m[1]);
  else if (T("\\+" + N + " ranged attack power\\.")) add("ap", m[1]);
  else if (T("increases damage and healing done by magical spells and effects by up to " + N + "\\.") || T("increases damage and healing done by up to " + N + " for all magical spells and effects\\.")) (add("sd", m[1]), add("heal", m[1]));
  else if (T("increases healing done by magical spells and effects by up to " + N + "\\.")) add("heal", m[1]);
  else if (T("increases damage done by magical spells and effects by up to " + N + "\\.")) add("sd", m[1]);
  else if (T("increases healing done by up to " + N + " and damage done by up to " + N + " for all magical spells and effects\\.")) (add("heal", m[1]), add("sd", m[2]));
  else if (T("increases damage done by (\\w+) spells and effects by up to " + N + "\\.")) out["sd" + m[1][0].toUpperCase() + m[1].slice(1)] = +m[2];
  else if (T("restores " + N + " mana per 5 sec\\.")) add("mp5", m[1]);
  else if (T("increased defense \\+" + N + "\\.")) add("def", m[1]);
  else if (T("improves your chance to get a critical strike by " + N + "%\\.") || T("improves your chance to get a critical strike with melee and ranged attacks by " + N + "%\\.") || T("improves your chance to get a critical strike with spells by " + N + "%\\.")) add("critp", m[1]);
  else if (T("improves your chance to hit by " + N + "%\\.") || T("improves your chance to hit with spells by " + N + "%\\.")) add("hitp", m[1]);
  else if (T("improves your chance to hit with ranged weapons by " + N + "%\\.")) add("rhitp", m[1]);
  else if (T("increases your chance to dodge an attack by " + N + "%\\.")) add("dodgep", m[1]);
  else if (T("increases your chance to parry an attack by " + N + "%\\.")) add("parryp", m[1]);
  else if (T("increases your chance to block attacks with a shield by " + N + "%\\.")) add("blockp", m[1]);
  return out;
}

const col = (t, n) => t.head.indexOf(n);
const ie = C.csv(build, "ItemEffect"), ix = C.csv(build, "ItemXItemEffect"), se = C.csv(build, "SpellEffect"), sp = C.csv(build, "Spell");
const desc = new Map();
for (const r of sp.rows) desc.set(+r[0], r[2]);
const effOf = new Map();
for (const r of se.rows) {
  if (+r[col(se, "DifficultyID")] !== 0) continue;
  const a = effOf.get(+r[col(se, "SpellID")]) || [];
  a[+r[col(se, "EffectIndex")]] = Math.abs(+r[col(se, "EffectBasePointsF")]);
  effOf.set(+r[col(se, "SpellID")], a);
}
const trig = new Map();
for (const r of ie.rows) if (+r[col(ie, "TriggerType")] === 1) trig.set(+r[0], +r[col(ie, "SpellID")]);
const fill = (sp) => (desc.get(sp) || "").replace(/\$(\d*)s(\d)/gi, (_, id, n) => (effOf.get(id ? +id : sp) || [])[+n - 1]).replace(/\$\{\$?s?(\d)\}\.1/g, "$1").replace(/\$\{[^}]*\}/g, "");
const eng = new Map();
for (const r of ix.rows) {
  const s = trig.get(+r[col(ix, "ItemEffectID")]);
  if (!s) continue;
  const id = +r[col(ix, "ItemID")];
  const e = english(fill(s));
  const have = eng.get(id) || {};
  for (const [k, v] of Object.entries(e)) have[k] = (have[k] || 0) + v;
  eng.set(id, have);
}
// A hunter reads the ranged attack power beside the melee one as the larger of the two: with equal values it adds nothing.
const fold = (o) => {
  o = { ...o };
  if (o.rap !== undefined && o.rap <= (o.ap || 0)) delete o.rap;
  return o;
};
const keyset = (o) => Object.entries(fold(o)).map(([k, v]) => k + "=" + v).sort().join(",");
const both = new Set([...stats.keys(), ...[...eng].filter(([, v]) => Object.keys(v).length).map(([k]) => k)]);
let same = 0;
const diff = [];
for (const id of both) {
  const a = keyset(stats.get(id) || {}), b = keyset(eng.get(id) || {});
  if (a === b) same++;
  else diff.push(`${id}: data [${a}]  english [${b}]`);
}
console.log(`skipped spells: ${skipped.form} by form, ${skipped.area} by area`);
console.log(`${stats.size} items with data, ${[...eng].filter(([, v]) => Object.keys(v).length).length} with English-parsed stats; ${same} agree, ${diff.length} differ`);
for (const d of diff) console.log("  " + d);
