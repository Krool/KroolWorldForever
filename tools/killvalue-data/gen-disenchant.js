// Disenchant Value data generator (Krool World Forever, feature "disenchant").
//
// Reads the same cmangos classic-db dump as Kill Value (see classicdb.js) and bakes
// KroolWorldForever/Features/Disenchant/Data.lua:
//  * every disenchant_loot_template entry as { material, probability, min, max } rows, with the
//    cmangos LootMgr group rules resolved (rows sharing a groupid > 0 yield one item: explicit
//    chances are tried in turn, the leftover is split evenly among the zero-chance rows);
//  * bands: the table an item gets from its quality, class (weapon or armor) and item level,
//    taken as the most common DisenchantID at each item level. Forever's new items are not in
//    the 1.12 database, so the addon falls back to these;
//  * items: every 1.12 weapon and armor piece (green to purple) and every item with a
//    DisenchantID, with its entry (0 = cannot be disenchanted). Classic items stay exact even if
//    Forever reports other item levels;
//  * mats: material names, for when the client has not loaded the item yet.
//
// Forever kept the item ids but changed some items (quality, item level). Given Forever's
// ItemSparse export, a classic item whose quality or item level differs there is not pinned, so
// the addon goes by its Forever values through the bands. (The addon also drops a pin at runtime
// when the client reports another quality: that covers items Forever hides from client data.)
//
// Forever's data also says what cannot be disenchanted (0.28.2), and those items are listed with
// entry 0 ahead of any 1.12 table or band: the NO_DISENCHANT flag (ItemSparse Flags_0 0x8000;
// at build 71139, 858 of the 1195 classic gear items with no disenchant table carry it, and 6 of
// the 1907 with one), shirts and tabards (InventoryType 4, 19), and, given Forever's Item table,
// cosmetic armor (armor subclass 5) and classic gear Forever made into something else (two
// engineering trinkets are Miscellaneous now). Without these, 757 items the flag marks showed a
// value, 700 of them Forever's own (Theramore Signet, Seal of the Expedition).
//
// Usage:  node tools\killvalue-data\gen-disenchant.js [ItemSparse-<build>.csv [Item-<build>.csv]]
//   the CSVs: https://wago.tools/db2/ItemSparse/csv?build=<wowf build> and .../db2/Item/csv?...
//   (send a browser User-Agent). Reagent Uses' generator caches ItemSparse in
//   tools/reagents-data/cache/<build>/.
"use strict";
const fs = require("fs");
const path = require("path");
const { load, SOURCE_NAME } = require("./classicdb");

// Forever's item facts by id ({ q, l, f0, inv }), from a wago.tools ItemSparse CSV, or null.
const FOREVER_CSV = process.argv[2] || null;
const ITEM_CSV = process.argv[3] || null;
function parseCsv(text) {
  const out = [];
  let row = [], field = "", quoted = false;
  for (let i = 0; i < text.length; i++) {
    const c = text[i];
    if (quoted) {
      if (c === '"') {
        if (text[i + 1] === '"') { field += '"'; i++; } else quoted = false;
      } else field += c;
    } else if (c === '"') quoted = true;
    else if (c === ",") { row.push(field); field = ""; }
    else if (c === "\n") { row.push(field); out.push(row); row = []; field = ""; }
    else if (c !== "\r") field += c;
  }
  if (field || row.length) { row.push(field); out.push(row); }
  return out;
}
function loadForever(file) {
  const csv = parseCsv(fs.readFileSync(file, "utf8"));
  const h = csv[0];
  const iId = h.indexOf("ID"), iQ = h.indexOf("OverallQualityID"), iL = h.indexOf("ItemLevel");
  const iF = h.indexOf("Flags_0"), iInv = h.indexOf("InventoryType");
  if (iId < 0 || iQ < 0 || iL < 0 || iF < 0 || iInv < 0) throw new Error(file + ": not an ItemSparse export");
  const m = new Map();
  for (let r = 1; r < csv.length; r++) {
    if (csv[r].length < h.length) continue;
    m.set(+csv[r][iId], { q: +csv[r][iQ], l: +csv[r][iL], f0: +csv[r][iF] >>> 0, inv: +csv[r][iInv] });
  }
  return m;
}
const forever = FOREVER_CSV ? loadForever(FOREVER_CSV) : null;

// Forever's class and subclass by id ({ c, s }), from a wago.tools Item CSV, or null.
function loadClasses(file) {
  const csv = parseCsv(fs.readFileSync(file, "utf8"));
  const h = csv[0];
  const iId = h.indexOf("ID"), iC = h.indexOf("ClassID"), iS = h.indexOf("SubclassID");
  if (iId < 0 || iC < 0 || iS < 0) throw new Error(file + ": not an Item export");
  const m = new Map();
  for (let r = 1; r < csv.length; r++) {
    if (csv[r].length < h.length) continue;
    m.set(+csv[r][iId], { c: +csv[r][iC], s: +csv[r][iS] });
  }
  return m;
}
if (ITEM_CSV && !forever) throw new Error("the Item CSV goes with an ItemSparse CSV");
const classes = ITEM_CSV ? loadClasses(ITEM_CSV) : null;
// "cache/1.60.1.71139/ItemSparse.csv" names its build by its folder.
const csvName = (file) => (/^\d+\.\d+\.\d+\.\d+$/.test(path.basename(path.dirname(file))) ? path.basename(path.dirname(file)) + " " : "") + path.basename(file);

