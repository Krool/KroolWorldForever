-- Supplies Check window (/kwsupplies, /kw supplies, the hub): everything it checks on this character, how many
-- your bags hold and how many you want. Untick a line to stop checking it on this character (a line not
-- set here follows its setting); - and + set how many you want (Shift: 5 at a time; repairs: Repair
-- Below); Shift-click links the item; drop an item on the box below to watch it too. Advice only.
-- Built on first open, never at file scope.

local _, root = ...
local ns = root.Feature("supplies")
local UI = root.UI

local W, H, ROW_H = 460, 430, 28
local GREY, RED, GREEN = "|cff9d9d9d", "|cffff5555", "|cff33ff99"
local frame -- built on first open

local function Secret(v)
	return issecretvalue ~= nil and issecretvalue(v) == true
end

-- Watches the item on the cursor, then puts it back where it came from. Returns its id or nil.
function ns.DropCursor()
	if type(GetCursorInfo) ~= "function" then
		return nil
	end
	local ok, kind, id = pcall(GetCursorInfo)
	if not ok or Secret(kind) or kind ~= "item" or Secret(id) then
		return nil
	end
	id = tonumber(id)
	if type(ClearCursor) == "function" then
		pcall(ClearCursor) -- the item goes back to its slot
	end
	if not ns.AddItem(id, ns.Mine().custom[id]) then
		return nil
	end
	ns.RefreshWindow()
	if frame then
		UI.Toast(frame, "Watching " .. ns.ItemName(id))
	end
	return id
end

local function Step(row, dir)
	if row.line and row.line.kind == "repair" then
		ns.StepRepairAt(dir) -- a setting: OnOptionChanged redraws the list
		return
	end
	local step = (type(IsShiftKeyDown) == "function" and IsShiftKeyDown()) and 5 or 1
	step = step * (row.line and row.line.step or 1) -- ammo: a stack at a time
	ns.SetNeed(row.key, ns.Need(row.key) + dir * step)
	ns.RefreshWindow()
end

local WHAT = {
	poisons = "Any of your poisons you can use at your level counts.",
	bandage = "Any bandage your First Aid can use counts (not the battleground ones).",
	repair = "The gear you wear, by its most worn piece.",
	ammo = "Arrows or bullets for the bow, crossbow or gun you wear, usable at your level. It wants enough to fill the quivers and ammo pouches you wear (200 a slot), else one stack, and warns once a whole stack is missing (half of it when it wants one stack).",
	water = "Any drink you can use at your level counts.",
	buff = "Any food with a Well Fed buff you can eat at your level counts.",
	food = "Any food you can eat at your level counts.",
}

-- Worn slots by number, for a piece whose link the client has not loaded yet.
local SLOT = {
	[1] = "Head", [3] = "Shoulder", [5] = "Chest", [6] = "Waist", [7] = "Legs", [8] = "Feet", [9] = "Wrist",
	[10] = "Hands", [16] = "Main Hand", [17] = "Off Hand", [18] = "Ranged",
}

local function Link(fn, ...)
	if type(fn) ~= "function" then
		return nil
	end
	local ok, a, b = pcall(fn, ...)
	local link = fn == GetInventoryItemLink and a or b -- C_Item.GetItemInfo: name, link
	if ok and not Secret(link) and type(link) == "string" then
		return link
	end
	return nil
end

-- What Shift-click links for a row: the best item in the bags (or the reagent or added item), or for
-- repairs the most worn piece. nil when there is none or the client has not loaded it yet.
local function LinkOf(line)
	if line.kind == "repair" then
		local worst = line.pieces and line.pieces[1]
		return worst and Link(GetInventoryItemLink, "player", worst.slot)
	end
	return line.item and C_Item and Link(C_Item.GetItemInfo, line.item)
end

local function OptionLabel(key)
	for _, o in ipairs(ns.options) do
		if o.key == key then
			return o.label
		end
	end
	return key
end

