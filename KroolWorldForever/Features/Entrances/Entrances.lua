-- Dungeon Entrances: a pin on the world map at the door of every dungeon and raid (0.40.0, a
-- player's request on Boats And Zeppelins' page, 2026-12-07).
--
-- Forever's map shows no entrances: Blizzard draws them from the dungeon journal
-- (C_EncounterJournal.GetDungeonEntrancesForMap), and Forever's client has no journal table at
-- 71309. Data.lua takes each door from Forever's own Map table instead (the corpse point, where a
-- body is put when a player dies inside), for the instances Forever's dungeon finder lists. Should
-- the client ever answer for a map, its own pins are there and this feature draws none on it.
--
-- Entrances close together share a pin (Blackrock Mountain's four). Dungeons and raids each have
-- their own switches for zone maps and continent maps, an icon size and an opacity.
--
-- Pins are plain frames of our own on the map's canvas, placed the way Blizzard places its pins
-- (MapCanvasMixin:ApplyPinPosition), as Boats And Zeppelins does. Display only: a click goes
-- through to the map.

local _, root = ...
local ns = root.Feature("entrances")

-- 0.49.0's smaller icons (owner, 2026-12-13: "our default icon sizes are a little too big"): 20, not 24.
-- A size still at the old default (Init wrote it in) takes the new one; a changed one stays.
ns.MIGRATED = 49
function ns.MigrateSaved(sv)
	local d = type(sv) == "table" and type(sv.features) == "table" and sv.features.entrances
	if type(d) ~= "table" or (tonumber(d.migrated) or 0) >= 49 then
		return
	end
	for _, key in ipairs({ "dungeonSize", "raidSize" }) do
		if d[key] == 24 then
			d[key] = nil
		end
	end
	d.migrated = 49
end

ns.GROUP = 400 -- yards: doors this close on one continent share a pin

-- Both on the object icons sheet (UiTextureAtlasMember 6091 and 6092, sheet 647, build 71309), the
-- sheet of Boats And Zeppelins' boat, which is seen in the game. These two are not seen yet.
ns.ATLAS = { dungeon = "dungeon", raid = "raid" }

local GREY = "|cffaaaaaa"

local function Secret(v)
	return issecretvalue ~= nil and issecretvalue(v) and true or false
end

local function Num(v)
	return type(v) == "number" and v == v -- not NaN
end

local Maps = root.Map
local Vec, MapAPI, OnMap, MapInfo, MapKind, ZoneAt = Maps.Vec, Maps.API, Maps.OnMap, Maps.Info, Maps.Kind, Maps.ZoneAt
local PlayerMap, PlayerSpot, Yards = Maps.PlayerMap, Maps.PlayerSpot, Maps.Yards

-- ---------------------------------------------------------------- entrances

-- An instance's name in the player's language: the client's, or the data's English one.
function ns.Name(inst)
	if inst.local_ == nil and type(GetRealZoneText) == "function" then
		local ok, name = pcall(GetRealZoneText, inst.map)
		if ok and not Secret(name) and type(name) == "string" and name ~= "" then
			inst.local_ = name
		end
	end
	return inst.local_ or inst.name
end

-- "Dungeon" or "Raid".
function ns.Kind(inst)
	return inst.raid and "Raid" or "Dungeon"
end

-- An instance's (or a wing's) levels: "15-24", "60" when both ends are one level, nil when the data has none.
function ns.Levels(inst)
	local lo, hi = tonumber(inst.min), tonumber(inst.max)
	if not lo or lo < 1 then
		return nil
	end
	if not hi or hi <= lo then
		return tostring(lo)
	end
	return lo .. "-" .. hi
end

-- "Dungeon, levels 15-24", "Raid, level 60", or just the kind when the levels are unknown.
function ns.KindLevels(inst)
	local lv = ns.Levels(inst)
	if not lv then
		return ns.Kind(inst)
	end
	return ns.Kind(inst) .. (lv:find("-", 1, true) and ", levels " or ", level ") .. lv
end

