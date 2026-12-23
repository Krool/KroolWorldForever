-- Loot Browser's window: dungeons and raids on the left, the chosen one's bosses, rares and trash in
-- the middle, and what the chosen boss drops on the right with the chance per kill. A search box in the
-- top band lists what matches on every tab instead, the shown tab first (Upgrades filters its own).
-- Hover an item for its tooltip; shift-click links it and ctrl-click tries it on (the game's own
-- modified click).
-- Tabs along the bottom switch to the other catalogs (Catalog.lua: crafting, factions, PvP, sets, world
-- drops), shown in the same three panes, and to Upgrades when its code is there.
-- Built on first open, never at file scope. Read only.

local _, root = ...
local ns = root.Feature("lootbrowser")
local UI = root.UI

local W, H, ROW_H = 880, 520, 22
local LEFT_W, MID_W, TOP, BOTTOM = 200, 210, -72, 30
local RIGHT_MIN = 260 -- the right pane is never narrower than this
local GUTTERS = 36 -- the window's edges and the gaps between the panes
local MIN_W = LEFT_W + MID_W + GUTTERS + RIGHT_MIN
local COL_LEFT, COL_MID, COL_RIGHT = 40, 44, 54 -- each pane's right column, at its narrowest
local COL_MAX = 120 -- a column grows to its widest text, up to this
local GROW_LEFT, GROW_MID, PANE_MAX = 0.2, 0.3, 340 -- the share of a wider window the left and middle panes take
local SUB_W, SUB_WIDE, SUB_MIN_ROW = 96, 150, 300 -- the slot column, and the row width that has room for it
local SUB_SHARE = 0.45 -- the slot column grows to its widest text, up to this share of the row
local MAX_FOUND = 60 -- matches listed per tab
local SEARCH_HINT = "Search every tab"
local DIM = "|cffaaaaaa"
local frame
local query -- the search box's words (lowercased), nil under two letters
local newerPick -- the name of the "Added in Forever" row chosen
local lastMap, lastKey -- what the panes showed last, to send their scroll back to the top on a change

local function Vis(w, on)
	if on then
		w:Show()
	else
		w:Hide()
	end
end

local function Top(p)
	if p and p.scroll and p.scroll.SetVerticalScroll then
		p.scroll:SetVerticalScroll(0)
	end
end

-- Each tab's scroll when the player left it, this session: tab -> { choice, left, mid, right }. Coming back
-- to the same choice finds the panes where they were; a new choice starts at the top.
local tabScroll = {}
local function ScrollOf(p)
	local v = p and p.scroll and p.scroll.GetVerticalScroll and p.scroll:GetVerticalScroll()
	return type(v) == "number" and v or 0
end
local function ScrollTo(p, v)
	if not (p and p.scroll and p.scroll.SetVerticalScroll) or type(v) ~= "number" or v <= 0 then
		return
	end
	if p.scroll.UpdateScrollChildRect then
		p.scroll:UpdateScrollChildRect() -- the new rows' height first, or the offset is cut to the old range
	end
	p.scroll:SetVerticalScroll(v)
end
-- What a tab is showing, to tell a return to it from a new choice (Upgrades keeps its own).
local function ChoiceOf(tab)
	return tab == "upgrades" and "upgrades" or lastKey
end

-- A scrolling list in an inset, with a title above it and, over its right column, a header.
local function Pane(f, colW, colTitle, colTip)
	local p = CreateFrame("Frame", nil, f, "InsetFrameTemplate")
	local scroll = CreateFrame("ScrollFrame", nil, p, "UIPanelScrollFrameTemplate")
	scroll:SetPoint("TOPLEFT", 4, -4)
	scroll:SetPoint("BOTTOMRIGHT", -26, 4)
	local content = CreateFrame("Frame", nil, scroll)
	content:SetSize(10, 10)
	scroll:SetScrollChild(content)
	p.scroll, p.content, p.rows, p.heads, p.width = scroll, content, {}, {}, 100
	p.colW, p.subW = colW, 0
	p.title = UI.Text(f, "GameFontNormal")
	p.title:SetPoint("BOTTOMLEFT", p, "TOPLEFT", 6, 4)
	p.title:SetWordWrap(false)
	if colTitle then
		local btn = CreateFrame("Button", nil, f)
		btn:SetSize(colW + 8, 16)
		btn:SetPoint("BOTTOMRIGHT", p, "TOPRIGHT", -34, 2) -- over the rows' column: they end 34 in
		p.colBtn = btn
		p.colHead = UI.Text(btn, "GameFontNormalSmall", "RIGHT")
		p.colHead:SetAllPoints()
		p.colHead:SetText(colTitle)
		UI.Tip(btn, colTip)
		p.title:SetPoint("RIGHT", btn, "LEFT", -6, 0)
	end
	return p
end

