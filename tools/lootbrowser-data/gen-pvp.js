// Loot Browser's PvP tab: GENERATED data for KroolWorldForever/Features/LootBrowser/TabPvP.lua.
//   node tools/lootbrowser-data/gen-pvp.js 1.60.1.71309
// What Forever's PvP gives: each battleground's reputation gear and the Premier gear its Mark of Honor buys,
// Premier PvP gear (honor points and marks) by side, and what the honor quartermasters sell besides (war mounts,
// standards, tabards, insignias). The classic rank gear is not here: ATT files it as never implemented, and
// Forever's quartermasters sell the Premier versions. See docs/features/lootbrowser-pvp.md. Local files only
// (nothing is downloaded or run); the readers are gen-factions.js's. Sources: AllTheThings' Forever db (pvp/,
// the quartermasters' vendor nodes), Forever's ItemSparse (MinFactionID, MinReputation, ItemSet), ForeverDB
// (vendors seen, prices), classic-db (sellers, classic honor ranks).
"use strict";
const fs = require("fs");
const path = require("path");
const C = require("./common");
const G = require("./gen-factions");
const { parse, idOf } = require("./luatext");

const BATTLEGROUNDS = [
  { name: "Warsong Gulch", file: "warsong gulch.lua", mark: 20558, a: "Silverwing Sentinels", h: "Warsong Outriders" },
  { name: "Arathi Basin", file: "arathi basin.lua", mark: 20559, a: "The League of Arathor", h: "The Defilers" },
  { name: "Alterac Valley", file: "alterac valley.lua", mark: 20560, a: "Stormpike Guard", h: "Frostwolf Clan" },
  { name: "Darkspear Islands", file: "darkspear islands.lua", mark: 274895, a: "Theramore Expeditionary Force", h: "Darkspear Raiders" },
];
const HONOR = 1792; // the currency id of Honor Points in ATT's costs
// The honor quartermasters other than the Premier armor and weapon ones: their stock (ATT's vendor nodes and sym
// lists) is the Quartermasters section. "Dapper" Danik Blackshaft in Alterac Mountains copies Biggins' stock (ATT's
// sym), so he shows as a second seller.
const QUARTERMASTERS = { a: [12781, 12783], h: [12793, 12796] }; // Biggins, Karter; Brave Stonehide, Raider Bork

const q = C.luaString;
const cap = (s) => s[0] + s.slice(1).toLowerCase();
const andList = (a) => (a.length < 2 ? a.join("") : a.slice(0, -1).join(", ") + " and " + a[a.length - 1]);

