-- Disenchant Value behavior checks. Runs after stubs.lua and the whole bundle.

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
local ns = root.features.disenchant

-- Materials of table 4 (green armor, item level 26-30): Soul Dust 75% 1-2, Greater Astral
-- Essence 20% 1-2, Large Glimmering Shard 5%.
local SOUL, ASTRAL, GLIMMER = 11083, 11082, 11084
local function SetPrices()
	wipe(Prices)
	wipe(LinkPrices)
	Prices[SOUL], Prices[ASTRAL], Prices[GLIMMER] = 1000, 5000, 3000
end
local EXPECTED = 0.75 * 1.5 * 1000 + 0.2 * 1.5 * 5000 + 0.05 * 3000 -- 2775

-- Items new to Forever (not in the 1.12 data) and one classic exception.
local CHEST, SWORD, RING = 900001, 900002, 1189
Items[CHEST] = { name = "Forever Chestguard", quality = 2, ilvl = 28, sell = 500, class = 4, bind = 2 }
Items[SWORD] = { name = "Forever Blade", quality = 2, ilvl = 28, sell = 600, class = 2, bind = 2 }
Items[RING] = { name = "Overseer's Ring", quality = 2, ilvl = 20, sell = 300, class = 4, bind = 2 }
Items[900003] = { name = "Plain Shirt", quality = 1, ilvl = 28, sell = 10, class = 4, bind = 0 }
Items[900004] = { name = "Strange Dust", quality = 1, ilvl = 10, sell = 0, class = 7, bind = 0 }

