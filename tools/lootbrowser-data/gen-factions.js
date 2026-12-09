// Loot Browser's Factions tab: GENERATED data for KroolWorldForever/Features/LootBrowser/TabFactions.lua.
//   node tools/lootbrowser-data/gen-factions.js 1.60.1.71309
// Items a reputation unlocks, by faction and standing, with who sells each and what it costs.
// See docs/features/lootbrowser-factions.md. Reads only local files (nothing is downloaded or run):
//   Forever's ItemSparse (MinFactionID, MinReputation, BuyPrice, AllowableRace) is the authority for
//   what the client has; classic-db's item_template (requiredreputationfaction/rank) covers items the
//   client table lacks; AllTheThings' Forever db (MIT) gives Forever's own items, token costs and
//   vendor places; ForeverDB (GPL-3.0 with an attribution term) names factions and standings it has
//   seen and the vendors, prices and stacks players recorded; classic-db's npc_vendor, vendor
//   templates and creature_template give the classic sellers. The battleground factions are PvP's
//   (gen-pvp.js, which reuses the readers exported here).
"use strict";
const fs = require("fs");
const path = require("path");
const C = require("./common");
const S = require("./sources");
const { parse, idOf } = require("./luatext");

// ---------------------------------------------------------------- names
const RANKS = ["Hated", "Hostile", "Unfriendly", "Neutral", "Friendly", "Honored", "Revered", "Exalted"];

// Faction ids (Forever's ItemSparse, classic-db) -> name. Every pair the local sources can show for the
// same item (ForeverDB's "r<name>~<rank>") is checked against this; an id that is not here throws.
const FACTION_IDS = {
  21: "Booty Bay", 59: "Thorium Brotherhood", 67: "Horde", 270: "Zandalar Tribe", 369: "Gadgetzan",
  469: "Alliance", 470: "Ratchet", 509: "The League of Arathor", 510: "The Defilers", 529: "Argent Dawn",
  576: "Timbermaw Hold", 577: "Everlook", 609: "Cenarion Circle", 729: "Frostwolf Clan",
  730: "Stormpike Guard", 749: "Hydraxian Waterlords", 889: "Warsong Outriders", 890: "Silverwing Sentinels",
  910: "Brood of Nozdormu", 2586: "Azeroth Commerce Authority", 2587: "Durotar Supply and Logistics",
  2740: "Kirin Tor", 2758: "Nightclaw Druids", 2765: "Guardians of Hyjal", 2787: "Earthen Ring",
  471: "Wildhammer Clan", 2782: "Bolder'ok Clan", 2826: "Brotherhood of the Horse", // named by ATT's faction() comments
  2798: "Darkspear Raiders", 2799: "Theramore Expeditionary Force", 2819: "The Watchers", 2827: "Powderfuse",
};
// ATT's FACTION_* names (an unknown one throws).
const ATT_FACTIONS = {
  FACTION_ARGENT_DAWN: "Argent Dawn", FACTION_BARKSKIN_BURROW: "Barkskin Burrow",
  FACTION_BLOODSAIL_BUCCANEERS: "Bloodsail Buccaneers", FACTION_BOOTY_BAY: "Booty Bay",
  FACTION_BROOD_OF_NOZDORMU: "Brood of Nozdormu", FACTION_CENARION_CIRCLE: "Cenarion Circle",
  FACTION_DARKSPEAR_TROLLS: "Darkspear Trolls", FACTION_DARNASSUS: "Darnassus",
  FACTION_EVERLOOK: "Everlook", FACTION_FOREVER_EARTHEN_RING: "Earthen Ring",
  FACTION_FOREVER_GUARDIANS_OF_HYJAL: "Guardians of Hyjal", FACTION_FOREVER_KIRIN_TOR: "Kirin Tor",
  FACTION_FOREVER_THE_WATCHERS: "The Watchers", FACTION_FROSTWOLF_CLAN: "Frostwolf Clan",
  FACTION_GADGETZAN: "Gadgetzan", FACTION_GELKIS_CLAN_CENTAUR: "Gelkis Clan Centaur",
  FACTION_GNOMEREGAN: "Gnomeregan Exiles", FACTION_HIGH_ORDER: "High Order",
  FACTION_HYDRAXIAN_WATERLORDS: "Hydraxian Waterlords", FACTION_IRONFORGE: "Ironforge",
  FACTION_MAGRAM_CLAN_CENTAUR: "Magram Clan Centaur", FACTION_NIGHTCLAW_DRUIDS: "Nightclaw Druids",
  FACTION_ORGRIMMAR: "Orgrimmar", FACTION_RATCHET: "Ratchet", FACTION_RAVENHOLDT: "Ravenholdt",
  FACTION_SHENDRALAR: "Shen'dralar", FACTION_SILVERWING_SENTINELS: "Silverwing Sentinels",
  FACTION_STEAMWHEEDLE_CARTEL: "Steamwheedle Cartel", FACTION_STORMPIKE_GUARD: "Stormpike Guard",
  FACTION_STORMWIND: "Stormwind", FACTION_SYNDICATE: "Syndicate", FACTION_THE_DEFILERS: "The Defilers",
  FACTION_THE_LEAGUE_OF_ARATHOR: "The League of Arathor", FACTION_THORIUM_BROTHERHOOD: "Thorium Brotherhood",
  FACTION_THUNDER_BLUFF: "Thunder Bluff", FACTION_TIMBERMAW_HOLD: "Timbermaw Hold",
  FACTION_UNDERCITY: "Undercity", FACTION_WARSONG_OUTRIDERS: "Warsong Outriders",
  FACTION_WINDSHAPERS: "Windshapers", FACTION_WINTERSABER_TRAINERS: "Wintersaber Trainers",
  FACTION_ZANDALAR_TRIBE: "Zandalar Tribe",
};
const ATT_RANKS = { HATED: 0, HOSTILE: 1, UNFRIENDLY: 2, NEUTRAL: 3, FRIENDLY: 4, HONORED: 5, REVERED: 6, EXALTED: 7 };

