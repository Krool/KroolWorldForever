-- Kill Value behavior checks. Runs after stubs.lua and the whole bundle.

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
local function near(label, got, want, eps)
	count = count + 1
	if type(got) ~= "number" or math.abs(got - want) > (eps or 1e-9) then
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

local ns = __ns.features.killvalue
local FKV = KroolWorldForever.KillValue
local SV = "KroolWorldForever_killvalue_"

local function G(id, spawn)
	return "Creature-0-4170-0-0-" .. id .. "-" .. (spawn or "0000A1B2")
end

local Printed = {}
local function capture(fn)
	Printed = {}
	print = function(...)
		local t = {}
		for i = 1, select("#", ...) do
			t[#t + 1] = tostring((select(i, ...)))
		end
		Printed[#Printed + 1] = table.concat(t, " ")
	end
	local ok, err = pcall(fn)
	print = realPrint
	if not ok then
		error(err)
	end
	return Printed
end

local function fresh()
	FKV.AttachDB({})
	FKV.ClearCaches()
	Clock = 1000
	InInstance = false
	ItemCache = {}
	LoadRequests = {}
	Auctionator = nil
	Units = {}
	Loot = { slots = {}, fishing = false }
	TooltipUnitToken = "mouseover"
	SkillLines = {}
end

local function link(id)
	return "|cffffffff|Hitem:" .. id .. "::::::::80:::::|h[Thing]|h|r"
end

-- ---------------------------------------------------------------- shipped data sentinels

do
	local D = ns.Data
	check("Data.lua loaded", type(D), "table")
	check("baseline covers thousands of creatures", D.creatures > 3000, true)
	check("baseline has item meta", D.items > 3000, true)
	check("Forest Spider (30) has baseline loot", D.mob[30] ~= nil, true)
	check("baseline has vendor prices", next(D.sell) ~= nil, true)
	check("baseline labels its source", D.source:find("Era baseline", 1, true) ~= nil, true)

	local N = ns.Nodes
	check("Nodes.lua loaded", type(N), "table")
	check("node data has herbs", N.herbs > 20, true)
	check("node data has veins", N.veins > 15, true)
	check("node data has fishing pools", N.pools > 5, true)
	check("node data names its build", N.build:match("^%d+%.%d+%.%d+%.%d+$") ~= nil, true)
	check("Copper Vein: a vein, skill 1, about 3 mines", N.node["Copper Vein"]:match("^M:1:3|") ~= nil, true)
	check("Mithril Deposit needs 175 (Forever lock)", N.node["Mithril Deposit"]:match("^M:175:") ~= nil, true)
	check("Black Lotus needs Herbalism 300", N.node["Black Lotus"]:match("^H:300:1|") ~= nil, true)
	check("Peacebloom: two per pick", N.node["Peacebloom"]:match("^H:1:1|2447:2,") ~= nil, true)
	check("template 1731 is a Copper Vein", N.id[1731], "Copper Vein")
-- Incendicite Ore is a quest item on Forever (Item, 71139): its vein yields nothing to price.
check("a vein whose only ore Forever made a quest item has no line", N.node["Incendicite Mineral Vein"], nil)
check("nor its templates", N.id[1610], nil)
-- Loot objects anyone opens (0.59.0): Un'Goro's power crystals and dirt piles. World tooltips carry no
-- GUID, so a name must mean one yield: names that cover many levels are left out.
check("node data has loot objects", N.objects > 10, true)
check("Blue Power Crystal: a loot object, two per pick", N.node["Blue Power Crystal"], "O:0:1|11184:2")
check("...both its spawn sets", tostring(N.id[164658]) .. "," .. tostring(N.id[164778]), "Blue Power Crystal,Blue Power Crystal")
check("Un'Goro Dirt Pile: soil", N.node["Un'Goro Dirt Pile"], "O:0:1|11018:2.5")
check("Solid Chest (one name, many levels) has no line", N.node["Solid Chest"], nil)
check("a footlocker needs Lockpicking: not a loot object", N.node["Battered Footlocker"], nil)
check("a quest object that rarely gives anything sellable has no line", N.node["Death Cap"], nil)
	check("quest-only gatherables left out", N.node["Doom Weed"], nil)
	check("node items have vendor prices", N.sell[2770] ~= nil, true)

	-- skinning guesses by kind (type:family) and level, for creatures the baseline lacks
	local P = D.skinPrior
	check("skinning guesses shipped", type(P), "table")
	check("dragonkin have a guess", type(P and P["2:0"]), "table")
	local d40 = P and P["2:0"] and P["2:0"][40] or ""
	check("level 40 dragonkin: Thick Leather (Cinderscale Whelps skin into it)", d40:find("4304:", 1, true) ~= nil, true)
	check("level 40 dragonkin: Heavy Leather", d40:find("4234:", 1, true) ~= nil, true)
	check("wolves have a guess", type(P and P["1:1"]), "table")
	check("spiders do not (1.12 spiders almost never skin)", P and P["1:3"], nil)
	check("crabs do not", P and P["1:8"], nil)
	check("carrion birds do not", P and P["1:7"], nil)
	check("beasts with no family do not (80% skin)", P and P["1:0"], nil)
	check("humanoids do not", P and P["7:0"], nil)
	check("no guess below a kind's lowest creature (no level 1 dragonkin)", P and P["2:0"] and P["2:0"][1], nil)
	check("guessed items have vendor prices", D.sell[4304] ~= nil, true)
end

-- ---------------------------------------------------------------- lifecycle

do
	FireEvent("ADDON_LOADED", "SomeOtherAddon")
	check("other addon's ADDON_LOADED ignored", KroolWorldForeverDB, nil)
	-- Auctionator is an OptionalDep, so it has loaded by our OnLoad: the scan hook registers then.
	AuctionatorScans = {}
	Auctionator = { API = { v1 = { RegisterForDBUpdate = function(_, fn)
		AuctionatorScans[#AuctionatorScans + 1] = fn
	end } } }
	FireEvent("ADDON_LOADED", "KroolWorldForever")
	Auctionator = nil
	check("Auctionator scan hook registered", ns.auctionHooked, true)
	check("registered with Auctionator once", #AuctionatorScans, 1)
	check("SavedVariables table created", type(KroolWorldForeverDB), "table")
	local slice = KroolWorldForeverDB.features.killvalue
	check("feature slice created", type(slice), "table")
	check("feature slice is ns.db", ns.db, slice)
	check("defaults filled", slice.detail, 3)
	check("feature enabled by default", slice.enabled, true)
	check("learned store created", type(slice.learned), "table")
	check("public API exposed", KroolWorldForever.KillValue, FKV)
	check("settings panel registered", RegisteredSettings[SV .. "enabled"] ~= nil, true)
	check("detail slider registered", RegisteredSettings[SV .. "detail"] ~= nil, true)
	check("cut slider registered", RegisteredSettings[SV .. "cut"] ~= nil, true)
	local toggles = 0
	for _, key in ipairs({ "learn", "vendor", "ah", "gather", "skin", "friendly", "nodes", "hello" }) do
		if RegisteredSettings[SV .. key] then
			toggles = toggles + 1
		end
	end
	check("eight toggle options registered", toggles, 8)
	check("node values on by default", slice.nodes, true)
	check("skinning counts by default", slice.gather, true)
	check("no standalone master switch option", RegisteredSettings[SV .. "enabled"].label, "Enabled")
	check("not enabled before login", ns.enabled, false)
	check("tooltip hook not installed before login", TooltipCallbacks[Enum.TooltipDataType.Unit], nil)
	FireEvent("PLAYER_LOGIN")
	check("enabled after login", ns.enabled, true)
	check("unit tooltip hook installed", type(TooltipCallbacks[Enum.TooltipDataType.Unit]), "function")
	check("object tooltip hook installed", type(TooltipCallbacks[Enum.TooltipDataType.Object]), "function")
	for _, e in ipairs({ "LOOT_READY", "LOOT_OPENED", "PARTY_KILL", "GET_ITEM_INFO_RECEIVED", "SKILL_LINES_CHANGED" }) do
		local found = false
		for _, f in ipairs(CreatedFrames) do
			found = found or f.events[e] == true
		end
		check("registered for " .. e, found, true)
	end
	check("slash registered", type(SlashCmdList.KROOLWORLDFOREVER_KILLVALUE), "function")
	check("/fkv alias", SLASH_KROOLWORLDFOREVER_KILLVALUE1, "/fkv")
	check("compartment click defined", type(KroolWorldForever_OnCompartmentClick), "function")
	KroolWorldForever_OnCompartmentClick()
	check("compartment click opens the hub", __ns.HubFrame():IsShown(), true)
	KroolWorldForever_OnCompartmentClick()
	check("and closes it again", __ns.HubFrame():IsShown(), false)
	SlashCmdList.KROOLWORLDFOREVER("settings")
	check("/kw settings opens the bundle settings category", OpenedCategory, "Krool World Forever")
end

-- ---------------------------------------------------------------- GUID parsing

do
	check("creature guid -> npc id", (FKV.ParseGUID("Creature-0-4170-0-0-1234-00005678")), 1234)
	check("obfuscated server/spawn fields still parse", (FKV.ParseGUID("Creature-0-zzQ9-Xx-77-2345-ab!cd")), 2345)
	check("empty obfuscated fields keep positions", (FKV.ParseGUID("Creature-0--0-0-77-")), 77)
	check("vehicle guid parses", (FKV.ParseGUID("Vehicle-0-1-2-3-555-4")), 555)
	local id, kind = FKV.ParseGUID("Pet-0-1-2-3-555-4")
	check("pet guid ignored", id, nil)
	check("pet kind reported", kind, "Pet")
	check("player guid ignored", (FKV.ParseGUID("Player-1234-0ABCDEF0")), nil)
	check("game object ignored", (FKV.ParseGUID("GameObject-0-1-2-3-555-4")), nil)
	check("too few fields", (FKV.ParseGUID("Creature-0-1")), nil)
	check("non-numeric npc field", (FKV.ParseGUID("Creature-0-1-2-3-abc-4")), nil)
	check("zero npc id", (FKV.ParseGUID("Creature-0-1-2-3-0-4")), nil)
	check("nil guid", (FKV.ParseGUID(nil)), nil)
	check("number is not a guid", (FKV.ParseGUID(12345)), nil)
	check("secret guid ignored", (FKV.ParseGUID(Secret())), nil)
	check("secret string guid ignored even though it looks valid", (FKV.ParseGUID(SecretGuid)), nil)
end

-- ---------------------------------------------------------------- blending math

do
	local est, src = FKV.Blend(0, 0, 0.5)
	near("no kills: pure baseline", est, 0.5)
	check("no kills: source baseline", src, "baseline")
	est, src = FKV.Blend(10, 10, 0.5)
	near("10 kills of 1.0 against baseline 0.5: (10+5)/20", est, 0.75)
	check("source blended", src, "blended")
	est = FKV.Blend(10, 10, 0)
	near("item the baseline lacks, seen 10/10: 10/20", est, 0.5)
	est = FKV.Blend(0, 90, 1)
	near("90 kills never dropping it pulls 1.0 down to 0.1", est, 0.1)
	est, src = FKV.Blend(5, 2, nil)
	check("no baseline, 2 kills: not enough", est, nil)
	check("no source either", src, nil)
	est, src = FKV.Blend(6, 3, nil)
	near("no baseline, 3 kills: observed only", est, 2)
	check("source learned", src, "learned")
end

-- ---------------------------------------------------------------- prices

local function price(id)
	FKV.ClearPriceCache()
	return FKV.Price(id)
end

do
	fresh()
	ItemCache[1] = { sell = 100, quality = 1 }
	local p, s = price(1)
	check("vendor price from client info", p, 100)
	check("vendor source", s, "vendor")

	Auctionator = { API = { v1 = { GetAuctionPriceByItemID = function(caller, id)
		return id == 1 and 1000 or nil
	end } } }
	p, s = price(1)
	near("AH price minus the 5% cut", p, 950)
	check("AH source", s, "ah")

	local seenCaller
	Auctionator.API.v1.GetAuctionPriceByItemID = function(caller)
		seenCaller = caller
		return 1000
	end
	price(1)
	check("Auctionator called with the addon name", seenCaller, "KroolWorldForever")

	Auctionator.API.v1.GetAuctionPriceByItemID = function()
		return 90
	end
	p, s = price(1)
	check("AH below vendor: vendor wins", p, 100)
	check("vendor source when it wins", s, "vendor")

	Auctionator.API.v1.GetAuctionPriceByItemID = function()
		error("boom")
	end
	p, s = price(1)
	check("erroring Auctionator falls back to vendor", p, 100)

	Auctionator = { API = {} }
	p = price(1)
	check("Auctionator without v1 falls back", p, 100)
	Auctionator = nil

	-- guards
	Auctionator = { API = { v1 = { GetAuctionPriceByItemID = function()
		return 100000
	end } } }
	ItemCache[2] = { sell = 50, quality = 3, bind = 1 }
	p, s = price(2)
	check("bind-on-pickup never uses the AH", p, 50)
	check("bind-on-pickup source vendor", s, "vendor")
	ItemCache[3] = { sell = 7, quality = 0 }
	p, s = price(3)
	check("grey item never uses the AH", p, 7)
	ItemCache[4] = { sell = 900, quality = 1, bind = 4 }
	p, s = price(4)
	check("quest item (bind 4) is worth 0", p, 0)
	check("quest source", s, "quest")
	ItemCache[5] = { sell = 900, quality = 1, class = 12, bind = 1 }
	p, s = price(5)
	check("bound quest-class item is worth 0", p, 0)
	-- The Map Fragments in Pirate's Footlocker are Quest class and unbound: they sell at auction.
	ItemCache[8] = { sell = 62, quality = 1, class = 12 }
	p, s = price(8)
	near("unbound quest-class item takes the AH price", p, 95000)
	check("...from the AH", s, "ah")
	ItemCache[6] = { sell = 50, quality = 1 }
	p = price(6)
	near("normal item takes the AH price", p, 95000)

	FKV.cfg.ah = false
	p = price(6)
	check("AH switched off: vendor only", p, 50)
	FKV.cfg.ah = true
	FKV.cfg.vendor = false
	ItemCache[7] = { sell = 50, quality = 1 }
	Auctionator = nil
	p = price(7)
	check("no vendor, no AH: unknown", p, nil)
	FKV.cfg.vendor = true
	FKV.cfg.cut = 10
	Auctionator = { API = { v1 = { GetAuctionPriceByItemID = function()
		return 1000
	end } } }
	p = price(6)
	near("cut setting is honoured", p, 900)
	FKV.cfg.cut = 5
end

-- uncached items: request the load once, fall back to the baseline tables
do
	fresh()
	ns.Data.sell[9100010] = 321
	ns.Data.meta[9100010] = 1 * 16 + 0
	ns.Data.meta[9100011] = 0 * 16 + 0 -- grey, unbound
	ns.Data.sell[9100011] = 4
	ns.Data.meta[9100012] = 3 * 16 + 1 -- blue, bind on pickup
	ns.Data.sell[9100012] = 80
	ns.Data.meta[9100013] = 1 * 16 + 4 -- quest
	ns.Data.sell[9100013] = 80
	Auctionator = { API = { v1 = { GetAuctionPriceByItemID = function()
		return 100000
	end } } }
	local p = FKV.Price(9100010)
	near("uncached white item: AH price minus cut", p, 95000)
	check("uncached item triggers one load request", #LoadRequests, 1)
	FKV.ClearPriceCache()
	FKV.Price(9100010)
	check("no second load request", #LoadRequests, 1)
	FKV.ClearPriceCache()
	check("uncached baseline grey: vendor only", (FKV.Price(9100011)), 4)
	FKV.ClearPriceCache()
	check("uncached baseline BoP: vendor only", (FKV.Price(9100012)), 80)
	FKV.ClearPriceCache()
	check("uncached baseline quest item: 0", (FKV.Price(9100013)), 0)
	Auctionator = nil
	FKV.ClearPriceCache()
	check("uncached item with baseline vendor price", (FKV.Price(9100010)), 321)
	-- client delivers the data: price now follows the client
	ItemCache[9100010] = { sell = 999, quality = 1 }
	FKV.ItemLoaded(9100010)
	check("price follows the client once item data arrives", (FKV.Price(9100010)), 999)
	check("unknown everywhere: no price", (FKV.Price(9199999)), nil)
end

-- containers: worth the better of themselves and what opening them gives (0.49.4)
do
	fresh()
	local D = ns.Data
	-- The baseline's own Pirate's Footlocker: coin, three Map Fragments, the key and the schedule.
	local foot = D.contents and D.contents[9276]
	check("the baseline knows what Pirate's Footlocker holds", type(foot), "string")
	if type(foot) == "string" then
		check("...its Map Fragments", foot:find("9251:0.25", 1, true) ~= nil and foot:find("9253:0.25", 1, true) ~= nil, true)
		check("...and its coin", foot:match("^(%d+:%d+)|"), "47:302")
	end
	local locked = 0
	for id in pairs(D.contents or {}) do
		if id == 4632 or id == 6354 or id == 16882 then -- Ornate Bronze Lockbox, Small Locked Chest, Battered Junkbox
			locked = locked + 1
		end
	end
	check("lockboxes are left out", locked, 0)

	-- A made-up container: 100..300 coin (200), half a white item, a quarter of a grey one.
	D.contents[9100030] = "100:300|9100031:0.5,9100032:0.25"
	ItemCache[9100030] = { sell = 100, quality = 1 }
	ItemCache[9100031] = { sell = 50, quality = 1 }
	ItemCache[9100032] = { sell = 40, quality = 0 }
	Auctionator = { API = { v1 = { GetAuctionPriceByItemID = function(_, id)
		return id == 9100031 and 10000 or nil
	end } } }
	local p, s = FKV.Price(9100030)
	near("a container is worth its coin and contents", p, 200 + 0.5 * 9500 + 0.25 * 40)
	check("...shown as its contents", s, "contents")
	-- Worth more sold than opened: its own price wins.
	FKV.ClearPriceCache()
	Auctionator = { API = { v1 = { GetAuctionPriceByItemID = function(_, id)
		return id == 9100030 and 100000 or nil
	end } } }
	p, s = FKV.Price(9100030)
	near("a container that sells for more is priced as itself", p, 95000)
	check("...from the AH", s, "ah")
	-- One that holds itself does not loop.
	FKV.ClearPriceCache()
	Auctionator = nil
	D.contents[9100033] = "|9100033:1,9100031:1"
	ItemCache[9100033] = { sell = 0, quality = 1 }
	p, s = FKV.Price(9100033)
	check("a container that holds itself does not loop", p, 50)
	check("...and counts what else is inside", s, "contents")
	-- Opening a bound one still counts: what it holds may trade.
	D.contents[9100034] = "|9100031:2"
	ItemCache[9100034] = { sell = 0, quality = 1, bind = 1 }
	check("a bound container is worth what is inside", (FKV.Price(9100034)), 100)
	-- A quest container is worth nothing, like any quest item.
	D.contents[9100035] = "|9100031:2"
	ItemCache[9100035] = { sell = 0, quality = 1, bind = 4 }
	check("a quest container stays at 0", (FKV.Price(9100035)), 0)
	-- In a kill: a mob that drops the container half the time.
	ns.Data.mob[9000040] = "0:0|9100030:0.5|||30:0:900"
	FKV.ClearCaches()
	local acc = FKV.Compute(9000040)
	near("a kill counts the container by what is inside", acc.loot + acc.rare, 0.5 * (200 + 0.5 * 50 + 0.25 * 40))
	for _, k in ipairs({ 9100030, 9100031, 9100032, 9100033, 9100034, 9100035 }) do
		D.contents[k], ItemCache[k] = nil, nil
	end
	ns.Data.mob[9000040] = nil
end

-- ---------------------------------------------------------------- compute: baseline

local function setItems()
	ItemCache[9100001] = { sell = 50, quality = 1 }
	ItemCache[9100002] = { sell = 1000, quality = 2 }
	ItemCache[9100003] = { sell = 200, quality = 2 }
	ItemCache[9100004] = { sell = 1000000, quality = 4 }
end

do
	fresh()
	setItems()
	-- coin 100..200 (avg 150), 1.0 x item1 @50, 0.5 x item2 @1000, a ref pool: 2 x item3 per kill
	ns.Data.mob[9000001] = "100:200|9100001:1,9100002:0.5|8000001:1||12:1:900"
	ns.Data.ref[8000001] = "9100003:0.25"
	local acc = FKV.Compute(9000001)
	check("baseline-only source", acc.source, "baseline")
	near("coin average of min/max", acc.gold, 150)
	near("total = coin + 50 + 500 + 50", acc.total, 150 + 50 + 500 + 50)
	check("top sorted by value", acc.top[1].id, 9100002)
	check("tag text", FKV.SourceTag(acc), "baseline")
	check("level/rank/health parsed", acc.lvl .. ":" .. acc.rank .. ":" .. acc.hp, "12:1:900")
	check("GetKillValue public API", FKV.GetKillValue(9000001), acc.total)
	check("unknown creature", FKV.Compute(9999999), nil)

	-- rare split: 0.0005 x 1,000,000 = 500 copper outside the total
	ns.Data.mob[9000002] = "10:10|9100001:1,9100004:0.0005|||5:0:100"
	local a2 = FKV.Compute(9000002)
	near("rare drop excluded from total", a2.total, 10 + 50)
	near("rare drop reported separately", a2.rare, 500)
	check("rare drop in raretop", a2.raretop[1].id, 9100004)
	FKV.cfg.rare = 0.0001
	local a3 = FKV.Compute(9000002)
	near("lower threshold moves it into the total", a3.total, 10 + 50 + 500)
	check("settings change refreshes the cached breakdown", a3 ~= a2, true)
	FKV.cfg.rare = 0.001

	-- skinning
	ns.Data.mob[9000003] = "0:0|9100001:1||H:9100002:0.5|1:0:10"
	local a4 = FKV.Compute(9000003)
	check("gather type parsed", a4.gather, "H")
	near("skinning value kept out of the total", a4.skin, 500)
	near("total ignores skinning", a4.total, 50)
	check("no gathering skill: not counted", a4.skinCounted, nil)

	-- unpriced drops
	ns.Data.mob[9000004] = "0:0|9100001:1,9188888:1|||1:0:10"
	local a5 = FKV.Compute(9000004)
	check("unpriced drop counted as unknown", a5.unknown, 1)
	near("unpriced drop adds nothing", a5.total, 50)
end

-- ---------------------------------------------------------------- old auction prices

do
	fresh()
	setItems()
	local prices, ages = { [9100002] = 2000 }, {}
	Auctionator = { API = { v1 = {
		GetAuctionPriceByItemID = function(_, id)
			return prices[id]
		end,
		GetAuctionAgeByItemID = function(_, id)
			return ages[id]
		end,
	} } }
	-- coin 150, item1 x1 @50 (vendor), item2 x0.5 at auction 2000 less 5% = 950
	ns.Data.mob[9000010] = "100:200|9100001:1,9100002:0.5|||12:0:900"
	local acc = FKV.Compute(9000010)
	near("auction drop in the total", acc.total, 150 + 50 + 950)
	check("unknown age: not old", acc.stale, nil)
	check("the drop's age is unknown", acc.top[1].age, nil)
	ages[9100002] = 3
	FKV.ClearPriceCache()
	check("3 days: not old yet", FKV.Compute(9000010).stale, nil)

	ages[9100002] = 5
	prices[9100002] = 4000
	check("the breakdown is cached until a scan", FKV.Compute(9000010).stale, nil)
	AuctionatorScans[1]()
	acc = FKV.Compute(9000010)
	near("a scan clears the cache: the new price at once", acc.total, 150 + 50 + 1900)
	check("an old price marks the kill value", acc.stale, 5)
	near("how much of it is old", acc.staleValue, 1900)
	check("the drop carries its age", acc.top[1].age, 5)
	check("a vendor-priced drop has no age", acc.top[2].age, nil)

	local left, right = Hover(G(9000010))
	check("tooltip: old prices on the total", has(right, "old prices"), true)
	check("tooltip: the drop line dates it", has(left, "(AH, |cffff9955seen 5 days ago"), true)
	local out = capture(function()
		ns.Slash("id 9000010")
	end)
	check("/fkv id dates the drop", has(out, "seen 5 days ago"), true)
	check("/fkv id says how much is old", has(out, "is priced from auctions last seen over 3 days ago (up to 5)"), true)
	out = capture(function()
		ns.Slash("status")
	end)
	check("/fkv status: refreshed after scans", has(out, "refreshed after its scans"), true)

	-- old prices under a tenth of the total are not called out
	ns.Data.mob[9000011] = "100000:100000|9100001:1,9100002:0.5|||12:0:900"
	acc = FKV.Compute(9000011)
	check("a small old share is not marked", acc.stale, nil)
	left, right = Hover(G(9000011))
	check("tooltip: no old prices then", has(right, "old prices"), false)
	check("the drop line still dates it", has(left, "seen 5 days ago"), true)

	-- old skinning prices count when the skinning is in the total
	ages[9100002], prices[9100002] = nil, 2000
	prices[9100003], ages[9100003] = 10000, 6
	ns.Data.mob[9000012] = "0:0|9100001:1||9100003:0.5|5:0:100"
	FKV.ClearPriceCache()
	check("skinning you cannot do: not marked", FKV.Compute(9000012).stale, nil)
	SkillLines[393] = { rank = 100 }
	FKV.RefreshSkills()
	acc = FKV.Compute(9000012)
	check("skinning in the total: old price marks it", acc.stale, 6)
	SkillLines = {}
	FKV.RefreshSkills()
end

-- ---------------------------------------------------------------- gathering: skill and need

do
	fresh()
	setItems()
	check("need: level 10 and below", FKV.GatherNeed(10), 1)
	check("need: level 15", FKV.GatherNeed(15), 50)
	check("need: level 19", FKV.GatherNeed(19), 90)
	check("need: level 20", FKV.GatherNeed(20), 100)
	check("need: level 25", FKV.GatherNeed(25), 125)
	check("need: level 60", FKV.GatherNeed(60), 300)

	-- level 25 beast: item1 x1 @50 as loot, skinning 0.5 x item2 @1000 = 500
	ns.Data.mob[9000005] = "0:0|9100001:1||9100002:0.5|25:0:900"
	local a = FKV.Compute(9000005)
	check("no skinning: out of the total", a.skinCounted, nil)
	near("no skinning: total is loot only", a.total, 50)
	check("no skinning: no need shown", a.need, nil)

	SkillLines[393] = { rank = 120 }
	FKV.RefreshSkills()
	a = FKV.Compute(9000005)
	check("skill read", FKV.GatherSkill("S"), 120)
	check("too low: needs 125", a.need, 125)
	check("too low: cannot gather", a.canGather, false)
	near("too low: total is loot only", a.total, 50)

	SkillLines[393] = { rank = 120, modifier = 5 }
	FKV.RefreshSkills()
	a = FKV.Compute(9000005)
	check("skill bonus counts (120 + 5)", a.canGather, true)
	check("skinner: counted", a.skinCounted, true)
	near("skinner: total includes skinning", a.total, 550)
	check("public API includes it", FKV.GetKillValue(9000005), a.total)

	FKV.cfg.gather = false
	a = FKV.Compute(9000005)
	near("option off: total is loot only", a.total, 50)
	check("option off: can still tell", a.canGather, true)
	FKV.cfg.gather = true

	-- the Forever child skill line counts too; a skinner does not herb
	SkillLines = { [2947] = { rank = 200 } }
	FKV.RefreshSkills()
	check("Forever child line read", FKV.GatherSkill("S"), 200)
	check("no herbalism", FKV.GatherSkill("H"), 0)
	ns.Data.mob[9000006] = "0:0|9100001:1||H:9100002:0.5|5:0:100"
	check("a skinner does not count herbalism", FKV.Compute(9000006).skinCounted, nil)
	SkillLines[182] = { rank = 1 }
	FKV.RefreshSkills()
	check("an herbalist does", FKV.Compute(9000006).skinCounted, true)

	-- cached; a skill-up event or a minute later reads again
	SkillLines = { [393] = { rank = 50 } }
	check("cached until refreshed", FKV.GatherSkill("S"), 200)
	FireEvent("SKILL_LINES_CHANGED")
	check("SKILL_LINES_CHANGED rereads", FKV.GatherSkill("S"), 50)
	SkillLines[393] = { rank = 60 }
	Clock = Clock + 61
	check("re-read after a minute", FKV.GatherSkill("S"), 60)

	-- secret or missing skill data
	SkillLines = { [393] = { rank = Secret() } }
	FKV.RefreshSkills()
	check("secret rank reads as not learned", FKV.GatherSkill("S"), 0)
	local saved = C_SkillInfo
	C_SkillInfo = nil
	FKV.RefreshSkills()
	check("no skill API: unknown", FKV.GatherSkill("S"), nil)
	check("unknown skill: not counted", FKV.Compute(9000005).skinCounted, nil)
	C_SkillInfo = saved
end

-- ---------------------------------------------------------------- compute: learned + blended

do
	fresh()
	setItems()
	ns.Data.mob[9000010] = "100:200|9100001:1,9100002:0.5|||5:0:100"
	-- 10 corpses: 300 coin each, item1 x1 each, new item3 on 5 of them
	for i = 1, 10 do
		local items = { [9100001] = 1 }
		if i <= 5 then
			items[9100003] = 1
		end
		check("corpse " .. i .. " recorded", FKV.RecordCorpse(9000010, G(9000010, "S" .. i), 300, items), true)
	end
	local acc = FKV.Compute(9000010)
	check("blended source", acc.source, "blended")
	check("blended tag", FKV.SourceTag(acc), "blended")
	check("kills carried", acc.kills, 10)
	near("coin blend (3000 + 10*150) / 20", acc.gold, 225)
	local by = {}
	for _, c in ipairs(acc.top) do
		by[c.id] = c
	end
	near("item1 blend (10 + 10*1) / 20", by[9100001].qty, 1.0)
	near("item2 never dropped: (0 + 10*0.5) / 20", by[9100002].qty, 0.25)
	near("item3 is not in the baseline, 10 corpses: observed rate 5 / 10", by[9100003].qty, 0.5)
	near("total", acc.total, 225 + 1.0 * 50 + 0.25 * 1000 + 0.5 * 200)

	-- An item the baseline lacks: under MIN_OBSERVED corpses it is blended toward 0, from
	-- MIN_OBSERVED on the observed rate stands alone (a Forever-added drop that always drops).
	ns.Data.mob[9000011] = "100:200|9100001:1|||5:0:100"
	for i = 1, 2 do
		FKV.RecordCorpse(9000011, G(9000011, "N" .. i), 0, { [9100003] = 1 })
	end
	local few = {}
	for _, c in ipairs(FKV.Compute(9000011).top) do
		few[c.id] = c
	end
	near("2 corpses, item not in the baseline: (2 + 0) / 12", few[9100003].qty, 2 / 12)
	for i = 3, 15 do
		FKV.RecordCorpse(9000011, G(9000011, "N" .. i), 0, { [9100003] = 1 })
	end
	local many = {}
	for _, c in ipairs(FKV.Compute(9000011).top) do
		many[c.id] = c
	end
	near("15 corpses, always dropped, not in the baseline: 1.0, not 15 / 25", many[9100003].qty, 1.0)
	near("a baseline item is still blended: (0 + 10 * 1) / 25", many[9100001].qty, 0.4)

	-- A rare baseline drop never seen in many kills is not cut: it fades through the blend.
	ns.Data.mob[9000012] = "0:0|9100001:1,9100002:0.05,9100003:0.9|||5:0:100"
	for i = 1, 40 do
		FKV.RecordCorpse(9000012, G(9000012, "R" .. i), 0, { [9100001] = 1 })
	end
	local rare = {}
	for _, c in ipairs(FKV.Compute(9000012).top) do
		rare[c.id] = c.qty
	end
	near("40 kills without a 5% drop: still blended, (0 + 10 * 0.05) / 50", rare[9100002], 0.01)
	near("40 kills without a stacked drop: still blended, (0 + 10 * 0.9) / 50", rare[9100003], 0.18)

	-- coin by level: a factor per 10 levels from the player's own creatures with 10+ kills
	do
		ns.Data.mob[9000040] = "100:100||||5:0:100"
		ns.Data.mob[9000041] = "100:100||||5:0:100"
		ns.Data.mob[9000042] = "100:100||||5:0:100"
		ns.Data.mob[9000043] = "100:100||||5:0:100"
		FKV.ClearCaches()
		FKV.AttachDB({
			learned = {
				[9000040] = { n = 10, coin = 2000, items = {} }, -- level 5, 200 per kill; baseline 100
				[9000041] = { n = 10, coin = 2000, items = {} },
				[9000042] = { n = 9, coin = 9000, items = {} }, -- too few kills
				[9000043] = { n = 10, coin = 0, items = {} }, -- no coin seen: not counted
			},
		})
		near("band 0: 2 creatures at x2, shrunk by 2 / (2 + 4)", FKV.CoinFactor(5), 2 ^ (2 / 6))
		check("a band with no creatures: factor 1", FKV.CoinFactor(25), 1)
		check("no level: factor 1", FKV.CoinFactor(nil), 1)
		ns.Data.mob[9000044] = "100:100||||7:0:100"
		FKV.RecordCorpse(9000044, G(9000044, "C1"), 0, {})
		near("a creature with 1 kill: baseline coin x factor, blended (0 + 10 * 100 * f) / 11", FKV.Compute(9000044).gold, 100 * 2 ^ (2 / 6) * 10 / 11)
		ns.Data.mob[9000045] = "100:100||||27:0:100"
		FKV.RecordCorpse(9000045, G(9000045, "C2"), 0, {})
		near("another band is untouched", FKV.Compute(9000045).gold, 100 * 10 / 11)
	end
	fresh()
	setItems()

	-- creature without any baseline
	check("unseen creature", FKV.Compute(9000020), nil)
	for i = 1, 2 do
		FKV.RecordCorpse(9000020, G(9000020, "L" .. i), 40, { [9100001] = 2 })
	end
	local l2 = FKV.Compute(9000020)
	check("2 kills, no baseline: learning", l2.learning, true)
	check("learning has no total", l2.total, nil)
	check("learning tag", FKV.SourceTag(l2), "learning (2 kills)")
	FKV.RecordCorpse(9000020, G(9000020, "L3"), 40, { [9100001] = 2 })
	local l3 = FKV.Compute(9000020)
	check("3 kills: learned source", l3.source, "learned")
	check("learned tag", FKV.SourceTag(l3), "learned, 3 kills")
	near("observed-only coin", l3.gold, 40)
	near("observed-only total: 40 + 2 x 50", l3.total, 140)
	check("learned creature GetKillValue", FKV.GetKillValue(9000020), l3.total)
end

-- ---------------------------------------------------------------- loot factors (pools and items)

do
	fresh()
	setItems()
	local function qtyOf(acc, id)
		for _, list in ipairs({ acc.top, acc.raretop }) do
			for _, c in ipairs(list) do
				if c.id == id then
					return c.qty
				end
			end
		end
		return nil
	end
	-- 9000120 (killed 20 times) and 9000121 (never) share pool 8000050 and drop item3 themselves
	ns.Data.mob[9000120] = "0:0|9100003:0.5|8000050:1||12:0:900"
	ns.Data.mob[9000121] = "0:0|9100003:0.5|8000050:1||12:0:900"
	ns.Data.ref[8000050] = "9100002:0.1"
	FKV.ClearCaches()
	check("no learned data: pools at 1", FKV.PoolFactor(8000050), 1)
	check("no learned data: items at 1", FKV.ItemFactor(9100003), 1)
	-- the pool expects 0.1 x 20 = 2 of item2 (12 seen); the own drop 0.5 x 20 = 10 of item3 (0 seen)
	FKV.AttachDB({ learned = { [9000120] = { n = 20, coin = 0, items = { [9100002] = 12 } } } })
	near("pool factor: (12 + 5) / (2 + 5)", FKV.PoolFactor(8000050), 17 / 7)
	near("item factor: (0 + 5) / (10 + 5)", FKV.ItemFactor(9100003), 1 / 3)
	check("a pool nobody killed stays at 1", FKV.PoolFactor(8000051), 1)
	local b = FKV.Compute(9000121)
	near("never killed: its pool drop scaled", qtyOf(b, 9100002), 0.1 * 17 / 7)
	near("never killed: its own drop scaled", qtyOf(b, 9100003), 0.5 / 3)
	check("still the baseline", b.source, "baseline")
	local a = FKV.Compute(9000120)
	near("killed: its loot blends toward the scaled baseline", qtyOf(a, 9100002), (12 + 10 * 0.1 * 17 / 7) / 30)

	-- fewer than 10 kills count for nothing
	FKV.AttachDB({ learned = { [9000120] = { n = 9, coin = 0, items = { [9100002] = 12 } } } })
	check("9 kills: no pool factor", FKV.PoolFactor(8000050), 1)
	check("9 kills: no item factor", FKV.ItemFactor(9100003), 1)

	-- an item from two sources is credited to each by what it gives
	ns.Data.mob[9000122] = "0:0|9100002:0.1|8000050:1||12:0:900" -- item2: 0.1 its own + 0.1 from the pool
	FKV.ClearCaches()
	FKV.AttachDB({ learned = { [9000122] = { n = 20, coin = 0, items = { [9100002] = 8 } } } })
	near("half the sightings to the pool: (4 + 5) / (2 + 5)", FKV.PoolFactor(8000050), 9 / 7)
	near("half to its own drop", FKV.ItemFactor(9100002), 9 / 7)

	-- a creature the baseline lacks gives no factors; nor does a malformed record
	FKV.AttachDB({ learned = { [9000199] = { n = 50, coin = 0, items = { [9100002] = 50 } }, [9000122] = { n = "x" } } })
	check("no baseline, bad record: nothing", next(FKV.poolFactors) == nil and next(FKV.itemFactors) == nil, true)
end

-- ---------------------------------------------------------------- corpse dedupe and caps

do
	fresh()
	local g = G(9000030, "DEDUP")
	check("first loot of a corpse counts", FKV.RecordCorpse(9000030, g, 10, { [1] = 1 }), true)
	check("same guid again does not", FKV.RecordCorpse(9000030, g, 10, { [1] = 1 }), false)
	local rec = FKV.GetLearned(9000030)
	check("corpse counted once", rec.n, 1)
	check("coin counted once", rec.coin, 10)
	check("items counted once", rec.items[1], 1)
	check("non-string guid rejected", FKV.RecordCorpse(9000030, 42, 1, {}), false)

	for i = 1, 300 do
		FKV.RecordCorpse(9000031, G(9000031, "R" .. i), 1, {})
	end
	check("recent guid list is bounded", #ns.db.recent <= 200, true)
	check("recent guids persisted", ns.db.recent[#ns.db.recent], G(9000031, "R300"))
	check("a very recent guid is still deduped", FKV.RecordCorpse(9000031, G(9000031, "R300"), 1, {}), false)

	-- item cap per creature
	local many = {}
	for i = 1, 130 do
		many[i] = i
	end
	many[1] = 50 -- the heavy item must survive trimming
	FKV.RecordCorpse(9000032, G(9000032, "M1"), 0, many)
	local n = 0
	for _ in pairs(FKV.GetLearned(9000032).items) do
		n = n + 1
	end
	check("learned items per creature capped", n <= 100, true)
	check("heaviest item survives the cap", FKV.GetLearned(9000032).items[1], 50)

	-- creature cap: keep the best-known one
	fresh()
	for i = 1, 3 do
		FKV.RecordCorpse(5000000, G(5000000, "K" .. i), 0, {})
	end
	for i = 1, 2600 do
		FKV.RecordCorpse(6000000 + i, G(6000000 + i, "X"), 0, {})
	end
	local npcs = 0
	for _ in pairs(ns.db.learned) do
		npcs = npcs + 1
	end
	check("learned creatures capped", npcs <= 2500, true)
	check("most-observed creature survives the cap", FKV.GetLearned(5000000) ~= nil, true)
end

-- ---------------------------------------------------------------- compute cache

do
	fresh()
	setItems()
	ns.Data.mob[9000040] = "10:10|9100001:1|||1:0:1"
	local a = FKV.Compute(9000040)
	check("breakdown cached", FKV.Compute(9000040), a)
	Clock = Clock + 599
	check("still cached inside ten minutes", FKV.Compute(9000040), a)
	Clock = Clock + 2
	check("expired after ten minutes", FKV.Compute(9000040) ~= a, true)
	local b = FKV.Compute(9000040)
	FKV.RecordCorpse(9000040, G(9000040, "N1"), 20, {})
	local c = FKV.Compute(9000040)
	check("learning a corpse flushes that creature", c ~= b, true)
	check("other creatures keep their cache", (function()
		ns.Data.mob[9000041] = "10:10||||1:0:1"
		local x = FKV.Compute(9000041)
		FKV.RecordCorpse(9000040, G(9000040, "N2"), 20, {})
		return FKV.Compute(9000041) == x
	end)(), true)
	for i = 1, 80 do
		ns.Data.mob[9100000 + i] = "5:5||||1:0:1"
		FKV.Compute(9100000 + i)
	end
	check("cache is bounded", FKV.CacheStats() <= 64, true)
end

-- ---------------------------------------------------------------- loot capture

do
	fresh()
	ItemCache[9100001] = { sell = 50, quality = 1 }
	local function slot(kind, link, ...)
		Loot.slots[#Loot.slots + 1] = { type = kind, link = link, sources = { ... } }
	end
	local I, M, C = Enum.LootSlotType.Item, Enum.LootSlotType.Money, Enum.LootSlotType.Currency
	local link1 = "|cffffffff|Hitem:9100001::::::::80:::::|h[Thing]|h|r"
	local g1 = G(9000050, "A")

	slot(M, nil, g1, 120)
	slot(I, link1, g1, 3)
	slot(I, link1, g1, 2)
	slot(C, nil, g1, 5)
	check("capture records one corpse", FKV.CaptureLoot(), 1)
	local rec = FKV.GetLearned(9000050)
	check("corpse counted", rec.n, 1)
	check("coin read from the money slot", rec.coin, 120)
	check("item quantities summed across slots", rec.items[9100001], 5)
	check("reopening the same corpse is ignored", FKV.CaptureLoot(), 0)
	check("still one corpse", FKV.GetLearned(9000050).n, 1)

	-- LOOT_READY then LOOT_OPENED for a new corpse count it once
	fresh()
	Loot.slots = {}
	local g2 = G(9000051, "B")
	slot(I, link1, g2, 1)
	FireEvent("LOOT_READY")
	FireEvent("LOOT_OPENED")
	check("both loot events -> one count", FKV.GetLearned(9000051).n, 1)

	-- area loot: two corpses, quantities attributed per source
	fresh()
	Loot.slots = {}
	local g3, g4 = G(9000052, "C"), G(9000053, "D")
	slot(M, nil, g3, 10, g4, 30)
	slot(I, link1, g3, 1, g4, 1)
	check("area loot records both corpses", FKV.CaptureLoot(), 2)
	check("coin attributed to its own source", FKV.GetLearned(9000053).coin, 30)
	check("other source coin", FKV.GetLearned(9000052).coin, 10)

	-- pickpocket: loot window on a live target
	fresh()
	Loot.slots = {}
	local g5 = G(9000054, "E")
	slot(M, nil, g5, 5)
	Units.target = { guid = g5, dead = false }
	check("pickpocket (live target) not recorded", FKV.CaptureLoot(), 0)
	check("nothing stored", FKV.GetLearned(9000054), nil)
	Units.target = { guid = g5, dead = true }
	check("dead target is a corpse", FKV.CaptureLoot(), 1)

	-- not a creature corpse
	fresh()
	Loot.slots = {}
	slot(I, link1, "GameObject-0-1-2-3-9000055-4", 1)
	slot(I, link1, "Item-4170-0-0000ABCD", 1)
	slot(M, nil, "Player-4170-0001", 7)
	check("objects, items and players ignored", FKV.CaptureLoot(), 0)

	-- fishing
	fresh()
	Loot.slots = {}
	slot(I, link1, G(9000056, "F"), 1)
	Loot.fishing = true
	check("fishing loot ignored", FKV.CaptureLoot(), 0)
	Loot.fishing = false

	-- secrets abort the whole capture
	fresh()
	Loot.slots = {}
	slot(I, link1, G(9000057, "G"), 1)
	slot(M, nil, Secret(), 10)
	check("a secret source guid aborts the capture", FKV.CaptureLoot(), 0)
	check("nothing stored from an aborted capture", FKV.GetLearned(9000057), nil)
	fresh()
	Loot.slots = {}
	slot(M, nil, G(9000058, "H"), Secret())
	check("a secret quantity aborts the capture", FKV.CaptureLoot(), 0)
	fresh()
	Loot.slots = {}
	slot(I, Secret(), G(9000059, "I"), 1)
	check("a secret item link aborts the capture", FKV.CaptureLoot(), 0)

	-- switch off
	fresh()
	Loot.slots = {}
	slot(I, link1, G(9000060, "J"), 1)
	FKV.cfg.learn = false
	check("learning switched off", FKV.CaptureLoot(), 0)
	FKV.cfg.learn = true

	-- empty window, error inside a loot event
	fresh()
	check("empty loot window", FKV.CaptureLoot(), 0)
	local saved = GetNumLootItems
	GetNumLootItems = function()
		error("api gone")
	end
	local ok = pcall(FireEvent, "LOOT_OPENED")
	GetNumLootItems = saved
	check("loot event swallows errors", ok, true)
end

-- ---------------------------------------------------------------- kills with nothing to loot

do
	fresh()
	setItems()
	ns.Data.mob[9000170] = "|9100001:0.84|||36:0:100" -- no coin: an empty corpse opens no loot window
	local Timers = {}
	local savedTimer = C_Timer
	C_Timer = {
		After = function(sec, fn)
			Timers[#Timers + 1] = { sec = sec, fn = fn }
		end,
	}
	local function run()
		local list = Timers
		Timers = {}
		for _, t in ipairs(list) do
			t.fn()
		end
	end
	local HasLoot = {} -- guid -> what CanLootUnit says
	CanLootUnit = function(guid)
		return HasLoot[guid], HasLoot[guid]
	end
	local grouped = false
	IsInGroup = function()
		return grouped
	end
	UnitIsTapDenied = function(token)
		local u = Units[token]
		return u and u.denied or false
	end
	local me, pet = "Player-4170-00000001", "Creature-0-4170-0-0-416-0000PET1"
	local function kill(guid, token, opts)
		opts = opts or {}
		Units.player = { guid = me }
		Units[token or "target"] = { guid = guid, dead = true, denied = opts.denied, controlled = opts.controlled }
		return FKV.OnPartyKill(opts.attacker or me, guid)
	end

	local g1 = G(9000170, "E1")
	check("empty: your kill is looked at", kill(g1), true)
	check("empty: two seconds later", Timers[1] and Timers[1].sec, 2)
	HasLoot[g1] = false
	run()
	local rec = FKV.GetLearned(9000170)
	check("empty: a corpse with nothing to loot counts as a kill", rec and rec.n, 1)
	check("empty: and as empty", rec and rec.empty, 1)
	check("empty: the same corpse only once", FKV.RecordEmpty(9000170, g1), false)
	local acc = FKV.Compute(9000170)
	near("empty: the drop fades, (0 + 10 x 0.84) / 11", acc.top[1] and acc.top[1].qty, 8.4 / 11, 1e-6)
	check("empty: the tooltip says blended", FKV.SourceTag(acc), "blended")

	local g2 = G(9000170, "E2")
	kill(g2)
	HasLoot[g2] = true
	run()
	check("empty: a corpse with loot waits for its loot window", FKV.GetLearned(9000170).n, 1)

	local g3 = G(9000170, "E3")
	kill(g3)
	HasLoot[g3] = false -- looted inside the two seconds
	FKV.RecordCorpse(9000170, g3, 0, { [9100001] = 1 })
	run()
	check("empty: a corpse you looted at once is counted once", FKV.GetLearned(9000170).n, 2)
	check("empty: and not as empty", FKV.GetLearned(9000170).empty, 1)

	local g4 = G(9000170, "E4")
	kill(g4)
	HasLoot[g4] = false
	run()
	check("empty: counted", FKV.GetLearned(9000170).n, 3)
	check("empty: a loot window on it after all", FKV.RecordCorpse(9000170, g4, 0, { [9100001] = 1 }), true)
	check("empty: joins that kill", FKV.GetLearned(9000170).n, 3)
	check("empty: which is no longer empty", FKV.GetLearned(9000170).empty, 1)
	check("empty: its loot counts", FKV.GetLearned(9000170).items[9100001], 2)
	check("empty: and a second window is ignored", FKV.RecordCorpse(9000170, g4, 0, { [9100001] = 1 }), false)

	check("empty: someone else's tap is not looked at", kill(G(9000170, "T1"), "target", { denied = true }), false)
	check("empty: a party member's killing blow is not", kill(G(9000170, "T2"), "target", { attacker = "Player-4170-00000002" }), false)
	Units.pet = { guid = pet }
	check("empty: your pet's is", kill(G(9000170, "T3"), "target", { attacker = pet }), true)
	Units.pet = nil
	check("empty: a creature on a nameplate is found", kill(G(9000170, "T4"), "nameplate7"), true)
	Units = { player = { guid = me } }
	check("empty: a creature on no unit token is not looked at", FKV.OnPartyKill(me, G(9000170, "T5")), false)
	check("empty: a player's summon is not", kill(G(9000170, "T6"), "target", { controlled = true }), false)
	grouped = true
	check("empty: not in a group", kill(G(9000170, "T7")), false)
	grouped = false
	check("empty: a creature with no baseline and no loot is not (critters, totems)", kill(G(9000171, "C1")), false)
	FKV.RecordCorpse(9000172, G(9000172, "L1"), 0, { [9100001] = 1 })
	check("empty: one with learned loot is", kill(G(9000172, "L2")), true)
	check("empty: a secret target is not", FKV.OnPartyKill(me, Secret()), false)
	check("empty: a secret attacker is not", FKV.OnPartyKill(Secret(), G(9000170, "T8")), false)
	check("empty: a non-creature is not", FKV.OnPartyKill(me, "Player-4170-00000003"), false)
	FKV.cfg.learn = false
	check("empty: learning off", kill(G(9000170, "T9")), false)
	FKV.cfg.learn = true
	run()

	local n = FKV.GetLearned(9000170).n
	HasLoot[G(9000170, "N1")] = nil
	check("empty: CanLootUnit answering nothing counts nothing", FKV.CheckEmpty(9000170, G(9000170, "N1")), false)
	HasLoot[G(9000170, "N2")] = Secret()
	check("empty: a secret answer counts nothing", FKV.CheckEmpty(9000170, G(9000170, "N2")), false)
	HasLoot[G(9000170, "N3")] = false
	FKV.cfg.learn = false
	check("empty: learning switched off before the look", FKV.CheckEmpty(9000170, G(9000170, "N3")), false)
	FKV.cfg.learn = true
	check("empty: none of those counted", FKV.GetLearned(9000170).n, n)

	-- the event, and the status line
	local g5 = G(9000170, "V1")
	Units.target = { guid = g5, dead = true }
	FireEvent("PARTY_KILL", me, g5)
	check("empty: PARTY_KILL schedules the look", #Timers, 1)
	HasLoot[g5] = false
	run()
	check("empty: and it counts", FKV.GetLearned(9000170).n, n + 1)
	local out = capture(function()
		SlashCmdList.KROOLWORLDFOREVER_KILLVALUE("status")
	end)
	check("empty: the status line counts them", has(out, "with nothing to loot"), true)
	check("empty: EmptyKills sums them", FKV.EmptyKills(), FKV.GetLearned(9000170).empty)

	-- kept across a reload
	local db = ns.db
	FKV.AttachDB(db)
	check("empty: an empty corpse is still known after a reload", FKV.RecordEmpty(9000170, g5), false)

	C_Timer = savedTimer
	CanLootUnit, IsInGroup, UnitIsTapDenied = nil, nil, nil
	check("empty: without the APIs nothing is looked at", kill(G(9000170, "X1")), false)
end

-- ---------------------------------------------------------------- gathering windows

do
	fresh()
	local I, M = Enum.LootSlotType.Item, Enum.LootSlotType.Money
	local function slot(kind, l, ...)
		Loot.slots[#Loot.slots + 1] = { type = kind, link = l, sources = { ... } }
	end
	ns.Data.mob[9000100] = "0:0|9100001:0.5||9100005:1|5:0:100" -- beast: skins into item5
	ns.Data.mob[9000101] = "0:0|9100001:0.5|||2:0:50" -- beast the baseline has no skinning list for
	ns.Data.mob[9000102] = "5:10|9100005:0.2|||10:0:200" -- drops item5 as corpse loot
	ns.Data.mob[9000103] = "0:0|9100001:0.5||H:9100006:1|10:0:200" -- herbalism creature
	FKV.ClearCaches()
	SkillLines = { [393] = { rank = 50 } }
	FKV.RefreshSkills()

	local g = G(9000100, "SK1")
	slot(I, link(9100005), g, 2)
	check("skinning an unlooted corpse is not loot", FKV.CaptureLoot(), 0)
	check("nothing learned from it", FKV.GetLearned(9000100), nil)

	Loot.slots = {}
	local g2 = G(9000100, "SK2")
	slot(I, link(9100001), g2, 1)
	check("corpse looted first", FKV.CaptureLoot(), 1)
	Loot.slots = {}
	slot(I, link(9100005), g2, 1)
	check("then skinning it is deduped", FKV.CaptureLoot(), 0)
	check("leather never stored", FKV.GetLearned(9000100).items[9100005], nil)

	Loot.slots = {}
	slot(I, link(9100005), G(9000101, "SK3"), 1)
	check("yield known from other creatures' lists", FKV.CaptureLoot(), 0)
	Loot.slots = {}
	slot(I, link(9100005), G(9000109, "SK4"), 1)
	check("creature without a baseline row", FKV.CaptureLoot(), 0)
	check("still nothing learned", FKV.GetLearned(9000109), nil)

	-- still corpse loot
	Loot.slots = {}
	slot(I, link(9100005), G(9000102, "SK5"), 1)
	check("an item this creature drops is loot", FKV.CaptureLoot(), 1)
	Loot.slots = {}
	slot(M, nil, G(9000100, "SK6"), 5)
	slot(I, link(9100005), G(9000100, "SK6"), 1)
	check("a window with coins is loot", FKV.CaptureLoot(), 1)
	Loot.slots = {}
	slot(I, link(9100005), G(9000100, "SK7"), 1)
	slot(I, link(9100001), G(9000100, "SK7"), 1)
	check("mixed with a loot item is loot", FKV.CaptureLoot(), 1)

	-- conditional on the profession
	Loot.slots = {}
	slot(I, link(9100006), G(9000103, "HB1"), 1)
	check("herbs without Herbalism are loot", FKV.CaptureLoot(), 1)
	SkillLines = {}
	FKV.RefreshSkills()
	Loot.slots = {}
	slot(I, link(9100005), G(9000100, "NS1"), 1)
	check("no gathering skill: leather is loot", FKV.CaptureLoot(), 1)
	local saved = C_SkillInfo
	C_SkillInfo = nil
	FKV.RefreshSkills()
	Loot.slots = {}
	slot(I, link(9100005), G(9000100, "NS2"), 1)
	check("skill unknown: treated as skinning", FKV.CaptureLoot(), 0)
	C_SkillInfo = saved
end

-- ---------------------------------------------------------------- gathering: learned and guessed

do
	fresh()
	setItems()
	ItemCache[9100005] = { sell = 100, quality = 1, class = 7, sub = 6 } -- leather a baseline creature skins into
	ItemCache[9100008] = { sell = 300, quality = 1, class = 7, sub = 6 } -- Forever's leather: no baseline creature yields it
	ItemCache[9100009] = { sell = 40, quality = 1, class = 7, sub = 5 } -- cloth: trade goods, never gathered
	ItemCache[9100006] = { sell = 20, quality = 1, class = 7, sub = 9 } -- a herb
	ns.Data.mob[9000100] = "0:0|9100001:0.5||9100005:1|5:0:100" -- skins into item5
	ns.Data.mob[9000101] = "0:0|9100001:0.5|||2:0:50" -- the baseline says it does not skin
	ns.Data.mob[9000103] = "0:0|9100001:0.5||H:9100006:1|10:0:200" -- herbalism creature
	ns.Data.skinPrior["9:9"] = { [10] = "9100005:1", [20] = "9100008:0.5,9100005:0.5" }
	ns.Data.skinPrior["9:8"] = { [10] = "9100005:1" }
	FKV.ClearCaches()
	SkillLines = { [393] = { rank = 300 } }
	FKV.RefreshSkills()
	local db = ns.db
	local function window(guid, ...) -- id, qty, id, qty ...: one loot window from that corpse
		local args = { ... }
		Loot.slots = {}
		for i = 1, #args, 2 do
			Loot.slots[#Loot.slots + 1] = { type = Enum.LootSlotType.Item, link = link(args[i]), sources = { guid, args[i + 1] } }
		end
		return FKV.CaptureLoot()
	end
	local function hover(npcId, spawn, ctype, family, level)
		local g = G(npcId, spawn)
		Units.mouseover = { guid = g, dead = false, canAttack = true, ctype = ctype, family = family, level = level }
		return Hover(g)
	end

	-- your own gathering windows are learned, per creature
	check("a skinning window is not loot", window(G(9000100, "GS1"), 9100005, 2), 0)
	local rec = db.skins[9000100]
	check("it is learned as gathering", rec and rec.n, 1)
	check("with what it gave", rec and rec.items[9100005], 2)
	check("and how it was gathered", rec and rec.kind, "S")
	window(G(9000100, "GS1"), 9100005, 2)
	check("the same corpse counts once (LOOT_READY, then LOOT_OPENED)", db.skins[9000100].n, 1)
	check("looted first", window(G(9000100, "GS2"), 9100001, 1), 1)
	window(G(9000100, "GS2"), 9100005, 1)
	check("then skinned: learned too", db.skins[9000100].n, 2)
	check("and still not loot", FKV.GetLearned(9000100).items[9100005], nil)
	SkillLines[182] = { rank = 300 }
	FKV.RefreshSkills()
	window(G(9000103, "GH1"), 9100006, 1)
	check("herbing a creature is learned as herbalism", db.skins[9000103] and db.skins[9000103].kind, "H")

	-- Forever's own leather is leather, though no baseline creature skins into it
	check("Forever leather alone is a skinning window", window(G(9000109, "GS3"), 9100008, 1), 0)
	check("learned for a creature with no baseline", db.skins[9000109] and db.skins[9000109].items[9100008], 1)
	check("cloth alone is loot", window(G(9000109, "GS4"), 9100009, 1), 1)
	check("Forever leather with cloth is loot", window(G(9000109, "GS5"), 9100008, 1, 9100009, 1), 1)
	SkillLines = {}
	FKV.RefreshSkills()
	check("Forever leather without Skinning is loot", window(G(9000109, "GS6"), 9100008, 1), 1)
	SkillLines = { [393] = { rank = 300 } }
	FKV.RefreshSkills()

	-- a creature the baseline lacks, of a kind that skins: the guess for its kind at its level
	local left, right = hover(9000110, "K1", 9, 9, 10)
	check("never looted but it skins: a line", left[1], "Kill value")
	check("it says no loot is seen yet", right[1]:find("no loot seen yet", 1, true) ~= nil, true)
	check("and shows the skinning guess", has(left, "skinning (guess)"), true)
	local a = FKV.Compute(9000110)
	check("no total yet", a.total, nil)
	near("guess: 1 x item5 @100", a.skin, 100)
	check("marked as a guess", a.skinSrc, "guess")
	check("needs as much as its tooltip level says (level 10: 1)", a.need, 1)
	check("you can skin it", a.canGather, true)
	hover(9000111, "K2", 9, 8, 15)
	near("5 levels from the nearest guess: taken", FKV.Compute(9000111) and FKV.Compute(9000111).skin, 100)
	hover(9000112, "K3", 9, 8, 16)
	check("6 levels away: none", FKV.Compute(9000112), nil)
	left = hover(9000113, "K4", 9, 7, 10)
	check("a kind with no guess (spiders): no line", #left, 0)
	check("never hovered: nothing known", FKV.Compute(9000119), nil)
	left = hover(9000118, "K5", Secret(), 9, 10)
	check("a secret creature type: nothing guessed", #left, 0)
	hover(9000117, "K6", 9, 9, 40)
	check("no guess near level 40", FKV.Compute(9000117), nil)
	SkillLines = {}
	FKV.RefreshSkills()
	left = hover(9000110, "K7", 9, 9, 10)
	check("without Skinning, a creature known only by its skinning has no line", #left, 0)
	FKV.cfg.skin = true
	left = hover(9000110, "K8", 9, 9, 10)
	check("unless Show Skinning Value is on", has(left, "skinning (guess)"), true)
	FKV.cfg.skin = false
	SkillLines = { [393] = { rank = 300 } }
	FKV.RefreshSkills()

	-- the baseline says it does not skin: no guess, until you skin it
	hover(9000101, "B1", 9, 9, 10)
	check("a baseline creature with no skinning list gets no guess", FKV.Compute(9000101).skin, 0)
	window(G(9000101, "B1w"), 9100005, 2)
	a = FKV.Compute(9000101)
	near("skinned once: the guess, blended with it ((2 + 10 x 1) / 11 x 100)", a.skin, 12 / 11 * 100)
	check("tagged by the corpses you skinned", a.skinSrc, "skins")
	check("one corpse", a.skins, 1)
	check("the record keeps its kind", db.skins[9000101].k, "9:9")
	check("and its level", db.skins[9000101].lvl, 10)
	FKV.ClearCaches()
	near("after a reload the record still gives the guess", FKV.Compute(9000101).skin, 12 / 11 * 100)
	left = Hover(G(9000101, "B2"))
	check("the counted line says where it comes from", has(left, "skinning (1 corpse)"), true)

	-- no baseline and no guess: from your skins alone, once there are MIN_OBSERVED
	hover(9000114, "N1", 9, 7, 20)
	window(G(9000114, "N1w"), 9100008, 1)
	window(G(9000114, "N2"), 9100008, 1)
	check("two skins, no guess: nothing yet", FKV.Compute(9000114), nil)
	window(G(9000114, "N3"), 9100008, 1)
	a = FKV.Compute(9000114)
	near("three: what you skinned (1 x item8 @300)", a and a.skin, 300)
	check("learning loot, skinning known", a and a.learning, true)
	local out = capture(function()
		ns.Slash("id 9000114")
	end)
	check("/fkv id shows the skinning of a creature with no loot seen", has(out, "skinning (3 corpses): +"), true)

	-- with loot learned too, the skinning joins the total
	hover(9000115, "L1", 9, 9, 20)
	for i = 1, 3 do
		window(G(9000115, "L" .. i .. "x"), 9100001, 1)
	end
	a = FKV.Compute(9000115)
	check("learned loot", a.source, "learned")
	near("guess at level 20: 0.5 x 300 + 0.5 x 100", a.skin, 200)
	check("level 20 needs 100", a.need, 100)
	check("counted", a.skinCounted, true)
	near("total: loot 50 + skinning 200", a.total, 250)
	left = hover(9000115, "L9", 9, 9, 20)
	check("listed as a guess under the total", has(left, "skinning (guess)"), true)

	out = capture(function()
		ns.Slash("status")
	end)
	check("/fkv status counts gathered corpses", has(out, "gathered: 5 creatures, 8 corpses"), true)
	capture(function()
		ns.Slash("reset learned")
	end)
	check("/fkv reset learned erases gathering too", next(ns.db.skins), nil)

	-- capped like loot
	for i = 1, 2501 do
		FKV.RecordSkin(9500000 + i, G(9500000 + i, "CAP"), "S", { [9100005] = 1 })
	end
	local n = 0
	for _ in pairs(ns.db.skins) do
		n = n + 1
	end
	check("at most 2500 gathered creatures kept", n, 2500)
	SkillLines = {}
	FKV.RefreshSkills()
end

-- ---------------------------------------------------------------- one-time cleanup of learned yields

do
	fresh()
	FKV.ClearCaches()
	local db = {
		learned = {
			[9000100] = { n = 5, coin = 0, items = { [9100005] = 3, [9100001] = 2 } },
			[9000102] = { n = 2, coin = 10, items = { [9100005] = 1 } },
			[9000109] = { n = 3, coin = 0, items = { [9100005] = 1, [9100007] = 4 } },
		},
	}
	FKV.AttachDB(db)
	check("cleanup counts the creatures it cleaned", FKV.cleaned, 2)
	check("skinning yield removed", db.learned[9000100].items[9100005], nil)
	check("real loot kept", db.learned[9000100].items[9100001], 2)
	check("corpse count kept", db.learned[9000100].n, 5)
	check("an item the creature drops is kept", db.learned[9000102].items[9100005], 1)
	check("no baseline row: yield removed", db.learned[9000109].items[9100005], nil)
	check("no baseline row: other items kept", db.learned[9000109].items[9100007], 4)
	check("cleanup marked done", db.gatherClean, true)
	local out = capture(ns.OnEnable)
	check("login says what was removed", has(out, "learned loot of 2 creatures"), true)
	check("said once", #capture(ns.OnEnable), 0)
	db.learned[9000100].items[9100005] = 1
	FKV.AttachDB(db)
	check("runs once", db.learned[9000100].items[9100005], 1)
	check("nothing removed the second time", FKV.cleaned, 0)
end

-- ---------------------------------------------------------------- tooltip

do
	fresh()
	setItems()
	ns.Data.mob[9000070] = "100:200|9100001:1,9100002:0.5|||5:0:100"
	local g = G(9000070, "T")
	Units.mouseover = { guid = g, dead = false, canAttack = true }
	local left, right = Hover(g)
	check("hostile creature gets a kill value line", left[1], "Kill value")
	check("line shows the money", right[1]:find("g|r", 1, true) ~= nil or right[1]:find("c|r", 1, true) ~= nil, true)
	check("line is tagged baseline", right[1]:find("(baseline)", 1, true) ~= nil, true)
	check("coins line", has(left, "coins"), true)
	check("top contributors capped at detail (coins + 3 max)", #left <= 1 + 1 + 3, true)
	check("top contributor named", has(left, "Item9100002"), true)

	left = Hover(g)
	check("fresh tooltip data renders again", left[1], "Kill value")
	GameTooltip:Reset()
	local data = { guid = g }
	TooltipCallbacks[Enum.TooltipDataType.Unit](GameTooltip, data)
	local n = #GameTooltip.left
	TooltipCallbacks[Enum.TooltipDataType.Unit](GameTooltip, data)
	check("same tooltip data does not duplicate lines", #GameTooltip.left, n)

	-- Forever's new drops (Added.lua, 0.61.0): named under the value, not in it.
	local realAdded = ns.ADDED
	check("Added.lua: Forever's new drop on the Scarlet Executioner", type(realAdded) == "table" and tostring(realAdded[1841] or ""):find("284086", 1, true) ~= nil, true)
	local before = right[1]
	ns.ADDED = { [9000070] = "9100003" }
	GameTooltip:Reset()
	left, right = Hover(g)
	check("a creature with Forever's new drops names them, chance not known", has(left, "Forever adds") and has(left, "Item9100003") and has(left, "chance not known"), true)
	check("...and they leave the value alone", right[1], before)
	-- One you have looted from it has a learned chance (0.68.2).
	ns.ADDED = { [9000070] = "9100003,9100002" }
	local realLearned = ns.db.learned[9000070]
	ns.db.learned[9000070] = { n = 40, coin = 0, items = { [9100003] = 2 } }
	left = Hover(g)
	local added
	for _, l in ipairs(left) do
		added = added or (tostring(l):find("Forever adds", 1, true) and tostring(l))
	end
	check("a new drop you have looted is not 'chance not known'", added ~= nil and added:find("Item9100002", 1, true) ~= nil and added:find("Item9100003", 1, true) == nil, true)
	ns.db.learned[9000070].items[9100002] = 1
	left = Hover(g)
	check("...and with all of them looted there is no line", has(left, "Forever adds"), false)
	ns.db.learned[9000070] = realLearned
	ns.ADDED = realAdded
	GameTooltip:Reset()

	FKV.cfg.detail = 0
	left = Hover(g)
	check("detail 0: only the total", #left, 1)
	FKV.cfg.detail = 3

	-- rare line
	ns.Data.mob[9000071] = "0:0|9100001:1,9100004:0.0005|||5:0:100"
	left = Hover(G(9000071))
	check("rare drops line present", has(left, "rare drops"), true)

	-- skin line is opt-in
	ns.Data.mob[9000072] = "0:0|9100001:1||9100002:0.5|5:0:100"
	left = Hover(G(9000072))
	check("skinning hidden by default", has(left, "skinning"), false)
	FKV.cfg.skin = true
	left = Hover(G(9000072))
	check("skinning shown when enabled", has(left, "skinning"), true)
	FKV.cfg.skin = false

	-- a skinner gets it in the total, listed like a drop
	SkillLines[393] = { rank = 100 }
	FKV.RefreshSkills()
	left, right = Hover(G(9000072, "SKN"))
	check("skinner: skinning listed", has(left, "skinning"), true)
	check("skinner: listed without a plus", has(right, "+"), false)
	FKV.cfg.detail = 0
	left = Hover(G(9000072, "SKN2"))
	check("skinner, detail 0: only the total", #left, 1)
	FKV.cfg.detail = 3
	ns.Data.mob[9000074] = "0:0|9100001:1||9100002:0.5|25:0:900"
	left = Hover(G(9000074, "SKN3"))
	check("skill too low: says what it needs", has(left, "skinning, needs 125"), true)
	SkillLines = {}
	FKV.RefreshSkills()

	-- degrade silently
	left = Hover(G(9999998))
	check("creature with no data: no line", #left, 0)
	left = Hover("Pet-0-1-2-3-9000070-4")
	check("pet: no line", #left, 0)
	left = Hover("Player-1-2")
	check("player: no line", #left, 0)
	-- A player's summon (an enemy warlock's Infernal) has a creature guid but drops nothing.
	Units.mouseover.controlled = true
	check("a player's summon: no line", #Hover(g), 0)
	Units.mouseover.controlled = nil
	Units.mouseover.dead, Units.mouseover.canAttack = true, false
	check("a hostile corpse still shows", Hover(g)[1], "Kill value")
	Units.mouseover.friend = true
	check("a friendly corpse is not yours to loot: no line", #Hover(g), 0)
	Units.mouseover.dead, Units.mouseover.canAttack, Units.mouseover.friend = false, true, nil
	left = Hover(Secret())
	check("secret guid: no line", #left, 0)
	GameTooltip:Reset()
	TooltipCallbacks[Enum.TooltipDataType.Unit](GameTooltip, nil)
	check("nil data: no line", #GameTooltip.left, 0)

	InInstance = true
	left = Hover(G(9000070, "U"))
	check("inside an instance: no lookup", #left, 0)
	InInstance = false

	Units.mouseover = { guid = g, dead = false, canAttack = false }
	left = Hover(G(9000070, "V"))
	check("friendly creature: no line", #left, 0)
	FKV.cfg.friendly = true
	left = Hover(G(9000070, "W"))
	check("friendly creature with the setting on", left[1], "Kill value")
	FKV.cfg.friendly = false
	Units.mouseover = { guid = g, dead = true, canAttack = false }
	left = Hover(G(9000070, "X"))
	check("corpse always shows", left[1], "Kill value")
	Units.mouseover = { guid = g, dead = false, canAttack = true }

	FKV.cfg.creatures = false
	left = Hover(G(9000070, "Y1"))
	check("creatures option off: no line", #left, 0)
	FKV.cfg.creatures = true
	left = Hover(G(9000070, "Y2"))
	check("creatures option on: line", left[1], "Kill value")
	local total = FKV.Compute(9000070).total
	FKV.cfg.minvalue = math.ceil(total / 100) + 5
	left = Hover(G(9000070, "Y3"))
	check("minimum above the total: no line", #left, 0)
	FKV.cfg.minvalue = math.max(0, math.floor(total / 100))
	left = Hover(G(9000070, "Y4"))
	check("minimum at or below the total: line", left[1], "Kill value")
	FKV.cfg.minvalue = 0

	ns.enabled = false
	left = Hover(G(9000070, "Y"))
	check("disabled: no line", #left, 0)
	ns.enabled = true

	-- an error anywhere in the lookup must not escape the post-call
	local savedMob = ns.Data.mob
	ns.Data.mob = setmetatable({}, { __index = function()
		error("data exploded")
	end })
	FKV.ClearCaches()
	local ok = pcall(Hover, G(9000070, "Z"))
	check("data error does not escape the tooltip hook", ok, true)
	check("and adds no line", #GameTooltip.left, 0)
	ns.Data.mob = savedMob
	FKV.ClearCaches()

	local savedCompute = FKV.Compute
	FKV.Compute = function()
		error("compute exploded")
	end
	ok = pcall(Hover, G(9000070, "Q"))
	FKV.Compute = savedCompute
	check("compute error does not escape either", ok, true)

	-- a throwing GetUnit / UnitCanAttack degrade gracefully
	local savedGetUnit = GameTooltip.GetUnit
	GameTooltip.GetUnit = function()
		error("secret unit")
	end
	left = Hover(G(9000070, "R"))
	check("GetUnit failure falls back to mouseover", left[1], "Kill value")
	GameTooltip.GetUnit = savedGetUnit

	-- learned tags on the tooltip
	for i = 1, 2 do
		FKV.RecordCorpse(9000073, G(9000073, "L" .. i), 10, { [9100001] = 1 })
	end
	left, right = Hover(G(9000073, "S"))
	check("learning creature shows its kill count", right[1]:find("learning (2 kills)", 1, true) ~= nil, true)
	FKV.RecordCorpse(9000073, G(9000073, "L3"), 10, { [9100001] = 1 })
	left, right = Hover(G(9000073, "S2"))
	check("learned creature tagged", right[1]:find("learned, 3 kills", 1, true) ~= nil, true)
	FKV.RecordCorpse(9000070, G(9000070, "LL"), 100, { [9100001] = 1 })
	left, right = Hover(G(9000070, "S3"))
	check("blended creature tagged", right[1]:find("(blended)", 1, true) ~= nil, true)
end

-- ---------------------------------------------------------------- nodes: herbs, veins, pools

do
	fresh()
	setItems()
	ns.Nodes.node["Test Vein"] = "M:100:3|9100001:3,9100002:0.5"
	ns.Nodes.node["Test Herb"] = "H:1:1|9100001:2"
	ns.Nodes.node["Test Pool"] = "F:0:4|9100002:3.2"
	ns.Nodes.node["Test Crystal"] = "O:0:1|9100002:2"
	ns.Nodes.node["Bad Row"] = "garbage"
	ns.Nodes.id[9990001] = "Test Vein"

	local a = FKV.ComputeNode("Test Vein")
	check("vein computes", a ~= nil, true)
	near("vein total: 3 x 50 + 0.5 x 1000", a.total, 650)
	check("vein kind", a.kind, "M")
	check("vein opens", a.opens, 3)
	check("vein need", a.need, 100)
	check("top sorted by value", a.top[1].id, 9100002)
	check("public API", FKV.GetNodeValue("Test Vein"), 650)
	check("unknown name: nil", FKV.ComputeNode("Mailbox"), nil)
	check("malformed row: nil", FKV.ComputeNode("Bad Row"), nil)
	check("public API, unknown name", FKV.GetNodeValue("Mailbox"), nil)
	check("public API, nil", FKV.GetNodeValue(nil), nil)
	check("case-insensitive find", FKV.FindNode("test vein"), "Test Vein")
	check("find: nothing", FKV.FindNode("nope"), nil)

	-- skill: none, too low, enough, unknown
	check("no mining: cannot gather", a.canGather, false)
	check("no mining: skill 0", a.skill, 0)
	SkillLines[186] = { rank = 90 }
	FKV.RefreshSkills()
	check("mining 90 of 100: cannot", FKV.ComputeNode("Test Vein").canGather, false)
	SkillLines[186] = { rank = 90, modifier = 10 }
	FKV.RefreshSkills()
	check("skill bonus counts (90 + 10)", FKV.ComputeNode("Test Vein").canGather, true)
	SkillLines = { [2946] = { rank = 150 } }
	FKV.RefreshSkills()
	check("Forever child mining line counts", FKV.ComputeNode("Test Vein").canGather, true)
	check("a miner does not herb", FKV.ComputeNode("Test Herb").canGather, false)
	check("pools need no skill", FKV.ComputeNode("Test Pool").canGather, nil)
	local savedSkill = C_SkillInfo
	C_SkillInfo = nil
	FKV.RefreshSkills()
	check("no skill API: no verdict", FKV.ComputeNode("Test Vein").canGather, nil)
	C_SkillInfo = savedSkill
	SkillLines = {}
	FKV.RefreshSkills()

	-- tooltip
	local left, right = HoverObject("Test Vein")
	check("vein label counts its mines", left[1], "Vein value (~3 mines)")
	check("vein value tagged baseline", right[1]:find("(baseline)", 1, true) ~= nil, true)
	check("vein contributor named", has(left, "Item9100002"), true)
	check("no mining: says what it needs", has(left, "needs Mining 100"), true)
	SkillLines[186] = { rank = 60 }
	FKV.RefreshSkills()
	left = HoverObject("Test Vein")
	check("too low: says what you have", has(left, "needs Mining 100, you have 60"), true)
	SkillLines[186] = { rank = 120 }
	FKV.RefreshSkills()
	left = HoverObject("Test Vein")
	check("miner: no needs line", has(left, "needs"), false)
	SkillLines = {}
	FKV.RefreshSkills()
	left = HoverObject("Test Herb")
	check("herb label", left[1], "Herb value")
	check("skill 1 herb: needs Herbalism, no number", has(left, "needs Herbalism"), true)
	check("skill 1 herb: no 1 shown", has(left, "Herbalism 1"), false)
	ns.Nodes.added["Test Herb"] = "9100003"
	ItemCache[9100003] = { name = "Test Moss", quality = 2 }
	left = HoverObject("Test Herb")
	check("herb: what Forever added is named, chance not known", has(left, "Forever adds") and has(left, "Test Moss") and has(left, "chance not known"), true)
	ItemCache[9100003] = nil
	LoadRequests = {}
	left = HoverObject("Test Herb")
	check("...one the client has not loaded is asked for", has(left, "1 more loading") and LoadRequests[1] == 9100003, true)
	ns.Nodes.added["Test Herb"] = nil
	check("...no line without one", has(HoverObject("Test Herb"), "Forever adds"), false)
	left = HoverObject("Test Pool")
	check("pool label counts catches", left[1], "Pool value (~4 catches)")
	check("pool: no needs line", has(left, "needs"), false)
	left, right = HoverObject("Test Crystal")
	check("loot object label", left[1], "Loot value")
	near("loot object: two at 1000 each", FKV.ComputeNode("Test Crystal").total, 2000)
	check("loot object: its item named", has(left, "Item9100002"), true)
	check("loot object: no skill asked", has(left, "needs") or FKV.ComputeNode("Test Crystal").canGather ~= nil, false)
	-- A dungeon's chest can share an outdoor one's name (Large Solid Chest) and hold other loot (0.68.2).
	InInstance = true
	check("loot object: nothing in a dungeon", #(HoverObject("Test Crystal")), 0)
	check("...a vein there still", HoverObject("Test Vein")[1], "Vein value (~3 mines)")
	InInstance = Secret()
	check("...nor where the game will not say", #(HoverObject("Test Crystal")), 0)
	InInstance = false
	left = HoverObject("|cffffffffTest Vein|r ")
	check("color codes and spaces stripped", left[1], "Vein value (~3 mines)")
	left = HoverObject("Filon de cobre", "GameObject-0-1-2-3-9990001-0000ABCD")
	check("GUID entry wins over the name (any language)", left[1], "Vein value (~3 mines)")
	left = HoverObject("Test Herb", "GameObject-0-1-2-3-424242-0000ABCD")
	check("unknown GUID entry falls back to the name", left[1], "Herb value")
	left = HoverObject("Test Herb", "Creature-0-1-2-3-9990001-0000ABCD")
	check("a creature GUID is not an object", left[1], "Herb value")
	-- the probe: a node matched by its name notes whether the data had a GameObject GUID
	ns.db.nodeProbe = nil
	HoverObject("Test Herb", "GameObject-0-1-2-3-424242-0000ABCD")
	HoverObject("Test Vein")
	HoverObject("Filon de cobre", "GameObject-0-1-2-3-9990001-0000ABCD") -- by entry: not a name match
	HoverObject("Mailbox", "GameObject-0-1-2-3-555-0000ABCD") -- not a node
	check("probe: two name matches", ns.db.nodeProbe.named, 2)
	check("probe: one had a GUID", ns.db.nodeProbe.guid, 1)
	check("probe: its entry by name", ns.db.nodeProbe.entries["Test Herb"], 424242)
	check("probe: no entry without a GUID", ns.db.nodeProbe.entries["Test Vein"], nil)
	check("object GUID parse", FKV.ParseObjectGUID("GameObject-0-1-2-3-1731-AB"), 1731)
	check("object GUID: malformed", FKV.ParseObjectGUID("GameObject-0-1-2-3-x-AB"), nil)
	check("object GUID: secret", FKV.ParseObjectGUID(Secret()), nil)

	FKV.cfg.detail = 0
	left = HoverObject("Test Pool")
	check("detail 0: only the total", #left, 1)
	FKV.cfg.detail = 3

	-- the same data twice does not repeat lines
	GameTooltip:Reset()
	local data = { lines = { { leftText = "Test Pool" } } }
	TooltipCallbacks[Enum.TooltipDataType.Object](GameTooltip, data)
	local n = #GameTooltip.left
	TooltipCallbacks[Enum.TooltipDataType.Object](GameTooltip, data)
	check("same object data does not duplicate lines", #GameTooltip.left, n)

	-- degrade silently
	check("not a node: no line", #HoverObject("Mailbox"), 0)
	check("secret name: no line", #HoverObject(Secret()), 0)
	GameTooltip:Reset()
	TooltipCallbacks[Enum.TooltipDataType.Object](GameTooltip, { lines = Secret() })
	check("secret lines: no line", #GameTooltip.left, 0)
	TooltipCallbacks[Enum.TooltipDataType.Object](GameTooltip, { lines = {} })
	check("no lines: no line", #GameTooltip.left, 0)
	TooltipCallbacks[Enum.TooltipDataType.Object](GameTooltip, nil)
	check("nil data: no line", #GameTooltip.left, 0)
	local otherTip = { left = {} }
	function otherTip:AddDoubleLine(l)
		table.insert(self.left, l)
	end
	TooltipCallbacks[Enum.TooltipDataType.Object](otherTip, { lines = { { leftText = "Test Vein" } } })
	check("only GameTooltip", #otherTip.left, 0)
	FKV.cfg.nodes = false
	check("option off: no line", #HoverObject("Test Vein"), 0)
	FKV.cfg.nodes = true
	ns.enabled = false
	check("disabled: no line", #HoverObject("Test Vein"), 0)
	ns.enabled = true
	local savedNodes = ns.Nodes.node
	ns.Nodes.node = setmetatable({}, { __index = function()
		error("node data exploded")
	end })
	FKV.ClearCaches()
	check("data error does not escape the hook", pcall(HoverObject, "Test Vein"), true)
	check("and adds no line", #GameTooltip.left, 0)
	ns.Nodes.node = savedNodes
	FKV.ClearCaches()

	-- prices: a price change shows after the cache clears (an option change or a scan)
	FKV.ComputeNode("Test Vein")
	ItemCache[9100002].sell = 2000
	near("cached until cleared", FKV.ComputeNode("Test Vein").total, 650)
	FKV.ClearPriceCache()
	near("recomputed after a clear", FKV.ComputeNode("Test Vein").total, 1150)
	ItemCache[9100002].sell = 1000
	FKV.ClearPriceCache()

	-- /fkv node
	local out = capture(function()
		ns.Slash("node test vein")
	end)
	check("/fkv node: names it and the total", has(out, "Test Vein: "), true)
	check("/fkv node: per vein, about 3 mines", has(out, "per vein, about 3.0 mines"), true)
	check("/fkv node: needs line", has(out, "needs Mining 100"), true)
	out = capture(function()
		ns.Slash("node mailbox")
	end)
	check("/fkv node: unknown name", has(out, "no herb, vein, fishing pool or loot object named 'mailbox'"), true)
	out = capture(function()
		ns.Slash("node")
	end)
	check("/fkv node: usage", has(out, "usage: /fkv node"), true)
	out = capture(function()
		ns.Slash("status")
	end)
	check("/fkv status counts the nodes", has(out, "fishing pools"), true)
	check("...and the loot objects", has(out, "loot objects"), true)
	out = capture(function()
		ns.Slash("node test crystal")
	end)
	check("/fkv node: a loot object, per loot", has(out, "per loot"), true)

	for _, k in ipairs({ "Test Vein", "Test Herb", "Test Pool", "Test Crystal", "Bad Row" }) do
		ns.Nodes.node[k] = nil
	end
	ns.Nodes.id[9990001] = nil
end

-- ---------------------------------------------------------------- slash commands

do
	fresh()
	-- /fkv writes through the settings objects, which are bound to the saved slice
	FKV.AttachDB(KroolWorldForeverDB.features.killvalue)
	setItems()
	ns.Data.mob[9000080] = "100:200|9100001:1,9100002:0.5|||5:0:100"
	local slash = ns.OnSlash
	local out = capture(function()
		slash("id 9000080")
	end)
	check("/fkv id prints a breakdown", has(out, "per kill"), true)
	check("breakdown names the source", has(out, "baseline"), true)
	check("breakdown lists coins", has(out, "coins"), true)
	out = capture(function()
		slash("id 9999997")
	end)
	check("/fkv id on unknown creature says so", has(out, "no loot data"), true)
	out = capture(function()
		slash("id abc")
	end)
	check("/fkv id needs a number", has(out, "usage"), true)

	Units.target = { guid = G(9000080, "TT"), name = "Test Mob" }
	out = capture(function()
		slash("")
	end)
	check("/fkv uses the target", has(out, "Test Mob"), true)
	Units.target = nil
	out = capture(function()
		slash("")
	end)
	check("/fkv without a target explains", has(out, "no creature targeted"), true)

	out = capture(function()
		slash("status")
	end)
	check("/fkv status shows the baseline", has(out, "Era baseline"), true)
	check("/fkv status shows learned counts", has(out, "learned:"), true)
	check("/fkv status: no gathering skill", has(out, "gathering: none"), true)
	SkillLines = { [393] = { rank = 75 } }
	out = capture(function()
		slash("status")
	end)
	check("/fkv status shows the skinning skill", has(out, "gathering: Skinning 75"), true)
	SkillLines = {}
	FKV.RefreshSkills()
	out = capture(function()
		slash("config")
	end)
	check("/fkv config lists settings", has(out, "detail"), true)
	out = capture(function()
		slash("help")
	end)
	check("/fkv help lists commands", has(out, "/fkv id"), true)
	out = capture(function()
		slash("bogus")
	end)
	check("unknown command is reported", has(out, "unknown command"), true)

	capture(function()
		slash("detail 5")
	end)
	check("/fkv detail", FKV.cfg.detail, 5)
	check("/fkv detail goes through the settings panel", SetValueCalls[SV .. "detail"], 5)
	capture(function()
		slash("detail 99")
	end)
	check("/fkv detail is clamped to the slider's 10", FKV.cfg.detail, 10)
	capture(function()
		slash("cut 12.5")
	end)
	check("/fkv cut", FKV.cfg.cut, 12.5)
	capture(function()
		slash("cut 500")
	end)
	check("/fkv cut is clamped", FKV.cfg.cut, 100)
	capture(function()
		slash("rare 1")
	end)
	near("/fkv rare takes a percent", FKV.cfg.rare, 0.01)
	capture(function()
		slash("learn")
	end)
	check("/fkv learn", FKV.cfg.learn, false)
	check("/fkv toggles go through the settings panel", SetValueCalls[SV .. "learn"], false)
	local before = FKV.Compute(9000080)
	capture(function()
		slash("gather")
	end)
	check("/fkv gather", FKV.cfg.gather, false)
	check("a toggle refreshes the cached breakdown", FKV.Compute(9000080) ~= before, true)
	capture(function()
		slash("reset")
	end)
	check("/fkv reset restores defaults", FKV.cfg.detail, 3)
	check("/fkv reset restores gather", FKV.cfg.gather, true)
	check("/fkv reset goes through the settings panel", SetValueCalls[SV .. "detail"], 3)
	check("/fkv reset leaves the feature switch alone", ns.enabled, true)

	FKV.RecordCorpse(9000081, G(9000081, "Z"), 1, {})
	capture(function()
		slash("reset")
	end)
	check("/fkv reset keeps learned data", FKV.GetLearned(9000081) ~= nil, true)
	capture(function()
		slash("reset learned")
	end)
	check("/fkv reset learned wipes it", FKV.GetLearned(9000081), nil)
	check("and the corpse memory", #ns.db.recent, 0)
	capture(function()
		slash("options")
	end)
	check("/fkv options opens the feature panel", OpenedCategory, "Kill Value")
	check("/killvalue alias registered", SLASH_KROOLWORLDFOREVER_KILLVALUE2, "/killvalue")

	-- an error inside a command is contained
	local savedCompute = FKV.Compute
	FKV.Compute = function()
		error("kaput")
	end
	local ok = pcall(slash, "id 9000080")
	FKV.Compute = savedCompute
	check("a failing report does not raise", ok, true)
end

-- ---------------------------------------------------------------- immunities (0.52.0)

do
	fresh()
	local Class = "SHAMAN"
	UnitClass = function(unit)
		if unit == "player" then
			return "Class", Class, 7
		end
	end
	local IMM = ns.IMMUNE
	-- The real data: VMaNGOS's creatures (0.66.0; classic-db's before), open-world creatures only.
	check("immune: Whirlwind Stormwalker is immune to Nature and Bleed", IMM[11577], "nB")
	check("immune: Lucifron (spawned only in Molten Core) is left out", IMM[12118], nil)
	check("immune: a creature with none is left out", IMM[299], nil)
	-- What Forever showed the owner (2026-12-21), where classic-db said otherwise: "rend didnt work on skeleton mages".
	check("immune: a Skeletal Mage can't bleed", IMM[203], "FLDPBNOC")
	check("...nor a Skeletal Warrior: VMaNGOS marks every skeleton", IMM[48], "FLDPBNOC")
	-- Poison, disease, curse, taunt and cast slow: VMaNGOS's immunity flags, in the data's order.
	check("immune: Tempered War Golem: bleed and poison", IMM[5853], "BQ")
	check("...Blazing Elemental: Fire first, poison after bleed", IMM[5850], "fFWLKXDPSIABQOC")
	check("...Lesser Rock Elemental: disease", IMM[2735], "nLKXPSIABVOC")
	-- Always-on auras: Lost Whelp's Shadow immunity.
	check("immune: Lost Whelp's aura makes it Shadow-immune", IMM[1043], "s")
	local unknown = 0
	for _, codes in pairs(IMM) do
		for code in codes:gmatch(".") do
			if not FKV.IMMUNITY[code] then
				unknown = unknown + 1
			end
		end
	end
	check("immune: every letter in the data has a name", unknown, 0)
	local option
	for _, o in ipairs(ns.options) do
		if o.key == "immune" then
			option = o
		end
	end
	check("immune: an option, Ones My Class Uses at first", option and option.default, "mine")
	check("...with three choices", option and #option.choices, 3)

	local function Line(left)
		for i, l in ipairs(left) do
			if tostring(l):find("Immune:", 1, true) then
				return l, i
			end
		end
		return nil
	end
	-- No spell icons from the game: the names alone.
	C_Spell = nil
	Class = "PRIEST"
	IMM[9000301] = "C"
	Units.mouseover = { guid = G(9000301), canAttack = true }
	local l = Line(Hover(G(9000301)))
	check("immune: no icon from the game, the name alone", l, "|cffff8040Immune:|r Charm")

	C_Spell = {
		GetSpellTexture = function(id)
			return 1000000 + id
		end,
	}
	IMM[9000300] = "nfTFB" -- Nature, Fire, stun, fear, bleed
	local g = G(9000300)
	Units.mouseover = { guid = g, canAttack = true }
	Class = "SHAMAN"
	local left = Hover(g)
	l = Line(left)
	check("immune: a shaman sees Nature, with Lightning Bolt's icon", l and l:find("|T1000403:0|t |cff4dff4dNature|r", 1, true) ~= nil, true)
	check("...and Fire, with Fireball's", l and l:find("|T1000133:0|t |cffff8000Fire|r", 1, true) ~= nil, true)
	check("...not stun, fear or bleed: a shaman has none", l and (l:find("Stun") or l:find("Fear") or l:find("Bleed")) or nil, nil)
	check("...one line, with no kill value data", #left, 1)
	Class = "WARRIOR"
	l = Line(Hover(g))
	check("immune: a warrior sees stun, fear and bleed", l and l:find("Stun") and l:find("Fear") and l:find("Bleed") and true, true)
	check("...not the schools", l and (l:find("Nature") or l:find("Fire")) or nil, nil)
	Class = "MAGE"
	l = Line(Hover(g))
	check("immune: a mage sees Fire and stun (Impact)", l and l:find("Fire") and l:find("Stun") and not l:find("Nature") and true, true)
	Class = "PALADIN"
	l = Line(Hover(g))
	check("immune: a paladin sees stun alone (Hammer of Justice)", l and l:find("Stun") and not l:find("Fear") and not l:find("Nature") and true, true)
	IMM[9000304] = "BQ"
	Units.mouseover = { guid = G(9000304), canAttack = true }
	Class = "ROGUE"
	l = Line(Hover(G(9000304)))
	check("immune: a rogue sees bleed and poison, with Deadly Poison's icon", l and l:find("Bleed", 1, true) and l:find("|T1002823:0|t Poison", 1, true) and true, true)
	Class = "WARRIOR"
	l = Line(Hover(G(9000304)))
	check("...a warrior bleed, not poison", l and l:find("Bleed", 1, true) and not l:find("Poison", 1, true) and true, true)
	-- 0.66.0's letters: taunt, cast slow, disease, curse.
	IMM[9000305] = "MGVY"
	Units.mouseover = { guid = G(9000305), canAttack = true }
	l = Line(Hover(G(9000305)))
	check("immune: a warrior sees Taunt, with Taunt's icon", l, "|cffff8040Immune:|r |T1000355:0|t Taunt")
	Class = "WARLOCK"
	l = Line(Hover(G(9000305)))
	check("...a warlock cast slow and curse", l, "|cffff8040Immune:|r |T1001714:0|t Cast Slow  |T1000702:0|t Curse")
	Class = "PRIEST"
	l = Line(Hover(G(9000305)))
	check("...a priest disease", l, "|cffff8040Immune:|r |T1002944:0|t Disease")
	Class = "WARRIOR"
	Class = "PALADIN"
	IMM[9000303] = "nB"
	Units.mouseover = { guid = G(9000303), canAttack = true }
	check("immune: nothing a paladin uses, no line", Line(Hover(G(9000303))), nil)
	Units.mouseover = { guid = g, canAttack = true }
	FKV.cfg.immune = "all"
	l = Line(Hover(g))
	local order = l and { (l:find("Nature")), (l:find("Fire")), (l:find("Stun")), (l:find("Fear")), (l:find("Bleed")) } or {}
	check("immune: All lists every one", #order, 5)
	check("...schools first, in the data's order", order[1] < order[2] and order[2] < order[3] and order[3] < order[4] and order[4] < order[5], true)
	FKV.cfg.immune = "off"
	check("immune: Off, no line", Line(Hover(g)), nil)
	FKV.cfg.immune = "mine"
	Class = "SHAMAN"

	-- With the kill value line: below it. The kill value line off: the immunities stay.
	ns.Data.mob[9000300] = "100:200|||5:0:100"
	FKV.ClearCaches()
	left = Hover(g)
	local _, at = Line(left)
	check("immune: under the kill value lines", left[1] == "Kill value" and at == #left and at > 1, true)
	FKV.cfg.creatures = false
	left = Hover(g)
	check("immune: Show On Creatures off keeps the immunities", #left == 1 and Line(left) ~= nil, true)
	FKV.cfg.creatures = true
	ns.Data.mob[9000300] = nil
	FKV.ClearCaches()

	-- Only on enemies you can attack, alive, not a player's.
	Units.mouseover = { guid = g, canAttack = false, friend = true }
	check("immune: not on a friendly creature", Line(Hover(g)), nil)
	FKV.cfg.friendly = true
	check("...not even with Show On Friendly Creatures", Line(Hover(g)), nil)
	FKV.cfg.friendly = false
	Units.mouseover = { guid = g, canAttack = false, dead = true }
	check("immune: not on a corpse", Line(Hover(g)), nil)
	Units.mouseover = { guid = g, canAttack = true, controlled = true }
	check("immune: not on a player's pet or summon", Line(Hover(g)), nil)
	Units.mouseover = { guid = g, canAttack = Secret() }
	check("immune: a secret answer, no line", Line(Hover(g)), nil)
	Units.mouseover = { guid = G(9000302), canAttack = true }
	check("immune: a creature the data lacks, no line", Line(Hover(G(9000302))), nil)
	Units.mouseover = { guid = g, canAttack = true }
	InInstance = true
	check("immune: in an instance, no line (the creature's id is secret there)", Line(Hover(g)), nil)
	InInstance = false
	check("immune: the secret GUID, no line", Line(Hover(SecretGuid)), nil)
	UnitClass = function()
		return "Class", Secret(), 7
	end
	check("immune: the class secret, no line", Line(Hover(g)), nil)
	UnitClass = function()
		error("no class")
	end
	check("immune: the class unreadable, no line and no error", Line(Hover(g)), nil)
	FKV.cfg.immune = "all"
	check("...though All still lists them", Line(Hover(g)) ~= nil, true)
	FKV.cfg.immune = "mine"

	IMM[9000300], IMM[9000301], IMM[9000303] = nil, nil, nil
	UnitClass, C_Spell = nil, nil
end

-- ---------------------------------------------------------------- bundle switch and settings

do
	-- real saved slice again (earlier sections swapped ns.db for scratch tables)
	local slice = KroolWorldForeverDB.features.killvalue
	FKV.AttachDB(slice)
	FKV.ClearCaches()
	Clock, InInstance, Auctionator = 1000, false, nil
	ItemCache, Units, TooltipUnitToken = {}, {}, "mouseover"
	Loot = { slots = {}, fishing = false }
	setItems()
	ns.Data.mob[9000090] = "100:200|9100001:1,9100002:0.5|||5:0:100"
	local g = G(9000090, "SW")
	Units.mouseover = { guid = g, dead = false, canAttack = true }
	check("on: tooltip line", Hover(g)[1], "Kill value")

	local out = capture(function()
		SlashCmdList.KROOLWORLDFOREVER("killvalue off")
	end)
	check("/kwf killvalue off disables the feature", ns.enabled, false)
	check("and saves it", slice.enabled, false)
	check("off: no tooltip lines", #Hover(G(9000090, "SW2")), 0)
	check("off: no node lines", #HoverObject("Copper Vein"), 0)
	local link = "|cffffffff|Hitem:9100001::::::::80:::::|h[Thing]|h|r"
	Loot.slots = { { type = Enum.LootSlotType.Item, link = link, sources = { G(9000091, "SWL"), 1 } } }
	FireEvent("LOOT_OPENED")
	check("off: no loot recorded", FKV.GetLearned(9000091), nil)
	out = capture(function()
		SlashCmdList.KROOLWORLDFOREVER_KILLVALUE("id 9000090")
	end)
	check("off: /fkv explains it is off", has(out, "is off"), true)

	SettingsSet("KroolWorldForever_killvalue_enabled", true)
	check("settings checkbox re-enables", ns.enabled, true)
	check("on again: tooltip line", Hover(G(9000090, "SW3"))[1], "Kill value")
	check("on again: node line", HoverObject("Copper Vein")[1], "Vein value (~3 mines)")
	FireEvent("LOOT_OPENED")
	check("on again: loot recorded", FKV.GetLearned(9000091) ~= nil, true)
	local hooks = 0
	for _ in pairs(TooltipCallbacks) do
		hooks = hooks + 1
	end
	SettingsSet("KroolWorldForever_killvalue_enabled", false)
	SettingsSet("KroolWorldForever_killvalue_enabled", true)
	local hooks2 = 0
	for _ in pairs(TooltipCallbacks) do
		hooks2 = hooks2 + 1
	end
	check("tooltip hook registered once", hooks2, hooks)

	-- a range option change flushes the value cache
	local before = FKV.Compute(9000090)
	check("breakdown cached", FKV.Compute(9000090), before)
	SettingsSet("KroolWorldForever_killvalue_cut", 20)
	check("slider writes the saved slice", slice.cut, 20)
	check("slider change recomputes", FKV.Compute(9000090) ~= before, true)
	SettingsSet("KroolWorldForever_killvalue_cut", 5)
	local cached = FKV.Compute(9000090)
	check("cache cleared on option change", FKV.CacheStats(), 1)
	SettingsSet("KroolWorldForever_killvalue_detail", 0)
	check("detail slider change clears the cache", FKV.CacheStats(), 0)
	check("detail 0 shows only the total", #Hover(G(9000090, "SW4")), 1)
	SettingsSet("KroolWorldForever_killvalue_detail", 3)
	check("toggle option live in the slice", (function()
		SettingsSet("KroolWorldForever_killvalue_friendly", true)
		return FKV.cfg.friendly
	end)(), true)
	SettingsSet("KroolWorldForever_killvalue_friendly", false)
end

-- ---------------------------------------------------------------- real baseline sanity

do
	fresh()
	-- real Forest Spider data, items uncached so prices come from Data.lua
	local acc = FKV.Compute(30)
	check("real creature computes", acc ~= nil and acc.total ~= nil, true)
	check("real creature is baseline", acc.source, "baseline")
	check("real creature has a positive value", acc.total > 0, true)
	local ok = true
	for _, id in ipairs({ 1, 2, 3, 6, 30, 38, 46 }) do
		ok = ok and pcall(FKV.Compute, id)
	end
	check("real creatures compute without error", ok, true)

	-- real nodes, items uncached so prices come from Nodes.lua and Data.lua
	local vein = FKV.ComputeNode("Copper Vein")
	check("real vein computes", vein ~= nil and vein.total > 0, true)
	local ore = false
	for _, c in ipairs(vein.top) do
		ore = ore or c.id == 2770
	end
	check("real vein: Copper Ore is listed", ore, true)
	local okNodes = true
	for name in pairs(ns.Nodes.node) do
		local okOne, acc = pcall(FKV.ComputeNode, name)
		okNodes = okNodes and okOne and acc ~= nil
	end
	check("every real node parses and computes", okNodes, true)

	-- Classic drops nothing else backs are gone (tools/killvalue-data/checked.js). Owner, 2026-12-27: "small thor shows
	-- an arcane crystal chance is that right", then "if its not there dont show it".
	local function nodeHas(name, item)
		return ("," .. (ns.Nodes.node[name] or ""):match("|(.*)$") .. ","):find("," .. item .. ":", 1, true) ~= nil
	end
	check("Small Thorium Vein: no Arcane Crystal", nodeHas("Small Thorium Vein", 12363), false)
	check("...nor in the Ooze Covered one", nodeHas("Ooze Covered Thorium Vein", 12363), false)
	check("...its ore, stone and gems stay", nodeHas("Small Thorium Vein", 10620) and nodeHas("Small Thorium Vein", 12365) and nodeHas("Small Thorium Vein", 12800), true)
	check("...Rich Thorium Vein keeps the crystal", nodeHas("Rich Thorium Vein", 12363) and nodeHas("Ooze Covered Rich Thorium Vein", 12363), true)
	check("Horde Supply Crate: its food was never seen in 16 opens", ns.Nodes.node["Horde Supply Crate"], nil)
	local function mobHas(id, item)
		return ("," .. (ns.Data.mob[id]:match("^[^|]*|([^|]*)") or "") .. ","):find("," .. item .. ":", 1, true) ~= nil
	end
	check("Pyrewood Armorer drops no vendor's chainmail", mobHas(3528, 847) or mobHas(3528, 1202), false)
	check("...but keeps its cloth", mobHas(3528, 2589), true)
	check("Broken Tooth, a cat, drops no potions", mobHas(2850, 1710) or mobHas(2850, 929), false)
	check("Smolderthorn Berserker: no Superior Striking", mobHas(9268, 16250), false)
	check("a drop players saw stays though VMaNGOS lacks it: Drywhisker Digger's Thundering Charm", mobHas(2574, 4480), true)

	-- What the baseline lacked comes from VMaNGOS, and the logs have the last word (owner, 2026-12-27: "Yea fix those
	-- first"; gen-data.js).
	local function coinOf(id)
		local lo, hi = ns.Data.mob[id]:match("^(%d+):(%d+)|")
		return lo and (lo + hi) / 2 or 0
	end
	check("coins are near what falls: Naga Explorer, 232 a corpse over 41 (was 92)", math.abs(coinOf(1907) - 232) < 40, true)
	local function perKill(id, item) -- expected a kill, own drops and pools together
		local own, refs = ns.Data.mob[id]:match("^[^|]*|([^|]*)|([^|]*)|")
		local q = tonumber(("," .. own):match("," .. item .. ":([^,]+)") or 0)
		for ref, times in refs:gmatch("(%d+):([^,]+)") do
			q = q + tonumber(times) * tonumber(("," .. ns.Data.ref[tonumber(ref)]):match("," .. item .. ":([^,]+)") or 0)
		end
		return q
	end
	check("Princess Theradras has her own loot, once", perKill(12201, 17715) > 0.2 and perKill(12201, 17715) < 0.35, true)
	local pools, single = 0, true
	for id, s in pairs(ns.Data.ref) do
		if id >= 2000000 and id < 3000000 then
			pools = pools + 1
			single = single and s == (id - 2000000) .. ":1"
		end
	end
	check("a world drop written out by creature is a pool of its own", pools > 100 and single, true)
	check("Dark Iron Scraps, on none of 1,324 corpses, are on no creature", perKill(5840, 22528), 0)
	check("...Evil Bat Eye, a quest item the bigger log skips, stays", mobHas(8600, 11404), true)

	-- Forever's own gathering items.
	check("Copper Vein: Pyrite, a few in a hundred", nodeHas("Copper Vein", 249391), true)
	check("Briarthorn: Frilled Lichen", nodeHas("Briarthorn", 249399), true)
	check("...with a vendor price and a quality", (ns.Nodes.sell[249399] or 0) > 0 and (ns.Nodes.meta[249399] or 0) > 0, true)
	-- Nodes only Forever has (owner, 2026-12-30: "didnt see a expected value on heavy thorium veins").
	check("Heavy Thorium Vein: Thorium and Heavy Thorium Ore", nodeHas("Heavy Thorium Vein", 10620) and nodeHas("Heavy Thorium Vein", 248815), true)
	local heavy = FKV.ComputeNode("Heavy Thorium Vein")
	check("...it has a value, for one mine", heavy ~= nil and heavy.total > 0 and heavy.opens == 0, true)
	check("...and its label says so", HoverObject("Heavy Thorium Vein")[1], "Vein value (each mine)")
	check("...and /fkv node says per mine", has(capture(function()
		ns.Slash("node heavy thorium vein")
	end), " per mine |cff888888"), true)
	check("...what too few logs show is named, not valued", ns.Nodes.added["Heavy Thorium Vein"]:find("12365", 1, true) ~= nil and not nodeHas("Heavy Thorium Vein", 12365), true)
	check("Forever's second Peacebloom object is Peacebloom", ns.Nodes.id[657382], "Peacebloom")
	check("Small Thorium Vein: Pitchblende, named without a chance", ns.Nodes.added["Small Thorium Vein"] == "249426" and not nodeHas("Small Thorium Vein", 249426), true)

	-- launch data (2026-11-05): beasts skinned before looting had leather learned as loot.
	-- 1128 lists Light Leather (2318) and Ruined Leather Scraps (2934) as skinning yield; 705
	-- (Ragged Young Wolf) has no skinning list, yet Forever skins it for scraps.
	fresh()
	local db = {
		learned = {
			[1128] = { n = 8, coin = 0, items = { [2318] = 2, [2934] = 2, [3169] = 1, [4865] = 2 } },
			[705] = { n = 60, coin = 0, items = { [2934] = 5, [750] = 15, [4865] = 17 } },
			[706] = { n = 84, coin = 253, items = { [117] = 17, [2589] = 26 } },
		},
	}
	FKV.AttachDB(db)
	check("real data: Light Leather removed", db.learned[1128].items[2318], nil)
	check("real data: Ruined Leather Scraps removed", db.learned[1128].items[2934], nil)
	check("real data: beast drops kept", db.learned[1128].items[3169], 1)
	check("real data: scraps removed where the baseline has no skinning list", db.learned[705].items[2934], nil)
	check("real data: Forever's wolf meat kept", db.learned[705].items[750], 15)
	check("real data: Linen Cloth kept", db.learned[706].items[2589], 26)
	check("real data: tough jerky kept", db.learned[706].items[117], 17)
	check("real data: two creatures cleaned", FKV.cleaned, 2)
	FKV.cleaned = 0

	SkillLines = { [393] = { rank = 30 } }
	FKV.RefreshSkills()
	Loot.slots = { { type = Enum.LootSlotType.Item, link = link(2318), sources = { G(1128, "REAL1"), 1 } } }
	check("real data: skinning a bear is not learned", FKV.CaptureLoot(), 0)
	Loot.slots = { { type = Enum.LootSlotType.Item, link = link(2589), sources = { G(706, "REAL2"), 1 } } }
	check("real data: Linen Cloth alone is still loot", FKV.CaptureLoot(), 1)
	SkillLines = {}
	FKV.RefreshSkills()
end

-- ---------------------------------------------------------------- drop search (Search.lua)

do
	local root = __ns
	local function Plain(s)
		return (tostring(s or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""))
	end
	local function Find(list, key)
		for i, e in ipairs(list) do
			if e.key == key then
				return e, i
			end
		end
	end
	local function RowWith(page, text)
		for _, r in ipairs(page and page.rows or {}) do
			if Plain(r.text or r.note or r.header):find(text, 1, true) then
				return r
			end
		end
	end
	local function Creatures(page)
		local n = 0
		for _, r in ipairs(page.rows) do
			if r.key and r.key:find("^c:") then
				n = n + 1
			end
		end
		return n
	end
	-- QuestieDB as GetLibQuestieDB hands it over (Core/QuestieDB.lua): names and zones for a few
	-- creatures and items. No entity globals, so code that reads them finds nothing.
	local function fakeQuestie()
		local names = { [3] = "Test Worm", [6109] = "Test Warlord", [1748] = "Test Warden", [900] = "Test Vendor" }
		local zones = { [3] = 12, [6109] = 1377, [1748] = 1377, [900] = 12 }
		local lib = {}
		lib.Npc = {
			name = function(id)
				return names[id]
			end,
			zoneID = function(id)
				return zones[id]
			end,
			friendlyToFaction = function(id)
				return id == 900 and "A" or nil
			end,
		}
		lib.Item = {
			name = function(id)
				return ({ [2592] = "Wool Cloth", [887] = "Test Club", [18704] = "Test Mantle", [22890] = "Test Tome", [3944] = "Test Gem" })[id]
			end,
			objectDrops = function(id)
				return id == 18704 and { 77 } or nil
			end,
			itemDrops = function(id)
				return id == 18704 and { 22890 } or nil
			end,
			vendors = function(id)
				return id == 887 and { 900, 901 } or nil
			end,
		}
		lib.Object = {
			name = function()
				return "Test Chest"
			end,
		}
		GetLibQuestieDB = function(contract, addon)
			return contract == 6 and type(addon) == "string" and lib or nil
		end
		root._ForgetQuestieDB()
		C_Map = {
			GetAreaInfo = function(a)
				return ({ [12] = "Elwynn Test", [1377] = "Silithus Test" })[a]
			end,
		}
	end
	local function noQuestie()
		GetLibQuestieDB, C_Map = nil, nil
		root._ForgetQuestieDB()
	end

	fresh()
	ns.SearchReset()
	fakeQuestie()

	-- an item: its creatures by chance
	local found = ns.Search({ "wool" })
	local wool, at = Find(found, "i:2592")
	check("search: 'wool' finds Wool Cloth", wool ~= nil, true)
	check("...first (its name starts with the query)", at, 1)
	check("...an item row with a tooltip", wool.item == 2592 and wool.icon ~= nil, true)
	local club = Find(ns.Search({ "club" }), "i:887")
	check("...and a count of its creatures", club ~= nil and Plain(club.right), "drops from 8")
	local page = ns.SearchPage("i:887")
	check("page: titled with the item's name", Plain(page.title), "Test Club")
	local worm = RowWith(page, "Test Worm")
	check("page: lists Test Worm, with its zone", worm ~= nil and Plain(worm.text):find("Elwynn Test", 1, true) ~= nil, true)
	check("page: ...its chance and level", worm ~= nil and Plain(worm.right):find("L25", 1, true) ~= nil and Plain(worm.right):find("10%%") ~= nil, true)
	check("page: a creature row opens its page", worm.key, "c:3")
	check("page: classic data is said", RowWith(page, "classic drop data") ~= nil, true)
	local prev, sorted = 1e9, true
	for _, r in ipairs(page.rows) do
		if r.key and r.key:find("^c:") and r.indent then
			local pct = tonumber(Plain(r.right):match("([%d%.]+)%%$")) or 0
			if pct > prev + 1e-9 then
				sorted = false
			end
			prev = pct
		end
	end
	check("page: chances run down the list", sorted, true)
	local vendor = RowWith(page, "Test Vendor")
	check("page: Questie's vendor, with its side", vendor ~= nil and Plain(vendor.right) == "Alliance", true)

	-- Forever's new drops (Added.lua, 0.61.0): found by name, the page names the creature with no chance.
	local realAdded = ns.ADDED
	ns.ADDED = { [3] = "9800004" }
	ItemCache[9800004] = { name = "Test Relic", quality = 3 }
	ns.SearchReset()
	local relic = Find(ns.Search({ "relic" }), "i:9800004")
	check("search: Forever's new drop is found, with its creature count", relic ~= nil and Plain(relic.right), "drops from 1")
	local rp = ns.SearchPage("i:9800004")
	check("page: under Added in Forever", RowWith(rp, "Added in Forever") ~= nil, true)
	local rw = RowWith(rp, "Test Worm")
	check("page: its creature, chance not known", rw ~= nil and Plain(rw.right):find("chance not known", 1, true) ~= nil, true)
	check("page: not said to be on no creature", RowWith(rp, "No creature in the classic data") == nil, true)
	check("Loot Browser's search leaves the item to Kill Value's", ns.SearchHasItem(9800004), true)
	check("...but not one Kill Value does not list", ns.SearchHasItem(9800005), false)
	ns.ADDED = realAdded
	ns.SearchReset()

	-- the cap
	ItemCache[2589] = { name = "Linen Cloth", quality = 1 }
	local direct = #(ns.SearchIndex().direct[2589] or {}) / 2
	local cap = ns.SearchPage("i:2589")
	check("a common item lists at most 40 creatures of its own", Creatures(cap) <= 40 + 5, true)
	check("...and says how many more", direct > 40 and RowWith(cap, "more creatures") ~= nil, true)

	-- a reference pool item: world drop
	local gem = ns.SearchPage("i:3944")
	check("ref pool: the item's page has a world drop section", RowWith(gem, "World drop") ~= nil, true)
	check("...naming how many creatures", RowWith(gem, "creatures can drop it") ~= nil, true)
	check("...and showing only the best few", Creatures(gem) <= 5, true)
	ItemCache[3944] = { name = "Test Gem", quality = 3 }
	ns.SearchReset()
	local gemEntry = Find(ns.Search({ "test", "gem" }), "i:3944")
	check("...the result row says world drop", gemEntry ~= nil and Plain(gemEntry.right) == "world drop", true)
	check("...with its name", gemEntry ~= nil and Plain(gemEntry.text) == "Test Gem", true)

	-- containers
	local mantle = ns.SearchPage("i:18704")
	check("page: contained in an object and an item", RowWith(mantle, "Test Chest") ~= nil and RowWith(mantle, "Test Tome") ~= nil, true)

	-- a creature: its loot
	local boss = Find(ns.Search({ "warlord" }), "c:6109")
	check("search: a creature name finds the creature", boss ~= nil, true)
	check("...with level, rank and zone", boss ~= nil and Plain(boss.right):find("L63 Boss Silithus Test", 1, true) ~= nil, true)
	local loot = ns.SearchPage("c:6109")
	check("creature page: titled with its name", loot.title, "Test Warlord")
	check("creature page: level, rank, zone and the classic note", Plain(loot.rows[1].note):find("L63 Boss  Silithus Test", 1, true) ~= nil and Plain(loot.rows[1].note):find("Classic drop data", 1, true) ~= nil, true)
	ItemCache[18704] = { name = "Test Mantle", quality = 4 }
	loot = ns.SearchPage("c:6109")
	local mantleRow = RowWith(loot, "Test Mantle")
	check("creature page: the sure drop is x1.0, with its tooltip item", mantleRow ~= nil and Plain(mantleRow.right) == "x1.0" and mantleRow.item == 18704 and mantleRow.key == "i:18704", true)
	check("creature page: quality colored name", mantleRow ~= nil and mantleRow.text:find("|cffa335ee", 1, true) == 1, true)
	local tome = RowWith(loot, "Test Tome")
	check("creature page: a percent drop, direct and pool chances added (5% direct)", tome ~= nil and (tonumber(Plain(tome.right):match("^([%d%.]+)%%$")) or 0) >= 5, true)
	local nItems = 0
	for _, r in ipairs(loot.rows) do
		if r.item then
			nItems = nItems + 1
		end
	end
	check("creature page: capped at 60 items, with a note", nItems <= 60 and (nItems < 60 or RowWith(loot, "more items") ~= nil), true)
	check("creature page: an unknown creature has no page", ns.SearchPage("c:99999999"), nil)

	-- zones
	check("search: a zone name finds the zone", Find(ns.Search({ "silithus" }), "z:1377") ~= nil, true)
	local zpage = ns.SearchPage("z:1377")
	check("zone page: titled with the zone", zpage.title, "Silithus Test")
	check("zone page: a boss, opening its loot", RowWith(zpage, "Test Warlord") ~= nil and RowWith(zpage, "Test Warlord").key == "c:6109", true)
	check("zone page: bosses have their own header", RowWith(zpage, "Bosses") ~= nil, true)

	-- your own loot (Kill Value's learned data) beside the baseline
	local clubBefore = {}
	for _, r in ipairs(ns.SearchPage("i:887").rows) do
		clubBefore[#clubBefore + 1] = Plain(r.text or r.note or r.header) .. "|" .. Plain(r.right)
	end
	check("learned: nothing learned, no row says 'seen by you'", RowWith(ns.SearchPage("i:887"), "seen by you"), nil)
	check("learned: a boar of your own is not found yet", Find(ns.Search({ "boar" }), "c:777001"), nil)
	ItemCache[777002] = { name = "Forever Tusk", quality = 2 }
	ItemCache[777003] = { name = "Worm Gland", quality = 1 }
	Units.mouseover = { name = "Glimmer Boar" }
	FKV.NoteUnit(777001, "mouseover")
	for i = 1, 4 do
		FKV.RecordCorpse(777001, "Creature-0-0-0-0-777001-0000000" .. i, 0, i <= 3 and { [777002] = 1 } or {})
	end
	for i = 1, 2 do
		FKV.RecordCorpse(3, "Creature-0-0-0-0-3-0000000" .. i, 0, { [777003] = 1 })
	end
	-- no SearchReset: the index notices that learned data moved
	local tusk = Find(ns.Search({ "tusk" }), "i:777002")
	check("learned: an item only your loot has shown is found", tusk ~= nil and Plain(tusk.right), "drops from 1")
	local boar = Find(ns.Search({ "glimmer" }), "c:777001")
	check("learned: a creature QuestieDB cannot name is found by the name its tooltip showed", boar ~= nil, true)
	local tuskPage = ns.SearchPage("i:777002")
	local boarRow = RowWith(tuskPage, "Glimmer Boar")
	check("learned item page: the boar is listed with its counts", boarRow ~= nil and Plain(boarRow.text):find("seen by you: 3 of 4 kills", 1, true) ~= nil, true)
	check("...at the tooltip's chance (3 of 4 kills, no baseline)", boarRow ~= nil and Plain(boarRow.right), "75%")
	check("...under its own header", RowWith(tuskPage, "Seen in your loot") ~= nil, true)
	local boarPage = ns.SearchPage("c:777001")
	check("learned creature page: titled with the learned name", boarPage ~= nil and boarPage.title, "Glimmer Boar")
	local tuskRow = RowWith(boarPage, "Forever Tusk")
	check("...its item row has the counts and the mark", tuskRow ~= nil and Plain(tuskRow.text):find("seen by you: 3 of 4 kills (not in classic data)", 1, true) ~= nil, true)
	check("...and the chance", tuskRow ~= nil and Plain(tuskRow.right), "75%")
	check("...the note says it is not classic data", RowWith(boarPage, "Not in the classic data and your own loot") ~= nil, true)
	local glandRow = RowWith(ns.SearchPage("c:3"), "Worm Gland")
	check("learned item on a baseline creature appears on its page", glandRow ~= nil and Plain(glandRow.text):find("seen by you: 2 of 2 kills (not in classic data)", 1, true) ~= nil, true)
	local clubRow = RowWith(ns.SearchPage("c:3"), "Test Club")
	check("a baseline row of that creature shows what you saw (0 of 2) and the blend (below the classic 10%)", clubRow ~= nil and Plain(clubRow.text):find("seen by you: 0 of 2 kills", 1, true) ~= nil and Plain(clubRow.right):find("^8%.%d%%$") ~= nil, true)
	check("...the same creature on the item's page, with the same chance", (function()
		local r = RowWith(ns.SearchPage("i:887"), "Test Worm")
		return r ~= nil and Plain(r.text):find("seen by you: 0 of 2 kills", 1, true) ~= nil and Plain(r.right):find("8%.%d%%") ~= nil
	end)(), true)
	local glandPage = ns.SearchPage("i:777003")
	check("a baseline creature is listed for an item only your loot has shown", RowWith(glandPage, "Test Worm") ~= nil and RowWith(glandPage, "Seen in your loot") ~= nil, true)
	local clubAfter = {}
	for _, r in ipairs(ns.SearchPage("i:887").rows) do
		clubAfter[#clubAfter + 1] = Plain(r.text or r.note or r.header) .. "|" .. Plain(r.right)
	end
	local others, afterSet = true, {}
	for _, b in ipairs(clubAfter) do
		afterSet[b] = true
	end
	for _, a in ipairs(clubBefore) do
		if not a:find("^Test Worm") and not afterSet[a] then
			others = false
		end
	end
	check("baseline rows of creatures you have no kills of are unchanged", others, true)
	check("a creature with no baseline and no name falls back to 'Creature <id>'", (function()
		FKV.RecordCorpse(777009, "Creature-0-0-0-0-777009-00000001", 0, { [777002] = 1 })
		return RowWith(ns.SearchPage("i:777002"), "Creature 777009") ~= nil
	end)(), true)
	FKV.AttachDB({})
	check("learned: erased data leaves the search (the index notices)", Find(ns.Search({ "tusk" }), "i:777002"), nil)

	-- without QuestieDB
	noQuestie()
	ns.SearchReset()
	ItemCache[2592] = { name = "Wool Cloth", quality = 1 }
	local ok, nofound = pcall(ns.Search, { "wool" })
	check("no QuestieDB: the search does not error", ok, true)
	check("...an item is still found by the client's name", ok and Find(nofound, "i:2592") ~= nil, true)
	check("...creatures cannot be found by name", #ns.Search({ "warlord" }), 0)
	local plain = ns.SearchPage("i:2592")
	check("...its page names creatures by number", RowWith(plain, "Creature 3") ~= nil, true)
	check("...and says what is missing", RowWith(plain, "Install QuestieDB for creature names and zones.") ~= nil, true)
	local plainLoot = ns.SearchPage("c:6109")
	check("...a creature page still shows its loot, and says what is missing", RowWith(plainLoot, "Install QuestieDB") ~= nil and RowWith(plainLoot, "Test Mantle") ~= nil, true)
	check("...no zone pages", ns.SearchPage("z:1377"), nil)
	ItemCache = {}
	LoadRequests = {}
	ns.SearchReset()
	check("no names at all: nothing found, no error", #ns.Search({ "wool" }), 0)
	ns.SearchPage("c:6109")
	check("...the names a page needs are asked of the server", next(ns.SearchWaiting()) ~= nil and #LoadRequests > 0, true)
	ItemCache[2592] = { name = "Wool Cloth", quality = 1 }
	check("...names the client lacked are found after a minute", #ns.Search({ "wool" }) == 0 and (function()
		Clock = Clock + 61
		return Find(ns.Search({ "wool" }), "i:2592") ~= nil
	end)(), true)

	-- the first search builds the index; the second keeps it (counted, not timed: a timing can flake, 0.58.1)
	ns.SearchReset()
	local b0 = ns.SearchBuilds()
	ns.Search({ "zz" })
	check("the first search builds the index", ns.SearchBuilds() - b0, 1)
	ns.Search({ "zz" })
	check("a second search keeps it (index kept)", ns.SearchBuilds() - b0, 1)

	-- /fkv search, the hub, and Kill Value off
	fresh()
	ns.SearchReset()
	fakeQuestie()
	local asked
	local realOpen = root.OpenSearch
	root.OpenSearch = function(text)
		asked = text
	end
	ns.Slash("search Wool Cloth")
	root.OpenSearch = realOpen
	check("/fkv search opens the search with its words", asked, "wool cloth")
	check("/fkv help lists search", has(capture(function()
		ns.Slash("help")
	end), "/fkv search"), true)

	root.OpenSearch("")
	local hub = root.HubFrame()
	local pane = hub.pane
	pane.box.GetText = function(self)
		return self.text
	end
	pane.SetText("wool cloth")
	local row
	for _, r in ipairs(pane.rows) do
		if r:IsShown() and r.entry and r.entry.key == "i:2592" then
			row = r
		end
	end
	check("the hub lists Wool Cloth", row ~= nil, true)
	if row then
		row.scripts.OnClick(row, "LeftButton")
	end
	check("a click opens its page, with Back", pane.page ~= nil and pane.page.key == "i:2592" and pane.list.back:IsShown(), true)
	root.SetEnabled(ns, false)
	pane.SetText("wool cloth")
	-- Loot Browser's search may still list the item from one of its tabs (0.61.0): none of the rows is Kill Value's.
	local kvRows = 0
	for _, e in ipairs(pane.results) do
		if e.F == ns then
			kvRows = kvRows + 1
		end
	end
	check("Kill Value off: none of its rows, and the search says it is off", kvRows == 0 and tostring(pane.emptyText):find("Kill Value is off", 1, true) ~= nil, true)
	root.SetEnabled(ns, true)
	pane.SetText("")
	hub:Hide()
	noQuestie()
	ns.SearchReset()
	fresh()
end

realPrint(("\n%d checks, %d failed"):format(count, failures))
if failures > 0 then
	error(failures .. " check(s) failed")
end
