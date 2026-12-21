// What every creature is immune to, from VMaNGOS's world database (vmangos.js), one letter each. Shared by
// gen-immune.js (Kill Value's open-world creatures) and tools/lootbrowser-data/gen-data.js (Loot Browser's
// bosses and rares), since 0.66.0. Before that Kill Value read cmangos classic-db's masks, which Forever
// disproved both ways (owner, 2026-12-21: Rend did not land on Skeletal Mages; Shadowfang Keep's ghosts bled).
//
// From creature_template's row for the latest patch (VMaNGOS keeps one per content patch):
// - school_immune_mask: bit n is school n (0 physical ... 6 arcane);
// - mechanic_immune_mask: bit n-1 is mechanic n (SpellDefines.h Mechanics, the same ids as classic-db's);
// - immunity_flags (CreatureDefines.h CreatureImmunityFlags): taunt, cast slow, disease, poison, curse. Left out:
//   AOE (only totems carry it) and MOD_STAT (stat debuffs);
// - auras it always has (creature_template.auras, or a creature_addon aura on every one of its spawns) that grant
//   an immunity, read through VMaNGOS's own spell_template: aura 39 (a school mask), 41 (a dispel type), 77 (a
//   mechanic). 11 creatures (Lost Whelp's Shadow, Frostmaul Giant's Frost, Blackwing Spellbinder's magic ...).
"use strict";
const vmangos = require("./vmangos");

// Letters, in the order the tooltips list them: schools (lowercase), then mechanics and the rest (uppercase).
const SCHOOLS = [
  [0, "p"], // physical
  [1, "h"], // holy
  [2, "f"], // fire
  [3, "n"], // nature
  [4, "o"], // frost
  [5, "s"], // shadow
  [6, "a"], // arcane
];
const MECHANICS = [
  [12, "T"], // stun
  [5, "F"], // fear
  [7, "R"], // root
  [11, "W"], // snare (slow)
  [13, "Z"], // freeze
  [10, "L"], // sleep
  [14, "K"], // knockout (incapacitate)
  [30, "X"], // sapped
  [2, "D"], // disoriented
  [17, "P"], // polymorph
  [9, "S"], // silence
  [26, "I"], // interrupt
  [3, "A"], // disarm
  [15, "B"], // bleed
  [18, "N"], // banish
  [20, "H"], // shackle
  [23, "U"], // turn (Turn Undead)
  [24, "O"], // horror
  [1, "C"], // charm
];
const FLAGS = [
  [0x02, "G"], // CREATURE_IMMUNITY_TAUNT
  [0x08, "M"], // CREATURE_IMMUNITY_MOD_CAST_SPEED (Curse of Tongues, Mind-numbing Poison)
  [0x10, "V"], // CREATURE_IMMUNITY_DISEASE
  [0x20, "Q"], // CREATURE_IMMUNITY_POISON
  [0x40, "Y"], // CREATURE_IMMUNITY_CURSE
];
const DISPELS = { 2: "Y", 3: "V", 4: "Q" }; // aura 41's dispel types: curse, disease, poison
const ORDER = "phfnosa" + "TFRWZLKXDPSIMAGBQVYNHUOC";
const MECHANIC_LETTER = new Map(MECHANICS);

// Latest row per key: rows of one table, keyed by keyCol, the highest verCol kept.
function latest(db, table, keyCol, verCol) {
  const c = db.columns(table);
  const best = new Map();
  for (const r of db.rows(table)) {
    const k = +r[c[keyCol]];
    const v = +r[c[verCol]];
    const b = best.get(k);
    if (!b || v > b.v) best.set(k, { v, r });
  }
  return { c, best };
}