// The battleground factions: PvP's tab.
const PVP_FACTIONS = new Set([
  "The League of Arathor", "The Defilers", "Frostwolf Clan", "Stormpike Guard", "Warsong Outriders",
  "Silverwing Sentinels", "Darkspear Raiders", "Theramore Expeditionary Force",
]);

// Vendors no zone source places: their zone by hand (the file ATT lists them in, e.g. dungeons & raids/blackrock depths.lua).
const VENDOR_ZONES = { 12944: "Blackrock Depths" }; // Lokhtos Darkbargainer

// ATT's MAP.* names that are not just the words title-cased.
const MAP_NAMES = {
  SHENDRALAS: "Shen'dralas", UNGORO_CRATER: "Un'Goro Crater", THE_BARRENS: "The Barrens",
  THE_HINTERLANDS: "The Hinterlands", BLACKROCK_MOUNTAIN_LEVEL3: "Blackrock Mountain", ZULGURUB: "Zul'Gurub", STRANGLETHORN_VALE: "Stranglethorn Vale",
};
const prettyMap = (id) => {
  const k = String(id).replace(/^MAP\./, "");
  return MAP_NAMES[k] || k.toLowerCase().split("_").map((w) => (w === "of" || w === "the" ? w : w[0].toUpperCase() + w.slice(1))).join(" ");
};

// ---------------------------------------------------------------- ATT
const ATT_DIRS = ["zones", "expansion features", "dungeons & raids", "world events", "pvp"];

function attFiles(SRC) {
  const out = [];
  const walk = (d) => {
    for (const e of fs.readdirSync(d, { withFileTypes: true })) {
      const p = path.join(d, e.name);
      if (e.isDirectory()) walk(p);
      else if (p.endsWith(".lua")) out.push(p);
    }
  };
  for (const d of ATT_DIRS) walk(path.join(SRC, "att", d));
  return out;
}

const tableOf = (n) => (n && n.args ? n.args.find((a) => a && a.map) : null);
const childrenOf = (n) => {
  const t = tableOf(n);
  const kids = [];
  if (t) {
    kids.push(...t.arr);
    const g = t.map.groups;
    if (g && g.arr) kids.push(...g.arr);
    else if (g && g.fn) for (const a of g.args) if (a && a.arr) kids.push(...a.arr);
  }
  // the other arguments: item lists, and wrappers such as cl(DRUID, bubbleDownSelf({ classes }, { items }))
  for (const a of n.args) {
    if (a && a.arr && a !== t) kids.push(...a.arr);
    else if (a && a.fn) kids.push(a);
  }
  return kids;
};

// ATT's cost list -> [{ k: "i"|"c"|"g", id, n }]
function readCost(v) {
  if (!v) return null;
  if (typeof v === "number") return [{ k: "g", id: 0, n: v }]; // a bare number is copper
  if (!v.arr) throw new Error("ATT cost not understood: " + JSON.stringify(v).slice(0, 100));
  return v.arr.map((c) => {
    if (c.arr && c.arr.length === 2 && c.arr[0] === "g") return { k: "g", id: 0, n: c.arr[1] }; // copper
    if (!c.arr || c.arr.length !== 3 || !["i", "c"].includes(c.arr[0])) throw new Error("ATT cost entry not understood: " + JSON.stringify(c).slice(0, 100));
    return { k: c.arr[0], id: c.arr[1], n: c.arr[2] };
  });
}

