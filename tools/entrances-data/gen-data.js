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

const q = (s) => '"' + s.replace(/\\/g, "\\\\").replace(/"/g, '\\"') + '"';
let out = "";
out += "-- Generated by tools/entrances-data/gen-data.js from Forever's Map and LFGDungeons tables\n";
out += `-- (wago.tools, build ${build}). Do not edit by hand.\n`;
out += "-- instances[n] = { map = the instance's map id, name = its English name (the client's own name wins\n";
out += "--   in game), raid = true for a raid, continent, x, y = its door in world coordinates }\n";
out += "-- The door is the map's corpse point: where the game puts a player's body when they die inside.\n";
out += "-- Only instances Forever's dungeon finder lists are here. missing = the finder's dungeons that\n";
out += "-- have no corpse point (Forever's new ones), so they have no pin.\n\n";
out += "local _, root = ...\n";
out += 'local ns = root.Feature("entrances")\n\n';
out += "ns.Data = {\n";
out += `\tbuild = ${q(build)},\n`;
out += "\tinstances = {\n";
for (const k of kept) {
  out += `\t\t{ map = ${k.map}, name = ${q(k.name)}, ${k.raid ? "raid = true, " : ""}continent = ${k.continent}, x = ${k.x}, y = ${k.y} },\n`;
}
out += "\t},\n";
out += "\tmissing = { " + missing.map(q).join(", ") + " },\n";
out += "}\n";
fs.writeFileSync(OUT, out);

console.log(`${kept.length} instances (${kept.filter((k) => k.raid).length} raids) -> ${path.relative(process.cwd(), OUT)}`);
console.log(`not in the finder, left out: ${dropped.join(", ") || "none"}`);
console.log(`in the finder with no door: ${missing.join(", ") || "none"}`);
