# Loot Browser: PvP tab (2026-12-09, released with the feature in 0.43.0)

Owner, 2026-12-09: "we need more tabs like pvp, rep, crafting, sets/world epics". Contract and window:
`docs/features/lootbrowser.md` ("Tabs"), `Catalog.lua`. Data file `Features/LootBrowser/TabPvP.lua`, written
by `tools/lootbrowser-data/gen-pvp.js <build>`, which reuses the readers exported by `gen-factions.js`.

## What it shows

- **Battlegrounds**: Warsong Gulch, Arathi Basin, Alterac Valley, Darkspear Islands (the one Forever
  added). Each has:
  - *Reputation*: lists by standing, Any Standing (sold with no standing needed), Friendly to Exalted.
    Both sides' items are in one list, flagged `a` or `h` by the side of the vendors that sell them
    (Show Both Factions' Items applies); an item both sides' vendors sell has no flag.
  - *Marks of Honor*: Premier gear bought with that battleground's mark, the number being honor points.
- **Honor Gear**: Premier Alliance and Premier Horde, lists Weapons, Accessories (capes, insignias and the
  Emboldened seals) and one per class. The column is honor points as a plain number; the tooltip has the
  marks, the set (`Part of the Rare set: Lieutenant Commander's Refuge.`) and who sells it.
- **Quartermasters**: Alliance and Horde, one list per honor quartermaster other than the Premier armor
  and weapon ones (hand table `QUARTERMASTERS`: Master Sergeant Biggins, Lieutenant Karter; Brave
  Stonehide, Raider Bork): the war mounts (100g), battle standards, Combat potions, tabards and the Greater
  Insignia (`5250+`: honor and gold), and the Premier accessories they sell. "Dapper" Danik Blackshaft in
  Alterac Mountains copies Biggins' stock (ATT's sym), so he is the second seller there.
- Cost column: gold (`27g`), or a plain number that is honor points. Its tooltip says so.

## Where each piece comes from

- **Battlegrounds, marks, Premier gear and costs, quartermasters, rank titles**: AllTheThings' Forever db,
  `pvp/` (`battlegrounds/*.lua`, `premier gear.lua` with `cost = { { "i", mark, n }, { "c", 1792, honor } }`,
  `honor titles.lua` for the rank names) and the quartermasters' vendor nodes in the capitals and Alterac
  Mountains. The generator checks each battleground file against its hand table (the mark is listed, the
  two factions and their `ALLIANCE_ONLY`/`HORDE_ONLY` sides match) and throws on a mismatch.
- **Standing needed**: same as the Factions tab (`docs/features/lootbrowser-factions.md`): ItemSparse
  `MinFactionID`/`MinReputation`, classic-db, ATT, ForeverDB. Two cases belong here:
  - The battleground vendors' gear with `MinReputation` but `MinFactionID` 0 (127 items, 114 of
    them Warsong Gulch's): the faction is the vendor's, the battleground file ATT lists the vendor in and the
    side of its node. An item several battlegrounds' vendors sell shows in each, and its tooltip then says
    "Needs Honored with the faction of the battleground that sells it."
  - Alterac Valley's gear: the client's rows name no faction and no standing, and ATT's vendor nodes none,
    but the supply officers ask classic's (Don Julio's Band needs Exalted, seen in game 2026-12-17; 0.43.0 to
    0.52.0 listed the 43 items under Any Standing). classic-db's standing applies. A shared reward (The
    Unstoppable Force, Don Julio's Band, the tomes...) names Stormpike Guard in classic-db's one field; the
    Frostwolf supply officers sell it too, so it takes Frostwolf Clan at the same standing: both sides',
    unflagged, "Needs Exalted with the faction of the battleground that sells it."
- **Sellers and prices**: as the Factions tab (ATT nodes and sym lists, ForeverDB's seen vendors,
  classic-db; `Classic vendor:` when only classic data names one; `Seen sold for X in Forever.` when
  ForeverDB saw a Forever vendor charge another price than the client's, 25 items, mostly Darkspear
  Islands gear). Alterac Valley's second supply officers (Jekyll Flandring, Thanthaldis Snowgleam) copy the
  first ones' stock through ATT's `sub common_vendor`, so the battleground's tooltip names them.
  A Premier item's sellers come from the quartermasters' sym lists
  (`SymSelector.select("PREMIER_PVP_ALLIANCE")` minus the weapons, and so on): Captain Dirgehammer and
  Blazik Fireclaw for Alliance armor, Captain O'Neal and Nixi Fireclaw for the Grand Marshal weapons.
- **Premier set line**: ATT's `-- Rare set: ...` comment, kept only where ItemSparse's `ItemSet` says the
  piece is in a set (359 lines; 134 comments dropped: bracers, belts and the accessories after a class).
- **Premier pieces both sides sell**: the eight Emboldened seals sit under the Alliance in ATT and Lady
  Palanseer's stock selects them too: listed on both sides, unflagged.
- **A Premier piece ATT lacks**: one ForeverDB saw a Premier quartermaster sell, named `Premier ...`, joins
  the list its nearest lower and higher ids on that side share (both, or it is left out and logged):
  Premier Chain Headguard, Horde Hunter.
- **Quartermasters' goods**: the vendor's ATT stock (explicit and sym). A client `RequiredPVPRank` would
  show as `Needs rank N, Title.`; none of these has one, so where classic-db had one the tooltip says
  `Classic needed rank 11, Commander. Forever's item data names no rank; not yet checked in game.` (the
  war mounts and battle standards, 10 items). An empty row proved wrong for Alterac Valley's standings, so
  it is not read as "no rank"; check one in game before dropping the classic rank.

## Counts (build 1.60.1.71309)

8 groups, 48 lists, 1181 entries, 1008 items; 234 KB. Premier gear 538 items (Alliance 273, Horde 265;
each group shows 273 with the eight seals both sides sell), of which 153 have a cost in ATT, all filed
under the Alliance. Quartermasters' goods 26 entries.
Battleground items with no standing 48.

## What the data does not say (read before trusting a number)

- **Premier costs**: ATT lists them for the Alliance's Rare sets and the seals only. The epic set pieces
  and the Horde's Premier pieces show a blank column and "No cost known yet." The Horde group's tooltip
  says so. Honor prices for the mirrors are not guessed.
- **The classic rank gear is not listed.** The client still has 449 items with a rank requirement, but
  ATT files them in `.nyi/pvp gear.lua` as never implemented ("the WoW Forever quartermasters only sell
  the Premier versions"), and ForeverDB saw none sold in Forever. The generator throws if one of them
  reaches the tab.
- Care packages and similar quest rewards show `Quest` where a quest gives them.
- ATT puts the Premier pieces in Alliance and Horde sections only; class lists combine its Epic and Rare
  sets, epic first.
- Client leftovers (no source anywhere, unknown to classic-db and ATT) stay out, as on the Factions tab:
  here the "Tabard Project (Aidan)" test item behind Arathi Basin.
- Battleground faction names come from the hand table `FACTION_IDS` and ATT's names in gen-factions.js.

## Regenerate

`node tools/lootbrowser-data/gen-pvp.js <build>` (about 30 seconds; local files only, nothing is
downloaded). It needs `gen-factions.js` beside it. run.js fails when the file's build is not the
allowlist's.
