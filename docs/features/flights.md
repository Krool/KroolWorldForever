# Flight Times (feature)

**Held since 2026-12-12** (the owner's install only, through the dev junction). Owner, that day:
"can we know how long a flight path is going to take? like show it under the cost?"

**Under a flight's cost on the flight map, how long the flight takes.** "Flight time: about 4:30"
until this character has flown that route, then "Flight time: 4:12 (timed)".

- **Where:** both of Blizzard's flight maps add the cost with `GameTooltip_AddMoneyLine(GameTooltip,
  cost)`: FlightMap's pins (`FlightMap_FlightPointPinMixin:OnMouseEnter`,
  `Blizzard_FlightMap/FM_FlightPathDataProvider.lua`) and the old TaxiFrame's buttons
  (`TaxiNodeOnButtonEnter`, `Blizzard_UIPanels_Game/Shared/TaxiFrame.lua`). Which one opens is the
  server's call (`GameEvent.HandleTaxiMapOpened`, `Blizzard_Game/Mainline/EventImplementation.lua`:
  `Enum.UIMapSystem.Taxi` opens TaxiFrame, anything else FlightMap). One `hooksecurefunc` on that
  global adds the line when the tooltip's owner is a pin (`taxiNodeData.slotIndex`) or a
  `TaxiButton<i>` (its ID); every other money line is left alone. Blizzard shows the tooltip after,
  so it sizes to fit. A free flight (no money line) gets no time.
- **The route:** `GetNumRoutes(slot)` and `TaxiGetNodeSlot(slot, hop, isSource)`, the hops Blizzard
  draws, turned into flight masters (TaxiNodes ids) with `C_TaxiMap.GetAllTaxiNodes(mapID)` for the
  pin's map (`GetTaxiMapID()` for TaxiFrame). A route whose hops do not join, or with a hop the data
  does not know, gets no time.
- `/kwfly` prints this character's timed flights, the last one against its estimate, and how fast
  it flies against the estimates. The hub card: "3 flights timed; 9% faster than the estimate".
- Saved per character in `ns.db.chars[<roster key>] = { routes = { ["6>2>4"] = seconds }, ratios,
  n, last }`, dropped by `root.OnForgetChar`.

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
  route the player hovered, else the taxi map asked again) starts a timer at
  `PLAYER_CONTROL_LOST` (within 20 s of the click, while `UnitOnTaxi`) and stops it at
  `PLAYER_CONTROL_GAINED` once off the taxi. The time is kept for that exact route (the hop chain,
  so a new flight master that changes the route starts fresh), and its ratio to the estimate joins
  the character's last 10; the median of those scales every estimate for that character. Before a
  character's first flight, every character's ratios together; before any, 1.
- **Not kept:** an early landing (`TaxiRequestEarlyLanding`), a flight that left the ground more than
  20 s after the click, one under 5 s or outside 0.4 to 2.5 times its estimate, a loading screen
  mid-flight, a route the data does not know. A `/reload` mid-flight loses that flight.
- Estimates round to 5 seconds, and say "about"; timed routes show the time as flown.

## Still to see in game

Which flight map Forever opens (the hook covers both), that the line sits under the cost, and how
far the first timed flight is from its estimate. A multi-hop flight is assumed to fly straight
through, as in Classic; if it lands at each stop, the timed time still says so.
