-- The Krool World hub (/kw, the minimap addon button): one card per feature with its icon, what it
-- is doing right now, an on/off switch, and the way in (its own window when it has one, and its
-- settings page). Features describe themselves for it with ns.icon, ns.blurb and ns.HubStatus().
-- Built on first open, never at file scope.
--
-- Since 0.37.0 (owner, 2026-12-07) a search box sits above the cards (Core/Search.lua): two letters
-- or more swap the cards for what matches, the features first, then what the features find
-- (Reagent Uses: recipes and materials). Clearing the box brings the cards back. The window also
-- resizes from its bottom-right corner; the cards stretch with it and the list scrolls when they do
-- not all fit.

local _, root = ...
local UI = root.UI

local W, CARD_H, GAP, TOP = 470, 62, 6, -32
local SCROLLBAR = 24 -- extra width for UIPanelScrollFrameTemplate's bar, which sits right of the list
local BOTTOM = 66 -- the two button rows under the cards
local CARD_TEXT = 246 -- a card's width less its blurb's: the icon on the left, the switch and buttons on the right
local MIN_H = -TOP + 30 + 2 * (CARD_H + GAP) + BOTTOM -- two cards at least
local hub -- built on first open
local feedback -- the copy-link window, built on first open

-- The feedback page; ?for= preselects this addon. WoW addons cannot open a browser or make a request,
-- so the window holds the link for the player to copy.
local FEEDBACK_URL = "https://krool.github.io/feedback.html?for=kw-forever"
root.FEEDBACK_URL = FEEDBACK_URL

-- How many cards fit a screen `screenHeight` UI units tall (768 at the default UI scale), leaving
-- the hub's own top and bottom (128: two button rows) and a 40 unit margin. At least three.
function root.HubRows(screenHeight)
	if type(screenHeight) ~= "number" or screenHeight <= 0 then
		screenHeight = 768
	end
	return math.max(3, math.floor((screenHeight - 40 - 128) / (CARD_H + GAP)))
end

local Version = root.Version

local function StatusText(F)
	if not F.db.enabled then
		return "|cff888888Off|r"
	end
	if F.HubStatus then
		local ok, text = root.TryQuiet(F, "hub status", F.HubStatus)
		if ok and text then
			return text
		end
	end
	return ""
end

-- The way into a feature: its own window when it has one (and is on), else its settings page.
-- The hub steps aside quietly: the window that opens makes the sound.
local function Enter(F)
	UI.HandOff(hub)
	if F.OnOpen and F.enabled then
		F.OnOpen()
	else
		root.OpenSettings(F)
	end
end

local function Settings(F)
	UI.HandOff(hub)
	root.OpenSettings(F)
end

local Refresh -- forward

local ON_COLOR, OFF_COLOR = { 0.2, 1, 0.6 }, { 0.45, 0.45, 0.45 }

