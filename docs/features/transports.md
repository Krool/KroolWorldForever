# Boats And Zeppelins (feature)

**Released in 0.22.0 (2026-11-18)** on the owner's go, as a bundle feature and as KW Boats And
Zeppelins (CurseForge project 1815725). It was held for a few hours first; the owner's two
screenshots from that day are the media in `docs/media/transports/`.

**A pin on the world map at every boat dock and zeppelin tower.** Hover a pin for where it goes.

- Zone maps always show their docks. Continent maps and the world map show them too (option
  **Show On Continent Maps**, on by default). A dungeon's or a cave's map shows none.
- A dock near a zone's edge also shows on the neighbor's map when that map's picture reaches it
  (Stormwind's harbor on Elwynn's map).
- Stops within 100 yards on one continent share a pin: both Orgrimmar zeppelins leave from one
  tower, and the pin lists both destinations.
- The tooltip: **Boat** or **Zeppelin**, a "To <town>, <zone>" line per destination with its
  round trip on the right ("about 6 min round trip", 0.31.1), the dock's own town and zone, and
  how long the transport waits. A stop more than 20 yards above sea level
  is a zeppelin tower.
- `/kwb` lists the docks of the zone you are in, or names the nearest dock when it has none;
  `/kwb <place>` lists what goes to a place; `/kwb go [place]` puts the game's map pin on the
  nearest; `/kwb all` lists every dock with its destinations and the game build the data is from;
  `/kwb options` opens the settings.
- Option **Pin Size** (12 to 36, default 22).
- Display only: a click on a pin goes through to the map.

## Towns, sides and waits (0.27.0)

- **Town:** the generator gives each stop the nearest flight master within 550 yards (`node`, a
  TaxiNodes id, and `town`, its English name before the comma). 19 of the 25 stops have one.
  Stormwind's harbor is 884 yards from its flight master and is named by hand (`TOWN_BY_HAND`).
  The six without: Feathermoon's mainland dock, Tanaris' coast, Riverglades, the stop near
  Dalaran, and both on Zephras Isle. They show their zone, as before.
- **Naming is retried, not redone:** `ns.Docks()` builds the boat list once (`ns.partial`) even when
  the client cannot name a zone yet (Zephras Isle, continent 2991, may not be); each later call asks
  only for the docks still without a name, and the finished list is kept in `ns.docks`. The
  continent lookup behind `DocksOn` keeps only an answer, never a failure.
