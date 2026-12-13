// Dungeon Entrances data generator (Krool World Forever, feature "entrances").
//
// Bakes Features/Entrances/Data.lua from Forever's own tables:
//   Map          every dungeon (InstanceType 1) and raid (2), and its corpse point: where the game
//                puts a player's body when they die inside, which is the door outside. Corpse_0 and
//                Corpse_1 are world x and y on the continent CorpseMapID (0 Eastern Kingdoms,
//                1 Kalimdor).
//   LFGDungeons  Forever's dungeon finder list, which says which instances are in Forever: the
//                Map table also holds unused and test maps, Season of Discovery's, and Ahn'Qiraj and
//                Naxxramas, which the finder does not list (71309).
//
//   UiMapAssignment  each zone map's rectangle of world coordinates, to place BY_HAND's doors.
//
// Level ranges (0.45.4, the owner's request): the levels the Forever client gives each instance, the same
// numbers Loot Browser shows, read through Loot Browser's sources.js (levelsOf): ForeverDB_Helper's
// Dungeons.lua, else ForeverDB's Loot.lua, both in tools/lootbrowser-data/cache/foreverdb (Data from
// ForeverDB.net, GPL-3.0 with an attribution term: its credit line heads Data.lua; NOTICE), else, as Loot
// Browser does for Forever's new dungeons ForeverDB has no levels for, the range AllTheThings' Forever database
// says Blizzard lists (MIT: its notice is written into Data.lua when one is used). A shared door's
// wings (Scarlet Monastery, Dire Maul, Blackrock Spire) are written when their ranges differ, and the
// instance's range then spans them.
//
// BY_HAND: the doors of Forever's new dungeons, which have no corpse point. Each is a spot on a
// zone's map (0..1) from OpenMap's Data/Forever/Places.lua (v0.8.17, MIT License, Copyright (c) 2026
// OpenMap contributors; NOTICE), placed in the world here with that zone's UiMapAssignment row. A
// build that gives one a corpse point wins over the spot here. Written with hand = true.
//
// An instance is kept when it has a corpse point and the finder lists it. A finder name matches a
// map name when one starts or ends with the other, letters only ("Lower Blackrock Spire",
// "Dire Maul - East"); ALIAS holds the two the client spells differently. The finder's dungeons
// with no corpse point (Forever's new ones) are written to `missing`, so /kwe all can name them.
//
// Source: wago.tools db2 CSVs for the given build, cached in tools/killvalue-data/cache/<build>
// (git-ignored, shared with the other generators).
//
// Usage:  node tools\entrances-data\gen-data.js <build>      e.g. 1.60.1.71309
// run.js fails until the build here matches the API allowlist's, like Skill-Up's data.
"use strict";
const fs = require("fs");
const path = require("path");
const { execFileSync } = require("child_process");

const build = process.argv[2];
if (!/^\d+\.\d+\.\d+\.\d+$/.test(build || "")) {
  console.error("usage: node gen-data.js <build>   (e.g. 1.60.1.71309)");
  process.exit(1);
}
const OUT = path.join(__dirname, "..", "..", "KroolWorldForever", "Features", "Entrances", "Data.lua");
const dir = path.join(__dirname, "..", "killvalue-data", "cache", build);
fs.mkdirSync(dir, { recursive: true });

// Map name -> the finder's name, where neither starts or ends with the other.
const ALIAS = { "Zul'Farrak": "Zul'Farak", "Onyxia's Lair": "Onyxia" };

// A whole CSV, quoted fields with commas and line breaks included (Map's descriptions have both).
function parse(text) {
  const rows = [];
  let row = [];
  let cur = "";
  let q = false;
  for (let i = 0; i < text.length; i++) {
    const c = text[i];
    if (q) {
      if (c === '"' && text[i + 1] === '"') {
        cur += '"';
        i++;
      } else if (c === '"') q = false;
      else cur += c;
    } else if (c === '"') q = true;
    else if (c === ",") {
      row.push(cur);
      cur = "";
    } else if (c === "\n") {
      row.push(cur);
      rows.push(row);
      row = [];
      cur = "";
    } else if (c !== "\r") cur += c;
  }
  if (cur !== "" || row.length) {
    row.push(cur);
    rows.push(row);
  }
  return rows;
}

function table(name, need) {
  const file = path.join(dir, name + ".csv");
  if (!fs.existsSync(file)) {
    const url = `https://wago.tools/db2/${name}/csv?build=${build}`;
    console.log("downloading " + url);
    execFileSync("curl", ["-sfL", "-o", file, url], { stdio: "inherit" });
  }
  const rows = parse(fs.readFileSync(file, "utf8"));
  const head = rows.shift();
  for (const n of need) if (!head.includes(n)) throw new Error(`${name}.csv has no ${n} column (wrong build?)`);
  return rows
    .filter((r) => r.length > 1)
    .map((r) => {
      const o = {};
      head.forEach((h, i) => (o[h] = r[i]));
      return o;
    });
}