// What ATT's Forever db says about vendors and reputation. Returns
//   items: [{ item, npc (vendor id or 0), cost, rep: [faction name, rank]|null, quest, zone, side, file }]
//   npcZone: Map npc -> zone name, comments: Map "i<id>" | "n<id>" | "q<id>" -> the comment text after `-- `
function readAtt(P) {
  const items = [];
  const npcZone = new Map();
  const comments = new Map();
  for (const f of attFiles(P.SRC)) {
    const text = fs.readFileSync(f, "utf8");
    for (const m of text.matchAll(/\b([inq])\((\d+)(?:,\s*\{)?\)?,?[ \t]*--[ \t]*(.+)/g)) {
      if (!comments.has(m[1] + m[2])) comments.set(m[1] + m[2], m[3].trim());
    }
    const rel = path.relative(path.join(P.SRC, "att"), f);
    const walk = (n, ctx) => {
      if (!n || !n.fn) return;
      const t = tableOf(n);
      const map = t ? t.map : {};
      const c = { ...ctx };
      const a0 = n.args[0];
      if (Array.isArray(map.coord && map.coord.arr) || (map.coord && map.coord.arr)) {
        const z = map.coord.arr.find((x) => idOf(x).startsWith("MAP."));
        if (z) c.zone = prettyMap(idOf(z));
      }
      if (map.races) {
        const r = idOf(map.races);
        if (r === "ALLIANCE_ONLY") c.side = "a";
        else if (r === "HORDE_ONLY") c.side = "h";
      }
      if (map.minReputation) {
        const [f0, r0] = map.minReputation.arr;
        const fname = typeof f0 === "number" ? FACTION_IDS[f0] : ATT_FACTIONS[idOf(f0)];
        let rank = ATT_RANKS[idOf(r0)];
        // NEUTRAL - 1 (a point under Neutral: Unfriendly), NEUTRAL + 1500 (points into Neutral: Neutral)
        const sub = r0 && r0.expr && r0.expr.match(/^\{"id":"([A-Z]+)"\}([-+])(\d+)$/);
        if (sub && ATT_RANKS[sub[1]] !== undefined) rank = ATT_RANKS[sub[1]] - (sub[2] === "-" ? 1 : 0);
        if (!fname) throw new Error("ATT faction not named: " + JSON.stringify(f0) + " in " + rel);
        if (rank === undefined) throw new Error("ATT rank not understood: " + JSON.stringify(r0) + " in " + rel);
        c.rep = [fname, rank];
      }
      if (n.fn === "n" && idOf(a0) === "VENDORS") c.inVendors = true;
      if (n.fn === "n" && typeof a0 === "number") {
        c.npc = a0;
        if (c.zone) npcZone.set(a0, c.zone);
      }
      if (n.fn === "q" && typeof a0 === "number") c.quest = a0;
      if (n.fn === "i" && typeof a0 === "number") {
        const cost = readCost(map.cost);
        items.push({ item: a0, npc: c.inVendors ? c.npc || 0 : 0, vendor: !!(c.inVendors && c.npc), cost, rep: c.rep || null, quest: c.quest || 0, zone: c.zone || "", side: c.side || "", file: rel });
        // an item inside an item (a recipe under its source, a bonus) is not sold by the same vendor
        c.npc = 0;
        c.inVendors = false;
        c.rep = null;
        c.quest = 0;
      }
      for (const k of childrenOf(n)) walk(k, c);
    };
    for (const t of parse(text)) walk(t, {});
  }
  return { items, npcZone, comments };
}

// ---------------------------------------------------------------- ForeverDB
function readFdb(P) {
  const dir = path.join(P.SRC, "foreverdb", "ForeverDB", "Data");
  const read = (n) => fs.readFileSync(path.join(dir, n), "utf8");
  const itemsText = read("Items.lua");
  const npcText = read("NPCs.lua");
  const line = itemsText.split(/\r?\n/)[0];
  if (!line.startsWith("-- Data: ForeverDB.net (https://foreverdb.net)")) throw new Error("ForeverDB's Items.lua credit line changed");
  const rep = new Map(); // item -> { name, rank }
  const vend = new Map(); // item -> { n, name, zone }
  const quest = new Map(), drop = new Map(); // item -> quest name, creature name (ForeverDB's q and d facts)
  const facts = (text, key) => {
    const at = text.indexOf("ns." + key + " = {");
    if (at < 0) throw new Error("ForeverDB: no ns." + key);
    return text.slice(at, text.indexOf("\nns.", at + 5) < 0 ? undefined : text.indexOf("\nns.", at + 5));
  };
  for (const m of facts(itemsText, "items").matchAll(/\[(\d+)\]="([^"]*)"/g)) {
    for (const part of m[2].split("|")) {
      const r = part.match(/^c?r([^~|]+)~(\d)$/);
      if (r) rep.set(+m[1], { name: r[1], rank: +r[2] });
      const q = part.match(/^q([^~]+)~\d$/);
      if (q) quest.set(+m[1], q[1]);
      const d = part.match(/^d([^~]+)~/);
      if (d) drop.set(+m[1], d[1]);
      const v = part.match(/^v(\d+)~([^~]*)~([^~]*)~\d$/);
      if (v) vend.set(+m[1], { n: +v[1], name: v[2], zone: v[3] });
    }
  }
  const npcs = new Map(); // id -> { name, title, map, side }
  for (const m of facts(npcText, "npcs").matchAll(/\[(\d+)\]=\{"((?:[^"\\]|\\.)*)","((?:[^"\\]|\\.)*)",(\d+),[\d.]+,[\d.]+,"([AH]?)",\d\}/g)) {
    npcs.set(+m[1], { name: m[2].replace(/\\(.)/g, "$1"), title: m[3].replace(/\\(.)/g, "$1"), map: +m[4], side: m[5].toLowerCase() });
  }
  const sold = new Map(); // item -> [{ npc, price, stack }]
  for (const m of facts(npcText, "sold").matchAll(/\[(\d+)\]=\{([\d,]*)\}/g)) {
    const a = m[2].split(",").map(Number);
    if (a.length % 4) throw new Error("ForeverDB ns.sold row not in fours: " + m[1]);
    const list = [];
    for (let i = 0; i < a.length; i += 4) list.push({ npc: a[i], price: a[i + 1], stack: a[i + 2] || 1 });
    sold.set(+m[1], list);
  }
  if (!npcs.size || !sold.size || !rep.size) throw new Error("ForeverDB: Items.lua or NPCs.lua has a shape this reader does not know");
  return { line, rep, vend, quest, drop, npcs, sold };
}

