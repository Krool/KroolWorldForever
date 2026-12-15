-- Boats And Zeppelins: a pin on the world map at every dock, saying where the boat or zeppelin
-- there goes.
--
-- Data.lua holds the stops of every transport path in Forever's own TaxiPathNode table (the
-- classic routes plus Forever's new ones, such as Stormwind to Darkshore). Stops close together
-- are one dock: both Orgrimmar zeppelins leave from one tower. The client turns a stop's world
-- position into a place on the map being looked at, and names the zone a stop lies in, so the
-- names come out in the player's language.
--
-- A dock also has its town: the flight master beside it (Data.lua's `node`), named by the client
-- in the player's language, or by Data.lua's English `town` when the client names none. `side`
-- says whose town it is, `wait` how long the transport stays.
--
-- A route's `trip` is its round trip (0.31.1): the generator sails the path at the classic
-- transports' speed and adds every wait. For the classic routes that gives the classic server's own
-- round trips; for Forever's new ones it is an estimate. The tooltip says "about", in minutes.
--
-- What it cannot know: whether the server runs a path, when the next one arrives, or which faction
-- may ride it. The tables have none of that.
--
-- Portals and the tram are in no route table: ns.PORTALS below holds them by hand, each shown
-- only to the races that may use it, and only on zone maps.
--
-- The pins are plain frames of our own on the map's canvas, placed the way Blizzard places its
-- pins (MapCanvasMixin:ApplyPinPosition). They are not taken from the map's pin pools, which
-- addon code taints. A click on one shows where it goes (ns.Click); a right-click zooms out, as
-- the map's own right-click does.
--
-- OpenMap (another addon) draws its own docks on its stitched map, so there the pins stand aside,
-- unless the player turns on Show On OpenMap's Map (they turn off OpenMap's own Boats and
-- Zeppelins): then they are placed through OpenMap's API, over all of its map.

local _, root = ...
local ns = root.Feature("transports")

-- 0.49.0's smaller pins (owner, 2026-12-13: "our default icon sizes are a little too big"): 18, not 22.
-- A size still at the old default (Init wrote it in) takes the new one; a changed one stays.
ns.MIGRATED = 49
function ns.MigrateSaved(sv)
	local d = type(sv) == "table" and type(sv.features) == "table" and sv.features.transports
	if type(d) ~= "table" or (tonumber(d.migrated) or 0) >= 49 then
		return
	end
	if d.size == 22 then
		d.size = nil
	end
	d.migrated = 49
end

ns.DOCK = 100 -- yards: stops this close on one continent share a pin
ns.AIR = 20 -- a stop this far above sea level is a zeppelin tower
ns.GLIDE_ZOOM = 6 -- how close OpenMap's map comes in on a click's destination (its own docks use 6)
ns.LEVEL = 2100 -- over the map's art and points of interest (Blizzard's pins start at 2000)

-- All three are on the object icons sheet (UiTextureAtlasMember, sheet 647, build 1.60.1.70938),
-- the sheet of `flightmaster`, which Forever's own transport rows use (TaxiNodes.MinimapAtlasMemberID
-- 4689). The boat and zeppelin are seen in the game; `mageportalalliance` (member 4772, still there
-- in 71139) is not yet.
-- `vehicle-alliancecart` (member 4748, the same sheet, 71139) is the tram's; not seen in the game yet.
ns.ATLAS = { boat = "flightmasterferry", zeppelin = "vehicle-air-occupied", portal = "mageportalalliance", tram = "vehicle-alliancecart" }

-- Portals and tram stops, by hand: { kind = "portal" or "tram", continent, x, y (world), map = the
-- zone map it stands on, to = the map it goes to, races = { [ChrRaces id] = true } the races that
-- may use it, or nil for everyone, side = whose town it is, node/town = the flight master beside
-- it (as in Data.lua), toNode/toTown = the one where it lets you out }.
ns.PORTALS = {
	-- Dalaran, the Sky Enclave, to Stormwind City. Read by the owner standing at it, 2026-11-25:
	-- map 1416 (Alterac Mountains) at 0.1209, 0.5653, world 444.8, 444.8. Method and Wowhead say
	-- Skyborne only, and the enclave is the High Order's, so it is for High Order Skyborne (95, the
	-- Alliance side), not Windshaper Skyborne (96, Horde: Dalaran's guards attack Horde on sight).
	{ kind = "portal", continent = 0, x = 444.8, y = 444.8, map = 1416, to = 1453, races = { [95] = true } },
	-- The four below are walk-in triggers in Forever's own AreaTrigger table (build 71139), where
	-- these positions are from. Where each leads is the classic server's answer (cmangos classic-db,
	-- areatrigger_teleport, the same trigger ids). Not seen in the game yet.
	-- The Deeprun Tram: trigger 2173 in Stormwind's Dwarven District, 2175 in Ironforge's Tinker Town.
	{ kind = "tram", continent = 0, x = -8346.5, y = 514, map = 1453, to = 1455, side = "A" },
	{ kind = "tram", continent = 0, x = -4840.3, y = -1330.5, map = 1455, to = 1453, side = "A" },
	-- Rut'theran Village and Darnassus: trigger 542 at the village's portal, 527 in the city.
	{ kind = "portal", continent = 1, x = 8799.4, y = 969.8, map = 1438, to = 1457, side = "A", node = 27, town = "Rut'theran Village" },
	{ kind = "portal", continent = 1, x = 9947.5, y = 2630, map = 1457, to = 1438, side = "A", toNode = 27, toTown = "Rut'theran Village" },
}

