// Kill Value data generator (Krool World Forever, feature "killvalue").
//
// Reads the cmangos classic-db full dump (github.com/cmangos/classic-db,
// Full_DB/ClassicDB_1_12_1_z2815.sql.gz: the vanilla 1.12 world database) and bakes Data.lua:
// per-creature coin range, expected item quantities (drop chance x average stack, fully
// resolved through group and reference loot semantics), skinning yields, and vendor price /
// quality / bonding for every item that can drop. The loot comes through checked.js, which takes out the drops nothing else
// backs. Forever may have rebalanced loot, so the
// addon labels this layer "Era baseline" and blends it with what the player really loots.
//
// Usage:  node tools\killvalue-data\gen-data.js   (downloads the dump into
//         tools\killvalue-data\sqlcache on first run; delete ClassicDB.sql.gz there to refresh)
//
// The incremental Updates\*.sql files in the classic-db repo are NOT applied: they are
// arbitrary UPDATE/DELETE scripts and the full dump is the project's tested release.
//
// Loot semantics follow cmangos LootMgr:
//  * groupid 0 rows roll independently at ChanceOrQuestChance %.
//  * rows sharing a groupid > 0 yield at most ONE item: explicit-chance rows are tried in
//    turn (P = chance/100), the leftover probability is split evenly among the zero-chance
//    rows of the group.
//  * mincountOrRef < 0 references reference_loot_template entry -mincountOrRef, processed
//    maxcount times when its row is hit.
//  * negative chance = quest-conditional drop; skipped (quest items are worth 0 to us).
//  * item count is uniform in [mincountOrRef, maxcount] -> avg (min+max)/2.
"use strict";
const fs = require("fs");
const path = require("path");
const { load, SOURCE_NAME, CREDIT } = require("./checked");

const OUT = path.join(__dirname, "..", "..", "KroolWorldForever", "Features", "KillValue", "Data.lua");
const { columns, rows, loadLoot } = load();

// ---- loot templates --------------------------------------------------------
const creatureLoot = loadLoot("creature_loot_template");
const refLoot = loadLoot("reference_loot_template");
const skinLoot = loadLoot("skinning_loot_template");
console.log("loot templates: creature", creatureLoot.size, "reference", refLoot.size, "skinning", skinLoot.size);

// Expected quantity per item for one processing of a template.
// Returns Map(item -> expected count) plus Map(ref -> expected times) when flattenRefs is
// false (creature templates keep refs as pointers so shared world-drop pools are stored once).
function expand(entries, flattenRefs, depth) {
  const items = new Map();
  const refs = new Map();
  const add = (map, k, v) => map.set(k, (map.get(k) || 0) + v);
  const hit = (row, p) => {
    if (p <= 0) return;
    if (row.minOrRef < 0) {
      const ref = -row.minOrRef;
      const times = Math.max(1, row.max);
      if (flattenRefs) {
        const sub = refLoot.get(ref);
        if (!sub || depth > 8) return;
        const r = expand(sub, true, depth + 1);
        for (const [it, q] of r.items) add(items, it, p * times * q);
      } else {
        add(refs, ref, p * times);
      }
    } else {
      const avg = (row.minOrRef + row.max) / 2;
      add(items, row.item, p * avg);
    }
  };
  const groups = new Map();
  for (const row of entries) {
    if (row.chance < 0) continue; // quest-conditional drop
    if (row.group === 0) {
      if (row.chance === 0) continue; // invalid per LootMgr
      hit(row, Math.min(row.chance, 100) / 100);
    } else {
      if (!groups.has(row.group)) groups.set(row.group, []);
      groups.get(row.group).push(row);
    }
  }
  for (const g of groups.values()) {
    let used = 0;
    const equal = [];
    for (const row of g) {
      if (row.chance > 0) {
        const p = Math.min(row.chance / 100, Math.max(0, 1 - used));
        used += p;
        hit(row, p);
      } else equal.push(row);
    }
    if (equal.length && used < 1) {
      const p = (1 - used) / equal.length;
      for (const row of equal) hit(row, p);
    }
  }
  return { items, refs };
}