-- An item's or enchant's tooltip from a row is drawn at least Tooltip Width wide (0.67.0, owner: "make it slightly
-- wider so its not a pillar of text"), so the long lines (sources, upgrade points) run across instead of down.
-- GameTooltip is everyone's: the width goes back to 0 when the row is left or the tooltip hides.
local widened
local function Unwiden()
	if widened and GameTooltip and type(GameTooltip.SetMinimumWidth) == "function" then
		GameTooltip:SetMinimumWidth(0)
	end
	widened = nil
end
local function Widen(row)
	local tip = GameTooltip
	local e = row.entry
	if not (type(row.itemID) == "number" or (type(e) == "table" and e.spell)) or type(tip.SetMinimumWidth) ~= "function" then
		Unwiden() -- a boss's or a list's row: the tooltip's own width
		return
	end
	tip:SetMinimumWidth(ns.TipWidth())
	widened = true
end

local function Row(p, i)
	local r = p.rows[i]
	if r then
		return r
	end
	r = CreateFrame("Button", nil, p.content)
	r.lootRow = true -- the item tooltip's post-call knows its own rows by this
	if r.RegisterForClicks then
		r:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	end
	r:SetHeight(ROW_H - 2)
	-- Every other row is a shade darker, so a long list stays easy to follow across.
	r.stripe = r:CreateTexture(nil, "BACKGROUND")
	r.stripe:SetAllPoints()
	r.stripe:SetColorTexture(1, 1, 1, 0.03)
	UI.Hover(r)
	r.sel = UI.Selected(r)
	r.icon = r:CreateTexture(nil, "ARTWORK")
	r.icon:SetSize(18, 18)
	r.icon:SetPoint("LEFT", 3, 0)
	r.right = UI.Text(r, "GameFontHighlightSmall", "RIGHT")
	r.right:SetPoint("RIGHT", -4, 0)
	r.right:SetWordWrap(false)
	r.sub = UI.Text(r, "GameFontDisableSmall", "RIGHT")
	r.sub:SetWordWrap(false)
	r.text = UI.Text(r, "GameFontHighlight")
	r.text:SetWordWrap(false)
	r:SetScript("OnClick", UI.Safe(function(self, button)
		if self.onClick then
			self.onClick(self, button)
		end
	end, ns))
	r:SetScript("OnEnter", function(self)
		if self.onEnter and GameTooltip then
			GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
			Widen(self)
			if root.TryQuiet(ns, "tooltip", self.onEnter, self) then
				GameTooltip:Show()
			end
		end
	end)
	r:SetScript("OnLeave", function()
		if GameTooltip then
			Unwiden()
			GameTooltip:Hide()
		end
	end)
	p.rows[i] = r
	return r
end

local function Head(p, i)
	local h = p.heads[i]
	if not h then
		h = UI.Text(p.content, "GameFontNormal")
		h.line = UI.Divider(p.content, 100)
		h.line:SetPoint("TOPLEFT", h, "BOTTOMLEFT", 0, -2)
		p.heads[i] = h
	end
	return h
end

-- How wide a text draws (nil when the client cannot say).
local function TextWidth(fs, text)
	fs:SetText(text)
	for _, m in ipairs({ "GetUnboundedStringWidth", "GetStringWidth" }) do
		if type(fs[m]) == "function" then
			local ok, w = pcall(fs[m], fs)
			if ok and type(w) == "number" and not (issecretvalue and issecretvalue(w)) then
				return w
			end
		end
	end
end

-- The right column's width for these rows: its widest text, between the pane's own width and COL_MAX.
local function ColumnWidth(p, entries)
	if type(p.measure) ~= "table" then
		p.measure = UI.Text(p.content, "GameFontHighlightSmall")
		p.measure:Hide()
	end
	local widest = 0
	for _, e in ipairs(entries) do
		if not e.head and e.right and e.right ~= "" then
			widest = math.max(widest, TextWidth(p.measure, e.right) or 0)
		end
	end
	return math.min(COL_MAX, math.max(p.colW, math.ceil(widest) + 2))
end

-- The slot or source column's width for these rows: its widest text, from p.subW (the narrow window's) up to
-- SUB_SHARE of what the row has beside the right column, so a wide window shows the whole source.
local function SubWidth(p, entries, colW)
	if type(p.subW) ~= "number" or p.subW <= 0 then
		return 0
	end
	if type(p.measureSub) ~= "table" then
		p.measureSub = UI.Text(p.content, "GameFontDisableSmall")
		p.measureSub:Hide()
	end
	local widest = 0
	for _, e in ipairs(entries) do
		if not e.head and type(e.sub) == "string" and e.sub ~= "" then
			widest = math.max(widest, TextWidth(p.measureSub, e.sub) or 0)
		end
	end
	local cap = math.floor((p.width - colW) * SUB_SHARE)
	return math.max(p.subW, math.min(cap, math.ceil(widest) + 2))
end

-- Lays one pane's rows out: entries are { head = text } or a row's fields. Kept, so a resize lays the
-- same rows out again without building them anew.
local function Fill(p, entries)
	p.entries = entries
	local colW = ColumnWidth(p, entries)
	local subW = SubWidth(p, entries, colW)
	if type(p.colBtn) == "table" then
		p.colBtn:SetWidth(colW + 8)
	end
	for _, r in ipairs(p.rows) do
		r:Hide()
	end
	for _, h in ipairs(p.heads) do
		h:Hide()
		h.line:Hide()
	end
	local y, nr, nh = -4, 0, 0
	for _, e in ipairs(entries) do
		if e.head then
			nh = nh + 1
			local h = Head(p, nh)
			h:ClearAllPoints()
			h:SetPoint("TOPLEFT", 6, y - 6)
			h:SetText(e.head)
			h.line:SetWidth(p.width - 12)
			h:Show()
			h.line:Show()
			y = y - 24
		else
			nr = nr + 1
			local r = Row(p, nr)
			r:ClearAllPoints()
			r:SetPoint("TOPLEFT", 0, y)
			r:SetWidth(p.width)
			Vis(r.stripe, nr % 2 == 0)
			r.right:SetWidth(colW)
			local hasSub = e.sub ~= nil and e.sub ~= "" and subW > 0
			r.sub:ClearAllPoints()
			r.sub:SetPoint("RIGHT", r.right, "LEFT", -4, 0)
			r.sub:SetWidth(subW)
			r.sub:SetText(hasSub and e.sub or "")
			Vis(r.sub, hasSub)
			r.text:ClearAllPoints()
			if e.icon then
				UI.SetIcon(r.icon, e.icon)
				r.icon:Show()
				r.text:SetPoint("LEFT", r.icon, "RIGHT", 6, 0)
			else
				r.icon:Hide()
				r.text:SetPoint("LEFT", 6, 0) -- no icon to follow
			end
			r.text:SetPoint("RIGHT", hasSub and r.sub or r.right, "LEFT", -4, 0)
			r.text:SetText(e.text or "")
			r.right:SetText(e.right or "")
			Vis(r.sel, e.selected)
			r.onClick, r.onEnter, r.itemID, r.entry = e.onClick, e.onEnter, e.item, e
			r:Show()
			y = y - ROW_H
		end
	end
	p.content:SetWidth(p.width)
	p.content:SetHeight(math.max(10, -y + 4))
end

-- ---------------------------------------------------------------- items

-- Whether the game can try this item on (ctrl-click).
local function Dressable(id)
	if not (C_Item and C_Item.IsDressableItemByID) then
		return true
	end
	local ok, yes = pcall(C_Item.IsDressableItemByID, id)
	if not ok or (issecretvalue and issecretvalue(yes)) then
		return false
	end
	return yes == true
end

-- Where a plain click on an item takes you from another tab: the boss that drops it (ns.BestDrop).
local function JumpOf(id)
	if ns.CurrentTab() == "dungeons" or type(id) ~= "number" then
		return nil
	end
	return ns.BestDrop(id)
end

local function JumpText(w)
	local src = w.inst.list[w.n]
	local name = ns.SourceName(w.inst, src)
	return (src.kind == "trash" or src.kind == "zone") and name or (name .. ", " .. w.inst.name)
end