// ---------------------------------------------------------------- money
function money(c) {
  const g = Math.floor(c / 10000), s = Math.floor((c % 10000) / 100), k = c % 100;
  const out = [];
  if (g) out.push(g + "g");
  if (s) out.push(s + "s");
  if (k) out.push(k + "c");
  return out.join(" ") || "free";
}
// A short price for the right column: whole gold, one decimal under 10g, else silver, else copper.
function moneyShort(c) {
  if (c >= 10000) {
    const g = c / 10000;
    const t = Math.round(g * 10) / 10;
    return (g < 10 && t !== Math.round(t) ? t.toFixed(1) : String(Math.round(g))) + "g";
  }
  if (c >= 100) return Math.floor(c / 100) + "s";
  return c + "c";
}


// ---------------------------------------------------------------- classic-db
// Sellers: item -> Set of creature ids (npc_vendor, and npc_vendor_template through creature_template.vendortemplateid).
function readClassic(items) {
  const { load } = require("../killvalue-data/classicdb");
  const { columns, rows } = load();
  C.fillFromClassic(items, columns, rows);
  const ct = columns("creature_template");
  const creatures = new Map(); // entry -> { name, title }
  const byTemplate = new Map(); // vendortemplateid -> [entry]
  for (const r of rows("creature_template")) {
    const id = +r[ct.entry];
    creatures.set(id, { name: r[ct.name], title: r[ct.subname] || "" });
    const vt = +r[ct.vendortemplateid];
    if (vt) {
      if (!byTemplate.has(vt)) byTemplate.set(vt, []);
      byTemplate.get(vt).push(id);
    }
  }
  const sellers = new Map(); // item -> Set(creature)
  const put = (item, npc) => {
    if (!sellers.has(item)) sellers.set(item, new Set());
    sellers.get(item).add(npc);
  };
  const nv = columns("npc_vendor"), nt = columns("npc_vendor_template");
  for (const r of rows("npc_vendor")) put(+r[nv.item], +r[nv.entry]);
  for (const r of rows("npc_vendor_template")) for (const npc of byTemplate.get(+r[nt.entry]) || []) put(+r[nt.item], npc);
  const it = columns("item_template");
  const rep = new Map(), extra = new Map();
  for (const r of rows("item_template")) {
    const id = +r[it.entry];
    if (+r[it.requiredreputationfaction]) rep.set(id, { faction: +r[it.requiredreputationfaction], rank: +r[it.requiredreputationrank] });
    extra.set(id, { buyprice: +r[it.buyprice], buycount: +r[it.buycount] || 1, race: +r[it.allowablerace], honor: +r[it.requiredhonorrank] });
  }
  const qt = columns("quest_template");
  const quests = new Map();
  const rewardOf = new Map(); // item -> [quest id]
  for (const r of rows("quest_template")) {
    const q = +r[qt.entry];
    quests.set(q, r[qt.title]);
    for (const k of ["rewitemid1", "rewitemid2", "rewitemid3", "rewitemid4", "rewchoiceitemid1", "rewchoiceitemid2", "rewchoiceitemid3", "rewchoiceitemid4", "rewchoiceitemid5", "rewchoiceitemid6"]) {
      const item = +r[qt[k]];
      if (!item) continue;
      if (!rewardOf.has(item)) rewardOf.set(item, []);
      rewardOf.get(item).push(q);
    }
  }
  return { creatures, sellers, rep, extra, quests, rewardOf, columns, rows };
}

const sideOfRace = (m) => (m === 77 || m === 1101 ? "a" : m === 178 || m === 690 ? "h" : "");
const qualityDigit = (q) => String(Math.max(0, Math.min(7, q)));

// A currency's or an item's name from ATT's cost comments: `{ "c", 3402, 15 } },	-- x15 Merchant's Favor`.
function costNames(P) {
  const names = new Map();
  for (const f of attFiles(P.SRC)) {
    for (const m of fs.readFileSync(f, "utf8").matchAll(/\{\s*"([ic])",\s*(\d+),\s*\d+\s*\}[^\n]*?--\s*x?\d*x?\s*(.+)/g)) {
      const k = m[1] + m[2];
      if (!names.has(k)) names.set(k, m[3].trim());
    }
  }
  return names;
}

