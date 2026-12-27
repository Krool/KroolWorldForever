// Skill-Up Odds' trainer data (Krool World Forever, feature "skillup"): who teaches each profession's
// next rank, and where they stand.
//
// Bakes Features/SkillUp/Trainers.lua from these sources:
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
//   - ForeverDB.net's Data/Recipes.lua (GPL-3.0 with an attribution term), from Loot Browser's hand-downloaded
//     cache (tools/lootbrowser-data/cache/foreverdb): the fee each recipe's trainer asks in Forever.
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
const classicdb = require("../killvalue-data/checked.js"); // its loot, less what nothing else backs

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
      subname: r[c.subname],
      faction: +r[c.faction],
      trainerType: +r[c.trainertype],
      trainerTemplate: +r[c.trainertemplateid],
      trainerSpell: +r[c.trainerspell],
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
// Adds an NPC to npcs when it stands somewhere and is not hostile to both sides; false otherwise.
function useNpc(id) {
  const n = npcs.get(id);
  const where = spawns.get(id);
  if (!n || !where) {
    dropped.noSpawn++;
    return false;
  }
  const side = sideOf(n.faction);
  if (side === "none") {
    dropped.hostile++;
    return false;
  }
  if (!usedNpcs.has(id)) {
    usedNpcs.set(id, {
      name: n.name,
      title: n.subname && n.subname !== "NULL" ? n.subname : undefined,
      side,
      spots: where.map((p) => ({ ...p, town: p.inside ? undefined : townAt(p.c, p.x, p.y) })),
    });
  }
  return true;
}
for (const [spell, list] of sources) {
  const { line, step } = rankOf.get(spell);
  if (step < 2) continue; // Apprentice comes with the profession: the window is open by then
  if (!ranks.has(line)) ranks.set(line, new Map());
  const byStep = ranks.get(line);
  if (!byStep.has(step)) byStep.set(step, { name: RANKS[step - 1], spell, at: new Map() });
  const rank = byStep.get(step);
  rank.spell = Math.min(rank.spell, spell);
  for (const s of list) {
    if (!useNpc(s.npc)) continue;
    const key = s.kind + s.npc;
    const known = rank.at.get(key);
    if (!known || s.level < known.level) rank.at.set(key, s);
  }
}

// ------------------------------------------------------------------ recipes few trainers teach

// A recipe only trainers teach (source "T" alone in ReagentUses/Data.lua) and at most MAX_TEACHERS
// of them teach: the tooltip can then name them instead of "a trainer". Most such recipes are the
// Artisan and Master trainers' and the specialization masters'.
const MAX_TEACHERS = 6;
const recipeIds = new Set(); // every recipe
const trainerOnly = new Set(); // source T alone
const hasTrainer = new Set(); // source includes T
const recipeItemOf = new Map(); // recipe item -> recipe (ReagentUses' teaches)
{
  const data = fs.readFileSync(path.join(__dirname, "..", "..", "KroolWorldForever", "Features", "ReagentUses", "Data.lua"), "utf8");
  const block = data.slice(data.indexOf("\trecipes = {"), data.indexOf("\tuses = {"));
  for (const m of block.matchAll(/\[(\d+)\] = \{ \d+, \d+, \d+, \d+, "([A-Z]*)", \d+ \}/g)) {
    recipeIds.add(+m[1]);
    if (m[2] === "T") trainerOnly.add(+m[1]);
    if (m[2].includes("T")) hasTrainer.add(+m[1]);
  }
  if (trainerOnly.size < 100) throw new Error("ReagentUses/Data.lua: found only " + trainerOnly.size + " trainer-only recipes");
  const teaches = data.slice(data.indexOf("\tteaches = {"));
  for (const m of teaches.matchAll(/\[(\d+)\] = (\d+),/g)) recipeItemOf.set(+m[1], +m[2]);
}

