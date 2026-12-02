// Skill-Up Odds' trainer data (Krool World Forever, feature "skillup"): who teaches each profession's
// next rank, and where they stand.
//
// Bakes Features/SkillUp/Trainers.lua from two sources:
//   - Forever's own tables (wago.tools, the given build): the rank spells (SpellEffect 44, "skill
//     step": its skill line and step, 1 Apprentice to 4 Artisan), the books that teach a rank
//     (ItemEffect), the flight masters (TaxiNodes, to name a town) and whose side an NPC is on
//     (FactionTemplate).
//   - The cmangos classic-db dump (tools/killvalue-data/classicdb.js), for what the client does not
//     hold: which NPC teaches which rank (npc_trainer, npc_trainer_template) and at what level, who
//     sells a rank's book (npc_vendor, npc_vendor_template), which quest teaches one (quest_template
//     RewSpell/RewSpellCast, and its giver in creature_questrelation), and where each NPC stands
//     (creature: map 0 or 1, never an event-only spawn).
//
//   - forever-teachers.json (beside this file), by hand: the rank teachers Forever added (Dalaran in
//     Alterac, Riverglades, Zephras Isle, Mount Hyjal...), which the classic-db cannot know. Its
//     "about" says where each fact came from.
//
// Checked on 2026-12-02 against QuestieDB's Forever data: every classic NPC here stands where
// Forever has them (within 1% of the zone map) and serves the same side. Which rank each classic
// trainer teaches is still the classic-db's; the addon also learns it from the trainer windows the
// player opens (NextRank.lua), which settles it on that account.
//
// Usage:  node tools\skillup-data\gen-trainers.js <build>      e.g. 1.60.1.71139
// run.js fails until the build here matches the API allowlist's, like Skill-Up's Data.lua.
"use strict";
const fs = require("fs");
const path = require("path");
const { execFileSync } = require("child_process");
const classicdb = require("../killvalue-data/classicdb.js");

const build = process.argv[2];
if (!/^\d+\.\d+\.\d+\.\d+$/.test(build || "")) {
  console.error("usage: node gen-trainers.js <build>   (e.g. 1.60.1.71139)");
  process.exit(1);
}
const OUT = path.join(__dirname, "..", "..", "KroolWorldForever", "Features", "SkillUp", "Trainers.lua");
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

// ------------------------------------------------------------------ Forever: the ranks

// The professions Skill-Up Odds can open, plus the gathering ones (their ranks are taught the same
// way). Riding, lockpicking, poisons and the rest have no trainer rank here.
const PROFESSIONS = new Set([129, 164, 165, 171, 182, 185, 186, 197, 202, 333, 356, 393]);
const SKILL_STEP = 44;
const RANKS = ["Apprentice", "Journeyman", "Expert", "Artisan"];

const spellName = new Map(table("SpellName", ["ID", "Name_lang"]).map((r) => [+r.ID, r.Name_lang]));
const rankOf = new Map(); // rank spell -> { line, step }
for (const r of table("SpellEffect", ["SpellID", "Effect", "EffectMiscValue_0", "EffectBasePointsF"])) {
  const line = +r.EffectMiscValue_0;
  const step = Math.round(+r.EffectBasePointsF);
  const name = spellName.get(+r.SpellID) || "";
  // Forever's own "Mining Skill" style steps carry no rank name: no trainer teaches them.
  if (+r.Effect !== SKILL_STEP || !PROFESSIONS.has(line) || !RANKS[step - 1] || !name.startsWith(RANKS[step - 1])) continue;
  rankOf.set(+r.SpellID, { line, step });
}

// Books that teach a rank: item -> rank spell. Only items the client names (ItemSparse).
const sparse = new Map(table("ItemSparse", ["ID", "Display_lang", "RequiredLevel"]).map((r) => [+r.ID, r]));
const itemEffect = new Map(table("ItemEffect", ["ID", "SpellID"]).map((r) => [+r.ID, r]));
const books = new Map();
for (const x of table("ItemXItemEffect", ["ItemID", "ItemEffectID"])) {
  const e = itemEffect.get(+x.ItemEffectID);
  if (e && rankOf.has(+e.SpellID) && sparse.has(+x.ItemID)) books.set(+x.ItemID, +e.SpellID);
}

// Whose side an NPC is on, from its faction template: "A", "H", nil for both, or "none" (hostile to
// both). Hostile is the template's enemy group or enemy list naming that side.
const ALLIANCE = { group: 2, factions: new Set([469, 1, 3, 4, 115]) };
const HORDE = { group: 4, factions: new Set([67, 2, 5, 6, 116]) };
const templates = new Map(table("FactionTemplate", ["ID", "EnemyGroup", "Enemies_0"]).map((r) => [+r.ID, r]));
function hostile(t, side) {
  if (+t.EnemyGroup & side.group) return true;
  for (let i = 0; i < 8; i++) if (side.factions.has(+t["Enemies_" + i])) return true;
  return false;
}
function sideOf(template) {
  const t = templates.get(template);
  if (!t) return undefined;
  const a = hostile(t, ALLIANCE);
  const h = hostile(t, HORDE);
  if (a && h) return "none";
  return a ? "H" : h ? "A" : undefined;
}

