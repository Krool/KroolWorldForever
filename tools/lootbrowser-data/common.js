// What Loot Browser's generators share: where things are, Forever's client tables (wago.tools CSVs in
// killvalue-data's cache), and the item names and quality every data file carries.
//
//   const C = require("./common");
//   const P = C.paths(build);               // { REPO, CACHE, SRC (lootbrowser-data/cache), FEATURE }
//   const t = C.csv(build, "ItemSparse");    // { head: [...], rows: [[...], ...] }; throws when not cached
//   const items = C.loadItems(build);        // Map id -> { name, quality, cls, sub, startQuest, sparse }
//   C.fillFromClassic(items, columns, rows); // names, quality and startquest for what the client lacks
//   C.luaString("x")                         // a Lua string literal
//
// A table missing from the cache throws unless the caller allows a fetch (gen-data.js does, from
// wago.tools, as it always has). Downloads in lootbrowser-data/cache are untrusted text: read, never run.
"use strict";
const fs = require("fs");
const path = require("path");
const { execFileSync } = require("child_process");

function paths(build) {
  const REPO = path.join(__dirname, "..", "..");
  return {
    REPO,
    CACHE: path.join(REPO, "tools", "killvalue-data", "cache", build),
    SRC: path.join(__dirname, "cache"),
    FEATURE: path.join(REPO, "KroolWorldForever", "Features", "LootBrowser"),
  };
}

function checkBuild(build, script) {
  if (!build || !/^\d+\.\d+\.\d+\.\d+$/.test(build)) {
    console.error(`usage: node tools/lootbrowser-data/${script} <build, e.g. 1.60.1.71309>`);
    process.exit(1);
  }
}

function csvFile(build, name, allowFetch) {
  const { CACHE } = paths(build);
  const file = path.join(CACHE, name + ".csv");
  if (!fs.existsSync(file) || fs.statSync(file).size < 100) {
    if (!allowFetch) throw new Error(`${name}.csv for ${build} is not in ${CACHE}: it needs a download (wago.tools), ask first`);
    fs.mkdirSync(CACHE, { recursive: true });
    const url = `https://wago.tools/db2/${name}/csv?build=${build}`;
    console.log("downloading " + url);
    execFileSync("curl", ["-sfL", "-o", file, url], { stdio: "inherit" });
  }
  return file;
}

// RFC 4180: quoted cells may hold commas, doubled quotes and newlines. file: read this file instead.
function csv(build, name, file, allowFetch) {
  const t = fs.readFileSync(file || csvFile(build, name, allowFetch), "utf8");
  const rows = [];
  let row = [], cell = "", q = false;
  for (let i = 0; i < t.length; i++) {
    const ch = t[i];
    if (q) {
      if (ch === '"' && t[i + 1] === '"') { cell += '"'; i++; }
      else if (ch === '"') q = false;
      else cell += ch;
    } else if (ch === '"') q = true;
    else if (ch === ",") { row.push(cell); cell = ""; }
    else if (ch === "\n") { row.push(cell.replace(/\r$/, "")); rows.push(row); row = []; cell = ""; }
    else cell += ch;
  }
  if (cell !== "" || row.length) { row.push(cell.replace(/\r$/, "")); rows.push(row); }
  if (q) throw new Error(name + ".csv ends inside a quoted cell");
  return { head: rows[0], rows: rows.slice(1).filter((r) => r.length > 1) };
}