// ---- creatures -------------------------------------------------------------
const cti = columns("creature_template");
const mobs = new Map(); // entry -> {gmin, gmax, lootId, skinId, lvl, rank, hp}
// Totems (creature type 11) leave no corpse to loot, yet 83 carry loot gold in the dump: Searing
// Totem showed "13c", Earthgrab Totem (cast by Bloodscalp Witch Doctors) about 66c. Left out.
const TOTEM = 11;
let totems = 0;
for (const r of rows("creature_template")) {
  const entry = +r[cti.entry];
  if (+r[cti.creaturetype] === TOTEM) {
    totems++;
    continue;
  }
  mobs.set(entry, {
    gmin: +r[cti.minlootgold], gmax: +r[cti.maxlootgold],
    lootId: +r[cti.lootid],
    skinId: +r[cti.skinninglootid],
    lvl: +r[cti.maxlevel], rank: +r[cti.rank],
    hp: Math.round(+r[cti.maxlevelhealth] * (+r[cti.healthmultiplier] || 1)),
    type: +r[cti.creaturetype], family: +r[cti.family],
  });
}
console.log("creatures:", mobs.size, "(" + totems + " totems left out)");

// Spawns per creature (the world's `creature` table), for the skinning guesses below.
const cri = columns("creature");
const spawns = new Map();
for (const r of rows("creature")) spawns.set(+r[cri.id], (spawns.get(+r[cri.id]) || 0) + 1);

// ---- item classes (for gather-type detection) ------------------------------
// Classify a skinning template by what it yields: trade goods subclass 9 = Herb,
// 7 = Metal & Stone, anything else (leather, scales, bone) = skinning.
const iti = columns("item_template");
const itemRows = new Map(); // entry -> raw row, only filled for droppable items later
const itemKind = new Map();
for (const r of rows("item_template")) {
  const id = +r[iti.entry];
  itemRows.set(id, r);
  if (+r[iti.class] === 7) itemKind.set(id, +r[iti.subclass]);
}
function gatherPrefix(items) {
  let herb = 0, ore = 0, other = 0;
  for (const [id, q] of items) {
    const k = itemKind.get(id);
    if (k === 9) herb += q; else if (k === 7) ore += q; else other += q;
  }
  if (herb > ore && herb > other) return "H:";
  if (ore > herb && ore > other) return "M:";
  return "";
}

// ---- assemble --------------------------------------------------------------
function fmt(n) {
  if (n >= 1) return String(Math.round(n * 10000) / 10000);
  return n.toPrecision(4).replace(/\.?0+$/, "").replace(/e-(\d)$/, "e-0$1");
}
function encodeItems(map, min) {
  const parts = [];
  for (const [it, q] of [...map].sort((a, b) => b[1] - a[1] || a[0] - b[0])) {
    if (q >= min) parts.push(it + ":" + fmt(q));
  }
  return parts.join(",");
}
const MIN_Q = 1e-6;

const usedItems = new Set();
const usedRefs = new Set();
const mobLines = [];
let mobsWithData = 0;
for (const [entry, m] of [...mobs].sort((a, b) => a[0] - b[0])) {
  let drops = "", refs = "", skin = "";
  if (m.lootId && creatureLoot.has(m.lootId)) {
    const ex = expand(creatureLoot.get(m.lootId), false, 0);
    drops = encodeItems(ex.items, MIN_Q);
    for (const it of ex.items.keys()) usedItems.add(it);
    const rp = [];
    for (const [ref, t] of [...ex.refs].sort((a, b) => b[1] - a[1] || a[0] - b[0])) {
      if (t >= MIN_Q && refLoot.has(ref)) { rp.push(ref + ":" + fmt(t)); usedRefs.add(ref); }
    }
    refs = rp.join(",");
  }
  if (m.skinId && skinLoot.has(m.skinId)) {
    const ex = expand(skinLoot.get(m.skinId), true, 0);
    skin = encodeItems(ex.items, MIN_Q);
    for (const it of ex.items.keys()) usedItems.add(it);
    if (skin) skin = gatherPrefix(ex.items) + skin;
  }
  const gold = m.gmin || m.gmax ? m.gmin + ":" + m.gmax : "";
  if (!gold && !drops && !refs && !skin) continue;
  mobsWithData++;
  mobLines.push("[" + entry + "]=\"" + gold + "|" + drops + "|" + refs + "|" + skin + "|" + m.lvl + ":" + m.rank + ":" + m.hp + "\",");
}

const refLines = [];
for (const ref of [...usedRefs].sort((a, b) => a - b)) {
  const ex = expand(refLoot.get(ref), true, 0);
  for (const it of ex.items.keys()) usedItems.add(it);
  refLines.push("[" + ref + "]=\"" + encodeItems(ex.items, MIN_Q) + "\",");
}