function build() {
  const db = vmangos.load();

  // Immunity auras: spell -> letters.
  const st = latest(db, "spell_template", "entry", "build");
  const auraLetters = new Map();
  for (const [spell, { r }] of st.best) {
    let s = "";
    for (let i = 1; i <= 3; i++) {
      if (+r[st.c["effect" + i]] !== 6) continue; // SPELL_EFFECT_APPLY_AURA
      const aura = +r[st.c["effectapplyauraname" + i]];
      const misc = +r[st.c["effectmiscvalue" + i]];
      if (aura === 39) for (const [bit, ch] of SCHOOLS) { if (misc & (1 << bit)) s += ch; }
      else if (aura === 41 && DISPELS[misc]) s += DISPELS[misc];
      else if (aura === 77 && MECHANIC_LETTER.has(misc)) s += MECHANIC_LETTER.get(misc);
    }
    if (s) auraLetters.set(spell, s);
  }
  if (auraLetters.size < 20) throw new Error("only " + auraLetters.size + " immunity auras in spell_template: the dump changed?");

  // Spawns: the maps each creature is placed in, and each one's spawn count (for spawn auras).
  const cr = db.columns("creature");
  const spawnMaps = new Map();
  const guidOf = new Map();
  const spawnCount = new Map();
  for (const r of db.rows("creature")) {
    const map = +r[cr.map];
    for (const col of ["id", "id2", "id3", "id4", "id5"]) {
      const id = +r[cr[col]];
      if (!id) continue;
      if (!spawnMaps.has(id)) spawnMaps.set(id, new Set());
      spawnMaps.get(id).add(map);
    }
    const id = +r[cr.id];
    guidOf.set(+r[cr.guid], id);
    spawnCount.set(id, (spawnCount.get(id) || 0) + 1);
  }
  // Auras every spawn of a creature carries count as its own.
  const ad = latest(db, "creature_addon", "guid", "patch");
  const spawnAura = new Map(); // id -> Map(spell -> spawns carrying it)
  for (const [guid, { r }] of ad.best) {
    const id = guidOf.get(guid);
    if (!id) continue;
    for (const a of String(r[ad.c.auras] || "").split(/\s+/)) {
      if (!auraLetters.has(+a)) continue;
      if (!spawnAura.has(id)) spawnAura.set(id, new Map());
      const m = spawnAura.get(id);
      m.set(+a, (m.get(+a) || 0) + 1);
    }
  }

  const ct = latest(db, "creature_template", "entry", "patch");
  const letters = new Map();
  const names = new Map();
  const tally = {};
  for (const [id, { r }] of ct.best) {
    names.set(id, r[ct.c.name]);
    const mech = +r[ct.c.mechanic_immune_mask];
    const school = +r[ct.c.school_immune_mask];
    const flags = +r[ct.c.immunity_flags];
    let s = "";
    for (const [bit, ch] of SCHOOLS) if (school & (1 << bit)) s += ch;
    for (const [m, ch] of MECHANICS) if (mech & (1 << (m - 1))) s += ch;
    for (const [bit, ch] of FLAGS) if (flags & bit) s += ch;
    for (const a of String(r[ct.c.auras] || "").split(/\s+/)) s += auraLetters.get(+a) || "";
    for (const [spell, n] of spawnAura.get(id) || []) if (n === spawnCount.get(id)) s += auraLetters.get(spell);
    const set = new Set(s);
    const out = [...ORDER].filter((ch) => set.has(ch)).join("");
    if (!out) continue;
    letters.set(id, out);
    for (const ch of out) tally[ch] = (tally[ch] || 0) + 1;
  }

  // What the owner saw in Forever (2026-12-21), and the poison rows classic-db had: a dump that loses these
  // is not the one this was checked against.
  const want = [
    [203, "B", true, "Skeletal Mage bleed-immune (Rend did not land)"],
    [3873, "B", false, "Tormented Officer bleedable"],
    [3875, "B", false, "Haunted Servitor bleedable"],
    [3877, "B", false, "Wailing Guardsman bleedable"],
    [5850, "Q", true, "Blazing Elemental poison-immune"],
    [1043, "s", true, "Lost Whelp Shadow-immune (an aura)"],
  ];
  for (const [id, ch, yes, what] of want) {
    if ((letters.get(id) || "").includes(ch) !== yes) throw new Error("VMaNGOS dump no longer says: " + what);
  }
  return { letters, names, spawnMaps, tally, sourceName: vmangos.sourceName() };
}

module.exports = { build, ORDER };