const letters = (s) => s.toLowerCase().replace(/[^a-z]/g, "");
function listed(mapName, finder) {
  const m = letters(ALIAS[mapName] || mapName);
  return finder.some((f) => f === m || f.startsWith(m) || f.endsWith(m));
}

const maps = table("Map", ["ID", "MapName_lang", "InstanceType", "Corpse_0", "Corpse_1", "CorpseMapID"]);
// TypeID 0 is a dungeon or raid in Forever's finder; 4 is a zone, 5 a battleground.
const finderRows = table("LFGDungeons", ["ID", "Name_lang", "TypeID"]).filter((r) => r.TypeID === "0");
const finder = finderRows.map((r) => letters(r.Name_lang));

// Forever's new dungeons: { map (instance), name (the finder's), zone (uiMapID), mx, my (0..1 on it) }.
const BY_HAND = [
  { map: 2959, name: "City of Dalaran", zone: 1416, mx: 0.085, my: 0.593 },
  { map: 2970, name: "The Drowned City", zone: 1434, mx: 0.213, my: 0.278 },
  { map: 2974, name: "Blackmaw Hold", zone: 1447, mx: 0.386, my: 0.332 },
  { map: 2994, name: "Alcaz Prison", zone: 1445, mx: 0.753, my: 0.141 },
  { map: 2998, name: "Excavation Site: Wetlands", zone: 1437, mx: 0.478, my: 0.562 },
  { map: 2999, name: "Ruins of Lordaeron", zone: 1458, mx: 0.725, my: 0.114 },
  { map: 3001, name: "The Shaper's Terrace", zone: 1449, mx: 0.481, my: 0.061 },
  { map: 3039, name: "Krol'dok Stronghold", zone: 2548, mx: 0.375, my: 0.373 },
  { map: 3065, name: "Hall of Thanes", zone: 1455, mx: 0.277, my: 0.479 },
];

const kept = [];
const dropped = [];
for (const m of maps) {
  const kind = m.InstanceType;
  if (kind !== "1" && kind !== "2") continue;
  const x = +m.Corpse_0;
  const y = +m.Corpse_1;
  const continent = +m.CorpseMapID;
  const name = m.MapName_lang;
  const door = (x !== 0 || y !== 0) && continent >= 0;
  if (door && listed(name, finder)) {
    kept.push({ map: +m.ID, name, raid: kind === "2", continent, x: Math.round(x * 10) / 10, y: Math.round(y * 10) / 10 });
  } else if (door) {
    dropped.push(name);
  }
}
kept.sort((a, b) => a.map - b.map);

// The finder's dungeons and raids that no kept map answers: Forever's new ones, which have no
// corpse point.
const keptNames = kept.map((k) => letters(ALIAS[k.name] || k.name));
const missing = [];
for (const r of finderRows) {
  const f = letters(r.Name_lang);
  if (!keptNames.some((k) => f === k || f.startsWith(k) || f.endsWith(k))) missing.push(r.Name_lang);
}
missing.sort();

// The new dungeons' doors, from BY_HAND, placed in the world by their zone's rectangle. A zone map
// spans Region_3 (north, top) to Region_0 (south) in world x, and Region_4 (west, left) to Region_1
// (east) in world y, between UiMin and UiMax on the map.
const assign = table("UiMapAssignment", ["UiMapID", "OrderIndex", "MapID", "UiMin_0", "UiMin_1", "UiMax_0", "UiMax_1", "Region_0", "Region_1", "Region_3", "Region_4"]);
for (const h of BY_HAND) {
  if (kept.some((k) => k.map === h.map)) continue; // the game has a door for it now
  const row = assign.find((r) => +r.UiMapID === h.zone && r.OrderIndex === "0");
  if (!row) throw new Error("no UiMapAssignment row for zone " + h.zone + " (" + h.name + ")");
  const fx = (h.mx - +row.UiMin_0) / (+row.UiMax_0 - +row.UiMin_0);
  const fy = (h.my - +row.UiMin_1) / (+row.UiMax_1 - +row.UiMin_1);
  const x = +row.Region_3 - fy * (+row.Region_3 - +row.Region_0);
  const y = +row.Region_4 - fx * (+row.Region_4 - +row.Region_1);
  kept.push({ map: h.map, name: h.name, raid: false, continent: +row.MapID, x: Math.round(x * 10) / 10, y: Math.round(y * 10) / 10, hand: true });
  const i = missing.indexOf(h.name);
  if (i >= 0) missing.splice(i, 1);
}
kept.sort((a, b) => a.map - b.map);

