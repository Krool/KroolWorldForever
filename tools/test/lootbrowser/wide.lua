-- Loot Browser's wide lists (0.71.0; test.lua includes this file, after the tabs' own): the All slot, Buyable, the data's
-- stats, work done in slices of a frame with its bar, and panes that draw only what is in view. Owner, 2026-12-25: "lets
-- add a toggle near both factions on loot browser that is 'Buyable' which means it has an auction value. and lets add an
-- All category for gear filter. only load the top ones from other categories. consider ways to improve the load times on
-- wide searches", "or make it not lock up and have nice feedback".

do
	local check, ns, root, plain, capture = LB.check, LB.ns, LB.root, LB.plain, LB.capture
	local d = ns.TabData.upgrades

	-- ------------------------------------------------------------ the generated data: what an item gives
	do
		local KNOWN = {}
		for k in ("str agi sta int spi armor ap rap sp sd heal sdArcane sdFire sdFrost sdHoly sdNature sdShadow mp5 hp5 crit hit def avoid bv exp dps"):gmatch("%S+") do
			KNOWN[k] = true
		end
		local all, with, bad, dps, weapons = 0, 0, {}, 0, 0
		for id, line in pairs(d.info) do
			all = all + 1
			local kind, text = line:match("^%d+;%d*;%d+;(%d+);%d+;%a*;[%d,]*;(.*)$")
			if text then
				with = with + 1
				for part in text:gmatch("[^,]+") do
					local k, v = part:match("^(%w+)=(%-?[%d%.]+)$")
					if not KNOWN[k or ""] or not tonumber(v) then
						bad[#bad + 1] = id .. " " .. part
					end
				end
				if tonumber(kind) >= 200 and tonumber(kind) < 300 then
					weapons = weapons + 1
					dps = dps + (text:find("dps=", 1, true) and 1 or 0)
				end
			end
		end
		check("the data counts its items (the bar's first half)", d.count, all)
		check("...and has the stats of nine in ten", with > all * 0.9, true)
		check("...in stats Upgrades knows", table.concat(bad, "; "), "")
		check("...a damage a second for the weapons", dps > weapons * 0.95, true)
		check("Mask of the Unforgiven: 13 Stamina, 14 crit, 20 hit, 6 defense", d.info[13404]:match("[^;]*$"), "sta=13,armor=132,crit=14,hit=20,def=6")
		check("an item's sources are still found before its stats", #(ns.GearSources(13404) or {}) >= 0 and ns.GearSources(16672) ~= nil, true)
	end

	-- ------------------------------------------------------------ stand-ins
	local real = { items = d.items, info = d.info, src = d.src, equip = d.equip, proc = d.proc, sets = d.sets, count = d.count }
	local realAfter, realInfo, realStats, realRequest, realTip = C_Timer.After, C_Item.GetItemInfo, C_Item.GetItemStats, C_Item.RequestLoadItemDataByID, C_TooltipInfo
	local realLink, realClass, realUp = GetInventoryItemLink, UnitClass, ns.db.up
	d.items, d.info, d.src, d.equip, d.proc, d.sets = {}, {}, { "-qA Quest", "hqHorde Quest", "-wBox" }, {}, {}, {}
	local function add(id, name, slot, kind, stats, src)
		d.items[id] = "2" .. name
		d.info[id] = "29;;" .. slot .. ";" .. kind .. ";0;;" .. (src or 1) .. (stats and ";" .. stats or "")
	end
	for i = 1, 8 do
		add(910000 + i, "Wide Helm " .. i, 1, 403, "str=" .. i)
	end
	add(910011, "Wide Chest", 5, 403, "str=20,sta=4")
	add(910012, "Wide Belt", 6, 403, "sp=9")
	add(910013, "Wide Horde Belt", 6, 403, "str=3", 2)
	add(910014, "Wide Gloves", 10, 403, "str=2,armor=50")
	add(910015, "Wide Boots", 8, 403) -- the data does not know its stats: the game says
	add(910016, "Wide Odd Boots", 8, 403, "avoid=-15,str=1")
	d.count = 14
	local Loaded, Stats, Asked, Info = {}, {}, {}, {}
	C_Item.GetItemInfo = function(id)
		Info[id] = true
		if Loaded[id] then
			return "Item " .. id, "|cff1eff00|Hitem:" .. id .. "::::::::30:::::|h[Item]|h|r", 2, 12
		end
	end
	C_Item.GetItemStats = function(l, into)
		for k, v in pairs(Stats[tonumber(l:match("item:(%d+)"))] or {}) do
			into[k] = v
		end
		return into
	end
	C_Item.RequestLoadItemDataByID = function(id)
		Asked[#Asked + 1] = id
	end
	C_TooltipInfo = { GetItemByID = function()
		return nil
	end }
	function GetInventoryItemLink()
		return nil
	end
	function UnitClass()
		return "Warrior", "WARRIOR", 1
	end
	Units.player = { level = 30 }
	PlayerFaction = "Alliance"
	local Timers = {}
	C_Timer.After = function(wait, fn)
		Timers[#Timers + 1] = { wait = wait, fn = fn }
	end
	-- Runs the timers waiting now, or until none is left.
	local function tick(all)
		local n = 0
		repeat
			local list = Timers
			Timers = {}
			for _, t in ipairs(list) do
				t.fn()
			end
			n = n + 1
		until not all or #Timers == 0 or n > 5000
		return n
	end
	local f = ns.WindowFrame()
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
	end
	-- What a pane shows, top to bottom: "[Header]" and rows' names.
	local function shown(pane)
		local list = {}
		for _, h in ipairs(pane.heads) do
			if h.shown then
				list[#list + 1] = { y = h.points[1][3], text = "[" .. h.text .. "]" }
			end
		end
		for _, r in ipairs(pane.rows) do
			if r.shown then
				list[#list + 1] = { y = r.points[1][3], text = plain(r.text.text) }
			end
		end
		table.sort(list, function(a, b)
			return a.y > b.y
		end)
		local out = {}
		for i, e in ipairs(list) do
			out[i] = e.text
		end
		return out
	end
	local function type_(text)
		f.search:SetText(text)
		f.search.scripts.OnTextChanged(f.search)
	end

	-- ------------------------------------------------------------ All
	ns.db.up = { band = 2, slot = "all", stats = { str = true }, guess = false }
	ns.db.tab = "upgrades"
	capture(function()
		ns.OnOpen()
	end)
	ns.RefreshWindow()
	check("All is the first slot, and picked", f.left.rows[1].text.text .. "|" .. tostring(rowWith(f.left, "All").entry.selected), "All|true")
	check("...its title", f.right.title.text, "All Slots, next 3 levels")
	check("the best 5 of each slot, the slot with the biggest gain first", table.concat(shown(f.right), ","),
		"[Chest],29 Wide Chest,[Head],29 Wide Helm 8,29 Wide Helm 7,29 Wide Helm 6,29 Wide Helm 5,29 Wide Helm 4,3 more for Head...,[Hands],29 Wide Gloves,[Feet],29 Wide Odd Boots,Loading 1 more item from the game...")
	check("...and it counts them all", plain(rowWith(f.left, "All").right.text), "11")
	check("...an item scores from the data with nothing loaded (20 Strength)", plain(rowWith(f.right, "29 Wide Chest").right.text), "+20")
	do
		GameTooltip:Reset()
		local r = rowWith(f.left, "All")
		r.scripts.OnEnter(r)
		check("...its tooltip says what it lists, and that one item is still to come", table.concat(GameTooltip.left, "\n"), "The best 5 for each slot, the slot with the biggest gain first.\n11 upgrades in this band for your stats, with 1 item still loading from the game.")
	end
	-- "only load the top ones from other categories": the rows shown and the one item the data does not know.
	table.sort(Asked)
	check("only the rows shown are asked of the game, and what the data does not know", table.concat(Asked, ","), "910004,910005,910006,910007,910008,910011,910014,910015,910016")
	-- (Even asking for an item's info has the client fetch it: that is what a wide list did to every item in it.)
	check("...not even its info for a row left out (Wide Helm 1 to 3, the Horde's belt)", Info[910001] or Info[910002] or Info[910003] or Info[910013], nil)
	click(f.right, "3 more for Head...")
	check("a slot's last row opens it whole", ns.db.up.slot .. "|" .. #shown(f.right), "head|8")
	check("...without scoring it again (the same reading)", f.right.title.text, "Head, next 3 levels")
	click(f.left, "All")
	check("All by a click, saved", ns.db.up.slot, "all")
	type_("helm 1")
	check("a search in All: its names only", table.concat(shown(f.right), ","), "[Head],29 Wide Helm 1")
	type_("")
	ns.db.up.stats = { sd = true }
	ns.RefreshWindow()
	check("spell power from the data is spell damage", plain(rowWith(f.right, "29 Wide Belt").right.text), "+9")
	ns.db.up.stats = { avoid = true, str = true }
	ns.RefreshWindow()
	check("a penalty counts against an item (1 - 15)", rowWith(f.right, "29 Wide Odd Boots"), nil)
	ns.db.up.stats = {}
	ns.RefreshWindow()
	check("All with no stat picked says so", f.empty.text .. "|" .. rowWith(f.left, "All").right.text, "Pick at least one stat.|")
	ns.db.up.stats = { str = true }

	-- ------------------------------------------------------------ the game's own numbers take over
	ns.db.up.slot = "head"
	ns.RefreshWindow()
	Loaded[910008], Stats[910008] = true, { ITEM_MOD_STRENGTH_SHORT = 6.5 }
	Loaded[910003], Stats[910003] = true, { ITEM_MOD_STRENGTH_SHORT = 30 }
	ns.RefreshWindow()
	check("a loaded item scores by the game's numbers, and the list is in order again", table.concat(shown(f.right), ","), "29 Wide Helm 3,29 Wide Helm 7,29 Wide Helm 8,29 Wide Helm 6,29 Wide Helm 5,29 Wide Helm 4,29 Wide Helm 2,29 Wide Helm 1")
	check("...at its real gain", plain(rowWith(f.right, "29 Wide Helm 3").right.text), "+30")
	-- One whose real stats are no gain leaves the list; one the game refuses twice too.
	Loaded[910007], Stats[910007] = true, {}
	d.info[910007] = "29;;1;403;0;;1" -- (nothing from the data either, once the game has said)
	ns.RefreshWindow()
	check("...an item that gives nothing after all is off the list", rowWith(f.right, "29 Wide Helm 7"), nil)
	capture(function()
		FireEvent("ITEM_DATA_LOAD_RESULT", 910006, false)
		ns.RefreshWindow()
		FireEvent("ITEM_DATA_LOAD_RESULT", 910006, false)
		ns.RefreshWindow()
	end)
	check("...and one the game refuses twice", rowWith(f.right, "29 Wide Helm 6"), nil)
	check("the slot counts what is left", plain(rowWith(f.left, "Head").right.text), "6")
	-- A stat the game's table does not name comes from the data (one school's damage, whatever the client speaks).
	add(910020, "Wide Fire Belt", 6, 401, "sdFire=12") -- cloth: a mage wears it
	Loaded[910020], Stats[910020] = true, {}
	local copy = {}
	for id, line in pairs(d.info) do
		copy[id] = line
	end
	d.info = copy
	function UnitClass()
		return "Mage", "MAGE", 8
	end
	ns.db.up.slot, ns.db.up.stats = "waist", { sd = true }
	ns.RefreshWindow()
	check("a school's damage the game's table does not name", plain(rowWith(f.right, "29 Wide Fire Belt").right.text), "+12")
	function UnitClass()
		return "Warrior", "WARRIOR", 1
	end
	ns.db.up.stats = { str = true }

	-- ------------------------------------------------------------ Buyable
	local Prices, Ages, Lookups, OnScan = { [910001] = 12345, [910013] = 20000, [910011] = 500 }, { [910001] = 5 }, 0, nil
	local function auctionator(on)
		Auctionator = on and { API = { v1 = {
			GetAuctionPriceByItemID = function(_, id)
				Lookups = Lookups + 1
				return Prices[id]
			end,
			GetAuctionAgeByItemID = function(_, id)
				return Ages[id]
			end,
			RegisterForDBUpdate = function(_, fn)
				OnScan = fn
			end,
		} } } or nil
	end
	local function toggle(on)
		f.buyable.GetChecked = function()
			return on
		end
		f.buyable.scripts.OnClick(f.buyable)
	end
	f.buyable.SetEnabled = function(self, on)
		self.enabled = on
	end
	f.buyable.SetChecked = function(self, on)
		self.checked = on
	end
	local function rightOn(region, other)
		for _, p in ipairs(region.points) do
			if p[1] == "RIGHT" and p[2] == other then
				return true
			end
		end
		return false
	end
	check("Buyable sits between Opacity and Both Factions", rightOn(f.opacity, f.buyable) and rightOn(f.buyable, f.both) and f.buyableText.text ~= nil, true)
	auctionator(false)
	ns.db.buyable = true
	ns.db.up.slot = "head"
	ns.RefreshWindow()
	check("without Auctionator Buyable does nothing", #shown(f.right) > 1, true)
	check("...its box is greyed and unticked", tostring(f.buyable.enabled) .. "|" .. tostring(f.buyable.checked) .. "|" .. f.buyableText.text, "false|false||cffaaaaaaBuyable|r")
	do
		GameTooltip:Reset()
		f.buyable.scripts.OnEnter(f.buyable)
		check("...and its tooltip says what it needs", tostring(GameTooltip.left[1]):find("Needs the Auctionator addon", 1, true) ~= nil, true)
	end
	ns.db.buyable = false
	auctionator(true)
	root.OnAuctionPrices(function() end) -- (the window was built before there was one: this hooks every listener up)
	ns.RefreshWindow()
	check("with it the box can be ticked", tostring(f.buyable.enabled) .. "|" .. tostring(f.buyable.checked) .. "|" .. f.buyableText.text, "true|false|Buyable")
	check("...and off, everything is listed", #shown(f.right), 6)
	check("...with no price asked for", Lookups, 0)
	toggle(true)
	check("ticked: the option is on", ns.db.buyable, true)
	check("only what has an auction price is listed", table.concat(shown(f.right), ","), "29 Wide Helm 1")
	check("...with its price beside it", plain(rowWith(f.right, "29 Wide Helm 1").sub.text), "1g 23s 45c")
	do
		local text = {}
		for _, l in ipairs(rowWith(f.right, "29 Wide Helm 1").entry.lines) do
			text[#text + 1] = plain(type(l) == "table" and l[1] or l)
		end
		text = table.concat(text, "\n")
		check("...the tooltip: the price, when it was seen, and the sources", text:find("From:\nAuction house: 1g 23s 45c, seen 5 days ago\nQuest: A Quest", 1, true) ~= nil, true)
	end
	click(f.left, "All")
	check("...in All too, the other faction's belt with a price (you can buy it)", table.concat(shown(f.right), ","), "[Chest],29 Wide Chest,[Waist],29 Wide Horde Belt,[Head],29 Wide Helm 1")
	click(f.left, "Hands")
	check("a slot with nothing for sale says why", f.empty.text, "Nothing your class can use here has an auction price in Auctionator. Untick Buyable (below) to see the rest, or pick a wider band under Levels.")
	ns.db.up.slot = "head"
	ns.RefreshWindow()
	local before = Lookups
	ns.RefreshWindow()
	check("a price is looked up once", Lookups, before)
	Prices[910002] = 777
	OnScan()
	check("a new scan's prices are used at once", table.concat(shown(f.right), ","), "29 Wide Helm 2,29 Wide Helm 1")
	-- Every other tab too: a list keeps its place, dimmed, with what is left.
	ns.TabData.zzwide = { label = "Wide Tab", title = "Wide", col = "", groups = {
		{ name = "Wide Group", right = "3", lists = { { name = "Mixed", items = "910001:1,910003:2" }, { name = "None", items = "910004:1" }, { name = "Enchants", items = "s1219580:1" } } },
	} }
	ns.db.tab = "zzwide"
	ns.RefreshWindow()
	check("Buyable on a catalog tab: the list's priced items", table.concat(shown(f.right), ","), "Wide Helm 1")
	-- The price in the list (owner, 2026-12-26: "if buyable is toggled, show auction value instead of source text").
	local function tipOf(row)
		GameTooltip:Reset()
		row.scripts.OnEnter(row)
		local out = {}
		for i, l in ipairs(GameTooltip.left) do
			out[i] = plain(l)
		end
		return "\n" .. table.concat(out, "\n") .. "\n"
	end
	check("...with its price where its slot was", plain(rowWith(f.right, "Wide Helm 1").sub.text), "1g 23s 45c")
	check("...and the tooltip says how old that is", tipOf(rowWith(f.right, "Wide Helm 1")):find("\nAuction house: 1g 23s 45c, seen 5 days ago\n", 1, true) ~= nil, true)
	check("...the counts follow", rowWith(f.left, "Wide Group").right.text .. "|" .. plain(rowWith(f.mid, "Mixed").right.text) .. "|" .. plain(rowWith(f.mid, "None").right.text), "|cffaaaaaa1|r|1 item|0 items")
	check("...a list with none stays, dimmed", rowWith(f.mid, "None").text.text, "|cffaaaaaaNone|r")
	click(f.mid, "None")
	check("...and says why it is empty", f.empty.text, "Nothing here has an auction price in Auctionator. Untick Buyable (below) to see it all.")
	click(f.mid, "Enchants")
	check("...an enchant is nothing to buy", #shown(f.right), 0)
	type_("wide helm")
	check("...the search finds only what has a price", table.concat(shown(f.right), ","), "[Wide Tab],Wide Helm 1")
	check("...with its price where the list it is in was", plain(rowWith(f.right, "Wide Helm 1").sub.text), "1g 23s 45c")
	check("...which its tooltip still says", tipOf(rowWith(f.right, "Wide Helm 1")):find("\nClick to open Mixed, Wide Group.\n", 1, true) ~= nil, true)
	do
		local w = f.right.width
		f.right.width = 226 -- the narrowest window, where the column goes
		ns.RefreshWindow()
		check("...in the narrowest window too", f.right.subW, 70)
		ns.db.buyable = false
		ns.RefreshWindow()
		check("...where the slot or place has no room", f.right.subW, 0)
		check("unticked, a search says where again", rowWith(f.right, "Wide Helm 1").entry.sub, "Mixed, Wide Group")
		check("...and the tooltip has no price of ours", tipOf(rowWith(f.right, "Wide Helm 1")):find("Auction house", 1, true), nil)
		ns.db.buyable, f.right.width = true, w
		ns.RefreshWindow()
	end
	type_("wide helm 3")
	check("...and says why it found nothing", f.empty.text, "Nothing with an auction price matches on any tab. Untick Buyable (below) to search everything.")
	type_("")
	do
		local _, found = ns.CatalogFind("zzwide", { "wide", "helm" })
		check("the hub's search and the tooltips take no notice of it", #found, 3)
	end
	ns.TabData.zzwide = nil
	-- A boss's drops.
	ns.db.tab = "dungeons"
	ns.Select(ns.Instance(36), 1)
	Prices[872] = 90000
	OnScan()
	check("Buyable on Dungeons: a boss's priced drop", (function()
		for n in ipairs(ns.Instance(36).list) do
			ns.Select(ns.Instance(36), n)
			ns.RefreshWindow()
			for _, r in ipairs(f.right.rows) do
				if r.shown and r.itemID ~= 872 then
					return "also " .. tostring(r.itemID)
				elseif r.shown and plain(r.sub.text) ~= "9g 0s 0c" then
					return "without its price: " .. plain(r.sub.text)
				end
			end
		end
		return "only that"
	end)(), "only that")
	check("...and a boss with none says so", f.empty.text, "Nothing here has an auction price in Auctionator. Untick Buyable (below) to see it all.")
	check("...an item Buyable hides there: the click's hint says so", (function()
		local w = ns.BestDrop(7230)
		return ns.OpenHint("Mr. Smite", w)
	end)(), "Click to open Mr. Smite. The item is not in its list: Buyable is on (below), and it has no auction price.")
	toggle(false)
	check("unticked: everything is back", ns.db.buyable == false and #ns.WindowLoot(ns.Instance(36).list[1]) > 0, true)
	auctionator(false)

	-- ------------------------------------------------------------ work in slices, with a bar
	-- A clock that runs three milliseconds at each look: a slice then ends after a few items.
	local clock = 0
	GetTimePreciseSec = function()
		clock = clock + 0.003
		return clock
	end
	for i = 1, 400 do
		add(920000 + i, "Slice Helm " .. i, 1, 403, "str=" .. (i % 90 + 1))
		add(930000 + i, "Slice Chest " .. i, 5, 403, "str=" .. (i % 70 + 1))
	end
	local function newInfo()
		local t = {}
		local n = 0
		for id, line in pairs(d.info) do
			t[id] = line
			n = n + 1
		end
		d.info, d.count = t, n
	end
	newInfo()
	ns.db.tab, ns.db.up = "upgrades", { band = 5, slot = "head", stats = { str = true }, guess = false }
	Timers = {}
	ns.RefreshWindow()
	check("a wide list is not read in one go", f.empty.text .. "|" .. #Timers, "Scoring gear...|1")
	check("...the slots say they are not read yet", plain(rowWith(f.left, "Head").right.text) .. plain(rowWith(f.left, "Ranged").right.text), "......")
	check("...no bar for the first moment", f.busy.shown, false)
	local bars, parts, headAt, chestAt, frames = 0, {}, nil, nil, 0
	while #Timers > 0 and frames < 5000 do
		frames = frames + 1
		clock = clock + 0.016
		tick()
		if f.busy.shown then
			bars = bars + 1
			parts[#parts + 1] = tonumber(f.busy.text.text:match("^Scoring gear: (%d+)%%$"))
		end
		headAt = headAt or (rowWith(f.right, "29 Slice Helm 89") and frames)
		chestAt = chestAt or (plain(rowWith(f.left, "Chest").right.text) ~= "..." and frames)
	end
	check("it goes on a slice a frame until it is done", frames > 5 and #Timers == 0, true)
	check("...with a bar that says how far it is", bars > 3 and parts[1] < parts[#parts] and parts[#parts] <= 100, true)
	check("...that never goes back", (function()
		for i = 2, #parts do
			if parts[i] < parts[i - 1] then
				return parts[i - 1] .. " to " .. parts[i]
			end
		end
		return "no"
	end)(), "no")
	check("...the slot shown comes before the others", headAt ~= nil and chestAt ~= nil and headAt <= chestAt and headAt < frames, true)
	check("...and the bar goes when it is done", f.busy.shown, false)
	local sliced = table.concat(shown(f.right), ",") .. "|" .. plain(rowWith(f.left, "Chest").right.text)
	newInfo()
	local slicedClock = GetTimePreciseSec
	GetTimePreciseSec = nil
	ns.RefreshWindow()
	check("the same list as in one go", table.concat(shown(f.right), ",") .. "|" .. plain(rowWith(f.left, "Chest").right.text), sliced)
	check("...150 rows at the most", #shown(f.right), 150)
	GetTimePreciseSec = slicedClock

	-- The slot shown is read first, wherever it stands: Chest before Head here.
	newInfo()
	Timers = {}
	ns.db.up.slot = "chest"
	ns.RefreshWindow()
	local order = ""
	while #Timers > 0 and order == "" do
		tick()
		if plain(rowWith(f.left, "Chest").right.text) ~= "..." then
			order = "Chest, then Head: " .. plain(rowWith(f.left, "Head").right.text)
		end
	end
	check("the slot shown is read before those above it", order, "Chest, then Head: ...")
	tick(true)
	ns.db.up.slot = "head"
	ns.RefreshWindow()

	-- A new choice drops the old work; a closed window lets it rest, and opening goes on.
	newInfo()
	Timers = {}
	ns.RefreshWindow()
	tick()
	ns.db.up.stats = { agi = true, str = true }
	ns.RefreshWindow()
	f:Hide()
	check("a closed window ends the work", tick(true) < 5 and #Timers, 0)
	f:Show()
	ns.RefreshWindow()
	tick(true)
	check("...and opened again it finishes", rowWith(f.right, "29 Slice Helm 89") ~= nil and f.busy.shown, false)
	-- Another tab: the work stops there.
	newInfo()
	ns.RefreshWindow()
	ns.ShowTab("dungeons")
	check("another tab ends the work", tick(true) < 5 and f.busy.shown, false)
	-- An error in the work is logged once, and the tab still answers.
	ns.ShowTab("upgrades")
	tick(true)
	newInfo()
	KroolWorldForeverDB.errors = {}
	local realBreathe = ns.Breathe
	capture(function()
		ns.Breathe = function() -- (only the work calls it)
			error("test: broken")
		end
		ns.RefreshWindow()
		tick(true)
	end)
	ns.Breathe = realBreathe
	do
		local e = (KroolWorldForeverDB.errors or {})[1]
		check("an error in the work is caught and logged", e and e.where .. "|" .. tostring(e.message):match("test: broken"), "work|test: broken")
		check("...once, not at every drawing", e and e.count, 1)
		ns.RefreshWindow()
		check("...nor again while nothing changed", e and e.count, 1)
		check("...with the bar gone and the slots still there", f.busy.shown == false and rowWith(f.left, "Head") ~= nil, true)
	end
	KroolWorldForeverDB.errors = {}
	newInfo()
	ns.RefreshWindow()
	tick(true)
	check("...and the next reading is whole", rowWith(f.right, "29 Slice Helm 89") ~= nil, true)

	-- The search over every tab, in slices too: a tab at a time, the bar naming the one it is on.
	ns.ShowTab("world")
	tick(true)
	type_("of the")
	local first, names, partial = #shown(f.right), {}, false
	frames = 0
	while #Timers > 0 and frames < 5000 do
		frames = frames + 1
		clock = clock + 0.016
		tick()
		if f.busy.shown then
			names[f.busy.text.text:match("^Searching (.-): %d+%%$") or "?"] = true
			partial = partial or #shown(f.right) > 0
		end
	end
	local full = shown(f.right)
	check("a search of every tab goes on after its first slice", frames > 5 and first < #full, true)
	check("...with a bar naming the tab it is on", (names.Crafting or names.Dungeons or names.PvP) == true and names["?"] == nil, true)
	check("...listing the tabs it got through", partial, true)
	check("...the shown tab's matches first", full[1], "[World Drops]")
	GetTimePreciseSec = nil
	ns.RefreshWindow()
	check("...the same matches as in one go", table.concat(shown(f.right), ","), table.concat(full, ","))
	GetTimePreciseSec = slicedClock
	type_("of the s")
	type_("of the sw")
	tick(true)
	check("typing on drops the search before", f.right.title.text .. "|" .. tostring(f.busy.shown), "Items matching \"of the sw\"|false")
	type_("")
	check("a cleared box ends it", tick(true) < 5 and f.busy.shown, false)
	GetTimePreciseSec = nil

	-- ------------------------------------------------------------ only the rows in view
	ns.ShowTab("upgrades")
	f.GetWidth = function()
		return 880
	end
	f.GetHeight = function()
		return 520
	end
	capture(function()
		ns.OnOpen()
	end)
	f.right.scroll:SetVerticalScroll(0)
	ns.RefreshWindow()
	local top = shown(f.right)
	check("a pane draws the rows in view, and a few past them", #top > 18 and #top < 30, true)
	check("...from the best", top[1], rowWith(f.right, top[1]) and top[1])
	check("...with room for all of them (150 rows of 22, and the edges)", (function()
		local set
		local realSet = f.right.content.SetHeight
		f.right.content.SetHeight = function(_, h)
			set = h
		end
		ns.RefreshWindow()
		f.right.content.SetHeight = realSet
		return set
	end)(), 150 * 22 + 8)
	local function scroll(v)
		f.right.scroll:SetVerticalScroll(v)
		f.right.scroll.scripts.OnVerticalScroll(f.right.scroll, v)
	end
	local widgets = #f.right.rows
	local fifth = f.right.rows[9]
	local was = plain(fifth.text.text)
	scroll(22 * 3)
	check("scrolled a little: a row in view keeps its place and widget", plain(fifth.text.text) .. "|" .. fifth.points[1][3], was .. "|" .. -(4 + 8 * 22))
	scroll(22 * 100)
	local mid = shown(f.right)
	check("scrolled far: other rows, at their places", #mid > 18 and mid[1] ~= top[1], true)
	check("...on the widgets there are", #f.right.rows, widgets)
	check("...each row shows the item it carries", (function()
		for _, r in ipairs(f.right.rows) do
			if r.shown and (r.entry.item ~= r.itemID or r.entry.text ~= r.text.text) then
				return "no"
			end
		end
		return "yes"
	end)(), "yes")
	scroll(99999)
	local last = shown(f.right)
	check("past the end: the last rows", #last > 15 and last[#last] ~= mid[#mid], true)
	scroll(0)
	check("back at the top: the first ones", table.concat(shown(f.right), ","), table.concat(top, ","))
	-- Headers between them (All).
	ns.db.up.slot = "all"
	ns.RefreshWindow()
	local heads = 0
	for _, h in ipairs(f.right.heads) do
		heads = heads + (h.shown and 1 or 0)
	end
	check("headers are drawn with their rows", heads >= 2 and shown(f.right)[1]:sub(1, 1), "[")
	f.GetWidth, f.GetHeight = nil, nil

	-- ------------------------------------------------------------ off
	GetTimePreciseSec = slicedClock
	newInfo()
	Timers = {}
	ns.RefreshWindow()
	check("work under way", #Timers > 0, true)
	capture(function()
		SlashCmdList.KROOLWORLDFOREVER("lootbrowser off")
	end)
	check("/kw lootbrowser off ends it", tick(true) < 5 and #Timers, 0)
	capture(function()
		SlashCmdList.KROOLWORLDFOREVER("lootbrowser on")
	end)

	-- ------------------------------------------------------------ back
	GetTimePreciseSec = nil
	for k, v in pairs(real) do
		d[k] = v
	end
	C_Timer.After, C_Item.GetItemInfo, C_Item.GetItemStats, C_Item.RequestLoadItemDataByID, C_TooltipInfo = realAfter, realInfo, realStats, realRequest, realTip
	GetInventoryItemLink, UnitClass, ns.db.up = realLink, realClass, realUp
	ns.db.tab, ns.db.buyable = nil, false
	f:Hide()
end
