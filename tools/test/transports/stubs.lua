-- Boats And Zeppelins' client: the Least Valuable stubs (widgets, settings, tooltip), plus a small
-- world of maps (transports/world.lua) and a world map frame.

__include("leastvaluable/stubs.lua")

__include("transports/world.lua")

-- The flight masters the client names on a continent's map: TaxiNodes[map] = { { nodeID, name } }.
-- Empty: the client names none, and a dock takes the English town of the data.
TaxiNodes = {}
TaxiCalls = 0
C_TaxiMap = {
	GetTaxiNodesForMap = function(id)
		TaxiCalls = TaxiCalls + 1
		local out = {}
		for _, n in ipairs(TaxiNodes[id] or {}) do
			out[#out + 1] = { nodeID = n[1], name = n[2], position = { x = 0, y = 0 }, faction = 0 }
		end
		return out
	end,
}

-- The player's side: "Alliance", "Horde" or nil (not known).
PlayerFaction = "Alliance"
function UnitFactionGroup()
	return PlayerFaction
end

-- Frames remember where they were put and at what scale.
local plainCreate = CreateFrame
function CreateFrame(kind, name, parent)
	local f = plainCreate(kind, name, parent)
	f.scale = 1
	function f:SetScale(s)
		self.scale = s
	end
	function f:GetScale()
		return rawget(self, "scale")
	end
	function f:SetPoint(point, to, toPoint, x, y)
		self.point, self.anchor, self.px, self.py = point, to, x, y
	end
	function f:SetMouseClickEnabled(on)
		self.clicks = on
	end
	function f:SetAlpha(a)
		self.alpha = a
	end
	return f
end

-- The world map: a canvas of 1000 by 600, zoomed by CanvasScale.
CanvasScale = 1
local canvas = plainCreate("Frame")
function canvas:GetWidth()
	return 1000
end
function canvas:GetHeight()
	return 600
end
WorldMapFrame = plainCreate("Frame", "WorldMapFrame")
WorldMapFrame.shown = false
function WorldMapFrame:GetMapID()
	return rawget(self, "mapID")
end
function WorldMapFrame:GetCanvas()
	return canvas
end
function WorldMapFrame:GetCanvasScale()
	return CanvasScale
end
function WorldMapFrame:OnMapChanged() end
-- Like the client's MapCanvasMixin: a new map, then OnMapChanged; a right-click's zoom out.
function WorldMapFrame:SetMapID(id)
	self.mapID = id
	self:OnMapChanged()
end
function WorldMapFrame:NavigateToParentMap()
	local m = Maps[rawget(self, "mapID")]
	if m and m.parent then
		self:SetMapID(m.parent)
	end
end
function WorldMapFrame:OnCanvasScaleChanged() end
function WorldMapFrame:OnCanvasSizeChanged() end
-- Like the client, every hook on a script runs (Boats And Zeppelins and Dungeon Entrances both
-- hook the map's OnShow and OnHide).
MapHooks = {}
function WorldMapFrame:HookScript(which, fn)
	local before = MapHooks[which]
	MapHooks[which] = before and function(...)
		before(...)
		fn(...)
	end or fn
end
MapCanvas = canvas

-- Opens the map on a zone the way the client does: shown, then told its map.
function OpenMap(id)
	WorldMapFrame.shown = true
	if MapHooks.OnShow then
		MapHooks.OnShow(WorldMapFrame)
	end
	WorldMapFrame.mapID = id
	WorldMapFrame:OnMapChanged()
end
function CloseMap()
	WorldMapFrame.shown = false
	if MapHooks.OnHide then
		MapHooks.OnHide(WorldMapFrame)
	end
end
function ZoomMap(scale)
	CanvasScale = scale
	WorldMapFrame:OnCanvasScaleChanged()
end

-- The player's race, a ChrRaces id: 95 High Order Skyborne, 96 Windshaper Skyborne. nil: the
-- client does not know it yet.
PlayerRaceID = 1
function UnitRace()
	if PlayerRaceID == nil then
		return nil
	end
	return "Race", "Race", PlayerRaceID
end

-- The tooltip remembers its title.
function GameTooltip:SetText(t)
	self.title = t
end
