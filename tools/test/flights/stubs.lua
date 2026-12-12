-- Flight Times' client: the Quest Trash stubs (frames, settings, the whole bundle loads) plus a
-- flight master's taxi map, Blizzard's money line and the taxi events' calls.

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

-- At Ironforge's flight master. Slots: 1 Ironforge (here), 2 Stormwind, 3 Sentinel Hill (through
-- Stormwind), 4 Lakeshire (through Stormwind), 5 a flight master the data does not know.
Taxi = {
	mapID = 1415,
	onTaxi = false,
	taken = {},
	nodes = {
		{ slotIndex = 1, nodeID = 6, name = "Ironforge, Dun Morogh", state = 0 },
		{ slotIndex = 2, nodeID = 2, name = "Stormwind, Elwynn", state = 1 },
		{ slotIndex = 3, nodeID = 4, name = "Sentinel Hill, Westfall", state = 1 },
		{ slotIndex = 4, nodeID = 5, name = "Lakeshire, Redridge", state = 1 },
		{ slotIndex = 5, nodeID = 99999, name = "Somewhere New", state = 1 },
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

-- A FlightMap pin (FM_FlightPathDataProvider.lua): its node data and the map it sits on.
function Pin(slot)
	local data
	for _, n in ipairs(Taxi.nodes) do
		if n.slotIndex == slot then
			data = n
		end
	end
	return {
		taxiNodeData = data,
		GetMap = function()
			return {
				GetMapID = function()
					return Taxi.mapID
				end,
			}
		end,
	}
end

-- Hovering a pin, as FlightMap_FlightPointPinMixin:OnMouseEnter builds its tooltip: the name, then
-- the cost for a reachable one. Returns the tooltip's lines.
function HoverPin(slot)
	local pin = Pin(slot)
	GameTooltip.lines = {}
	GameTooltip:SetOwner(pin, "ANCHOR_PRESERVE")
	GameTooltip:AddLine(pin.taxiNodeData.name)
	if pin.taxiNodeData.state == 1 then
		GameTooltip_AddMoneyLine(GameTooltip, TaxiNodeCost(slot))
	end
	GameTooltip:Show()
	return GameTooltip.lines
end

-- One of the old TaxiFrame's buttons (TaxiFrame.lua: TaxiButton<i>, its ID the slot).
function TaxiButton(slot)
	local b = CreateFrame("Button", "TaxiButton" .. slot)
	b.GetID = function()
		return slot
	end
	return b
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
