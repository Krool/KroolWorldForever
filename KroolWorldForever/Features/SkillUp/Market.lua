-- What the auction house holds of the items recipes make, and how fast a sale fades (0.63.0).
--
-- Owner, 2026-12-20: "when an item is profitable, and it has a really low craft chance, it thinks its
-- a smart thing to craft but i dont want to craft 80 poignards, it will drive the price down", then
-- "can the vendor value decay a little with each subsequent craft insted of a harsh cliff? i dont
-- nkow the market tolernace/liquidity for any particular weapon / armor etc.", "potions probably
-- have less of a problem than a 2h mace that is more specific", "we would need to decay auction
-- profit based on liquidity of an item", and "is there value in keeping track of gear data with
-- market movers even if we dont dispaly it?".
--
-- Market Movers' record leaves gear out, and the standalone KW Skill-Up Odds has no Market Movers.
-- So Skill-Up keeps its own, for the items a recipe makes (gear and stacks) only: after each full
-- scan (an empty, unfiltered browse; a search is never recorded), per day and faction, the sum and
-- count of the lowest prices and the most units listed, for MARKET_DAYS. Nothing shows it; it gives
-- each crafted item its liquidity (the units usually listed) and a usual price (gear's had none).
--
-- The fade: each result sold at auction is worth the vendor price plus the auction price's gain
-- over it, and that gain halves with every `half` more sold: twice the units usually listed, and at
-- least HALF_GEAR (gear) or HALF_STACK (stacks), which is also what it is before any full scan. Thirty
-- maces keep about two thirds of the gain, eighty about a third; a potion with 100 listed hardly
-- moves over a grind. Gentle on purpose (owner: "decay a little with each subsequent craft insted of
-- a harsh cliff"): the first try (never released) halved gear every 2 sold, and nothing looked
-- profitable; 0.63.0 halved it every 10 over the panel's 10-point batch, and an Iron Hammer at 77%
-- read 8s a point against a 15s profit (owner: "it wouldnt have that big of a drop off", "dont do it
-- over ten points, only in the planner when we know how many points to go for"). Since 0.63.1 only
-- Plan Route fades, over the crafts it makes; the panel prices each result at its auction price.

local _, root = ...
local ns = root.Feature("skillup")

ns.MARKET_DAYS = 7
ns.MARKET_FULL_MIN = 200 -- without the query hook: a browse this large is a full scan
ns.HALF_GEAR = 20 -- units sold that halve the gain, at the least: gear sells to few
ns.HALF_STACK = 100 -- ...and a stack to many
ns.HALF_LISTED = 2 -- ...or this many times the units usually listed, when more

local function Secret(v)
	return issecretvalue ~= nil and issecretvalue(v)
end

local function Num(v)
	if Secret(v) or type(v) ~= "number" or v ~= v then
		return nil
	end
	return v
end

local function Day(t)
	return math.floor(t / 86400)
end

local function Faction()
	local ok, f = pcall(UnitFactionGroup, "player")
	return ok and type(f) == "string" and f ~= "" and not Secret(f) and f or "Neutral"
end

-- <slice>.market[faction] = { at, size, days = { [day] = { scans = n, [item] = { sum, count, units } } } }
local function House(make)
	local all = ns.db.market
	if type(all) ~= "table" then
		if not make then
			return nil
		end
		all = {}
		ns.db.market = all
	end
	local h = all[Faction()]
	if type(h) ~= "table" or type(h.days) ~= "table" then
		if not make then
			return nil
		end
		h = { days = {} }
		all[Faction()] = h
	end
	return h
end

-- Every item a recipe makes (Reagent Uses' data). Built once.
local made
local function Made()
	if not made then
		made = {}
		local D = ns.LearnData()
		for _, rec in pairs(D and type(D.recipes) == "table" and D.recipes or {}) do
			local out = type(rec) == "table" and rec[4]
			if type(out) == "number" and out > 0 then
				made[out] = true
			end
		end
	end
	return made
end

local function IsFullQuery(q)
	if type(q) ~= "table" then
		return false
	end
	local text, classes, filters, lo, hi = q.searchString, q.itemClassFilters, q.filters, q.minLevel, q.maxLevel
	if Secret(text) or Secret(classes) or Secret(filters) or Secret(lo) or Secret(hi) then
		return false
	end
	return (text == nil or text == "")
		and (type(classes) ~= "table" or next(classes) == nil)
		and (type(filters) ~= "table" or next(filters) == nil)
		and (lo == nil or lo == 0)
		and (hi == nil or hi == 0)
end

-- Tells a full scan from a search by what was asked (as Market Movers does).
function ns.WatchBrowse()
	if ns.browseHooked or type(hooksecurefunc) ~= "function" then
		return
	end
	if not (type(C_AuctionHouse) == "table" and type(C_AuctionHouse.SendBrowseQuery) == "function") then
		return
	end
	ns.browseHooked = pcall(hooksecurefunc, C_AuctionHouse, "SendBrowseQuery", function(q)
		local ok, full = pcall(IsFullQuery, q)
		ns.lastBrowse = ok and full and "full" or "search"
	end)
end

-- Records the browse results when they are a full scan. Returns true when it recorded one.
function ns.RecordMarket(now)
	if ns.browseHooked and ns.lastBrowse ~= "full" then
		return false
	end
	local A = C_AuctionHouse
	if not (type(A) == "table" and type(A.GetBrowseResults) == "function") then
		return false
	end
	local okFull, full = pcall(A.HasFullBrowseResults)
	if okFull and full == false then
		return false -- still paging
	end
	local ok, list = pcall(A.GetBrowseResults)
	if not ok or type(list) ~= "table" or #list == 0 then
		return false
	end
	local h = House(true)
	if not ns.browseHooked and (#list < ns.MARKET_FULL_MIN or (Num(h.size) and #list < h.size * 0.4)) then
		return false
	end
	now = now or (type(time) == "function" and time()) or 0
	if Num(h.at) and now - h.at < 60 then
		return false -- the same scan, called back again
	end
	local want = Made()
	local seen = {}
	for _, r in ipairs(list) do
		local key = type(r) == "table" and r.itemKey
		local id = type(key) == "table" and key.itemID
		local price, qty = type(r) == "table" and r.minPrice, type(r) == "table" and r.totalQuantity
		id, price, qty = Num(id), Num(price), Num(qty)
		if id and want[id] and price and price > 0 and qty and qty > 0 then
			local e = seen[id]
			if e then
				e.p, e.q = math.min(e.p, price), e.q + qty
			else
				seen[id] = { p = price, q = qty }
			end
		end
	end
	local today = Day(now)
	local day = h.days[today]
	if type(day) ~= "table" then
		day = {}
		h.days[today] = day
	end
	day.scans = (Num(day.scans) or 0) + 1
	for id, e in pairs(seen) do
		local d = day[id]
		if type(d) == "table" then
			d[1], d[2], d[3] = d[1] + e.p, d[2] + 1, math.max(d[3], e.q)
		else
			day[id] = { e.p, 1, e.q }
		end
	end
	h.at, h.size = now, math.max(#list, (Num(h.size) or 0) * 0.8)
	for d in pairs(h.days) do
		if type(d) ~= "number" or d <= today - ns.MARKET_DAYS then
			h.days[d] = nil
		end
	end
	if ns.lastBrowse == "full" then
		ns.lastBrowse = "recorded"
	end
	return true
end

local function Median(t)
	if #t == 0 then
		return nil
	end
	table.sort(t)
	local m = (#t + 1) / 2
	return (t[math.floor(m)] + t[math.ceil(m)]) / 2
end

-- An item a recipe makes, on this faction's house: { listed = the median of the scanned days' most
-- units listed (0 on a day it was not), usual = the median of its days' average lowest price,
-- days = days scanned }, or nil before any full scan.
function ns.MarketOf(id)
	local h = House(false)
	if not h then
		return nil
	end
	local units, prices, days = {}, {}, 0
	for _, day in pairs(h.days) do
		if type(day) == "table" and (Num(day.scans) or 0) > 0 then
			days = days + 1
			local d = day[id]
			units[#units + 1] = type(d) == "table" and Num(d[3]) or 0
			if type(d) == "table" and (Num(d[2]) or 0) > 0 then
				prices[#prices + 1] = d[1] / d[2]
			end
		end
	end
	if days == 0 then
		return nil
	end
	return { listed = Median(units), usual = Median(prices), days = days }
end

-- How many sales halve an item's gain at auction over the vendor, and its record (nil before any
-- full scan). stacks: the item stacks (potions, bars), so many buy it.
function ns.HalfLife(id, stacks)
	local m = ns.MarketOf(id)
	local floor = stacks and ns.HALF_STACK or ns.HALF_GEAR
	return math.max(floor, ns.HALF_LISTED * (m and m.listed or 0)), m
end

-- What `units` results bring in all, the first after `offset` already sold: each at sell (the
-- vendor's price) plus the auction's gain over it, halving every `half` sold. ah at or under sell
-- (or nil): the vendor price for all.
function ns.DecayTotal(sell, ah, units, half, offset)
	sell = math.max(0, Num(sell) or 0)
	units = math.max(0, Num(units) or 0)
	ah = Num(ah)
	if not ah or ah <= sell or units == 0 then
		return units * sell
	end
	local d = 0.5 ^ (1 / math.max(Num(half) or 1, 0.01))
	return units * sell + (ah - sell) * d ^ (Num(offset) or 0) * (1 - d ^ units) / (1 - d)
end