// Item.csv lists every item the client has (32k); ItemSparse.csv only some of them (19k, the rest come
// from the server), so a missing name and quality fall back to ATT's copies here and to classic-db's
// item_template (fillFromClassic). sparse: the item's ItemSparse row (null when the table lacks it), for
// the columns a generator wants beyond these: C.col(items.sparseHead, "RequiredLevel").
function loadItems(build, allowFetch) {
  const { SRC } = paths(build);
  const items = new Map();
  const it = csv(build, "Item", null, allowFetch);
  const jId = it.head.indexOf("ID"), jC = it.head.indexOf("ClassID"), jS = it.head.indexOf("SubclassID");
  if (jId < 0 || jC < 0 || jS < 0) throw new Error("Item.csv lacks ID, ClassID or SubclassID");
  for (const r of it.rows) items.set(+r[jId], { name: "", quality: -1, cls: +r[jC], sub: +r[jS], sparse: null });
  const s = csv(build, "ItemSparse", null, allowFetch);
  const iId = s.head.indexOf("ID"), iName = s.head.indexOf("Display_lang"), iQ = s.head.indexOf("OverallQualityID");
  const iSq = s.head.indexOf("StartQuestID");
  if (iId < 0 || iName < 0 || iQ < 0 || iSq < 0) throw new Error("ItemSparse.csv lacks ID, Display_lang, OverallQualityID or StartQuestID");
  for (const r of s.rows) {
    const e = items.get(+r[iId]);
    if (e) Object.assign(e, { name: r[iName], quality: +r[iQ], startQuest: +r[iSq] || 0, sparse: r });
  }
  items.sparseHead = s.head;
  // The items Forever added are not in ItemSparse (the server sends them): AllTheThings' copy of the build's
  // ItemSearchName table (wago.tools' own export of it lacks them) has their names and quality.
  const isn = path.join(SRC, "att", ".config", ".wago", `ItemSearchName.${build}.csv`);
  if (fs.existsSync(isn)) {
    const n = csv(build, "ItemSearchName", isn);
    const nId = n.head.indexOf("ID"), nName = n.head.indexOf("Display_lang"), nQ = n.head.indexOf("OverallQualityID");
    if (nId < 0 || nName < 0 || nQ < 0) throw new Error("ItemSearchName.csv lacks ID, Display_lang or OverallQualityID");
    let filled = 0;
    for (const r of n.rows) {
      const e = items.get(+r[nId]);
      if (e && !e.name) { Object.assign(e, { name: r[nName], quality: +r[nQ] }); filled++; }
    }
    console.log(`${filled} items named from ATT's ItemSearchName`);
  } else console.warn(`no ${isn}: Forever's added items will have no names`);
  // Still nameless: ATT's own item export (names and quality of what the server sends), read as text.
  const idb = path.join(SRC, "att", ".config", "exports", "ItemDB.lua");
  if (fs.existsSync(idb)) {
    let filled = 0;
    for (const l of fs.readFileSync(idb, "utf8").split(/\r?\n/)) {
      const m = l.match(/^\[(\d+)\]=\{.*?\bname="((?:[^"\\]|\\.)*)".*?\bq=(\d)/);
      const e = m && items.get(+m[1]);
      if (e && !e.name) { Object.assign(e, { name: m[2].replace(/\\(.)/g, "$1"), quality: +m[3] }); filled++; }
    }
    console.log(`${filled} more items named from ATT's ItemDB`);
  }
  // Still nameless: the items ForeverDB lists as new in an update (NewData.lua's `added`, rows
  // { "item", id, "name", n, icon, "Epic Mount · item level 60 · ..." }), many of them encrypted in the client's
  // files until Blizzard ships the key (the Gray Warden Saber Mount, a Watchers reward, at 71427). Quality is the
  // description's first word. NewData.lua lists only the latest update's items, so an item new two updates ago
  // drops out while the client still hides it (the saber, gone from 0.92.6's): an older ForeverDB kept beside the
  // current one in cache/ as foreverdb-<version> is read after it, newest first.
  const older = fs.existsSync(SRC) ? fs.readdirSync(SRC).filter((d) => /^foreverdb-\d+(\.\d+)*$/.test(d)) : [];
  const ver = (d) => d.slice("foreverdb-".length).split(".").map(Number);
  older.sort((x, y) => { const a = ver(x), b = ver(y); for (let i = 0; i < Math.max(a.length, b.length); i++) if ((a[i] || 0) !== (b[i] || 0)) return (b[i] || 0) - (a[i] || 0); return 0; });
  const QUALITY = { Poor: 0, Common: 1, Uncommon: 2, Rare: 3, Epic: 4, Legendary: 5 };
  for (const dir of ["foreverdb", ...older]) {
    const nd = path.join(SRC, dir, "ForeverDB", "Data", "NewData.lua");
    if (!fs.existsSync(nd)) continue;
    let filled = 0;
    for (const m of fs.readFileSync(nd, "utf8").matchAll(/\{"item", (\d+), "((?:[^"\\]|\\.)*)", \d+, \d+, "((?:[^"\\]|\\.)*)"/g)) {
      const e = items.get(+m[1]);
      if (!e || e.name) continue;
      const q = QUALITY[luaUnescape(m[3]).split(" ")[0]];
      Object.assign(e, { name: luaUnescape(m[2]), quality: q === undefined ? 1 : q });
      filled++;
    }
    console.log(`${filled} more items named from ${dir === "foreverdb" ? "ForeverDB's" : dir + "'s"} new data`);
  }
  return items;
}

// A Lua string literal's body as text: decimal byte escapes (\194\183) and the usual letters, read as UTF-8.
function luaUnescape(s) {
  const bytes = [];
  const LETTERS = { n: 10, t: 9, r: 13, '"': 34, "'": 39, "\\": 92 };
  for (let i = 0; i < s.length; i++) {
    if (s[i] !== "\\") {
      for (const b of Buffer.from(s[i], "utf8")) bytes.push(b);
      continue;
    }
    const d = s.slice(i + 1).match(/^\d{1,3}/);
    if (d) {
      bytes.push(+d[0]);
      i += d[0].length;
    } else {
      const c = s[++i];
      bytes.push(LETTERS[c] !== undefined ? LETTERS[c] : c.charCodeAt(0));
    }
  }
  return Buffer.from(bytes).toString("utf8");
}

