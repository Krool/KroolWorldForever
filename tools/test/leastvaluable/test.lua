-- Least Valuable behavior checks. Runs after stubs.lua and the whole bundle.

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
local ns = root.features.leastvaluable

-- ---------------------------------------------------------------- fixtures

-- Greys and whites.
local FANG, SCALE, CLOTH, WATER = 900101, 900102, 900103, 900104
Items[FANG] = { name = "Broken Fang", quality = 0, sell = 3, class = 15 }
Items[SCALE] = { name = "Dull Scale", quality = 0, sell = 5, class = 15 }
Items[CLOTH] = { name = "Linen Cloth", quality = 1, sell = 13, class = 7 }
Items[WATER] = { name = "Refreshing Spring Water", quality = 1, sell = 1, class = 0 }
-- Things never marked (ids and classes from the 1.12 data).
local HEARTH, PICK, POLE, ROD, FEATHER, ANKH, ARROW, KEY, QUESTITEM =
	6948, 2901, 6256, 6218, 17056, 17030, 2512, 900110, 900111
Items[HEARTH] = { name = "Hearthstone", quality = 1, sell = 0, class = 15 }
Items[PICK] = { name = "Mining Pick", quality = 1, sell = 16, class = 2, sub = 14 }
Items[POLE] = { name = "Fishing Pole", quality = 1, sell = 4, class = 2, sub = 20 }
Items[ROD] = { name = "Runed Copper Rod", quality = 1, sell = 24, class = 7 }
Items[FEATHER] = { name = "Light Feather", quality = 1, sell = 7, class = 15 }
Items[ANKH] = { name = "Ankh", quality = 1, sell = 500, class = 5 }
Items[ARROW] = { name = "Rough Arrow", quality = 1, sell = 1, class = 6, sub = 2 }
Items[KEY] = { name = "Old Key", quality = 1, sell = 1, class = 13 }
Items[QUESTITEM] = { name = "Gnoll Paw", quality = 1, sell = 1, class = 12 }
-- Forever's class reagents are Miscellaneous > Reagent (15.1); Blinding Powder is 15.0 (Item, 71139).
local FLASH, BLIND = 5140, 5530
Items[FLASH] = { name = "Flash Powder", quality = 1, sell = 6, class = 15, sub = 1 }
Items[BLIND] = { name = "Blinding Powder", quality = 1, sell = 12, class = 15, sub = 0 }
local CLAM, LETTER, SETGEAR = 900112, 900113, 900114
Items[CLAM] = { name = "Small Barnacled Clam", quality = 1, sell = 2, class = 15 }
Items[LETTER] = { name = "A Sealed Letter", quality = 1, sell = 2, class = 15 } -- starts a quest
Items[SETGEAR] = { name = "Worn Belt", quality = 1, sell = 2, class = 4, ilvl = 10 }
-- Greens: one known to the disenchant tables by level (armor 28 -> table 4), one not gear.
local CHEST, TRINKET = 900120, 900121
Items[CHEST] = { name = "Forever Chestguard", quality = 2, ilvl = 28, sell = 500, class = 4 }
Items[TRINKET] = { name = "Shiny Bauble", quality = 2, sell = 40, class = 15 }
-- Table 4's materials (see the disenchant suite): 0.75*1.5*1000 + 0.2*1.5*5000 + 0.05*3000.
local SOUL, ASTRAL, GLIMMER = 11083, 11082, 11084
local DE_VALUE = 2775
local function MatPrices()
	Prices[SOUL], Prices[ASTRAL], Prices[GLIMMER] = 1000, 5000, 3000
end

local function Mark()
	ns.Refresh()
	local m = ns.mark
	return m and Items[m.id].name or nil
end
local function Why(bag, slot)
	local e, why = ns.SlotValue(bag, slot)
	return e and "counted" or why
end

-- ---------------------------------------------------------------- lifecycle

