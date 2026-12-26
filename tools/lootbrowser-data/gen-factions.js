// Loot Browser's Factions tab: GENERATED data for KroolWorldForever/Features/LootBrowser/TabFactions.lua.
//   node tools/lootbrowser-data/gen-factions.js 1.60.1.71309
// Items a reputation unlocks, by faction and standing, with who sells each and what it costs.
// See docs/features/lootbrowser-factions.md. Reads only local files (nothing is downloaded or run):
//   Forever's ItemSparse (MinFactionID, MinReputation, BuyPrice, AllowableRace) is the authority where it
//   names a standing; classic-db's item_template (requiredreputationfaction/rank) covers items the client
//   table lacks and rows that name none (the vendor still asks classic's: Alterac Valley's gear, 0.52.1);
//   AllTheThings' Forever db (MIT) gives Forever's own items, token costs, vendor places and the
//   content it has not opened (its commented-out raid and event files); ForeverDB (GPL-3.0 with an
//   attribution term) names factions and standings it has seen and the vendors, prices and stacks
//   players recorded; classic-db's npc_vendor, vendor templates and creature_template give the classic
//   sellers. The battleground factions are PvP's (gen-pvp.js, which reuses the readers exported here).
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
  AZEROTH_COMMERCE_AUTHORITY: "Azeroth Commerce Authority", DUROTAR_SUPPLY_AND_LOGISTICS: "Durotar Supply and Logistics",
};
const ATT_RANKS = { HATED: 0, HOSTILE: 1, UNFRIENDLY: 2, NEUTRAL: 3, FRIENDLY: 4, HONORED: 5, REVERED: 6, EXALTED: 7 };
// ATT's race names in the OnInit that lifts a vendor's standing for its own race (an unknown one throws).
const RACE_NAMES = { HUMAN: "Humans", DWARF: "Dwarves", GNOME: "Gnomes", NIGHTELF: "Night Elves", ORC: "Orcs", TROLL: "Trolls", UNDEAD: "Undead", TAUREN: "Tauren" };
// Factions whose reputation only content Forever has not opened gives (common.js CLOSED_MAPS names the place).
// Closed factions are common.js CLOSED_FACTIONS (id to name; each name must be FACTION_IDS'). The raid each one's
// reputation comes from, for the group's tooltip, is a map id in common.js CLOSED_MAPS.
const CLOSED_RAID = { 270: 309, 910: 531 };
const closedFactions = new Map();
for (const [id, name] of C.CLOSED_FACTIONS) {
  if (FACTION_IDS[id] !== name) throw new Error(`common.js CLOSED_FACTIONS: ${id} is ${FACTION_IDS[id]} here, not ${name}`);
  closedFactions.set(name, C.CLOSED_MAPS.get(CLOSED_RAID[id]) || "");
}

// The Naxxramas frost patterns and plans (Glacial, Polar, Icy Scale, Icebane): closed, as the crafts they teach need
// Frozen Runes (22682), which only Naxxramas gives. Ids by hand: the patterns from ATT's profession db (tailoring.lua,
// leatherworking.lua: listed with no seller), the Icebane plans from the client (ATT has only their spells,
// blacksmithing.lua and naxxramas.lua). The pieces they make are in ATT's "crafted items/06 - Added With
// Naxxramas.lua" and naxxramas.lua, both commented out, and classic-db names no seller. No other item on the tab
// has a source that asks for Frozen Runes. Each must be on the tab (a missing one throws). The list is common.js's
// (gen-upgrades leaves out the pieces they make).
const FROZEN_RUNE_PATTERNS = C.FROZEN_RUNE_PATTERNS;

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
// More of ATT's source lists: read only to know an item is live somewhere (a world drop, a holiday).
const ATT_MORE = ["world drops", "holidays", "promotions", "secrets"];

function attFiles(SRC, dirs) {
  const out = [];
  const walk = (d) => {
    for (const e of fs.readdirSync(d, { withFileTypes: true })) {
      const p = path.join(d, e.name);
      if (e.isDirectory()) walk(p);
      else if (p.endsWith(".lua")) out.push(p);
    }
  };
  for (const d of dirs || ATT_DIRS) if (fs.existsSync(path.join(SRC, "att", d))) walk(path.join(SRC, "att", d));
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
    else if (g && g.fn) kids.push(g); // groups = pvp({ ... }), bubbleDownClassicRep(...): walked as a node
  }
  // the other arguments: item lists, and wrappers such as cl(DRUID, bubbleDownSelf({ classes }, { items }))
  for (const a of n.args) {
    if (a && a.arr && a !== t) kids.push(...a.arr);
    else if (a && a.fn) kids.push(a);
  }
  return kids;
};

// ATT's named constants (.config/constants/currencies.lua: `MERCHANTS_FAVOR = 3402;`), which some costs use.
function readConstants(SRC) {
  const out = new Map();
  const f = path.join(SRC, "att", ".config", "constants", "currencies.lua");
  if (fs.existsSync(f)) for (const m of fs.readFileSync(f, "utf8").matchAll(/^([A-Z][A-Z0-9_]*)\s*=\s*(\d+);/gm)) out.set(m[1], +m[2]);
  return out;
}

// ATT's cost list -> [{ k: "i"|"c"|"g", id, n }]; consts names the ids written as constants.
function readCost(v, consts) {
  if (!v) return null;
  if (typeof v === "number") return [{ k: "g", id: 0, n: v }]; // a bare number is copper
  if (!v.arr) throw new Error("ATT cost not understood: " + JSON.stringify(v).slice(0, 100));
  return v.arr.map((c) => {
    if (c.arr && c.arr.length === 2 && c.arr[0] === "g") return { k: "g", id: 0, n: c.arr[1] }; // copper
    if (!c.arr || c.arr.length !== 3 || !["i", "c"].includes(c.arr[0])) throw new Error("ATT cost entry not understood: " + JSON.stringify(c).slice(0, 100));
    let id = c.arr[1];
    if (typeof id !== "number") {
      if (!consts || !consts.has(idOf(id))) throw new Error("ATT cost id not understood: " + JSON.stringify(id));
      id = consts.get(idOf(id));
    }
    return { k: c.arr[0], id, n: c.arr[2] };
  });
}