local function Card(parent, F, i)
	local card = CreateFrame("Button", nil, parent, "InsetFrameTemplate")
	card:SetPoint("TOPLEFT", 0, -(i - 1) * (CARD_H + GAP))
	card:SetPoint("RIGHT", parent, "RIGHT") -- as wide as the list: the window resizes
	card:SetHeight(CARD_H)
	card.feature = F
	UI.Hover(card, "card")
	if card.RegisterForClicks then
		card:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	end
	card:SetScript("OnClick", UI.Safe(function(_, which)
		UI.Sound("click")
		if which == "RightButton" then
			Settings(F)
		else
			Enter(F)
		end
	end))
	UI.Tip(card, function()
		local lines = { F.description }
		if F.slash and F.slash[1] then
			lines[#lines + 1] = "|cffaaaaaaCommand: " .. F.slash[1] .. "|r"
		end
		lines[#lines + 1] = "|cff33ff99" .. ((F.OnOpen and F.enabled) and "Click to open." or "Click for its settings.") .. "|r"
		if F.OnOpen and F.enabled then
			lines[#lines + 1] = "|cffaaaaaaRight-click for its settings.|r"
		end
		return F.title or F.key, lines
	end)

	-- A thin bar down the left edge: green while the feature is on.
	card.accent = card:CreateTexture(nil, "ARTWORK")
	card.accent:SetPoint("TOPLEFT", 3, -4)
	card.accent:SetPoint("BOTTOMLEFT", 3, 4)
	card.accent:SetWidth(3)

	-- The icon sits on a dark tile, like a spell in the spellbook.
	card.iconBack = card:CreateTexture(nil, "BACKGROUND", nil, 1)
	card.iconBack:SetSize(44, 44)
	card.iconBack:SetPoint("LEFT", 9, 0)
	card.iconBack:SetColorTexture(0, 0, 0, 0.55)
	card.icon = card:CreateTexture(nil, "ARTWORK")
	card.icon:SetSize(40, 40)
	card.icon:SetPoint("CENTER", card.iconBack, "CENTER")
	UI.SetIcon(card.icon, F.icon or UI.ADDON_ICON)

	card.title = UI.Text(card, "GameFontNormalLarge")
	card.title:SetPoint("TOPLEFT", card.icon, "TOPRIGHT", 10, 0)
	card.title:SetText(F.title or F.key)
	card.blurb = UI.Text(card, "GameFontHighlightSmall")
	card.blurb:SetPoint("TOPLEFT", card.title, "BOTTOMLEFT", 0, -3)
	card.blurb:SetWidth(W - 20 - CARD_TEXT) -- Layout widens it with the window
	card.blurb:SetWordWrap(false)
	card.blurb:SetTextColor(0.8, 0.8, 0.8)
	card.blurb:SetText(F.blurb or "")
	card.status = UI.Text(card, "GameFontHighlightSmall")
	card.status:SetPoint("TOPLEFT", card.blurb, "BOTTOMLEFT", 0, -3)
	card.status:SetWidth(W - 20 - CARD_TEXT)
	card.status:SetWordWrap(false)

	-- Right side: on/off, then the way in.
	card.gear = UI.IconButton(card, 20, UI.GEAR_ICON, function()
		Settings(F)
	end)
	card.gear:SetPoint("RIGHT", -10, 0)
	UI.Tip(card.gear, function()
		return "Settings", { (F.title or F.key) .. "'s options." }
	end)
	card.action = false
	if F.OnOpen then
		card.open = UI.Button(card, "Open", 64, function()
			Enter(F)
		end)
		card.open:SetPoint("RIGHT", card.gear, "LEFT", -8, 0)
	else
		card.open = false
		if F.HubAction then
			-- A feature without a window may offer one fix-it button in the same place.
			card.action = UI.Button(card, "", 80, function()
				local a = F.HubAction()
				if a and a.fn then
					a.fn()
				end
				Refresh()
				UI.Flash(card.status)
			end)
			card.action:SetPoint("RIGHT", card.gear, "LEFT", -8, 0)
			UI.Tip(card.action, function()
				local a = F.HubAction()
				return a and a.label, a and { a.tip }
			end)
		end
	end
	card.toggle = UI.Check(card, 26, function()
		root.SetOption(F, "enabled", not F.db.enabled)
		Refresh()
		UI.Flash(card.status)
		UI.Pop(card.accent)
		UI.Toast(hub, ("%s %s"):format(F.title or F.key, F.db.enabled and "on" or "off"), F.db.enabled and "ok" or "warn")
	end)
	-- One column on every card: clear of the widest right side (gear 20 at -10, an 80-wide action
	-- button 8 left of it) plus room for the On label, whether or not this card has a button.
	card.toggle:SetPoint("RIGHT", card, "RIGHT", -(10 + 20 + 8 + 80 + 34), 0)
	card.toggle.label = UI.Text(card, "GameFontHighlightSmall")
	card.toggle.label:SetPoint("LEFT", card.toggle, "RIGHT", 0, 1)
	UI.Tip(card.toggle, function()
		return F.db.enabled and "On" or "Off", { "Turns " .. (F.title or F.key) .. " on or off. Saved for every character." }
	end)
	return card
end

-- The features whose name or blurb holds every word, for the search: a click opens one like its card.
local function FeatureMatches(words)
	local out = {}
	for _, key in ipairs(root.featureOrder) do
		local F = root.features[key]
		local hay = ((F.title or key) .. "\n" .. (F.blurb or "")):lower()
		local all = true
		for _, w in ipairs(words) do
			if not hay:find(w, 1, true) then
				all = false
				break
			end
		end
		if all then
			out[#out + 1] = {
				name = F.title or key,
				text = "|cffffd100" .. (F.title or key) .. "|r",
				right = "|cff8c8c8c" .. (F.db.enabled and "Feature" or "Feature, off") .. "|r",
				icon = F.icon or UI.ADDON_ICON,
				tip = { F.title or key, { F.description } },
				open = function()
					Enter(F)
				end,
			}
		end
	end
	return out
end

-- How many columns of cards a list `cw` wide holds (0.50.0): a new one each time another card of the
-- hub's own width (W - 20) fits beside the others, so cards never get narrower than at first.
local CARD_W = W - 20
function root.HubColumns(cw)
	if type(cw) ~= "number" then
		return 1
	end
	return math.max(1, math.floor((cw + GAP) / (CARD_W + GAP)))
end

-- Fits the cards to the window: as many columns as its width holds (root.HubColumns), each card as wide
-- as its column, and a scroll bar only when they do not all fit.
local function Layout()
	if not hub then
		return
	end
	local w, h = hub:GetWidth(), hub:GetHeight()
	w = type(w) == "number" and w > 0 and w or W
	h = type(h) == "number" and h > 0 and h or MIN_H
	local n = #hub.cards
	local room = h - (-TOP + 30) - BOTTOM
	local function Need(cols)
		return math.ceil(n / cols) * (CARD_H + GAP) - GAP
	end
	-- Columns without a scroll bar first; if the cards still do not fit, the bar takes its width.
	local cols = root.HubColumns(w - 20)
	local scrolls = Need(cols) > room + 0.5
	if scrolls then
		cols = root.HubColumns(w - 20 - SCROLLBAR)
	end
	local need = Need(cols)
	local scroll = hub.scroll
	scroll:ClearAllPoints()
	scroll:SetPoint("TOPLEFT", 10, TOP - 30)
	scroll:SetPoint("BOTTOMRIGHT", -(10 + (scrolls and SCROLLBAR or 0)), BOTTOM)
	if type(scroll.ScrollBar) == "table" then
		scroll.ScrollBar:SetShown(scrolls and not hub.searching)
	end
	if not scrolls then
		scroll:SetVerticalScroll(0)
	end
	local cw = w - 20 - (scrolls and SCROLLBAR or 0)
	hub.content:SetWidth(cw)
	hub.content:SetHeight(math.max(1, need))
	local cardW = (cw - (cols - 1) * GAP) / cols
	for i, card in ipairs(hub.cards) do
		local row, col = math.floor((i - 1) / cols), (i - 1) % cols
		card:ClearAllPoints()
		card:SetPoint("TOPLEFT", col * (cardW + GAP), -row * (CARD_H + GAP))
		card:SetWidth(cardW)
		card.blurb:SetWidth(cardW - CARD_TEXT)
		card.status:SetWidth(cardW - CARD_TEXT)
	end
	hub.columns = cols
	hub.divider:SetWidth(math.max(40, w - 84))
	hub.more:SetShown(scrolls and not hub.searching)
	hub.scrolls = scrolls
end

local function Build()
	hub = UI.Window(root.ID.prefix .. "Hub", "Krool World", W, 10)
	if type(hub.Inset) == "table" then
		hub.Inset:Hide() -- each card is its own inset
	end
	-- The cards sit in a scroll frame, so the hub never grows past the screen: with more features
	-- than fit, the list scrolls (mouse wheel or the bar). It opens a screenful tall; the player can
	-- resize it from the corner, and it keeps that size (UI.Resizable).
	local order = root.CardOrder() -- a part (Map Icons' dungeons and boats) has no card of its own
	local n = #order
	local visible = math.min(n, root.HubRows(UIParent and UIParent.GetHeight and UIParent:GetHeight()))
	hub:SetSize(n > visible and W + SCROLLBAR or W, -TOP + 30 + visible * (CARD_H + GAP) + BOTTOM)
	local scroll = CreateFrame("ScrollFrame", nil, hub, "UIPanelScrollFrameTemplate")
	local content = CreateFrame("Frame", nil, scroll)
	content:SetSize(W - 20, math.max(1, n * (CARD_H + GAP) - GAP))
	scroll:SetScrollChild(content)
	hub.scroll, hub.content, hub.visibleCards = scroll, content, visible
	hub.cards = {}
	for i, key in ipairs(order) do
		hub.cards[i] = Card(content, root.features[key], i)
	end

	-- The search box takes the line under the title; what it finds takes the cards' place.
	hub.pane = UI.SearchPane(hub, {
		hint = "Search features, recipes, materials and loot",
		extra = FeatureMatches,
		onActive = function(on)
			hub.searching = on
			scroll:SetShown(not on)
			Layout()
		end,
	})
	hub.search = hub.pane.box
	hub.search:SetPoint("TOPLEFT", 72, -34)
	hub.search:SetPoint("RIGHT", hub, "RIGHT", -16, 0)
	hub.pane.list:SetPoint("TOPLEFT", 8, TOP - 28)
	hub.pane.list:SetPoint("BOTTOMRIGHT", -8, BOTTOM - 2)
	hub.divider = UI.Divider(hub, W - 84)
	hub.divider:SetPoint("TOPLEFT", 68, -58)

	-- In the title bar, left of the close button: the footer has no room beside the cards' buttons.
	hub.feedback = UI.Button(hub, "Send Feedback", 100, function()
		root.OpenFeedback()
	end)
	hub.feedback:SetHeight(20)
	hub.feedback:SetPoint("TOPRIGHT", -28, -3)
	UI.Tip(hub.feedback, function()
		return "Send Feedback", { "Tell the developer what you think. Shows a link to copy into your browser (/kw feedback)." }
	end)

	hub.version = UI.Text(hub, "GameFontDisableSmall")
	hub.version:SetPoint("BOTTOMLEFT", 14, 10)
	local v = Version()
	hub.version:SetText(v and ("v" .. v .. "  ·  /kw") or "/kw")

	hub.settings = UI.Button(hub, "All Settings", 110, function()
		Settings(nil)
	end)
	hub.settings:SetPoint("BOTTOMRIGHT", -24, 4) -- clear of the resize grip in the corner
	hub.more = UI.Text(hub, "GameFontDisableSmall", "CENTER")
	hub.more:SetPoint("BOTTOM", 0, 10)
	hub.more:SetText(("%d features: scroll for more"):format(n))
	UI.Resizable(hub, "hub", W, MIN_H, Layout)
	UI.Tip(hub.settings, function()
		return "All Settings", { "Every feature's options on one page (Options > AddOns > Krool World Forever)." }
	end)

	-- The character roster: its window, and the opt-out for the character you are playing.
	hub.chars = UI.Button(hub, "Characters", 100, function()
		UI.HandOff(hub)
		root.OpenCharacters()
	end)
	hub.chars:SetPoint("BOTTOMLEFT", 8, 34)
	UI.Tip(hub.chars, function()
		return "Characters", { "Every character the addon has seen, and which ones the character lists include (/kw chars)." }
	end)
	hub.track = UI.Button(hub, "", 190, function()
		local key = root.CharKey()
		local on = not root.Tracked(key)
		if root.SetTracked(key, on) then
			UI.Toast(hub, on and "This character is tracked" or "This character is left out of character lists", on and "ok" or "warn")
		end
		Refresh()
	end)
	hub.track:SetPoint("LEFT", hub.chars, "RIGHT", 8, 0)
	UI.Tip(hub.track, function()
		return "Tracking", { "Untracked characters are left out of Reagent Uses, Sayge's Fortune, Loot Browser's wishlists and the Setups character list. Nothing is deleted." }
	end)
	-- Right of the character buttons, level with them.
	hub.opacity, hub.opacityText = UI.OpacitySlider(hub)
	hub.opacity:SetPoint("BOTTOMRIGHT", -26, 36)
	root.OnCharsChanged(Refresh) -- the Characters window and the slash commands change it too
end

-- Only while on screen: features call this on every bag change, and each card's HubStatus can scan
-- the bags or every auction price. OpenHub refreshes as it shows.
function Refresh()
	if not hub or not hub:IsShown() then
		return
	end
	local mine = root.CharKey()
	UI.Enable(hub.track, type(root.Chars()[mine]) == "table") -- the roster adds this character at login
	hub.track:SetText(root.Tracked(mine) and "Stop Tracking This Character" or "Track This Character")
	for _, card in ipairs(hub.cards) do
		local F = card.feature
		local on = F.db.enabled and true or false
		card.toggle:SetChecked(on)
		card.toggle.label:SetText(on and "On" or "Off")
		card.toggle.label:SetTextColor(on and ON_COLOR[1] or 0.6, on and ON_COLOR[2] or 0.6, on and ON_COLOR[3] or 0.6)
		local c = on and ON_COLOR or OFF_COLOR
		card.accent:SetColorTexture(c[1], c[2], c[3], on and 0.85 or 0.5)
		card.icon:SetDesaturated(not on)
		card.icon:SetAlpha(on and 1 or 0.6)
		card.title:SetTextColor(on and 1 or 0.6, on and 0.82 or 0.6, on and 0 or 0.6)
		card.status:SetText(StatusText(F))
		if card.open then
			card.open:SetEnabled(F.enabled and true or false)
		end
		if card.action then
			local ok, a = root.TryQuiet(F, "hub button", F.HubAction)
			a = ok and F.enabled and a or nil
			card.action:SetShown(a ~= nil)
			card.action:SetText(a and a.label or "")
		end
	end
end
root.RefreshHub = Refresh

-- Opens the hub, or closes it when it is already open.
function root.OpenHub()
	if not hub then
		Build()
	end
	if hub:IsShown() then
		hub:Hide()
	else
		hub:Show()
		Refresh()
		for i, card in ipairs(hub.cards) do
			UI.FadeIn(card, 0.04 * i) -- the cards arrive one after another
		end
	end
end

-- The bundle's search is the hub's box (Core/Search.lua's own window is for standalones): opens the
-- hub when it is closed and searches for text, or just puts the cursor in the box.
function root.OpenSearch(text)
	if not hub then
		Build()
	end
	if not hub:IsShown() then
		root.OpenHub()
	end
	if type(text) == "string" and text ~= "" then
		hub.pane.SetText(text)
	end
	if hub.search.SetFocus then
		hub.search:SetFocus()
	end
end

-- The copy-link window: the link in a read-only edit box, selected and focused. Text typed into it
-- is put back, so the link stays whole. Plain frames only: nothing here is protected, so it opens
-- in combat too.
local function BuildFeedback()
	local f = UI.Window(root.ID.prefix .. "Feedback", "Send feedback", 460, 190)
	f.intro = UI.Text(f, "GameFontHighlight")
	f.intro:SetPoint("TOPLEFT", 68, -34)
	f.intro:SetWidth(380)
	f.intro:SetJustifyH("LEFT")
	f.intro:SetText("Open this link in your browser to tell the developer what you think:")
	f.box = CreateFrame("EditBox", nil, f, "InputBoxTemplate")
	f.box:SetSize(370, 24)
	f.box:SetPoint("TOPLEFT", 74, -80)
	f.box:SetAutoFocus(false)
	f.box:SetFontObject(ChatFontNormal or GameFontHighlight)
	f.box:SetText(FEEDBACK_URL)
	f.box:SetScript("OnTextChanged", function(self)
		if self:GetText() ~= FEEDBACK_URL then
			self:SetText(FEEDBACK_URL) -- read-only: put the link back
		end
		self:HighlightText()
	end)
	f.box:SetScript("OnEscapePressed", function()
		f:Hide()
	end)
	f.box:SetScript("OnEnterPressed", function(self)
		self:HighlightText()
	end)
	f.box:SetScript("OnEditFocusGained", function(self)
		self:HighlightText()
	end)
	f.hint = UI.Text(f, "GameFontDisableSmall")
	f.hint:SetPoint("TOPLEFT", f.box, "BOTTOMLEFT", -6, -6)
	f.hint:SetText((IsMacClient and IsMacClient()) and "Press Cmd+C to copy" or "Press Ctrl+C to copy")
	f.close = UI.Button(f, "Close", 90, function()
		f:Hide()
	end)
	f.close:SetPoint("BOTTOM", 0, 14)
	-- Hidden by Escape, the Close button, /kw feedback or the X: never leave the keyboard in the box.
	f:HookScript("OnHide", function()
		f.box:ClearFocus()
	end)
	f:HookScript("OnShow", function()
		f.box:SetText(FEEDBACK_URL)
		f.box:SetFocus()
		f.box:HighlightText()
	end)
	return f
end

-- Opens the feedback window, or closes it when it is open.
function root.OpenFeedback()
	if not feedback then
		feedback = BuildFeedback()
	end
	feedback:SetShown(not feedback:IsShown())
end

function root.FeedbackFrame()
	return feedback
end

function root.HubFrame()
	return hub
end
