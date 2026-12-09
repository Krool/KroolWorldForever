// Builds KroolWorldForever/Features/LootBrowser/TabUpgrades.lua: the candidate gear for Loot Browser's
// Upgrades tab, with each piece's required level, slot, kind, class limit and where it comes from.
//
//   node tools/lootbrowser-data/gen-upgrades.js <build>
//
// Sources (credited in the file this writes and in README.md's License section):
// - ForeverDB.net (GPL-3.0 with an attribution term): ForeverDB/Data/GearSources.lua (its gear finder's item
//   table: a line per item with where it comes from; read its header comment) and Data/Gear.lua's `ns.prof`
//   (which armor and weapon kinds each class may use, from which level in Forever).
// - Forever's own Item and ItemSparse tables (wago.tools CSVs in killvalue-data's cache): names, quality,
//   required level, equip slot, kind and class limit. Items the client lacks come from AllTheThings' item
//   export (MIT: class, subclass, slot, level), then from cmangos classic-db's item_template (GPL-3.0).
// - Loot Browser's own Data.lua (this build's boss and rare drops) adds a drop source GearSources lacks.
//
// Nothing is downloaded: everything is read from the local caches (tools/lootbrowser-data/cache and
// killvalue-data's). The downloads are untrusted text, read as text and never run. The generator throws on a
// shape it does not understand and prints its counts.
"use strict";
const fs = require("fs");
const path = require("path");
const { load } = require("../killvalue-data/classicdb");
const C = require("./common");

const build = process.argv[2];
C.checkBuild(build, "gen-upgrades.js");
const { REPO, SRC, FEATURE } = C.paths(build);
const OUT = path.join(FEATURE, "TabUpgrades.lua");
const FDB = path.join(SRC, "foreverdb", "ForeverDB", "Data");

// ---------------------------------------------------------------- ForeverDB's gear table
const gsText = fs.readFileSync(path.join(FDB, "GearSources.lua"), "utf8");
const credit = gsText.split(/\r?\n/)[0];
if (!credit.startsWith("-- Data: ForeverDB.net (https://foreverdb.net)")) throw new Error("GearSources.lua's first line is not ForeverDB's credit line any more");
const fdbBuild = (credit.match(/build (\d+\.\d+\.\d+\.\d+)/) || [])[1];
if (fdbBuild !== build) console.warn(`note: ForeverDB's GearSources.lua is for build ${fdbBuild}, not ${build}`);

const unq = (s) => s.replace(/\\(.)/g, "$1");
// ns.gfInst / ns.gfVendor: [key]="a^b^c" one per line segment of their single line.
function tableOf(name) {
  const m = gsText.match(new RegExp("^ns\\." + name + " = \\{(.*)\\}\\s*$", "m"));
  if (!m) throw new Error("GearSources.lua has no ns." + name);
  const out = new Map();
  for (const e of m[1].matchAll(/\[(\d+)\]="((?:[^"\\]|\\.)*)"/g)) out.set(+e[1], unq(e[2]).split("^"));
  if (out.size === 0) throw new Error("ns." + name + " is empty or not understood");
  return out;
}
const inst = tableOf("gfInst"); // id -> [name, kind, uiMap, x, y, zone, label, bosses]
const vendor = tableOf("gfVendor"); // npc -> [name, uiMap, x, y]

