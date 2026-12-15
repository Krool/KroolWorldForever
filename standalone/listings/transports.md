# KW Boats And Zeppelins

- **Folder:** KW_BoatsAndZeppelins
- **CurseForge:** project 1815725, https://www.curseforge.com/wow/addons/kw-boats-and-zeppelins (created 2026-11-18)
- **Main category:** Map & Minimap.
- **Relations:** none.
- **Logo:** `standalone/logos/transports.png`
- **Status:** released with 0.22.0 (2026-11-18).
- **Media:** `docs/media/transports/dock-tooltip.png` ("A dock's pin and its tooltip") and
  `continent-map.png` ("Docks on the continent map"; its caption says the small grey icons and the
  quest marks are Questie's).

## Summary

A pin on the world map at every boat dock and zeppelin tower in WoW Forever, saying which town it goes to, whose town that is and how long a round trip takes. The routes come from the game's own data, so Forever's new boats are there too.

## Description

- Every boat dock and zeppelin tower gets a pin on the world map. Hover it for the town the boat or zeppelin goes to, how long a round trip takes, and how long it waits at the dock.
- Click a pin to show where it goes: the map opens on that zone. A pin with two destinations shows each in turn. Right-click zooms out, as anywhere on the map.
- The round trip is worked out from the route's length at the classic boats' speed, and given to the nearest minute. On the classic routes it matches the classic game's timings. On Forever's new routes it is an estimate.
- A town that belongs to one side says (Horde) or (Alliance), in red when it is not yours.
- Zone maps show their docks. Continent maps and the world map can show them too, or not.
- Two boats or zeppelins that leave from one place share a pin, which lists both destinations.
- Zone maps also show the Deeprun Tram and the portal between Rut'theran Village and Darnassus.
- High Order Skyborne also get a pin at Dalaran's portal to Stormwind, on zone maps. Other characters do not see it.
- `/kwb` lists the boats and zeppelins of the zone you are in, or names the nearest dock. `/kwb <place>` lists what goes to a place. `/kwb go` puts the game's map pin on the nearest dock. `/kwb all` lists every dock. With [TomTom](https://www.curseforge.com/wow/addons/tomtom) installed, the map pin also points its arrow there.
- The routes are read from the game's own data, so the new ones, such as Stormwind to Darkshore, are there with the classic ones. It cannot tell when the next boat arrives, or whether a route is running yet.
- Options: show on zone maps, show on continent maps, show the portals and the tram, the pin size and opacity, and show on OpenMap's map.
- With the [OpenMap](https://www.curseforge.com/wow/addons/openmap) addon, its map shows its own boats and zeppelins, and these pins step aside there. Prefer these? Turn on Show On OpenMap's Map (in these settings or OpenMap's menu) and turn off Boats and Zeppelins in OpenMap's menu: the pins then cover all of OpenMap's map, and a click glides it to the destination.
- Want them on the minimap too, with dungeon doors, flight masters, innkeepers, trainers and vendors? [KW Map Icons](https://www.curseforge.com/wow/addons/kw-map-icons) holds this addon and more. Next to it, this one switches itself off.

Settings: Esc > Options > AddOns > KW Boats And Zeppelins.

Part of [Krool World Forever](https://www.curseforge.com/wow/addons/krool-world-ui), the bundle with every KW addon in one. Its page links each of them. Install one or the other: next to the bundle, this copy switches itself off.

**Found a bug, or want something added?** Comment on this page, or open an issue on [GitHub](https://github.com/Krool/KroolWorldForever/issues). For a bug, type `/kwb errors` in game and include what it prints.

Open source (GPL-3.0): https://github.com/Krool/KroolWorldForever

[Donate](https://ko-fi.com/kroolworld)