// classic-db's item_template for what is still missing: name, quality, and the quest an item starts.
function fillFromClassic(items, columns, rows) {
  const ii = columns("item_template");
  let filled = 0;
  for (const r of rows("item_template")) {
    const e = items.get(+r[ii.entry]);
    if (e && !e.name) {
      Object.assign(e, { name: r[ii.name], quality: +r[ii.quality] });
      filled++;
    }
    if (e && e.startQuest === undefined) e.startQuest = +r[ii.startquest] || 0; // the server sends it: Classic's
  }
  console.log(`Forever items: ${items.size} (${filled} named from classic-db)`);
}

// The index of a column by name in a CSV head; throws when the table lacks it.
function col(head, name) {
  const i = head.indexOf(name);
  if (i < 0) throw new Error("table lacks column " + name);
  return i;
}

// The Classic drops gen-data.js found nobody has seen in Forever (its GONE): Set(item), from Data.lua's header line.
function goneItems(build) {
  const text = fs.readFileSync(path.join(paths(build).FEATURE, "Data.lua"), "utf8");
  if ((text.match(/build = "([\d.]+)"/) || [])[1] !== build) throw new Error(`Data.lua is not for ${build}: run gen-data.js first`);
  const m = text.match(/^--   gone: (.*)$/m);
  if (!m) throw new Error("Data.lua's header has no gone line");
  return new Set(m[1].split(", ").map((s) => parseInt(s, 10)).filter((n) => n > 0));
}

const luaString = (s) => '"' + String(s).replace(/\\/g, "\\\\").replace(/"/g, '\\"').replace(/\n/g, "\\n") + '"';

// Content Forever has not opened. ForeverDB's raid list (2026-12-09): Forever's first raids are The
// Barrow Deeps, Hyjal Summit and Onyxia's Lair, opening that day; ATT's Forever data comments out the
// classic raids, the world bosses, the Scourge Invasion and the Ahn'Qiraj war effort. Every generator
// reads these: the Dungeons tab files a closed raid apart (Data.lua `closed = true`), a catalog marks a
// group or list `closed` and an item flag `x` when its only source is closed, and Upgrades leaves it
// out. Take a map or creature out of here when Forever opens it, then regenerate every tab.
const CLOSED_MAPS = new Map([
  [309, "Zul'Gurub"],
  [409, "Molten Core"],
  [469, "Blackwing Lair"],
  [509, "Ruins of Ahn'Qiraj"],
  [531, "Temple of Ahn'Qiraj"],
  [533, "Naxxramas"],
]);
const CLOSED_NPCS = new Map([
  [6109, "Azuregos"],
  [12397, "Lord Kazzak"],
  [14887, "Ysondre"],
  [14888, "Lethon"],
  [14889, "Emeriss"],
  [14890, "Taerar"],
]);
// Containers only a closed event gives: the Ahn'Qiraj war effort's supplies (ForeverDB 0.92.6 names it as a source,
// Classic data). Upgrades leaves out a container source here.
const CLOSED_CONTAINERS = new Map([
  [21512, "Ahn'Qiraj War Effort Supplies"],
]);
// Factions whose rewards need a closed raid: the Zandalar Tribe (Zul'Gurub), the Brood of Nozdormu
// (Ahn'Qiraj). Their groups are closed, their rewards out of Upgrades.
const CLOSED_FACTIONS = new Map([
  [270, "Zandalar Tribe"],
  [910, "Brood of Nozdormu"],
]);
const CLOSED_NOTE = "Not in Forever yet: Forever has not opened it.";
// The 13 Naxxramas frost patterns and plans (Glacial, Polar, Icy Scale, Icebane): the crafts they teach need Frozen
// Runes (22682), which only Naxxramas gives. Where the ids come from: gen-factions.js. The Factions tab closes the
// patterns; Upgrades leaves out what they make.
const FROZEN_RUNE_PATTERNS = new Set([22684, 22685, 22686, 22687, 22692, 22694, 22695, 22696, 22697, 22698, 22703, 22704, 22705]);

module.exports = { goneItems, paths, checkBuild, csv, loadItems, fillFromClassic, col, luaString, CLOSED_MAPS, CLOSED_NPCS, CLOSED_CONTAINERS, CLOSED_FACTIONS, CLOSED_NOTE, FROZEN_RUNE_PATTERNS };