FireEvent("ADDON_LOADED", "KroolWorldForever")
local db = KroolWorldForeverDB.features.leastvaluable
check("feature slice created", type(db), "table")
check("on by default", db.enabled, true)
check("coin on by default", db.glow, true)
check("tooltip on by default", db.tooltip, true)
check("ignore list made", type(db.ignore), "table")
capture(function()
	FireEvent("PLAYER_LOGIN")
end)
check("enabled after login", ns.enabled, true)
check("item tooltip hooked", has(TooltipChains[Enum.TooltipDataType.Item] or {}, tostring(ns.OnItemTooltip)), true)
local hooks = #TooltipChains[Enum.TooltipDataType.Item]
local drawn = ContainerFrameCombinedBags.UpdateItems
ns.OnEnable()
check("tooltip hooked once only", #TooltipChains[Enum.TooltipDataType.Item], hooks)
check("bag redraw hooked once only", ContainerFrameCombinedBags.UpdateItems, drawn)
check("close callbacks registered", #(Callbacks["ContainerFrame.CloseBag"] or {}), 1)
check("/kwl registered", SLASH_KROOLWORLDFOREVER_LEASTVALUABLE1, "/kwl")
check("hub icon", ns.icon, "Interface\\Icons\\INV_Misc_Coin_01")
check("hub blurb", type(ns.blurb), "string")

-- ---------------------------------------------------------------- value

EmptyBags()
check("empty bags: nothing marked", Mark(), nil)
check("empty bags: hub says so", ns.HubStatus():find("Nothing to mark", 1, true) ~= nil, true)

-- Stack size counts: ten 3c fangs (30c) are worth more than one 5c scale.
Put(0, 1, { id = FANG, count = 10 })
Put(0, 2, { id = SCALE, count = 1 })
check("the whole stack counts", Mark(), "Dull Scale")
check("value is the stack's", ns.mark.value, 5)
Put(0, 2, { id = SCALE, count = 7 }) -- 35c
check("a bigger stack is worth more", Mark(), "Broken Fang")
check("unit and count kept", ns.mark.unit .. "x" .. ns.mark.count, "3x10")
check("how: vendor", ns.mark.how, "vendor")

-- Equal values: the first slot in bag order.
EmptyBags()
Put(0, 3, { id = SCALE })
Put(0, 1, { id = SCALE })
Mark()
check("ties go to the first slot", ns.mark.slot, 1)

-- Two part stacks of one item: each slot on its own, the smaller is the cheaper.
EmptyBags()
Put(0, 1, { id = FANG, count = 4 })
Put(0, 2, { id = FANG, count = 2 })
Mark()
check("part stacks count apart", ns.mark.slot .. ":" .. ns.mark.value, "2:6")

-- An auction price beats the vendor's after the 5% cut.
EmptyBags()
Put(0, 1, { id = CLOTH, count = 2 }) -- vendor 26c
Put(0, 2, { id = FANG, count = 10 }) -- vendor 30c
Prices[CLOTH] = 100 -- 95c net each
check("auction price counted", Mark(), "Broken Fang")
local e = ns.SlotValue(0, 1)
check("auction after the cut", e.value, 190)
check("how: auction", e.how, "auction")
Prices[CLOTH] = 10 -- 9.5c net: the vendor's 13c wins
e = ns.SlotValue(0, 1)
check("vendor wins when it pays more", e.how .. ":" .. e.value, "vendor:26")
Prices[CLOTH] = nil
e = ns.SlotValue(0, 1)
check("a white with no auction price: vendor, said so", e.noAuction, true)
check("detail says no auction price", ns.Detail(e):find("no auction price", 1, true) ~= nil, true)
e = ns.SlotValue(0, 2)
check("a grey with no auction price: nothing said", e.noAuction, nil)

-- Old auction prices still count, and say how old.
Prices[CLOTH], Ages[CLOTH] = 100, 5
e = ns.SlotValue(0, 1)
check("old price kept", e.stale, 5)
check("old price dated", ns.Detail(e):find("seen 5 days ago", 1, true) ~= nil, true)
Prices[CLOTH], Ages[CLOTH] = nil, nil

-- A bait listing (0.41.0): one cheap listing under 0.75 x the usual price (Market Movers' record,
-- root.PriceInfo) must not make the item the least valuable; it is valued at the usual price.
do
	local realInfo = root.PriceInfo
	local Info = {}
	root.PriceInfo = function(id)
		return Info[id]
	end
	check("the threshold is shared", root.LOW_LISTING, 0.75)
	-- CLOTH x2 (vendor 13c each), FANG x10 (vendor 3c each = 30c)
	Prices[CLOTH] = 5 -- a bait listing: worth 4c net each at that price, 8c for two
	check("no record: the lone low listing stands (vendor 26c beats it)", ns.SlotValue(0, 1).how, "vendor")
	Prices[CLOTH] = 1
	Info[CLOTH] = { usual = 200, units = 3 }
	e = ns.SlotValue(0, 1)
	check("bait: valued at the usual price", e.how, "auction")
	check("...after the cut, both units", e.value, 380)
	check("...the low listing is kept", e.low, 1)
	check("...and the usual price", e.usual, 200)
	check("...not marked least valuable", Mark(), "Broken Fang")
	local detail = ns.Detail(e)
	check("detail says low listing", detail:find("low listing", 1, true) ~= nil, true)
	check("...with the listing and the usual price", detail:find(root.Money(1), 1, true) ~= nil and detail:find("usually " .. root.Money(200), 1, true) ~= nil, true)
	Prices[CLOTH] = 150 -- exactly 0.75 x usual: a real price
	e = ns.SlotValue(0, 1)
	check("at 0.75 x usual the listing stands", e.low, nil)
	check("...its own price after the cut", e.value, 285)
	Prices[CLOTH] = 160
	e = ns.SlotValue(0, 1)
	check("over the threshold: its own price", e.value, 304)
	check("...no low mark", e.low, nil)
	Prices[CLOTH] = 1
	Info[CLOTH] = { units = 3 } -- no usual price yet
	e = ns.SlotValue(0, 1)
	check("a record without a usual price changes nothing", e.how, "vendor")
	check("...no low mark", e.low, nil)
	root.PriceInfo = realInfo
	check("without Market Movers: nothing changes", ns.SlotValue(0, 1).low, nil)
	Prices[CLOTH] = nil
end

-- Greens: disenchant counts only when you can disenchant, bound or not (0.34.2).
EmptyBags()
MatPrices()
Put(0, 1, { id = CHEST })
CanDisenchant = false
local noDE, why = ns.SlotValue(0, 1)
check("unbound green, no enchanter: no disenchant value, so unpriced", noDE == nil and why, "unpriced")
Prices[CHEST] = 900
e = ns.SlotValue(0, 1)
check("unbound green, no enchanter: its auction price", e.how, "auction")
Prices[CHEST] = nil
CanDisenchant = true
e = ns.SlotValue(0, 1)
check("unbound green, enchanter: disenchant value", e.how .. ":" .. e.value, "disenchant:" .. DE_VALUE * 0.95)
Put(0, 1, { id = CHEST, bound = true })
CanDisenchant = false
e = ns.SlotValue(0, 1)
check("bound green, no enchanter: vendor", e.how .. ":" .. e.value, "vendor:500")
CanDisenchant = true
e = ns.SlotValue(0, 1)
check("bound green, enchanter: disenchant", e.how, "disenchant")
check("a classic green's disenchant is not marked unconfirmed", e.unsure, nil)
check("its detail does not say unconfirmed", ns.Detail(e):find("unconfirmed", 1, true), nil)
-- A low blue (item level 20 or less): Forever's disenchant brackets for it are unmeasured.
local LOWBLUE = 900077
Items[LOWBLUE] = { name = "Forever Shoulders", quality = 3, ilvl = 18, sell = 400, class = 4 }
Prices[10978] = 3000 -- Small Glimmering Shard, the low blue bracket
Put(0, 1, { id = LOWBLUE })
e = ns.SlotValue(0, 1)
check("low blue: priced by disenchant", e.how, "disenchant")
check("low blue: unsure carried", e.unsure, true)
check("low blue: detail says unconfirmed", ns.Detail(e):find("(unconfirmed)", 1, true) ~= nil, true)
Put(0, 1, { id = LOWBLUE, bound = true })
CanDisenchant = false
check("low blue priced at the vendor: not unsure", (ns.SlotValue(0, 1)).unsure, nil)
Prices[10978] = nil
CanDisenchant = true
Put(0, 1, { id = CHEST, bound = true })
CanDisenchant = false
wipe(Prices)
Put(0, 1, { id = CHEST })
check("unbound green, nothing priced: left out", Why(0, 1), "unpriced")
Put(0, 1, { id = TRINKET })
check("unbound green, not gear, no price: left out", Why(0, 1), "unpriced")
Prices[TRINKET] = 2000
check("unbound green with an auction price: counted", Why(0, 1), "counted")
Prices[TRINKET] = nil
Put(0, 1, { id = TRINKET, bound = true })
check("bound green: its vendor price is all there is", Why(0, 1), "counted")

-- What never counts.
local never = {
	{ HEARTH, {}, "nosale", "Hearthstone" },
	{ PICK, {}, "tool", "Mining Pick (weapon subclass 14)" },
	{ POLE, {}, "tool", "fishing pole (subclass 20)" },
	{ ROD, { bound = true }, "tool", "enchanting rod (by id)" },
	{ FEATHER, {}, "reagent", "Light Feather (class 15, by id)" },
	{ ANKH, {}, "reagent", "Ankh (class 5)" },
	{ FLASH, {}, "reagent", "Flash Powder (Miscellaneous > Reagent on Forever)" },
	{ BLIND, {}, "reagent", "Blinding Powder (Miscellaneous > Junk on Forever, by id)" },
	{ ARROW, { count = 200 }, "ammo", "arrows" },
	{ KEY, {}, "key", "keys" },
	{ QUESTITEM, {}, "quest", "quest item (class 12)" },
	{ LETTER, { questID = 123 }, "quest", "item that starts a quest" },
	{ WATER, { quest = true }, "quest", "item the quest log wants" },
	{ CLAM, { loot = true }, "openable", "unopened clam" },
	{ SETGEAR, { set = true }, "set", "equipment-set gear" },
	{ SCALE, { noValue = true }, "nosale", "no sell value and no other price" },
	{ FANG, { secret = true }, "empty", "a secret item id" },
}
for _, n in ipairs(never) do
	EmptyBags()
	local s = n[2]
	s.id = n[1]
	Put(0, 1, s)
	check("never: " .. n[4], Why(0, 1), n[3])
end

-- Flint and Tinder and Simple Wood (the owner's ignore list kept them), by id.
Items[4471] = { name = "Flint and Tinder", quality = 1, sell = 1, class = 7 }
Items[4470] = { name = "Simple Wood", quality = 1, sell = 1, class = 7 }
for _, id in ipairs({ 4471, 4470 }) do
	EmptyBags()
	Put(0, 1, { id = id })
	check("never: kept by id " .. id, Why(0, 1), "tool")
end

-- Consumables: priced like anything else by default (0.31.2, the owner's Goldenbark Apples), left
-- out with Never Mark Consumables on.
local POTION = 900140
Items[POTION] = { name = "Minor Healing Potion", quality = 1, sell = 20, class = 0 }
check("option: Never Mark Consumables is off by default", db.skipconsumables, false)
EmptyBags()
Put(0, 1, { id = POTION })
check("consumable: counted by default", Why(0, 1), "counted")
root.SetOption(ns, "skipconsumables", true)
check("consumable: left out with the option on", Why(0, 1), "consumable")
check("consumable: counted in the skipped text", select(3, ns.Scan()).consumable, 1)
root.SetOption(ns, "skipconsumables", false)
check("consumable: counted again with it off", Why(0, 1), "counted")
-- 0.30.2 saved its default (on) as keepconsumables: that key is dropped and ignored.
db.keepconsumables = true
ns.OnLoad()
check("the old key is dropped at load", db.keepconsumables, nil)
check("the old key's saved default no longer hides consumables", Why(0, 1), "counted")
ns.Ignore(POTION)
check("an ignored consumable stays out", Why(0, 1), "ignored")
ns.Unignore(tostring(POTION))

-- Buff food stays out by default (owner, 2026-12-03); plain food is the stray apple to delete.
local WOLF, APPLE = 2680, 4539 -- Spiced Wolf Meat (Well Fed), Goldenbark Apple (plain)
Items[WOLF] = { name = "Spiced Wolf Meat", quality = 1, sell = 1, class = 0 } -- 1c: cheaper than 5 apples
Items[APPLE] = { name = "Goldenbark Apple", quality = 1, sell = 1, class = 0 }
check("data: Spiced Wolf Meat is a buff food in Food Reminder's list", root.features.food.Data.FOODS[WOLF] ~= nil, true)
check("data: Goldenbark Apple is not", root.features.food.Data.FOODS[APPLE], nil)
check("option: Never Mark Buff Food is on by default", db.keepbufffood, true)
EmptyBags()
Put(0, 1, { id = WOLF })
Put(0, 2, { id = APPLE, count = 5 })
check("buff food: left out", Why(0, 1), "bufffood")
check("plain food: counted", Why(0, 2), "counted")
check("plain food: marked, though buff food is cheaper", Mark(), "Goldenbark Apple")
check("buff food: counted in the skipped text", select(3, ns.Scan()).bufffood, 1)
root.SetOption(ns, "keepbufffood", false)
check("buff food: counted with the option off", Why(0, 1), "counted")
root.SetOption(ns, "keepbufffood", true)
root.SetOption(ns, "skipconsumables", true)
check("Never Mark Consumables still covers buff food", Why(0, 1), "consumable")
root.SetOption(ns, "skipconsumables", false)
local realFood = root.features.food
root.features.food = nil
check("no Food Reminder data: buff food is priced like other food", Why(0, 1), "counted")
root.features.food = realFood

-- With Never Mark Crafting Materials on, a material a recipe this character knows uses is not marked.
check("option: Never Mark Crafting Materials is off by default", ns.db.keepmaterials, false)
root.SetOption(ns, "keepmaterials", true)
local R = root.features.reagents
local LINEN, RECIPE = 2589, 2737 -- Linen Cloth; one recipe that uses it
Items[LINEN] = { name = "Linen Cloth", quality = 1, sell = 13, class = 7 }
EmptyBags()
Put(0, 1, { id = LINEN })
check("material: counted while no recipe is known", Why(0, 1), "counted")
local realFullName = UnitFullName
UnitFullName = function() return "Stone", "God" end -- a key Reagent Uses records under
local line = R.Data.recipes[RECIPE][1]
R.db.known[root.CharKey()] = { [line] = { [RECIPE] = true } }
check("material: a known recipe uses it", Why(0, 1), "material")
root.SetOption(ns, "keepmaterials", false)
check("material: counted when the option is off", Why(0, 1), "counted")
root.SetOption(ns, "keepmaterials", true)
R.db.known[root.CharKey()] = { [line] = { [999999991] = true } }
check("material: another recipe known does not count", Why(0, 1), "counted")
R.db.known[root.CharKey()] = nil
local savedR = root.features.reagents
root.features.reagents = nil
check("material: no Reagent Uses (standalone), not flagged a material: counted", Why(0, 1), "counted")
Items[LINEN].reagent = true
check("material: no Reagent Uses, the game's crafting-material flag keeps it", Why(0, 1), "material")
Items[LINEN].reagent = nil
root.features.reagents = savedR
root.SetOption(ns, "keepmaterials", false)
UnitFullName = realFullName

-- Item info not loaded yet: left out, then counted once it arrives.
EmptyBags()
local LATE = 900130
Put(0, 1, { id = LATE })
check("not loaded: left out", Mark(), nil)
Items[LATE] = { name = "Late Pebble", quality = 0, sell = 1, class = 15 }
ContainerFrameCombinedBags:Open()
FireEvent("GET_ITEM_INFO_RECEIVED", LATE, true)
check("loaded: counted", ns.mark and ns.mark.id, LATE)
FireEvent("GET_ITEM_INFO_RECEIVED", Secret(), true) -- a secret id is not tested
-- only the ids still loading start a rescan
local LATE2 = 900131
Put(0, 2, { id = LATE2 })
ns.Refresh()
local scans, realScan = 0, ns.Scan
ns.Scan = function(...)
	scans = scans + 1
	return realScan(...)
end
FireEvent("GET_ITEM_INFO_RECEIVED", 12345, true)
check("another item's info: no rescan", scans, 0)
FireEvent("GET_ITEM_INFO_RECEIVED", LATE2, true)
check("the loading item's info: a rescan", scans, 1)
ns.Scan = realScan
ContainerFrameCombinedBags:Close()

-- the reagent bag (bag 5) counts like any bag since 0.30.6 (owner, 2026-12-02); until then it was
-- left out as "kept for crafting"
EmptyBags()
NUM_TOTAL_EQUIPPED_BAG_SLOTS, BagSizes[5] = 5, 4
Put(0, 1, { id = FANG, count = 10 })
Put(5, 1, { id = SCALE, count = 1 })
ns.Refresh()
check("reagent bag: its cheaper item is marked", ns.mark and (ns.mark.bag .. ":" .. ns.mark.slot), "5:1")
ContainerFrame6:Open()
check("reagent bag: the coin goes on its slot", ns.Coin() and ns.Coin():GetParent(), ButtonFor(5, 1))
ContainerFrame6:Close()
Put(5, 2, { id = QUESTITEM })
check("reagent bag: the same rules leave a quest item out", Why(5, 2), "quest")
NUM_TOTAL_EQUIPPED_BAG_SLOTS, BagSizes[5] = 4, nil
EmptyBags()

-- a bag change refreshes an open hub card
local hubRefreshes, realHub = 0, root.RefreshHub
root.RefreshHub = function()
	hubRefreshes = hubRefreshes + 1
end
Put(0, 1, { id = FANG, count = 10 })
FireEvent("BAG_UPDATE_DELAYED")
check("bag change: hub refreshed", hubRefreshes > 0, true)
root.RefreshHub = realHub
EmptyBags()

-- ---------------------------------------------------------------- coin

EmptyBags()
Put(0, 1, { id = FANG, count = 10 })
Put(0, 2, { id = SCALE, count = 1 })
FireEvent("BAG_UPDATE_DELAYED")
check("bags closed: no coin", ns.Coin() and ns.Coin():IsVisible() or false, false)
ContainerFrameCombinedBags:Open()
local coin = ns.Coin()
check("coin made", type(coin), "table")
check("coin on the marked slot's button", coin and coin:GetParent(), ButtonFor(0, 2))
check("coin shown", coin and coin:IsVisible(), true)
check("coin texture is Blizzard's copper coin", coin and coin.textures[1].atlas, "coin-copper")
check("coin in the top-right corner", coin and coin.textures[1].point, "TOPRIGHT")
check("coin is still: no animation", coin and (rawget(coin, "animated") or rawget(coin.textures[1], "animated")) or false, false)
check("coin size", coin and coin.textures[1].width, 15)
check("coin above the button", coin and coin.level, 12)

-- Selling the marked item moves the coin on.
Put(0, 2, nil)
FireEvent("BAG_UPDATE_DELAYED")
check("sold: coin moves to the next cheapest", coin:GetParent(), ButtonFor(0, 1))
-- A redraw that hands the slot another button: the coin follows the slot.
local before = ButtonFor(0, 1)
ContainerFrameCombinedBags:Layout()
ContainerFrameCombinedBags:UpdateItems()
check("redraw gave the slot a new button", ButtonFor(0, 1) ~= before, true)
check("coin follows the slot", coin:GetParent(), ButtonFor(0, 1))
ContainerFrameCombinedBags:Close()
check("bags closed: coin goes", coin:IsVisible(), false)

-- Separate bags: the slot is on its own bag's frame.
Put(1, 3, { id = SCALE })
BagSizes[1] = 8
ContainerFrame1:Open()
ContainerFrame2:Open()
FireEvent("BAG_UPDATE_DELAYED")
check("separate bags: coin in the right bag", coin:GetParent(), ButtonFor(1, 3))
check("separate bags: on bag 1's frame", coin:GetParent().parent, ContainerFrame2)
ContainerFrame1:Close()
check("closing another bag keeps it", coin:IsVisible(), true)
ContainerFrame2:Close()
check("closing its bag hides it", coin:IsVisible(), false)
Put(1, 3, nil)
BagSizes[1] = nil
FireEvent("BAG_UPDATE_DELAYED") -- bags closed: rescanned on the next look

-- Option: no coin, the tooltip still says it.
ContainerFrameCombinedBags:Open()
root.SetOption(ns, "glow", false)
check("coin off: hidden", coin:IsVisible(), false)
root.SetOption(ns, "glow", true)
check("coin on: back", coin:IsVisible(), true)

-- ---------------------------------------------------------------- tooltip

local function Tip(bag, slot)
	TooltipOwner = ButtonFor(bag, slot)
	local s = Bag[bag][slot]
	local tt = ShowItem(s.id)
	TooltipOwner = nil
	return tt
end
local function Said(tt)
	return has(tt.left, "Least valuable in your bags")
end
Mark()
check("tooltip on the marked slot", Said(Tip(0, 1)), true)
local tt = Tip(0, 1)
check("tooltip value is the stack's", has(tt.right, "30c"), true)
check("tooltip says how", has(tt.lines, "10 x"), true)
Put(0, 3, { id = FANG, count = 20 })
FireEvent("BAG_UPDATE_DELAYED")
check("same item, other slot: nothing said", Said(Tip(0, 3)), false)
root.SetOption(ns, "glow", false)
check("coin off: tooltip still says it", Said(Tip(0, 1)), true)
root.SetOption(ns, "glow", true)
root.SetOption(ns, "tooltip", false)
check("tooltip off: nothing said", Said(Tip(0, 1)), false)
root.SetOption(ns, "tooltip", true)
TooltipOwner = UIParent
check("a tooltip not on a bag slot: nothing said", Said(ShowItem(FANG)), false)
TooltipOwner = nil

-- ---------------------------------------------------------------- ignore

Put(0, 2, { id = SCALE })
FireEvent("BAG_UPDATE_DELAYED")
check("scale marked", Mark(), "Dull Scale")
local out = capture(function()
	SlashCmdList.KROOLWORLDFOREVER_LEASTVALUABLE("ignore")
end)
check("/kwl ignore: says so", has(out, "not marking Dull Scale"), true)
check("/kwl ignore: next one marked", Mark(), "Broken Fang")
check("/kwl ignore: coin moved", coin:GetParent(), ButtonFor(0, 1))
check("ignored slot says why", Why(0, 2), "ignored")
out = capture(function()
	SlashCmdList.KROOLWORLDFOREVER_LEASTVALUABLE("ignored")
end)
check("/kwl ignored lists it", has(out, "Dull Scale (" .. SCALE .. ")"), true)
capture(function()
	SlashCmdList.KROOLWORLDFOREVER_LEASTVALUABLE("unignore dull scale")
end)
check("/kwl unignore by name", Mark(), "Dull Scale")
capture(function()
	SlashCmdList.KROOLWORLDFOREVER_LEASTVALUABLE("ignore |cff9d9d9d|Hitem:" .. FANG .. "::::::::1:::::::|h[Broken Fang]|h|r")
end)
check("/kwl ignore <link>", db.ignore[FANG], "Broken Fang")
capture(function()
	SlashCmdList.KROOLWORLDFOREVER_LEASTVALUABLE("unignore " .. FANG)
end)
check("/kwl unignore <id>", db.ignore[FANG], nil)
out = capture(function()
	SlashCmdList.KROOLWORLDFOREVER_LEASTVALUABLE("unignore nothing here")
end)
check("/kwl unignore unknown says so", has(out, "not on the ignore list"), true)

-- ---------------------------------------------------------------- /kwl and the hub

Put(0, 4, { id = PICK })
Put(0, 5, { id = CHEST }) -- unpriced green
Put(0, 6, { id = QUESTITEM })
out = capture(function()
	SlashCmdList.KROOLWORLDFOREVER_LEASTVALUABLE("")
end)
check("/kwl lists the cheapest first", out[2] and out[2]:find("1. ", 1, true) ~= nil and out[2]:find("Dull Scale", 1, true) ~= nil, true)
check("/kwl says what it left out", has(out, "1 profession tool,") and has(out, "1 quest item") and has(out, "1 uncommon or better item with no auction price"), true)
check("/kwl says how to price them", has(out, "scan the auction house"), true)
check("hub names the item", ns.HubStatus():find("Dull Scale", 1, true) ~= nil, true)
AuctionatorOn(false)
check("hub without Auctionator says vendor only", ns.HubStatus():find("vendor prices only", 1, true) ~= nil, true)
AuctionatorOn(true)

-- ---------------------------------------------------------------- on/off

capture(function()
	SlashCmdList.KROOLWORLDFOREVER("leastvaluable off")
end)
check("/kwf leastvaluable off", ns.enabled, false)
check("off: coin gone", coin:IsVisible(), false)
check("off: tooltip silent", Said(Tip(0, 2)), false)
FireEvent("BAG_UPDATE_DELAYED")
ContainerFrameCombinedBags:UpdateItems()
check("off: a redraw brings nothing back", coin:IsVisible(), false)
out = capture(function()
	SlashCmdList.KROOLWORLDFOREVER_LEASTVALUABLE("")
end)
check("off: /kwl says it is off", has(out, "is off"), true)
capture(function()
	SlashCmdList.KROOLWORLDFOREVER("leastvaluable on")
end)
check("/kwf leastvaluable on", ns.enabled, true)
check("on: coin back", coin:IsVisible(), true)
check("on: tooltip back", Said(Tip(0, 2)), true)
ContainerFrameCombinedBags:Close()

-- ---------------------------------------------------------------- Bags Full card

EmptyBags()
wipe(Prices)
AuctionatorOn(true)
db.ignore = {}
local GEM, LOWLOOT, QLOOT, GREENLOOT, LATE = 900130, 900131, 900132, 900133, 900140
Items[GEM] = { name = "Moss Agate", quality = 1, sell = 50, class = 7 }
Items[LOWLOOT] = { name = "Worn Rag", quality = 0, sell = 2, class = 15 }
Items[QLOOT] = { name = "Quest Gizmo", quality = 1, sell = 1, class = 12 }
Items[GREENLOOT] = { name = "Odd Charm", quality = 2, sell = 40, class = 15 }
local function LootLink(id)
	return "|cffffffff|Hitem:" .. id .. "::::::::|h[loot " .. id .. "]|h|r"
end
local function FillBags()
	EmptyBags()
	Put(0, 1, { id = FANG, count = 10 }) -- 30c
	Put(0, 2, { id = SCALE }) -- 5c: the cheapest
	Put(0, 3, { id = FANG, count = 2 }) -- 6c
	for slot = 4, 16 do
		Put(0, slot, { id = CLOTH }) -- 13c each
	end
end
local function Err(message)
	FireEvent("UI_ERROR_MESSAGE", 0, message)
end
local function Card()
	return ns.BagsFullShown()
end
local function OpenLoot(slots)
	LootSlots = slots
	FireEvent("LOOT_OPENED")
end
local function CloseLoot()
	FireEvent("LOOT_CLOSED")
	LootSlots = {}
end

check("bags full card on by default", db.bagsfull, true)
check("card absent before any error", Card(), false)

FillBags()
Err("Out of range.")
check("another error message: no card", Card(), false)
Put(0, 16, nil)
Err(ERR_INV_FULL)
check("full error with a free slot: no card", Card(), false)
FillBags()
FreeSlotsSecret = true
Err(ERR_INV_FULL)
check("free slots unreadable: no card", Card(), false)
FreeSlotsSecret = false
FireEvent("UI_ERROR_MESSAGE", 0, Secret())
check("secret message ignored", Card(), false)
FireEvent("UI_ERROR_MESSAGE", Secret(), ERR_INV_FULL)
check("secret error type ignored", Card(), false)
db.bagsfull = false
Err(ERR_INV_FULL)
check("option off: no card", Card(), false)
db.bagsfull = true

-- No loot window: the card sits at the top of the screen.
Err(ERR_INV_FULL)
check("ERR_INV_FULL with zero free slots: card", Card(), true)
local ui = ns.BagsFullUI()
local st = ns.BagsFullState()
check("no loot window: top of the screen", ui.card.point, "TOP")
check("no loot window: no verdict", st.verdict, nil)
check("no loot window: says nothing to loot", ui.loot.text:find("Nothing to loot", 1, true) ~= nil, true)
CloseLoot()
check("loot closed hides the card", Card(), false)
Err(ERR_LOOT_NO_SPACE)
check("ERR_LOOT_NO_SPACE with zero free slots: card", Card(), true)

-- The browse order is the scan's: cheapest first, ties in bag order.
ns.Refresh()
check("first candidate is the bag mark", st.list[1].slot, ns.mark.slot)
local order = {}
for _, e in ipairs(st.list) do
	order[#order + 1] = e.slot
end
check("browse order", table.concat(order, ","), "2,3,4,5,6,7,8,9,10,11,12,13,14,15,16,1")
check("card shows the cheapest", ui.least.text:find("5c", 1, true) ~= nil, true)
check("card names how it was priced", ui.least.text:find("at a vendor", 1, true) ~= nil, true)
ns.BagsFullBrowse(1)
check("next: second candidate", st.idx, 2)
check("next: shows its value", ui.least.text:find("6c", 1, true) ~= nil, true)
ns.BagsFullBrowse(-1)
ns.BagsFullBrowse(-1)
check("previous stops at the first", st.idx, 1)
ui.next.scripts.OnClick(ui.next)
check("the > button browses", st.idx, 2)
ui.prev.scripts.OnClick(ui.prev)
check("the < button browses", st.idx, 1)
for _ = 1, 30 do
	ns.BagsFullBrowse(1)
end
check("next stops at the last", st.idx, #st.list)
while st.idx > 1 do
	ns.BagsFullBrowse(-1)
end

-- A herb bag (family 32) holding the cheapest item: the bag mark may pick it, but loot cannot use
-- its slots, so the card never offers it and its free slots do not count.
BagSizes[1], BagFamily[1] = 4, 32
Put(1, 1, { id = LOWLOOT }) -- 2c, cheaper than the 5c scale
ns.Refresh()
check("herb bag: the bag mark still takes the cheapest", ns.mark.bag .. ":" .. ns.mark.slot, "1:1")
Err(ERR_INV_FULL)
check("herb bag with free slots: card still opens (general bags are full)", Card(), true)
local inHerb = false
for _, e in ipairs(st.list) do
	if e.bag == 1 then
		inHerb = true
	end
end
check("herb bag: no candidate from it", inHerb, false)
check("herb bag: the card's first candidate is the cheapest general slot", st.list[1].bag .. ":" .. st.list[1].slot, "0:2")
check("herb bag: candidate count is the general bags' slots", #st.list, 16)
BagFamily[1] = 0 -- the same bag as a general one
FireEvent("BAG_UPDATE_DELAYED") -- its free slots now count: the card goes
check("general bag with free slots: no card", Card(), false)
Put(1, 2, { id = FANG })
Put(1, 3, { id = FANG })
Put(1, 4, { id = FANG })
Err(ERR_INV_FULL)
check("general bag, full: its items are candidates", st.list[1].bag .. ":" .. st.list[1].slot, "1:1")
BagFamily[1], BagSizes[1] = nil, nil
EmptyBags()
FillBags()
FireEvent("BAG_UPDATE_DELAYED")
Err(ERR_INV_FULL)
check("card back up on the general bag only", Card(), true)

-- The reagent bag (0.30.6). It takes only crafting reagents: its free slots never stop the card
-- (even read as family 0, as the stub does), and its items are candidates only where deleting one
-- makes room.
local HERB = 900150
Items[HERB] = { name = "Peacebloom", quality = 1, sell = 1, class = 7, reagent = true }
local function FromReagentBag()
	for _, e in ipairs(st.list) do
		if e.bag == 5 then
			return true
		end
	end
	return false
end
local function ToFirst() -- an open card keeps the browsed candidate across refreshes
	while st.idx > 1 do
		ns.BagsFullBrowse(-1)
	end
end
NUM_TOTAL_EQUIPPED_BAG_SLOTS, BagSizes[5] = 5, 2
Put(5, 1, { id = HERB }) -- 1c: cheaper than anything in the backpack; one reagent slot still free
Err(ERR_INV_FULL)
check("reagent bag with room: the card still opens (general bags are full)", Card(), true)
check("reagent bag with room: none of its items offered", FromReagentBag(), false)
check("reagent bag with room, no reagent to move: no hint", ui.hint.text, "")
Put(0, 16, { id = HERB, count = 3 })
Err(ERR_INV_FULL)
check("room there and a reagent in the backpack: no need to delete", ui.hint.text:find("No need to delete", 1, true) ~= nil, true)
check("names the reagent to move", ui.hint.text:find("Peacebloom", 1, true) ~= nil and ui.hint.text:find("x3", 1, true) ~= nil, true)
Put(5, 2, { id = HERB, count = 5 }) -- the reagent bag is full now
FireEvent("BAG_UPDATE_DELAYED")
ToFirst()
check("reagent bag full, a reagent to move: its cheapest item is the first candidate", st.list[1].bag .. ":" .. st.list[1].slot, "5:1")
check("the card says to move the reagent after the delete", ui.hint.text:find("Then move", 1, true) ~= nil, true)
ns.BagsFullBrowse(1)
check("a backpack candidate: no reagent bag line", st.list[st.idx].bag .. ":" .. ui.hint.text, "0:")
ns.BagsFullBrowse(-1)
Put(0, 16, { id = CLOTH }) -- nothing left to move
Err(ERR_INV_FULL)
check("reagent bag full, nothing to move, no loot: none of its items offered", FromReagentBag(), false)
OpenLoot({ { link = LootLink(HERB), qty = 2 } })
Err(ERR_INV_FULL)
ToFirst()
check("loot all reagents: the reagent bag's items offered", st.list[1].bag .. ":" .. st.list[1].slot, "5:1")
check("loot all reagents: it goes into the freed slot", ui.hint.text:find("the loot goes into the freed slot", 1, true) ~= nil, true)
CloseLoot()
OpenLoot({ { link = LootLink(HERB), qty = 2 }, { link = LootLink(GEM), qty = 1 } })
Err(ERR_INV_FULL)
check("loot not all reagents, nothing to move: none of its items offered", FromReagentBag(), false)
CloseLoot()
OpenLoot({ { link = LootLink(HERB), qty = 2 } })
Err(ERR_INV_FULL)
Put(5, 1, nil)
FireEvent("BAG_UPDATE_DELAYED")
check("a reagent bag slot frees up: reagent loot fits, the card goes", Card(), false)
CloseLoot()
NUM_TOTAL_EQUIPPED_BAG_SLOTS, BagSizes[5] = 4, nil
EmptyBags()
FillBags()
FireEvent("BAG_UPDATE_DELAYED")
Err(ERR_INV_FULL)
check("card back up without a reagent bag", Card(), true)

-- Special bags (0.30.7): what a bag takes comes from the bag in the slot, not the slot. Forever's
-- reagent bag slot also holds soul and mining bags (guides; the owner, 2026-12-02), and 0.30.6
-- read anything there as a reagent bag.
local SOULBAG, MINEBAG, REAGENTBAG, SHARD, ORE, PLAINBAG = 900160, 900161, 900162, 900163, 900164, 900165
Items[PLAINBAG] = { name = "Linen Bag", quality = 1, class = 1, sub = 0 }
Items[SOULBAG] = { name = "Soul Pouch", quality = 1, class = 1, sub = 1 }
Items[MINEBAG] = { name = "Apprentice's Mining Pack", quality = 1, class = 1, sub = 6 }
Items[REAGENTBAG] = { name = "Linen Reagent Bag", quality = 1, class = 1, sub = 11 }
-- A real soul shard sells for nothing (the mark skips it); priced here so a wrong offer shows.
Items[SHARD] = { name = "Soul Shard", quality = 1, sell = 1, class = 15, family = 4 }
Items[ORE] = { name = "Copper Ore", quality = 1, sell = 1, class = 7, reagent = true, family = 0x400 }
local function From(bag)
	for _, e in ipairs(st.list) do
		if e.bag == bag then
			return true
		end
	end
	return false
end
local function Hinted(text)
	return ui.hint.text:find(text, 1, true) ~= nil
end

-- A soul bag in the reagent bag slot takes soul shards only.
NUM_TOTAL_EQUIPPED_BAG_SLOTS, BagSizes[5], BagFamily[5], EquippedBags[5] = 5, 2, 4, SOULBAG
EmptyBags()
FillBags()
Put(0, 16, { id = HERB, count = 3 })
Put(5, 1, { id = SHARD })
Err(ERR_INV_FULL)
check("soul bag in the reagent bag slot: the card opens", Card(), true)
check("soul bag with room: no move hint for a crafting reagent", ui.hint.text, "")
Put(5, 2, { id = SHARD }) -- full
OpenLoot({ { link = LootLink(HERB), qty = 2 } })
Err(ERR_INV_FULL)
check("soul bag full, reagent loot: none of its shards offered", From(5), false)
check("soul bag full, reagent loot: no hint", ui.hint.text, "")
CloseLoot()
Put(5, 2, nil)
Put(0, 16, { id = SHARD })
Err(ERR_INV_FULL)
check("a soul shard in the backpack, room in the soul bag: move it", Hinted("No need to delete"), true)
check("names the shard and the bag", Hinted("Soul Shard") and Hinted("into your Soul Pouch"), true)

-- A mining bag there takes the mining family: ore, bars, stone, gems.
BagFamily[5], EquippedBags[5] = 0x400, MINEBAG
Put(5, 1, { id = ORE })
Put(5, 2, nil)
Put(0, 16, { id = ORE, count = 5 })
Err(ERR_INV_FULL)
check("mining bag with room, ore in the backpack: no need to delete", Hinted("No need to delete"), true)
check("names the mining bag", Hinted("Copper Ore") and Hinted("x5") and Hinted("into your Apprentice's Mining Pack"), true)
Put(5, 2, { id = ORE, count = 2 }) -- full
FireEvent("BAG_UPDATE_DELAYED")
ToFirst()
check("mining bag full, ore to move: its cheapest item is the first candidate", st.list[1].bag .. ":" .. st.list[1].slot, "5:1")
check("mining bag full: move the ore after the delete", Hinted("It is in your Apprentice's Mining Pack. Then move"), true)
Put(0, 16, { id = HERB, count = 3 }) -- a reagent, but not mining family
Err(ERR_INV_FULL)
check("mining bag full, only a herb to move: none of its items offered", From(5), false)
OpenLoot({ { link = LootLink(HERB), qty = 2 } })
Err(ERR_INV_FULL)
check("mining bag full, herb loot: none of its items offered", From(5), false)
CloseLoot()
OpenLoot({ { link = LootLink(ORE), qty = 2 } })
Err(ERR_INV_FULL)
ToFirst()
check("mining bag full, ore loot: its items offered", st.list[1].bag .. ":" .. st.list[1].slot, "5:1")
check("ore loot goes into the freed slot", Hinted("the loot goes into the freed slot"), true)
Put(5, 1, nil)
FireEvent("BAG_UPDATE_DELAYED")
check("a mining bag slot frees up: ore loot fits, the card goes", Card(), false)
CloseLoot()

-- A reagent bag the client names: the hint uses its name.
BagFamily[5], EquippedBags[5] = nil, REAGENTBAG
Put(5, 1, nil)
Put(5, 2, nil)
Err(ERR_INV_FULL)
check("a named reagent bag with room: move the herb into it", Hinted("into your Linen Reagent Bag"), true)

-- A reagent bag in one of the four bag slots (Warcraft Tavern says they fit there): family 0 like
-- a plain bag, but its free slots are no room for most loot.
NUM_TOTAL_EQUIPPED_BAG_SLOTS, BagSizes[5], EquippedBags[5] = 4, nil, nil
BagSizes[1], EquippedBags[1] = 2, REAGENTBAG
Put(1, 1, { id = HERB }) -- 1c, the cheapest thing carried; one slot still free
Put(0, 16, { id = CLOTH })
ns.BagsFullHide()
Err(ERR_INV_FULL)
check("a reagent bag in bag slot 1 with room: the card still opens", Card(), true)
check("its items are not general candidates", From(1), false)
ns.Refresh()
check("the bag mark still looks in it", ns.mark and (ns.mark.bag .. ":" .. ns.mark.slot), "1:1")
Put(0, 16, { id = ORE })
Err(ERR_INV_FULL)
check("ore is a crafting reagent: it moves into the reagent bag in slot 1", Hinted("Copper Ore") and Hinted("into your Linen Reagent Bag"), true)
EquippedBags[1] = PLAINBAG -- the same slot holding a plain bag
FireEvent("BAG_UPDATE_DELAYED")
check("a plain bag item in slot 1 with room: general, the card goes", Card(), false)
BagSizes[1], EquippedBags[1] = nil, nil
EmptyBags()
FillBags()
FireEvent("BAG_UPDATE_DELAYED")
Err(ERR_INV_FULL)
check("card back up on the backpack only", Card(), true)

-- Verdicts, with a loot window open.
OpenLoot({ { link = LootLink(GEM), qty = 1 } })
Err(ERR_INV_FULL)
check("loot beating the least valuable: worth", st.verdict, "worth")
check("worth: card says it", ui.verdict.text:find("Worth making room", 1, true) ~= nil, true)
check("worth: shows the loot value", ui.loot.text:find("50c", 1, true) ~= nil, true)
CloseLoot()
OpenLoot({ { link = LootLink(LOWLOOT), qty = 1 } })
Err(ERR_INV_FULL)
check("loot below the least valuable: not worth", st.verdict, "notworth")
check("not worth: card says it", ui.verdict.text:find("Not worth picking up", 1, true) ~= nil, true)
CloseLoot()
OpenLoot({ { link = LootLink(LOWLOOT), qty = 3 } })
Err(ERR_INV_FULL)
check("a stack counts whole: 3 x 2c beats 5c", st.verdict, "worth")
CloseLoot()
OpenLoot({ { link = LootLink(LOWLOOT), qty = 2 } })
Err(ERR_INV_FULL)
check("4c against 5c: not worth", st.verdict, "notworth")
check("loot window without LootFrame shown: top", ui.card.point, "TOP")
LootFrame.shown = true
Err(ERR_INV_FULL)
check("docked beside the loot window", ui.card.point, "TOPLEFT")
LootFrame.shown = false
CloseLoot()

OpenLoot({ { kind = Enum.LootSlotType.Money }, { link = LootLink(LOWLOOT), qty = 1 } })
Err(ERR_INV_FULL)
check("money slots are ignored", #st.loot, 1)
CloseLoot()

OpenLoot({ { link = LootLink(QLOOT), qty = 1, quest = true } })
Err(ERR_INV_FULL)
check("quest loot: worth taking", st.verdict, "worth")
check("quest loot: labeled", ui.loot.text:find("quest item", 1, true) ~= nil, true)
CloseLoot()
OpenLoot({ { link = LootLink(GREENLOOT), qty = 1 } })
Err(ERR_INV_FULL)
check("unknown value (unpriced green): worth taking", st.verdict, "worth")
check("unknown value: labeled", ui.loot.text:find("value unknown", 1, true) ~= nil, true)
CloseLoot()
Items[2680] = { name = "Spiced Wolf Meat", quality = 1, sell = 6, class = 0 }
OpenLoot({ { link = LootLink(2680), qty = 1 } })
Err(ERR_INV_FULL)
check("buff food loot: worth taking", st.verdict, "worth")
check("buff food loot: labeled", ui.loot.text:find("buff food", 1, true) ~= nil, true)
CloseLoot()
Items[LATE] = nil
OpenLoot({ { link = LootLink(LATE), qty = 1 } })
Err(ERR_INV_FULL)
check("uncached loot: worth taking, value unknown", st.verdict .. ":" .. tostring(st.shown.label), "worth:value unknown")
Items[LATE] = { name = "Late Gem", quality = 1, sell = 900, class = 7 }
FireEvent("GET_ITEM_INFO_RECEIVED", Secret())
FireEvent("GET_ITEM_INFO_RECEIVED", LATE)
check("item info arrives: the card prices it", st.shown.value, 900)
CloseLoot()
Items[LATE] = nil
OpenLoot({ { link = LootLink(QLOOT), secret = true } })
Err(ERR_INV_FULL)
check("unreadable loot slot left out", #st.loot, 0)
CloseLoot()

-- Auctionator prices the loot too; without it, vendor only and no error.
Prices[LOWLOOT] = 100 -- 95c net beats the 5c scale
OpenLoot({ { link = LootLink(LOWLOOT), qty = 1 } })
Err(ERR_INV_FULL)
check("loot priced at auction", st.shown.how .. ":" .. math.floor(st.shown.value), "auction:95")
AuctionatorOn(false)
Err(ERR_INV_FULL)
check("no Auctionator: vendor price", st.shown.how, "vendor")
AuctionatorOn(true)
Prices[LOWLOOT] = nil
CloseLoot()

-- A low blue as loot: its disenchant value is unconfirmed, and the card says so (an enchanter's).
Prices[10978] = 3000
CanDisenchant = true
OpenLoot({ { link = LootLink(LOWBLUE), qty = 1 } })
Err(ERR_INV_FULL)
check("low blue loot: priced by disenchant", st.shown.how, "disenchant")
check("low blue loot: the card says unconfirmed", ui.loot.text:find("(unconfirmed)", 1, true) ~= nil, true)
CanDisenchant = false
Prices[10978] = nil
CloseLoot()

-- Highlight: with the bags open the browsed slot gets the coin.
ContainerFrameCombinedBags:Open()
Err(ERR_INV_FULL)
check("bags open: mark on the browsed slot", ui.mark.parent == ButtonFor(0, 2) and ui.mark:IsVisible(), true)
ns.BagsFullBrowse(1)
check("browsing moves the mark", ui.mark.parent == ButtonFor(0, 3), true)
ContainerFrameCombinedBags:Close()
ns.BagsFullBrowse(-1)
check("bags closed: no mark", ui.mark:IsVisible(), false)

-- Never Mark.
local ignored
local realIgnore = ns.Ignore
ns.Ignore = function(id, name)
	ignored = id
	return realIgnore(id, name)
end
ui.never.scripts.OnClick(ui.never)
ns.Ignore = realIgnore
check("Never Mark calls ns.Ignore with the item", ignored, SCALE)
check("Never Mark: the item is on the ignore list", db.ignore[SCALE] ~= nil, true)
check("Never Mark: next candidate shown", st.list[1].slot, 3)
check("Never Mark: card still up", Card(), true)
check("Never Mark: the card says so (0.58.1)", (function() local t = __ns.UI.ToastOf(ui.card) return t and t.shown and t.text.text end)(), "Never marked again")
db.ignore[SCALE] = nil

-- A slot frees up: the card goes.
Put(0, 9, nil)
FireEvent("BAG_UPDATE_DELAYED")
check("a freed slot hides the card", Card(), false)
FillBags()
Err(ERR_INV_FULL)
check("shown again", Card(), true)
FireEvent("BAG_UPDATE_DELAYED")
check("still full: card stays", Card(), true)
Put(0, 2, nil)
Put(0, 3, nil)
FireEvent("BAG_UPDATE_DELAYED")
check("freed slots: gone", Card(), false)
FillBags()

-- "Or use it" (0.31.4; owner, 2026-12-03: "OR USE scroll of stamina"): a potion, elixir, flask or
-- scroll the player can use. Advice only: nothing is used.
local SCROLL, PLAINFOOD = 1180, 4539 -- Scroll of Stamina (consumable 0/4), Goldenbark Apple (0/5)
Items[SCROLL] = { name = "Scroll of Stamina", quality = 1, sell = 1, class = 0, sub = 4 }
Items[PLAINFOOD] = { name = "Goldenbark Apple", quality = 1, sell = 1, class = 0, sub = 5 }
OpenLoot({ { link = LootLink(GEM), qty = 1 } })
Put(0, 2, { id = SCROLL })
FireEvent("BAG_UPDATE_DELAYED")
Err(ERR_INV_FULL)
ToFirst()
check("use hint: the scroll is the candidate", st.list[st.idx].id, SCROLL)
check("use hint: says use it", Hinted("Or use it:"), true)
check("use hint: one frees the slot", Hinted("one use frees the slot."), true)
root.SetOption(ns, "bagsfulluse", false)
check("use hint, no Use button: right-click it", Hinted("right-click it in your bags to free the slot."), true)
root.SetOption(ns, "bagsfulluse", true)
Put(0, 2, { id = SCROLL, count = 3 })
FireEvent("BAG_UPDATE_DELAYED")
Err(ERR_INV_FULL)
ToFirst()
check("use hint: a stack says how many uses", Hinted("3 uses free the slot."), true)
root.SetOption(ns, "bagsfulluse", false)
check("use hint, no Use button: a stack", Hinted("(3 uses free the slot)"), true)
root.SetOption(ns, "bagsfulluse", true)
UsableItems[SCROLL] = false
Err(ERR_INV_FULL)
check("use hint: none when this character cannot use it", ui.hint.text, "")
UsableItems[SCROLL] = nil
Items[SCROLL].sub = 1 -- a potion
Err(ERR_INV_FULL)
check("use hint: a potion too", Hinted("Or use it:"), true)
Items[SCROLL].sub = 4
Put(0, 2, { id = PLAINFOOD, count = 3 })
FireEvent("BAG_UPDATE_DELAYED")
Err(ERR_INV_FULL)
ToFirst()
check("use hint: plain food is for deleting, no hint", st.list[st.idx].id .. ":" .. ui.hint.text, PLAINFOOD .. ":")
check("use hint: plain food has no Use button", ui.use:IsShown(), false)
CloseLoot()
FillBags()
FireEvent("BAG_UPDATE_DELAYED")

-- ---------------------------------------------------------------- Bags Full card: Use

-- The Use button (0.32.0; owner, 2026-12-04: "yea lets try it"): a secure button laid over the
-- card's Use does the using, from the player's click, out of combat. The game uses the item (the
-- stubs' SecureClick plays Blizzard's part); the addon only points the button.
local function Over()
	return _G[root.ID.prefix .. "BagsFullUse"]
end
local function Uses()
	return table.concat(SecureUses, ",")
end
local function ScrollCard(count)
	ns.BagsFullHide()
	FillBags()
	Put(0, 2, { id = SCROLL, count = count })
	FireEvent("BAG_UPDATE_DELAYED")
	OpenLoot({ { link = LootLink(GEM), qty = 1 } })
	Err(ERR_INV_FULL)
end
local function Placed()
	local a = Over().anchor
	return ("%s %s %g,%g %gx%g"):format(a[1], a[3], a[4], a[5], Over().width, Over().height)
end
UIParent.rect = { 0, 0, 1600, 900 }
check("use button on by default", db.bagsfulluse, true)
ScrollCard(3)
check("use: the scroll is the candidate", st.list[st.idx].id, SCROLL)
check("use: the card shows Use", ui.use:IsShown(), true)
check("use: a secure button", Over() ~= nil and Over().template, "SecureActionButtonTemplate")
check("use: parented to UIParent, not the card", Over().parent == UIParent, true)
check("use: nowhere to put it yet: hidden, Use greyed", tostring(Over():IsShown()) .. " " .. tostring(ui.use:IsEnabled()), "false false")
ui.use.rect = { 1000, 500, 52, 22 }
ScrollCard(3)
check("use: laid over the card's Use", Placed(), "BOTTOMLEFT BOTTOMLEFT 1000,500 52x22")
check("use: placed against UIParent, never the card", Over().anchor[2] == UIParent, true)
-- Window Scale (or Reset Windows) moves the card with no drag: the button follows it (0.58.1).
ui.use.rect = { 900, 450, 47, 20 }
root.UI.ApplyWindowSettings()
check("use: Window Scale moves it with the card", Placed(), "BOTTOMLEFT BOTTOMLEFT 900,450 47x20")
ui.use.rect = { 1000, 500, 52, 22 }
root.UI.ResetWindows()
check("use: and so does Reset Windows", Placed(), "BOTTOMLEFT BOTTOMLEFT 1000,500 52x22")
check("use: shown, Use enabled", tostring(Over():IsVisible()) .. " " .. tostring(ui.use:IsEnabled()), "true true")
check("use: points at the slot, on the player", tostring(Over().attrs.type1) .. " " .. tostring(Over().attrs.item1) .. " " .. tostring(Over().attrs.unit1), "item 0 2 player")
check("use: a visibility driver hides it in combat", StateDrivers[Over()], "[combat] hide")
check("use: the line says how many uses", Hinted("3 uses free the slot."), true)

wipe(SecureUses)
check("use: a click uses one", SecureClick(Over()) and Uses(), "0 2>player:" .. SCROLL)
FireEvent("BAG_UPDATE_DELAYED")
check("use: two left, the card stays", Card() and Bag[0][2].count, 2)
check("use: the line follows", Hinted("2 uses free the slot."), true)
SecureClick(Over())
FireEvent("BAG_UPDATE_DELAYED")
SecureClick(Over())
FireEvent("BAG_UPDATE_DELAYED")
check("use: the last use frees the slot: the card goes", Card(), false)
check("use: and the button with it", Over():IsShown(), false)
check("use: three uses in all", #SecureUses, 3)
check("use: the addon itself used nothing", table.concat(ForbiddenCalls, ","), "")

-- The slot changed before the card read the bags: the click uses nothing, and the card looks again.
ScrollCard(3)
wipe(SecureUses)
Put(0, 2, { id = CLOTH })
SecureClick(Over())
check("use: slot changed: the click uses nothing", Uses(), "")
check("use: slot changed: the card read the bags again", st.list[st.idx].id ~= SCROLL and not Over():IsShown(), true)

-- Combat: PLAYER_REGEN_DISABLED hides it before the lockdown; nothing touches it until the end.
ScrollCard(3)
wipe(BlockedCalls)
FireEvent("PLAYER_REGEN_DISABLED")
check("combat: PLAYER_REGEN_DISABLED hides it before the lockdown", Over():IsShown(), false)
InCombat = true -- the lockdown starts
DriveStates()
check("combat: Use greys out", ui.use:IsShown() and not ui.use:IsEnabled(), true)
check("combat: the line says right-click", Hinted("(3 uses free the slot)"), true)
check("combat: a click lands on nothing", SecureClick(Over()), false)
FireEvent("BAG_UPDATE_DELAYED")
ns.BagsFullBrowse(1)
ns.BagsFullBrowse(-1)
ns.BagsFullBagsChanged()
ui.card.hooks.OnDragStart(ui.card)
ui.card.hooks.OnDragStop(ui.card)
CloseLoot()
OpenLoot({ { link = LootLink(GEM), qty = 1 } })
Err(ERR_INV_FULL)
root.SetOption(ns, "bagsfulluse", false)
root.SetOption(ns, "bagsfulluse", true)
check("combat: the card still works", Card() and st.list[st.idx].id, SCROLL)
check("combat: nothing touched the secure button", table.concat(BlockedCalls, ","), "")
EndCombat()
check("after combat: back over Use", Over():IsVisible() and ui.use:IsEnabled(), true)
check("after combat: the line says Use again", Hinted("3 uses free the slot."), true)
-- Had PLAYER_REGEN_DISABLED come too late, the driver hides it from secure code.
InCombat = true
DriveStates()
check("the driver hides it in combat", Over():IsShown(), false)
EndCombat()
check("and after combat it is back", Over():IsVisible(), true)

-- It follows the card; a hidden card, a drag, a question, an unusable item and the switches take it away.
ui.use.rect = { 700, 300, 52, 22 }
ns.BagsFullBagsChanged()
check("the card moved: the button follows", Placed(), "BOTTOMLEFT BOTTOMLEFT 700,300 52x22")
Over().scale = 0.5
ns.BagsFullBagsChanged()
check("placed in its own units", Placed(), "BOTTOMLEFT BOTTOMLEFT 1400,600 104x44")
Over().scale = nil
ui.card.hooks.OnDragStart(ui.card)
check("dragging: the button waits", Over():IsShown(), false)
ui.card.hooks.OnDragStop(ui.card)
check("dropped: back over Use", Over():IsVisible(), true)
Click(ui.delete)
check("asking about a delete: no Use", ui.use:IsShown() or Over():IsShown(), false)
Click(ui.cancel)
check("cancelled: Use is back", Over():IsVisible(), true)
UsableItems[SCROLL] = false
Err(ERR_INV_FULL)
check("not usable by this character: no Use", ui.use:IsShown() or Over():IsShown(), false)
UsableItems[SCROLL] = nil
Err(ERR_INV_FULL)
root.SetOption(ns, "bagsfulluse", false)
check("option off: no Use, no secure button", ui.use:IsShown() or Over():IsShown(), false)
check("option off: a stray click does nothing", SecureClick(Over()), false)
root.SetOption(ns, "bagsfulluse", true)
check("option on: back", Over():IsVisible(), true)
ns.BagsFullHide()
check("the card closes: the button goes", Over():IsShown(), false)
ScrollCard(3)
ui.card.hooks.OnHide(ui.card)
check("closed by Escape (OnHide): the button goes", Over():IsShown(), false)
ScrollCard(3)
capture(function()
	SlashCmdList.KROOLWORLDFOREVER("leastvaluable off")
end)
check("feature off: the button goes", Over():IsShown(), false)
capture(function()
	SlashCmdList.KROOLWORLDFOREVER("leastvaluable on")
end)
check("use: never picked up or deleted anything", table.concat(ItemCalls, ","), "")
CloseLoot()
FillBags()
FireEvent("BAG_UPDATE_DELAYED")
ui.use.rect, UIParent.rect = nil, nil

-- Off switches.
Err(ERR_INV_FULL)
root.SetOption(ns, "bagsfull", false)
check("option off hides the card", Card(), false)
Err(ERR_INV_FULL)
check("option off keeps it silent", Card(), false)
root.SetOption(ns, "bagsfull", true)
Err(ERR_INV_FULL)
check("option on again", Card(), true)
capture(function()
	SlashCmdList.KROOLWORLDFOREVER("leastvaluable off")
end)
check("/kwf leastvaluable off hides the card", Card(), false)
Err(ERR_INV_FULL)
check("/kwf leastvaluable off keeps it silent", Card(), false)
capture(function()
	SlashCmdList.KROOLWORLDFOREVER("leastvaluable on")
end)
Err(ERR_INV_FULL)
check("on again", Card(), true)
CloseLoot()

check("no item or loot action was ever called", table.concat(ForbiddenCalls, ","), "")
check("nothing was picked up or deleted without a Delete click", table.concat(ItemCalls, ","), "")

-- ---------------------------------------------------------------- Bags Full card: Delete

local function Calls()
	return table.concat(ItemCalls, ",")
end
local function Reset()
	wipe(ItemCalls)
	wipe(Deleted)
	wipe(BlockedCalls)
	Cursor, PickupFails, DeleteFails = nil, false, false
	ns.BagsFullHide() -- a fresh card: it opens on the cheapest slot
	FillBags()
	FireEvent("BAG_UPDATE_DELAYED")
	Err(ERR_INV_FULL)
end
local function Asking()
	return ui.yes:IsShown() and ui.cancel:IsShown()
end

check("delete button on by default", db.bagsfulldelete, true)
check("confirm before deleting on by default", db.bagsfullconfirm, true)
Reset()
check("card has the Delete button", ui.delete:IsShown(), true)
check("no question before a click", Asking(), false)

-- It asks first.
Click(ui.delete)
check("Delete asks first", Asking(), true)
check("asking: the row gives way", ui.delete:IsShown() or ui.never:IsShown() or ui.prev:IsShown() or ui.next:IsShown(), false)
check("asking: the card says so", ui.head.text:find("Delete this?", 1, true) ~= nil, true)
check("asking deletes nothing", Calls(), "")
Click(ui.cancel)
check("Cancel: the row is back", ui.delete:IsShown() and ui.never:IsShown() and not Asking(), true)
check("Cancel: the head is back", ui.head.text:find("Least valuable", 1, true) ~= nil, true)
check("Cancel deletes nothing", Calls() .. tostring(Bag[0][2].id), tostring(SCALE))

-- The question is about one stack: browsing drops it, a bag update keeps it only for that stack.
Click(ui.delete)
ns.BagsFullBrowse(1)
check("browsing drops the question", Asking(), false)
ns.BagsFullBrowse(-1)
check("browsing back does not bring it back", Asking(), false)
Click(ui.delete)
FireEvent("BAG_UPDATE_DELAYED")
check("bag update, same stack: still asking", Asking(), true)
Put(0, 2, { id = SCALE, count = 2 })
FireEvent("BAG_UPDATE_DELAYED")
check("bag update, the stack changed: question dropped", Asking(), false)
Reset()
Click(ui.delete)
CloseLoot()
check("closing the card drops the question", st.confirm, nil)
check("still nothing deleted", Calls(), "")

-- Yes, Delete.
Reset()
Click(ui.delete)
local said = capture(function()
	Click(ui.yes)
end)
check("Yes, Delete: picks the slot up, then deletes it", Calls(), "Pickup 0:2,Delete")
check("Yes, Delete: the stack is gone", Bag[0][2], nil)
check("Yes, Delete: exactly that stack", table.concat(Deleted, ","), SCALE .. "x1")
check("Yes, Delete: says what it deleted", has(said, "deleted"), true)
check("Yes, Delete: and on the card", (function() local t = __ns.UI.ToastOf(ui.card) return t and t.shown and t.text.text end)(), "Deleted")
check("Yes, Delete: nothing left on the cursor", Cursor, nil)
check("Yes, Delete: the button waits for the bags", st.busy, true)
ns.BagsFullDelete()
check("a second press before the bags answer does nothing", Calls(), "Pickup 0:2,Delete")
FireEvent("BAG_UPDATE_DELAYED")
check("the freed slot hides the card", Card(), false)

-- Confirm Before Deleting off: one click.
Reset()
root.SetOption(ns, "bagsfullconfirm", false)
capture(function()
	Click(ui.delete)
end)
check("confirm off: one click deletes", table.concat(Deleted, ","), SCALE .. "x1")
check("confirm off: never asked", Asking(), false)

-- A rare or better item always asks.
local HEIRLOOM = 900150
Items[HEIRLOOM] = { name = "Chipped Heirloom", quality = 3, sell = 1, class = 15 }
Reset()
Put(0, 2, { id = HEIRLOOM, bound = true })
FireEvent("BAG_UPDATE_DELAYED")
check("a bound blue is the cheapest", st.list[st.idx].id, HEIRLOOM)
Click(ui.delete)
check("confirm off: a rare still asks", Asking(), true)
check("confirm off: a rare is not deleted by one click", Calls(), "")
capture(function()
	Click(ui.yes)
end)
check("a rare goes after Yes, Delete", table.concat(Deleted, ","), HEIRLOOM .. "x1")

-- Outside a click the client refuses, and the item goes back.
Reset()
said = capture(function()
	ns.BagsFullDelete()
end)
check("outside a click: the client blocks the delete", table.concat(BlockedCalls, ","), "DeleteCursorItem")
check("blocked: nothing deleted", #Deleted, 0)
check("blocked: the item is put back", Calls(), "Pickup 0:2,Delete,ClearCursor")
check("blocked: slot whole and unlocked, cursor empty", Cursor == nil and Bag[0][2].id == SCALE and Bag[0][2].locked == nil, true)
check("blocked: says so", has(said, "did not delete"), true)

-- The server refuses inside a click: the same.
Reset()
DeleteFails = true
said = capture(function()
	Click(ui.delete)
end)
check("refused by the game: item back, nothing deleted", Calls() .. ":" .. #Deleted .. ":" .. tostring(Cursor), "Pickup 0:2,Delete,ClearCursor:0:nil")
check("refused by the game: says so", has(said, "did not delete"), true)

-- The pickup does not take.
Reset()
PickupFails = true
said = capture(function()
	Click(ui.delete)
end)
check("pickup failed: never deletes", Calls(), "Pickup 0:2,ClearCursor")
check("pickup failed: says so", has(said, "could not pick"), true)

-- The cursor already holds something: it is never touched.
Reset()
Cursor = { kind = "spell", id = 133 }
said = capture(function()
	Click(ui.delete)
end)
check("cursor busy: nothing picked up or deleted", Calls(), "")
check("cursor busy: it keeps what it held", Cursor.kind, "spell")
check("cursor busy: says so", has(said, "put down"), true)
check("cursor busy: on the card too, not only in chat", (function() local t = __ns.UI.ToastOf(ui.card) return t and t.shown and t.text.text end)(), "Put down what you hold first")

-- The slot is read again at the click: a changed, unmarkable or locked slot is left alone.
Reset()
Bag[0][2] = { id = FANG, count = 1 } -- changed, and no bag event told the card
said = capture(function()
	Click(ui.delete)
end)
check("slot changed: left alone", Calls(), "")
check("slot changed: says so", has(said, "slot changed"), true)
Reset()
Bag[0][2] = { id = SCALE, quest = true }
said = capture(function()
	Click(ui.delete)
end)
check("slot now a quest item: left alone", Calls(), "")
Reset()
Bag[0][2].locked = true
said = capture(function()
	Click(ui.delete)
end)
check("locked slot: left alone", Calls(), "")
check("locked slot: says so", has(said, "locked"), true)

-- Delete Button On The Card off.
Reset()
root.SetOption(ns, "bagsfullconfirm", true)
Click(ui.delete)
root.SetOption(ns, "bagsfulldelete", false)
check("button option off: no button, no question", ui.delete:IsShown() or Asking(), false)
check("button option off: the rest of the row stays", ui.never:IsShown() and ui.prev:IsShown(), true)
Click(ui.delete)
Click(ui.yes)
check("button option off: a stray click does nothing", Calls(), "")
root.SetOption(ns, "bagsfullconfirm", false)
Click(ui.delete)
check("button option off, confirm off: still nothing", Calls(), "")
root.SetOption(ns, "bagsfullconfirm", true)
root.SetOption(ns, "bagsfulldelete", true)
check("button option on: the button is back", ui.delete:IsShown(), true)
check("loot calls still never made", table.concat(ForbiddenCalls, ","), "")

-- ---------------------------------------------------------------- Bags Full card: keeps off the bags

local function Where()
	local a = ui.card.anchor
	return ("%s %g,%g"):format(a[1], a[4], a[5]) .. (ui.avoiding and " moved" or "")
end
Reset()
UIParent.rect = { 0, 0, 1600, 900 }
Err(ERR_INV_FULL)
check("bags closed: near the top of the screen", Where(), "TOP 0,-140")

-- The bags open under the card (it spans 635-965 across, 498-760 up).
ContainerFrameCombinedBags.rect = { 500, 300, 700, 500 }
ContainerFrameCombinedBags:Open()
check("bags opened under the card: it goes left of them", Where(), "TOPLEFT 162,760 moved")
check("bags opened: the coin goes on the browsed slot", ui.mark.parent == ButtonFor(0, 2) and ui.mark:IsVisible(), true)
ContainerFrameCombinedBags:Close()
check("bags closed again: back near the top", Where(), "TOP 0,-140")

-- Bags that the card does not cover leave it alone.
ContainerFrameCombinedBags.rect = { 1300, 50, 280, 300 }
ContainerFrameCombinedBags:Open()
check("bags elsewhere: the card stays", Where(), "TOP 0,-140")

-- Bags over the whole screen: nowhere to go, so it stays.
ContainerFrameCombinedBags.rect = { 0, 0, 1600, 900 }
Err(ERR_INV_FULL)
check("no free place: the card stays", Where(), "TOP 0,-140")

-- A rectangle the client will not give: the card stays.
ContainerFrameCombinedBags.rect = { Secret(), 300, 700, 500 }
Err(ERR_INV_FULL)
check("secret bag rectangle: the card stays", Where(), "TOP 0,-140")

-- The card's own scale counts.
ContainerFrameCombinedBags.rect = { 500, 300, 700, 500 }
ui.card.scale = 0.5
Err(ERR_INV_FULL)
check("half-size card: placed in its own units", Where(), "TOPLEFT 662,1660 moved")
ui.card.scale = nil

-- Docked to the loot window, with the bags where the card would go: the window's other side.
LootFrame.shown, LootFrame.rect = true, { 900, 400, 200, 300 }
ContainerFrameCombinedBags.rect = { 1200, 100, 380, 500 }
OpenLoot({ { link = LootLink(GEM), qty = 1 } })
Err(ERR_INV_FULL)
check("beside the loot window over the bags: its other side", Where(), "TOPLEFT 566,700 moved")
-- No room on that side either: past the bags, clear of the loot window.
LootFrame.rect = { 100, 400, 200, 300 }
ContainerFrameCombinedBags.rect = { 500, 300, 700, 500 }
Err(ERR_INV_FULL)
check("loot window at the left edge: right of the bags", Where(), "TOPLEFT 1208,700 moved")
-- Bags clear of it: plainly docked.
ContainerFrameCombinedBags.rect = { 1300, 50, 280, 300 }
Err(ERR_INV_FULL)
check("docked with the bags clear", Where(), "TOPLEFT 4,0")
-- A loot window that cannot be measured: plainly docked.
LootFrame.rect = nil
ContainerFrameCombinedBags.rect = { 500, 300, 700, 500 }
Err(ERR_INV_FULL)
check("loot window unmeasured: docked as before", Where(), "TOPLEFT 4,0")
LootFrame.shown = false
CloseLoot()

-- Dragged by the player: it stays there until it closes.
Reset()
check("before the drag: moved off the bags", Where(), "TOPLEFT 162,760 moved")
ui.card.anchor = { "CENTER", nil, nil, 11, 22 }
ui.card.hooks.OnDragStop(ui.card)
Err(ERR_INV_FULL)
FireEvent("BAG_UPDATE_DELAYED")
ContainerFrameCombinedBags:Close()
check("dragged: left where the player put it", Where():find("CENTER 11,22", 1, true) ~= nil, true)
CloseLoot()
Err(ERR_INV_FULL)
check("opened again: placed afresh", Where(), "TOP 0,-140")
CloseLoot()
ContainerFrameCombinedBags.rect, UIParent.rect = nil, nil
check("placing the card touched no item", Calls(), "")

-- ---------------------------------------------------------------- other features untouched

local de = root.features.disenchant
local best, net = de.Best(1000, nil, 900)
check("Disenchant Value's Best also returns what it pays", best == "disenchant" and net == 950, true)
local mine = 0
for _, err in ipairs(KroolWorldForeverDB.errors or {}) do
	if err.feature == "leastvaluable" then
		mine = mine + 1
		realPrint("  caught: " .. tostring(err.where) .. ": " .. tostring(err.message))
	end
end
check("no errors caught in Least Valuable", mine, 0)

realPrint(("%d checks, %d failed"):format(count, failures))
if failures > 0 then
	error(failures .. " check(s) failed")
end