// Towns: the flight master within TOWN yards names the place ("Booty Bay, Stranglethorn" gives
// "Booty Bay"). Farther out the client's zone name does. A flight master is a node that serves a
// side (Flags 1 Alliance, 2 Horde); the rest are transport paths and quest flights.
const TOWN = 250;
const taxis = table("TaxiNodes", ["ID", "Name_lang", "Pos_0", "Pos_1", "ContinentID", "Flags"])
  .filter((r) => r.Name_lang && +r.Flags & 3)
  .map((r) => ({ c: +r.ContinentID, x: +r.Pos_0, y: +r.Pos_1, town: r.Name_lang.split(",")[0].trim() }));
function townAt(c, x, y) {
  let best;
  let dist = TOWN;
  for (const t of taxis) {
    if (t.c !== c) continue;
    const d = Math.hypot(t.x - x, t.y - y);
    if (d < dist) {
      best = t.town;
      dist = d;
    }
  }
  return best;
}

// ------------------------------------------------------------------ classic: who and where

const db = classicdb.load();
const cols = (t) => db.columns(t);

const npcs = new Map(); // entry -> { name, faction, trainerType, trainerTemplate, vendorTemplate }
{
  const c = cols("creature_template");
  for (const r of db.rows("creature_template")) {
    npcs.set(+r[c.entry], {
      name: r[c.name],
      faction: +r[c.faction],
      trainerType: +r[c.trainertype],
      trainerTemplate: +r[c.trainertemplateid],
      vendorTemplate: +r[c.vendortemplateid],
    });
  }
}

// Spawns: entry -> [{ c, x, y, inside }]. Event-only spawns (game_event_creature, a positive event)
// are out, and so is GM Island. An NPC inside a dungeon (Annora, Artisan Enchanting, in Uldaman)
// stands at the dungeon's entrance: Forever's Map table puts a dungeon's corpse point there
// (Corpse_0/1 on CorpseMapID), and inside names the dungeon.
const dungeons = new Map();
for (const m of table("Map", ["ID", "MapName_lang", "InstanceType", "CorpseMapID", "Corpse_0", "Corpse_1"])) {
  const c = +m.CorpseMapID;
  if (+m.InstanceType === 1 && (c === 0 || c === 1) && (+m.Corpse_0 || +m.Corpse_1)) {
    dungeons.set(+m.ID, { c, x: +m.Corpse_0, y: +m.Corpse_1, name: m.MapName_lang });
  }
}
const eventOnly = new Set();
{
  const c = cols("game_event_creature");
  for (const r of db.rows("game_event_creature")) if (+r[c.event] > 0) eventOnly.add(+r[c.guid]);
}
const spawns = new Map();
{
  const c = cols("creature");
  for (const r of db.rows("creature")) {
    let map = +r[c.map];
    let x = +r[c.position_x];
    let y = +r[c.position_y];
    let inside;
    if (eventOnly.has(+r[c.guid])) continue;
    const dungeon = dungeons.get(map);
    if (dungeon) ({ c: map, x, y, name: inside } = dungeon);
    if (map !== 0 && map !== 1) continue;
    if (map === 1 && x > 15000 && y > 15000) continue; // GM Island
    const id = +r[c.id];
    if (!spawns.has(id)) spawns.set(id, []);
    spawns.get(id).push({ c: map, x: Math.round(x * 10) / 10, y: Math.round(y * 10) / 10, inside });
  }
}

// Sources per rank spell: [{ kind, npc, level, item?, quest? }].
const sources = new Map();
function add(spell, src) {
  if (!sources.has(spell)) sources.set(spell, []);
  sources.get(spell).push(src);
}

// Trainers: by entry, or through the trainer template the NPC uses. Only profession trainers
// (trainer type 2): a vendor or quest giver with a stray trainer row is not one.
{
  const byTemplate = new Map(); // template -> [entry]
  for (const [entry, n] of npcs) {
    if (n.trainerTemplate) {
      if (!byTemplate.has(n.trainerTemplate)) byTemplate.set(n.trainerTemplate, []);
      byTemplate.get(n.trainerTemplate).push(entry);
    }
  }
  for (const t of ["npc_trainer", "npc_trainer_template"]) {
    const c = cols(t);
    for (const r of db.rows(t)) {
      const spell = +r[c.spell];
      if (!rankOf.has(spell)) continue;
      const entries = t === "npc_trainer" ? [+r[c.entry]] : byTemplate.get(+r[c.entry]) || [];
      for (const npc of entries) {
        if (npcs.get(npc) && npcs.get(npc).trainerType === 2) add(spell, { kind: "T", npc, level: +r[c.reqlevel] });
      }
    }
  }
}