const word = (name) => {
  const w = name.split(/\s+/).pop().replace(/[^A-Za-z0-9']/g, "");
  return w.length > 7 ? w.slice(0, 7) : w;
};

function gather(build) {
  const P = C.paths(build);
  const items = C.loadItems(build);
  const cl = readClassic(items);
  const att = readAtt(P);
  const fdb = readFdb(P);
  const sh = items.sparseHead;
  const iF = C.col(sh, "MinFactionID"), iR = C.col(sh, "MinReputation"), iB = C.col(sh, "BuyPrice"), iS = C.col(sh, "VendorStackCount");
  const known = new Set([...Object.values(FACTION_IDS), ...Object.values(ATT_FACTIONS)]);

  // ---- which faction and standing each item needs
  // item -> { src, list: [{ name, rank }] }: the first source to name an item wins (client, classic-db, ATT,
  // ForeverDB); one source may name several (ATT lists a quest reward under both centaur clans).
  const rep = new Map();
  const conflicts = [];
  const offer = (id, name, rank, src) => {
    if (!items.has(id)) return;
    const cur = rep.get(id);
    if (!cur) rep.set(id, { src, list: [{ name, rank }] });
    else if (cur.src !== src) {
      if (!cur.list.some((x) => x.name === name && x.rank === rank)) conflicts.push(`${id} ${cur.src}:${cur.list.map((x) => x.name + "~" + x.rank)} vs ${src}:${name}~${rank}`);
    } else if (!cur.list.some((x) => x.name === name && x.rank === rank)) cur.list.push({ name, rank });
  };
  const named = (fid, where) => {
    if (!FACTION_IDS[fid]) throw new Error(`faction id ${fid} (${where}) has no name: add it to FACTION_IDS`);
    return FACTION_IDS[fid];
  };
  for (const [id, e] of items) if (e.sparse && +e.sparse[iF]) offer(id, named(+e.sparse[iF], "ItemSparse " + id), +e.sparse[iR], "client");
  for (const [id, r] of cl.rep) offer(id, named(r.faction, "classic-db " + id), r.rank, "classic");
  for (const a of att.items) if (a.rep) offer(a.item, a.rep[0], a.rep[1], "att");
  for (const [id, r] of fdb.rep) {
    if (!known.has(r.name)) throw new Error(`ForeverDB names faction "${r.name}" (item ${id}), which this generator does not know`);
    offer(id, r.name, r.rank, "foreverdb");
  }
  // ForeverDB's names double-check the id table: the same item must read the same faction
  for (const [id, r] of fdb.rep) {
    const x = rep.get(id);
    if (x && x.src !== "foreverdb" && !x.list.some((y) => y.name === r.name)) throw new Error(`item ${id}: ${x.src} says ${x.list[0].name}, ForeverDB says ${r.name}`);
  }
  return { P, items, cl, att, fdb, rep, conflicts, iF, iR, iB, iS };
}

// Who sells an item and for what. seller(id) -> { list: [{ npc, name, title, zone, side }], cost: [ATT cost]|null,
// copper (the price for `stack`), stack, side ("a"/"h"/"") }. Sellers come from ForeverDB's seen vendors, ATT's
// vendor nodes and classic-db (npc_vendor and its templates); the price from the client's BuyPrice, else what
// ForeverDB saw, else classic-db; token costs from ATT.
function makeSeller(g) {
  const { items, cl, att, fdb, iB, iS } = g;
  // uiMap -> zone name, learned where ForeverDB's first vendor of an item is also in its NPC list
  const zoneOfMap = new Map(), bad = new Set();
  for (const [item, v] of fdb.vend) {
    for (const s of fdb.sold.get(item) || []) {
      const n = fdb.npcs.get(s.npc);
      if (n && n.name === v.name && v.zone) {
        if (zoneOfMap.has(n.map) && zoneOfMap.get(n.map) !== v.zone) bad.add(n.map);
        zoneOfMap.set(n.map, v.zone);
      }
    }
  }
  for (const m of bad) zoneOfMap.delete(m);
  const attBy = new Map();
  for (const a of att.items) {
    if (!a.vendor) continue;
    if (!attBy.has(a.item)) attBy.set(a.item, []);
    attBy.get(a.item).push(a);
  }
  const zoneOf = (npc) => {
    if (att.npcZone.has(npc)) return att.npcZone.get(npc);
    const n = fdb.npcs.get(npc);
    return (n && zoneOfMap.get(n.map)) || "";
  };
  const describe = (npc) => {
    const f = fdb.npcs.get(npc), c = cl.creatures.get(npc);
    let name = (f && f.name) || (c && c.name) || "", title = (f && f.title) || (c && c.title) || "";
    if (!name) {
      const m = (att.comments.get("n" + npc) || "").match(/^([^<]+?)\s*(?:<([^>]*)>)?\s*$/);
      if (m) { name = m[1]; title = m[2] || ""; }
    }
    if (!name) throw new Error("vendor " + npc + " has no name in any source");
    if (title === "NULL") title = ""; // classic-db's empty subname
    if (!zoneOf(npc) && VENDOR_ZONES[npc]) return { npc, name, title, zone: VENDOR_ZONES[npc], side: (f && f.side) || "" };
    return { npc, name, title, zone: zoneOf(npc), side: (f && f.side) || "" };
  };
  const sellerCache = new Map();
  const seller = (id) => {
    if (sellerCache.has(id)) return sellerCache.get(id);
    const ids = new Map(); // npc -> rank for ordering (Forever's evidence first)
    for (const a of attBy.get(id) || []) ids.set(a.npc, 0);
    for (const s of fdb.sold.get(id) || []) if (!ids.has(s.npc)) ids.set(s.npc, 1);
    for (const npc of [...(cl.sellers.get(id) || [])].sort((x, y) => x - y)) if (!ids.has(npc)) ids.set(npc, 2);
    const list = [...ids].sort((x, y) => x[1] - y[1]).map(([npc]) => {
      const d = describe(npc);
      const aside = (attBy.get(id) || []).find((a) => a.npc === npc && a.side);
      if (aside && !d.side) d.side = aside.side;
      return d;
    });
    const e = items.get(id);
    const x = cl.extra.get(id);
    const fs0 = (fdb.sold.get(id) || [])[0];
    let copper = 0, stack = 1;
    if (e && e.sparse && +e.sparse[iB]) { copper = +e.sparse[iB]; stack = +e.sparse[iS] || 1; }
    else if (fs0 && fs0.price) { copper = fs0.price; stack = fs0.stack; }
    else if (x && x.buyprice) { copper = x.buyprice; stack = x.buycount; }
    const costed = (attBy.get(id) || []).find((a) => a.cost);
    // ATT's cost is what the vendor asks: tokens, with gold when it lists "g" (the client's BuyPrice is the
    // item's base price, which an item bought with tokens does not pay)
    let cost = costed ? costed.cost.filter((c) => c.k !== "g") : null;
    if (costed) {
      const gold = costed.cost.filter((c) => c.k === "g").reduce((a, c) => a + c.n, 0);
      copper = gold || (cost.length ? 0 : copper);
      if (!cost.length) cost = null;
    }
    let side = x ? sideOfRace(x.race) : "";
    if (!side) {
      const sides = new Set(list.map((s) => s.side));
      if (sides.size === 1 && !sides.has("")) side = [...sides][0];
    }
    // no seller: the quest that rewards it, else the creature that drops it (ATT, classic-db, ForeverDB)
    let source = null;
    if (!list.length) {
      const aq = (att.items.find((a) => a.item === id && a.quest) || {}).quest;
      const cq = (cl.rewardOf.get(id) || [])[0];
      if (aq && att.comments.get("q" + aq)) source = { kind: "quest", text: att.comments.get("q" + aq) };
      else if (cq) source = { kind: "quest", text: cl.quests.get(cq) };
      else if (fdb.quest.get(id)) source = { kind: "quest", text: fdb.quest.get(id) };
      else if (fdb.drop.get(id)) source = { kind: "drop", text: fdb.drop.get(id) };
    }
    const out = { list, cost, copper, stack, side, source };
    sellerCache.set(id, out);
    return out;
  };
  seller.describe = describe;
  return seller;
}


// Left pane: faction -> section (a faction with items that is not here throws).
const SECTIONS = [
  ["Kalimdor", ["Cenarion Circle", "Timbermaw Hold", "Everlook", "Gadgetzan", "Ratchet", "Wintersaber Trainers", "Magram Clan Centaur", "Gelkis Clan Centaur"]],
  ["Eastern Kingdoms", ["Booty Bay", "Bloodsail Buccaneers"]],
  ["Raids and Dungeons", ["Argent Dawn", "Thorium Brotherhood", "Zandalar Tribe", "Brood of Nozdormu", "Hydraxian Waterlords"]],
  ["Added in Forever", ["Barkskin Burrow", "Guardians of Hyjal", "The Watchers", "Nightclaw Druids", "Kirin Tor", "Earthen Ring", "Powderfuse", "Azeroth Commerce Authority", "Durotar Supply and Logistics"]],
  ["Cities", ["Stormwind", "Ironforge", "Gnomeregan Exiles", "Darnassus", "Undercity", "Orgrimmar", "Thunder Bluff", "Darkspear Trolls"]],
];
// Not reputation rewards: "Alliance" and "Horde" at Neutral gate a signpost and a quest item (nobody earns them),
// and two test items sit behind Argent Dawn in ItemSparse with no seller, quest or drop anywhere.
const SKIP_FACTIONS = new Set(["Alliance", "Horde"]);
const SKIP_ITEMS = new Set([1164, 4996]);

const plural = (n, one, many) => `${n} ${n === 1 ? one : many}`;
const vendorText = (v) => v.name + (v.title ? " <" + v.title + ">" : "") + (v.zone ? ", " + v.zone : "");

// An item's right column and tooltip lines for a seller list: info(id, first) -> { col, tip, side }.
// `first` is the tooltip's first line (what the item needs); the price, the sellers or the source follow.
function makeInfo(g, seller) {
  const { items } = g;
  const names = costNames(g.P);
  const lookup = (k, id) => {
    if (k === "i" && items.get(id) && items.get(id).name) return items.get(id).name;
    const n = names.get(k + id);
    if (!n) throw new Error(`cost ${k} ${id} has no name`);
    return n;
  };
  const noZone = new Set(), counts = { sold: 0, quest: 0, drop: 0, unknown: 0, tokens: 0, priced: 0, free: 0 };
  const info = (id, first) => {
    const s = seller(id);
    const lines = first ? [first] : [];
    let col = "";
    const parts = [];
    // a price only where somebody sells it: a quest reward's BuyPrice is not what anyone pays
    const cost = s.list.length ? s.cost : null, copper = s.list.length ? s.copper : 0;
    if (cost) {
      for (const c of cost) parts.push(`${c.n} ${lookup(c.k, c.id)}`);
      col = `${cost[0].n} ${word(lookup(cost[0].k, cost[0].id))}`;
      counts.tokens++;
    }
    if (copper) {
      parts.push(money(copper));
      if (!col) { col = moneyShort(copper); counts.priced++; }
      else col += "+";
    } else if (s.list.length && !cost) counts.free++;
    if (cost && cost.length > 1 && !col.endsWith("+")) col += "+";
    if (parts.length) lines.push("Cost: " + parts.join(" and ") + (s.stack > 1 ? " for " + s.stack : "") + ".");
    if (s.list.length) {
      counts.sold++;
      const shown = s.list.slice(0, 2).map(vendorText);
      for (const v of s.list.slice(0, 2)) if (!v.zone) noZone.add(v.npc + " " + v.name);
      lines.push("Sold by " + shown.join("; ") + (s.list.length > 2 ? ` and ${s.list.length - 2} more` : "") + ".");
    } else if (s.source && s.source.kind === "quest") {
      counts.quest++;
      lines.push("Quest reward: " + s.source.text + ".");
      col = col || "Quest";
    } else if (s.source) {
      counts.drop++;
      lines.push("Dropped by " + s.source.text + ".");
      col = col || "Drop";
    } else {
      counts.unknown++;
      lines.push("No seller or source known yet.");
    }
    return { col: col.replace(/[,:]/g, ""), tip: lines.join("\n"), side: s.side };
  };
  return { info, lookup, counts, noZone };
}

function main(build) {
  const g = gather(build);
  const seller = makeSeller(g);
  const { items, rep } = g;
  const { info, counts, noZone } = makeInfo(g, seller);

  // ---- rows: faction -> rank -> [item]
  const byFaction = new Map();
  const skipped = { pvp: 0, other: 0, test: 0 };
  for (const [id, r] of rep) {
    if (SKIP_ITEMS.has(id)) { skipped.test++; continue; }
    for (const x of r.list) {
      if (PVP_FACTIONS.has(x.name)) { skipped.pvp++; continue; }
      if (SKIP_FACTIONS.has(x.name)) { skipped.other++; continue; }
      if (x.rank < 3 || x.rank > 7) throw new Error(`item ${id}: standing ${x.rank} is outside Neutral to Exalted`);
      if (!SECTIONS.some((s) => s[1].includes(x.name))) throw new Error(`faction "${x.name}" has items (e.g. ${id}) but no section`);
      if (!byFaction.has(x.name)) byFaction.set(x.name, new Map());
      const ranks = byFaction.get(x.name);
      if (!ranks.has(x.rank)) ranks.set(x.rank, []);
      ranks.get(x.rank).push(id);
    }
  }

  // ---- an item's right column and tooltip
  const tips = {}, colOf = new Map(), flagOf = new Map();
  const needs = new Map();
  for (const [id, r] of rep) for (const x of r.list) {
    if (!needs.has(id)) needs.set(id, []);
    needs.get(id).push(`${RANKS[x.rank]} with ${x.name}`);
  }
  const itemInfo = (id) => {
    if (colOf.has(id)) return;
    const r = info(id, "Needs " + needs.get(id).join(" or ") + ".");
    tips[id] = r.tip;
    colOf.set(id, r.col);
    flagOf.set(id, r.side);
  };

  // ---- groups
  const quality = (id) => items.get(id).quality;
  const groups = [];
  const used = new Set();
  let nFactions = 0, nLists = 0, nEntries = 0;
  for (const [section, members] of SECTIONS) {
    const present = members.filter((m) => byFaction.has(m)).sort();
    if (!present.length) continue;
    groups.push({ head: section });
    for (const f of present) {
      const ranks = byFaction.get(f);
      nFactions++;
      const lists = [];
      const sellersSeen = new Map();
      for (const rank of [...ranks.keys()].sort((a, b) => a - b)) {
        const ids = ranks.get(rank).slice().sort((a, b) => quality(b) - quality(a) || items.get(a).name.localeCompare(items.get(b).name) || a - b);
        for (const id of ids) {
          itemInfo(id);
          used.add(id);
          nEntries++;
          for (const v of seller(id).list.slice(0, 1)) sellersSeen.set(vendorText(v), (sellersSeen.get(vendorText(v)) || 0) + 1);
        }
        nLists++;
        const str = ids.map((id) => `${id}:${colOf.get(id)}${flagOf.get(id) ? ":" + flagOf.get(id) : ""}`).join(",");
        lists.push({ name: RANKS[rank], tip: `Needs ${RANKS[rank]} with ${f}.`, items: str, n: ids.length });
      }
      const total = lists.reduce((a, l) => a + l.n, 0);
      const top = [...sellersSeen].sort((a, b) => b[1] - a[1]).slice(0, 3).map((x) => x[0]);
      const tip = `${f}: ${plural(total, "item", "items")}, ${RANKS[Math.min(...ranks.keys())]} to ${RANKS[Math.max(...ranks.keys())]}.` + (top.length ? "\nSold by " + top.join("; ") + "." : "");
      groups.push({ name: f, right: String(total), tip, lists });
    }
  }

  // ---- the Lua file
  const q = C.luaString;
  const mit = fs.readFileSync(path.join(g.P.SRC, "att", "_repo-root-LICENSE"), "utf8").replace(/\r/g, "").trim().split("\n");
  const L = [];
  L.push(`-- Loot Browser's Factions tab: GENERATED by tools/lootbrowser-data/gen-factions.js ${build} - do not edit by hand.`);
  L.push(g.fdb.line);
  L.push("-- Data from ForeverDB.net (https://foreverdb.net): the vendors, prices and standings its players recorded in WoW Forever (GPL-3.0 with an attribution term, NOTICE.txt).");
  L.push("-- Classic sellers, standings and quest rewards: cmangos classic-db Full_DB/ClassicDB_1_12_1_z2815 (vanilla 1.12 world db), GPL-3.0, credited to the cmangos project.");
  L.push("-- Forever's own vendors, token costs and zones: AllTheThings' Forever database (MIT License):");
  for (const l of mit) L.push(l ? "--   " + l : "--");
  L.push("-- Standings, prices and item names: Forever's ItemSparse and Item tables (wago.tools).");
  L.push("--");
  L.push("-- groups: a section header, or a faction { name, right (item count), tip, lists }; a list is one standing { name, tip, items }.");
  L.push("-- items: \"id:col[:flags]\", col = the short price (12g, 5s, or n and a word for a token cost; + when more is owed; Quest or Drop");
  L.push("-- when nothing sells it), flags a Alliance only, h Horde only. tips[id] = standing, cost and seller lines.");
  L.push("");
  L.push("local _, root = ...");
  L.push('local ns = root.Feature("lootbrowser")');
  L.push("");
  L.push("ns.TabData = ns.TabData or {}");
  L.push("ns.TabData.factions = {");
  L.push(`\tbuild = ${q(build)},`);
  L.push('\tlabel = "Factions",');
  L.push('\ttitle = "Factions",');
  L.push('\tcol = "Price",');
  L.push('\tcolTip = "The short price: gold, silver or copper, or a count and a word for a token cost. Hover an item for the full cost and who sells it.",');
  L.push('\tsearch = "Search factions and items",');
  L.push('\tnote = "Standings from Forever\'s item data; sellers and prices as players and the game data show them.",');
  L.push("\tcredits = {");
  L.push('\t\t"Data from ForeverDB.net (https://foreverdb.net): vendors, prices and standings its players recorded in Forever.",');
  L.push('\t\t"AllTheThings (MIT License): Forever\'s vendors, token costs and zones.",');
  L.push('\t\t"Classic sellers and quests: CMaNGOS classic-db (GPL-3.0).",');
  L.push("\t},");
  L.push("\tgroups = {");
  for (const gr of groups) {
    if (gr.head) { L.push(`\t\t{ head = ${q(gr.head)} },`); continue; }
    L.push(`\t\t{ name = ${q(gr.name)}, right = ${q(gr.right)}, tip = ${q(gr.tip)}, lists = {`);
    for (const l of gr.lists) L.push(`\t\t\t{ name = ${q(l.name)}, tip = ${q(l.tip)}, items = ${q(l.items)} },`);
    L.push("\t\t} },");
  }
  L.push("\t},");
  const ids = [...used].sort((a, b) => a - b);
  L.push("\titems = {");
  for (const id of ids) {
    const e = items.get(id);
    if (!e.name) throw new Error(`item ${id} has no name`);
    L.push(`\t\t[${id}] = ${q(qualityDigit(e.quality) + e.name)},`);
  }
  L.push("\t},");
  L.push("\ttips = {");
  for (const id of ids) L.push(`\t\t[${id}] = ${q(tips[id])},`);
  L.push("\t},");
  L.push("}");
  const out = path.join(g.P.FEATURE, "TabFactions.lua");
  fs.writeFileSync(out, L.join("\n") + "\n");
  console.log(`wrote ${out} (${(fs.statSync(out).size / 1024).toFixed(1)} KB)`);
  console.log(`${nFactions} factions, ${nLists} standings, ${nEntries} entries, ${ids.length} items; skipped (pvp factions ${skipped.pvp}, signposts ${skipped.other}, test items ${skipped.test})`);
  console.log("sources:", JSON.stringify(counts), "conflicts between sources:", g.conflicts.length);
  if (g.conflicts.length) console.log("  " + g.conflicts.slice(0, 10).join("\n  "));
  console.log("sellers without a zone:", noZone.size, [...noZone].slice(0, 15).join("; "));
}

// gen-pvp.js reuses the readers and the item text below
module.exports = { makeSeller, makeInfo, vendorText, plural, RANKS, FACTION_IDS, ATT_FACTIONS, ATT_RANKS, PVP_FACTIONS, prettyMap, readAtt, readFdb, readClassic, readCost, costNames, money, moneyShort, tableOf, childrenOf, attFiles, MAP_NAMES, sideOfRace, qualityDigit, word, gather };

if (require.main === module) {
  const build = process.argv[2];
  C.checkBuild(build, "gen-factions.js");
  main(build);
}
