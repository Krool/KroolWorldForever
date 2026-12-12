-- Flight Times' client: the Quest Trash stubs (frames, settings, the whole bundle loads) plus a
-- flight master's taxi map (Forever's: the old TaxiFrame), Blizzard's money line and the taxi
-- events' calls.

__include("questtrash/stubs.lua")

Me = "Stone-God"
function UnitFullName()
	return Me, "" -- Forever names are first and last; the realm is blank since 71037
end

Clock = 1000
function GetTime()
	return Clock
end

-- hooksecurefunc(name, fn) or hooksecurefunc(table, name, fn): fn runs after the original.
HookCount = {}
function hooksecurefunc(a, b, c)
	local tbl, name, fn = a, b, c
	if type(a) == "string" then
		tbl, name, fn = _G, a, b
	end
	local orig = tbl[name]
	HookCount[name] = (HookCount[name] or 0) + 1
	tbl[name] = function(...)
		local r = { orig(...) }
		fn(...)
		return table.unpack(r)
	end
end

function GameTooltip:GetOwner()
	return self.owner
end
-- Blizzard's cost line (Blizzard_GameTooltip/Mainline/GameTooltip.lua).
function GameTooltip_AddMoneyLine(tip, copper)
	tip:AddLine("money " .. tostring(copper))
end

-- At Ironforge's flight master, on Forever's Eastern Kingdoms taxi map (UiMap 1463). Slots: 1
-- Ironforge (here), 2 Stormwind, 3 Sentinel Hill (through Stormwind), 4 Lakeshire (through
-- Stormwind), 5 a flight master the data does not know, 6 Menethil Harbor, which the client lists
-- but TaxiFrame does not draw ("NONE": not discovered).
Taxi = {
	mapID = 1463,
	onTaxi = false,
	taken = {},
	nodes = {
		{ slotIndex = 1, nodeID = 6, name = "Ironforge, Dun Morogh", state = 0, type = "CURRENT" },
		{ slotIndex = 2, nodeID = 2, name = "Stormwind, Elwynn", state = 1, type = "REACHABLE" },
		{ slotIndex = 3, nodeID = 4, name = "Sentinel Hill, Westfall", state = 1, type = "REACHABLE" },
		{ slotIndex = 4, nodeID = 5, name = "Lakeshire, Redridge", state = 1, type = "REACHABLE" },
		{ slotIndex = 5, nodeID = 99999, name = "Somewhere New", state = 1, type = "REACHABLE" },
		{ slotIndex = 6, nodeID = 7, name = "Menethil Harbor, Wetlands", state = 2, type = "NONE" },
	},
	routes = {
		[2] = { { 1, 2 } },
		[3] = { { 1, 2 }, { 2, 3 } },
		[4] = { { 1, 2 }, { 2, 4 } },
		[5] = { { 1, 5 } },
	},
	cost = { [2] = 50, [3] = 110, [4] = 110, [5] = 200 },
}
C_TaxiMap = {
	GetAllTaxiNodes = function(mapID)
		if Taxi.secretNodes then
			return Secret()
		end
		return mapID == Taxi.mapID and Taxi.nodes or {}
	end,
}
function GetTaxiMapID()
	return Taxi.mapID
end
function NumTaxiNodes()
	return #Taxi.nodes
end
function TaxiNodeGetType(slot)
	local n = Taxi.nodes[slot]
	return n and n.type or "NONE"
end
function TaxiNodeName(slot)
	local n = Taxi.nodes[slot]
	return n and n.name or ""
end
function GetNumRoutes(slot)
	return #(Taxi.routes[slot] or {})
end
function TaxiGetNodeSlot(slot, hop, isSource)
	local h = (Taxi.routes[slot] or {})[hop]
	return h and (isSource and h[1] or h[2]) or nil
end
function TaxiNodeCost(slot)
	return Taxi.cost[slot] or 0
