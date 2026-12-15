-- World positions on the client's maps (root.Map), shared by Boats And Zeppelins and Skill-Up Odds'
-- trainers. A world position is continent (the instance map: 0 Eastern Kingdoms, 1 Kalimdor) and x, y
-- in world coordinates, as the game's own tables hold them (TaxiNodes, the server's spawns). The
-- client turns one into a place on a map and names the zone it lies in, so names come out in the
-- player's language.
--
-- Every call is guarded: outside the client, or where a map API is missing, the answer is nil.

local _, root = ...

local M = {}
root.Map = M

local function Secret(v)
	return issecretvalue ~= nil and issecretvalue(v) and true or false
end

local function Num(v)
	return type(v) == "number" and v == v -- not NaN
end

-- A world position the map API takes, or nil outside the client.
local function Vec(x, y)
	if type(CreateVector2D) ~= "function" then
		return nil
	end
	local ok, v = pcall(CreateVector2D, x, y)
	return ok and type(v) == "table" and v or nil
end
M.Vec = Vec

local function API()
	return type(C_Map) == "table" and C_Map or nil
end
M.API = API

-- Where a world position falls on a map: x, y from 0 to 1, or nil when it is off that map.
-- uiMapID nil asks for the continent's own map and also returns which map that is.
function M.OnMap(continent, x, y, uiMapID)
	local api, vec = API(), Vec(x, y)
	if not api or not vec or type(api.GetMapPosFromWorldPos) ~= "function" then
		return nil
	end
	local ok, id, pos = pcall(api.GetMapPosFromWorldPos, continent, vec, uiMapID)
	if not ok or type(pos) ~= "table" or not Num(pos.x) or not Num(pos.y) then
		return nil
	end
	if pos.x < 0 or pos.x > 1 or pos.y < 0 or pos.y > 1 then
		return nil
	end
	return pos.x, pos.y, id
end

function M.Info(uiMapID)
	local api = API()
	if not api or type(api.GetMapInfo) ~= "function" or type(uiMapID) ~= "number" then
		return nil
	end
	local ok, info = pcall(api.GetMapInfo, uiMapID)
	return ok and type(info) == "table" and info or nil
end

function M.Kind(name)
	local kinds = type(Enum) == "table" and Enum.UIMapType
	return type(kinds) == "table" and kinds[name] or nil
end

-- The zone a world position lies in: its name and map, or nil. The map under the point is the
-- answer when the client names one. A dock's end often stands in open water, outside every zone's
-- outline; then it is the zone whose map holds the point nearest its middle.
function M.ZoneAt(continent, x, y)
	local api = API()
	local cx, cy, top = M.OnMap(continent, x, y, nil)
	if not api or not cx or type(top) ~= "number" then
		return nil
	end
	if type(api.GetMapInfoAtPosition) == "function" then
		local ok, info = pcall(api.GetMapInfoAtPosition, top, cx, cy)
		if ok and type(info) == "table" and type(info.name) == "string" and info.mapID ~= top then
			return info.name, info.mapID
		end
	end
	local best, bestDist
	if type(api.GetMapChildrenInfo) == "function" then
		local ok, kids = pcall(api.GetMapChildrenInfo, top, M.Kind("Zone"), true)
		for _, kid in ipairs(ok and type(kids) == "table" and kids or {}) do
			local zx, zy = M.OnMap(continent, x, y, kid.mapID)
			if zx and type(kid.name) == "string" then
				local d = (zx - 0.5) ^ 2 + (zy - 0.5) ^ 2
				if not bestDist or d < bestDist then
					best, bestDist = kid, d
				end
			end
		end
	end
	if best then
		return best.name, best.mapID
	end
	local info = M.Info(top) -- a continent that is one zone (an island of its own)
	return info and type(info.name) == "string" and info.name or nil, top
end

-- The map the player is on, or nil.
function M.PlayerMap()
	local api = API()
	if not api or type(api.GetBestMapForUnit) ~= "function" then
		return nil
	end
	local ok, id = pcall(api.GetBestMapForUnit, "player")
	return ok and type(id) == "number" and id or nil
end

