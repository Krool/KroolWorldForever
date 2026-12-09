-- Loot Browser's upgrades tab: its checks (test.lua includes this file; LB carries check, ns, root, plain, capture).

do
	local check, ns, plain, capture = LB.check, LB.ns, LB.plain, LB.capture
	local d = ns.TabData.upgrades

	-- ------------------------------------------------------------ the generated data
	check("the tab's data is loaded", type(d) == "table" and type(d.info) == "table" and type(d.items) == "table", true)
	check("the tab is listed", ns.TabAvailable("upgrades"), true)
	local keys = ns.TabKeys()
	local at = 0
	for i, k in ipairs(keys) do
		if k == "upgrades" then
			at = i
		end
	end
	check("...after Dungeons and the data tabs", at > 1, true)
	check("...labeled Upgrades", ns.TabLabel("upgrades"), "Upgrades")
	local n, bad, nameless, noInfo, low, badLevel = 0, 0, 0, 0, 0, 0
	for id, info in pairs(d.info) do
		n = n + 1
		local lv, inv = tostring(info):match("^(%d+);(%d+);%d+;%d+;")
		if not lv then
			bad = bad + 1
		elseif tonumber(lv) > 70 then
			badLevel = badLevel + 1
		end
		local s = d.items[id]
		if type(s) ~= "string" or #s < 2 then
			nameless = nameless + 1
		elseif (tonumber(s:sub(1, 1)) or 0) < 2 then
			low = low + 1
		end
	end
	for id in pairs(d.items) do
		if not d.info[id] then
			noInfo = noInfo + 1
		end
	end
	check("the data has thousands of items", n > 5000, true)
	check("every item's info has its level, slot, kind and class limit", bad, 0)
	check("...no level above 70", badLevel, 0)
	check("...every item has a name", nameless, 0)
	check("...and every name an info line", noInfo, 0)
	check("...and nothing under uncommon", low, 0)
	check("every class has its armor and weapon rules", (function()
		for _, c in ipairs({ "WARRIOR", "PALADIN", "HUNTER", "ROGUE", "PRIEST", "SHAMAN", "MAGE", "WARLOCK", "DRUID" }) do
			local p = d.prof[c]
			if type(p) ~= "table" or not tostring(p.a):find("1:1", 1, true) or type(p.w) ~= "string" then
				return c
			end
		end
		return true
	end)(), true)
	check("a warrior wears plate from 40 and a mage only cloth", d.prof.WARRIOR.a:find("4:40", 1, true) ~= nil and d.prof.MAGE.a == "1:1", true)

	-- ------------------------------------------------------------ stand-ins for the client
	-- Our own items replace the data (the real tables go back at the end), before the tab first indexes it.
	local realItems, realInfo = d.items, d.info
	d.items, d.info = {}, {}
	local function add(id, name, info)
		d.items[id] = name
		d.info[id] = info
	end
	add(900001, "3Test Helm One", "28;1;403;0;-qThe Plate Quest^1431")
	add(900002, "3Test Helm Two", "30;1;403;0;adTest Boss, Test Dungeon^^12.5")
	add(900003, "2Test Helm Cloth", "29;1;401;0;-VTest Vendor^1431")
	add(900004, "3Test Helm Late", "40;1;403;0;-cTailoring 150")
	add(900005, "3Test Helm Mage", "29;1;403;128;-mSomething")
	add(900006, "3Test Helm Horde", "29;1;403;0;hqHorde Quest^1431")
	add(900007, "3Test Helm Plate", "28;1;404;0;-mPlate Thing")
	add(900008, "3Test Helm Slow", "29;1;403;0;-mSlow Loader")
	add(900009, "3Test Helm Crit", "29;1;403;0;")
	add(900010, "3Test Helm Secret", "29;1;403;0;-xA Box")
	add(900011, "3Test Chest", "29;5;403;0;-mA Chest Thing")

	local Loaded = { [900001] = true, [900002] = true, [900003] = true, [900004] = true, [900005] = true, [900006] = true, [900007] = true, [900009] = true, [900010] = true, [900100] = true, [900101] = true, [900102] = true, [900011] = true }
	local Stats = {
		[900001] = { ITEM_MOD_STRENGTH_SHORT = 10, ITEM_MOD_STAMINA_SHORT = 5, RESISTANCE0_NAME = 200 },
		[900002] = { ITEM_MOD_STRENGTH_SHORT = 4, ITEM_MOD_STAMINA_SHORT = 20 },
		[900003] = { ITEM_MOD_INTELLECT_SHORT = 20 },
		[900004] = { ITEM_MOD_STRENGTH_SHORT = 50 },
		[900005] = { ITEM_MOD_STRENGTH_SHORT = 100 },
		[900006] = { ITEM_MOD_STRENGTH_SHORT = 100 },
		[900007] = { ITEM_MOD_STRENGTH_SHORT = 100 },
		[900008] = { ITEM_MOD_STRENGTH_SHORT = 9, ITEM_MOD_STAMINA_SHORT = 9 },
		[900009] = {},
		[900010] = { ITEM_MOD_STRENGTH_SHORT = Secret(), ITEM_MOD_STAMINA_SHORT = 30 },
		[900011] = { ITEM_MOD_AGILITY_SHORT = 5 },
		[900100] = { ITEM_MOD_STRENGTH_SHORT = 4, ITEM_MOD_STAMINA_SHORT = 3 },
		[900101] = { ITEM_MOD_STRENGTH_SHORT = 6, ITEM_MOD_STAMINA_SHORT = 8, RESISTANCE0_NAME = 100 },
		[900102] = { ITEM_MOD_INTELLECT_SHORT = 1 },
	}
	local Worn = { [1] = 900100, [5] = 900101, [11] = 900102 }
	local Tips = {
		[900009] = { lines = {
			{ leftText = "Equip: Improves your chance to get a critical strike by 2%." },
			{ leftText = "Equip: Increases attack power by 40 against Undead." },
			{ leftText = Secret() },
			{ leftText = "Use: Restores 100 health." },
		} },
	}
	local function link(id)
		return "|cff1eff00|Hitem:" .. id .. "::::::::30:::::|h[Item " .. id .. "]|h|r"
	end
	local baseInfo = C_Item.GetItemInfo
	C_Item.GetItemInfo = function(id)
		if Loaded[id] then
			return "Item " .. id, link(id), 2, 12
		end
		return baseInfo(id)
	end
	C_Item.GetItemStats = function(l, into)
		local id = tonumber(tostring(l):match("item:(%d+)"))
		for k, v in pairs(Stats[id] or {}) do
			into[k] = v
		end
		return into
	end
	C_Item.GetDetailedItemLevelInfo = function(l)
		return 12
	end
	C_TooltipInfo = {
		GetItemByID = function(id)
			return Tips[id]
		end,
		GetInventoryItem = function()
			return nil
		end,
	}
	C_Map = { GetMapInfo = function(m)
		return m == 1431 and { name = "Duskwood" } or nil
	end }
	function GetInventoryItemLink(_, slot)
		return Worn[slot] and link(Worn[slot]) or nil
	end
	local Class = { "Warrior", "WARRIOR", 1 }
	function UnitClass()
		return Class[1], Class[2], Class[3]
	end
	local Timers = {}
	C_Timer.After = function(_, fn)
		Timers[#Timers + 1] = fn
	end
	LoadRequests = {}
	Units.player = { level = 30 }

	local function rowWith(pane, text)
		for _, r in ipairs(pane.rows) do
			if r.shown and plain(r.text.text) == text then
				return r
			end
		end
	end
	local function click(pane, text)
		local r = rowWith(pane, text)
		r.scripts.OnClick(r)
		return r
	end
	local function names(pane)
		local out = {}
		for _, r in ipairs(pane.rows) do
			if r.shown then
				out[#out + 1] = plain(r.text.text)
			end
		end
		return out
	end

	-- ------------------------------------------------------------ opening
	capture(function()
		SlashCmdList.KROOLWORLDFOREVER_LOOTBROWSER("")
	end)
	local f = ns.WindowFrame()
	ns.db.up = nil
	ns.db.bothFactions = false
	ns.ShowTab("upgrades")
	check("Upgrades is the shown tab", ns.CurrentTab(), "upgrades")
	local tabbed = false
	for _, t in ipairs(f.tabs) do
		tabbed = tabbed or t.key == "upgrades"
	end
	check("the tab bar has it", tabbed, true)
	check("titles: slots, the choices, then the slot and band", f.left.title.text .. "|" .. f.mid.title.text .. "|" .. f.right.title.text, "Slots|Levels And Stats|Head, next 3 levels")
	check("the right column says Gain", f.right.colHead.text, "Gain")

	-- ------------------------------------------------------------ the slots
	local want = { "Head", "Neck", "Shoulder", "Back", "Chest", "Wrist", "Hands", "Waist", "Legs", "Feet", "Finger", "Trinket", "Main Hand", "Off Hand", "Ranged" }
	check("fifteen slots, in order", table.concat(names(f.left), ","), table.concat(want, ","))
	check("a slot shows the item level you wear there", rowWith(f.left, "Head").right.text, "12")
	check("a slot with nothing worn shows a dash", plain(rowWith(f.left, "Neck").right.text), "-")
	check("a two-slot pair shows the lower one's level (the other is empty)", rowWith(f.left, "Trinket").right.text ~= "12", true)
	check("the chosen slot is marked", rowWith(f.left, "Head").entry.selected, true)

	-- ------------------------------------------------------------ the band and the stat guess
	check("band rows come first", table.concat({ names(f.mid)[1], names(f.mid)[2], names(f.mid)[3] }, ","), "Your Level,Next 3 Levels,Next 5 Levels")
	check("a band shows its levels around yours (30)", plain(rowWith(f.mid, "Next 3 Levels").right.text), "25-33")
	check("the default band is Next 3 Levels", rowWith(f.mid, "Next 3 Levels").entry.selected, true)
	check("saved as a number", ns.db.up.band, 2)
	check("the stats come from your gear first", ns.db.up.guess, true)
	check("...Strength and Stamina carry it", ns.db.up.stats.str == true and ns.db.up.stats.sta == true, true)
	check("...Intellect (1 of 22) does not", ns.db.up.stats.int, nil)
	check("...nor armor, which goes with the class", ns.db.up.stats.armor, nil)
	check("the guess row is marked", rowWith(f.mid, "From Your Gear").entry.selected, true)
	check("a chosen stat shows a check mark", (rowWith(f.mid, "Strength").right.text or ""):find("common-icon-checkmark", 1, true) ~= nil, true)
	check("an unchosen stat does not", rowWith(f.mid, "Intellect").right.text, "")
	TooltipLog = {}
	do
		local r = rowWith(f.mid, "Strength")
		r.scripts.OnEnter(r)
	end
	check("a stat's tooltip names it", TooltipLog[1], "text:Strength")

	-- ------------------------------------------------------------ the list: level, class, order, gain
	local right = names(f.right)
	check("the best gain comes first (a secret Strength ignored, Stamina 30 - 7 = +23)", right[1], "29 Test Helm Secret")
	check("...then the next (24 - 7 = +17), then 15 - 7 = +8", right[2] .. "|" .. right[3], "30 Test Helm Two|28 Test Helm One")
	check("the gain shows in the right column", plain(rowWith(f.right, "30 Test Helm Two").right.text), "+17")
	check("an item above the band is left out", rowWith(f.right, "40 Test Helm Late"), nil)
	check("an item the class cannot wear yet (plate before 40) is left out", rowWith(f.right, "28 Test Helm Plate"), nil)
	check("an item for another class is left out", rowWith(f.right, "29 Test Helm Mage"), nil)
	check("the other faction's item is left out", rowWith(f.right, "29 Test Helm Horde"), nil)
	check("an item that is no better is left out (Intellect only)", rowWith(f.right, "29 Test Helm Cloth"), nil)
	check("a secret stat is ignored, the rest scored (30 - 7 = +23)", plain(rowWith(f.right, "29 Test Helm Secret").right.text), "+23")
		check("a quest source shows with its zone", plain(rowWith(f.right, "28 Test Helm One").sub.text), "Quest: The Plate Quest, Duskwood")
	check("a boss source reads Boss, Instance", plain(rowWith(f.right, "30 Test Helm Two").sub.text), "Test Boss, Test Dungeon")
	check("a row carries its item for the tooltip and the click", rowWith(f.right, "30 Test Helm Two").itemID, 900002)
	do
		local lines = rowWith(f.right, "30 Test Helm Two").entry.lines
		local flat = {}
		for _, l in ipairs(lines) do
			flat[#flat + 1] = type(l) == "table" and l[1] or l
		end
		local text = table.concat(flat, "\n")
		check("the tooltip shows the gain", text:find("Gain: +17", 1, true) ~= nil, true)
		check("...each stat against what you wear", text:find("Strength: 4 (you have 4)", 1, true) ~= nil and text:find("Stamina: 20 (you have 3)", 1, true) ~= nil, true)
		check("...the level and the source with its chance", text:find("Needs level 30.", 1, true) ~= nil and text:find("Test Boss, Test Dungeon (13%) [Alliance]", 1, true) ~= nil, true)
	end
	do
		local flat = {}
		for _, l in ipairs(rowWith(f.right, "28 Test Helm One").entry.lines) do
			flat[#flat + 1] = type(l) == "table" and l[1] or l
		end
		check("a stat you did not choose (armor) is not in the gain", table.concat(flat, "\n"):find("Gain: +8", 1, true) ~= nil, true)
	end

	-- ------------------------------------------------------------ owned, query, faction
	Owned[900002] = true
	ns.RefreshWindow()
	check("an item you have gets the owned mark", (rowWith(f.right, "30 Test Helm Two").right.text or ""):find("common-icon-checkmark", 1, true) ~= nil, true)
	check("...an item you do not has none", (rowWith(f.right, "28 Test Helm One").right.text or ""):find("common-icon-checkmark", 1, true), nil)
	Owned[900002] = nil
	f.search:SetText("helm one")
	f.search.scripts.OnTextChanged(f.search)
	check("the search box filters the right pane by name", table.concat(names(f.right), ","), "28 Test Helm One")
	f.search:SetText("zzzz")
	f.search.scripts.OnTextChanged(f.search)
	check("a query nothing matches says so", f.empty.text, "No item here matches that name.")
	f.search:SetText("")
	f.search.scripts.OnTextChanged(f.search)
	ns.db.bothFactions = true
	ns.RefreshWindow()
	check("Show Both Factions' Items brings the other side's in", rowWith(f.right, "29 Test Helm Horde") ~= nil, true)
	ns.db.bothFactions = false

	-- ------------------------------------------------------------ choosing
	click(f.left, "Chest")
	check("a slot click saves the slot", ns.db.up.slot, "chest")
	check("...and the right pane's title follows", f.right.title.text, "Chest, next 3 levels")
	check("a slot with nothing better says how many it looked at", f.empty.text,"1 item in this band, none better than what you wear for these stats. Try more stats or a wider band.")
	click(f.left, "Head")
	check("back to Head", ns.db.up.slot, "head")

	click(f.mid, "Intellect")
	check("a stat click turns it on", ns.db.up.stats.int, true)
	check("...and the guess off", ns.db.up.guess, false)
	right = names(f.right)
	check("Intellect counts now: the cloth helm (20 - 7 = +13) is listed", plain(rowWith(f.right, "29 Test Helm Cloth").right.text), "+13")
	click(f.mid, "Intellect")
	check("a second click turns it off", ns.db.up.stats.int, nil)
	check("the guess row goes back to your gear's stats", (function()
		click(f.mid, "Strength")
		local off = ns.db.up.stats.str
		click(f.mid, "From Your Gear")
		return off == nil and ns.db.up.guess == true and ns.db.up.stats.str == true
	end)(), true)

	click(f.mid, "Next 10 Levels")
	check("a band click saves the band", ns.db.up.band, 4)
	check("...a later item appears (50 - 7 = +43)", plain(rowWith(f.right, "40 Test Helm Late").right.text), "+43")
	check("...and plate, wearable at 40, the band top (but listed with that note)", rowWith(f.right, "28 Test Helm Plate") ~= nil, true)
	check("...the note says from which level", (function()
		for _, l in ipairs(rowWith(f.right, "28 Test Helm Plate").entry.lines) do
			if type(l) == "table" and l[1]:find("from level 40", 1, true) then
				return true
		end
		end
		return false
	end)(), true)
	click(f.mid, "Your Level")
	check("Your Level keeps the item a level above out", rowWith(f.right, "40 Test Helm Late"), nil)
	click(f.mid, "Next 3 Levels")

	-- ------------------------------------------------------------ equip lines the stat table lacks
	click(f.mid, "Strength")
	click(f.mid, "Stamina")
	click(f.mid, "Critical Strike")
	check("Critical Strike alone: the equip line's 2% counts (2 x 3 = +6)", plain(rowWith(f.right, "29 Test Helm Crit").right.text), "+6")
	check("...items with no Critical Strike are not listed", rowWith(f.right, "28 Test Helm One") == nil and rowWith(f.right, "30 Test Helm Two") == nil, true)
	check("...an item with no known source says so", plain(rowWith(f.right, "29 Test Helm Crit").sub.text), "Source unknown")
	click(f.mid, "Attack Power")
	check("...an 'against Undead' line and a secret line add nothing", plain(rowWith(f.right, "29 Test Helm Crit").right.text), "+6")
	click(f.mid, "From Your Gear")

	-- ------------------------------------------------------------ items the client has not sent
	check("an unsent item is listed, waiting", plain(rowWith(f.right, "29 Test Helm Slow").right.text), "...")
	local askedFor = false
	for _, id in ipairs(LoadRequests) do
		askedFor = askedFor or id == 900008
	end
	check("...and was asked for", askedFor, true)
	local asked = #LoadRequests
	ns.RefreshWindow()
	check("...only once", #LoadRequests, asked)
	local refreshes, realRefresh = 0, ns.RefreshWindow
	ns.RefreshWindow = function(...)
		refreshes = refreshes + 1
		return realRefresh(...)
	end
	Loaded[900008] = true
	capture(function()
		FireEvent("GET_ITEM_INFO_RECEIVED", 900008, true)
		FireEvent("ITEM_DATA_LOAD_RESULT", 900008, true)
		FireEvent("GET_ITEM_INFO_RECEIVED", 123456, true)
	end)
	check("arrivals schedule one timer, not one per event", #Timers, 1)
	check("...nothing refreshed yet", refreshes, 0)
	Timers[1]()
	check("...then the window refreshes once", refreshes, 1)
	check("the loaded item is scored now (18 - 7 = +11)", plain(rowWith(f.right, "29 Test Helm Slow").right.text), "+11")
	ns.RefreshWindow = realRefresh
	capture(function()
		FireEvent("GET_ITEM_INFO_RECEIVED", 555555, true)
	end)
	check("an item we did not ask for schedules nothing", #Timers, 1)

	-- ------------------------------------------------------------ the guess without a worn item, other classes
	Worn = {}
	ns.db.up.guess = true
	ns.RefreshWindow()
	check("nothing worn: the class's usual stats (a warrior: Strength, Stamina, Armor)", ns.db.up.stats.str == true and ns.db.up.stats.sta == true and ns.db.up.stats.armor == true, true)
	Class[1], Class[2], Class[3] = "Mage", "MAGE", 8
	ns.RefreshWindow()
	check("a mage: Intellect, Stamina, Spell Damage", ns.db.up.stats.int == true and ns.db.up.stats.sd == true and ns.db.up.stats.str == nil, true)
	check("a mage sees the cloth helm and the mage-only one, not mail", rowWith(f.right, "29 Test Helm Cloth") ~= nil and rowWith(f.right, "29 Test Helm Mage") == nil, true)
	Class[1], Class[2], Class[3] = "Warrior", "WARRIOR", 1

	-- ------------------------------------------------------------ errors and secrets
	Units.player.level = Secret()
	local ok = pcall(ns.RefreshWindow)
	check("a secret level does not error (it counts as level 1)", ok, true)
	check("...and lists nothing for level 1", f.empty.text, "Nothing for your class in this level band.")
	Units.player.level = 30
	Worn = { [1] = 900100 }
	local realLink = GetInventoryItemLink
	function GetInventoryItemLink()
		return Secret()
	end
	ok = pcall(ns.RefreshWindow)
	check("a secret worn link does not error", ok, true)
	GetInventoryItemLink = realLink
	local saved = ns.TabData.upgrades
	ns.TabData.upgrades = nil
	local a, b, c, e = ns.RefreshUpgrades(f, nil)
	check("without data the tab says so", e, "No upgrade data in this build.")
	ns.TabData.upgrades = saved
	d.items, d.info = realItems, realInfo

	-- ------------------------------------------------------------ off
	capture(function()
		SlashCmdList.KROOLWORLDFOREVER("lootbrowser off")
	end)
	local before = #Timers
	capture(function()
		FireEvent("GET_ITEM_INFO_RECEIVED", 900008, true)
		FireEvent("PLAYER_EQUIPMENT_CHANGED", 1)
	end)
	check("/kw lootbrowser off: the tab's events do nothing", #Timers, before)
	capture(function()
		SlashCmdList.KROOLWORLDFOREVER("lootbrowser on")
	end)
	f:Hide()
	ns.db.tab = nil
end
