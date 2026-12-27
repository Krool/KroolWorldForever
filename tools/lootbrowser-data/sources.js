// Readers for the three outside sources Loot Browser's generator joins to cmangos classic-db. All of
// them only PARSE text (nothing is executed or loaded as code) and throw on a shape they do not know.
//
// - ForeverDB.net (GPL-3.0 with an attribution term): ForeverDB/Data/Loot.lua, ForeverDB_Helper/Data/Dungeons.lua and
//   Raids.lua, what ForeverDB players' addons recorded in WoW Forever and what the Forever client says.
//   Credit: "Data from ForeverDB.net (https://foreverdb.net)".
// - Efficient Games' EG Link output (CC BY 4.0): data/wowf/<build>/encounters.json.
// - AllTheThings' Forever database (MIT): .contrib/.db/forever/dungeons & raids/*.lua, world drops/world drops.lua, the
//   zone files, and the dungeon, expansion feature, holiday, PvP, secrets and character folders (readAttForever).
// - Forever Drop Tables (CC BY-SA 4.0): data/shared.json, drop counts per creature its players and three imports recorded.
//   Credit: "Forever Drop Tables contributors, https://github.com/valcheffnet/DropTables".
// All are downloaded by hand into tools/lootbrowser-data/cache/ (git-ignored); see docs/features/lootbrowser.md.
"use strict";
const fs = require("fs");
const path = require("path");
const { parse, idOf } = require("./luatext");

const read = (...p) => fs.readFileSync(path.join(...p), "utf8");
const unq = (s) => s.replace(/\\(.)/g, "$1");

// ---------------------------------------------------------------- ForeverDB
// "item:pct:src[:h[:kills[:seen]]]" separated by ";" (the header of Loot.lua says so, and ForeverDB's own
// LootBrowser.lua parses it so). src f = seen in Forever, c = Classic data (ignored here: classic-db has it);
// pct is measured over `kills` looted kills when kills > 0, else Classic's; seen = times players saw it drop;
// h = 1 "hidden by Blizzard" / 2 "revealed by players" is about the item's stats in the tooltip, not the drop.
function parseFdbLoot(s) {
  const out = [];
  for (const part of s.split(";")) {
    if (!part.trim()) continue;
    const m = part.match(/^\s*(\d+):([\d.]*):?([a-z]*):?(\d*):?(\d*):?(\d*)\s*$/);
    if (!m) throw new Error("ForeverDB loot part not understood: " + JSON.stringify(part));
    out.push({ item: +m[1], pct: m[2] === "" ? 0 : +m[2], src: m[3] || "c", h: +m[4] || 0, kills: +m[5] || 0, seen: +m[6] || 0 });
  }
  return out;
}

// -> { line (the "-- Data: ForeverDB.net" header line, verbatim), build, insts: Map(map -> { name, kind, lv, bosses: [{ npc, name, rows }], trash: rows }) }
function readForeverDB(dir) {
  const file = path.join(dir, "ForeverDB", "Data", "Loot.lua");
  const text = read(file);
  const lines = text.split(/\r?\n/);
  const line = lines[0];
  if (!line.startsWith("-- Data: ForeverDB.net (https://foreverdb.net)")) throw new Error("Loot.lua's first line is not ForeverDB's credit line any more");
  const build = (line.match(/build ([\d.]+)/) || [])[1] || "";
  const insts = new Map();
  let cur = null, inBosses = false;
  for (const l of lines) {
    let m = l.match(/^    \{ id = (\d+), name = "((?:[^"\\]|\\.)*)", kind = "(\w+)"(?:, lv = "([^"]*)")?/);
    if (m) {
      cur = { name: unq(m[2]), kind: m[3], lv: m[4] || "", bosses: [], trash: [] };
      insts.set(+m[1], cur);
      inBosses = false;
      continue;
    }
    if (!cur) continue;
    if (/^      bosses = \{\s*$/.test(l)) { inBosses = true; continue; }
    if (inBosses && /^      \},?\s*$/.test(l)) { inBosses = false; continue; }
    if (inBosses && /^\s+\{/.test(l)) {
      m = l.match(/^\s+\{ (?:npc = (\d+), )?name = "((?:[^"\\]|\\.)*)", loot = "([^"]*)" \},?\s*$/);
      if (!m) throw new Error("ForeverDB boss line not understood: " + l.slice(0, 120));
      cur.bosses.push({ npc: +m[1] || 0, name: unq(m[2]), rows: parseFdbLoot(m[3]) });
      continue;
    }
    m = l.match(/^      trash = "([^"]*)"/);
    if (m) cur.trash = parseFdbLoot(m[1]);
  }
  if (insts.size < 20) throw new Error("ForeverDB Loot.lua: only " + insts.size + " instances read");
  return { line, build, insts };
}

// ForeverDB_Helper's Dungeons.lua: [map]={n=..., lv={min,max}, lvSrc=..., bosses={{n=..., enc=<encounter id>, ...}, ...}}
// -> Map(map -> { name, enc: Map(encId -> boss name), lv: [min, max] or null, lvSrc, wings: [{ name, lv }] }). lvSrc "f": the levels are the
// Forever client's (the file's legend: s seen in Forever, c client clue, f the Forever client, b Blizzard).
function readHelper(dir) {
  const text = read(dir, "ForeverDB_Helper", "Data", "Dungeons.lua");
  const out = new Map();
  for (const m of text.matchAll(/^\[(\d+)\]=\{n="((?:[^"\\]|\\.)*)",kind="(\w+)"(.*)$/gm)) {
    const enc = new Map();
    const b = m[4].match(/bosses=\{(.*?)\}\},/) || m[4].match(/bosses=\{(.*)/);
    for (const e of (b ? b[1] : "").matchAll(/\{n="((?:[^"\\]|\\.)*)",enc=(\d+)/g)) enc.set(+e[2], unq(e[1]));
    const lv = m[4].match(/^[^{]*?,lv=\{(\d+),(\d+)\},lvSrc="(\w*)"/); // the record's own lv (wings carry theirs later)
    const w = m[4].match(/wings=\{(.*?)\}\},/);
    const wings = [];
    for (const x of (w ? w[1] : "").matchAll(/\{n="((?:[^"\\]|\\.)*)",lv=\{(\d+),(\d+)\}/g)) wings.push({ name: unq(x[1]), lv: [+x[2], +x[3]] });
    out.set(+m[1], { name: unq(m[2]), kind: m[3], enc, lv: lv ? [+lv[1], +lv[2]] : null, lvSrc: lv ? lv[3] : "", wings });
  }
  return out;
}

