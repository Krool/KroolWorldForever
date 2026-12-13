// Readers for the three outside sources Loot Browser's generator joins to cmangos classic-db. All of
// them only PARSE text (nothing is executed or loaded as code) and throw on a shape they do not know.
//
// - ForeverDB.net (GPL-3.0 with an attribution term): ForeverDB/Data/Loot.lua, ForeverDB_Helper/Data/Dungeons.lua and
//   Raids.lua, what ForeverDB players' addons recorded in WoW Forever and what the Forever client says.
//   Credit: "Data from ForeverDB.net (https://foreverdb.net)".
// - Efficient Games' EG Link output (CC BY 4.0): data/wowf/<build>/encounters.json.
// - AllTheThings' Forever database (MIT): .contrib/.db/forever/dungeons & raids/*.lua, world drops/world drops.lua and
//   two expansion features files (waylaid crates.lua, craftsman's writs.lua).
// All three are downloaded by hand into tools/lootbrowser-data/cache/ (git-ignored); see docs/features/lootbrowser.md.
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

// Where ForeverDB saw each item drop in Forever (src f, bosses and trash): Map(item -> Set(map)).
function fdbSeenIn(fdb) {
  const out = new Map();
  for (const [m, i] of fdb.insts) {
    for (const b of [...i.bosses, { rows: i.trash }]) {
      for (const r of b.rows) {
        if (r.src !== "f") continue;
        if (!out.has(r.item)) out.set(r.item, new Set());
        out.get(r.item).add(m);
      }
    }
  }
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

// Owner's call (2026-12-09): a Forever item ATT places in no instance that ForeverDB saw in this many instances or
// more is a world drop, not a boss drop (the Scroll of Imbue drops, Forever's Plans and Patterns).
const SEEN_WIDE = 3;

module.exports = { readForeverDB, readHelper, levelsOf, readRaids, readEncounters, readAtt, readAttWorld, readAttAllOver, fdbSeenIn, attPlaced, SEEN_WIDE };
