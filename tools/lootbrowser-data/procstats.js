// What Forever's "Chance on hit:" weapons give on average, for Loot Browser's Upgrades tab (gen-upgrades.js writes
// it as TabUpgrades.lua's `proc`). Owner, 2026-12-17: "we should try to account for proc on hit effects a little
// right?" A proc is turned into what it gives over a fight, so Upgrades.lua can weigh it with the spec's weights:
//   dps     damage a second: the proc's damage (direct, drain, damage over time, and a spell it triggers) times
//           the procs a minute, over 60
//   haste   melee haste in percent, averaged: a haste buff times its uptime, and extra attacks as the share of
//           swings they add (procs a minute x attacks x the weapon's speed / 60)
//   str, agi, sta, int, spi, ap, rap, sd, heal, sdFire.., critp: a buff on the wielder times its uptime
//   ppm     the procs a minute used
// Uptime of a buff that lasts d seconds and procs r times a minute: 1 - e^(-r d / 60) (a proc refreshes it).
//
// Sources (wago.tools CSVs in killvalue-data's cache): Forever's ItemEffect (TriggerType 2, chance on hit) and
// ItemXItemEffect name each item's proc spell; SpellEffect gives its amounts (Forever's own: The Unstoppable Force's
// stun is Classic's, Princess Theradras' Scepter wounds for 168 where Classic's did 160, the Fiery War Axe for 262
// where Classic's did 176), SpellMisc and SpellDuration how long it lasts. The rate is not in the client's tables:
// cmangos classic-db's item_template.spellppmRate when it gives one (52 of Classic's 235 chance-on-hit spells),
// else 1 a minute. cmangos falls back to a chance of 1.8% x the weapon's speed for a main hand (1.08 a minute), 1.6%
// for an off hand, when an item has no rate; Forever's own rates are unknown.
//
// Left out (score nothing): stuns, slows, fears, silences, disarms; the target's armor, resistances or spell damage
// taken lowered; heals, mana and rage; summons; a proc on a buff's own trigger (aura 42) and "Equip: chance on hit"
// auras, which are separate (Hand of Justice); a stat lowered (a curse on the target); hit (its cap is per player).
"use strict";
const C = require("./common");

const DEFAULT_PPM = 1;
const STAT_MISC = { 0: "str", 1: "agi", 2: "sta", 3: "int", 4: "spi" };
const SCHOOL_BITS = { 2: "sdHoly", 4: "sdFire", 8: "sdNature", 16: "sdFrost", 32: "sdShadow", 64: "sdArcane" };
const ALL_MAGIC = 126;
const CASTER = 1; // ImplicitTarget 1: the wielder