const S = require("../lootbrowser-data/sources");
const FDB = path.join(__dirname, "..", "lootbrowser-data", "cache", "foreverdb");
const helper = S.readHelper(FDB);
const fdb = S.readForeverDB(FDB);
const ATT = path.join(__dirname, "..", "lootbrowser-data", "cache", "att");
const att = S.readAtt(ATT);
const noLevels = [];
const fromAtt = [];
for (const k of kept) {
  let lv = S.levelsOf(helper, fdb, k.map);
  if (!lv && att.get(k.map) && att.get(k.map).levels) {
    lv = att.get(k.map).levels;
    fromAtt.push(k.name);
  }
  const h = helper.get(k.map);
  const wings = h && h.lvSrc === "f" ? h.wings.slice() : [];
  if (new Set(wings.map((w) => w.lv.join("-"))).size > 1) {
    wings.sort((a, b) => a.lv[0] - b.lv[0] || a.lv[1] - b.lv[1] || (a.name < b.name ? -1 : 1));
    k.wings = wings;
    const lo = Math.min(...wings.map((w) => w.lv[0]), lv ? lv[0] : 99);
    const hi = Math.max(...wings.map((w) => w.lv[1]), lv ? lv[1] : 0);
    lv = [lo, hi];
  }
  if (lv) [k.min, k.max] = lv;
  else noLevels.push(k.name);
}

const q = (s) => '"' + s.replace(/\\/g, "\\\\").replace(/"/g, '\\"') + '"';
let out = "";
out += "-- Generated by tools/entrances-data/gen-data.js from Forever's Map and LFGDungeons tables\n";
out += `-- (wago.tools, build ${build}). Do not edit by hand.\n`;
out += fdb.line + "\n";
out += "-- (The levels: min, max and wings, the levels the Forever client gives, as Loot Browser shows them.)\n";
if (fromAtt.length) {
  out += "-- The levels of " + fromAtt.join(", ") + ": the range Blizzard lists, from AllTheThings'\n";
  out += "-- Forever database (MIT License):\n";
  const mit = fs.readFileSync(path.join(ATT, "_repo-root-LICENSE"), "utf8").replace(/\r/g, "").trim().split("\n");
  for (const l of mit) out += (l ? "--   " + l : "--") + "\n";
}
out += "-- instances[n] = { map = the instance's map id, name = its English name (the client's own name wins\n";
out += "--   in game), raid = true for a raid, continent, x, y = its door in world coordinates, min, max = its\n";
out += "--   levels, wings = { { name, min, max } } when a shared door's wings differ }\n";
out += "-- The door is the map's corpse point: where the game puts a player's body when they die inside.\n";
out += "-- Only instances Forever's dungeon finder lists are here. missing = the finder's dungeons that\n";
out += "-- have no door at all, so they have no pin. hand = true: a new dungeon with no corpse point, its\n";
out += "-- door placed from OpenMap's map data (Data/Forever/Places.lua v0.8.17, MIT License, Copyright (c)\n";
out += "-- 2026 OpenMap contributors; see NOTICE.txt).\n\n";
out += "local _, root = ...\n";
out += 'local ns = root.Feature("entrances")\n\n';
out += "ns.Data = {\n";
out += `\tbuild = ${q(build)},\n`;
out += "\tinstances = {\n";
for (const k of kept) {
  const lv = k.min ? `, min = ${k.min}, max = ${k.max}` : "";
  const wings = k.wings ? ", wings = { " + k.wings.map((w) => `{ name = ${q(w.name)}, min = ${w.lv[0]}, max = ${w.lv[1]} }`).join(", ") + " }" : "";
  out += `\t\t{ map = ${k.map}, name = ${q(k.name)}, ${k.raid ? "raid = true, " : ""}continent = ${k.continent}, x = ${k.x}, y = ${k.y}${k.hand ? ", hand = true" : ""}${lv}${wings} },\n`;
}
out += "\t},\n";
out += "\tmissing = { " + missing.map(q).join(", ") + " },\n";
out += "}\n";
fs.writeFileSync(OUT, out);

console.log(`${kept.length} instances (${kept.filter((k) => k.raid).length} raids) -> ${path.relative(process.cwd(), OUT)}`);
console.log(`not in the finder, left out: ${dropped.join(", ") || "none"}`);
console.log(`in the finder with no door: ${missing.join(", ") || "none"}`);
console.log(`levels from ATT (Blizzard's list): ${fromAtt.join(", ") || "none"}`);
console.log(`with no levels: ${noLevels.join(", ") || "none"}`);
