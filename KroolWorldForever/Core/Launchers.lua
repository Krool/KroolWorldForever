-- Launchers: ways in from outside the addon's windows. The hub has one (General > Minimap Button,
-- 0.50.0), and so does a feature that declares ns.launcher = { option = <its toggle's key>, pos =
-- <degrees> } (Loot Browser, 0.55.0: owner, "a minimap radial button for the loot window").
--
-- Each launcher is a LibDataBroker data object whenever another addon has loaded LibDataBroker-1.1:
-- Titan Panel, ElvUI's data texts, Bazooka and the like list it, which is the way in for a UI without
-- a minimap. ns.launcher.open, when given, is what a click runs (Loot Browser's opens or closes its
-- window); else ns.OnOpen. A right-click opens the feature's settings. While its switch is on it also
-- has a minimap button:
--   * LibDBIcon-1.0's, when another addon loaded it (Questie, BugSack and many more carry it).
--     Minimap addons and button bars (SexyMap, ElvUI, Minimap Button Bag ...) gather, hide and lock
--     LibDBIcon's buttons, so this one is theirs to manage like every other.
--   * Otherwise the addon's own, built as LibDBIcon builds one on Forever (its Classic layout: Forever
--     is not WOW_PROJECT_MAINLINE; the three textures are the file ids LibDBIcon 56 sets there, seen on
--     Questie's button). It sits on the minimap's rim: on the circle, or on the sides where a minimap
--     addon squared it (root.MinimapShape, the GetMinimapShape convention). It drags around the edge
--     and is placed again when the minimap changes size. Its place is LibDBIcon's minimapPos, so it
--     stays put if LibDBIcon comes or goes.
-- Neither library ships here: LibStub finds them at login. With no Minimap frame there is no button;
-- the broker launcher, the addon compartment, the hub and the slash commands still open everything.
-- A standalone has one launcher: its feature's when it declares one (its General settings then leave
-- out Minimap Button), else the hub's, which opens its feature.

local _, root = ...

local RADIUS = 5 -- how far past the minimap's edge a button's center sits (LibDBIcon's radius)
local DEFAULT_POS = 225 -- degrees, counterclockwise from east (LibDBIcon's default)

-- -------------------------------------------------------------------- the minimap's shape

-- The minimap's shape, by quarter (Map Icons' since 0.50.0). Blizzard's is round; a minimap addon that
-- squares it (ElvUI, SexyMap and others) defines the global GetMinimapShape, by the convention
-- HereBeDragons-Pins and LibDBIcon read. Each shape lists its quarters as { upper left, lower left,
-- upper right, lower right }: true where that quarter is round.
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

local function Secret(v)
	return issecretvalue ~= nil and issecretvalue(v) == true
end

-- The quarters of the minimap's shape now (SHAPES); round when no addon says otherwise.
function root.MinimapShape()
	local fn = _G.GetMinimapShape
	if type(fn) == "function" then
		local ok, shape = pcall(fn)
		if ok and not Secret(shape) and type(shape) == "string" and SHAPES[shape] then
			return SHAPES[shape]
		end
	end
	return SHAPES.ROUND
end

-- Whether the quarter a direction falls in is round (right and up positive). shape: MinimapShape's.
function root.MinimapRoundAt(dx, dy, shape)
	shape = shape or root.MinimapShape()
	return shape[(dx < 0 and 1 or 3) + (dy > 0 and 0 or 1)] ~= false
end

-- Where a button at `deg` degrees sits from the minimap's center, for half sizes w and h (the rim
-- included): on the circle in a round quarter, on the square's side in a square one.
function root.MinimapButtonOffset(deg, w, h, shape)
	local a = math.rad(tonumber(deg) or DEFAULT_POS)
	local x, y = math.cos(a), math.sin(a)
	if not root.MinimapRoundAt(x, y, shape) then
		local most = math.max(math.abs(x), math.abs(y))
		x, y = x / most, y / most
	end
	return x * w, y * h
end

local function Atan2(y, x)
	if math.atan2 then
		return math.atan2(y, x)
	end
	return math.atan(y, x) -- Lua 5.3 (the test runner)
end

-- -------------------------------------------------------------------- the launchers

local function Lib(name)
	local LS = _G.LibStub
	if LS == nil then
		return nil
	end
	local ok, lib = pcall(LS, name, true)
	return ok and type(lib) == "table" and lib or nil
end

-- The hub's icon: the bundle's bag, or a standalone's own feature icon.
local function HubIcon()
	if root.ID.standalone then
		for _, key in ipairs(root.CardOrder()) do
			local F = root.features[key]
			if F.icon then
				return F.icon
			end
		end
	end
	return root.UI.ADDON_ICON
end

local function HubSpec()
	return {
		key = "hub",
		name = root.ID.addon, -- each copy its own: the bundle and every standalone differ
		frame = root.ID.prefix .. "MinimapButton",
		label = root.ID.title,
		icon = HubIcon(),
		tip = "Click to open. Right-click for the settings.",
		db = function()
			local g = root.general
			if type(g) ~= "table" then
				return nil
			end
			if type(g.minimapIcon) ~= "table" then
				g.minimapIcon = {} -- LibDBIcon keeps the button's place here (minimapPos)
			end
			return g.minimapIcon
		end,
		on = function()
			return root.General("minimap") == true
		end,
		click = function(button)
			if button == "RightButton" then
				root.OpenSettings()
			else
				root.OpenHub()
			end
		end,
	}