// A trainer's spell teaches a recipe through its learn effect (effect 36), as reagents-data does.
const teachOf = new Map(); // teach spell -> [recipe, ...] (one spell may teach several: 12768)
const effectOf = new Map(); // spell -> { name, effect1 }
{
  const c = cols("spell_template");
  for (const r of db.rows("spell_template")) {
    const id = +r[c.id];
    effectOf.set(id, { name: r[c.spellname], effect1: +r[c.effect1] });
    for (const n of [1, 2, 3]) {
      const taughtSpell = +r[c["effecttriggerspell" + n]];
      if (+r[c["effect" + n]] === 36 && recipeIds.has(taughtSpell)) {
        if (!teachOf.has(id)) teachOf.set(id, []);
        if (!teachOf.get(id).includes(taughtSpell)) teachOf.get(id).push(taughtSpell);
      }
    }
  }
}

// Specializations (Dragonscale Leatherworking, Armorsmith, Gnomish Engineer...): a trade skill spell
// (effect 47) that a quest rewards or a trainer's trainerspell names, and that sits in the spell
// chain at rank 5 or later of a trade skill's first spell. Poisons, Cooking and First Aid fail that.
// The NPCs that give such a quest, or carry the trainerspell, are the specialization's own, and so is
// anyone with the same subname (Vazario Linkgrease, Master Goblin Engineer, beside Nixx Sprocketspring,
// who gives the quest).
const chain = new Map();
{
  const c = cols("spell_chain");
  for (const r of db.rows("spell_chain")) chain.set(+r[c.spell_id], { first: +r[c.first_spell], rank: +r[c.rank] });
}
const isSpec = (s) => {
  const ch = chain.get(s);
  const first = ch && effectOf.get(ch.first);
  return effectOf.has(s) && effectOf.get(s).effect1 === 47 && spellName.has(s) && ch && ch.rank >= 5 && first && first.effect1 === 47;
};
const specNpcs = new Map(); // spec spell -> Set of NPCs
const specLines = new Map(); // spec spell -> profession skill line, from the quest
const specQuests = new Map(); // spec spell -> [{ npc, level, skill, title }]
{
  const mark = (spec, npc) => {
    if (!specNpcs.has(spec)) specNpcs.set(spec, new Set());
    specNpcs.get(spec).add(npc);
  };
  for (const [entry, n] of npcs) if (n.trainerSpell && isSpec(n.trainerSpell)) mark(n.trainerSpell, entry);
  const c = cols("quest_template");
  const quests = new Map();
  for (const r of db.rows("quest_template")) {
    for (const s of [+r[c.rewspell], +r[c.rewspellcast]]) {
      if (isSpec(s)) quests.set(+r[c.entry], { spec: s, line: +r[c.requiredskill], title: r[c.title], level: +r[c.minlevel], skill: +r[c.requiredskillvalue] });
    }
  }
  const q = cols("creature_questrelation");
  for (const r of db.rows("creature_questrelation")) {
    const quest = quests.get(+r[q.quest]);
    if (!quest) continue;
    mark(quest.spec, +r[q.id]);
    if (!specQuests.has(quest.spec)) specQuests.set(quest.spec, []);
    specQuests.get(quest.spec).push({ npc: +r[q.id], level: quest.level, skill: quest.skill, title: quest.title });
    specLines.set(quest.spec, quest.line);
  }
}

for (const own of specNpcs.values()) {
  const titles = new Set([...own].map((id) => npcs.get(id) && npcs.get(id).subname).filter((t) => t && t !== "NULL"));
  for (const [id, n] of npcs) if (n.trainerType === 2 && titles.has(n.subname)) own.add(id);
}

