# Map Icons (planned)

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
2. **Map Icons:** Dungeon Entrances and the boats in one feature, with one settings grid: a row per
   kind, a column each for continent maps, zone maps and the minimap, and a size and an opacity per
   kind. On OpenMap's map, per kind, whose icons show: ours or OpenMap's (defaults: OpenMap's
   dungeons, which have level ranges and 7 of Forever's 9 new dungeons; our boats). Minimap pins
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
  placed the way Boats And Zeppelins' are vanish on its map until the fight ends (0.42.1). Weigh
  HereBeDragons-Pins (which Questie embeds, and which the minimap needs anyway) for Map Icons:
  check its license before embedding it.
- **HandyNotes: MapNotes Forever** draws the same kinds: say so on the page, nothing more.

## How the bundle and the standalone share the boats

KW Boats And Zeppelins is built from `Features/Transports`. In the bundle, Map Icons draws the
boats, so Transports there must stop drawing its own (an embedded provider, as Disenchant is for
Least Valuable, or a feature Map Icons switches off) without changing the standalone. Settle this
at step 2, with a migration of the bundle's Boats And Zeppelins and Dungeon Entrances settings.
