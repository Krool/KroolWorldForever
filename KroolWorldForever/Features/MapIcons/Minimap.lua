-- Map Icons on the minimap: the parts' icons and the townsfolk near the player
-- (docs/features/mapicons.md).
--
-- Placed with the math of HereBeDragons-Pins (BSD; not embedded): the gap between the player and
-- the icon in the world, over C_Minimap.GetViewRadius() yards, from the minimap's center. World x
-- runs north and world y west (the order of UnitPosition and of the parts' data), so east is the
-- drop in y. With "Rotate Minimap" on, the gap turns with GetPlayerFacing() so the way the player
-- faces stays up. An icon beyond 90% of the radius is hidden, as HereBeDragons hides one that is not
-- set to float on the edge.
--
-- One ticker, while Map Icons is on and a kind is set to show there. Inside an instance the client
-- keeps the player's position from addons, and nothing shows. The icons are filed by continent in
-- squares of ns.CELL yards, and a tick looks only at the squares the minimap can reach.

local _, root = ...
local ns = root.Feature("mapicons")

ns.TICK = 0.1 -- seconds between moves
ns.REBUILD = 20 -- ticks between asking the parts again (their switches and looks)
ns.EDGE = 0.9 -- of the radius: past it an icon is hidden
ns.CELL = 500 -- yards: the side of a square the icons are filed in

local function Secret(v)
	return issecretvalue ~= nil and issecretvalue(v) and true or false
end

local function Num(v)
	return type(v) == "number" and v == v and not Secret(v)
end

local pins = {}
local items -- the icons, by continent and square: { [continent] = { [cx] = { [cy] = { item, ... } } } }
local kinds -- the townsfolk icons by continent and kind, for the edge: { [continent] = { [kind] = { item, ... } } }
local ticks = 0

local function Mini()
	local m = Minimap
	return type(m) == "table" and m or nil
end

-- Where the player stands: continent, x (north), y (west); nil where the client will not say.
function ns.PlayerWorld()
	if type(UnitPosition) == "function" then
		local ok, x, y, _, continent = pcall(UnitPosition, "player")
		if ok and Num(x) and Num(y) and Num(continent) then
			return continent, x, y
		end
	end
	return nil
end

local function Facing()
	if type(GetPlayerFacing) ~= "function" then
		return nil
	end
	local ok, f = pcall(GetPlayerFacing)
	return ok and Num(f) and f or nil
end

local function Rotates()
	local C = type(C_CVar) == "table" and C_CVar or nil
	if not C or type(C.GetCVar) ~= "function" then
		return false
	end
	local ok, v = pcall(C.GetCVar, "rotateMinimap")
	return ok and not Secret(v) and v == "1"
end

local function Radius()
	local M = type(C_Minimap) == "table" and C_Minimap or nil
	if not M or type(M.GetViewRadius) ~= "function" then
		return nil
	end
	local ok, r = pcall(M.GetViewRadius)
	return ok and Num(r) and r > 0 and r or nil
end

local function File(it)
	if not (Num(it.continent) and Num(it.x) and Num(it.y)) then
		return
	end
	local cx, cy = math.floor(it.x / ns.CELL), math.floor(it.y / ns.CELL)
	local c = items[it.continent] or {}
	items[it.continent] = c
	c[cx] = c[cx] or {}
	c[cx][cy] = c[cx][cy] or {}
	table.insert(c[cx][cy], it)
	if it.kind then
		local k = kinds[it.continent] or {}
		kinds[it.continent] = k
		k[it.kind] = k[it.kind] or {}
		table.insert(k[it.kind], it)
	end
end

-- Asks each part that is on, and the townsfolk, for their icons, filed by continent and square.
local function Build()
	items, kinds = {}, {}
	for _, P in ipairs(root.PartsOf(ns)) do
		if P.enabled and type(P.MinimapPins) == "function" then
			local ok, list = root.TryQuiet(P, "minimap", P.MinimapPins, ns.Wants)
			if ok and type(list) == "table" then
				for _, it in ipairs(list) do
					File(it)
				end
			end
		end
	end
	if ns.FolkMinimapPins then
		local ok, list = root.TryQuiet(ns, "minimap townsfolk", ns.FolkMinimapPins, ns.Wants)
		if ok and type(list) == "table" then
			for _, it in ipairs(list) do
				File(it)
			end
		end
	end
end

local function ShowTip(pin)
	if pin.item and type(pin.item.tip) == "function" then
		pin.item.tip(pin)
	end
end

local function NewPin(parent)
	local pin = CreateFrame("Frame", nil, parent)
	pin.icon = pin:CreateTexture(nil, "OVERLAY")
	pin.icon:SetAllPoints()
	pin:EnableMouse(true)
	pin:SetMouseClickEnabled(false) -- hover only: a click is the minimap's (a ping)
	pin:SetScript("OnEnter", function(self)
		root.TryQuiet(ns, "minimap tooltip", ShowTip, self)
	end)
	pin:SetScript("OnLeave", function()
		if type(GameTooltip) == "table" then
			GameTooltip:Hide()
		end
	end)
	return pin
end

local function HideFrom(n)
	for i = n, #pins do
		pins[i].item = nil
		pins[i]:Hide()
	end
end

-- Where an icon goes from the minimap's center, as a share of its half width and half height
-- (right and up positive), or nil past the edge. Exposed for the tests.
function ns.Offset(px, py, ix, iy, radius, facing)
	local dx, dy = (py - iy) / radius, (ix - px) / radius -- east, north
	if facing then
		local c, s = math.cos(facing), math.sin(facing)
		dx, dy = dx * c + dy * s, dy * c - dx * s
	end
	if dx * dx + dy * dy > ns.EDGE * ns.EDGE then
		return nil
	end
	return dx, dy
end

-- Where an icon out of sight waits on the minimap's edge: its direction, at ns.EDGE of the radius.
function ns.EdgeOffset(px, py, ix, iy, facing)
	local dx, dy = py - iy, ix - px -- east, north
	local d = math.sqrt(dx * dx + dy * dy)
	if d <= 0 then
		return nil
	end
	dx, dy = dx / d * ns.EDGE, dy / d * ns.EDGE
	if facing then
		local c, s = math.cos(facing), math.sin(facing)
		dx, dy = dx * c + dy * s, dy * c - dx * s
	end
	return dx, dy
end

-- Puts the icons near the player on the minimap, and hides the rest.
function ns.UpdateMinimap()
	local mini = Mini()
	if not ns.enabled or not mini or not mini:IsVisible() or not ns.AnyOnMinimap() then
		HideFrom(1)
		return
	end
	ticks = ticks + 1
	if not items or ticks >= ns.REBUILD then
		ticks = 0
		Build()
	end
	local continent, px, py = ns.PlayerWorld()
	local radius = Radius()
	if not continent or not radius then
		HideFrom(1)
		return
	end
	local facing = Rotates() and Facing() or nil
	local hw, hh = mini:GetWidth() / 2, mini:GetHeight() / 2
	if not Num(hw) or not Num(hh) then
		return
	end
	local size = tonumber(ns.db.minimapSize) or 16
	local level = (mini:GetFrameLevel() or 0) + 5
	local n = 0
	local seen = {} -- the townsfolk kinds in sight
	local function Put(it, dx, dy, alpha, edge)
		n = n + 1
		local pin = pins[n] or NewPin(mini)
		pins[n] = pin
		pin.item, pin.edge = it, edge
		pin:SetSize(size, size)
		pin:SetAlpha(alpha)
		pin:SetFrameLevel(level + (it.level or 0))
		ns.SetArt(pin.icon, it.atlas)
		pin:ClearAllPoints()
		pin:SetPoint("CENTER", mini, "CENTER", dx * hw, dy * hh)
		pin:Show()
	end
	local c = items[continent]
	if c then
		local reach = math.ceil(radius / ns.CELL)
		local pcx, pcy = math.floor(px / ns.CELL), math.floor(py / ns.CELL)
		for cx = pcx - reach, pcx + reach do
			local col = c[cx]
			if col then
				for cy = pcy - reach, pcy + reach do
					for _, it in ipairs(col[cy] or {}) do
						local dx, dy = ns.Offset(px, py, it.x, it.y, radius, facing)
						if dx then
							Put(it, dx, dy, it.alpha or 1, false)
							if it.kind then
								seen[it.kind] = true
							end
						end
					end
				end
			end
		end
	end
	-- The nearest of each townsfolk kind none of which is in sight, on the edge, fainter.
	if ns.db.minimapEdge == true then
		for key, list in pairs(kinds[continent] or {}) do
			if not seen[key] then
				local best, bestD
				for _, it in ipairs(list) do
					local d = (it.x - px) ^ 2 + (it.y - py) ^ 2
					if not bestD or d < bestD then
						best, bestD = it, d
					end
				end
				if best then
					local dx, dy = ns.EdgeOffset(px, py, best.x, best.y, facing)
					if dx then
						Put(best, dx, dy, (best.alpha or 1) * 0.6, true)
					end
				end
			end
		end
	end
	HideFrom(n + 1)
end

function ns.MinimapPinsShown()
	return pins
end

local function Tick()
	root.TryQuiet(ns, "minimap", ns.UpdateMinimap)
end

function ns.StartMinimap()
	items = nil
	if not Mini() then
		return -- no minimap frame (a client or UI without one): no ticker
	end
	if ns.ticker or not ns.AnyOnMinimap() then
		Tick()
		return
	end
	if type(C_Timer) == "table" and type(C_Timer.NewTicker) == "function" then
		ns.ticker = C_Timer.NewTicker(ns.TICK, Tick)
	end
	Tick()
end

function ns.StopMinimap()
	if ns.ticker and type(ns.ticker.Cancel) == "function" then
		ns.ticker:Cancel()
	end
	ns.ticker = nil
	items = nil
	HideFrom(1)
end

-- Options changed (Map Icons' or a part's): ask the parts again, and run the ticker only while a
-- kind is set to show.
function ns.RefreshMinimap()
	items = nil
	if not ns.enabled then
		ns.StopMinimap()
	elseif ns.AnyOnMinimap() then
		ns.StartMinimap()
	else
		ns.StopMinimap()
	end
end
