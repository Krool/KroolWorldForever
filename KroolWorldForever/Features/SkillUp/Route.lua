-- Skill-Up Odds: the route (0.62.0). Owner, 2026-12-20: "how hard would it be to look at the best
-- expected route to max a profession right now, what youd be crafting, etc. like a button available on
-- the crafting cost menu", then "maybe break it up into 75 point chunks", "base on points remaining,
-- not a 0-300", "just use last snapshot of prices", "price the other things as being bought unless they
-- are crafted in the process of the leveling", "have a checklist?", for Mining "what it would cost to
-- buy mining points at the proper times", and "a blurb about trainers would be reasonable".
--
-- The plan: each skill point from yours to 300 is a stop, and a recipe carries you to the next at what
-- a craft costs (ns.CraftCost: the panel's own price, the materials bought at your saved prices, the
-- result sold) over the chance it gives the point (the panel's odds). The cheapest way through
-- (ns.SolveRoute, a shortest path) is the route. A recipe you do not know adds what learning it costs
-- (its trainer fee or recipe price, Trainers.lua) where the route takes it up. The route is then cut
-- into parts of 75 points from your skill, each with its trainer visits, its crafts in order and what
-- to buy, materials the route crafts itself taken from those crafts instead of bought. Advice only: it
-- buys, learns and crafts nothing.

local _, root = ...
local ns = root.Feature("skillup")
local UI = root.UI

local Num, Call = ns.Num, ns.Call

ns.ROUTE_PART = 75 -- points a part
ns.ROUTE_TOP = 300 -- Artisan's cap
ns.ROUTE_CHECK_MAX = 20 -- materials a route's Check Prices searches
ns.ROUTE_ROUNDS = 5 -- times a route is priced for its own crafts
local BIG = 1e9 -- copper a point for a recipe with no price: taken only where no priced recipe gives one
local GAP = 1e12 -- a point no recipe gives (Mining past its smelts): taken only where nothing else does
local MINING = 186
-- Herbalism, Fishing, Skinning: no recipes to route (owner: "this is about crafting professions").
local NOT_ROUTED = { [182] = true, [356] = true, [393] = true }

local function Secret(v)
	return issecretvalue ~= nil and issecretvalue(v)
end

local function Grey(text)
	return "|cffaaaaaa" .. text .. "|r"
end

local function Blue(text)
	return "|cff7fbfff" .. text .. "|r"
end

local function Money(copper)
	if copper < 0 then
		return "|cff33ff99+" .. root.Money(-copper) .. "|r" -- the route sells for more than it costs
	end
	return root.Money(copper)
end

-- Whether a profession line has a route: one with recipes, trained in ranks to 300.
function ns.Routable(line)
	local T = ns.Trainers
	return line ~= nil and not NOT_ROUTED[line] and ns.Data and ns.Data.lines[line] ~= nil and T and T.ranks and T.ranks[line] ~= nil
		or false
end

-- -------------------------------------------------------------------- the recipes

-- How the route may learn a recipe you do not know, and what that costs: from a trainer (its fee,
-- never limited), from a vendor (option routeVendor, its recipe item's price) or at the auction house
-- (option routeAuction, its recipe item's price at Auctionator's last scan), a bought one only up to
-- option routeMax gold (owner, 2026-12-20: "we will need toggles about buying recipes and threshold
-- willing to pay for a recipe"). The cheapest way: how ("T", "V" or "A"), cost (nil when not known),
-- item (the recipe item bought at auction). nil when there is none.
local function LearnWay(id, src, itemsOf, sideOnly)
	local C = ns.Trainers and ns.Trainers.costs or {}
	local max = (Num(ns.db.routeMax) or 10) * 10000
	local ways = {}
	if src:find("T", 1, true) then
		ways[#ways + 1] = { how = "T", cost = C.fee and C.fee[id] or nil }
	end
	if ns.db.routeVendor ~= false and src:find("V", 1, true) and not sideOnly then
		local cost = C.buy and C.buy[id] or nil
		if not cost or cost <= max then
			ways[#ways + 1] = { how = "V", cost = cost }
		end
	end
	if ns.db.routeAuction == true then
		for _, item in ipairs(itemsOf[id] or {}) do
			local q = not ns.RecipeBound(item) and ns.AuctionOf(item) -- a bound one is never listed
			local cost = q and Num(q.price)
			if cost and cost <= max then
				ways[#ways + 1] = { how = "A", cost = cost, item = item }
			end
		end
	end
	local best
	for _, w in ipairs(ways) do
		if not best or (w.cost or 0) < (best.cost or 0) then
			best = w
		end
	end
	return best
end

local function SpellName(id)
	local name = C_Spell and Call(C_Spell.GetSpellName, id)
	if type(name) == "string" and name ~= "" and not Secret(name) then
		return name
	end
	return nil
end

-- A candidate's net a craft from its CraftCost: a material with no price that another candidate
-- makes is priced at what making it costs.
local function NetOf(c, makes)
	c.net, c.crafted = nil, nil
	local k = c.craft
	if not k then
		return
	end
	if k.net then
		c.net = k.net
	elseif k.missing then
		local cost = 0
		for _, rg in ipairs(k.reagents) do
			local unit = rg.unit or makes[rg.id]
			if not unit then
				cost = nil
				break
			end
			cost = cost + rg.qty * unit
		end
		if cost then
			c.net, c.crafted = cost - (k.resale or 0), true
		end
	end
end

-- Prices a candidate again for the crafts the route gives it: materials for them, and the results
-- fading as that many are sold (Market.lua).
local function Reprice(c, makes, crafts)
	local k = ns.CraftCost(c.id, not c.known, nil, crafts, crafts)
	if k then
		c.craft = k
		NetOf(c, makes)
	end
end

-- The recipes a route may use: the ones you know, and the ones a trainer or vendor of your side
-- teaches (drops, quests and fishing are left out: nothing says when you would have one). Each is
-- { id, r, known, from (the skill it can be used from), src, fee, name, icon, craft, net }.
local function Candidates(prof)
	local T = C_TradeSkillUI
	local list, known = {}, {}
	for id in pairs(ns.Data.lines[prof.line].recipes) do
		local info = T and Call(T.GetRecipeInfo, id)
		if type(info) == "table" and info.learned == true then
			known[id] = true
			local r = ns.Recipe(id)
			if r and not info.disabled then
				local name = info.name
				list[#list + 1] = {
					id = id,
					r = r,
					known = true,
					from = 0,
					name = type(name) == "string" and not Secret(name) and name or nil,
					icon = Num(info.icon),
				}
			end
		end
	end
	local D = ns.LearnData()
	local itemsOf = {} -- recipe -> the recipe items that teach it
	for item, rid in pairs(D and type(D.teaches) == "table" and D.teaches or {}) do
		local t = itemsOf[rid] or {}
		t[#t + 1] = item
		itemsOf[rid] = t
	end
	for id, rec in pairs(D and D.recipes or {}) do
		if type(rec) == "table" and rec[1] == prof.line and not known[id] and ns.Recipe(id) then
			local learn, src = ns.LearnAt(id)
			if learn and not (ns.CannotLearn and ns.CannotLearn(id)) then
				if not src:find("V", 1, true) and ns.HasSellers and ns.HasSellers(id) then
					src = "V" .. src:gsub("R", "") -- QuestieDB names a vendor (as the panel's tag does)
				end
				local sideOnly = src:find("V", 1, true) and ns.OtherSideSells and ns.OtherSideSells(id) or false
				local way = LearnWay(id, src, itemsOf, sideOnly)
				if way then
					local made = type(rec[4]) == "number" and rec[4] > 0 and rec[4] or nil
					list[#list + 1] = {
						id = id,
						r = ns.Recipe(id),
						known = false,
						from = learn,
						src = way.how,
						item = way.item,
						fee = way.cost,
						name = SpellName(id) or (made and ns.ItemName(made)) or nil,
						icon = made and C_Item and Num(Call(C_Item.GetItemIconByID, made)) or nil,
					}
				end
			end
		end
	end
	-- Prices: the panel's own craft cost. A material with no price that another of these recipes
	-- makes is priced at what making it costs.
	local makes = {}
	for _, c in ipairs(list) do
		c.craft = ns.CraftCost(c.id, not c.known)
		local k = c.craft
		if k and k.out and k.cost and (k.outQty or 0) > 0 then
			local each = k.cost / k.outQty
			if not makes[k.out] or each < makes[k.out] then
				makes[k.out] = each
			end
		end
	end
	for _, c in ipairs(list) do
		local k = c.craft
		if k then
			NetOf(c, makes)
			if not c.name and k.out then
				c.name = ns.ItemName(k.out)
			end
			if not c.icon and k.out and C_Item then
				c.icon = Num(Call(C_Item.GetItemIconByID, k.out))
			end
		end
		c.name = c.name or ("recipe " .. c.id)
	end
	return list, makes
end

-- The chance a craft gives a point at a skill, as the panel's odds have it. Each is worked out once a
-- plan: the solver asks for every recipe at every point, once a round.
local function Chancer()
	local k = ns.Scale().k or 1
	local o = ns.Odds({ y = 1, g = 2 }, 0, "orange")
	local orange = Num(o.perCraft) or 1
	local function Chance(r, x)
		local band = ns.Band(x, r)
		if band == "grey" then
			return 0
		elseif band == "orange" then
			return orange
		end
		local curve = ns.Curve(x, r)
		return curve and math.min(1, k * curve) or 0
	end
	local known = {}
	return function(r, x)
		local at = known[r]
		if not at then
			at = {}
			known[r] = at
		end
		if at[x] == nil then
			at[x] = Chance(r, x)
		end
		return at[x]
	end
end

-- -------------------------------------------------------------------- the cheapest way through

-- For each point from `from` to top - 1, the candidate that takes it: pick[s] = index into cands.
-- cands: { r, from, net (copper a craft, nil when unpriced), fee (learning it, nil when known), gap }.
-- chance(r, skill) gives the odds; off is added to the skill they are read at (a racial bonus). A
-- leg of one recipe costs net / chance a point; taking up another recipe costs its fee and one more
-- point's worth, so the route does not hop between two that run close. A recipe with no price counts
-- BIG a point, and the gap (a point no recipe gives) GAP: each is taken only where nothing better is.
function ns.SolveRoute(cands, from, top, off, chance)
	local enter, bestAt, cont, best = {}, {}, {}, 0
	off = off or 0
	for s = from, top - 1 do
		local x = s + off
		local came, nextCont, nb, ni = {}, {}, math.huge, nil
		for i, c in ipairs(cands) do
			local per
			if c.gap then
				per = GAP
			elseif s >= (c.from or 0) then
				local p = chance(c.r, x)
				if p and p > 0 then
					per = (c.net or BIG) / p
				end
			end
			if per then
				local stay = cont[i]
				local come = best + (c.fee or 0) + math.max(per, 0) + 1
				local v
				if stay and stay <= come then
					v = stay
				else
					v, came[i] = come, true
				end
				v = v + per
				nextCont[i] = v
				if v < nb then
					nb, ni = v, i
				end
			end
		end
		cont, best = nextCont, nb
		enter[s], bestAt[s] = came, ni
	end
	local pick = {}
	local i = bestAt[top - 1]
	for s = top - 1, from, -1 do
		pick[s] = i
		if s > from and i and enter[s][i] then
			i = bestAt[s - 1]
		end
	end
	return pick
end

-- What a whole pick costs at the prices its recipes have now: each point's net over its chance, and
-- each recipe's fee once.
local function PickCost(cands, pick, from, top, off, chance)
	local cost, paid = 0, {}
	for s = from, top - 1 do
		local c = cands[pick[s]]
		if not c or c.gap then
			cost = cost + GAP
		else
			local p = chance(c.r, s + off)
			cost = cost + (p and p > 0 and (c.net or BIG) / p or GAP)
			if not paid[c] then
				paid[c] = true
				cost = cost + (c.fee or 0)
			end
		end
	end
	return cost
end

-- The crafts a pick gives each of its recipes: candidate -> how many.
local function PickCrafts(cands, pick, from, top, off, chance)
	local crafts = {}
	for s = from, top - 1 do
		local c = cands[pick[s]]
		if c and not c.gap then
			local p = chance(c.r, s + off)
			if p and p > 0 then
				crafts[c] = (crafts[c] or 0) + 1 / p
			end
		end
	end
	for c, n in pairs(crafts) do
		crafts[c] = math.max(1, math.ceil(n - 1e-6))
	end
	return crafts
end

-- The cheapest way with each recipe priced for the crafts it does (0.68.2). Solve, price each recipe
-- the route uses for those crafts and solve again: materials for 80 crafts cost more than for 10, and
-- 80 results sell for less each (Market.lua), so a profitable recipe with poor odds stops looking like
-- a bargain (owner: "i dont want to craft 80 poignards, it will drive the price down"). Only the
-- recipes a round used carry their real price, so a later round can move to one that merely has not
-- been priced yet and is worse: every round's route is costed at its own prices, and the cheapest is
-- the one kept. reprice(c, crafts) prices a candidate for that many crafts.
function ns.SettleRoute(cands, from, top, off, chance, reprice)
	local function Price(crafts)
		local changed = false
		for c, n in pairs(crafts) do
			if c.craftsFor ~= n then
				c.craftsFor, changed = n, true
				reprice(c, n)
			end
		end
		return changed
	end
	local best, bestCost, bestCrafts
	local pick = ns.SolveRoute(cands, from, top, off, chance)
	for round = 1, ns.ROUTE_ROUNDS do
		local crafts = PickCrafts(cands, pick, from, top, off, chance)
		local changed = Price(crafts)
		local cost = PickCost(cands, pick, from, top, off, chance)
		if not bestCost or cost < bestCost then
			best, bestCost, bestCrafts = pick, cost, crafts
		end
		if not changed or round == ns.ROUTE_ROUNDS then
			break
		end
		pick = ns.SolveRoute(cands, from, top, off, chance)
	end
	Price(bestCrafts) -- a later round may have priced its recipes for another count
	return best
end

-- -------------------------------------------------------------------- the plan

-- Results a plan valued at nothing because the client had not loaded them (0.68.2): the ids it waits
-- for, and those the client has answered for this session, so none is waited for twice.
local waitFor, answered = {}, {}

-- The rank a cap leads to: its name and the lowest level a teacher of it asks.
local function RankAt(line, cap, profName)
	local rank = ns.NextRank(line, cap)
	if type(rank) ~= "table" then
		return nil
	end
	local level
	for _, src in ipairs(rank) do
		if type(src) == "table" and type(src[3]) == "number" and src[3] > 0 and (not level or src[3] < level) then
			level = src[3]
		end
	end
	return { name = ns.RankName(rank, profName), level = level }
end

-- A plan for the open profession, from your skill to 300 at your saved prices: { line, name, from,
-- top, at, total, unpriced, loading (a result was not loaded, so it counts for nothing), parts =
-- { { from, to, cost, unpriced, steps, buy } } }, nil and the ids not loaded. nil and why when there
-- is none.
function ns.PlanRoute(prof, top)
	prof = prof or ns.OpenProfession()
	if not (prof and prof.lvl) then
		return nil, "Open a crafting profession's window first."
	end
	if not ns.Routable(prof.line) then
		return nil, "There is no route for this profession: it has no recipes trained in ranks to 300."
	end
	local from = prof.lvl
	top = math.min(ns.ROUTE_TOP, math.floor(Num(top) or ns.RouteEnd(prof.line, from)))
	if from >= ns.ROUTE_TOP then
		return nil, "At " .. ns.ROUTE_TOP .. ": nothing left to plan."
	end
	if top <= from then
		top = math.min(ns.ROUTE_TOP, from + ns.ROUTE_PART)
	end
	local cands, makes = Candidates(prof)
	cands[#cands + 1] = { gap = true, from = 0 }
	local chance = Chancer()
	local off = ns.UnknownSkill(prof) - prof.lvl
	-- Results not loaded yet count for nothing: noted, so the plan is made again once they are here.
	local loading
	for _, c in ipairs(cands) do
		local id = c.craft and c.craft.loading
		if id and not answered[id] then
			loading = loading or {}
			loading[id] = true
		end
	end
	local pick = ns.SettleRoute(cands, from, top, off, chance, function(c, n)
		Reprice(c, makes, n)
	end)

	-- Legs: one recipe over a run of points, cut where a part ends and where a rank must be trained.
	local cap = Num(prof.max) or 0
	local function Trains(s)
		return cap > 0 and s >= cap and s % ns.ROUTE_PART == 0
	end
	local legs = {}
	for s = from, top - 1 do
		local i = pick[s]
		local c = cands[i]
		local last = legs[#legs]
		local cut = s ~= from and ((s - from) % ns.ROUTE_PART == 0 or Trains(s))
		if not (last and last.c == c and not cut) then
			last = { c = c, from = s, to = s, crafts = 0, part = math.floor((s - from) / ns.ROUTE_PART) + 1 }
			legs[#legs + 1] = last
		end
		last.to = s + 1
		if not c.gap then
			local p = chance(c.r, s + off)
			last.crafts = last.crafts + 1 / p
			last.pFrom = last.pFrom or p
			last.pTo = p
		end
	end

	-- Materials, in the order the route crafts: what an earlier craft made is used before buying,
	-- and what is bought is priced along the auction's listings, cheapest first, across the whole
	-- route (owner: "if i need 100 iron, its not 100x lowest price its sum of lowest 100"): the
	-- latest search's ladder (Depth.lua) where there is one, else the saved price for every unit.
	local stock = {} -- item -> { { leg, left } }
	local bought = {} -- item -> units bought at auction so far (a vendor's never run out)
	for _, leg in ipairs(legs) do
		local c, k = leg.c, leg.c.craft
		if not c.gap then
			leg.n = math.max(1, math.ceil(leg.crafts - 1e-6))
			leg.buy, leg.own, leg.keep, leg.spend = {}, {}, {}, 0
			leg.priced = c.net ~= nil
			for _, rg in ipairs(k and k.reagents or {}) do
				local need = rg.qty * leg.n
				for _, lot in ipairs(stock[rg.id] or {}) do
					if need <= 0 then
						break
					end
					local take = math.min(lot.left, need)
					if take > 0 then
						lot.left, need = lot.left - take, need - take
						lot.leg.keep[rg.id] = (lot.leg.keep[rg.id] or 0) + take
						leg.own[rg.id] = (leg.own[rg.id] or 0) + take
					end
				end
				if need > 0 then
					local b = { id = rg.id, units = need, source = rg.source }
					local vendorPrice = ns.db.vendor and Num(ns.db.vendor[rg.id]) or nil
					local range = rg.source ~= "vendor" and ns.BuyRange(rg.id, bought[rg.id] or 0, need, nil, vendorPrice) or nil
					if range then
						b.cost, b.checked, b.short, b.at = range.total, true, range.short, range.at
						b.vend = range.vendor
						if b.vend == need then
							b.source, b.checked, b.at = "vendor", nil, nil
						end
					elseif rg.source == "vendor" then
						b.cost, b.vend = need * rg.unit, need
					else
						local unit = rg.unit
						if not unit and makes[rg.id] then
							unit, b.source = makes[rg.id], "craft"
						end
						if unit then
							b.cost = need * unit
						end
					end
					bought[rg.id] = (bought[rg.id] or 0) + need - (b.vend or 0)
					leg.buy[#leg.buy + 1] = b
					if b.cost then
						leg.spend = leg.spend + b.cost
					else
						leg.missing = leg.missing or ns.ItemName(rg.id)
					end
				end
			end
			if k and k.out and (k.outQty or 0) > 0 then
				leg.made = math.floor(leg.n * k.outQty + 1e-6)
				stock[k.out] = stock[k.out] or {}
				table.insert(stock[k.out], { leg = leg, left = leg.made })
			end
			if leg.missing then
				leg.priced = false
			end
		end
	end

	-- What the results bring, now that later steps have taken what they use: the vendor's price at
	-- once, and at auction the gain over it, fading with each one more sold across the route.
	local sold = {} -- item -> units sold so far
	for _, leg in ipairs(legs) do
		leg.vendor, leg.ah = 0, 0
		local k = leg.c.craft
		if leg.made and k and k.out and (k.outQty or 0) > 0 then
			local kept = 0
			for _, n in pairs(leg.keep or {}) do
				kept = kept + n
			end
			local units = math.max(0, leg.made - kept)
			if units > 0 then
				if k.resaleSource == "ah" and k.resaleFirst then
					local total = ns.DecayTotal(k.resaleSell, k.resaleFirst, units, k.resaleHalf, sold[k.out] or 0)
					leg.vendor = units * (k.resaleSell or 0)
					leg.ah = total - leg.vendor
				elseif k.resaleSource == "ah" then
					leg.ah = units * (k.resale or 0) / k.outQty
				else
					leg.vendor = units * (k.resale or 0) / k.outQty
				end
				sold[k.out] = (sold[k.out] or 0) + units
			end
		end
	end

	-- Parts: the trainer's visits, the shopping list and the steps in order. Money adds up: a part
	-- spends its shopping list and its fees, and its net is its crafts' nets less its fees.
	local plan = { v = 2, line = prof.line, name = prof.name, from = from, top = top, at = Num(time and time()) or 0, parts = {}, spend = 0, vendor = 0, ah = 0, fees = 0 }
	local learned = {}
	local function Part(n)
		local p = plan.parts[n]
		if not p then
			local a = from + (n - 1) * ns.ROUTE_PART
			p = { from = a, to = math.min(top, a + ns.ROUTE_PART), steps = {}, buy = {}, fees = 0, trainer = {}, own = {}, spend = 0, vendor = 0, ah = 0 }
			plan.parts[n] = p
		end
		return p
	end
	local trained = {}
	for _, leg in ipairs(legs) do
		local p = Part(leg.part)
		if Trains(leg.from) and not trained[leg.from] then
			trained[leg.from] = true
			local rank = RankAt(prof.line, leg.from, prof.name)
			local name = rank and rank.name or ("the rank after " .. leg.from)
			p.steps[#p.steps + 1] = { kind = "train", at = leg.from, name = name, level = rank and rank.level }
			p.trainer[#p.trainer + 1] = name
		end
		local c = leg.c
		if c.gap then
			p.steps[#p.steps + 1] = { kind = "gap", from = leg.from, to = leg.to, mining = prof.line == MINING }
		else
			if not c.known and not learned[c.id] then
				learned[c.id] = true
				p.steps[#p.steps + 1] = { kind = "learn", id = c.id, name = c.name, icon = c.icon, src = c.src, item = c.item, fee = c.fee, at = math.max(c.from, leg.from) }
				if c.fee then
					p.fees, p.spend = p.fees + c.fee, p.spend + c.fee
				elseif c.src ~= "T" then
					p.unpriced = true
				end
				if c.src == "T" then
					p.trainer[#p.trainer + 1] = c.name
				end
			end
			local keep, own = 0, 0
			for _, n in pairs(leg.keep) do
				keep = keep + n
			end
			for _, n in pairs(leg.own) do
				own = own + n
			end
			p.steps[#p.steps + 1] = {
				kind = "craft",
				id = c.id,
				known = c.known,
				name = c.name,
				icon = c.icon,
				from = leg.from,
				to = leg.to,
				n = leg.n,
				crafts = leg.crafts,
				pFrom = leg.pFrom,
				pTo = leg.pTo,
				spend = leg.spend,
				vendor = leg.vendor > 0 and leg.vendor or nil,
				ah = leg.ah > 0 and leg.ah or nil,
				net = leg.priced and (leg.vendor + leg.ah - leg.spend) or nil,
				half = c.craft and c.craft.resaleHalf,
				listed = c.craft and c.craft.resaleListed,
				missing = leg.missing,
				out = c.craft and c.craft.out,
				made = leg.made,
				keep = keep > 0 and keep or nil,
				own = own > 0 and own or nil,
			}
			if not leg.priced then
				p.unpriced = true
			end
			p.spend, p.vendor, p.ah = p.spend + leg.spend, p.vendor + leg.vendor, p.ah + leg.ah
			for _, b in ipairs(leg.buy) do
				local row
				for _, x in ipairs(p.buy) do
					if x.id == b.id then
						row = x
						break
					end
				end
				if not row then
					row = { id = b.id, units = 0, cost = 0, source = b.source, checked = true, own = 0 }
					p.buy[#p.buy + 1] = row
				end
				row.units = row.units + b.units
				row.cost = row.cost and b.cost and (row.cost + b.cost) or nil
				-- Steps that share a material can buy it in different places: the vendor's part is
				-- counted apart, and the row is a vendor's only when all of it is.
				if b.source ~= "vendor" then
					row.source = b.source
					row.checked = row.checked and b.checked or false
				end
				row.vend = b.vend and (row.vend or 0) + b.vend or row.vend
				row.short = row.short or b.short
				row.at = b.at or row.at
			end
			for id, n in pairs(leg.own) do
				p.own[id] = (p.own[id] or 0) + n
			end
		end
	end
	for _, p in ipairs(plan.parts) do
		for _, x in ipairs(p.buy) do
			x.own = p.own[x.id] or 0
			if x.source == "vendor" then
				x.checked = false -- no listing was needed
			end
		end
		table.sort(p.buy, function(a, b)
			local ca, cb = a.cost or 0, b.cost or 0
			if ca ~= cb then
				return ca > cb
			end
			return a.id < b.id
		end)
		p.net = p.vendor + p.ah - p.spend
		plan.spend, plan.vendor, plan.ah, plan.fees = plan.spend + p.spend, plan.vendor + p.vendor, plan.ah + p.ah, plan.fees + p.fees
		plan.unpriced = plan.unpriced or p.unpriced
	end
	plan.net = plan.vendor + plan.ah - plan.spend
	plan.loading = loading and true or nil
	return plan, nil, loading
end

-- -------------------------------------------------------------------- saved plans

-- <slice>.routes[character][line] = the plan and its ticks, kept until the next Re-plan.
local function Routes()
	ns.db.routes = type(ns.db.routes) == "table" and ns.db.routes or {}
	local key = root.CharKey() or "?"
	ns.db.routes[key] = type(ns.db.routes[key]) == "table" and ns.db.routes[key] or {}
	return ns.db.routes[key]
end

function ns.SavedRoute(line)
	local r = line and Routes()[line]
	return type(r) == "table" and r.v == 2 and r or nil
end

-- The skill to plan to (owner, 2026-12-20: "id like a slider i can drag to pick what level i want to
-- end at instead of showing the up to 300. i cant afford that"): kept per character and profession;
-- the next 75 points until one is picked. Always above the skill.
function ns.RouteEnd(line, from)
	local ends = type(Routes().ends) == "table" and Routes().ends or {}
	local v = Num(ends[line])
	from = Num(from) or 0
	if v and v > from then
		return math.min(ns.ROUTE_TOP, v)
	end
	return math.min(ns.ROUTE_TOP, from + ns.ROUTE_PART)
end

function ns.SetRouteEnd(line, v)
	local r = Routes()
	r.ends = type(r.ends) == "table" and r.ends or {}
	r.ends[line] = math.min(ns.ROUTE_TOP, math.floor(v + 0.5))
end

function ns.MakeRoute(prof, top)
	local plan, why, loading = ns.PlanRoute(prof, top)
	if not plan then
		return nil, why
	end
	waitFor = loading or {}
	plan.ticks = {}
	Routes()[plan.line] = plan
	ns.db.routeLine = plan.line
	return plan
end

-- The skill and cap of a profession line now, or the plan's start when the client does not say.
local function SkillNow(line)
	local prof = ns.OpenProfession()
	if prof and prof.line == line then
		return prof.lvl, prof.max
	end
	local L = ns.Data and ns.Data.lines[line]
	local T = C_TradeSkillUI
	local info = L and T and T.GetProfessionInfoBySkillLineID and Call(T.GetProfessionInfoBySkillLineID, L.child)
	if type(info) == "table" then
		local lvl, max = Num(info.skillLevel), Num(info.maxSkillLevel)
		if lvl and lvl > 0 then
			return lvl, max
		end
	end
	return nil
end

local function Learned(id)
	local info = C_TradeSkillUI and Call(C_TradeSkillUI.GetRecipeInfo, id)
	return type(info) == "table" and info.learned == true
end

local function BagCount(id)
	local fn = C_Item and C_Item.GetItemCount
	return fn and Num(Call(fn, id, true)) or nil
end

-- Whether a step is done by itself: a craft once your skill passed it, a rank once your cap did, a
-- recipe once you know it, materials once your bags (and bank) hold them beyond what the parts before
-- still need (step.before).
function ns.StepDone(step, skill, max)
	if step.kind == "craft" or step.kind == "gap" then
		return skill ~= nil and skill >= step.to
	elseif step.kind == "train" then
		return (max ~= nil and max > step.at) or (skill ~= nil and skill > step.at)
	elseif step.kind == "learn" then
		return Learned(step.id)
	elseif step.kind == "buy" then
		-- Bought once the bags hold them, and spent once the part's crafts are done.
		if skill ~= nil and step.partTo and skill >= step.partTo then
			return true
		end
		local have = BagCount(step.id)
		return have ~= nil and have >= step.units + (step.before or 0)
	end
	return false
end

-- -------------------------------------------------------------------- the window

local frame
local W, H, ROW_H, COL_W = 540, 580, 22, 74

local VENDOR_TIP = "Lets the route take up a recipe you buy from a vendor, at the vendor's price, up to the most you "
	.. "pay for a recipe. Off: only the recipes you know and the ones trainers teach (and auction recipes when on)."
local AUCTION_TIP = "Lets the route take up a recipe that drops, or one no vendor of yours sells, when Auctionator "
	.. "has a price for its recipe item, at that price, up to the most you pay for a recipe. One listing may be all there is."
local END_TIP = "The skill to plan to. Drag it, or turn the mouse wheel over it: the route plans again when you stop, "
	.. "with the crafting window open. Kept for each profession. The numbers are averages: crafts can run over or under."
local CHECK_TIP = "Searches the auction house for the shopping list (up to 20 materials, the dearest first, any not searched in the last "
	.. "10 minutes), then plans again, pricing each along its listings: 100 bought cost the cheapest 100 listed, not 100 at the lowest price. "
	.. "Only searches; it never buys. Needs the auction house open, and your crafting window to plan again."
local MAX_TIP = "The most the route pays for a recipe item, from a vendor or at auction, in gold. A dearer one is "
	.. "left out. Trainer fees are not limited."

local function Ago(at)
	local now = Num(time and time())
	if not (now and at and at > 0) then
		return nil
	end
	local m = math.floor((now - at) / 60)
	if m < 1 then
		return "just now"
	elseif m < 60 then
		return m .. " min ago"
	elseif m < 48 * 60 then
		return math.floor(m / 60) .. " h ago"
	end
	return math.floor(m / 1440) .. " days ago"
end

local function Pct(x)
	return ("%d%%"):format(math.floor((x or 0) * 100 + 0.5))
end

local MoneyLines

local function CostText(cost, unpriced)
	if cost == nil then
		return "|cffff9955no price|r"
	end
	return Money(cost) .. (unpriced and " |cffff9955+?|r" or "")
end

-- Money for a column: gold and silver, or silver and copper under a gold.
local function Short(copper)
	copper = math.floor(math.abs(copper or 0) + 0.5)
	local g, s, c = math.floor(copper / 10000), math.floor(copper % 10000 / 100), copper % 100
	if g > 0 then
		return s > 0 and ("%dg %ds"):format(g, s) or (g .. "g")
	elseif s > 0 then
		return c > 0 and ("%ds %dc"):format(s, c) or (s .. "s")
	end
	return c .. "c"
end

-- The Spend column: money that leaves your bags. rough: the lowest saved price for every unit, not
-- priced along the listings (a grey "~").
local function SpendText(cost, rough, unpriced)
	if cost == nil then
		return "|cffff9955no price|r"
	end
	return (rough and Grey("~" .. Short(cost)) or Short(cost)) .. (unpriced and "|cffff9955+?|r" or "")
end

-- The Net column: green "+X" when what it makes sells for more than it cost, red "-X" when it costs
-- you (owner, 2026-12-20: "the current skill up route is pretty confusing about what is profitable
-- vs costing and the sum etc.").
local function NetText(net, unpriced)
	local q = unpriced and "|cffff9955?|r" or ""
	if net == nil then
		return "|cffff9955?|r"
	elseif net >= 0.5 then
		return "|cff33ff33+" .. Short(net) .. "|r" .. q
	elseif net <= -0.5 then
		return "|cffff5555-" .. Short(net) .. "|r" .. q
	end
	return Grey("0") .. q
end

local LEARN_HOW = { T = "trainer", V = "vendor", A = "auction house" }

-- What a part or the plan spends and what comes back (owner: "i need a sum of component parts
-- because i wont get the sale return quickly unless its a vendor sale").
MoneyLines = function(t, first)
	local out = {}
	if first then
		out[1] = first
	end
	out[#out + 1] = ("Spend: %s%s, the materials to buy%s."):format(
		root.Money(t.spend or 0),
		t.unpriced and " |cffff9955and more|r" or "",
		(t.fees or 0) > 0 and (" and " .. root.Money(t.fees) .. " to learn recipes") or ""
	)
	if (t.vendor or 0) > 0 then
		out[#out + 1] = ("Back at once: about %s, selling what you make to a vendor."):format(root.Money(t.vendor))
	end
	if (t.ah or 0) > 0 then
		out[#out + 1] = ("Back later: about %s at auction, after the cut, if it sells."):format(root.Money(t.ah))
	end
	if t.net then
		if t.net >= 0 then
			out[#out + 1] = ("Net: |cff33ff33%s ahead|r once it has all sold."):format(root.Money(t.net))
		else
			out[#out + 1] = ("Net: |cffff5555%s spent|r after selling it all."):format(root.Money(-t.net))
		end
	end
	return out
end

local function CopyKey()
	return (IsMacClient and IsMacClient()) and "Cmd+C" or "Ctrl+C"
end

local CLICK_SEARCH = "Click: at the auction house, search it there; elsewhere, its name to copy. Shift-click: link it."

-- One row's text, Spend and Net columns, and tooltip.
local function StepText(step, prof)
	if step.kind == "head" then
		local p = step.part
		local here = step.here and ("  |cff33ff99(you are here)|r") or ""
		local tip = MoneyLines(p, ("Skill %d to %d: %d points."):format(p.from, p.to, p.to - p.from))
		tip[#tip + 1] = Grey("Spend adds up the part's Spend column, Net its Net column.")
		return ("Part %d: %d to %d"):format(step.n, p.from, p.to) .. here, SpendText(p.spend, false, p.unpriced), p.net and NetText(p.net, p.unpriced) or "", "Part " .. step.n, tip
	elseif step.kind == "trainers" then
		local tip = { "Visit a " .. (prof or "profession") .. " trainer in this part for: " .. table.concat(step.names, ", ") .. "." }
		if step.fees > 0 then
			tip[#tip + 1] = "Their fees: " .. root.Money(step.fees) .. ", on the Learn rows below."
		end
		local w = step.where
		if type(w) == "table" and type(w.list) == "table" and #w.list > 0 then
			tip[#tip + 1] = "Nearest who train " .. (w.name or "the next rank") .. ":"
			for i = 1, math.min(3, #w.list) do
				local s = w.list[i]
				local where = ns.WhereText(s)
				tip[#tip + 1] = "  " .. s.name .. (where and (", " .. where) or "") .. (s.level and s.level > 0 and Grey(" (level " .. s.level .. ")") or "")
			end
		end
		tip[#tip + 1] = Grey("Any trainer of the profession teaches its recipes; the higher ranks have fewer trainers.")
		return Grey("Trainer: ") .. table.concat(step.names, ", "), "", "", "Trainer", tip
	elseif step.kind == "buy" then
		local have = BagCount(step.id)
		local name = ns.ItemName(step.id)
		local text = ("Buy %d %s"):format(step.units, name) .. (have and have > 0 and Grey((" (have %d)"):format(have)) or "")
		local tip = {}
		local each = step.cost and step.units > 0 and step.cost / step.units
		local rough = step.cost ~= nil and not step.checked and step.source ~= "vendor" and step.source ~= "craft"
		local mixed = (step.vend or 0) > 0 and step.vend < step.units and step.vend or nil
		if step.checked and each then
			local ago = Ago(step.at)
			if mixed then
				tip[1] = ("%s each on average: %d from the cheapest listed when you checked%s, and %d from a vendor, who asks less than the listings left."):format(root.Money(each), step.units - mixed, ago and (" " .. ago) or "", mixed)
			else
				tip[1] = ("%s each on average: the cheapest %d listed when you checked%s, then the next dearest."):format(root.Money(each), step.units, ago and (" " .. ago) or "")
			end
			if step.short then
				tip[#tip + 1] = "|cffff9955Fewer were listed than that:|r the rest are counted at the dearest price seen."
			end
		elseif step.source == "vendor" and each then
			tip[1] = ("%s each from a vendor."):format(root.Money(each))
		elseif step.source == "craft" and each then
			tip[1] = ("No auction price: making it costs about %s each, so it is counted at that."):format(root.Money(each))
		elseif each then
			tip[1] = ("~%s each: the lowest saved price, for every unit. Buying %d takes dearer listings once the cheapest run out, so expect more."):format(root.Money(each), step.units)
			tip[#tip + 1] = Grey("Check Prices, at the auction house, prices it along the listings.")
		else
			tip[1] = "|cffff9955No price saved for it.|r Scan the auction house with Auctionator, then Re-plan."
		end
		if (step.own or 0) > 0 then
			tip[#tip + 1] = ("%d more come from your own crafts on the way, not bought."):format(step.own)
		end
		tip[#tip + 1] = Grey(CLICK_SEARCH)
		return text, SpendText(step.cost, rough), "", name, tip
	elseif step.kind == "train" then
		local text = "Train " .. step.name .. (step.level and Grey(", level " .. step.level) or "")
		return text, "", "", step.name, { ("Your cap is %d: train %s to go on."):format(step.at, step.name) }
	elseif step.kind == "learn" then
		local text = "Learn " .. Blue(step.name) .. Grey(" (" .. (LEARN_HOW[step.src] or "?") .. ")")
		local o = { id = step.id, unknown = true, src = step.src, learn = step.at, name = step.name }
		local tip = { ns.LearnLine(o) }
		if step.src == "A" then
			tip[1] = Blue("You do not know this recipe.") .. (" Buy %s at the auction house (%s at your last scan), from skill %d."):format(ns.ItemName(step.item), step.fee and root.Money(step.fee) or "?", step.at)
		end
		for _, l in ipairs(ns.TeacherLines(o)) do
			tip[#tip + 1] = l
		end
		for _, l in ipairs(ns.SellerLines(o)) do
			tip[#tip + 1] = l
		end
		if not step.fee then
			tip[#tip + 1] = Grey("What it costs to learn is not in the data.")
		end
		if step.src == "A" then
			tip[#tip + 1] = Grey(CLICK_SEARCH)
		end
		return text, step.fee and SpendText(step.fee) or "", step.fee and NetText(-step.fee) or "", step.name, tip
	elseif step.kind == "gap" then
		if step.mining then
			return ("Mine from %d to %d"):format(step.from, step.to), "", "", "Mine", {
				"No smelt you could learn gives a point here: mine ore for these points.",
			}
		end
		return ("No recipe gives a point from %d to %d"):format(step.from, step.to), "", "", "No Recipe", {
			"None of the recipes you know or could learn from a trainer or vendor gives a point here. A recipe that drops, or a quest's, may.",
		}
	end
	-- craft: a name saved as "item <id>" before the client had it shows the name now
	local name = step.name
	if type(name) == "string" and name:match("^item %d+$") and step.out then
		name = ns.ItemName(step.out)
	end
	local text = ("Craft about %d %s"):format(step.n, step.known and name or Blue(name)) .. Grey(("  %d-%d"):format(step.from, step.to))
	local tip = {
		("Skill %d to %d: about %d crafts (%.1f expected), the chance falling from %s to %s."):format(step.from, step.to, step.n, step.crafts or step.n, Pct(step.pFrom), Pct(step.pTo)),
	}
	if step.spend and step.spend > 0 then
		tip[#tip + 1] = ("Its materials: %s, in the part's shopping list."):format(root.Money(step.spend))
	end
	local made = (step.made or 0) - (step.keep or 0)
	if step.vendor and step.ah then
		tip[#tip + 1] = ("Selling the %d it makes: about %s at auction, after the cut, if they sell."):format(made, root.Money(step.vendor + step.ah))
	elseif step.vendor then
		tip[#tip + 1] = ("Selling the %d it makes to a vendor: about %s."):format(made, root.Money(step.vendor))
	elseif step.ah then
		tip[#tip + 1] = ("Selling the %d it makes: about %s at auction, after the cut, if they sell."):format(made, root.Money(step.ah))
	end
	if step.ah and step.half then
		tip[#tip + 1] = Grey(("Each one more for sale brings less: the gain over the vendor's price halves every %d sold, %s."):format(
			step.half,
			step.listed and (("about %d being usually listed"):format(step.listed)) or "no scan having seen how many are listed"
		))
	end
	if step.net then
		if step.net >= 0 then
			tip[#tip + 1] = ("|cff33ff33%s ahead|r once it has all sold."):format(root.Money(step.net))
		else
			tip[#tip + 1] = ("|cffff5555%s spent|r after selling what it makes."):format(root.Money(-step.net))
		end
	end
	if step.missing then
		tip[#tip + 1] = ("|cffff9955No price for %s:|r scan the auction house with Auctionator, then Re-plan."):format(step.missing)
	end
	if step.own then
		tip[#tip + 1] = ("%d of its materials come from your earlier crafts."):format(step.own)
	end
	if step.keep then
		tip[#tip + 1] = ("Keep %d of what it makes: a later step uses them."):format(step.keep)
	end
	tip[#tip + 1] = Grey("Click to open it in the crafting window.")
	return text, "", NetText(step.net, step.missing ~= nil), name, tip
end

local function Key(pi, si, step)
	return pi .. ":" .. (step.kind == "buy" and ("b" .. step.id) or tostring(si))
end

-- Who trains a part's rank, or the rank its skill is in: looked up once a plan and part (the places
-- take the map).
local whereCache = setmetatable({}, { __mode = "k" })
local function TrainersFor(plan, pi, p)
	local c = whereCache[plan]
	if not c then
		c = {}
		whereCache[plan] = c
	end
	if c[pi] == nil then
		local at = math.floor(p.from / ns.ROUTE_PART) * ns.ROUTE_PART
		for _, s in ipairs(p.steps) do
			if s.kind == "train" then
				at = s.at
				break
			end
		end
		local ok, w = pcall(ns.WhereToLearn, plan.line, at > 0 and at or nil, plan.name, 3)
		c[pi] = ok and type(w) == "table" and w or false
	end
	return c[pi] or nil
end

-- The rows: each part's header, its trainer line, its shopping list, then its steps.
local function Lines(plan, skill)
	local out = {}
	local before = {} -- item -> units the parts above still need of it
	for pi, p in ipairs(plan.parts) do
		local here = skill and skill >= p.from and skill < p.to
		out[#out + 1] = { kind = "head", n = pi, part = p, here = here }
		if #p.trainer > 0 then
			out[#out + 1] = { kind = "trainers", names = p.trainer, fees = p.fees, where = TrainersFor(plan, pi, p) }
		end
		for _, b in ipairs(p.buy) do
			out[#out + 1] = { kind = "buy", id = b.id, units = b.units, cost = b.cost, checked = b.checked, short = b.short, at = b.at, source = b.source, vend = b.vend, own = b.own, key = Key(pi, 0, { kind = "buy", id = b.id }), part = pi, partTo = p.to, before = before[b.id] }
		end
		if not (skill and skill >= p.to) then
			for _, b in ipairs(p.buy) do
				before[b.id] = (before[b.id] or 0) + b.units
			end
		end
		for si, s in ipairs(p.steps) do
			local row = {}
			for k, v in pairs(s) do
				row[k] = v
			end
			row.key, row.part = Key(pi, si, s), pi
			out[#out + 1] = row
		end
	end
	return out
end
ns.RouteLines = Lines
ns.RouteCandidates = Candidates

local Refresh, SyncControls, SyncCheck

-- The name to copy: a box with it selected, since an addon cannot write to the clipboard
-- (CopyToClipboard is Blizzard's alone).
local function ShowCopy(name)
	local box = frame.copy
	box.name = name
	box.edit:SetText(name)
	box:Show()
	box.edit:SetFocus()
	box.edit:HighlightText()
	UI.Toast(frame, ("%s: press %s to copy"):format(name, CopyKey()), "ok")
end

-- An item to buy, clicked (owner, 2026-12-20: "is it possible to populate teh auctionhouse window
-- search with the itme name if both windows are open when its clicked?"): at the auction house, on
-- its Buy tab, the name goes into its search box and is searched; else the copy box.
local function SearchFor(id)
	local name = id and ns.ItemName(id)
	if not name or name:match("^item %d+$") then
		UI.Toast(frame, "Its name has not loaded yet: click again in a moment", "warn")
		return "loading"
	end
	local ah = AuctionHouseFrame
	if ns.AuctionOpen() and type(ah) == "table" and type(ah.SetSearchText) == "function" then
		local ok, set = pcall(ah.SetSearchText, ah, name)
		if ok and set then
			local bar = ah.SearchBar
			if type(bar) == "table" and type(bar.StartSearch) == "function" then
				pcall(bar.StartSearch, bar)
			end
			if frame.copy then
				frame.copy:Hide()
			end
			UI.Toast(frame, "Searching the auction house for " .. name, "ok")
			return "search"
		end
	end
	ShowCopy(name)
	return "copy"
end
ns.RouteSearchFor = SearchFor

-- Shift-click: the item's link where the game puts one (an open chat box).
local function LinkItem(id)
	local ok, _, link = pcall(C_Item and C_Item.GetItemInfo or error, id)
	if not (ok and type(link) == "string") then
		ns.ItemName(id) -- asks the server for it
		UI.Toast(frame, "It has not loaded yet: click again in a moment", "warn")
		return "loading"
	end
	if type(HandleModifiedItemClick) == "function" then
		pcall(HandleModifiedItemClick, link)
	end
	return "link"
end

local function RowClick(row)
	local line = row.line
	if not line then
		return
	end
	local item = line.kind == "buy" and line.id or (line.kind == "learn" and line.src == "A" and line.item)
	if item then
		if type(IsShiftKeyDown) == "function" and IsShiftKeyDown() then
			return LinkItem(item)
		end
		return SearchFor(item)
	end
	if line.kind == "craft" or line.kind == "learn" then
		local prof = ns.OpenProfession()
		if not (prof and frame.plan and prof.line == frame.plan.line) then
			UI.Toast(frame, "Open your " .. (frame.plan and frame.plan.name or "profession") .. " window to pick it there.", "warn")
			return
		end
		ns.ShowRecipe({ id = line.id, unknown = not Learned(line.id), name = line.name, src = line.src, learn = line.at }, frame)
	end
end

local function Row(i)
	local row = frame.rows[i]
	if row then
		return row
	end
	row = CreateFrame("Button", nil, frame.content)
	row:SetSize(W - 50, ROW_H - 2)
	row:SetPoint("TOPLEFT", 0, -4 - (i - 1) * ROW_H)
	row:SetScript("OnClick", UI.Safe(RowClick, ns))
	UI.Hover(row)
	row.check = UI.Check(row, 20, function(_, on)
		local plan, line = frame.plan, row.line
		if plan and line and line.key then
			plan.ticks = type(plan.ticks) == "table" and plan.ticks or {}
			plan.ticks[line.key] = on or nil
			if not on and type(plan.got) == "table" then
				plan.got[line.key] = nil
			end
			Refresh()
		end
	end)
	row.check:SetPoint("LEFT", 2, 0)
	UI.Tip(row.check, function()
		if row.auto then
			return "Done", { "Ticked by itself: your skill, rank, recipes or bags show it done." }
		end
		return "Done", { "Tick it off when you have done it. Crafts, ranks and recipes tick themselves." }
	end)
	row.icon = row:CreateTexture(nil, "ARTWORK")
	row.icon:SetSize(18, 18)
	row.icon:SetPoint("LEFT", row.check, "RIGHT", 4, 0)
	-- Two money columns: Spend (money that leaves your bags) and Net (what a step comes to).
	row.net = UI.Text(row, "GameFontHighlightSmall", "RIGHT")
	row.net:SetPoint("RIGHT", -6, 0)
	row.net:SetWidth(COL_W)
	row.spend = UI.Text(row, "GameFontHighlightSmall", "RIGHT")
	row.spend:SetPoint("RIGHT", row.net, "LEFT", -4, 0)
	row.spend:SetWidth(COL_W)
	row.text = UI.Text(row, "GameFontHighlight")
	row.text:SetPoint("LEFT", row.icon, "RIGHT", 6, 0)
	row.text:SetPoint("RIGHT", row.spend, "LEFT", -6, 0)
	row.text:SetWordWrap(false)
	row:SetScript("OnEnter", function(self)
		root.TryQuiet(ns, "route tooltip", function()
			if not (self.title and GameTooltip) then
				return
			end
			GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
			GameTooltip:SetText(self.title, 1, 0.82, 0)
			for _, l in ipairs(self.tip or {}) do
				GameTooltip:AddLine(l, 1, 1, 1, true)
			end
			GameTooltip:Show()
		end)
	end)
	row:SetScript("OnLeave", function()
		if GameTooltip then
			GameTooltip:Hide()
		end
	end)
	frame.rows[i] = row
	return row
end

local HEAD_ICON = "Interface\\Icons\\INV_Misc_Note_01"
local TRAINER_ICON = "Interface\\Icons\\INV_Misc_Book_09"
local GAP_ICON = "Interface\\Icons\\Trade_Mining"

local function Fill(row, line, skill, max, ticks)
	row.line = line
	local text, spend, net, title, tip = StepText(line, frame.plan and frame.plan.name)
	row.title, row.tip = title, tip
	local head = line.kind == "head" or line.kind == "trainers"
	row.check:SetShown(not head)
	local auto = not head and ns.StepDone(line, skill, max) or false
	local got = frame.plan and frame.plan.got
	if auto and line.kind == "buy" and frame.plan then
		-- Bought is bought: the row stays ticked as the crafts use the materials up. (Yours to untick then.)
		got = type(got) == "table" and got or {}
		got[line.key], frame.plan.got = true, got
	end
	local done = auto or (not head and (ticks[line.key] == true or (type(got) == "table" and got[line.key] == true))) or false
	row.auto = auto
	row.check:SetChecked(done)
	UI.Enable(row.check, not auto)
	local icon = line.icon
	if line.kind == "buy" then
		icon = C_Item and Num(Call(C_Item.GetItemIconByID, line.id))
	elseif line.kind == "head" then
		icon = HEAD_ICON
	elseif line.kind == "trainers" or line.kind == "train" then
		icon = TRAINER_ICON
	elseif line.kind == "gap" then
		icon = GAP_ICON
	end
	UI.SetIcon(row.icon, icon or ns.icon)
	row.icon:SetDesaturated(done or (line.kind == "learn"))
	if line.kind == "head" then
		row.text:SetText("|cffffd100" .. text .. "|r")
	elseif done then
		row.text:SetText(Grey((text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""))))
	else
		row.text:SetText(text)
	end
	row.spend:SetText(spend or "")
	row.net:SetText(net or "")
end

-- Refills the rows in place, as the panel does (ns.RefreshPanel): the client drops a click whose button
-- is hidden while the mouse is down, so only rows left unused are hidden.
Refresh = function()
	if not (frame and frame:IsShown()) then
		return
	end
	local plan = frame.plan
	local prof = ns.OpenProfession()
	UI.Enable(frame.replan, prof ~= nil and ns.Routable(prof.line))
	SyncControls()
	if not plan then
		frame.banner:SetText(frame.why or "Open a crafting profession's window, then Plan Route.")
		frame.sub:SetText("")
		frame.money:SetText("")
		frame.colSpend:Hide()
		frame.colNet:Hide()
		frame.content:SetHeight(10)
		for _, r in ipairs(frame.rows) do
			r:Hide()
		end
		return
	end
	local skill, max = SkillNow(plan.line)
	local ticks = type(plan.ticks) == "table" and plan.ticks or {}
	local lines = Lines(plan, skill)
	for i, line in ipairs(lines) do
		local row = Row(i)
		Fill(row, line, skill, max, ticks)
		row:Show()
		if GameTooltip and Call(GameTooltip.IsOwned, GameTooltip, row) == true then
			local enter = row:GetScript("OnEnter") -- its tooltip is up: the new content
			if enter then
				enter(row)
			end
		end
	end
	for i = #lines + 1, #frame.rows do
		frame.rows[i]:Hide()
	end
	frame.content:SetHeight(#lines * ROW_H + 8)
	local points = plan.top - plan.from
	frame.colSpend:Show()
	frame.colNet:Show()
	frame.banner:SetText(("%s %d to %d: %d points in %d %s"):format(plan.name or "Profession", plan.from, plan.top, points, #plan.parts, #plan.parts == 1 and "part" or "parts"))
	-- Spend, then what comes back and when, then the net: the three sums, in that order.
	local back = {}
	if (plan.vendor or 0) > 0 then
		back[#back + 1] = Short(plan.vendor) .. " vendor"
	end
	if (plan.ah or 0) > 0 then
		back[#back + 1] = Short(plan.ah) .. " auction"
	end
	frame.money:SetText(("Spend %s%s.  Back %s.  Net %s."):format(
		Short(plan.spend or 0),
		plan.unpriced and "|cffff9955+?|r" or "",
		#back > 0 and table.concat(back, " + ") or Grey("none counted"),
		NetText(plan.net, plan.unpriced)
	))
	if plan.loading then
		frame.sub:SetText("|cffff9955" .. (ns.RouteStale(plan) and "Some items are still loading: it plans again when they have." or "Some items had not loaded when this was planned: Re-plan.") .. "|r")
	else
		local ago = Ago(plan.at)
		local now = skill and (" You are at " .. skill .. ".") or ""
		frame.sub:SetText(Grey(("Planned at %d%s from your saved prices.%s"):format(plan.from, ago and (", " .. ago .. ",") or "", now)))
	end
	SyncCheck()
end
ns.RefreshRoute = Refresh

-- The same for the client's events (bags, skills, the recipe list, items loading), which come in
-- bursts: one refresh a moment after the first, and only for a route on screen.
local queued = false
function ns.QueueRoute()
	if queued or not (frame and frame:IsShown()) then
		return
	end
	if not (C_Timer and C_Timer.After) then
		root.Try(ns, "route", Refresh)
		return
	end
	queued = true
	C_Timer.After(0.2, function()
		queued = false
		root.Try(ns, "route", Refresh)
	end)
end

local function Build()
	frame = UI.Window(root.ID.prefix .. "SkillUpRoute", "Skill-Up Route", W, H, ns.icon)
	frame.banner = UI.Text(frame, "GameFontHighlight")
	frame.banner:SetPoint("TOPLEFT", 68, -34)
	frame.banner:SetWidth(W - 84)
	frame.banner:SetWordWrap(false)
	frame.money = UI.Text(frame, "GameFontHighlightSmall")
	frame.money:SetPoint("TOPLEFT", 68, -50)
	frame.money:SetWidth(W - 84)
	frame.money:SetWordWrap(false)
	frame.sub = UI.Text(frame, "GameFontHighlightSmall")
	frame.sub:SetPoint("TOPLEFT", 68, -64)
	frame.sub:SetWidth(W - 84)
	frame.sub:SetWordWrap(false)
	frame.sub:SetWidth(W - 84 - 118)
	frame.check = UI.Button(frame, "Check Prices", 110, function()
		ns.RouteCheck()
	end)
	frame.check:SetPoint("TOPRIGHT", -12, -58)
	UI.Tip(frame.check, function()
		return "Check Prices", { CHECK_TIP }
	end)
	-- The columns' names, over the rows' right edge (the list starts 10 in and is W - 50 wide).
	frame.colNet = UI.Text(frame, "GameFontDisableSmall", "RIGHT")
	frame.colNet:SetPoint("TOPRIGHT", frame, "TOPLEFT", W - 46, -84)
	frame.colNet:SetWidth(COL_W)
	frame.colNet:SetText("Net")
	frame.colSpend = UI.Text(frame, "GameFontDisableSmall", "RIGHT")
	frame.colSpend:SetPoint("RIGHT", frame.colNet, "LEFT", -4, 0)
	frame.colSpend:SetWidth(COL_W)
	frame.colSpend:SetText("Spend")
	frame.content = UI.ScrollList(frame, -98, 62)
	-- The name to copy (a click on an item away from the auction house).
	local copy = CreateFrame("Frame", nil, frame)
	copy:SetPoint("TOPLEFT", 10, -78)
	copy:SetPoint("TOPRIGHT", -10, -78)
	copy:SetHeight(24)
	copy:SetFrameLevel((frame:GetFrameLevel() or 1) + 20)
	copy.bg = copy:CreateTexture(nil, "BACKGROUND")
	copy.bg:SetAllPoints()
	copy.bg:SetColorTexture(0, 0, 0, 0.9)
	copy.label = UI.Text(copy, "GameFontNormalSmall")
	copy.label:SetPoint("LEFT", 8, 0)
	copy.label:SetText("Copy:")
	copy.edit = CreateFrame("EditBox", nil, copy, "InputBoxTemplate")
	copy.edit:SetSize(W - 220, 20)
	copy.edit:SetPoint("LEFT", copy.label, "RIGHT", 10, 0)
	copy.edit:SetAutoFocus(false)
	copy.hint = UI.Text(copy, "GameFontDisableSmall")
	copy.hint:SetPoint("LEFT", copy.edit, "RIGHT", 8, 0)
	copy.hint:SetText(CopyKey() .. ", then Esc")
	copy.edit:SetScript("OnTextChanged", function(self)
		if copy.name and self:GetText() ~= copy.name then
			self:SetText(copy.name) -- read-only: put the name back
		end
		self:HighlightText()
	end)
	copy.edit:SetScript("OnEscapePressed", function(self)
		self:ClearFocus()
	end)
	copy.edit:SetScript("OnEnterPressed", function(self)
		self:ClearFocus()
	end)
	copy.edit:SetScript("OnEditFocusLost", function()
		copy:Hide()
	end)
	copy:Hide()
	frame.copy = copy
	frame:HookScript("OnHide", function()
		copy.edit:ClearFocus()
		copy:Hide()
	end)
	UI.ToastAt(frame, 0, -36) -- under the window, clear of its sliders (owner: "obscuring sliders im interacting with")
	frame.content:SetWidth(W - 50)
	frame.rows = {}
	frame.replan = UI.Button(frame, "Re-plan", 90, function()
		local plan, why = ns.MakeRoute() -- to the end saved for its profession
		frame.endPending = nil
		if plan then
			frame.plan, frame.why = plan, nil
			UI.Toast(frame, "Planned from " .. plan.from .. " at your saved prices", "ok")
		else
			UI.Toast(frame, why or "No route", "warn")
		end
		Refresh()
	end)
	frame.replan:SetPoint("BOTTOMLEFT", 12, 8)
	UI.Tip(frame.replan, function()
		return "Re-plan", {
			"Plans again from your skill now, at your saved prices: after an Auctionator scan, or when you have left the route. Clears the ticks.",
			Grey("Needs the profession's crafting window open."),
		}
	end)
	-- End at: the skill to plan to, a slider (5 a step), planned again a moment after it stops.
	frame.endText = UI.Text(frame, "GameFontHighlightSmall")
	frame.endText:SetPoint("LEFT", frame.replan, "RIGHT", 10, 1)
	frame.endText:SetWidth(62)
	frame.endSlider = UI.Slider(frame, 130, 5, ns.ROUTE_TOP, 5, function(v)
		ns.OnRouteEnd(v)
	end)
	frame.endSlider:SetPoint("LEFT", frame.endText, "RIGHT", 4, -1)
	UI.Tip(frame.endSlider, function()
		return "End At", { END_TIP }
	end)
	frame.opacity, frame.opacityText = UI.OpacitySlider(frame)
	frame.opacity:SetPoint("BOTTOMRIGHT", -14, 10)

	-- The recipe settings, a row above (the same options as the settings page).
	local function Check(key, label, x, tip)
		local cb = UI.Check(frame, 20, function(_, on)
			root.SetOption(ns, key, on)
		end)
		cb:SetPoint("BOTTOMLEFT", x, 34)
		local text = UI.Text(frame, "GameFontHighlightSmall")
		text:SetPoint("LEFT", cb, "RIGHT", 2, 1)
		text:SetText(label)
		UI.Tip(cb, function()
			return label, { tip }
		end)
		return cb
	end
	frame.vendorCheck = Check("routeVendor", "Vendor recipes", 10, VENDOR_TIP)
	frame.auctionCheck = Check("routeAuction", "Auction recipes", 120, AUCTION_TIP)
	frame.maxSlider = UI.Slider(frame, 90, 1, 100, 1, function(v)
		root.SetOption(ns, "routeMax", math.floor(v + 0.5))
	end)
	frame.maxSlider:SetPoint("BOTTOMRIGHT", -14, 40)
	frame.maxText = UI.Text(frame, "GameFontHighlightSmall", "RIGHT")
	frame.maxText:SetPoint("RIGHT", frame.maxSlider, "LEFT", -6, 1)
	UI.Tip(frame.maxSlider, function()
		return "Most To Pay For A Recipe", { MAX_TIP }
	end)
end

-- The recipe settings' controls show the options.
SyncControls = function()
	local plan = frame.plan
	local skill = plan and SkillNow(plan.line) or nil
	local from = math.max(Num(skill) or 0, plan and plan.from or 0)
	local lo = math.min(ns.ROUTE_TOP, (math.floor(from / 5) + 1) * 5)
	UI.SliderRange(frame.endSlider, lo, ns.ROUTE_TOP)
	local target = frame.endPending or (plan and plan.top) or ns.ROUTE_TOP
	UI.SliderSet(frame.endSlider, math.max(lo, target))
	frame.endText:SetText("End at " .. math.max(lo, target))
	frame.endSlider:SetShown(plan ~= nil)
	frame.endText:SetShown(plan ~= nil)
	frame.vendorCheck:SetChecked(ns.db.routeVendor ~= false)
	frame.auctionCheck:SetChecked(ns.db.routeAuction == true)
	local max = Num(ns.db.routeMax) or 10
	UI.SliderSet(frame.maxSlider, max)
	frame.maxText:SetText("Up to " .. max .. "g a recipe")
end

-- Plans again, quietly (the banner and rows show it), when the crafting window shows the plan's
-- profession; else says once, under the window, what it needs.
local function Replan()
	local prof = ns.OpenProfession()
	local plan = frame.plan
	if prof and plan and prof.line == plan.line then
		local new = ns.MakeRoute(prof)
		frame.endPending = nil
		if new then
			frame.plan = new
		end
		Refresh()
	elseif not frame.warned then
		frame.warned = true
		UI.Toast(frame, "Open your " .. (plan and plan.name or "profession") .. " window to plan again", "warn")
	end
end

-- Runs fn once things have been still for a moment: each call puts the run off again, so a dragged
-- slider plans once, after it stops.
local settle = 0
local function Settle(fn)
	settle = settle + 1
	local mine = settle
	if not (C_Timer and C_Timer.After) then
		return root.Try(ns, "route", fn)
	end
	C_Timer.After(0.5, function()
		if mine == settle then
			root.Try(ns, "route", fn)
		end
	end)
end

-- The client answered for an item a plan waited on: plan again once the answers stop coming. Never a
-- plan you have ticked anything on (its top line says to Re-plan), and never by asking for the
-- crafting window: opening the route again plans then.
local function Loaded()
	if not (frame and frame:IsShown() and frame.plan and ns.RouteStale(frame.plan)) then
		return
	end
	local prof = ns.OpenProfession()
	if prof and prof.line == frame.plan.line then
		Replan()
	end
end

function ns.OnRouteItem(id)
	if waitFor[id] then
		waitFor[id], answered[id] = nil, true
		Settle(Loaded)
	end
end

-- Whether a plan was made before its results had loaded and may be made again by itself.
function ns.RouteStale(plan)
	return plan.loading == true and next(type(plan.ticks) == "table" and plan.ticks or {}) == nil
end

-- The end slider moved: keep it, and plan again once it has stopped for a moment.
function ns.OnRouteEnd(v)
	if not (frame and frame.plan) then
		return
	end
	v = math.floor(v + 0.5)
	frame.endPending = v
	ns.SetRouteEnd(frame.plan.line, v)
	frame.endText:SetText("End at " .. v)
	Settle(Replan)
end

-- A recipe setting changed: plan again once it has settled.
function ns.OnRouteOption()
	if not (frame and frame:IsShown()) then
		return
	end
	SyncControls()
	Settle(Replan)
end

-- -------------------------------------------------------------------- Check Prices (0.63.0)

-- The route's shopping list, dearest first, vendor goods left out: what its Check Prices searches.
local function ShoppingIds(plan)
	local cost, ids = {}, {}
	for _, p in ipairs(plan and plan.parts or {}) do
		for _, b in ipairs(p.buy) do
			if b.source ~= "vendor" then
				if not cost[b.id] then
					ids[#ids + 1] = b.id
				end
				cost[b.id] = (cost[b.id] or 0) + (b.cost or 0)
			end
		end
	end
	table.sort(ids, function(a, b)
		if cost[a] ~= cost[b] then
			return cost[a] > cost[b]
		end
		return a < b
	end)
	return ids
end
ns.RouteShopping = ShoppingIds

SyncCheck = function()
	if not frame then
		return
	end
	if not frame.checking then
		frame.check:SetText("Check Prices")
	end
	UI.Enable(frame.check, frame.plan ~= nil and ns.AuctionOpen() and not ns.Checking())
end

function ns.SyncRouteCheck()
	if frame and frame:IsShown() then
		SyncCheck()
	end
end

-- Searches the shopping list at the open auction house, then plans again at what it found (owner:
-- "if i need 100 iron, its not 100x lowest price its sum of lowest 100"). Only searches.
function ns.RouteCheck()
	if not (frame and frame.plan) then
		return "noplan"
	end
	if not ns.AuctionOpen() then
		UI.Toast(frame, "Open the auction house first: Check Prices searches it", "warn")
		return "closed"
	end
	frame.checking = true -- the first search's step counts already
	local n, why = ns.CheckItems(ShoppingIds(frame.plan), ns.ROUTE_CHECK_MAX)
	if not (n and n > 0) then
		frame.checking = nil
	end
	if why == "busy" then
		UI.Toast(frame, "Already checking prices: a moment", "warn")
		return "busy"
	elseif not n then
		return why
	elseif n == 0 then
		frame.warned = nil
		Replan()
		UI.Toast(frame, "Checked in the last 10 minutes")
		return "fresh"
	end
	SyncCheck()
	return n
end

function ns.RouteCheckStep(done, total)
	if frame and frame.checking then
		frame.check:SetText(("Checking %d of %d"):format(done, total))
	end
end

function ns.RouteCheckDone(n)
	if not (frame and frame.checking) then
		return
	end
	frame.checking = nil
	SyncCheck()
	if not frame:IsShown() then
		return
	end
	local prof = ns.OpenProfession()
	if prof and frame.plan and prof.line == frame.plan.line then
		frame.warned = true -- this toast says it
		Replan()
		UI.Toast(frame, ("Checked %d: planned again at their listings"):format(n or 0), "ok")
	else
		UI.Toast(frame, ("Checked %d: open your %s window and Re-plan to use them"):format(n or 0, frame.plan and frame.plan.name or "profession"), "warn")
	end
end

-- Plan Route (the panel's button, /kwu route): the open profession's saved plan, or a new one; with
-- no profession open, the last plan shown.
function ns.OpenRoute()
	if not frame then
		Build()
	end
	local prof = ns.OpenProfession()
	local plan, why
	if prof and ns.Routable(prof.line) then
		plan = ns.SavedRoute(prof.line)
		if not plan or ns.RouteStale(plan) then
			local new
			new, why = ns.MakeRoute(prof)
			plan = new or plan
		end
		ns.db.routeLine = prof.line
	elseif prof then
		why = "There is no route for " .. (prof.name or "this profession") .. ": it has no recipes trained in ranks to 300."
	else
		plan = ns.SavedRoute(ns.db.routeLine)
		why = not plan and "Open a crafting profession's window, then Plan Route." or nil
	end
	frame.plan, frame.why, frame.warned, frame.endPending = plan, why, nil, nil
	frame:Show()
	Refresh()
	return plan, why
end

function ns.CloseRoute()
	if frame and frame:IsShown() then
		frame:Hide()
	end
end

-- The window, for tests.
function ns.RouteFrame()
	return frame
end