-- What a row's tooltip says under its title (or the item's own tooltip, for a reagent or an added item).
local function RowLines(row)
	local line = row.line
	if line.kind == "repair" then
		GameTooltip:AddLine(("Warns when a piece you wear is below %d%%. - and + change it (Repair Below, for every character). A vendor that repairs says so."):format(line.need), 1, 1, 1, true)
		for i, p in ipairs(line.pieces or {}) do
			if i > 6 then
				GameTooltip:AddLine(("  and %d more"):format(#line.pieces - 6), 0.6, 0.6, 0.6)
				break
			end
			local low = p.pct < line.need
			local name = Link(GetInventoryItemLink, "player", p.slot) or SLOT[p.slot] or ("Slot " .. p.slot)
			GameTooltip:AddDoubleLine("  " .. name, p.pct .. "%", 1, 1, 1, low and 1 or 0.6, low and 0.33 or 1, low and 0.33 or 0.6)
		end
		if ns.db.spirit ~= false then
			GameTooltip:AddLine("Spirit Healer: " .. ns.SpiritText(), 0.6, 0.8, 1, true)
		end
	else
		if line.spells and line.kind ~= "petfood" then
			GameTooltip:AddLine("Used by: " .. table.concat(line.spells, ", "), 0.6, 0.8, 1, true)
		end
		if line.free then
			GameTooltip:AddLine("Not needed: with your Legacy talent Reagent Economy, your abilities do not take reagents that vendors sell.", 0.3, 1, 0.3, true)
		else
			GameTooltip:AddLine(("Wanted: %d. In your bags: %d."):format(line.need, line.have), 1, 1, 1, true)
		end
		local list = ns.InBags(line)
		if not (#list == 1 and list[1].id == line.item and (line.kind == "reagent" or line.kind == "custom")) then
			for i, e in ipairs(list) do
				if i > 6 then
					GameTooltip:AddLine(("  and %d more"):format(#list - 6), 0.6, 0.6, 0.6)
					break
				end
				GameTooltip:AddDoubleLine("  " .. UI.ItemIcon(e.id, 0) .. ns.ItemName(e.id), tostring(e.n), 0.85, 0.85, 0.85, 0.85, 0.85, 0.85)
			end
		end
		if line.kind == "ammo" then
			GameTooltip:AddLine(line.room and line.room > 0 and ("The quivers and pouches you wear hold %d."):format(line.room) or "No quiver or ammo pouch for it: one stack.", 0.7, 0.7, 0.7, true)
		end
		if line.kind == "petfood" and (line.refused or 0) > 0 then
			local low = ns.InBags({ items = line.tooLow, upto = line.upto })
			local names = {}
			for i = 1, math.min(#low, 3) do
				names[#names + 1] = ns.ItemName(low[i].id)
			end
			GameTooltip:AddLine(("Too low for %s now, not counted: %d (%s%s)."):format(line.pet and line.pet.name or "your pet", line.refused, table.concat(names, ", "), #low > 3 and ", ..." or ""), 1, 0.6, 0.3, true)
		end
	end
	if LinkOf(line) then
		GameTooltip:AddLine(line.kind == "repair" and "Shift-click to link the most worn piece" or "Shift-click to link", 0.7, 0.7, 0.7)
	end
end

-- The pet food line's help: its diet and the level rule.
local function PetText(line)
	local p = line.pet or {}
	local who = p.name or "Your pet"
	local diet = (p.names and p.names ~= "") and (" eats " .. p.names .. ".") or " eats any kind of pet food."
	return who .. diet .. (" At level %d it refuses food %d or more levels below it, so that food does not count. Food above your level does not count either."):format(p.level or 0, ns.PET_FOOD_BELOW + 1)
end

-- The game redraws an item tooltip by itself (the item arriving from the server, a modifier key), which
-- drops lines added after SetItemByID: once the item post-call is in, the lines go in there, on every
-- draw, for this window's rows only. Hooks cannot be removed: it checks ns.enabled.
local hooked
local function OnItemTooltip(tip, data)
	if tip ~= GameTooltip or not ns.enabled or type(data) ~= "table" then
		return
	end
	local id = data.id
	if Secret(id) or type(id) ~= "number" then
		return
	end
	local ok, owner = pcall(tip.GetOwner, tip)
	if ok and type(owner) == "table" and owner.suppliesRow and owner.line and owner.line.item == id then
		root.TryQuiet(ns, "tooltip", RowLines, owner)
	end
end

local function Hook()
	if not hooked and TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall and Enum and Enum.TooltipDataType then
		hooked = pcall(TooltipDataProcessor.AddTooltipPostCall, Enum.TooltipDataType.Item, OnItemTooltip) or nil
	end
end

local function RowTip(row)
	local line = row.line
	if not line or not GameTooltip then
		return
	end
	GameTooltip:SetOwner(row, "ANCHOR_RIGHT")
	local item = (line.kind == "reagent" or line.kind == "custom") and line.item
	if item then
		pcall(GameTooltip.SetItemByID, GameTooltip, item)
		local ok, n = pcall(GameTooltip.NumLines, GameTooltip)
		if ok and n == 0 then
			item = nil -- the client has nothing for it (an id that is no item): the plain tooltip
		elseif not hooked then
			RowLines(row)
		end
	end
	if not item then
		GameTooltip:SetText(line.label, 1, 0.82, 0)
		GameTooltip:AddLine(line.kind == "petfood" and PetText(line) or WHAT[line.kind] or "", 1, 1, 1, true)
		RowLines(row)
	end
	GameTooltip:Show()
end

-- Shift-click: link it in chat, as in the other windows.
local function RowClick(row)
	if not (row.line and type(IsShiftKeyDown) == "function" and IsShiftKeyDown()) then
		return
	end
	local link = LinkOf(row.line)
	if link and type(HandleModifiedItemClick) == "function" then
		pcall(HandleModifiedItemClick, link)
	elseif row.line.item and row.line.kind ~= "repair" then
		if C_Item and C_Item.RequestLoadItemDataByID then
			pcall(C_Item.RequestLoadItemDataByID, row.line.item)
		end
		UI.Toast(frame, "Loading the item: click again", "warn")
	end
end
local function Row(content, i)
	local row = frame.rows[i]
	if row then
		return row
	end
	row = CreateFrame("Button", nil, content)
	row:SetSize(W - 50, ROW_H - 2)
	row.suppliesRow = true -- the item tooltip's post-call knows its own rows by this
	row:SetScript("OnClick", UI.Safe(RowClick, ns))
	UI.Hover(row)
	row.stripe = row:CreateTexture(nil, "BACKGROUND")
	row.stripe:SetAllPoints()
	row.stripe:SetColorTexture(1, 1, 1, 0.03)
	row.stripe:SetShown(i % 2 == 0)
	row.check = UI.Check(row, 22, function(_, on)
		ns.SetWatched(row.key, on)
		ns.RefreshWindow()
	end)
	row.check:SetPoint("LEFT", 2, 0)
	UI.Tip(row.check, function()
		local option = row.line and ns.OptionOf(row.line.key)
		local tip = { "Untick it to stop checking it on this character. Tick it to check it here even when its setting is off." }
		if option then
			tip[2] = ("A character you have not ticked or unticked here follows the %s setting."):format(OptionLabel(option))
		end
		return "Check This", tip
	end)
	row.icon = row:CreateTexture(nil, "ARTWORK")
	row.icon:SetSize(20, 20)
	row.icon:SetPoint("LEFT", row.check, "RIGHT", 4, 0)
	row.remove = CreateFrame("Button", nil, row)
	row.remove:SetSize(14, 14)
	row.remove:SetPoint("RIGHT", -6, 0)
	row.remove.tex = row.remove:CreateTexture(nil, "ARTWORK")
	row.remove.tex:SetAllPoints()
	row.remove.tex:SetAtlas(UI.ATLAS.fail)
	-- Hover glow and press, like the kit's UI.IconButton (which takes a file, not an atlas; 0.58.1).
	local glow = row.remove:CreateTexture(nil, "HIGHLIGHT")
	glow:SetAllPoints()
	glow:SetAtlas(UI.ATLAS.fail)
	glow:SetBlendMode("ADD")
	glow:SetAlpha(0.5)
	UI.Press(row.remove, row.remove.tex)
	row.remove:SetScript(
		"OnClick",
		UI.Safe(function()
			UI.Sound("click")
			local id = row.line and row.line.item
			if ns.RemoveItem(id) then
				ns.RefreshWindow()
				UI.Toast(frame, "Stopped watching " .. ns.ItemName(id))
			end
		end, ns)
	)
	UI.Tip(row.remove, function()
		return "Stop Watching", { "Takes this item off your list." }
	end)
	row.plus = UI.Button(row, "+", 24, function()
		Step(row, 1)
	end)
	row.plus:SetPoint("RIGHT", row.remove, "LEFT", -6, 0)
	row.minus = UI.Button(row, "-", 24, function()
		Step(row, -1)
	end)
	row.minus:SetPoint("RIGHT", row.plus, "LEFT", -2, 0)
	for _, b in ipairs({ row.plus, row.minus }) do
		UI.Tip(b, function()
			if row.line and row.line.kind == "ammo" then
				return "How Many You Want", { "A stack (200) at a time; Shift-click: 5 stacks. Warns once a whole stack is missing (half of it when it wants one stack)." }
			end
			if row.line and row.line.kind == "repair" then
				return "Repair Below", { "Warns when a piece you wear is worn below it: 25%, 50% or 75%.", "A setting: it is the same on every character." }
			end
			return "How Many You Want", { "Warns when your bags hold fewer. Shift-click: 5 at a time." }
		end)
	end
	row.count = UI.Text(row, "GameFontHighlight", "RIGHT")
	row.count:SetPoint("RIGHT", row.minus, "LEFT", -8, 0)
	row.count:SetWidth(84) -- "1200 / 8000", "100% / 50%"
	row.name = UI.Text(row, "GameFontHighlight")
	row.name:SetPoint("LEFT", row.icon, "RIGHT", 6, 0)
	row.name:SetPoint("RIGHT", row.count, "LEFT", -6, 0)
	row.name:SetWordWrap(false)
	row:SetScript("OnEnter", function(self)
		root.TryQuiet(ns, "row tooltip", RowTip, self)
	end)
	row:SetScript("OnLeave", function()
		if GameTooltip then
			GameTooltip:Hide()
		end
	end)
	frame.rows[i] = row
	return row
end

local function Fill(row, line)
	row.line, row.key = line, line.key
	row.check:SetChecked(not line.off)
	UI.SetIcon(row.icon, line.icon or ns.ICON)
	row.icon:SetDesaturated(line.off)
	local spells = line.spells and ("  " .. GREY .. table.concat(line.spells, ", ") .. "|r") or ""
	row.name:SetText((line.off and GREY or "") .. line.label .. (line.off and "|r" or "") .. spells)
	local short = ns.IsShort(line)
	local color = line.off and GREY or (short and RED or GREEN)
	row.count:SetText(color .. ns.CountText(line, " / ") .. "|r")
	UI.Enable(row.minus, not line.off and not line.free and line.need > (line.min or 1))
	UI.Enable(row.plus, not line.off and not line.free and line.need < (line.max or ns.MAX_NEED))
	row.remove:SetShown(line.kind == "custom")
end

local function Build()
	Hook()
	frame = UI.Window(root.ID.prefix .. "SuppliesFrame", ns.title, W, H, ns.icon)
	frame.banner = UI.Text(frame, "GameFontHighlight")
	frame.banner:SetPoint("TOPLEFT", 68, -35)
	frame.banner:SetWidth(W - 84)
	frame.banner:SetWordWrap(false)
	frame.content = UI.ScrollList(frame, -60, 62)
	frame.content:SetWidth(W - 50)
	frame.rows = {}
	frame.empty = UI.Empty(frame.content, UI.ATLAS.ok, W - 80)

	-- Drop an item here (or click with one on the cursor) to watch it.
	local drop = CreateFrame("Button", nil, frame)
	drop:SetSize(W - 24, 26)
	drop:SetPoint("BOTTOM", 0, 32)
	drop.bg = drop:CreateTexture(nil, "BACKGROUND")
	drop.bg:SetAllPoints()
	drop.bg:SetColorTexture(1, 1, 1, 0.05)
	UI.Hover(drop)
	drop.text = UI.Text(drop, "GameFontHighlightSmall", "CENTER")
	drop.text:SetPoint("CENTER")
	drop.text:SetText("Drop an item here to watch it too")
	drop:RegisterForClicks("LeftButtonUp")
	drop:SetScript("OnReceiveDrag", UI.Safe(ns.DropCursor, ns))
	drop:SetScript("OnClick", UI.Safe(ns.DropCursor, ns))
	UI.Tip(drop, function()
		return "Watch An Item", {
			"Drag an item from your bags onto this box. It goes back to its slot, and the list warns when you have fewer than you want (1 at first).",
			"Or type " .. ns.slash[1] .. " add, then shift-click the item.",
		}
	end)
	frame.drop = drop

	frame.note = UI.Text(frame, "GameFontDisableSmall")
	frame.note:SetPoint("BOTTOMLEFT", 14, 10)
	frame.note:SetText("Bags only, not the bank.")
	frame.gear = UI.IconButton(frame, 18, UI.GEAR_ICON, function()
		UI.HandOff(frame)
		root.OpenSettings(ns)
	end)
	frame.gear:SetPoint("BOTTOMRIGHT", -12, 6)
	UI.Tip(frame.gear, function()
		return "Settings", { "When it warns, what it checks, and its sound." }
	end)
	frame.opacity, frame.opacityText = UI.OpacitySlider(frame)
	frame.opacity:SetPoint("RIGHT", frame.gear, "LEFT", -12, 0)
end

-- When it warns, as the settings have it, short enough for the banner's one line: the first that is on.
function ns.WhenText()
	local db = ns.db
	if db.leaving then
		return "Warns as you leave town."
	elseif db.flying then
		return "Warns at flight masters."
	elseif db.vendors then
		return "Says so at vendors."
	end
	return "Its warnings are off in the settings."
end

-- Rebuilds the list. Skipped while the window is closed unless forced.
function ns.RefreshWindow(force)
	if not frame or not (force or frame:IsShown()) then
		return
	end
	for _, r in ipairs(frame.rows) do
		r:Hide()
	end
	local lines = ns.Lines(true)
	local short = 0
	for i, line in ipairs(lines) do
		local row = Row(frame.content, i)
		Fill(row, line)
		row:ClearAllPoints()
		row:SetPoint("TOPLEFT", 0, -4 - (i - 1) * ROW_H)
		row:Show()
		if not line.off and ns.IsShort(line) then
			short = short + 1
		end
	end
	frame.content:SetHeight(#lines * ROW_H + 8)
	local none = #lines == 0
	frame.empty:SetShown(none)
	frame.empty.art:SetShown(none)
	frame.empty:SetText("Nothing to check on this character yet. Drop an item below to watch it.")
	local when = ns.WhenText()
	if short > 0 then
		frame.banner:SetText(RED .. "Short on " .. short .. (short == 1 and " thing" or " things") .. ".|r " .. GREY .. when .. "|r")
	elseif none then
		frame.banner:SetText(GREY .. when .. "|r")
	else
		frame.banner:SetText(GREEN .. "Stocked.|r " .. GREY .. when .. "|r")
	end
end

function ns.OnOpen()
	if not frame then
		Build()
	end
	if frame:IsShown() then
		frame:Hide()
	else
		frame:Show()
		ns.RefreshWindow(true)
	end
end

function ns.CloseWindow()
	if frame and frame:IsShown() then
		frame:Hide()
	end
end

-- The window, for tests.
function ns.WindowFrame()
	return frame
end