// Book vendors.
{
  const byTemplate = new Map();
  for (const [entry, n] of npcs) {
    if (n.vendorTemplate) {
      if (!byTemplate.has(n.vendorTemplate)) byTemplate.set(n.vendorTemplate, []);
      byTemplate.get(n.vendorTemplate).push(entry);
    }
  }
  for (const t of ["npc_vendor", "npc_vendor_template"]) {
    const c = cols(t);
    for (const r of db.rows(t)) {
      const item = +r[c.item];
      if (!books.has(item)) continue;
      const entries = t === "npc_vendor" ? [+r[c.entry]] : byTemplate.get(+r[c.entry]) || [];
      for (const npc of entries) add(books.get(item), { kind: "V", npc, level: +sparse.get(item).RequiredLevel || 0, item });
    }
  }
}

// Quests that teach a rank, from whoever gives them.
{
  const c = cols("quest_template");
  const quests = new Map(); // quest -> { spell, title, level }
  for (const r of db.rows("quest_template")) {
    for (const s of [+r[c.rewspell], +r[c.rewspellcast]]) {
      if (rankOf.has(s)) quests.set(+r[c.entry], { spell: s, title: r[c.title], level: +r[c.minlevel] });
    }
  }
  const q = cols("creature_questrelation");
  for (const r of db.rows("creature_questrelation")) {
    const quest = quests.get(+r[q.quest]);
    if (quest) add(quest.spell, { kind: "Q", npc: +r[q.id], level: quest.level, quest: quest.title });
  }
}

// ------------------------------------------------------------------ one list per rank

const ranks = new Map(); // line -> step -> { name, level, at: [source] }
const usedNpcs = new Map(); // entry -> { name, side, spots }
const dropped = { noSpawn: 0, hostile: 0 };
for (const [spell, list] of sources) {
  const { line, step } = rankOf.get(spell);
  if (step < 2) continue; // Apprentice comes with the profession: the window is open by then
  if (!ranks.has(line)) ranks.set(line, new Map());
  const byStep = ranks.get(line);
  if (!byStep.has(step)) byStep.set(step, { name: RANKS[step - 1], spell, at: new Map() });
  const rank = byStep.get(step);
  rank.spell = Math.min(rank.spell, spell);
  for (const s of list) {
    const n = npcs.get(s.npc);
    const where = spawns.get(s.npc);
    if (!n || !where) {
      dropped.noSpawn++;
      continue;
    }
    const side = sideOf(n.faction);
    if (side === "none") {
      dropped.hostile++;
      continue;
    }
    const key = s.kind + s.npc;
    const known = rank.at.get(key);
    if (!known || s.level < known.level) rank.at.set(key, s);
    if (!usedNpcs.has(s.npc)) {
      usedNpcs.set(s.npc, {
        name: n.name,
        side,
        spots: where.map((p) => ({ ...p, town: p.inside ? undefined : townAt(p.c, p.x, p.y) })),
      });
    }
  }
}

// Forever's own teachers (forever-teachers.json). Each asks the level that rank's trainers most
// often ask in the classic-db. A teacher may stand off the two continents (Zephras Isle, 2991).
{
  const extra = JSON.parse(fs.readFileSync(path.join(__dirname, "forever-teachers.json"), "utf8")).teachers;
  for (const t of extra) {
    if (!PROFESSIONS.has(t.line)) throw new Error(`forever-teachers.json: ${t.name}: no profession ${t.line}`);
    if (usedNpcs.has(t.npc)) throw new Error(`forever-teachers.json: ${t.name} (${t.npc}) is already a classic-db source`);
    for (const step of t.steps) {
      const rank = ranks.get(t.line) && ranks.get(t.line).get(step);
      if (!rank || step < 2 || step > 4) throw new Error(`forever-teachers.json: ${t.name}: no rank ${step} for ${t.line}`);
      const levels = new Map();
      for (const s of rank.at.values()) if (s.kind === "T") levels.set(s.level, (levels.get(s.level) || 0) + 1);
      const level = [...levels].sort((a, b) => b[1] - a[1] || a[0] - b[0])[0];
      rank.at.set("T" + t.npc, { kind: "T", npc: t.npc, level: level ? level[0] : 0 });
    }
    const [c, x, y] = t.at;
    usedNpcs.set(t.npc, { name: t.name, side: t.side, spots: [{ c, x, y, town: townAt(c, x, y) }] });
  }
  console.log(`added ${extra.length} Forever teachers from forever-teachers.json`);
}

