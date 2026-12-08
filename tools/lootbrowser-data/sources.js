// Readers for the three outside sources Loot Browser's generator joins to cmangos classic-db. All of
// them only PARSE text (nothing is executed or loaded as code) and throw on a shape they do not know.
//
// - ForeverDB.net (GPL-3.0 with an attribution term): ForeverDB/Data/Loot.lua and ForeverDB_Helper/Data/Dungeons.lua,
//   what ForeverDB players' addons recorded in WoW Forever. Credit: "Data from ForeverDB.net (https://foreverdb.net)".
// - Efficient Games' EG Link output (CC BY 4.0): data/wowf/<build>/encounters.json.
// - AllTheThings' Forever database (MIT): .contrib/.db/forever/dungeons & raids/*.lua.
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

// ForeverDB_Helper's Dungeons.lua: [map]={n=..., bosses={{n=..., enc=<encounter id>, ...}, ...}} -> Map(map -> { name, enc: Map(encId -> boss name) }).
function readHelper(dir) {
  const text = read(dir, "ForeverDB_Helper", "Data", "Dungeons.lua");
  const out = new Map();
  for (const m of text.matchAll(/^\[(\d+)\]=\{n="((?:[^"\\]|\\.)*)",kind="(\w+)"(.*)$/gm)) {
    const enc = new Map();
    const b = m[4].match(/bosses=\{(.*?)\}\},/) || m[4].match(/bosses=\{(.*)/);
    for (const e of (b ? b[1] : "").matchAll(/\{n="((?:[^"\\]|\\.)*)",enc=(\d+)/g)) enc.set(+e[2], unq(e[1]));
    out.set(+m[1], { name: unq(m[2]), kind: m[3], enc });
  }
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

// One ATT instance file -> { id, comment name, levels from "Blizzard lists it for levels a-b", lvl, bosses, rares, zone items, all encounters }.
//   bosses: [{ enc, name (ATT's comment), npc (creatureID or the first of crs), crs, items }] in file order.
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
    bosses: [], rares: [], zone: [],
  };
  const crsOf = (m) => ((m && m.crs && m.crs.arr) || []).filter((x) => typeof x === "number");
  const walk = (v, inRares, inZone) => {
    if (!v || typeof v !== "object") return;
    if (v.arr) { for (const x of v.arr) walk(x, inRares, inZone); return; }
    if (!v.fn) return;
    const t = [...v.args].reverse().find((a) => a && a.map); // the children table is the last argument
    const m = t && t.map;
    if (v.fn === "e" && m) {
      const crs = crsOf(m);
      const npc = typeof m.creatureID === "number" ? m.creatureID : crs[0] || 0;
      inst.bosses.push({ enc: v.args[0], name: names.get("e:" + v.args[0]) || "", npc, crs: npc ? [npc, ...crs.filter((c) => c !== npc)] : crs, items: itemsOf(m.groups) });
      return;
    }
    if (v.fn === "n" && m) {
      const kind = idOf(v.args[0]);
      if (kind === "RARES") { walk(m.groups || { arr: t.arr }, true, false); return; }
      if (kind === "ZONE_DROPS") {
        inst.zone.push(...itemsOf({ arr: t.arr }));
        return;
      }
      if (typeof v.args[0] === "number") {
        // A creature: ATT lists an instance's rares (and, inside a wing header, summoned bosses) so.
        if (inRares) inst.rares.push({ npc: v.args[0], name: names.get("n:" + v.args[0]) || "", items: itemsOf({ arr: t.arr }) });
        else inst.rares.push({ npc: v.args[0], name: names.get("n:" + v.args[0]) || "", items: itemsOf({ arr: t.arr }), loose: true });
        return;
      }
    }
    if (m && (m.groups || t.arr.length)) walk(m.groups || { arr: t.arr }, inRares, inZone);
    else if (t && t.arr.length) walk({ arr: t.arr }, inRares, inZone);
  };
  walk(root.args[1] && root.args[1].map && root.args[1].map.groups, false, false);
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

module.exports = { readForeverDB, readHelper, readEncounters, readAtt };
