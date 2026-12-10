-- Map Icons' client: Dungeon Entrances' (which builds on Boats And Zeppelins'), plus the minimap,
-- the player's place in the world and a ticker that runs only when a test says so.

__include("entrances/stubs.lua")

-- The player in the world: UnitPosition answers x (north), y (west), z, and the continent; nil
-- everywhere when PlayerPos is nil (inside an instance).
PlayerPos = nil
function UnitPosition()
	if not PlayerPos then
		return nil
	end
	return PlayerPos.x, PlayerPos.y, 0, PlayerPos.continent
end
PlayerFacing = 0
function GetPlayerFacing()
	return PlayerFacing
end
ViewRadius = 300
C_Minimap = {
	GetViewRadius = function()
		return ViewRadius
	end,
}
CVars = { rotateMinimap = "0" }
C_CVar = {
	GetCVar = function(name)
		return CVars[name]
	end,
}

-- The minimap: 140 by 140, shown.
Minimap = CreateFrame("Frame", "Minimap")
Minimap.shown = true
function Minimap:GetWidth()
	return 140
end
function Minimap:GetHeight()
	return 140
end

-- Tickers: kept, run by RunTickers(), cancelled by their Cancel.
Tickers = {}
C_Timer = C_Timer or {}
C_Timer.After = C_Timer.After or function() end
C_Timer.NewTicker = function(interval, fn)
	local t = { interval = interval, fn = fn }
	function t:Cancel()
		self.cancelled = true
	end
	table.insert(Tickers, t)
	return t
end
function LiveTickers()
	local n = 0
	for _, t in ipairs(Tickers) do
		n = n + (t.cancelled and 0 or 1)
	end
	return n
end
function RunTickers(times)
	for _ = 1, times or 1 do
		for _, t in ipairs(Tickers) do
			if not t.cancelled then
				t.fn()
			end
		end
	end
end

-- A section header on a settings page lands in SettingsButtons as "header: <name>".
function CreateSettingsListSectionHeaderInitializer(name, tooltip)
	return { text = "header: " .. name, tooltip = tooltip }
end
