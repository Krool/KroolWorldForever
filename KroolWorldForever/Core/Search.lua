-- Search (0.37.0, owner 2026-12-07: "we should add a search to the kroolworld window"): a search box,
-- a list of what matches, and a page for each result with Back, like a browser. The hub carries one
-- above its cards (Core/Hub.lua replaces root.OpenSearch); a standalone build, which has no hub,
-- opens it in a window of its own (root.OpenSearch below).
--
-- What can be found comes from the features. A feature that is on and defines
--   F.Search(words)    -> { entry, ... }   words: the lowercased query, split on spaces
--   F.SearchPage(key)  -> page, or nil
--   F.searchWhat       -> "recipes and materials" (said when the feature is off)
-- offers results. An entry: { key, name, text, right, icon, item, spell, open, tip }
--   key: the page it opens (F.SearchPage(key)); open: a function to call instead (the hub's cards)
--   text, right: the row's two columns (may hold color codes); name: plain text
--   icon: a file or file id; item or spell: the row's tooltip (a shift-click links the item);
--   tip: { title, lines } for a row with neither
-- A page: { title, icon, item, spell, rows = { row, ... } }, where a row is an entry (its key opens
-- another page of the same feature), { header = text } or { note = text } (hovering one the list cuts off
-- shows it whole).
-- Read only: nothing here buys, crafts or changes anything.

local _, root = ...
local UI = root.UI

local ROW_H = 20
local MAX_ROWS = 80 -- results shown; past that the footer asks for another word
local MIN_LEN = 2 -- shorter queries show nothing (the hub keeps its cards)
local DIM = "|cff8c8c8c"
local panes = {} -- every pane built, for root.RefreshSearch

local function Words(text)
	local out = {}
	for w in text:gmatch("%S+") do
		out[#out + 1] = w
	end
	return out
end

local function TextOf(box)
	local ok, t = pcall(box.GetText, box)
	if ok and type(t) == "string" then
		return root.Lower(strtrim(t))
	end
	return ""
end

-- The item's link into the chat box (shift-click), as the bags do. Not loaded yet: ask for it and say to click
-- again on the list (where: the frame for the toast), as Loot Browser's rows do.
local function Link(item, where)
	local ok, _, link = pcall(C_Item.GetItemInfo, item)
	if ok and type(link) == "string" and type(HandleModifiedItemClick) == "function" then
		pcall(HandleModifiedItemClick, link)
		return
	end
	if C_Item.RequestLoadItemDataByID then
		pcall(C_Item.RequestLoadItemDataByID, item)
	end
	if where then
		UI.Toast(where, "Loading the item: click again", "warn")
	end
end

local function RowTip(row)
	local e = row.entry
	if not GameTooltip then
		return
	end
	if row.note then
		local ok, cut = pcall(row.text.IsTruncated, row.text)
		if not (ok and cut == false) then
			GameTooltip:SetOwner(row, "ANCHOR_RIGHT")
			GameTooltip:SetText(row.note, 1, 1, 1, 1, true)
			GameTooltip:Show()
		end
		return
	end
	if not e then
		return
	end
	GameTooltip:SetOwner(row, "ANCHOR_RIGHT")
	if e.item then
		pcall(GameTooltip.SetItemByID, GameTooltip, e.item)
	elseif e.spell then
		pcall(GameTooltip.SetSpellByID, GameTooltip, e.spell)
	elseif e.tip then
		GameTooltip:SetText(e.tip[1] or "", 1, 0.82, 0)
		for _, line in ipairs(e.tip[2] or {}) do
			GameTooltip:AddLine(line, 1, 1, 1, true)
		end
	end
	if e.key or e.open then
		GameTooltip:AddLine("|cff33ff99Click to open.|r")
	end
	if e.item then
		GameTooltip:AddLine(DIM .. "Shift-click to link it.|r")
	end
	GameTooltip:Show()
end

local function NewRow(pane, i)
	local content = pane.content
	local row = CreateFrame("Button", nil, content)
	row:SetHeight(ROW_H)
	row:SetPoint("TOPLEFT", 0, -(i - 1) * ROW_H)
	row:SetPoint("RIGHT", content, "RIGHT")
	row.hover = UI.Hover(row)
	row.icon = row:CreateTexture(nil, "ARTWORK")
	row.icon:SetSize(16, 16)
	row.text = UI.Text(row, "GameFontHighlight")
	row.text:SetWordWrap(false)
	row.right = UI.Text(row, "GameFontHighlightSmall", "RIGHT")
	row.right:SetPoint("RIGHT", -4, 0)
	row.right:SetWordWrap(false)
	row:SetScript("OnEnter", function(self)
		root.TryQuiet(nil, "search tooltip", RowTip, self)
	end)
	row:SetScript("OnLeave", function()
		if GameTooltip then
			GameTooltip:Hide()
		end
	end)
	row:SetScript("OnClick", UI.Safe(function(self)
		local e = self.entry
		if not e then
			return
		end
		if e.item and IsShiftKeyDown and IsShiftKeyDown() then
			Link(e.item, pane.list)
			return
		end
		if e.open then
			UI.Sound("click")
			e.open()
		elseif e.key and self.F then
			UI.Sound("page")
			pane.Open(self.F, e.key)
		end
	end))
	pane.rows[i] = row
	return row
end

-- One row of the list: an entry, a header or a note.
local function FillRow(pane, i, r, F)
	local row = pane.rows[i] or NewRow(pane, i)
	row.entry, row.F, row.note = false, false, false
	row.hover:SetShown(not r.note) -- a note has nothing to click
	row.icon:Hide()
	row.text:ClearAllPoints()
	row.right:SetText("")
	if r.header then
		row.text:SetFontObject("GameFontNormal")
		row.text:SetPoint("LEFT", 2, -2)
		row.text:SetText(r.header)
		row:EnableMouse(false)
	elseif r.note then
		row.text:SetFontObject("GameFontHighlightSmall")
		row.text:SetPoint("LEFT", 8, 0)
		row.text:SetText(r.note)
		row.note = r.note
		row:EnableMouse(true) -- for its tooltip
	else
		local indent = r.indent and 12 or 2
		row.entry, row.F = r, r.F or F
		row.text:SetFontObject("GameFontHighlight")
		if r.icon then
			UI.SetIcon(row.icon, r.icon)
			row.icon:SetPoint("LEFT", indent, 0)
			row.icon:Show()
			row.text:SetPoint("LEFT", row.icon, "RIGHT", 5, 0)
		else
			row.text:SetPoint("LEFT", indent + 21, 0)
		end
		row.text:SetText(r.text or r.name or "")
		row.right:SetText(r.right or "")
		row:EnableMouse(true)
	end
	row.text:SetPoint("RIGHT", row.right, "LEFT", -8, 0)
	row:Show()
end

local function Render(pane)
	local list = pane.list
	local page = pane.page
	local rows, F
	if page then
		F = page.F
		local d = page.data
		list.title:SetText(d.title or "")
		if d.icon then
			UI.SetIcon(list.icon, d.icon)
			list.icon:Show()
		else
			list.icon:Hide()
		end
		rows = d.rows or {}
		list.footer:SetText(#pane.history > 0 and (DIM .. "Back returns to the page before.|r") or (DIM .. "Back returns to the results.|r"))
	else
		list.title:SetText("")
		list.icon:Hide()
		rows = {}
		local all = pane.results or {}
		for i = 1, math.min(#all, MAX_ROWS) do
			rows[i] = all[i]
		end
		if not pane.query then
			list.footer:SetText(DIM .. (pane.opts.idle or "Type at least two letters.") .. "|r")
		elseif #all == 0 then
			list.footer:SetText("")
		elseif #all > MAX_ROWS then
			list.footer:SetText(("%sShowing %d of %d. Add a word to narrow it.|r"):format(DIM, MAX_ROWS, #all))
		else
			list.footer:SetText(("%s%d %s.|r"):format(DIM, #all, #all == 1 and "match" or "matches"))
		end
	end
	list.back:SetShown(page ~= nil)
	pane.scroll:ClearAllPoints()
	pane.scroll:SetPoint("TOPLEFT", 6, page and -36 or -6)
	pane.scroll:SetPoint("BOTTOMRIGHT", -28, 22)
	for i, r in ipairs(rows) do
		FillRow(pane, i, r, F)
	end
	for i = #rows + 1, #pane.rows do
		pane.rows[i]:Hide()
		pane.rows[i].entry = false
	end
	pane.content:SetHeight(math.max(1, #rows * ROW_H))
	pane.scroll:SetVerticalScroll(0)
	pane.shownRows = #rows
	local empty = not page and pane.query and #rows == 0
	-- The picture goes with the text: shown alone it would sit over the list.
	if empty then
		list.empty:Show()
		list.empty.art:Show()
	else
		list.empty:Hide()
		list.empty.art:Hide()
	end
	if empty then
		list.empty:SetText(pane.emptyText or "")
	end
end

-- Shows the list or hands the space back (the hub's cards), and tells the owner.
local function SetActive(pane, on)
	on = on or pane.opts.always or false
	pane.list:SetShown(on)
	if pane.active ~= on then
		pane.active = on
		if pane.opts.onActive then
			pane.opts.onActive(on)
		end
	end
end

local function Run(pane)
	local text = TextOf(pane.box)
	pane.page, pane.history = nil, {}
	if #text < MIN_LEN then
		pane.query, pane.results = nil, {}
		SetActive(pane, false)
		Render(pane)
		return
	end
	local words = Words(text)
	local results, off = {}, {}
	if pane.opts.extra then
		local ok, list = root.TryQuiet(nil, "search", pane.opts.extra, words)
		if ok and type(list) == "table" then
			for _, e in ipairs(list) do
				results[#results + 1] = e
			end
		end
	end
	for _, key in ipairs(root.featureOrder) do
		local F = root.features[key]
		if F.Search and not F.embedded then
			if F.enabled then
				local ok, list = root.TryQuiet(F, "search", F.Search, words)
				if ok and type(list) == "table" then
					for _, e in ipairs(list) do
						e.F = F
						results[#results + 1] = e
					end
				end
			elseif F.searchWhat then
				off[#off + 1] = ("%s is off; it finds %s."):format(F.title or F.key, F.searchWhat)
			end
		end
	end
	pane.query, pane.results = text, results
	pane.emptyText = ('Nothing matches "%s".'):format(text) .. (#off > 0 and ("\n\n" .. table.concat(off, "\n")) or "")
	SetActive(pane, true)
	Render(pane)
end

-- A search box (pane.box) and the list it fills (pane.list), for the owner to place. opts:
--   hint: the box's grey text; idle: the footer before a query (with always)
--   always: keep the list shown with an empty box (a window of its own)
--   onActive(on): the list showed or went away (the hub swaps its cards)
--   extra(words): more entries, listed first (the hub's features)
function UI.SearchPane(parent, opts)
	-- active starts false: the owner is told only of a change, never while it is still being built.
	local pane = { opts = opts or {}, rows = {}, history = {}, results = {}, active = false }
	local box = CreateFrame("EditBox", nil, parent, "SearchBoxTemplate")
	box:SetHeight(20)
	box:SetAutoFocus(false)
	if type(box.Instructions) == "table" and box.Instructions.SetText then
		box.Instructions:SetText(pane.opts.hint or "Search")
	end
	-- Hooked, not set: the template's own handler shows the clear button and the grey hint.
	box:HookScript("OnTextChanged", function()
		root.Try(nil, "search", Run, pane)
	end)
	pane.box = box

	local list = CreateFrame("Frame", nil, parent, "InsetFrameTemplate")
	list:Hide()
	pane.list = list
	list.back = UI.Button(list, "Back", 64, function()
		pane.Back()
	end)
	list.back:SetPoint("TOPLEFT", 6, -6)
	list.icon = list:CreateTexture(nil, "ARTWORK")
	list.icon:SetSize(22, 22)
	list.icon:SetPoint("LEFT", list.back, "RIGHT", 10, 0)
	list.title = UI.Text(list, "GameFontNormalLarge")
	list.title:SetPoint("LEFT", list.icon, "RIGHT", 6, 0)
	list.title:SetPoint("RIGHT", list, "RIGHT", -10, 0)
	list.title:SetWordWrap(false)
	list.footer = UI.Text(list, "GameFontDisableSmall")
	list.footer:SetPoint("BOTTOMLEFT", 8, 6)
	list.footer:SetPoint("BOTTOMRIGHT", -8, 6)
	list.footer:SetWordWrap(false)
	list.empty = UI.Empty(list, UI.ATLAS.search, 280)
	list.empty:Hide()
	list.empty.art:Hide()

	local scroll = CreateFrame("ScrollFrame", nil, list, "UIPanelScrollFrameTemplate")
	local content = CreateFrame("Frame", nil, scroll)
	content:SetSize(10, 1)
	scroll:SetScrollChild(content)
	-- The rows stretch to the list's width, so a wider window gives longer names room. Hooked: the
	-- scroll template may have its own handler.
	scroll:HookScript("OnSizeChanged", function(_, w)
		if type(w) == "number" and w > 0 then
			content:SetWidth(w)
		end
	end)
	pane.scroll, pane.content = scroll, content

	-- Opens one of a feature's pages; the current one (or the results) goes on the Back stack.
	function pane.Open(F, key)
		local ok, data = root.TryQuiet(F, "search page", F.SearchPage, key)
		if not ok or type(data) ~= "table" then
			return
		end
		if pane.page then
			pane.history[#pane.history + 1] = pane.page
		end
		pane.page = { F = F, key = key, data = data }
		Render(pane)
	end

	function pane.Back()
		local prev = table.remove(pane.history)
		if prev then
			local ok, data = root.TryQuiet(prev.F, "search page", prev.F.SearchPage, prev.key)
			prev.data = ok and type(data) == "table" and data or prev.data
		end
		pane.page = prev
		Render(pane)
	end

	-- Puts text in the box (the box's own handler runs the search).
	function pane.SetText(text)
		box:SetText(text or "")
		Run(pane) -- a client that does not fire OnTextChanged for the same text still searches
	end

	-- Redraws what is shown: the page (fresh from its feature) or the results of the same words.
	function pane.Refresh()
		if pane.page then
			local p = pane.page
			local ok, data = root.TryQuiet(p.F, "search page", p.F.SearchPage, p.key)
			if ok and type(data) == "table" then
				p.data = data
			end
			Render(pane)
		elseif pane.query then
			Run(pane)
		end
	end

	panes[#panes + 1] = pane
	SetActive(pane, false)
	Render(pane)
	return pane
end

-- Features call this when something a result shows has changed (an item's name loaded).
function root.RefreshSearch()
	for _, pane in ipairs(panes) do
		if pane.list:IsShown() then
			root.Try(nil, "search", pane.Refresh)
		end
	end
end

-- A standalone's search window. root.OpenSearch is this until the bundle's hub replaces it with its
-- own box (Core/Hub.lua); the window stays reachable as root.OpenSearchWindow for the tests.
local win

-- What the enabled features can find ("recipes and materials, dungeons, bosses and their loot").
local function SearchWhat()
	local out = {}
	for _, key in ipairs(root.featureOrder) do
		local F = root.features[key]
		if F.Search and F.enabled and not F.embedded and F.searchWhat then
			out[#out + 1] = F.searchWhat
		end
	end
	return #out > 0 and table.concat(out, ", ") or nil
end

function root.OpenSearchWindow(text)
	local what = SearchWhat()
	local hint = what and ("Search " .. what) or "Search"
	local idle = what and ("Type a word or two to find " .. what .. ".") or "Type at least two letters."
	if not win then
		win = UI.Window(root.ID.prefix .. "Search", "Search", 460, 440)
		if type(win.Inset) == "table" then
			win.Inset:Hide()
		end
		local pane = UI.SearchPane(win, { hint = hint, always = true, idle = idle })
		pane.box:SetPoint("TOPLEFT", 68, -33)
		pane.box:SetPoint("RIGHT", win, "RIGHT", -14, 0)
		pane.list:SetPoint("TOPLEFT", 8, -62)
		pane.list:SetPoint("BOTTOMRIGHT", -8, 28)
		win.pane = pane
		UI.Resizable(win, "search", 380, 300)
		win.opacity, win.opacityText = UI.OpacitySlider(win)
		win.opacity:SetPoint("BOTTOMRIGHT", -26, 5) -- clear of the resize grip
	end
	win.pane.opts.idle = idle -- a feature switched on or off since the last open changes both
	if type(win.pane.box.Instructions) == "table" and win.pane.box.Instructions.SetText then
		win.pane.box.Instructions:SetText(hint)
	end
	win:Show()
	win.pane.SetText(text)
	if win.pane.box.SetFocus then
		win.pane.box:SetFocus()
	end
end

root.OpenSearch = root.OpenSearchWindow

function root.SearchFrame()
	return win
end
