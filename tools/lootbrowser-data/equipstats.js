// Forever's equip-effect stats per item, from its own client tables (wago.tools CSVs in killvalue-data's cache),
// for Loot Browser's Upgrades tab (gen-upgrades.js writes them, compare-equipstats.js checks them).
//
// An item's "Equip:" spells: ItemXItemEffect (item -> ItemEffect), ItemEffect.TriggerType 1 (on equip), its
// SpellID, then SpellEffect's rows for that spell (Effect 6, apply aura; EffectAura; EffectMiscValue_0;
// EffectBasePointsF). Only the auras Upgrades.lua scores are read; every other effect scores nothing, as before.
//   aura 99   attack power            -> ap       aura 124 ranged attack power -> rap (a hunter's)
//   aura 13   damage done, misc = school mask: 126 (all magic) sd, one school's bit sdArcane..sdShadow
//   aura 135  healing done, misc 126  -> heal
//   aura 85   power regen, misc 0     -> mp5      aura 30 skill, misc 95 -> def (the other skills score nothing)
//   aura 52 / 57 / 290 crit (melee and ranged / spell / all), 55 spell hit, 54 hit with ranged weapons (and, in the
//   one case that shares its shape, off hand attacks: the table cannot tell them apart) -> rhitp, a hunter's,
//   aura 49 dodge, 47 parry, 51 block  -> critp, hitp, rhitp, dodgep, parryp, blockp: PERCENT, which Upgrades.lua turns
//   into rating (its PER_PCT), so the rating per percent lives in one place.
// A spell that needs a shapeshift form (SpellShapeshift) or an area (SpellCastingRequirements.RequiredAreasID) is
// left out: Upgrades scores a stat that always applies. The party auras (Effect 35) are not the wearer's.
// Values of one stat from several effects of a spell: the largest; from several spells: the sum.
"use strict";
const C = require("./common");

const SCHOOL_BITS = { 2: "sdHoly", 4: "sdFire", 8: "sdNature", 16: "sdFrost", 32: "sdShadow", 64: "sdArcane" };
const ALL_MAGIC = 126;

// -> { stats: Map(item -> { key: value }), spells: Map(spell -> { key: value }), skipped: { form, area } }
function load(build) {
  const col = (t, n) => {
    const j = t.head.indexOf(n);
    if (j < 0) throw new Error(`${n} is missing from a table this reads`);
    return j;
  };
  const ie = C.csv(build, "ItemEffect"), ix = C.csv(build, "ItemXItemEffect"), se = C.csv(build, "SpellEffect");
  const trig = new Map();
  for (const r of ie.rows) if (+r[col(ie, "TriggerType")] === 1) trig.set(+r[col(ie, "ID")], +r[col(ie, "SpellID")]);
  const jSp = col(se, "SpellID"), jEf = col(se, "Effect"), jAu = col(se, "EffectAura"), jM = col(se, "EffectMiscValue_0"), jP = col(se, "EffectBasePointsF"), jDf = col(se, "DifficultyID");
  const gated = new Set();
  const cr = C.csv(build, "SpellCastingRequirements");
  const ss = C.csv(build, "SpellShapeshift");
  const skipped = { form: 0, area: 0 };
  const form = new Set(), area = new Set();
  for (const r of cr.rows) if (+r[col(cr, "RequiredAreasID")] !== 0) area.add(+r[col(cr, "SpellID")]);
  for (const r of ss.rows) if (+r[col(ss, "ShapeshiftMask_0")] !== 0 || +r[col(ss, "ShapeshiftMask_1")] !== 0) form.add(+r[col(ss, "SpellID")]);
  const wanted = new Set(trig.values());
  const spells = new Map();
  for (const r of se.rows) {
    const sp = +r[jSp];
    if (!wanted.has(sp) || +r[jDf] !== 0 || +r[jEf] !== 6) continue;
    const aura = +r[jAu], misc = +r[jM], v = Math.abs(+r[jP]) === +r[jP] ? +r[jP] : NaN; // a penalty is no stat
    if (!(v > 0)) continue;
    const out = spells.get(sp) || {};
    const put = (k, x) => (out[k] = Math.max(out[k] || 0, x));
    if (aura === 99 && misc === 0) put("ap", v);
    else if (aura === 124 && misc === 0) put("rap", v);
    else if (aura === 13) {
      if (misc === ALL_MAGIC) put("sd", v);
      else if (SCHOOL_BITS[misc]) put(SCHOOL_BITS[misc], v);
    } else if (aura === 135 && misc === ALL_MAGIC) put("heal", v);
    else if (aura === 85 && misc === 0) put("mp5", v);
    else if (aura === 30 && misc === 95) put("def", v);
    else if (aura === 52 && misc === 0) put("critp", v);
    else if ((aura === 57 || aura === 290) && misc === 0) put("critp", v);
    else if (aura === 54 && misc === 0) put("rhitp", v);
    else if (aura === 55 && misc === 0) put("hitp", v);
    else if (aura === 49 && misc === 0) put("dodgep", v);
    else if (aura === 47 && misc === 0) put("parryp", v);
    else if (aura === 51 && misc === 0) put("blockp", v);
    else continue;
    spells.set(sp, out);
  }
  for (const sp of [...spells.keys()]) {
    if (form.has(sp)) skipped.form++, spells.delete(sp);
    else if (area.has(sp)) skipped.area++, spells.delete(sp);
  }
  const stats = new Map();
  for (const r of ix.rows) {
    const sp = trig.get(+r[col(ix, "ItemEffectID")]);
    const s = sp && spells.get(sp);
    if (!s) continue;
    const id = +r[col(ix, "ItemID")];
    const have = stats.get(id) || {};
    for (const [k, v] of Object.entries(s)) have[k] = (have[k] || 0) + v;
    stats.set(id, have);
  }
  return { stats, spells, skipped };
}

module.exports = { load };