const OUT = path.join(__dirname, "..", "..", "KroolWorldForever", "Features", "Disenchant", "Data.lua");
const { columns, rows, loadLoot } = load();

const WEAPON = 2, ARMOR = 4;
const eligible = (q, cls) => (cls === WEAPON || cls === ARMOR) && q >= 2 && q <= 4;

// ---- tables ------------------------------------------------------------------
const deLoot = loadLoot("disenchant_loot_template");
const tables = new Map(); // entry -> [{item, p, min, max}]
const matIds = new Set();
for (const [entry, list] of deLoot) {
  const out = [];
  const groups = new Map();
  for (const row of list) {
    if (row.minOrRef < 0) throw new Error("reference in disenchant entry " + entry);
    if (row.group === 0) {
      if (row.chance > 0) out.push({ item: row.item, p: Math.min(row.chance, 100) / 100, min: row.minOrRef, max: row.max });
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
        if (p > 0) out.push({ item: row.item, p, min: row.minOrRef, max: row.max });
      } else equal.push(row);
    }
    if (equal.length && used < 1) {
      const p = (1 - used) / equal.length;
      for (const row of equal) out.push({ item: row.item, p, min: row.minOrRef, max: row.max });
    }
  }
  out.sort((a, b) => b.p - a.p || a.item - b.item);
  for (const r of out) matIds.add(r.item);
  tables.set(entry, out);
}
// Data fix: entry 50 (blue items of item level 69+) lists only the 0.5% Nexus Crystal and drops
// the Large Brilliant Shard the other 99.5% of the time, which entry 49 (and the classic
// disenchant tables) has. Use 49's rows.
if (tables.has(49) && tables.has(50) && tables.get(50).reduce((s, r) => s + r.p, 0) < 0.5) {
  tables.set(50, tables.get(49));
}

// ---- items and bands -----------------------------------------------------------
const it = columns("item_template");
const items = []; // {id, q, cls, il, de}
const names = new Map();
for (const r of rows("item_template")) {
  const id = +r[it.entry];
  if (matIds.has(id)) names.set(id, r[it.name]);
  const q = +r[it.quality], cls = +r[it.class], il = +r[it.itemlevel], de = +r[it.disenchantid];
  if (de && !tables.has(de)) throw new Error("item " + id + " points at missing disenchant entry " + de);
  if (eligible(q, cls) || de) items.push({ id, q, cls, il, de });
}

// Most common DisenchantID per (quality, class, item level), compressed into runs:
// bands[quality * 10 + class] = [[maxItemLevel, entry], ...]; the last run covers everything above.
const counts = new Map(); // key -> Map(il -> Map(de -> n))
for (const x of items) {
  if (!x.de || !eligible(x.q, x.cls)) continue;
  const key = x.q * 10 + x.cls;
  if (!counts.has(key)) counts.set(key, new Map());
  const byIl = counts.get(key);
  if (!byIl.has(x.il)) byIl.set(x.il, new Map());
  const m = byIl.get(x.il);
  m.set(x.de, (m.get(x.de) || 0) + 1);
}
const bands = new Map();
for (const [key, byIl] of counts) {
  const runs = [];
  for (const il of [...byIl.keys()].sort((a, b) => a - b)) {
    const best = [...byIl.get(il)].sort((a, b) => b[1] - a[1] || a[0] - b[0])[0][0];
    const last = runs[runs.length - 1];
    if (last && last[1] === best) last[0] = il;
    else runs.push([il, best]);
  }
  bands.set(key, runs);
}
function bandFor(q, cls, il) {
  const runs = bands.get(q * 10 + cls);
  if (!runs) return 0;
  for (const [max, de] of runs) if (il <= max) return de;
  return runs[runs.length - 1][1];
}

let exact = 0;
for (const x of items) {
  if ((eligible(x.q, x.cls) ? bandFor(x.q, x.cls, x.il) : 0) === x.de) exact++;
}
// Pins Forever changed: left to the bands (a 0 pin, cannot be disenchanted, stays).
let changed = 0;
const pinned = items.filter((x) => {
  const f = forever && forever.get(x.id);
  if (f && x.de && (f.q !== x.q || f.l !== x.il)) {
    changed++;
    return false;
  }
  return true;
});
// What Forever's data says cannot be disenchanted, among the items the addon would value: green
// to purple in Forever, and gear there (without the Item table: anything worn) or a classic pin.
const NO_DISENCHANT = 0x8000, SHIRT = 4, TABARD = 19, COSMETIC = 5;
const blocked = new Map(); // id -> why
if (forever) {
  const classic = new Map(items.map((x) => [x.id, x]));
  for (const [id, f] of forever) {
    if (f.q < 2 || f.q > 4) continue;
    const k = classes && classes.get(id);
    const gear = k ? k.c === WEAPON || k.c === ARMOR : f.inv !== 0;
    const pin = classic.get(id);
    if (!gear && !(pin && pin.de)) continue;
    const why = f.f0 & NO_DISENCHANT ? "flag"
      : f.inv === SHIRT || f.inv === TABARD ? "shirt or tabard"
      : k && k.c === ARMOR && k.s === COSMETIC ? "cosmetic"
      : k && !gear ? "not gear"
      : null;
    if (why) blocked.set(id, why);
  }
}
const blockedBy = {};
for (const why of blocked.values()) blockedBy[why] = (blockedBy[why] || 0) + 1;
const blockedText = Object.entries(blockedBy).map(([w, n]) => n + " " + w).join(", ");

