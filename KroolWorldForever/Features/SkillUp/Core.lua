-- Skill-Up Odds: the chance a craft gives a skill point, and which learned recipe gets your next
-- point for the least gold.
--
-- The client knows each recipe's yellow and grey skill (Data.lua, Forever's SkillLineAbility) but
-- not the chance: the server rolls it and Blizzard has never published the rule. The odds start
-- from the community's straight line, 1 at yellow down to 0 at grey, lifted near grey: the curve is
-- FLOOR + SLOPE * line, so 100% at yellow and 8% on the last point before grey. It is scaled by the
-- account's own crafts: every yellow or green craft adds the curve's chance to "expected" and its
-- point to "got", and the scale is got over expected, damped by PRIOR. The straight line alone was
-- the owner's choice on 2026-11-09 after 174 crafts; the curve came on 2026-12-02 after 1,122
-- yellow and green crafts (yellow sat on the line, green 20% above it, in 6 of 7 professions; see
-- docs/features/skillup.md). The ten ranges are still counted, as the check on the curve (/kwu).
-- Orange always gives a point and grey never does (the game's rule); both are measured as well, and
-- only a long, clear orange shortfall replaces the rule.

local _, root = ...
local ns = root.Feature("skillup")

local BINS = 10
ns.BINS = BINS
ns.FLOOR, ns.SLOPE = 0.08, 0.92 -- the curve: FLOOR + SLOPE * line
ns.ORANGE_MIN = 100 -- orange crafts before a measured rate under 95% can replace the rule
ns.PRIOR = 10 -- expected points the curve is trusted for before your crafts move it
ns.STEADY = 0.10 -- the panel swaps two recipes only when one's point is this much cheaper
ns.LOG_MAX = 4000 -- raw crafts kept for later analysis
local RESOLVE_DELAY = 4 -- seconds after a craft before "no point" is final
local RESOLVE_TRIES = 3 -- timer rounds a craft waits while a newer craft is still casting
local CHAIN_GAP = 30 -- seconds: log entries this close on one profession are one run of crafts
local CUT = 0.05 -- auction house cut on the crafted item
ns.CUT = CUT
local MAX_VENDOR = 3000
local TRADE_GOODS, REAGENT = 7, 5 -- item classes worth learning vendor prices for

local function Secret(v)
	return issecretvalue ~= nil and issecretvalue(v) and true or false
end

local function Num(v)
	if Secret(v) or type(v) ~= "number" then
		return nil
	end
	return v
end
ns.Num = Num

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
ns.Call = Call

-- -------------------------------------------------------------------- recipe data

local index -- recipe id -> { y, g, line, child }

function ns.Recipe(id)
	if Secret(id) or type(id) ~= "number" or not ns.Data then
		return nil
	end
	if not index then
		index = {}
		for line, L in pairs(ns.Data.lines) do
			for rid, v in pairs(L.recipes) do
				index[rid] = { y = v[1], g = v[2], line = line, child = v[3] or L.child }
			end
		end
	end
	return index[id]
end

function ns.Green(r)
	return math.floor((r.y + r.g) / 2)
end

-- "orange", "yellow", "green" or "grey" for a skill against a recipe's thresholds.
function ns.Band(skill, r)
	if skill >= r.g then
		return "grey"
	end
	if skill < r.y then
		return "orange"
	end
	if skill < ns.Green(r) then
		return "yellow"
	end
	return "green"
end

-- 1..BINS: where the skill sits between yellow (start of bin 1) and grey. nil outside that span.
function ns.Bin(skill, r)
	if not skill or r.g <= r.y or skill < r.y or skill >= r.g then
		return nil
	end
	return math.min(BINS, math.floor((skill - r.y) / (r.g - r.y) * BINS) + 1)
end

-- The straight line's chance at a skill: 1 at yellow, falling to 1 / (grey - yellow) on the last
-- point before grey. nil outside yellow-to-grey.
function ns.Line(skill, r)
	if not skill or r.g <= r.y or skill < r.y or skill >= r.g then
		return nil
	end
	return (r.g - skill) / (r.g - r.y)
end

-- The curve the odds use: the line lifted near grey. nil where the line is.
function ns.Curve(skill, r)
	local line = ns.Line(skill, r)
	return line and (ns.FLOOR + ns.SLOPE * line) or nil
end

-- The points the curve expected over a counter's crafts. exp holds the line's chances added up, so
-- this follows from it without the crafts themselves.
function ns.Expected(c)
	return ns.FLOOR * c.n + ns.SLOPE * (c.exp or 0)
end

-- "40-50%": the part of the yellow-to-grey span a bin covers.
function ns.BinRange(bin)
	return ("%d-%d%%"):format((bin - 1) * 100 / BINS, bin * 100 / BINS)
end

-- The client's arrow (Enum.TradeskillRelativeDifficulty) as a band.
function ns.BandOf(relative)
	local E = Enum and Enum.TradeskillRelativeDifficulty
	if relative == nil or Secret(relative) or not E then
		return nil
	end
	if relative == E.Optimal then
		return "orange"
	elseif relative == E.Medium then
		return "yellow"
	elseif relative == E.Easy then
		return "green"
	elseif relative == E.Trivial then
		return "grey"
	end
	return nil
end

-- The skill the game compares with the thresholds: the base skill, or base plus bonus (racials),
-- whichever gives the band the client shows. nil when neither does: such a craft is not put in a
-- range. Without the client's band the base skill counts only when there is no bonus to doubt.
function ns.EffectiveSkill(r, lvl, mod, clientBand)
	mod = mod or 0
	if not clientBand then
		return mod == 0 and lvl or nil
	end
	if ns.Band(lvl, r) == clientBand then
		return lvl
	end
	if mod ~= 0 and ns.Band(lvl + mod, r) == clientBand then
		return lvl + mod
	end
	return nil
end

-- -------------------------------------------------------------------- reading the skill

local function FromInfo(info)
	if type(info) ~= "table" then
		return nil
	end
	local lvl = Num(info.skillLevel)
	if not lvl or lvl <= 0 then
		return nil
	end
	return lvl, Num(info.skillModifier) or 0, Num(info.maxSkillLevel) or 0
end

-- The player's skill in a recipe's profession: level, bonus, cap and the API that answered.
function ns.ReadSkill(id)
	local r = ns.Recipe(id)
	if not r then
		return nil
	end
	local T = C_TradeSkillUI
	if T then
		local lvl, mod, max = FromInfo(Call(T.GetProfessionInfoByRecipeID, id))
		if lvl then
			return lvl, mod, max, "recipe"
		end
		if r.child and r.child > 0 then
			lvl, mod, max = FromInfo(Call(T.GetProfessionInfoBySkillLineID, r.child))
			if lvl then
				return lvl, mod, max, "line"
			end
		end
	end
	local S = C_SkillInfo
	if S then
		local best
		for _, line in ipairs({ r.child or 0, r.line }) do
			if line > 0 then
				local info = Call(S.GetSkillLineInfoByID, line)
				local rank = type(info) == "table" and Num(info.rank) or nil
				if rank and rank > 0 and (not best or rank > best.rank) then
					best = { rank = rank, mod = Num(info.modifier) or 0, max = Num(info.maxRank) or 0 }
				end
			end
		end
		if best then
			return best.rank, best.mod, best.max, "skillinfo"
		end
	end
	return nil
end

function ns.ClientBand(id)
	local T = C_TradeSkillUI
	local info = T and Call(T.GetRecipeInfo, id)
	return type(info) == "table" and ns.BandOf(info.relativeDifficulty) or nil
end

-- -------------------------------------------------------------------- measured data

-- n crafts, up of them gave a point, pts points in all, exp the line's chances added up (the
-- curve's expected points follow from it: ns.Expected).
local function Counter()
	return { n = 0, up = 0, pts = 0, exp = 0 }
end

local LETTER = { orange = "o", yellow = "y", green = "g", grey = "x" }
local BAND_OF_LETTER = { o = "orange", y = "yellow", g = "green", x = "grey" }

local function Add(c, gain, expect)
	c.n = c.n + 1
	if gain > 0 then
		c.up = c.up + 1
	end
	c.pts = c.pts + gain
	c.exp = (c.exp or 0) + (expect or 0)
end

-- Counts one craft at its effective skill into the counters. Returns the band.
local function Count(st, id, r, eff, gain)
	local band = ns.Band(eff, r)
	local c, line
	if band == "orange" then
		c = st.orange
	elseif band == "grey" then
		c = st.grey
	else
		line = ns.Line(eff, r)
		c = st.bins[ns.Bin(eff, r)]
		local rc = st.recipes[id] or Counter()
		st.recipes[id] = rc
		Add(rc, gain, line)
	end
	Add(c, gain, line)
	return band
end

-- Before 0.30.2 a craft's result was read when the next craft started, often before the server's
-- skill update for it had arrived: the point went to the next craft (a 0, then a 2) or, when the
-- read came from the timer, was lost (review of 1,827 crafts, 2026-12-01). The counts are rebuilt
-- once from the raw log: a craft's gain is the skill the next craft on the same profession started
-- at minus its own, which finds the lost points. The readings could lag a whole run, so a run of
-- orange crafts reads 0, 1, 1, ..., 1, 2: since Forever gives no double points (none in the owner's
-- log), a 2's extra point goes to a 0 in the same run, however far: an orange 0 first (orange never
-- misses, so that 0 is surely a misread), else the nearest. A run whose last
-- point came after the old code stopped reading keeps its 0: the log never saw that point. Crafts
-- older than the log (LOG_MAX) are dropped. v3 (0.30.2) looked only two crafts each way; v4 (0.30.4)
-- runs it again with the whole run, from the same log.
local function Takes(q, orangeOnly)
	if not (q and q.gain == 0) then
		return false
	end
	local band = q.eff and ns.Band(q.eff, q.r)
	if orangeOnly then
		return band == "orange"
	end
	return band ~= "grey"
