# Flight Times (feature)

**Held since 2026-12-12** (the owner's install only, through the dev junction). Owner, that day:
"can we know how long a flight path is going to take? like show it under the cost?"

**Under a flight's cost on the flight map, how long the flight takes.** "Flight time: about 4:30"
until this character has flown that route, then "Flight time: 4:12 (timed)".

- **Where:** Forever opens the old flight map, TaxiFrame (`Blizzard_UIPanels_Game/Shared/TaxiFrame.lua`).
  Which one opens is the server's call (`GameEvent.HandleTaxiMapOpened`,
  `Blizzard_Game/Mainline/EventImplementation.lua`: `Enum.UIMapSystem.Taxi` opens TaxiFrame), and
  Forever's UiMap table has a Taxi map for each continent with flight masters (1463 Eastern Kingdoms,
  1464 Kalimdor, 2665 Zephras Isle, which Forever added). The owner's screenshot (2026-12-12,
  `docs/media/flights/flight-time-tooltip.png`) shows it, with the line under the cost. Its buttons
  (`TaxiNodeOnButtonEnter`) add the cost with `GameTooltip_AddMoneyLine(GameTooltip, cost)`; one
  `hooksecurefunc` on that global adds the line when the tooltip's owner is a `TaxiButton<i>` (its ID
  is the slot), and every other money line is left alone. Blizzard shows the tooltip after, so it
  sizes to fit. A free flight (no money line) gets no time. The newer FlightMap is not supported:
  Forever never opens it.
- **The route:** `GetNumRoutes(slot)` and `TaxiGetNodeSlot(slot, hop, isSource)`, the hops Blizzard
  draws, turned into flight masters (TaxiNodes ids) with `C_TaxiMap.GetAllTaxiNodes(GetTaxiMapID())`.
  A route whose hops do not join, or with a hop the data does not know, gets no time.
- `/kwfly` prints this character's timed flights, the last one against its estimate, and how fast
  it flies against the estimates. The hub card: "3 flights timed; 9% faster than the estimate".
- Saved per character in `ns.db.chars[<roster key>] = { routes = { ["6>2>4"] = seconds }, paces,
  ratios, n, last }`, dropped by `root.OnForgetChar`.

## Where the estimate comes from