// recipe -> Set of teaching NPCs (profession trainers that stand somewhere and serve a side).
const teachers = new Map();
const fees = new Map(); // recipe -> the lowest fee a trainer asks (copper)
{
  const byTemplate = new Map();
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
      const taughtRecipes = recipeIds.has(spell) ? [spell] : teachOf.get(spell) || [];
      for (const recipe of taughtRecipes) {
        for (const npc of t === "npc_trainer" ? [+r[c.entry]] : byTemplate.get(+r[c.entry]) || []) {
          if (!npcs.get(npc) || npcs.get(npc).trainerType !== 2) continue;
          const cost = +r[c.spellcost];
          if (hasTrainer.has(recipe) && cost > 0 && (!fees.has(recipe) || cost < fees.get(recipe))) fees.set(recipe, cost);
          if (!teachers.has(recipe)) teachers.set(recipe, new Set());
          teachers.get(recipe).add(npc);
        }
      }
    }
  }
}
// The fee Forever's trainers ask (0.42.5): ForeverDB.net's Data/Recipes.lua (recipeInfo's tc, in copper), seen by
// its players at Forever's trainers; classic-db's only where ForeverDB has none. On build 71309 classic-db's was
// lower on 230 of 416 recipes by exactly a tenth (it asks 45 where Forever asks 50) and far off on a few.
// ForeverDB is downloaded by hand into Loot Browser's cache (docs/features/lootbrowser.md); its credit line is
// copied into Trainers.lua's header, as its NOTICE.txt asks.
const FDB_RECIPES = path.join(__dirname, "..", "lootbrowser-data", "cache", "foreverdb", "ForeverDB", "Data", "Recipes.lua");
if (!fs.existsSync(FDB_RECIPES)) throw new Error("ForeverDB's Recipes.lua is missing: " + FDB_RECIPES + " (see docs/features/lootbrowser.md)");
const fdbText = fs.readFileSync(FDB_RECIPES, "utf8");
const fdbCredit = fdbText.split(/\r?\n/)[0];
if (!fdbCredit.startsWith("-- Data: ForeverDB.net (https://foreverdb.net)")) throw new Error("Recipes.lua's first line is not ForeverDB's credit line any more");
const fdbBuild = (fdbCredit.match(/build (\d+(?:\.\d+)+)/) || [])[1];
if (fdbBuild !== build) console.warn(`ForeverDB's Recipes.lua is for build ${fdbBuild}, not ${build}`);
const infoLine = fdbText.split(/\r?\n/).find((l) => l.startsWith("ns.recipeInfo = "));
if (!infoLine) throw new Error("Recipes.lua lacks ns.recipeInfo");
const feeStats = { forever: 0, classic: 0, changed: 0 };
{
  const seen = new Map();
  for (const m of infoLine.matchAll(/\[(\d+)\]=\{([^{}]*(?:\{[^{}]*\}[^{}]*)*)\}/g)) {
    const tc = m[2].match(/\btc=(\d+)/);
    if (tc && +tc[1] > 0) seen.set(+m[1], +tc[1]);
  }
  if (seen.size < 300) throw new Error("Recipes.lua: only " + seen.size + " trainer fees read");
  for (const recipe of hasTrainer) {
    if (seen.has(recipe)) {
      if (fees.get(recipe) !== seen.get(recipe)) feeStats.changed++;
      fees.set(recipe, seen.get(recipe));
      feeStats.forever++;
    } else if (fees.has(recipe)) feeStats.classic++;
  }
}
const taught = new Map(); // recipe -> { npcs: [id], spec }
const usedSpecs = new Set();
for (const [recipe, set] of [...teachers].sort((a, b) => a[0] - b[0])) {
  if (!trainerOnly.has(recipe)) continue;
  const list = [...set].filter(useNpc).sort((a, b) => a - b);
  if (list.length === 0 || list.length > MAX_TEACHERS) continue;
  // Needs a specialization when every one of its teachers belongs to that one.
  const specs = [...specNpcs].filter(([, own]) => list.every((n) => own.has(n))).map(([s]) => s);
  if (specs.length > 1) throw new Error(`recipe ${recipe}: teachers fit several specializations ${specs}`);
  taught.set(recipe, { npcs: list, spec: specs[0] });
  if (specs[0]) usedSpecs.add(specs[0]);
}
for (const spec of usedSpecs) for (const q of specQuests.get(spec) || []) useNpc(q.npc);

