# Loot Browser: PvP tab (2026-12-09, held with the feature)

Owner, 2026-12-09: "we need more tabs like pvp, rep, crafting, sets/world epics". Contract and window:
`docs/features/lootbrowser.md` ("Tabs"), `Catalog.lua`. Data file `Features/LootBrowser/TabPvP.lua`, written
by `tools/lootbrowser-data/gen-pvp.js <build>`, which reuses the readers exported by `gen-factions.js`.

## What it shows

- **Battlegrounds**: Warsong Gulch, Arathi Basin, Alterac Valley, Darkspear Islands (the one Forever
  added). Each has:
  - *Reputation*: lists by standing, Any Standing (sold with no standing needed: tabards), Friendly to
    Exalted. Both sides' items are in one list, flagged `a` or `h` by the faction that sells them
    (Show Both Factions' Items applies); an item both sides sell (the Healing and Mana Draughts) has no flag.
  - *Marks of Honor*: Premier gear bought with that battleground's mark, the number being honor points.
- **Honor Gear**: Premier Alliance and Premier Horde, lists Weapons, Accessories (capes, insignias and the
  Emboldened seals) and one per class. The column is honor points as a plain number; the tooltip has the
  marks, the set (`Part of the Rare set: Lieutenant Commander's Refuge.`) and who sells it.
- **Rank Gear**: Alliance and Horde, one list per honor rank (`Rank 14: Grand Marshal`, the Horde's
  `Rank 14: High Warlord`); gold price in the column.
- Cost column: gold (`27g`), or a plain number that is honor points. Its tooltip says so.

## Where each piece comes from

- **Battlegrounds, marks, Premier gear and costs, rank titles**: AllTheThings' Forever db, `pvp/`
  (`battlegrounds/*.lua`, `premier gear.lua` with `cost = { { "i", mark, n }, { "c", 1792, honor } }`,
  `honor titles.lua` for the rank names). The generator checks each battleground file against its hand
  table (the mark is listed, the two factions and their `ALLIANCE_ONLY`/`HORDE_ONLY` sides match) and
  throws on a mismatch.
- **Standing needed**: same as the Factions tab (`docs/features/lootbrowser-factions.md`): ItemSparse
  `MinFactionID`/`MinReputation`, classic-db, ATT, ForeverDB. One more case belongs here: the
  battleground vendors' gear has `MinReputation` but `MinFactionID` 0 (127 items, 114 of them Warsong
  Gulch's). The faction is the vendor's: the battleground file ATT lists the vendor in, and the side
  of its node. An item several battlegrounds' vendors sell shows in each, and its tooltip then says
  "Needs Honored with the faction of the battleground that sells it."
- **Sellers and prices**: as the Factions tab (ATT nodes, ForeverDB's seen vendors, classic-db). A
  Premier item's seller is the one ForeverDB saw.
- **Rank gear**: ItemSparse `RequiredPVPRank` (5 to 18 is rank 1 to 14, checked against Grand Marshal's
  Longsword = 18 = ATT's rank 14), sold by one of the eight classic quartermasters. Side = the capital the
  seller is in (Stormwind City, Orgrimmar; the generator throws on any other).

## Counts (build 1.60.1.71309)

8 groups, 68 lists, 1433 entries, 1276 items; 253 KB. Premier gear 537 items (Alliance 273, Horde 264), of
which 153 have a cost in ATT, all Alliance. Rank gear 286 of the 449 items with a rank requirement.

## What the data does not say (read before trusting a number)

- **Premier costs**: ATT lists them for the Alliance's Rare sets only. The epic set pieces (rank sets
  with no cost in ATT) and every Horde Premier item show a blank column and "No cost known yet." The
  Horde group's tooltip says so. Honor prices for the mirrors are not guessed.
- **Rank gear**: the client has 449 items with a rank requirement, ForeverDB saw the quartermasters in
  Stormwind and Orgrimmar, and ATT calls Forever's ranks "a renown track" (14 rank titles, achievements
  for ranks 3, 7, 10, 13 and 14). No Forever source gives the prices or the way a rank is earned. So the
  tab lists the 286 items a quartermaster sells, at the client's `BuyPrice`, and the group tooltip and
  footer say the current prices are not confirmed. The 163 rank items with no quartermaster in any source
  (some mounts and armor pieces, e.g. Commander's Steed) are left out.
- Care packages and similar quest rewards show `Quest` where a quest gives them.
- ATT puts the Premier pieces in Alliance and Horde sections only; class lists combine its Epic and Rare
  sets, epic first.
- Battleground faction names come from the hand table `FACTION_IDS` and ATT's names in gen-factions.js.

## Regenerate

`node tools/lootbrowser-data/gen-pvp.js <build>` (about 20 seconds; local files only, nothing is
downloaded). It needs `gen-factions.js` beside it. run.js fails when the file's build is not the
allowlist's.