// Every profession needs a source for Journeyman, Expert and Artisan, or the data is broken.
const missing = [];
for (const line of PROFESSIONS) {
  for (let step = 2; step <= 4; step++) {
    const r = ranks.get(line) && ranks.get(line).get(step);
    if (!r || r.at.size === 0) missing.push(`${line}:${RANKS[step - 1]}`);
  }
}
if (missing.length) throw new Error("no source for " + missing.join(", "));

// ------------------------------------------------------------------ Trainers.lua

const lua = (s) => '"' + String(s).replace(/\\/g, "\\\\").replace(/"/g, '\\"') + '"';
const KIND_ORDER = { T: 0, V: 1, Q: 2 };
let out = "";
out += "-- Generated by tools/skillup-data/gen-trainers.js from Forever's tables (wago.tools, build " + build + ")\n";
out += "-- the cmangos classic-db (who teaches each rank, and where) and tools/skillup-data/forever-teachers.json\n";
out += "-- (the teachers Forever added). Do not edit; rerun the generator when a new build drops.\n";
out += "-- ranks[profession skill line][step] = { English rank name, spell = the rank's spell (the client\n";
out += "--   names it in the player's language: \"Expert Blacksmith\"), { kind, npc, level, item or quest }, ... }\n";
out += "--   step 2 Journeyman, 3 Expert, 4 Artisan. kind: T trains it, V sells the book that teaches it\n";
out += "--   (item), Q gives the quest that teaches it (its English title). level: the character level\n";
out += "--   the trainer, book or quest asks for (classic-db's, or the book's own).\n";
out += "-- npcs[id] = { English name, { continent, x, y, town }, ... , side = \"A\" or \"H\" when only that\n";
out += "--   side may use them }. x, y are world coordinates; town is the flight master's within " + TOWN + "\n";
out += "--   yards, in English. inside: the dungeon they stand in (English); x, y are then its entrance.\n\n";
out += "local _, root = ...\n";
out += 'local ns = root.Feature("skillup")\n\n';
out += "ns.Trainers = {\n";
out += '\tbuild = "' + build + '",\n';
out += "\tranks = {\n";
let count = 0;
for (const line of [...ranks.keys()].sort((a, b) => a - b)) {
  out += `\t\t[${line}] = {\n`;
  for (const step of [...ranks.get(line).keys()].sort((a, b) => a - b)) {
    const r = ranks.get(line).get(step);
    const at = [...r.at.values()].sort(
      (a, b) => KIND_ORDER[a.kind] - KIND_ORDER[b.kind] || a.level - b.level || a.npc - b.npc
    );
    out += `\t\t\t[${step}] = { ${lua(r.name)}, spell = ${r.spell},\n`;
    for (const s of at) {
      const extra = s.kind === "V" ? `, item = ${s.item}` : s.kind === "Q" ? `, quest = ${lua(s.quest)}` : "";
      out += `\t\t\t\t{ "${s.kind}", ${s.npc}, ${s.level}${extra} },\n`;
      count++;
    }
    out += "\t\t\t},\n";
  }
  out += "\t\t},\n";
}
out += "\t},\n";
out += "\tnpcs = {\n";
for (const id of [...usedNpcs.keys()].sort((a, b) => a - b)) {
  const n = usedNpcs.get(id);
  const spots = n.spots
    .map((p) => {
      const at = p.inside ? `, inside = ${lua(p.inside)}` : p.town ? `, ${lua(p.town)}` : "";
      return `{ ${p.c}, ${p.x}, ${p.y}${at} }`;
    })
    .join(", ");
  out += `\t\t[${id}] = { ${lua(n.name)}, ${spots}${n.side ? `, side = "${n.side}"` : ""} },\n`;
}
out += "\t},\n";
out += "}\n";
fs.writeFileSync(OUT, out);
console.log(
  `wrote ${path.relative(process.cwd(), OUT)}: ${count} sources, ${usedNpcs.size} NPCs, ` +
    `${rankOf.size} rank spells, ${books.size} books; dropped ${dropped.noSpawn} with no spawn, ${dropped.hostile} hostile to both`
);
if (process.argv.includes("--print")) {
  for (const line of [...ranks.keys()].sort((a, b) => a - b)) {
    for (const step of [...ranks.get(line).keys()].sort((a, b) => a - b)) {
      const r = ranks.get(line).get(step);
      const list = [...r.at.values()].map((s) => {
        const n = usedNpcs.get(s.npc);
        return `${s.kind}:${n.name}(${n.side || "AH"},${n.spots.map((p) => p.inside || p.town || p.c).join("/")},L${s.level})`;
      });
      console.log(`${line} ${r.name} [${list.length}]: ${list.join("; ")}`);
    }
  }
}