end

local function Rebuild(st)
	local rows, last = {}, {}
	for _, e in ipairs(st.log) do
		local id, before, mod, gain, letter, t = tostring(e):match("^(%d+):(%d+):(%-?%d+):(%d+):(.):(%d+)")
		local r = id and ns.Recipe(tonumber(id))
		if r then
			local row = { id = tonumber(id), r = r, before = tonumber(before), gain = tonumber(gain), t = tonumber(t) }
			row.eff = ns.EffectiveSkill(r, row.before, tonumber(mod), BAND_OF_LETTER[letter])
			local prev = last[r.line]
			if prev and row.t - prev.t <= CHAIN_GAP and row.before >= prev.before and row.before - prev.before <= 3 then
				prev.gain, row.prev, prev.next = row.before - prev.before, prev, row
			end
			last[r.line] = row
			rows[#rows + 1] = row
		end
	end
	for _, row in ipairs(rows) do
		while row.gain > 1 do
			local q
			for pass = 1, 2 do -- an orange 0, then any 0
				local p, n = row.prev, row.next
				while (p or n) and not q do -- outward, one craft each way at a time, earlier first
					q = Takes(p, pass == 1) and p or Takes(n, pass == 1) and n or nil
					p, n = p and p.prev, n and n.next
				end
				if q then
					break
				end
			end
			if not q then
				break
			end
			q.gain, row.gain = 1, row.gain - 1
		end
	end
	st.orange, st.grey, st.bins, st.recipes, st.mismatch = Counter(), Counter(), {}, {}, 0
	for i = 1, BINS do
		st.bins[i] = Counter()
	end
	for _, row in ipairs(rows) do
		if row.eff then
			Count(st, row.id, row.r, row.eff, row.gain)
		else
			st.mismatch = st.mismatch + 1
		end
	end
end

-- The account's measurements (learned data: kept out of ns.options).
function ns.Stats()
	local db = ns.db
	local st = db.stats
	if type(st) ~= "table" then
		st = {}
		db.stats = st
	end
	st.orange = st.orange or Counter()
	st.grey = st.grey or Counter()
	st.bins = st.bins or {}
	for i = 1, BINS do
		st.bins[i] = st.bins[i] or Counter()
	end
	st.recipes = st.recipes or {}
	st.log = st.log or {}
	st.skipped = st.skipped or 0
	st.mismatch = st.mismatch or 0
	st.build = st.build or (ns.Data and ns.Data.build)
	if st.v ~= 4 then
		Rebuild(st)
		st.v = 4
	end
	return st
end

-- Counts one craft: skill before it (and the bonus), the points it gave, the client's band at the
-- time and the skill cap. Returns the band it was counted under, "capped", "mismatch" or nil.
function ns.Record(id, before, mod, gain, clientBand, max)
	local st = ns.Stats()
	local r = ns.Recipe(id)
	if not r or type(gain) ~= "number" or gain < 0 or gain > 5 then
		st.skipped = st.skipped + 1
		return nil
	end
	if max and max > 0 and before >= max then
		st.skipped = st.skipped + 1 -- at the cap nothing can skill up
		return "capped"
	end
	local log = st.log
	log[#log + 1] = ("%d:%d:%d:%d:%s:%d"):format(id, before, mod or 0, gain, LETTER[clientBand] or "-", time and time() or 0)
	while #log > ns.LOG_MAX do
		table.remove(log, 1)
	end
	local eff = ns.EffectiveSkill(r, before, mod, clientBand)
	if not eff then
		st.mismatch = st.mismatch + 1
		return "mismatch"
	end
	return Count(st, id, r, eff, gain)
end

-- -------------------------------------------------------------------- following crafts

-- A craft's point arrives a moment after its cast succeeds, often after the next cast has started
-- (crafting several at once). So a craft is counted when its point arrives (a skill change), when
-- the next craft succeeds (any rise by then is its point: a craft's own point never comes before its
-- success), or by its timer. A cast that started before an earlier craft's point arrived has its
-- reading moved up when that point is counted: the rise was not its own.
local snap -- the skill read when the current craft's cast started
local pending -- a craft that finished, waiting for its skill-up to arrive

local function Snapshot(id, guid)
	local lvl, mod, max, source = ns.ReadSkill(id)
	if not lvl then
		return nil
	end
	ns.source = source
	return { guid = guid, id = id, lvl = lvl, mod = mod, max = max, band = ns.ClientBand(id) }
end

-- The casting craft's reading, read again: a rise while it casts came from an earlier craft.
local function Rebase(s)
	if not s then
		return
	end
	local lvl, mod, max = ns.ReadSkill(s.id)
	if lvl and lvl > s.lvl then
		s.lvl, s.mod, s.max = lvl, mod, max
		s.band = ns.ClientBand(s.id) or s.band
	end
end

-- Reads the skill after the pending craft and counts it. Returns the band counted, or nil.
function ns.Resolve()
	local p = pending
	if not p then
		return nil
	end
	pending = nil
	local lvl = ns.ReadSkill(p.id)
	if not lvl then
		local st = ns.Stats()
		st.skipped = st.skipped + 1
		return nil
	end
	local gain = lvl - p.lvl
	local band = ns.Record(p.id, p.lvl, p.mod, gain, p.band, p.max)
	Rebase(snap)
	ns.last = { id = p.id, before = p.lvl, gain = gain, band = band }
	if ns.OnRecorded then
		root.Try(ns, "craft", ns.OnRecorded, ns.last)
	end
	return band
end

function ns.Pending()
	return pending
end

local function Ours(unit, guid, spellID)
	if Secret(unit) or Secret(guid) or Secret(spellID) then
		return false
	end
	return unit == "player" and ns.db and ns.db.learn and ns.Recipe(spellID) ~= nil
end

function ns.OnCastStart(unit, guid, spellID)
	if not Ours(unit, guid, spellID) then
		return
	end
	snap = Snapshot(spellID, guid)
end

-- "No point" is final after RESOLVE_DELAY, unless a newer craft is casting: then its success (or
-- the point arriving) settles this one, and the timer only waits RESOLVE_TRIES rounds for it.
local function Settle(s, tries)
	C_Timer.After(RESOLVE_DELAY, function()
		if pending ~= s then
			return
		end
		if snap and tries < RESOLVE_TRIES then
			return Settle(s, tries + 1)
		end
		root.Try(ns, "craft", ns.Resolve)
	end)
end

function ns.OnCastSucceeded(unit, guid, spellID)
	if not Ours(unit, guid, spellID) then
		return
	end
	if pending then
		ns.Resolve() -- the last craft: its point has had a whole cast to arrive
	end
	local s = snap
	snap = nil
	if not (s and s.guid == guid and s.id == spellID) then
		local st = ns.Stats()
		st.skipped = st.skipped + 1 -- no reading from before the cast (an instant craft)
		return
	end
	pending = s
	if C_Timer and C_Timer.After then
		Settle(s, 1)
	end
end

-- A skill change: count the waiting craft's point now, or move up the casting craft's reading.
function ns.OnSkillChanged()
	local p = pending
	if not p then
		Rebase(snap)
		return
	end
	local lvl = ns.ReadSkill(p.id)
	if lvl and lvl > p.lvl then
		ns.Resolve()
	end
end

-- -------------------------------------------------------------------- odds

function ns.Wilson(k, n)
	if n <= 0 then
		return 0, 1
	end
	local z2 = 1.96 * 1.96
	local p = k / n
	local den = 1 + z2 / n
	local center = (p + z2 / (2 * n)) / den
	local half = 1.96 * math.sqrt(p * (1 - p) / n + z2 / (4 * n * n)) / den
	return math.max(0, center - half), math.min(1, center + half)
end

local function Measured(c, band)
	local lo, hi = ns.Wilson(c.up, c.n)
	return { band = band, chance = c.up / c.n, perCraft = c.pts / c.n, n = c.n, up = c.up, pts = c.pts, lo = lo, hi = hi }
end

-- How the account's yellow and green crafts sit against the curve: { k, n, pts, exp }, exp the
-- points the curve expected. k = (got + PRIOR) / (expected + PRIOR): 1 with no crafts, the measured
-- ratio once there are many.
function ns.Scale()
	local st = ns.Stats()
	local n, pts, exp = 0, 0, 0
	for i = 1, BINS do
		local c = st.bins[i]
		n, pts, exp = n + c.n, pts + c.pts, exp + ns.Expected(c)
	end
	return { k = (pts + ns.PRIOR) / (exp + ns.PRIOR), n = n, pts = pts, exp = exp }
end

-- One craft's prospects at a skill: { band, chance, perCraft, rule, n, up, lo, hi } for orange and
-- grey; for yellow and green { band, chance, perCraft, line, curve, scale = Scale(), bin, here =
-- that range's counter }. chance stays nil when the skill is unknown (the arrow matched neither the
-- base skill nor base plus bonus). rule: the game's rule (orange 100%, grey 0%), not replaced by a
-- measurement: only ORANGE_MIN orange crafts that are surely under 95% replace it.
function ns.Odds(r, eff, band)
	local st = ns.Stats()
	if band == "grey" then
		return { band = band, chance = 0, perCraft = 0, rule = true, n = st.grey.n, up = st.grey.up }
	end
	if band == "orange" then
		local c = st.orange
		if c.n >= ns.ORANGE_MIN and select(2, ns.Wilson(c.up, c.n)) < 0.95 then
			return Measured(c, band)
		end
		return { band = band, chance = 1, perCraft = 1, n = c.n, up = c.up, rule = true }
	end
	local line = ns.Line(eff, r)
	if not line then
		return { band = band }
	end
	local S = ns.Scale()
	local curve = ns.Curve(eff, r)
	local chance = math.min(1, S.k * curve)
	local bin = ns.Bin(eff, r)
	return { band = band, chance = chance, perCraft = chance, line = line, curve = curve, scale = S, bin = bin, here = st.bins[bin] }
end

-- -------------------------------------------------------------------- a steady ranking

local function Tier(o)
	if o.perPoint then
		return 1 -- odds and cost known
	elseif o.craft and o.craft.net then
		return 2 -- cost known, no odds
	end
	return 3
end

local function TierCost(o, tier)
	if tier == 1 then
		return o.perPoint
	elseif tier == 2 then
		return o.craft.net
	end
	return nil
end

-- The strict order for a fresh ranking: tier, then the cheaper point (or craft), then the name.
function ns.Better(a, b)
	local ta, tb = Tier(a), Tier(b)
	if ta ~= tb then
		return ta < tb
	end
	local ca, cb = TierCost(a, ta), TierCost(b, tb)
	if ca and cb and ca ~= cb then
		return ca < cb
	end
	return (a.name or "") < (b.name or "")
end

-- a has earned the place above b: a better tier, or a point (or craft) cheaper by more than STEADY.
function ns.Clearly(a, b)
	local ta, tb = Tier(a), Tier(b)
	if ta ~= tb then
		return ta < tb
	end
	local ca, cb = TierCost(a, ta), TierCost(b, tb)
	if not (ca and cb) then
		return false
	end
	return ca < cb - math.max(math.abs(cb) * ns.STEADY, 1)
end

-- A fresh ranking (list, best first) put in the previous order (prev: recipe id -> place), new
-- recipes after the known ones, then each recipe moved up past every one it clearly beats. Small
-- swings in odds or prices leave the list alone. Returns the list and its id -> place map.
function ns.Steady(list, prev)
	local out, fresh = {}, {}
	for i, o in ipairs(list) do
		out[i], fresh[o] = o, i
	end
	if prev then
		local function key(o)
			return prev[o.id] or (100000 + fresh[o])
		end
		table.sort(out, function(a, b)
			return key(a) < key(b)
		end)
		for i = 2, #out do
			local j = i
			while j > 1 and ns.Clearly(out[j], out[j - 1]) do
				out[j], out[j - 1] = out[j - 1], out[j]
				j = j - 1
			end
		end
	end
	local place = {}
	for i, o in ipairs(out) do
		place[o.id] = i
	end
	return out, place
end

-- -------------------------------------------------------------------- prices

-- An item's name; "item <id>" while the client has not loaded it, and then it asks the server, so
-- GET_ITEM_INFO_RECEIVED redraws the panel and the route with the name (owner, 2026-12-20: "when i
-- hover swiftness potion it says item 2534 or whatever instead of the name").
local function ItemName(id)
	local name = C_Item and Call(C_Item.GetItemNameByID, id)
	if type(name) == "string" and name ~= "" and not Secret(name) then
		return name
	end
	if type(id) == "number" and C_Item and type(C_Item.RequestLoadItemDataByID) == "function" then
		ns.waiting = ns.waiting or {}
		if not ns.waiting[id] then
			ns.waiting[id] = true
			pcall(C_Item.RequestLoadItemDataByID, id)
		end
	end
	return "item " .. id
end
ns.ItemName = ItemName

-- A crafted item's vendor price and stack size, and whether the client had it cached (both are nil
-- until it does).
local function ItemFacts(id)
	if not (C_Item and C_Item.GetItemInfo) then
		return nil, nil, false
	end
	local ok, name, _, _, _, _, _, _, stack, _, _, sell = pcall(C_Item.GetItemInfo, id)
	if ok and name then
		return Num(sell), Num(stack), true
	end
	return nil, nil, false
end

-- An auction price older than root.STALE_DAYS (3) is flagged and loses to a vendor price.
function ns.Stale(age)
	return root.AuctionStale(age)
end

-- Option prices (0.38.0, owner 2026-12-07: "we need to like heavily lean toward the current prices
-- tho ... maybe its a toggle defaulted to current but with some protection or warning about low
-- volume low price listings. the other side of the toggle would show the median and resort the
-- items accordingly"). "usual": the median daily price of Market Movers' record (root.PriceInfo),
-- up to a week; the current price stands in until the record has a day before today.
--
-- "now" (the default) prices what buying the grind's materials costs now (0.39.0; owner, on
-- 0.38.0's "few listed" mark: "someone lists one for 75s trying to get other people to list that
-- low but theres no volume to actually buy enough mithril for your craft grinding"):
-- - A material searched at the auction house in the last DEPTH_HOURS (Depth.lua): the cheapest
--   listings that cover the units the grind needs, averaged.
-- - Otherwise Auctionator's lowest listing, unless it is under LOW x the usual price: then it is
--   taken for a lone low listing, priced at the usual and marked "low listing" (Check Prices, or a
--   search for it, shows whether more sell that low).
-- - Fewer listed than the grind needs: marked "not enough listed".
-- The grind: the crafts of the next BATCH_POINTS points at the odds (ns.BatchCrafts).
ns.LOW = root.LOW_LISTING -- Core/Prices.lua, shared with Least Valuable
ns.BATCH_POINTS = 10
ns.BATCH_CRAFTS = 10 -- crafts priced where there are no odds (a recipe's tooltip)

local function AgeOf(at)
	local now = type(time) == "function" and Num(time())
	if type(at) ~= "number" or not now then
		return nil
	end
	return math.max(math.floor((now - at) / 86400), 0)
end

-- An item's auction price under option prices: { price, age (days), info (root.PriceInfo), usual
-- (the usual price was taken), depth (ns.BuyCost: priced from a search), low (the listing taken for
-- bait), short (the units listed, fewer than need) }, or nil. need: the units to buy; nil prices
-- one as listed, with no depth or bait check (what the crafted item sells for).
function ns.AuctionOf(id, need)
	local info = root.PriceInfo(id)
	if ns.db.prices == "usual" and info and info.usual then
		return { price = info.usual, age = AgeOf(info.at), info = info, usual = true }
	end
	if need then
		local d = ns.BuyCost and ns.BuyCost(id, need)
		if d then
			return { price = d.each, age = 0, info = info, depth = d, short = d.short and d.seen or nil }
		end
	end
	local a = root.AuctionPrice(id)
	if not a then
		return nil
	end
	local q = { price = a, age = root.AuctionAge(id), info = info }
	if need then
		local usual = info and Num(info.usual)
		if usual and a < ns.LOW * usual then
			q.low, q.price = a, usual
		end
		local units = info and Num(info.units)
		if units and units < need then
			q.short = units
		end
	end
	return q
end

-- Copper for one of an item when buying need of them, where it came from ("vendor" or "ah"), and
-- for an auction price ns.AuctionOf's record: the cheaper of a vendor price seen at a merchant and
-- the auction price, except that a stale auction price never beats a vendor price. nil when
-- neither is known.
function ns.UnitCost(itemID, need)
	local v = ns.db.vendor and ns.db.vendor[itemID]
	local q = ns.AuctionOf(itemID, need or 1)
	local a = q and q.price
	if v and a then
		if v <= a or ns.Stale(q.age) then
			return v, "vendor"
		end
		return a, "ah", q
	end
	if v then
		return v, "vendor"
	end
	if a then
		return a, "ah", q
	end
	return nil
end

-- The crafts the next BATCH_POINTS points take with a recipe at the odds (fewer when grey comes
-- first): what its materials are priced for. Orange gives a point a craft.
function ns.BatchCrafts(o)
	local r, eff = type(o) == "table" and o.r, type(o) == "table" and o.eff
	if o.capped or not (r and eff) then
		return ns.BATCH_CRAFTS
	end
	local k = ns.Scale().k or 1
	local n = 0
	for s = eff, math.min(eff + ns.BATCH_POINTS, r.g) - 1 do
		local curve = ns.Curve(s, r)
		local chance = curve and math.min(1, k * curve) or 1
		n = n + 1 / math.max(chance, 0.05)
	end
	return math.max(1, math.ceil(n))
end

-- What one craft costs: { cost, missing, reagents = { {id, qty, unit, source, age} }, out, outQty,
-- resale, resaleSource, resaleAge, unsold, net, stale }. cost (and net) are nil when a reagent has no
-- price; missing names it. stale: the oldest stale auction price used, in days.
--
-- The result is worth its vendor price, or its auction price after the cut when that is more
-- (option resaleAH, on by default since 0.28.0). An auction price counts only for a result that
-- stacks (potions, bars, bolts): many sellers make that price. For one that does not (armor,
-- weapons, bags) a single listing sets it, so it counts at no more than the usual price when Market
-- Movers knows one (resaleCapped), and only with option resaleGear (on by default since 0.42.3,
-- owner: "just using vendor for gear feels wrong"); resaleGear marks such a result. With the option
-- off, unsold holds what it would have brought, for the tooltip. A result the client has not cached yet has no stack
-- size: it is valued at nothing for now and noted in ns.waiting, and GET_ITEM_INFO_RECEIVED
-- re-prices the panel (loading names it, for Plan Route). sch: a schematic to price instead of the client's (recipe profit's fallback).
-- crafts: how many crafts the materials are bought for (ns.BatchCrafts; BATCH_CRAFTS by default).
-- sold: how many crafts' results are sold, for the fade (Market.lua); none without it. Only Plan
-- Route gives it, the crafts it makes (owner, 2026-12-20: "dont do it over ten points, only in the
-- planner when we know how many points to go for", after the panel's 10-point fade put an Iron
-- Hammer at 77% at 8s a point against a 15s profit).
-- Each reagent also carries need (units for those crafts) and AuctionOf's usual, depth, low and
-- short; res.low and res.short list the reagents marked, res.depth counts those priced by a search.
function ns.CraftCost(id, unknown, sch, crafts, sold)
	local T = C_TradeSkillUI
	sch = sch or (T and Call(T.GetRecipeSchematic, id, false))
	if type(sch) ~= "table" and unknown then
		sch = ns.DataSchematic(id)
	end
	if type(sch) ~= "table" then
		return nil
	end
	local basic = Enum and Enum.CraftingReagentType and Enum.CraftingReagentType.Basic
	crafts = math.max(1, math.floor(Num(crafts) or ns.BATCH_CRAFTS))
	sold = Num(sold) and sold > 0 and sold or nil
	local res = { cost = 0, reagents = {}, resale = 0, fromData = sch.fromData, crafts = crafts, sold = sold }
	for _, slot in ipairs(type(sch.reagentSlotSchematics) == "table" and sch.reagentSlotSchematics or {}) do
		local qty = Num(slot.quantityRequired)
		if qty and qty > 0 and (basic == nil or slot.reagentType == nil or slot.reagentType == basic) then
			local need = qty * crafts
			local bestId, bestUnit, bestSrc, bestQ
			for _, rg in ipairs(type(slot.reagents) == "table" and slot.reagents or {}) do
				local rid = Num(rg.itemID)
				if rid and rid > 0 then
					local unit, src, q = ns.UnitCost(rid, need)
					if not bestId or (unit and (not bestUnit or unit < bestUnit)) then
						bestId, bestUnit, bestSrc, bestQ = rid, unit, src, q
					end
				end
			end
			if bestId then
				local q = bestQ or {}
				local rg = { id = bestId, qty = qty, need = need, unit = bestUnit, source = bestSrc, age = q.age }
				rg.usual, rg.depth, rg.low, rg.short = q.usual, q.depth, q.low, q.short
				res.reagents[#res.reagents + 1] = rg
				for _, mark in ipairs({ "low", "short" }) do
					if rg[mark] then
						res[mark] = res[mark] or {}
						res[mark][#res[mark] + 1] = rg
					end
				end
				if rg.depth then
					res.depth = (res.depth or 0) + 1
				end
				local bestAge = rg.age
				if ns.Stale(bestAge) and (not res.stale or bestAge > res.stale) then
					res.stale = bestAge
				end
				if bestUnit then
					res.cost = res.cost + qty * bestUnit
				elseif not res.missing then
					res.missing = ItemName(bestId)
				end
			end
		end
	end
	if res.missing then
		res.cost = nil
	end
	local out = Num(sch.outputItemID)
	if out and out > 0 then
		local qmin = Num(sch.quantityMin) or 1
		local qmax = Num(sch.quantityMax) or qmin
		res.out, res.outQty = out, (qmin + qmax) / 2
		if ns.db.resale then
			local sell, stack, cached = ItemFacts(out)
			if not cached then
				ns.waiting = ns.waiting or {}
				ns.waiting[out] = true
				res.loading = out -- Plan Route plans again once it is here
			end
			local each, src = sell or 0, "vendor"
			if ns.db.resaleAH and cached then
				local q = ns.AuctionOf(out)
				local ah, age = q and q.price, q and q.age
				res.resaleUsual = q and q.usual or nil
				if ah and ns.Stale(age) then
					ah = nil -- an old price is no promise the result still sells for it
				end
				local after = ah and ah * (1 - CUT)
				local gear = not (stack and stack > 1)
				if after and gear then
					-- One listing sets a gear price: never count more than its usual price, so one high
					-- listing does not make a craft look cheap. Market Movers leaves gear out of its
					-- record, so Skill-Up's own (Market.lua, 0.63.0) gives it.
					local mk = ns.MarketOf and ns.MarketOf(out)
					local usual = (q.info and Num(q.info.usual)) or (mk and Num(mk.usual))
					if usual and usual * (1 - CUT) < after then
						after, res.resaleCapped = usual * (1 - CUT), true
					end
				end
				if after and after > each then
					if ns.db.resaleGear or not gear then
						each, src, res.resaleAge, res.resaleGear = after, "ah", age, gear or nil
						-- Selling many fades the price (Market.lua): the crafts' results average less
						-- than the first, by how many of the item the house usually lists.
						local units = (sold or 0) * res.outQty
						if units > 0 and ns.DecayTotal then
							local half, mk = ns.HalfLife(out, not gear)
							res.resaleFirst, res.resaleSell, res.resaleHalf = after, sell or 0, half
							res.resaleListed = mk and mk.listed or nil
							each = ns.DecayTotal(sell or 0, after, units, half) / units
						end
					else
						res.unsold = after * res.outQty
					end
				else
					res.resaleCapped = nil
				end
			end
			res.resale, res.resaleSource = each * res.outQty, each > 0 and src or nil
		end
	end
	if res.cost then
		res.net = res.cost - res.resale
	end
	return res
end

local function IsReagentClass(id)
	if not (C_Item and C_Item.GetItemInfoInstant) then
		return true
	end
	local ok, _, _, _, _, _, classID = pcall(C_Item.GetItemInfoInstant, id)
	classID = ok and Num(classID) or nil
	return classID == TRADE_GOODS or classID == REAGENT
end

-- Notes the price of every trade good the open merchant sells. Returns how many changed.
function ns.LearnMerchant()
	if not (GetMerchantNumItems and GetMerchantItemID and C_MerchantFrame and C_MerchantFrame.GetItemInfo) then
		return 0
	end
	local n = Num(Call(GetMerchantNumItems))
	if not n then
		return 0
	end
	local vendor, changed = ns.db.vendor, 0
	local count = 0
	for _ in pairs(vendor) do
		count = count + 1
	end
	for i = 1, n do
		local id = Num(Call(GetMerchantItemID, i))
		local info = Call(C_MerchantFrame.GetItemInfo, i)
		if id and type(info) == "table" and not info.hasExtendedCost then
			local price, stack = Num(info.price), Num(info.stackCount)
			if price and price > 0 and stack and stack > 0 and IsReagentClass(id) then
				local unit = price / stack
				local known = vendor[id]
				if (known == nil and count < MAX_VENDOR) or (known and unit < known) then
					if known == nil then
						count = count + 1
					end
					vendor[id] = unit
					changed = changed + 1
				end
			end
		end
	end
	return changed
end

-- -------------------------------------------------------------------- ranking

-- The profession open in the crafting window: { line, lvl, mod, max, name } or nil.
-- Cached for the current frame: every recipe row asks.
local profCache
function ns.OpenProfession()
	local now = GetTime and GetTime() or 0
	if profCache and profCache.t == now then
		return profCache.p
	end
	local p
	local T = C_TradeSkillUI
	if T and ns.Data then
		local base, child = Call(T.GetBaseProfessionInfo), Call(T.GetChildProfessionInfo)
		local bid = type(base) == "table" and Num(base.professionID) or nil
		local cid = type(child) == "table" and Num(child.professionID) or nil
		local line = bid and ns.Data.lines[bid] and bid or nil
		if not line and cid then
			for l, d in pairs(ns.Data.lines) do
				if d.child == cid or l == cid then
					line = l
					break
				end
			end
		end
		if line then
			local lvl, mod, max = FromInfo(child)
			if not lvl then
				lvl, mod, max = FromInfo(base)
			end
			if lvl then
				local name = type(child) == "table" and child.professionName or nil
				if Secret(name) or type(name) ~= "string" or name == "" then
					name = type(base) == "table" and base.professionName or nil
				end
				p = { line = line, lvl = lvl, mod = mod, max = max, name = type(name) == "string" and not Secret(name) and name or nil }
			end
		end
	end
	profCache = { t = now, p = p }
	return p
end

function ns.ForgetProfession()
	profCache = nil
end

-- Everything shown for one recipe at the open profession's skill. withCost adds the craft's cost
-- and the expected gold per skill point (perPoint). skill: a recipe you do not know has no arrow,
-- so it is held against this skill (ns.UnknownSkill); info is then false.
function ns.Evaluate(id, info, prof, withCost, skill)
	local r = ns.Recipe(id)
	prof = prof or ns.OpenProfession()
	if not (r and prof and prof.lvl) then
		return nil
	end
	if info == nil then
		info = C_TradeSkillUI and Call(C_TradeSkillUI.GetRecipeInfo, id)
	end
	local clientBand = not skill and type(info) == "table" and ns.BandOf(info.relativeDifficulty) or nil
	local eff = skill or ns.EffectiveSkill(r, prof.lvl, prof.mod, clientBand)
	local band = clientBand or (eff and ns.Band(eff, r))
	if not band then
		return nil
	end
	local o = ns.Odds(r, eff, band)
	o.id, o.r, o.skill, o.eff = id, r, eff or prof.lvl, eff
	if prof.max and prof.max > 0 and prof.lvl >= prof.max then
		o.capped, o.chance, o.perCraft = true, 0, 0
		o.cap = prof.max -- names the rank to learn next (NextRank.lua)
	end
	if withCost then
		o.craft = ns.CraftCost(id, skill ~= nil, nil, ns.BatchCrafts(o))
		if o.craft and o.craft.net and o.perCraft and o.perCraft > 0 then
			o.perPoint = o.craft.net / o.perCraft
		end
	end
	return o
end

-- -------------------------------------------------------------------- recipes you do not know

-- Option unknown (0.34.0, owner's request 2026-12-05): the panel also ranks the recipes you could
-- learn at your skill but have not. Which recipes can be learned, how and at what skill comes from
-- Reagent Uses' generated data (Forever's client tables and the classic-db's trainers and recipe
-- sources): the bundle carries it, and KW Skill-Up Odds embeds it. It leaves out recipes nothing
-- teaches, which Skill-Up's own table still holds.

local function LearnData()
	local R = root.features and root.features.reagents
	local D = type(R) == "table" and R.Data or nil
	if type(D) == "table" and type(D.recipes) == "table" then
		return D
	end
	return nil
end
ns.LearnData = LearnData

local byLine -- profession line -> { recipe ids in LearnData }
local function LearnableOn(line)
	local D = LearnData()
	if not D then
		return nil
	end
	if not byLine then
		byLine = {}
		for id, rec in pairs(D.recipes) do
			if type(rec) == "table" and type(rec[1]) == "number" then
				local t = byLine[rec[1]] or {}
				t[#t + 1] = id
				byLine[rec[1]] = t
			end
		end
	end
	return byLine[line]
end

-- The skill a recipe can be learned at, its source letters (T trainer, V vendor, D drop, F fishing,
-- Q quest, R a recipe item from somewhere unknown, "" not in the data) and whether the skill is a
-- stand-in. nil for a recipe the profession starts with (S), and for one the data does not hold.
-- With no skill in the data, its yellow skill stands in: a recipe can always be learned by then.
function ns.LearnAt(id)
	local D = LearnData()
	local rec = D and D.recipes[id]
	local r = ns.Recipe(id)
	if type(rec) ~= "table" or not r then
		return nil
	end
	local src = type(rec[5]) == "string" and rec[5] or ""
	if src:find("S", 1, true) then
		return nil
	end
	local learn = type(rec[6]) == "number" and rec[6] > 0 and rec[6] or nil
	return learn or r.y, src, learn == nil
end

-- An unknown recipe's reagents when the client gives no schematic for it: the data's uses table
-- (material -> recipe, count, ...), turned around once. The result is left out: the data has no
-- count for it.
local reagentsOf
function ns.DataSchematic(id)
	local D = LearnData()
	if not (D and type(D.uses) == "table") then
		return nil
	end
	if not reagentsOf then
		reagentsOf = {}
		for item, list in pairs(D.uses) do
			if type(list) == "table" then
				for i = 1, #list - 1, 2 do
					local rid, qty = list[i], list[i + 1]
					local t = reagentsOf[rid] or {}
					t[#t + 1] = { reagents = { { itemID = item } }, quantityRequired = qty }
					reagentsOf[rid] = t
				end
			end
		end
	end
	local slots = reagentsOf[id]
	return slots and { reagentSlotSchematics = slots, fromData = true } or nil
end

-- Which skill the recipes you know matched their arrows with, per profession line: { bonus, base }
-- counts, from the last ranking. Only recipes where the two disagree count.
local votes = {}

-- The skill a recipe you do not know is held against. It has no arrow to tell the base skill from
-- base plus bonus (racials), so the recipes you know decide; base when none had to.
function ns.UnknownSkill(prof)
	local mod = prof.mod or 0
	local v = votes[prof.line]
	if mod ~= 0 and v and v.bonus > v.base then
		return prof.lvl + mod
	end
	return prof.lvl
end

local function SpellName(id)
	local name = C_Spell and Call(C_Spell.GetSpellName, id)
	if type(name) == "string" and name ~= "" and not Secret(name) then
		return name
	end
	return nil
end

-- One recipe you do not know, as the panel shows it: nil when you could not learn it at your skill
-- or it cannot give a point. o.unknown, o.src, o.learn, o.learnGuessed say how to learn it.
function ns.EvaluateUnknown(id, prof, withCost, info)
	prof = prof or ns.OpenProfession()
	if not (prof and prof.lvl) then
		return nil
	end
	local learn, src, guessed = ns.LearnAt(id)
	if not learn or prof.lvl < learn then
		return nil
	end
	local o = ns.Evaluate(id, false, prof, withCost, ns.UnknownSkill(prof))
	if not o or o.band == "grey" then
		return nil
	end
	o.unknown, o.src, o.learn, o.learnGuessed = true, src, learn, guessed
	local made = LearnData().recipes[id][4]
	made = type(made) == "number" and made > 0 and made or nil
	local name = type(info) == "table" and not Secret(info.name) and type(info.name) == "string" and info.name or nil
	o.name = name or SpellName(id) or (made and ItemName(made)) or ("recipe " .. id)
	o.icon = type(info) == "table" and Num(info.icon)
		or (made and C_Item and Num(Call(C_Item.GetItemIconByID, made)))
		or (C_Spell and Num(Call(C_Spell.GetSpellTexture, id)))
	return o
end

-- The recipes of the open profession that can still give a point, cheapest point first: the ones
-- you know, and with option unknown the ones you could learn now.
function ns.Rank(prof)
	prof = prof or ns.OpenProfession()
	if not prof then
		return nil
	end
	local list, known = {}, {}
	local v = { bonus = 0, base = 0 }
	local mod = prof.mod or 0
	local T = C_TradeSkillUI
	for id in pairs(ns.Data.lines[prof.line].recipes) do
		local info = T and Call(T.GetRecipeInfo, id)
		if type(info) == "table" and info.learned then
			known[id] = true
			if info.canSkillUp ~= false and not info.disabled then
				local o = ns.Evaluate(id, info, prof, true)
				if o and o.band ~= "grey" then
					o.name = not Secret(info.name) and info.name or ItemName(id)
					o.icon = Num(info.icon)
					list[#list + 1] = o
				end
				if o and o.eff and mod ~= 0 and ns.Band(prof.lvl, o.r) ~= ns.Band(prof.lvl + mod, o.r) then
					if o.eff == prof.lvl + mod then
						v.bonus = v.bonus + 1
					else
						v.base = v.base + 1
					end
				end
			end
		end
	end
	votes[prof.line] = v
	if ns.db.unknown then
		for _, id in ipairs(LearnableOn(prof.line) or {}) do
			if not known[id] and ns.Recipe(id) then
				local info = T and Call(T.GetRecipeInfo, id)
				if not (type(info) == "table" and info.learned) then
					local o = ns.EvaluateUnknown(id, prof, true, info)
					-- Sold only to the other side, and no other way to learn it: not offered (0.37.0).
					-- Or one that needs a specialization you lack, or only the other side's trainers teach
					-- (0.42.4).
					if o and not (ns.OtherSideOnly and ns.OtherSideOnly(id, o.src)) and not ns.CannotLearn(id) then
						list[#list + 1] = o
					end
				end
			end
		end
	end
	table.sort(list, ns.Better)
	return list, prof
end