const a0 = gsText.indexOf("ns.gfItemText = [==[");
if (a0 < 0) throw new Error("GearSources.lua has no ns.gfItemText");
const a1 = gsText.indexOf("]==]", a0);
if (a1 < 0) throw new Error("GearSources.lua's gfItemText is not closed");
const gfLines = gsText.slice(a0 + "ns.gfItemText = [==[".length, a1).split("\n").filter((l) => l.trim());
const STAND = { 4: "Friendly", 5: "Honored", 6: "Revered", 7: "Exalted" }; // ForeverDB's scale: 0 Hated .. 7 Exalted (GearFinder.lua)
const repStandings = new Map();
const gear = new Map(); // id -> { side, srcs: [ { kind, side, text, map, pct } ], quest: bool }
for (const l of gfLines) {
  const f = l.split("|");
  if (f.length !== 8) throw new Error("gear line not understood: " + l.slice(0, 100));
  const id = parseInt(f[0], 36);
  if (!(id > 0)) throw new Error("gear id not understood: " + l.slice(0, 100));
  const side = f[4] === "a" || f[4] === "h" ? f[4] : "";
  if (f[4] && !side) throw new Error("gear side not understood: " + l.slice(0, 100));
  const srcs = [];
  for (const raw of f[7].split("~")) {
    if (!raw) continue;
    const p = raw.split("^");
    const s = Source(p, side);
    if (s) srcs.push(s);
  }
  gear.set(id, { side, srcs });
}
// One source segment -> { kind, side, text, map, pct } or null. Segments are "kind^fields...^label".
function Source(p, itemSide) {
  const k = p[0];
  const sd = (v) => (v === "a" || v === "h" ? v : itemSide);
  const num = (v) => (v === undefined || v === "" || isNaN(+v) ? 0 : +v);
  switch (k) {
    case "q": {
      if (p.length !== 6 && p.length !== 10) throw new Error("quest source shape: " + p.join("^"));
      const t = /^Quest \d+$/.test(p[2]) ? "A quest" : p[2];
      return { kind: "q", side: sd(p[4]), text: t, map: p.length === 10 ? num(p[6]) : 0, pct: 0 };
    }
    case "V": {
      if (p.length !== 5) throw new Error("vendor source shape: " + p.join("^"));
      const v = vendor.get(+p[1]);
      if (!v) return { kind: "V", side: sd(p[3]), text: "A vendor", map: 0, pct: 0 };
      return { kind: "V", side: sd(p[3]), text: v[0], map: num(v[1]), pct: 0 };
    }
    case "d": {
      if (p.length !== 6) throw new Error("dungeon source shape: " + p.join("^"));
      const i = inst.get(+p[1]);
      return { kind: "d", side: itemSide, text: (p[2] ? p[2] + ", " : "") + (i ? i[0] : "a dungeon"), map: 0, pct: num(p[3]), raid: p[4] === "1" };
    }
    case "m":
    case "R": {
      if (p.length !== 5) throw new Error("creature source shape: " + p.join("^"));
      return { kind: k, side: itemSide, text: p[2], map: 0, pct: num(p[3]) };
    }
    case "w":
      if (p.length !== 4) throw new Error("world source shape: " + p.join("^"));
      return { kind: "w", side: itemSide, text: "", map: 0, pct: 0 };
    case "x":
      if (p.length !== 4) throw new Error("container source shape: " + p.join("^"));
      return { kind: "x", side: itemSide, text: p[2], map: 0, pct: 0 };
    case "o":
      if (p.length !== 4) throw new Error("object source shape: " + p.join("^"));
      return { kind: "o", side: itemSide, text: p[1], map: 0, pct: num(p[2]) };
    case "c":
      if (p.length !== 5) throw new Error("craft source shape: " + p.join("^"));
      return { kind: "c", side: itemSide, text: `${p[1]} ${p[2]}`, map: 0, pct: 0 };
    case "p":
      if (p.length !== 4) throw new Error("pvp source shape: " + p.join("^"));
      return { kind: "p", side: sd(p[2]), text: "Rank " + p[1], map: 0, pct: 0 };
    case "r":
      if (p.length !== 5) throw new Error("reputation source shape: " + p.join("^"));
      repStandings.set(+p[2], (repStandings.get(+p[2]) || 0) + 1);
      if (!STAND[+p[2]]) throw new Error("reputation standing not understood: " + p.join("^"));
      return { kind: "r", side: itemSide, text: `${p[3]}, ${STAND[+p[2]]}`, map: 0, pct: 0 };
    default:
      throw new Error("source kind not understood: " + p.join("^"));
  }
}

