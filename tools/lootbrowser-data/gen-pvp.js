// Loot Browser's PvP tab: GENERATED data for KroolWorldForever/Features/LootBrowser/TabPvP.lua.
//   node tools/lootbrowser-data/gen-pvp.js 1.60.1.71309
// What Forever's PvP gives: each battleground's reputation gear and the Premier gear its Mark of Honor buys,
// Premier PvP gear (honor points and marks) by side, and the classic rank gear Forever's quartermasters still
// list. See docs/features/lootbrowser-pvp.md. Local files only (nothing is downloaded or run); the readers
// are gen-factions.js's. Sources: AllTheThings' Forever db (pvp/), Forever's ItemSparse (MinFactionID,
// RequiredPVPRank), ForeverDB (vendors seen, prices), classic-db (sellers).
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
const RANK_ZONES = { "Stormwind City": "a", Orgrimmar: "h" }; // where the rank quartermasters are

const q = C.luaString;
const cap = (s) => s[0] + s.slice(1).toLowerCase();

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
  const { P, items, rep, fdb } = g;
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

  // ---- Premier gear: tooltip text and column
  const premierInfo = new Map();
  for (const p of premier) {
    if (premierInfo.has(p.id)) throw new Error(`Premier item ${p.id} listed twice`);
    const lines = [];
    if (p.set) lines.push(`Part of the ${p.set}.`);
    let honor = 0;
    if (p.cost) {
      for (const c of p.cost) if (c.k === "c" && c.id === HONOR) honor += c.n;
      const parts = p.cost.map((c) => (c.k === "g" ? G.money(c.n) : `${c.n} ${lookup(c.k, c.id)}`));
      lines.push("Cost: " + parts.join(" and ") + ".");
    } else lines.push("No cost known yet.");
    const s = seller(p.id);
    if (s.list.length) lines.push("Sold by " + s.list.slice(0, 2).map(G.vendorText).join("; ") + (s.list.length > 2 ? ` and ${s.list.length - 2} more` : "") + ".");
    premierInfo.set(p.id, { col: honor || "", tip: lines.join("\n"), side: p.side, cost: p.cost });
    put(p.id, honor || "", p.side, lines.join("\n"));
  }

  const groups = [];
  let nLists = 0, nEntries = 0;

  // ---- battlegrounds
  // The client's MinReputation names a standing but, on the battleground vendors' gear, no faction (MinFactionID is
  // 0): the faction is the vendor's. A vendor's faction is the battleground ATT lists it in and the side of its node.
  const vendorFaction = new Map(); // npc -> { name, bg }
  const openStock = new Map(); // bg name -> Set(item) sold there
  for (const a of g.att.items) {
    const bg = BATTLEGROUNDS.find((b) => a.file.split(path.sep).join("/") === "pvp/battlegrounds/" + b.file);
    if (!bg || !a.vendor) continue;
    if (!a.side) throw new Error(`${bg.name}: vendor ${a.npc} has no side in ATT`);
    vendorFaction.set(a.npc, { name: a.side === "a" ? bg.a : bg.h, bg: bg.name });
    if (!openStock.has(bg.name)) openStock.set(bg.name, new Set());
    openStock.get(bg.name).add(a.item);
  }
  const sh0 = items.sparseHead;
  const iF = C.col(sh0, "MinFactionID"), iM = C.col(sh0, "MinReputation");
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
  groups.push({ head: "Battlegrounds" });
  for (const bg of BATTLEGROUNDS) {
    const sideOf = { [bg.a]: "a", [bg.h]: "h" };
    const byRank = new Map(); // rank (or -1: any standing) -> Map(item -> Set(side))
    const add = (rank, id, side) => {
      if (!byRank.has(rank)) byRank.set(rank, new Map());
      if (!byRank.get(rank).has(id)) byRank.get(rank).set(id, new Set());
      byRank.get(rank).get(id).add(side);
    };
    for (const [id, r] of rep) for (const x of r.list) if (sideOf[x.name]) add(x.rank, id, sideOf[x.name]);
    for (const [id, list] of derived) for (const x of list) if (x.bg === bg.name) add(x.rank, id, sideOf[x.name]);
    for (const id of openStock.get(bg.name) || []) {
      const e = items.get(id);
      if (!rep.has(id) && !derived.has(id) && e && e.sparse && !+e.sparse[iM]) add(-1, id, "");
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
        }
        const r = info(id, first);
        put(id, r.col, side, r.tip);
      }
      total += ids.length;
      lists.push({ name: rank < 0 ? "Any Standing" : G.RANKS[rank], tip: rank < 0 ? "Sold with no standing needed." : `Needs ${G.RANKS[rank]} with ${bg.a} (Alliance) or ${bg.h} (Horde).`, items: itemStr(ids), n: ids.length });
    }
    const markItems = premier.filter((p) => p.cost && p.cost.some((c) => c.k === "i" && c.id === bg.mark));
    if (markItems.length) {
      const ids = sorted(markItems.map((p) => p.id));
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
    groups.push({ name: `Premier ${label}`, right: String(mine.length), tip: `Premier PvP gear for the ${label}, added in Forever: ${G.plural(mine.length, "item", "items")}.\n` + (priced ? `${priced} list a cost in honor points and marks; the rest have none known yet.` : "No cost is known for these yet."), lists });
  }

  // ---- classic rank gear: the client's RequiredPVPRank items a quartermaster sells
  groups.push({ head: "Rank Gear" });
  const sh = items.sparseHead;
  const iP = C.col(sh, "RequiredPVPRank");
  const rankItems = { a: new Map(), h: new Map() };
  let rankTotal = 0, rankUnsold = 0;
  for (const [id, e] of items) {
    if (!e.sparse || !+e.sparse[iP]) continue;
    rankTotal++;
    const rk = +e.sparse[iP] - 4; // item_template ranks 5 to 18 are honor ranks 1 to 14
    if (rk < 1 || rk > 14) throw new Error(`item ${id}: RequiredPVPRank ${e.sparse[iP]} is outside 5 to 18`);
    const s = seller(id);
    if (!s.list.length) { rankUnsold++; continue; }
    const sides = new Set(s.list.map((v) => RANK_ZONES[v.zone]));
    if (sides.size !== 1 || sides.has(undefined)) throw new Error(`rank item ${id} ${e.name}: sellers ${s.list.map((v) => v.name + "/" + v.zone)} are not all in one capital`);
    const side = [...sides][0];
    if (!rankItems[side].has(rk)) rankItems[side].set(rk, []);
    rankItems[side].get(rk).push(id);
  }
  // sanity: the top rank's items carry the top rank's title
  const gm = items.get(12584);
  if (!gm || !gm.sparse || +gm.sparse[iP] !== 18 || !gm.name.startsWith(rankNames[14][0])) throw new Error("rank numbering check failed: Grand Marshal's Longsword");
  let nRank = 0;
  for (const [side, label] of [["a", "Alliance"], ["h", "Horde"]]) {
    const lists = [];
    for (const rk of [...rankItems[side].keys()].sort((a, b) => a - b)) {
      const title = rankNames[rk][side === "a" ? 0 : 1];
      const ids = sorted(rankItems[side].get(rk));
      for (const id of ids) {
        const r = info(id, `Needs rank ${rk}, ${title}.`);
        put(id, r.col, side, r.tip);
      }
      lists.push({ name: `Rank ${rk}: ${title}`, tip: `Gear that needs honor rank ${rk}, ${title}.`, items: itemStr(ids), n: ids.length });
    }
    const n = lists.reduce((a, l) => a + l.n, 0);
    nLists += lists.length;
    nEntries += n;
    nRank += n;
    groups.push({ name: `${label} Rank Gear`, right: String(n), tip: `Classic rank gear sold by the ${label} quartermasters (${side === "a" ? "Stormwind City" : "Orgrimmar"}): ${G.plural(n, "item", "items")}.\nForever has honor ranks (a renown track) and these quartermasters, but no source shows the prices it charges now.`, lists });
  }

  // ---- the Lua file
  const mit = fs.readFileSync(path.join(P.SRC, "att", "_repo-root-LICENSE"), "utf8").replace(/\r/g, "").trim().split("\n");
  const L = [];
  L.push(`-- Loot Browser's PvP tab: GENERATED by tools/lootbrowser-data/gen-pvp.js ${build} - do not edit by hand.`);
  L.push(fdb.line);
  L.push("-- Data from ForeverDB.net (https://foreverdb.net): the vendors and prices its players recorded in WoW Forever (GPL-3.0 with an attribution term, NOTICE.txt).");
  L.push("-- Classic sellers and standings: cmangos classic-db Full_DB/ClassicDB_1_12_1_z2815 (vanilla 1.12 world db), GPL-3.0, credited to the cmangos project.");
  L.push("-- Premier gear, battlegrounds, marks, costs and rank titles: AllTheThings' Forever database (MIT License):");
  for (const l of mit) L.push(l ? "--   " + l : "--");
  L.push("-- Standings, rank requirements, prices and item names: Forever's ItemSparse and Item tables (wago.tools).");
  L.push("--");
  L.push("-- groups: a header, or a { name, right (item count), tip, lists }; a list is a standing, a class, a rank or a mark's gear.");
  L.push("-- items: \"id:col[:flags]\", col = gold (12g), a count and a word for a token cost, or a plain number: honor points");
  L.push("-- (Premier gear; its marks are in the tooltip). Flags a Alliance only, h Horde only. tips[id] = needs, cost, set and seller lines.");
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
  L.push('\tcolTip = "Gold (12g) for reputation and rank gear; a plain number is honor points for Premier gear. Hover an item for the marks and who sells it.",');
  L.push('\tsearch = "Search battlegrounds and items",');
  L.push('\tnote = "Premier gear, marks and reputation from Forever\'s data; rank gear is the classic list, its current prices are not confirmed.",');
  L.push("\tcredits = {");
  L.push('\t\t"AllTheThings (MIT License): Forever\'s battlegrounds, Premier gear, marks and costs.",');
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
  console.log(`${groups.filter((x) => x.name).length} groups, ${nLists} lists, ${nEntries} entries, ${ids.length} items; Premier ${premier.length} (${premier.filter((p) => p.cost).length} with a cost), rank gear ${nRank} sold of ${rankTotal} rank items (${rankUnsold} with no quartermaster)`);
  console.log("item sources:", JSON.stringify(counts), "conflicts between sources:", g.conflicts.length);
  console.log("sellers without a zone:", noZone.size, [...noZone].slice(0, 10).join("; "));
}

const build = process.argv[2];
C.checkBuild(build, "gen-pvp.js");
main(build);
