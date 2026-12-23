-- What buying a grind's worth of a material costs (0.39.0). Owner, 2026-12-07, on 0.38.0's "few
-- listed" mark: "its really not an issue of being too few listed, its like if the mithril bar is
-- usually 1g10s or whatever, someone lists one for 75s trying to get other people to list that low
-- but theres no volume to actually buy enough mithril for your craft grinding."
--
-- Auctionator's price is the single lowest listing. The full list of listings for one item is in
-- the client only after a search for that item: a click in the auction house's Buy tab, Auctionator
-- searching it, or Check Prices under the Next Skill Point panel. Every such search of a commodity
-- (COMMODITY_SEARCH_RESULTS_UPDATED) is kept here as a price ladder, cheapest first, without the
-- player's own listings, for DEPTH_HOURS. ns.BuyCost prices a number of units from it: the
-- cheapest that cover them, so one 75s bar among hundreds at 1g 10s barely moves the price of 40.
--
-- Check Prices only searches: it never buys, bids or posts (those calls are restricted anyway).
-- One search at a time, each when the auction house's throttle allows.

local _, root = ...
local ns = root.Feature("skillup")

ns.DEPTH_HOURS = 12 -- a search older than this prices nothing
local MAX_ROWS = 1000 -- result rows read from one search
local MAX_RUNGS = 60 -- prices kept per item, cheapest first
ns.CHECK_MAX = 12 -- materials one Check Prices searches
local CHECK_WAIT = 4 -- seconds to wait for one search's results before moving on
local CHECK_FRESH = 600 -- seconds: an item searched this recently is not searched again

local function Secret(v)
	return issecretvalue ~= nil and issecretvalue(v)
end

local function Num(v)
	if Secret(v) or type(v) ~= "number" then
		return nil
	end
	return v
end

local function Call(fn, ...)
	if type(fn) ~= "function" then
		return nil
	end
	local ok, a = pcall(fn, ...)
	if ok then
		return a
	end
	return nil
end

local function Now()
	return type(time) == "function" and Num(time()) or nil
end

-- The auction house is per faction (a neutral one too), like Market Movers' record.
local function Faction()
	local ok, f = pcall(UnitFactionGroup, "player")
	return ok and type(f) == "string" and f ~= "" and not Secret(f) and f or "Neutral"
end

local function Book(make)
	if type(ns.db.depth) ~= "table" then
		if not make then
			return nil
		end
		ns.db.depth = {}
	end
	local f = Faction()
	local b = ns.db.depth[f]
	if type(b) ~= "table" then
		if not make then
			return nil
		end
		b = {}
		ns.db.depth[f] = b
	end
	return b
end

local function Fresh(e, now)
	return type(e) == "table" and type(e.at) == "number" and now and now - e.at <= ns.DEPTH_HOURS * 3600
		and e.at <= now + 60 and type(e.p) == "table" and type(e.q) == "table" and #e.p > 0
end

-- Drops searches older than DEPTH_HOURS (and anything unreadable).
function ns.PruneDepth(now)
	now = now or Now()
	if not now or type(ns.db.depth) ~= "table" then
		return
	end
	for f, b in pairs(ns.db.depth) do
		if type(b) ~= "table" then
			ns.db.depth[f] = nil
		else
			for id, e in pairs(b) do
				if not Fresh(e, now) then
					b[id] = nil
				end
			end
		end
	end
end

