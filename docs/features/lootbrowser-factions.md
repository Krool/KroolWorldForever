# Loot Browser: Factions tab (2026-12-09, released with the feature in 0.43.0)

Owner, 2026-12-09: "we need more tabs like pvp, rep, crafting, sets/world epics". This is the rep tab.
Contract and window: `docs/features/lootbrowser.md` ("Tabs"), `Catalog.lua`. Data file
`Features/LootBrowser/TabFactions.lua`, written by `tools/lootbrowser-data/gen-factions.js <build>`.

## What it shows

- **Left**: factions under five headers: Kalimdor, Eastern Kingdoms, Raids and Dungeons, Added in Forever
  (factions with no classic id: Barkskin Burrow, Guardians of Hyjal, The Watchers, Nightclaw Druids, Kirin
  Tor, Earthen Ring, Powderfuse, the two trade factions), Cities. The
  sections are a hand table in the generator (`SECTIONS`); a faction with items that is in none throws.
  Each shows its item count; the tooltip gives the standings it covers (`all Exalted` when there is one)
  and its main Forever vendors, of the faction's own side and, where ATT says, the faction's own vendor.
- **Middle**: the standings that have items, Neutral to Exalted (Brood of Nozdormu's rings and the trade
  factions' first recipes start at Neutral).
- **Right**: the items, best quality first. The column (`Cost`) is the short price: `18g`, `1.5g` (one
  decimal under 10g), `60s`, `36c`, a token cost as a count and the token's last word cut to 5 letters
  (`10 Beads`, `60 Totem`, `200 Favor`; a count over 9999 reads `12k`), with `+` when more than one thing is
  owed. So the widest is 11 characters (`1000 Favor+`). `Quest` or `Drop` when nobody sells the item and a
  quest or creature gives it; blank when no source is known.
- Hover for the full text: the standing; `Humans need no standing.` on a city's mounts (ATT's `OnInit`
  lifts the vendor's standing for its own race); `Cost: 10 Deadwood Tribal Beads.` or `Cost: 60s for 5.`;
  `Seen sold for X in Forever.` when ForeverDB saw a Forever vendor charge a different price than the
  client's; up to two sellers with title and zone (`and N more`). Where ATT's vendors ask different costs
  (each centaur clan's quartermaster asks fewer totems of its own clan) each gets a `Cost: ... at <vendor>.`
  line, and the column under each clan is that clan's quartermaster's cost.
- **Sold by** names Forever's vendors: ones ATT's Forever data lists for the item (a vendor node or its sym
  list) or ForeverDB saw in Forever. When only classic data names a seller (classic-db, or ForeverDB's
  classic place for an NPC it has not seen), the line is `Classic vendor: ...` (72 items, e.g. Lokhtos
  Darkbargainer, Rin'wosho the Trader).
- Alliance or Horde items carry `a`/`h` (Show Both Factions' Items applies). A faction only one side can
  join flags all its items with that side: ATT's `faction()` node's `races`, else the one side every vendor
  ATT gates on it serves (Azeroth Commerce Authority `a`, Durotar Supply and Logistics `h`, the cities).
- **Not in Forever yet**: Zandalar Tribe (Zul'Gurub) and Brood of Nozdormu (Temple of Ahn'Qiraj) carry
  `closed = true` (`common.js` CLOSED_FACTIONS, shared with the Crafting tab); every list and
  item in them is closed too. Elsewhere an item whose only source is closed content is flagged `x`, and a
  standing list of only such items is closed (Cenarion Circle's two Ahn'Qiraj plans), as is a faction of only such
  lists (Hydraxian Waterlords, whose only items are the frost bracers patterns). A closed item with no source
  says where it comes from (`From Ruins of Ahn'Qiraj.`); the window adds the "Not in Forever yet" line.

## Where each piece comes from

- **Standing** (faction and rank), first source to name an item wins: Forever's ItemSparse
  `MinFactionID`/`MinReputation` (the authority), classic-db `item_template.requiredreputation*`, AllTheThings'
  `minReputation` (on vendors, quests and items) and its `bubbleDownClassicRep(FACTION, { {Neutral},
  {Friendly}, {Honored}, {Revered}, {Exalted} })` tiers (rank = 3 + the tier's position), ForeverDB's `r`
  fact. Ranks are 0 to 7, Friendly 4, Honored 5, Revered 6, Exalted 7. An item that ATT lists under both
  centaur clans or both trade factions sits under both.
  - A client row with no faction and no standing does NOT mean the vendor asks none: classic-db's standing
    still applies (`classicOnly`: 51 items, 8 outside the battleground factions, the five Mantles of the Dawn
    among them). 0.43.0 to 0.52.0 read the empty row as none and listed them under Any Standing, until the
    owner found Don Julio's Band needs Exalted with Stormpike Guard in game (2026-12-17, fixed in 0.52.1).
    ATT's coarse tiers on such a classic item are still skipped (classic-db's standing is finer; none is
    lost: every skipped item has one). ATT's own `minReputation` on a vendor or quest, its tiers on
    Forever's own items (the trade factions' recipes: the vendor asks the standing, the item does not) and
    ForeverDB's facts apply, so Furbolg Medicine Pouch and Totem (Gorn One Eye) and the Chromatic Mantle of
    the Dawn (an Exalted quest) stay. ATT's vendor nodes are no proof of "none" either: its Alterac Valley
    supply officers carry no standing.
  - A vendor's standing makes an item a reputation item only when every vendor ATT lists for it asks one
    (18 left out: the Timbermaw innkeeper wants Honored, but its water is sold by dozens who do not). A
    classic-only seller does not count.
- **Faction names**: there is no Faction table cached. `FACTION_IDS` in the generator is a hand table of
  every id the client or classic-db uses; each pairing is checked against ForeverDB's name for the same
  item (a mismatch throws) and an id not in it throws. ATT's `FACTION_*` names are a second hand table;
  three ids ATT leaves bare (471, 2782, 2826) are named by ATT's own `faction()` comments.
- **Sellers**: ATT vendor nodes (zone from the node's `coord` or first `coords`) and their `sym` lists,
  ForeverDB's `ns.sold` and classic-db `npc_vendor` plus `npc_vendor_template` through
  `creature_template.vendortemplateid`. The sym reader runs every step the db uses, as ATT's own resolver
  does (`src/Modules/Symlink.lua` in its GitHub repo): `SymSelector.select("NAME")` and `select symselector`
  (the items under a `symselector` node: `PREMIER_PVP_ALLIANCE`, the `VENDOR_*` goods in `zones/common vendor
  items.lua`), `select itemID`, `select npcID` and `sub common_vendor` (another vendor's stock),
  `find`/`exclude headerID`, `exclude itemID`, `isnt questID` and `pop`. All 433 lists resolve; any other
  step throws. A copied item keeps its source's cost and standing. The 99 lists the reader used to skip (90
  `select symselector`, 7 `sub common_vendor`, 2 `isnt questID`) changed one thing here: Argent
  Quartermasters Hasana and Lightspark, who copy Miranda Breechlock's stock, are Forever sellers of 15
  Argent Dawn items.
  Names and titles: ForeverDB's NPC list (its `NPC 32333` placeholders skipped), else classic-db's
  creature_template, else ATT's comment (`-- Gorhak <Magram Clan Quartermaster>`). Zones: ATT's `MAP.*`
  name, else ForeverDB's map id turned into a zone name by pairing each item's first vendor with its
  recorded zone; one vendor (Lokhtos Darkbargainer, Blackrock Depths) is by hand (`VENDOR_ZONES`).
- **Price**: ItemSparse `BuyPrice` (what the client has), else the price ForeverDB saw, else classic-db's.
  When ATT lists a token cost the vendor charges that (plus gold only if ATT lists gold): the BuyPrice of
  an item sold for tokens is not paid and is ignored. A price shows only where somebody sells the item;
  a quest reward's BuyPrice is not what anyone pays. Costs written as ATT constants (`MERCHANTS_FAVOR`) are
  read from `.config/constants/currencies.lua`.
- **No seller**: a quest reward (ATT's quest, else classic-db quest_template rewards, else ForeverDB's
  `q` fact) or a drop (ForeverDB's `d` fact: `Dropped by Ragnaros and 5 others (classic drop data).`), else
  the tip says "No seller or source known yet."
- **Closed content**: an ATT file that parses to nothing is one ATT commented out whole: Molten Core,
  Blackwing Lair, Zul'Gurub, both Ahn'Qiraj raids, Naxxramas, the world bosses, the Scourge Invasion, the
  Ahn'Qiraj War Effort, the Scepter of the Shifting Sands, the Elemental Invasions. An unsold item is closed
  when ATT lists it, or the quest that gives it, only there, or its one drop source is a `CLOSED_NPCS`
  world boss. The 13 Naxxramas frost patterns and plans (Glacial, Polar, Icy Scale, Icebane) are a hand list
  (`FROZEN_RUNE_PATTERNS`): the crafts they teach need Frozen Runes, which only Naxxramas gives, and no
  source names a seller. Their tip: `From Naxxramas: the crafts it teaches need Frozen Runes.` An id in the
  list that is not on the tab throws.
- **Side**: classic-db's `allowablerace` when it is exactly one faction's races, else all sellers on one
  side (ForeverDB's side flag, ATT's `races`), else the faction's side.

## Counts (build 1.60.1.71309)

32 factions, 83 standings, 1053 entries, 724 items; 185 KB. Standing sources: ATT 444 items, the client
table 255, classic-db 25. Sellers known for 631 items (72 of them classic vendors only), quest rewards 58,
drops 1, closed with no other source 15 (the 13 frost patterns, Cenarion Circle's two Ahn'Qiraj plans), **no
source known 19** (The Watchers' 16 signets and two Forever items, ahead of The Barrow Deeps; the Skyborne
Tabard). Closed: 3 factions, 10 standings, 52 entries. No zone is missing. Two sources disagree: Plans: Bagh Nakh
and Plans: Stormcarver are Revered in the client and Honored in ATT's tiers; the client wins.

## Decisions and limits

- Skipped on purpose: the eight battleground factions (PvP's tab); "Alliance" and "Horde" at Neutral (a
  tradeskill signpost and Flayed Demon Skin: not reputation rewards); two test items (Sam's Tome 1164,
  Test Item 1 4996) that ItemSparse puts behind Argent Dawn with no source anywhere.
- **Client leftovers** (48, both tabs share the rule, `isLeftover`): no seller, quest or drop in any
  source, unknown to classic-db and to ATT (live, closed or `.nyi`), and not marked new by ForeverDB. These
  are the Season of Discovery items the client carries (35 copies of the Brood's Signet Ring, copies of
  Argent Dawn patterns) and a "Tabard Project" test item.
- **Not added yet**: the 55 Zandalar Tribe quest rewards classic-db gates (the arcanums, the Signets of
  the Zandalar, the class trinkets) and about 125 Argent Dawn rewards for Naxxramas. Both need content
  Forever has not opened, and the generator only lists what a source puts behind a standing; add them with
  the closed flag when the raids open or the owner asks.
- City factions (Stormwind, Orgrimmar...) come only from ATT, which lists reward items under standing
  quests and the mount vendors; their sellers are the vendors ATT places there.
- The price is the base price. Reputation discounts are not applied. Where ForeverDB saw a Forever vendor
  charge a different price, the tooltip adds it (4 items here, Powderfuse's; the client's price stays in
  the column).
- Rep-gated items with `MinFactionID` 0 and a `MinReputation` (the battleground vendors' gear) belong to PvP.

## Regenerate

`node tools/lootbrowser-data/gen-factions.js <build>` (about 30 seconds; reads `tools/lootbrowser-data/cache/`,
`tools/killvalue-data/cache/<build>/` and classic-db's sqlcache; downloads nothing). run.js fails when the
file's build is not the allowlist's. `gen-pvp.js` requires this file's readers, so keep its exports.