// ---------------------------------------------------------------- who wears what (ForeverDB's ns.prof)
const gearLua = fs.readFileSync(path.join(FDB, "Gear.lua"), "utf8");
const profLine = gearLua.split(/\r?\n/).find((l) => l.startsWith("ns.prof = {"));
if (!profLine) throw new Error("Gear.lua has no ns.prof");
const prof = {};
for (const m of profLine.matchAll(/(\w+)=\{armor=\{([^}]*)\},weapon=\{([^}]*)\},dw=(\w+)\}/g)) {
  const kinds = (s) => [...s.matchAll(/\[(\d+)\]=(\d+)/g)].map((e) => `${e[1]}:${e[2]}`).sort((a, b) => parseInt(a) - parseInt(b));
  prof[m[1]] = { a: kinds(m[2]).join(","), w: kinds(m[3]).join(","), dw: m[4] === "nil" ? 0 : +m[4] };
}
const CLASSES = ["WARRIOR", "PALADIN", "HUNTER", "ROGUE", "PRIEST", "SHAMAN", "MAGE", "WARLOCK", "DRUID"];
for (const c of CLASSES) if (!prof[c] || !prof[c].a || !prof[c].w) throw new Error("ns.prof lacks " + c);
if (Object.keys(prof).length !== CLASSES.length) throw new Error("ns.prof has classes this generator does not know: " + Object.keys(prof));

// ---------------------------------------------------------------- Forever's items
const items = C.loadItems(build); // Item and ItemSparse; no fetch: the CSVs are cached
const { columns, rows } = load();
C.fillFromClassic(items, columns, rows);
const sh = items.sparseHead;
const jLv = C.col(sh, "RequiredLevel"), jInv = C.col(sh, "InventoryType"), jAC = C.col(sh, "AllowableClass");

// ATT's item export (names, class, subclass, slot, level): text only.
const att = new Map();
{
  const f = path.join(SRC, "att", ".config", "exports", "ItemDB.lua");
  if (!fs.existsSync(f)) throw new Error("no " + f);
  for (const l of fs.readFileSync(f, "utf8").split(/\r?\n/)) {
    const m = l.match(/^\[(\d+)\]=\{(.*)\},?\s*$/);
    if (!m) continue;
    const body = m[2].replace(/\bname="(?:[^"\\]|\\.)*"/, "");
    const g = (k) => {
      const e = body.match(new RegExp("\\b" + k + "=(\\d+)"));
      return e ? +e[1] : undefined;
    };
    att.set(+m[1], { cls: g("class"), sub: g("subclass"), inv: g("inventoryType"), lv: g("lvl") || 0, q: g("q") });
  }
}
// classic-db item_template: class, subclass, slot, required level and class limit.
const classic = new Map();
{
  const c = columns("item_template");
  for (const k of ["class", "subclass", "inventorytype", "requiredlevel", "allowableclass"]) if (c[k] === undefined) throw new Error("item_template lacks " + k);
  for (const r of rows("item_template")) classic.set(+r[c.entry], { cls: +r[c.class], sub: +r[c.subclass], inv: +r[c.inventorytype], lv: +r[c.requiredlevel], ac: +r[c.allowableclass] });
}

// ---------------------------------------------------------------- Loot Browser's own drops (Data.lua)
const dataText = fs.readFileSync(path.join(FEATURE, "Data.lua"), "utf8");
if ((dataText.match(/build = "([\d.]+)"/) || [])[1] !== build) throw new Error(`Data.lua is not for ${build}: regenerate it first (gen-data.js)`);
const drops = new Map(); // item -> [ { boss, inst, pct, side, raid } ]
{
  let cur = null;
  for (const l of dataText.split(/\r?\n/)) {
    let m = l.match(/^\t\t\{ map = (\d+), name = "((?:[^"\\]|\\.)*)"(.*?), list = \{\s*$/);
    if (m) {
      cur = { name: unq(m[2]), raid: /raid = true/.test(m[3]) };
      continue;
    }
    m = l.match(/^\t\t\t\{ id = [^,]+, name = "((?:[^"\\]|\\.)*)", kind = "(\w+)".*?loot = "([^"]*)"/);
    if (!m || !cur || (m[2] !== "boss" && m[2] !== "rare")) continue;
    for (const part of m[3].split(",")) {
      const e = part.match(/^(\d+):([\d.]+):(\w*)(?::\d+)?$/);
      if (!e) continue;
      const fl = e[3];
      if (fl.includes("w") && m[2] !== "boss") continue;
      const arr = drops.get(+e[1]) || [];
      arr.push({ boss: unq(m[1]), inst: cur.name, pct: +e[2], side: fl.includes("a") ? "a" : fl.includes("h") ? "h" : "", raid: cur.raid });
      drops.set(+e[1], arr);
    }
  }
  if (drops.size < 500) throw new Error("Data.lua's drops not understood: only " + drops.size + " items");
}