-- Where the player stands in the world: continent, x, y. nil where the client will not say (a
-- dungeon, or a place whose position is kept from addons).
function M.PlayerSpot()
	local api, id = API(), M.PlayerMap()
	if not api or not id or type(api.GetPlayerMapPosition) ~= "function" or type(api.GetWorldPosFromMapPos) ~= "function" then
		return nil
	end
	local ok, pos = pcall(api.GetPlayerMapPosition, id, "player")
	if not ok or type(pos) ~= "table" or Secret(pos.x) or Secret(pos.y) or not Num(pos.x) or not Num(pos.y) then
		return nil
	end
	local vec = Vec(pos.x, pos.y)
	if not vec then
		return nil
	end
	local okW, continent, world = pcall(api.GetWorldPosFromMapPos, id, vec)
	if not okW or type(continent) ~= "number" or type(world) ~= "table" or not Num(world.x) or not Num(world.y) then
		return nil
	end
	return continent, world.x, world.y
end

-- "1,240 yards".
function M.Yards(yards)
	local n = math.floor(yards + 0.5)
	local s = tostring(n)
	if n >= 1000 then
		s = math.floor(n / 1000) .. "," .. ("%03d"):format(n % 1000)
	end
	return s .. " yards"
end

-- TomTom (another addon) loaded: its arrow points at the same spot as the game's pin (0.50.0). Only
-- its public AddWaypoint and RemoveWaypoint are called; the last waypoint set here goes when the next
-- one is set, so they do not pile up. Returns true when TomTom took it.
local tomtomUid
local function TomTomWaypoint(mapID, mx, my, title)
	local T = _G.TomTom
	if type(T) ~= "table" or type(T.AddWaypoint) ~= "function" then
		return false
	end
	if tomtomUid and type(T.RemoveWaypoint) == "function" then
		pcall(T.RemoveWaypoint, T, tomtomUid)
	end
	local ok, uid = pcall(T.AddWaypoint, T, mapID, mx, my, {
		title = type(title) == "string" and title ~= "" and title or root.ID.title,
		from = root.ID.title,
		persistent = false,
	})
	tomtomUid = ok and uid or nil
	return ok
end
M.TomTomWaypoint = TomTomWaypoint -- test seam

-- Puts the game's own map pin on a world position and follows it, and TomTom's arrow too when TomTom is
-- loaded. maps: the maps to try, in order (false entries are skipped); nil tries the zone the point lies
-- in, then its continent. title: what TomTom's arrow calls it. Returns true when the pin is set. Only on
-- the player's own ask: one pin replaces another they set before.
function M.Pin(continent, x, y, maps, title)
	local api = API()
	if not api or type(api.SetUserWaypoint) ~= "function" or type(UiMapPoint) ~= "table" or type(UiMapPoint.CreateFromCoordinates) ~= "function" then
		return false
	end
	if not maps then
		local _, zone = M.ZoneAt(continent, x, y)
		local _, _, top = M.OnMap(continent, x, y, nil)
		maps = { zone or false, top or false }
	end
	for _, mapID in ipairs(maps) do
		local mx, my = nil, nil
		if mapID then
			mx, my = M.OnMap(continent, x, y, mapID)
		end
		local can = mx ~= nil
		if can and type(api.CanSetUserWaypointOnMap) == "function" then
			local ok, yes = pcall(api.CanSetUserWaypointOnMap, mapID)
			can = ok and yes == true
		end
		if can then
			local ok = pcall(function()
				api.SetUserWaypoint(UiMapPoint.CreateFromCoordinates(mapID, mx, my))
				if type(C_SuperTrack) == "table" and type(C_SuperTrack.SetSuperTrackedUserWaypoint) == "function" then
					C_SuperTrack.SetSuperTrackedUserWaypoint(true)
				end
			end)
			if ok then
				TomTomWaypoint(mapID, mx, my, title)
				return true
			end
		end
	end
	return false
end

-- Opens the world map's own view on a map, as the player's click on a pin asks. Never in combat:
-- the map's state set from addon code then taints (Questie found it), so the click does nothing.
-- Returns true when the map moved.
function M.ShowMap(uiMapID)
	local map = WorldMapFrame
	if type(uiMapID) ~= "number" or type(map) ~= "table" or type(map.SetMapID) ~= "function" then
		return false
	end
	if type(InCombatLockdown) == "function" and InCombatLockdown() then
		return false
	end
	return (pcall(map.SetMapID, map, uiMapID))
end