local function Lines(tt)
	local all = {}
	for _, l in ipairs(tt.left) do
		all[#all + 1] = l
	end
	for _, l in ipairs(tt.right) do
		all[#all + 1] = l
	end
	for _, l in ipairs(tt.lines) do
		all[#all + 1] = l
	end
	return all
end
local function RightOf(tt, label)
	for i, l in ipairs(tt.left) do
		if tostring(l):find(label, 1, true) then
			return tt.right[i]
		end
	end
	return nil
end
local function BestLine(tt)
	for _, l in ipairs(tt.lines) do
		if tostring(l):find("Best:", 1, true) then
			return l
		end
	end
	return nil
end

-- ---------------------------------------------------------------- lifecycle

FireEvent("ADDON_LOADED", "KroolWorldForever")
local db = KroolWorldForeverDB.features.disenchant
check("feature slice created", type(db), "table")
check("on by default", db.enabled, true)
check("tooltip on by default", db.tooltip, true)
check("no Say What Pays Best option (dropped in 0.20.0)", db.best, nil)
check("materials on Shift by default", db.mats, false)
capture(function()
	FireEvent("PLAYER_LOGIN")
end)
check("enabled after login", ns.enabled, true)
check("item tooltip hooked", has(TooltipChains[Enum.TooltipDataType.Item] or {}, tostring(ns.OnItemTooltip)), true)
local hooks = #TooltipChains[Enum.TooltipDataType.Item]
ns.OnEnable()
check("hooked once only", #TooltipChains[Enum.TooltipDataType.Item], hooks)
check("/kwd registered", SLASH_KROOLWORLDFOREVER_DISENCHANT1, "/kwd")
check("hub icon", ns.icon, "Interface\\Icons\\INV_Enchant_Disenchant")
check("hub blurb", type(ns.blurb), "string")

-- ---------------------------------------------------------------- tables

check("green armor 28 -> table 4", ns.TableFor(CHEST, 2, 4, 28), 4)
check("green weapon 28 -> table 24", ns.TableFor(SWORD, 2, 2, 28), 24)
check("green armor 23 -> table 3", ns.TableFor(0, 2, 4, 23), 3)
check("green armor 5 -> table 1", ns.TableFor(0, 2, 4, 5), 1)
check("below the first band uses it", ns.TableFor(0, 2, 4, 2), 1)
check("green armor 80 -> top band", ns.TableFor(0, 2, 4, 80), 11)
check("blue armor 60 -> table 48", ns.TableFor(0, 3, 4, 60), 48)
check("blue weapon 66 -> table 49", ns.TableFor(0, 3, 2, 66), 49)
check("epic weapon 70 -> table 65", ns.TableFor(0, 4, 2, 70), 65)
check("white item: none", ns.TableFor(0, 1, 4, 28), nil)
check("legendary: none", ns.TableFor(0, 5, 2, 70), nil)
check("trade goods: none", ns.TableFor(0, 2, 7, 28), nil)
check("classic item that cannot be disenchanted", ns.TableFor(RING, 2, 4, 20), nil)
check("Lesser Magic Wand cannot either", ns.TableFor(11287, 2, 2, 15), nil)
local exId, exEntry
for id, entry in pairs(ns.Data.items) do
	if entry > 0 then
		exId, exEntry = id, entry
		break
	end
end
local exQuality = exEntry and (exEntry <= 31 and 2 or exEntry <= 50 and 3 or 4)
check("a classic exception keeps its own table", exId and ns.TableFor(exId, exQuality, 4, 1), exEntry)
local bandId
for id, entry in pairs(ns.Data.items) do
	if entry == 4 then
		bandId = id
		break
	end
end
check("a classic item ignores the item level the client reports", bandId and ns.TableFor(bandId, 2, 4, 60), 4)
local listed = 0
for _ in pairs(ns.Data.items) do
	listed = listed + 1
end
-- 7994 classic pieces, less the 31 whose quality or item level Forever 71139 changed (left to the
-- bands), and 770 more that Forever's data says cannot be disenchanted (listed with 0; 766 until 71427)
check("every classic piece Forever kept, and Forever's cannot-disenchant items, are listed", listed, 8733)
-- Forever's NO_DISENCHANT flag, its tabards and cosmetics, and classic gear it made Miscellaneous
check("Forever's flag: Theramore Signet is not disenchanted", ns.Data.items[271908], 0)
check("so it has no table", ns.TableFor(271908, 3, 4, 63), nil)
check("flagged classic gear loses its 1.12 table: Jom Gabbar", ns.Data.items[23570], 0)
check("a tabard: Tabard of Mastery", ns.Data.items[191481], 0)
check("cosmetic armor: Master Angler's Fishing Hat", ns.Data.items[276272], 0)
check("Miscellaneous on Forever: Dimensional Ripper - Everlook", ns.Data.items[18984], 0)
Items[271908] = { name = "Theramore Signet", quality = 3, ilvl = 63, sell = 0, class = 4, bind = 1 }
check("and its tooltip has no Disenchant line", has(ShowItem(271908).left, "Disenchant"), false)
-- Forever gave a classic item another quality (a green became blue): its Forever values choose
check("Forever made a classic green blue: the blue band", bandId and ns.TableFor(bandId, 3, 4, 28), 42)
check("quality unknown: the classic table stays", bandId and ns.TableFor(bandId, nil, 4, 60), 4)
-- Forever's new brackets for blue items of item level 5-20: shown, but marked unconfirmed
local lowBlue = ns.Evaluate(0, 3, 4, 18)
check("low blue: Small Glimmering Shard", lowBlue and lowBlue.entry, 41)
check("low blue: unconfirmed", lowBlue and lowBlue.unsure, true)
check("blue at 21: confirmed", (ns.Evaluate(0, 3, 4, 21) or {}).unsure, nil)
check("green at 18: confirmed", (ns.Evaluate(0, 2, 4, 18) or {}).unsure, nil)
local LOWBLUE = 900077
Items[LOWBLUE] = { name = "Forever Shoulders", quality = 3, ilvl = 18, sell = 400, class = 4, bind = 2 }
check("low blue tooltip says unconfirmed", has(ShowItem(LOWBLUE).left, "unconfirmed on Forever"), true)
check("a classic green tooltip does not", has(ShowItem(CHEST).left, "unconfirmed"), false)
check("blue 69+ table has the Large Brilliant Shard", ns.Data.tables[50][1][1], 14344)
for entry, rows in pairs(ns.Data.tables) do
	local sum = 0
	for _, r in ipairs(rows) do
		sum = sum + r[2]
	end
	if sum > 1.0001 then
		check("table " .. entry .. " sums to at most 100%", sum, 1)
	end
end
check("every material has a name", ns.Data.mats[SOUL], "Soul Dust")

-- ---------------------------------------------------------------- value

SetPrices()
local e = ns.Evaluate(CHEST, 2, 4, 28)
check("value: expected worth", math.floor(e.value + 0.5), EXPECTED)
check("value: three materials", #e.rows, 3)
check("value: rows by chance", e.rows[1].id, SOUL)
Prices[GLIMMER] = nil
check("rare material without a price counts as 0", math.floor(ns.Evaluate(CHEST, 2, 4, 28).value + 0.5), EXPECTED - 150)
SetPrices()
Prices[SOUL] = nil
e = ns.Evaluate(CHEST, 2, 4, 28)
check("main material without a price: no value", e.value, nil)
check("and it is named", e.missing, "Soul Dust")
ItemNames[SOUL] = "Seelenstaub"
check("names come from the client when loaded", ns.Evaluate(CHEST, 2, 4, 28).missing, "Seelenstaub")
ItemNames[SOUL] = nil
AuctionatorOn(false)
e = ns.Evaluate(CHEST, 2, 4, 28)
check("no Auctionator: no value", e.value, nil)
check("no Auctionator: known", e.hasAH, false)
AuctionatorOn(true)
SetPrices()

check("best: disenchant", ns.Best(2775, 2000, 500), "disenchant")
check("best: auction", ns.Best(2775, 4000, 500), "auction")
check("best: vendor beats the cut", ns.Best(1000, nil, 1000), "vendor")
check("best: tie goes to less work", ns.Best(1000, 1000, nil), "auction")
check("best: nothing known", ns.Best(nil, nil, nil), nil)

-- ---------------------------------------------------------------- tooltip

SetPrices()
LinkPrices["item:" .. CHEST] = 2000
local tt = ShowItem(CHEST)
check("tooltip: disenchant line", RightOf(tt, "Disenchant") ~= nil, true)
check("tooltip: worth", tostring(RightOf(tt, "Disenchant")):find("27s", 1, true) ~= nil, true)
check("tooltip: no Best line (owner, 2026-11-16)", BestLine(tt), nil)
local function LabelOf(t)
	for _, l in ipairs(t.left) do
		if tostring(l):find("Disenchant", 1, true) then
			return tostring(l)
		end
	end
end
check("tooltip: the label has no icon", LabelOf(tt) and LabelOf(tt):find("|T", 1, true), nil)
check("tooltip: materials hidden without Shift", has(tt.left, "Soul Dust"), false)
LinkPrices["item:" .. CHEST] = 9000
check("tooltip: a pricey green still has no Best line", BestLine(ShowItem(CHEST)), nil)
LinkPrices["item:" .. CHEST] = 2000

ShiftDown = true
tt = ShowItem(CHEST)
ShiftDown = false
check("Shift lists the materials", has(tt.left, "Soul Dust 1-2, 75%"), true)
check("with each price", has(tt.right, "each"), true)
check("and the shard chance", has(tt.left, "Large Glimmering Shard, 5%"), true)

root.SetOption(ns, "mats", true)
check("option: materials always", has(ShowItem(CHEST).left, "Soul Dust"), true)
root.SetOption(ns, "mats", false)
check("option: value shown", RightOf(ShowItem(CHEST), "Disenchant") ~= nil, true)
root.SetOption(ns, "tooltip", false)
check("option: tooltip off", #Lines(ShowItem(CHEST)), 0)
root.SetOption(ns, "tooltip", true)

-- weapons lean to essences
tt = ShowItem(SWORD)
check("weapon: worth uses table 24", RightOf(tt, "Disenchant") ~= nil, true)

-- bound items
Items[CHEST].bind = 1
CanDisenchant = false
tt = ShowItem(CHEST)
check("bind on pickup: value shown", RightOf(tt, "Disenchant") ~= nil, true)
CanDisenchant = true
check("bound, you enchant: value shown", RightOf(ShowItem(CHEST), "Disenchant") ~= nil, true)
CanDisenchant = false
Items[CHEST].bind = 2
check("a secret line does not break it", RightOf(ShowItem(CHEST, { lines = { { leftText = Secret() } } }), "Disenchant") ~= nil, true)

-- unknown and missing data
Prices[SOUL] = nil
tt = ShowItem(CHEST)
check("missing main price: says which", tostring(RightOf(tt, "Disenchant")):find("no price for Soul Dust", 1, true) ~= nil, true)
SetPrices()
AuctionatorOn(false)
tt = ShowItem(CHEST)
check("no Auctionator: says so", tostring(RightOf(tt, "Disenchant")):find("needs Auctionator", 1, true) ~= nil, true)
ShiftDown = true
check("no Auctionator: Shift still lists materials", has(ShowItem(CHEST).left, "Soul Dust"), true)
ShiftDown = false
AuctionatorOn(true)

-- Loot Browser says where this real ring comes from: its lines are not this feature's.
local lb = __ns.features.lootbrowser
__ns.SetOption(lb, "whereTip", false)
check("classic item that cannot be disenchanted: nothing", #Lines(ShowItem(RING)), 0)
__ns.SetOption(lb, "whereTip", true)
check("white item: nothing", #Lines(ShowItem(900003)), 0)
check("trade goods: nothing", #Lines(ShowItem(900004)), 0)
check("uncached item: nothing", #Lines(ShowItem(123456)), 0)
-- A recipe at a vendor, at auction or in chat: GetItem() returns the link of the gear it makes.
local RECIPE = 900005
Items[RECIPE] = { name = "Pattern: Forever Chestguard", quality = 2, ilvl = 28, sell = 100, class = 9, bind = 0 }
check("a recipe that makes a green: no Disenchant line", has(ShowItem(RECIPE, nil, nil, "item:" .. CHEST).left, "Disenchant"), false)
check("the green it makes still has one", RightOf(ShowItem(CHEST), "Disenchant") ~= nil, true)
do
	local asked, realInfo = {}, C_Item.GetItemInfo
	C_Item.GetItemInfo = function(item)
		asked[tostring(item)] = true
		return realInfo(item)
	end
	local own = "item:" .. CHEST .. ":0:0:0"
	local tt = ShowItem(CHEST, nil, nil, own)
	C_Item.GetItemInfo = realInfo
	check("the item's own link is still read", asked[own], true)
	check("and valued", RightOf(tt, "Disenchant") ~= nil, true)
end
check("secret id: nothing", #Lines(ShowItem(Secret())), 0)
check("other tooltips: nothing", #Lines(ShowItem(CHEST, nil, {})), 0)
ItemInfoErrors = true
local okErr = pcall(ShowItem, CHEST)
ItemInfoErrors = false
check("item info error stays inside", okErr, true)
Auctionator.API.v1.GetAuctionPriceByItemID = function()
	error("auctionator broke")
end
okErr = pcall(ShowItem, CHEST)
check("Auctionator error stays inside", okErr, true)
AuctionatorOn(true)
SetPrices()
LinkPrices["item:" .. CHEST] = 2000

-- ---------------------------------------------------------------- price age

check("shared: 3 days is not old", root.AuctionStale(3), false)
check("shared: 4 days is old", root.AuctionStale(4), true)
check("shared: unknown age is not old", root.AuctionStale(nil), false)
check("seen today", root.SeenText(0), "seen today")
check("seen yesterday", root.SeenText(1), "seen yesterday")
check("seen days ago", root.SeenText(6), "seen 6 days ago")
check("unknown age: no text", root.SeenText(nil), nil)

SetPrices()
LinkPrices["item:" .. CHEST] = 2000
Ages[SOUL], Ages[ASTRAL], Ages[GLIMMER] = 0, 1, 0
e = ns.Evaluate(CHEST, 2, 4, 28)
check("age: fresh materials are not old", e.stale, nil)
check("age: each row carries its age", e.rows[2].age, 1)
tt = ShowItem(CHEST)
check("age: fresh value line unmarked", tostring(RightOf(tt, "Disenchant")):find("old prices", 1, true), nil)
Ages[GLIMMER] = 9
check("age: an old rare shard does not mark the value", ns.Evaluate(CHEST, 2, 4, 28).stale, nil)
Ages[ASTRAL] = 5
e = ns.Evaluate(CHEST, 2, 4, 28)
check("age: an old main material marks the value", e.stale, 5)
check("age: the value is still counted", math.floor(e.value + 0.5), EXPECTED)
tt = ShowItem(CHEST)
check("age: value line says old prices", tostring(RightOf(tt, "Disenchant")):find("(old prices)", 1, true) ~= nil, true)
ShiftDown = true
tt = ShowItem(CHEST)
ShiftDown = false
check("age: Shift list dates the old material", has(tt.right, "seen 5 days ago"), true)
check("age: and only old ones", has(tt.right, "seen today"), false)
Ages[SOUL], Ages[ASTRAL], Ages[GLIMMER] = 0, 0, 0

-- /kwd and the hub
Ages[ASTRAL] = 5
local outAge = capture(function()
	SlashCmdList.KROOLWORLDFOREVER_DISENCHANT("")
end)
check("/kwd dates every priced material", has(outAge, "Soul Dust: ") and has(outAge, "seen today"), true)
check("/kwd shows the old one", has(outAge, "seen 5 days ago"), true)
check("hub: counts old prices", ns.HubStatus():find("1 over 3 days old", 1, true) ~= nil, true)
Ages[ASTRAL] = 0
check("hub: nothing old, nothing said", ns.HubStatus(), "Prices for 3 of 24 materials")
wipe(Ages)

-- ---------------------------------------------------------------- on/off

capture(function()
	SlashCmdList.KROOLWORLDFOREVER("disenchant off")
end)
check("/kw disenchant off", ns.enabled, false)
check("off: silent", #Lines(ShowItem(CHEST)), 0)
capture(function()
	SlashCmdList.KROOLWORLDFOREVER("disenchant on")
end)
check("/kw disenchant on", ns.enabled, true)
check("on: back", RightOf(ShowItem(CHEST), "Disenchant") ~= nil, true)

-- ---------------------------------------------------------------- hub and slash

check("hub: priced count", ns.HubStatus(), "Prices for 3 of 24 materials")
wipe(Prices)
check("hub: no prices yet", ns.HubStatus():find("scan the auction house", 1, true) ~= nil, true)
AuctionatorOn(false)
check("hub: needs Auctionator", ns.HubStatus():find("Needs Auctionator", 1, true) ~= nil, true)
local out = capture(function()
	SlashCmdList.KROOLWORLDFOREVER_DISENCHANT("")
end)
check("/kwd without Auctionator says so", has(out, "not installed"), true)
AuctionatorOn(true)
SetPrices()
out = capture(function()
	SlashCmdList.KROOLWORLDFOREVER_DISENCHANT("")
end)
check("/kwd lists material prices", has(out, "Soul Dust: "), true)
check("/kwd marks unpriced ones", has(out, "no price"), true)
OpenedCategory = nil
capture(function()
	SlashCmdList.KROOLWORLDFOREVER_DISENCHANT("options")
end)
check("/kwd options opens settings", OpenedCategory, "Disenchant Value")

-- ---------------------------------------------------------------- what disenchanting gives

check("records start empty", #db.seen, 0)
out = capture(function()
	SlashCmdList.KROOLWORLDFOREVER_DISENCHANT("seen")
end)
check("/kwd seen with none", has(out, "no disenchants recorded yet"), true)
-- Disenchant cast on the chestguard in bag 0, slot 3: it locks, the cast succeeds, loot opens
BagItems[3] = { hyperlink = "|cff1eff00|Hitem:" .. CHEST .. "::::::::|h[Forever Chestguard]|h|r", isLocked = true }
LootSlots = { { link = "|Hitem:" .. SOUL .. "|h", source = "Item-0-0-0-1", count = 2 } }
capture(function()
	FireEvent("ITEM_LOCK_CHANGED", 0, 3)
	FireEvent("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-1", 13262)
	FireEvent("LOOT_READY")
	FireEvent("LOOT_OPENED")
end)
local rec = db.seen[1]
check("a disenchant is recorded once", #db.seen, 1)
check("its item", rec and rec.item, CHEST)
check("its quality and item level", rec and rec.q == 2 and rec.il == 28, true)
check("the table used", rec and rec.de, 4)
check("what came out", rec and rec.mats[SOUL], 2)
check("as the table lists", rec and ns.SeenMatches(rec), true)
-- a material the table does not list
LootSlots = { { link = "|Hitem:10940|h", source = "Item-0-0-0-2", count = 1 } }
capture(function()
	FireEvent("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-2", 13262)
	FireEvent("LOOT_OPENED")
end)
check("outside the table: flagged", db.seen[2] and ns.SeenMatches(db.seen[2]), false)
-- other casts, other units, a loot window long after, secrets: nothing
local okSecret = pcall(function()
	capture(function()
		FireEvent("UNIT_SPELLCAST_SUCCEEDED", "party1", "Cast-3", 13262)
		FireEvent("LOOT_OPENED")
		FireEvent("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-4", 12345)
		FireEvent("LOOT_OPENED")
		FireEvent("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-5", 13262)
		Clock = Clock + 30
		FireEvent("LOOT_OPENED")
		FireEvent("UNIT_SPELLCAST_SUCCEEDED", Secret(), Secret(), Secret())
		FireEvent("ITEM_LOCK_CHANGED", Secret(), Secret())
		FireEvent("ITEM_LOCK_CHANGED", 16) -- an equipped slot
	end)
end)
check("other casts and secrets: no error", okSecret, true)
check("other casts and late windows: nothing recorded", #db.seen, 2)
out = capture(function()
	SlashCmdList.KROOLWORLDFOREVER_DISENCHANT("seen")
end)
check("/kwd seen counts them", has(out, "2 disenchants recorded: 1 match the tables, 1 gave something they do not list"), true)
check("/kwd seen lists them", has(out, "not in the table"), true)
-- a classic green the client shows as blue is noted
local pinnedGreen
for id, entry in pairs(ns.Data.items) do
	if entry == 4 then
		pinnedGreen = id
		break
	end
end
Items[pinnedGreen] = { name = "Changed Vest", quality = 3, ilvl = 28, sell = 500, class = 4, bind = 2 }
ShowItem(pinnedGreen)
check("a classic item Forever changed is noted", db.changed[pinnedGreen] and db.changed[pinnedGreen].was, 4)
check("with its Forever quality", db.changed[pinnedGreen] and db.changed[pinnedGreen].q, 3)
local recorderErrors = {}
for _, e in ipairs(KroolWorldForeverDB.errors or {}) do
	local w = tostring(e.where)
	if w:find("LOOT") or w:find("SPELLCAST") or w:find("ITEM_LOCK") or w == "loot" then
		recorderErrors[#recorderErrors + 1] = tostring(e.feature) .. " " .. w .. ": " .. tostring(e.message)
	end
end
check("the recorder (and Kill Value's loot reader) log no errors", table.concat(recorderErrors, "; "), "")

-- ---------------------------------------------------------------- shared prices

check("money format", root.Money(2775), "|cffc7c7cf27s|r |cffeda55f75c|r")
check("Kill Value uses the shared money format", root.public.KillValue.Money, root.Money)
check("Kill Value uses the shared Auctionator lookup", root.public.KillValue.AuctionPrice(SOUL), 1000)
LinkPrices["item:" .. CHEST] = 2000
check("link lookup", root.AuctionPrice("item:" .. CHEST), 2000)
AuctionatorOn(false)
check("no Auctionator: no price", root.AuctionPrice(SOUL), nil)
AuctionatorOn(true)

-- ---------------------------------------------------------------- Auctionator's own line
-- Auctionator 348 and later can show a Disenchant line on classic-level items: ours steps aside.
check("Hide When Auctionator Shows Its Own is on by default", db.yield, true)
check("no Auctionator line: ours shows", has(ShowItem(CHEST).left, "Disenchant"), true)
PriorLines = { "Forever Chestguard", "Auction", "Disenchant" }
check("Auctionator's line is on the tooltip: ours is not added", #ShowItem(CHEST).left, 0)
PriorLines = { "Disenchant x5" }
check("with a stack count too", #ShowItem(CHEST).left, 0)
PriorLines = { "Disenchanting requires Enchanting (25)" }
check("another line that starts alike is not Auctionator's", has(ShowItem(CHEST).left, "Disenchant"), true)
AUCTIONATOR_L_DISENCHANT = "Entzaubern"
PriorLines = { "Entzaubern" }
check("Auctionator's label in another language", #ShowItem(CHEST).left, 0)
PriorLines = { "Disenchant" }
check("and only that label then", has(ShowItem(CHEST).left, "Disenchant"), true)
AUCTIONATOR_L_DISENCHANT = nil
ns.db.yield = false
check("option off: both show", has(ShowItem(CHEST).left, "Disenchant"), true)
ns.db.yield = true
PriorLines = { Secret("Disenchant") }
local okSecret, ttSecret = pcall(ShowItem, CHEST)
check("a secret line is skipped without an error", okSecret and has(ttSecret.left, "Disenchant"), true)
PriorLines = { "Disenchant" }
AuctionatorOn(false)
check("without Auctionator the line is nobody's: ours shows", has(ShowItem(CHEST).left, "Disenchant"), true)
AuctionatorOn(true)
PriorLines = {}

realPrint(("%d checks, %d failed"):format(count, failures))
if failures > 0 then
	error(failures .. " check(s) failed")
end