const entryOf = new Map(pinned.map((x) => [x.id, x.de]));
for (const id of blocked.keys()) entryOf.set(id, 0);
const listed = [...entryOf].sort((a, b) => a[0] - b[0]);

// ---- write ---------------------------------------------------------------------
function fmt(n) {
  return String(Math.round(n * 100000) / 100000);
}
const tableLines = [...tables].sort((a, b) => a[0] - b[0]).map(([e, list]) =>
  "[" + e + "]={" + list.map((r) => "{" + r.item + "," + fmt(r.p) + "," + r.min + "," + r.max + "}").join(",") + "},");
const bandLines = [...bands].sort((a, b) => a[0] - b[0]).map(([k, runs]) =>
  "[" + k + "]={" + runs.map((r) => "{" + r[0] + "," + r[1] + "}").join(",") + "},");
const itemLines = [];
for (let i = 0; i < listed.length; i += 12) {
  itemLines.push(listed.slice(i, i + 12).map(([id, de]) => "[" + id + "]=" + de + ",").join(""));
}
const matLines = [...names].sort((a, b) => a[0] - b[0]).map(([id, n]) => "[" + id + "]=" + luaString(n) + ",");

// A Lua string literal for text from the dump: every byte outside plain printable ASCII, and the
// quote and the backslash, go out as a decimal escape, so a name can never end the string.
function luaString(s) {
  let out = '"';
  for (const b of Buffer.from(String(s), "utf8")) {
    out += b >= 32 && b < 127 && b !== 34 && b !== 92 ? String.fromCharCode(b) : "\\" + String(b).padStart(3, "0");
  }
  return out + '"';
}

const header = [
  "-- Disenchant Value data: GENERATED by tools/killvalue-data/gen-disenchant.js - do not edit by hand.",
  "-- Source: " + SOURCE_NAME + ".",
  "-- WoW Forever may have changed disenchanting; this is the 1.12 baseline.",
  "-- Data.tables[entry] = { {material, probability, min, max}, ... }   (count is uniform in min..max)",
  "-- Data.bands[quality * 10 + class] = { {maxItemLevel, entry}, ... }  class 2 weapon, 4 armor;",
  "--                                   the last band covers every higher item level",
  "-- Data.items[item] = the 1.12 item's entry (0 = cannot be disenchanted); items not listed use the bands",
  "-- Data.mats[item] = material name",
  "-- Generated " + new Date().toISOString().slice(0, 10) + ": " + tables.size + " tables, " + bands.size + " band sets, " +
    listed.length + " items (" + exact + " of all " + items.length + " follow their band), " + names.size + " materials.",
  forever
    ? "-- Forever: " + csvName(FOREVER_CSV) + " (" + forever.size + " items); " + changed +
      " classic items whose quality or item level Forever changed are left to the bands."
    : "-- No Forever ItemSparse given: every classic item keeps its 1.12 table.",
  forever
    ? "-- Cannot be disenchanted on Forever, listed with 0: " + blocked.size + " items (" + blockedText + ")" +
      (classes ? ", classes from " + csvName(ITEM_CSV) + "." : "; no Item table, so gear is anything worn.")
    : "-- No Forever data: nothing is marked from Forever's flags.",
  "",
  "local _, root = ...",
  "local ns = root.Feature(\"disenchant\")",
  "",
];
const out = header.join("\n") +
  "local tables = {\n" + tableLines.join("\n") + "\n}\n" +
  "local bands = {\n" + bandLines.join("\n") + "\n}\n" +
  "local items = {\n" + itemLines.join("\n") + "\n}\n" +
  "local mats = {\n" + matLines.join("\n") + "\n}\n" +
  "ns.Data = { tables = tables, bands = bands, items = items, mats = mats, source = \"" + SOURCE_NAME + "\" }\n";
fs.mkdirSync(path.dirname(OUT), { recursive: true });
fs.writeFileSync(OUT, out);
console.log("wrote " + OUT + ": " + tables.size + " tables, " + bands.size + " band sets, " + listed.length + " items (" +
  changed + " left to the bands for Forever, " + blocked.size + " cannot be disenchanted there: " + (blockedText || "none") + "), " +
  exact + " follow their band, " + names.size + " materials, " +
  (out.length / 1024).toFixed(1) + " KB");
for (const [k, runs] of [...bands].sort((a, b) => a[0] - b[0])) console.log("  band " + k + ": " + runs.map((r) => r[0] + ":" + r[1]).join(" "));
