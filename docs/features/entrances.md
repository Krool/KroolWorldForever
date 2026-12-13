# Dungeon Entrances (feature)

**0.40.0 (2026-12-08), as a bundle feature and as KW Dungeon Entrances.** From a player's comment on
KW Boats And Zeppelins' page (antarek, 2026-12-07), who asked for NPC, travel, dungeon and raid
icons with a switch per map and a size and opacity per kind. The owner uses Questie's Townsfolk
icons for the NPCs and chose to build only what Questie does not do: dungeon and raid doors. After
the comparison below (OpenMap already draws most of the ask), the owner first dropped a wider map
icons addon and shipped this one alone, then the same day chose to build it after all, in the
bundle: this feature folds into Map Icons. KW Dungeon Entrances first had no CurseForge page
(2026-12-08); on 2026-12-10 the owner kept it as its own addon beside Map Icons, and its page is
project 1865837 (docs/features/mapicons.md).

**A pin on the world map at the door of every dungeon and raid.** Hover a pin for its name, whether
it is a dungeon or a raid, and its zone.

- **Settings, per kind:** Dungeons On Zone Maps, Dungeons On Continent Maps (the world map too),
  the same two for raids, Dungeon Icon Size and Raid Icon Size (12 to 40, default 24), Dungeon Icon
  Opacity and Raid Icon Opacity (20 to 100, default 100). A shared pin that holds a dungeon shown
  on that map takes the dungeon's look; otherwise the raid's.
- **Shared pins:** doors within 400 yards of each other on one continent, directly or through
  another door, are one pin at their middle (`ns.GROUP`). Only Blackrock Mountain's four do (BRD,
  BRS, MC, BWL; up to 460 yards apart, linked through Molten Core and Blackrock Spire).
- **`/kwe`** names the doors on the zone map you are on, or the nearest on your continent;
  `/kwe <name>` finds an instance by the client's name or the English one, nearest first;
  `/kwe go [name]` puts the game's map pin on that instance's own door (not the shared pin's
  middle), on its zone map, or the continent's; `/kwe all` lists every one and names the finder's
  dungeons with no door.
- Never on a dungeon's or a cave's map. Display only: a click goes through to the map.

## Where the doors come from

- **Forever's map shows none.** Blizzard's map draws entrances from the dungeon journal
  (`DungeonEntranceDataProvider` in `Blizzard_SharedMapDataProviders`, added by the forever
  branch's `Blizzard_WorldMap.lua`; it calls `C_EncounterJournal.GetDungeonEntrancesForMap`). Forever's
  client has no `JournalInstance` table at 71309 (wago.tools: "Table not found"; retail has it), so
  there is nothing for it to draw. Should the call ever answer for a map, the feature draws none of
  its own there (`ns.GameShows`).
- **The door is the Map table's corpse point** (`Corpse_0`, `Corpse_1` on `CorpseMapID`): where
  the game puts a player's body when they die inside, outside the portal. Deadmines' is
  -11207.8, 1681.2, at the portal under Moonbrook.
- **Which instances:** those `LFGDungeons` (Forever's dungeon finder, TypeID 0) lists. The Map
  table also holds test maps, an unused Scarlet Monastery, Season of Discovery's maps and both
  Ahn'Qiraj instances and Naxxramas, which the finder does not list at 71309. When a build adds one
  to the finder, regenerating picks it up.
- **Forever's nine new dungeons have no corpse point:** Alcaz Prison, Blackmaw Hold, City of
  Dalaran, Excavation Site: Wetlands, Hall of Thanes, Krol'dok Stronghold, Ruins of Lordaeron, The
  Drowned City, The Shaper's Terrace. Since 2026-12-10 (owner's OK) their doors come from OpenMap's
  `Data/Forever/Places.lua` (v0.8.17, MIT, credited in NOTICE and README): a spot on the zone's map,
  placed in the world with that zone's `UiMapAssignment` row (`BY_HAND` in the generator; the rows
  carry `hand = true`). A build that gives one a corpse point wins. Loot Browser's generator still
  counts the `hand` rows as its "new dungeons", as it did when they sat in `Data.missing`, which is
  empty now (`/kwe all` names anything left in it). Not yet checked in the game: the owner's test.
- `tools/entrances-data/gen-data.js <build>` writes `Data.lua`; `run.js` fails when its build
  differs from the API allowlist's.

## Levels (0.45.4, the owner's request)

- A pin's tooltip says each instance's levels ("Dungeon, levels 15-24", "Raid, level 60"), and so
  do `/kwe`'s lines. A lone instance whose wings differ lists them, lowest first: Scarlet
  Monastery (Graveyard 30-38, Library 33-41, Armory 36-44, Cathedral 38-46, the instance 30-46),
  Dire Maul (East 54-60, North and West 56-60) and Blackrock Spire (Lower 55-60, Upper 59-60).
  Stratholme's two gates share 58-60, so they are not listed. A shared pin (Blackrock Mountain)
  gives each instance's range only.