local GREY = "|cffaaaaaa"
local RED = "|cffff5555"

local function Secret(v)
	return issecretvalue ~= nil and issecretvalue(v) and true or false
end

local function Num(v)
	return type(v) == "number" and v == v -- not NaN
end

-- The map helpers live in Core/Map.lua (shared with Skill-Up Odds' trainers).
local Maps = root.Map
local Vec, MapAPI, OnMap, MapInfo, MapKind, ZoneAt = Maps.Vec, Maps.API, Maps.OnMap, Maps.Info, Maps.Kind, Maps.ZoneAt
local PlayerMap, PlayerSpot, Yards = Maps.PlayerMap, Maps.PlayerSpot, Maps.Yards

-- ---------------------------------------------------------------- docks

-- The player's race id (ChrRaces), or nil.
function ns.PlayerRace()
	if type(UnitRace) ~= "function" then
		return nil
	end
	local ok, _, _, id = pcall(UnitRace, "player")
	return ok and type(id) == "number" and id or nil
end

-- The player's side: "A", "H" or nil.
function ns.PlayerSide()
	if type(UnitFactionGroup) ~= "function" then
		return nil
	end
	local ok, group = pcall(UnitFactionGroup, "player")
	if not ok or Secret(group) then
		return nil
	end
	return group == "Alliance" and "A" or group == "Horde" and "H" or nil
end

-- A flight master's town as the client names it: "Booty Bay, Stranglethorn" gives "Booty Bay".
-- top is the continent's map, which lists every flight master on it. nil when the client names
-- none (the caller then has Data.lua's English name).
ns.taxi = {} -- [continent map] = { [node id] = name }, once the client answers
local function TaxiTown(top, node)
	if type(top) ~= "number" or type(node) ~= "number" then
		return nil
	end
	local names = ns.taxi[top]
	if not names then
		local T = type(C_TaxiMap) == "table" and C_TaxiMap or nil
		if not T or type(T.GetTaxiNodesForMap) ~= "function" then
			return nil
		end
		local ok, list = pcall(T.GetTaxiNodesForMap, top)
		if not ok or type(list) ~= "table" or #list == 0 then
			return nil
		end
		names = {}
		for _, n in ipairs(list) do
			if type(n) == "table" and type(n.nodeID) == "number" and not Secret(n.name) and type(n.name) == "string" then
				names[n.nodeID] = n.name
			end
		end
		ns.taxi[top] = names
	end
	local name = names[node]
	if not name then
		return nil
	end
	local town = name:match("^%s*([^,]-)%s*,") or name
	return town ~= "" and town or nil
end

-- A place's short name: its town, or its zone.
function ns.Short(place)
	return place.town or place.name
end

-- A place in full: "Booty Bay, Stranglethorn Vale". The zone alone when it says the same
-- ("Stormwind City", not "Stormwind, Stormwind City").
function ns.Place(place)
	local town, zone = place.town, place.name
	if not town then
		return zone
	end
	if not zone or zone:find(town, 1, true) then
		return zone or town
	end
	return town .. ", " .. zone
end

-- Every dock, built once from the data: { continent, x, y, zeppelin, kind ("portal" or "tram"
-- for the ones by hand), name (its zone, or nil), mapID (that zone's map), town, side, waits = {
-- seconds, one per transport }, to = { the places its transports go to } }. A place is another
-- dock, or for the ones by hand a table with the same name, town and side. Names need the
-- client's maps, so this waits for the first use after login.
--
-- The boat and zeppelin docks are built once (ns.partial) even when the client cannot name some
-- zone yet (Zephras Isle, continent 2991, has not been named); later calls only ask again for the
-- docks still without a name, not the whole list.

-- A dock's zone, its map, and its town: asked once per dock (again while it has no name).
local function NameDock(d)
	if d.name == nil then
		local _, _, top = OnMap(d.continent, d.x, d.y, nil)
		d.name, d.mapID = ZoneAt(d.continent, d.x, d.y)
		d.top = top
		d.town = TaxiTown(top, d.node) or d.english
	end
	return d.name ~= nil
end

-- Links a dock to the places its transports go, once the place has a name, with the round trip
-- (seconds) of the transport that goes there: from.trips[place] = { [seconds] = true }, a set, as
-- two transports may go to one place and a retry links again.
local function Link(from, to, trip)
	local key = to.name and ns.Short(to)
	if not key then
		return
	end
	if not from.seen[key] then
		from.seen[key] = true
		from.to[#from.to + 1] = to
	end
	if trip then
		from.trips[key] = from.trips[key] or {}
		from.trips[key][trip] = true
	end
end

-- Asks again only for the docks without a name, then fills in the places that name unlocked.
local function RetryNames(built)
	local any = false
	for _, d in ipairs(built.docks) do
		if d.name == nil then
			any = NameDock(d) or any
		end
	end
	if any then
		for _, l in ipairs(built.links) do
			Link(l[1], l[2], l[3])
		end
	end
end

local function BuildBoats()
	local docks, links = {}, {}
	local function DockFor(stop)
		local continent, x, y, z = stop[1], stop[2], stop[3], stop[4]
		local d
		for _, known in ipairs(docks) do
			if known.continent == continent and (known.x - x) ^ 2 + (known.y - y) ^ 2 < ns.DOCK ^ 2 then
				d = known
				break
			end
		end
		if not d then
			d = { continent = continent, x = x, y = y, zeppelin = false, to = {}, seen = {}, waits = {}, trips = {} }
			docks[#docks + 1] = d
		end
		d.zeppelin = d.zeppelin or z > ns.AIR
		d.node = d.node or stop.node
		d.english = d.english or stop.town
		d.side = d.side or stop.side
		return d
	end
	local routes = type(ns.Data) == "table" and type(ns.Data.routes) == "table" and ns.Data.routes or {}
	for _, route in ipairs(routes) do
		local stops = {}
		for i, stop in ipairs(route.stops) do
			stops[i] = DockFor(stop)
			if type(stop.wait) == "number" and stop.wait > 0 then
				table.insert(stops[i].waits, stop.wait)
			end
		end
		local trip = type(route.trip) == "number" and route.trip > 0 and route.trip or nil
		-- The route's docks in sailing order (the path's), each once.
		local order, have = {}, {}
		for _, d in ipairs(stops) do
			if not have[d] then
				have[d] = true
				order[#order + 1] = d
			end
		end
		-- From each dock, the others in the order the transport reaches them, so a dock's places
		-- read in sailing order. A route of three or more docks is a loop: the tooltip lists its
		-- stops in turn (owner, 2026-12-11: the Southshore boat sails Auberdine, Menethil,
		-- Southshore and back).
		for i, from in ipairs(order) do
			local ahead = {}
			for k = 1, #order - 1 do
				ahead[k] = order[(i - 1 + k) % #order + 1]
			end
			for _, to in ipairs(ahead) do
				NameDock(to)
				links[#links + 1] = { from, to, trip }
				Link(from, to, trip)
			end
			if #ahead > 1 then
				from.loops = from.loops or {}
				from.loops[#from.loops + 1] = { stops = ahead, trip = trip }
			end
		end
	end
	for _, d in ipairs(docks) do
		NameDock(d) -- a dock nothing sails to still has its own zone
	end
	ns.routeCount = #routes
	return { docks = docks, links = links }
end

function ns.Docks()
	if ns.docks then
		return ns.docks
	end
	local built = ns.partial
	if built then
		RetryNames(built)
	else
		built = BuildBoats()
		ns.partial = built
	end
	local named = true
	local docks = {}
	for _, d in ipairs(built.docks) do
		docks[#docks + 1] = d
		named = named and d.name ~= nil
	end
	local race = ns.PlayerRace()
	for _, p in ipairs(type(ns.PORTALS) == "table" and ns.PORTALS or {}) do
		if p.races and not race then
			named = false -- the race is not known yet: ask again next time
		elseif not p.races or p.races[race] then
			local at, dest = MapInfo(p.map), MapInfo(p.to)
			local d = { continent = p.continent, x = p.x, y = p.y, kind = p.kind or "portal", hand = true, side = p.side, to = {}, seen = {}, waits = {} }
			local _, _, top = OnMap(p.continent, p.x, p.y, nil)
			d.name = at and type(at.name) == "string" and at.name or nil
			d.mapID, d.top = p.map, top
			d.town = TaxiTown(top, p.node) or p.town
			if dest and type(dest.name) == "string" then
				d.to[1] = { name = dest.name, town = TaxiTown(top, p.toNode) or p.toTown, side = p.side, mapID = p.to }
			end
			named = named and d.name ~= nil and #d.to > 0
			docks[#docks + 1] = d
		end
	end
	if #docks > 0 and named then
		ns.docks = docks -- every zone has its name: keep the list
		ns.partial = nil
	end
	return docks
end

function ns.Kind(dock)
	if dock.kind == "tram" then
		return "Tram"
	elseif dock.kind == "portal" then
		return "Portal"
	end
	return dock.zeppelin and "Zeppelin" or "Boat"
end

-- Boat and zeppelin docks, portals and tram stops in the list.
function ns.Counts()
	local stops, portals, trams = 0, 0, 0
	for _, dock in ipairs(ns.Docks()) do
		if dock.kind == "tram" then
			trams = trams + 1
		elseif dock.kind == "portal" then
			portals = portals + 1
		else
			stops = stops + 1
		end
	end
	return stops, portals, trams
end

-- "Boat to Auberdine, Southshore", or "Boat" before the zones have names.
function ns.Label(dock)
	if #dock.to == 0 then
		return ns.Kind(dock)
	end
	local names = {}
	for i, place in ipairs(dock.to) do
		names[i] = ns.Short(place)
	end
	return ns.Kind(dock) .. " to " .. table.concat(names, ", ")
end

-- "(Horde)" after a town that is one side's: red when it is not the player's, grey when it is.
function ns.SideTag(place)
	local side = place.side
	if side ~= "A" and side ~= "H" then
		return ""
	end
	local name = side == "A" and (FACTION_ALLIANCE or "Alliance") or (FACTION_HORDE or "Horde")
	local mine = ns.PlayerSide()
	return " " .. ((mine and mine ~= side) and RED or GREY) .. "(" .. name .. ")|r"
end

-- "1 minute", "30 seconds".
local function Span(seconds)
	if seconds % 60 == 0 then
		local m = seconds / 60
		return m == 1 and "1 minute" or (m .. " minutes")
	end
	return seconds .. " seconds"
end

-- How long a transport stays at this dock: "Waits 1 minute at the dock", or nil when the data
-- has no wait (a portal). Two transports that wait differently give the shorter one.
function ns.Wait(dock)
	local least, same = nil, true
	for _, w in ipairs(dock.waits or {}) do
		same = same and (least == nil or w == least)
		least = (least == nil or w < least) and w or least
	end
	if not least then
		return nil
	end
	return same and ("Waits " .. Span(least) .. " at the dock") or ("Waits " .. Span(least) .. " or longer at the dock")
end

-- The round trip of the transport from this dock to a place, to the nearest minute: "about 6 min
-- round trip", "about 5 or 8 min round trip" when two transports go there, or nil (a portal, a
-- tram, or no data).
function ns.Trip(dock, place)
	local set = type(dock.trips) == "table" and dock.trips[ns.Short(place) or ""]
	return ns.About(set)
end

-- A set of round trips ({ [seconds] = true }) as "about 5 or 8 min round trip", or nil.
function ns.About(set)
	if type(set) ~= "table" then
		return nil
	end
	local minutes, seen = {}, {}
	for seconds in pairs(set) do
		local m = math.max(1, math.floor(seconds / 60 + 0.5))
		if not seen[m] then
			seen[m] = true
			minutes[#minutes + 1] = m
		end
	end
	if #minutes == 0 then
		return nil
	end
	table.sort(minutes)
	local text = tostring(minutes[1])
	for i = 2, #minutes do
		text = text .. (i == #minutes and " or " or ", ") .. minutes[i]
	end
	return "about " .. text .. " min round trip"
end

-- The continent a map shows, or nil for the world map and anything the client will not place.
local continentOf = {}
local function ContinentOf(uiMapID)
	if continentOf[uiMapID] == nil then
		local api, mid = MapAPI(), Vec(0.5, 0.5)
		if api and mid and type(api.GetWorldPosFromMapPos) == "function" then
			local ok, continent = pcall(api.GetWorldPosFromMapPos, uiMapID, mid)
			if ok and type(continent) == "number" then
				continentOf[uiMapID] = continent -- only an answer is kept: a failure is asked again
			end
		end
	end
	return continentOf[uiMapID]
end

-- Is a dock shown on a zone map (wide false) or a continent or world map (wide true)? Boats,
-- zeppelins and airships by Show On Zone Maps and Show On Continent Maps; portals and tram stops by
-- Show Portals And The Tram, on zone maps only (they stand in cities, and Dalaran's portal would
-- cover the airship stop beside it).
function ns.Wanted(dock, wide)
	if dock.hand then
		return not wide and ns.db.portals ~= false
	end
	if wide then
		return ns.db.continent and true or false
	end
	return ns.db.zone ~= false
end

-- The docks a map shows: a list of { dock = , x = , y = }, by ns.Wanted. Never a dungeon's or a
-- cave's map.
function ns.DocksOn(uiMapID)
	local out = {}
	local info = MapInfo(uiMapID)
	if not info then
		return out
	end
	local kind = info.mapType
	local wide = kind == MapKind("Continent") or kind == MapKind("World")
	if not (kind == MapKind("Zone") or wide) then
		return out
	end
	local here = kind ~= MapKind("World") and ContinentOf(uiMapID) or nil
	for _, dock in ipairs(ns.Docks()) do
		if ns.Wanted(dock, wide) and (not here or here == dock.continent) then
			local x, y = OnMap(dock.continent, dock.x, dock.y, uiMapID)
			if x then
				out[#out + 1] = { dock = dock, x = x, y = y }
			end
		end
	end
	return out
end

-- The docks on OpenMap's stitched map, whose view sits on uiMapID (the continent until zoomed in
-- on a zone): every dock it can place, wherever it is, by the same rule as DocksOn (ns.Wanted).
function ns.DocksOnOpenMap(uiMapID)
	local out = {}
	local info = MapInfo(uiMapID)
	local kind = info and info.mapType
	local wide = kind == MapKind("Continent") or kind == MapKind("World")
	for _, dock in ipairs(ns.Docks()) do
		if ns.Wanted(dock, wide) then
			local x, y = Maps.OpenMapCanvas(dock.continent, dock.x, dock.y)
			if x then
				out[#out + 1] = { dock = dock, x = x, y = y }
			end
		end
	end
	return out
end

-- Where a click goes: the places a dock leads to, one per click in turn (the Orgrimmar tower's
-- zeppelins go to Grom'gol and to the Undercity), skipping a place with no map (one the client has
-- not named, such as Zephras Isle may be). Returns the place, the one the click after goes to (nil
-- when there is only one), and the place's index in dock.to; nil when no place can be shown.
-- dock.nextTo goes back to the first as the map closes (ns.ResetClicks).
function ns.NextPlace(dock)
	local can = {}
	for i, place in ipairs(dock.to) do
		if type(place.mapID) == "number" then
			can[#can + 1] = i
		end
	end
	if #can == 0 then
		return nil
	end
	local at = 1
	for k, i in ipairs(can) do
		if i >= (dock.nextTo or 1) then
			at = k
			break
		end
	end
	local after = #can > 1 and dock.to[can[at % #can + 1]] or nil
	return dock.to[can[at]], after, can[at]
end

function ns.ResetClicks()
	for _, dock in ipairs(ns.docks or (ns.partial and ns.partial.docks) or {}) do
		dock.nextTo = nil
	end
end

-- Shows a place: OpenMap's map glides to it, or the world map opens its zone. True when it did.
function ns.GoTo(place)
	local mapID = place.mapID
	if type(mapID) ~= "number" then
		return false
	end
	if Maps.OpenMapView() == "stitched" then
		local x, y
		if place.continent then
			x, y = OnMap(place.continent, place.x, place.y, mapID)
		end
		if Maps.OpenMapGlide(mapID, x or 0.5, y or 0.5, ns.GLIDE_ZOOM) then
			return true
		end
	end
	return Maps.ShowMap(mapID) -- (OpenMap puts up a map it cannot stitch, Zephras Isle's, itself)
end

-- ---------------------------------------------------------------- pins

local pins = {}

local function Map()
	local map = WorldMapFrame
	return type(map) == "table" and map or nil
end

-- A dock's tooltip: where it goes, its town, the wait, and (clickable, on the world map) what a
-- click shows. Map Icons' minimap pins use it too, without the click line.
function ns.Tip(owner, dock, clickable)
	if not dock or type(GameTooltip) ~= "table" then
		return
	end
	GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
	GameTooltip:SetText(ns.Kind(dock))
	-- A loop (three or more docks): its stops in the order it sails them, then back here.
	local covered = {} -- [place] = { [seconds] = true }: the loops that stop there
	for _, loop in ipairs(type(dock.loops) == "table" and dock.loops or {}) do
		for k, place in ipairs(loop.stops) do
			local line = (k == 1 and "To " or "   then ") .. (ns.Place(place) or "?") .. ns.SideTag(place)
			local trip = k == 1 and loop.trip and ns.About({ [loop.trip] = true })
			if trip then
				GameTooltip:AddDoubleLine(line, trip, 1, 1, 1, 0.67, 0.67, 0.67)
			else
				GameTooltip:AddLine(line, 1, 1, 1)
			end
			covered[place] = covered[place] or {}
			if loop.trip then
				covered[place][loop.trip] = true
			end
		end
		GameTooltip:AddLine("   then back to " .. (ns.Short(dock) or "here"), 0.67, 0.67, 0.67)
	end
	-- Every other place: one line each, unless only a loop above goes there.
	for _, place in ipairs(dock.to) do
		local set = type(dock.trips) == "table" and dock.trips[ns.Short(place) or ""]
		local other = not covered[place]
		for seconds in pairs(type(set) == "table" and set or {}) do
			other = other or not covered[place][seconds]
		end
		if other then
			local line = "To " .. (ns.Place(place) or "?") .. ns.SideTag(place)
			local trip = ns.Trip(dock, place)
			if trip then
				GameTooltip:AddDoubleLine(line, trip, 1, 1, 1, 0.67, 0.67, 0.67)
			else
				GameTooltip:AddLine(line, 1, 1, 1)
			end
		end
	end
	if dock.name then
		GameTooltip:AddLine(ns.Place(dock) .. ns.SideTag(dock), 0.67, 0.67, 0.67)
	end
	local wait = ns.Wait(dock)
	if wait then
		GameTooltip:AddLine(wait, 0.67, 0.67, 0.67)
	end
	-- (no hint in combat: a click does nothing then)
	local place, after = ns.NextPlace(dock)
	if clickable and place and not (type(InCombatLockdown) == "function" and InCombatLockdown()) then
		local hint = "Click: show " .. (ns.Short(place) or "?") .. "."
		if after then
			hint = hint .. "  Again: " .. (ns.Short(after) or "?") .. "."
		end
		GameTooltip:AddLine(hint, 0.7, 0.7, 0.7, true)
	end
	GameTooltip:Show()
end

local function ShowTip(pin)
	ns.Tip(pin, pin.dock, true)
end

-- A dock's icon: its kind's (portal, tram), else a zeppelin's or a boat's.
function ns.Atlas(dock)
	return ns.ATLAS[dock.kind] or dock.zeppelin and ns.ATLAS.zeppelin or ns.ATLAS.boat
end

-- For Map Icons' minimap (docs/features/mapicons.md): the docks when want("boat") takes them, the
-- portals and tram stops when want("portal") does, as { continent, x, y (world), atlas, alpha,
-- tip = fn(owner) }.
function ns.MinimapPins(want)
	local out = {}
	local boats, portals = want("boat"), want("portal")
	for _, dock in ipairs(ns.Docks()) do
		if (dock.hand and portals) or (not dock.hand and boats) then
			out[#out + 1] = {
				continent = dock.continent,
				x = dock.x,
				y = dock.y,
				atlas = ns.Atlas(dock),
				alpha = ns.Alpha(),
				tip = function(owner)
					ns.Tip(owner, dock, false)
				end,
			}
		end
	end
	return out
end

-- The pins' opacity, 0 to 1 (Pin Opacity).
function ns.Alpha()
	return math.max(0.1, math.min(1, (tonumber(ns.db.alpha) or 100) / 100))
end

-- A click on a pin shows the place it goes to (ns.NextPlace: the next one each click); a right-click
-- zooms out, as the map's own right-click would have. Nothing in combat (Maps.ShowMap).
function ns.Click(pin, button)
	local dock = pin.dock
	if not dock or (type(InCombatLockdown) == "function" and InCombatLockdown()) then
		return
	end
	local map = Map()
	if button == "RightButton" then
		if map and not Maps.OpenMapShowing() and type(map.NavigateToParentMap) == "function" then
			map:NavigateToParentMap()
		end
		return
	end
	local place, _, index = ns.NextPlace(dock)
	if not place then
		return
	end
	local went = ns.GoTo(place)
	if went then
		dock.nextTo = index + 1 -- (past the last, NextPlace starts again at the first)
	end
	if type(GameTooltip) == "table" then
		-- (on OpenMap's map the pin stays under the cursor: its tip names where the next click goes)
		if went and pin:IsShown() and pin.dock == dock and Maps.OpenMapView() == "stitched" then
			ShowTip(pin)
		else
			GameTooltip:Hide()
		end
	end
end

local function NewPin(canvas)
	local pin = CreateFrame("Frame", nil, canvas)
	pin.icon = pin:CreateTexture(nil, "OVERLAY")
	pin.icon:SetAllPoints()
	-- Under the cursor, a copy of the icon added over it lifts it (a click does something now), as
	-- OpenMap's own icons are lifted: a little, not a flare.
	pin.glow = pin:CreateTexture(nil, "OVERLAY", nil, 1)
	pin.glow:SetAllPoints()
	pin.glow:SetBlendMode("ADD")
	pin.glow:SetAlpha(0.35)
	pin.glow:Hide()
	pin:EnableMouse(true)
	pin:SetMouseClickEnabled(true) -- a click is the pin's (ns.Click), not the map's
	pin:SetScript("OnMouseUp", function(self, button)
		root.TryQuiet(ns, "click", ns.Click, self, button)
	end)
	pin:SetScript("OnEnter", function(self)
		self.glow:Show()
		root.TryQuiet(ns, "tooltip", ShowTip, self)
	end)
	pin:SetScript("OnLeave", function(self)
		self.glow:Hide()
		if type(GameTooltip) == "table" then
			GameTooltip:Hide()
		end
	end)
	return pin
end

-- Blizzard's own placement: the pin keeps its size on screen while the canvas zooms under it.
local function Place(map, pin)
	local canvas = map:GetCanvas()
	local zoom = map:GetCanvasScale()
	local scale = Num(zoom) and zoom > 0 and 1 / zoom or 1
	local w, h = canvas:GetWidth(), canvas:GetHeight()
	if not Num(w) or not Num(h) then
		return
	end
	pin:SetScale(scale)
	pin:ClearAllPoints()
	pin:SetPoint("CENTER", canvas, "TOPLEFT", w * pin.x / scale, -h * pin.y / scale)
end

local function HideFrom(n)
	for i = n, #pins do
		pins[i].dock = nil
		pins[i].glow:Hide()
		pins[i]:Hide()
	end
end

-- Map Icons hides every icon of the world map, its parts' too (Icons On The World Map: its map button's
-- left click). Alone (no host), this part's own switches decide.
local function HostHides()
	local H = root.HostOf(ns)
	return H ~= nil and H.enabled == true and type(H.WorldMapOn) == "function" and not H.WorldMapOn()
end

-- Puts the pins of the map being looked at where they belong, and hides the rest.
function ns.Refresh()
	local map = Map()
	if not map then
		return
	end
	-- On OpenMap's map its own icons stand in, unless the player chose ours there; its controller
	-- view hides the canvas, so nothing there.
	local view = Maps.OpenMapView()
	local onOpenMap = view == "stitched" and ns.db.openMap == true
	if not ns.enabled or not map:IsShown() or view == "pad" or (view and not onOpenMap) or HostHides() then
		HideFrom(1)
		return
	end
	local id = map:GetMapID()
	local shown = {}
	if type(id) == "number" then
		shown = onOpenMap and ns.DocksOnOpenMap(id) or ns.DocksOn(id)
	end
	local canvas = map:GetCanvas()
	local size = tonumber(ns.db.size) or 18
	local level = onOpenMap and Maps.OpenMapLevel(ns.LEVEL) or ns.LEVEL
	for i, at in ipairs(shown) do
		local pin = pins[i] or NewPin(canvas)
		pins[i] = pin
		pin.dock, pin.x, pin.y = at.dock, at.x, at.y
		pin:SetSize(size, size)
		pin:SetAlpha(ns.Alpha())
		pin:SetFrameLevel(level)
		local atlas = ns.Atlas(at.dock)
		pin.icon:SetAtlas(atlas)
		pin.glow:SetAtlas(atlas)
		pin.glow:SetShown(pin:IsMouseOver() == true) -- (a reused pin keeps no lift from its last dock)
		Place(map, pin)
		pin:Show()
	end
	HideFrom(#shown + 1)
end

-- The map zoomed or changed size: the pins stay, their places move.
local function Replace()
	local map = Map()
	if not map or not ns.enabled then
		return
	end
	for _, pin in ipairs(pins) do
		if pin.dock then
			Place(map, pin)
		end
	end
end

function ns.Pins()
	return pins
end

-- Hooks cannot be removed: they are added once and do nothing while the feature is off.
local function Hook()
	local map = Map()
	if ns.hooked or not map or type(hooksecurefunc) ~= "function" then
		return
	end
	ns.hooked = true
	local function refresh()
		root.TryQuiet(ns, "refresh", ns.Refresh)
	end
	local function replace()
		root.TryQuiet(ns, "place", Replace)
	end
	hooksecurefunc(map, "OnMapChanged", refresh)
	hooksecurefunc(map, "OnCanvasScaleChanged", replace)
	hooksecurefunc(map, "OnCanvasSizeChanged", replace)
	map:HookScript("OnShow", refresh)
	map:HookScript("OnHide", function()
		ns.ResetClicks() -- (the next time the map opens, a click starts at each dock's first place)
		refresh()
	end)
end

-- OpenMap's map turning on or off: the pins go or come back; its view moving, with the pins on its
-- map: they follow it. And a switch for them in OpenMap's own menu, beside its Boats and
-- Zeppelins. OpenMap can load after this addon, so this is tried again at each ADDON_LOADED until
-- it takes.
local function Watch()
	if not ns.openMap then
		ns.openMap = Maps.WatchOpenMap(ns, function()
			root.TryQuiet(ns, "refresh", ns.Refresh)
		end, function()
			if ns.enabled and ns.db.openMap == true then
				root.TryQuiet(ns, "refresh", ns.Refresh)
			end
		end)
	end
	if not ns.openMapToggle then
		ns.openMapToggle = Maps.OpenMapToggle(root.ID.addon, {
			id = "transports",
			label = ns.title,
			icon = ns.icon,
			section = root.ID.title,
			get = function()
				return ns.db ~= nil and ns.db.openMap == true
			end,
			set = function(on)
				root.SetOption(ns, "openMap", on and true or false)
			end,
			grey = function()
				return not (ns.enabled and ns.db ~= nil and ns.db.openMap == true)
			end,
			-- (OpenMap API version 5 and later: a right-click on its button)
			onRightClick = function()
				root.OpenSettings(ns)
			end,
			rightClickTip = "open its settings", -- (OpenMap shows "Right-click: open its settings")
		})
	end
end

-- ---------------------------------------------------------------- settings and commands

ns.title = "Boats And Zeppelins"
ns.description = "Puts a pin on the world map at every boat dock and zeppelin tower. Hover a pin for the town it goes to, whose town that is, how long a round trip takes and how long the boat waits at the dock. Click it to show where it goes. "
	.. "The routes come from the game's own data, so the new ones are there too. It cannot tell when the next one arrives. "
	.. "Zone maps also show the Deeprun Tram, the portal between Rut'theran Village and Darnassus, and for High Order Skyborne Dalaran's portal to Stormwind. "
	.. "On the OpenMap addon's map these pins step aside, as OpenMap draws its own, unless Show On OpenMap's Map is on."
ns.icon = "Interface\\Icons\\INV_Misc_Spyglass_02"
ns.blurb = "Map pins for every boat and zeppelin"
ns.options = {
	{
		key = "zone",
		grid = true, -- (Map Icons' grid sets it there)
		type = "toggle",
		label = "Show On Zone Maps",
		tooltip = "Shows the boat, zeppelin and airship pins on zone maps.",
		default = true,
	},
	{
		key = "continent",
		grid = true, -- (Map Icons' grid sets it there)
		type = "toggle",
		label = "Show On Continent Maps",
		tooltip = "Also shows the boat, zeppelin and airship pins on the continent maps and the world map.",
		default = true,
	},
	{
		key = "portals",
		grid = true, -- (Map Icons' grid sets it there)
		type = "toggle",
		label = "Show Portals And The Tram",
		tooltip = "Shows the portals and the Deeprun Tram's stops on zone maps.",
		default = true,
	},
	{
		key = "size",
		grid = true, -- (Map Icons' grid sets it there)
		type = "range",
		label = "Pin Size",
		tooltip = "How big a pin is on the map.",
		default = 18,
		min = 12,
		max = 36,
		step = 2,
	},
	{
		key = "alpha",
		grid = true, -- (Map Icons' grid sets it there)
		type = "range",
		label = "Pin Opacity",
		tooltip = "How solid the pins are, in percent.",
		default = 100,
		min = 10,
		max = 100,
		step = 10,
	},
	{
		key = "openMap",
		type = "toggle",
		label = "Show On OpenMap's Map",
		tooltip = "With the OpenMap addon: shows these pins on its map too, all of it at once. Turn off Boats and Zeppelins in OpenMap's menu, or both show. "
			.. "This switch is also in OpenMap's menu. Off: OpenMap's own icons stand in there.",
		default = false,
	},
}
ns.slash = { "/kwb", "/kwboats" }

-- Does a dock go to a place whose town or zone holds this text? Plain text, any case.
local function GoesTo(dock, text)
	for _, place in ipairs(dock.to) do
		local town, zone = place.town, place.name
		if (town and town:lower():find(text, 1, true)) or (zone and zone:lower():find(text, 1, true)) then
			return true
		end
	end
	return false
end

-- The docks that go to a place matching text (nil or "": every dock), nearest first when the
-- player's place is known: { { dock = , yards = (nil on another continent, or place unknown) } }.
function ns.Find(text)
	text = type(text) == "string" and text:lower() or ""
	local continent, px, py = PlayerSpot()
	local out = {}
	for _, dock in ipairs(ns.Docks()) do
		if text == "" or GoesTo(dock, text) then
			local yards
			if continent and continent == dock.continent then
				yards = math.sqrt((dock.x - px) ^ 2 + (dock.y - py) ^ 2)
			end
			out[#out + 1] = { dock = dock, yards = yards }
		end
	end
	table.sort(out, function(a, b)
		if (a.yards ~= nil) ~= (b.yards ~= nil) then
			return a.yards ~= nil
		end
		if a.yards and a.yards ~= b.yards then
			return a.yards < b.yards
		end
		return (ns.Place(a.dock) or "") .. ns.Label(a.dock) < (ns.Place(b.dock) or "") .. ns.Label(b.dock)
	end)
	return out
end

-- "Ratchet, The Barrens: Boat to Booty Bay", with how far it is when that is known.
local function Line(found)
	local line = (ns.Place(found.dock) or "?") .. ": " .. ns.Label(found.dock)
	if found.yards then
		line = line .. " " .. GREY .. "(" .. Yards(found.yards) .. ")|r"
	end
	return line
end

-- Puts the game's own map pin on a dock and follows it. Returns true when the pin is set. The
-- player asked for it by name (/kwb go), and one pin replaces another the player set before.
function ns.Mark(dock)
	return Maps.Pin(dock.continent, dock.x, dock.y, { dock.mapID or false, dock.top or false }, ns.Label(dock))
end

-- The docks of the zone the player is in, as labels.
local function Here()
	local id = PlayerMap()
	local info = id and MapInfo(id)
	local out = {}
	if info and info.mapType == MapKind("Zone") then
		for _, at in ipairs(ns.DocksOn(id)) do
			out[#out + 1] = ns.Label(at.dock)
		end
	end
	return out, info and info.name
end

local function PrintHere()
	local labels, zone = Here()
	if #labels == 0 then
		ns:Print("No boat or zeppelin stops in " .. (zone or "this place") .. ". " .. GREY .. ns.slash[1] .. " all lists every dock.|r")
		local nearest = ns.Find()[1]
		if nearest and nearest.yards then
			print("  Nearest: " .. Line(nearest) .. ". " .. GREY .. ns.slash[1] .. " go marks it on your map.|r")
		end
		return
	end
	ns:Print((zone or "Here") .. ":")
	for _, label in ipairs(labels) do
		print("  " .. label)
	end
end

local function PrintAll()
	local docks = ns.Docks()
	local stops, portals, trams = ns.Counts()
	local head = ("%d docks on %d routes"):format(stops, ns.routeCount or 0)
	if portals > 0 then
		head = head .. (portals == 1 and ", 1 portal" or (", %d portals"):format(portals))
	end
	if trams > 0 then
		head = head .. (trams == 1 and ", 1 tram stop" or (", %d tram stops"):format(trams))
	end
	ns:Print(head .. (" (game data %s):"):format(ns.Data.build))
	local lines = {}
	for _, dock in ipairs(docks) do
		lines[#lines + 1] = (ns.Place(dock) or "?") .. ": " .. ns.Label(dock)
	end
	table.sort(lines)
	for _, line in ipairs(lines) do
		print("  " .. line)
	end
	print("  " .. GREY .. "The data cannot say whether the server runs a route. Tell Krool about one that is not there.|r")
end

-- /kwb <place>: every dock that goes there, nearest first.
local function PrintTo(text)
	local found = ns.Find(text)
	if #found == 0 then
		ns:Print("No boat, zeppelin, portal or tram goes to \"" .. text .. "\". " .. GREY .. ns.slash[1] .. " all lists every dock.|r")
		return
	end
	ns:Print("To \"" .. text .. "\":")
	for _, f in ipairs(found) do
		print("  " .. Line(f))
	end
	if found[1].yards then
		print("  " .. GREY .. ns.slash[1] .. " go " .. text .. " marks the nearest on your map.|r")
	end
end

-- /kwb go [place]: the game's map pin on the nearest dock, or the nearest that goes to a place.
local function Go(text)
	local found = ns.Find(text)
	local nearest = found[1]
	if not nearest then
		ns:Print("No boat, zeppelin, portal or tram goes to \"" .. text .. "\".")
		return
	end
	if not nearest.yards then
		ns:Print(text ~= "" and ("Nothing on this continent goes to \"" .. text .. "\". " .. GREY .. ns.slash[1] .. " " .. text .. " lists what does.|r") or "Cannot tell where you are here.")
		return
	end
	if ns.Mark(nearest.dock) then
		ns:Print("Marked on your map: " .. Line(nearest) .. ".")
	else
		ns:Print("The map takes no pin there. Nearest: " .. Line(nearest) .. ".")
	end
end

function ns.OnSlash(msg)
	msg = strtrim(msg or "")
	local word, rest = msg:lower():match("^(%S*)%s*(.-)$")
	if word == "options" or word == "config" then
		root.OpenSettings(ns)
	elseif word == "all" then
		PrintAll()
	elseif word == "help" then
		ns:Print(ns.slash[1] .. " - the boats and zeppelins of the zone you are in, or the nearest; " .. ns.slash[1] .. " <place> - what goes there; " .. ns.slash[1] .. " go [place] - mark the nearest on your map; " .. ns.slash[1] .. " all - every dock; " .. ns.slash[1] .. " options.")
	elseif word == "go" then
		Go(rest)
	elseif word ~= "" then
		PrintTo(msg:lower())
	else
		PrintHere()
	end
end

function ns.HubStatus()
	local labels = Here()
	if #labels > 0 then
		return "Here: " .. table.concat(labels, "; ")
	end
	return ("%d docks on the map"):format((ns.Counts()))
end

function ns.OnOptionChanged(key, value)
	root.TryQuiet(ns, "refresh", ns.Refresh)
	if key == "openMap" then
		Maps.OpenMapRefreshMenu() -- (its button in OpenMap's menu shows the change)
		-- OpenMap's menu shows no tooltip for our switch: what to do next is said here, once per turn-on.
		if value == true then
			if type(OpenMapAPI) == "table" then
				ns:Print("Pins on OpenMap's map now. Turn off Boats and Zeppelins in OpenMap's menu, or both show.")
			else
				ns:Print("Show On OpenMap's Map is on, but the OpenMap addon is not loaded: nothing changes until it is.")
			end
		end
	end
end

-- The world map loads with the game, but not before every addon: wait for it when it is late.
ns:RegisterEvent("ADDON_LOADED", function()
	Hook()
	Watch()
end)

function ns.OnEnable()
	Hook()
	Watch()
	root.TryQuiet(ns, "refresh", ns.Refresh)
	Maps.OpenMapRefreshMenu()
end

function ns.OnDisable()
	HideFrom(1)
	Maps.OpenMapRefreshMenu()
end