// ForeverDB's Items.lua: [item]="fact|fact|...", the fact s<drops seen>~<players> on every item its players saw drop
// anywhere in Forever -> Set(item).
function readForeverSeen(dir) {
  const text = read(dir, "ForeverDB", "Data", "Items.lua");
  if (!/ s<drops seen>~<players>/.test(text.slice(0, 2000).replace(/;/g, " "))) throw new Error("ForeverDB Items.lua: its legend no longer names the s fact");
  const out = new Set();
  for (const m of text.matchAll(/\[(\d+)\]="((?:[^"\\]|\\.)*)"/g)) if (m[2].split("|").some((f) => /^s[1-9]\d*~\d+$/.test(f))) out.add(+m[1]);
  if (out.size < 1000) throw new Error("ForeverDB Items.lua: only " + out.size + " items seen dropping");
  return out;
}

// ---------------------------------------------------------------- Forever Drop Tables
// data/shared.json (its README): mobs[npc].buckets[group size] = { kills, lootable, opened, items: { [item]: { drops, ... } } }.
// Its counts run low in a party: a drop ForeverDB saw on every kill of a boss is on 96% of the corpses Drop Tables' solo
// players opened (22 of 23) and on 81% of a party of five's (179 of 220, checked 2026-12-22; an item that goes to a roll
// may never show in the window). So it stands in for ForeverDB only with clearly more kills (DT_MORE), and never talks a sure
// drop down (couldBeSure). Quest items are never in it, so their absence says nothing.
// The imports' notices sit in NOTICE: a new import stops the generator until its notice is added there.
const DT_CREDIT = "Forever Drop Tables contributors, https://github.com/valcheffnet/DropTables";
const DT_IMPORTS = ["blackthornes-mit", "eglink", "everloot"];
const DT_KEEP = 0.81; // the share of a party's drops it records
const DT_MORE = 1.5; // it replaces a ForeverDB rate only on this many times the kills
// ForeverDB's rate for an item stands only on 10+ looted kills of its own row (not the boss's best-watched row): under
// that, the item is marked seen and keeps Classic's chance, and an item players' counts alone put on a creature is left out.
const MIN_KILLS = 10;
// Whether a drop that came this often could be on every kill, given what a party's windows miss (two standard errors).
const couldBeSure = (drops, kills) => drops >= DT_KEEP * kills - 2 * Math.sqrt(DT_KEEP * (1 - DT_KEEP) * kills);
// -> { credit, built: "2026-12-22", submissions, mobs: Map(npc -> { n: corpses opened, items: Map(item -> corpses it dropped from) }) }
function readDropTables(dir) {
  const j = JSON.parse(read(dir, "shared.json"));
  if (j.attribution !== DT_CREDIT || j.license !== "CC-BY-SA-4.0") throw new Error(`Drop Tables' credit or license changed: ${j.attribution} (${j.license})`);
  const extra = (j.imports || []).map((i) => i.id).filter((i) => !DT_IMPORTS.includes(i));
  if (extra.length) throw new Error("Drop Tables has a new import: read its license, add its notice to NOTICE, then name it here: " + extra.join(", "));
  const mobs = new Map();
  for (const [npc, m] of Object.entries(j.mobs)) {
    const o = { n: 0, items: new Map() };
    for (const b of Object.values(m.buckets)) {
      if (!(b.opened >= 0) || !b.items) throw new Error("Drop Tables creature " + npc + " not understood");
      o.n += b.opened;
      for (const [i, x] of Object.entries(b.items)) if (x.drops > 0) o.items.set(+i, (o.items.get(+i) || 0) + x.drops);
    }
    if (o.n > 0) mobs.set(+npc, o);
  }
  if (mobs.size < 2000) throw new Error("Drop Tables: only " + mobs.size + " creatures read");
  return { credit: DT_CREDIT, built: new Date(j.built * 1000).toISOString().slice(0, 10), submissions: j.submissions, mobs };
}

// EG Link's data/wowf/<build>/loot.json files, kept as loot-<build>.json: sources["npc:<id>|<flags>"] = { windows, items }.
// Drop Tables already carries its rates; read only for whether an item was ever seen, quest items included.
// -> { mobs: Map(npc -> { n, items }) for corpses, items: Set(item) seen in any window (objects, containers and rolls too) }
function readEgLoot(dir) {
  const mobs = new Map(), all = new Set();
  const files = fs.readdirSync(dir).filter((f) => /^loot-[\d.]+\.json$/.test(f));
  for (const f of files) {
    const j = JSON.parse(read(dir, f));
    for (const part of [j.sources, j.rolls]) for (const v of Object.values(part || {})) for (const i of Object.keys(v.items || {})) all.add(+i);
    for (const [k, v] of Object.entries(j.sources || {})) {
      const m = k.match(/^npc:(\d+)(\|.*)?$/);
      if (!m || /spell:/.test(k)) continue; // a spell: skinning, pickpocketing
      const o = mobs.get(+m[1]) || { n: 0, items: new Map() };
      o.n += v.windows || 0;
      for (const [i, x] of Object.entries(v.items || {})) o.items.set(+i, (o.items.get(+i) || 0) + (x.drops || 0));
      mobs.set(+m[1], o);
    }
  }
  if (files.length < 10 || mobs.size < 1000) throw new Error(`EG Link loot: ${files.length} files, ${mobs.size} creatures`);
  return { mobs, items: all };
}

