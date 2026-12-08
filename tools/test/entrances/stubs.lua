-- Dungeon Entrances' client: Boats And Zeppelins' (widgets, the small world of maps, a world map
-- frame), plus the zones the tests' doors stand in, the dungeon journal and the client's names.

__include("transports/stubs.lua")

-- Zones around the doors under test (rect = { top, bottom, left, right }: world x runs north,
-- world y west). Westfall holds the Deadmines; Searing Gorge and Burning Steppes both reach
-- Blackrock Mountain, whose four doors share a pin. Stranglethorn's outline stops short of the
-- Deadmines, so the client names Westfall there.
Maps[1436] = { name = "Westfall", type = 3, parent = 1415, continent = 0, rect = { -10200, -11800, 2200, 500 } }
Maps[1427] = { name = "Searing Gorge", type = 3, parent = 1415, continent = 0, rect = { -6400, -7500, -500, -2000 } }
Maps[1428] = { name = "Burning Steppes", type = 3, parent = 1415, continent = 0, rect = { -7400, -8600, -200, -3000 } }
Maps[1434].outline = { -11600, -15500, 2500, -1500 }
for id, m in pairs(Maps) do
	m.id = id
end

-- Frames remember their opacity.
local frameCreate = CreateFrame
function CreateFrame(kind, name, parent)
	local f = frameCreate(kind, name, parent)
	f.alpha = 1
	function f:SetAlpha(a)
		self.alpha = a
	end
	return f
end

-- The dungeon journal: GameEntrances[uiMapID] = the entrances the client would draw itself.
-- Forever's client has none.
GameEntrances = {}
C_EncounterJournal = {
	GetDungeonEntrancesForMap = function(id)
		return GameEntrances[id] or {}
	end,
}

-- An instance's name in the player's language: ZoneTexts[map id], or "" (the client names none,
-- and the data's English name is used).
ZoneTexts = {}
function GetRealZoneText(id)
	return ZoneTexts[id] or ""
end