- **In the player's language:** `C_TaxiMap.GetTaxiNodesForMap(<the continent's map>)` lists the
  flight masters with their names ("Booty Bay, Stranglethorn"); the part before the comma is the
  town. When the client names none, the English `town` of the data is shown. Which of the two
  the live client gives is not seen in the game yet.
- **Side:** `side = "A"` or `"H"` when every flight master within range is one side's (TaxiNodes
  Flags 1 Alliance, 2 Horde). Booty Bay and Ratchet have both and get none. The tooltip adds
  "(Horde)" or "(Alliance)" after the town, red when it is not the player's side
  (`UnitFactionGroup`), grey otherwise. It is the flight master's side, not a rule on who may ride.
- **Wait:** `wait` is TaxiPathNode's Delay at the stop, 60 seconds at every dock (Feathermoon's
  route lists its home dock twice at 30; the generator adds the two). The tooltip says "Waits 1
  minute at the dock".
- **Round trip:** see the next section (0.31.1).
- A zone that already says the town stands alone: "Stormwind City", not "Stormwind, Stormwind
  City".

## Round trips (0.31.1)

Owner, 2026-12-03: "the boat thing says how long it waits but not how long the round trip is".

- **Each route has `trip`**, its round trip in seconds, from the generator. The tooltip puts it
  beside each destination, to the nearest minute (at least 1): "about 6 min round trip". Two
  transports to one place give both ("about 5 or 8 min"; Menethil to Auberdine did, by 295 and 11167,
  until 295 was skipped in 0.45.2).
  Portals and the tram have none.
- **The speed is the server's**, in no client table: the GameObject template of every classic
  transport in cmangos classic-db (`gameobject_template` type 15: data0 the path, data1 moveSpeed
  30, data2 accelRate 1; boats and zeppelins alike).
- **The timing is TrinityCore's** `TransportMgr::GeneratePath`: Catmull-Rom lengths between the
  path's nodes (3 steps a segment), nothing across a map change, and from stop to stop a ramp up
  at 1 yard/s/s to 30 yards/s and down again. A leg of D yards takes D/30 + 30 s, or 2 sqrt(D)
  when it is under 900 yards. The round trip adds every stop's Delay.
- **Checked** on build 71139 against classic-db's `transports.period`: all eight classic paths
  within 0.3 s (241: 351 s against 350.8; 302: 356 against 356.3). The generator prints that
  check on every run and flags a path more than 2 s off.
- **Forever's five new paths** assume the classic speed: 11167 486 s, 11391 271, 11398 359,
  11457 339, 11616 247. An estimate until someone times one; Forever's server could also run the
  classic ones at another speed.
- Not in it: when the next one leaves. That needs the server's clock for the path, which no
  table holds.

## Loops (0.45.2)

Owner, 2026-12-11: "the boat always goes auberdine -> menethil -> southshore -> auberdine" and "the
boat icon should be clear about the three stops".

- **A route of three or more docks is a loop.** `BuildBoats` walks each route's docks in the
  path's order and gives each dock `loops`: the other docks in the order the transport reaches
  them, with the route's `trip`. A dock's `to` is in that order too, so labels read in sailing
  order ("Hillsbrad Foothills: Boat to Auberdine, Menethil Harbor").
- **The tooltip shows a loop as one block:** "To <next stop>" with the round trip beside it, a
  "then <stop>" line for each stop after, and "then back to <this town>". A place a loop covers
  gets no line of its own, unless another transport also goes there (then it keeps its line, with
  every round trip to it).
- Only path 11167 (Menethil, Southshore, Auberdine) is a loop at build 71309.

## Nearest dock, search and the map pin (0.27.0)

- The player's place is `C_Map.GetPlayerMapPosition` turned into world coordinates. In a dungeon
  the client gives none, and `/kwb go` says "Cannot tell where you are here."
- `ns.Find(text)` lists the docks that go to a place whose town or zone holds the text, nearest
  first; a dock on another continent has no distance and sorts after.
- `/kwb go` sets the game's own map pin (`C_Map.SetUserWaypoint`, then
  `C_SuperTrack.SetSuperTrackedUserWaypoint(true)`) on the dock's zone map, or the continent's when
  the zone map takes none (`C_Map.CanSetUserWaypointOnMap`). It replaces a pin the player set
  before. Only the typed command does this. Whether Forever's maps take a pin is not seen in the
  game yet; when they do not, the command still names the dock.

## The tram and Darnassus (0.27.0)

Four more hand entries in `ns.PORTALS`, shown to everyone, on zone maps only, tagged Alliance:

| Pin | Stands at (world) | AreaTrigger |
|---|---|---|
| Tram to Ironforge | Stormwind, Dwarven District: -8346.5, 514 | 2173 |
| Tram to Stormwind City | Ironforge, Tinker Town: -4840.3, -1330.5 | 2175 |
| Portal to Darnassus | Rut'theran Village: 8799.4, 969.8 | 542 |
| Portal to Rut'theran Village | Darnassus: 9947.5, 2630 | 527 |

- **The places** are from Forever's own AreaTrigger table (build 71139): the walk-in triggers are
  still in the client.
- **Where they lead** is the classic server's answer (cmangos classic-db `areatrigger_teleport`,
  the same trigger ids, in `tools/killvalue-data/sqlcache`). Forever's server could differ.
- **Icon:** `vehicle-alliancecart` for the tram (atlas member 4748, the sheet of the others).
- Not seen in the game yet: the pins' places on the city maps, and the tram icon.

## Portals (0.25.0)

High Order Skyborne get a **Portal** pin at Dalaran's portal to Stormwind City, in the Sky
Enclave: tooltip "Portal", "To Stormwind City", "Alterac Mountains". `/kwb` lists it there and
`/kwb all` counts it apart ("22 docks on 12 routes, 1 portal").

- **Entered by hand** (`ns.PORTALS` in `Transports.lua`), because no client table holds it. The
  server spawns portals. Checked and empty for Dalaran (builds 70959 and 71091): AreaPOI,
  GameObjects (client spawns), AreaTrigger (walk-in triggers; the only new ones are elsewhere),
  and QuestieDB's Forever objects (7298, quest objects only). Wowhead's Forever search and
  ForeverDB's maps have no portal either.
- **The position** is the owner's readout standing at it, 2026-11-25: map 1416 (Alterac Mountains)
  at 0.1209, 0.5653, world 444.8, 444.8 on continent 0. It matches 1416's UiMapAssignment bounds.
  Dalaran is on the Eastern Kingdoms continent, not its own map (map 2980 "Dalaran City" holds
  only signposts in the client table).
- **Who sees it:** race 95 (High Order Skyborne, the Alliance side) only, read with
  `UnitRace("player")`. Method and Wowhead say Skyborne only; the High Order's NPCs stand beside
  it. Windshaper Skyborne (96) are Horde, and Dalaran's guards attack Horde on sight (dev notes,
  2026-10-16). One report says it opens only after the City of Dalaran dungeon; not checked.
- **Zone maps only.** It stands about 100 yards from the airship stop near Dalaran, which would be
  the same spot on a continent map.
- **Icon:** `mageportalalliance` (UiTextureAtlasMember 4772, sheet 647, the sheet of the other two).
  Not seen in the game yet.
- **Gone the other way:** players say Stormwind's portal to Dalaran was removed during the beta.

## Where the routes come from

`tools/transports-data/gen-data.js` reads Forever's own `TaxiPathNode` and `TaxiNodes` tables
(wago.tools; it takes both files since 0.27.0). A transport rides a taxi path like a flight does;
its stops are the nodes with the stop flag and a wait. Build 1.60.1.71139 has 13 such paths, 22
docks. The TaxiPath table has a row for the eight classic paths and none for the five new ones,
which says nothing about whether they run (11616 has none and runs):

| Path | Route (zones as the client names them) |
|---|---|
| 241 | Ratchet - Booty Bay |
| 285 | Grom'gol - Orgrimmar (zeppelin) |
| 292 | Menethil - Theramore |
| 293 | Rut'theran - Auberdine |
| 295 | Menethil - Auberdine (skipped since 0.45.2: replaced by 11167) |
| 301 | Grom'gol - Undercity (zeppelin) |
| 302 | Orgrimmar - Undercity (zeppelin) |
| 303 | Feathermoon - Feralas coast |
| 11167 | Menethil - Hillsbrad coast - Auberdine (new) |
| 11391 | Tanaris coast - far east of the Eastern Kingdoms (new; Powderfuse Port by its flight node) |
| 11398 | near Dalaran (Silverpine) - Zephras Isle (new, airship) |
| 11457 | Mulgore - Zephras Isle (new, airship) |
| 11616 | Auberdine - Stormwind (new; the owner named it, 2026-11-18) |

`run.js` fails when the data's build differs from the API allowlist's, like Skill-Up's and Reagent
Uses' data, so a new build's routes are picked up when the allowlist is rebuilt.

## Honest limits

- **The table cannot say whether the server runs a path.** The owner confirmed 11616 and 11167.
  295 and 11167 share both end docks. The owner rides that boat as one loop, Auberdine - Menethil -
  Southshore - Auberdine (2026-12-11), so 11167 replaced 295, which is in `SKIP` since 0.45.2 (every
  dock on the loop reads "about 8 min"). A path that turns out not
  to exist goes in `SKIP` in the generator.
- **No arrival times, and no rule on who may ride.** Round trips are computed, not read
  (above). Every dock shows for
  everyone; the side tag is the flight master's.
- **A dock with no flight master near is named by its zone.** Feathermoon's boat reads "Boat to
  Feralas" on the island and "Boat to Feathermoon" on the coast.
- **Portals and the tram are by hand.** A portal elsewhere has no pin until someone reads its
  place in the game or finds it in a table.
- **Icons:** `flightmasterferry` for a boat and `vehicle-air-occupied` for a zeppelin, both on the
  object icons sheet that holds `flightmaster` (which Forever's own transport rows use). Chosen
  from the atlas table; both are seen in the game. `ns.ATLAS` in
  `Transports.lua` is the one place to change.

## How the pins are drawn

Plain frames of the feature's own, parented to the world map's canvas and placed the way Blizzard
places its pins (`MapCanvasMixin:ApplyPinPosition`: scale `1 / canvas scale`, anchored at
`width * x / scale, -height * y / scale`). They are not acquired from the map's pin pools, which
addon code taints. The feature hooks `WorldMapFrame`'s `OnMapChanged`, `OnCanvasScaleChanged`,
`OnCanvasSizeChanged`, `OnShow` and `OnHide` once; the hooks do nothing while it is off.

`C_Map.GetMapPosFromWorldPos(continent, position, uiMapID)` turns a stop into a place on the map
being looked at. What it answers for a map of another continent is not known, so the feature
compares continents itself (`C_Map.GetWorldPosFromMapPos`) before asking.

## A click shows where it goes (0.42.0)

The owner asked for OpenMap's dock click (2026-12-08). A left click on a pin opens the world map
on the zone of the place it goes to (`WorldMapFrame:SetMapID`, `root.Map.ShowMap`), a portal's or
the tram's on the city it leads to. A dock with several places (Orgrimmar's tower: Grom'gol and
the Undercity) shows the next one each click (`dock.nextTo`, `ns.NextPlace`), skipping a place
with no map (one the client has not named), and starts again at the first each time the map
closes (`ns.ResetClicks`), so a click days later is not a surprise. The tooltip's last line, grey
like the other features' hints, names both: "Click: show Grom'gol.  Again: Undercity." The pin
takes the click now, so a right-click on it calls the map's own `NavigateToParentMap`, as a
right-click elsewhere would. Nothing in combat: map state set from addon code then taints
(Questie's finding, docs/02-addon-platform.md), so in combat the hint is left off the tooltip
too. Under the cursor a pin is lifted by a copy of its icon added over it at 0.35 (`pin.glow`), as
OpenMap's icons are, since a click now does something. Not seen in the game yet.

A pin takes the press too, so a drag that starts on a pin does not pan the map. Passing the press
on would mean calling the map's scroll code from ours, which OpenMap also replaces: left as it is.

## With OpenMap (0.40.0, 0.42.0)

OpenMap (another addon, CurseForge 1735937) swaps the world map for one stitched map and draws its
own boat and zeppelin docks there: hover says "To <zone>" (the next stop only, by zone), a click
glides to the other end at zoom 6, and dotted routes are a separate switch, off by default. Its
data has the same docks (the same TaxiPathNode positions), including Southshore's, but no round
trips. The owner prefers ours for listing every stop and the round trip (2026-12-08).

- **Default: step aside.** While OpenMap's map shows, the pins hide (`root.Map.OpenMapView`), so a
  player with OpenMap sees no doubles. Its controller view ("pad") hides Blizzard's canvas, so
  nothing there either.
- **Show On OpenMap's Map** (`db.openMap`, off by default; 0.42.0): the pins go on OpenMap's map,
  placed with `OpenMapAPI.CanvasFromWorldPos` (API version 2), which gives a place on the canvas of
  the map under the view, past its edges too, so every dock it can place shows at once, not only
  the map underneath. Rule as on Blizzard's map: the map under the view (the continent until
  zoomed in on a zone, OpenMap's own behavior) decides, so continent maps follow Show On Continent
  Maps, and portals and tram stops show only once it is a zone. Frame level `ArtTopLevel() + 1`
  when that is above 2100. Re-placed on `OnMapChanged`, `OnCanvasScaleChanged` and
  `OpenMap_ViewChanged`. Zephras Isle's stops are not placed (OpenMap's map has no place for it).
- **A switch in OpenMap's menu** (`RegisterMenuToggle`, owner `root.ID.addon`, id `transports`,
  section the addon's title): the same setting, greyed while the feature is off; a right-click on
  it opens our settings (`onRightClick`, OpenMap API 5; its tooltip reads "Right-click: open its
  settings"). Changes from our settings call `RefreshMenuToggles`. OpenMap's API cannot read or
  change its own Boats and Zeppelins switches, so the player turns those off. Its menu shows no
  tooltip for another addon's switch, so turning the setting on prints the instruction in chat
  (or, without OpenMap loaded, that nothing changes until it is).
- **In a fight** OpenMap moves its art and icons onto a view of its own and makes Blizzard's canvas
  see-through (its OwnView.lua: the game blocks it from moving the canvas in combat). Our pins are
  on that canvas, so on OpenMap's map they do not show until the fight ends, and then follow the
  map again. HereBeDragons' pins are the ones OpenMap carries onto its fight view: worth weighing
  for Map Icons (docs/features/mapicons.md).
- **A click on OpenMap's map** glides it there (`WorldFromMap` then `ShowWorld`, zoom 6 like its
  own); where it cannot place the map (Zephras Isle) the world map is set to it, which OpenMap
  handles itself. A right-click does nothing there.

None of this is seen in the game yet.

## Seen in the game (2026-11-18, the owner's screenshots)

- The pins draw on the Hillsbrad zone map and the Eastern Kingdoms continent map, on the coast
  where the docks are: Hillsbrad's, Menethil, Stormwind, Booty Bay and the far east one.
- The boat icon draws (a boat in a ring).
- The tooltip on Hillsbrad's dock reads Boat, To Wetlands, To Darkshore, Hillsbrad Foothills.

- The zeppelin icon draws (a small winged airship, seen head-on, with no ring): at Undercity, at
  the stop near Dalaran and at Grom'gol in the game's own screenshot of the same map
  (`WoWScrnShot_111826_115743.jpg`, zoomed).

Still to check: a click on a pin opens the destination's zone and a right-click zooms out
(0.42.0), the pins on OpenMap's map with Show On OpenMap's Map on, which of the new routes the server
runs (`/kwb all`), and the round trips (0.31.1): that the right column fits the tooltip, and one
timed round trip on a classic route and one on a new route.
