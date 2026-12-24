// The client's item sets and their bonuses, for gen-sets.js (the Sets tab) and gen-upgrades.js (what a swap does to
// the set you wear: Upgrades.lua's SetSwap).
//
//   const B = require("./setbonus").load(build);
//   B.creditLine                  // ForeverDB's own first line, which a file built from this must keep
//   B.sets                        // [{ id, name, kind, mask, side, level, pieces: [{ id, inv, where }] }]
//   B.where                       // ForeverDB's list of sources, by a piece's where - 1
//   B.bonuses                     // Map set id -> [{ n: pieces, text, stats: { sd: 18, heal: 18 } or null }]
//
// Source: ForeverDB (GPL-3.0 with an attribution term), cache/foreverdb/ForeverDB/Data/GearSets.lua and
// GearSetBonus.lua, "each set's bonuses as the Forever client words them". Read as text, never run.
//
// stats: a bonus that is a flat stat you always have, in TabUpgrades.lua's keys (equipstats.js: percents stay percents,
// critp, hitp, dodgep, parryp, blockp; Upgrades.lua makes them rating). A wording counts only when the whole line
// matches; every other bonus (procs, one spell's bonus, resistances, haste, "against", "while") is null: its text is
// shown and it scores nothing, as the same words on an item do.
"use strict";
const fs = require("fs");
const path = require("path");
const C = require("./common");

const N = "(\\d+(?:\\.\\d+)?)";
const FLAT = { stamina: "sta", strength: "str", agility: "agi", intellect: "int", spirit: "spi", armor: "armor", defense: "def", "attack power": "ap" };
const SCHOOL = { arcane: "sdArcane", fire: "sdFire", frost: "sdFrost", holy: "sdHoly", nature: "sdNature", shadow: "sdShadow" };
const NAMES = Object.keys(FLAT).join("|");
const WORDINGS = [
  [`\\+${N} (${NAMES})`, (m) => ({ [FLAT[m[2]]]: m[1] })],
  [`increases (?:your )?(${NAMES}) by ${N}`, (m) => ({ [FLAT[m[1]]]: m[2] })],
  [`increases attack power by ${N} for both you and your pet`, (m) => ({ ap: m[1] })],
  [`increased defense \\+${N}`, (m) => ({ def: m[1] })],
  [`increases damage and healing done by magical spells and effects by up to ${N}`, (m) => ({ sd: m[1], heal: m[1] })],
  [`increases healing done by up to ${N} and damage done by up to ${N} for all magical spells and effects`, (m) => ({ heal: m[1], sd: m[2] })],
  [`increases healing done by spells and effects by up to ${N} and damage done by spells and effects by up to ${N}`, (m) => ({ heal: m[1], sd: m[2] })],
  [`increases healing done by spells and effects by up to ${N}`, (m) => ({ heal: m[1] })],
  [`increases damage done by (${Object.keys(SCHOOL).join("|")}) spells and effects by up to ${N}`, (m) => ({ [SCHOOL[m[1]]]: m[2] })],
  [`restores ${N} mana per 5 sec`, (m) => ({ mp5: m[1] })],
  [`restores ${N} health per 5 sec`, (m) => ({ hp5: m[1] })],
  [`increases the block value of your shield by ${N}`, (m) => ({ bv: m[1] })],
  [`improves your chance to get a critical strike(?: with (?:melee attacks|spells|melee and ranged attacks))? by ${N}%`, (m) => ({ critp: m[1] })],
  [`improves your chance to hit(?: with spells)? by ${N}%`, (m) => ({ hitp: m[1] })],
  [`increases your chance to dodge an attack by ${N}%`, (m) => ({ dodgep: m[1] })],
  [`increases your chance to parry an attack by ${N}%`, (m) => ({ parryp: m[1] })],
  [`increases your chance to block attacks with a shield by ${N}%`, (m) => ({ blockp: m[1] })],
].map(([re, get]) => [new RegExp("^" + re + "\\.?$"), get]);