end

-- A feature's own launcher. alone: the standalone's only one, named for the addon.
local function FeatureSpec(F, alone)
	local L = F.launcher
	local option = L.option or "minimap"
	return {
		key = F.key,
		feature = F,
		name = alone and root.ID.addon or (root.ID.addon .. "_" .. F.key),
		frame = root.ID.prefix .. "MinimapButton" .. (alone and "" or F.key),
		label = alone and root.ID.title or (F.title or F.key),
		icon = F.icon,
		tip = "Click to open. Right-click for its settings.",
		db = function()
			if type(F.db) ~= "table" then
				return nil
			end
			if type(F.db.minimapIcon) ~= "table" then
				F.db.minimapIcon = { minimapPos = L.pos } -- its own place, clear of the hub's
			end
			return F.db.minimapIcon
		end,
		on = function()
			return F.enabled == true and type(F.db) == "table" and F.db[option] == true
		end,
		click = function(button)
			local open = L.open or F.OnOpen -- L.open: the feature's own (a toggle), else its window's opener
			if button ~= "RightButton" and F.enabled and open then
				open()
			else
				root.OpenSettings(F)
			end
		end,
	}
end

local specs -- built once, at the first use after the features loaded

-- The feature of a standalone that has its own launcher, or nil.
function root.OwnLauncher()
	if not root.ID.standalone then
		return nil
	end
	for _, key in ipairs(root.CardOrder()) do
		local F = root.features[key]
		if type(F.launcher) == "table" and not F.embedded then
			return F
		end
	end
	return nil
end