// ---- containers (0.49.4) ----------------------------------------------------
// A drop that opens for loot (item flag 4, item_loot_template) with no lock: Pirate's Footlocker
// (Tanaris' Southsea pirates: a map fragment, Captain's Key or Ship Schedule, and a pirate
// trinket), clams, crates, A Sack of Coins. The addon prices it at the better of itself and what
// opening it gives (owner, 2026-12-14: "the pirates lockers in tanaris may not be accounted for").
// Lockboxes (a lock id: a rogue's lockpicking or a key) are left out. Nested containers are
// followed, so what they hold gets prices too.
const itemLoot = loadLoot("item_loot_template");
const containerLines = [];
{
  const queue = [...usedItems].filter((id) => itemLoot.has(id));
  const seen = new Set();
  let locked = 0;
  while (queue.length) {
    const id = queue.shift();
    if (seen.has(id)) continue;
    seen.add(id);
    const r = itemRows.get(id);
    if (!r || !(+r[iti.flags] & 4)) continue;
    if (+r[iti.lockid]) { locked++; continue; }
    const ex = expand(itemLoot.get(id), true, 0);
    const lo = +r[iti.minmoneyloot] || 0, hi = +r[iti.maxmoneyloot] || 0;
    const items = encodeItems(ex.items, MIN_Q);
    if (!items && !hi) continue;
    for (const it of ex.items.keys()) {
      usedItems.add(it);
      if (itemLoot.has(it) && !seen.has(it)) queue.push(it);
    }
    containerLines.push([id, "[" + id + "]=\"" + (lo || hi ? lo + ":" + hi : "") + "|" + items + "\", -- " + r[iti.name]]);
  }
  containerLines.sort((a, b) => a[0] - b[0]);
  console.log("containers that can drop:", containerLines.length, "(" + locked + " locked left out)");
}

// ---- skinning guesses by kind ------------------------------------------------
// Forever adds creatures this database lacks (Riverglades' Cinderscale dragonkin), and they skin
// like their kind. A kind is creature type and family ("2:0" dragonkin, "1:1" wolf; the client's
// UnitCreatureType and UnitCreatureFamily ids). Only kinds whose spawned creatures nearly all skin
// get a guess (SKIN_SHARE of spawns, at least SKIN_MOBS skinnable creatures): dragonkin and most
// beast families do, spiders, crabs, carrion birds, owls and family-less beasts do not. A level's
// guess is the spawn-weighted mean skinning yield of the kind's skinnable creatures within the
// narrowest of SKIN_REACH levels that holds two of them (one at the widest).
const SKIN_SHARE = 0.9, SKIN_MOBS = 5, SKIN_REACH = [1, 2, 4, 8];
const kinds = new Map(); // "type:family" -> { all, skin, mobs: [{ lvl, w, items }] }
for (const [entry, m] of mobs) {
  const w = spawns.get(entry);
  // Spawned, and something you kill for loot: a script target such as Idol Oven Fire Target (a
  // level 1 "dragonkin" with a level 50 skinning table) has neither loot nor coin.
  if (!w || m.lvl < 1 || !(m.lootId || m.gmax)) continue;
  const key = m.type + ":" + m.family;
  if (!kinds.has(key)) kinds.set(key, { all: 0, skin: 0, mobs: [] });
  const k = kinds.get(key);
  k.all += w;
  if (!(m.skinId && skinLoot.has(m.skinId))) continue;
  const ex = expand(skinLoot.get(m.skinId), true, 0);
  if (gatherPrefix(ex.items) !== "" || ex.items.size === 0) continue; // herbed or mined, not skinned
  k.skin += w;
  k.mobs.push({ lvl: m.lvl, w, items: ex.items });
}
const priorLines = [];
for (const key of [...kinds.keys()].sort()) {
  const k = kinds.get(key);
  if (k.mobs.length < SKIN_MOBS || k.skin < SKIN_SHARE * k.all) continue;
  const lo = Math.min(...k.mobs.map((m) => m.lvl)), hi = Math.max(...k.mobs.map((m) => m.lvl));
  const levels = [];
  for (let lvl = lo; lvl <= hi; lvl++) {
    let near = [];
    for (const reach of SKIN_REACH) {
      near = k.mobs.filter((m) => Math.abs(m.lvl - lvl) <= reach);
      if (near.length >= 2) break;
    }
    if (!near.length) continue;
    const sum = new Map();
    let weight = 0;
    for (const m of near) {
      weight += m.w;
      for (const [it, q] of m.items) sum.set(it, (sum.get(it) || 0) + q * m.w);
    }
    const avg = new Map([...sum].map(([it, q]) => [it, q / weight]));
    for (const it of avg.keys()) usedItems.add(it);
    levels.push("[" + lvl + "]=\"" + encodeItems(avg, 0.005) + "\"");
  }
  priorLines.push("[\"" + key + "\"]={" + levels.join(",") + "}, -- " + k.mobs.length + " skinnable creatures, " +
    Math.round((100 * k.skin) / k.all) + "% of spawns skin, levels " + lo + "-" + hi);
}
console.log("skinning guesses:", priorLines.length, "kinds");

