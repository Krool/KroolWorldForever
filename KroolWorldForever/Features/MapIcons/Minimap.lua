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
-- Smooth, the way HereBeDragons-Pins draws Questie's icons (owner, 2026-12-13: "learn how they display
-- them smoothly"). A ticker every ns.TICK seconds, while Map Icons is on and a kind is set to show there,
-- sweeps: which icons are near (within the minimap's reach and ns.MARGIN yards more), each held by a pin
-- of its own, its art set once. Between sweeps a frame on the minimap moves those pins every frame, and
-- only when the player moved, turned or zoomed (OnUpdate: the moves follow the player, as HereBeDragons'
-- do; before 0.47.4 they jumped ten times a second, and a pin could change icons between ticks). Inside
-- an instance the client keeps the player's position from addons, and nothing shows. The icons are filed
-- by continent in squares of ns.CELL yards, and a sweep looks only at the squares the minimap can reach.

local _, root = ...
local ns = root.Feature("mapicons")

ns.TICK = 0.5 -- seconds between sweeps (the pins move every frame between them)
ns.REBUILD = 4 -- sweeps between asking the parts again (their switches and looks)
ns.MARGIN = 150 -- yards past the minimap's reach a sweep takes in, so an icon is held before it comes in sight
ns.EDGE = 0.9 -- of the radius: past it an icon is hidden
ns.CELL = 500 -- yards: the side of a square the icons are filed in

local function Secret(v)
	return issecretvalue ~= nil and issecretvalue(v) and true or false
end

local function Num(v)
	return type(v) == "number" and not Secret(v) and v == v
end

local pins = {} -- every pin frame made, in order
local free = {} -- pins holding nothing
local held = {} -- what the last sweep took in: { { item, pin, edge }, ... }
local driver -- the frame whose OnUpdate moves the pins between sweeps
local last = {} -- where the pins were placed from: x, y, facing, radius, hw, hh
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

-- Lets every pin go: hidden, holding nothing.
local function ReleaseAll()
	for _, pin in ipairs(pins) do
		pin.item, pin.edge = nil, nil
		pin:Hide()
	end
	free, held, last = {}, {}, {}
	for i = #pins, 1, -1 do
		free[#free + 1] = pins[i]
	end
end

-- The minimap's shape, by quarter (0.50.0). Blizzard's is round; a minimap addon that squares it
-- (ElvUI, SexyMap and others) defines the global GetMinimapShape, by the convention HereBeDragons-Pins
-- and LibDBIcon read. Each shape lists its quarters as { upper left, lower left, upper right,
-- lower right }: true where that quarter is round.
local SHAPES = {
	["ROUND"] = { true, true, true, true },
	["SQUARE"] = { false, false, false, false },
	["CORNER-TOPLEFT"] = { true, false, false, false },
	["CORNER-TOPRIGHT"] = { false, false, true, false },
	["CORNER-BOTTOMLEFT"] = { false, true, false, false },
	["CORNER-BOTTOMRIGHT"] = { false, false, false, true },
	["SIDE-LEFT"] = { true, true, false, false },
	["SIDE-RIGHT"] = { false, false, true, true },
	["SIDE-TOP"] = { true, false, true, false },
	["SIDE-BOTTOM"] = { false, true, false, true },
	["TRICORNER-TOPLEFT"] = { true, true, true, false },
	["TRICORNER-TOPRIGHT"] = { true, false, true, true },
	["TRICORNER-BOTTOMLEFT"] = { true, true, false, true },
	["TRICORNER-BOTTOMRIGHT"] = { false, true, true, true },
}

-- The quarters of the minimap's shape now (SHAPES); round when no addon says otherwise.
function ns.MinimapShape()
	local fn = _G.GetMinimapShape
	if type(fn) == "function" then
		local ok, shape = pcall(fn)
		if ok and type(shape) == "string" and not Secret(shape) and SHAPES[shape] then
			return SHAPES[shape]
		end
	end
	return SHAPES.ROUND
end

-- Whether the quarter an offset falls in is round (right and up positive).
local function RoundAt(shape, dx, dy)
	if not shape then
		return true
	end
	return shape[(dx < 0 and 1 or 3) + (dy > 0 and 0 or 1)] ~= false
end

-- Where an icon goes from the minimap's center, as a share of its half width and half height
-- (right and up positive), or nil past the edge: a circle in a round quarter, the square's sides in a
-- square one. shape: ns.MinimapShape()'s quarters (nil: round). Exposed for the tests.
function ns.Offset(px, py, ix, iy, radius, facing, shape)
	local dx, dy = (py - iy) / radius, (ix - px) / radius -- east, north
	if facing then
		local c, s = math.cos(facing), math.sin(facing)
		dx, dy = dx * c + dy * s, dy * c - dx * s
	end
	local far
	if RoundAt(shape, dx, dy) then
		far = dx * dx + dy * dy > ns.EDGE * ns.EDGE
	else
		far = math.max(math.abs(dx), math.abs(dy)) > ns.EDGE
	end
	if far then
		return nil
	end
	return dx, dy
end

-- Where an icon out of sight waits on the minimap's edge: its direction, at ns.EDGE of the radius (on
-- the circle, or on the square's side in a square quarter).
function ns.EdgeOffset(px, py, ix, iy, facing, shape)
	local dx, dy = py - iy, ix - px -- east, north
	local d = math.sqrt(dx * dx + dy * dy)
	if d <= 0 then
		return nil
	end
	dx, dy = dx / d, dy / d
	if facing then
		local c, s = math.cos(facing), math.sin(facing)
		dx, dy = dx * c + dy * s, dy * c - dx * s
	end
	local stretch = 1
	if not RoundAt(shape, dx, dy) then
		stretch = 1 / math.max(math.abs(dx), math.abs(dy)) -- out along the direction to the square's side
	end
	return dx * ns.EDGE * stretch, dy * ns.EDGE * stretch
end

-- Moves the held pins to where the player now stands, and shows those inside the edge (and, for a kind
-- none of which is in sight, its nearest on the edge). force: even if nothing moved.
local function Place(force)
	local mini = Mini()
	if not mini or #held == 0 then
		return
	end
	local continent, px, py = ns.PlayerWorld()
	local radius = Radius()
	local facing = last.rotates and Facing() or nil
	local hw, hh = mini:GetWidth() / 2, mini:GetHeight() / 2
	if not continent or not radius or not Num(hw) or not Num(hh) or continent ~= last.continent then
		return -- (the next sweep sorts it out)
	end
	if not force and px == last.x and py == last.y and facing == last.facing and radius == last.radius and hw == last.hw and hh == last.hh then
		return
	end
	last.x, last.y, last.facing, last.radius, last.hw, last.hh = px, py, facing, radius, hw, hh
	local shape = last.shape
	local seen = {}
	for _, h in ipairs(held) do
		if not h.edge then
			local it, pin = h.item, h.pin
			local dx, dy = ns.Offset(px, py, it.x, it.y, radius, facing, shape)
			if dx then
				pin:ClearAllPoints()
				pin:SetPoint("CENTER", mini, "CENTER", dx * hw, dy * hh)
				pin:Show()
				if it.kind then
					seen[it.kind] = true
				end
			else
				pin:Hide()
			end
		end
	end
	for _, h in ipairs(held) do
		if h.edge then
			local it, pin = h.item, h.pin
			local dx, dy
			if not seen[it.kind] then
				dx, dy = ns.EdgeOffset(px, py, it.x, it.y, facing, shape)
			end
			if dx then
				pin:ClearAllPoints()
				pin:SetPoint("CENTER", mini, "CENTER", dx * hw, dy * hh)
				pin:Show()
			else
				pin:Hide()
			end
		end
	end
end

-- The sweep: which icons are near the player, each held by a pin of its own (a pin keeps its icon from
-- one sweep to the next), then placed.
function ns.UpdateMinimap()
	local mini = Mini()
	if not ns.enabled or not mini or not mini:IsVisible() or not ns.AnyOnMinimap() then
		ReleaseAll()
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
		ReleaseAll()
		return
	end
	local size = tonumber(ns.db.minimapSize) or 16
	local level = (mini:GetFrameLevel() or 0) + 5
	-- What to hold: the icons within the reach and the margin, and each kind's nearest for the edge.
	local want, wantEdge = {}, {}
	local c = items[continent]
	last.shape = ns.MinimapShape() -- once a sweep: Place reads it every frame between sweeps
	local corner = 1
	for _, round in ipairs(last.shape) do
		if round == false then
			corner = 1.42 -- a square quarter's corner reaches farther than the circle: hold those icons too
		end
	end
	local reach = radius * corner + ns.MARGIN
	if c then
		local cells = math.ceil(reach / ns.CELL)
		local pcx, pcy = math.floor(px / ns.CELL), math.floor(py / ns.CELL)
		for cx = pcx - cells, pcx + cells do
			local col = c[cx]
			if col then
				for cy = pcy - cells, pcy + cells do
					for _, it in ipairs(col[cy] or {}) do
						if (it.x - px) ^ 2 + (it.y - py) ^ 2 <= reach * reach then
							want[#want + 1] = it
						end
					end
				end
			end
		end
	end
	if ns.db.minimapEdge == true then
		local keys = {}
		for key in pairs(kinds[continent] or {}) do
			keys[#keys + 1] = key
		end
		table.sort(keys) -- (the same order every sweep)
		for _, key in ipairs(keys) do
			local best, bestD
			for _, it in ipairs(kinds[continent][key]) do
				local d = (it.x - px) ^ 2 + (it.y - py) ^ 2
				if not bestD or d < bestD then
					best, bestD = it, d
				end
			end
			if best then
				wantEdge[#wantEdge + 1] = best
			end
		end
	end
	-- Keep the pins of icons still held; let the others go; give the new ones a free pin.
	local had, hadEdge = {}, {}
	for _, h in ipairs(held) do
		if h.edge then
			hadEdge[h.item] = h.pin
		else
			had[h.item] = h.pin
		end
	end
	local nowHeld = {}
	local function Hold(it, edge, pin)
		if not pin then
			pin = table.remove(free)
			if not pin then
				pin = NewPin(mini)
				pins[#pins + 1] = pin
			end
			pin.art = nil
		end
		pin.item, pin.edge = it, edge
		pin:SetSize(size, size)
		pin:SetAlpha((it.alpha or 1) * (edge and 0.6 or 1))
		pin:SetFrameLevel(level + (it.level or 0))
		if pin.art ~= it.atlas then
			ns.SetArt(pin.icon, it.atlas)
			pin.art = it.atlas
		end
		nowHeld[#nowHeld + 1] = { item = it, pin = pin, edge = edge }
	end
	for _, it in ipairs(want) do
		Hold(it, false, had[it])
		had[it] = nil
	end
	for _, it in ipairs(wantEdge) do
		Hold(it, true, hadEdge[it])
		hadEdge[it] = nil
	end
	for _, list in ipairs({ had, hadEdge }) do
		for _, pin in pairs(list) do
			pin.item, pin.edge, pin.art = nil, nil, nil
			pin:Hide()
			free[#free + 1] = pin
		end
	end
	held = nowHeld
	last.continent, last.rotates = continent, Rotates()
	Place(true)
end

-- The frame that moves the pins between sweeps: on the minimap, so it stops while the minimap is hidden.
function ns.MinimapDriver()
	return driver
end

local function Drive(on)
	local mini = Mini()
	if on and mini and not driver and type(CreateFrame) == "function" then
		driver = CreateFrame("Frame", nil, mini)
	end
	if driver then
		driver:SetScript("OnUpdate", on and function()
			root.TryQuiet(ns, "minimap", Place, false)
		end or nil)
	end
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
	Drive(true)
	Tick()
end

function ns.StopMinimap()
	if ns.ticker and type(ns.ticker.Cancel) == "function" then
		ns.ticker:Cancel()
	end
	ns.ticker = nil
	items = nil
	Drive(false)
	ReleaseAll()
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
