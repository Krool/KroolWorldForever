# KW Dungeon Entrances

- **Folder:** KW_DungeonEntrances
- **CurseForge:** project 1865837, https://www.curseforge.com/wow/addons/kw-dungeon-entrances (created 2026-12-10; the 2026-12-08 call that gave it no page was reversed, docs/features/mapicons.md)
- **Main category:** Map & Minimap.
- **Relations:** none.
- **Logo:** `standalone/logos/entrances.png`
- **Status:** first released with 0.40.0 (2026-12-08), on GitHub only until its CurseForge project (2026-12-10).
- **Media:** the Wailing Caverns pin and its tooltip (2026-12-12, `docs/media/entrances/wailing-caverns.png`; taken before 0.45.4's levels line).

## Summary

A pin on the world map at the door of every dungeon and raid in WoW Forever, whose own map shows none. Dungeons and raids each get their own switches for zone and continent maps, an icon size and an opacity.

## Description

- Every dungeon and raid door gets a pin on the world map. Hover it for the dungeon's name, whether it is a dungeon or a raid, its levels, and the zone it is in. Scarlet Monastery, Dire Maul and Blackrock Spire list each wing's levels too.
- Forever's own map shows no entrances. The doors come from the game's own data, for the 28 dungeons and 4 raids Forever's dungeon finder lists.
- Doors close together share a pin: Blackrock Mountain's four are one, and its tooltip lists each.
- Dungeons and raids each have their own settings: show on zone maps, show on continent maps (and the world map), icon size, and opacity. Raids on the continent map but not on zone maps, say, or dungeons faded to half.
- `/kwe` names the dungeons and raids of the zone you are in, or the nearest door. `/kwe <name>` finds one. `/kwe go <name>` puts the game's map pin on its door. `/kwe all` lists every one. With [TomTom](https://www.curseforge.com/wow/addons/tomtom) installed, the map pin also points its arrow there.
- Forever's nine new dungeons, such as the City of Dalaran and Blackmaw Hold, have no door in the game's data: their pins are placed from the [OpenMap](https://www.curseforge.com/wow/addons/openmap) addon's map data (MIT License).
- Levels come from [ForeverDB.net](https://foreverdb.net), which lists the levels the Forever client gives each dungeon and raid. For five of Forever's new dungeons they are the ranges Blizzard lists, from [AllTheThings](https://github.com/ATTWoWAddon/AllTheThings) (MIT License).
- With the [OpenMap](https://www.curseforge.com/wow/addons/openmap) addon's map showing, these pins step aside: OpenMap draws its own dungeon entrances.
- Map pins only: no minimap icons.
- Want them on the minimap too, with the boats and zeppelins, flight masters, innkeepers, trainers and vendors? [KW Map Icons](https://www.curseforge.com/wow/addons/kw-map-icons) holds this addon and more. Next to it, this one switches itself off.

Settings: Esc > Options > AddOns > KW Dungeon Entrances.

Part of [Krool World Forever](https://www.curseforge.com/wow/addons/krool-world-ui), the bundle with every KW addon in one. Its page links each of them. Install one or the other: next to the bundle, this copy switches itself off.

**Found a bug, or want something added?** Comment on this page, or open an issue on [GitHub](https://github.com/Krool/KroolWorldForever/issues). For a bug, type `/kwe errors` in game and include what it prints.

Open source (GPL-3.0): https://github.com/Krool/KroolWorldForever

[Donate](https://ko-fi.com/kroolworld)
