# KW Loot Browser

- **Folder:** KW_LootBrowser
- **CurseForge:** project 1864507, https://www.curseforge.com/wow/addons/kw-loot-browser (created 2026-12-09)
- **Main category:** Boss Encounters.
- **Relations:** Auctionator, optional.
- **Logo:** `standalone/logos/lootbrowser.png`
- **Status:** released with 0.43.0 (2026-12-09); the wishlist and the tooltip lines since 0.44.0.
- **Media:** `docs/media/lootbrowser/`, stills from the owner's screen recording (2026-12-09): `dungeons-tooltip.png`
  ("A boss's drops"), `upgrades.png`, `crafting.png`, `factions.png`, `world-drops.png` (titled by tab).

## Summary

What every dungeon and raid boss in WoW Forever drops, with chances measured in Forever. Every item tooltip says where it drops. A wishlist, and tabs for crafting, factions, PvP, sets, world drops and upgrades for your level.

## Description

- `/kwloot` opens a window: every dungeon and raid on the left, by level; the chosen one's bosses in order, then its rares, its trash and its zone drops; and on the right what each drops, best first, with the chance per kill.
- Chances are measured in Forever where ForeverDB.net's or Drop Tables' players recorded 10 or more looted kills of that boss, marked with a green star. Elsewhere the chance is Classic's, which Forever may have changed. An item Forever added to a classic boss says so.
- Forever's nine new dungeons have their own lists. A drop players have not counted often enough yet shows a ? for its chance.
- Raids Forever has not opened yet sit last, under Not Open Yet, and say so.
- Hover a boss or rare for what it is immune to: stun, fear, taunt, bleed, poison, a school and more, each with the icon of a spell it stops. Every one is listed, since a group fights it. From Classic's creature data, so Forever may differ.
- Hover an item for its tooltip. Shift-click links it in chat, Ctrl-click tries it on. A check mark shows an item you already have.
- More tabs under the window:
  - **Crafting:** what each profession makes, every enchant by the slot it goes on with what it does, how each recipe is learned, and what its materials cost: Auctionator's prices, or the vendor's where that is cheaper.
  - **Factions:** what each reputation's vendors sell, by standing.
  - **PvP:** battleground reputation gear, gear bought with Marks of Honor, and rank gear.
  - **Sets:** every item set, its bonuses, and where each piece comes from, with Forever's Tier 0.5 spec pieces and the quests that give them.
  - **World Drops:** gear by level, recipes, and what Forever added, zone by zone, to dungeons' quests, and elsewhere (the Undermine Trader, library books, holidays).
  - **Upgrades:** pick a slot and a level range, such as your next 3 levels, and it lists the items that beat what you wear, best first, with where each comes from. Pick All for the best 5 of every slot, the slot with the biggest gain first. It weighs stats by the ones you choose, the ones it reads from your gear, or your spec's stat weights (your spec is the talent tree with the most points; weights from [WoWSims](https://wowsims.com/forever)). Click one a boss drops to open that boss.
  - **Wishlist:** Alt-click any item in the window to put it on your wishlist (a star marks it, and the bosses that drop it), and again to take it off. The tab lists your wishlist by the dungeon or raid that drops each item, with the chance. Each character keeps its own, and your other characters' lists are there too.
- Every item tooltip, in your bags, chat links and the auction house, says where the item drops: the bosses, trash and zones, with the chance, and for gear its quests, vendors and other sources. Hold Shift for more than three. It also says whose wishlist the item is on. A setting turns the drop lines off.
- Gear you could wear says on its tooltip how many points it would add or lose against what you wear in its slot, scored the way Upgrades scores (your stats or your spec's weights, and the hit cap). When the swap would break or complete a set bonus, it says which and counts its stats. Hold Shift for each stat's part. A setting turns it off.
- Tick Buyable to list only items with an auction price, on every tab; Upgrades then shows the price beside each item. It needs [Auctionator](https://www.curseforge.com/wow/addons/auctionator) and its scans. Upgrades leaves out gear with random stats ("of the Bear").
- A long list or search shows a bar while it works, and the game keeps running.
- The search box looks through every tab at once, the one you are on first: items, bosses, dungeons and lists by name. `/kwloot <name>` opens that dungeon, raid or boss.
- A minimap button opens and closes it, and a right-click opens its settings. Drag it around the edge to move it; it follows a square minimap too. When another addon has loaded LibDBIcon (Questie, BugSack and many more), minimap addons and button bars can gather it. Titan Panel and other LibDataBroker displays list it as well. A setting hides it.
- The first time, it opens on the dungeon you are in, or one for your level; after that, where you left it. Drag the corner to resize it: the window keeps its size and place, and each tab keeps its scroll. The Opacity slider at the bottom lets the world show through it.
- Options: show trash drops, hide unlikely drops, show both factions' items, show only buyable items, show where items drop on tooltips, show upgrade points on tooltips, show world drops on bosses, show boss immunities, how wide item tooltips are, and the minimap button.
- It only shows: it never equips, buys or uses anything.

Settings: Esc > Options > AddOns > KW Loot Browser.

Data from [ForeverDB.net](https://foreverdb.net): the drops its players recorded in WoW Forever and their measured chances, vendors, item stats, item sets and recipe sources. Data from [Efficient Games](https://efficient.games) (EG Link), licensed under [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/), joined with the other sources. Drop counts from [Forever Drop Tables contributors](https://github.com/valcheffnet/DropTables), licensed under [CC BY-SA 4.0](https://creativecommons.org/licenses/by-sa/4.0/), made into chances and used where they rest on more kills. Bosses, trash and Classic's chances from [cmangos classic-db](https://github.com/cmangos/classic-db) (GPL-3.0). The dungeons and items Forever added from [AllTheThings](https://github.com/ATTWoWAddon/AllTheThings) (MIT). What bosses are immune to from [VMaNGOS](https://github.com/vmangos/core) (GPL-2.0-or-later). Some quest titles from [QuestieDB](https://github.com/Questie/QuestieDB) (GPL-3.0).

Part of [Krool World Forever](https://www.curseforge.com/wow/addons/krool-world-ui), the bundle with every KW addon in one. Its page links each of them. Install one or the other: next to the bundle, this copy switches itself off.

**Found a bug, or want something added?** Comment on this page, or open an issue on [GitHub](https://github.com/Krool/KroolWorldForever/issues). For a bug, type `/kwloot errors` in game and include what it prints.

Open source (GPL-3.0): https://github.com/Krool/KroolWorldForever

[Donate](https://ko-fi.com/kroolworld)