end
function TakeTaxiNode(slot)
	Taxi.taken[#Taxi.taken + 1] = slot
end
function TaxiRequestEarlyLanding() end
function UnitOnTaxi()
	return Taxi.onTaxi
end

-- TaxiFrame's buttons (TaxiFrame.lua: TaxiButton<i>, its ID the slot).
local buttons = {}
function TaxiButton(slot)
	if not buttons[slot] then
		local b = CreateFrame("Button", "TaxiButton" .. slot)
		b.GetID = function()
			return slot
		end
		buttons[slot] = b
	end
	return buttons[slot]
end

-- Hovering a button, as TaxiNodeOnButtonEnter builds its tooltip: the name, then the cost for a
-- reachable one. Returns the tooltip's lines.
function HoverPin(slot)
	GameTooltip.lines = {}
	GameTooltip:SetOwner(TaxiButton(slot), "ANCHOR_RIGHT")
	GameTooltip:AddLine(TaxiNodeName(slot))
	if TaxiNodeGetType(slot) == "REACHABLE" then
		GameTooltip_AddMoneyLine(GameTooltip, TaxiNodeCost(slot))
	end
	GameTooltip:Show()
	return GameTooltip.lines
end

-- Takes the flight to slot and flies it for secs: the click, leaving the ground, landing.
function Fly(slot, secs, opts)
	opts = opts or {}
	TakeTaxiNode(slot)
	Clock = Clock + (opts.wait or 1)
	Taxi.onTaxi = true
	FireEvent("PLAYER_CONTROL_LOST")
	Clock = Clock + secs
	if opts.early then
		TaxiRequestEarlyLanding()
	end
	Taxi.onTaxi = false
	FireEvent("PLAYER_CONTROL_GAINED")
end

-- ---------------------------------------------------------------- the flight map's picture

-- The widget calls the pins use, recorded.
local meta = getmetatable(UIParent)
local base = meta.__index
local Extra = {}
meta.__index = function(t, k)
	return Extra[k] or base(t, k)
end
function Extra:SetPoint(point, rel, relPoint, x, y)
	self.point = { point, rel, relPoint, x, y }
end
function Extra:ClearAllPoints()
	self.point = nil
end
function Extra:SetDesaturated(v)
	self.desaturated = v and true or false
end
function Extra:SetAlpha(a)
	self.alpha = a
end
function Extra:SetSize(w, h)
	self.w, self.h = w, h
end
function Extra:SetFrameLevel(l)
	self.level = l
end
function Extra:GetFrameLevel()
	return rawget(self, "level") or 1
end
function Extra:HookScript(which, fn)
	self.hooks = rawget(self, "hooks") or {}
	self.hooks[#self.hooks + 1] = { which, fn }
end
function RunHooks(frame, which)
	for _, h in ipairs(rawget(frame, "hooks") or {}) do
		if h[1] == which then
			h[2](frame)
		end
	end
end

Faction = "Alliance"
function UnitFactionGroup()
	return Faction
end

-- Forever's Eastern Kingdoms taxi map, UiMap 1463: its UiMapAssignment region (world x -15980 to
-- 5817, y -11880 to 9917; 71309), the picture's x from world y and its y from world x.
function Project(wx, wy)
	return (9917 - wy) / 21797, (5817 - wx) / 21797
end
ProjectionOff = 0 -- a client whose projection misses the buttons by this much
function CreateVector2D(x, y)
	return { x = x, y = y }
end
C_Map = {
	GetMapPosFromWorldPos = function(continent, vec, uiMapID)
		if continent ~= 0 or uiMapID ~= Taxi.mapID then
			return nil
		end
		local x, y = Project(vec.x, vec.y)
		return uiMapID, { x = x + ProjectionOff, y = y }
	end,
}
-- Where TaxiFrame puts a slot's button: where the client projects its flight master.
function TaxiNodePosition(slot)
	local n = Taxi.nodes[slot]
	local d = n and __ns.features.flights.data.nodes[n.nodeID]
	if not d then
		return 0.5, 0.5
	end
	return Project(d.x, d.y)
end

-- TaxiFrame (BasicFrameTemplateWithInset: its picture is InsetBg, 580 square) and TaxiRouteMap,
-- the frame its buttons sit on.
function MakeTaxiFrame()
	local frame = CreateFrame("Frame", "TaxiFrame")
	local bg = CreateFrame("Frame")
	frame.InsetBg = bg
	frame:Hide()
	local routes = CreateFrame("Frame", "TaxiRouteMap")
	routes:SetFrameLevel(5)
	return frame, bg
end
TAXI_MAP_WIDTH, TAXI_MAP_HEIGHT = 580, 580

-- The names of the pins showing.
function Shown(pins)
	local out = {}
	for _, pin in ipairs(pins) do
		if pin:IsShown() and type(pin.node) == "table" then
			out[#out + 1] = pin.node.name
		end
	end
	return out
end
function PinFor(pins, name)
	for _, pin in ipairs(pins) do
		if pin:IsShown() and type(pin.node) == "table" and pin.node.name == name then
			return pin
		end
	end
	return nil
end
