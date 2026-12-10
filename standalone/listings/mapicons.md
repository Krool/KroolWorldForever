# KW Map Icons

- **Folder:** KW_MapIcons
- **CurseForge:** not created yet (held, 2026-12-10).
- **Main category:** Map & Minimap.
- **Relations:** none.
- **Logo:** `standalone/logos/mapicons.png`
- **Status:** held: on the owner's game only (docs/features/mapicons.md).
- **Media:** none yet.

## Summary

Dungeon and raid entrances, boat docks, zeppelin towers, portals and the tram on your world map and minimap in WoW Forever. Each kind has its own switches and size. It holds KW Dungeon Entrances and KW Boats And Zeppelins.

## Description

- Every dungeon and raid door, boat dock, zeppelin tower and portal, and the Deeprun Tram, gets an icon on the world map, and on the minimap when one is near.
- Hover a dungeon for its name, whether it is a dungeon or a raid, and its zone. Hover a dock for the town the boat or zeppelin goes to, whose town that is, how long a round trip takes and how long it waits. Click a dock on the world map to show where it goes.
- Forever's own map shows no entrances. The doors come from the game's own data, for the 28 dungeons and 4 raids Forever's dungeon finder lists. Forever's nine new dungeons have no door in the game's data: their icons are placed from the [OpenMap](https://www.curseforge.com/wow/addons/openmap) addon's map data (MIT License).
- The boat and zeppelin routes come from the game's own data too, so the new ones, such as Stormwind to Darkshore, are there with the classic ones. On the new routes the round trip is an estimate. It cannot tell when the next boat arrives, or whether a route is running yet.
- One settings page, a section per kind. Dungeons and raids: zone maps, continent maps, icon size and opacity, each set on its own. Boats and zeppelins: continent maps, pin size, and OpenMap's map. The minimap: dungeons, raids, and boats and zeppelins each on or off, and one icon size.
- Minimap icons show only inside the minimap's range, and turn with it when Rotate Minimap is on.
- Turning Map Icons off takes every icon off. Dungeon Entrances and Boats And Zeppelins can each be turned off on their own.
- `/kwe` names the nearest dungeon door, and `/kwe go <name>` puts the game's map pin on one. `/kwb` names the nearest dock, and `/kwb go` puts the pin on it. `/kwmap settings` opens the settings.
- With the [OpenMap](https://www.curseforge.com/wow/addons/openmap) addon's map showing, the dungeon icons step aside, as OpenMap draws its own. So do the boats, unless Show On OpenMap's Map is on.
- It holds [KW Dungeon Entrances](https://www.curseforge.com/wow/addons/kw-dungeon-entrances) and [KW Boats And Zeppelins](https://www.curseforge.com/wow/addons/kw-boats-and-zeppelins): install this one or either of those. Next to this one, they switch themselves off. Its settings are its own: they start from the defaults.

Settings: Esc > Options > AddOns > KW Map Icons.

Part of [Krool World Forever](https://www.curseforge.com/wow/addons/krool-world-ui), the bundle with every KW addon in one. Its page links each of them. Install one or the other: next to the bundle, this copy switches itself off.

**Found a bug, or want something added?** Comment on this page, or open an issue on [GitHub](https://github.com/Krool/KroolWorldForever/issues). For a bug, type `/kwmap errors` in game and include what it prints.

Open source (GPL-3.0): https://github.com/Krool/KroolWorldForever

[Donate](https://ko-fi.com/kroolworld)
