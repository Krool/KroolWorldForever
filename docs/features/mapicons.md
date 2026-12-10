# Map Icons (held: step 2 built 2026-12-10, in the owner's test)

The owner's decision (2026-12-08), after comparing Questie, OpenMap and the HandyNotes plugins
(docs/features/entrances.md, "Other addons"): they like controlling which icons show where, find
some of Questie's continent pins in the way, and want one map icon feature of their own that works
well with Questie, OpenMap and other popular addons.

## Decisions

- **The full feature is in Krool World Forever (the bundle).** Map Icons takes in Dungeon
  Entrances and draws boats and zeppelins too.
- **KW Boats And Zeppelins stays as it is,** its own lightweight addon and CurseForge page, for
  players who want only that.
- **KW Dungeon Entrances stays its own addon too, with a CurseForge page** (owner, 2026-12-10,
  replacing the 2026-12-08 call that folded it into Map Icons with no page). Three addons, then:
  the full one, dungeons only, and boats and zeppelins only.
- **KW Map Icons ships as its own addon too** (owner, 2026-12-08), like every feature, with its own
  CurseForge page (Map & Minimap; QuestieDB an optional relation, for the townsfolk). The name
  stays Map Icons (owner, 2026-12-10, asked between it and Map Pins).
- **No doubles:** KW Boats And Zeppelins and KW Dungeon Entrances yield to KW Map Icons as every
  standalone yields to the bundle (Startup in standalone/CLAUDE.md: today it checks only for the
  bundle), with one chat line saying so. KW Map Icons' page names the two as the lighter options,
  and theirs point to Map Icons for more.
- **The reply to antarek** (KW Boats And Zeppelins' page, 2026-12-07) waits until Map Icons ships;
  the owner posts it, or approves its text.

## Steps

1. **Boats (0.42.0, done):** a click shows where a pin goes, and Show On OpenMap's Map puts the
   pins on OpenMap's map (docs/features/transports.md).
2. **Map Icons (built 2026-12-10, held; 599727d, and 5734db3 for the new dungeons' doors; as
   built, see the next section: no grid, and the OpenMap dungeon option not yet):** Dungeon
   Entrances and the boats in one feature, with one settings grid: a row per
   kind, a column each for continent maps, zone maps and the minimap, and a size and an opacity per
   kind. On OpenMap's map, per kind, whose icons show: ours or OpenMap's (defaults: OpenMap's
   dungeons, which have level ranges; our boats). Minimap pins
   as Questie's copy of HereBeDragons-Pins does them (`C_Minimap.GetViewRadius`, `GetPlayerFacing`).
3. **Townsfolk:** flight masters, innkeepers, class and profession trainers, bankers, auctioneers,
   repair, mailboxes and spirit healers from QuestieDB's NPC data (`root.QuestieDB()`, then `lib.Npc`, as Skill-Up
   Odds reads its vendors; never the globals, root CLAUDE.md). The player turns off the same Townsfolk types in Questie; Questie keeps its
   quest icons. Without QuestieDB, travel and dungeons still work.

## Working with the others

- **Questie:** its data is read, never copied; its settings are never changed. Hide Icons On
  Continents is all or nothing (quest icons too), which is what Map Icons' per-kind columns fix.
- **OpenMap:** its API places pins over its whole map (`CanvasFromWorldPos`), puts our switches in
  its menu (`RegisterMenuToggle`) and glides its map (`ShowWorld`). It cannot read or change
  OpenMap's own switches, so the player turns off OpenMap's matching kinds. In a fight it hides
  Blizzard's canvas under a view of its own and carries only HereBeDragons' pins onto it, so pins
  placed the way Boats And Zeppelins' are vanish on its map until the fight ends (0.42.1).
  HereBeDragons-Pins was weighed for that and for the minimap: BSD, but Map Icons draws its own
  minimap pins (below) and stays free of a library; OpenMap's fight view is the one thing lost.
- **HandyNotes: MapNotes Forever** draws the same kinds: say so on the page, nothing more.

## How the three addons share the code (step 2 design, 2026-12-10)

**Parts.** Dungeon Entrances and Boats And Zeppelins stay whole features, with their own files,
options, saved slices, slash words and suites. Where Map Icons is loaded (the bundle and KW Map
Icons), they are its *parts*: `root.ID.parts = { entrances = "mapicons", transports = "mapicons" }`
(the bundle's Identity.lua; build.js writes it for a standalone from the manifest's `parts`). A part:

- has no hub card and no settings page of its own: its Enabled box and options show on Map Icons'
  page, under its title. Its search, slash words (`/kwe`, `/kwb`) and public functions stay.
- is on only while Map Icons is on and its own Enabled box is ticked, so Map Icons' switch turns
  every map icon off, and `/kwf entrances off` still works.
- keeps its saved slice, so nothing migrates: a bundle player's dungeon and boat settings are
  already Map Icons' settings. Setups keeps saving them as before.

So the bundle has one Map Icons card where Dungeon Entrances and Boats And Zeppelins were, and
nothing is drawn twice. In KW Boats And Zeppelins and KW Dungeon Entrances nothing changes, except
that they also yield to KW Map Icons (manifest `yieldTo`, checked at PLAYER_LOGIN beside the
bundle).

**Map Icons' own code** (Features/MapIcons): the page, the hub card, `/kwmap` (it names `/kwe` and
`/kwb`), and the minimap. A part hands it what to draw (`F.MinimapPins()`: world spot, icon, size,
opacity, tooltip lines), and Map Icons' options say which kinds show there (Dungeons, Raids, Boats
And Zeppelins On The Minimap) and how big. Townsfolk (step 3) come as a third part.

**The minimap** is drawn by our own code, with the same math as HereBeDragons-Pins (BSD,
`X-License: BSD` in Questie's copy, not embedded): the player's spot and the pin's, divided by
`C_Minimap.GetViewRadius()`, turned by `GetPlayerFacing()` when `rotateMinimap` is on, placed from
the minimap's center. East is the drop in the world's second coordinate, north the rise in its
first (the corpse points' order). One ticker while a minimap kind is on and the minimap shows; none
inside an instance (the game hides the position there). An icon past 0.9 of the radius hides: no
arrow on the rim pointing the way (HereBeDragons' floatOnEdge), not built.

**Not in step 2:** the grid. The Settings panel lays a page out in one column; the kinds are
sections down that column instead. A real grid would need a custom control in Blizzard's panel.

**OpenMap, per kind:** Boats And Zeppelins already has Show On OpenMap's Map (off by default).
Dungeon Entrances gets the same option (off: OpenMap's own dungeons stand in), in its standalone too.
Not built yet; asked the owner 2026-12-10 whether before or after Map Icons ships (no answer yet).