// Premier gear: ATT's pvp/premier gear.lua -> [{ id, side, list, cost, set }]
function readPremier(P) {
  const file = path.join(P.SRC, "att", "pvp", "premier gear.lua");
  const text = fs.readFileSync(file, "utf8");
  // "-- Rare set: Lieutenant Commander's Refuge" comments precede the items of a set
  const setOf = new Map();
  let cur = "";
  for (const l of text.split(/\r?\n/)) {
    const m = l.match(/^\s*--\s*(Epic|Rare) set:\s*(.+?)\s*$/);
    if (m) cur = `${m[1]} set: ${m[2]}`;
    const it = l.match(/^\s*i\((\d+)/);
    if (it && cur) setOf.set(+it[1], cur);
    if (/^\s*cl\(|^\s*n\(WEAPONS/.test(l)) cur = "";
  }
  const out = [];
  const walk = (n, ctx) => {
    if (!n || !n.fn) return;
    const t = G.tableOf(n);
    const map = t ? t.map : {};
    const c = { ...ctx };
    const a0 = n.args[0];
    const r = map.races ? idOf(map.races) : "";
    if (r === "ALLIANCE_ONLY") c.side = "a";
    else if (r === "HORDE_ONLY") c.side = "h";
    if (n.fn === "n" && idOf(a0) === "WEAPONS") c.list = "Weapons";
    if (n.fn === "cl") c.list = cap(idOf(a0));
    if (n.fn === "i" && typeof a0 === "number") {
      if (!c.side) throw new Error(`Premier item ${a0} is outside a side`);
      // items straight under a side (after its classes) are capes, insignias and Emboldened seals; main() checks their names
      out.push({ id: a0, side: c.side, list: c.list || "Accessories", cost: G.readCost(map.cost), set: setOf.get(a0) || "" });
      return;
    }
    for (const k of G.childrenOf(n)) walk(k, c);
  };
  for (const n of parse(text)) walk(n, {});
  return out;
}

// pvp/honor titles.lua: `pvprank(1, {	-- Private / Scout` -> { 1: ["Private", "Scout"] }
function readRankNames(P) {
  const text = fs.readFileSync(path.join(P.SRC, "att", "pvp", "honor titles.lua"), "utf8");
  const out = {};
  for (const m of text.matchAll(/pvprank\((\d+),\s*\{\s*--\s*([^/\n]+?)\s*\/\s*([^\n]+?)\s*$/gm)) out[+m[1]] = [m[2], m[3]];
  if (Object.keys(out).length !== 14) throw new Error("honor titles.lua: expected 14 ranks, found " + Object.keys(out).length);
  return out;
}

// A battleground file's factions and sides, checked against the hand table above.
function checkBattleground(P, bg) {
  const text = fs.readFileSync(path.join(P.SRC, "att", "pvp", "battlegrounds", bg.file), "utf8");
  if (!new RegExp(`\\bi\\(${bg.mark}\\)`).test(text)) throw new Error(`${bg.name}: ATT's file does not list mark ${bg.mark}`);
  const seen = {};
  const walk = (n) => {
    if (!n || !n.fn) return;
    if (n.fn === "faction") {
      const a0 = n.args[0];
      const name = typeof a0 === "number" ? G.FACTION_IDS[a0] : G.ATT_FACTIONS[idOf(a0)];
      const t = G.tableOf(n);
      const r = t && t.map.races ? idOf(t.map.races) : "";
      seen[name] = r === "ALLIANCE_ONLY" ? "a" : r === "HORDE_ONLY" ? "h" : "";
    }
    for (const k of G.childrenOf(n)) walk(k);
  };
  for (const n of parse(text)) walk(n);
  if (seen[bg.a] !== "a" || seen[bg.h] !== "h" || Object.keys(seen).length !== 2) throw new Error(`${bg.name}: ATT's factions ${JSON.stringify(seen)} are not ${bg.a} (a) and ${bg.h} (h)`);
}

function main(build) {
  const g = G.gather(build);
  const { P, items, rep, fdb, att, cl } = g;
  const seller = G.makeSeller(g);
  const { info, lookup, counts, noZone } = G.makeInfo(g, seller);
  for (const bg of BATTLEGROUNDS) checkBattleground(P, bg);
  const premier = readPremier(P);
  for (const p of premier) {
    // a name outside the known kinds means ATT changed what sits straight under a side
    if (p.list === "Accessories" && !/(Seal|Cape|Cloak|Insignia)$/.test(items.get(p.id).name)) throw new Error(`Premier item ${p.id} "${items.get(p.id).name}" sits under a side but is not an accessory`);
  }
  const rankNames = readRankNames(P);
  const sorted = (ids) => ids.slice().sort((a, b) => items.get(b).quality - items.get(a).quality || items.get(a).name.localeCompare(items.get(b).name) || a - b);
  const sh = items.sparseHead;
  const iSet = C.col(sh, "ItemSet"), iF = C.col(sh, "MinFactionID"), iM = C.col(sh, "MinReputation"), iP = C.col(sh, "RequiredPVPRank");

  // ---- Premier pieces ATT's list lacks: ForeverDB saw a Premier quartermaster sell a "Premier ..." item that ATT
  // does not name. It joins the list its neighbours by id are in (both the nearest lower and higher id of that
  // side, in one list); otherwise it is left out and logged.
  const premierIds = new Set(premier.map((p) => p.id));
  const premierVendors = new Map(); // npc -> side
  for (const a of att.items) if (a.vendor && premierIds.has(a.item) && a.side) premierVendors.set(a.npc, a.side);
  const addedPremier = [], unplaced = [];
  for (const [id, sold] of fdb.sold) {
    if (premierIds.has(id) || !items.has(id) || !/^Premier /.test(items.get(id).name || "")) continue;
    const v = sold.find((s) => premierVendors.has(s.npc) && (fdb.npcs.get(s.npc) || {}).seen);
    if (!v) continue;
    const side = premierVendors.get(v.npc);
    const mine = premier.filter((p) => p.side === side);
    const lo = mine.filter((p) => p.id < id).sort((a, b) => b.id - a.id)[0], hi = mine.filter((p) => p.id > id).sort((a, b) => a.id - b.id)[0];
    if (lo && hi && lo.list === hi.list && lo.list !== "Accessories") {
      const p = { id, side, list: lo.list, cost: null, set: "", added: true };
      premier.push(p);
      premierIds.add(id);
      addedPremier.push(`${id} ${items.get(id).name} (${side} ${lo.list})`);
    } else unplaced.push(`${id} ${items.get(id).name}`);
  }

  // A Premier piece both sides' quartermasters sell (ATT files the Emboldened seals under the Alliance, and Lady
  // Palanseer's stock selects them too) is listed on both sides, with no side flag.
  const bothSides = new Set();
  for (const p of premier.slice()) {
    const sides = new Set(seller(p.id).list.filter((v) => v.att && v.side).map((v) => v.side));
    if (sides.size === 2) {
      bothSides.add(p.id);
      premier.push({ ...p, side: p.side === "a" ? "h" : "a", mirror: true });
    }
  }

  const used = new Set();
  const tips = {};
  const colOf = new Map(), flagOf = new Map();
  const itemStr = (ids) => ids.map((id) => `${id}:${colOf.get(id)}${flagOf.get(id) ? ":" + flagOf.get(id) : ""}`).join(",");
  const put = (id, col, side, tip) => {
    if (!items.has(id) || !items.get(id).name) throw new Error(`item ${id} has no name`);
    used.add(id);
    colOf.set(id, String(col).replace(/[,:]/g, ""));
    flagOf.set(id, side);
    tips[id] = tip;
  };
  const sellerLine = (s) => {
    const forever = s.list.filter((v) => v.forever), vs = forever.length ? forever : s.list;
    if (!vs.length) return "";
    return (forever.length ? "Sold by " : "Classic vendor: ") + vs.slice(0, 2).map(G.vendorText).join("; ") + (vs.length > 2 ? ` and ${vs.length - 2} more` : "") + ".";
  };

  // ---- Premier gear: tooltip text and column. The set line only where the client's ItemSet says the piece is
  // in a set (ATT's set comments also cover the bracers, belts and the accessories after a class).
  const inSet = (id) => {
    const e = items.get(id);
    return !!(e && e.sparse && +e.sparse[iSet]);
  };
  const premierInfo = new Map();
  let setLines = 0, setDropped = 0;
  for (const p of premier) {
    if (p.mirror) continue;
    if (premierInfo.has(p.id)) throw new Error(`Premier item ${p.id} listed twice`);
    const lines = [];
    if (p.set && inSet(p.id)) { lines.push(`Part of the ${p.set}.`); setLines++; }
    else if (p.set) setDropped++;
    let honor = 0;
    if (p.cost) {
      for (const c of p.cost) if (c.k === "c" && c.id === HONOR) honor += c.n;
      const parts = p.cost.map((c) => (c.k === "g" ? G.money(c.n) : `${c.n} ${lookup(c.k, c.id)}`));
      lines.push("Cost: " + parts.join(" and ") + ".");
    } else lines.push("No cost known yet.");
    const sl = sellerLine(seller(p.id));
    if (sl) lines.push(sl);
    const side = bothSides.has(p.id) ? "" : p.side;
    premierInfo.set(p.id, { col: honor || "", tip: lines.join("\n"), side, cost: p.cost });
    put(p.id, honor || "", side, lines.join("\n"));
  }

  const groups = [];
  let nLists = 0, nEntries = 0;

  // ---- battlegrounds
  // The client's MinReputation names a standing but, on the battleground vendors' gear, no faction (MinFactionID is
  // 0): the faction is the vendor's. A vendor's faction is the battleground ATT lists it in and the side of its node.
  const vendorFaction = new Map(); // npc -> { name, bg, side }
  const openStock = new Map(); // bg name -> Map(item -> Set(side of the vendors there that sell it))
  for (const a of att.items) {
    const bg = BATTLEGROUNDS.find((b) => a.file.split(path.sep).join("/") === "pvp/battlegrounds/" + b.file);
    if (!bg || !a.vendor) continue;
    if (!a.side) throw new Error(`${bg.name}: vendor ${a.npc} has no side in ATT`);
    vendorFaction.set(a.npc, { name: a.side === "a" ? bg.a : bg.h, bg: bg.name, side: a.side });
    if (!openStock.has(bg.name)) openStock.set(bg.name, new Map());
    const m = openStock.get(bg.name);
    if (!m.has(a.item)) m.set(a.item, new Set());
    m.get(a.item).add(a.side);
  }
  const derived = new Map(); // item -> [{ name, rank, bg }]
  for (const [id, e] of items) {
    if (!e.sparse || +e.sparse[iF] || !+e.sparse[iM] || rep.has(id)) continue;
    const rank = +e.sparse[iM];
    for (const v of seller(id).list) {
      const f = vendorFaction.get(v.npc);
      if (!f) continue;
      if (rank < 3 || rank > 7) throw new Error(`item ${id}: standing ${rank} is outside Neutral to Exalted`);
      if (!derived.has(id)) derived.set(id, []);
      if (!derived.get(id).some((x) => x.name === f.name)) derived.get(id).push({ name: f.name, rank, bg: f.bg });
    }
  }
  // A shared reward whose standing comes from classic-db alone (Don Julio's Band, The Unstoppable Force, the tomes)
  // names one battleground faction, as classic-db's item row holds one: the other side's vendor there asks the same
  // standing of its own faction. The tooltip then says "the faction of the battleground that sells it".
  for (const [id, r] of rep) {
    if (!g.classicOnly.has(id)) continue;
    for (const x of [...r.list]) for (const v of seller(id).list) {
      const f = vendorFaction.get(v.npc);
      const sameBg = f && BATTLEGROUNDS.some((b) => b.name === f.bg && (b.a === x.name || b.h === x.name));
      if (sameBg && f.name !== x.name && !r.list.some((y) => y.name === f.name)) r.list.push({ name: f.name, rank: x.rank });
    }
  }
  let anyStanding = 0;
  groups.push({ head: "Battlegrounds" });
  for (const bg of BATTLEGROUNDS) {
    const sideOf = { [bg.a]: "a", [bg.h]: "h" };
    const byRank = new Map(); // rank (or -1: any standing) -> Map(item -> Set(side))
    const add = (rank, id, side) => {
      if (!byRank.has(rank)) byRank.set(rank, new Map());
      if (!byRank.get(rank).has(id)) byRank.get(rank).set(id, new Set());
      byRank.get(rank).get(id).add(side);
    };
    // a reputation item: the side of its faction, and the other side too when that side's vendors here sell it
    for (const [id, r] of rep) for (const x of r.list) if (sideOf[x.name] && !G.isLeftover(g, seller, id)) {
      add(x.rank, id, sideOf[x.name]);
      for (const v of seller(id).list) {
        const f = vendorFaction.get(v.npc);
        if (f && f.bg === bg.name && f.side !== sideOf[x.name] && !r.list.some((y) => y.name === f.name)) throw new Error(`${bg.name}: ${id} needs ${x.name} but ${f.name}'s vendor ${v.npc} sells it: decide how to show it`);
      }
    }
    for (const [id, list] of derived) for (const x of list) if (x.bg === bg.name && !G.isLeftover(g, seller, id)) add(x.rank, id, sideOf[x.name]);
    // no standing: the side of the vendors here that sell it (both: no flag)
    for (const [id, sides] of openStock.get(bg.name) || []) {
      const e = items.get(id);
      if (!rep.has(id) && !derived.has(id) && e && e.sparse && !+e.sparse[iM]) for (const s of sides) add(-1, id, s);
    }
    const lists = [];
    let total = 0;
    if (byRank.size) lists.push({ head: "Reputation" });
    for (const rank of [...byRank.keys()].sort((a, b) => a - b)) {
      const es = byRank.get(rank);
      const ids = sorted([...es.keys()]);
      for (const id of ids) {
        const sides = es.get(id);
        const side = sides.size === 1 ? [...sides][0] : "";
        let first = "Sold with no standing needed.";
        if (rank >= 0) {
          const names = new Set([...(rep.has(id) ? rep.get(id).list : derived.get(id) || [])].map((x) => x.name));
          first = names.size === 1 ? `Needs ${G.RANKS[rank]} with ${[...names][0]}.` : `Needs ${G.RANKS[rank]} with the faction of the battleground that sells it.`;
        } else anyStanding++;
        const r = info(id, first);
        put(id, r.col, side + (r.closed ? "x" : ""), r.tip);
      }
      total += ids.length;
      lists.push({ name: rank < 0 ? "Any Standing" : G.RANKS[rank], tip: rank < 0 ? "Sold with no standing needed." : `Needs ${G.RANKS[rank]} with ${bg.a} (Alliance) or ${bg.h} (Horde).`, items: itemStr(ids), n: ids.length });
    }
    const markItems = premier.filter((p) => p.cost && p.cost.some((c) => c.k === "i" && c.id === bg.mark));
    if (markItems.length) {
      const ids = sorted([...new Set(markItems.map((p) => p.id))]);
      lists.push({ head: "Marks of Honor" });
      lists.push({ name: "Premier Gear", tip: `Premier gear bought with ${lookup("i", bg.mark)}.\nThe number is honor points.`, items: itemStr(ids), n: ids.length });
      total += ids.length;
    }
    nLists += lists.filter((l) => !l.head).length;
    nEntries += total;
    const vend = new Map();
    for (const [npc, f] of vendorFaction) if (f.bg === bg.name) { const v = seller.describe(npc); vend.set(G.vendorText(v), f.name); }
    const top = [...vend].map((x) => x[0]).slice(0, 3);
    groups.push({
      name: bg.name,
      right: String(total),
      tip: `Alliance: ${bg.a}. Horde: ${bg.h}.\nMark: ${lookup("i", bg.mark)}.` + (top.length ? "\nSold by " + top.join("; ") + "." : ""),
      lists,
    });
  }

  // ---- Premier gear by side
  groups.push({ head: "Honor Gear" });
  for (const [side, label] of [["a", "Alliance"], ["h", "Horde"]]) {
    const mine = premier.filter((p) => p.side === side);
    const names = [...new Set(mine.map((p) => p.list))];
    names.sort((x, y) => (x === "Weapons" ? -1 : y === "Weapons" ? 1 : x.localeCompare(y)));
    const lists = [];
    for (const name of names) {
      const ids = sorted(mine.filter((p) => p.list === name).map((p) => p.id));
      lists.push({ name, tip: `Premier ${label} ${name === "Weapons" ? "weapons" : name === "Accessories" ? "capes, insignias and seals" : name + " armor"}.\nThe number is honor points; hover for the marks.`, items: itemStr(ids), n: ids.length });
    }
    nLists += lists.length;
    nEntries += mine.length;
    const priced = mine.filter((p) => premierInfo.get(p.id).col).length;
    groups.push({ name: `Premier ${label}`, right: String(mine.length), tip: `Premier PvP gear for the ${label}, added in Forever: ${G.plural(mine.length, "item", "items")}.\n` + (priced ? `${priced} list a cost in honor points; the rest have none known yet.` : "No cost is known for these yet."), lists });
  }

  // ---- the honor quartermasters' other goods
  groups.push({ head: "Quartermasters" });
  let nQm = 0;
  const qmItems = new Set();
  for (const [side, label] of [["a", "Alliance"], ["h", "Horde"]]) {
    const lists = [];
    const zones = new Set();
    for (const npc of QUARTERMASTERS[side]) {
      const stock = att.items.filter((a) => a.vendor && a.npc === npc);
      if (!stock.length) throw new Error(`quartermaster ${npc} sells nothing in ATT's data`);
      if (stock.some((a) => a.side && a.side !== side)) throw new Error(`quartermaster ${npc} is not ${label} in ATT's data`);
      const v = seller.describe(npc);
      const ids = sorted([...new Set(stock.map((a) => a.item))]);
      for (const id of ids) {
        qmItems.add(id);
        for (const s of seller(id).list) if (s.forever && s.zone && s.side === side) zones.add(s.zone);
        if (premierInfo.has(id)) continue; // a Premier piece keeps its Premier text
        const e = items.get(id);
        const lines = [];
        if (e && e.sparse && +e.sparse[iP]) {
          const rk = +e.sparse[iP] - 4; // item_template ranks 5 to 18 are honor ranks 1 to 14
          lines.push(`Needs rank ${rk}, ${rankNames[rk][side === "a" ? 0 : 1]}.`);
        } else {
          const x = cl.extra.get(id);
          // An empty client row is no proof the vendor asks nothing: the Alterac Valley gear's rows name no standing,
          // yet the vendors ask classic's (0.52.1). So the rank stays, marked unchecked.
          if (x && x.honor) {
            const rk = x.honor - 4;
            lines.push(`Classic needed rank ${rk}, ${rankNames[rk][side === "a" ? 0 : 1]}. Forever's item data names no rank; not yet checked in game.`);
          }
        }
        const r = info(id, lines.join("\n"));
        // honor points are the plain number here, as on the Premier gear (+ when gold or more is owed)
        const s = seller(id);
        const honor = (s.cost || []).filter((c) => c.k === "c" && c.id === HONOR).reduce((a, c) => a + c.n, 0);
        const col = honor ? honor + (s.copper || s.cost.length > 1 ? "+" : "") : r.col;
        put(id, col, side + (r.closed ? "x" : ""), r.tip);
      }
      lists.push({ name: v.name, tip: G.vendorText(v) + ".", items: itemStr(ids), n: ids.length });
    }
    const n = lists.reduce((a, l) => a + l.n, 0);
    nLists += lists.length;
    nEntries += n;
    nQm += n;
    groups.push({ name: `${label} Quartermasters`, right: String(n), tip: `What Forever's ${label} honor quartermasters sell besides Premier armor and weapons: ${G.plural(n, "item", "items")}.\nSold in ${andList([...zones].sort())}.`, lists });
  }
  // the classic rank gear ATT files as never implemented stays out
  const nyiRank = [...used].filter((id) => att.nyi.get(id) === "pvp gear.lua");
  if (nyiRank.length) throw new Error(`items ATT lists as never implemented (.nyi/pvp gear.lua) are in the tab: ${nyiRank.slice(0, 10).join(", ")}`);
  let rankItems = 0;
  for (const [, e] of items) if (e.sparse && +e.sparse[iP]) rankItems++;

  // ---- the Lua file
  const mit = fs.readFileSync(path.join(P.SRC, "att", "_repo-root-LICENSE"), "utf8").replace(/\r/g, "").trim().split("\n");
  const L = [];
  L.push(`-- Loot Browser's PvP tab: GENERATED by tools/lootbrowser-data/gen-pvp.js ${build} - do not edit by hand.`);
  L.push(fdb.line);
  L.push("-- Data from ForeverDB.net (https://foreverdb.net): the vendors and prices its players recorded in WoW Forever (GPL-3.0 with an attribution term, NOTICE.txt).");
  L.push("-- Classic sellers, standings and honor ranks: cmangos classic-db Full_DB/ClassicDB_1_12_1_z2815 (vanilla 1.12 world db), GPL-3.0, credited to the cmangos project.");
  L.push("-- Premier gear, battlegrounds, marks, costs, quartermasters and rank titles: AllTheThings' Forever database (MIT License):");
  for (const l of mit) L.push(l ? "--   " + l : "--");
  L.push("-- Standings, sets, prices and item names: Forever's ItemSparse and Item tables (wago.tools).");
  L.push("--");
  L.push("-- groups: a header, or a { name, right (item count), tip, lists }; a list is a standing, a class, a mark's gear or a quartermaster.");
  L.push("-- items: \"id:col[:flags]\", col = gold (12g), a count and a word for a token cost, or a plain number: honor points");
  L.push("-- (Premier gear; its marks are in the tooltip). Flags a Alliance only, h Horde only, x its only source is content Forever");
  L.push("-- has not opened. tips[id] = needs, cost, set and seller lines.");
  L.push("");
  L.push("local _, root = ...");
  L.push('local ns = root.Feature("lootbrowser")');
  L.push("");
  L.push("ns.TabData = ns.TabData or {}");
  L.push("ns.TabData.pvp = {");
  L.push(`\tbuild = ${q(build)},`);
  L.push('\tlabel = "PvP",');
  L.push('\ttitle = "PvP",');
  L.push('\tcol = "Cost",');
  L.push('\tcolTip = "Gold (12g) for reputation gear and the quartermasters\' goods; a plain number is honor points for Premier gear. Hover an item for the marks and who sells it.",');
  L.push('\tsearch = "Search battlegrounds and items",');
  L.push('\tnote = "Battleground gear, Premier gear and marks, and the honor quartermasters\' goods, from Forever\'s data.",');
  L.push("\tcredits = {");
  L.push('\t\t"AllTheThings (MIT License): Forever\'s battlegrounds, Premier gear, marks, costs and quartermasters.",');
  L.push('\t\t"Data from ForeverDB.net (https://foreverdb.net): vendors and prices its players recorded in Forever.",');
  L.push('\t\t"Classic sellers and standings: CMaNGOS classic-db (GPL-3.0).",');
  L.push("\t},");
  L.push("\tgroups = {");
  for (const gr of groups) {
    if (gr.head) { L.push(`\t\t{ head = ${q(gr.head)} },`); continue; }
    L.push(`\t\t{ name = ${q(gr.name)}, right = ${q(gr.right)}, tip = ${q(gr.tip)}, lists = {`);
    for (const l of gr.lists) {
      if (l.head) L.push(`\t\t\t{ head = ${q(l.head)} },`);
      else L.push(`\t\t\t{ name = ${q(l.name)}, tip = ${q(l.tip)}, items = ${q(l.items)} },`);
    }
    L.push("\t\t} },");
  }
  L.push("\t},");
  const ids = [...used].sort((a, b) => a - b);
  L.push("\titems = {");
  for (const id of ids) L.push(`\t\t[${id}] = ${q(G.qualityDigit(items.get(id).quality) + items.get(id).name)},`);
  L.push("\t},");
  L.push("\ttips = {");
  for (const id of ids) L.push(`\t\t[${id}] = ${q(tips[id])},`);
  L.push("\t},");
  L.push("}");
  const out = path.join(P.FEATURE, "TabPvP.lua");
  fs.writeFileSync(out, L.join("\n") + "\n");
  console.log(`wrote ${out} (${(fs.statSync(out).size / 1024).toFixed(1)} KB)`);
  console.log(`${groups.filter((x) => x.name).length} groups, ${nLists} lists, ${nEntries} entries, ${ids.length} items; Premier ${premier.filter((p) => !p.mirror).length} (${premier.filter((p) => p.cost && !p.mirror).length} with a cost, ${bothSides.size} sold to both sides, ${addedPremier.length} added from ForeverDB: ${addedPremier.join("; ")}), set lines ${setLines} (${setDropped} ATT set comments on pieces the client puts in no set)`);
  if (unplaced.length) console.log("Premier pieces ForeverDB saw but not placed:", unplaced.join("; "));
  console.log(`battleground items with no standing: ${anyStanding}; standing from classic-db alone: ${[...g.classicOnly.keys()].filter((id) => G.PVP_FACTIONS.has(g.classicOnly.get(id).name)).length}; quartermasters' goods ${nQm}; client items with a rank requirement ${rankItems} (none listed)`);
  console.log("item sources:", JSON.stringify(counts), "conflicts between sources:", g.conflicts.length);
  console.log("sellers without a zone:", noZone.size, [...noZone].slice(0, 10).join("; "));
}

const build = process.argv[2];
C.checkBuild(build, "gen-pvp.js");
main(build);
