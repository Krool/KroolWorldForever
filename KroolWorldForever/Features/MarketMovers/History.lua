-- Market Movers' price history (0.35.0, owner 2026-12-06: "when im searchign for an item to sell or
-- buy, i want to see the price histroy graph"). When you look at one item in the auction house, to
-- buy it or to sell it, a small window docked to the house draws that item's lowest price on each
-- day Market Movers recorded (up to ns.KEEP_DAYS), over a line at its usual price.
--
-- Which item: hooks on C_AuctionHouse.SendSearchQuery and SendSellSearchQuery. Blizzard's buy and
-- sell views and Auctionator's Selling tab and buy dialog each ask the house about one item through
-- them. A new search (a browse query that is not a full scan, seen by Core's hook) means the player
-- moved on, so the graph hides. It belongs to AuctionHouseFrame and hides when the house closes.
-- An item with no recorded day gets no window (0.35.1). Read only: it never buys, bids, posts or
-- cancels.

local _, root = ...
local ns = root.Feature("movers")
local UI = root.UI

local HW, HH, GAP = 340, 156, 6
local PLOT_L, PLOT_T, PLOT_W, PLOT_H = 66, -60, 250, 58
local GREY = "|cffaaaaaa"
local frame -- built on first use

local function Secret(v)
	return issecretvalue ~= nil and issecretvalue(v) and true or false
end

-- -------------------------------------------------------------------- the data

-- The item's record for this faction's house: each day with a price, oldest first
-- ({ d, p = average lowest price, n = scans, q = most units }), the usual price (the report's:
-- the median of up to ns.LOOKBACK days before today) and how many days it rests on.
-- nil and why: "random" (random-stat gear or a pet, never recorded) or "none" (no day yet).
function ns.History(id)
	if not ns.Recorded(id) then
		return nil, "random"
	end
	local h = ns.House(ns.Faction())
	local today = ns.Day()
	local series = {}
	for d = today - ns.KEEP_DAYS + 1, today do
		local day = h.days[d]
		local e = type(day) == "table" and day[id]
		if type(e) == "table" and type(e.n) == "number" and e.n > 0 and type(e.s) == "number" and e.s > 0 then
			series[#series + 1] = { d = d, p = e.s / e.n, n = e.n, q = e.q or 0 }
		end
	end
	if #series == 0 then
		return nil, "none"
	end
	local usual, _, before = ns.Usual(h, id, today)
	return { series = series, usual = usual, usualDays = before and #before or 0, today = today }
end

-- -------------------------------------------------------------------- the window

local function NameOf(id)
	local ok, name = pcall(C_Item.GetItemNameByID, id)
	if ok and type(name) == "string" and name ~= "" then
		ns.pending[id] = nil
		return name
	end
	ns.pending[id] = true
	pcall(C_Item.RequestLoadItemDataByID, id)
	return GREY .. "Item " .. id .. "|r"
end

local function PointTip(self)
	local s = self.point
	if not (GameTooltip and s) then
		return
	end
	GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
	GameTooltip:AddLine(ns.DayText(s.d), 1, 0.82, 0)
	GameTooltip:AddDoubleLine(
		s.n == 1 and "Lowest price" or ("Lowest price, average of %d scans"):format(s.n),
		root.Money(s.p),
		1, 1, 1, 1, 1, 1
	)
	GameTooltip:AddDoubleLine("Listed", tostring(s.q), 1, 1, 1, 1, 1, 1)
	GameTooltip:Show()
end

local function Build(ah)
	frame = CreateFrame("Frame", root.ID.prefix .. "PriceHistory", ah, "ButtonFrameTemplate")
	frame:SetSize(HW, HH)
	frame:SetClampedToScreen(true)
	frame:EnableMouse(true)
	frame:SetMovable(true)
	frame:RegisterForDrag("LeftButton")
	frame:SetScript("OnDragStart", frame.StartMoving)
	frame:SetScript("OnDragStop", function(self)
		self:StopMovingOrSizing()
		local point, _, relPoint, x, y = self:GetPoint(1)
		if type(point) == "string" and type(x) == "number" and type(y) == "number" then
			ns.db.historyPos = { point, relPoint, x, y }
		end
	end)
	if ButtonFrameTemplate_HidePortrait then
		pcall(ButtonFrameTemplate_HidePortrait, frame)
	end
	if frame.SetTitle then
		frame:SetTitle("Price History")
	end
	local inset = frame.Inset
	if type(inset) == "table" and inset.ClearAllPoints then
		inset:ClearAllPoints()
		inset:SetPoint("TOPLEFT", 4, -26)
		inset:SetPoint("BOTTOMRIGHT", -6, 4)
	end
	frame.icon = frame:CreateTexture(nil, "ARTWORK")
	frame.icon:SetSize(20, 20)
	frame.icon:SetPoint("TOPLEFT", 12, -32)
	frame.name = UI.Text(frame, "GameFontNormal")
	frame.name:SetPoint("LEFT", frame.icon, "RIGHT", 6, 0)
	frame.name:SetPoint("RIGHT", frame, "RIGHT", -12, 0)
	frame.name:SetWordWrap(false)

	local plot = CreateFrame("Frame", nil, frame)
	plot:SetPoint("TOPLEFT", PLOT_L, PLOT_T)
	plot:SetSize(PLOT_W, PLOT_H)
	frame.plot = plot
	frame.hi = UI.Text(frame, "GameFontHighlightSmall", "RIGHT")
	frame.hi:SetPoint("TOPRIGHT", plot, "TOPLEFT", -6, 4)
	frame.lo = UI.Text(frame, "GameFontHighlightSmall", "RIGHT")
	frame.lo:SetPoint("BOTTOMRIGHT", plot, "BOTTOMLEFT", -6, -4)
	frame.first = UI.Text(frame, "GameFontDisableSmall")
	frame.first:SetPoint("TOPLEFT", plot, "BOTTOMLEFT", 0, -4)
	frame.last = UI.Text(frame, "GameFontDisableSmall", "RIGHT")
	frame.last:SetPoint("TOPRIGHT", plot, "BOTTOMRIGHT", 0, -4)
	frame.base = plot:CreateTexture(nil, "BORDER")
	frame.base:SetColorTexture(1, 1, 1, 0.22)
	frame.base:SetHeight(1)
	frame.baseLabel = UI.Text(plot, "GameFontDisableSmall", "LEFT")
	frame.footer = UI.Text(frame, "GameFontHighlightSmall")
	frame.footer:SetPoint("BOTTOMLEFT", 12, 10)
	frame.footer:SetPoint("BOTTOMRIGHT", -12, 10)
	frame.footer:SetWordWrap(false)
	frame.lines, frame.dots, frame.hits = {}, {}, {}
	frame:Hide()
end

local function Clear()
	for _, l in ipairs(frame.lines) do
		l:Hide()
	end
	for _, d in ipairs(frame.dots) do
		d:Hide()
	end
	for _, b in ipairs(frame.hits) do
		b:Hide()
		b.point = nil
	end
	frame.base:Hide()
	frame.baseLabel:SetText("")
	frame.hi:SetText("")
	frame.lo:SetText("")
	frame.first:SetText("")
	frame.last:SetText("")
	frame.footer:SetText("")
	frame.points = 0
end

local function Dot(i)
	local d = frame.dots[i]
	if not d then
		d = frame.plot:CreateTexture(nil, "OVERLAY")
		d:SetSize(5, 5)
		frame.dots[i] = d
	end
	return d
end

local function Hit(i)
	local b = frame.hits[i]
	if not b then
		b = CreateFrame("Button", nil, frame.plot)
		b:SetSize(14, 14)
		b:SetScript("OnEnter", function(self)
			root.TryQuiet(ns, "price history tooltip", PointTip, self)
		end)
		b:SetScript("OnLeave", function()
			if GameTooltip then
				GameTooltip:Hide()
			end
		end)
		frame.hits[i] = b
	end
	return b
end

-- Draws the item's days: x by date (the axis ends today), y between the lowest and highest of the
-- prices and the usual price. Green when the latest day is at or above usual, red below.
local function Draw(hist)
	local pts = hist.series
	local lo, hi = math.huge, 0
	for _, s in ipairs(pts) do
		lo, hi = math.min(lo, s.p), math.max(hi, s.p)
	end
	if hist.usual then
		lo, hi = math.min(lo, hist.usual), math.max(hi, hist.usual)
	end
	local span = hi - lo
	local d0, d1 = pts[1].d, math.max(hist.today, pts[#pts].d)
	local function X(d)
		return d1 > d0 and (d - d0) / (d1 - d0) * PLOT_W or PLOT_W / 2
	end
	local function Y(p)
		return span > 0 and (p - lo) / span * PLOT_H or PLOT_H / 2
	end
	local latest = pts[#pts]
	local up = not hist.usual or latest.p >= hist.usual
	local cr, cg, cb = up and 0.2 or 1, up and 1 or 0.33, up and 0.4 or 0.33
	frame.hi:SetText(ns.Coin(hi))
	frame.lo:SetText(span > 0 and ns.Coin(lo) or "")
	frame.first:SetText(ns.DayText(d0))
	frame.last:SetText(d1 > d0 and ns.DayText(d1) or "")
	if hist.usual then
		frame.base:ClearAllPoints()
		frame.base:SetPoint("BOTTOMLEFT", frame.plot, "BOTTOMLEFT", 0, Y(hist.usual))
		frame.base:SetWidth(PLOT_W)
		frame.base:Show()
		frame.baseLabel:ClearAllPoints()
		frame.baseLabel:SetPoint("BOTTOMLEFT", frame.plot, "BOTTOMRIGHT", 3, Y(hist.usual) - 5)
		frame.baseLabel:SetText("usual")
	end
	if type(frame.plot.CreateLine) == "function" then
		for i = 1, #pts - 1 do
			local l = frame.lines[i]
			if not l then
				l = frame.plot:CreateLine(nil, "ARTWORK")
				if not l then
					break
				end
				l:SetThickness(2)
				frame.lines[i] = l
			end
			l:SetColorTexture(cr, cg, cb, 0.9)
			l:SetStartPoint("BOTTOMLEFT", frame.plot, X(pts[i].d), Y(pts[i].p))
			l:SetEndPoint("BOTTOMLEFT", frame.plot, X(pts[i + 1].d), Y(pts[i + 1].p))
			l:Show()
		end
	end
	for i, s in ipairs(pts) do
		local dot = Dot(i)
		dot:ClearAllPoints()
		dot:SetPoint("CENTER", frame.plot, "BOTTOMLEFT", X(s.d), Y(s.p))
		dot:SetColorTexture(cr, cg, cb, 1)
		dot:Show()
		local b = Hit(i)
		b:ClearAllPoints()
		b:SetPoint("CENTER", frame.plot, "BOTTOMLEFT", X(s.d), Y(s.p))
		b.point = s
		b:Show()
	end
	frame.points = #pts

	local bits = {}
	if hist.usual then
		bits[#bits + 1] = ("Usual %s"):format(ns.Coin(hist.usual))
	end
	local last = ("Latest %s %s(%s)|r"):format(ns.Coin(latest.p), GREY, ns.DayText(latest.d))
	if hist.usual then
		last = last .. " " .. ns.ChangeText(latest.p / hist.usual - 1)
	end
	bits[#bits + 1] = last
	bits[#bits + 1] = ("%d listed"):format(latest.q)
	frame.footer:SetText(table.concat(bits, GREY .. "  ·  |r"))
end

-- Fills the window with the item's graph.
local function Fill(id, hist)
	frame.id = id
	frame.name:SetText(NameOf(id))
	local ok, icon = pcall(C_Item.GetItemIconByID, id)
	UI.SetIcon(frame.icon, ok and icon or 134400)
	Clear()
	Draw(hist)
end

-- How far the house's tab row (Buy, Sell, Auctions, and the tabs Auctionator adds beside them)
-- hangs below its frame, in screen pixels: down to the lowest shown tab, else Blizzard's 28 (the
-- Buy tab sits at BOTTOMLEFT y -28 in Blizzard_AuctionHouseFrame.xml). 0.36.1, owner 2026-12-06:
-- "the price history blocks the auction page tabs".
local TAB_DROP = 28
local function TabDrop(ah)
	local scale = ah:GetEffectiveScale()
	local bottom = ah:GetBottom() * scale
	local low
	local tabs = { ah.BuyTab }
	if type(ah.Tabs) == "table" then
		for _, t in ipairs(ah.Tabs) do
			tabs[#tabs + 1] = t
		end
	end
	for _, t in ipairs(tabs) do
		if type(t) == "table" and type(t.GetBottom) == "function" and t:IsShown() then
			local b = t:GetBottom()
			if type(b) == "number" then
				b = b * t:GetEffectiveScale()
				low = low and math.min(low, b) or b
			end
		end
	end
	if low and low < bottom then
		return bottom - low
	end
	return TAB_DROP * scale
end

-- Where it goes. A place the player dragged it to wins. Otherwise under the auction house's tabs
-- when there is room, else beside it on the side the Market Movers window is not on, else at the
-- right edge of the screen. Returns which, for tests.
local function Place(ah)
	frame:ClearAllPoints()
	local pos = ns.db.historyPos
	if type(pos) == "table" and type(pos[1]) == "string" and type(pos[3]) == "number" and type(pos[4]) == "number" then
		frame:SetPoint(pos[1], UIParent, type(pos[2]) == "string" and pos[2] or pos[1], pos[3], pos[4])
		return "saved"
	end
	local movers = ns.WindowShown() and ns.placed or nil
	local drop = TAB_DROP
	local ok, side = pcall(function()
		local mine = frame:GetEffectiveScale()
		local k = ah:GetEffectiveScale() / mine
		drop = TabDrop(ah) / mine
		if ah:GetBottom() * k - drop - GAP - HH >= 0 then
			return "below"
		end
		local screen = UIParent:GetWidth() * UIParent:GetEffectiveScale() / mine
		if movers ~= "right" and ah:GetRight() * k + GAP + HW <= screen then
			return "right"
		elseif movers ~= "left" and ah:GetLeft() * k - GAP - HW >= 0 then
			return "left"
		end
		return "edge"
	end)
	side = ok and side or "edge"
	if side == "below" then
		frame:SetPoint("TOPLEFT", ah, "BOTTOMLEFT", 0, -(drop + GAP))
	elseif side == "right" then
		frame:SetPoint("BOTTOMLEFT", ah, "BOTTOMRIGHT", GAP, 0)
	elseif side == "left" then
		frame:SetPoint("BOTTOMRIGHT", ah, "BOTTOMLEFT", -GAP, 0)
	else
		frame:SetPoint("BOTTOMRIGHT", UIParent, "BOTTOMRIGHT", -8, 120)
	end
	return side
end

local function HouseShown()
	local ah = AuctionHouseFrame
	return type(ah) == "table" and type(ah.IsShown) == "function" and ah:IsShown() and ah or nil
end

-- Shows the item's graph beside the open auction house. An item with no recorded day (random-stat
-- gear, or one no scan has seen) gets no window at all (owner, 2026-12-06: "the graph when searching doesnt
-- need to show when i have no data to show"), and the last item's graph goes away.
function ns.ShowHistory(id)
	if not (ns.enabled and ns.db.history and ns.HasClock()) then
		return
	end
	local ah = HouseShown()
	if not ah then
		return
	end
	local hist = ns.History(id)
	if not hist then
		ns.HideHistory()
		return
	end
	if not frame then
		Build(ah)
	end
	Fill(id, hist)
	ns.historyPlaced = Place(ah)
	frame:Show()
end

function ns.HideHistory()
	if frame then
		frame:Hide()
	end
end

-- Redraws the shown graph (a scan landed, an item name loaded, an option changed).
function ns.RefreshHistory()
	if not frame or not frame:IsShown() then
		return
	end
	local hist = ns.enabled and ns.db.history and ns.History(frame.id)
	if not hist then
		frame:Hide()
		return
	end
	Fill(frame.id, hist)
end

function ns.HistoryFrame()
	return frame
end

function ns.ResetHistoryPlace()
	ns.db.historyPos = nil
	local ah = HouseShown()
	if frame and ah then
		ns.historyPlaced = Place(ah)
	end
end

-- Watches the one-item queries: an item key with a number id shows that item.
function ns.WatchItemQueries()
	if ns.itemHooked or type(hooksecurefunc) ~= "function" or type(C_AuctionHouse) ~= "table" then
		return
	end
	local function OnItem(itemKey)
		if Secret(itemKey) or type(itemKey) ~= "table" then
			return
		end
		local id = itemKey.itemID
		if Secret(id) or type(id) ~= "number" then
			return
		end
		root.Try(ns, "price history", ns.ShowHistory, id)
	end
	local hooked = false
	for _, name in ipairs({ "SendSearchQuery", "SendSellSearchQuery" }) do
		if type(C_AuctionHouse[name]) == "function" and pcall(hooksecurefunc, C_AuctionHouse, name, OnItem) then
			hooked = true
		end
	end
	ns.itemHooked = hooked
end
