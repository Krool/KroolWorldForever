-- Skill-Up Odds behavior checks. Runs after stubs.lua and the whole bundle.

local failures, count = 0, 0
local realPrint = print
local function check(label, got, want)
	count = count + 1
	if got ~= want then
		failures = failures + 1
		realPrint("FAIL: " .. label .. " (got " .. tostring(got) .. ", want " .. tostring(want) .. ")")
	else
		realPrint("ok:   " .. label)
	end
end
local function has(list, needle)
	for _, l in ipairs(list) do
		if tostring(l):find(needle, 1, true) then
			return true
		end
	end
	return false
end
local function capture(fn)
	local out = {}
	print = function(...)
		local t = {}
		for i = 1, select("#", ...) do
			t[#t + 1] = tostring((select(i, ...)))
		end
		out[#out + 1] = table.concat(t, " ")
	end
	local ok, err = pcall(fn)
	print = realPrint
	if not ok then
		error(err)
	end
	return out
end

local root = __ns
local ns = root.features.skillup

local VEST, BOOTS, ROBE, CLOAK, SHIRT, BANDAGE = 2385, 2386, 2389, 2387, 2393, 3275
local BOLT, THREAD, VEST_ITEM, BOOTS_ITEM = 2996, 2320, 2568, 2569
Recipes[VEST] = { name = "Brown Linen Vest", line = 197, y = 45, g = 70 }
Recipes[BOOTS] = { name = "Linen Boots", line = 197, y = 65, g = 100 }
Recipes[ROBE] = { name = "Red Linen Robe", line = 197, y = 50, g = 85 }
Recipes[CLOAK] = { name = "Linen Cloak", line = 197, y = 35, g = 60 }
Recipes[SHIRT] = { name = "Brown Linen Shirt", line = 197, y = 35, g = 60, learned = false }
Recipes[BANDAGE] = { name = "Linen Bandage", line = 129, y = 30, g = 60 }
Items[BOLT] = { name = "Bolt of Linen Cloth", class = 7 }
Items[THREAD] = { name = "Coarse Thread", class = 7 }
Items[VEST_ITEM] = { name = "Brown Linen Vest", sell = 300, class = 4 }
Items[BOOTS_ITEM] = { name = "Linen Boots", sell = 100, class = 4 }
Items[999] = { name = "Some Armor", class = 4 }
Schematics[VEST] = { out = VEST_ITEM, reagents = { { BOLT, 1 }, { THREAD, 1 }, { 5000, 1, Enum.CraftingReagentType.Modifying } } }
Schematics[BOOTS] = { out = BOOTS_ITEM, reagents = { { BOLT, 2 }, { THREAD, 1 } } }
Schematics[ROBE] = { out = 2572, reagents = { { BOLT, 2 } } }
Schematics[CLOAK] = { out = 2570, reagents = { { BOLT, 1 } } }
Skill[197], Skill[129] = 50, 40

local function Craft(id, guid, gain, opts)
	opts = opts or {}
	local line = Recipes[id].line
	FireEvent("UNIT_SPELLCAST_START", "player", guid, id)
	FireEvent("UNIT_SPELLCAST_SUCCEEDED", "player", guid, id)
	Skill[line] = Skill[line] + gain
	if not opts.wait then
		RunTimers()
	end
end

-- ---------------------------------------------------------------- lifecycle

FireEvent("ADDON_LOADED", "KroolWorldForever")
local db = KroolWorldForeverDB.features.skillup
check("feature slice created", type(db), "table")
check("on by default", db.enabled, true)
check("list odds on by default", db.list, true)
check("panel on by default", db.panel, true)
check("resale on by default", db.resale, true)
check("results valued at auction by default", db.resaleAH, true)
check("gear too, by default (0.42.3)", db.resaleGear, true)
check("measuring on by default", db.learn, true)
check("recipes you do not know: off by default", db.unknown, false)
check("craft profit on recipe tooltips: on by default", db.profit, true)
check("prices: current by default", db.prices, "now")
check("route: vendor recipes on, auction recipes off, up to 10 gold, by default (0.62.0)", db.routeVendor == true and db.routeAuction == false and db.routeMax == 10, true)
check("stats are not an option", ns.options[13], nil)
capture(function()
	FireEvent("PLAYER_LOGIN")
end)
check("enabled after login", ns.enabled, true)
check("/kwu registered", SLASH_KROOLWORLDFOREVER_SKILLUP1, "/kwu")
check("hub icon", ns.icon, "Interface\\Icons\\Trade_BlackSmithing")
check("hub blurb", type(ns.blurb), "string")
check("hub status before any craft", ns.HubStatus():find("No crafts measured", 1, true) ~= nil, true)
check("hooked Auctionator's scans", #AuctionatorCallbacks, 1)
check("and knows it", ns.auctionHooked, true)

-- ---------------------------------------------------------------- data and bands

local r = ns.Recipe(VEST)
check("data build is a Forever build (run.js checks it matches the API allowlist)", tostring(ns.Data.build):match("^1%.60%.%d+%.%d+$") ~= nil, true)
check("vest yellow", r.y, 45)
check("vest grey", r.g, 70)
check("vest profession", r.line, 197)
check("vest child line", r.child, 2948)
check("bandage is first aid", ns.Recipe(BANDAGE).line, 129)
local total = 0
for _, L in pairs(ns.Data.lines) do
	for _ in pairs(L.recipes) do
		total = total + 1
	end
end
check("every recipe is in the data", total, 2545)
check("unknown recipe", ns.Recipe(123456789), nil)
check("secret recipe id", ns.Recipe(Secret()), nil)
check("green halfway", ns.Green(r), 57)
check("44 orange", ns.Band(44, r), "orange")
check("45 yellow", ns.Band(45, r), "yellow")
check("56 yellow", ns.Band(56, r), "yellow")
check("57 green", ns.Band(57, r), "green")
check("69 green", ns.Band(69, r), "green")
check("70 grey", ns.Band(70, r), "grey")
check("bin at yellow", ns.Bin(45, r), 1)
check("bin 50", ns.Bin(50, r), 3)
check("bin 57", ns.Bin(57, r), 5)
check("bin 69", ns.Bin(69, r), 10)
check("no bin at grey", ns.Bin(70, r), nil)
check("no bin when orange", ns.Bin(44, r), nil)
check("bin range text", ns.BinRange(3), "20-30%")
check("the line: 100% at yellow", ns.Line(45, r), 1)
check("the line at 50", ns.Line(50, r), 0.8)
check("the line on the last point before grey", ns.Line(69, r), 1 / 25)
check("no line at grey", ns.Line(70, r), nil)
check("no line when orange", ns.Line(44, r), nil)
check("arrow optimal is orange", ns.BandOf(Enum.TradeskillRelativeDifficulty.Optimal), "orange")
check("arrow easy is green", ns.BandOf(Enum.TradeskillRelativeDifficulty.Easy), "green")
check("secret arrow", ns.BandOf(Secret()), nil)
check("base skill matches the arrow", ns.EffectiveSkill(r, 50, 0, "yellow"), 50)
check("arrow disagrees: not counted", ns.EffectiveSkill(r, 50, 0, "green"), nil)
check("bonus explains the arrow", ns.EffectiveSkill(r, 50, 10, "green"), 60)
check("no arrow, no bonus: base", ns.EffectiveSkill(r, 50, 0, nil), 50)
check("no arrow, a bonus: unsure", ns.EffectiveSkill(r, 50, 10, nil), nil)
local lo, hi = ns.Wilson(5, 10)
check("wilson brackets the rate", lo < 0.5 and hi > 0.5, true)
check("wilson of nothing", select(2, ns.Wilson(0, 0)), 1)

-- ---------------------------------------------------------------- following crafts

local st = ns.Stats()
Craft(VEST, "Cast-1", 1)
check("a point counted in its range", st.bins[3].n, 1)
check("as a success", st.bins[3].up, 1)
check("with the point the line expected", st.bins[3].exp, 0.8)
check("recipe counter", st.recipes[VEST].n, 1)
check("raw log kept", st.log[1], "2385:50:0:1:y:" .. Now)
check("last craft", ns.last.gain, 1)
check("skill read through the recipe api", ns.source, "recipe")

Craft(VEST, "Cast-2", 0)
check("no point counted too", st.bins[3].n, 2)
check("not a success", st.bins[3].up, 1)

FireEvent("UNIT_SPELLCAST_START", "player", "Cast-3", VEST)
FireEvent("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-3", VEST)
check("waiting for the result", ns.Pending() ~= nil, true)
Skill[197] = 52
FireEvent("SKILL_LINES_CHANGED")
check("a skill change counts it at once", ns.Pending(), nil)
check("counted before the timer", st.bins[3].up, 2)
RunTimers()
check("the timer does not count it twice", st.bins[3].n, 3)

FireEvent("UNIT_SPELLCAST_START", "player", "Cast-4", VEST)
FireEvent("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-4", VEST)
FireEvent("UNIT_SPELLCAST_START", "player", "Cast-5", VEST)
check("the next cast's start does not count the last one", st.bins[3].n, 3)
FireEvent("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-5", VEST)
check("the next craft's success does", st.bins[3].n, 4)
RunTimers()
check("and then itself", st.bins[3].n, 5)

-- Crafting several at once: the next cast starts before the last craft's point arrives (review of
-- 1,827 crafts, 2026-12-01: every logged +2 was a 0 then a 2).
local function LastGains(k)
	local t = {}
	for i = #st.log - k + 1, #st.log do
		t[#t + 1] = st.log[i]:match("^%d+:%d+:%-?%d+:(%d+)")
	end
	return table.concat(t, " ")
end
Skill[197] = 52
FireEvent("UNIT_SPELLCAST_START", "player", "Race-1", VEST)
FireEvent("UNIT_SPELLCAST_SUCCEEDED", "player", "Race-1", VEST)
FireEvent("UNIT_SPELLCAST_START", "player", "Race-2", VEST) -- read 52: the point is not in yet
Skill[197] = 53
FireEvent("SKILL_LINES_CHANGED") -- Race-1's point lands while Race-2 casts
check("race: the point goes to the craft that gave it", ns.last.gain, 1)
FireEvent("UNIT_SPELLCAST_SUCCEEDED", "player", "Race-2", VEST)
check("race: the casting craft's reading moved up", ns.Pending().lvl, 53)
RunTimers()
check("race: one point, one craft", LastGains(2), "1 0")
-- The same, with no skill-change event: the next success settles it.
FireEvent("UNIT_SPELLCAST_START", "player", "Race-3", VEST)
FireEvent("UNIT_SPELLCAST_SUCCEEDED", "player", "Race-3", VEST)
FireEvent("UNIT_SPELLCAST_START", "player", "Race-4", VEST)
Skill[197] = 54
FireEvent("UNIT_SPELLCAST_SUCCEEDED", "player", "Race-4", VEST)
Skill[197] = 55
RunTimers()
check("race without the event: each craft its own point", LastGains(2), "1 1")
-- A craft still casting holds the last one's timer: its success settles it.
FireEvent("UNIT_SPELLCAST_START", "player", "Race-5", VEST)
FireEvent("UNIT_SPELLCAST_SUCCEEDED", "player", "Race-5", VEST)
FireEvent("UNIT_SPELLCAST_START", "player", "Race-6", VEST)
local logged5 = #st.log
local held = Timers[1]
table.remove(Timers, 1)
held() -- the timer's first round, while Race-6 casts
check("the timer waits while a newer craft casts", #st.log, logged5)
Skill[197] = 56
FireEvent("UNIT_SPELLCAST_SUCCEEDED", "player", "Race-6", VEST)
RunTimers()
check("then the craft gets its point", LastGains(2), "1 0")
-- A cast that never ends does not hold the last craft forever.
FireEvent("UNIT_SPELLCAST_START", "player", "Race-7", VEST)
FireEvent("UNIT_SPELLCAST_SUCCEEDED", "player", "Race-7", VEST)
FireEvent("UNIT_SPELLCAST_START", "player", "Race-8", VEST) -- interrupted: no success follows
RunTimers()
check("an interrupted cast holds it only a few rounds", ns.Pending(), nil)
FireEvent("UNIT_SPELLCAST_START", "player", "Race-9", VEST)
FireEvent("UNIT_SPELLCAST_SUCCEEDED", "player", "Race-9", VEST)
RunTimers()
Skill[197] = 50

local orange = st.orange.n
Craft(BOOTS, "Cast-6", 1)
check("orange counted apart", st.orange.n, orange + 1)
check("orange success", st.orange.up, 1)
check("orange not in a range", st.bins[1].n, 0)

local skipped = st.skipped
FireEvent("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-7", VEST)
check("instant craft without a reading: skipped", st.skipped, skipped + 1)
check("and not waiting", ns.Pending(), nil)

FireEvent("UNIT_SPELLCAST_START", "party1", "Cast-8", VEST)
FireEvent("UNIT_SPELLCAST_SUCCEEDED", "party1", "Cast-8", VEST)
check("someone else's craft is ignored", ns.Pending(), nil)
FireEvent("UNIT_SPELLCAST_START", "player", "Cast-9", Secret())
FireEvent("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-9", Secret())
check("a secret spell is ignored", ns.Pending(), nil)
FireEvent("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-10", 6603)
check("a spell that is no recipe is ignored", ns.Pending(), nil)

local binTotal = st.bins[3].n + st.bins[4].n
SkillMax = Skill[197]
skipped = st.skipped
Craft(VEST, "Cast-11", 0)
check("at the cap: skipped", st.skipped, skipped + 1)
check("at the cap: not counted", st.bins[3].n + st.bins[4].n, binTotal)
SkillMax = 75

ForceBand[VEST] = Enum.TradeskillRelativeDifficulty.Easy
local mismatch = st.mismatch
Craft(VEST, "Cast-12", 0)
check("arrow disagrees: counted as a mismatch", st.mismatch, mismatch + 1)
SkillMod = 10
Craft(VEST, "Cast-13", 1)
check("a bonus that explains the arrow counts", st.bins[ns.Bin(Skill[197] - 1 + 10, r)].n >= 1, true)
SkillMod = 0
ForceBand[VEST] = nil

root.SetOption(ns, "learn", false)
local logged = #st.log
Craft(VEST, "Cast-14", 1)
check("measuring off: nothing recorded", #st.log, logged)
root.SetOption(ns, "learn", true)

-- ---------------------------------------------------------------- odds

local function Milli(x)
	return math.floor(x * 1000 + 0.5)
end

-- Stats from before 0.30.2 were counted with the race: they are rebuilt once from the raw log. A
-- craft's gain is the next craft's starting skill on the same profession minus its own, a 2's extra
-- point goes to the nearest 0 in the run, and crafts older than the log are dropped.
db.stats = { orange = { n = 0, up = 0, pts = 0 }, grey = { n = 0, up = 0, pts = 0 }, bins = {}, recipes = {}, skipped = 3, mismatch = 9, v = 2 }
for i = 1, 10 do
	db.stats.bins[i] = { n = 0, up = 0, pts = 0, exp = 0 }
end
db.stats.bins[5] = { n = 40, up = 20, pts = 20, exp = 22 } -- older than the log
db.stats.log = {
	"3275:20:0:1:o:100", -- bandages (first aid 129), orange: 20, 21, 21 (a late point), 23, then 24
	"3275:21:0:0:o:103",
	"3275:21:0:2:o:106",
	"3275:23:0:1:o:109",
	"2385:50:0:0:y:110", -- the vest: its timer gave up before the point came; the next craft read 51
	"2385:51:0:0:y:113",
	"2385:60:0:1:g:900", -- far apart: its own reading
	"2385:44:0:0:g:901", -- the arrow disagrees: a mismatch
	"2385:70:0:0:x:902", -- grey
	"3275:10:0:1:o:200", -- a long orange run read one craft late throughout: 0, 1, 1, 1, 2, 1
	"3275:10:0:1:o:203",
	"3275:11:0:1:o:206",
	"3275:12:0:1:o:209",
	"3275:13:0:1:o:212",
	"3275:15:0:1:o:215",
	"3275:28:0:0:o:300", -- the lag starts on orange, a real miss on yellow, the late point on yellow
	"3275:28:0:0:o:303",
	"3275:29:0:0:o:306",
	"3275:30:0:0:y:309",
	"3275:30:0:0:y:312",
	"3275:32:0:0:y:315",
}
st = ns.Stats()
check("old stats: marked rebuilt", st.v, 4)
check("old stats: orange from the log, each craft its point", st.orange.n .. "/" .. st.orange.up .. "/" .. st.orange.pts, "13/13/13")
check("old stats: a 2 gives its extra to an orange 0 first, however far back in the run", st.bins[1].n .. "/" .. st.bins[1].pts, "3/1")
check("old stats: the lost point found", st.bins[3].n .. "/" .. st.bins[3].pts, "2/1")
check("old stats: it went to the craft that gave it", st.recipes[VEST].pts, 2)
check("old stats: each craft at its own skill", Milli(st.bins[7].exp), 400)
check("old stats: crafts older than the log dropped", st.bins[5].n, 0)
check("old stats: mismatches recounted", st.mismatch, 1)
check("old stats: grey kept", st.grey.n, 1)
check("old stats: skipped kept", st.skipped, 3)
st.bins[3].pts = 99
check("rebuilt only once", ns.Stats().bins[3].pts, 99)

-- A clean slate: before any craft the odds are the line as it stands.
db.stats = nil
st = ns.Stats()
Skill[197] = 50
local o = ns.Odds(r, 50, "yellow")
check("no crafts yet: the curve", Milli(o.chance), 816)
check("the line's own value", o.line, 0.8)
check("the curve: the line lifted near grey", Milli(o.curve), Milli(0.08 + 0.92 * 0.8))
check("the curve at yellow", ns.Curve(45, r), 1)
check("the curve on the last point before grey", Milli(ns.Curve(69, r)), Milli(0.08 + 0.92 / 25))
check("no curve at grey", ns.Curve(70, r), nil)
check("scaled by nothing", o.scale.k, 1)
check("its range", o.bin, 3)
-- Ten crafts at 50, six gave a point: the curve expected 8.16, so the odds come down by (6 + 10) / (8.16 + 10).
capture(function()
	for i = 1, 10 do
		Craft(VEST, "Odds-" .. i, i <= 6 and 1 or 0)
		Skill[197] = 50
	end
end)
o = ns.Odds(r, 50, "yellow")
check("tuned by the crafts", Milli(o.chance), Milli(0.816 * 16 / 18.16))
check("points a craft: the chance (Forever gives no double points)", o.perCraft, o.chance)
check("crafts behind the scale", o.scale.n, 10)
check("got against expected", o.scale.pts .. "/" .. Milli(o.scale.exp), "6/8160")
check("this range's own count", o.here.n .. "/" .. o.here.up, "10/6")
check("the scale reaches every recipe", Milli(ns.Odds(ns.Recipe(CLOAK), 50, "green").chance), Milli(0.448 * 16 / 18.16))
check("orange by the game's rule", ns.Odds(ns.Recipe(BOOTS), 50, "orange").chance, 1)
check("orange marked as the rule", ns.Odds(ns.Recipe(BOOTS), 50, "orange").rule, true)
check("grey never", ns.Odds(r, 70, "grey").chance, 0)
check("unknown skill: no odds", ns.Odds(r, nil, "yellow").chance, nil)
local saved = db.stats
db.stats = nil
st = ns.Stats()
st.bins[1] = { n = 20, up = 20, pts = 20, exp = 18 }
check("crafts above the curve lift it", ns.Scale().k > 1, true)
check("but never past 100%", ns.Odds(r, 45, "yellow").chance, 1)
check("k counts points", Milli(ns.Scale().k), Milli(30 / (0.08 * 20 + 0.92 * 18 + 10)))
-- Orange stays the game's rule unless 100 crafts say clearly otherwise.
st.orange = { n = 99, up = 50, pts = 50, exp = 0 }
check("orange: 99 crafts are not enough", ns.Odds(ns.Recipe(BOOTS), 50, "orange").rule, true)
st.orange = { n = 380, up = 360, pts = 364, exp = 0 }
check("orange: 360 of 380 could still be 100% read late", ns.Odds(ns.Recipe(BOOTS), 50, "orange").chance, 1)
st.orange = { n = 200, up = 160, pts = 160, exp = 0 }
check("orange: 160 of 200 replaces the rule", Milli(ns.Odds(ns.Recipe(BOOTS), 50, "orange").chance), 800)
db.stats = saved
st = ns.Stats()

-- ---------------------------------------------------------------- a steady ranking

local function P(id, perPoint)
	return { id = id, perPoint = perPoint, name = "r" .. id }
end
local fresh = { P(2, 95), P(1, 100), P(3, 300) }
local steady, place = ns.Steady(fresh, { [1] = 1, [2] = 2, [3] = 3 })
check("a small edge keeps the order", steady[1].id, 1)
check("the order's places", place[1] .. place[2] .. place[3], "123")
check("a clear edge swaps", ns.Steady({ P(2, 80), P(1, 100), P(3, 300) }, { [1] = 1, [2] = 2, [3] = 3 })[1].id, 2)
check("a new recipe that is clearly best goes to the top", ns.Steady({ P(4, 50), P(1, 100), P(3, 300) }, { [1] = 1, [3] = 2 })[1].id, 4)
check("a new recipe that is not clearly better waits below", ns.Steady({ P(1, 100), P(5, 290), P(3, 300) }, { [1] = 1, [3] = 2 })[3].id, 5)
check("no previous order: the fresh ranking", ns.Steady(fresh)[1].id, 2)
check("a gone recipe leaves no gap", #ns.Steady({ P(1, 100) }, { [1] = 1, [9] = 2 }), 1)
check("odds and cost beat cost alone", ns.Clearly(P(1, 900), { id = 2, craft = { net = 1 } }), true)
check("a bigger profit is cheaper", ns.Clearly(P(1, -50), P(2, -10)), true)
check("never clearly better than itself", ns.Clearly(P(1, 100), P(1, 100)), false)

-- ---------------------------------------------------------------- prices

Prices[BOLT], Prices[THREAD] = 1000, 50
Merchant = { { id = THREAD, price = 10 }, { id = 999, price = 500 }, { id = 4470, price = 380, stack = 5, extended = true } }
Items[4470] = { name = "Simple Wood", class = 7 }
FireEvent("MERCHANT_SHOW")
check("vendor price learned", db.vendor[THREAD], 10)
check("not for armor", db.vendor[999], nil)
check("not for extended cost", db.vendor[4470], nil)
local unit, src, age = ns.UnitCost(THREAD)
check("vendor cheaper than auction", unit, 10)
check("from the vendor", src, "vendor")
check("a vendor price has no age", age, nil)
check("auction price otherwise", (ns.UnitCost(BOLT)), 1000)
Ages[BOLT] = 2
check("with its age", select(3, ns.UnitCost(BOLT)).age, 2)
db.vendor[BOLT] = 1200
check("a fresh auction price beats a dearer vendor", (ns.UnitCost(BOLT)), 1000)
Ages[BOLT] = 5
check("a stale one does not", (ns.UnitCost(BOLT)), 1200)
db.vendor[BOLT] = nil
check("a stale price is still a price", (ns.UnitCost(BOLT)), 1000)
check("and the craft says how old", ns.CraftCost(VEST).stale, 5)
Ages[BOLT] = 0
check("a fresh craft is not stale", ns.CraftCost(VEST).stale, nil)
local c = ns.CraftCost(VEST)
check("craft cost: basic reagents only", c.cost, 1010)
check("resale at vendor", c.resale, 300)
check("net", c.net, 710)
-- The result at auction: on by default, for results that stack.
Prices[VEST_ITEM], Ages[VEST_ITEM] = 1000, 0
c = ns.CraftCost(VEST, nil, nil, 1)
check("resale at auction after the cut", c.resale, 950)
-- Selling many fades the price (0.63.0, owner: "i dont want to craft 80 poignards, it will drive the
-- price down"): thirty crafts' results average less, never under the vendor's.
local many = ns.CraftCost(VEST, nil, nil, 30, 30)
check("thirty crafts' results average less at auction", many.resale < 950 and many.resale > 300, true)
check("...a stack halving its gain every 100 sold before any scan", many.resaleHalf == ns.HALF_STACK and ns.HALF_STACK == 100 and many.resaleFirst == 950 and many.resaleSell == 300, true)
-- The panel never fades (owner: "dont do it over ten points, only in the planner when we know how
-- many points to go for"): materials for the next 10 points, each result at its auction price.
check("without the crafts sold: no fade, the auction price", ns.CraftCost(VEST, nil, nil, 30).resale, 950)
local pointO = ns.Evaluate(VEST, nil, nil, true)
check("the panel does not fade", pointO.craft.sold == nil and pointO.craft.resale == 950 and pointO.craft.crafts == ns.BatchCrafts(pointO), true)
check("from the auction house", c.resaleSource, "ah")
check("with the price's age", c.resaleAge, 0)
check("nothing left uncounted", c.unsold, nil)
Ages[VEST_ITEM] = 10
check("not at a stale auction price", ns.CraftCost(VEST).resale, 300)
Ages[VEST_ITEM] = 0
Prices[VEST_ITEM] = 200
check("the vendor when it pays more", ns.CraftCost(VEST).resaleSource, "vendor")
Prices[VEST_ITEM] = 2000
c = ns.CraftCost(VEST, nil, nil, 1)
check("a craft that pays: the net is below zero", c.net, 1010 - 1900)
local paid = ns.Evaluate(VEST, nil, nil, true)
check("and so is its gold a point", paid.perPoint < 0, true)
check("a paying point ranks before a costly one", ns.Better(paid, { id = 1, perPoint = 5, name = "a" }), true)
local _, payLines = ns.TipLines(paid)
check("tooltip: sold at auction, with the age", has(payLines, "auction, today"), true)
check("tooltip: the point is a gain", has(payLines, "A point costs |cff33ff99+"), true)
-- A result that does not stack: one listing sets its price. Counted at auction by default (0.42.3),
-- at no more than its usual price; with the option off it stays at the vendor's.
Items[VEST_ITEM].stack = 1
c = ns.CraftCost(VEST, nil, nil, 1)
check("gear at auction by default", c.resale, 1900)
check("then nothing is left uncounted", c.unsold, nil)
check("and it is marked gear", c.resaleGear, true)
local _, gearLines = ns.TipLines(ns.Evaluate(VEST, nil, nil, true))
check("tooltip: warns that one listing can set a gear price", has(gearLines, "one listing can set this price"), true)
do
	local M = root.features.movers
	local realInfo = M.PriceInfo
	M.PriceInfo = function(id)
		return id == VEST_ITEM and { at = Now, units = 3, usual = 1500, days = 5 } or nil
	end
	c = ns.CraftCost(VEST, nil, nil, 1)
	check("a gear listing above its usual price counts at the usual", c.resale, math.floor(1500 * 0.95 + 0.5) == 1425 and 1425 or 1500 * 0.95)
	check("and says so", c.resaleCapped, true)
	local _, capLines = ns.TipLines(ns.Evaluate(VEST, nil, nil, true))
	check("tooltip: counted at its usual price", has(capLines, "counted at its usual price"), true)
	M.PriceInfo = realInfo
end
root.SetOption(ns, "resaleGear", false)
c = ns.CraftCost(VEST)
check("option off: gear stays at the vendor price", c.resale, 300)
check("what the auction would bring is kept for the tooltip", c.unsold, 1900)
local _, offLines = ns.TipLines(ns.Evaluate(VEST, nil, nil, true))
check("tooltip: says the auction price is not counted", has(offLines, "Not counted: it does not stack"), true)
root.SetOption(ns, "resaleGear", true)
Items[VEST_ITEM].stack = nil
-- A result the client has not cached: no stack size, so no auction price yet.
local cachedVest = Items[VEST_ITEM]
Items[VEST_ITEM] = nil
c = ns.CraftCost(VEST)
check("uncached result: worth nothing for now", c.resale, 0)
check("and waited for", ns.waiting[VEST_ITEM], true)
local queued = #Timers
FireEvent("GET_ITEM_INFO_RECEIVED", VEST_ITEM, false)
check("an item the server does not know ends the wait", ns.waiting[VEST_ITEM], nil)
check("without a refresh", #Timers, queued)
ns.CraftCost(VEST)
Items[VEST_ITEM] = cachedVest

-- Auction prices (0.38.0, owner: "heavily lean toward the current prices ... with some protection
-- or warning about low volume low price listings"; 0.39.0, owner: "someone lists one for 75s trying
-- to get other people to list that low but theres no volume to actually buy enough mithril for your
-- craft grinding"). Market Movers' record stands in here (the movers suite tests the record).
AHResults, AHFull, AHSent, AHThrottled = {}, {}, {}, false
C_AuctionHouse = {
	GetNumCommoditySearchResults = function(id)
		return #(AHResults[id] or {})
	end,
	GetCommoditySearchResultInfo = function(id, i)
		local r = AHResults[id] and AHResults[id][i]
		return r and { itemID = id, unitPrice = r[1], quantity = r[2], numOwnerItems = r[3] or 0 }
	end,
	HasFullCommoditySearchResults = function(id)
		return AHFull[id] ~= false
	end,
	MakeItemKey = function(id)
		return { itemID = id }
	end,
	SendSearchQuery = function(key)
		AHSent[#AHSent + 1] = key.itemID
	end,
	IsThrottledMessageSystemReady = function()
		return not AHThrottled
	end,
	GetItemCommodityStatus = function()
		return 2
	end,
}
do
	local M = root.features.movers
	local realInfo = M.PriceInfo
	local Info = {}
	M.PriceInfo = function(id)
		return Info[id]
	end
	Prices[BOLT], Ages[BOLT], db.vendor[BOLT] = 1000, 0, nil
	check("prices: current by default", db.prices, "now")
	Info[BOLT] = { at = Now, units = 400, usual = 1100, days = 5 }
	local cc = ns.CraftCost(VEST)
	check("current: the lowest listing now", cc.reagents[1].id == BOLT and cc.reagents[1].unit, 1000)
	check("near the usual: no mark", cc.low, nil)
	check("bought for 10 crafts where there are no odds", cc.crafts == 10 and cc.reagents[1].need, 10)
	-- The owner's case: usually 1g 10s, one listed at 75s. Here: usually 15s, one at 10s.
	Info[BOLT].usual = 1500
	cc = ns.CraftCost(VEST)
	check("far under the usual: a low listing", cc.low and cc.low[1].id, BOLT)
	check("...priced at the usual", cc.reagents[1].unit, 1500)
	check("...the listing kept", cc.low and cc.low[1].low, 1000)
	check("...the cost follows", cc.cost, 1510)
	check("vendor-bought thread is never marked", cc.low and #cc.low, 1)
	local lowO = ns.Evaluate(VEST, nil, nil, true)
	local _, lowLines = ns.TipLines(lowO)
	check("tooltip: the low listing and the usual", has(lowLines, "Low listing:") and has(lowLines, "usually"), true)
	check("tooltip: priced at the usual", has(lowLines, "auction, usual"), true)
	check("the panel prices the next 10 points' crafts", lowO.craft.crafts, ns.BatchCrafts(lowO))
	Info[BOLT].usual = 1300
	check("just over three quarters of the usual: current", ns.CraftCost(VEST).reagents[1].unit, 1000)
	Info[BOLT].usual = 1500
	db.vendor[BOLT] = 1200
	check("a vendor price under the usual beats it", ns.CraftCost(VEST).reagents[1].unit, 1200)
	db.vendor[BOLT] = nil
	Info[BOLT].units = 4
	cc = ns.CraftCost(VEST)
	check("fewer listed than 10 crafts need: not enough listed", cc.short and cc.short[1].short, 4)
	local _, shortLines = ns.TipLines(ns.Evaluate(VEST, nil, nil, true))
	check("tooltip: how many of how many", has(shortLines, "Not enough listed:"), true)
	Info[BOLT].units = 400
	check("enough listed: no mark", ns.CraftCost(VEST).short, nil)
	check("what the result sells for: as listed, no bait check", ns.AuctionOf(BOLT).price, 1000)

	-- A search's listings (Depth.lua): the cheapest that cover the grind.
	AHResults[BOLT] = { { 750, 1 }, { 1100, 300 }, { 1200, 500 } }
	FireEvent("COMMODITY_SEARCH_RESULTS_UPDATED", BOLT)
	cc = ns.CraftCost(VEST)
	check("searched: 10 crafts' worth, cheapest first", cc.reagents[1].unit, (750 + 9 * 1100) / 10)
	check("...no low listing mark: the search shows the depth", cc.low, nil)
	check("...counted", cc.depth, 1)
	local _, depthLines = ns.TipLines(ns.Evaluate(VEST, nil, nil, true))
	check("tooltip: priced from the search", has(depthLines, "Searched at the auction house"), true)
	check("one unit: the cheap listing", (ns.UnitCost(BOLT, 1)), 750)
	local d = ns.BuyCost(BOLT, 1000)
	check("past every listing: the dearest price", d.each, (750 + 300 * 1100 + 500 * 1200 + 199 * 1200) / 1000)
	check("...and short, every listing seen", d.short and d.seen, 801)
	AHFull[BOLT] = false
	FireEvent("COMMODITY_SEARCH_RESULTS_UPDATED", BOLT)
	check("a partial list is never short", ns.BuyCost(BOLT, 1000).short, nil)
	AHFull[BOLT] = nil
	AHResults[BOLT] = { { 750, 1, 1 }, { 1100, 300 } }
	FireEvent("COMMODITY_SEARCH_RESULTS_UPDATED", BOLT)
	check("your own listing is not yours to buy", (ns.UnitCost(BOLT, 1)), 1100)
	AHResults[BOLT] = {}
	FireEvent("COMMODITY_SEARCH_RESULTS_UPDATED", BOLT)
	check("an empty search keeps the last", (ns.UnitCost(BOLT, 1)), 1100)
	FireEvent("COMMODITY_SEARCH_RESULTS_UPDATED", Secret())
	check("a secret item id is ignored", (ns.UnitCost(BOLT, 1)), 1100)
	check("12 hours on: forgotten", ns.BuyCost(BOLT, 10, Now + 13 * 3600), nil)
	ns.PruneDepth(Now + 13 * 3600)
	check("...and pruned", db.depth.Alliance and db.depth.Alliance[BOLT] or db.depth.Neutral and db.depth.Neutral[BOLT], nil)
	AHResults[BOLT] = { { 750, 1 }, { 1100, 300 } }
	FireEvent("COMMODITY_SEARCH_RESULTS_UPDATED", BOLT)
	root.SetOption(ns, "prices", "usual")
	cc = ns.CraftCost(VEST)
	check("usual: the median of the record", cc.reagents[1].unit, 1500)
	check("...said so", cc.reagents[1].usual, true)
	local _, usualLines = ns.TipLines(ns.Evaluate(VEST, nil, nil, true))
	check("tooltip: auction, usual", has(usualLines, "auction, usual"), true)
	Info[BOLT] = { at = Now, units = 40, days = 0 }
	check("no earlier day yet: the current price stands in", ns.CraftCost(VEST).reagents[1].unit, (750 + 9 * 1100) / 10)
	db.depth = nil
	check("...Auctionator's without a search", ns.CraftCost(VEST).reagents[1].unit, 1000)
	Info[BOLT] = { at = Now - 5 * 86400, usual = 1500, days = 4 }
	db.vendor[BOLT] = 1200
	check("a record over 3 days old loses to a vendor price, like an old auction price", ns.CraftCost(VEST).reagents[1].unit, 1200)
	db.vendor[BOLT] = nil
	Info[BOLT] = nil
	check("no record at all: current", ns.CraftCost(VEST).reagents[1].unit, 1000)
	local out = capture(function()
		ns.OnSlash("prices")
	end)
	check("/kwu prices switches back to current", db.prices == "now" and has(out, "current prices"), true)
	M.PriceInfo = function()
		error("record broke")
	end
	check("a record that errors: current, no error", ns.CraftCost(VEST).reagents[1].unit, 1000)
	M.PriceInfo = realInfo
end
-- The grind: the crafts of the next 10 points, more than 10 once the odds fall under 100%.
do
	local r = ns.Recipe(VEST)
	check("orange: a point a craft", ns.BatchCrafts({ r = r, eff = r.y - 10 }), 10)
	check("yellow into green: more crafts than points", ns.BatchCrafts({ r = r, eff = r.y + 5 }) > 10, true)
	check("near grey: only the points left", ns.BatchCrafts({ r = r, eff = r.g - 1 }) >= 1, true)
	check("no odds: the default", ns.BatchCrafts({ r = r }), 10)
end
FireEvent("GET_ITEM_INFO_RECEIVED", Secret())
check("a secret item id is ignored", ns.waiting[VEST_ITEM], true)
FireEvent("GET_ITEM_INFO_RECEIVED", VEST_ITEM, true)
check("its arrival ends the wait", ns.waiting[VEST_ITEM], nil)
check("and it is priced", ns.CraftCost(VEST, nil, nil, 1).resale, 1900)
root.SetOption(ns, "resaleAH", false)
check("auction off: the vendor price", ns.CraftCost(VEST).resale, 300)
Prices[VEST_ITEM], Ages[VEST_ITEM] = nil, nil
-- The one-time switch to the new default: an "off" from before 0.28.0 is turned on once.
check("the new default is marked as applied", db.auctionDefault, 1)
ns.OnLoad()
check("a later off sticks", db.resaleAH, false)
db.auctionDefault = nil
ns.OnLoad()
check("an off saved before 0.28.0 is turned on once", db.resaleAH, true)
root.SetOption(ns, "resale", false)
check("resale off", ns.CraftCost(VEST).net, 1010)
root.SetOption(ns, "resale", true)
Prices[BOLT] = nil
c = ns.CraftCost(VEST)
check("a reagent without a price: no cost", c.cost, nil)
check("and it is named", c.missing, "Bolt of Linen Cloth")
Prices[BOLT] = 1000

local e = ns.Evaluate(VEST, nil, nil, true)
check("evaluate: band from the arrow", e.band, "yellow")
check("evaluate: the tuned curve", Milli(e.chance), Milli(0.816 * 16 / 18.16))
check("gold a point = net / points a craft", math.floor(e.perPoint + 0.5), math.floor(710 / (0.816 * 16 / 18.16) + 0.5))

-- ---------------------------------------------------------------- ranking

local list, prof = ns.Rank()
check("open profession", prof.line, 197)
check("profession name", prof.name, "Tailoring")
local ids = {}
for i, x in ipairs(list) do
	ids[x.id] = i
end
check("unlearned recipe left out", ids[SHIRT], nil)
check("other profession left out", ids[BANDAGE], nil)
-- Vest: 710 / 0.719 = 988 a point. Boots: orange, 2 bolts + thread = 2010 - 100 resale = 1910.
-- Robe: 2 bolts / 0.881 = 2270 (no crafts of its own: the tuned curve). Cloak: 1 bolt / 0.395 = 2533.
check("cheapest point first", list[1].id, VEST)
check("orange next", list[2].id, BOOTS)
check("a recipe never crafted is ranked too", list[3].id, ROBE)
check("by its gold a point", Milli(list[3].perPoint), Milli(2000 / (16 / 18.16)))
check("dearest last", list[4].id, CLOAK)

-- ---------------------------------------------------------------- the crafting window

MakeProfessionsFrame()
local vestRow, vestNode = NewRecipeRow(VEST)
local robeRow, robeNode = NewRecipeRow(ROBE)
local shirtRow, shirtNode = NewRecipeRow(SHIRT)
RecipeRows = { { row = vestRow, node = vestNode }, { row = robeRow, node = robeNode }, { row = shirtRow, node = shirtNode } }
ProfessionsFrame:Show()
FireEvent("TRADE_SKILL_SHOW")
check("hooked the recipe list", #ProfessionsFrame.CraftingPage.RecipeList.ScrollBox.callbacks, 1)
check("rows on screen decorated", vestRow.kwfOdds ~= nil, true)
check("the chance beside the arrow", tostring(vestRow.kwfOdds.text):find("72%", 1, true) ~= nil, true)
check("shown", vestRow.kwfOdds.shown, true)
check("a recipe never crafted has odds too", tostring(robeRow.kwfOdds.text):find("88%", 1, true) ~= nil, true)
check("unlearned shows nothing", shirtRow.kwfOdds.shown, false)
local box = ProfessionsFrame.CraftingPage.RecipeList.ScrollBox
local lateRow, lateNode = NewRecipeRow(CLOAK)
box:InitRow(lateRow, lateNode)
check("a row set up later is decorated too", lateRow.kwfOdds ~= nil and lateRow.kwfOdds.shown, true)
vestRow.Label.width = 250
box:InitRow(vestRow, vestNode)
check("a long name is kept clear of the odds", vestRow.Label.width < 250, true)

check("the odds take hover", vestRow.kwfHit.mouseMotion, true)
check("a click on the odds goes through to the recipe", vestRow.kwfHit.mouseClick, false)
vestRow.kwfHit.scripts.OnEnter(vestRow.kwfHit)
check("hover: tooltip title", tostring(GameTooltip.title):find("72%", 1, true) ~= nil, true)
check("hover: the curve at your skill", has(GameTooltip.lines, "The curve gives 82% at your skill"), true)
check("hover: how your crafts move it", has(GameTooltip.lines, "12% below the curve"), true)
check("hover: got against expected", has(GameTooltip.lines, "gave 6 points where the curve expected 8"), true)
check("hover: this part of the range", has(GameTooltip.lines, "6 of 10 crafts gave a point; the curve expected 8"), true)
check("hover: no double-point note", has(GameTooltip.lines, "two points"), false)
check("hover: the cost", has(GameTooltip.lines, "A craft costs"), true)
check("hover: where each price is from", has(GameTooltip.lines, "auction, today"), true)
check("hover: gold a point", has(GameTooltip.lines, "A point costs"), true)
check("hover: fresh prices raise no flag", has(GameTooltip.lines, "days old."), false)
Ages[BOLT] = 4
vestRow.kwfHit.scripts.OnEnter(vestRow.kwfHit)
check("hover: an old auction price is flagged", has(GameTooltip.lines, "Auction prices up to 4 days old"), true)
Ages[BOLT] = 0
robeRow.kwfHit.scripts.OnEnter(robeRow.kwfHit)
check("hover, never crafted: the curve", has(GameTooltip.lines, "The curve gives 100% at your skill"), true)
check("hover, never crafted: no range count", has(GameTooltip.lines, "Here ("), false)

RunTimers()
local panel = ns.Panel()
check("panel built", panel ~= nil, true)
check("panel shown with the window", panel.shown, true)
check("panel title", panel.title, "Next Skill Point")
check("the cheapest point is highlighted", panel.rows[1].best.shown, true)
check("only that one", panel.rows[2].best.shown, false)
check("no message over a full list", panel.message.shown, false)
check("no heading, explainer or price footer", panel.skill == nil and panel.sub == nil and panel.note == nil, true)
local rowsShown = 0
for _, r in ipairs(panel.rows) do
	rowsShown = rowsShown + (r.shown and 1 or 0)
end
check("panel is as tall as its rows, with the Plan Route row", panel.height, 30 + rowsShown * 42 - 2 + 8 + 24 + 26)
check("best row first", panel.rows[1].o.id, VEST)
check("its gold a point", tostring(panel.rows[1].cost.text):find("a point", 1, true) ~= nil, true)
check("every row has its gold a point", has({ panel.rows[3].cost.text }, "a point") and has({ panel.rows[4].cost.text }, "a point"), true)
check("the panel's order", panel.rows[2].o.id .. "," .. panel.rows[3].o.id .. "," .. panel.rows[4].o.id, BOOTS .. "," .. ROBE .. "," .. CLOAK)
check("no old-price flag on fresh prices", has({ panel.rows[1].detail.text }, "old prices"), false)
panel.rows[1]:Click()
check("click selects the recipe", Opened[#Opened], VEST)

-- 0.34.2: the client's answer rebuilds the list with the categories collapsed when the window last
-- closed, and selects only among expanded rows. A click first opens the recipe's stored-collapsed
-- categories; a recipe the search or filters hide gets a toast instead of a silent miss.
do
	local page = ProfessionsFrame.CraftingPage
	local listBox = page.RecipeList.ScrollBox
	local top = { data = { categoryInfo = { categoryID = 7 } } }
	local sub = { data = { categoryInfo = { categoryID = 70 } }, parent = top }
	local function Node(id, parent, fav)
		local n = { parent = parent, data = { recipeInfo = { recipeID = id, favoritesInstance = fav } } }
		function n:GetData()
			return self.data
		end
		return n
	end
	local nodes, excluded = {}, nil
	local dp = {
		IsEmpty = function()
			return #nodes == 0
		end,
		FindElementDataByPredicate = function(_, pred, exclude)
			excluded = exclude
			for _, n in ipairs(nodes) do
				if pred(n) then
					return n
				end
			end
		end,
	}
	local function ToastText()
		local t = root.UI.ToastOf(panel)
		return t and t.text and tostring(t.text.text) or ""
	end
	listBox.GetDataProvider = function()
		return dp
	end
	page.collapses = { [7] = true, [70] = true, [8] = true }
	nodes = { Node(VEST, nil, true), Node(VEST, sub), Node(BOOTS, top) }
	panel.rows[1]:Click()
	check("click: the list is searched with collapsed categories included", excluded, false)
	check("click: the recipe's stored-collapsed categories open", page.collapses[7] == nil and page.collapses[70] == nil, true)
	check("click: other categories stay as the player left them", page.collapses[8], true)
	check("click: and the recipe opens", Opened[#Opened], VEST)

	local before = #Opened
	nodes = { Node(BOOTS, top) }
	page.RecipeList.SearchBox = {
		GetText = function()
			return "boots"
		end,
	}
	panel.rows[1]:Click()
	check("hidden by the search: nothing opens", #Opened, before)
	check("hidden by the search: the toast says so", ToastText():find("clear the search box", 1, true) ~= nil, true)
	page.RecipeList.SearchBox = nil
	panel.rows[1]:Click()
	check("hidden by a filter: the toast says so", ToastText():find("filters hide it", 1, true) ~= nil, true)
	-- 0.35.2: Forever's list never holds an unlearned recipe, so its click says how to learn it.
	check("an unknown recipe: not opened", ns.ShowRecipe({ id = 999001, name = "Odd Recipe", unknown = true, src = "V" }), false)
	check("...nothing asked of the client", #Opened, before)
	check("...the toast says how to learn it", ToastText():find("Odd Recipe: you have not learned it. Learn it from a recipe a vendor sells.", 1, true) ~= nil, true)
	check("...and no filter to tick", ToastText():find("Unlearned", 1, true), nil)
	check("...the log says so", ns.db.clicks[#ns.db.clicks].list, "unknown")
	ns.ShowRecipe({ id = 999002, name = "Odder Recipe", unknown = true, src = "" })
	check("an unknown recipe with no source: says the data has none", ToastText():find("not in the data", 1, true) ~= nil, true)
	nodes = {}
	panel.rows[1]:Click()
	check("an empty list (still loading): the client is asked anyway", Opened[#Opened] == VEST and #Opened == before + 1, true)

	-- 0.34.3: the last 20 clicks are kept, with what the window showed half a second later.
	local log = ns.db.clicks
	check("clicks are logged", type(log) == "table" and #log >= 5, true)
	check("a click on a found recipe says so", log[#log - 5].list, "found")
	check("a hidden one too", log[#log - 4].list, "hidden")
	check("and one with no list to read", log[#log].list, "unread")
	page.SchematicForm = {
		GetRecipeInfo = function()
			return { recipeID = Opened[#Opened] }
		end,
	}
	nodes = { Node(VEST, top) }
	panel.rows[1]:Click()
	RunTimers()
	check("half a second later: the recipe the window shows", log[#log].showing, VEST)
	check("and that it landed", log[#log].landed, true)
	for _ = 1, 25 do
		panel.rows[1]:Click()
	end
	check("the log keeps the last 20", #ns.db.clicks, 20)

	-- 0.35.2: the list selects the row itself, as the player's click on it would, after opening
	-- its categories in the list as it stands. The client is not asked.
	local picked
	page.RecipeList.SelectRecipe = function(self, info, scroll)
		picked = { list = self, id = info.recipeID, fav = info.favoritesInstance, scroll = scroll }
		return picked
	end
	local function Category(id, collapsed, parent)
		local c = { data = { categoryInfo = { categoryID = id } }, parent = parent, collapsed = collapsed }
		function c:IsCollapsed()
			return self.collapsed
		end
		function c:SetCollapsed(v)
			self.collapsed = v
		end
		return c
	end
	local outer = Category(7, true)
	local inner = Category(70, true, outer)
	local other = Category(8, true)
	nodes = { Node(VEST, nil, true), Node(VEST, inner), Node(BOOTS, other) }
	before = #Opened
	panel.rows[1]:Click()
	check("a listed recipe: the list selects it", picked and picked.id, VEST)
	check("...the list's own row, not its favorite copy", picked.fav, nil)
	check("...scrolled to", picked.scroll, true)
	check("...its categories opened in the list", outer.collapsed == false and inner.collapsed == false, true)
	check("...others left as they were", other.collapsed, true)
	check("...the client is not asked", #Opened, before)
	check("...the log says selected", ns.db.clicks[#ns.db.clicks].list, "selected")
	page.RecipeList.SelectRecipe = function()
		return nil
	end
	panel.rows[1]:Click()
	check("the list cannot select it: the client is asked", #Opened == before + 1 and Opened[#Opened] == VEST, true)
	check("...the log says found", ns.db.clicks[#ns.db.clicks].list, "found")
	page.RecipeList.SelectRecipe = function()
		error("list broke")
	end
	panel.rows[1]:Click()
	check("the list's call errors: the client is asked", #Opened, before + 2)
	page.RecipeList.SelectRecipe = nil
	page.SchematicForm = nil
	listBox.GetDataProvider, page.collapses = nil, nil
end

-- 0.34.3: a refresh fills the rows in place. Hiding a row while the mouse is down drops the click,
-- and refreshes come on every bag change, so a row that stays must not blink.
do
	local first, hid = panel.rows[1], 0
	first.Hide = function(self)
		hid = hid + 1
		self.shown = false
	end
	ns.RefreshPanel()
	check("a refresh does not hide a row that stays", hid, 0)
	check("the row is still shown", first.shown, true)
	first.Hide = nil
	local used = 0
	for _, r in ipairs(panel.rows) do
		used = used + (r.shown and 1 or 0)
	end
	local spare = panel.rows[used + 1]
	check("rows past the list are hidden", spare == nil or spare.shown == false, true)
end
panel.rows[1].scripts.OnEnter(panel.rows[1])
check("row hover tooltip", has(GameTooltip.lines, "A point costs"), true)

-- Prices move while the panel is open. Thread at auction only: Boots 2300 a point, Robe 2250, so
-- Robe is a little cheaper and the list stays put.
db.vendor[THREAD], Prices[THREAD] = nil, 400
Clock = Clock + 1
FireEvent("BAG_UPDATE_DELAYED")
RunTimers()
check("a small edge does not reorder the panel", panel.rows[2].o.id .. "," .. panel.rows[3].o.id, BOOTS .. "," .. ROBE)
-- An Auctionator scan lands: Boots 2700 a point, Robe still 2250, clearly cheaper now.
Prices[THREAD] = 800
AuctionatorScan()
RunTimers()
check("a scan re-prices the panel, and a clear edge moves up", panel.rows[2].o.id .. "," .. panel.rows[3].o.id, ROBE .. "," .. BOOTS)
Ages[BOLT] = 5
AuctionatorScan()
RunTimers()
check("rows priced from old auctions say so", has({ panel.rows[1].detail.text }, "old prices"), true)
Ages[BOLT], db.vendor[THREAD], Prices[THREAD] = 0, 10, 50
Skill[197] = 50
Clock = Clock + 1
FireEvent("TRADE_SKILL_LIST_UPDATE")
RunTimers()
check("prices back: Boots earns its place again", panel.rows[2].o.id, BOOTS)
local beforeCraft = panel.rows[1].o
Craft(VEST, "Steady-1", 0)
Skill[197] = 50
check("a craft re-ranks without reshuffling", panel.rows[1].o.id, VEST)
check("with fresh numbers", panel.rows[1].o ~= beforeCraft, true)

-- Forever's window has a column of profession tabs on its right edge: the panel docks past it, and
-- its own tab joins the bottom of that column.
local dock = panel.points and panel.points[#panel.points]
check("panel docks to the window's right edge", dock and dock.rel == ProfessionsFrame and dock.relPoint == "TOPRIGHT", true)
check("past the profession tabs", dock and dock.x, 60)
local tab
for _, f in ipairs(CreatedFrames) do
	if f.parent == ProfessionsFrame and f ~= panel then
		tab = f
	end
end
check("the toggle is a Blizzard side tab", tab and tab.template, "LargeSideTabButtonTemplate")
check("with its own icon, not a profession's", tab.Icon.texture, "Interface\\Icons\\Spell_ChargePositive")
check("filling the tab like the profession icons", tab.fillToInterior, true)
check("not drawn as the selected profession", tab.SelectedTexture.shown, false)
local at = tab.points and tab.points[#tab.points]
check("below the last profession tab", at and at.rel == ProfessionsFrame.rightProfessionTabs[2] and at.relPoint == "BOTTOMLEFT", true)
check("tab shown beside the open panel", tab.shown, true)
GameTooltip:SetOwner(tab)
check("tab tooltip handled", tab:GetTooltipTextSetupFunction()(GameTooltip), true)
check("tab tooltip says what a click does", has(GameTooltip.lines, "Click to hide"), true)
check("and what a result counts for", has(GameTooltip.lines, "gear at no more than its usual price"), true)
check("and how the odds are made", has(GameTooltip.lines, "tuned by 11 crafts on this account"), true)
ProfessionsFrame.rightProfessionTabs[3].shown = true -- a profession learned
ProfessionsFrame:RefreshRightTabs()
at = tab.points[#tab.points]
check("the tab follows the column down", at.rel, ProfessionsFrame.rightProfessionTabs[3])
ProfessionsFrame.rightProfessionTabs[3].shown = false
ProfessionsFrame:RefreshRightTabs()

tab:MouseUp("LeftButton", false)
check("a release off the tab does nothing", db.panel, true)
tab:MouseUp("LeftButton", true)
check("the tab hides the panel", db.panel, false)
check("panel hidden by the tab", panel.shown, false)
check("the tab stays", tab.shown, true)
tab:MouseUp("LeftButton", true)
check("and brings it back", db.panel, true)
check("panel back", panel.shown, true)

panel.CloseButton:Click()
check("closing turns the panel option off", db.panel, false)
check("panel hidden", panel.shown, false)
check("reopen tab shown", tab.shown, true)
tab:MouseUp("LeftButton", true)
check("tab turns it back on", db.panel, true)
check("panel back again", panel.shown, true)

FireEvent("TRADE_SKILL_CLOSE")
check("panel goes with the window", panel.shown, false)

SkillMax = 50
ProfessionsFrame:Show()
FireEvent("TRADE_SKILL_SHOW")
RunTimers()
check("at the cap the panel says so", tostring(panel.message.text):find("At your cap", 1, true) ~= nil and panel.message.shown, true)
check("in one row's height", panel.height, 30 + 42 - 2 + 8 + 24 + 26)
check("and lists nothing", panel.rows[1].shown, false)
SkillMax = 75

-- ---------------------------------------------------------------- recipes you do not know (0.34.0)

-- Real Tailoring rows of Reagent Uses' data: Brown Linen Pants (trainer, skill 25), Heavy Woolen
-- Gloves (trainer, 60), Bolt of Linen Cloth (the profession starts with it), Linen Bag (starts with
-- it, a trainer too). The stub client knows none of them.
local PANTS, WOOL_GLOVES, BOLT_RECIPE, LINEN_BAG = 3914, 3843, 2963, 3755
Skill[197], SkillMod = 50, 0
ns.ForgetProfession()
check("learn data: Reagent Uses' recipes", ns.LearnData() ~= nil, true)
local learnAt, learnSrc, learnGuess = ns.LearnAt(PANTS)
check("learned from a trainer at 25", tostring(learnAt) .. learnSrc .. tostring(learnGuess), "25Tfalse")
learnAt, learnSrc, learnGuess = ns.LearnAt(SHIRT)
check("no skill in the data: its yellow stands in", tostring(learnAt) .. learnSrc .. tostring(learnGuess), "35Ttrue")
check("a recipe the profession starts with is not offered", ns.LearnAt(BOLT_RECIPE), nil)
check("nor one it starts with that a trainer also teaches", ns.LearnAt(LINEN_BAG), nil)

local function Unknowns(l)
	local out, n = {}, 0
	for _, o in ipairs(l or {}) do
		if o.unknown then
			out[o.id], n = o, n + 1
		end
	end
	return out, n
end
local _, offCount = Unknowns(ns.Rank())
check("off: only the recipes you know", offCount, 0)

root.SetOption(ns, "unknown", true)
local ranked = ns.Rank()
local unk, unkCount = Unknowns(ranked)
check("on: recipes you could learn are ranked", unkCount > 5, true)
check("Brown Linen Pants among them", unk[PANTS] ~= nil, true)
check("the unlearned shirt too", unk[SHIRT] ~= nil, true)
check("one that needs more skill than yours is left out", unk[WOOL_GLOVES], nil)
check("so is one you start with", unk[BOLT_RECIPE], nil)
local knownStay = 0
for _, o in ipairs(ranked) do
	knownStay = knownStay + ((o.id == VEST or o.id == BOOTS or o.id == ROBE or o.id == CLOAK) and not o.unknown and 1 or 0)
end
check("the recipes you know stay, unmarked", knownStay, 4)
-- Pages of 8 (0.62.0).
RunTimers()
ns.RefreshPanel()
check("pages: the list runs past one page here", #ranked > 8, true)
check("pages: the pager shows, on page 1", panel.pageDown:IsShown() and panel.page == 1 and panel.pageUp.enabledState == false and panel.pageDown.enabledState == true, true)
local firstOnPage1 = panel.rows[1].o.id
panel.pageDown:Click()
check("pages: > shows recipes 9 on", panel.page, 2)
check("pages: the rank column counts on from 9", tostring(panel.rows[1].rank:GetText()):find("9", 1, true) ~= nil, true)
check("pages: the top row is another recipe", panel.rows[1].o ~= nil and panel.rows[1].o.id ~= firstOnPage1, true)
ns.RefreshPanel()
check("pages: a refresh keeps the page", panel.page, 2)
panel:GetScript("OnMouseWheel")(panel, 1)
check("pages: the wheel turns back", panel.page, 1)
check("pages: back to the first recipe", panel.rows[1].o.id, firstOnPage1)
panel:GetScript("OnMouseWheel")(panel, 1)
check("pages: not before the first", panel.page, 1)
for _ = 1, 20 do
	panel:GetScript("OnMouseWheel")(panel, -1)
end
check("pages: nor past the last", panel.page == panel.pages and panel.pageDown.enabledState == false, true)
panel:GetScript("OnMouseWheel")(panel, 1)
panel:GetScript("OnMouseWheel")(panel, 1)
panel:GetScript("OnMouseWheel")(panel, 1)
panel.page = 1
ns.RefreshPanel()

local pants = unk[PANTS]
check("held against your skill", pants.skill, 50)
check("at its yellow skill", pants.band, "yellow")
check("the curve's 100% there", Milli(pants.curve), 1000)
check("how it is learned", pants.src .. pants.learn, "T25")
check("no schematic for it: reagents from the data", pants.craft and pants.craft.fromData, true)
check("two bolts of linen in them", (function()
	for _, rg in ipairs(pants.craft.reagents) do
		if rg.id == BOLT then
			return rg.qty
		end
	end
end)(), 2)
check("priced, so it has a gold a point", pants.perPoint ~= nil, true)
check("named by the client's spell name, or what it makes", type(pants.name) == "string" and pants.name ~= "", true)
local _, pantsLines = ns.TipLines(pants)
check("tooltip: not known", has(pantsLines, "You do not know this recipe."), true)
check("tooltip: how and from what skill", has(pantsLines, "Learn it from a trainer, from skill 25."), true)
check("tooltip: where the reagents came from", has(pantsLines, "so these come from the recipe data"), true)
check("tooltip: a trainer's fee, not counted in a point", has(pantsLines, "50c|r at a trainer") and has(pantsLines, ", not counted in a point's cost."), true)
local _, shirtLines = ns.TipLines(unk[SHIRT])
check("tooltip: a stand-in skill says so", has(shirtLines, "shows from its yellow skill (35)"), true)

RunTimers()
check("the check box shows it on", panel.unknownCheck.checked, true)
local urow, krow
for _, r in ipairs(panel.rows) do
	if r.shown and r.o then
		if r.o.unknown then
			urow = urow or r
		else
			krow = krow or r
		end
	end
end
check("a panel row for a recipe you do not know", urow ~= nil, true)
check("its icon greyed out", urow and urow.icon.desaturated, true)
check("its name in blue", urow and tostring(urow.name.text):find("|cff7fbfff", 1, true) == 1, true)
check("tagged not known, with how", urow and has({ urow.detail.text }, "not known"), true)
check("a known recipe's icon in colour", krow and krow.icon.desaturated, false)
check("and no tag", krow and has({ krow.detail.text }, "not known"), false)
urow.scripts.OnEnter(urow)
check("row tooltip title says not known", tostring(GameTooltip.title):find("(not known)", 1, true) ~= nil, true)
check("and how to learn it", has(GameTooltip.lines, "You do not know this recipe."), true)

-- The window's own Unlearned filter lists the shirt: with the option on it gets odds too.
box:InitRow(shirtRow, shirtNode)
check("an unlearned row in the window's list gets odds", shirtRow.kwfOdds.shown, true)
shirtRow.kwfHit.scripts.OnEnter(shirtRow.kwfHit)
check("its tooltip says it is not known", has(GameTooltip.lines, "You do not know this recipe."), true)

-- The bonus (racials): unknown recipes have no arrow, so the recipes you know decide.
SkillMod = 10
ns.ForgetProfession()
ns.Rank()
check("arrows on the base skill: unknown recipes held against it", ns.UnknownSkill(ns.OpenProfession()), 50)
ForceBand[VEST] = Enum.TradeskillRelativeDifficulty.Easy -- green at 60, yellow at 50
ForceBand[CLOAK] = Enum.TradeskillRelativeDifficulty.Trivial -- grey at 60, green at 50
ns.ForgetProfession()
ns.Rank()
check("arrows on base plus bonus: so are unknown recipes", ns.UnknownSkill(ns.OpenProfession()), 60)
ForceBand[VEST], ForceBand[CLOAK], SkillMod = nil, nil, 0
ns.ForgetProfession()
ns.Rank()

local said = capture(function()
	ns.OnSlash("unknown")
end)
check("/kwu unknown turns it off", db.unknown, false)
check("and says so", has(said, "recipes you know only"), true)
ns.OnSlash("unknown")
check("and on again", db.unknown, true)

-- Usual prices under the panel (0.38.0): the bundle carries Market Movers, so it shows.
check("the usual prices check box shows beside Market Movers", panel.pricesCheck and panel.pricesCheck:IsShown(), true)
panel.pricesCheck:SetChecked(true)
panel.pricesCheck:Click()
check("ticking it ranks by usual prices", db.prices, "usual")
RunTimers()
check("and it stays ticked on the next fill", panel.pricesCheck.checked, true)
panel.pricesCheck:SetChecked(false)
panel.pricesCheck:Click()
check("unticking it goes back to current", db.prices, "now")
RunTimers()

-- Check Prices (0.39.0): at the auction house, searches the panel's materials one at a time.
check("away from the auction house: no button", panel.checkButton:IsShown(), false)
local checkOut = capture(function()
	check("...and /kwu check says to open it", ns.OnSlash("check"), nil)
end)
check("...in chat", has(checkOut, "open it first"), true)
FireEvent("AUCTION_HOUSE_SHOW")
check("at the auction house: the button", panel.checkButton:IsShown(), true)
local tallAtAH = panel:GetHeight()
AHSent, db.depth = {}, nil
local wanted = ns.CheckList(panel.list.ranked)
check("it would search the materials not bought from a vendor", #wanted > 0, true)
local vendorOnly = true
for _, id in ipairs(wanted) do
	vendorOnly = vendorOnly and id ~= THREAD
end
check("...never thread a vendor sells", vendorOnly, true)
check("a click searches the first", ns.StartCheck(), #wanted)
check("...one at a time", #AHSent, 1)
check("...and says how far it is", panel.checkButton:GetText(), "Checking 1 of " .. #wanted)
check("a second click while it runs does nothing", ns.StartCheck(), "busy")
for i = 1, #wanted do
	local id = AHSent[i]
	AHResults[id] = { { 100, 50 } }
	FireEvent("COMMODITY_SEARCH_RESULTS_UPDATED", id)
end
check("each result sends the next", #AHSent, #wanted)
check("then it is done", ns.Checking(), nil)
check("...and the button reads Check Prices again", panel.checkButton:GetText(), "Check Prices")
check("searched: priced from the search", ns.BuyCost(wanted[1], 1).each, 100)
check("again within 10 minutes: nothing to search", ns.StartCheck(), "fresh")
db.depth, AHSent, AHThrottled = nil, {}, true
ns.StartCheck()
check("throttled: it waits", #AHSent, 0)
AHThrottled = false
FireEvent("AUCTION_HOUSE_THROTTLED_SYSTEM_READY")
check("...until the auction house is ready", #AHSent, 1)
RunTimers()
check("results that never come: it moves on", #AHSent > 1, true)
FireEvent("AUCTION_HOUSE_CLOSED")
check("closing the auction house stops it", ns.Checking(), nil)
check("...and hides the button", panel.checkButton:IsShown(), false)
check("...and the row stays for Plan Route, centered again", panel:GetHeight() == tallAtAH and panel.routeButton:IsShown(), true)
RunTimers()

panel.unknownCheck:SetChecked(false)
panel.unknownCheck:Click()
check("the panel's check box turns it off", db.unknown, false)
RunTimers()
local still, grey = false, false
for _, r in ipairs(panel.rows) do
	still = still or (r.shown and r.o and r.o.unknown) == true
	grey = grey or r.icon.desaturated == true
end
check("and the rows go", still, false)
check("every icon in colour again", grey, false)
box:InitRow(shirtRow, shirtNode)
check("off: the unlearned row gets nothing", shirtRow.kwfOdds.shown, false)

-- ---------------------------------------------------------------- at the cap: where to learn the next rank

local Tr = ns.Trainers
check("trainer data is this build's", Tr.build, ns.Data.build)
local profCount, gaps, orphans, homeless = 0, {}, 0, 0
for line, ranks in pairs(Tr.ranks) do
	profCount = profCount + 1
	for step = 2, 4 do
		local n = 0
		for _, src in ipairs(ranks[step] or {}) do
			if type(src) == "table" then
				n = n + 1
				local npc = Tr.npcs[src[2]]
				if not npc then
					orphans = orphans + 1
				elseif type(npc[2]) ~= "table" then
					homeless = homeless + 1
				end
			end
		end
		if n == 0 then
			gaps[#gaps + 1] = line .. ":" .. step
		end
	end
end
check("every profession's Journeyman, Expert and Artisan has a teacher", table.concat(gaps, ","), "")
check("twelve professions", profCount, 12)
check("every teacher is in the list", orphans, 0)
check("every teacher stands somewhere", homeless, 0)
check("Annora waits inside Uldaman", Tr.npcs[11073][2].inside, "Uldaman")

check("a cap the data does not know names no rank", ns.NextRank(197, 50), nil)
check("nor does a skill without trainer ranks", ns.NextRank(40, 75), nil)
check("150 asks for Expert", select(2, ns.NextRank(197, 150)), 3)
check("300 is the top", ns.NextRank(197, 300), "top")

local function Teachers()
	ns.ForgetProfession()
	ns.RefreshPanel()
	local out = {}
	for i = 2, #panel.rows do
		if panel.rows[i].shown then
			out[#out + 1] = panel.rows[i]
		end
	end
	return out
end

local savedTailoring = Skill[197]
PlayerMapID, PlayerPos = 1453, { 0.5, 0.5 } -- Stormwind City, 258 yards from Georgio Bolero
PlayerFaction, PlayerLevel = "Alliance", 30
Skill[197], SkillMax = 150, 150
local rows = Teachers()
check("at 150 the panel names the next rank", tostring(panel.header.text):find("learn Expert Tailoring", 1, true) ~= nil and panel.header.shown, true)
check("and no plain message", panel.message.shown, false)
check("the first row is the heading's", panel.rows[1].shown, false)
check("Alliance: three Expert Tailoring trainers", #rows, 3)
check("nearest first: Georgio Bolero in Stormwind", rows[1].teacher and rows[1].teacher.name, "Georgio Bolero")
check("with how far", tostring(rows[1].cost.text):find("258 yards", 1, true) ~= nil, true)
check("and where, by the client's zone", tostring(rows[1].detail.text):find("Stormwind City", 1, true) ~= nil, true)
check("then Forever's Dalaran, farther on this continent", rows[2] and rows[2].teacher.name, "Charles Worth")
check("in Alterac Mountains", rows[2] and tostring(rows[2].detail.text):find("Alterac Mountains", 1, true) ~= nil, true)
check("then Theramore, on another continent", rows[3] and rows[3].teacher.name, "Timothy Worthington")
check("which has no distance", rows[3] and rows[3].cost.text, "")
check("named by its flight master's town", rows[3] and tostring(rows[3].detail.text):find("Theramore", 1, true) ~= nil, true)
check("the panel fits the heading and three rows", panel.height, 30 + 4 * 42 - 2 + 8 + 24 + 26)
check("a level the player has goes unsaid", tostring(rows[1].detail.text):find("level", 1, true), nil)

rows[1].scripts.OnEnter(rows[1])
check("hover: the rank", GameTooltip.title, "Expert Tailoring")
check("hover: who and how", has(GameTooltip.lines, "Georgio Bolero trains it."), true)
check("hover: where", has(GameTooltip.lines, "Stormwind City (258 yards) away."), true)
check("hover: the level asked", has(GameTooltip.lines, "Asks for level 20."), true)
check("hover: what a click does", has(GameTooltip.lines, "Click to put a pin on your map."), true)
Waypoint, Tracked = nil, false
local openedBefore = #Opened
rows[1]:Click()
check("a click pins the trainer on the zone map", Waypoint and Waypoint.uiMapID, 1453)
check("and follows the pin", Tracked, true)
check("a click selects no recipe", #Opened, openedBefore)

local _, capLines = ns.TipLines(ns.Evaluate(VEST, nil, nil, true))
check("a capped recipe names the rank to learn", has(capLines, "No point can come until you learn Expert Tailoring."), true)
check("and the nearest teacher", has(capLines, "Nearest: Georgio Bolero, Stormwind City (258 yards)."), true)

PlayerLevel = 15
rows = Teachers()
check("too low a level shows on the row", tostring(rows[1].detail.text):find("level 20", 1, true) ~= nil, true)
PlayerLevel = 30

PlayerFaction = "Horde"
rows = Teachers()
check("Horde: the Horde trainers", rows[1] and rows[2] and (rows[1].teacher.name .. "," .. rows[2].teacher.name), "Daryl Stack,Josef Gregorian")
check("nearest first", rows[1].teacher.yards < rows[2].teacher.yards, true)
PlayerPos = nil -- the client will not say where the player is
rows = Teachers()
check("no position: still listed, by name", rows[1] and rows[2] and (rows[1].teacher.name .. "," .. rows[2].teacher.name), "Daryl Stack,Josef Gregorian")
check("and without distances", rows[1].cost.text, "")
PlayerPos, PlayerFaction = { 0.5, 0.5 }, "Alliance"

OpenLine, Skill[129] = 129, 150 -- First Aid: Expert comes from a book
rows = Teachers()
check("a book rank: learn Expert First Aid", tostring(panel.header.text):find("learn Expert First Aid", 1, true) ~= nil, true)
check("from the vendor who sells it", rows[1] and rows[1].teacher.name, "Deneb Walker")
check("the row says so", tostring(rows[1].detail.text):find("sells the book", 1, true) ~= nil, true)
rows[1].scripts.OnEnter(rows[1])
check("hover: the book teaches it", has(GameTooltip.lines, "Deneb Walker sells the book, which teaches it."), true)
OpenLine = 197

Skill[197], SkillMax = 300, 300
Teachers()
check("at 300: the top rank", tostring(panel.message.text):find("At 300: the top rank", 1, true) ~= nil and panel.message.shown, true)
check("with no heading", panel.header.shown, false)
check("and no teachers", panel.rows[2].shown, false)

local ench = ns.WhereToLearn(333, 225, "Enchanting", 1)
check("Artisan Enchanting: Annora", ench.list[1] and ench.list[1].name, "Annora")
check("at Uldaman's entrance, inside", tostring(ench.list[1].place):find("Uldaman (", 1, true) == 1, true)
check("she teaches both sides", #ench.list, 1)

-- Forever's own teachers (tools/skillup-data/forever-teachers.json).
local function Teaches(line, step, npc)
	for _, src in ipairs(Tr.ranks[line][step]) do
		if type(src) == "table" and src[2] == npc then
			return true
		end
	end
	return false
end
check("Forever's teachers: Charles Worth, Expert Tailoring, Alliance", Teaches(197, 3, 251972) and Tr.npcs[251972].side, "A")
check("Master Mycologist Shurome, Artisan Alchemy, both sides", Teaches(171, 4, 259585) and Tr.npcs[259585].side, nil)
check("a crafting teacher gets only the rank named", Teaches(197, 2, 251972), false)
check("a gathering teacher every rank", Teaches(186, 2, 255891) and Teaches(186, 3, 255891) and Teaches(186, 4, 255891), true)
check("Zephras Isle's stand on its own map", Tr.npcs[252380][2][1], 2991)
check("Rog'mar, named by its flight master", Tr.npcs[256655][2][4], "Rog'mar")
PlayerMapID, PlayerPos = 1416, { 0.18, 0.6 } -- Dalaran, Alterac Mountains
Skill[197], SkillMax = 150, 150
rows = Teachers()
check("in Dalaran: Charles Worth is nearest", rows[1] and rows[1].teacher.name, "Charles Worth")
PlayerFaction = "Horde"
rows = Teachers()
check("but not for the Horde", rows[1] and rows[1].teacher.name ~= "Charles Worth" and rows[2].teacher.name ~= "Charles Worth", true)
PlayerFaction = "Alliance"

-- A trainer window teaches the addon: Lawrence Schneider offers Expert Tailoring in Forever's guide,
-- which the classic-db does not credit him with.
PlayerMapID, PlayerPos = 1453, { 0.5, 0.5 }
Trainer = { guid = "Creature-0-3626-0-12-9300-E4C382583F", name = "Lawrence Schneider", faction = "Alliance", tradeskill = true, step = { "Expert Tailoring", "", 20 } }
FireEvent("TRAINER_SHOW")
local taught = ns.db.taught and ns.db.taught[9300] -- a made-up id: 1300 teaches recipes in the data now
check("a trainer window's rank is kept", taught and taught.ranks[197] and taught.ranks[197][3], 20)
check("with their name and side", taught and (taught.name .. "," .. taught.side), "Lawrence Schneider,A")
rows = Teachers()
check("and listed from then on, where the player stood", rows[1] and rows[1].teacher.name, "Lawrence Schneider")
check("the panel still shows three", #rows, 3)
Trainer.guid, Trainer.name = "Creature-0-3626-0-12-1346-E4C382583F", "Georgio Bolero"
FireEvent("TRAINER_SHOW")
check("a trainer the data already has is not kept twice", ns.db.taught[1346], nil)
Trainer.guid, Trainer.step = "Creature-0-3626-0-12-9999-E4C382583F", { "Something Else", "", 5 }
FireEvent("TRAINER_SHOW")
check("a step it cannot name is not kept", ns.db.taught[9999], nil)
check("but noted for /kwu status", ns.db.taughtMiss and ns.db.taughtMiss.name, "Something Else")
Trainer.step, Trainer.tradeskill = { "Expert Tailoring", "", 20 }, false
FireEvent("TRAINER_SHOW")
check("a class trainer teaches nothing here", ns.db.taught[9999], nil)
check("a split name reads too: Tailoring (Expert)", table.concat({ ns.RankForService("Tailoring", "(Expert)") }, ","), "197,3")
check("and a client without the spell's name reads none", ns.RankForService("Expert Mining", nil), nil)
out = capture(function()
	SlashCmdList.KROOLWORLDFOREVER_SKILLUP("status")
end)
check("/kwu status: what trainer windows added", has(out, "trainer windows added 1 ranks at 1 trainers"), true)
check("/kwu status: the step it could not name", has(out, '"Something Else"'), true)
Trainer = nil
ns.db.taught, ns.db.taughtMiss = nil, nil
ns.ForgetPlaces()

Skill[197], SkillMax = savedTailoring, 75
PlayerMapID, PlayerPos = 1439, nil
ns.ForgetProfession()

-- ---------------------------------------------------------------- recipe profit (0.35.0)

-- A recipe item's tooltip: what one craft earns, under Auctionator's lines.
do
	local D = root.features.reagents.Data
	local PLANS, SPELL, OUT = 3870, 3504, 3840 -- Plans: Green Iron Shoulders
	local IRON, STONE, DYE = 3575, 3486, 2605 -- Iron Bar x7, Heavy Grinding Stone, Green Dye
	check("data: the Plans teach Green Iron Shoulders", D.teaches[PLANS], SPELL)
	check("data: which make the shoulders", D.recipes[SPELL][4], OUT)
	check("the tooltip hook is in", ns.profitHooked, true)
	Items[OUT] = { name = "Green Iron Shoulders", sell = 1500, class = 4, stack = 1 }
	Items[IRON] = { name = "Iron Bar", class = 7 }
	Items[STONE] = { name = "Heavy Grinding Stone", class = 7 }
	Items[DYE] = { name = "Green Dye", class = 7 }
	Prices[IRON], Prices[STONE], Prices[DYE] = 2000, 1500, 500 -- materials 7 x 20s + 15s + 5s = 1g 60s
	Prices[OUT] = 40000 -- 3g 80s after the cut
	local function Tip(id)
		GameTooltip:SetOwner(UIParent)
		ns.OnProfitTooltip(GameTooltip, { id = id })
		return GameTooltip
	end
	local function Right()
		return tostring(GameTooltip.right[1])
	end

	local tt = Tip(PLANS)
	check("a recipe: Craft Profit", tt.lines[1], "Craft Profit")
	check("...a gain in green: 3g 80s less 1g 60s", Right(), "|cff40ff40+|r" .. root.Money(22000))
	check("...then what it sells for and what it takes", tostring(tt.lines[2]):find("Sells for", 1, true) ~= nil and tostring(tt.lines[2]):find(root.Money(16000), 1, true) ~= nil, true)
	check("...from Reagent Uses' data when the client has no schematic", Schematics[SPELL], nil)

	Schematics[SPELL] = { out = OUT, qmin = 1, qmax = 3, reagents = { { IRON, 7 }, { STONE, 1 }, { DYE, 1 } } }
	tt = Tip(PLANS)
	check("the client's schematic: what a craft makes counts (2 on average)", Right(), "|cff40ff40+|r" .. root.Money(2 * 38000 - 16000))
	check("...and says so", tostring(tt.lines[2]):find("2 made sell for", 1, true) ~= nil, true)
	Schematics[SPELL] = nil

	Prices[OUT] = 10000
	Tip(PLANS)
	check("a loss in red", Right(), "|cffff5555-|r" .. root.Money(16000 - 9500))
	Prices[OUT] = nil
	tt = Tip(PLANS)
	check("no auction price: the vendor price", Right(), "|cffff5555-|r" .. root.Money(16000 - 1500))
	check("...and says it is a vendor's", tostring(tt.lines[2]):find("to a vendor", 1, true) ~= nil, true)
	Items[OUT].sell = 0
	Tip(PLANS)
	check("no price for the result: says so", Right(), "|cffaaaaaano price for Green Iron Shoulders|r")
	Items[OUT].sell, Prices[OUT] = 1500, 40000
	Prices[DYE] = nil
	Tip(PLANS)
	check("no price for a material: names it", Right(), "|cffaaaaaano price for Green Dye|r")
	Prices[DYE] = 500
	Ages[OUT] = 5
	Tip(PLANS)
	check("an old auction price is marked", Right():find("(old prices)", 1, true) ~= nil, true)
	Ages[OUT] = nil
	Tip(PLANS)
	check("...and a fresh one is not", Right():find("old prices", 1, true), nil)
	AuctionatorOn(false)
	Tip(PLANS)
	check("no Auctionator: says it needs it", Right(), "|cffaaaaaaneeds Auctionator prices|r")
	AuctionatorOn(true)

	local formula
	for item, spell in pairs(D.teaches) do
		if D.recipes[spell] and D.recipes[spell][4] == 0 then
			formula = item
			break
		end
	end
	check("data: some recipe item teaches an enchant", formula ~= nil, true)
	check("an enchant makes no item: no line", #Tip(formula).lines, 0)
	check("not a recipe item: no line", #Tip(IRON).lines, 0)
	check("a secret item id: no line, no error", #Tip(Secret(PLANS)).lines, 0)
	GameTooltip:SetOwner(UIParent)
	ns.OnProfitTooltip({}, { id = PLANS })
	check("other tooltips are left alone", #GameTooltip.lines, 0)
	root.SetOption(ns, "profit", false)
	check("option off: no line", #Tip(PLANS).lines, 0)
	root.SetOption(ns, "profit", true)
	check("option on again: the line", #Tip(PLANS).lines, 2)
end

-- ---------------------------------------------------------------- who sells it (0.36.0)

-- A recipe you have not learned: QuestieDB's vendors of its recipe items, your side's nearest
-- first, and a click puts the map pin on the nearest.
do
	local D = root.features.reagents.Data
	local KIT, KIT_ITEM = 1255095, 252812 -- Forceful Heavy Armor Kit; its pattern (Forever's own: "R")
	local HARNESS, HARNESS_ITEM = 4096, 13287 -- Raptor Hide Harness; its pattern
	check("data: the pattern teaches the kit", D.teaches[KIT_ITEM], KIT)
	check("data: the kit's source is only a recipe item", D.recipes[KIT][5], "R")
	check("data: the harness is a vendor's", D.recipes[HARNESS][5], "V")
	local kit = { id = KIT, name = "Forceful Heavy Armor Kit", unknown = true, src = "R", learn = 135 }
	local harness = { id = HARNESS, name = "Raptor Hide Harness", unknown = true, src = "V", learn = 140 }
	local function ToastText()
		local t = root.UI.ToastOf(panel)
		return t and t.text and tostring(t.text.text) or ""
	end

	-- Without QuestieDB: the letters, and a word on what it would add.
	ns.ForgetSellers()
	check("no QuestieDB: no sellers", ns.WhereToBuy(KIT), nil)
	check("...the row tag keeps the letters", tostring(ns.UnknownTag(kit)):find(": recipe", 1, true) ~= nil, true)
	check("...the tooltip says what QuestieDB would add", tostring(ns.SellerLines(kit)[1]):find("With QuestieDB installed", 1, true) ~= nil, true)
	check("...not for a trainer's recipe", #ns.SellerLines({ id = 1, unknown = true, src = "T" }), 0)

	AreaNames = { [1657] = "Darnassus", [11] = "Wetlands", [357] = "Feralas", [45] = "Arathi Highlands" }
	C_Map.GetAreaInfo = function(area)
		return AreaNames[area]
	end
	local Vendors = { [KIT_ITEM] = { 3005, 4225, 7854, 8160, 9999 }, [HARNESS_ITEM] = { 2819 } }
	local Npcs = {
		[4225] = { "Saenorion", "A", { [1657] = { { 50, 50 } } } },
		[8160] = { "Nioma", "A", { [11] = { { 40, 60 } } } },
		[3005] = { "Mahu", "H", { [357] = { { 20, 20 } } } },
		[7854] = { "Jangdor Swiftstrider", "H", { [357] = { { 70, 30 } } } },
		[2819] = { "Tunkk", "H", { [45] = { { 74, 33 } } } }, -- a zone with no map in this world
		[9999] = { "Hostile Peddler", nil, { [1657] = { { 10, 10 } } } }, -- hostile to both
	}
	-- QuestieDB as GetLibQuestieDB hands it over (Core/QuestieDB.lua); no entity globals.
	local lib = {}
	lib.Item = {
		vendors = function(id)
			return Vendors[id]
		end,
	}
	lib.Npc = {
		name = function(id)
			return Npcs[id] and Npcs[id][1]
		end,
		friendlyToFaction = function(id)
			return Npcs[id] and Npcs[id][2]
		end,
		spawns = function(id)
			return Npcs[id] and Npcs[id][3]
		end,
	}
	GetLibQuestieDB = function(contract, addon)
		return contract == 6 and type(addon) == "string" and lib or nil
	end
	__ns._ForgetQuestieDB()
	PlayerFaction = "Alliance"
	PlayerMapID, PlayerPos = 1457, { 0.5, 0.52 } -- in Darnassus, beside Saenorion
	ns.ForgetSellers()
	local buy = ns.WhereToBuy(KIT)
	check("the kit: your side's vendors", buy and #buy.mine, 2)
	check("...the nearest first", buy.mine[1].name, "Saenorion")
	check("...in his zone, by the client's name", buy.mine[1].place, "Darnassus")
	check("...a distance on your continent", buy.mine[1].yards ~= nil and buy.mine[1].yards < 100, true)
	check("...another continent's after, with no distance", buy.mine[2].name == "Nioma" and buy.mine[2].yards == nil, true)
	check("...the other side's apart", #buy.other == 2 and buy.otherSide == "Horde", true)
	check("...one hostile to both left out", buy.mine[3] == nil and buy.other[3] == nil, true)
	check("the row tag: vendor and the nearest's zone", tostring(ns.UnknownTag(kit)):find(": vendor, Darnassus", 1, true) ~= nil, true)
	check("the learn line: a vendor now, not a recipe item", tostring(ns.LearnLine(kit)):find("a recipe a vendor sells", 1, true) ~= nil, true)
	local lines = ns.SellerLines(kit)
	check("the tooltip: sold by", lines[1], "Sold by:")
	check("...the nearest with zone and distance", tostring(lines[2]):find("Saenorion, Darnassus (", 1, true) ~= nil, true)
	check("...then the next", tostring(lines[3]):find("Nioma, Wetlands", 1, true) ~= nil, true)
	check("...and the click", tostring(lines[4]):find("map pin", 1, true) ~= nil, true)
	check("...no Horde names", tostring(table.concat(lines, " ")):find("Mahu", 1, true), nil)

	local harnessBuy = ns.WhereToBuy(HARNESS)
	check("the harness: no vendor of your side", #harnessBuy.mine, 0)
	check("...a Horde one", harnessBuy.other[1].name, "Tunkk")
	check("...placed by zone name with no map", harnessBuy.other[1].place, "Arathi Highlands")
	-- It also drops (Dragonmaw Centurion, classic-db): for an Alliance player that is the way (0.62.0).
	check("the row tag: where it drops, as only Horde vendors sell it", tostring(ns.UnknownTag(harness)):find(": drop, ", 1, true) ~= nil, true)
	check("...the tooltip still says who sells it", tostring(ns.SellerLines(harness)[1]):find("Only Horde vendors", 1, true) ~= nil, true)
	check("the tooltip: only Horde vendors", tostring(ns.SellerLines(harness)[1]):find("Only Horde vendors sell it:|r Tunkk, Arathi Highlands.", 1, true) ~= nil, true)

	-- A click: the pin on the nearest, or why there is none.
	Waypoint = nil
	Items[KIT_ITEM] = { name = "Pattern: Forceful Heavy Armor Kit" }
	check("a click on the kit: not a recipe to select", ns.ShowRecipe(kit), false)
	check("...the map pin on Saenorion, in Darnassus", Waypoint and Waypoint.uiMapID, 1457)
	check("...the toast names him and the pattern", ToastText():find("Map pin on Saenorion, Darnassus", 1, true) ~= nil and ToastText():find("sells Pattern: Forceful Heavy Armor Kit", 1, true) ~= nil, true)
	check("...logged", ns.db.clicks[#ns.db.clicks].list, "pinned")
	Waypoint = nil
	ns.ShowRecipe(harness)
	check("a click on the harness: a pin on its dropper", Waypoint ~= nil, true)
	check("...the toast names it", ToastText():find("Map pin on Dragonmaw Centurion", 1, true) ~= nil and ToastText():find("drops Raptor Hide Harness", 1, true) ~= nil, true)

	-- The panel (0.37.0, owner: "its still showing raptor hide harness on my Night elf"): a recipe
	-- only the other side's vendors sell, with no other way to learn it, is not offered.
	check("only Horde vendors sell the harness", ns.OtherSideOnly(HARNESS, "V"), true)
	check("...but a recipe that also drops stays", ns.OtherSideOnly(HARNESS, "VD"), false)
	check("the kit: your side sells it too", ns.OtherSideOnly(KIT, "R"), false)
	check("a recipe no vendor sells is not hidden on a guess", ns.OtherSideOnly(1, "R"), false)
	-- Plan Route (0.68.2): one that also drops is still never bought from the other side's vendor.
	check("only the other side's vendors sell it, whatever else teaches it", ns.OtherSideSells(HARNESS) and not ns.OtherSideSells(KIT), true)
	local function Offered()
		OpenLine, Skill[165] = 165, 150
		ns.ForgetProfession()
		for _, c in ipairs(ns.RouteCandidates(ns.OpenProfession())) do
			if c.id == HARNESS then
				return c.src
			end
		end
	end
	local wasLine, wasLw, wasSrc = OpenLine, Skill[165], D.recipes[HARNESS][5]
	D.recipes[HARNESS][5] = "VD"
	check("route: a recipe only Horde vendors sell is not planned for an Alliance character", Offered(), nil)
	PlayerFaction = "Horde"
	check("route: ...and is for a Horde one", Offered(), "V")
	PlayerFaction = "Alliance"
	OpenLine, Skill[165], D.recipes[HARNESS][5] = wasLine, wasLw, wasSrc
	ns.ForgetProfession()
	local oldLine, oldLw, oldUnknown = OpenLine, Skill[165], ns.db.unknown
	OpenLine, Skill[165] = 165, 150
	root.SetOption(ns, "unknown", true)
	ns.ForgetProfession()
	local inPanel, offered = Unknowns(ns.Rank())
	check("a Night Elf leatherworker at 150 is not offered the harness", inPanel[HARNESS], nil)
	check("...but other recipes to learn still are", offered > 0, true)
	PlayerFaction = "Horde"
	ns.ForgetProfession()
	inPanel = Unknowns(ns.Rank())
	check("a Horde leatherworker is", inPanel[HARNESS] ~= nil, true)
	PlayerFaction = "Alliance"
	OpenLine, Skill[165] = oldLine, oldLw
	root.SetOption(ns, "unknown", oldUnknown)
	ns.ForgetProfession()

	-- A Horde character: the other way round.
	PlayerFaction = "Horde"
	buy = ns.WhereToBuy(KIT)
	check("Horde: Mahu and Jangdor are yours", #buy.mine == 2 and buy.otherSide == "Alliance", true)
	check("Horde: the harness's Tunkk is yours", ns.WhereToBuy(HARNESS).mine[1].name, "Tunkk")
	check("Horde: Tunkk's place with no distance", ns.SellerText(ns.WhereToBuy(HARNESS).mine[1]), "Tunkk, Arathi Highlands")
	PlayerFaction = "Alliance"

	-- QuestieDB that errors, or names nothing: no sellers, no error.
	lib.Item.vendors = function()
		error("questiedb broke")
	end
	ns.ForgetSellers()
	check("QuestieDB errors: no sellers", ns.WhereToBuy(KIT), nil)
	check("...the tag falls back to the letters", tostring(ns.UnknownTag(kit)):find(": recipe", 1, true) ~= nil, true)
	check("...and the tooltip says nothing of QuestieDB", #ns.SellerLines(kit), 0)
	GetLibQuestieDB, AreaNames = nil, nil
	__ns._ForgetQuestieDB()
	C_Map.GetAreaInfo = nil
	ns.ForgetSellers()
	PlayerMapID, PlayerPos = 1439, nil
end

-- ---------------------------------------------------------------- recipes few trainers teach (0.42.4)

-- Owner, 2026-12-08: "where is dragonscale gauntlets learned? i dont see where its from". "A trainer"
-- read as any Leatherworking trainer; only two teach it, and only to Dragonscale Leatherworkers.
do
	local GAUNTLETS, PANTS = 10619, 2153 -- Dragonscale Gauntlets; Handstitched Leather Pants (any trainer)
	local DRAGONSCALE = 10656
	local taught, specs = Tr.taught[GAUNTLETS], Tr.specs[DRAGONSCALE]
	check("data: Gauntlets are taught by Peter Galen and Thorkaf Dragoneye", taught and taught[1] == 7866 and taught[2] == 7867 and #taught, 2)
	check("data: ...to Dragonscale Leatherworkers", taught.spec, DRAGONSCALE)
	check("data: ...whose quest asks level 40 and skill 225, from the same two", specs[2][1] == 7866 and specs[3][1] == 7867 and specs[2][2] .. "/" .. specs[2][3], "40/225")
	check("data: the specialization's name and noun", specs.who, "Dragonscale Leatherworker")
	check("data: its NPCs are in the table, with a title", Tr.npcs[7866].title, "Master Dragonscale Leatherworker")
	check("data: a recipe any trainer teaches is not listed", Tr.taught[PANTS], nil)
	check("data: Gnomish and Goblin Engineer, the smiths and the other leatherworkers are found", Tr.specs[20219] ~= nil and Tr.specs[20222] ~= nil and Tr.specs[9787] ~= nil and Tr.specs[9788] ~= nil and Tr.specs[10658] ~= nil and Tr.specs[10660] ~= nil, true)
	for recipe, rec in pairs(Tr.taught) do
		for _, npc in ipairs(rec) do
			if Tr.npcs[npc] == nil then
				check("data: teacher " .. npc .. " of " .. recipe .. " has a position", false, true)
			end
		end
		if rec.spec and Tr.specs[rec.spec] == nil then
			check("data: specialization " .. rec.spec .. " is described", false, true)
		end
	end

	local oldLine, oldSkill, oldName, oldChild = OpenLine, Skill[165], ProfName[165], ChildOf[165]
	OpenLine, Skill[165], ProfName[165], ChildOf[165] = 165, 230, "Leatherworking", 2945
	ns.ForgetProfession()
	ns.ForgetPlaces()
	PlayerFaction = "Alliance"
	PlayerMapID, PlayerPos = 1453, { 0.5, 0.5 }
	local gauntlets = { id = GAUNTLETS, name = "Dragonscale Gauntlets", unknown = true, src = "T", learn = 200 }
	local pants = { id = PANTS, name = "Handstitched Leather Pants", unknown = true, src = "T", learn = 15 }
	local function Joined(lines)
		return table.concat(lines, "\n")
	end

	-- Without the specialization.
	SpellKnown[DRAGONSCALE] = nil
	local t = ns.WhereTaught(GAUNTLETS)
	check("the Alliance's teacher: Peter Galen", t.mine[1].name, "Peter Galen")
	check("...the Horde's apart", t.other[1].name == "Thorkaf Dragoneye" and t.otherSide, "Horde")
	check("...the specialization is not known", t.spec.known, false)
	local line = ns.LearnLine(gauntlets)
	check("the learn line: Dragonscale only", line:find("Only Dragonscale Leatherworkers can learn it", 1, true) ~= nil, true)
	check("...from the quest's skill (225), not the recipe's 200", line:find("from skill 225.", 1, true) ~= nil, true)
	check("...no longer 'a trainer'", line:find("a trainer", 1, true), nil)
	local lines = Joined(ns.TeacherLines(gauntlets))
	check("the specialization and how to get it", lines:find("Needs Dragonscale Leatherworking first:|r a quest from Peter Galen", 1, true) ~= nil, true)
	check("...with the quest's level and skill from the data", lines:find("at level 40 and Leatherworking 225.", 1, true) ~= nil, true)
	check("taught by: the nearest of your side", lines:find("Taught by:\n  Peter Galen, Master Dragonscale Leatherworker", 1, true) ~= nil, true)
	check("...a click for the pin", lines:find("Click for a map pin on the nearest.", 1, true) ~= nil, true)
	check("...not the Horde's Thorkaf", lines:find("Thorkaf", 1, true), nil)
	TestLocale = "deDE"
	SpellNames[DRAGONSCALE] = "Drachenschuppenlederverarbeitung"
	check("deDE: the specialization is named by the game", ns.WhereTaught(GAUNTLETS).spec.name, "Drachenschuppenlederverarbeitung")
	check("deDE: its noun stays the data's", ns.WhereTaught(GAUNTLETS).spec.who, "Dragonscale Leatherworker")
	SpellNames[DRAGONSCALE] = nil
	check("deDE: no name from the game: ours", ns.WhereTaught(GAUNTLETS).spec.name, "Dragonscale Leatherworking")
	TestLocale = "enUS"
	SpellNames[DRAGONSCALE] = "Drachenschuppenlederverarbeitung"
	check("enUS: the data's name even when the game answers", ns.WhereTaught(GAUNTLETS).spec.name, "Dragonscale Leatherworking")
	SpellNames[DRAGONSCALE] = nil
	check("the row tag: needs the specialization", ns.UnknownTag(gauntlets):find("needs Dragonscale Leatherworking", 1, true) ~= nil, true)
	check("the short form", ns.LearnShort(gauntlets):find("Only Dragonscale Leatherworkers can learn it: get Dragonscale Leatherworking first (level 40).", 1, true) ~= nil, true)
	check("the panel leaves it out", ns.CannotLearn(GAUNTLETS), true)
	root.SetOption(ns, "unknown", true)
	local inPanel, offered = Unknowns(ns.Rank())
	check("...of the recipes to learn now", inPanel[GAUNTLETS], nil)
	check("...but not the other recipes to learn", offered > 0, true)
	local oTip = ns.EvaluateUnknown(GAUNTLETS, ns.OpenProfession(), false, nil)
	local _, tip = ns.TipLines(oTip)
	check("the tooltip carries it all", Joined(tip):find("Only Dragonscale Leatherworkers can learn it, from skill 225.", 1, true) ~= nil and Joined(tip):find("Taught by:", 1, true) ~= nil, true)

	-- A click: the pin on the nearest teacher (Azshara, on the other continent from Stormwind).
	Waypoint = nil
	check("a click: not a recipe to select", ns.ShowRecipe(gauntlets), false)
	check("...the map pin is set", Waypoint ~= nil, true)
	local toast = root.UI.ToastOf(panel)
	check("...the toast names the teacher", toast and tostring(toast.text.text):find("Map pin on Peter Galen, Master Dragonscale Leatherworker", 1, true) ~= nil, true)
	Waypoint = nil

	-- With it.
	SpellKnown[DRAGONSCALE] = true
	line = ns.LearnLine(gauntlets)
	check("known: still Dragonscale only, from the recipe's skill", line:find("Only Dragonscale Leatherworkers can learn it, from skill 200.", 1, true) ~= nil, true)
	lines = Joined(ns.TeacherLines(gauntlets))
	check("known: no quest to get", lines:find("Needs", 1, true), nil)
	check("known: it says so and names the teacher", lines:find("You know Dragonscale Leatherworking.", 1, true) ~= nil and lines:find("Taught by:", 1, true) ~= nil, true)
	check("known: the row tag is the trainer", ns.UnknownTag(gauntlets):find(": trainer", 1, true) ~= nil, true)
	check("known: the short form names him", ns.LearnShort(gauntlets):find("Learn it from a trainer: Peter Galen", 1, true) ~= nil, true)
	check("known: the panel offers it", ns.CannotLearn(GAUNTLETS), false)
	ns.ForgetProfession()
	inPanel = Unknowns(ns.Rank())
	check("...in the list", inPanel[GAUNTLETS] ~= nil, true)

	-- A client that will not say: nothing is hidden on a guess.
	SpellKnownBroken = true
	check("no spellbook: not known either way", ns.WhereTaught(GAUNTLETS).spec.known, nil)
	check("...so the panel keeps it", ns.CannotLearn(GAUNTLETS), false)
	SpellKnownBroken = false
	SpellKnown[DRAGONSCALE] = nil

	-- The Horde's: Thorkaf is theirs.
	PlayerFaction = "Horde"
	t = ns.WhereTaught(GAUNTLETS)
	check("Horde: Thorkaf teaches it", t.mine[1].name == "Thorkaf Dragoneye" and t.other[1].name, "Peter Galen")
	PlayerFaction = "Alliance"

	-- Only the other side's trainers teach it: said so, and left out of the panel.
	local real = Tr.taught[GAUNTLETS]
	Tr.taught[GAUNTLETS] = { 7867 }
	ns.ForgetProfession()
	check("other side only: no teacher of yours", #ns.WhereTaught(GAUNTLETS).mine, 0)
	lines = Joined(ns.TeacherLines(gauntlets))
	check("...the tooltip says only Horde trainers teach it", lines:find("Only Horde trainers teach it:|r Thorkaf Dragoneye, Master Dragonscale Leatherworker", 1, true) ~= nil, true)
	check("...the short form too", ns.LearnShort(gauntlets):find("Only Horde trainers teach it: Thorkaf Dragoneye", 1, true) ~= nil, true)
	check("...the row tag", ns.UnknownTag(gauntlets):find(": Horde trainer", 1, true) ~= nil, true)
	check("...the learn line is not a specialization's", ns.LearnLine(gauntlets):find("Only some trainers teach it, from skill 200.", 1, true) ~= nil, true)
	check("...the panel leaves it out", ns.CannotLearn(GAUNTLETS), true)
	inPanel = Unknowns(ns.Rank())
	check("...of the recipes to learn now", inPanel[GAUNTLETS], nil)
	PlayerFaction = "Horde"
	ns.ForgetProfession()
	inPanel = Unknowns(ns.Rank())
	check("...but a Horde character is offered it", inPanel[GAUNTLETS] ~= nil, true)
	PlayerFaction = "Alliance"
	Tr.taught[GAUNTLETS] = real
	ns.ForgetProfession()

	-- A recipe any trainer teaches reads as before.
	check("common recipe: no teachers named", ns.WhereTaught(PANTS), nil)
	check("...'a trainer' still", ns.LearnLine(pants):find("Learn it from a trainer, from skill 15.", 1, true) ~= nil, true)
	check("...no extra lines", #ns.TeacherLines(pants), 0)
	check("...the row tag keeps 'trainer'", ns.UnknownTag(pants):find(": trainer", 1, true) ~= nil, true)
	check("...and the panel keeps it", ns.CannotLearn(PANTS), false)

	-- A specialization the player lacks and whose skill is below the recipe's: the recipe's wins.
	Tr.specs[DRAGONSCALE][2][3] = 150
	check("a quest that asks less than the recipe: the recipe's skill", ns.LearnLine(gauntlets):find("from skill 200.", 1, true) ~= nil, true)
	Tr.specs[DRAGONSCALE][2][3] = 225

	-- What learning costs (owner: "on these unknown things like tough scorpoid breastplate that is a
	-- buyable recipe i wish it showed the recipe cost when hovered").
	local SCORPID, SCORPID_ITEM = 10525, 8395 -- Tough Scorpid Breastplate; its pattern
	check("data: the pattern's vendor price is 40s", Tr.costs.buy[SCORPID], 4000)
	check("data: Dragonscale Gauntlets' trainer fee is 40s", Tr.costs.fee[GAUNTLETS], 4000)
	check("data: the pattern teaches the breastplate", root.features.reagents.Data.teaches[SCORPID_ITEM], SCORPID)
	local scorpid = { id = SCORPID, name = "Tough Scorpid Breastplate", unknown = true, src = "V", learn = 195 }
	local savedAuctionator = Auctionator
	AuctionatorOn(false)
	check("a vendor's recipe: the price, at a vendor", ns.CostText(scorpid), root.Money(4000) .. " at a vendor")
	check("a trainer's recipe: the fee", ns.CostText(gauntlets), root.Money(4000) .. " at a trainer")
	check("nothing known: no text", ns.CostText({ id = 1, unknown = true, src = "D" }), nil)
	local _, tipLines = ns.TipLines({ id = 1, unknown = true, src = "D", learn = 10, r = { y = 20, g = 40, line = 197 }, skill = 5, band = "yellow", name = "x" })
	check("...and no line", Joined(tipLines):find("Learning it costs", 1, true), nil)
	check("a drop recipe's vendor price is not claimed", ns.CostText({ id = SCORPID, unknown = true, src = "D" }), nil)
	AuctionatorOn(true)
	Prices[SCORPID_ITEM], Ages[SCORPID_ITEM] = 12000, 1
	check("with Auctionator: the auction price too", ns.CostText(scorpid), root.Money(4000) .. " at a vendor, " .. root.Money(12000) .. " at auction")
	check("a drop recipe shows only its auction price", ns.CostText({ id = SCORPID, unknown = true, src = "D" }), root.Money(12000) .. " at auction")
	Ages[SCORPID_ITEM] = 5
	check("...an old one is marked", ns.CostText({ id = SCORPID, unknown = true, src = "D" }), root.Money(12000) .. " at auction (old)")
	Prices[SCORPID_ITEM], Ages[SCORPID_ITEM] = nil, nil
	Auctionator = savedAuctionator

	OpenLine, Skill[165], ProfName[165], ChildOf[165] = oldLine, oldSkill, oldName, oldChild
	PlayerMapID, PlayerPos = 1439, nil
	ns.ForgetProfession()
	ns.ForgetPlaces()
end

-- ---------------------------------------------------------------- slash and hub

out = capture(function()
	SlashCmdList.KROOLWORLDFOREVER_SKILLUP("")
end)
check("/kwu says how the odds are made", has(out, "tuned by 11 crafts"), true)
check("/kwu lists the ranges", has(out, "20-30%"), true)
check("/kwu shows the counts", has(out, "6 of 11 gave a point"), true)
check("/kwu sets each range against the curve", has(out, "the curve expected 9"), true)
out = capture(function()
	SlashCmdList.KROOLWORLDFOREVER_SKILLUP("status")
end)
check("/kwu status names the data build", has(out, ns.Data.build), true)
check("/kwu status names the skill source", has(out, "recipe"), true)
check("/kwu status: refreshed by Auctionator's scans", has(out, "refreshes after its scans"), true)
check("hub status counts crafts", ns.HubStatus():find("11 crafts measured", 1, true) ~= nil, true)
check("hub status says how the crafts sit against the curve", ns.HubStatus():find("% below the curve", 1, true) ~= nil, true)

-- ---------------------------------------------------------------- off means off

capture(function()
	SlashCmdList.KROOLWORLDFOREVER("skillup off")
end)
check("/kw skillup off turns it off", ns.enabled, false)
GameTooltip:SetOwner(UIParent)
ns.OnProfitTooltip(GameTooltip, { id = 3870 })
check("off: no Craft Profit on recipes", #GameTooltip.lines, 0)
logged = #st.log
Craft(VEST, "Off-1", 1)
check("off: crafts not recorded", #st.log, logged)
box:InitRow(vestRow, vestNode)
check("off: no odds in the list", vestRow.kwfOdds.shown, false)
ProfessionsFrame:Show()
FireEvent("TRADE_SKILL_SHOW")
check("off: no panel", panel.shown, false)
Trainer = { guid = "Creature-0-3626-0-12-9300-E4C382583F", name = "Lawrence Schneider", faction = "Alliance", tradeskill = true, step = { "Expert Tailoring", "", 20 } }
FireEvent("TRAINER_SHOW")
check("off: trainer windows teach nothing", ns.db.taught == nil or ns.db.taught[9300] == nil, true)
Trainer = nil
out = capture(function()
	SlashCmdList.KROOLWORLDFOREVER_SKILLUP("")
end)
check("off: its slash says so", has(out, "is off"), true)
capture(function()
	SlashCmdList.KROOLWORLDFOREVER("skillup on")
end)
check("back on", ns.enabled, true)
Clock = Clock + 1 -- a new frame: the profession is read again
box:InitRow(vestRow, vestNode)
check("on: odds return", vestRow.kwfOdds.shown, true)

-- ---------------------------------------------------------------- the route (0.62.0)
-- Owner, 2026-12-20: "how hard would it be to look at the best expected route to max a profession right
-- now", in "75 point chunks" "base on points remaining", "price the other things as being bought unless
-- they are crafted in the process", as "a checklist", with "a blurb about trainers".

do
	-- The cheapest way through, on made-up recipes: a flat chance until each goes grey.
	local function flat(r, x)
		return x < r.g and r.p or 0
	end
	local A = { r = { p = 1, g = 20 }, net = 10 }
	local B = { r = { p = 0.5, g = 40 }, net = 4 }
	local G = { gap = true }
	local pick = ns.SolveRoute({ A, B, G }, 0, 50, 0, flat)
	check("route solver: the cheaper point wins (8 a point over 10)", pick[0] == 2 and pick[39] == 2, true)
	check("route solver: where nothing gives a point, the gap", pick[40] == 3 and pick[49] == 3, true)
	local C = { r = { p = 1, g = 40 }, net = 1, fee = 1000, from = 10 }
	pick = ns.SolveRoute({ A, B, C, G }, 0, 50, 0, flat)
	check("route solver: a fee bigger than it saves keeps the recipe you know", pick[20], 2)
	C.fee = 100
	pick = ns.SolveRoute({ A, B, C, G }, 0, 50, 0, flat)
	check("route solver: a fee it earns back is paid, from the skill it is learned at", pick[9] == 2 and pick[10] == 3 and pick[39] == 3, true)
	local U = { r = { p = 1, g = 40 } } -- no price
	pick = ns.SolveRoute({ U, G }, 0, 10, 0, flat)
	check("route solver: a recipe with no price beats the gap", pick[0], 1)

	-- A plan on the suite's Tailoring: from skill 50, Journeyman's cap at 75.
	OpenLine, Skill[197], SkillMax, SkillMod = 197, 50, 75, 0
	ns.ForgetProfession()
	Prices[BOLT], Prices[THREAD] = 1000, 50
	check("route: Tailoring is routed", ns.Routable(197), true)
	check("route: Mining too, for its smelts", ns.Routable(186), true)
	check("route: not Skinning, Herbalism or Fishing", ns.Routable(393) or ns.Routable(182) or ns.Routable(356), false)
	check("route: not Poisons, whose cap follows your level", ns.Routable(40), false)
	ns.db.routes = nil
	local plan = ns.PlanRoute()
	check("route end: the next 75 points until you pick one", plan and plan.from == 50 and plan.top == 125 and #plan.parts == 1, true)
	plan = ns.PlanRoute(nil, 200)
	check("route end: to the skill asked", plan and plan.top == 200 and #plan.parts == 2 and plan.parts[2].to == 200, true)
	ns.SetRouteEnd(197, 300)
	check("route end: kept for the profession", ns.RouteEnd(197, 50), 300)
	check("route end: never at or under your skill", ns.RouteEnd(197, 300) == 300 and ns.RouteEnd(186, 240) == 300 and ns.RouteEnd(186, 100) == 175, true)
	plan = ns.PlanRoute()
	check("route: planned from your skill to 300", plan and plan.from == 50 and plan.top == 300, true)
	-- Up front: the materials to buy and the recipes' fees, apart from what the results sell back.
	local spendOk, sum = true, 0
	for _, p in ipairs(plan.parts) do
		local buys = p.fees
		for _, b in ipairs(p.buy) do
			buys = buys + (b.cost or 0)
		end
		spendOk = spendOk and math.abs(buys - p.spend) < 0.5
		sum = sum + p.spend
	end
	check("route money: a part's up-front cost is its shopping list and its fees", spendOk, true)
	check("route money: the plan's is its parts'", math.abs(sum - plan.spend) < 0.5 and plan.spend > 0, true)
	check("route money: what comes back is split, vendor and auction", type(plan.vendor) == "number" and type(plan.ah) == "number", true)
	check("route money: the net is what comes back less what is spent", math.abs(plan.vendor + plan.ah - plan.spend - plan.net) < 1, true)
	local rowsNet = 0
	for _, p in ipairs(plan.parts) do
		local partNet = -p.fees
		for _, st in ipairs(p.steps) do
			if st.kind == "craft" then
				partNet = partNet + (st.net or 0)
			end
		end
		rowsNet = rowsNet + partNet
		check("route money: part " .. _ .. "'s net is its crafts' nets less its fees", math.abs(partNet - p.net) < 1 or p.unpriced == true, true)
	end
	check("route money: the parts' nets add to the plan's", math.abs(rowsNet - plan.net) < 1 or plan.unpriced == true, true)
	check("route: in parts of 75 points from your skill, not from 0", plan and #plan.parts == 4 and plan.parts[1].to == 125 and plan.parts[4].from == 275 and plan.parts[4].to == 300, true)
	local points, trains, learns, crafts = 0, {}, 0, 0
	for _, p in ipairs(plan and plan.parts or {}) do
		for _, st in ipairs(p.steps) do
			if st.kind == "craft" or st.kind == "gap" then
				points = points + (st.to - st.from)
			end
			if st.kind == "train" then
				trains[#trains + 1] = st.at .. " " .. st.name
			elseif st.kind == "learn" then
				learns = learns + 1
			elseif st.kind == "craft" then
				crafts = crafts + 1
			end
		end
	end
	check("route: every point from 50 to 300 has a step", points, 250)
	check("route: the ranks trained at their caps", table.concat(trains, ", "), "75 Journeyman Tailoring, 150 Expert Tailoring, 225 Artisan Tailoring")
	check("route: recipes you don't know are learned on the way", learns > 0 and crafts > learns - 1, true)
	local p1 = plan and plan.parts[1]
	local bolt
	for _, b in ipairs(p1 and p1.buy or {}) do
		if b.id == BOLT then
			bolt = b
		end
	end
	check("route: part 1's shopping list buys its cloth, at its price", bolt ~= nil and bolt.units > 0 and bolt.cost == bolt.units * 1000, true)
	check("route: not searched, so marked as the lowest price for every unit", bolt ~= nil and bolt.checked == false, true)
	check("route: and names its trainer visits", p1 and table.concat(p1.trainer, ";"):find("Journeyman Tailoring", 1, true) ~= nil, true)
	check("route: a part spends on its shopping list and fees", p1 and p1.spend > 0 and p1.fees > 0 and p1.net < 0, true)

	-- Made in the process: a material the route crafts first is used, not bought.
	local BOLTR, LINEN = 2963, 2589
	Recipes[BOLTR] = { name = "Bolt of Linen Cloth", line = 197, y = 25, g = 50 }
	Schematics[BOLTR] = { out = BOLT, reagents = { { LINEN, 2 } } }
	Items[LINEN] = { name = "Linen Cloth", class = 7 }
	Items[BOLT].stack = 20
	Prices[LINEN] = 20
	Skill[197] = 25
	ns.ForgetProfession()
	plan = ns.PlanRoute()
	local boltLeg, keep, own, boltBuy = nil, 0, 0, nil
	for _, st in ipairs(plan.parts[1].steps) do
		if st.kind == "craft" and st.id == BOLTR then
			boltLeg = st
			keep = keep + (st.keep or 0)
		elseif st.kind == "craft" then
			own = own + (st.own or 0)
		end
	end
	for _, b in ipairs(plan.parts[1].buy) do
		if b.id == BOLT then
			boltBuy = b
		end
	end
	check("route: crafts the bolts while they give points", boltLeg ~= nil and boltLeg.from == 25, true)
	check("route: keeps them for a later step", keep > 0, true)
	check("route: the later step takes them instead of buying", own > 0 and own == keep, true)
	check("route: the shopping list says so", boltBuy == nil or boltBuy.own == own, true)

	-- The window: a checklist.
	Skill[197] = 50
	ns.ForgetProfession()
	ns.db.routes = nil
	ns.SetRouteEnd(197, 300)
	local shown = ns.OpenRoute()
	local f = ns.RouteFrame()
	check("route window: opens on a new plan", f ~= nil and f:IsShown() and shown ~= nil, true)
	check("route window: says the profession, the points and the cost", tostring(f.banner:GetText()):find("Tailoring 50 to 300: 250 points in 4 parts", 1, true) ~= nil, true)
	check("route window: and its money on its own line", tostring(f.money:GetText()):find("Spend", 1, true) ~= nil, true)
	check("route window: the end slider says where it ends", tostring(f.endText:GetText()), "End at 300")
	local function Find(text)
		for _, r in ipairs(f.rows) do
			if r:IsShown() and tostring(r.text:GetText()):find(text, 1, true) then
				return r
			end
		end
	end
	check("route window: part 1's heading, marked where you are", Find("Part 1: 50 to 125") ~= nil and tostring(Find("Part 1: 50 to 125").text:GetText()):find("you are here", 1, true) ~= nil, true)
	check("route window: the trainer line", Find("Trainer:") ~= nil, true)
	local buyRow = Find("Buy ")
	check("route window: a shopping row", buyRow ~= nil, true)
	check("route window: the rank to train", Find("Train Journeyman Tailoring") ~= nil, true)
	check("route window: crafts, with their skill range", Find("Craft about") ~= nil, true)
	local sv = _G[root.ID.db]
	local errsBefore = #(sv.errors or {})
	local tips, kinds = 0, {}
	for _, r in ipairs(f.rows) do
		if r:IsShown() then
			GameTooltip.lines = {}
			r:GetScript("OnEnter")(r)
			if #GameTooltip.lines > 0 then
				tips = tips + 1
				kinds[r.line.kind] = true
			end
		end
	end
	check("route window: every row's tooltip builds, with no error logged", #(sv.errors or {}) == errsBefore and tips > 5, true)
	check("route window: tooltips for each kind of row", kinds.head and kinds.trainers and kinds.buy and kinds.train and kinds.learn and kinds.craft and true or false, true)
	-- Two money columns (0.63.0, owner: "the current skill up route is pretty confusing about what is
	-- profitable vs costing and the sum etc.").
	local moneyText = tostring(f.money:GetText())
	check("route window: the header sums Spend, Back and Net", moneyText:find("Spend", 1, true) and moneyText:find("Back", 1, true) and moneyText:find("Net", 1, true) and true or false, true)
	check("route window: the columns are named", f.colSpend:GetText() == "Spend" and f.colNet:GetText() == "Net" and f.colSpend:IsShown(), true)
	local headRow = Find("Part 1: 50 to 125")
	check("route window: a part's heading has its spend and net", tostring(headRow.spend:GetText()) ~= "" and tostring(headRow.net:GetText()) ~= "", true)
	check("route window: a shopping row spends, no net", tostring(buyRow.spend:GetText()) ~= "" and tostring(buyRow.net:GetText()) == "", true)
	check("route window: a price not searched is marked rough", tostring(buyRow.spend:GetText()):find("~", 1, true) ~= nil, true)
	local craftRow = Find("Craft about")
	check("route window: a craft row has a signed net, no spend", tostring(craftRow.spend:GetText()) == "" and tostring(craftRow.net:GetText()):find("[%+%-]") ~= nil, true)
	check("route window: the trainer line has no money", tostring(Find("Trainer:").spend:GetText()) == "" and tostring(Find("Trainer:").net:GetText()) == "", true)

	-- A click on an item to buy (owner: "is it possible to populate teh auctionhouse window search
	-- with the itme name if both windows are open when its clicked?").
	local searched, started
	AuctionHouseFrame = { SearchBar = {}, onBuy = true }
	function AuctionHouseFrame:IsShown()
		return true
	end
	function AuctionHouseFrame:SetSearchText(t)
		if self.onBuy then
			searched = t
		end
		return self.onBuy
	end
	function AuctionHouseFrame.SearchBar:StartSearch()
		started = true
	end
	local buyName = ns.ItemName(buyRow.line.id)
	buyRow:Click()
	check("route click: at the auction house, its name goes in the search box", searched, buyName)
	check("route click: ...and is searched", started, true)
	check("route click: no copy box then", f.copy:IsShown(), false)
	AuctionHouseFrame.onBuy = false
	check("route click: on another tab, the name to copy", ns.RouteSearchFor(buyRow.line.id), "copy")
	check("route click: in a box, selected", f.copy:IsShown() and f.copy.edit:GetText() == buyName, true)
	f.copy.edit:SetText("typed over")
	f.copy.edit:GetScript("OnTextChanged")(f.copy.edit)
	check("route click: the box keeps the name", f.copy.edit:GetText(), buyName)
	AuctionHouseFrame = nil
	f.copy:Hide()
	check("route click: away from the auction house, the copy box too", ns.RouteSearchFor(buyRow.line.id) == "copy" and f.copy:IsShown(), true)
	f.copy:Hide()
	local LOADING = 777001
	local requested
	C_Item.RequestLoadItemDataByID = function(id)
		requested = id
	end
	check("an item the client has not loaded: its id for now", ns.ItemName(LOADING), "item " .. LOADING)
	check("...and it asks the server for it", requested == LOADING and ns.waiting[LOADING] == true, true)
	check("route click: an unloaded name is not searched", ns.RouteSearchFor(LOADING), "loading")
	C_Item.RequestLoadItemDataByID = nil
	ns.waiting[LOADING] = nil
	check("route: saved for this character", ns.SavedRoute(197) ~= nil and ns.SavedRoute(197).from == 50, true)
	buyRow.check:SetChecked(true)
	buyRow.check:Click()
	check("route window: a tick is kept", ns.SavedRoute(197).ticks[buyRow.line.key], true)
	check("route window: and shown", buyRow.check:GetChecked() and true or false, true)
	Skill[197] = 80
	ns.ForgetProfession()
	ns.RefreshRoute()
	local first
	for _, r in ipairs(f.rows) do
		if r:IsShown() and r.line and r.line.kind == "craft" then
			first = r
			break
		end
	end
	check("route window: a craft your skill passed ticks itself", first ~= nil and first.auto == true and first.check:GetChecked() and true or false, true)
	local at = ns.SavedRoute(197).at
	Now = Now + 3600
	ns.OpenRoute()
	check("route window: opening again keeps the saved plan", ns.SavedRoute(197).at, at)
	f.replan:Click()
	check("route window: Re-plan starts from your skill now", ns.SavedRoute(197).from == 80 and next(ns.SavedRoute(197).ticks) == nil, true)
	check("route window: in parts from there", #ns.SavedRoute(197).parts == 3 and ns.SavedRoute(197).parts[1].to == 155, true)
	check("the panel's Plan Route button", panel.routeButton ~= nil and panel.routeButton:IsShown(), true)
	f:Hide()
	ns.OnSlash("route")
	check("/kwu route opens it", f:IsShown(), true)
	-- The end slider (owner: "id like a slider i can drag to pick what level i want to end at").
	local toasts, realToast = 0, root.UI.Toast
	root.UI.Toast = function(...)
		toasts = toasts + 1
		return realToast(...)
	end
	local onEnd = f.endSlider:GetScript("OnValueChanged")
	onEnd(f.endSlider, 160)
	onEnd(f.endSlider, 175)
	check("route end: dragging waits until it stops", ns.SavedRoute(197).top, 300)
	check("route end: the label follows the drag", tostring(f.endText:GetText()), "End at 175")
	RunTimers()
	check("route end: then plans to it once", ns.SavedRoute(197).top == 175 and ns.SavedRoute(197).from == 80, true)
	check("route end: quietly, no toast over the sliders", toasts, 0)
	check("route end: kept", ns.RouteEnd(197, 80), 175)
	f.replan:Click()
	check("route end: Re-plan keeps it", ns.SavedRoute(197).top, 175)
	root.UI.Toast = realToast
	ns.SetRouteEnd(197, 300)
	f.replan:Click()

	-- Buying recipes (owner: "we will need toggles about buying recipes and threshold willing to pay for a recipe").
	local function Cand(id)
		for _, c in ipairs(ns.RouteCandidates(ns.OpenProfession())) do
			if c.id == id then
				return c
			end
		end
	end
	local VENDOR_CHEAP, VENDOR_DEAR, DROP, DROP_ITEM = 12089, 18560, 3758, 4292
	check("route recipes: a vendor's, at its price, by default", Cand(VENDOR_CHEAP) ~= nil and Cand(VENDOR_CHEAP).src == "V" and Cand(VENDOR_CHEAP).fee == 4500, true)
	check("route recipes: up to 10 gold by default", ns.db.routeMax == 10 and Cand(VENDOR_DEAR) ~= nil, true)
	root.SetOption(ns, "routeMax", 1)
	check("route recipes: the most to pay leaves out a dearer one", Cand(VENDOR_DEAR) == nil and Cand(VENDOR_CHEAP) ~= nil, true)
	root.SetOption(ns, "routeMax", 10)
	root.SetOption(ns, "routeVendor", false)
	check("route recipes: Buy Vendor Recipes off leaves vendors' out", Cand(VENDOR_CHEAP), nil)
	root.SetOption(ns, "routeVendor", true)
	check("route recipes: a drop is left out by default", Cand(DROP), nil)
	Prices[DROP_ITEM] = 5000
	root.SetOption(ns, "routeAuction", true)
	check("route recipes: Buy Recipes At Auction takes it at its auction price", Cand(DROP) ~= nil and Cand(DROP).src == "A" and Cand(DROP).fee == 5000 and Cand(DROP).item == DROP_ITEM, true)
	ns.Trainers.bound[DROP_ITEM] = true
	check("route recipes: never one that binds when picked up", Cand(DROP), nil)
	ns.Trainers.bound[DROP_ITEM] = nil
	Prices[DROP_ITEM] = 200000
	check("route recipes: but not over the most to pay", Cand(DROP), nil)
	root.SetOption(ns, "routeAuction", false)
	Prices[DROP_ITEM] = nil
	-- From the window: its controls show the settings, and a change plans again.
	OpenLine, Skill[197], SkillMax = 197, 120, 150
	ns.ForgetProfession()
	ns.OpenRoute()
	f.replan:Click()
	check("route window: the recipe controls show the settings", f.vendorCheck:GetChecked() and not f.auctionCheck:GetChecked() and tostring(f.maxText:GetText()) == "Up to 10g a recipe", true)
	local function VendorLearns()
		local n = 0
		for _, p in ipairs(ns.SavedRoute(197).parts) do
			for _, st in ipairs(p.steps) do
				n = n + ((st.kind == "learn" and st.src == "V") and 1 or 0)
			end
		end
		return n
	end
	check("route window: a plan that buys a vendor recipe", VendorLearns() > 0, true)
	f.vendorCheck:SetChecked(false)
	f.vendorCheck:Click()
	RunTimers()
	check("route window: unticking Vendor recipes plans again without them", ns.db.routeVendor == false and VendorLearns() == 0, true)
	root.SetOption(ns, "routeVendor", true)
	RunTimers()

	-- Check Prices from the route (0.63.0, owner: "if i need 100 iron, its not 100x lowest price its
	-- sum of lowest 100"): searches the shopping list, then plans again along the listings.
	ns.OpenRoute()
	f.replan:Click()
	local shop = ns.RouteShopping(ns.SavedRoute(197))
	local hasThread, hasBolt = false, false
	for _, id in ipairs(shop) do
		hasThread = hasThread or id == THREAD
		hasBolt = hasBolt or id == BOLT
	end
	check("route check: the shopping list, without vendor goods", #shop > 0 and not hasThread, true)
	check("route check: away from the auction house it says to open it", ns.RouteCheck(), "closed")
	AuctionHouseFrame = { IsShown = function()
		return true
	end }
	AHSent, AHResults, AHThrottled, db.depth = {}, {}, false, nil
	check("route check: at the auction house it searches", type(ns.RouteCheck()) == "number" and #AHSent == 1, true)
	check("route check: ...and the button counts", tostring(f.check:GetText()):find("Checking 1 of", 1, true) ~= nil, true)
	local n = 0
	while #AHSent > n and n < 40 do
		n = n + 1
		local id = AHSent[n]
		AHResults[id] = { { 100, 5 }, { 300, 100000 } } -- five cheap, then dearer
		FireEvent("COMMODITY_SEARCH_RESULTS_UPDATED", id)
	end
	check("route check: done, the button reads Check Prices again", ns.Checking() == nil and f.check:GetText() == "Check Prices", true)
	-- Each material's first row is priced from the cheapest listing up; later parts go on from there.
	local firstSeen, along, rows = {}, true, 0
	for _, p in ipairs(ns.SavedRoute(197).parts) do
		for _, b in ipairs(p.buy) do
			if b.checked and not firstSeen[b.id] then
				firstSeen[b.id] = true
				rows = rows + 1
				along = along and b.cost == 5 * 100 + math.max(0, b.units - 5) * 300 - math.max(0, 5 - b.units) * 0
			end
		end
	end
	check("route check: planned again, each material along its listings", rows > 0 and along, true)
	check("route: BuyRange takes the listings after those already bought", ns.BuyRange(shop[1], 3, 4).total, 2 * 100 + 2 * 300)
	AuctionHouseFrame = nil
	FireEvent("AUCTION_HOUSE_CLOSED")

	-- Skill-Up's own record of what recipes make (Market.lua, 0.63.0): full scans only.
	ns.db.market = nil
	local browse = {}
	C_AuctionHouse.GetBrowseResults = function()
		return browse
	end
	C_AuctionHouse.HasFullBrowseResults = function()
		return true
	end
	C_AuctionHouse.SendBrowseQuery = function() end
	ns.browseHooked = nil
	ns.WatchBrowse()
	check("market: watches what each browse asked", ns.browseHooked, true)
	browse = { { itemKey = { itemID = VEST_ITEM }, minPrice = 2000, totalQuantity = 3 }, { itemKey = { itemID = 999999 }, minPrice = 5, totalQuantity = 50 } }
	C_AuctionHouse.SendBrowseQuery({ searchString = "vest" })
	check("market: a search is not recorded", ns.RecordMarket(Now), false)
	C_AuctionHouse.SendBrowseQuery({ searchString = "" })
	check("market: a full scan is", ns.RecordMarket(Now), true)
	local mk = ns.MarketOf(VEST_ITEM)
	check("market: what a recipe makes, its units and price", mk and mk.listed == 3 and mk.usual == 2000 and mk.days == 1, true)
	local today = ns.db.market[PlayerFaction].days[math.floor(Now / 86400)]
	check("market: an item no recipe makes is left out", today[999999], nil)
	check("market: a made item not listed that day counts none", ns.MarketOf(BOOTS_ITEM).listed, 0)
	check("market: gear halves its gain every 20 sold at the least", ns.HalfLife(VEST_ITEM, false), ns.HALF_GEAR)
	browse[1].totalQuantity = 60
	C_AuctionHouse.SendBrowseQuery({ searchString = "" })
	ns.RecordMarket(Now + 86400)
	check("market: more listed, slower to fade (twice the usual count)", ns.HalfLife(VEST_ITEM, false), 2 * ns.MarketOf(VEST_ITEM).listed)
	check("market: before any scan, a stack every 100", ns.HalfLife(424242, true), 100)
	check("market: the same scan's results, called back again, are not counted twice", ns.RecordMarket(Now + 86400), false)
	C_AuctionHouse.SendBrowseQuery({})
	ns.RecordMarket(Now + 9 * 86400)
	check("market: a week kept", ns.MarketOf(VEST_ITEM).days, 1)
	ns.db.market = nil
	check("fade: one sold brings the auction price", ns.DecayTotal(100, 1000, 1, 10), 1000)
	local ten = ns.DecayTotal(100, 1000, 10, 10) / 10
	check("fade: ten bring less each, three quarters of the gain", ten < 1000 and ten > 100 + 0.7 * 900, true)
	check("fade: at or under the vendor, the vendor's", ns.DecayTotal(500, 400, 4, 10), 2000)
	check("fade: goes on from earlier sales", math.abs(ns.DecayTotal(100, 1000, 5, 10) + ns.DecayTotal(100, 1000, 5, 10, 5) - ns.DecayTotal(100, 1000, 10, 10)) < 1e-6, true)

	-- Mining: where no smelt gives a point, it says to mine.
	ChildOf[186], ProfName[186] = 2946, "Mining"
	OpenLine, Skill[186], SkillMax = 186, 240, 300
	ns.ForgetProfession()
	plan = ns.PlanRoute()
	local mine = plan and plan.parts[1].steps[1]
	check("route: Mining past its smelts says to mine", mine and mine.kind == "gap" and mine.mining == true and mine.to == 300, true)
	ns.OpenRoute()
	check("route window: as a Mine row", Find("Mine from 240 to 300") ~= nil, true)

	root.SetEnabled(ns, false)
	check("route window: closes when Skill-Up Odds is turned off", f:IsShown(), false)
	root.SetEnabled(ns, true)

	OpenLine, Skill[197], SkillMax = 197, 50, 75
	Recipes[BOLTR], Schematics[BOLTR], Prices[LINEN] = nil, nil, nil
	ns.db.routes, ns.db.routeLine = nil, nil
	ns.ForgetProfession()
end

-- ---------------------------------------------------------------- the route, reviewed (0.68.2)

do
	-- Rounds: a recipe not yet priced for its crafts looks better than it is. Three that sell well, each
	-- fading when a route leans on it: the route kept is the cheapest seen, not the last one tried.
	local function flat(r, x)
		return x < r.g and 1 or 0
	end
	local A = { name = "A", r = { g = 100 }, net = -100, faded = -50 }
	local B = { name = "B", r = { g = 100 }, net = -90, faded = -10 }
	local C = { name = "C", r = { g = 100 }, net = -80, faded = 20 }
	local cands = { A, B, C, { gap = true } }
	local prices = 0
	local pick = ns.SettleRoute(cands, 0, 50, 0, flat, function(c, n)
		prices = prices + 1
		c.net = n >= 50 and c.faded or c.net
	end)
	check("route rounds: the best route seen is kept, not the last tried", cands[pick[0]].name .. cands[pick[49]].name, "AA")
	check("route rounds: ...with its recipes priced for its crafts", A.craftsFor == 50 and A.net == -50, true)
	check("route rounds: each recipe is priced once a count", prices, 3)

	OpenLine, Skill[197], SkillMax, SkillMod = 197, 50, 75, 0
	ns.ForgetProfession()
	Prices[BOLT], Prices[THREAD] = 1000, 50
	ns.db.routes, ns.db.depth = nil, nil
	local f = ns.RouteFrame()
	local function Learned(id)
		for _, p in ipairs(ns.SavedRoute(197).parts) do
			for _, st in ipairs(p.steps) do
				if st.kind == "craft" and st.id == id then
					return true
				end
			end
		end
		return false
	end

	-- A result the client has not loaded counts for nothing: the plan says so, and is made again once
	-- it is here.
	local vest = Items[VEST_ITEM]
	Items[VEST_ITEM] = nil
	Items[2572], Items[2570] = nil, nil
	ns.OpenRoute()
	check("route loading: the plan knows a result was not loaded", ns.SavedRoute(197).loading, true)
	check("route loading: ...and the window says so", tostring(f.sub:GetText()):find("still loading", 1, true) ~= nil, true)
	check("route loading: valued at nothing, the vest is no bargain", Learned(VEST), false)
	Items[VEST_ITEM] = { name = "Brown Linen Vest", sell = 9000, class = 4, stack = 1 }
	local made, realMake = 0, ns.MakeRoute
	ns.MakeRoute = function(...)
		made = made + 1
		return realMake(...)
	end
	FireEvent("GET_ITEM_INFO_RECEIVED", VEST_ITEM, true)
	FireEvent("GET_ITEM_INFO_RECEIVED", 2572, false) -- the server has no answer for these
	FireEvent("GET_ITEM_INFO_RECEIVED", 2570, false)
	RunTimers()
	check("route loading: planned again once, after the last answer", made, 1)
	check("route loading: at the vest's real worth", Learned(VEST), true)
	check("route loading: an item with no answer is not waited for again", ns.SavedRoute(197).loading, nil)
	check("route loading: and the window says when it planned", tostring(f.sub:GetText()):find("Planned at 50", 1, true) ~= nil, true)
	FireEvent("GET_ITEM_INFO_RECEIVED", 2572, false)
	RunTimers()
	check("route loading: ...so the two do not chase each other", made, 1)
	-- Never over your ticks.
	local plan = ns.SavedRoute(197)
	plan.loading, plan.ticks = true, { ["1:1"] = true }
	ns.OpenRoute()
	check("route loading: a plan you ticked is not made again", ns.SavedRoute(197) == plan and made == 1, true)
	check("route loading: ...its window says to Re-plan", tostring(f.sub:GetText()):find("Re-plan", 1, true) ~= nil, true)
	plan.ticks = {}
	ns.OpenRoute()
	check("route loading: one you did not is, on opening", ns.SavedRoute(197) ~= plan and made == 2, true)
	ns.MakeRoute = realMake
	Items[VEST_ITEM] = vest

	-- What a vendor sells is never charged at dearer listings.
	local function Ladder(id, p, q)
		ns.db.depth = { [PlayerFaction] = { [id] = { at = Now, p = p, q = q, full = true } } }
	end
	Ladder(BOLT, { 100, 900 }, { 40, 10000 })
	local r = ns.BuyRange(BOLT, 30, 30, nil, 500)
	check("route vendor: the listings under the vendor's price, then the vendor", r.total == 10 * 100 + 20 * 500 and r.vendor == 20, true)
	check("route vendor: without a vendor, up the listings", ns.BuyRange(BOLT, 30, 30).total, 10 * 100 + 20 * 900)
	check("route vendor: listings run out, the vendor has the rest", ns.BuyRange(BOLT, 0, 20000, nil, 5000).short, nil)
	ns.db.vendor[BOLT] = 500
	Ladder(BOLT, { 100, 900 }, { 200, 10000 }) -- enough cheap ones for the first steps, not for all
	local auction, vend, over, rows = 0, 0, false, 0
	for _, p in ipairs(ns.PlanRoute(nil, 200).parts) do
		for _, b in ipairs(p.buy) do
			if b.id == BOLT then
				rows = rows + 1
				local v = b.source == "vendor" and b.units or b.vend or 0
				vend, auction = vend + v, auction + b.units - v
				over = over or math.abs(b.cost - v * 500 - (b.units - v) * 100) > 0.5
			end
		end
	end
	check("route vendor: every bolt at the cheap listings or the vendor's price", rows > 0 and vend > 0 and not over, true)
	check("route vendor: every cheap listing used, none twice", auction, 200)
	ns.db.vendor[BOLT], ns.db.depth = nil, nil

	-- The end slider: its ends move with the skill, and the client clamps the value. Not the player's move.
	ns.SetRouteEnd(197, 200)
	ns.OpenRoute()
	f.replan:Click()
	local at = 60
	f.endSlider.SetMinMaxValues = function(self, lo)
		if at < lo then
			at = lo
			self:GetScript("OnValueChanged")(self, lo)
		end
	end
	Skill[197] = 65
	ns.ForgetProfession()
	ns.RefreshRoute()
	RunTimers()
	check("route end: the slider's own clamp is not a choice", at == 70 and ns.RouteEnd(197, 65) == 200 and ns.SavedRoute(197).top == 200, true)
	f.endSlider.SetMinMaxValues = nil
	Skill[197] = 50
	ns.ForgetProfession()
	f.replan:Click()

	-- The list refills in place: the client drops a click whose button is hidden under it.
	local hides, fills = 0, 0
	f.rows[1].Hide = function(self)
		hides = hides + 1
		self.shown = false
	end
	ns.RefreshRoute()
	check("route window: a refresh hides no row in use", hides == 0 and f.rows[1]:IsShown(), true)
	f.rows[1].Hide = nil
	local realText = f.banner.SetText
	f.banner.SetText = function(self, t)
		fills = fills + 1
		return realText(self, t)
	end
	for _ = 1, 5 do
		FireEvent("BAG_UPDATE_DELAYED")
	end
	check("route window: a burst of bag updates waits", fills, 0)
	RunTimers()
	check("route window: ...then refreshes once", fills, 1)
	f.banner.SetText = nil

	-- The shopping list: what you hold goes to the first part that needs it, and bought stays bought.
	local have = 0
	C_Item.GetItemCount = function(id)
		return id == BOLT and have or 0
	end
	local function BuyRow(n)
		for _, row in ipairs(f.rows) do
			if row:IsShown() and row.line and row.line.kind == "buy" and row.line.id == BOLT then
				n = n - 1
				if n == 0 then
					return row
				end
			end
		end
	end
	table.insert(ns.SavedRoute(197).parts[2].buy, { id = BOLT, units = 60, cost = 60000, source = "ah", checked = false, own = 0 })
	ns.RefreshRoute()
	local one, two = BuyRow(1), BuyRow(2)
	check("route shopping: two parts buy bolts", one ~= nil and two ~= nil and one.line.part ~= two.line.part, true)
	have = math.max(one.line.units, two.line.units)
	ns.RefreshRoute()
	check("route shopping: enough for one part ticks the first only", BuyRow(1).auto == true and not BuyRow(2).check:GetChecked(), true)
	have = one.line.units + two.line.units
	ns.RefreshRoute()
	check("route shopping: enough for both ticks both", BuyRow(1).auto == true and BuyRow(2).auto == true, true)
	have = 0
	ns.RefreshRoute()
	check("route shopping: used up, the row stays ticked", BuyRow(1).check:GetChecked() == true and BuyRow(1).auto == false, true)
	BuyRow(1).check:SetChecked(false)
	BuyRow(1).check:Click()
	check("route shopping: ...and can be unticked", BuyRow(1).check:GetChecked(), false)
	C_Item.GetItemCount = nil

	-- Shift-click links the item; one not loaded says so.
	local linked, asked
	HandleModifiedItemClick = function(link)
		linked = link
	end
	IsShiftKeyDown = function()
		return true
	end
	BuyRow(1):Click()
	check("route click: Shift-click links the item", linked, "item:" .. BOLT)
	check("route click: ...with no copy box", f.copy:IsShown(), false)
	local bolt = Items[BOLT]
	Items[BOLT], linked = nil, nil
	C_Item.RequestLoadItemDataByID = function(id)
		asked = id
	end
	BuyRow(1):Click()
	check("route click: one not loaded is asked for", linked == nil and asked == BOLT, true)
	check("route click: ...and says to click again", tostring(root.UI.ToastOf(f).text.text):find("click again", 1, true) ~= nil, true)
	C_Item.RequestLoadItemDataByID = nil
	Items[BOLT] = bolt
	ns.waiting[BOLT] = nil
	IsShiftKeyDown, HandleModifiedItemClick = nil, nil

	-- A Learn row's message shows on the route's own window: the panel may never have been built.
	for _, row in ipairs(f.rows) do
		if row:IsShown() and row.line.kind == "learn" and row.line.src == "T" then
			root.UI.ToastOf(f).text:SetText("")
			row:Click()
			break
		end
	end
	check("route click: a Learn row answers on the route's window", tostring(root.UI.ToastOf(f).text.text):find("you have not learned it", 1, true) ~= nil
		or tostring(root.UI.ToastOf(f).text.text):find("Map pin on", 1, true) ~= nil, true)

	ns.CloseRoute()
	ns.db.routes, ns.db.routeLine = nil, nil
	SkillMax = 75
	ns.ForgetProfession()
end

-- ---------------------------------------------------------------- recipes that drop (0.62.0)

do
	local SSB, WORLD = 1252236, 3758 -- Sterling Silver Breastplate; Pattern: Green Woolen Bag's recipe
	local d = ns.DropInfo(SSB)
	check("drops: Sterling Silver Breastplate's plans drop from Grimtotem Bandit", d ~= nil and d.n == 1 and d[1][1] == "Grimtotem Bandit", true)
	check("drops: and bind when picked up", d ~= nil and d.bop == true and ns.RecipeBound(251339), true)
	local realZone, realPin = root.Map.ZoneAt, root.Map.Pin
	root.Map.ZoneAt = function(c, x, y)
		return c == 1 and "Thousand Needles" or "Elwynn Forest"
	end
	ns.ForgetPlaces()
	local lines = ns.DropLines(SSB)
	check("drops: who and where", lines[1], "Drops from Grimtotem Bandit (Thousand Needles).")
	check("drops: bound, said", tostring(lines[2]):find("Binds when picked up", 1, true) ~= nil, true)
	check("drops: a world drop is summed up", ns.DropLines(WORLD)[1], "A world drop: any of 526 kinds of creature, levels 10 to 37.")
	local mid
	for id, x in pairs(ns.Trainers.drops) do
		if not x.world and x.n >= 4 and #x >= 3 and type(x[1][2]) == "number" then
			mid = id
			break
		end
	end
	local midLines = mid and ns.DropLines(mid) or {}
	check("drops: four to twelve kinds: counted, with their places", tostring(midLines[1]):find("^Drops from %d+ kinds of creature in ") ~= nil, true)
	check("drops: ...and the commonest named", tostring(midLines[2]):find("Among them", 1, true) ~= nil, true)
	local o = { id = SSB, unknown = true, src = "R", learn = 125, name = "Sterling Silver Breastplate" }
	check("drops: the panel's tag names the place", tostring(ns.UnknownTag(o)):find("drop, Thousand Needles", 1, true) ~= nil, true)
	check("drops: the tooltip says it drops", tostring(ns.LearnLine(o)):find("a recipe that drops", 1, true) ~= nil, true)
	local _, tip = ns.TipLines({ id = SSB, unknown = true, src = "R", learn = 125, name = "Sterling Silver Breastplate", r = { y = 155, g = 185 }, skill = 130 })
	local said = false
	for _, l in ipairs(type(tip) == "table" and tip or {}) do
		said = said or tostring(l):find("Grimtotem Bandit", 1, true) ~= nil
	end
	check("drops: on the panel's tooltip", said, true)
	local pinned
	root.Map.Pin = function(c, x, y, maps, title)
		pinned = title
		return true
	end
	ns.ShowRecipe(o)
	check("drops: a click's message names the dropper and the zone", tostring(root.UI.ToastOf(panel).text.text):find("Map pin on Grimtotem Bandit, Thousand Needles: drops", 1, true) ~= nil, true)
	check("drops: a click pins the dropper", (ns.PinDropper(SSB)), "Grimtotem Bandit")
	check("drops: ...on the map", pinned, "Grimtotem Bandit")
	check("drops: never a world drop's", ns.PinDropper(WORLD), nil)
	root.Map.ZoneAt, root.Map.Pin = realZone, realPin
	ns.ForgetPlaces()
	check("drops: forgetting the places leaks no global", rawget(_G, "dropPlaces"), nil)
end

-- ---------------------------------------------------------------- failures stay inside

local realSchematic = C_TradeSkillUI.GetRecipeSchematic
C_TradeSkillUI.GetRecipeSchematic = function()
	error("kaput")
end
check("schematic error: no cost, no raise", ns.CraftCost(VEST), nil)
C_TradeSkillUI.GetRecipeSchematic = realSchematic
local realInfo = C_TradeSkillUI.GetProfessionInfoByRecipeID
C_TradeSkillUI.GetProfessionInfoByRecipeID = function()
	error("kaput")
end
check("skill read falls back to the child line", select(4, ns.ReadSkill(VEST)), "line")
C_TradeSkillUI.GetProfessionInfoByRecipeID = realInfo
local badNode = {
	GetData = function()
		error("bad node")
	end,
}
local ok
out = capture(function()
	ok = pcall(box.InitRow, box, vestRow, badNode)
end)
check("a broken row never reaches the client", ok, true)
check("it prints a line instead", has(out, "bad node"), true)

realPrint(("%d checks, %d failed"):format(count, failures))
if failures > 0 then
	error("skillup tests failed")
end
