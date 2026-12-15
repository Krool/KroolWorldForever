# KW Map Icons

- **Folder:** KW_MapIcons
- **CurseForge:** project 1866210, https://www.curseforge.com/wow/addons/kw-map-icons (created 2026-12-10; description, summary, Ko-fi, GitHub source and GPLv3 set in the console).
- **Main category:** Map & Minimap.
- **Relations:** QuestieDB (optional dependency).
- **Logo:** `standalone/logos/mapicons.png`
- **Status:** first released with 0.45.0 (2026-12-10); on the owner's game only before that (docs/features/mapicons.md).
- **Media:** the grid over The Barrens and the Wailing Caverns pin (2026-12-12, `docs/media/mapicons/grid-and-barrens.png`, `docs/media/entrances/wailing-caverns.png`).

## Summary

Dungeons, raids, boats, zeppelins and portals, and with QuestieDB the townsfolk and vendors, on your world map and minimap in WoW Forever. Each kind has its own switches for zone maps, continent maps and the minimap, a size and an opacity.

## Description

- Every dungeon and raid door, boat dock, zeppelin tower and portal, and the Deeprun Tram, gets an icon on the world map, and on the minimap when one is near.
- With the [QuestieDB](https://www.curseforge.com/wow/addons/questiedb) addon, the townsfolk too: flight masters, innkeepers, bankers, auctioneers, mailboxes, transmogrifiers, repair, your class's trainers (a hunter's pet trainers and a warlock's demon trainers too), profession and riding trainers, weapon masters, battlemasters, barbers, spirit healers, forges, anvils, moonwells, meeting stones, and for hunters stable masters, for mages portal trainers. And vendors: food, drink, your class's reagents, poisons (rogues), arrows and shot (hunters, warriors and rogues), trade supplies, bags, and healing and mana potions. They wear the game's own icons, as Questie draws them: a cooking trainer shows Cooking's, a forge Smelting's.
- A right click on the button in the world map's corner opens a menu with a checkbox per kind, as Questie's does, and the map changes as you tick. A left click on that button hides or shows every Map Icons icon on the world map.
- One grid sets them all: a row per kind, with switches for zone maps, continent maps and the minimap, a size and an opacity. Open it with `/kwmap` or More Options in that menu. Flight masters, innkeepers, mailboxes, meeting stones and the trainers of your class and professions start on for zone maps; the other townsfolk and the vendors start off.
- Hover a townsfolk icon for its name, title, zone and how far it is; click it to put the game's map pin on it. `/kwmap bank` names the nearest banker, and `/kwmap go mailbox` puts the map pin on the nearest mailbox.
- On continent maps, a town's townsfolk share one icon whose tooltip lists who is there; a click opens the town's map. A setting gives them an icon each instead.
- Only your faction's townsfolk show, and only your class's trainers. With Only For My Professions (on at first, a switch in the grid), profession trainers show only for your professions, forges only to miners, anvils only to blacksmiths and engineers, and moonwells only to tailors; a character with no profession sees none of them until it learns one. Forges and anvils show only in towns and cities (two settings, on at first): the ones at camps, mines and ruins stay off the map. An NPC who is two kinds (an innkeeper who sells food) is one icon, its tooltip naming both.
- On the minimap, the nearest of each townsfolk kind can wait on the edge when none is in sight (a setting, off at first).
- QuestieDB is read, never changed. Without it, the dungeon, raid and travel icons still work.
- Next to Questie, a kind Questie's Townsfolk menu already draws is left to it, map by map, so none shows twice. Turn on Show Both With Questie to draw both. Mailboxes are the ones Questie draws.
- Hover a dungeon for its name, whether it is a dungeon or a raid, its levels (each wing's too, for Scarlet Monastery, Dire Maul and Blackrock Spire) and its zone. Hover a dock for the town the boat or zeppelin goes to, whose town that is, how long a round trip takes and how long it waits. Click a dock on the world map to show where it goes.
- Forever's own map shows no entrances. The doors come from the game's own data, for the 28 dungeons and 4 raids Forever's dungeon finder lists. Forever's nine new dungeons have no door in the game's data: their icons are placed from the [OpenMap](https://www.curseforge.com/wow/addons/openmap) addon's map data (MIT License).
- Levels: Data from [ForeverDB.net](https://foreverdb.net), the levels the Forever client gives each dungeon and raid. For five of Forever's new dungeons, the range Blizzard lists, from [AllTheThings](https://github.com/ATTWoWAddon/AllTheThings) (MIT License).
- The boat and zeppelin routes come from the game's own data too, so the new ones, such as Stormwind to Darkshore, are there with the classic ones. On the new routes the round trip is an estimate. It cannot tell when the next boat arrives, or whether a route is running yet.
- Minimap icons show only inside the minimap's range, and turn with it when Rotate Minimap is on.
- Turning Map Icons off takes every icon off. Dungeon Entrances and Boats And Zeppelins can each be turned off on their own.
- `/kwe` names the nearest dungeon door, and `/kwe go <name>` puts the game's map pin on one. `/kwb` names the nearest dock, and `/kwb go` puts the pin on it. `/kwmap help` lists the commands, and `/kwmap settings` opens the settings.
- With the [OpenMap](https://www.curseforge.com/wow/addons/openmap) addon's map showing, the dungeon icons and the townsfolk step aside, as OpenMap draws its own. So do the boats, unless Show On OpenMap's Map is on.
- It holds [KW Dungeon Entrances](https://www.curseforge.com/wow/addons/kw-dungeon-entrances) and [KW Boats And Zeppelins](https://www.curseforge.com/wow/addons/kw-boats-and-zeppelins): install this one or either of those. Next to this one, they switch themselves off. Its settings are its own: they start from the defaults.

Settings: Esc > Options > AddOns > KW Map Icons.

Part of [Krool World Forever](https://www.curseforge.com/wow/addons/krool-world-ui), the bundle with every KW addon in one. Its page links each of them. Install one or the other: next to the bundle, this copy switches itself off.

**Found a bug, or want something added?** Comment on this page, or open an issue on [GitHub](https://github.com/Krool/KroolWorldForever/issues). For a bug, type `/kwmap errors` in game and include what it prints.

Open source (GPL-3.0): https://github.com/Krool/KroolWorldForever

[Donate](https://ko-fi.com/kroolworld)