// What learning costs (0.42.4): a trainer's fee (classic-db's spellcost, the lowest any trainer asks)
// and the vendor price of the recipe item that teaches it (Forever's ItemSparse BuyPrice; the client
// has no buy price API outside a merchant window). One number per recipe.
const buys = new Map(); // recipe -> copper
for (const [item, recipe] of recipeItemOf) {
  const price = sparse.has(item) ? +sparse.get(item).BuyPrice : 0;
  if (price > 0 && (!buys.has(recipe) || price < buys.get(recipe))) buys.set(recipe, price);
}
if (!buys.has(10525) || !fees.has(10619)) throw new Error("recipe prices: Tough Scorpid Breastplate or Dragonscale Gauntlets missing");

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

// ------------------------------------------------------------------ recipes that drop (0.62.0)
// Owner, 2026-12-20: "on the tooltip for sterling silver breastplate i could find its origin and it comes
// from thousand needles mob drop, why dont we say that?", "and for other recipes like that where they are
// bop", "if the list is long we can try to summarize". Who drops each recipe's item, and where:
//   - the classic-db's loot tables (creature_loot_template and the reference tables it uses), each dropper
//     at its most crowded spawn; one inside a dungeon or raid at its entrance, with the instance's name;
//   - ForeverDB.net's recipeInfo dr (up to 3 names; dn counts them all) for what the classic-db cannot
//     know, Forever's own recipes (Plans: Sterling Silver Breastplate: Grimtotem Bandit), and its
//     "world drop (level a-b creatures)".
// A recipe item with Bonding 1 in Forever's ItemSparse binds when picked up: no one can sell it.
const MAX_DROPPERS = 12; // more than this is a world drop: counted, not named
const NEAR = 400; // yards: a dropper's spot is the spawn with the most others this close
const instances = new Map();
for (const m of table("Map", ["ID", "MapName_lang", "InstanceType", "CorpseMapID", "Corpse_0", "Corpse_1"])) {
  const c = +m.CorpseMapID;
  if ((+m.InstanceType === 1 || +m.InstanceType === 2) && (c === 0 || c === 1) && (+m.Corpse_0 || +m.Corpse_1)) {
    instances.set(+m.ID, { c, x: +m.Corpse_0, y: +m.Corpse_1, name: m.MapName_lang });
  }
}
const lootOwners = new Map(); // lootid -> [entry]
const levels = new Map(); // entry -> [min, max]
const byName = new Map(); // name -> [entry]
{
  const c = cols("creature_template");
  for (const r of db.rows("creature_template")) {
    const e = +r[c.entry];
    levels.set(e, [+r[c.minlevel], +r[c.maxlevel]]);
    if (!byName.has(r[c.name])) byName.set(r[c.name], []);
    byName.get(r[c.name]).push(e);
    if (+r[c.lootid]) {
      if (!lootOwners.has(+r[c.lootid])) lootOwners.set(+r[c.lootid], []);
      lootOwners.get(+r[c.lootid]).push(e);
    }
  }
}
const dropSpawns = new Map(); // entry -> [{ c, x, y, inside }]
{
  const c = cols("creature");
  for (const r of db.rows("creature")) {
    if (eventOnly.has(+r[c.guid])) continue;
    let map = +r[c.map];
    let x = +r[c.position_x];
    let y = +r[c.position_y];
    let inside;
    const inst = instances.get(map);
    if (inst) ({ c: map, x, y, name: inside } = inst);
    if (map !== 0 && map !== 1) continue;
    if (map === 1 && x > 15000 && y > 15000) continue; // GM Island
    const id = +r[c.id];
    if (!dropSpawns.has(id)) dropSpawns.set(id, []);
    dropSpawns.get(id).push({ c: map, x, y, inside });
  }
}
const itemsOfRecipe = new Map(); // recipe -> [recipe item]
for (const [item, recipe] of recipeItemOf) {
  if (!itemsOfRecipe.has(recipe)) itemsOfRecipe.set(recipe, []);
  itemsOfRecipe.get(recipe).push(item);
}
const droppersOf = new Map(); // recipe item -> Set(entry)
{
  const refHolders = new Map(); // reference -> [{ t, entry }]
  const itemRefs = new Map(); // item -> [reference]
  const push = (m, k, v) => {
    if (!m.has(k)) m.set(k, []);
    m.get(k).push(v);
  };
  const dropper = (item, lootid) => {
    for (const e of lootOwners.get(lootid) || []) {
      if (!droppersOf.has(item)) droppersOf.set(item, new Set());
      droppersOf.get(item).add(e);
    }
  };
  for (const t of ["creature_loot_template", "reference_loot_template"]) {
    const c = cols(t);
    for (const r of db.rows(t)) {
      const entry = +r[c.entry];
      const ref = +r[c.mincountorref];
      if (ref < 0) {
        push(refHolders, -ref, { t, entry });
        continue;
      }
      const item = +r[c.item];
      if (!recipeItemOf.has(item)) continue;
      if (t === "reference_loot_template") push(itemRefs, item, entry);
      else dropper(item, entry);
    }
  }
  for (const [item, refs] of itemRefs) {
    const seen = new Set();
    const queue = [...refs];
    while (queue.length) {
      const ref = queue.shift();
      if (seen.has(ref)) continue;
      seen.add(ref);
      for (const h of refHolders.get(ref) || []) {
        if (h.t === "reference_loot_template") queue.push(h.entry);
        else dropper(item, h.entry);
      }
    }
  }
}
const fdbDrops = new Map(); // recipe -> { names, n, world: [lo, hi] }
for (const m of infoLine.matchAll(/\[(\d+)\]=\{([^{}]*(?:\{[^{}]*\}[^{}]*)*)\}/g)) {
  const dr = m[2].match(/\bdr="((?:[^"\\]|\\.)*)"/);
  const dn = m[2].match(/\bdn=(\d+)/);
  if (!dr && !dn) continue;
  const d = { names: [], n: dn ? +dn[1] : 0 };
  for (const part of dr ? dr[1].split(/,\s*/) : []) {
    const w = part.match(/^world drop \(level (\d+)-(\d+) creatures\)$/);
    if (w) d.world = [+w[1], +w[2]];
    else if (part && !/^NPC \d+$/.test(part)) d.names.push(part.replace(/\s+[\d.]+%$/, ""));
  }
  fdbDrops.set(+m[1], d);
}
// A dropper's spot: the spawn with the most others within NEAR yards (of up to 300 a creature).
function spotOf(entries) {
  let best;
  let bestCount = -1;
  let total = 0;
  for (const e of entries) {
    const all = dropSpawns.get(e) || [];
    total += all.length;
    const list = all.slice(0, 300);
    for (const p of list) {
      let n = 0;
      for (const q of list) if (q.c === p.c && Math.hypot(q.x - p.x, q.y - p.y) < NEAR) n++;
      if (n > bestCount) {
        best = p;
        bestCount = n;
      }
    }
  }
  return { spot: best, spawns: total };
}
const drops = new Map(); // recipe -> { n, lo, hi, world, bop, list: [{ name, spot }] }
const bound = new Set(); // recipe items that bind when picked up
for (const [item] of recipeItemOf) if (sparse.has(item) && +sparse.get(item).Bonding === 1) bound.add(item);
const dropStats = { recipes: 0, fdbOnly: 0, world: 0, unplaced: 0 };
for (const recipe of [...recipeIds].sort((a, b) => a - b)) {
  const items = itemsOfRecipe.get(recipe) || [];
  const named = new Map(); // name -> [entry]
  for (const item of items) {
    for (const e of droppersOf.get(item) || []) {
      if (!dropSpawns.has(e)) continue;
      const name = npcs.get(e).name;
      if (!named.has(name)) named.set(name, []);
      named.get(name).push(e);
    }
  }
  const f = fdbDrops.get(recipe);
  if (f && named.size === 0) dropStats.fdbOnly++;
  for (const name of f ? f.names : []) {
    if (!named.has(name)) named.set(name, (byName.get(name) || []).filter((e) => dropSpawns.has(e)));
  }
  if (named.size === 0 && !(f && f.world)) continue;
  const n = Math.max(named.size, f ? f.n : 0);
  const world = Boolean((f && f.world) || n > MAX_DROPPERS);
  let lo;
  let hi;
  if (f && f.world) [lo, hi] = f.world;
  else {
    for (const es of named.values()) {
      for (const e of es) {
        const [a, b] = levels.get(e);
        lo = lo === undefined ? a : Math.min(lo, a);
        hi = hi === undefined ? b : Math.max(hi, b);
      }
    }
  }
  const list = [];
  if (!world) {
    for (const [name, es] of named) {
      const { spot, spawns } = spotOf(es);
      if (!spot) dropStats.unplaced++;
      list.push({ name, spot, spawns });
    }
    list.sort((a, b) => b.spawns - a.spawns || (a.name < b.name ? -1 : 1));
  } else dropStats.world++;
  drops.set(recipe, { n, lo, hi, world, bop: items.length > 0 && items.every((i) => bound.has(i)), list });
  dropStats.recipes++;
}
{
  const ssb = drops.get(1252236);
  if (!ssb || !ssb.list[0] || ssb.list[0].name !== "Grimtotem Bandit") throw new Error("drops: Sterling Silver Breastplate is not Grimtotem Bandit's any more");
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
out += "--   side may use them, title = their subtitle (\"Master Dragonscale Leatherworker\") }. x, y are world coordinates; town is the flight master's within " + TOWN + "\n";
out += "--   yards, in English. inside: the dungeon they stand in (English); x, y are then its entrance.\n";
out += "-- taught[recipe spell] = { npc, npc, ..., spec = specialization spell when only its holders may learn it }:\n";
out += "--   a recipe only trainers teach (source T in ReagentUses/Data.lua) and at most " + MAX_TEACHERS + " of them do (the\n";
out += "--   Artisan and Master trainers', the specialization masters'); every npc is in npcs. A recipe not\n";
out += "--   listed is taught by every trainer of its rank. spec: every teacher is that specialization's own\n";
out += "--   (it gives its quest, has it as trainerspell, or shares a title with one that does).\n";
out += "-- specs[spell] = { English name, who = the noun (\"Dragonscale Leatherworker\"), line = profession, { npc,\n";
out += "--   level, skill, English quest title }, ... }: a specialization (a trade skill spell at rank 5 or later\n";
out += "--   of a profession's spell chain, which a quest rewards) and the quests that grant it: the giver, the\n";
out += "--   character level and the profession skill the quest asks.\n";
out += "-- drops[recipe spell] = { n = kinds of creature that drop its recipe item, lo, hi = their levels, world = true when\n";
out += "--   more than 12 do (or ForeverDB calls it a world drop: then lo, hi are its), bop = true when the item binds\n";
out += "--   when picked up, { English name, continent, x, y, instance or nil }, ... the droppers, most spawns first,\n";
out += "--   none for a world drop; one with no spot is a name only } (the classic-db's loot tables, ForeverDB's drops).\n";
out += "-- bound[recipe item] = true: it binds when picked up (Forever's ItemSparse), so no one sells it.\n";
out += "-- costs.buy[recipe] = the vendor price in copper of the recipe item that teaches it (the lowest);\n";
out += "--   costs.fee[recipe] = the fee a trainer asks for it, in copper: what ForeverDB.net's players saw at\n";
out += "--   Forever's trainers, else the lowest classic-db spellcost.\n";
out += fdbCredit + "\n\n";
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
  out += `\t\t[${id}] = { ${lua(n.name)}, ${spots}${n.side ? `, side = "${n.side}"` : ""}${n.title ? `, title = ${lua(n.title)}` : ""} },\n`;
}
out += "\t},\n";
out += "\ttaught = {\n";
for (const [recipe, t] of taught) {
	out += `\t\t[${recipe}] = { ${t.npcs.join(", ")}${t.spec ? `, spec = ${t.spec}` : ""} }, -- ${spellName.get(recipe) || effectOf.get(recipe).name}\n`;
}
out += "\t},\n";
out += "\tspecs = {\n";
for (const spec of [...usedSpecs].sort((a, b) => a - b)) {
  const name = spellName.get(spec);
  const quests = (specQuests.get(spec) || []).filter((q) => usedNpcs.has(q.npc)).sort((a, b) => a.npc - b.npc);
  out += `\t\t[${spec}] = { ${lua(name)}, who = ${lua(name.replace(/working$/, "worker"))}, line = ${specLines.get(spec)},\n`;
  for (const q of quests) out += `\t\t\t{ ${q.npc}, ${q.level}, ${q.skill}, ${lua(q.title)} },\n`;
  out += "\t\t},\n";
}
out += "\t},\n";
out += "\tdrops = {\n";
const coord = (v) => Math.round(v * 10) / 10;
for (const [recipe, d] of drops) {
  let line = `\t\t[${recipe}] = { n = ${d.n}`;
  if (d.lo !== undefined) line += `, lo = ${d.lo}, hi = ${d.hi}`;
  if (d.world) line += ", world = true";
  if (d.bop) line += ", bop = true";
  for (const x of d.list) {
    const p = x.spot;
    line += p ? `, { ${lua(x.name)}, ${p.c}, ${coord(p.x)}, ${coord(p.y)}${p.inside ? ", " + lua(p.inside) : ""} }` : `, { ${lua(x.name)} }`;
  }
  out += line + " },\n";
}
out += "\t},\n";
out += "\tbound = {\n";
{
  const ids = [...bound].sort((a, b) => a - b);
  for (let i = 0; i < ids.length; i += 8) out += "\t\t" + ids.slice(i, i + 8).map((id) => `[${id}] = true,`).join(" ") + "\n";
}
out += "\t},\n";
out += "\tcosts = {\n";
for (const [name, map] of [["buy", buys], ["fee", fees]]) {
  out += `\t\t${name} = {\n`;
  const ids = [...map.keys()].sort((a, b) => a - b);
  for (let i = 0; i < ids.length; i += 6) out += "\t\t\t" + ids.slice(i, i + 6).map((id) => `[${id}] = ${map.get(id)},`).join(" ") + "\n";
  out += "\t\t},\n";
}
out += "\t},\n";
out += "}\n";
fs.writeFileSync(OUT, out);
console.log(
  `wrote ${path.relative(process.cwd(), OUT)}: ${count} sources, ${usedNpcs.size} NPCs, ` +
    `${buys.size} recipe item prices, ${fees.size} trainer fees (${feeStats.forever} seen in Forever, ${feeStats.changed} changed from classic-db, ${feeStats.classic} classic-db only); ${taught.size} recipes with named teachers (${[...taught.values()].filter((t) => t.spec).length} with a specialization: ` +
    `${[...usedSpecs].map((s) => spellName.get(s)).join(", ")}), ` +
    `${rankOf.size} rank spells, ${books.size} books; dropped ${dropped.noSpawn} with no spawn, ${dropped.hostile} hostile to both` +
    `; drops for ${dropStats.recipes} recipes (${dropStats.world} world drops, ${dropStats.fdbOnly} from ForeverDB alone, ${dropStats.unplaced} droppers with no spot), ${bound.size} bound recipe items`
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
