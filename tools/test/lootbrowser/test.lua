-- Loot Browser behavior checks. Runs after stubs.lua and the whole bundle.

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
local function find(list, key)
	for _, e in ipairs(list or {}) do
		if e.key == key then
			return e
		end
	end
end
local function plain(s)
	return (tostring(s):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""))
end

local root = __ns
local ns = root.features.lootbrowser

-- ---------------------------------------------------------------- lifecycle
FireEvent("ADDON_LOADED", "KroolWorldForever")
check("feature slice created", type(KroolWorldForeverDB.features.lootbrowser), "table")
capture(function()
	FireEvent("PLAYER_LOGIN")
end)
check("enabled after login", ns.enabled, true)
check("slash registered", type(SlashCmdList.KROOLWORLDFOREVER_LOOTBROWSER), "function")
check("/kwloot alias", SLASH_KROOLWORLDFOREVER_LOOTBROWSER1, "/kwloot")

-- A stand-in catalog tab (Catalog.lua's contract), there before the window is first built so it gets a tab.
ns.TabData.zztest = {
	build = "test",
	label = "Test Tab",
	title = "Test Groups",
	col = "Cost",
	colTip = "What it costs.",
	search = "Search the test tab",
	note = "Test note.",
	credits = { "Test credit." },
	groups = {
		{ head = "First Part" },
		{ name = "Alpha Group", right = "1-60", tip = "Alpha tip.", lists = {
			{ head = "Armor" },
			{ name = "Honored", tip = "Sold by Someone.", items = "7230:12g,2874:3g:a,3637::h" },
			{ name = "Exalted", right = "late", items = "5193:1g" },
			{ name = "Horde Only", items = "3637::h" },
			{ name = "Later", items = "10399:2:x" },
		} },
		{ name = "Beta Group", lists = { { name = "Only List", items = "10399:5" } } },
		{ head = "Second Part" },
		{ name = "Horde Group", right = "1", lists = { { name = "Warsong", items = "3637::h" } } },
		{ name = "Mixed Group", right = "2", lists = {
			{ name = "Friendly", items = "7230:1" },
			{ name = "Exalted", items = "7230:2,3637::h" },
		} },
		{ name = "Gamma Group", closed = true, tip = "Shut for now.", lists = { { name = "Shut List", items = "5193:3" } } },
	},
	items = { [5193] = "2Cape of the Brotherhood" },
	tips = { [7230] = "Costs 12 gold.\nNeeds Honored." },
}

-- ---------------------------------------------------------------- shipped data sentinels
do
	local D = ns.Data
	check("Data.lua loaded", type(D), "table")
	check("data names its build", D.build:match("^%d+%.%d+%.%d+%.%d+$") ~= nil, true)
	check("20+ dungeons and raids", #D.instances >= 20, true)
	check("Forever's nine added dungeons are instances, with bosses", ns.Instance(2959) ~= nil and ns.Instance(3001) ~= nil and #D.instances >= 32, true)
	local dm = ns.Instance(36)
	check("Deadmines present", dm and dm.name, "Deadmines")
	check("Deadmines levels", ns.Levels(dm), "17-26")
	check("Deadmines first boss is Rhahk'Zor", dm.list[1].name, "Rhahk'Zor")
		check("a boss carries its stable id", dm.list[1].id, 644)
	check("Sneed's Shredder has its own entry, before Sneed", dm.list[2].name .. "|" .. dm.list[3].name, "Sneed's Shredder|Sneed")
	check("Deadmines last boss is Edwin VanCleef", dm.list[8].name, "Edwin VanCleef")
	local smite = dm.list[5]
	check("Mr. Smite is the 5th", smite.name, "Mr. Smite")
	local hammer
	for _, e in ipairs(ns.Loot(smite)) do
		if e.id == 7230 then
			hammer = e
		end
	end
	check("Mr. Smite drops Smite's Mighty Hammer", hammer ~= nil, true)
	check("at 24% a kill (measured in Forever, over Classic's 20%)", hammer and hammer.pct, 24)
		check("...flagged measured over 50 kills", hammer and hammer.measured and hammer.kills, 50)
	check("its name and quality come with the data", select(1, ns.Item(7230)), "Smite's Mighty Hammer")
	check("rare quality, from classic-db (the client table lacks it)", select(2, ns.Item(7230)), 3)
	do -- another client language: the game's name once it has the item, the data's until then
		local savedName, savedQ, savedReq = C_Item.GetItemNameByID, C_Item.GetItemQualityByID, C_Item.RequestLoadItemDataByID
		local cache, asked = {}, {}
		C_Item.GetItemNameByID = function(id)
			return cache[id]
		end
		C_Item.GetItemQualityByID = function()
			return 2
		end
		C_Item.RequestLoadItemDataByID = function(id)
			asked[id] = true
		end
		cache[7230] = "Schmiedehammer des Schmiedes"
		check("enUS: the data's name even when the game has one", ns.Item(7230), "Smite's Mighty Hammer")
		TestLocale = "deDE"
		local name, q = ns.Item(7230)
		check("deDE: the game's name", name, "Schmiedehammer des Schmiedes")
		check("deDE: the data's quality still", q, 3)
		check("deDE: search sees the game's name", ns.Colored(7230):find("Schmiedehammer", 1, true) ~= nil, true)
		cache[7230] = nil
		check("deDE: not cached yet: the data's name", ns.Item(7230), "Smite's Mighty Hammer")
		TestLocale = "enGB"
		cache[7230] = "Schmiedehammer des Schmiedes"
		check("enGB: the data's name", ns.Item(7230), "Smite's Mighty Hammer")
		TestLocale = "enUS"
		C_Item.GetItemNameByID, C_Item.GetItemQualityByID, C_Item.RequestLoadItemDataByID = savedName, savedQ, savedReq
	end
	check("colored blue", ns.Colored(7230), "|cff0070ddSmite's Mighty Hammer|r")
	local mc = ns.Instance(409)
	check("Molten Core is a raid", mc and mc.raid, true)
	local rag
	for _, s in ipairs(mc.list) do
		if s.name == "Ragnaros" then
			rag = s
		end
	end
	check("Ragnaros has loot", rag ~= nil and #ns.Loot(rag) > 5, true)
	local trash = dm.list[#dm.list]
	check("trash comes last", trash.kind, "trash")
	check("trash named for the instance", ns.SourceName(dm, trash), "Trash in Deadmines")
	check("levels are the Forever client's (Blackrock Spire 55-60, classic-db 55+)", ns.Levels(ns.Instance(229)), "55-60")
	check("...Razorfen Kraul 29-38 (classic-db 24-40)", ns.Levels(ns.Instance(47)), "29-38")
	check("a raid at one level reads that level", ns.Levels(ns.Instance(409)), "60")
	check("Molten Core is closed (Forever has not opened it)", mc.closed, true)
	check("Onyxia's Lair is open", ns.Instance(249).closed, nil)
	check("newer: Forever's raids with no loot here", table.concat(D.newer, "|"), "The Barrow Deeps|Hyjal Summit")
	local bosses, rares = ns.Counts(dm)
	check("counts leave the trash out", bosses + rares, #dm.list - 1)
	check("no player-facing text names cmangos", (ns.description .. ns.NOTE):lower():find("cmangos", 1, true), nil)
	check("no hub assumed in the description", ns.description:lower():find("hub", 1, true), nil)
	check("options: Show Trash Drops", ns.options[1].label, "Show Trash Drops")
	check("options: Hide Unlikely Drops is a choice of three", #ns.options[2].choices, 3)
	check("options: Hide Unlikely Drops starts off", ns.options[2].default, "0")
		check("options: Show Both Factions' Items, off", ns.options[3].label == "Show Both Factions' Items" and ns.options[3].default, false)
		check("options: Show World Drops On Bosses, off", ns.options[4].label == "Show World Drops On Bosses" and ns.options[4].default, false)
		for i = 1, 4 do
			check("option " .. i .. " has a tooltip", type(ns.options[i].tooltip) == "string" and #ns.options[i].tooltip > 20, true)
		end
	-- The fix pass of 2026-12-09: what ForeverDB and ATT may add, and where named creatures' drops go.
	local function drop(map, id, item)
		local inst = ns.Instance(map)
		local n = inst and ns.SourceByKey(inst, id)
		for _, e in ipairs(n and ns.Loot(inst.list[n]) or {}) do
			if e.id == item then
				return e
			end
		end
	end
	check("Buzzer Blade is the Shredder's, not Deadmines trash", drop(36, 642, 2169) ~= nil and drop(36, "trash", 2169) == nil, true)
	check("Pusillin's recipe is on Pusillin, not Dire Maul trash", drop(429, 14354, 18267) ~= nil and drop(429, "trash", 18267) == nil, true)
	check("Scorn (Scourge Invasion only) is not listed", ns.SourceByKey(ns.Instance(189), 14693), nil)
	check("Draconic for Dummies: a quest-in-log drop on Onyxia", drop(249, 10184, 21108) and drop(249, 10184, 21108).quest, true)
	check("ATT's addition inside the Ring of Law: Savage Gladiator Shoulders on Grizzle", drop(230, 9028, 277117) and drop(230, 9028, 277117).new, true)
	check("ATT's trash addition: Pattern: Red Dragonscale Leggings in Stratholme Trash", drop(329, "trash", 252937) and drop(329, "trash", 252937).new, true)
	check("a loose ATT creature in a new dungeon: Deathless Marrow", drop(2970, 260202, 274606) ~= nil, true)
	check("a common boss drop reaches each boss: Linken's Boots on Zul'Alai", drop(2970, 258905, 271718) ~= nil, true)
	local fewKills, scourge = 0, 0
	for _, inst in ipairs(D.instances) do
		for _, s in ipairs(inst.list) do
			for _, e in ipairs(ns.Loot(s)) do
				fewKills = fewKills + ((e.measured and e.kills < 10) and 1 or 0)
				scourge = scourge + ((e.id == 12840 or e.id == 12841 or e.id == 12843) and 1 or 0)
			end
		end
	end
	check("no measured rate rests on under 10 looted kills", fewKills, 0)
	check("no Scourgestone on any list (Argent Dawn Commission only)", scourge, 0)
end

-- ---------------------------------------------------------------- new data sentinels
do
	local function src(map, id)
		local inst = ns.Instance(map)
		local n = inst and ns.SourceByKey(inst, id)
		return n and inst.list[n], inst
	end
	local function has(src, item)
		for _, e in ipairs(src and ns.Loot(src) or {}) do
			if e.id == item then
				return e
			end
		end
	end
	local sfkZone = src(33, "zone")
	check("Shadowfang Keep's Zone Drops include Shadowfang", has(sfkZone, 1482) ~= nil, true)
	check("...and the list is a zone list", sfkZone and sfkZone.kind, "zone")
	check("Rethilgore is listed in Shadowfang Keep", src(33, 3914) ~= nil, true)
	check("Mograine is in Scarlet Monastery with the Aegis", has(src(189, 3976), 7726) ~= nil, true)
	-- Quest drops (owner, 2026-12-09: "the unsent letter doesnt understand it always drops if you need it").
	local letter = has(src(36, 639), 2874)
	check("An Unsent Letter: Classic's 100%, not the measured rate", letter and letter.pct, 100)
	check("...starts a quest, Alliance only, not measured", letter and letter.starts and letter.faction == "Alliance" and not letter.measured, true)
	check("...the chance reads with the need mark", letter and ns.ChanceText(letter), "|cffffd100!|r |cffffd100100%|r")
	local head = has(src(36, 639), 3637)
	check("Head of VanCleef: a quest drop at 100%, not a Forever addition", head and head.quest and not head.new and head.pct, 100)
	local lines = {}
	for _, l in ipairs(letter and ns.FlagLines(letter) or {}) do
		lines[#lines + 1] = l[1]
	end
	check("the tooltip names the quest it starts", table.concat(lines, "|"):find("Starts the quest The Unsent Letter", 1, true) ~= nil, true)
	lines = {}
	for _, l in ipairs(head and ns.FlagLines(head) or {}) do
		lines[#lines + 1] = l[1]
	end
	check("a quest drop says it needs the quest", table.concat(lines, "|"):find("only while you are on it", 1, true) ~= nil, true)
	local seenBad = false
	for _, inst in ipairs(ns.Data.instances) do
		for _, s in ipairs(inst.list) do
			for _, e in ipairs(ns.Loot(s)) do
				local name = ns.Item(e.id)
				if e.id == 22206 or e.id == 21524 or e.id == 21525 or name:find("Bouquet of Red Roses", 1, true) or name:find("Winter Hat", 1, true) then
					seenBad = true
				end
			end
		end
	end
	check("no Bouquet of Red Roses or Winter hats anywhere (event drops)", seenBad, false)
	local ony = src(249, 10184)
	check("Head of Onyxia, Horde version: Horde only", has(ony, 18422) and has(ony, 18422).faction, "Horde")
	check("Head of Onyxia, Alliance version: Alliance only", has(ony, 18423) and has(ony, 18423).faction, "Alliance")
	-- Forever's launch raids (0.66.1): their bosses have no damage, Bleed or Poison immunity (Forever's developers),
	-- and Onyxia none to Taunt; crowd control stays. A raid Forever has not opened keeps VMaNGOS's letters.
	check("Onyxia: no Fire or Taunt immunity, crowd control kept (0.66.1)", ony and ony.imm, "TFRWZLKXDPSIMNHOC")
	local rag = src(409, 11502)
	check("...Ragnaros, not open yet, keeps VMaNGOS's Fire and Bleed", rag and rag.imm and rag.imm:find("f", 1, true) and rag.imm:find("B", 1, true) and true, true)
	check("Gahz'rilla is spelled right", src(209, 7273) and src(209, 7273).name, "Gahz'rilla")
	local wings, nWings = {}, 0
	for _, s in ipairs(ns.Instance(429).list) do
		if s.wing and not wings[s.wing] then
			wings[s.wing], nWings = true, nWings + 1
		end
	end
	check("Dire Maul is in three wings", nWings, 3)
	local theradras = src(349, 12201)
	check("Theradras' random greens are tagged world drops", has(theradras, 7517) and has(theradras, 7517).world, true)
	check("...her own loot is not", has(theradras, 17714) and has(theradras, 17714).world, false)
	local rag = src(409, 11502)
	local legs = has(rag, 16901)
	check("a reference rolled twice: 1 - (1 - 1/9)^2 = 21%, not 11%", legs ~= nil and math.abs(legs.pct - 20.99) < 0.1, true)
	local dal = ns.Instance(2959)
	local bossesWithLoot = 0
	for _, s in ipairs(dal.list) do
		if s.kind == "boss" and #ns.Loot(s) > 0 then
			bossesWithLoot = bossesWithLoot + 1
		end
	end
	check("City of Dalaran has bosses with items", bossesWithLoot >= 3, true)
	check("Gordok Tribute has loot (an instance script's condition passes)", #ns.Loot(src(429, "go179564")) > 5, true)
	local function notes(map)
		local n = 0
		for _, s in ipairs(ns.Instance(map).list) do
			n = n + (s.note == "One of these each run." and 1 or 0)
		end
		return n
	end
	check("Ring of Law's six are marked one each run", notes(230), 6)
	check("Edge of Madness's four are marked one each run", notes(309), 4)
	local unique, parsed = true, true
	for _, inst in ipairs(ns.Data.instances) do
		local seen = {}
		for _, s in ipairs(inst.list) do
			unique = unique and s.id ~= nil and not seen[tostring(s.id)]
			seen[tostring(s.id)] = true
			local _, commas = tostring(s.loot):gsub(",", "")
			parsed = parsed and #ns.Loot(s) == (s.loot == "" and 0 or commas + 1) -- a boss with no known drops keeps its empty list
		end
	end
	check("every source has a stable id, unique in its instance", unique, true)
	check("every loot string parses whole", parsed, true)
	local hasWorld, hasUnknown, hasSeen, hasNew = false, false, false, false
	for _, inst in ipairs(ns.Data.instances) do
		for _, s in ipairs(inst.list) do
			for _, e in ipairs(ns.Loot(s)) do
				hasWorld = hasWorld or e.world
				hasUnknown = hasUnknown or e.unknown
				hasSeen = hasSeen or e.seen
				hasNew = hasNew or e.new
			end
		end
	end
	check("flags parse: world, unknown, seen and new", hasWorld and hasUnknown and hasSeen and hasNew, true)
	-- Drop Tables' counts and the drops that are gone (0.69.0, owner's OK 2026-12-22).
	local deep, sure = 0, nil
	for _, e in ipairs(ns.Loot(src(289, 10508))) do -- Ras Frostwhisper, Scholomance
		deep = math.max(deep, e.measured and e.kills or 0)
	end
	check("Ras Frostwhisper's rates rest on Drop Tables' larger count", deep >= 60, true)
	for _, e in ipairs(ns.Loot(src(289, 10508))) do
		if ns.Item(e.id) == "Lich's Index Finger" then
			sure = e
		end
	end
	check("...but a sure drop stays 100%: its party windows miss some", sure and sure.pct, 100)
	local GONE = { [22525] = true, [22526] = true, [22527] = true, [22528] = true, [22529] = true, [24101] = true, [24102] = true, [23320] = true, [22897] = true }
	local left, formula = 0, false
	for _, inst in ipairs(ns.Data.instances) do
		for _, s in ipairs(inst.list) do
			for _, e in ipairs(ns.Loot(s)) do
				left = left + ((GONE[e.id] and not inst.closed) and 1 or 0)
				formula = formula or e.id == 16250
			end
		end
	end
	check("Classic drops nobody has seen in Forever are on no open list", left, 0)
	check("...Superior Striking, seen by nine players, still is", formula, true)
	-- Classic drops only classic-db lists, that nobody saw (tools/killvalue-data/checked.js; owner, 2026-12-27: "if its
	-- not there dont show it"). VMaNGOS and ForeverDB both have the formula on Spirestone Warlord, not on the bosses.
	local onBoss = 0
	for _, s in ipairs(ns.Instance(229).list) do
		onBoss = onBoss + ((s.kind ~= "trash" and has(s, 16250)) and 1 or 0)
	end
	check("Superior Striking is on no Blackrock Spire boss or rare", onBoss, 0)
	check("...it is Trash loot there", has(src(229, "trash"), 16250) and true, true)
	check("Pet Bombling is not Thermaplugg's: an engineer's gift holds it", has(src(90, 7800), 11828), nil)
	check("...his own loot stays", has(src(90, 7800), 9492) and true, true)
	check("a drop players saw stays: Mooncloth Bag on Ras Frostwhisper", has(src(289, 10508), 14499) and has(src(289, 10508), 14499).measured, true)
	check("a drop from the dungeon's chest stays: Jarien's Legplates of Vigilance", has(src(329, 16101), 22327) and true, true)
	local newRates = 0
	for _, map in ipairs({ 2994, 2974, 2970, 3039, 3001 }) do -- the five new dungeons ForeverDB has no rates for
		for _, s in ipairs(ns.Instance(map).list) do
			for _, e in ipairs(ns.Loot(s)) do
				newRates = newRates + (e.measured and 1 or 0)
			end
		end
	end
	check("the five new dungeons ForeverDB has no rates for have some", newRates > 50, true)
end

-- ---------------------------------------------------------------- helpers
check("chance over 10", ns.Chance(20), "20%")
check("chance under 10", ns.Chance(5.5), "5.5%")
check("small chance", ns.Chance(0.04), "0.04%")
check("whole chance under 10", ns.Chance(3), "3%")
do
	local list = ns.Instances()
	local sawRaid, order = false, true
	for _, i in ipairs(list) do
		if i.raid then
			sawRaid = true
		elseif sawRaid then
			order = false
		end
	end
	check("dungeons before raids", order and sawRaid, true)
	check("lowest dungeon first", list[1].min <= list[2].min, true)
end

-- ---------------------------------------------------------------- search
do
	local kv = root.features.killvalue
	check("Kill Value is on in this suite", kv.enabled and not kv.embedded, true)
	local found = ns.Search({ "smite" })
	check("boss found by name", find(found, "b:36:646") ~= nil, true)
	check("boss entry carries Kill Value's skull", find(found, "b:36:646").icon, "Interface\\Icons\\INV_Misc_Bone_HumanSkull_01")
	check("with Kill Value on, items are left to it", find(found, "i:7230"), nil)
	local inst = find(ns.Search({ "deadmines" }), "m:36")
	check("instance found by name", inst ~= nil, true)
	check("instance entry has the map icon", inst.icon, "Interface\\Icons\\INV_Misc_Map_01")
	local dm = ns.Instance(36)
	local bosses, rares = ns.Counts(dm)
	check("instance tip: Dungeon and its levels", inst.tip[2][1], "Dungeon, levels 17-26")
	check("instance tip counts the bosses, not the trash", inst.tip[2][2]:sub(1, #tostring(bosses) + 7), ("%d bosses"):format(bosses))
	check("words all count", #ns.Search({ "smite", "nothingsuch" }), 0)

	kv.enabled = false
	found = ns.Search({ "smite" })
	check("item found by name", find(found, "i:7230") ~= nil, true)
	check("item row says where", plain(find(found, "i:7230").right), "Mr. Smite")
	kv.enabled = true

	local page = ns.SearchPage("i:7230")
	check("item page", page and plain(page.title), "Smite's Mighty Hammer")
	check("item page lists the boss", find(page.rows, "b:36:646") ~= nil, true)
	check("with its chance and instance", plain(find(page.rows, "b:36:646").right), "24%*, Deadmines")
	check("the chance is gold", find(page.rows, "b:36:646").right:find("|cffffd100", 1, true) ~= nil, true)

	page = ns.SearchPage("b:36:646")
	check("boss page", page and plain(page.title), "Mr. Smite, Deadmines")
	check("boss page lists the hammer at 24%, starred as measured", find(page.rows, "i:7230") and plain(find(page.rows, "i:7230").right), "24%*")
	check("boss page notes the data", page.rows[#page.rows].note ~= nil, true)

	page = ns.SearchPage("m:36")
	check("instance page", page and plain(page.title), "Deadmines 17-26")
	check("instance page starts with Open in Loot Browser", page.rows[1].text == "Open in Loot Browser" and type(page.rows[1].open), "function")
	check("...then the bosses", page.rows[2].header, "Bosses")
	check("instance page lists Mr. Smite", find(page.rows, "b:36:646") ~= nil, true)
	local trashRow = find(page.rows, "b:36:trash")
	check("instance page: the trash row is Trash Drops", trashRow and trashRow.text, "Trash Drops")
	local heads = 0
	for _, r in ipairs(page.rows) do
		heads = heads + (r.header == "Trash" and 1 or 0)
	end
	check("instance page: no header over the single trash row", heads, 0)
	check("unknown page", ns.SearchPage("b:1:1"), nil)

	page = ns.SearchPage("b:36:trash")
	check("trash page names the instance once", plain(page.title), "Trash, Deadmines")

	-- A boss's own drops (1% or more) first, then Rare Extras (world drops are an option: Dextren Ward's Lesser Moonstone is one).
	local stock = ns.Instance(34)
	page = ns.SearchPage("b:34:1666")
	check("boss page: Open in Loot Browser, what it is immune to, then its own drops", page.rows[1].text == "Open in Loot Browser" and page.rows[3].key, "i:273808")
	check("...Kam Deepfury: fear and horror (0.66.0)", page.rows[2].note, "|cffff8040Immune:|r Fear  Horror")
	page = ns.SearchPage("b:34:1663")
	check("boss page: a world drop is left out by default", find(page.rows, "i:1705"), nil)
	check("boss page: no Rare Extras without it", #page.rows == 0 or (function()
		for _, r in ipairs(page.rows) do
			if r.header then
				return false
			end
		end
		return true
	end)(), true)
	ns.db.world = true
	page = ns.SearchPage("b:34:1663")
	check("...and there with Show World Drops", find(page.rows, "i:1705") ~= nil, true)
	local hdr
	for i, r in ipairs(page.rows) do
		if r.header == "Rare Extras" then
			hdr = i
		end
	end
	check("boss page: with Show World Drops, the Rare Extras header", hdr ~= nil, true)
	local last = 101
	local ordered = hdr ~= nil
	for i = (hdr or 0) + 1, #page.rows - 1 do
		local pct = tonumber(plain(page.rows[i].right):match("[%d%.]+"))
		ordered = ordered and pct < 1 and pct <= last
		last = pct
	end
	check("boss page: extras are under 1% and likeliest first", ordered, true)
	ns.db.world = nil
end

-- ---------------------------------------------------------------- window
do
	-- First open, nothing saved: where you are, else the first dungeon for your level, else the first.
	local function reopen()
		capture(function()
			SlashCmdList.KROOLWORLDFOREVER_LOOTBROWSER("")
		end)
	end
	local firstMap = ns.Instances()[1].map
	Units.player = { level = 20 }
	ns.db.map = nil
	reopen()
	local f = ns.WindowFrame()
	check("window opens", f and f:IsShown(), true)
	check("first open: the first dungeon for your level", ns.db.map, 3065)
	f:Hide()
	InstanceMapID, ns.db.map = 36, nil
	reopen()
	check("first open inside an instance: that instance", ns.db.map, 36)
	f:Hide()
	InstanceMapID, ns.db.map = Secret(), nil
	reopen()
	check("a secret instance id is ignored", ns.db.map, 3065)
	f:Hide()
	InstanceMapID, Units.player.level, ns.db.map = 0, 5, nil
	reopen()
	check("first open below every dungeon: the first", ns.db.map, firstMap)
	f:Hide()
	Units.player.level, ns.db.map = 70, nil
	reopen()
	check("a level past every dungeon: the first", ns.db.map, firstMap)
	ns.db.map, ns.db.src, ns.db.npc, ns.db.name = nil, nil, nil, nil
	check("status with nothing chosen is the count", plain(ns.HubStatus()), #ns.Data.instances .. " dungeons and raids")
	InstanceMapID = 36
	check("status inside an instance", plain(ns.HubStatus()), "Here: Deadmines")
	check("status is grey", ns.HubStatus():sub(1, 10), "|cffaaaaaa")
	InstanceMapID = 0

	-- Where a line sits in the tooltip (other features' item lines may come before ours).
	local function tipAt(text)
		for i, l in ipairs(GameTooltip.left) do
			if l == text then
				return i
			end
		end
	end
	-- A boss's row in the middle pane ("5. Mr. Smite"), whatever its number.
	local function bossRow(pane, name)
		for _, r in ipairs(pane.rows) do
			if r.shown and plain(r.text.text):match("^%d+%. (.+)$") == name then
				return r
			end
		end
	end
	local function rowWith(pane, text)
		for _, r in ipairs(pane.rows) do
			if r.shown and plain(r.text.text) == text then
				return r
			end
		end
	end
	local function rowsOf(pane)
		local out = {}
		for _, r in ipairs(pane.rows) do
			if r.shown then
				out[#out + 1] = r
			end
		end
		return out
	end
	local function headsOf(pane)
		local out = {}
		for _, h in ipairs(pane.heads) do
			if h.shown then
				out[#out + 1] = h.text
			end
		end
		return out
	end
	local function has(list, v)
		for _, x in ipairs(list) do
			if x == v then
				return true
			end
		end
		return false
	end
	check("instances listed", rowWith(f.left, "Deadmines") ~= nil, true)
	check("Forever's added dungeons are listed with the rest", rowWith(f.left, "City of Dalaran") ~= nil, true)
	check("the raids Forever added with no loot yet are under Added in Forever", has(headsOf(f.left), "Added in Forever") and rowWith(f.left, "The Barrow Deeps") ~= nil, true)
	-- Raids Forever has not opened sit last, under Not Open Yet, dimmed.
	local closedHead, mcRow
	for _, h in ipairs(f.left.heads) do
		if h.shown and h.text == ns.CLOSED_HEAD then
			closedHead = h
		end
	end
	mcRow = rowWith(f.left, "Molten Core")
	check("Molten Core is under Not Open Yet", tostring(closedHead ~= nil) .. "|" .. tostring(mcRow ~= nil), "true|true")
	local lastOpen, firstClosed = 0, math.huge
	for i, inst in ipairs(ns.Instances()) do
		if inst.closed then
			firstClosed = math.min(firstClosed, i)
		else
			lastOpen = i
		end
	end
	check("...and every closed raid sorts after every open one", lastOpen < firstClosed and firstClosed < math.huge, true)
	-- A fake dungeon with no loot yet (Data.newer is empty now: the nine dungeons have their own lists).
	ns.Data.newer = { "Fake Dungeon" }
	ns.RefreshWindow()
	check("Data.newer still lists a dungeon without loot", rowWith(f.left, "Fake Dungeon") ~= nil, true)
	check("left title", f.left.title.text, "Dungeons and Raids")
	check("section header: Added in Forever", has(headsOf(f.left), "Added in Forever"), true)
	check("headers use the normal font", f.left.heads[1].template, "GameFontNormal")
	check("rows with no icon start at the left edge", rowWith(f.left, "Deadmines").text.points[1][2], 6)
	check("every other row is striped", rowsOf(f.left)[1].stripe.shown == false and rowsOf(f.left)[2].stripe.shown == true, true)
	check("left right column is 40 wide", rowWith(f.left, "Deadmines").right.width, 40)
	check("panes start below the portrait", f.left.points[1][3] <= -70, true)

	-- Instance tooltip: name, Dungeon or Raid, levels, bosses.
	GameTooltip:Reset()
	local dmRow = rowWith(f.left, "Deadmines")
	dmRow.scripts.OnEnter(dmRow)
	check("instance tip: name", TooltipLog[#TooltipLog], "text:Deadmines")
	check("instance tip: kind and levels", GameTooltip.left[1], "Dungeon, levels 17-26")
	check("instance tip: bosses", GameTooltip.left[2]:find("bosses", 1, true) ~= nil, true)

	dmRow.scripts.OnClick(dmRow, "LeftButton")
	check("choosing an instance remembers it", ns.db.map, 36)
	check("its bosses are numbered", rowWith(f.mid, "1. Rhahk'Zor") ~= nil, true)
	check("the middle title names the instance", plain(f.mid.title.text):find("Deadmines", 1, true) ~= nil, true)
	check("middle right column is 44 wide", rowWith(f.mid, "1. Rhahk'Zor").right.width, 44)
	local smite = bossRow(f.mid, "Mr. Smite")
	check("its bosses listed", smite ~= nil, true)
	local dm = ns.Instance(36)
	local n = #ns.WindowLoot(dm.list[ns.SourceIndex(dm, 646)])
	check("middle right column reads 'N items'", plain(smite.right.text), n .. " items")
	check("trash is one row under the last section", rowWith(f.mid, "Trash Drops") ~= nil and not has(headsOf(f.mid), "Trash"), true)
	check("bosses sit under Bosses", has(headsOf(f.mid), "Bosses"), true)

	f.mid.scroll.vscroll, f.right.scroll.vscroll = 50, 50
	smite.scripts.OnClick(smite, "LeftButton")
	check("choosing a boss remembers its stable id", ns.db.src, dm.list[ns.SourceIndex(dm, 646)].id)
	check("...and drops what older versions saved", ns.db.npc == nil and ns.db.name == nil, true)
	check("a new boss sends the right pane to the top", f.right.scroll.vscroll, 0)
	check("...and leaves the middle one", f.mid.scroll.vscroll, 50)
	local hammer = rowWith(f.right, "Smite's Mighty Hammer")
	check("its loot listed", hammer ~= nil, true)
	check("with the chance, in gold", hammer and hammer.right.text, "|cffffd100" .. "24%" .. "|r" .. "|cff3ddc84*|r")
	check("right column is 54 wide", hammer.right.width, 54)
	check("right pane's width is what the window leaves", f.right.width + 34, 880 - 200 - 210 - 36)
	check("no slot for a plain item", hammer.sub.shown, false)

	-- Slot and type, owned mark, tooltip.
	ItemCache[7230] = { name = "Smite's Mighty Hammer", quality = 3, equip = "INVTYPE_WEAPON", subtype = "Mace" }
	Owned[7230] = true
	ns.RefreshWindow()
	hammer = rowWith(f.right, "Smite's Mighty Hammer")
	check("slot and type, dim, beside the name", hammer.sub.text, "One-Hand, Mace")
	check("an owned item gets the check mark", hammer.right.text:find("common-icon-checkmark", 1, true) ~= nil, true)
	GameTooltip:Reset()
	hammer.scripts.OnEnter(hammer)
	check("hover shows the item's tooltip", TooltipLog[#TooltipLog], "item:7230")
	local at = tipAt("Mr. Smite: 24% per kill")
	check("tooltip: the boss and its chance, after a blank line", at and GameTooltip.left[at - 1], " ")
	check("tooltip: measured in Forever, with its kills", GameTooltip.left[at + 1], "Measured in Forever: 50 kills.")
	check("tooltip: you have it", GameTooltip.left[at + 2], "You have this.")
	check("tooltip: the click hint", GameTooltip.left[at + 3], "Shift-click to link, Ctrl-click to try it on")
	check("tooltip: the wishlist hint", GameTooltip.left[at + 4], "Alt-click to add it to your wishlist")
	check("tooltip: our lines are last", #GameTooltip.left, at + 4)
	-- Item Tooltip Width (0.67.0): an item row's tooltip is at least that wide, and the width goes back after.
	check("an item's tooltip is drawn Item Tooltip Width wide (360 by default)", GameTooltip:GetMinimumWidth(), 360)
	hammer.scripts.OnLeave(hammer)
	check("...and back to 0 when the row is left", GameTooltip:GetMinimumWidth(), 0)
	root.SetOption(ns, "tipWidth", 520)
	hammer.scripts.OnEnter(hammer)
	check("...wider when the option says so", GameTooltip:GetMinimumWidth(), 520)
	GameTooltip:Hide()
	check("...back to 0 when the tooltip hides without the row being left", GameTooltip:GetMinimumWidth(), 0)
	ns.db.tipWidth = 9999
	check("...kept in the option's range", ns.TipWidth(), 640)
	root.SetOption(ns, "tipWidth", 360)
	Owned[7230], Worn[7230] = nil, true
	ns.RefreshWindow()
	check("a worn item counts as owned", rowWith(f.right, "Smite's Mighty Hammer").right.text:find("common-icon-checkmark", 1, true) ~= nil, true)
	Worn[7230] = nil
	ns.RefreshWindow()
	hammer = rowWith(f.right, "Smite's Mighty Hammer")
	check("not owned: no check mark", hammer.right.text:find("checkmark", 1, true), nil)
	ItemCache[99001] = { equip = "INVTYPE_FINGER", subtype = "Miscellaneous" }
	check("a ring is just its slot", ns.Slot(99001), "Finger")
	ItemCache[99002] = { equip = "INVTYPE_HEAD", subtype = "Plate" }
	check("head, plate", ns.Slot(99002), "Head, Plate")

	-- A click: linked when the client has the item, else it asks for it and says so.
	ItemCache[7230] = { name = "Smite's Mighty Hammer", quality = 2 }
	local clicks = #ModifiedClicks
	hammer.scripts.OnClick(hammer, "LeftButton")
	check("a plain click on Dungeons does nothing", #ModifiedClicks, clicks)
	ShiftDown = true
	hammer.scripts.OnClick(hammer, "LeftButton")
	check("a shift-click goes to the game's modified click", ModifiedClicks[#ModifiedClicks], "link")
	ItemCache[7230] = nil
	hammer.scripts.OnClick(hammer, "LeftButton")
	check("an uncached item is requested", LoadRequests[#LoadRequests], 7230)
	local toast = root.UI.ToastOf(f)
	check("...and the player is told to click again", toast and toast.text.text, "Loading the item: click again")
	check("...as a warning", toast and toast.kind, "warn")
	ShiftDown = false

	-- A tooltip error stays in the log: it never reaches the client.
	hammer.onEnter = function()
		error("tooltip boom")
	end
	local okHover = pcall(hammer.scripts.OnEnter, hammer)
	local logged
	for _, e in ipairs(KroolWorldForeverDB.errors or {}) do
		logged = logged or (e.feature == "lootbrowser" and e.where == "tooltip")
	end
	check("a tooltip error is logged, not raised", okHover and logged, true)

	check("Deadmines row selected", rowWith(f.left, "Deadmines").sel.shown, true)
	check("other rows not selected", rowWith(f.left, "Molten Core").sel.shown, false)

	-- Order: own drops (1% or more) first, then Rare Extras (a world drop shows only with its option).
	local stock = ns.Instance(34)
	local ward = ns.SourceByKey(stock, 1663)
	check("a source is found by its key", ward ~= nil and stock.list[ward].name, "Dextren Ward")
	ns.Select(stock, ward)
	ns.RefreshWindow()
	local rows = rowsOf(f.right)
	check("own drop first (best quality)", rows[1].entry.item, 273817)
	check("no Rare Extras while world drops are hidden", has(headsOf(f.right), "Rare Extras"), false)
	root.SetOption(ns, "world", true)
	rows = rowsOf(f.right)
	check("Show World Drops: the Rare Extras header", has(headsOf(f.right), "Rare Extras"), true)
	check("...with the world drop last, under 1%", rows[#rows].entry.item == 1705 and rows[#rows].entry.pct < 1, true)
	-- A drop players saw but have not counted often enough for a rate: whichever the data has now.
	local where, at, what
	for _, inst in ipairs(ns.Instances()) do
		for n, s in ipairs(inst.list) do
			for _, e in ipairs((s.kind == "boss" and not where) and ns.Shown(s) or {}) do
				if e.unknown and e.seen and not e.starts and not e.quest and not where then
					where, at, what = inst, n, e.id
				end
			end
		end
	end
	check("the data has a seen drop with no rate yet", what ~= nil, true)
	ns.Select(where, at)
	ns.RefreshWindow()
	local unknownRow
	for _, r in ipairs(rowsOf(f.right)) do
		if r.entry.item == what then
			unknownRow = r
		end
	end
	check("a drop with no chance yet shows a dim ?", unknownRow and unknownRow.right.text, "|cffaaaaaa?|r")
	GameTooltip:Reset()
	unknownRow.scripts.OnEnter(unknownRow)
	local perKill = tipAt(where.list[at].name .. ": ? per kill")
	check("...the chance line says ?", perKill ~= nil, true)
	check("...its tooltip: seen dropping in Forever", (tipAt("Seen dropping in Forever.") or 0) > (perKill or 99), true)
	check("...and no drop rate yet", (tipAt("No drop rate yet.") or 0) > (perKill or 99), true)
	root.SetOption(ns, "world", false)
	check("a boss's right column header says Chance", f.right.colHead.text, "Chance")
	check("the middle one says Items", f.mid.colHead.text, "Items")

	-- Options.
	local tiny, tinyN
	for _, inst in ipairs(ns.Instances()) do
		for n, s in ipairs(inst.list) do
			ns.db.minChance = "5"
			if not tiny and #ns.WindowLoot(s) == 0 and #ns.Shown(s) > 0 then
				tiny, tinyN = inst, n
			end
			ns.db.minChance = "0"
		end
	end
	check("some source has only drops under 5%", tiny ~= nil, true)
	ns.Select(tiny, tinyN)
	ns.RefreshWindow()
	root.SetOption(ns, "minChance", "5")
	check("Hide Unlikely Drops: under 5% gone", #rowsOf(f.right), 0)
	check("...and the empty state says the options hide them", f.empty.text:find("Your options hide every drop here", 1, true) ~= nil, true)
	check("...with its picture", f.empty.art.shown, true)
	root.SetOption(ns, "minChance", "0")
	check("Off lists them again", #rowsOf(f.right) > 0, true)
	check("the empty state goes with its picture", f.empty.shown == false and f.empty.art.shown == false, true)
	ns.Select(stock, ward)
	root.SetOption(ns, "minChance", "5")
	local keep = true
	for _, r in ipairs(rowsOf(f.right)) do
		keep = keep and (r.entry.drop.unknown or r.entry.pct >= 5)
	end
	check("Hide Unlikely Drops keeps a drop with no chance yet and the 5% ones", keep, true)
	root.SetOption(ns, "minChance", "0")
	ns.Select(dm, #dm.list)
	ns.RefreshWindow()
	check("trash shows its row", rowWith(f.mid, "Trash Drops") ~= nil, true)
	GameTooltip:Reset()
	local trashHover = rowsOf(f.right)[1]
	trashHover.scripts.OnEnter(trashHover)
	check("trash tooltip: best chance", GameTooltip.left[2]:find("^Trash here: best ") ~= nil, true)
	check("trash right title names the instance", f.right.title.text, "Trash in Deadmines")
	root.SetOption(ns, "trash", false)
	check("Show Trash Drops off: no trash row", rowWith(f.mid, "Trash Drops"), nil)
	check("...and it falls back to the first entry", plain(f.right.title.text), "Rhahk'Zor")
	root.SetOption(ns, "trash", true)
	ns.Select(dm, 4)
	ns.RefreshWindow()

	-- Wings and rares.
	dm.list[1].wing, dm.list[2].wing, dm.list[3].wing = "West Wing", "West Wing", "East Wing"
	ns.RefreshWindow()
	local hs = headsOf(f.mid)
	check("bosses sit under their wing", hs[1] == "West Wing" and hs[2] == "East Wing", true)
	check("wings still number the bosses", rowsOf(f.mid)[3].text.text:find("^3%. ") ~= nil, true)
	dm.list[1].wing, dm.list[2].wing, dm.list[3].wing = nil, nil, nil
	local sfk = ns.Instance(33)
	ns.Select(sfk, 8)
	ns.RefreshWindow()
	local rare = rowWith(f.mid, "Deathsworn Captain")
	check("a rare is listed without a number", rare ~= nil, true)
	GameTooltip:Reset()
	rare.scripts.OnEnter(rare)
	check("rare tooltip", GameTooltip.left[2], "Rare spawn: not there every run.")
	ns.Select(dm, 4)

	-- A dungeon Forever added: chosen, empty state, no hover.
	local added = rowWith(f.left, "Fake Dungeon")
	check("added rows have no hover tip", added.entry.onEnter, nil)
	added.scripts.OnClick(added, "LeftButton")
	check("an added dungeon is selected", rowWith(f.left, "Fake Dungeon").sel.shown, true)
	check("its empty state names it", f.empty.text, ("Forever added %s. Its loot is not in Loot Browser yet."):format("Fake Dungeon"))
	check("...picture and all", f.empty.shown and f.empty.art.shown, true)
	check("...no instance selected", rowWith(f.left, "Deadmines").sel.shown, false)

	-- Scroll: a new instance sends the middle pane to the top.
	f.mid.scroll.vscroll = 40
	rowWith(f.left, "Molten Core").scripts.OnClick(rowWith(f.left, "Molten Core"), "LeftButton")
	check("a new instance sends the middle pane to the top", f.mid.scroll.vscroll, 0)
	check("choosing it clears the added-dungeon state", f.empty.shown, false)
	ns.Data.newer = {}
	rowWith(f.left, "Deadmines").scripts.OnClick(rowWith(f.left, "Deadmines"), "LeftButton")
	smite = bossRow(f.mid, "Mr. Smite")
	smite.scripts.OnClick(smite, "LeftButton")

	-- Right pane width is truthful, and the window cannot go narrower than 260 for it.
	f.GetWidth = function()
		return 706
	end
	f.scripts.OnSizeChanged(f)
	check("narrowest window: the right pane is 260", f.right.width + 34, 260)
	check("...and its slot column steps aside", rowsOf(f.right)[1].sub.shown, false)
	f.GetWidth = function()
		return 1400
	end
	f.scripts.OnSizeChanged(f)
	check("a wide window: the left pane takes a fifth of the extra", f.left.width + 34, 200 + math.floor((1400 - 880) * 0.2))
	check("...the middle pane three tenths, up to 340", f.mid.width + 34, 340)
	check("...and the right pane the rest", f.right.width + 34, 1400 - (200 + 104) - 340 - 36)
	-- The slot column grows to its widest text (8 px a letter here), up to 45% of the row beside the column.
	local function SubAt(text)
		local fs = f.right.measureSub
		fs.GetUnboundedStringWidth = function(self)
			return #(self.text or "") * 8
		end
		local e = { text = "Kaylari Shoulders", right = "+15", sub = text }
		return e
	end
	local entries = { SubAt("Quest: Prayer to Elune (Part 2)") }
	f.right.subW = 96
	f.right.entries = entries
	f.scripts.OnSizeChanged(f)
	local fill = rowsOf(f.right)[1]
	check("a wide window: the source column fits its text", fill and fill.sub.width, #"Quest: Prayer to Elune (Part 2)" * 8 + 2)
	entries[1].sub = string.rep("x", 200)
	f.scripts.OnSizeChanged(f)
	fill = rowsOf(f.right)[1]
	check("...up to 45% of the row, so the name keeps the rest", fill.sub.width <= math.floor(f.right.width * 0.45) and fill.sub.width > 96, true)
	entries[1].sub = "Zul'Farrak"
	f.scripts.OnSizeChanged(f)
	check("...and never under the narrow window's width", rowsOf(f.right)[1].sub.width, 96)
	f.right.measureSub.GetUnboundedStringWidth = nil
	f.GetWidth = nil
	f.scripts.OnSizeChanged(f)

	-- The search box.
	local box = f.search
	check("a search box in the top band", type(box), "table")
	check("the box's hint", box.Instructions.text, "Search every tab")
	check("its left edge clears the portrait", box.points[1][2] >= 68, true)
	box.text = "smite"
	box.scripts.OnTextChanged(box)
	check("search: the middle pane lists the boss with its instance", rowWith(f.mid, "Mr. Smite, Deadmines") ~= nil, true)
	local hit = rowWith(f.right, "Smite's Mighty Hammer")
	check("search: the right pane lists the item", hit ~= nil, true)
	check("search: boss and instance in the dim column", hit.sub.text, "Mr. Smite, Deadmines")
	check("search: the chance", plain(hit.right.text), "24%*")
	check("search: the titles say so", f.mid.title.text, 'Matching "smite"')
	-- Every tab is searched, the shown one first, each under its name (owner, 2026-12-20).
	local rightHeads = headsOf(f.right)
	check("search: this tab's matches come first, under its name", rightHeads[1], "Dungeons")
	check("...then the other tabs', under theirs", has(rightHeads, "Test Tab"), true)
	local other
	for _, r in ipairs(rowsOf(f.right)) do
		if plain(r.text.text) == "Smite's Mighty Hammer" and plain(r.sub.text) == "Honored, Alpha Group" then
			other = r
		end
	end
	check("...the same item found on another tab says where there", other ~= nil, true)
	f.right.scroll.vscroll = 30
	box.text = "smite's"
	box.scripts.OnTextChanged(box)
	check("a new search sends the panes to the top", f.right.scroll.vscroll, 0)
	box.text = "zzqq"
	box.scripts.OnTextChanged(box)
	check("search: nothing found says so", f.empty.text, "Nothing matches on any tab.")
	if ns.TabData.world then
		box.text = "malignant"
		box.scripts.OnTextChanged(box)
		check("search from Dungeons finds a zone item on World Drops", rowWith(f.right, "Malignant Root") ~= nil and has(headsOf(f.right), "World Drops"), true)
	end
	box.text = "rhahk"
	box.scripts.OnTextChanged(box)
	local rz = rowWith(f.mid, "Rhahk'Zor, Deadmines")
	rz.scripts.OnClick(rz, "LeftButton")
	check("clicking a boss selects it", ns.db.src, dm.list[1].id)
	box.text = "deadm"
	box.scripts.OnTextChanged(box)
	check("search: a dungeon's name finds the dungeon", rowWith(f.mid, "Deadmines, Dungeon") ~= nil, true)
	box.text = ""
	box.scripts.OnTextChanged(box)
	check("...and clears the search", box.text, "")
	check("...back to the instance's bosses", rowWith(f.mid, "1. Rhahk'Zor") ~= nil, true)
	box.text = "smite"
	box.scripts.OnTextChanged(box)
	hit = rowWith(f.right, "Smite's Mighty Hammer")
	hit.scripts.OnClick(hit, "LeftButton")
	check("clicking an item selects its boss", ns.db.src, dm.list[ns.SourceIndex(dm, 646)].id)
	check("...and clears the search", box.text, "")
	box.text = "smite"
	box.scripts.OnTextChanged(box)
	box.scripts.OnEscapePressed(box)
	check("Escape clears the box", box.text, "")
	box.scripts.OnTextChanged(box)
	check("...and the search", bossRow(f.mid, "Mr. Smite") ~= nil, true)
	box.text = "a"
	box.scripts.OnTextChanged(box)
	check("one letter is not a search", bossRow(f.mid, "Mr. Smite") ~= nil, true)
	box.text = ""

	-- The footer.
	check("footer note", f.note.text, "Forever-measured chances where there are enough kills, else Classic data.")
	-- Left to right: the note, Opacity and its slider, Buyable, Both Factions, the gear.
	local function rightOn(region, other)
		for _, p in ipairs(region.points) do
			if p[1] == "RIGHT" and p[2] == other then
				return true
			end
		end
		return false
	end
	check("the footer's note ends at the Opacity label", rightOn(f.note, f.opacityText), true)
	check("the Opacity label is left of its slider", rightOn(f.opacityText, f.opacity), true)
	check("the slider is left of the Buyable box", rightOn(f.opacity, f.buyable), true)
	check("the Buyable box is left of the Both Factions box", rightOn(f.buyable, f.both), true)
	check("the Both Factions box is left of the gear", rightOn(f.both, f.gear), true)

	-- Factions, world drops, zone drops, notes, flags, credits.
	local onyx = ns.Instance(249)
	local function itemRow(id)
		for _, r in ipairs(rowsOf(f.right)) do
			if r.entry.item == id then
				return r
			end
		end
	end
	ns.Select(onyx, 1)
	PlayerFaction = "Alliance"
	ns.RefreshWindow()
	check("Alliance: its Head of Onyxia", itemRow(18423) ~= nil, true)
	check("Alliance: not the Horde one", itemRow(18422), nil)
	check("a shared item stays", itemRow(18705) ~= nil, true)
	PlayerFaction = "Horde"
	ns.RefreshWindow()
	check("Horde: its Head of Onyxia, not the other", itemRow(18422) ~= nil and itemRow(18423) == nil, true)
	root.SetOption(ns, "bothFactions", true)
	check("Show Both Factions' Items lists both", itemRow(18422) ~= nil and itemRow(18423) ~= nil, true)
	GameTooltip:Reset()
	local both = itemRow(18423)
	both.scripts.OnEnter(both)
	local sideLine
	for _, l in ipairs(GameTooltip.left) do
		if l == "Alliance only." then
			sideLine = l
		end
	end
	check("...and the tooltip says which faction", sideLine, "Alliance only.")
	root.SetOption(ns, "bothFactions", false)
	PlayerFaction = "Alliance"
	check("the search pages hide the other faction too", find(ns.SearchPage("b:249:10184").rows, "i:18422"), nil)

	local sfkI = ns.Instance(33)
	local zoneN = ns.SourceByKey(sfkI, "zone")
	ns.Select(sfkI, zoneN)
	ns.RefreshWindow()
	local midRows = rowsOf(f.mid)
	check("Zone Drops row comes after the trash", midRows[#midRows].text.text, "Zone Drops")
	check("...the trash before it", midRows[#midRows - 1].text.text, "Trash Drops")
	check("...no header of its own", has(headsOf(f.mid), "Zone Drops"), false)
	GameTooltip:Reset()
	local zoneRow = midRows[#midRows]
	zoneRow.scripts.OnEnter(zoneRow)
	check("zone tooltip: any creature here", GameTooltip.left[2], "Any creature here can drop these.")
	check("zone: right title", f.right.title.text, "Zone Drops in Shadowfang Keep")
	local zr = rowsOf(f.right)[1]
	GameTooltip:Reset()
	zr.scripts.OnEnter(zr)
	check("a zone item's tooltip says so", GameTooltip.left[3], "Any creature here can drop these.")
	root.SetOption(ns, "trash", false)
	midRows = rowsOf(f.mid)
	check("Show Trash Drops off hides the zone row too", midRows[#midRows].text.text ~= "Zone Drops", true)
	root.SetOption(ns, "trash", true)

	local zg = ns.Instance(309)
	local noted
	for _, s in ipairs(ns.Sections(zg, true)) do
		if s.src and s.src.note and not noted then
			noted = s
		end
	end
	ns.Select(zg, noted.n)
	ns.RefreshWindow()
	local noteRow = rowWith(f.mid, noted.no .. ". " .. noted.src.name)
	GameTooltip:Reset()
	noteRow.scripts.OnEnter(noteRow)
	check("a boss's note is in its tooltip", GameTooltip.left[2], "One of these each run.")

	-- What a boss is immune to (0.66.0, VMaNGOS's data): in its row's tooltip, every one, unless the option is off.
	local dmBoss = ns.Instance(36)
	local smite
	for _, s in ipairs(ns.Sections(dmBoss, true)) do
		if s.src and s.src.npc == 646 then
			smite = s
		end
	end
	check("Mr. Smite's immunities are in the data", smite and smite.src.imm, "FRWZLKXDPNHUC")
	ns.Select(dmBoss, smite.n)
	ns.RefreshWindow()
	local smiteRow = rowWith(f.mid, smite.no .. ". " .. smite.src.name)
	local function ImmLine()
		for _, l in ipairs(GameTooltip.left) do
			if tostring(l):find("Immune:", 1, true) then
				return l
			end
		end
		return nil
	end
	GameTooltip:Reset()
	smiteRow.scripts.OnEnter(smiteRow)
	local il = ImmLine() or ""
	check("a boss's tooltip lists what it is immune to, every one", il:find("Fear", 1, true) and il:find("Charm", 1, true) and il:find("Turn Undead", 1, true) and true, true)
	check("...in the data's order", il:find("Fear", 1, true) < il:find("Charm", 1, true), true)
	root.SetOption(ns, "immune", false)
	GameTooltip:Reset()
	smiteRow.scripts.OnEnter(smiteRow)
	check("...none with Show Boss Immunities off", ImmLine(), nil)
	check("a boss row's tooltip keeps its own width (Item Tooltip Width is for items)", GameTooltip:GetMinimumWidth(), 0)
	root.SetOption(ns, "immune", true)

	local dmI = ns.Instance(36)
	ns.Select(dmI, ns.SourceByKey(dmI, 3586))
	ns.RefreshWindow()
	local johnson = itemRow(5443)
	check("a seen-only drop shows its Classic chance, unstarred", plain(johnson.right.text), "50%")
	GameTooltip:Reset()
	johnson.scripts.OnEnter(johnson)
	check("...tooltip: seen dropping in Forever", GameTooltip.left[3], "Seen dropping in Forever.")
	ns.Select(dmI, 1)
	ns.RefreshWindow()
	local added = itemRow(273289)
	GameTooltip:Reset()
	added.scripts.OnEnter(added)
	local sawAdded = false
	for _, l in ipairs(GameTooltip.left) do
		sawAdded = sawAdded or l == "Added in Forever."
	end
	check("an item Forever added says so in its tooltip", sawAdded, true)

	GameTooltip:Reset()
	f.noteTip.scripts.OnEnter(f.noteTip)
	check("the footer's tooltip is Sources", TooltipLog[#TooltipLog], "text:Sources")
	check("...the footer's note first (a narrow window cuts it off)", GameTooltip.left[1], ns.NOTE)
	check("...ForeverDB's credit", GameTooltip.left[3]:find("ForeverDB.net (https://foreverdb.net)", 1, true) ~= nil, true)
	check("...Efficient Games' credit with its change note", GameTooltip.left[4]:find("CC BY 4.0", 1, true) ~= nil and GameTooltip.left[4]:find("Changed: joined with other sources", 1, true) ~= nil, true)
	check("...AllTheThings and classic-db", GameTooltip.left[5]:find("AllTheThings", 1, true) ~= nil and GameTooltip.left[6]:find("classic-db", 1, true) ~= nil, true)
	check("...Drop Tables' credit, link and license", GameTooltip.left[7]:find("Forever Drop Tables contributors, https://github.com/valcheffnet/DropTables (CC BY-SA 4.0)", 1, true) ~= nil, true)

	-- A saved choice: by id, else by what older versions saved, else the first entry.
	local smiteAt
	for i, s in ipairs(dmI.list) do
		if s.id == 646 then
			smiteAt = i
		end
	end
	check("a saved id finds its entry", smiteAt ~= nil and ns.SourceIndex(dmI, 646), smiteAt)
	check("the trash's id too", ns.SourceIndex(dmI, "trash"), #dmI.list)
	check("an old save (npc) still finds it", ns.SourceIndex(dmI, nil, 646, nil), smiteAt)
	check("an old save of the trash (name)", ns.SourceIndex(dmI, nil, 0, "Trash"), #dmI.list)
	check("an unknown id falls back to the old npc", ns.SourceIndex(dmI, 99999, 646, nil), smiteAt)
	check("nothing found: the first", ns.SourceIndex(dmI, 99999, 1, "x"), 1)
	ns.db.map, ns.db.src, ns.db.npc, ns.db.name = 36, nil, 645, nil
	ns.RefreshWindow()
	check("the window opens an old save on its boss", f.right.title.text, "Cookie")
	check("a chest's search page key", ns.SearchPage("b:429:go179564") ~= nil, true)
	check("a stable key that is gone is no page", ns.SearchPage("b:36:99999"), nil)
	ns.Select(dmI, 4)

	-- Slash.
	local out = capture(function()
		SlashCmdList.KROOLWORLDFOREVER_LOOTBROWSER("help")
	end)
	check("/kwloot help prints", #out > 0 and out[1]:find("/kwloot", 1, true) ~= nil, true)
	OpenedCategory = nil
	capture(function()
		SlashCmdList.KROOLWORLDFOREVER_LOOTBROWSER("options")
	end)
	check("/kwloot options opens settings", OpenedCategory ~= nil, true)
	f:Hide()
	capture(function()
		SlashCmdList.KROOLWORLDFOREVER_LOOTBROWSER("molten core")
	end)
	check("/kwloot <instance> opens on it", f:IsShown() and ns.db.map, 409)
	capture(function()
		SlashCmdList.KROOLWORLDFOREVER_LOOTBROWSER("vancleef")
	end)
	check("/kwloot <part of a boss> opens on it", ns.db.src, 639)
	check("...in its instance", ns.db.map, 36)
	local asked
	local realOpen = root.OpenSearch
	root.OpenSearch = function(text)
		asked = text
	end
	capture(function()
		SlashCmdList.KROOLWORLDFOREVER_LOOTBROWSER("zzqq nothing")
	end)
	check("/kwloot <unknown> opens the hub search", asked, "zzqq nothing")
	asked = nil
	capture(function()
		SlashCmdList.KROOLWORLDFOREVER_LOOTBROWSER("m")
	end)
	check("/kwloot <ambiguous> searches", asked, "m")
	root.OpenSearch = realOpen
	check("status: the last boss", plain(ns.HubStatus()), "Last: Edwin VanCleef, Deadmines")

	-- Core's standalone search window: hint and idle line come from what is on.
	root.OpenSearchWindow("")
	local win = root.SearchFrame()
	CheckOpacitySlider(check, win, "Search")
	check("search window hint names Loot Browser's things", win.pane.box.Instructions.text:find("dungeons, bosses and their loot", 1, true) ~= nil, true)
	check("search window idle line too", win.pane.opts.idle:find("dungeons, bosses and their loot", 1, true) ~= nil, true)
	win.pane.SetText("zzqqxx")
	check("search window: nothing found shows the picture with the text", win.pane.list.empty.shown and win.pane.list.empty.art.shown, true)
	win.pane.SetText("")
	check("...and hides both again", win.pane.list.empty.shown == false and win.pane.list.empty.art.shown == false, true)
	ns.enabled = false
	root.OpenSearchWindow("")
	check("a feature that is off leaves the hint", win.pane.box.Instructions.text:find("dungeons, bosses", 1, true), nil)
	ns.enabled = true
	win:Hide()

	-- ---------------------------------------------------------------- the tabs (Catalog.lua)
	reopen()
	check("tabs: one per tab with data, Dungeons first", f.tabs[1] and f.tabs[1].key, "dungeons")
	check("...the stand-in tab is last", f.tabs[#f.tabs].key, "zztest")
	check("...labeled from its data", f.tabs[#f.tabs].text, "Test Tab")
	check("...a tab without data is not shown (no Sets data here)", ns.TabAvailable("sets") == (type(ns.TabData.sets) == "table" and ns.TabData.sets.groups ~= nil), true)
	check("the window opens on Dungeons", ns.CurrentTab(), "dungeons")
	f.search:SetText("smite")
	f.search.scripts.OnTextChanged(f.search)
	f.tabs[#f.tabs].scripts.OnClick(f.tabs[#f.tabs])
	check("a tab click shows it and saves it", ns.db.tab, "zztest")
	check("...and clears the search", f.search:GetText(), "")
	check("the left pane lists the groups under their header", rowWith(f.left, "Alpha Group") ~= nil and has(headsOf(f.left), "First Part"), true)
	check("...titled from the data", f.left.title.text, "Test Groups")
	check("...the group's dim right text", rowWith(f.left, "Alpha Group").right.text, "|cffaaaaaa1-60|r")
	check("the first group is chosen", rowWith(f.left, "Alpha Group").sel.shown, true)
	check("the middle pane lists its lists, under their header", rowWith(f.mid, "Honored") ~= nil and has(headsOf(f.mid), "Armor"), true)
	check("...a list shows its item count", plain(rowWith(f.mid, "Honored").right.text), "2 items")
	check("...or its own right text", plain(rowWith(f.mid, "Exalted").right.text), "late")
	check("the other faction's item is hidden (Alliance player)", rowWith(f.right, "Head of VanCleef"), nil)
	local cape = rowWith(f.right, "Smite's Mighty Hammer")
	check("the right pane lists the first list's items, the column in gold", cape and cape.right.text, "|cffffd100" .. "12g" .. "|r")
	check("the column header comes from the data", f.right.colHead.text, "Cost")
	check("...the middle one is blank", f.mid.colHead.text, "")
	check("the footer comes from the data", f.note.text, "Test note.")
	check("every tab's box searches them all", f.search.Instructions.text, "Search every tab")
	GameTooltip:Reset()
	cape.scripts.OnEnter(cape)
	local tipText = table.concat(GameTooltip.left, "|")
	check("an item's tooltip carries its own lines, not the list's (its row has that)", tipText:find("Sold by Someone.", 1, true) == nil and tipText:find("Needs Honored.", 1, true) ~= nil, true)
	local _, needs = tipText:gsub("Needs Honored%.", "")
	check("...once: the lines go in from the item post-call, not again after it", needs, 1)
	local letterRow = rowWith(f.right, "An Unsent Letter")
	GameTooltip:Reset()
	letterRow.scripts.OnEnter(letterRow)
	check("...and says a faction's item is that faction's", table.concat(GameTooltip.left, "|"):find("Alliance only.", 1, true) ~= nil, true)
	rowWith(f.mid, "Exalted").scripts.OnClick(rowWith(f.mid, "Exalted"))
	check("a list click shows its items", rowWith(f.right, "Cape of the Brotherhood") ~= nil, true)
	check("...the name from the tab's own items table", ns.Item(5193), "Cape of the Brotherhood")
	check("...and saves the choice by name", ns.db.sel.zztest.g == "Alpha Group" and ns.db.sel.zztest.l, "Exalted")
	rowWith(f.left, "Beta Group").scripts.OnClick(rowWith(f.left, "Beta Group"))
	check("a group click shows its first list", f.right.title.text, "Only List")
	ns.db.bothFactions = true
	ns.CatalogSelect("zztest", 2)
	ns.CatalogSelect("zztest", 2, 2)
	ns.RefreshWindow()
	check("Show Both Factions' Items lists the other faction's too", rowWith(f.right, "Head of VanCleef") ~= nil, true)
	ns.db.bothFactions = false
	f.search:SetText("cape")
	f.search.scripts.OnTextChanged(f.search)
	check("search on a tab finds its items", rowWith(f.right, "Cape of the Brotherhood") ~= nil, true)
	check("...with where it is beside it", plain(rowWith(f.right, "Cape of the Brotherhood").sub.text), "Exalted, Alpha Group")
	local capeHit = rowWith(f.right, "Cape of the Brotherhood")
	GameTooltip:Reset()
	capeHit.scripts.OnEnter(capeHit)
	check("...its tooltip says a click opens its list", table.concat(GameTooltip.left, "|"):find("Click to open Exalted, Alpha Group.", 1, true) ~= nil, true)
	f.search:SetText("only")
	f.search.scripts.OnTextChanged(f.search)
	check("...and its lists", rowWith(f.mid, "Only List, Beta Group") ~= nil, true)
	f.search:SetText("smite")
	f.search.scripts.OnTextChanged(f.search)
	check("search on a tab: its own matches first", headsOf(f.right)[1], "Test Tab")
	local dungeonHit = rowWith(f.mid, "Mr. Smite, Deadmines")
	check("...and the Dungeons tab's bosses after", dungeonHit ~= nil and has(headsOf(f.mid), "Dungeons"), true)
	dungeonHit.scripts.OnClick(dungeonHit, "LeftButton")
	check("...a click on another tab's match opens that tab", ns.db.tab, "dungeons")
	check("...on the boss, the search cleared", f.search:GetText() == "" and rowWith(f.right, "Smite's Mighty Hammer") ~= nil, true)
	ns.ShowTab("zztest")
	f.search:SetText("smite")
	f.search.scripts.OnTextChanged(f.search)
	f.search:SetText("")
	f.search.scripts.OnTextChanged(f.search)

	-- The other faction's lists and groups (an Alliance player, Show Both Factions' Items off).
	ns.CatalogSelect("zztest", 2, 3)
	ns.RefreshWindow()
	check("a list of the other faction's items only is left out", rowWith(f.mid, "Horde Only"), nil)
	check("...and a group of such lists", rowWith(f.left, "Horde Group"), nil)
	check("...a group's count says what is shown", rowWith(f.left, "Mixed Group").right.text, "|cffaaaaaa1|r")
	check("...a header keeps its place while something under it shows", has(headsOf(f.left), "Second Part"), true)
	check("...and search does not offer such a list", ns.CatalogFind("zztest", { "warsong" })[1], nil)
	ns.db.sel.zztest = { g = "Horde Group", l = "Warsong" }
	ns.RefreshWindow()
	check("a saved choice the filter now hides falls back to a shown one", f.right.title.text ~= "Warsong" and f.right.title.text ~= "", true)
	ns.db.bothFactions = true
	ns.RefreshWindow()
	check("Show Both Factions' Items shows them again", rowWith(f.left, "Horde Group") ~= nil and rowWith(f.left, "Mixed Group").right.text, "|cffaaaaaa2|r")
	ns.db.bothFactions = false
	ns.CatalogSelect("zztest", 2, 3) -- Alpha Group, Exalted
	ns.CatalogSelect("zztest", 6) -- Mixed Group
	check("a group click keeps the list of the same name (Exalted to Exalted)", ns.db.sel.zztest.l, "Exalted")
	ns.RefreshWindow()
	f.right.scroll.vscroll, f.mid.scroll.vscroll = 40, 40
	rowWith(f.mid, "Friendly").scripts.OnClick(rowWith(f.mid, "Friendly"))
	check("a new list sends the items back to the top", f.right.scroll.vscroll, 0)
	check("...and leaves the lists where they were", f.mid.scroll.vscroll, 40)
	rowWith(f.left, "Alpha Group").scripts.OnClick(rowWith(f.left, "Alpha Group"))
	check("a new group sends its lists to the top", f.mid.scroll.vscroll, 0)
	f.mid.scroll.vscroll, f.right.scroll.vscroll = 30, 60
	ns.ShowTab("dungeons")
	check("another tab starts at the top", f.right.scroll.vscroll, 0)
	ns.ShowTab("zztest")
	check("coming back finds the tab where it was", f.mid.scroll.vscroll .. " " .. f.right.scroll.vscroll, "30 60")
	f.right.scroll.vscroll = 45
	ns.ShowTab("dungeons")
	rowWith(f.left, "Deadmines").scripts.OnClick(rowWith(f.left, "Deadmines"))
	ns.ShowTab("zztest")
	check("...a choice made elsewhere does not move it", f.right.scroll.vscroll, 45)
	ns.ShowTab("dungeons")
	ns.CatalogSelect("zztest", 3)
	ns.ShowTab("zztest")
	check("...but a new choice on it starts at the top", f.right.scroll.vscroll, 0)
	f.GetPoint = function()
		return "TOPLEFT", UIParent, "TOPLEFT", 120, -80
	end
	f.scripts.OnDragStop(f)
	local at = (KroolWorldForeverDB.positions or {})[f:GetName()]
	check("a dragged window keeps its place (UI.Window)", at and at[1] == "TOPLEFT" and at[3] == 120 and at[4], -80)
	KroolWorldForeverDB.positions[f:GetName()] = nil

	-- Content Forever has not opened: a closed group, its list and items, and an x item.
	local gamma = rowWith(f.left, "Gamma Group")
	check("a closed group is dimmed", gamma and gamma.text.text, "|cffaaaaaaGamma Group|r")
	GameTooltip:Reset()
	gamma.scripts.OnEnter(gamma)
	check("...its tooltip says it is not in Forever yet, first", GameTooltip.left[1], ns.CLOSED_LINE)
	gamma.scripts.OnClick(gamma)
	local shut = rowWith(f.mid, "Shut List")
	check("...its lists are dimmed too", shut and shut.text.text, "|cffaaaaaaShut List|r")
	local shutItem = rowWith(f.right, "Cape of the Brotherhood")
	GameTooltip:Reset()
	shutItem.scripts.OnEnter(shutItem)
	check("...and its items say so", tipAt(ns.CLOSED_ITEM) ~= nil, true)
	ns.CatalogSelect("zztest", 2, 5) -- Alpha Group, Later
	ns.RefreshWindow()
	local later = f.right.rows[1]
	GameTooltip:Reset()
	later.scripts.OnEnter(later)
	check("an item flagged x says its source has not opened", tipAt(ns.CLOSED_ITEM) ~= nil, true)
	check("...an open list's item does not", (function()
		ns.CatalogSelect("zztest", 2, 3)
		ns.RefreshWindow()
		local r = rowWith(f.right, "Cape of the Brotherhood")
		GameTooltip:Reset()
		r.scripts.OnEnter(r)
		return tipAt(ns.CLOSED_ITEM)
	end)(), nil)

	-- A plain click on another tab opens the boss that drops the item.
	ns.CatalogSelect("zztest", 2, 2) -- Honored: Smite's Mighty Hammer
	ns.RefreshWindow()
	local hammerRow = rowWith(f.right, "Smite's Mighty Hammer")
	GameTooltip:Reset()
	hammerRow.scripts.OnEnter(hammerRow)
	check("an item another tab lists says a click opens its boss", tipAt("Click to open Mr. Smite, Deadmines.") ~= nil, true)
	hammerRow.scripts.OnClick(hammerRow, "LeftButton")
	check("...and the click does: the Dungeons tab on Mr. Smite", ns.CurrentTab() == "dungeons" and ns.db.src, 646)
	local smiteHammer = rowWith(f.right, "Smite's Mighty Hammer")
	GameTooltip:Reset()
	smiteHammer.scripts.OnEnter(smiteHammer)
	check("...where the same item offers no jump", tipAt("Click to open Mr. Smite, Deadmines."), nil)

	-- What a click opens (0.68.2): a list your options show, else the hint says why the item is not in it.
	do
		local realDrops = ns.Drops
		local shut = { map = 1, name = "Shut", closed = true, list = { { id = 1, name = "Shut Boss", kind = "boss" } } }
		local open = { map = 2, name = "Open", list = { { id = "trash", name = "Trash", kind = "trash" }, { id = 3, name = "Low Boss", kind = "boss" }, { id = 4, name = "High Boss", kind = "boss" } } }
		local all = {
			{ inst = shut, n = 1, pct = 90, e = { id = 5, pct = 90 } },
			{ inst = open, n = 1, pct = 20, e = { id = 5, pct = 20 } },
			{ inst = open, n = 3, pct = 12, e = { id = 5, pct = 12 } },
			{ inst = open, n = 2, pct = 2, e = { id = 5, pct = 2 } },
		}
		ns.Drops = function()
			return all
		end
		check("a click: the likeliest open source", ns.BestDrop(5), all[2])
		ns.db.trash = false
		check("...not the trash list when it is hidden", ns.BestDrop(5), all[3])
		check("...a shown one has a plain hint", ns.OpenHint("X", all[3]), "Click to open X.")
		check("...a hidden one's says so", ns.OpenHint("X", all[2]):find("Show Trash Drops is off", 1, true) ~= nil, true)
		ns.db.trash, ns.db.minChance = true, "15"
		check("...nor one Hide Unlikely Drops leaves out", ns.BestDrop(5), all[2])
		check("...whose hint says so", ns.OpenHint("X", all[3]):find("Hide Unlikely Drops leaves it out", 1, true) ~= nil, true)
		ns.db.minChance = "50"
		check("...all hidden: an open one still, before a closed raid's", ns.BestDrop(5), all[2])
		ns.db.minChance = "0"
		ns.Drops = realDrops
		ns.db.minChance = "50"
		f.search:SetText("mighty hammer")
		f.search.scripts.OnTextChanged(f.search)
		local hit = rowWith(f.right, "Smite's Mighty Hammer")
		GameTooltip:Reset()
		hit.scripts.OnEnter(hit)
		check("a search row for a drop your options hide says so", table.concat(GameTooltip.left, "|"):find("Hide Unlikely Drops leaves it out", 1, true) ~= nil, true)
		ns.db.minChance = "0"
		f.search:SetText("")
		f.search.scripts.OnTextChanged(f.search)
	end

	-- A search on a client in another language (0.68.2): the names it needs are asked for a few at a time, never
	-- all at once, and it runs again when they are here.
	do
		local savedName, savedReq = C_Item.GetItemNameByID, C_Item.RequestLoadItemDataByID
		local names, asked, timers, burst = {}, {}, {}, 0
		C_Item.GetItemNameByID = function(id)
			return names[id]
		end
		C_Item.RequestLoadItemDataByID = function(id)
			asked[#asked + 1] = id
			burst = burst + 1
		end
		C_Timer.After = function(_, fn)
			timers[#timers + 1] = fn
		end
		TestLocale = "deDE"
		local _, found = ns.CatalogFind("world", { "destiny" })
		check("deDE search: found by the data's name before the game's is here", #found, 1)
		check("deDE search: asks for nothing at once", #asked == 0 and #timers == 1 and ns.NamesLoading(), true)
		ns.CatalogFind("world", { "destiny" })
		check("deDE search: the same search again adds nothing", #timers, 1)
		burst = 0
		table.remove(timers, 1)()
		check("deDE search: 50 names, then a pause", burst == 50 and #timers == 1, true)
		names[647] = "Schicksal"
		_, found = ns.CatalogFind("world", { "schicksal" })
		check("deDE search: by the game's name once it is here", #found == 1 and found[1].e.id, 647)
		_, found = ns.CatalogFind("world", { "destiny" })
		check("deDE search: and still by the data's", #found, 1)
		f.search:SetText("zzqqxx")
		f.search.scripts.OnTextChanged(f.search)
		check("deDE search: an empty result says names are loading", f.empty.text, "Nothing matches yet: item names are still loading.")
		local most, steps, seen = 0, 0, {}
		while #timers > 0 and steps < 400 do
			steps, burst = steps + 1, 0
			table.remove(timers, 1)()
			most = math.max(most, burst)
		end
		local twice = false
		for _, id in ipairs(asked) do
			twice = twice or seen[id] == true
			seen[id] = true
		end
		check("deDE search: never more than 50 at a time", most <= 50 and #asked > 500, true)
		check("deDE search: each asked for once", twice, false)
		check("deDE search: done, it searches again and says nothing matches", not ns.NamesLoading() and f.empty.text, "Nothing matches on any tab.")
		f.search:SetText("")
		f.search.scripts.OnTextChanged(f.search)
		TestLocale = "enUS"
		C_Item.GetItemNameByID, C_Item.RequestLoadItemDataByID, C_Timer.After = savedName, savedReq, nil
	end

	-- A note the hub's list cuts off (a boss's immunities) shows whole when hovered (0.68.2).
	do
		local box = root.SearchFrame().pane
		local cut = true
		box.Open(ns, "b:36:646")
		local noteRow
		for _, r in ipairs(box.rows) do
			if r.note and tostring(r.note):find("Immune:", 1, true) then
				noteRow = r
			end
		end
		check("hub boss page: the immunity line", noteRow ~= nil, true)
		noteRow.text.IsTruncated = function()
			return cut
		end
		TooltipLog = {}
		noteRow.scripts.OnEnter(noteRow)
		check("...cut off, its tooltip has every one", TooltipLog[1] and TooltipLog[1]:find("Fear", 1, true) and TooltipLog[1]:find("Charm", 1, true) and true, true)
		cut, TooltipLog = false, {}
		noteRow.scripts.OnEnter(noteRow)
		check("...whole, none is needed", #TooltipLog, 0)
		box.SetText("")
	end

	-- Right-click a dungeon to mark its door (Dungeon Entrances).
	local E = root.features.entrances
	local oldMark, wasOn, marked = E.Mark, E.enabled, nil
	E.Mark = function(d)
		marked = d
		return true
	end
	E.enabled = true
	local dmRow = rowWith(f.left, "Deadmines")
	GameTooltip:Reset()
	dmRow.scripts.OnEnter(dmRow)
	check("a dungeon with a known door says right-click marks it", tipAt("Right-click to mark its door on your map.") ~= nil, true)
	dmRow.scripts.OnClick(dmRow, "RightButton")
	check("...and a right-click marks it through Dungeon Entrances", marked and marked.map, 36)
	E.enabled = false
	marked = nil
	dmRow.scripts.OnClick(dmRow, "RightButton")
	check("...not while Dungeon Entrances is off", marked, nil)
	E.Mark, E.enabled = oldMark, wasOn

	-- An enchant's row (Crafting): the spell's name and what it does, the spell's tooltip with how it is learned,
	-- shift-click links it, and no wishlist or "open its boss" for it.
	ns.db.tab = "crafting"
	local enchGi, enchLi
	for i, g in ipairs(ns.TabData.crafting.groups) do
		if g.name == "Enchanting" then
			enchGi = i
			for j, l in ipairs(g.lists) do
				if l.name == "Two-Hand Weapon Enchants" then
					enchLi = j
				end
			end
		end
	end
	ns.CatalogSelect("crafting", enchGi, enchLi)
	ns.RefreshWindow()
	local blastRow = rowWith(f.right, "Enchant 2H Weapon - Spellblasting")
	check("an enchant's row shows the spell's name", blastRow ~= nil, true)
	check("...what it does beside it", blastRow and blastRow.entry.sub, "Add 65 Spell Power")
	check("...and no item behind it", blastRow and type(blastRow.itemID), "function") -- the stub's no-op: Fill set nothing
	GameTooltip:Reset()
	TooltipLog = {}
	blastRow.scripts.OnEnter(blastRow)
	check("...its tooltip is the spell's", TooltipLog[1], "spell:1219580")
	check("...then how it is learned and what it uses", tipAt("Uses 6 Purple Lotus, 1 Blood of Heroes, 24 Illusion Dust, 3 Nexus Crystal") ~= nil and tipAt("Learned from its Formula") ~= nil, true)
	check("...with the link click and no wishlist line", tipAt("Shift-click to link") ~= nil and tipAt("Alt-click to add it to your wishlist") == nil, true)
	-- What its materials cost (owner, 2026-12-26), at the prices of the hover: the row is not drawn again between these.
	local function tipHas(s)
		for _, l in ipairs(GameTooltip.left) do
			if plain(l):find(s, 1, true) then
				return true
			end
		end
		return false
	end
	check("...and no cost without Auctionator", tipHas("Materials cost"), false)
	local oldAuctionator = Auctionator
	local matPrices = { [8831] = 100, [12938] = 20000, [16204] = 50, [20725] = 10000 }
	Auctionator = { API = { v1 = { GetAuctionPriceByItemID = function(_, id)
		return matPrices[id]
	end } } }
	ns.ForgetPrices()
	GameTooltip:Reset()
	blastRow.scripts.OnEnter(blastRow)
	check("hovering an enchant says what each material costs", tipHas("Uses 6 Purple Lotus (6s 0c), 1 Blood of Heroes (2g 0s 0c), 24 Illusion Dust (12s 0c), 3 Nexus Crystal (3g 0s 0c)"), true)
	check("...and all of them together", tipHas("Materials cost 5g 18s 0c"), true)
	matPrices[8831] = 200
	ns.ForgetPrices() -- what a scan does
	GameTooltip:Reset()
	blastRow.scripts.OnEnter(blastRow)
	check("...at the new prices after a scan", tipHas("Materials cost 5g 24s 0c"), true)
	Auctionator = oldAuctionator
	ns.ForgetPrices()
	local oldShift, oldAlt = IsShiftKeyDown, IsAltKeyDown
	ModifiedClicks = {}
	IsShiftKeyDown = function()
		return true
	end
	blastRow.scripts.OnClick(blastRow, "LeftButton")
	check("...shift-click links the spell", ModifiedClicks[1], "|cff71d5ff|Hspell:1219580|h[spell 1219580]|h|r")
	IsShiftKeyDown = function()
		return false
	end
	IsAltKeyDown = function()
		return true
	end
	blastRow.scripts.OnClick(blastRow, "LeftButton")
	check("...and alt-click puts nothing on the wishlist", ns.Wished(1219580), false)
	IsShiftKeyDown, IsAltKeyDown = oldShift, oldAlt
	ns.db.tab = "zztest"

	-- The window's own Both Factions box.
	f.both.GetChecked = function()
		return true
	end
	f.both.scripts.OnClick(f.both)
	check("the window's Both Factions box sets the option", ns.db.bothFactions, true)
	f.both.GetChecked = function()
		return false
	end
	f.both.scripts.OnClick(f.both)
	check("...and clears it", ns.db.bothFactions, false)
	ns.db.tab = "zztest"
	ns.RefreshWindow()

	-- The hub search finds the other tabs' groups and lists, and opens the window there.
	f:Hide()
	local beta
	for _, e in ipairs(ns.Search({ "beta" })) do
		if e.name == "Beta Group" then
			beta = e
		end
	end
	check("the hub search finds a tab's group by name, with its tab", beta ~= nil and plain(beta.right), "Test Tab")
	beta.open()
	check("...and its row opens the window on that tab and group", f:IsShown() and ns.CurrentTab() == "zztest" and ns.db.sel.zztest.g, "Beta Group")
	local warsong = false
	for _, e in ipairs(ns.Search({ "warsong" })) do
		warsong = warsong or e.name == "Warsong"
	end
	check("...but not the other faction's lists", warsong, false)
	-- ...and the other tabs' items by name (0.61.0; owner, 2026-12-20: "i dont see malignant root anywhere").
	local rootRow
	for _, e in ipairs(ns.Search({ "malignant" })) do
		if e.item == 282283 then
			rootRow = e
		end
	end
	check("the hub search finds an item on another tab, with its list and tab", rootRow ~= nil and plain(rootRow.text):find("Wetlands", 1, true) ~= nil and plain(rootRow.right), "World Drops")
	if rootRow then
		rootRow.open()
		check("...and its row opens the window on that list", f:IsShown() and ns.CurrentTab() == "world" and ns.db.sel.world.l, "Wetlands")
		f:Hide()
	end
	local kvItem = root.features.killvalue
	local function Destinies()
		local n = 0
		for _, e in ipairs(ns.Search({ "destiny" })) do
			n = n + (e.item == 647 and 1 or 0)
		end
		return n
	end
	-- Kill Value's search shows an item once its name is known (0.63.1): until then it stays here.
	local realName = C_Item.GetItemNameByID
	C_Item.GetItemNameByID = nil
	kvItem.SearchReset()
	check("an unnamed world drop is not left to Kill Value's search", kvItem.SearchHasItem(647), false)
	check("...so Loot Browser's search shows it", Destinies(), 1)
	C_Item.GetItemNameByID = function(id)
		return id == 647 and "Destiny" or (realName and realName(id))
	end
	kvItem.SearchReset()
	check("Kill Value's search lists Destiny, a world drop, once named", type(kvItem.SearchHasItem) == "function" and kvItem.SearchHasItem(647), true)
	check("...so Loot Browser's search leaves it to Kill Value's", Destinies(), 0)
	C_Item.GetItemNameByID = realName
	kvItem.SearchReset()
	local pg = ns.SearchPage("m:36")
	pg.rows[1].open()
	check("an instance page's Open in Loot Browser opens the window on it", ns.CurrentTab() == "dungeons" and ns.db.map, 36)
	ns.db.tab = "zztest"
	ns.RefreshWindow()
	f:Hide()
	reopen()
	check("the window reopens on the saved tab", ns.CurrentTab(), "zztest")
	f.tabs[1].scripts.OnClick(f.tabs[1])
	check("Dungeons again: its own titles and column", f.left.title.text == "Dungeons and Raids" and f.right.colHead.text, "Chance")
	ns.db.tab = "nosuchtab"
	check("a saved tab that is gone falls back to Dungeons", ns.CurrentTab(), "dungeons")
	ns.db.tab = nil
	f:Hide()

	capture(function()
		SlashCmdList.KROOLWORLDFOREVER("lootbrowser off")
	end)
	check("/kw lootbrowser off", ns.enabled, false)
	check("off closes the window", f:IsShown(), false)
	local out = capture(function()
		SlashCmdList.KROOLWORLDFOREVER_LOOTBROWSER("")
	end)
	check("off: its command only says so", f:IsShown(), false)
	capture(function()
		SlashCmdList.KROOLWORLDFOREVER("lootbrowser on")
	end)
	check("/kw lootbrowser on", ns.enabled, true)

	-- The minimap button's click opens the window, and closes it when it is open (0.55.0).
	ns.CloseWindow()
	ns.launcher.open()
	check("the minimap button opens the window", f:IsShown(), true)
	ns.launcher.open()
	check("...and closes it again", f:IsShown(), false)
	check("Minimap Button is an option, on at first", ns.db.minimap, true)
end

-- ---------------------------------------------------------------- each tab's own checks (tab_<key>.lua)
LB = { check = check, ns = ns, root = root, plain = plain, capture = capture }
for _, key in ipairs({ "crafting", "factions", "pvp", "sets", "world", "upgrades" }) do
	__include("lootbrowser/tab_" .. key .. ".lua")
end
__include("lootbrowser/wide.lua") -- the All slot, Buyable, work in slices, rows drawn in view
__include("lootbrowser/wishlist.lua") -- the wishlist and the item tooltips' lines
__include("lootbrowser/opacity.lua") -- Window Opacity and its slider

realPrint(("%d checks, %d failed"):format(count, failures))
if failures > 0 then
	error(failures .. " Loot Browser check(s) failed")
end