-- Our lines under a row's item tooltip: its own (cost, standing, source, gain), the chance, the clicks.
local function RowLines(row)
	local e = row.entry
	if e and e.lines and #e.lines > 0 then
		GameTooltip:AddLine(" ")
		for _, l in ipairs(e.lines) do
			if type(l) == "table" then
				GameTooltip:AddLine(l[1], l[2], l[3], l[4], true)
			else
				GameTooltip:AddLine(l, 1, 0.82, 0, true)
			end
		end
	end
	if e and e.from then
		GameTooltip:AddLine(" ")
		local ch = e.drop and e.drop.unknown and "?" or ns.Chance(e.pct)
		if e.from.zone then
			GameTooltip:AddLine(("Zone Drops: %s"):format(ch), 1, 0.82, 0)
			GameTooltip:AddLine("Any creature here can drop these.", 0.7, 0.7, 0.7, true)
		elseif e.from.trash then
			GameTooltip:AddLine(("Trash here: best %s"):format(ch), 1, 0.82, 0)
		else
			GameTooltip:AddLine(("%s: %s per kill"):format(e.from.name, ch), 1, 0.82, 0)
		end
		if e.from.note then
			GameTooltip:AddLine(e.from.note, 0.7, 0.7, 0.7, true)
		end
		if e.from.closed then
			local c = ns.CLOSED_COLOR
			GameTooltip:AddLine(ns.CLOSED_LINE, c[1], c[2], c[3], true)
		end
		for _, l in ipairs(e.drop and ns.FlagLines(e.drop) or {}) do
			GameTooltip:AddLine(l[1], l[2], l[3], l[4], true)
		end
	end
	if e and e.closed then
		local c = ns.CLOSED_COLOR
		GameTooltip:AddLine(ns.CLOSED_ITEM, c[1], c[2], c[3], true)
	end
	if e and e.owned then
		GameTooltip:AddLine("You have this.", 0.2, 1, 0.6)
	end
	for _, l in ipairs(ns.WishLines(row.itemID)) do
		GameTooltip:AddLine(l[1], l[2], l[3], l[4])
	end
	local jump = not (e and e.hint) and JumpOf(row.itemID)
	if e and e.hint then
		GameTooltip:AddLine(e.hint, 0.4, 0.8, 1, true)
	elseif jump then
		GameTooltip:AddLine(ns.OpenHint(JumpText(jump), jump), 0.4, 0.8, 1, true)
	end
	GameTooltip:AddLine(Dressable(row.itemID) and "Shift-click to link, Ctrl-click to try it on" or "Shift-click to link", 0.7, 0.7, 0.7)
	GameTooltip:AddLine(ns.Wished(row.itemID) and "Alt-click to take it off your wishlist" or "Alt-click to add it to your wishlist", 0.7, 0.7, 0.7)
end

-- The game redraws an item tooltip by itself (the item arriving from the server, another addon's
-- modifier key), which drops lines added after SetItemByID. So once the item post-call is in, the lines go
-- in there, on every draw, for this window's rows only. Hooks cannot be removed: it checks ns.enabled.
local hooked, hideHooked
local function OnItemTooltip(tip, data)
	if tip ~= GameTooltip or not ns.enabled or type(data) ~= "table" then
		return
	end
	local id = data.id
	if (issecretvalue and issecretvalue(id)) or type(id) ~= "number" then
		return
	end
	local ok, owner = pcall(tip.GetOwner, tip)
	if ok and type(owner) == "table" and owner.lootRow and owner.itemID == id then
		root.TryQuiet(ns, "tooltip", RowLines, owner)
	end
end

local function ItemTip(row)
	GameTooltip:SetItemByID(row.itemID)
	if not hooked then
		RowLines(row)
	end
end

local function Modified()
	return (IsShiftKeyDown and IsShiftKeyDown()) or (IsControlKeyDown and IsControlKeyDown()) or false
end

local function AltDown()
	return (IsAltKeyDown and IsAltKeyDown()) or false
end

local JumpTo -- below: opens a boss on the Dungeons tab
local SearchAll -- below: every tab's matches for the search box

-- Alt-click: on the wishlist or off it. The rows get their star, and the tooltip under the mouse its line.
local function Wish(row)
	local on = ns.ToggleWish(row.itemID)
	UI.Toast(frame, on and "On your wishlist" or "Off your wishlist", "ok")
	UI.Sound("click")
	ns.RefreshWindow()
	local ok, owner = pcall(GameTooltip.GetOwner, GameTooltip)
	if ok and owner == row and row.itemID and row:IsShown() then
		ItemTip(row) -- on the Wishlist tab the row may hold the next item now: its tooltip, then
	end
end

-- An enchant's row (Crafting): the spell's own tooltip, then our lines (how it is learned, what it uses). Not
-- RowLines: an enchant has no wishlist, no boss to open and nothing to try on.
local function SpellTip(row)
	local e = row.entry
	if not (e and e.spell) then
		return
	end
	local ok = pcall(GameTooltip.SetSpellByID, GameTooltip, e.spell)
	if not ok then
		GameTooltip:SetText(ns.SpellName(e.spell), 1, 1, 1)
	end
	if e.what then
		GameTooltip:AddLine(e.what, 0.2, 1, 0.2, true)
	end
	if e.lines and #e.lines > 0 then
		GameTooltip:AddLine(" ")
		for _, l in ipairs(e.lines) do
			if type(l) == "table" then
				GameTooltip:AddLine(l[1], l[2], l[3], l[4], true)
			else
				GameTooltip:AddLine(l, 1, 0.82, 0, true)
			end
		end
	end
	if e.closed then
		local c = ns.CLOSED_COLOR
		GameTooltip:AddLine(ns.CLOSED_ITEM, c[1], c[2], c[3], true)
	end
	if e.hint then
		GameTooltip:AddLine(e.hint, 0.4, 0.8, 1, true)
	end
	GameTooltip:AddLine("Shift-click to link", 0.7, 0.7, 0.7)
end

-- Shift-click links an enchant; it has no boss to open and no wishlist.
local function SpellClick(row)
	local e = row.entry
	if not (e and e.spell and IsShiftKeyDown and IsShiftKeyDown() and C_Spell and C_Spell.GetSpellLink) then
		return
	end
	local ok, link = pcall(C_Spell.GetSpellLink, e.spell)
	if ok and type(link) == "string" and type(HandleModifiedItemClick) == "function" then
		pcall(HandleModifiedItemClick, link)
	end
end

local function ItemClick(row, button)
	if row.entry and row.entry.spell then
		SpellClick(row)
		return
	end
	if AltDown() then
		Wish(row)
		return
	end
	if not Modified() then
		-- A plain click on another tab opens the boss that drops it; on Dungeons it does nothing.
		local w = button ~= "RightButton" and JumpOf(row.itemID)
		if w then
			JumpTo(w.inst, w.n)
		end
		return
	end
	local ok, _, link = pcall(C_Item.GetItemInfo, row.itemID)
	if ok and type(link) == "string" and type(HandleModifiedItemClick) == "function" then
		pcall(HandleModifiedItemClick, link) -- shift links it, ctrl tries it on
	else
		-- The client has not cached the item: ask for it, and the next click links it.
		if C_Item and C_Item.RequestLoadItemDataByID then
			pcall(C_Item.RequestLoadItemDataByID, row.itemID)
		end
		UI.Toast(frame, "Loading the item: click again", "warn")
	end