// EG Link's windows on objects (herbs, veins, crates, chests), over every build: Map(object -> { n: opens, items: Map(item ->
// opens that gave it), amount: Map(item -> how many they gave) }). A vein's every mine is an open.
function readEgObjects(dir) {
  const out = new Map();
  for (const f of fs.readdirSync(dir).filter((x) => /^loot-[\d.]+\.json$/.test(x))) {
    for (const [k, v] of Object.entries(JSON.parse(read(dir, f)).sources || {})) {
      const m = k.match(/^object:(\d+)(\||$)/);
      if (!m) continue;
      if (!out.has(+m[1])) out.set(+m[1], { n: 0, items: new Map(), amount: new Map() });
      const o = out.get(+m[1]);
      o.n += v.windows || 0;
      for (const [i, x] of Object.entries(v.items || {})) {
        o.items.set(+i, (o.items.get(+i) || 0) + (x.drops || 0));
        o.amount.set(+i, (o.amount.get(+i) || 0) + (x.quantity || 0));
      }
    }
  }
  if (out.size < 200) throw new Error("EG Link loot: only " + out.size + " objects read");
  return out;
}

// One creature's drops seen in Forever, ForeverDB's rows (src f) and Drop Tables' counts together: per item one source, never
// their sum (a player who runs both addons is in both). ForeverDB's, unless it has under MIN_KILLS kills and Drop Tables more,
// or Drop Tables has DT_MORE times as many. mobs: the Drop Tables records of
// the creatures the entry stands for; isQuest(item): Drop Tables leaves it out, so it saw none by design.
// -> rows as parseFdbLoot's, plus from ("f" ForeverDB, "d" Drop Tables) and less (the other source would have been taken for
// its kills, but saw none: the rate reads high).
function joinRows(rows, mobs, isQuest) {
  const f = new Map(rows.filter((r) => r.src === "f").map((r) => [r.item, r]));
  const fKills = Math.max(0, ...[...f.values()].map((r) => r.kills));
  const dKills = Math.max(0, ...mobs.map((m) => m.n));
  const d = new Map();
  for (const m of mobs) for (const [item, drops] of m.items) if (!d.has(item) || m.n > d.get(item).kills) d.set(item, { item, pct: (100 * drops) / m.n, src: "f", h: 0, kills: m.n, seen: drops, from: "d" });
  const out = [];
  for (const item of new Set([...f.keys(), ...d.keys()])) {
    const a = f.get(item), b = d.get(item);
    const more = (n, m) => n > m && (m < MIN_KILLS || n >= DT_MORE * m); // Drop Tables on n kills over ForeverDB on m
    const sure = a && b && a.kills >= MIN_KILLS && a.pct >= 95 && couldBeSure(b.seen, b.kills);
    if (a && (!b || sure || !more(b.kills, a.kills))) out.push({ ...a, from: "f", less: !b && !isQuest(item) && more(dKills, a.kills) });
    else out.push({ ...b, less: !a && !more(b.kills, fKills) && fKills > 0 });
  }
  return out;
}

// An instance's levels, [min, max] or null: the Forever client's, from ForeverDB_Helper (lvSrc "f"), else
// ForeverDB's Loot.lua. Loot Browser and Dungeon Entrances both read them here, so they show the same.
function levelsOf(helper, fdb, map) {
  const h = helper.get(map);
  if (h && h.lv && h.lvSrc === "f") return h.lv;
  const fi = fdb.insts.get(map);
  const m = fi && fi.lv.match(/^(\d+)(?:-(\d+))?$/);
  if (m) return [+m[1], +(m[2] || m[1])];
  return null;
}

// ForeverDB_Helper's Raids.lua: Forever's raids, {key=..., n="<name>", ..., dungeon=<map>, size=..., lv=..., ...} each
// -> [{ name, map }]. Only the raid records are read (their n= follows key=), not the bosses inside them.
function readRaids(dir) {
  const text = read(dir, "ForeverDB_Helper", "Data", "Raids.lua");
  const out = [];
  for (const m of text.matchAll(/\{key="\w+",n="((?:[^"\\]|\\.)*)",short="(?:[^"\\]|\\.)*",match=\{[^}]*\},dungeon=(\d+),/g)) out.push({ name: unq(m[1]), map: +m[2] });
  if (out.length < 1) throw new Error("ForeverDB_Helper Raids.lua: no raid read; its shape changed");
  return out;
}

// ---------------------------------------------------------------- EG Link
const LATIN = /^[\x20-\x7e -ɏ‘’]+$/; // English, French, German...: no Hangul, Han or Cyrillic
// -> Map(encounter id -> { name (newest Latin-script name over all builds, "" when none), map, bosses: [creature ids] })
function readEncounters(dir) {
  const root = path.join(dir, "data", "wowf");
  const out = new Map();
  for (const b of fs.readdirSync(root).sort()) {
    const f = path.join(root, b, "encounters.json");
    if (!fs.existsSync(f)) continue;
    const j = JSON.parse(fs.readFileSync(f, "utf8")).encounters || {};
    for (const [id, e] of Object.entries(j)) {
      const cur = out.get(+id) || { name: "", map: 0, bosses: [] };
      if (typeof e.name === "string" && LATIN.test(e.name)) cur.name = e.name;
      if (e.map) cur.map = e.map;
      if (Array.isArray(e.bosses) && e.bosses.length) cur.bosses = e.bosses;
      out.set(+id, cur);
    }
  }
  if (out.size < 100) throw new Error("EG Link encounters.json: only " + out.size + " encounters read");
  return out;
}