function statsOf(text) {
  const t = text.toLowerCase().replace(/\s+/g, " ").trim();
  for (const [re, get] of WORDINGS) {
    const m = t.match(re);
    if (m) return Object.fromEntries(Object.entries(get(m)).map(([k, v]) => [k, +v]));
  }
  return null;
}

function load(build) {
  const dir = path.join(C.paths(build).SRC, "foreverdb", "ForeverDB", "Data");
  const gs = fs.readFileSync(path.join(dir, "GearSets.lua"), "utf8");
  const gb = fs.readFileSync(path.join(dir, "GearSetBonus.lua"), "utf8");
  const creditLine = gs.split(/\r?\n/)[0];
  if (!creditLine.startsWith("-- Data: ForeverDB.net (https://foreverdb.net)")) throw new Error("GearSets.lua's first line is not ForeverDB's credit line any more");
  // ForeverDB extracts a build some days after it ships (0.91.0 carried 71346 on the day 71427 went live), so an
  // older export is taken with a warning, as gen-trainers.js takes its Recipes.lua; the file keeps ForeverDB's own
  // credit line, which names the build its sets came from. A newer one means the wrong build was asked for.
  const fdb = (creditLine.match(/build (\d+(?:\.\d+)*)/) || [])[1];
  const num = (b) => +String(b).split(".").pop();
  if (!fdb) throw new Error("GearSets.lua's credit line names no build: " + creditLine);
  if (num(fdb) > num(build)) throw new Error(`GearSets.lua is for a newer build (${fdb}) than ${build}: ${creditLine}`);
  if (fdb !== build) console.warn(`ForeverDB's GearSets.lua is for build ${fdb}, not ${build}: its sets are used, and the file says so`);

  const body = gs.slice(gs.indexOf("ns.gearSets="));
  if (body.includes("\\")) throw new Error("GearSets.lua holds an escape this reader does not know");
  const whereAt = body.indexOf(",where={");
  if (whereAt < 0) throw new Error("GearSets.lua has no where list");
  const where = [...body.slice(whereAt).matchAll(/"([^"]*)"/g)].map((m) => m[1]);
  const sets = [];
  for (const m of body.slice(0, whereAt).matchAll(/\{(\d+),"([^"]*)","(\w+)",(\d+),"(\w*)",(\d+),\{([\d,]*)\}\}/g)) {
    const f = m[7] === "" ? [] : m[7].split(",").map(Number);
    if (f.length % 3) throw new Error("set " + m[1] + " pieces are not item, slot, source triples");
    const pieces = [];
    for (let i = 0; i < f.length; i += 3) pieces.push({ id: f[i], inv: f[i + 1], where: f[i + 2] });
    sets.push({ id: +m[1], name: m[2], kind: m[3], mask: +m[4], side: m[5], level: +m[6], pieces });
  }
  const opened = (body.slice(0, whereAt).match(/\{\d+,"/g) || []).length;
  if (sets.length !== opened || sets.length < 200) throw new Error(`read ${sets.length} sets of ${opened}`);

  const bonuses = new Map();
  for (const m of gb.matchAll(/\[(\d+)\]=\{((?:\{\d+,"(?:[^"\\]|\\.)*"\},?)+)\}/g)) {
    const list = [];
    for (const b of m[2].matchAll(/\{(\d+),"((?:[^"\\]|\\.)*)"\}/g)) {
      // The client leaves a number it computes as "?" ("absorbing ? damage"): say so in words.
      const text = b[2].replace(/\\(.)/g, "$1").replace(/ \? /g, " an unknown amount of ");
      if (text.includes("?")) throw new Error(`set ${m[1]}'s bonus holds a "?" this reader does not know: ${text}`);
      list.push({ n: +b[1], text, stats: statsOf(text) });
    }
    bonuses.set(+m[1], list);
  }
  if (bonuses.size < 150) throw new Error("only " + bonuses.size + " bonus lists read");
  return { creditLine, sets, where, bonuses };
}

module.exports = { load, statsOf };
