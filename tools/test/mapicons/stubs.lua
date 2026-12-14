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

-- Blizzard_Menu's context menu, as far as Map Icons' quick menu uses it: the generator runs at once into
-- a tree of descriptions (MenuStub.last) the test reads, and a test "clicks" a checkbox by calling its
-- setter, as Menu's Pick does before it refreshes the menu (MenuResponse.Refresh).
MenuStub = { opened = 0 }
local function MenuDesc(kind, text, a, b)
	local d = { kind = kind, text = text, children = {} }
	if kind == "checkbox" then
		d.isSelected, d.setSelected = a, b
	elseif kind == "button" then
		d.callback = a
	end
	local function Add(c)
		d.children[#d.children + 1] = c
		return c
	end
	function d:CreateCheckbox(t, isSelected, setSelected)
		return Add(MenuDesc("checkbox", t, isSelected, setSelected))
	end
	function d:CreateButton(t, callback)
		return Add(MenuDesc("button", t, callback))
	end
	function d:CreateTitle(t)
		return Add(MenuDesc("title", t))
	end
	function d:CreateDivider()
		return Add(MenuDesc("divider"))
	end
	function d:SetTooltip(fn)
		self.tooltip = fn
	end
	return d
end
MenuUtil = {
	CreateContextMenu = function(owner, generator)
		local top = MenuDesc("root")
		generator(owner, top)
		MenuStub.last, MenuStub.owner = top, owner
		MenuStub.opened = MenuStub.opened + 1
		return {}
	end,
}
MenuResponse = { Open = 1, Refresh = 2, Close = 3, CloseAll = 4 }
-- The description in a menu (or its submenus) whose text ends with label.
function MenuStub.Find(label, d)
	d = d or MenuStub.last
	for _, c in ipairs(d and d.children or {}) do
		if type(c.text) == "string" and c.text:sub(-#label) == label then
			return c
		end
		local found = MenuStub.Find(label, c)
		if found then
			return found
		end
	end
	return nil
end
