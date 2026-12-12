-- Flight Times: the flight points this character has not discovered yet, grey on the flight map
-- (owner, 2026-12-12: "can we also show unowned flight paths like grayed out on the flight path
-- map?").
--
-- The flight map shows only the flight points a character knows (C_TaxiMap.GetAllTaxiNodes). The
-- rest come from Data.lua: every flight master a player discovers (TaxiNodes' CharacterBitNumber),
-- on the same continent, on this character's side, that the flight map does not list. Both of
-- Blizzard's flight maps get them:
--   FlightMap (Blizzard_FlightMap, load on demand): a pin on its canvas at the map position the
--     client gives for the flight master's world position (root.Map.OnMap), kept the same size as
--     the canvas zooms, as Map Icons places its townsfolk on the world map.
--   TaxiFrame (the old one, Blizzard_UIPanels_Game/Shared/TaxiFrame.lua): its buttons sit at
--     TaxiNodePosition(slot); a straight-line fit from the known flight points' world positions to
--     those places puts the others on the same picture.
-- docs/features/flights.md.

local _, root = ...
local ns = root.Feature("flights")
local Maps = root.Map

-- The world map's own mark for an undiscovered flight point: in the forever client's atlas list
-- (Ketho/BlizzardInterfaceResources forever, AtlasInfo.lua).
ns.UNFOUND_ATLAS = "TaxiNode_Undiscovered"
ns.UNFOUND_SIZE = 18
ns.UNFOUND_ALPHA = 0.75
-- FlightMap frame level: over the map's art, under its own flight points (MapCanvas pins start at
-- 2000, as on the world map: Map Icons' townsfolk sit at 2050 for that reason).
ns.UNFOUND_LEVEL = 1990

local function Secret(v)
	return issecretvalue ~= nil and issecretvalue(v) and true or false
end

local function Num(v)
	return v ~= nil and not Secret(v) and type(v) == "number" and v == v and v or nil
end

local function Call(fn, ...)
	if type(fn) ~= "function" then
		return nil
	end
	local ok, a, b = pcall(fn, ...)
	if not ok then
		return nil
	end
	return a, b
end

-- 1 Alliance, 2 Horde, or nil when the client does not say.
local function MySide()
	local faction = Call(UnitFactionGroup, "player")
	if faction == nil or Secret(faction) then
		return nil
	end
	return faction == "Alliance" and 1 or faction == "Horde" and 2 or nil
end

local function Showing()
	return ns.enabled and ns.db ~= nil and ns.db.undiscovered ~= false
end

-- The flight points this character has not discovered, on the continents of the known ones (a set
-- of TaxiNodes ids): a list of { id, node }, by id.
function ns.Unfound(known)
	local nodes = ns.data and ns.data.nodes
	local side = MySide()
	local out = {}
	if type(nodes) ~= "table" or type(known) ~= "table" or not side then
		return out
	end
	local continents = {}
	for id in pairs(known) do
		local node = nodes[id]
		if type(node) == "table" then
			continents[node.map] = true
		end
	end
	for id, node in pairs(nodes) do
		if node.learn and continents[node.map] and (node.side == side or node.side == 3) and not known[id] then
			out[#out + 1] = { id = id, node = node }
		end
	end
	table.sort(out, function(a, b)
		return a.id < b.id
	end)
	return out
end

-- The known flight points as a set, from a slot -> id map; nil when the map lists none.
local function KnownSet(slots)
	if type(slots) ~= "table" then
		return nil
	end
	local set, any = {}, false
	for _, id in pairs(slots) do
		set[id], any = true, true
	end
	return any and set or nil
end

-- ---------------------------------------------------------------- the pins

local function Tip(pin)
	if type(GameTooltip) ~= "table" or type(pin.node) ~= "table" then
		return
	end
	GameTooltip:SetOwner(pin, "ANCHOR_RIGHT")
	GameTooltip:AddLine(pin.node.name, 0.67, 0.67, 0.67)
	GameTooltip:AddLine("Not discovered yet: talk to its flight master once to fly here.", 1, 1, 1, true)
	GameTooltip:Show()
end

local function NewPin(parent)
	local pin = CreateFrame("Button", nil, parent)
	pin.icon = pin:CreateTexture(nil, "OVERLAY")
	pin.icon:SetAllPoints()
	pin.icon:SetAtlas(ns.UNFOUND_ATLAS)
	pin.icon:SetDesaturated(true)
	pin:SetScript("OnEnter", function(self)
		root.TryQuiet(ns, "undiscovered tooltip", Tip, self)
	end)
	pin:SetScript("OnLeave", function()
		if type(GameTooltip) == "table" then
			GameTooltip:Hide()
		end
	end)
	return pin
end

local flightPins, taxiPins = {}, {}
ns.flightPins, ns.taxiPins = flightPins, taxiPins

local function HideFrom(pins, from)
	for i = from, #pins do
		pins[i].node = nil
		pins[i]:Hide()
	end
end

function ns.HideUnfound()
	HideFrom(flightPins, 1)
	HideFrom(taxiPins, 1)
end

-- ---------------------------------------------------------------- FlightMap

local function FlightMap()
	local map = FlightMapFrame
	return type(map) == "table" and type(map.GetCanvas) == "function" and map or nil
end

-- Keeps a pin on its spot and the same size on screen as the canvas zooms.
local function Place(map, pin)
	local canvas = map:GetCanvas()
	local zoom = Num(Call(map.GetCanvasScale, map))
	local scale = zoom and zoom > 0 and 1 / zoom or 1
	local w, h = Num(Call(canvas.GetWidth, canvas)), Num(Call(canvas.GetHeight, canvas))
	if not w or not h then
		return
	end
	pin:SetScale(scale)
	pin:ClearAllPoints()
	pin:SetPoint("CENTER", canvas, "TOPLEFT", w * pin.x / scale, -h * pin.y / scale)
end

-- SlotNodes asks a pin for its map; the flight map frame answers the same way.
local function AsOwner(map)
	return {
		GetMap = function()
			return map
		end,
	}
end

-- What the flight map being looked at should show: a list of { node, x, y }.
function ns.FlightMapUnfound()
	local map = FlightMap()
	if not map or not Showing() or not map:IsShown() then
		return {}
	end
	local mapID = Num(Call(map.GetMapID, map))
	local known = mapID and KnownSet(ns.SlotNodes(AsOwner(map)))
	if not known then
		return {}
	end
	local out = {}
	for _, u in ipairs(ns.Unfound(known)) do
		local x, y = Maps.OnMap(u.node.map, u.node.x, u.node.y, mapID)
		if x then
			out[#out + 1] = { node = u.node, x = x, y = y }
		end
	end
	return out
end

function ns.RefreshFlightMap()
	local map = FlightMap()
	if not map then
		return
	end
	local list = ns.FlightMapUnfound()
	local canvas = map:GetCanvas()
	for i, at in ipairs(list) do
		local pin = flightPins[i] or NewPin(canvas)
		flightPins[i] = pin
		pin.node, pin.x, pin.y = at.node, at.x, at.y
		pin:SetSize(ns.UNFOUND_SIZE, ns.UNFOUND_SIZE)
		pin:SetAlpha(ns.UNFOUND_ALPHA)
		pin:SetFrameLevel(ns.UNFOUND_LEVEL)
		Place(map, pin)
		pin:Show()
	end
	HideFrom(flightPins, #list + 1)
end

local function ReplaceFlightPins()
	local map = FlightMap()
	if not map or not ns.enabled then
		return
	end
	for _, pin in ipairs(flightPins) do
		if type(pin.node) == "table" then
			Place(map, pin)
		end
	end
end

-- ---------------------------------------------------------------- TaxiFrame

-- t = slope * w + base through the points' (w, t), or nil when the w do not spread.
local function Fit(points, wKey, tKey)
	local n, sw, st = #points, 0, 0
	for _, p in ipairs(points) do
		sw, st = sw + p[wKey], st + p[tKey]
	end
	local mw, mt = sw / n, st / n
	local cov, var = 0, 0
	for _, p in ipairs(points) do
		cov = cov + (p[wKey] - mw) * (p[tKey] - mt)
		var = var + (p[wKey] - mw) ^ 2
	end
	if var < 1 then
		return nil
	end
	local slope = cov / var
	return slope, mt - slope * mw
end

-- The old flight map: { node, x, y } with x, y from 0 to 1 from its top left, like
-- TaxiNodePosition. Map x follows world y (west is +y) and map y follows world x (north is +x).
function ns.TaxiFrameUnfound()
	local frame = TaxiFrame
	if type(frame) ~= "table" or not Showing() or not frame:IsShown() then
		return {}
	end
	local count = Num(Call(NumTaxiNodes))
	local slots = ns.SlotNodes(nil)
	local nodes = ns.data and ns.data.nodes
	if not count or not slots or type(nodes) ~= "table" then
		return {}
	end
	local points = {}
	for slot = 1, count do
		local kind = Call(TaxiNodeGetType, slot)
		local node = slots[slot] and nodes[slots[slot]]
		if kind ~= nil and not Secret(kind) and kind ~= "NONE" and type(node) == "table" then
			local x, y = Call(TaxiNodePosition, slot)
			x, y = Num(x), Num(y)
			if x and y then
				points[#points + 1] = { tx = x, ty = y, wx = node.x, wy = node.y }
			end
		end
	end
	if #points < 2 then
		return {}
	end
	local ax, bx = Fit(points, "wy", "tx")
	local ay, by = Fit(points, "wx", "ty")
	if not ax or not ay then
		return {}
	end
	local out = {}
	for _, u in ipairs(ns.Unfound(KnownSet(slots) or {})) do
		local x, y = ax * u.node.y + bx, ay * u.node.x + by
		if x >= 0 and x <= 1 and y >= 0 and y <= 1 then
			out[#out + 1] = { node = u.node, x = x, y = y }
		end
	end
	return out
end

function ns.RefreshTaxiFrame()
	local frame = TaxiFrame
	if type(frame) ~= "table" then
		return
	end
	local list = ns.TaxiFrameUnfound()
	local bg = type(frame.InsetBg) == "table" and frame.InsetBg or frame
	local w = Num(Call(bg.GetWidth, bg)) or Num(TAXI_MAP_WIDTH)
	local h = Num(Call(bg.GetHeight, bg)) or Num(TAXI_MAP_HEIGHT)
	if not w or not h then
		list = {}
	end
	for i, at in ipairs(list) do
		local pin = taxiPins[i] or NewPin(frame)
		taxiPins[i] = pin
		pin.node, pin.x, pin.y = at.node, at.x, at.y
		pin:SetSize(ns.UNFOUND_SIZE, ns.UNFOUND_SIZE)
		pin:SetAlpha(ns.UNFOUND_ALPHA)
		pin:ClearAllPoints()
		-- As TaxiFrame_OnShow places its own buttons.
		pin:SetPoint("CENTER", bg, "BOTTOMLEFT", math.floor(at.x * w + 0.5), math.floor((1 - at.y) * h + 0.5))
		pin:Show()
	end
	HideFrom(taxiPins, #list + 1)
end

-- ---------------------------------------------------------------- hooks

local function Refresh()
	root.TryQuiet(ns, "undiscovered", ns.RefreshFlightMap)
	root.TryQuiet(ns, "undiscovered", ns.RefreshTaxiFrame)
end
ns.RefreshUnfound = Refresh

-- Hooks cannot be removed: set once each, they do nothing while the feature is off. Blizzard_FlightMap
-- loads on demand, so this is tried again at each ADDON_LOADED until it takes.
function ns.HookMaps()
	if type(hooksecurefunc) ~= "function" then
		return
	end
	local map = FlightMap()
	if map and not ns.flightMapHooked then
		ns.flightMapHooked = true
		local function replace()
			root.TryQuiet(ns, "undiscovered place", ReplaceFlightPins)
		end
		if type(map.OnMapChanged) == "function" then
			hooksecurefunc(map, "OnMapChanged", Refresh)
		end
		for _, name in ipairs({ "OnCanvasScaleChanged", "OnCanvasSizeChanged" }) do
			if type(map[name]) == "function" then
				hooksecurefunc(map, name, replace)
			end
		end
		if type(map.HookScript) == "function" then
			map:HookScript("OnShow", Refresh)
			map:HookScript("OnHide", Refresh)
		end
	end
	local taxi = TaxiFrame
	if type(taxi) == "table" and type(taxi.HookScript) == "function" and not ns.taxiFrameHooked then
		ns.taxiFrameHooked = true
		taxi:HookScript("OnShow", Refresh)
		taxi:HookScript("OnHide", Refresh)
	end
end

ns:RegisterEvent("ADDON_LOADED", function()
	ns.HookMaps()
end)