// ---------------------------------------------------------------- one record per candidate
const INV = new Set([1, 2, 3, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 20, 21, 22, 23, 25, 26, 28]);
const ALL_MASK = 1503; // the nine classes' bits (warrior 1 ... druid 1024): a limit that lists all of them is no limit
const stats = { candidates: 0, noLevel: 0, notGear: 0, poor: 0, fromSparse: 0, fromATT: 0, fromClassic: 0, addedDrops: 0, addedItems: 0, noSource: 0 };
const ORDER = "qVcdmRxorpw";
const record = new Map();

const ids = new Set([...gear.keys()]);
for (const id of drops.keys()) ids.add(id);
for (const id of [...ids].sort((a, b) => a - b)) {
  stats.candidates++;
  const it = items.get(id);
  if (!it || !it.name || it.quality < 2) {
    stats.poor++;
    continue;
  }
  let inv, lv, cls = it.cls, sub = it.sub, ac = 0, from;
  if (it.sparse) {
    inv = +it.sparse[jInv];
    lv = +it.sparse[jLv];
    ac = +it.sparse[jAC];
    from = "fromSparse";
  } else if (att.has(id) && att.get(id).inv !== undefined) {
    const a = att.get(id);
    inv = a.inv;
    lv = a.lv;
    from = "fromATT";
    if (a.cls !== undefined) cls = a.cls;
    if (a.sub !== undefined) sub = a.sub;
    if (classic.has(id)) ac = classic.get(id).ac;
  } else if (classic.has(id)) {
    const c = classic.get(id);
    inv = c.inv;
    lv = c.lv;
    ac = c.ac;
    cls = c.cls;
    sub = c.sub;
    from = "fromClassic";
  } else {
    stats.noLevel++;
    continue;
  }
  if (!INV.has(inv) || (cls !== 2 && cls !== 4)) {
    stats.notGear++;
    continue;
  }
  stats[from]++;
  const g = gear.get(id) || { side: "", srcs: [] };
  const srcs = g.srcs.slice();
  for (const d of drops.get(id) || []) {
    const text = d.boss + ", " + d.inst;
    if (!srcs.some((s) => s.kind === "d" && s.text === text)) {
      srcs.push({ kind: "d", side: d.side || g.side, text, map: 0, pct: d.pct, raid: d.raid });
      stats.addedDrops++;
      if (!gear.has(id)) stats.addedItems++;
    }
  }
  // Order by kind (a quest or vendor first: cheapest to get), then the data's own order; at most 4.
  const sorted = srcs
    .map((s, i) => ({ s, i }))
    .sort((a, b) => ORDER.indexOf(a.s.kind) - ORDER.indexOf(b.s.kind) || a.i - b.i)
    .map((e) => e.s);
  const seen = new Set(), keep = [];
  for (const s of sorted) {
    const key = s.kind + s.side + s.text;
    if (seen.has(key)) continue;
    seen.add(key);
    keep.push(s);
    if (keep.length === 4) break;
  }
  if (keep.length === 0) stats.noSource++;
  const clean = (t) => String(t).replace(/[~^;|"\n\\]/g, " ").replace(/\s+/g, " ").trim();
  const src = keep.map((s) => (s.side || "-") + s.kind + clean(s.text) + (s.map || s.pct ? "^" + (s.map || "") + (s.pct ? "^" + +s.pct.toFixed(1) : "") : "")).join("~");
  const mask = ac > 0 && (ac & ALL_MASK) !== ALL_MASK ? ac : 0;
  record.set(id, { q: it.quality, name: it.name, info: `${lv};${inv};${cls * 100 + sub};${mask};${src}` });
}
const by = (f) => [...record.values()].filter(f).length;

// ---------------------------------------------------------------- write
const dataHead = fs
  .readFileSync(path.join(FEATURE, "Data.lua"), "utf8")
  .split(/\r?\n/)
  .slice(0, 40);
const mit = dataHead.findIndex((l) => l.startsWith("-- The dungeons Forever added"));
const out = [];
out.push(`-- Loot Browser's Upgrades data: GENERATED by tools/lootbrowser-data/gen-upgrades.js ${build} - do not edit by hand.`);
out.push(credit);
out.push("-- Gear, where it comes from and which classes wear what: ForeverDB.net's gear finder (GearSources.lua) and its class table (Gear.lua), GPL-3.0 with an attribution term (NOTICE.txt).");
out.push("-- Names, quality, required level, slot, kind and class limit: Forever's ItemSparse and Item tables (wago.tools); items the client lacks: AllTheThings (MIT, below) and cmangos classic-db (GPL-3.0).");
out.push("-- Bosses and rares added as drop sources: Loot Browser's own Data.lua.");
if (mit >= 0) {
  out.push("-- AllTheThings' item export (MIT License):");
  for (let i = mit + 1; i < dataHead.length && !dataHead[i].startsWith("-- Instances:"); i++) out.push(dataHead[i]);
}
out.push("--");
out.push("-- ns.TabData.upgrades = {");
out.push("--   build, col, colTip, search, note, credits: as the catalog tabs (Catalog.lua), no groups (Upgrades.lua fills the panes).");
out.push("--   items[id] = quality digit .. name (ns.Item reads it).");
out.push("--   info[id] = \"level;slot;kind;mask;sources\": level the item needs, its InventoryType, class * 100 + subclass of the item,");
out.push("--     the AllowableClass bitmask when it limits the item (else 0), then up to 4 sources joined by \"~\".");
out.push("--     A source is <side><kind><text>[^<uiMap>[^<chance %>]]: side a, h or - (both); kind q quest, V vendor, c crafted, d dungeon or raid");
out.push("--     boss (\"Boss, Instance\"), m creature drop, R rare, x container, o object, r reputation, p PvP rank, w world drop.");
out.push("--   prof[CLASS] = { a = \"armor subclass:level,...\", w = \"weapon subclass:level,...\", dw = level it can dual wield (0 never) }.");
out.push("-- }");
out.push("");
out.push("local _, root = ...");
out.push("local ns = root.Feature(\"lootbrowser\")");
out.push("");
out.push("ns.TabData = ns.TabData or {}");
out.push("");
const L = [];
L.push(`ns.TabData.upgrades = { build = ${C.luaString(build)},`);
L.push(`\tcol = "Gain",`);
L.push(`\tcolTip = "How much better this is than what you wear in the slot, for the stats you picked.",`);
L.push(`\tsearch = "Search this slot's items",`);
L.push(`\tnote = "Gear that fits your class, scored on the stats you pick.",`);
L.push(`\tcredits = { "Gear lists and class rules: ForeverDB.net (https://foreverdb.net), GPL-3.0 with an attribution term.", "Item data: Forever's own tables; AllTheThings (MIT) and cmangos classic-db (GPL-3.0) fill what the client lacks.", "A gain is a guess from the stats you pick: check an item's tooltip." },`);
L.push("\tprof = {");
for (const c of CLASSES) L.push(`\t\t${c} = { a = ${C.luaString(prof[c].a)}, w = ${C.luaString(prof[c].w)}, dw = ${prof[c].dw} },`);
L.push("\t},");
const ids2 = [...record.keys()].sort((a, b) => a - b);
L.push("\titems = {");
for (const id of ids2) L.push(`\t\t[${id}] = ${C.luaString(record.get(id).q + record.get(id).name)},`);
L.push("\t},");
L.push("\tinfo = {");
for (const id of ids2) L.push(`\t\t[${id}] = ${C.luaString(record.get(id).info)},`);
L.push("\t},");
L.push("}");
const text = out.join("\n") + "\n" + L.join("\n") + "\n";
if (!/^ns\.TabData\.upgrades = \{ build = "/m.test(text)) throw new Error("the data line is not in the form run.js checks");
fs.writeFileSync(OUT, text);
console.log(`wrote ${OUT}: ${record.size} items, ${(Buffer.byteLength(text) / 1024).toFixed(0)} KB`);
console.log(stats);
console.log({ equippableByQuality: [2, 3, 4].map((q) => by((r) => r.q === q)), byLevel: [1, 20, 40, 60].map((n, i, a) => by((r) => +r.info.split(";")[0] >= n && +r.info.split(";")[0] < (a[i + 1] || 999))), classLimited: by((r) => r.info.split(";")[3] !== "0"), reputationStandings: Object.fromEntries(repStandings) });