- **No call says how long a flight takes.** The yards do: `Data.lua`, from
  `tools/flights-data/gen-data.js <build>` (Forever's TaxiPath, TaxiPathNode and TaxiNodes on
  wago.tools; run.js fails until it matches the allowlist's build). Each hop is the Catmull-Rom
  spline through its points (as Boats And Zeppelins measures its routes), nothing across a map
  change; transports, quest paths and paths that fly to themselves are left out. Build 71309: 296
  hops from 70 flight masters. Ironforge to Stormwind is 6,352 yards, Stormwind to Ironforge 7,821.
- **Speed: 32 yards a second** (TrinityCore's `PLAYER_FLIGHT_SPEED`, which smooths the path the
  same way; warcraft.wiki.gg gives live flights 434% of run speed, 30.4). Forever's Frequent Flier
  Legacy talent makes flights 20% faster (allthings.how's Forever flight path guide), so one speed
  cannot fit every character. **Not yet checked against a real Forever flight.**
- **Each character's flights correct it.** Taking a flight (`hooksecurefunc("TakeTaxiNode")`, the
  route the player hovered on this flight map, else the taxi map asked again) starts a timer at
  `PLAYER_CONTROL_LOST` within 20 s of the click, and stops it at `PLAYER_CONTROL_GAINED` once off the
  taxi. `UnitOnTaxi` can lag those events either way, so each is looked at again a moment later (2 s
  after leaving the ground, 1 s after landing; InFlight waits for it too). Still on the taxi after
  landing is a stop on the way, and the next landing ends the flight. The time is kept for that exact
  route (the hop chain, so a new flight master that changes the route starts fresh), and its ratio to
  the estimate joins the character's last 10; the median of those scales every estimate for that
  character. Before a character's first flight, every character's ratios together; before any, 1.
- **Frequent Flier learned later:** each timed route keeps the character's pace when it was flown
  (`paces`). Once the pace has moved more than 10% since (the talent's 20%), that route shows its
  time scaled to the new pace, as "about", until it is flown again.
- **Not kept:** an early landing (`TaxiRequestEarlyLanding`), a flight that left the ground more than
  20 s after the click, one never seen on a taxi (a stun after a click that flew nowhere), one under
  5 s or outside 0.4 to 2.5 times its estimate, a loading screen mid-flight, a route the data does not
  know. A `/reload` mid-flight loses that flight. The hovered route is forgotten when a flight map
  opens or closes, and when a hover finds no route, so one flight master's route is never timed as
  another's.
- Estimates round to 5 seconds, and say "about"; timed routes show the time as flown.

## Undiscovered flight points

Owner, 2026-12-12: "can we also show unowned flight paths like grayed out on the flight path map?"
`Undiscovered.lua`, option **Show Undiscovered Flight Points** (on).

- **Which:** the flight points TaxiFrame draws are the ones this character knows: a slot whose
  `TaxiNodeGetType` is not `"NONE"`. The client's lists can hold undiscovered ones too, as `NONE`:
  the first build took every slot in `GetAllTaxiNodes` as known and drew no grey points in game
  (owner's screenshot, Kalimdor, 2026-12-12). The rest come from `Data.lua`'s `nodes`: a flight master
  a player discovers (TaxiNodes' `CharacterBitNumber` above 0, and no `ConditionID` or
  `VisibilityConditionID`, which only the game can check: not the Plaguelands towers' flights, the
  druids' Nighthaven or Alterac Valley's), on the map's continent (the flight master's own), this
  character's side or both (`UnitFactionGroup`; TaxiNodes Flags 1 Alliance, 2 Horde), and not drawn.
- **Only what Forever flies.** `Data.lua` holds only masters with a side flag and a flight path in
  Forever's own tables: Forever's new ones are in (Rog'mar and Farholde Keep in Riverglades, Summit of
  Eternity and Tainted Foothills on Mount Hyjal); its unfinished ones are out (Tidegear Coast and the
  two Powderfuse Port masters: a discovery bit and a mount, but no side and no path in 71309), as are
  the "zzOLD" Riverglades masters, the zeppelins' generic target and Zephras Isle's one quest path.
  The test suite checks each. Build 71309, Eastern Kingdoms: 13 for each side.
- **The mark:** `TaxiNode_Undiscovered`, the world map's own (forever atlas list), desaturated, at
  0.75 alpha and 18 pixels, at `TaxiRouteMap`'s frame level so the known buttons (its children) sit
  over it. Hover: the place's name and "Not discovered yet: talk to its flight master once to fly
  here." Names are English (TaxiNodes).
- **Placing:** TaxiFrame puts a button at `TaxiNodePosition(slot)` from `InsetBg`'s bottom left,
  `TAXI_MAP_WIDTH` by `TAXI_MAP_HEIGHT` (`TaxiFrame_OnShow`). A grey point goes where
  `C_Map.GetMapPosFromWorldPos(continent, pos, GetTaxiMapID())` puts it (Forever's UiMapAssignment
  covers the taxi maps: 1463 is world x -15980 to 5817, y -11880 to 9917, a square like the picture),
  once every known button sits within 2% of where the same projection puts it. Otherwise a
  least-squares line from the known buttons' world positions (map x from world y, map y from world x),
  which needs two. Off the picture is left out. Refreshed when TaxiFrame shows; hidden when it hides.
- `/kwfly` adds what the last flight map showed: "Last flight map: 9 flight points known, 9 not
  discovered yet (grey, placed by the map)."
## Store images

`docs/media/flights/flight-time-tooltip.png` (Kalimdor, the line under Astranaar's cost; taken before
the grey points worked, so a retake with them would show both).

## Still to see in game

That the grey points now show and sit on their flight masters (`/kwfly` says how they were placed),
and how far the first timed flight is from its estimate. A multi-hop flight is assumed to fly straight
through, as in Classic; a stop on the way is handled (see above).