// A file of ATT's that parses to nothing is one it commented out whole: content Forever has not opened
// (its classic raids, world bosses and the closed events). Its title: "1.0 - molten core.lua" -> "Molten Core".
const closedTitle = (f) => path.basename(f, ".lua").replace(/^[\d.]+\s*-\s*/, "").replace(/\b\w/g, (x) => x.toUpperCase()).replace(/'S\b/g, "'s").replace(/\b(Of|The)\b/g, (x, w, at) => (at ? x.toLowerCase() : x));
// Comments out of Lua text, for a scan that only wants live ids (a `--` inside a string is rare in ATT's lists).
const uncomment = (s) => s.replace(/--\[(=*)\[[\s\S]*?\]\1\]/g, " ").replace(/--[^\n]*/g, " ");

// What ATT's Forever db says about vendors and reputation. Returns
//   items: [{ item, npc (vendor id or 0), vendor, cost, rep: [faction name, rank]|null, bubble (the rank came from
//     a bubbleDownClassicRep tier), exempt (a race the vendor asks no standing of), quest, zone, side, file, sym }]
//   npcZone: Map npc -> zone name, comments: Map "i<id>" | "n<id>" | "q<id>" -> the comment text after `-- `
//   factionSide: Map faction name -> "a"|"h" (its faction() node's races), consts (named ids)
//   closedItem(id) / closedQuest(id): the closed file's title when ATT lists it only there, else ""
//   nyi: Map item -> .nyi file name (ATT's not-yet-implemented lists), listed(id): ATT names the item anywhere
//   symStats: { lists, items, steps } vendor sym lists read, the items they add, each step's count
function readAtt(P) {
  const items = [];
  const npcZone = new Map();
  const comments = new Map();
  const factionSide = new Map();
  const consts = readConstants(P.SRC);
  const syms = []; // vendor nodes whose stock is a sym list: { npc, sym, zone, side, rep, exempt, file }
  const selectors = new Map(); // SymSelector name -> Map item -> { cost, header }
  const closedItems = new Map(), closedQuests = new Map(), liveQuests = new Set();
  const factionName = (f0, rel) => {
    const name = typeof f0 === "number" ? FACTION_IDS[f0] : ATT_FACTIONS[idOf(f0)];
    if (!name) throw new Error("ATT faction not named: " + JSON.stringify(f0) + " in " + rel);
    return name;
  };
  for (const f of attFiles(P.SRC)) {
    const text = fs.readFileSync(f, "utf8");
    for (const m of text.matchAll(/\b([inq])\((\d+)(?:,\s*\{)?\)?,?[ \t]*--[ \t]*(.+)/g)) {
      if (!comments.has(m[1] + m[2])) comments.set(m[1] + m[2], m[3].trim());
    }
    const rel = path.relative(path.join(P.SRC, "att"), f);
    const nodes = parse(text);
    if (!nodes.length) {
      for (const m of text.matchAll(/\bi\((\d+)/g)) if (!closedItems.has(+m[1])) closedItems.set(+m[1], closedTitle(f));
      for (const m of text.matchAll(/\bq\((\d+)/g)) if (!closedQuests.has(+m[1])) closedQuests.set(+m[1], closedTitle(f));
      continue;
    }
    const walk = (n, ctx) => {
      if (!n || !n.fn) return;
      const t = tableOf(n);
      const map = t ? t.map : {};
      const c = { ...ctx };
      const a0 = n.args[0];
      const where = (map.coord && map.coord.arr) || (map.coords && map.coords.arr && map.coords.arr[0] && map.coords.arr[0].arr);
      if (where) {
        const z = where.find((x) => idOf(x).startsWith("MAP."));
        if (z) c.zone = prettyMap(idOf(z));
      }
      if (map.races) {
        const r = idOf(map.races);
        if (r === "ALLIANCE_ONLY") c.side = "a";
        else if (r === "HORDE_ONLY") c.side = "h";
      }
      if (n.fn === "faction") {
        const name = typeof a0 === "number" ? FACTION_IDS[a0] : ATT_FACTIONS[idOf(a0)];
        if (name && (c.side === "a" || c.side === "h")) factionSide.set(name, c.side);
      }
      if (map.minReputation) {
        const [f0, r0] = map.minReputation.arr;
        const fname = factionName(f0, rel);
        let rank = ATT_RANKS[idOf(r0)];
        // NEUTRAL - 1 (a point under Neutral: Unfriendly), NEUTRAL + 1500 (points into Neutral: Neutral)
        const sub = r0 && r0.expr && r0.expr.match(/^\{"id":"([A-Z]+)"\}([-+])(\d+)$/);
        if (sub && ATT_RANKS[sub[1]] !== undefined) rank = ATT_RANKS[sub[1]] - (sub[2] === "-" ? 1 : 0);
        if (rank === undefined) throw new Error("ATT rank not understood: " + JSON.stringify(r0) + " in " + rel);
        c.rep = [fname, rank];
        c.bubble = false;
      }
      // `OnInit = [[function(t) if _.RaceIndex == ]] .. HUMAN .. [[ then t.minReputation = nil; ...`: the vendor's own race needs no standing
      if (map.OnInit && /minReputation = nil/.test(JSON.stringify(map.OnInit))) {
        const r = JSON.stringify(map.OnInit).match(/RaceIndex == [^A-Z]*([A-Z]+)/);
        if (!r || !RACE_NAMES[r[1]]) throw new Error("ATT OnInit race not understood in " + rel + ": " + JSON.stringify(map.OnInit).slice(0, 120));
        c.exempt = RACE_NAMES[r[1]];
      }
      if (map.symselector) c.sel = idOf(map.symselector).replace(/^SymSelector\./, "");
      if (n.fn === "n" && a0 && typeof a0 === "object" && a0.id && a0.id !== "VENDORS") c.header = a0.id;
      if (n.fn === "n" && idOf(a0) === "VENDORS") c.inVendors = true;
      if (n.fn === "n" && typeof a0 === "number") {
        c.npc = a0;
        if (c.zone) npcZone.set(a0, c.zone);
        if (map.sym && c.inVendors) syms.push({ npc: a0, sym: map.sym, zone: c.zone || "", side: c.side || "", rep: c.rep || null, bubble: !!c.bubble, exempt: c.exempt || "", file: rel });
      }
      if (n.fn === "q" && typeof a0 === "number") {
        c.quest = a0;
        liveQuests.add(a0);
      }
      if (n.fn === "i" && typeof a0 === "number") {
        const cost = readCost(map.cost, consts);
        items.push({ item: a0, npc: c.inVendors ? c.npc || 0 : 0, vendor: !!(c.inVendors && c.npc), cost, rep: c.rep || null, bubble: !!c.bubble, exempt: c.exempt || "", quest: c.quest || 0, zone: c.zone || "", side: c.side || "", file: rel, header: c.header || "" });
        if (c.sel) {
          if (!selectors.has(c.sel)) selectors.set(c.sel, new Map());
          selectors.get(c.sel).set(a0, { cost, header: c.header || "", rep: c.rep || null, bubble: !!c.bubble, exempt: c.exempt || "" });
        }
        // an item inside an item (a recipe under its source, a bonus) is not sold by the same vendor
        c.npc = 0;
        c.inVendors = false;
        c.rep = null;
        c.exempt = "";
        c.quest = 0;
      }
      // bubbleDownClassicRep(FACTION, { { Neutral... }, { Friendly... }, { Honored... }, { Revered... }, { Exalted... } })
      if (n.fn === "bubbleDownClassicRep") {
        const fname = factionName(a0, rel);
        const tiers = n.args[1] && n.args[1].arr;
        if (!tiers || tiers.length > 5 || tiers.some((x) => !x || !x.arr)) throw new Error("ATT bubbleDownClassicRep not understood in " + rel);
        tiers.forEach((tier, k) => {
          for (const kid of tier.arr) walk(kid, { ...c, rep: [fname, 3 + k], bubble: true });
        });
        return;
      }
      for (const k of childrenOf(n)) walk(k, c);
    };
    for (const t of nodes) walk(t, {});
  }

  // A vendor's sym list: the stock ATT copies from elsewhere. The steps, as ATT's own resolver runs them
  // (src/Modules/Symlink.lua in github.com/ATTWoWAddon/AllTheThings):
  //   SymSelector.select("NAME") and { "select", "symselector", SymSelector.A, SymSelector.B, ... }: the items under
  //     the nodes marked `symselector = SymSelector.NAME` (zones/common vendor items.lua has the VENDOR_* ones);
  //   { "select", "itemID", ... }: those items; { "select", "npcID", n } and { "sub", "common_vendor", n } (ATT's
  //     subroutine: select npcID n, then pop): vendor n's stock, its own items and its sym list;
  //   { "find" | "exclude", "headerID", H }, { "exclude", "itemID", ... }: filters; { "pop" }: opens the selection
  //     (the items under a selected vendor or header are already what is read); { "isnt", "questID" }: drops
  //     quests from the selection (it holds only items here).
  // A copied item keeps what its source asks (cost, standing); the copying vendor's own standing applies where
  // the source names none. Any other step throws.
  const explicit = new Map(); // npc -> Map(item -> { cost, header, rep, bubble, exempt }) it lists itself
  for (const a of items) if (a.vendor) {
    if (!explicit.has(a.npc)) explicit.set(a.npc, new Map());
    if (!explicit.get(a.npc).has(a.item)) explicit.get(a.npc).set(a.item, { cost: a.cost, header: a.header, rep: a.rep, bubble: a.bubble, exempt: a.exempt });
  }
  const anySel = new Map();
  for (const m of selectors.values()) for (const [id, e] of m) if (!anySel.has(id)) anySel.set(id, e);
  const symOf = new Map();
  for (const s of syms) if (!symOf.has(s.npc)) symOf.set(s.npc, s);
  const resolved = new Map();
  const symSteps = {};
  const selector = (name, npc) => {
    const m = selectors.get(name);
    if (!m) throw new Error(`ATT sym list of npc ${npc} selects ${name}, which no node is marked with`);
    return m;
  };
  const resolve = (npc, seen) => {
    if (resolved.has(npc)) return resolved.get(npc);
    if (seen.has(npc)) throw new Error("ATT sym lists loop at npc " + npc);
    seen.add(npc);
    let set = new Map();
    for (const [id, e] of explicit.get(npc) || []) set.set(id, e);
    const s = symOf.get(npc);
    const own = new Map(set); // what the vendor lists itself is kept whatever its sym list filters
    set = new Map();
    const copyNpc = (other) => {
      for (const [id, e] of resolve(other, seen)) set.set(id, e);
    };
    for (const op of (s && s.sym.arr) || []) {
      const a = op && op.arr;
      const step = op && op.fn ? op.fn : a ? a.slice(0, 2).map(String).join(" ") : "?";
      symSteps[step] = (symSteps[step] || 0) + 1;
      if (op && op.fn === "SymSelector.select") for (const [id, e] of selector(op.args[0], npc)) set.set(id, e);
      else if (!a || typeof a[0] !== "string") throw new Error(`ATT sym step not understood (npc ${npc}): ${JSON.stringify(op)}`);
      else if (a[0] === "pop") continue;
      else if (a[0] === "isnt" && a[1] === "questID" && a.length === 2) continue;
      else if (a[0] === "select" && a[1] === "symselector") {
        for (const x of a.slice(2)) for (const [id, e] of selector(idOf(x).replace(/^SymSelector\./, ""), npc)) set.set(id, e);
      } else if (a[0] === "select" && a[1] === "itemID") for (const id of a.slice(2)) set.set(id, anySel.get(id) || { cost: null, header: "" });
      else if (a[0] === "select" && a[1] === "npcID") for (const other of a.slice(2)) copyNpc(other);
      else if (a[0] === "sub" && a[1] === "common_vendor" && a.length === 3) copyNpc(a[2]);
      else if (a[0] === "exclude" && a[1] === "headerID") { for (const [id, e] of set) if (e.header === idOf(a[2])) set.delete(id); }
      else if (a[0] === "find" && a[1] === "headerID") set = new Map([...set].filter(([, e]) => e.header === idOf(a[2])));
      else if (a[0] === "exclude" && a[1] === "itemID") for (const id of a.slice(2)) set.delete(id);
      else throw new Error(`ATT sym step not understood (npc ${npc}): ${JSON.stringify(op)}`);
    }
    for (const [id, e] of own) set.set(id, e);
    resolved.set(npc, set);
    seen.delete(npc);
    return set;
  };
  const symStats = { lists: 0, items: 0, steps: symSteps };
  for (const s of symOf.values()) {
    const set = resolve(s.npc, new Set());
    symStats.lists++;
    for (const [id, e] of set) {
      if (explicit.has(s.npc) && explicit.get(s.npc).has(id)) continue;
      items.push({ item: id, npc: s.npc, vendor: true, cost: e.cost, rep: e.rep || s.rep, bubble: e.rep ? !!e.bubble : s.bubble, exempt: e.exempt || s.exempt, quest: 0, zone: s.zone, side: s.side, file: s.file, sym: true, header: e.header || "" });
      symStats.items++;
    }
  }

  // Live anywhere in ATT's source lists (the files walked above, and world drops, holidays...)
  const live = new Set(items.map((a) => a.item));
  for (const f of attFiles(P.SRC, ATT_MORE)) for (const m of uncomment(fs.readFileSync(f, "utf8")).matchAll(/\bi\((\d+)/g)) live.add(+m[1]);
  // ATT's not-yet-implemented lists
  const nyi = new Map();
  const nyiDir = path.join(P.SRC, "att", ".nyi");
  if (fs.existsSync(nyiDir)) for (const f of fs.readdirSync(nyiDir)) if (f.endsWith(".lua")) for (const m of fs.readFileSync(path.join(nyiDir, f), "utf8").matchAll(/\bi\((\d+)/g)) if (!nyi.has(+m[1])) nyi.set(+m[1], f);
  const closedItem = (id) => (live.has(id) ? "" : closedItems.get(id) || "");
  const closedQuest = (id) => (liveQuests.has(id) ? "" : closedQuests.get(id) || "");
  const listed = (id) => live.has(id) || closedItems.has(id) || nyi.has(id);
  return { items, npcZone, comments, factionSide, consts, closedItem, closedQuest, nyi, listed, symStats, closedTitles: [...new Set(closedItems.values())].sort() };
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
  const dropInfo = new Map(); // item -> { name, classic (1: classic drop data), sources (how many creatures drop it) }
  const isNew = new Set(); // items ForeverDB marks new in Forever (n)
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
      // d<source>~<chance x10>~<classic>~<sources>~<chance x100>
      const d = part.match(/^d([^~]+)~/);
      if (d) drop.set(+m[1], d[1]);
      const dd = part.match(/^d([^~]+)~\d*~(\d)~(\d+)/);
      if (dd) dropInfo.set(+m[1], { name: dd[1], classic: +dd[2], sources: +dd[3] });
      if (part === "n") isNew.add(+m[1]);
      const v = part.match(/^v(\d+)~([^~]*)~([^~]*)~\d$/);
      if (v) vend.set(+m[1], { n: +v[1], name: v[2], zone: v[3] });
    }
  }
  const npcs = new Map(); // id -> { name, title, map, side, seen (1: seen in Forever; else a classic place) }
  for (const m of facts(npcText, "npcs").matchAll(/\[(\d+)\]=\{"((?:[^"\\]|\\.)*)","((?:[^"\\]|\\.)*)",(\d+),[\d.]+,[\d.]+,"([AH]?)",(\d)\}/g)) {
    npcs.set(+m[1], { name: m[2].replace(/\\(.)/g, "$1"), title: m[3].replace(/\\(.)/g, "$1"), map: +m[4], side: m[5].toLowerCase(), seen: +m[6] });
  }
  const sold = new Map(); // item -> [{ npc, price, stack, stock }]: stock 0 is an endless supply
  for (const m of facts(npcText, "sold").matchAll(/\[(\d+)\]=\{([\d,]*)\}/g)) {
    const a = m[2].split(",").map(Number);
    if (a.length % 4) throw new Error("ForeverDB ns.sold row not in fours: " + m[1]);
    const list = [];
    for (let i = 0; i < a.length; i += 4) list.push({ npc: a[i], price: a[i + 1], stack: a[i + 2] || 1, stock: a[i + 3] });
    sold.set(+m[1], list);
  }
  if (!npcs.size || !sold.size || !rep.size) throw new Error("ForeverDB: Items.lua or NPCs.lua has a shape this reader does not know");
  return { line, rep, vend, quest, drop, dropInfo, isNew, npcs, sold };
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

// A token's last word, at most 5 letters, so "1200 Favor+" (11 characters) is the widest a cost column gets.
const word = (name) => {
  const w = name.split(/\s+/).pop().replace(/[^A-Za-z0-9']/g, "");
  return w.length > 5 ? w.slice(0, 5) : w;
};
// A token count for the column: 1200, else 12k (at most 4 characters up to 999k).
const count = (n) => (n < 10000 ? String(n) : Math.round(n / 1000) + "k");
// A sentence's full stop, unless it already ends in one ("Avast Ye, Admiral!").
const sentence = (s) => (/[.!?]$/.test(s) ? s : s + ".");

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
  // classic-db's item_template standing applies even where Forever's client row names none. Those rows (Alterac
  // Valley's gear, the Mantles of the Dawn, the Furbolg Medicine Pouch) carry no faction and no standing, yet
  // Forever's vendor still asks classic's: Don Julio's Band needs Exalted with Stormpike Guard (the owner, in game,
  // 2026-12-17). 0.43.0 to 0.52.0 read the empty row as "none" and listed 51 such items under Any Standing.
  // ATT's coarse bubbleDownClassicRep tiers on a classic item with an empty row are still skipped: classic-db's
  // own standing is the finer one. ATT's minReputation on a vendor (a city's mounts), its tiers on Forever's own
  // items (the trade factions' recipes: the vendor asks the standing, the item does not) and ForeverDB's facts apply.
  // classicOnly: item -> the classic standing the client row does not name (counted in the log).
  const clientNone = (id) => {
    const e = items.get(id);
    return !!(e && e.sparse && !+e.sparse[iF] && !+e.sparse[iR]);
  };
  const classicOnly = new Map();
  for (const [id, r] of cl.rep) {
    if (clientNone(id)) classicOnly.set(id, { name: named(r.faction, "classic-db " + id), rank: r.rank });
    offer(id, named(r.faction, "classic-db " + id), r.rank, "classic");
  }
  // A vendor's standing (ATT's minReputation or tier on the vendor) makes an item a reputation item only when
  // every vendor ATT lists for it asks a standing: Timbermaw's innkeeper wants Honored, but its water is sold by
  // dozens who do not. (A classic-only seller does not count: nothing says what Forever asks there.)
  const gated = new Map(), attSellers = new Map(); // item -> Set(npc): the vendors ATT gives a standing for it, all ATT's vendors of it
  for (const a of att.items) if (a.vendor) {
    if (!attSellers.has(a.item)) attSellers.set(a.item, new Set());
    attSellers.get(a.item).add(a.npc);
    if (!a.rep) continue;
    if (!gated.has(a.item)) gated.set(a.item, new Set());
    gated.get(a.item).add(a.npc);
  }
  const openSeller = (id) => {
    const g0 = gated.get(id) || new Set();
    return [...(attSellers.get(id) || [])].some((npc) => !g0.has(npc));
  };
  let notGated = 0;
  const openCache = new Map();
  for (const a of att.items) {
    if (!a.rep || (a.bubble && clientNone(a.item) && cl.extra.has(a.item))) continue;
    if (a.vendor) {
      if (!openCache.has(a.item)) openCache.set(a.item, openSeller(a.item));
      if (openCache.get(a.item)) { notGated++; continue; }
    }
    offer(a.item, a.rep[0], a.rep[1], "att");
  }
  for (const [id, r] of fdb.rep) {
    if (!known.has(r.name)) throw new Error(`ForeverDB names faction "${r.name}" (item ${id}), which this generator does not know`);
    offer(id, r.name, r.rank, "foreverdb");
  }
  // ForeverDB's names double-check the id table: the same item must read the same faction
  for (const [id, r] of fdb.rep) {
    const x = rep.get(id);
    if (x && x.src !== "foreverdb" && !x.list.some((y) => y.name === r.name)) throw new Error(`item ${id}: ${x.src} says ${x.list[0].name}, ForeverDB says ${r.name}`);
  }
  return { P, items, cl, att, fdb, rep, conflicts, classicOnly, notGated, iF, iR, iB, iS };
}

// Who sells an item and for what. seller(id) -> {
//   list: [{ npc, name, title, zone, side, forever, att, cost, copper, repFaction }], Forever's vendors first,
//   cost: [ATT token cost]|null, copper (the price for `stack`), stack, perVendor (ATT's vendors ask different
//   costs), seen: { copper, stack }|null (what ForeverDB saw a Forever vendor charge, when it is not the client's
//   price), side ("a"/"h"/""), source (no seller: { kind: "quest", text, quest } | { kind: "drop", text, sources,
//   classic }), closed (the title of the closed content that is its only source, else "") }.
// A vendor is Forever's (forever) when ATT's Forever data lists it for the item (a vendor node or its sym list) or
// ForeverDB saw it in Forever; else it is a classic vendor (classic-db, or ForeverDB's classic place). The price is
// the client's BuyPrice, else what ForeverDB saw, else classic-db's; token costs from ATT.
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
  // ATT's comment: `-- Gorhak <Magram Clan Quartermaster>`, `-- Jorek Ironside <...> [CATA+] / Jekyll Flandring <...>`
  const attName = (npc) => {
    let t = att.comments.get("n" + npc) || "";
    if (t.includes(" / ")) t = t.split(" / ").pop();
    const m = t.replace(/\s*\[[^\]]*\]/g, "").trim().match(/^([^<]+?)\s*(?:<([^>]*)>)?\s*$/);
    return m ? { name: m[1], title: m[2] || "" } : { name: "", title: "" };
  };
  const describe = (npc) => {
    const f = fdb.npcs.get(npc), c = cl.creatures.get(npc), a = attName(npc);
    const fname = f && !/^NPC \d+$/.test(f.name) ? f.name : ""; // ForeverDB's placeholder for an unnamed NPC
    const ctitle = c && c.title !== "NULL" ? c.title : ""; // classic-db's empty subname
    const name = fname || (c && c.name) || a.name;
    const title = (fname && f.title) || ctitle || a.title;
    if (!name) throw new Error("vendor " + npc + " has no name in any source");
    const zone = zoneOf(npc) || VENDOR_ZONES[npc] || "";
    return { npc, name, title, zone, side: (f && f.side) || "", seen: !!(f && f.seen) };
  };
  // An ATT cost as { cost: [tokens]|null, copper }: tokens, with gold when ATT lists "g" (the client's BuyPrice is
  // the item's base price, which an item bought with tokens does not pay).
  const split = (c, base) => {
    const tokens = c.filter((x) => x.k !== "g");
    const gold = c.filter((x) => x.k === "g").reduce((s, x) => s + x.n, 0);
    return { cost: tokens.length ? tokens : null, copper: gold || (tokens.length ? 0 : base) };
  };
  const sellerCache = new Map();
  const seller = (id) => {
    if (sellerCache.has(id)) return sellerCache.get(id);
    const attv = attBy.get(id) || [];
    const ids = new Map(); // npc -> order: ATT's vendors, ForeverDB's seen ones, then the classic ones
    for (const a of attv) if (!ids.has(a.npc)) ids.set(a.npc, 0);
    for (const s of fdb.sold.get(id) || []) if (!ids.has(s.npc)) ids.set(s.npc, (fdb.npcs.get(s.npc) || {}).seen ? 1 : 2);
    for (const npc of [...(cl.sellers.get(id) || [])].sort((x, y) => x - y)) if (!ids.has(npc)) ids.set(npc, 3);
    const e = items.get(id);
    const x = cl.extra.get(id);
    const fs0 = (fdb.sold.get(id) || [])[0];
    let copper = 0, stack = 1, client = false;
    if (e && e.sparse && +e.sparse[iB]) { copper = +e.sparse[iB]; stack = +e.sparse[iS] || 1; client = true; }
    else if (fs0 && fs0.price) { copper = fs0.price; stack = fs0.stack; }
    else if (x && x.buyprice) { copper = x.buyprice; stack = x.buycount; }
    const list = [...ids].sort((p, q) => p[1] - q[1]).map(([npc, order]) => {
      const d = describe(npc);
      const mine = attv.filter((a) => a.npc === npc);
      const aside = mine.find((a) => a.side);
      if (aside && !d.side) d.side = aside.side;
      d.att = mine.length > 0;
      d.forever = order <= 1;
      const costed = mine.find((a) => a.cost);
      const own = costed ? split(costed.cost, copper) : { cost: null, copper };
      d.cost = own.cost;
      d.copper = own.copper;
      d.costed = !!costed;
      d.repFaction = (mine.find((a) => a.rep) || { rep: [""] }).rep[0];
      return d;
    });
    const costedV = list.filter((v) => v.costed);
    const main = costedV[0] || null;
    const cost = main ? main.cost : null;
    if (main) copper = main.copper;
    const sig = (v) => JSON.stringify([v.cost, v.copper]);
    const perVendor = new Set(costedV.map(sig)).size > 1;
    // what a Forever vendor was seen charging, when the client's price is what the tab shows and it differs
    let seen = null;
    if (client && !main) {
      for (const s of fdb.sold.get(id) || []) {
        const n = fdb.npcs.get(s.npc);
        if (n && n.seen && s.price) {
          if (s.price * stack !== copper * (s.stack || 1)) seen = { copper: s.price, stack: s.stack || 1 };
          break;
        }
      }
    }
    let side = x ? sideOfRace(x.race) : "";
    if (!side) {
      const sides = new Set(list.map((s) => s.side));
      if (sides.size === 1 && !sides.has("")) side = [...sides][0];
    }
    // no seller: the quest that rewards it, else the creature that drops it (ATT, classic-db, ForeverDB)
    let source = null, closed = "";
    if (!list.length) {
      const aq = (att.items.find((a) => a.item === id && a.quest) || {}).quest;
      const cq = (cl.rewardOf.get(id) || [])[0];
      const di = fdb.dropInfo.get(id);
      if (aq && att.comments.get("q" + aq)) source = { kind: "quest", text: att.comments.get("q" + aq), quest: aq };
      else if (cq) source = { kind: "quest", text: cl.quests.get(cq), quest: cq };
      else if (fdb.quest.get(id)) source = { kind: "quest", text: fdb.quest.get(id), quest: 0 };
      else if (fdb.drop.get(id)) source = { kind: "drop", text: fdb.drop.get(id), sources: di ? di.sources : 1, classic: di ? di.classic : 0 };
      // closed: ATT lists the item (or the quest that gives it) only in content it has not opened, or its one
      // source is a closed world boss
      closed = att.closedItem(id) || (source && source.quest ? att.closedQuest(source.quest) : "");
      if (!closed && source && source.kind === "drop" && source.sources <= 1 && [...C.CLOSED_NPCS.values()].includes(source.text)) closed = source.text;
      if (!closed && !source && FROZEN_RUNE_PATTERNS.has(id)) closed = "Naxxramas";
    }
    const out = { list, cost, copper, stack, perVendor, seen, side, source, closed };
    sellerCache.set(id, out);
    return out;
  };
  seller.describe = describe;
  return seller;
}

// Left out of both tabs: a client-table leftover. No seller, quest or drop in any source, unknown to classic-db
// and to ATT (live, closed or not yet implemented), and not one ForeverDB marks new in Forever: the Season of
// Discovery items the client carries, a "Tabard Project" test item.
const isLeftover = (g, seller, id) => {
  const s = seller(id);
  return !s.list.length && !s.source && !g.cl.extra.has(id) && !g.att.listed(id) && !g.fdb.isNew.has(id);
};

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

// An item's right column and tooltip lines: info(id, first, faction) -> { col, tip, side, closed }.
// `first` is the tooltip's first line (what the item needs); the price, the sellers or the source follow. The tip
// does not depend on `faction`; the column does where ATT's vendors ask different costs (the centaur clans' own
// quartermaster asks fewer totems): it is the cost at the vendor of that faction.
function makeInfo(g, seller) {
  const { items } = g;
  const names = costNames(g.P);
  const lookup = (k, id) => {
    if (k === "i" && items.get(id) && items.get(id).name) return items.get(id).name;
    const n = names.get(k + id);
    if (!n) throw new Error(`cost ${k} ${id} has no name`);
    return n;
  };
  const noZone = new Set(), counts = { sold: 0, classicOnly: 0, quest: 0, drop: 0, unknown: 0, tokens: 0, priced: 0, free: 0, seenPrice: 0, perVendor: 0, closed: 0, closedOnly: 0 };
  const counted = new Set();
  const costText = (cost, copper, stack) => {
    const parts = (cost || []).map((c) => `${c.n} ${lookup(c.k, c.id)}`);
    if (copper) parts.push(money(copper));
    return parts.length ? parts.join(" and ") + (stack > 1 && !cost ? " for " + stack : "") : "";
  };
  const colText = (cost, copper) => {
    let col = "";
    if (cost) col = `${count(cost[0].n)} ${word(lookup(cost[0].k, cost[0].id))}`;
    if (copper) col = col ? col + "+" : moneyShort(copper);
    if (cost && cost.length > 1 && !col.endsWith("+")) col += "+";
    return col;
  };
  const sellerLine = (vs, lead) => lead + vs.slice(0, 2).map(vendorText).join("; ") + (vs.length > 2 ? ` and ${vs.length - 2} more` : "") + ".";
  const info = (id, first, faction) => {
    const s = seller(id);
    const once = !counted.has(id);
    counted.add(id);
    const lines = first ? [first] : [];
    let col = "";
    const forever = s.list.filter((v) => v.forever), classic = s.list.filter((v) => !v.forever);
    if (s.list.length) {
      // a price only where somebody sells it: a quest reward's BuyPrice is not what anyone pays
      const at = (s.perVendor && faction && s.list.find((v) => v.costed && v.repFaction === faction)) || null;
      col = at ? colText(at.cost, at.copper) : colText(s.cost, s.copper);
      if (s.perVendor) {
        // each of ATT's vendors with its own cost, then any other Forever vendor
        const costedV = s.list.filter((v) => v.costed);
        for (const v of costedV) lines.push(`Cost: ${costText(v.cost, v.copper, s.stack)} at ${vendorText(v)}.`);
        const rest = forever.filter((v) => !v.costed);
        if (rest.length) lines.push(sellerLine(rest, "Also sold by "));
      } else {
        const text = costText(s.cost, s.copper, s.stack);
        lines.push(text ? "Cost: " + text + "." : "No price known yet.");
        if (s.seen) lines.push(`Seen sold for ${money(s.seen.copper)}${s.seen.stack > 1 ? " for " + s.seen.stack : ""} in Forever.`);
        if (forever.length) lines.push(sellerLine(forever, "Sold by "));
        else lines.push(sellerLine(classic, "Classic vendor: "));
      }
      for (const v of s.list.slice(0, 2)) if (!v.zone) noZone.add(v.npc + " " + v.name);
      if (once) {
        counts.sold++;
        if (!forever.length) counts.classicOnly++;
        if (s.cost) counts.tokens++;
        else if (s.copper) counts.priced++;
        else counts.free++;
        if (s.seen) counts.seenPrice++;
        if (s.perVendor) counts.perVendor++;
      }
    } else if (s.source && s.source.kind === "quest") {
      if (once) counts.quest++;
      lines.push(sentence("Quest reward: " + s.source.text));
      col = "Quest";
    } else if (s.source) {
      if (once) counts.drop++;
      const more = s.source.sources > 1 ? ` and ${plural(s.source.sources - 1, "other", "others")}` : "";
      lines.push(sentence(`Dropped by ${s.source.text}${more}${s.source.classic ? " (classic drop data)" : ""}`));
      col = "Drop";
    } else if (s.closed) {
      if (once) counts.closedOnly++;
      lines.push(FROZEN_RUNE_PATTERNS.has(id) ? "From Naxxramas: the crafts it teaches need Frozen Runes." : `From ${s.closed}.`);
    } else {
      if (once) counts.unknown++;
      lines.push("No seller or source known yet.");
    }
    if (s.closed && once) counts.closed++;
    return { col: col.replace(/[,:]/g, ""), tip: lines.join("\n"), side: s.side, closed: !!s.closed };
  };
  return { info, lookup, counts, noZone, colText, costText };
}

function main(build) {
  const g = gather(build);
  const seller = makeSeller(g);
  const { items, rep, att, fdb, cl } = g;
  const { info, counts, noZone } = makeInfo(g, seller);

  const leftover = (id) => isLeftover(g, seller, id);

  // ---- rows: faction -> rank -> [item]
  const byFaction = new Map();
  const skipped = { pvp: 0, other: 0, test: 0, leftover: 0 };
  const leftovers = [];
  for (const [id, r] of rep) {
    if (SKIP_ITEMS.has(id)) { skipped.test++; continue; }
    if (leftover(id)) {
      skipped.leftover++;
      leftovers.push(id);
      continue;
    }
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

  // ---- an item's tooltip (once) and its column under each faction
  const tips = {}, flagOf = new Map(), closedOf = new Map();
  const needs = new Map();
  for (const [id, r] of rep) for (const x of r.list) {
    if (!needs.has(id)) needs.set(id, []);
    needs.get(id).push(`${RANKS[x.rank]} with ${x.name}`);
  }
  // the race a vendor asks no standing of (ATT's OnInit): item -> Set(race)
  const exempt = new Map();
  for (const a of att.items) if (a.exempt && a.rep) {
    if (!exempt.has(a.item)) exempt.set(a.item, new Set());
    exempt.get(a.item).add(a.exempt);
  }
  const itemInfo = (id, faction) => {
    let first = "Needs " + needs.get(id).join(" or ") + ".";
    if (exempt.has(id)) {
      const races = [...exempt.get(id)].sort();
      first += `\n${races.join(" and ")} need no standing.`;
    }
    const r = info(id, first, faction);
    if (!(id in tips)) {
      tips[id] = r.tip;
      flagOf.set(id, r.side);
      closedOf.set(id, r.closed);
    }
    return r.col;
  };

  // a faction's side: its faction() node's races in ATT, else the one side every vendor ATT gates on it serves
  const vendorSides = new Map();
  for (const a of att.items) if (a.vendor && a.rep) {
    if (!vendorSides.has(a.rep[0])) vendorSides.set(a.rep[0], new Set());
    vendorSides.get(a.rep[0]).add(a.side || "");
  }
  const sideOfFaction = (f) => {
    if (att.factionSide.has(f)) return att.factionSide.get(f);
    const s = vendorSides.get(f);
    return s && s.size === 1 && !s.has("") ? [...s][0] : "";
  };

  // ---- groups
  const quality = (id) => items.get(id).quality;
  const groups = [];
  const used = new Set();
  const sideClash = [];
  let nFactions = 0, nLists = 0, nEntries = 0, nClosedLists = 0, nClosedEntries = 0;
  for (const [section, members] of SECTIONS) {
    const present = members.filter((m) => byFaction.has(m)).sort();
    if (!present.length) continue;
    groups.push({ head: section });
    for (const f of present) {
      const ranks = byFaction.get(f);
      nFactions++;
      const fside = sideOfFaction(f); // a faction only one side can join
      const closedFaction = closedFactions.has(f);
      const lists = [];
      const sellersSeen = new Map();
      for (const rank of [...ranks.keys()].sort((a, b) => a - b)) {
        const ids = ranks.get(rank).slice().sort((a, b) => quality(b) - quality(a) || items.get(a).name.localeCompare(items.get(b).name) || a - b);
        const entries = [];
        for (const id of ids) {
          const col = itemInfo(id, f);
          used.add(id);
          nEntries++;
          // the item's own side, else the faction's; a clash is logged and the item's own kept
          const own = flagOf.get(id);
          if (own && fside && own !== fside) sideClash.push(`${id} ${items.get(id).name} (${own}) under ${f} (${fside})`);
          const side = own || fside;
          const closed = !!closedFaction || closedOf.get(id);
          if (closed) nClosedEntries++;
          entries.push(`${id}:${col}${side || closed ? ":" + side + (closed ? "x" : "") : ""}`);
          // the group tip's vendors: Forever's, of this faction's side and (where ATT says) this faction's own
          const v = seller(id).list.find((x) => x.forever && (!fside || !x.side || x.side === fside) && (!x.repFaction || x.repFaction === f));
          if (v) sellersSeen.set(vendorText(v), (sellersSeen.get(vendorText(v)) || 0) + 1);
        }
        nLists++;
        const allClosed = ids.every((id) => closedFaction || closedOf.get(id));
        if (allClosed) nClosedLists++;
        lists.push({ name: RANKS[rank], tip: `Needs ${RANKS[rank]} with ${f}.`, items: entries.join(","), n: ids.length, closed: allClosed });
      }
      const total = lists.reduce((a, l) => a + l.n, 0);
      const lo = RANKS[Math.min(...ranks.keys())], hi = RANKS[Math.max(...ranks.keys())];
      const top = [...sellersSeen].sort((a, b) => b[1] - a[1]).slice(0, 3).map((x) => x[0]);
      let tip = `${f}: ${plural(total, "item", "items")}, ${lo === hi ? "all " + lo : lo + " to " + hi}.`;
      if (closedFaction) tip += closedFactions.get(f) ? `\nIts reputation comes from ${closedFactions.get(f)}.` : "\nIts reputation comes from a raid Forever has not opened.";
      if (top.length) tip += "\nSold by " + top.join("; ") + ".";
      groups.push({ name: f, right: String(total), tip, lists, closed: lists.every((l) => l.closed) });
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
  L.push("-- Forever's own vendors, token costs, zones and the content Forever has not opened: AllTheThings' Forever database (MIT License):");
  for (const l of mit) L.push(l ? "--   " + l : "--");
  L.push("-- Standings, prices and item names: Forever's ItemSparse and Item tables (wago.tools).");
  L.push("--");
  L.push("-- groups: a section header, or a faction { name, right (item count), closed, tip, lists }; a list is one standing { name, tip, closed, items }.");
  L.push("-- items: \"id:col[:flags]\", col = the short cost (12g, 5s, or a count and a word for a token cost; + when more is owed; Quest or");
  L.push("-- Drop when nothing sells it), flags a Alliance only, h Horde only, x its only source is content Forever has not opened.");
  L.push("-- closed = true: everything in it is such content. tips[id] = standing, cost and seller lines.");
  L.push("");
  L.push("local _, root = ...");
  L.push('local ns = root.Feature("lootbrowser")');
  L.push("");
  L.push("ns.TabData = ns.TabData or {}");
  L.push("ns.TabData.factions = {");
  L.push(`\tbuild = ${q(build)},`);
  L.push('\tlabel = "Factions",');
  L.push('\ttitle = "Factions",');
  L.push('\tcol = "Cost",');
  L.push('\tcolTip = "The short cost: gold, silver or copper, or a count and a word for a token cost. Hover an item for the full cost and who sells it.",');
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
    L.push(`\t\t{ name = ${q(gr.name)}, right = ${q(gr.right)},${gr.closed ? " closed = true," : ""} tip = ${q(gr.tip)}, lists = {`);
    for (const l of gr.lists) L.push(`\t\t\t{ name = ${q(l.name)}, tip = ${q(l.tip)},${l.closed ? " closed = true," : ""} items = ${q(l.items)} },`);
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
  for (const id of FROZEN_RUNE_PATTERNS) if (!used.has(id)) throw new Error(`FROZEN_RUNE_PATTERNS: ${id} is not on the tab`);
  console.log(`${nFactions} factions, ${nLists} standings, ${nEntries} entries, ${ids.length} items; closed: ${groups.filter((x) => x.closed).length} factions, ${nClosedLists} standings, ${nClosedEntries} entries`);
  console.log(`skipped: pvp factions ${skipped.pvp}, signposts ${skipped.other}, test items ${skipped.test}, client leftovers ${skipped.leftover}`);
  console.log(`vendor standings left out (other vendors sell the item without one): ${g.notGated}; standing from classic-db alone (the client row names none): ${g.classicOnly.size} items, ${[...g.classicOnly.keys()].filter((id) => !PVP_FACTIONS.has(g.classicOnly.get(id).name)).length} outside the battleground factions`);
  const bySrc = {};
  for (const id of ids) bySrc[rep.get(id).src] = (bySrc[rep.get(id).src] || 0) + 1;
  console.log("standing sources:", JSON.stringify(bySrc));
  console.log("sources:", JSON.stringify(counts), "conflicts between sources:", g.conflicts.length);
  if (g.conflicts.length) console.log("  " + g.conflicts.slice(0, 12).join("\n  "));
  console.log("ATT sym lists:", JSON.stringify(att.symStats), "closed ATT files:", att.closedTitles.join(", "));
  console.log("side clashes:", sideClash.length, sideClash.slice(0, 8).join("; "));
  console.log("leftovers:", leftovers.sort((a, b) => a - b).join(","));
  console.log("sellers without a zone:", noZone.size, [...noZone].slice(0, 15).join("; "));
}

// gen-pvp.js reuses the readers and the item text below
module.exports = { makeSeller, makeInfo, isLeftover, vendorText, plural, sentence, count, RANKS, FACTION_IDS, ATT_FACTIONS, ATT_RANKS, PVP_FACTIONS, prettyMap, readAtt, readFdb, readClassic, readCost, costNames, money, moneyShort, tableOf, childrenOf, attFiles, MAP_NAMES, sideOfRace, qualityDigit, word, gather };

if (require.main === module) {
  const build = process.argv[2];
  C.checkBuild(build, "gen-factions.js");
  main(build);
}