local function Specs()
	if specs then
		return specs
	end
	specs = {}
	local alone = root.OwnLauncher()
	if alone then
		specs[1] = FeatureSpec(alone, true)
		return specs
	end
	specs[1] = HubSpec()
	for _, key in ipairs(root.CardOrder()) do
		local F = root.features[key]
		if type(F.launcher) == "table" and not F.embedded and not root.HostOf(F) then
			specs[#specs + 1] = FeatureSpec(F, false)
		end
	end
	return specs
end

local function Click(spec, button)
	root.Answer(spec.feature, "launcher", spec.click, button)
end

local function TooltipShow(spec, tip)
	if type(tip) ~= "table" or type(tip.AddLine) ~= "function" then
		return
	end
	tip:AddLine(spec.label)
	tip:AddLine(spec.tip, 1, 1, 1)
end

-- The launcher's LibDataBroker data object (when the library is loaded), made once.
local function Broker(spec)
	if spec.broker then
		return spec.broker
	end
	local ldb = Lib("LibDataBroker-1.1")
	if not ldb or type(ldb.NewDataObject) ~= "function" then
		return nil
	end
	spec.broker = ldb:GetDataObjectByName(spec.name)
		or ldb:NewDataObject(spec.name, {
			type = "launcher",
			label = spec.label,
			icon = spec.icon,
			OnClick = function(_, button)
				Click(spec, button)
			end,
			OnTooltipShow = function(tip)
				TooltipShow(spec, tip)
			end,
		})
	return spec.broker
end

-- -------------------------------------------------------------------- the addon's own button

local own = {} -- spec.name -> its button, when LibDBIcon is not there to make it
local sized -- the minimap's OnSizeChanged hook is set

local function MinimapFrame()
	local m = _G.Minimap
	return type(m) == "table" and m or nil
end

local function Number(v)
	return not Secret(v) and type(v) == "number" and v or nil
end

-- Puts the button at its saved angle on the minimap's rim.
local function Place(b)
	local m = MinimapFrame()
	if not m then
		return
	end
	local db = b.spec.db()
	local w = (Number(m:GetWidth()) or 140) / 2 + RADIUS
	local h = (Number(m:GetHeight()) or 140) / 2 + RADIUS
	local x, y = root.MinimapButtonOffset(db and tonumber(db.minimapPos) or DEFAULT_POS, w, h)
	b:ClearAllPoints()
	b:SetPoint("CENTER", m, "CENTER", x, y)
end

-- While dragged: the angle from the minimap's center to the cursor becomes the button's place.
-- (A drag's OnUpdate, set on drag start and cleared on drag stop; not an animation.)
local function Follow(b)
	local m = MinimapFrame()
	if not m or type(GetCursorPosition) ~= "function" then
		return
	end
	local mx, my = m:GetCenter()
	local scale = Number(m:GetEffectiveScale())
	local cx, cy = GetCursorPosition()
	mx, my, cx, cy = Number(mx), Number(my), Number(cx), Number(cy)
	if not (mx and my and cx and cy and scale and scale > 0) then
		return
	end
	local deg = math.deg(Atan2(cy / scale - my, cx / scale - mx)) % 360
	local db = b.spec.db()
	if db then
		db.minimapPos = math.floor(deg * 10 + 0.5) / 10
	end
	Place(b)
end

local function PlaceAll()
	for _, b in pairs(own) do
		if b:IsShown() then
			Place(b)
		end
	end
end

local function MakeButton(spec)
	local m = MinimapFrame()
	if not m or type(CreateFrame) ~= "function" then
		return nil
	end
	local b = CreateFrame("Button", spec.frame, m)
	b.spec = spec
	b:SetSize(31, 31)
	b:SetFrameStrata("MEDIUM")
	b:SetFrameLevel(8)
	b:RegisterForClicks("AnyUp")
	b:RegisterForDrag("LeftButton")
	b:SetHighlightTexture(136477) -- Interface\Minimap\UI-Minimap-ZoomButton-Highlight
	local border = b:CreateTexture(nil, "OVERLAY")
	border:SetSize(53, 53)
	border:SetPoint("TOPLEFT")
	border:SetTexture(136430) -- Interface\Minimap\MiniMap-TrackingBorder
	local back = b:CreateTexture(nil, "BACKGROUND")
	back:SetSize(20, 20)
	back:SetPoint("TOPLEFT", 7, -5)
	back:SetTexture(136467) -- Interface\Minimap\UI-Minimap-Background
	local icon = b:CreateTexture(nil, "ARTWORK")
	icon:SetSize(17, 17)
	icon:SetPoint("TOPLEFT", 7, -6)
	root.UI.SetIcon(icon, spec.icon)
	icon:SetTexCoord(0.05, 0.95, 0.05, 0.95)
	b.icon = icon
	b:SetScript("OnClick", function(_, button)
		Click(spec, button)
	end)
	b:SetScript("OnEnter", function(self)
		if self.dragging or not GameTooltip then
			return
		end
		GameTooltip:SetOwner(self, "ANCHOR_LEFT")
		TooltipShow(spec, GameTooltip)
		GameTooltip:AddLine("Drag it to move it around the minimap.", 0.7, 0.7, 0.7)
		GameTooltip:Show()
	end)
	b:SetScript("OnLeave", function()
		if GameTooltip then
			GameTooltip:Hide()
		end
	end)
	b:SetScript("OnDragStart", function(self)
		self.dragging = true
		if GameTooltip then
			GameTooltip:Hide()
		end
		self:LockHighlight()
		self:SetScript("OnUpdate", function(me)
			root.TryQuiet(spec.feature, "minimap button", Follow, me)
		end)
	end)
	local function StopDrag(self)
		self:SetScript("OnUpdate", nil)
		self.dragging = nil
		self:UnlockHighlight()
	end
	b:SetScript("OnDragStop", StopDrag)
	b:SetScript("OnHide", StopDrag) -- hidden mid-drag (its switch, or the minimap hidden): it must not follow the cursor once shown
	b:SetScript("OnShow", function(self)
		root.TryQuiet(spec.feature, "minimap button", Place, self)
	end)
	if not sized and type(m.HookScript) == "function" then
		sized = pcall(m.HookScript, m, "OnSizeChanged", function()
			root.TryQuiet(nil, "minimap button", PlaceAll)
		end)
	end
	return b
end

-- -------------------------------------------------------------------- showing and hiding

local said -- "no minimap" said this session

local function Update(spec, icon, answering)
	local db = spec.db()
	if not db then
		return
	end
	local on = spec.on() and true or false
	db.hide = not on
	local obj = Broker(spec)
	if icon and obj then
		if not (icon.IsRegistered and icon:IsRegistered(spec.name)) then
			if not on then
				return -- never shown, nothing to hide
			end
			icon:Register(spec.name, obj, db)
		end
		if on then
			icon:Show(spec.name)
		else
			icon:Hide(spec.name)
		end
		return
	end
	local b = own[spec.name]
	if not b and on then
		b = MakeButton(spec)
		own[spec.name] = b
		if not b and answering and not said then
			said = true
			root.Print("there is no minimap to put the button on. " .. root.cmd .. " and the addon compartment still open everything.")
		end
	end
	if b then
		if on then
			b:Show()
			Place(b)
		else
			b:Hide()
		end
	end
end

-- Shows or hides every launcher's minimap button to match its switch. answering: the player just
-- changed a switch (say so if there is no minimap).
function root.UpdateLaunchers(answering)
	if not root.launchersStarted then
		return
	end
	local icon = Lib("LibDBIcon-1.0")
	for _, spec in ipairs(Specs()) do
		root.Try(spec.feature, "minimap button", Update, spec, icon, answering)
	end
end

-- At login, after the features: the broker launchers and, where wanted, the buttons.
function root.StartLaunchers()
	root.launchersStarted = true
	for _, spec in ipairs(Specs()) do
		Broker(spec)
	end
	root.UpdateLaunchers(false)
end

-- The addon's own button for a launcher ("hub" or a feature key), for the tests.
function root._LauncherButton(key)
	for _, spec in ipairs(Specs()) do
		if spec.key == key then
			return own[spec.name], spec
		end
	end
	return nil
end