// -> { procs: Map(item -> { dps, haste, str, ..., ppm, spells }), counts }
function load(build, cdb) {
  const t = (n) => C.csv(build, n);
  const col = (x, n) => {
    const j = x.head.indexOf(n);
    if (j < 0) throw new Error(`${n} is missing from a table procstats.js reads`);
    return j;
  };
  const ie = t("ItemEffect"), ix = t("ItemXItemEffect"), se = t("SpellEffect"), sm = t("SpellMisc"), sdur = t("SpellDuration"), isp = t("ItemSparse");
  const onHit = new Map();
  for (const r of ie.rows) if (+r[col(ie, "TriggerType")] === 2) onHit.set(+r[col(ie, "ID")], +r[col(ie, "SpellID")]);
  const durMs = new Map(sdur.rows.map((r) => [+r[col(sdur, "ID")], +r[col(sdur, "Duration")]]));
  const dur = new Map();
  for (const r of sm.rows) if (+r[col(sm, "DifficultyID")] === 0) dur.set(+r[col(sm, "SpellID")], durMs.get(+r[col(sm, "DurationIndex")]) || 0);
  const effects = new Map();
  const j = {};
  for (const n of ["SpellID", "DifficultyID", "EffectIndex", "Effect", "EffectAura", "EffectBasePointsF", "EffectAuraPeriod", "EffectMiscValue_0", "EffectTriggerSpell", "ImplicitTarget_0"]) j[n] = col(se, n);
  for (const r of se.rows) {
    if (+r[j.DifficultyID] !== 0) continue;
    const sp = +r[j.SpellID];
    if (!effects.has(sp)) effects.set(sp, []);
    effects.get(sp).push({ i: +r[j.EffectIndex], e: +r[j.Effect], a: +r[j.EffectAura], v: +r[j.EffectBasePointsF], per: +r[j.EffectAuraPeriod], misc: +r[j.EffectMiscValue_0], trig: +r[j.EffectTriggerSpell], tgt: +r[j.ImplicitTarget_0] });
  }
  const delay = new Map();
  for (const r of isp.rows) if (+r[col(isp, "ItemDelay")] > 0) delay.set(+r[col(isp, "ID")], +r[col(isp, "ItemDelay")]);

  // Classic's rates (and speeds for items Forever's ItemSparse lacks).
  const rate = new Map();
  const it = cdb.columns("item_template");
  for (const r of cdb.rows("item_template")) {
    const id = +r[it.entry];
    const list = [];
    for (let k = 1; k <= 5; k++) if (+r[it["spelltrigger_" + k]] === 2) list.push({ spell: +r[it["spellid_" + k]], ppm: +r[it["spellppmrate_" + k]] });
    if (list.length) rate.set(id, list);
    if (!delay.has(id) && +r[it.delay] > 0) delay.set(id, +r[it.delay]);
  }

  const counts = { items: 0, valued: 0, classicRate: 0, defaultRate: 0, skipped: {} };
  // One proc spell (and a spell it triggers, one level deep): per proc { dmg, xa, buffs: [{ k, v, d }] }.
  function spell(sp, out, depth) {
    const d = (dur.get(sp) || 0) / 1000;
    for (const x of (effects.get(sp) || []).sort((a, b) => a.i - b.i)) {
      const self = x.tgt === CASTER;
      if ((x.e === 2 || x.e === 9) && !self && x.v > 0) out.dmg += x.v; // school damage, health leech
      else if (x.e === 6 && (x.a === 3 || x.a === 53) && !self && x.v > 0 && x.per > 0 && d > 0) out.dmg += x.v * Math.floor((d * 1000) / x.per); // damage over time
      else if (x.e === 19 && x.v > 0) out.xa += x.v; // extra attacks
      else if (x.e === 64 && x.trig && depth === 0) spell(x.trig, out, 1);
      else if (x.e === 6 && self && x.v > 0 && d > 0) {
        let k = null;
        if (x.a === 29) k = x.misc === -1 ? "all" : STAT_MISC[x.misc];
        else if (x.a === 99 && x.misc === 0) k = "ap";
        else if (x.a === 124 && x.misc === 0) k = "rap";
        else if (x.a === 13) k = x.misc === ALL_MAGIC ? "sd" : SCHOOL_BITS[x.misc];
        else if (x.a === 135 && x.misc === ALL_MAGIC) k = "heal";
        else if ((x.a === 52 || x.a === 290) && x.misc === 0) k = "critp";
        else if (x.a === 319) k = "haste";
        if (k) out.buffs.push({ k, v: x.v, d });
        else out.skip.push(`aura ${x.a}`);
      } else out.skip.push(x.e === 6 ? `aura ${x.a}` : `effect ${x.e}`);
    }
  }

  const procs = new Map();
  const byItem = new Map();
  for (const r of ix.rows) {
    const sp = onHit.get(+r[col(ix, "ItemEffectID")]);
    if (!sp) continue;
    const id = +r[col(ix, "ItemID")];
    if (!byItem.has(id)) byItem.set(id, []);
    if (!byItem.get(id).includes(sp)) byItem.get(id).push(sp);
  }
  for (const [id, sps] of byItem) {
    counts.items++;
    const classic = rate.get(id) || [];
    const sum = {};
    const add = (k, v) => (sum[k] = (sum[k] || 0) + v);
    let ppmUsed = null;
    sps.forEach((sp, n) => {
      const c = classic.find((x) => x.spell === sp) || (classic.length === sps.length ? classic[n] : null);
      const ppm = c && c.ppm > 0 ? c.ppm : DEFAULT_PPM;
      if (c && c.ppm > 0) counts.classicRate++;
      else counts.defaultRate++;
      ppmUsed = ppmUsed === null ? ppm : Math.max(ppmUsed, ppm);
      const out = { dmg: 0, xa: 0, buffs: [], skip: [] };
      spell(sp, out, 0);
      for (const s of out.skip) counts.skipped[s] = (counts.skipped[s] || 0) + 1;
      if (out.dmg > 0) add("dps", (ppm * out.dmg) / 60);
      if (out.xa > 0 && delay.has(id)) add("haste", ((ppm * out.xa * (delay.get(id) / 1000)) / 60) * 100);
      for (const b of out.buffs) {
        const up = 1 - Math.exp((-ppm * b.d) / 60);
        if (b.k === "all") for (const k of Object.values(STAT_MISC)) add(k, b.v * up);
        else add(b.k, b.v * up);
      }
    });
    if (Object.keys(sum).length) {
      sum.ppm = ppmUsed;
      sum.spells = sps;
      procs.set(id, sum);
      counts.valued++;
    }
  }
  return { procs, counts };
}

module.exports = { load, DEFAULT_PPM };