-- Reads the client's results for a commodity search into the record. Returns true when it kept
-- something (a search with nothing to buy keeps nothing: the last ladder or Auctionator stands).
function ns.RecordDepth(itemID)
	local A = C_AuctionHouse
	local id = Num(itemID)
	local now = Now()
	if not (A and id and now) then
		return false
	end
	local n = Num(Call(A.GetNumCommoditySearchResults, id))
	if not n or n <= 0 then
		return false
	end
	local byPrice = {}
	for i = 1, math.min(n, MAX_ROWS) do
		local r = Call(A.GetCommoditySearchResultInfo, id, i)
		if type(r) == "table" then
			local price, qty = Num(r.unitPrice), Num(r.quantity)
			if price and price > 0 and qty then
				qty = qty - (Num(r.numOwnerItems) or 0) -- your own listings are not for you to buy
				if qty > 0 then
					byPrice[price] = (byPrice[price] or 0) + qty
				end
			end
		end
	end
	local prices = {}
	for p in pairs(byPrice) do
		prices[#prices + 1] = p
	end
	if #prices == 0 then
		return false
	end
	table.sort(prices)
	local e = { at = now, p = {}, q = {}, full = n <= MAX_ROWS and #prices <= MAX_RUNGS }
	if e.full and Call(A.HasFullCommoditySearchResults, id) == false then
		e.full = false -- the client holds only the first part of a long list
	end
	for i = 1, math.min(#prices, MAX_RUNGS) do
		e.p[i], e.q[i] = prices[i], byPrice[prices[i]]
	end
	Book(true)[id] = e
	return true
end

-- What `need` units cost from the latest search on this faction's house, in the last DEPTH_HOURS:
-- { each = the average copper a unit, seen = the units the search showed, short = true when that
-- was every listing and fewer than need, cheapest, at }. Units past what the search showed are
-- priced at its dearest price. nil without such a search.
function ns.BuyCost(id, need, now)
	local r = ns.BuyRange(id, 0, need, now)
	if not r then
		return nil
	end
	return { each = r.each, seen = r.seen, short = r.short, cheapest = r.cheapest, at = r.at, need = r.need }
end

-- The same for the units after the first `skip` (Plan Route buys a material for many steps: each
-- takes the next listings up, owner: "if i need 100 iron, its not 100x lowest price its sum of
-- lowest 100"): { total, each, seen, short, cheapest, at, need, vendor }, or nil without a search.
-- vendorPrice: what a vendor asks for one, when known. Listings that dear or dearer are left, and the
-- units they would have been (vendor = how many) come from the vendor.
function ns.BuyRange(id, skip, need, now, vendorPrice)
	now = now or Now()
	local b = Book(false)
	local e = b and Num(id) and b[id]
	if not Fresh(e, now) then
		return nil
	end
	need = math.max(1, math.ceil(Num(need) or 1))
	skip = math.max(0, Num(skip) or 0)
	local left, total, seen, dear = need, 0, 0, false
	for i, p in ipairs(e.p) do
		dear = dear or (vendorPrice ~= nil and p >= vendorPrice)
		local q = Num(e.q[i]) or 0
		seen = seen + q
		local past = math.min(skip, q) -- this rung's units the earlier steps took
		skip = skip - past
		q = q - past
		if left > 0 and q > 0 and not dear then
			local take = math.min(left, q)
			total, left = total + take * p, left - take
		end
	end
	local vendor
	if left > 0 and vendorPrice and (dear or e.full) then
		total, vendor, left = total + left * vendorPrice, left, 0
	elseif left > 0 then
		total = total + left * e.p[#e.p]
	end
	return { total = total, each = total / need, seen = seen, short = (left > 0 and e.full) or nil, cheapest = e.p[1], at = e.at, need = need, vendor = vendor }
end

-- -------------------------------------------------------------------- Check Prices

local ahOpen = false
local queue, current, total, done -- the check in progress: items to search, the one out, counts

function ns.AuctionOpen()
	if ahOpen then
		return true
	end
	local f = AuctionHouseFrame
	return type(f) == "table" and Call(f.IsShown, f) == true
end

function ns.Checking()
	if queue then
		return done, total
	end
	return nil
end

-- The materials to search: those of the ranked recipes, best recipe first, that are not bought
-- from a vendor and were not searched in the last CHECK_FRESH seconds. At most CHECK_MAX.
function ns.CheckList(list)
	local out, seen = {}, {}
	local b, now = Book(false), Now()
	for _, o in ipairs(type(list) == "table" and list or {}) do
		local c = type(o) == "table" and o.craft
		for _, rg in ipairs(type(c) == "table" and c.reagents or {}) do
			if rg.source ~= "vendor" and not seen[rg.id] then
				seen[rg.id] = true
				local e = b and b[rg.id]
				if not (type(e) == "table" and type(e.at) == "number" and now and now - e.at < CHECK_FRESH) then
					out[#out + 1] = rg.id
					if #out >= ns.CHECK_MAX then
						return out
					end
				end
			end
		end
	end
	return out
end

local function Commodity(id)
	local A = C_AuctionHouse
	local S = Enum and Enum.ItemCommodityStatus
	local status = Num(Call(A.GetItemCommodityStatus, id))
	return not (S and status and status == S.Item) -- unknown (not cached yet) gets a try
end

local Step

local function Finish()
	local n = done
	queue, current, total, done = nil, nil, nil, nil
	if ns.OnCheckDone then
		ns.OnCheckDone(n)
	end
end

local function Later(seconds, token)
	if C_Timer and C_Timer.After then
		C_Timer.After(seconds, function()
			if queue and current == token then
				current = nil
				Step()
			end
		end)
	end
end

Step = function()
	if not queue or current then
		return
	end
	if not ns.AuctionOpen() then
		return Finish()
	end
	local A = C_AuctionHouse
	if Call(A.IsThrottledMessageSystemReady) == false then
		-- AUCTION_HOUSE_THROTTLED_SYSTEM_READY steps again; the timer if that never comes.
		current = { wait = true }
		Later(1, current)
		return
	end
	local id = table.remove(queue, 1)
	if not id then
		return Finish()
	end
	done = done + 1
	if ns.OnCheckStep then
		ns.OnCheckStep(done, total)
	end
	local key = Commodity(id) and Call(A.MakeItemKey, id)
	local sort = Enum and Enum.AuctionHouseSortOrder and Enum.AuctionHouseSortOrder.Price or 0
	if not (key and pcall(A.SendSearchQuery, key, { { sortOrder = sort, reverseSort = false } }, false)) then
		return Step()
	end
	current = { id = id }
	Later(CHECK_WAIT, current)
end

-- Searches these items at the open auction house (Plan Route's shopping list, 0.63.0), any not
-- searched in the last CHECK_FRESH seconds, at most max. Returns how many it will search, or nil
-- and why not.
function ns.CheckItems(ids, max)
	if queue then
		return nil, "busy"
	end
	local A = C_AuctionHouse
	if not ns.AuctionOpen() or not (A and A.SendSearchQuery and A.MakeItemKey) then
		return nil, "closed"
	end
	local b, now, out = Book(false), Now(), {}
	for _, id in ipairs(type(ids) == "table" and ids or {}) do
		local e = b and b[id]
		if not (type(e) == "table" and type(e.at) == "number" and now and now - e.at < CHECK_FRESH) then
			out[#out + 1] = id
			if #out >= (max or ns.CHECK_MAX) then
				break
			end
		end
	end
	if #out == 0 then
		return 0
	end
	queue, total, done = out, #out, 0
	Step()
	return total
end

-- Searches the materials of the ranked list at the open auction house. Returns how many it will
-- search, or nil and why not.
function ns.CheckPrices(list)
	if queue then
		return nil, "busy"
	end
	if not ns.AuctionOpen() then
		return nil, "closed"
	end
	local A = C_AuctionHouse
	if not (A and A.SendSearchQuery and A.MakeItemKey) then
		return nil, "closed"
	end
	local ids = ns.CheckList(list)
	if #ids == 0 then
		return 0
	end
	queue, total, done = ids, #ids, 0
	Step()
	return total
end

local function OnResults(_, itemID)
	local id = Num(itemID)
	if not id or not ns.RecordDepth(id) then
		return
	end
	if queue then
		if type(current) == "table" and current.id == id then
			current = nil
			Step()
		end
	elseif ns.QueueRefresh then
		ns.QueueRefresh() -- the player's own search: re-price the panel if it is up
	end
end

function ns.LoadDepth()
	ns.PruneDepth()
	ns:RegisterEvent("AUCTION_HOUSE_SHOW", function()
		ahOpen = true
		if ns.UpdateCheckButton then
			ns.UpdateCheckButton()
		end
	end)
	ns:RegisterEvent("AUCTION_HOUSE_CLOSED", function()
		ahOpen = false
		if queue then
			Finish()
		end
		if ns.UpdateCheckButton then
			ns.UpdateCheckButton()
		end
	end)
	ns:RegisterEvent("COMMODITY_SEARCH_RESULTS_UPDATED", OnResults)
	ns:RegisterEvent("COMMODITY_SEARCH_RESULTS_ADDED", OnResults)
	ns:RegisterEvent("AUCTION_HOUSE_THROTTLED_SYSTEM_READY", function()
		if queue and type(current) == "table" and current.wait then
			current = nil
			Step()
		end
	end)
end