// ---------------------------------------------------------------- AllTheThings
const ADDED = /ADDED_1_60_1$/;
const isAdded = (node) => {
  const t = node && node.map && node.map.timeline;
  return !!(t && t.arr && t.arr.some((x) => ADDED.test(idOf(x))));
};
const num = (v) => (typeof v === "number" ? v : 0);

// Items directly under a groups table: [{ id, added }].
function itemsOf(groups) {
  const out = [];
  for (const g of (groups && groups.arr) || []) {
    if (g && g.fn === "i" && typeof g.args[0] === "number") out.push({ id: g.args[0], added: isAdded(g.args[1]) });
  }
  return out;
}

// One ATT instance file -> { id, comment name, levels from "Blizzard lists it for levels a-b", lvl, bosses, rares, zone items, common }.
//   bosses: [{ enc, name (ATT's comment), npc (creatureID or the first of crs), crs, items }] in file order.
//   rares: [{ npc, name, items, loose (a creature outside the RARES header), rareSpawn (its description says "rare spawn"),
//     enc (the encounter it is listed inside, when it is) }].
//   zone: [{ id, added, cr (the creature ATT names, 0 when none) }], the ZONE_DROPS headers'.
//   common: [{ crs, items }], the COMMON_BOSS_DROPS headers' that name their creatures (any of them can drop each item).
function readAttInstance(file) {
  const text = read(file);
  const tree = parse(text);
  const root = tree.find((x) => x && x.fn === "instanceroot");
  if (!root) return null;
  const names = new Map(); // "e:3311" / "n:269111" -> the comment after it
  for (const m of text.matchAll(/\b(e|n)\((\d+),\s*\{[ \t]*--[ \t]*([^\r\n]*)/g)) names.set(m[1] + ":" + m[2], m[3].replace(/\s*<.*$/, "").trim());
  const lv = text.match(/Blizzard lists it for levels (\d+)-(\d+)/);
  const inst = {
    id: root.args[0],
    name: ((text.match(/instanceroot\(\d+,\s*\{[ \t]*--[ \t]*([^\r\n]*)/) || [])[1] || "").trim(),
    levels: lv ? [+lv[1], +lv[2]] : null,
    lvl: num(root.args[1] && root.args[1].map && root.args[1].map.lvl),
    bosses: [], rares: [], zone: [], common: [],
  };
  const crsOf = (m) => ((m && m.crs && m.crs.arr) || []).filter((x) => typeof x === "number");
  const rareSpawn = (m) => !!(m && typeof m.description === "string" && /\brare spawn\b/i.test(m.description));
  // enc: the encounter a creature is listed inside (the Ring of Law's six sit in e(372) as n(creature) each).
  const walk = (v, inRares, enc) => {
    if (!v || typeof v !== "object") return;
    if (v.arr) { for (const x of v.arr) walk(x, inRares, enc); return; }
    if (!v.fn) return;
    const t = [...v.args].reverse().find((a) => a && a.map); // the children table is the last argument
    const m = t && t.map;
    if (v.fn === "e" && m) {
      const crs = crsOf(m);
      const npc = typeof m.creatureID === "number" ? m.creatureID : crs[0] || 0;
      inst.bosses.push({ enc: v.args[0], name: names.get("e:" + v.args[0]) || "", npc, crs: npc ? [npc, ...crs.filter((c) => c !== npc)] : crs, items: itemsOf(m.groups) });
      if (m.groups) walk(m.groups, inRares, v.args[0]); // creatures listed inside the encounter, with their own items
      return;
    }
    if (v.fn === "n" && m) {
      const kind = idOf(v.args[0]);
      if (kind === "RARES") { walk(m.groups || { arr: t.arr }, true, enc); return; }
      if (kind === "ZONE_DROPS") {
        for (const g of (m.groups && m.groups.arr) || t.arr) {
          if (g && g.fn === "i" && typeof g.args[0] === "number") {
            const o = g.args[1] && g.args[1].map;
            inst.zone.push({ id: g.args[0], added: isAdded(g.args[1]), cr: typeof (o && o.cr) === "number" ? o.cr : 0 });
          }
        }
        return;
      }
      if (kind === "COMMON_BOSS_DROPS") {
        const crs = crsOf(m);
        if (crs.length) inst.common.push({ crs, items: itemsOf(m.groups || { arr: t.arr }) });
        return;
      }
      if (typeof v.args[0] === "number") {
        // A creature: ATT lists an instance's rares (and, inside a wing header, summoned bosses) so. Its items sit
        // in the table's array part, or in groups when the table has keys (description, provider).
        const items = itemsOf(m.groups || { arr: t.arr });
        const r = { npc: v.args[0], name: names.get("n:" + v.args[0]) || "", items, rareSpawn: rareSpawn(m) };
        if (!inRares) r.loose = true;
        if (enc) r.enc = enc;
        inst.rares.push(r);
        return;
      }
    }
    if (m && (m.groups || t.arr.length)) walk(m.groups || { arr: t.arr }, inRares, enc);
    else if (t && t.arr.length) walk({ arr: t.arr }, inRares, enc);
  };
  walk(root.args[1] && root.args[1].map && root.args[1].map.groups, false, 0);
  return inst;
}

// Every .lua file of the folder that holds an instance root -> Map(root id -> instance).
function readAtt(dir) {
  const d = path.join(dir, "dungeons & raids");
  const out = new Map();
  for (const f of fs.readdirSync(d)) {
    if (!f.endsWith(".lua")) continue;
    const inst = readAttInstance(path.join(d, f));
    if (inst) out.set(inst.id, inst);
  }
  if (out.size < 20) throw new Error("ATT: only " + out.size + " instance files read");
  return out;
}

// ATT's "world drops/world drops.lua": what any creature can drop -> Map(item -> added in Forever (stamped
// TIMELINE.ADDED_1_60_1 on the item or a header above it)). Left out, as they are not creature drops: the
// pickpocketing section, the Lockpicking header (what junkboxes hold) and items with a cost (made by exchange).
function readAttWorld(dir) {
  const tree = parse(read(dir, "world drops", "world drops.lua"));
  const root = tree.find((x) => x && x.fn === "root");
  if (!root) throw new Error("ATT world drops.lua: no root(...) node");
  const out = new Map();
  let skipped = 0;
  (function walk(n, added) {
    if (!n || typeof n !== "object") return;
    if (n.fn === "pickpocketing" || (n.fn === "header" && n.args[1] === 1810)) { skipped++; return; }
    const a = added || (n.args || []).some((x) => isAdded(x));
    if (n.fn === "i" && typeof n.args[0] === "number") {
      if (n.args[1] && n.args[1].map && n.args[1].map.cost) { skipped++; return; }
      out.set(n.args[0], (out.get(n.args[0]) || false) || a);
    }
    for (const x of n.args || []) walk(x, a);
    for (const x of n.arr || []) walk(x, a);
    if (n.map) for (const x of Object.values(n.map)) walk(x, a);
  })(root, false);
  if (out.size < 1000) throw new Error("ATT's world drop list has only " + out.size + " items");
  if (skipped < 3) throw new Error("ATT world drops.lua: the pickpocketing, Lockpicking or cost nodes were not found");
  return out;
}

// An item's provider = { "n", id } (who trades it: Rethiel the Greenwarden's Malignant Root) and the first item its
// cost = { { "i", id, n } } asks (Rotheap Innards), 0 for none.
const providerOf = (m) => {
  const p = m && m.provider && m.provider.arr;
  return p && p[0] === "n" && typeof p[1] === "number" ? p[1] : 0;
};
const costItemOf = (m) => {
  for (const c of (m && m.cost && m.cost.arr) || []) if (c && c.arr && c.arr[0] === "i" && typeof c.arr[1] === "number") return c.arr[1];
  return 0;
};

// ATT's zone files ("zones/<continent>/<zone>.lua", and Zephras Isle's at the top) -> { zones, names }:
//   zones: [{ file (its name, no .lua), map (UiMap id, 0 when ATT names it by a constant maps.lua lacks, such as
//     DEEPRUN_TRAM, or by its continent alone, as Timbermaw Hold), continent (UiMap id, 0 for none), items: [{ id, added,
//     npc, rare (under RARES), vendor (under VENDORS: sold, even where ATT has no cost yet), zoneDrop (under ZONE_DROPS), quest, object, cost,
//     desc, coord ([x, y, spots] or null), provider (an NPC that trades it), costItem (what it costs) }] }]: every item in the zone with what gives it, read from where ATT files it: the nearest creature
//     (n(id)) and whether it sits under the RARES header, the nearest quest (q(id): a reward) or object (o(id)), the
//     item's own description and cost, and the coordinates of the item or its creature.
//     added: stamped TIMELINE.ADDED_1_60_1 on the item or a node above it.
//   names: Map("n:id" | "q:id" | "o:id" -> ATT's comment after it, or after "cr = id,"; "<...>" titles dropped).
// The zones' MAP constants come from ATT's .config/constants/maps.lua.
function readAttZones(dir) {
  const consts = new Map();
  for (const m of read(dir, ".config", "constants", "maps.lua").matchAll(/^\s*([A-Z_]+)\s*=\s*(\d+);/gm)) consts.set(m[1], +m[2]);
  if (consts.size < 50) throw new Error("ATT maps.lua: only " + consts.size + " map constants");
  const mapOf = (v) => consts.get(idOf(v).replace(/^MAP\./, "")) || 0;
  const files = [];
  const top = path.join(dir, "zones");
  for (const f of fs.readdirSync(top)) {
    const p = path.join(top, f);
    if (fs.statSync(p).isDirectory()) { for (const g of fs.readdirSync(p)) if (g.endsWith(".lua") && !g.startsWith(".")) files.push({ p: path.join(p, g), folder: true }); }
    else if (f.endsWith(".lua") && !f.startsWith(".")) files.push({ p, folder: false });
  }
  const zones = [], names = new Map();
  const gone = (m) => {
    const t = ((m && m.timeline && m.timeline.arr) || []).map(idOf);
    return t.some((x) => /REMOVED_/.test(x)) || (t.some((x) => /CREATED_/.test(x)) && !t.some((x) => ADDED.test(x)));
  };
  // [x, y, spots]: coord, or the first of coords (a rare with several spawn points).
  const coordOf = (m) => {
    const many = m && m.coords && m.coords.arr;
    const c = (m && m.coord && m.coord.arr) || (many && many[0] && many[0].arr);
    return c && typeof c[0] === "number" && typeof c[1] === "number" ? [c[0], c[1], many ? many.length : 1] : null;
  };
  for (const { p: file, folder } of files) {
    const text = read(file);
    for (const m of text.matchAll(/\b(n|q|o)\((\d+),\s*\{[ \t]*--[ \t]*([^\r\n]*)/g)) names.set(m[1] + ":" + m[2], m[3].replace(/\s*<.*$/, "").trim());
    for (const m of text.matchAll(/\bcr = (\d+),[ \t]*--[ \t]*([^\r\n]*)/g)) if (!names.has("n:" + m[1])) names.set("n:" + m[1], m[2].replace(/\s*<.*$/, "").trim());
    const tree = parse(text);
    const root = tree.find((x) => x && x.fn === "maproot");
    if (!root) continue; // common vendor items.lua: no zone of its own
    const ids = root.args.filter((a) => a && typeof a.id === "string");
    if (!ids.length) throw new Error("ATT zone file without a map: " + file);
    // maproot(continent, zone, {...}); a top-level file names only its zone, a continent folder's file may name only the continent.
    const one = ids.length === 1;
    const zone = {
      file: path.basename(file, ".lua"),
      map: one && folder ? 0 : mapOf(ids[ids.length - 1]),
      continent: one ? (folder ? mapOf(ids[0]) : 0) : mapOf(ids[0]),
      items: [],
    };
    if (folder && !zone.continent) throw new Error("ATT zone file: no continent for " + file);
    const walk = (v, ctx) => {
      if (!v || typeof v !== "object") return;
      if (v.arr || v.map) {
        for (const x of v.arr || []) walk(x, ctx);
        if (v.map) for (const x of Object.values(v.map)) walk(x, ctx);
        return;
      }
      if (!v.fn) return;
      const t = [...v.args].reverse().find((a) => a && a.map);
      const m = t && t.map;
      if (gone(m)) return; // stamped REMOVED, or CREATED but not ADDED: skipped with all under it, as readAttForever does
      let c = { ...ctx, added: ctx.added || v.args.some((a) => isAdded(a)) };
      const head = idOf(v.args[0]);
      if (v.fn === "n" && typeof v.args[0] === "number") c = { ...c, npc: v.args[0], quest: 0, object: 0, coord: coordOf(m) || c.coord };
      else if (v.fn === "n" && head) {
        const known = { RARES: "rare", VENDORS: "vendor", ZONE_DROPS: "zoneDrop", QUESTS: "" };
        if (head in known) c = { ...c, rare: false, vendor: false, zoneDrop: false, ...(known[head] ? { [known[head]]: true } : {}) };
      }
      else if (v.fn === "q" && typeof v.args[0] === "number") c = { ...c, quest: v.args[0], npc: 0, object: 0, rare: false, vendor: false, zoneDrop: false };
      else if (v.fn === "o" && typeof v.args[0] === "number") c = { ...c, object: v.args[0], npc: 0, quest: 0, coord: coordOf(m) || c.coord };
      else if (v.fn === "i" && typeof v.args[0] === "number") {
        zone.items.push({
          id: v.args[0], added: c.added, npc: c.npc || (m && typeof m.cr === "number" ? m.cr : 0), rare: !!c.rare && !c.quest,
          vendor: !!c.vendor && !c.quest, zoneDrop: !!c.zoneDrop && !c.quest,
          quest: c.quest || 0, object: c.object || 0, cost: !!(m && m.cost), desc: m && typeof m.description === "string" ? m.description : "",
          coord: coordOf(m) || c.coord || null, provider: providerOf(m), costItem: costItemOf(m), bundle: ctx.bundle || 0,
        });
        c = { ...c, bundle: v.args[0] }; // items nested under this one are its contents, not the creature's own drops
      }
      for (const a of v.args) walk(a, c);
    };
    walk(root, { added: false, npc: 0, rare: false, vendor: false, zoneDrop: false, quest: 0, object: 0, bundle: 0, coord: null });
    zones.push(zone);
  }
  if (zones.length < 40) throw new Error("ATT: only " + zones.length + " zone files read");
  return { zones, names };
}

// What ATT says each gathering node gives in Forever: Map(object -> Set(item)), from the gather(...) list on an o() node of
// the profession files (herbs, veins, fishing pools) and Zul'Gurub's (Hakkari veins).
function readAttGather(dir) {
  const files = fs.readdirSync(path.join(dir, "professions")).filter((f) => f.endsWith(".lua")).map((f) => ["professions", f]);
  files.push(["dungeons & raids", "zul'gurub.lua"]);
  const out = new Map();
  const walk = (v) => {
    if (!v || typeof v !== "object") return;
    for (const x of v.arr || []) walk(x);
    if (v.map) for (const x of Object.values(v.map)) walk(x);
    if (!v.fn) return;
    if (v.fn === "o" && typeof v.args[0] === "number") {
      const t = [...v.args].reverse().find((a) => a && a.map), sym = t && t.map.sym;
      if (sym && sym.fn === "gather") {
        if (!out.has(v.args[0])) out.set(v.args[0], new Set());
        for (const i of sym.args) if (typeof i === "number") out.get(v.args[0]).add(i);
      }
    }
    for (const a of v.args) walk(a);
  };
  for (const f of files) for (const x of parse(read(dir, ...f))) walk(x);
  if (out.size < 80) throw new Error("ATT: only " + out.size + " gathering nodes read");
  return out;
}

// What Forever added outside the zone files (0.61.0; owner, 2026-12-20: "Do it all" after the sweep of what Loot Browser
// missed): ATT's dungeon, expansion feature, holiday, PvP, secrets and character folders. -> { items, names }:
//   items: [{ id, added (stamped TIMELINE.ADDED_1_60_1 on the item or a node above it: a battleground or a vendor Forever
//     brought back stamps its classic items too), own (stamped on the item itself), folder ("dungeons & raids"),
//     file (its name, no .lua), inst (instanceroot's id, 0 outside one), head (the first header constant under the file's
//     root: QUESTS, VENDORS, UNDERMINE_TRADER, TIER_ZERO_POINT_FIVE_SETS), npc, rare, vendor, quest (q(id), or the
//     Alliance quest of an allianceQuestData/hordeQuestData pair), questH (that pair's Horde quest), object, bundle (the
//     item a choice of items sits in: "Feline Boots, Legs, and Shoulders Set"), classes (["DRUID"]: cl() or a classes
//     field), side ("a", "h" or ""), lvl (the nearest lvl field), cost (the item or its quest asks one), desc, coord,
//     provider, costItem (as readAttZones') }]
//   names: Map("n:id" | "q:id" | "o:id" | "i:id" | "instanceroot:id" -> ATT's comment after it; "<...>" titles and a
//     trailing "[A]", "(H)", "[Alliance]" dropped).
//   skipped: the files left unread (Darkmoon Faire's).
// A node stamped REMOVED, or CREATED but not ADDED, is skipped with all under it; luatext drops comments, so ATT's
// commented-out content never reaches here.
const ATT_FOLDERS = ["dungeons & raids", "expansion features", "holidays", "pvp", "secrets", "character"];
function readAttForever(dir) {
  const files = [];
  const walkDir = (d, folder) => {
    for (const e of fs.readdirSync(d, { withFileTypes: true })) {
      if (e.name.startsWith(".")) continue;
      if (e.isDirectory()) walkDir(path.join(d, e.name), folder);
      else if (e.name.endsWith(".lua")) files.push({ p: path.join(d, e.name), folder });
    }
  };
  for (const f of ATT_FOLDERS) walkDir(path.join(dir, f), f);
  const items = [], names = new Map(), skipped = [];
  const timeline = (m) => ((m && m.timeline && m.timeline.arr) || []).map(idOf);
  const gone = (m) => {
    const t = timeline(m);
    return t.some((x) => /REMOVED_/.test(x)) || (t.some((x) => /CREATED_/.test(x)) && !t.some((x) => ADDED.test(x)));
  };
  const tableOf = (v) => [...v.args].reverse().find((a) => a && (a.map || a.arr));
  const coordOf = (m) => {
    const many = m && m.coords && m.coords.arr;
    const c = (m && m.coord && m.coord.arr) || (many && many[0] && many[0].arr);
    return c && typeof c[0] === "number" && typeof c[1] === "number" ? [c[0], c[1], many ? many.length : 1] : null;
  };
  const sideOf = (m) => {
    const r = idOf(m && m.races);
    return /^ALLIANCE/.test(r) ? "a" : /^HORDE/.test(r) ? "h" : "";
  };
  // A table's own fields over the context it sits in.
  const fields = (m, c) => {
    if (!m) return c;
    const out = { ...c, added: c.added || timeline(m).some((x) => ADDED.test(x)) };
    const cls = ((m.classes && m.classes.arr) || []).map(idOf).filter(Boolean);
    if (cls.length) out.classes = cls;
    if (sideOf(m)) out.side = sideOf(m);
    if (typeof m.lvl === "number") out.lvl = m.lvl;
    if (coordOf(m)) out.coord = coordOf(m);
    return out;
  };
  const clean = (s) => s.replace(/\s*<.*$/, "").replace(/\s*\(\d+\/\d+\)\s*$/, "").replace(/\s*(\[(A|H|Alliance|Horde)\]|\((A|H|Alliance|Horde)\))\s*$/, "").trim();
  for (const { p: file, folder } of files) {
    const text = read(file);
    for (const m of text.matchAll(/\b(n|q|o|i|instanceroot)\((\d+)\s*\)?\s*,?[ \t]*\{?[ \t]*--[ \t]*([^\r\n]*)/g)) {
      if (!names.has(m[1] + ":" + m[2])) names.set(m[1] + ":" + m[2], clean(m[3]));
    }
    const base = path.basename(file, ".lua");
    const walk = (v, c) => {
      if (!v || typeof v !== "object") return;
      if (!v.fn) {
        const m = v.map;
        if (m && gone(m)) return;
        let cc = c;
        if (m && (m.allianceQuestData || m.hordeQuestData)) {
          const qa = m.allianceQuestData && m.allianceQuestData.fn === "q" ? m.allianceQuestData.args[0] : 0;
          const qh = m.hordeQuestData && m.hordeQuestData.fn === "q" ? m.hordeQuestData.args[0] : 0;
          cc = fields(m, { ...c, quest: qa || qh, questH: qa ? qh : 0, npc: 0, object: 0, vendor: false, rare: false, cost: !!m.cost });
          // A quest under only one faction's data belongs to that faction; a real pair is both (no side).
          if (qa && !qh) cc = { ...cc, side: "a" };
          else if (qh && !qa) cc = { ...cc, side: "h" };
          for (const [k, x] of Object.entries(m)) if (k !== "allianceQuestData" && k !== "hordeQuestData") walk(x, cc);
          for (const x of v.arr || []) walk(x, cc);
          return;
        }
        for (const x of v.arr || []) walk(x, c);
        if (m) for (const x of Object.values(m)) walk(x, c);
        return;
      }
      const t = tableOf(v);
      const m = t && t.map;
      if (gone(m)) return;
      const a0 = v.args[0];
      let c2 = c;
      if (v.fn === "instanceroot" && typeof a0 === "number") c2 = { ...c, inst: a0 };
      else if (v.fn === "cl") c2 = { ...c, classes: [idOf(a0)] };
      else if (v.fn === "n" && typeof a0 === "number") c2 = { ...c, npc: a0, quest: 0, questH: 0, object: 0 };
      else if (v.fn === "n" && idOf(a0)) {
        const h = idOf(a0);
        const known = { RARES: "rare", VENDORS: "vendor", ZONE_DROPS: "zoneDrop", QUESTS: "" };
        c2 = { ...c, head: c.head || h };
        if (h in known) c2 = { ...c2, rare: false, vendor: false, zoneDrop: false, ...(known[h] ? { [known[h]]: true } : {}) };
      } else if (v.fn === "q" && typeof a0 === "number") c2 = { ...c, quest: a0, questH: 0, npc: 0, object: 0, rare: false, vendor: false, zoneDrop: false, cost: !!(m && m.cost) };
      else if (v.fn === "o" && typeof a0 === "number") c2 = { ...c, object: a0, npc: 0, quest: 0, questH: 0 };
      c2 = fields(m, c2);
      if (v.fn === "i" && typeof a0 === "number") {
        items.push({
          id: a0, added: c2.added, own: timeline(m).some((x) => ADDED.test(x)), folder, file: base, inst: c2.inst || 0, head: c2.head || "", npc: c2.npc || (m && typeof m.cr === "number" ? m.cr : 0),
          rare: !!c2.rare && !c2.quest, vendor: !!c2.vendor && !c2.quest, zoneDrop: !!c2.zoneDrop && !c2.quest, quest: c2.quest || 0, questH: c2.questH || 0,
          object: c2.object || 0, bundle: c.bundle || 0, classes: c2.classes || [], side: c2.side || "", lvl: c2.lvl || 0,
          cost: !!(m && m.cost) || !!c2.cost, desc: m && typeof m.description === "string" ? m.description : "", coord: c2.coord || null,
          provider: providerOf(m), costItem: costItemOf(m),
        });
        c2 = { ...c2, bundle: a0 };
      }
      for (const x of v.args) walk(x, c2);
    };
    // Darkmoon Faire's file builds Lua code in strings (its reputation tiers), which luatext does not read: its rewards
    // are tickets' and on the Factions tab. Any other file the reader cannot parse is an error.
    let tree;
    try {
      tree = parse(text);
    } catch (e) {
      if (folder === "holidays" && base === "darkmoon faire") { skipped.push(base); continue; }
      throw new Error(`ATT ${folder}/${base}.lua: ${e.message}`);
    }
    walk({ arr: tree }, { added: false, inst: 0, head: "", npc: 0, rare: false, vendor: false, zoneDrop: false, quest: 0, questH: 0, object: 0, bundle: 0, classes: [], side: "", lvl: 0, cost: false, coord: null });
  }
  if (items.length < 1000) throw new Error("ATT's other folders: only " + items.length + " items read");
  return { items, names, skipped };
}

// Forever's drops ATT says come from creatures all over Azeroth ("expansion features"): "Waylaid Crates drop from
// creatures of level 10 and above all over Azeroth" (waylaid crates.lua) and "Sealed Journeyman's, Expert's and
// Artisan's Writs drop all over Azeroth" (craftsman's writs.lua). Those files also hold what the crates and writs
// turn into, so the drops are picked by their Forever name. items: loadItems' map. -> Set(item)
function readAttAllOver(dir, items) {
  const out = new Set();
  for (const [file, name] of [["waylaid crates.lua", /^Waylaid Crate(: |$)/], ["craftsman's writs.lua", /^Sealed (Journeyman|Expert|Artisan)'s Writ$/]]) {
    const text = read(dir, "expansion features", file);
    if (!/drop[^."]* all over Azeroth/.test(text)) throw new Error(`ATT ${file} no longer says these drop all over Azeroth`);
    const before = out.size;
    (function walk(n) {
      if (!n || typeof n !== "object") return;
      if (n.fn === "i" && typeof n.args[0] === "number" && name.test((items.get(n.args[0]) || {}).name || "")) out.add(n.args[0]);
      for (const x of n.args || []) walk(x);
      for (const x of n.arr || []) walk(x);
      if (n.map) for (const x of Object.values(n.map)) walk(x);
    })({ arr: parse(text) });
    if (out.size === before) throw new Error(`ATT ${file}: no item named like ${name}`);
  }
  return out;
}

const FOREVER_NEW = [2959, 2999, 2998, 3065, 2994, 2974, 2970, 3039, 3001]; // the 9 dungeons Forever added (ATT's instance root = map id)

// The dungeons and raids players saw each item drop in: ForeverDB's bosses and trash (src f), and Drop Tables' counts on the
// bosses and rares ForeverDB or (for the dungeons Forever added) ATT place in one: Map(item -> Set(map)).
function seenInstances(fdb, dt, att) {
  const out = new Map(), mapOf = new Map();
  const saw = (item, m) => { if (!out.has(item)) out.set(item, new Set()); out.get(item).add(m); };
  for (const [m, i] of fdb.insts) {
    for (const b of [...i.bosses, { rows: i.trash }]) {
      if (b.npc) mapOf.set(b.npc, m);
      for (const r of b.rows) if (r.src === "f") saw(r.item, m);
    }
  }
  for (const m of FOREVER_NEW) for (const n of ((a) => (a ? [...a.bosses.flatMap((b) => b.crs), ...a.rares.map((r) => r.npc)] : []))(att.get(m))) mapOf.set(n, m);
  for (const [npc, m] of mapOf) for (const item of (dt.mobs.get(npc) || { items: new Map() }).items.keys()) saw(item, m);
  return out;
}

// Every item ATT places in an instance (a boss, a rare or loose creature, the zone drops, the common boss drops): Set(item).
function attPlaced(att) {
  const out = new Set();
  for (const a of att.values()) {
    for (const x of [...a.bosses, ...a.rares, ...a.common]) for (const i of x.items) out.add(i.id);
    for (const i of a.zone) out.add(i.id);
  }
  return out;
}

// Owner's call (2026-12-09): a Forever item ATT places in no instance that players saw in this many instances or
// more is a world drop, not a boss drop (the Scroll of Imbue drops, Forever's Plans and Patterns).
const SEEN_WIDE = 3;

module.exports = { readForeverDB, readForeverSeen, readDropTables, readEgLoot, readEgObjects, joinRows, couldBeSure, MIN_KILLS, DT_KEEP, readHelper, levelsOf, readRaids, readEncounters, readAtt, readAttWorld, readAttAllOver, readAttZones, readAttGather, readAttForever, seenInstances, attPlaced, SEEN_WIDE, FOREVER_NEW };