- **Source:** the same numbers Loot Browser shows, through `levelsOf` in
  `tools/lootbrowser-data/sources.js`: ForeverDB_Helper's `Dungeons.lua` (the levels the Forever
  client gives, `lvSrc = "f"`), else ForeverDB's `Loot.lua`, else, for The Drowned City, Blackmaw
  Hold, Alcaz Prison, The Shaper's Terrace and Krol'dok Stronghold, the range AllTheThings' Forever
  database says Blizzard lists. Data from ForeverDB.net (its credit line heads `Data.lua`) and
  AllTheThings (MIT, its notice in `Data.lua`): NOTICE, README and both KW listings credit them.
- Not Forever's own tables: ContentTuning (each finder dungeon's `ContentTuningID`) holds one level
  per dungeon at 71309 (`MinLevelSquish` = `MaxLevelSquish`: Wailing Caverns 17, the Deadmines 16),
  not a range.

## Names and icons

- **Names:** `GetRealZoneText(<map id>)` names an instance in the player's language; the data's
  English name stands in while it answers "". Not seen in the game yet.
- **Icons:** `dungeon` and `raid` (UiTextureAtlasMember 6091 and 6092, sheet 647 at 71309), the
  sheet of Boats And Zeppelins' boat, which is seen in the game. These two are not seen yet.

## How the pins are drawn

As Boats And Zeppelins': plain frames on the world map's canvas, placed the way Blizzard places its
pins, hooks added once on `OnMapChanged`, `OnCanvasScaleChanged`, `OnCanvasSizeChanged`, `OnShow`
and `OnHide`. Both features hook the same map; the test stub's `HookScript` now chains, like the
client.

## Not in it

- **Minimap icons.** A lot of work for little, and the game hides the player's place inside
  instances.
- **NPC icons** (trainers, flight masters, innkeepers): Questie's Townsfolk icons do them.
- **Level ranges:** Forever's `ContentTuning` rows carry no plain level columns at 71309.

## Other addons (checked 2026-12-07)

- **Questie** (12.18.0 in the owner's install): Townsfolk icons from its NPC data (class and
  profession trainers, flight masters, innkeepers, bankers, auctioneers, mailboxes, repair, spirit
  healers, meeting stones and more), each type on or off everywhere at once. One switch, Hide Icons
  On Continents, takes every Questie icon off continent and world maps, quest icons included (its
  copy of HereBeDragons-Pins checks `hideIconsOnContinents`). One Townsfolk size for the map and one
  for the minimap; one fade setting. No dungeon entrances. The owner finds some of its continent
  pins in the way (2026-12-07).
- **HandyNotes: MapNotes Forever** (project 1788991, 29K downloads, 1.0.5 on 2026-12-01; needs
  HandyNotes): instance entrances, portals, ships, zeppelins, exits; Zones, Minimap, Continent,
  Azeroth and Capitals tabs, each icon on or off per tab. NPC services (bank, auctioneer,
  innkeeper, barber, flight points, spirit healer) in capitals only; no class trainers. Size and
  opacity per type: not on its page.
- **HandyNotes: Forever Instances** (project 1705663, 393 downloads, 1.2.1 on 2026-09-27; needs
  HandyNotes): dungeon and raid entrances, Forever's new ones included, on zone and continent maps
  and the minimap, with dungeon, raid, classic and new filters, level ranges and player counts.
  All Rights Reserved: its coordinates cannot be copied.
- **OpenMap** (v0.8.17 in the owner's install, CurseForge 1735937, MIT; no HandyNotes): one stitched
  world map. It already draws dungeon and raid entrances with level ranges (Data/Forever/Places.lua,
  the same corpse points, plus Forever's new dungeons placed by hand on their zone maps: all nine in v0.8.17),
  boats, zeppelins, flight masters, and townsfolk from Questie's NPC database (each kind a switch,
  each shown only from its own zoom, so none at continent zoom; overlapping ones decluttered). One
  icon size for all of it, and no minimap icons. It keeps Questie's icons on its map and honors
  Questie's Hide Icons On Continents (Map/Extras.lua). Its API (API.lua, docs/api.md) gives an addon
  that draws on the canvas the world-to-canvas position and the frame level to sit above its art.
  A pin on Blizzard's canvas shows only for the map under its view, over or under OpenMap's own
  icon, so since 0.40.0 this feature and Boats And Zeppelins hide their pins while OpenMap's map
  shows (`root.Map.OpenMapShowing`: `OpenMapAPI.IsStitched()`, or its controller view), and
  `OpenMap_StitchedChanged` (`root.Map.WatchOpenMap`) brings them back. OpenMap loads after us,
  so the watch is tried again at each ADDON_LOADED.
- So the comment's whole ask (NPCs by type, a switch per map level including the minimap, size and
  opacity per type, no HandyNotes) is in none of them. QuestieDB's public API (`GetLibQuestieDB`, read through
  `root.QuestieDB()` since 0.44.3; `Enum.npcFlags`, Forever NPC corrections) has the NPC data; Skill-Up Odds already reads its
  vendors. The minimap is workable in Forever: Questie's copy of HereBeDragons-Pins uses
  `C_Minimap.GetViewRadius`, and `GetPlayerFacing` is in the API list.

## Still to check in the game

That the icons draw, that the pins stand at the doors (Deadmines, Wailing Caverns, Blackrock
Mountain), the client's instance names, that a click on a pin still moves the map, on the
windowed and the maximized map, and that the pins go when OpenMap's map is on and come back when it
is off.