-- Every entrance, built once from the data: { continent, x, y (the middle of its doors), members =
-- { instances, by name } }. Doors within ns.GROUP yards of each other on one continent, directly or
-- through another door, are one entrance.
function ns.Entrances()
	if ns.built then
		return ns.built
	end
	local list = type(ns.Data) == "table" and type(ns.Data.instances) == "table" and ns.Data.instances or {}
	local groups = {}
	for _, inst in ipairs(list) do
		local into
		for gi = #groups, 1, -1 do
			local g = groups[gi]
			local near = false
			for _, m in ipairs(g.members) do
				if m.continent == inst.continent and (m.x - inst.x) ^ 2 + (m.y - inst.y) ^ 2 < ns.GROUP ^ 2 then
					near = true
					break
				end
			end
			if near then
				if into then -- this door joins two groups: fold the later one in
					for _, m in ipairs(g.members) do
						into.members[#into.members + 1] = m
					end
					table.remove(groups, gi)
				else
					into = g
					g.members[#g.members + 1] = inst
				end
			end
		end
		if not into then
			groups[#groups + 1] = { continent = inst.continent, members = { inst } }
		end
	end
	for _, g in ipairs(groups) do
		local sx, sy = 0, 0
		for _, m in ipairs(g.members) do
			sx, sy = sx + m.x, sy + m.y
		end
		g.x, g.y = sx / #g.members, sy / #g.members
		table.sort(g.members, function(a, b)
			return a.name < b.name
		end)
	end
	ns.built = groups
	return groups
end

-- The zone an entrance lies in: its name, asked again until the client names one.
function ns.Zone(e)
	if e.zone == nil then
		e.zone, e.mapID = ZoneAt(e.continent, e.x, e.y)
	end
	return e.zone
end

-- Is this instance shown on a zone map (wide false) or a continent or world map (wide true)?
function ns.Wanted(inst, wide)
	local key = (inst.raid and "raid" or "dungeon") .. (wide and "Continent" or "Zone")
	return ns.db[key] and true or false
end

-- Does the client draw its own entrances on this map? Then ours stay off it.
function ns.GameShows(uiMapID)
	local J = type(C_EncounterJournal) == "table" and C_EncounterJournal or nil
	if not J or type(J.GetDungeonEntrancesForMap) ~= "function" then
		return false
	end
	local ok, list = pcall(J.GetDungeonEntrancesForMap, uiMapID)
	return ok and type(list) == "table" and #list > 0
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

-- The entrances a map shows: a list of { entrance = , shown = { its instances on this map }, x = ,
-- y = }. Zone maps and continent or world maps by the options; never a dungeon's or a cave's map.
function ns.On(uiMapID)
	local out = {}
	local info = MapInfo(uiMapID)
	if not info then
		return out
	end
	local kind = info.mapType
	local wide = kind == MapKind("Continent") or kind == MapKind("World")
	if not (wide or kind == MapKind("Zone")) or ns.GameShows(uiMapID) then
		return out
	end
	local here = kind ~= MapKind("World") and ContinentOf(uiMapID) or nil
	for _, e in ipairs(ns.Entrances()) do
		if not here or here == e.continent then
			local shown = {}
			for _, m in ipairs(e.members) do
				if ns.Wanted(m, wide) then
					shown[#shown + 1] = m
				end
			end
			if #shown > 0 then
				local x, y = OnMap(e.continent, e.x, e.y, uiMapID)
				if x then
					out[#out + 1] = { entrance = e, shown = shown, x = x, y = y }
				end
			end
		end
	end
	return out
end

-- A pin's look: a dungeon's when it holds a dungeon shown here, else a raid's.
function ns.Style(shown)
	local kind = "raid"
	for _, m in ipairs(shown) do
		if not m.raid then
			kind = "dungeon"
			break
		end
	end
	local size = tonumber(ns.db[kind .. "Size"]) or 20
	local alpha = (tonumber(ns.db[kind .. "Alpha"]) or 100) / 100
	return ns.ATLAS[kind], size, alpha
end

-- ---------------------------------------------------------------- pins

local pins = {}

local function Map()
	local map = WorldMapFrame
	return type(map) == "table" and map or nil
end

-- The tooltip of an entrance's pin (the world map's, or Map Icons' on the minimap): its instances
-- shown there with their levels (a lone instance's wings too: Scarlet Monastery's four) and its zone.
function ns.Tip(owner, shown, entrance)
	if not shown or not entrance or type(GameTooltip) ~= "table" then
		return
	end
	GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
	if #shown == 1 then
		local inst = shown[1]
		GameTooltip:SetText(ns.Name(inst))
		GameTooltip:AddLine(ns.KindLevels(inst), 0.67, 0.67, 0.67)
		for _, w in ipairs(type(inst.wings) == "table" and inst.wings or {}) do
			GameTooltip:AddDoubleLine(w.name, ns.Levels(w) or "", 1, 1, 1, 0.67, 0.67, 0.67)
		end
	else
		local raids = 0
		for _, m in ipairs(shown) do
			raids = raids + (m.raid and 1 or 0)
		end
		GameTooltip:SetText(raids == 0 and "Dungeons" or raids == #shown and "Raids" or "Dungeons and raids")
		for _, m in ipairs(shown) do
			local lv = ns.Levels(m)
			GameTooltip:AddDoubleLine(ns.Name(m), ns.Kind(m) .. (lv and " " .. lv or ""), 1, 1, 1, 0.67, 0.67, 0.67)
		end
	end
	local zone = ns.Zone(entrance)
	if zone then
		GameTooltip:AddLine(zone, 0.67, 0.67, 0.67)
	end
	GameTooltip:Show()
end

local function ShowTip(pin)
	ns.Tip(pin, pin.inside, pin.entrance)
end

-- For Map Icons' minimap (docs/features/mapicons.md): every entrance holding an instance whose kind
-- want("dungeon" or "raid") takes, as { continent, x, y (world), atlas, alpha, tip = fn(owner) }.
-- The look follows ns.Style, as on the world map.
function ns.MinimapPins(want)
	local out = {}
	for _, e in ipairs(ns.Entrances()) do
		local shown = {}
		for _, m in ipairs(e.members) do
			if want(m.raid and "raid" or "dungeon") then
				shown[#shown + 1] = m
			end
		end
		if #shown > 0 then
			local atlas, _, alpha = ns.Style(shown)
			out[#out + 1] = {
				continent = e.continent,
				x = e.x,
				y = e.y,
				atlas = atlas,
				alpha = alpha,
				tip = function(owner)
					ns.Tip(owner, shown, e)
				end,
			}
		end
	end
	return out
end

local function NewPin(canvas)
	local pin = CreateFrame("Frame", nil, canvas)
	pin.icon = pin:CreateTexture(nil, "OVERLAY")
	pin.icon:SetAllPoints()
	pin:EnableMouse(true)
	pin:SetMouseClickEnabled(false) -- hover only: a click is the map's
	pin:SetScript("OnEnter", function(self)
		root.TryQuiet(ns, "tooltip", ShowTip, self)
	end)
	pin:SetScript("OnLeave", function()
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
		pins[i].entrance, pins[i].inside = nil, nil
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
	-- (with OpenMap's map on, its own icons stand in: root.Map.OpenMapShowing)
	if not ns.enabled or not map:IsShown() or root.Map.OpenMapShowing() or HostHides() then
		HideFrom(1)
		return
	end
	local id = map:GetMapID()
	local list = type(id) == "number" and ns.On(id) or {}
	local canvas = map:GetCanvas()
	for i, at in ipairs(list) do
		local pin = pins[i] or NewPin(canvas)
		pins[i] = pin
		pin.entrance, pin.inside, pin.x, pin.y = at.entrance, at.shown, at.x, at.y
		local atlas, size, alpha = ns.Style(at.shown)
		pin:SetSize(size, size)
		pin:SetAlpha(alpha)
		pin:SetFrameLevel(2100) -- over the map's art and points of interest (Blizzard's pins start at 2000)
		pin.icon:SetAtlas(atlas)
		Place(map, pin)
		pin:Show()
	end
	HideFrom(#list + 1)
end

-- The map zoomed or changed size: the pins stay, their places move.
local function Replace()
	local map = Map()
	if not map or not ns.enabled then
		return
	end
	for _, pin in ipairs(pins) do
		if pin.entrance then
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
	map:HookScript("OnHide", refresh)
end

-- OpenMap's map turning on or off: the pins go or come back. OpenMap can load after this addon, so
-- this is tried again at each ADDON_LOADED until it takes.
local function Watch()
	if not ns.openMap then
		ns.openMap = root.Map.WatchOpenMap(ns, function()
			root.TryQuiet(ns, "refresh", ns.Refresh)
		end)
	end
end

-- ---------------------------------------------------------------- settings and commands

ns.title = "Dungeon Entrances"
ns.description = "Puts a pin on the world map at the door of every dungeon and raid. Hover a pin for its name, its levels and the zone it is in. "
	.. "Forever's own map shows no entrances; the doors come from the game's own data. "
	.. "Dungeons and raids each have their own switches for zone maps and continent maps, an icon size and an opacity. "
	.. "Forever's nine new dungeons have no door in the game's data: their pins are placed from the OpenMap addon's map data. "
	.. "With the OpenMap addon's map showing, these pins step aside: OpenMap draws its own."
ns.icon = "Interface\\Icons\\INV_Misc_Map_01"
ns.blurb = "Map pins at every dungeon and raid door"
ns.options = {
	{
		key = "dungeonZone",
		grid = true, -- (Map Icons' grid sets it there)
		type = "toggle",
		label = "Dungeons On Zone Maps",
		tooltip = "Shows dungeon entrances on zone maps.",
		default = true,
	},
	{
		key = "dungeonContinent",
		grid = true, -- (Map Icons' grid sets it there)
		type = "toggle",
		label = "Dungeons On Continent Maps",
		tooltip = "Shows dungeon entrances on the continent maps and the world map.",
		default = true,
	},
	{
		key = "raidZone",
		grid = true, -- (Map Icons' grid sets it there)
		type = "toggle",
		label = "Raids On Zone Maps",
		tooltip = "Shows raid entrances on zone maps.",
		default = true,
	},
	{
		key = "raidContinent",
		grid = true, -- (Map Icons' grid sets it there)
		type = "toggle",
		label = "Raids On Continent Maps",
		tooltip = "Shows raid entrances on the continent maps and the world map.",
		default = true,
	},
	{
		key = "dungeonSize",
		grid = true, -- (Map Icons' grid sets it there)
		type = "range",
		label = "Dungeon Icon Size",
		tooltip = "How big a dungeon's icon is on the map. A pin that holds a dungeon and a raid takes the dungeon's look.",
		default = 20,
		min = 12,
		max = 40,
		step = 2,
	},
	{
		key = "raidSize",
		grid = true, -- (Map Icons' grid sets it there)
		type = "range",
		label = "Raid Icon Size",
		tooltip = "How big a raid's icon is on the map.",
		default = 20,
		min = 12,
		max = 40,
		step = 2,
	},
	{
		key = "dungeonAlpha",
		grid = true, -- (Map Icons' grid sets it there)
		type = "range",
		label = "Dungeon Icon Opacity",
		tooltip = "100 is solid. Lower lets the map show through a dungeon's icon.",
		default = 100,
		min = 20,
		max = 100,
		step = 10,
	},
	{
		key = "raidAlpha",
		grid = true, -- (Map Icons' grid sets it there)
		type = "range",
		label = "Raid Icon Opacity",
		tooltip = "100 is solid. Lower lets the map show through a raid's icon.",
		default = 100,
		min = 20,
		max = 100,
		step = 10,
	},
}
ns.slash = { "/kwe", "/kwentrances" }

-- The instances whose name holds this text (nil or "": every one), nearest door first when the
-- player's place is known: { { inst = , entrance = , yards = (nil on another continent, or place
-- unknown) } }.
function ns.Find(text)
	text = type(text) == "string" and text:lower() or ""
	local continent, px, py = PlayerSpot()
	local out = {}
	for _, e in ipairs(ns.Entrances()) do
		for _, m in ipairs(e.members) do
			if text == "" or ns.Name(m):lower():find(text, 1, true) or m.name:lower():find(text, 1, true) then
				local yards
				if continent and continent == m.continent then
					yards = math.sqrt((m.x - px) ^ 2 + (m.y - py) ^ 2)
				end
				out[#out + 1] = { inst = m, entrance = e, yards = yards }
			end
		end
	end
	table.sort(out, function(a, b)
		if (a.yards ~= nil) ~= (b.yards ~= nil) then
			return a.yards ~= nil
		end
		if a.yards and a.yards ~= b.yards then
			return a.yards < b.yards
		end
		return ns.Name(a.inst) < ns.Name(b.inst)
	end)
	return out
end

-- "Deadmines (Dungeon, levels 17-26), Westfall", with how far it is when that is known.
local function Line(found)
	local line = ns.Name(found.inst) .. " " .. GREY .. "(" .. ns.KindLevels(found.inst) .. ")|r"
	local zone = ns.Zone(found.entrance)
	if zone then
		line = line .. ", " .. zone
	end
	if found.yards then
		line = line .. " " .. GREY .. "(" .. Yards(found.yards) .. ")|r"
	end
	return line
end

-- Puts the game's own map pin on an instance's door and follows it. Returns true when the pin is
-- set. The player asked for it by name (/kwe go), and one pin replaces another they set before.
function ns.Mark(inst)
	return Maps.Pin(inst.continent, inst.x, inst.y, nil, ns.Name(inst))
end

-- The instances whose door is on the zone map the player is on, by name.
local function Here()
	local id = PlayerMap()
	local info = id and MapInfo(id)
	local out = {}
	if info and info.mapType == MapKind("Zone") then
		for _, e in ipairs(ns.Entrances()) do
			if OnMap(e.continent, e.x, e.y, id) and (not ContinentOf(id) or ContinentOf(id) == e.continent) then
				for _, m in ipairs(e.members) do
					out[#out + 1] = ns.Name(m)
				end
			end
		end
	end
	table.sort(out)
	return out, info and info.name
end

local function PrintHere()
	local names, zone = Here()
	if #names == 0 then
		ns:Print("No dungeon or raid door in " .. (zone or "this place") .. ". " .. GREY .. ns.slash[1] .. " all lists every one.|r")
		local nearest = ns.Find()[1]
		if nearest and nearest.yards then
			print("  Nearest: " .. Line(nearest) .. ". " .. GREY .. ns.slash[1] .. " go marks it on your map.|r")
		end
		return
	end
	ns:Print((zone or "Here") .. ": " .. table.concat(names, ", "))
end

local function PrintAll()
	local found = ns.Find()
	local raids = 0
	for _, f in ipairs(found) do
		raids = raids + (f.inst.raid and 1 or 0)
	end
	ns:Print(("%d dungeons and %d raids (game data %s):"):format(#found - raids, raids, ns.Data.build))
	local lines = {}
	for _, f in ipairs(found) do
		lines[#lines + 1] = Line({ inst = f.inst, entrance = f.entrance })
	end
	table.sort(lines)
	for _, line in ipairs(lines) do
		print("  " .. line)
	end
	local missing = type(ns.Data.missing) == "table" and ns.Data.missing or {}
	if #missing > 0 then
		print("  " .. GREY .. "No door in the game's data yet, so no pin: " .. table.concat(missing, ", ") .. ".|r")
	end
end

-- /kwe <name>: the instances that match, nearest first.
local function PrintFind(text)
	local found = ns.Find(text)
	if #found == 0 then
		ns:Print("No dungeon or raid called \"" .. text .. "\". " .. GREY .. ns.slash[1] .. " all lists every one.|r")
		return
	end
	for _, f in ipairs(found) do
		ns:Print(Line(f))
	end
	if found[1].yards then
		print("  " .. GREY .. ns.slash[1] .. " go " .. text .. " marks it on your map.|r")
	end
end

-- /kwe go [name]: the game's map pin on the nearest door, or the nearest that matches a name.
local function Go(text)
	local found = ns.Find(text)
	local first = found[1]
	if not first then
		ns:Print("No dungeon or raid called \"" .. text .. "\".")
		return
	end
	if text == "" and not first.yards then
		ns:Print("Cannot tell where you are here.")
		return
	end
	if ns.Mark(first.inst) then
		ns:Print("Marked on your map: " .. Line(first) .. ".")
	else
		ns:Print("The map takes no pin there: " .. Line(first) .. ".")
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
		ns:Print(ns.slash[1] .. " - the dungeons and raids of the zone you are in, or the nearest; " .. ns.slash[1] .. " <name> - where one is; " .. ns.slash[1] .. " go [name] - mark it, or the nearest, on your map; " .. ns.slash[1] .. " all - every one; " .. ns.slash[1] .. " options.")
	elseif word == "go" then
		Go(rest)
	elseif word ~= "" then
		PrintFind(msg:lower())
	else
		PrintHere()
	end
end

function ns.HubStatus()
	local names = Here()
	if #names > 0 then
		return "Here: " .. table.concat(names, ", ")
	end
	return ("%d dungeons and raids on the map"):format(#ns.Find())
end

function ns.OnOptionChanged()
	root.TryQuiet(ns, "refresh", ns.Refresh)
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
end

function ns.OnDisable()
	HideFrom(1)
end
