-- Flight Times: the flight points this character has not discovered yet, grey on the flight map
-- (owner, 2026-12-12: "can we also show unowned flight paths like grayed out on the flight path
-- map?").
--
-- Forever's flight map is the old TaxiFrame (FlightTimes.lua says why). TaxiFrame_OnShow draws a
-- button for each slot whose TaxiNodeGetType is not "NONE": the flight points this character knows.
-- The client's lists can hold the others too, as NONE (the first build drew no grey points: they
-- counted as known), so known means drawn. The rest come from Data.lua: every flight master a player
-- discovers, on this character's side, on the map's continent, that the map does not draw.
--
-- Placed where the client puts that world position on the taxi map's picture
-- (C_Map.GetMapPosFromWorldPos with GetTaxiMapID(): Forever's UiMapAssignment covers 1463 and 1464),
-- once the known buttons sit where the same projection puts them; else by a straight-line fit
-- through the known buttons. docs/features/flights.md.

local _, root = ...
local ns = root.Feature("flights")
local Maps = root.Map

-- The world map's own mark for an undiscovered flight point: in the forever client's atlas list
-- (Ketho/BlizzardInterfaceResources forever, AtlasInfo.lua).
ns.UNFOUND_ATLAS = "TaxiNode_Undiscovered"
ns.UNFOUND_SIZE = 18
ns.UNFOUND_ALPHA = 0.75
-- How far (a share of the picture) the client's projection may miss a known button and still be used.
ns.PLACE_TOLERANCE = 0.02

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

local function Showing()
	return ns.enabled and ns.db ~= nil and ns.db.undiscovered ~= false
end

-- The flight points on continent this character has not discovered (known: a set of TaxiNodes
-- ids): a list of { id, node }, by id.
function ns.Unfound(known, continent)
	local nodes = ns.data and ns.data.nodes
	local side = ns.MySide()
	local out = {}
	if type(nodes) ~= "table" or type(known) ~= "table" or not side or continent == nil then
		return out
	end
	for id, node in pairs(nodes) do
		if node.learn and node.map == continent and (node.side == side or node.side == 3) and not known[id] then
			out[#out + 1] = { id = id, node = node }
		end
	end
	table.sort(out, function(a, b)
		return a.id < b.id
	end)
	return out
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

local pins = {}
ns.pins = pins

local function HideFrom(from)
	for i = from, #pins do
		pins[i].node = nil
		pins[i]:Hide()
	end
end

function ns.HideUnfound()
	HideFrom(1)
end

-- ---------------------------------------------------------------- placing them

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

-- How to put a flight master on the picture: function(node) -> x, y from its top left, 0 to 1, as
-- TaxiNodePosition gives them; and "map" or "fit". points: the known buttons { tx, ty, wx, wy }.
local function Placer(points, continent, taxiMapID)
	if taxiMapID and Maps and #points > 0 then
		local good = true
		for _, p in ipairs(points) do
			local x, y = Maps.OnMap(continent, p.wx, p.wy, taxiMapID)
			if not x or math.abs(x - p.tx) > ns.PLACE_TOLERANCE or math.abs(y - p.ty) > ns.PLACE_TOLERANCE then
				good = false
				break
			end
		end
		if good then
			return function(node)
				return Maps.OnMap(continent, node.x, node.y, taxiMapID)
			end, "map"
		end
	end
	-- Map x follows world y (west is +y), map y follows world x (north is +x).
	if #points < 2 then
		return nil
	end
	local ax, bx = Fit(points, "wy", "tx")
	local ay, by = Fit(points, "wx", "ty")
	if not ax or not ay then
		return nil
	end
	return function(node)
		return ax * node.y + bx, ay * node.x + by
	end, "fit"
end

local report -- what the last flight map showed, for /kwfly

-- What the open flight map should show: a list of { node, x, y }.
function ns.TaxiFrameUnfound()
	local frame = TaxiFrame
	if type(frame) ~= "table" or not Showing() or not frame:IsShown() then
		return {}
	end
	local count = Num(Call(NumTaxiNodes))
	local slots = ns.SlotNodes()
	local nodes = ns.data and ns.data.nodes
	if not count or not slots or type(nodes) ~= "table" then
		return {}
	end
	local known, drawn, points, here = {}, 0, {}, nil
	for slot = 1, count do
		local kind = Call(TaxiNodeGetType, slot)
		local id = slots[slot]
		if id and not Secret(kind) and type(kind) == "string" and kind ~= "NONE" then
			known[id], drawn = true, drawn + 1
			local node = nodes[id]
			if type(node) == "table" then
				if kind == "CURRENT" then
					here = node.map
				end
				local x, y = Call(TaxiNodePosition, slot)
				x, y = Num(x), Num(y)
				if x and y then
					points[#points + 1] = { tx = x, ty = y, wx = node.x, wy = node.y, map = node.map }
				end
			end
		end
	end
	-- The map's continent: the flight master's own, else the first known point's.
	here = here or (points[1] and points[1].map)
	if here == nil then
		return {}
	end
	local same = {}
	for _, p in ipairs(points) do
		if p.map == here then
			same[#same + 1] = p
		end
	end
	local place, how = Placer(same, here, Num(Call(GetTaxiMapID)))
	local out = {}
	if place then
		for _, u in ipairs(ns.Unfound(known, here)) do
			local x, y = place(u.node)
			x, y = Num(x), Num(y)
			if x and y and x >= 0 and x <= 1 and y >= 0 and y <= 1 then
				out[#out + 1] = { node = u.node, x = x, y = y }
			end
		end
	end
	report = { drawn = drawn, grey = #out, how = how }
	return out
end

function ns.MapReport()
	if not report then
		return "Undiscovered flight points: open a flight map to see them."
	end
	if not Showing() then
		return "Undiscovered flight points: turned off."
	end
	local how = report.how == "map" and "placed by the map"
		or report.how == "fit" and "placed from the known ones"
		or "could not be placed"
	return ("Last flight map: %d flight point%s known, %d not discovered yet (grey, %s).")
		:format(report.drawn, report.drawn == 1 and "" or "s", report.grey, how)
end

function ns.RefreshUnfound()
	local frame = TaxiFrame
	if type(frame) ~= "table" then
		return
	end
	local list = ns.TaxiFrameUnfound()
	local bg = type(frame.InsetBg) == "table" and frame.InsetBg or frame
	-- As TaxiFrame_OnShow places its own buttons: TAXI_MAP_WIDTH/HEIGHT from the picture's bottom left.
	local w = Num(TAXI_MAP_WIDTH) or Num(Call(bg.GetWidth, bg))
	local h = Num(TAXI_MAP_HEIGHT) or Num(Call(bg.GetHeight, bg))
	if not w or not h then
		list = {}
	end
	-- Under the known buttons, which sit on TaxiRouteMap one level up.
	local routes = TaxiRouteMap
	local level = type(routes) == "table" and Num(Call(routes.GetFrameLevel, routes)) or nil
	for i, at in ipairs(list) do
		local pin = pins[i] or NewPin(frame)
		pins[i] = pin
		pin.node, pin.x, pin.y = at.node, at.x, at.y
		pin:SetSize(ns.UNFOUND_SIZE, ns.UNFOUND_SIZE)
		pin:SetAlpha(ns.UNFOUND_ALPHA)
		if level then
			pin:SetFrameLevel(level)
		end
		pin:ClearAllPoints()
		pin:SetPoint("CENTER", bg, "BOTTOMLEFT", math.floor(at.x * w + 0.5), math.floor((1 - at.y) * h + 0.5))
		pin:Show()
	end
	HideFrom(#list + 1)
end

-- ---------------------------------------------------------------- hooks

local function Refresh()
	root.TryQuiet(ns, "undiscovered", ns.RefreshUnfound)
end

-- Hooks cannot be removed: set once, they do nothing while the feature is off. TaxiFrame comes with
-- Blizzard_UIPanels_Game, so this is tried again at each ADDON_LOADED until it takes.
function ns.HookMap()
	local taxi = TaxiFrame
	if type(taxi) == "table" and type(taxi.HookScript) == "function" and not ns.taxiFrameHooked then
		ns.taxiFrameHooked = true
		taxi:HookScript("OnShow", Refresh)
		taxi:HookScript("OnHide", Refresh)
	end
end

ns:RegisterEvent("ADDON_LOADED", function()
	ns.HookMap()
end)