end

-- One item row. drop is the loot entry (ns.Loot); from = { name, trash, zone, note } is the source the
-- chance belongs to; sub the dim slot column.
local function ItemRow(drop, from, sub)
	local id, pct = drop.id, drop.pct
	local owned = ns.Owned(id)
	return {
		icon = ns.ItemIconFile(id),
		text = ns.Colored(id),
		sub = sub or ns.Slot(id),
		right = ns.Marks(id, owned) .. ns.ChanceText(drop),
		item = id,
		pct = pct,
		drop = drop,
		from = from,
		owned = owned,
		onEnter = ItemTip,
		onClick = ItemClick,
	}
end

-- ---------------------------------------------------------------- the panes

local function Selected()
	local inst = ns.Instance(ns.db.map) or ns.Instances()[1]
	local n = ns.SourceIndex(inst, ns.db.src, ns.db.npc, ns.db.name)
	local src = inst and inst.list and inst.list[n]
	if src and ns.IsPool(src) and ns.db.trash == false then
		n = 1
		src = inst.list[1]
	end
	return inst, n, src
end

local function ClearSearch()
	query = nil
	if frame and frame.search then
		frame.search:SetText("")
	end
end

-- Chooses a boss (n) of an instance, clears the search and shows it.
local function Pick(inst, n)
	ns.Select(inst, n)
	newerPick = nil
	ClearSearch()
	UI.Sound("click")
	ns.RefreshWindow()
end