-- ---------------------------------------------------------------- OpenMap
--
-- OpenMap (another addon, CurseForge 1735937) swaps the world map for one stitched map and draws its
-- own dungeon entrances, boats and zeppelins there. Only its public OpenMapAPI (major 1) is read.
-- A pin placed the usual way shows only for the map under its view, so a feature either stands aside
-- there or places its pins through OpenMap (M.OpenMapCanvas), over the whole stitched map.

local function OpenMapAPI_()
	local api = OpenMapAPI
	if type(api) ~= "table" or (api.major ~= nil and api.major ~= 1) then
		return nil
	end
	return api
end

-- Which of OpenMap's maps is up: "stitched", "pad" (its controller view, which hides Blizzard's
-- canvas: nothing placed there shows) or false (Blizzard's own map, or no OpenMap).
function M.OpenMapView()
	local api = OpenMapAPI_()
	if not api then
		return false
	end
	local ok, view = pcall(function()
		if type(api.Showing) == "function" and api.Showing() == "pad" then
			return "pad"
		end
		return type(api.IsStitched) == "function" and api.IsStitched() == true and "stitched" or false
	end)
	return ok and view or false
end

-- True while one of OpenMap's maps is up: a feature that does not place its pins through OpenMap
-- stands aside then.
function M.OpenMapShowing()
	return M.OpenMapView() ~= false
end

-- Where a world position falls on the canvas while OpenMap's map is up: x, y as a pin on the canvas
-- takes them (0..1 across the map under the view, and past it), or nil (not stitched, an older
-- OpenMap, or a place it cannot put on its map, such as Zephras Isle).
function M.OpenMapCanvas(continent, x, y)
	local api = OpenMapAPI_()
	if not api or type(api.CanvasFromWorldPos) ~= "function" then
		return nil
	end
	local ok, cx, cy = pcall(api.CanvasFromWorldPos, continent, x, y)
	if not ok or not Num(cx) or not Num(cy) then
		return nil
	end
	return cx, cy
end

-- The frame level a pin needs to show over OpenMap's art (at least `level`).
function M.OpenMapLevel(level)
	local api = OpenMapAPI_()
	if api and type(api.ArtTopLevel) == "function" then
		local ok, top = pcall(api.ArtTopLevel)
		if ok and Num(top) and top >= level then
			return top + 1
		end
	end
	return level
end

-- Glides OpenMap's map to a point of a uiMap (x, y 0..1) at a zoom (1: the whole world fits).
-- Returns true when it did; false where OpenMap cannot place that map.
function M.OpenMapGlide(uiMapID, x, y, zoom)
	local api = OpenMapAPI_()
	if not api or type(api.WorldFromMap) ~= "function" or type(api.ShowWorld) ~= "function" then
		return false
	end
	local ok, glided = pcall(function()
		local u, v = api.WorldFromMap(uiMapID, x, y)
		if not Num(u) or not Num(v) then
			return false
		end
		return api.ShowWorld(u, v, zoom) == true
	end)
	return ok and glided == true
end

-- A switch in OpenMap's own menu (its "Other addons" section, or `spec.section`). owner: the addon's
-- folder name. spec as OpenMapAPI.RegisterMenuToggle takes it. Returns true once registered.
function M.OpenMapToggle(owner, spec)
	local api = OpenMapAPI_()
	if not api or type(api.RegisterMenuToggle) ~= "function" then
		return false
	end
	return (pcall(api.RegisterMenuToggle, owner, spec))
end

-- Draws OpenMap's menu buttons again, after a switch changed outside its menu (our settings).
function M.OpenMapRefreshMenu()
	local api = OpenMapAPI_()
	if api and type(api.RefreshMenuToggles) == "function" then
		pcall(api.RefreshMenuToggles)
	end
end

-- Calls fn when OpenMap's map turns on or off, and onView (optional) as its view moves (a few times a
-- second at most). owner: a table or string unique to the caller. OpenMap may load after us: returns
-- true once registered, false while there is nothing to register with yet.
function M.WatchOpenMap(owner, fn, onView)
	local api = OpenMapAPI_()
	if not api or type(api.RegisterCallback) ~= "function" then
		return false
	end
	local ok = pcall(api.RegisterCallback, owner, "OpenMap_StitchedChanged", function()
		fn()
	end)
	if ok and onView then
		pcall(api.RegisterCallback, owner, "OpenMap_ViewChanged", function()
			onView()
		end)
	end
	return ok
end
