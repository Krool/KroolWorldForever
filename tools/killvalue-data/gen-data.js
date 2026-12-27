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
const { load, SURE, SOURCE_NAME, VMANGOS_NAME, CREDIT } = require("./checked");

const OUT = path.join(__dirname, "..", "..", "KroolWorldForever", "Features", "KillValue", "Data.lua");
const { columns, rows, loadLoot, logged, whole, seenOn, vmangos } = load();

// ---- loot templates --------------------------------------------------------
const creatureLoot = loadLoot("creature_loot_template");
const refLoot = loadLoot("reference_loot_template");
const skinLoot = loadLoot("skinning_loot_template");
console.log("loot templates: creature", creatureLoot.size, "reference", refLoot.size, "skinning", skinLoot.size);

// Expected quantity per item for one processing of a template.
// Returns Map(item -> expected count) plus Map(ref -> expected times) when flattenRefs is
// false (creature templates keep refs as pointers so shared world-drop pools are stored once).
function expand(entries, flattenRefs, depth, pools = refLoot) {
  const items = new Map();
  const refs = new Map();
  const add = (map, k, v) => map.set(k, (map.get(k) || 0) + v);
  const hit = (row, p) => {
    if (p <= 0) return;
    if (row.minOrRef < 0) {
      const ref = -row.minOrRef;
      const times = Math.max(1, row.max);
      if (flattenRefs) {
        const sub = pools.get(ref);
        if (!sub || depth > 8) return;
        const r = expand(sub, true, depth + 1, pools);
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

// ---- what classic-db lacks (0.71.0) ----------------------------------------
// Owner, 2026-12-27: "Yea fix those first", on the drops and coins below. Both from VMaNGOS as of the last patch, for
// every creature it knows (docs/features/killvalue.md, "Coins and missing drops from VMaNGOS": how they were checked).
//  * Coins: VMaNGOS's. Over the owner's 341 creatures with 5+ corpses they are within 2% to 14% of what fell at every
//    level; classic-db's were 2.3 to 2.6 times too low from level 40 on.
//  * Pools: one of classic-db's that VMaNGOS backs less than BACKED of (by expected drops) gives way, and one of VMaNGOS's
//    comes in when less than BACKED of it is covered by what the creature has left. A pool goes whole and comes without
//    what the creature already has: Princess Theradras' whole pool beside the classic-db part of it counted her loot twice.
//  * Own drops VMaNGOS lists and nothing here gives, at its chance, unless the logs rule one out (below).
//  * A drop players logged on the creature stays when its pool gives way, at classic-db's chance.
//  * VMaNGOS writes many world drops out creature by creature. One under WORLD that some pool holds too goes in as a pool of
//    its own (WORLD_POOL + item), so the drop search says "World drop" and does not list every creature it is on.
const BACKED = 0.75;
const FLOOR = 0.0005; // an own drop under 0.05% is not added: 15,000 rows that move no value
const VM_POOL = 1000000; // a VMaNGOS pool's id here, unless classic-db has the same pool under the same id
const WORLD_POOL = 2000000, WORLD = 0.01;
const filled = { coins: 0, poolsOut: 0, poolsIn: 0, own: 0, world: 0, logged: 0, creatures: 0 };
const vmPools = new Map(); // pool id in Data.ref -> Map(item -> expected quantity)
{
  const qi = columns("item_template"), known = new Map(); // item -> whether it is a quest item
  for (const r of rows("item_template")) known.set(+r[qi.entry], +r[qi.class] === 12 || +r[qi.bonding] === 4);
  const counts = (id) => known.get(id) === false; // a real item and no quest item
  const flat = new Map(), vmFlat = new Map();
  const poolOf = (ref) => { if (!flat.has(ref)) flat.set(ref, expand(refLoot.get(ref) || [], true, 0).items); return flat.get(ref); };
  const vmPoolOf = (ref) => {
    if (!vmFlat.has(ref)) vmFlat.set(ref, new Map([...expand(vmangos.reference.get(ref) || [], true, 0, vmangos.reference).items].filter(([id]) => counts(id))));
    return vmFlat.get(ref);
  };
  const same = (a, b) => a.size === b.size && [...a].every(([id, q]) => Math.abs((b.get(id) || 0) - q) <= 1e-9 + q * 1e-6);
  const cuts = new Map(); // "pool|items left" -> its id here
  const poolId = (ref, items) => {
    const whole = items.size === vmPoolOf(ref).size;
    if (whole && refLoot.has(ref) && same(poolOf(ref), items)) return ref;
    const key = ref + "|" + (whole ? "" : [...items.keys()].join());
    if (!cuts.has(key)) {
      const id = VM_POOL + cuts.size + 1;
      cuts.set(key, id);
      vmPools.set(id, items);
    }
    return cuts.get(key);
  };
  const share = (pool, has) => { // how much of a pool's drops `has` covers
    let all = 0, hit = 0;
    for (const [id, q] of pool) if (counts(id)) { all += q; if (has(id)) hit += q; }
    return all ? hit / all : 1;
  };
  const pooled = new Set(); // every item some pool holds
  for (const ref of refLoot.keys()) for (const id of poolOf(ref).keys()) pooled.add(id);
  for (const ref of vmangos.reference.keys()) for (const id of vmPoolOf(ref).keys()) pooled.add(id);
  const give = (loot, id, q) => {
    if (q >= WORLD || !pooled.has(id)) { loot.items.set(id, q); filled.own++; return; }
    vmPools.set(WORLD_POOL + id, new Map([[id, 1]]));
    loot.refs.set(WORLD_POOL + id, q);
    filled.world++;
  };
  for (const [entry, m] of mobs) {
    const v = vmangos.creatures.get(entry);
    if (!v) continue;
    if (v.coin[0] !== m.gmin || v.coin[1] !== m.gmax) { [m.gmin, m.gmax] = v.coin; filled.coins++; }
    if (!vmangos.creature.has(v.loot)) continue;
    const mine = expand((m.lootId && creatureLoot.get(m.lootId)) || [], false, 0);
    const theirs = expand(vmangos.creature.get(v.loot), false, 0, vmangos.reference);
    const listed = new Set([...theirs.items.keys()]);
    for (const ref of theirs.refs.keys()) for (const id of vmPoolOf(ref).keys()) listed.add(id);
    const out = [];
    for (const ref of [...mine.refs.keys()]) if (refLoot.has(ref) && share(poolOf(ref), (id) => listed.has(id)) < BACKED) { out.push([ref, mine.refs.get(ref)]); mine.refs.delete(ref); }
    const has = new Set(mine.items.keys());
    for (const ref of mine.refs.keys()) for (const id of poolOf(ref).keys()) has.add(id);
    const come = [...theirs.refs].filter(([ref]) => vmPoolOf(ref).size && share(vmPoolOf(ref), (id) => has.has(id)) < BACKED);
    const before = new Set(has); // two of VMaNGOS's pools may share an item: both count
    for (const [ref, times] of come) {
      const id = poolId(ref, new Map([...vmPoolOf(ref)].filter(([item]) => !before.has(item))));
      mine.refs.set(id, (mine.refs.get(id) || 0) + times);
      for (const item of vmPoolOf(ref).keys()) has.add(item);
    }
    const log = logged.get(entry);
    let more = 0;
    for (const [id, q] of theirs.items) {
      if (!counts(id) || has.has(id) || q < FLOOR) continue;
      give(mine, id, q);
      has.add(id);
      more++;
    }
    if (log) for (const [ref, times] of out) for (const [id, q] of poolOf(ref)) if (log.items.has(id) && counts(id) && !has.has(id)) { give(mine, id, q * times); has.add(id); filled.logged++; }
    filled.poolsOut += out.length; filled.poolsIn += come.length;
    if (out.length || come.length || more) filled.creatures++;
    m.loot = mine;
  }
}
console.log("from VMaNGOS: " + filled.coins + " creatures' coins; " + filled.creatures + " creatures' loot (" + filled.own + " own drops and " + filled.world + " world drops added; " + filled.poolsOut + " pools out, " + filled.poolsIn + " in; " + filled.logged + " logged drops kept)");

// ---- what the logs rule out (0.71.0) -----------------------------------------
// Both databases can be wrong about Forever: Dark Iron Scraps on Blackrock Depths' dwarves (18%, 0 in 1,324 corpses), the
// Broken Arrow and Extinguished Torch slimes gave. A creature's own drop goes when nobody saw it there and missing it is under 1 in 1,000
// (SURE): on this creature's corpses alone, or, for an item no corpse of any creature ever gave, on all its creatures'
// together. Judged by the chance, never by the quantity (a 30% drop in stacks of 3 is not 90%: 0.30.2's mistake), on EG
// Link's corpses only, which hold every item: Drop Tables skips quest items, and Forever made many drops quest items (Evil
// Bat Eye: 0 in its 418 corpses, 6 in EG Link's 18). Pools stay: one item of a pool says nothing about the rest.
const ruled = { rows: 0, creatures: 0, items: new Set() };
{
  const chances = (list) => { // item -> the chance of at least one, own rows only
    const out = new Map(), groups = new Map();
    const add = (id, p) => out.set(id, 1 - (1 - (out.get(id) || 0)) * (1 - p));
    for (const r of list || []) {
      if (r.minOrRef < 0 || r.chance < 0) continue;
      if (r.group === 0) { if (r.chance > 0) add(r.item, Math.min(r.chance, 100) / 100); continue; }
      if (!groups.has(r.group)) groups.set(r.group, []);
      groups.get(r.group).push(r);
    }
    for (const g of groups.values()) {
      let used = 0;
      const equal = g.filter((r) => !(r.chance > 0));
      for (const r of g) if (r.chance > 0) { const p = Math.min(r.chance / 100, Math.max(0, 1 - used)); used += p; add(r.item, p); }
      if (used < 1) for (const r of equal) add(r.item, (1 - used) / equal.length);
    }
    return out;
  };
  const everSeen = new Set(); // on any corpse, in any log
  for (const list of seenOn.values()) for (const id of list) everSeen.add(id);
  const missed = new Map(); // item -> the log chance of all its creatures' corpses missing it
  const own = []; // [creature, item, that log chance on its own corpses]
  for (const [entry, m] of mobs) {
    const log = whole.get(entry);
    if (!m.loot && m.lootId && creatureLoot.has(m.lootId)) m.loot = expand(creatureLoot.get(m.lootId), false, 0);
    if (!m.loot || !log || !log.n) continue;
    const mine = chances(creatureLoot.get(m.lootId)), v = vmangos.creatures.get(entry), theirs = v ? chances(vmangos.creature.get(v.loot)) : new Map();
    for (const id of m.loot.items.keys()) {
      if ((seenOn.get(entry) || new Set()).has(id)) continue;
      const p = Math.min(mine.has(id) ? mine.get(id) : theirs.get(id) || 0, 0.9999);
      const none = log.n * Math.log(1 - p);
      own.push([entry, id, none]);
      if (!everSeen.has(id)) missed.set(id, (missed.get(id) || 0) + none);
    }
  }
  const never = new Set([...missed].filter(([, none]) => Math.exp(none) < SURE).map(([id]) => id));
  const hit = new Set();
  for (const [entry, id, none] of own) if (!never.has(id) && Math.exp(none) < SURE) { mobs.get(entry).loot.items.delete(id); ruled.rows++; hit.add(entry); ruled.items.add(id); }
  for (const [entry, m] of mobs) if (m.loot) for (const id of never) if (m.loot.items.delete(id)) { ruled.rows++; hit.add(entry); ruled.items.add(id); }
  ruled.creatures = hit.size;
  ruled.never = never;
  if (never.size > 200 || ruled.rows > 5000) throw new Error("the logs rule out too much: " + never.size + " items, " + ruled.rows + " drops");
}
console.log("ruled out by the logs: " + ruled.rows + " drops on " + ruled.creatures + " creatures, " + ruled.never.size + " items on every creature");
if (process.argv.includes("--ruled")) {
  const nameOf = new Map(), ii = columns("item_template");
  for (const r of rows("item_template")) nameOf.set(+r[ii.entry], r[ii.name]);
  console.log("  everywhere: " + [...ruled.never].map((id) => id + " " + nameOf.get(id)).join(", "));
  console.log("  on some: " + [...ruled.items].filter((id) => !ruled.never.has(id)).map((id) => id + " " + nameOf.get(id)).join(", "));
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
  if (m.loot || (m.lootId && creatureLoot.has(m.lootId))) {
    const ex = m.loot || expand(creatureLoot.get(m.lootId), false, 0);
    drops = encodeItems(ex.items, MIN_Q);
    for (const it of ex.items.keys()) usedItems.add(it);
    const rp = [];
    for (const [ref, t] of [...ex.refs].sort((a, b) => b[1] - a[1] || a[0] - b[0])) {
      if (t >= MIN_Q && (refLoot.has(ref) || vmPools.has(ref))) { rp.push(ref + ":" + fmt(t)); usedRefs.add(ref); }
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
  const items = vmPools.get(ref) || expand(refLoot.get(ref), true, 0).items;
  for (const it of items.keys()) usedItems.add(it);
  refLines.push("[" + ref + "]=\"" + encodeItems(items, MIN_Q) + "\",");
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
  "-- Coins, and the drops classic-db lacks (pools numbered from " + VM_POOL + " up; from " + WORLD_POOL + " up, one world drop each): " + VMANGOS_NAME() + ",",
  "--   GPL-2.0-or-later, credited to the VMaNGOS project (NOTICE.txt).",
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
