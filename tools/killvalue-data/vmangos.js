// Reader for VMaNGOS's world database (github.com/vmangos/core, GPL-2.0-or-later: "either version 2 of the
// License, or (at your option) any later version", so usable under this repo's GPL-3.0). Used for creature
// immunities since 0.66.0 (immunities.js), and since 0.69.0 for the patch an item first appeared in (Loot Browser's
// gen-data.js, GONE): owner, 2026-12-21, "i want to try to capture the proper immyunities
// from a more knowledgeable source". VMaNGOS matched what the owner saw in Forever where cmangos classic-db did
// not (Skeletal Mage bleed-immune; Shadowfang Keep's Tormented Officer, Haunted Servitor and Wailing Guardsman
// bleedable), and its immunity fixes cite the spells seen landing on Blizzard's Classic servers.
//
// Not downloaded by itself (a download is asked for first). To refresh, take the release "db_latest" asset
// db-<commit>.zip (MySQL dump, about 30 MB) into tools/killvalue-data/cache/vmangos/:
//   gh release download db_latest --repo vmangos/core --pattern "db-*.zip" --dir tools/killvalue-data/cache/vmangos
// and delete the old zip and mysql-dump/. This unpacks mysql-dump/mangos.sql from it on first use.
"use strict";
const fs = require("fs");
const path = require("path");
const { execFileSync } = require("child_process");
const { parse } = require("./classicdb");

const DIR = path.join(__dirname, "cache", "vmangos");

function zipName() {
  const zips = fs.existsSync(DIR) ? fs.readdirSync(DIR).filter((f) => /^db-[0-9a-f]+\.zip$/.test(f)) : [];
  if (zips.length !== 1) {
    throw new Error(`want one VMaNGOS db-<commit>.zip in ${DIR}, found ${zips.length}: see vmangos.js's header (download: ask first)`);
  }
  return zips[0];
}

function load() {
  const zip = zipName();
  const sqlFile = path.join(DIR, "mysql-dump", "mangos.sql");
  if (!fs.existsSync(sqlFile)) {
    // Windows' tar (bsdtar) reads zips; only the world dump is taken out.
    execFileSync("tar", ["-xf", path.join(DIR, zip), "-C", DIR, "mysql-dump/mangos.sql"], { stdio: "inherit" });
  }
  return parse(fs.readFileSync(sqlFile, "utf8"));
}

// "VMaNGOS world database db-89a0aef (release db_latest)"
function sourceName() {
  return "VMaNGOS world database " + zipName().replace(/\.zip$/, "") + " (github.com/vmangos/core release db_latest)";
}

module.exports = { load, sourceName };
