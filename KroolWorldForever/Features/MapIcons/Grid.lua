-- Map Icons' grid: every kind (Kinds.lua) on a row, with its switches for zone maps, continent maps
-- and the minimap, and its size and opacity (docs/features/mapicons.md, "The full plan"). Each cell is
-- an option of Map Icons or of the part that draws the kind, set through root.SetOption, so Setups
-- saves it like any other. A kind without a cell (portals on continent maps) shows a dash.
--
-- Opened by /kwmap, the settings page's button, and the quick menu's last line. The quick menu is the
-- right click on the small button on the world map (its left click hides or shows every icon there).

local _, root = ...
local ns = root.Feature("mapicons")
local UI = root.UI

local W, H = 660, 560
local ROW = 26
local CHECKS = { "zone", "continent", "minimap" }
local SLIDERS = { "size", "alpha" }
-- Where each column's middle is, from the row's left edge.
-- (The scroll list shows 620 of the 660: the opacity's "100%" must end before that.)
local X = { zone = 250, continent = 322, minimap = 394, size = 462, alpha = 548 }
local HEAD = {
	zone = "Zone Maps",
	continent = "Continent\nMaps",
	minimap = "Minimap",
	size = "Size",
	alpha = "Opacity",
}
local GREY = { 0.5, 0.5, 0.5 }

local frame

local function Option(F, key)
	for _, o in ipairs(F and F.options or {}) do
		if o.key == key then
			return o
		end
	end
	return nil
end

-- A size or opacity cell's range: min, max, step, default; nil for a kind without it.
local function Range(kind, cell)
	if kind.part then
		local o = Option(ns.Cell(kind, cell))
		if o and o.type == "range" then
			return o.min, o.max, o.step or 1, o.default
		end
		return nil
	end
	local r = cell == "size" and ns.FOLK_SIZE or ns.FOLK_ALPHA
	return r.min, r.max, r.step, r.default
end

local function Set(kind, cell, value)
	local F, key = ns.Cell(kind, cell)
	if not F then
		return
	end
	root.SetOption(F, key, value)
	if F ~= ns then
		ns.Redraw() -- (a part's option: its own pins follow; the minimap and the grid are ours)
	end
end

local WHERE = {
	zone = "on zone maps (and city maps)",
	continent = "on continent maps",
	minimap = "on the minimap, when one is near",
}

local function CellTip(kind, cell)
	if not kind then
		return nil
	end
	if not ns.Cell(kind, cell) then
		return kind.label, { "Not " .. WHERE[cell] .. "." .. (kind.tip and (" " .. kind.tip) or "") }
	end
	local lines = { "Shows " .. kind.label:lower() .. " " .. WHERE[cell] .. "." }
	if kind.tip then
		lines[#lines + 1] = kind.tip
	end
	if kind.part then
		local P = root.features[kind.part]
		if P and not P.enabled then
			lines[#lines + 1] = "|cffff8080" .. (P.title or kind.part) .. " is off: its switch is at the top of this group.|r"
		end
	elseif ns.folkMissing then
		lines[#lines + 1] = "|cffff8080Townsfolk need the QuestieDB addon.|r"
	end
	if ns.QuestieDraws(kind, cell) then
		lines[#lines + 1] = "|cffffd100Questie draws these here (its Townsfolk menu), so Map Icons leaves them to it. Show Both With Questie, in Map Icons' settings, draws both.|r"
	end
	return kind.label, lines
end

local function Pct(cell, v)
	return cell == "alpha" and (math.floor(v + 0.5) .. "%") or tostring(math.floor(v + 0.5))
end

local function NewRow(parent, kind)
	local r = CreateFrame("Frame", nil, parent)
	r:SetHeight(ROW)
	r.kind = kind
	r.icon = r:CreateTexture(nil, "ARTWORK")
	r.icon:SetSize(18, 18)
	r.icon:SetPoint("LEFT", 6, 0)
	ns.SetArt(r.icon, kind.atlas)
	r.label = UI.Text(r, "GameFontHighlight")
	r.label:SetPoint("LEFT", r.icon, "RIGHT", 6, 0)
	r.label:SetWidth(X.zone - 60)
	r.label:SetWordWrap(false)
	r.label:SetText(kind.label)
	r.cells = {}
	for _, cell in ipairs(CHECKS) do
		if ns.Cell(kind, cell) then
			local cb = UI.Check(r, 24, function(_, on)
				Set(kind, cell, on)
			end)
			cb:SetPoint("CENTER", r, "LEFT", X[cell], 0)
			UI.Tip(cb, function()
				return CellTip(kind, cell)
			end)
			r.cells[cell] = cb
		else
			local dash = CreateFrame("Frame", nil, r)
			dash:SetSize(24, 24)
			dash:SetPoint("CENTER", r, "LEFT", X[cell], 0)
			local t = UI.Text(dash, "GameFontDisable", "CENTER")
			t:SetPoint("CENTER")
			t:SetText("-")
			UI.Tip(dash, function()
				return CellTip(kind, cell)
			end)
		end
	end
	for _, cell in ipairs(SLIDERS) do
		local min, max, step = Range(kind, cell)
		if min then
			local value
			local sl = UI.Slider(r, 56, min, max, step, function(v)
				v = math.floor(v + 0.5)
				value:SetText(Pct(cell, v))
				Set(kind, cell, v)
			end)
			sl:SetPoint("RIGHT", r, "LEFT", X[cell] + 22, 0)
			sl:EnableMouseWheel(false) -- the wheel scrolls the list, never a slider under the cursor
			value = UI.Text(r, "GameFontHighlightSmall", "LEFT")
			value:SetPoint("LEFT", sl, "RIGHT", 4, 0)
			sl.value = value
			UI.Tip(sl, function()
				local v = ns.CellValue(kind, cell)
				return kind.label .. (cell == "size" and " Size" or " Opacity"), {
					(cell == "size" and "How big their icons are on the world map" or "How solid their icons are on the world map, and on the minimap")
						.. (v and (": " .. Pct(cell, v)) or "")
						.. ". Drag, or turn the mouse wheel over it.",
				}
			end)
			r.cells[cell] = sl
		end
	end
	return r
end

-- A group's header: its name; for Dungeons And Travel the parts' own switches, for Townsfolk Only For
-- My Professions (owner, 2026-12-13: "a checkbox for yours").
local function NewHeader(parent, g)
	local h = CreateFrame("Frame", nil, parent)
	h.tall = (g == 1 or g == 2) and 50 or 30
	h:SetHeight(h.tall)
	h.text = UI.Text(h, "GameFontNormal")
	h.text:SetPoint("TOPLEFT", 4, -8)
	h.text:SetText(ns.GROUPS[g])
	h.line = UI.Divider(h, W - 60)
	h.line:SetPoint("TOPLEFT", h.text, "BOTTOMLEFT", 0, -3)
	h.note = UI.Text(h, "GameFontDisableSmall")
	h.note:SetPoint("LEFT", h.text, "RIGHT", 10, 0)
	h.parts = {}
	if g == 1 then
		-- The parts in the order of their rows (Dungeon Entrances, then Boats And Zeppelins).
		local list, seen = {}, {}
		for _, kind in ipairs(ns.KINDS) do
			local P = kind.part and root.features[kind.part]
			if P and not seen[P] and root.HostOf(P) == ns then
				seen[P] = true
				list[#list + 1] = P
			end
		end
		local x = 4
		for _, P in ipairs(list) do
			local cb = UI.Check(h, 22, function(_, on)
				root.SetOption(P, "enabled", on)
				ns.Redraw()
			end)
			cb:SetPoint("TOPLEFT", x, -26)
			local label = UI.Text(h, "GameFontHighlightSmall")
			label:SetPoint("LEFT", cb, "RIGHT", 2, 0)
			label:SetText(P.title or P.key)
			UI.Tip(cb, function()
				return P.title or P.key, { P.description or "", "Off: none of its icons show, on any map." }
			end)
			h.parts[#h.parts + 1] = { cb = cb, P = P }
			x = x + 34 + (label:GetStringWidth() or 120)
		end
	elseif g == 2 then
		local cb = UI.Check(h, 22, function(_, on)
			root.SetOption(ns, "folkProfessions", on)
		end)
		cb:SetPoint("TOPLEFT", 4, -26)
		local label = UI.Text(h, "GameFontHighlightSmall")
		label:SetPoint("LEFT", cb, "RIGHT", 2, 0)
		label:SetText("Only For My Professions")
		UI.Tip(cb, function()
			for _, o in ipairs(ns.options) do
				if o.key == "folkProfessions" then
					return o.label, { o.tooltip }
				end
			end
		end)
		h.mine = cb
	end
	return h
end

local function Build()
	frame = UI.Window(root.ID.prefix .. "MapIconsFrame", "Map Icons", W, H, ns.icon)
	frame:SetFrameStrata("DIALOG") -- (over the world map it is opened from)
	local top = -58
	for cell, text in pairs(HEAD) do
		local t = UI.Text(frame, "GameFontNormalSmall", "CENTER")
		t:SetText(text) -- (placed by PlaceHeads)
		frame["head_" .. cell] = t
	end
	frame.banner = UI.Text(frame, "GameFontHighlightSmall")
	frame.banner:SetPoint("TOPLEFT", 68, -34)
	frame.banner:SetWidth(W - 90)
	frame.banner:SetWordWrap(false)
	frame.banner:SetText("Which icons show where. Click one on a map to put the map pin on it.")
	frame.content = UI.ScrollList(frame, top - 30, 28)
	frame.content:SetWidth(W - 50)
	frame.rows, frame.headers = {}, {}
	local y = 0
	for g = 1, #ns.GROUPS do
		local h = NewHeader(frame.content, g)
		h:SetPoint("TOPLEFT", 0, -y)
		h:SetPoint("RIGHT", frame.content, "RIGHT")
		y = y + h.tall
		frame.headers[g] = h
		for _, kind in ipairs(ns.KINDS) do
			if kind.group == g and (kind.part or ns.ForMyClass(kind)) and (not kind.part or root.features[kind.part]) then
				local r = NewRow(frame.content, kind)
				r:SetPoint("TOPLEFT", 0, -y)
				r:SetPoint("RIGHT", frame.content, "RIGHT")
				y = y + ROW
				frame.rows[#frame.rows + 1] = r
			end
		end
		y = y + 6
	end
	frame.content:SetHeight(y)

	frame.note = UI.Text(frame, "GameFontDisableSmall")
	frame.note:SetPoint("BOTTOMLEFT", 14, 10)
	frame.note:SetWordWrap(false)
	frame.gear = UI.IconButton(frame, 18, UI.GEAR_ICON, function()
		UI.HandOff(frame)
		root.OpenSettings(ns)
	end)
	frame.gear:SetPoint("BOTTOMRIGHT", -12, 6)
	UI.Tip(frame.gear, function()
		return "Settings", { "Map Icons' other options: the minimap's icon size, whose townsfolk show, the world map button." }
	end)
	frame.opacity, frame.opacityText = UI.OpacitySlider(frame)
	frame.opacity:SetPoint("RIGHT", frame.gear, "LEFT", -12, 0)
	frame.note:SetPoint("RIGHT", frame.opacityText, "LEFT", -10, 0)
	frame:HookScript("OnShow", function()
		root.Try(ns, "the grid", ns.RefreshGrid)
	end)
end

-- The column headers sit over each column's middle (the sliders' middle for Size and Opacity).
local function PlaceHeads()
	for cell in pairs(HEAD) do
		local t = frame["head_" .. cell]
		t:ClearAllPoints()
		local mid = X[cell] + ((cell == "size" or cell == "alpha") and 6 or 0)
		t:SetPoint("BOTTOM", frame, "TOPLEFT", 10 + mid, -84)
	end
end

function ns.RefreshGrid()
	if not frame or not frame:IsShown() then
		return
	end
	for _, h in ipairs(frame.headers) do
		for _, p in ipairs(h.parts) do
			p.cb:SetChecked(type(p.P.db) == "table" and p.P.db.enabled and true or false)
		end
		if type(h.mine) == "table" then
			h.mine:SetChecked(ns.db.folkProfessions == true)
		end
	end
	for g = 2, #frame.headers do -- (the townsfolk and the vendors: QuestieDB's)
		local folk = frame.headers[g]
		if ns.folkMissing then
			folk.note:SetText("|cffff8080needs the QuestieDB addon|r")
		elseif ns.FolkScanning() then
			folk.note:SetText("reading QuestieDB...")
		elseif ns.FolkFound() then
			folk.note:SetText("from QuestieDB")
		else
			folk.note:SetText("from QuestieDB, once one is on")
		end
	end
	for _, r in ipairs(frame.rows) do
		local kind = r.kind
		local off = kind.part and not (root.features[kind.part] and root.features[kind.part].enabled)
		if off then
			r.label:SetTextColor(GREY[1], GREY[2], GREY[3])
			r.icon:SetDesaturated(true)
		else
			r.label:SetTextColor(1, 1, 1)
			r.icon:SetDesaturated(false)
		end
		for _, cell in ipairs(CHECKS) do
			local cb = r.cells[cell]
			if cb then
				cb:SetChecked(ns.CellOn(kind, cell))
				cb:SetAlpha(ns.QuestieDraws(kind, cell) and 0.4 or 1) -- (Questie draws it there: dim)
			end
		end
		for _, cell in ipairs(SLIDERS) do
			local sl = r.cells[cell]
			if sl then
				local _, _, _, default = Range(kind, cell)
				local v = ns.CellValue(kind, cell) or default
				UI.SliderSet(sl, v)
				sl.value:SetText(Pct(cell, v))
			end
		end
	end
	frame.note:SetText(ns.HubStatus())
end

function ns.OpenGrid()
	if not frame then
		Build()
		PlaceHeads()
	end
	frame:Show()
	frame:Raise()
	ns.RefreshGrid()
end

function ns.HideGrid()
	if frame then
		frame:Hide()
	end
end

function ns.ToggleGrid()
	if frame and frame:IsShown() then
		frame:Hide()
	else
		ns.OpenGrid()
	end
end

function ns.GridFrame()
	return frame
end

-- ---------------------------------------------------------------- the quick menu

-- The world map button's right click (owner, 2026-12-13, beside Questie's: "theirs is responsive when i
-- select things the maps changes"): Blizzard's context menu (Blizzard_Menu's MenuUtil, loaded first on
-- Mainline and on Forever), at the cursor, so it covers the map's corner and not the map. A checkbox per
-- kind for zone maps; a checkbox answers MenuResponse.Refresh, so the menu stays open and the map
-- redraws under it. The grid keeps the other columns (continent maps, the minimap, size, opacity): the
-- menu's last line opens it. Without MenuUtil the right click opens the grid, as before.
local function Tooltip(desc, fn)
	if type(desc) == "table" and type(desc.SetTooltip) == "function" then
		desc:SetTooltip(function(tooltip)
			local title, lines = fn()
			if not title then
				return
			end
			tooltip:SetText(title, 1, 0.82, 0)
			for _, line in ipairs(lines or {}) do
				tooltip:AddLine(line, 1, 1, 1, true)
			end
		end)
	end
end

local function OptionTip(key)
	for _, o in ipairs(ns.options) do
		if o.key == key then
			return o.label, { o.tooltip }
		end
	end
	return nil
end

local function MenuKind(parent, kind)
	if not ns.Cell(kind, "zone") then
		return
	end
	local cb = parent:CreateCheckbox(ns.InlineArt(kind.atlas, 16) .. " " .. kind.label, function()
		return ns.CellOn(kind, "zone")
	end, function()
		Set(kind, "zone", not ns.CellOn(kind, "zone"))
	end)
	Tooltip(cb, function()
		return CellTip(kind, "zone")
	end)
end

local function MenuOption(parent, key, label)
	local cb = parent:CreateCheckbox(label, function()
		return ns.db[key] ~= false
	end, function()
		root.SetOption(ns, key, ns.db[key] == false)
	end)
	Tooltip(cb, function()
		return OptionTip(key)
	end)
end

function ns.MenuGenerator(_, menu)
	menu:CreateTitle(ns.title or "Map Icons")
	MenuOption(menu, "worldMapIcons", "Icons On The World Map")
	MenuOption(menu, "folkProfessions", "Only For My Professions")
	MenuOption(menu, "forgeTowns", "Forges Only In Towns")
	MenuOption(menu, "anvilTowns", "Anvils Only In Towns")
	menu:CreateDivider()
	if ns.folkMissing then
		menu:CreateTitle("|cffff8080Townsfolk need the QuestieDB addon|r")
	end
	for _, kind in ipairs(ns.KINDS) do
		if kind.group == 2 and ns.ForMyClass(kind) then
			MenuKind(menu, kind)
		end
	end
	menu:CreateDivider()
	local vendors = menu:CreateButton(ns.GROUPS[3])
	for _, kind in ipairs(ns.KINDS) do
		if kind.group == 3 and ns.ForMyClass(kind) then
			MenuKind(vendors, kind)
		end
	end
	local travel = menu:CreateButton(ns.GROUPS[1])
	local seen = {}
	for _, kind in ipairs(ns.KINDS) do -- (each part's own switch, then its rows; Dungeon Entrances first)
		local P = kind.group == 1 and kind.part and root.features[kind.part]
		if P and root.HostOf(P) == ns then
			if not seen[P] then
				seen[P] = true
				local cb = travel:CreateCheckbox(P.title or P.key, function()
					return type(P.db) == "table" and P.db.enabled == true
				end, function()
					root.SetOption(P, "enabled", not (type(P.db) == "table" and P.db.enabled == true))
					ns.Redraw()
				end)
				Tooltip(cb, function()
					return P.title or P.key, { P.description or "", "Off: none of its icons show, on any map." }
				end)
			end
			MenuKind(travel, kind)
		end
	end
	menu:CreateDivider()
	menu:CreateButton("More Options (" .. ns.slash[1] .. ")", function()
		ns.OpenGrid()
	end)
end

function ns.OpenMenu(owner)
	if type(MenuUtil) ~= "table" or type(MenuUtil.CreateContextMenu) ~= "function" then
		ns.ToggleGrid()
		return
	end
	MenuUtil.CreateContextMenu(owner, ns.MenuGenerator)
end

-- ---------------------------------------------------------------- the world map's button

local button

-- The button's art (ns.icon, INV_Misc_Map_01) draws its parchment toward the top left, with a dark band
-- along its right and bottom edges, so the usual crop sat it off center (owner's screenshot, 2026-12-12).
-- This crop keeps the parchment alone, centered.
ns.BUTTON_CROP = { 0.12, 0.76, 0.12, 0.76 }

-- As Questie's map button (owner, 2026-12-13): a left click hides or shows every Map Icons icon on the
-- world map (Icons On The World Map), a right click opens the quick menu.
local function ButtonTip(self)
	if not GameTooltip then
		return
	end
	GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
	GameTooltip:SetText("Map Icons", 1, 0.82, 0)
	GameTooltip:AddDoubleLine("Left Click", ns.WorldMapOn() and "Hide Map Icons" or "Show Map Icons", 0.4, 0.7, 1, 1, 1, 1)
	GameTooltip:AddDoubleLine("Right Click", "Choose Icons", 0.4, 0.7, 1, 1, 1, 1)
	GameTooltip:AddLine("Hide this button in Map Icons' settings.", 0.67, 0.67, 0.67, true)
	GameTooltip:Show()
end

local function ButtonClick(self, mouse)
	if mouse == "RightButton" then
		if GameTooltip then
			GameTooltip:Hide()
		end
		root.Try(ns, "the quick menu", ns.OpenMenu, self) -- (the menu makes its own sound)
		return
	end
	UI.Sound("click")
	root.SetOption(ns, "worldMapIcons", not ns.WorldMapOn())
	if GameTooltip and self:IsMouseOver() then
		ButtonTip(self) -- (its left click line says the other way now)
	end
end

-- Where the map's buttons stand on Forever (owner, 2026-12-14: in the map's bottom right corner it
-- sat on Blizzard's quest log toggle; "can we be near the questie spot?"). Forever moves Blizzard's
-- map pin button to the map's top left corner (Blizzard's forever code, 1.60.1 71427,
-- Blizzard_WorldMap/Camelot/Blizzard_WorldMap.lua: TOPLEFT, 3, 0), and Questie's two buttons stack
-- under it, 32 apart, through the shared Krowi_WorldMapButtons-1.4 library. This button takes the
-- next place down. The library is only read where another addon loaded it (its license reserves its
-- rights, so none of it is copied here), and its numbers win when it has them.
local STACK = { x = 3, y = 0, step = 32 }
local KROWI = "Krowi_WorldMapButtons-1.4"

local function Shown(f)
	return type(f) == "table" and type(f.IsShown) == "function" and f:IsShown() and true or false
end

-- The canvas container's top left corner, and how far down the buttons above this one reach.
local function StackSpot(map)
	local x, y, above = STACK.x, STACK.y, 0
	local lib = type(LibStub) == "table" and type(LibStub.GetLibrary) == "function" and LibStub:GetLibrary(KROWI, true)
	if type(lib) == "table" and type(lib.Buttons) == "table" and lib.AnchorPoint == "TOPLEFT" and lib.IsMainline then
		x = type(lib.XOffset) == "number" and lib.XOffset or x
		y = type(lib.YOffset) == "number" and lib.YOffset or y
		for _, b in ipairs(lib.Buttons) do -- (Blizzard's pin button first, then Questie's)
			if b ~= button and Shown(b) then
				above = above + 1
			end
		end
	elseif Shown(map.WorldMapTrackingPinButton) then
		above = 1
	end
	return x, y - above * STACK.step
end

local function PlaceButton()
	local map = WorldMapFrame
	if not button or type(map) ~= "table" then
		return
	end
	local box = type(map.GetCanvasContainer) == "function" and map:GetCanvasContainer() or nil
	if type(box) ~= "table" then
		box = map.ScrollContainer
	end
	local x, y = StackSpot(map)
	button:ClearAllPoints()
	button:SetPoint("TOPLEFT", box, "TOPLEFT", x, y)
end

local function Place()
	root.TryQuiet(ns, "the map button's place", PlaceButton)
end

-- Built as Blizzard's map pin button and Questie's beside it (Blizzard_WorldMapTemplates.xml,
-- WorldMapTrackingPinButtonTemplate: the minimap's round background, the tracking border, the zoom
-- button's highlight; the round mask is Blizzard's TempPortraitAlphaMask, as its artifact relics use).
local function NewButton(map)
	local b = CreateFrame("Button", nil, map)
	b:SetSize(32, 32)
	b:SetFrameStrata("HIGH")
	b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	local back = b:CreateTexture(nil, "BACKGROUND")
	back:SetTexture("Interface\\Minimap\\UI-Minimap-Background")
	back:SetSize(25, 25)
	back:SetPoint("TOPLEFT", 2, -4)
	local icon = b:CreateTexture(nil, "ARTWORK")
	icon:SetTexture(ns.icon)
	local crop = ns.BUTTON_CROP
	icon:SetTexCoord(crop[1], crop[2], crop[3], crop[4])
	icon:SetSize(22, 22)
	icon:SetPoint("TOPLEFT", 6, -5)
	icon:SetMask("Interface\\CharacterFrame\\TempPortraitAlphaMask")
	b.kwfIcon = icon
	local border = b:CreateTexture(nil, "OVERLAY")
	border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
	border:SetSize(54, 54)
	border:SetPoint("TOPLEFT")
	b:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight", "ADD")
	b:SetScript("OnMouseDown", function()
		icon:SetPoint("TOPLEFT", 7, -6) -- (sinks, as Blizzard's does)
	end)
	b:SetScript("OnMouseUp", function()
		icon:SetPoint("TOPLEFT", 6, -5)
	end)
	b:SetScript("OnClick", UI.Safe(ButtonClick, ns))
	b:SetScript("OnEnter", ButtonTip)
	b:SetScript("OnLeave", function()
		if GameTooltip then
			GameTooltip:Hide()
		end
	end)
	-- Questie's buttons can show or hide after this one is placed: it looks again each time the map
	-- opens or changes, as the library does (hooks cannot be removed; this only moves the button).
	if type(hooksecurefunc) == "function" then
		hooksecurefunc(map, "OnMapChanged", Place)
	end
	map:HookScript("OnShow", Place)
	return b
end

function ns.RefreshMapButton()
	local map = WorldMapFrame
	local want = ns.enabled and ns.db.mapButton ~= false
	if not button then
		if not want or type(map) ~= "table" or type(map.ScrollContainer) ~= "table" then
			return
		end
		button = NewButton(map)
	end
	Place()
	button.kwfIcon:SetDesaturated(not ns.WorldMapOn()) -- (grey while the icons are hidden)
	button:SetShown(want and true or false)
end

function ns.MapButton()
	return button
end

-- The world map loads with the game, but not before every addon: when it is late, the townsfolk's
-- hooks and this button wait for it (events reach a feature only while it is on).
ns:RegisterEvent("ADDON_LOADED", function()
	if ns.HookFolkMap then
		ns.HookFolkMap()
	end
	ns.RefreshMapButton()
end)