// Per droppable item: vendor sell price (copper), and meta = quality * 16 + bonding
// (bonding 0 none, 1 pickup, 2 equip, 3 use, 4 quest).
const sellLines = [], metaLines = [];
let sellCount = 0, bopCount = 0;
for (const id of [...usedItems].sort((a, b) => a - b)) {
  const r = itemRows.get(id);
  if (!r) continue;
  const sell = +r[iti.sellprice];
  if (sell) { sellLines.push("[" + id + "]=" + sell + ","); sellCount++; }
  const bonding = +r[iti.bonding], quality = +r[iti.quality];
  if (bonding === 1) bopCount++;
  metaLines.push("[" + id + "]=" + (quality * 16 + bonding) + ",");
}

const header = [
  "-- Kill Value baseline: GENERATED by tools/killvalue-data/gen-data.js - do not edit by hand.",
  "-- Source: " + SOURCE_NAME + ".",
  ...CREDIT,
  "-- This is the \"Era baseline\": WoW Forever may have rebalanced loot or added creatures.",
  "-- Data.mob[creatureEntry] = \"coinMin:coinMax|item:expQty,...|refId:expTimes,...|skinItem:expQty,...|level:rank:maxHealth\"",
  "--                           rank: 0 normal, 1 elite, 2 rare elite, 3 boss, 4 rare",
  "-- Data.ref[refId]  = \"item:expQty,...\"   (reference_loot_template, fully flattened)",
  "-- Data.sell[item]  = vendor sell price in copper (only items that can drop)",
  "-- Data.meta[item]  = quality * 16 + bonding (bonding 1 pickup, 2 equip, 3 use, 4 quest)",
  "-- skin segment prefix H: / M: = gathered with Herbalism / Mining, not Skinning",
  "-- expQty = drop probability x average stack size, per kill.",
  "-- Data.skinPrior[\"type:family\"][level] = \"item:expQty,...\": the skinning guess for a creature",
  "--                           the baseline lacks (UnitCreatureType and UnitCreatureFamily ids).",
  "-- Data.contents[item] = \"coinMin:coinMax|item:expQty,...\": what opening a dropped container gives",
  "--                           (no lock; item_loot_template, the same loot rules), per open.",
  "-- Generated " + new Date().toISOString().slice(0, 10) + ": " + mobsWithData + " creatures, " +
    refLines.length + " reference pools, " + metaLines.length + " items, " + sellCount + " sell prices, " + bopCount + " bind-on-pickup.",
  "",
  "local _, root = ...",
  "local ns = root.Feature(\"killvalue\")",
  "",
];
const out = header.join("\n") +
  "local mob = {\n" + mobLines.join("\n") + "\n}\n" +
  "local ref = {\n" + refLines.join("\n") + "\n}\n" +
  "local sell = {\n" + sellLines.join("\n") + "\n}\n" +
  "local meta = {\n" + metaLines.join("\n") + "\n}\n" +
  "local skinPrior = {\n" + priorLines.join("\n") + "\n}\n" +
  "local contents = {\n" + containerLines.map((c) => c[1]).join("\n") + "\n}\n" +
  "ns.Data = { mob = mob, ref = ref, sell = sell, meta = meta, skinPrior = skinPrior, contents = contents, source =\"Era baseline (" + SOURCE_NAME + ")\", creatures = " + mobsWithData + ", items = " + metaLines.length + " }\n";
fs.writeFileSync(OUT, out);
console.log("wrote " + OUT + ": " + mobsWithData + " creatures, " + refLines.length + " refs, " +
  metaLines.length + " items, " + sellCount + " sell prices, " + bopCount + " BoP, " +
  (out.length / 1024 / 1024).toFixed(2) + " MB");