-- Opens a boss on the Dungeons tab (an item's click on another tab).
JumpTo = function(inst, n)
	ns.db.tab = "dungeons"
	Pick(inst, n)
end

-- The Dungeons tab's matches for the search box: dungeons and bosses in mid, items in right. A click
-- opens the boss there, from any tab.
local function DungeonMatches(mid, right)
	for _, i in ipairs(ns.Instances()) do
		if root.Lower(i.name):find(query, 1, true) then
			mid[#mid + 1] = {
				text = i.name .. DIM .. ", " .. (i.raid and "Raid" or "Dungeon") .. (i.closed and ", not open" or "") .. "|r",
				right = DIM .. ns.Levels(i) .. "|r",
				onClick = function()
					JumpTo(i, 1)
				end,
				onEnter = function()
					GameTooltip:SetText(i.name, 1, 0.82, 0)
					for _, line in ipairs(ns.InstanceLines(i)) do
						GameTooltip:AddLine(line, 1, 1, 1, true)
					end
					GameTooltip:AddLine("Click to open it.", 0.4, 0.8, 1)
				end,
			}
		end
	end
	local bosses, items = ns.Find(query, MAX_FOUND)
	for _, b in ipairs(bosses) do
		local s = b.inst.list[b.n]
		local count = #ns.WindowLoot(s)
		mid[#mid + 1] = {
			text = s.name .. DIM .. ", " .. b.inst.name .. "|r",
			right = DIM .. ("%d"):format(count) .. "|r",
			onClick = function()
				JumpTo(b.inst, b.n)
			end,
			onEnter = function()
				GameTooltip:SetText(ns.SourceName(b.inst, s), 1, 0.82, 0)
				GameTooltip:AddLine(count == 1 and "1 item." or (count .. " items."), 1, 1, 1, true)
				if b.inst.closed then
					local c = ns.CLOSED_COLOR
					GameTooltip:AddLine(ns.CLOSED_LINE, c[1], c[2], c[3], true)
				end
				GameTooltip:AddLine("Click to open its drops.", 0.4, 0.8, 1)
			end,
		}
	end
	for _, it in ipairs(items) do
		local s = it.inst.list[it.n]
		local from = { name = s.name, trash = s.kind == "trash", zone = s.kind == "zone", note = s.note, closed = it.inst.closed }
		local where = (s.kind == "trash" and "Trash" or s.kind == "zone" and "Zone Drops" or s.name) .. ", " .. it.inst.name
		local e = ItemRow(it.e, from, where)
		e.hint = ns.OpenHint(where, it)
		e.onClick = function(row)
			if Modified() or AltDown() then
				ItemClick(row)
			else
				JumpTo(it.inst, it.n)
			end
		end
		right[#right + 1] = e
	end
end

-- The door of a dungeon, when Dungeon Entrances is on: its entry, or nil.
local function DoorOf(inst)
	local E = root.features and root.features.entrances
	if not (E and E.enabled and type(E.Mark) == "function" and type(E.Data) == "table" and type(E.Data.instances) == "table") then
		return nil
	end
	for _, d in ipairs(E.Data.instances) do
		if d.map == inst.map then
			return d, E
		end
	end
end

-- The dungeons tab: instances, their bosses, a boss's drops.
local function RefreshDungeons()
	local inst, n, src = Selected()
	local trashOn = ns.db.trash ~= false
	local picked = newerPick and not query
	if picked then
		inst, n, src = nil, nil, nil
	end

	-- A change of choice sends the panes to their first row.
	local key = picked and ("n:" .. newerPick) or (query and "q") or (inst and (inst.map .. ":" .. n))
	if (inst and inst.map or newerPick or "q") ~= lastMap then
		Top(frame.mid)
	end
	if key ~= lastKey then
		Top(frame.right)
	end
	lastMap, lastKey = inst and inst.map or newerPick or "q", key

	-- Left: dungeons, raids, then the ones Forever added (no loot here yet).
	local left, section = {}, nil
	for _, i in ipairs(ns.Instances()) do
		local head = i.closed and ns.CLOSED_HEAD or i.raid and "Raids" or "Dungeons"
		if head ~= section then
			left[#left + 1] = { head = head }
			section = head
		end
		left[#left + 1] = {
			text = i.closed and (DIM .. i.name .. "|r") or i.name,
			right = DIM .. ns.Levels(i) .. "|r",
			selected = i == inst,
			onClick = function(_, button)
				local door, E = DoorOf(i)
				if button == "RightButton" and door then
					if root.Try(E, "mark", E.Mark, door) then
						UI.Toast(frame, "Marked the door of " .. i.name .. " on your map")
					end
					return
				end
				Pick(i, 1)
			end,
			onEnter = function()
				GameTooltip:SetText(i.name, 1, 0.82, 0)
				for _, line in ipairs(ns.InstanceLines(i)) do
					GameTooltip:AddLine(line, 1, 1, 1, true)
				end
				if DoorOf(i) then
					GameTooltip:AddLine("Right-click to mark its door on your map.", 0.4, 0.8, 1)
				end
			end,
		}
	end
	local newer = (ns.Data and ns.Data.newer) or {}
	if #newer > 0 then
		left[#left + 1] = { head = "Added in Forever" }
		for _, name in ipairs(newer) do
			left[#left + 1] = {
				text = DIM .. name .. "|r",
				selected = picked and newerPick == name,
				onClick = function()
					newerPick = name
					ClearSearch()
					UI.Sound("click")
					ns.RefreshWindow()
				end,
			}
		end
	end
	Fill(frame.left, left)

	local mid, right = {}, {}
	local emptyText = "No drops listed."
	local trashSel = false
	if query then
		emptyText = SearchAll("dungeons", mid, right)
	elseif inst then
		-- Middle: the instance's bosses in order, its rares, its trash.
		for _, s in ipairs(ns.Sections(inst, trashOn)) do
			if s.head then
				mid[#mid + 1] = { head = s.head }
			else
				local loot = ns.WindowLoot(s.src)
				local count = #loot
				local wished = 0
				for _, e in ipairs(loot) do
					wished = wished + (ns.Wished(e.id) and 1 or 0)
				end
				local isTrash = s.src.kind == "trash"
				local isZone = s.src.kind == "zone"
				mid[#mid + 1] = {
					text = isTrash and "Trash Drops" or isZone and "Zone Drops" or (s.no and (s.no .. ". " .. s.src.name) or s.src.name),
					right = (wished > 0 and (UI.InlineIcon(ns.STAR, 12, true) .. " ") or "") .. DIM .. (count == 1 and "1 item" or (count .. " items")) .. "|r",
					selected = s.n == n,
					onClick = function()
						Pick(inst, s.n)
					end,
					onEnter = function()
						GameTooltip:SetText(ns.SourceName(inst, s.src), 1, 0.82, 0)
						GameTooltip:AddLine(count == 1 and "1 item." or (count .. " items."), 1, 1, 1, true)
						if wished > 0 then
							GameTooltip:AddLine(("%d on your wishlist."):format(wished), 1, 0.82, 0)
						end
						if s.src.note then
							GameTooltip:AddLine(s.src.note, 0.7, 0.7, 0.7, true)
						end
						if s.src.kind == "rare" then
							GameTooltip:AddLine("Rare spawn: not there every run.", 0.7, 0.7, 0.7, true)
						elseif isZone then
							GameTooltip:AddLine("Any creature here can drop these.", 0.7, 0.7, 0.7, true)
						elseif isTrash then
							GameTooltip:AddLine("What the other creatures here drop that nothing outside the dungeons and raids does, at the best chance of any one of them.", 0.7, 0.7, 0.7, true)
						end
						local imm = ns.ImmuneLine(s.src)
						if imm then
							GameTooltip:AddLine(imm, 1, 1, 1, true)
						end
					end,
				}
			end
		end
		frame.mid.title:SetText(inst.name .. "  " .. DIM .. (inst.raid and "Raid" or "Dungeon") .. " " .. ns.Levels(inst) .. (inst.closed and ", not open in Forever yet" or "") .. "|r")

		-- Right: the boss's own drops (best quality, then likeliest), then its rare extras.
		if src then
			trashSel = ns.IsPool(src)
			local from = { name = src.name, trash = src.kind == "trash", zone = src.kind == "zone", note = src.note, closed = inst.closed }
			local own, extra = ns.Split(ns.WindowLoot(src))
			for _, e in ipairs(own) do
				right[#right + 1] = ItemRow(e, from)
			end
			if #extra > 0 then
				right[#right + 1] = { head = ns.EXTRAS }
				for _, e in ipairs(extra) do
					right[#right + 1] = ItemRow(e, from)
				end
			end
			frame.right.title:SetText(ns.SourceName(inst, src))
			if #right == 0 and #ns.Loot(src) > 0 then
				emptyText = "Your options hide every drop here: Hide Unlikely Drops, Show World Drops On Bosses or Show Both Factions' Items (the gear below)."
			end
		else
			frame.right.title:SetText("")
		end
	else
		-- A dungeon Forever added: chosen, but there is nothing to list.
		frame.mid.title:SetText(newerPick or "")
		frame.right.title:SetText(newerPick or "")
		if newerPick then
			emptyText = ("Forever added %s. Its loot is not in Loot Browser yet."):format(newerPick)
		end
	end
	frame.trashSel = trashSel
	frame.left.title:SetText("Dungeons and Raids")
	return mid, right, emptyText
end

-- ---------------------------------------------------------------- the other tabs (Catalog.lua)

-- One item row of a catalog. Its tooltip carries the item's own lines; the list's (a set's bonuses, the
-- standing a faction's list needs) are on the list's row, not repeated under every item.
local function CatalogRow(key, e, sub, closed)
	local lines = {}
	for _, l in ipairs(ns.CatalogTips(key, e.key or e.id)) do
		lines[#lines + 1] = l
	end
	if e.faction then
		lines[#lines + 1] = { e.faction .. " only.", 0.7, 0.7, 0.7 }
	end
	if e.spell then
		-- An enchant (Crafting): the spell, what it does after its name, no wishlist or "you have this".
		local what = ns.CatalogSub(key, e.key)
		return {
			icon = ns.SpellIconFile(e.id),
			text = ns.SpellName(e.id),
			sub = sub or what,
			right = "|cffffd100" .. (e.col or "") .. "|r",
			spell = e.id,
			what = sub and what or nil, -- in search results the column says where: the tooltip says what
			lines = lines,
			closed = closed or e.closed,
			onEnter = SpellTip,
			onClick = ItemClick,
		}
	end
	local owned = ns.Owned(e.id)
	return {
		icon = ns.ItemIconFile(e.id),
		text = ns.Colored(e.id),
		sub = sub or ns.Slot(e.id),
		right = ns.Marks(e.id, owned) .. "|cffffd100" .. (e.col or "") .. "|r",
		item = e.id,
		lines = lines,
		owned = owned,
		closed = closed or e.closed,
		onEnter = ItemTip,
		onClick = ItemClick,
	}
end

local function TipOf(name, tip, extra, closed)
	return function()
		GameTooltip:SetText(name, 1, 0.82, 0)
		if closed then
			local c = ns.CLOSED_COLOR
			GameTooltip:AddLine(ns.CLOSED_LINE, c[1], c[2], c[3], true)
		end
		for _, line in ipairs(ns.TipLines(tip)) do
			GameTooltip:AddLine(line, 1, 1, 1, true)
		end
		if extra then
			GameTooltip:AddLine(extra, 0.7, 0.7, 0.7, true)
		end
	end
end

local function PickList(key, gi, li)
	ns.CatalogSelect(key, gi, li)
	ClearSearch()
	UI.Sound("click")
	ns.RefreshWindow()
end

-- One catalog's matches for the search box: its lists in mid, its items in right. A click opens the list
-- on that tab, from any tab.
local function CatalogMatches(key, mid, right)
	local d = ns.TabData[key]
	local words = {}
	for w in query:gmatch("%S+") do
		words[#words + 1] = w
	end
	local function Open(gi, li)
		ns.db.tab = key
		PickList(key, gi, li)
	end
	local lists, items = ns.CatalogFind(key, words, MAX_FOUND)
	for _, m in ipairs(lists) do
		local grp = d.groups[m.gi]
		local lst = grp.lists[m.li]
		mid[#mid + 1] = {
			text = lst.name .. DIM .. ", " .. grp.name .. "|r",
			right = DIM .. #ns.CatalogShown(lst) .. "|r",
			onClick = function()
				Open(m.gi, m.li)
			end,
			onEnter = TipOf(lst.name, lst.tip, grp.name .. "\nClick to open it.", grp.closed or lst.closed),
		}
	end
	for _, m in ipairs(items) do
		local grp = d.groups[m.gi]
		local lst = grp.lists[m.li]
		local e = CatalogRow(key, m.e, lst.name .. ", " .. grp.name, grp.closed or lst.closed)
		e.hint = "Click to open " .. lst.name .. ", " .. grp.name .. "."
		e.onClick = function(row)
			if Modified() or AltDown() then
				ItemClick(row)
			else
				Open(m.gi, m.li)
			end
		end
		right[#right + 1] = e
	end
end

-- The search box looks in every tab (owner, 2026-12-20: "a meta search option that checks all the tabs"):
-- the shown tab's matches first, then each other tab's, each under the tab's name. Upgrades filters its
-- own list instead (Upgrades.lua), and the wishlist is searched only from its own tab: its items are on
-- the other tabs. Returns the right pane's text for no matches.
SearchAll = function(current, mid, right)
	local keys = { current }
	for _, k in ipairs(ns.TabKeys()) do
		if k ~= current and k ~= "upgrades" and k ~= "wishlist" then
			keys[#keys + 1] = k
		end
	end
	for _, key in ipairs(keys) do
		local m, r = {}, {}
		if key == "dungeons" then
			DungeonMatches(m, r)
		elseif type(ns.TabData[key]) == "table" and type(ns.TabData[key].groups) == "table" then
			CatalogMatches(key, m, r)
		end
		local label = ns.TabLabel(key)
		for _, pair in ipairs({ { mid, m }, { right, r } }) do
			local pane, found = pair[1], pair[2]
			if #found > 0 then
				pane[#pane + 1] = { head = label }
				for _, e in ipairs(found) do
					pane[#pane + 1] = e
				end
			end
		end
	end
	frame.mid.title:SetText("Matching \"" .. query .. "\"")
	frame.right.title:SetText("Items matching \"" .. query .. "\"")
	return ns.NamesLoading() and "Nothing matches yet: item names are still loading." or "Nothing matches on any tab."
end

-- The search box's matches again, once the names it asked for are here (ns.NamesLoading).
function ns.RefreshSearching()
	if query then
		ns.RefreshWindow()
	end
end

-- Drops section headers with nothing under them (their rows were all hidden).
local function Pruned(entries)
	local out = {}
	for i, e in ipairs(entries) do
		local nextE = entries[i + 1]
		if not (e.head and (nextE == nil or nextE.head)) then
			out[#out + 1] = e
		end
	end
	return out
end

local function RefreshCatalog(key)
	local d = ns.TabData[key]
	local g, gi, l, li = ns.CatalogPick(key)
	local left, mid, right = {}, {}, {}
	local emptyText = "Nothing listed."

	-- A change of choice sends the panes to their first row.
	local gk = key .. ":" .. (query and "q" or tostring(gi))
	local lk = gk .. ":" .. (query or tostring(li))
	if gk ~= lastMap then
		Top(frame.mid)
	end
	if lk ~= lastKey then
		Top(frame.right)
	end
	lastMap, lastKey = gk, lk

	-- Left: the groups. One whose lists are all the other faction's is left out (Show Both Factions'
	-- Items off); a count that counted them says what is shown instead.
	for i, grp in ipairs(d.groups) do
		if grp.head then
			left[#left + 1] = { head = grp.head }
		elseif not ns.CatalogGroupHidden(grp) then
			local count = grp.right
			if type(count) == "string" and count:match("^%d+$") then
				local shown, all = ns.CatalogGroupCount(grp)
				if shown < all then
					count = tostring(shown)
				end
			end
			left[#left + 1] = {
				text = grp.closed and (DIM .. grp.name .. "|r") or grp.name,
				right = DIM .. (count or "") .. "|r",
				selected = i == gi and not query,
				onClick = function()
					PickList(key, i)
				end,
				onEnter = TipOf(grp.name, grp.tip, nil, grp.closed),
			}
		end
	end
	left = Pruned(left)
	if query then
		emptyText = SearchAll(key, mid, right)
	else
		for i, lst in ipairs(g and g.lists or {}) do
			if lst.head then
				mid[#mid + 1] = { head = lst.head }
			elseif not ns.CatalogListHidden(lst) then
				local count = #ns.CatalogShown(lst)
				mid[#mid + 1] = {
					text = (g.closed or lst.closed) and (DIM .. lst.name .. "|r") or lst.name,
					right = DIM .. (lst.right or (count == 1 and "1 item" or (count .. " items"))) .. "|r",
					selected = i == li,
					onClick = function()
						PickList(key, gi, i)
					end,
					onEnter = TipOf(lst.name, lst.tip, nil, g.closed or lst.closed),
				}
			end
		end
		mid = Pruned(mid)
		for _, e in ipairs(l and ns.CatalogShown(l) or {}) do
			right[#right + 1] = CatalogRow(key, e, nil, g.closed or l.closed)
		end
		if l and #right == 0 and #ns.CatalogItems(l) > 0 then
			emptyText = "These are the other faction's items. Show Both Factions' Items lists them."
		end
		frame.mid.title:SetText(g and g.name or "")
		frame.right.title:SetText(l and l.name or "")
	end
	if #d.groups == 0 and d.empty then
		emptyText = d.empty -- an empty wishlist says how to fill it
	end
	Fill(frame.left, left)
	frame.left.title:SetText(d.title or d.label or key)
	return mid, right, emptyText
end

-- What the right pane's column says on this tab, and its tooltip.
local function ColumnHead(key)
	if key == "dungeons" then
		return "Chance", frame.trashSel and "Best chance from any one creature here." or "Chance per kill. A boss drops several items, so its chances add up past 100%."
	end
	local d = ns.TabData[key]
	return d and d.col or "", d and d.colTip or ""
end

local function Footer(key)
	if key == "dungeons" then
		return ns.NOTE, ns.CREDITS
	end
	if key == "upgrades" then
		return ns.UPGRADES_NOTE or "", ns.UPGRADES_CREDITS or {}
	end
	local d = ns.TabData[key]
	return d and d.note or "", d and d.credits or {}
end

-- The items' pane's slot column: wider for search results (they say where), none when the pane is narrow.
local function SubW()
	return frame.right.width >= SUB_MIN_ROW and (query and SUB_WIDE or SUB_W) or 0
end

-- Marks the chosen tab in the tab bar.
local function MarkTab(key)
	for i, t in ipairs(frame.tabs or {}) do
		if t.key == key and type(PanelTemplates_SetTab) == "function" then
			pcall(PanelTemplates_SetTab, frame, i)
		end
	end
end

function ns.RefreshWindow()
	if not (frame and frame:IsShown()) then
		return
	end
	local key = ns.CurrentTab()
	MarkTab(key)
	local restore
	if frame.shownTab ~= key then
		-- A new tab: its own words in the search box's hint, the panes back at their first row, or where
		-- they were when the player left it.
		if frame.shownTab then
			tabScroll[frame.shownTab] = { ChoiceOf(frame.shownTab), ScrollOf(frame.left), ScrollOf(frame.mid), ScrollOf(frame.right) }
		end
		restore = tabScroll[key]
		frame.shownTab = key
		-- Upgrades filters its own list; every other tab's box searches all of them (SearchAll).
		local hint = key == "upgrades" and (ns.TabData.upgrades and ns.TabData.upgrades.search or "Search") or SEARCH_HINT
		if type(frame.search.Instructions) == "table" and frame.search.Instructions.SetText then
			frame.search.Instructions:SetText(hint)
		end
		for _, p in ipairs({ frame.left, frame.mid, frame.right }) do
			Top(p)
		end
		if type(ns.UpgradesVisible) == "function" then
			root.TryQuiet(ns, "upgrades", ns.UpgradesVisible, frame, key == "upgrades")
		end
	end
	local col = ColumnHead(key)
	frame.right.colHead:SetText(col)
	frame.mid.colHead:SetText(key == "dungeons" and "Items" or "")
	frame.note:SetText((Footer(key)))
	frame.both:SetChecked(ns.db.bothFactions and true or false)

	local mid, right, emptyText
	frame.right.subW = SubW()
	if key == "upgrades" then
		-- Upgrades.lua builds its rows (and sets the pane titles); the window lays them out like any tab's.
		local ok, left, m, r, e = root.Try(ns, "upgrades", ns.RefreshUpgrades, frame, query)
		if not ok then
			left, m, r, e = {}, {}, {}, "Upgrades could not be listed: " .. root.cmd .. " errors says why."
		end
		Fill(frame.left, left or {})
		mid, right, emptyText = m or {}, r or {}, e or "Nothing listed."
	elseif key == "dungeons" then
		mid, right, emptyText = RefreshDungeons()
	else
		mid, right, emptyText = RefreshCatalog(key)
	end
	Fill(frame.mid, mid)
	Fill(frame.right, right)
	if restore and not query and restore[1] == ChoiceOf(key) then
		ScrollTo(frame.left, restore[2])
		ScrollTo(frame.mid, restore[3])
		ScrollTo(frame.right, restore[4])
	end

	local rows = 0
	for _, e in ipairs(right) do
		rows = rows + (e.head and 0 or 1)
	end
	frame.empty:SetText(emptyText)
	Vis(frame.empty, rows == 0)
	Vis(frame.empty.art, rows == 0)
end

-- Switches the window to a tab (a key ns.TabKeys gives), clearing the search.
function ns.ShowTab(key)
	if not ns.TabAvailable(key) or not ns.db then
		return
	end
	ns.db.tab = key
	newerPick = nil
	ClearSearch()
	UI.Sound("click")
	ns.RefreshWindow()
end

-- Opens the window on a tab and its choice, for the hub search's results and pages: a dungeon's boss
-- (inst, n) on Dungeons, or a catalog's group and list (gi, li).
function ns.OpenAt(key, a, b)
	if not (ns.enabled and ns.db and ns.TabAvailable(key)) then
		return
	end
	ns.db.tab = key
	newerPick = nil
	ClearSearch()
	if key == "dungeons" then
		if type(a) == "table" then
			ns.Select(a, b or 1)
		end
	elseif a then
		ns.CatalogSelect(key, a, b)
	end
	ns.OnOpen()
end

-- The window's pieces an Upgrades file uses to fill the panes the same way.
function ns.WindowKit()
	return { Fill = Fill, ItemTip = ItemTip, ItemClick = ItemClick, Modified = Modified, Top = Top, DIM = DIM }
end

-- Sizes the panes to the window. Past its normal width the left and middle panes take a share of the
-- extra (long set and list names show whole); the items' pane keeps the rest. A drag calls this many
-- times a second, so it lays the rows already built out again and never builds them anew (OnOpen and
-- every choice do that).
local function Layout(f)
	local w = f:GetWidth()
	w = type(w) == "number" and w > 0 and w or W
	local extra = math.max(0, w - W)
	local leftW = math.min(PANE_MAX, LEFT_W + math.floor(extra * GROW_LEFT))
	local midW = math.min(PANE_MAX, MID_W + math.floor(extra * GROW_MID))
	local rightW = w - leftW - midW - GUTTERS -- what the pane is, not what we would like it to be
	f.left:ClearAllPoints()
	f.left:SetPoint("TOPLEFT", 10, TOP)
	f.left:SetPoint("BOTTOMLEFT", 10, BOTTOM)
	f.left:SetWidth(leftW)
	f.mid:ClearAllPoints()
	f.mid:SetPoint("TOPLEFT", f.left, "TOPRIGHT", 8, 0)
	f.mid:SetPoint("BOTTOMLEFT", f.left, "BOTTOMRIGHT", 8, 0)
	f.mid:SetWidth(midW)
	f.right:ClearAllPoints()
	f.right:SetPoint("TOPLEFT", f.mid, "TOPRIGHT", 8, 0)
	f.right:SetPoint("BOTTOMRIGHT", -10, BOTTOM)
	f.left.width, f.mid.width, f.right.width = leftW - 34, midW - 34, rightW - 34
	f.right.subW = SubW()
	for _, p in ipairs({ f.left, f.mid, f.right }) do
		if type(p.entries) == "table" then
			Fill(p, p.entries)
		end
	end
end

local function OnSearchText(box)
	local ok, text = pcall(box.GetText, box)
	text = ok and type(text) == "string" and root.Lower(strtrim(text)) or ""
	local q = #text >= 2 and text or nil
	if q ~= query then
		query = q
		newerPick = nil
		Top(frame.mid)
		Top(frame.right)
	end
	ns.RefreshWindow()
end

local function Build()
	frame = UI.Window(root.ID.prefix .. "LootBrowserFrame", "Loot Browser", W, H, ns.icon)
	if type(frame.Inset) == "table" then
		frame.Inset:Hide() -- the panes bring their own insets
	end
	frame.left = Pane(frame, COL_LEFT)
	frame.mid = Pane(frame, COL_MID, "Items", function()
		if ns.CurrentTab() ~= "dungeons" then
			return nil
		end
		return "Items", { "How many items the boss can drop." }
	end)
	frame.right = Pane(frame, COL_RIGHT, "Chance", function()
		local col, tip = ColumnHead(ns.CurrentTab())
		if col == "" then
			return nil
		end
		return col, { tip }
	end)
	frame.left.title:SetText("Dungeons and Raids")

	-- The tabs, under the window like the character pane's, when there is more than one.
	frame.tabs = {}
	local keys = ns.TabKeys()
	if #keys > 1 then
		local prev
		for i, key in ipairs(keys) do
			local t = CreateFrame("Button", root.ID.prefix .. "LootBrowserFrameTab" .. i, frame, "PanelTabButtonTemplate")
			t.key = key
			if t.SetID then
				t:SetID(i)
			end
			t:SetText(ns.TabLabel(key))
			if type(PanelTemplates_TabResize) == "function" then
				pcall(PanelTemplates_TabResize, t, 0)
			end
			if prev then
				t:SetPoint("TOPLEFT", prev, "TOPRIGHT", 3, 0)
			else
				t:SetPoint("TOPLEFT", frame, "BOTTOMLEFT", 12, 2)
			end
			t:SetScript("OnClick", UI.Safe(function()
				ns.ShowTab(key)
			end, ns))
			frame.tabs[i] = t
			prev = t
		end
		if type(PanelTemplates_SetNumTabs) == "function" then
			pcall(PanelTemplates_SetNumTabs, frame, #keys)
		end
	end

	-- The search box takes the band right of the portrait, like the hub's.
	frame.search = CreateFrame("EditBox", nil, frame, "SearchBoxTemplate")
	frame.search:SetHeight(20)
	frame.search:SetAutoFocus(false)
	if type(frame.search.Instructions) == "table" and frame.search.Instructions.SetText then
		frame.search.Instructions:SetText(SEARCH_HINT)
	end
	frame.search:SetPoint("TOPLEFT", 72, -34)
	frame.search:SetPoint("RIGHT", frame, "RIGHT", -16, 0)
	-- Hooked, not set: the template's own handlers show the clear button and drop the focus.
	frame.search:HookScript("OnTextChanged", UI.Safe(OnSearchText, ns))
	frame.search:HookScript("OnEscapePressed", function(self)
		if query then
			self:SetText("") -- the text change clears the search
		end
	end)

	frame.empty = UI.Empty(frame.right, UI.ATLAS.search, 220)
	frame.note = UI.Text(frame, "GameFontDisableSmall")
	frame.note:SetPoint("BOTTOMLEFT", 14, 10)
	frame.note:SetWordWrap(false)
	frame.note:SetText(ns.NOTE)
	frame.gear = UI.IconButton(frame, 18, UI.GEAR_ICON, function()
		UI.HandOff(frame)
		root.OpenSettings(ns)
	end)
	frame.gear:SetPoint("BOTTOMRIGHT", -26, 6)
	-- Show Both Factions' Items in the window too: five tabs hide the other side's lists without it.
	frame.both = UI.Check(frame, 22, function(_, on)
		root.SetOption(ns, "bothFactions", on)
	end)
	frame.both:SetPoint("RIGHT", frame.gear, "LEFT", -92, 0)
	frame.bothText = UI.Text(frame, "GameFontHighlightSmall")
	frame.bothText:SetPoint("LEFT", frame.both, "RIGHT", 0, 1)
	frame.bothText:SetText("Both Factions")
	UI.Tip(frame.both, function()
		return "Show Both Factions' Items", { "List the other faction's items and lists too. The same switch as in the settings." }
	end)
	-- Opacity, so the world shows through while the window is open. 0.44.1 kept it as a setting
	-- (ns.db.opacity): the window takes that over once.
	frame.opacity, frame.opacityText = UI.OpacitySlider(frame, ns.db.opacity)
	ns.db.opacity = nil
	frame.opacity:SetPoint("RIGHT", frame.both, "LEFT", -12, 0)
	frame.note:SetPoint("RIGHT", frame.opacityText, "LEFT", -10, 0)
	-- The sources and their credits, as a tooltip on the note.
	frame.noteTip = CreateFrame("Frame", nil, frame)
	frame.noteTip:SetAllPoints(frame.note)
	frame.noteTip:EnableMouse(true)
	UI.Tip(frame.noteTip, function()
		-- The note first: a narrow window cuts it off.
		local note, credits = Footer(ns.CurrentTab())
		local lines = {}
		if note ~= "" then
			lines[1] = note
			lines[2] = " "
		end
		for _, c in ipairs(credits or {}) do
			lines[#lines + 1] = DIM .. c .. "|r"
		end
		return "Sources", lines
	end)
	UI.Tip(frame.gear, function()
		return "Settings", { "Loot Browser's settings." }
	end)
	UI.Resizable(frame, "lootbrowser", MIN_W, 380, Layout)

	-- Where it was last dragged to: UI.Window keeps that (Core/Widgets.lua).

	-- Our tooltip lines go in on every draw of an item tooltip (OnItemTooltip). Added once: hooks stay.
	if not hooked and TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall and Enum and Enum.TooltipDataType then
		hooked = pcall(TooltipDataProcessor.AddTooltipPostCall, Enum.TooltipDataType.Item, OnItemTooltip) or nil
	end
	-- A widened tooltip that hides without its row being left (another owner took it) gets its width back too.
	if not hideHooked and GameTooltip and type(GameTooltip.HookScript) == "function" then
		hideHooked = pcall(GameTooltip.HookScript, GameTooltip, "OnHide", Unwiden) or nil
	end
end

function ns.OnOpen()
	if not ns.enabled then
		return
	end
	if not frame then
		Build()
	end
	if not ns.db.map then
		ns.Select(ns.DefaultInstance()) -- where you are, else the first dungeon for your level
	end
	if type(ns.WatchItems) == "function" then
		ns.WatchItems() -- items the game sends late get their names, and the window refreshes once
	end
	frame:Show()
	Layout(frame)
	ns.RefreshWindow()
	for _, p in ipairs({ frame.left, frame.mid, frame.right }) do
		for i = 1, math.min(8, #p.rows) do
			if p.rows[i]:IsShown() then
				UI.FadeIn(p.rows[i], 0.03 * i)
			end
		end
	end
end

function ns.CloseWindow()
	if frame then
		frame:Hide()
	end
end

function ns.WindowFrame()
	return frame
end

-- The minimap button's click: opens the window, or closes it when it is open.
function ns.ToggleWindow()
	if frame and frame:IsShown() then
		frame:Hide()
	else
		ns.OnOpen()
	end
end
