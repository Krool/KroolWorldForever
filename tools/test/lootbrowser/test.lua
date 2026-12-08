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

-- ---------------------------------------------------------------- shipped data sentinels
do
	local D = ns.Data
	check("Data.lua loaded", type(D), "table")
	check("data names its build", D.build:match("^%d+%.%d+%.%d+%.%d+$") ~= nil, true)
	check("20+ dungeons and raids", #D.instances >= 20, true)
	check("Forever's added dungeons listed", #D.newer >= 5, true)
	local dm = ns.Instance(36)
	check("Deadmines present", dm and dm.name, "Deadmines")
	check("Deadmines levels", ns.Levels(dm), "17-26")
	check("Deadmines first boss is Rhahk'zor", dm.list[1].name, "Rhahk'zor")
	check("Deadmines last boss is Edwin VanCleef", dm.list[7].name, "Edwin VanCleef")
	local smite = dm.list[4]
	check("Mr. Smite is the 4th", smite.name, "Mr. Smite")
	local hammer
	for _, e in ipairs(ns.Loot(smite)) do
		if e.id == 7230 then
			hammer = e
		end
	end
	check("Mr. Smite drops Smite's Mighty Hammer", hammer ~= nil, true)
	check("at 20% a kill", hammer and hammer.pct, 20)
	check("its name and quality come with the data", select(1, ns.Item(7230)), "Smite's Mighty Hammer")
	check("rare quality, from classic-db (the client table lacks it)", select(2, ns.Item(7230)), 3)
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
	check("an open-ended dungeon reads 55+", ns.Levels(ns.Instance(229)), "55+")
	check("a raid at one level reads that level", ns.Levels(ns.Instance(409)), "60")
	local bosses, rares = ns.Counts(dm)
	check("counts leave the trash out", bosses + rares, #dm.list - 1)
	check("no player-facing text names cmangos", (ns.description .. ns.NOTE):lower():find("cmangos", 1, true), nil)
	check("no hub assumed in the description", ns.description:lower():find("hub", 1, true), nil)
	check("options: Show Trash Drops", ns.options[1].label, "Show Trash Drops")
	check("options: Hide Rare Extras is a choice of three", #ns.options[2].choices, 3)
	check("options: Hide Rare Extras starts off", ns.options[2].default, "0")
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
	check("boss found by name", find(found, "b:36:4") ~= nil, true)
	check("boss entry carries Kill Value's skull", find(found, "b:36:4").icon, "Interface\\Icons\\INV_Misc_Bone_HumanSkull_01")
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
	check("item page lists the boss", find(page.rows, "b:36:4") ~= nil, true)
	check("with its chance and instance", plain(find(page.rows, "b:36:4").right), "20%, Deadmines")
	check("the chance is gold", find(page.rows, "b:36:4").right:find("|cffffd100", 1, true) ~= nil, true)

	page = ns.SearchPage("b:36:4")
	check("boss page", page and plain(page.title), "Mr. Smite, Deadmines")
	check("boss page lists the hammer at 20%", find(page.rows, "i:7230") and plain(find(page.rows, "i:7230").right), "20%")
	check("boss page notes the data", page.rows[#page.rows].note ~= nil, true)

	page = ns.SearchPage("m:36")
	check("instance page", page and plain(page.title), "Deadmines 17-26")
	check("instance page starts with bosses", page.rows[1].header, "Bosses")
	check("instance page lists Mr. Smite", find(page.rows, "b:36:4") ~= nil, true)
	local trashRow = find(page.rows, "b:36:" .. #dm.list)
	check("instance page: the trash row is Trash Drops", trashRow and trashRow.text, "Trash Drops")
	local heads = 0
	for _, r in ipairs(page.rows) do
		heads = heads + (r.header == "Trash" and 1 or 0)
	end
	check("instance page: no header over the single trash row", heads, 0)
	check("unknown page", ns.SearchPage("b:1:1"), nil)

	page = ns.SearchPage("b:36:" .. #dm.list)
	check("trash page names the instance once", plain(page.title), "Trash, Deadmines")

	-- A boss's own drops (1% or more) first, then Rare Extras, likeliest first.
	local stock = ns.Instance(34)
	local kam
	for n, s in ipairs(stock.list) do
		if s.name == "Kam Deepfury" then
			kam = n
		end
	end
	page = ns.SearchPage("b:34:" .. kam)
	check("boss page: own drops first", page.rows[1].key, "i:2280")
	check("boss page: then the Rare Extras header", page.rows[2].header, "Rare Extras")
	local last = 101
	local ordered = true
	for i = 3, #page.rows - 1 do
		local pct = tonumber(plain(page.rows[i].right):match("[%d%.]+"))
		ordered = ordered and pct < 1 and pct <= last
		last = pct
	end
	check("boss page: extras are under 1% and likeliest first", ordered, true)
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
	check("first open: the first dungeon for your level", ns.db.map, 389)
	f:Hide()
	InstanceMapID, ns.db.map = 36, nil
	reopen()
	check("first open inside an instance: that instance", ns.db.map, 36)
	f:Hide()
	InstanceMapID, ns.db.map = Secret(), nil
	reopen()
	check("a secret instance id is ignored", ns.db.map, 389)
	f:Hide()
	InstanceMapID, Units.player.level, ns.db.map = 0, 5, nil
	reopen()
	check("first open below every dungeon: the first", ns.db.map, firstMap)
	f:Hide()
	Units.player.level, ns.db.map = 70, nil
	reopen()
	check("an open-ended dungeon holds a high level", ns.db.map, 109)
	ns.db.map, ns.db.npc, ns.db.name = nil, nil, nil
	check("status with nothing chosen is the count", plain(ns.HubStatus()), #ns.Data.instances .. " dungeons and raids")
	InstanceMapID = 36
	check("status inside an instance", plain(ns.HubStatus()), "Here: Deadmines")
	check("status is grey", ns.HubStatus():sub(1, 10), "|cffaaaaaa")
	InstanceMapID = 0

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
	check("Forever's added dungeons listed, without loot", rowWith(f.left, ns.Data.newer[1]) ~= nil, true)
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
	check("its bosses are numbered", rowWith(f.mid, "1. Rhahk'zor") ~= nil, true)
	check("the middle title names the instance", plain(f.mid.title.text):find("Deadmines", 1, true) ~= nil, true)
	check("middle right column is 44 wide", rowWith(f.mid, "1. Rhahk'zor").right.width, 44)
	local smite = rowWith(f.mid, "4. Mr. Smite")
	check("its bosses listed", smite ~= nil, true)
	local dm = ns.Instance(36)
	local n = #ns.WindowLoot(dm.list[4])
	check("middle right column reads 'N items'", plain(smite.right.text), n .. " items")
	check("trash is one row under the last section", rowWith(f.mid, "Trash Drops") ~= nil and not has(headsOf(f.mid), "Trash"), true)
	check("bosses sit under Bosses", has(headsOf(f.mid), "Bosses"), true)

	f.mid.scroll.vscroll, f.right.scroll.vscroll = 50, 50
	smite.scripts.OnClick(smite, "LeftButton")
	check("choosing a boss remembers its npc", ns.db.npc, dm.list[4].npc)
	check("a new boss sends the right pane to the top", f.right.scroll.vscroll, 0)
	check("...and leaves the middle one", f.mid.scroll.vscroll, 50)
	local hammer = rowWith(f.right, "Smite's Mighty Hammer")
	check("its loot listed", hammer ~= nil, true)
	check("with the chance, in gold", hammer and hammer.right.text, "|cffffd100" .. "20%" .. "|r")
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
	check("tooltip: the boss and its chance", GameTooltip.left[2], "Mr. Smite: 20% per kill")
	check("tooltip: you have it", GameTooltip.left[3], "You have this.")
	check("tooltip: the click hint", GameTooltip.left[4], "Shift-click to link, Ctrl-click to try it on")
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
	hammer.scripts.OnClick(hammer, "LeftButton")
	check("a click goes to the game's modified click", ModifiedClicks[#ModifiedClicks], "link")
	ItemCache[7230] = nil
	ShiftDown = true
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

	-- Order: own drops (1% or more) first, then Rare Extras.
	local stock = ns.Instance(34)
	local kam
	for i, s in ipairs(stock.list) do
		if s.name == "Kam Deepfury" then
			kam = i
		end
	end
	ns.Select(stock, kam)
	ns.RefreshWindow()
	local rows = rowsOf(f.right)
	check("own drop first", rows[1].entry.item, 2280)
	check("Rare Extras header", has(headsOf(f.right), "Rare Extras"), true)
	local tail = true
	for i = 2, #rows do
		tail = tail and rows[i].entry.pct < 1
	end
	check("then only drops under 1%", tail, true)
	check("a boss's right column header says Chance", f.right.colHead.text, "Chance")
	check("the middle one says Items", f.mid.colHead.text, "Items")

	-- Options.
	root.SetOption(ns, "minChance", "5")
	check("Hide Rare Extras: under 5% gone", #rowsOf(f.right), 0)
	check("...and the empty state says no drops", f.empty.text, "No drops listed.")
	check("...with its picture", f.empty.art.shown, true)
	root.SetOption(ns, "minChance", "0")
	check("Off lists them again", #rowsOf(f.right) > 1, true)
	check("the empty state goes with its picture", f.empty.shown == false and f.empty.art.shown == false, true)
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
	check("...and it falls back to the first entry", plain(f.right.title.text), "Rhahk'zor")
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
	local added = rowWith(f.left, ns.Data.newer[1])
	check("added rows have no hover tip", added.entry.onEnter, nil)
	added.scripts.OnClick(added, "LeftButton")
	check("an added dungeon is selected", rowWith(f.left, ns.Data.newer[1]).sel.shown, true)
	check("its empty state names it", f.empty.text, ("Forever added %s. Its loot is not in Loot Browser yet."):format(ns.Data.newer[1]))
	check("...picture and all", f.empty.shown and f.empty.art.shown, true)
	check("...no instance selected", rowWith(f.left, "Deadmines").sel.shown, false)

	-- Scroll: a new instance sends the middle pane to the top.
	f.mid.scroll.vscroll = 40
	rowWith(f.left, "Molten Core").scripts.OnClick(rowWith(f.left, "Molten Core"), "LeftButton")
	check("a new instance sends the middle pane to the top", f.mid.scroll.vscroll, 0)
	check("choosing it clears the added-dungeon state", f.empty.shown, false)
	rowWith(f.left, "Deadmines").scripts.OnClick(rowWith(f.left, "Deadmines"), "LeftButton")
	smite = rowWith(f.mid, "4. Mr. Smite")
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
	check("a wide window gives the right pane all it has", f.right.width + 34, 1400 - 200 - 210 - 36)
	f.GetWidth = nil
	f.scripts.OnSizeChanged(f)

	-- The search box.
	local box = f.search
	check("a search box in the top band", type(box), "table")
	check("the box's hint", box.Instructions.text, "Search bosses and items")
	check("its left edge clears the portrait", box.points[1][2] >= 68, true)
	box.text = "smite"
	box.scripts.OnTextChanged(box)
	check("search: the middle pane lists the boss with its instance", rowWith(f.mid, "Mr. Smite, Deadmines") ~= nil, true)
	local hit = rowWith(f.right, "Smite's Mighty Hammer")
	check("search: the right pane lists the item", hit ~= nil, true)
	check("search: boss and instance in the dim column", hit.sub.text, "Mr. Smite, Deadmines")
	check("search: the chance", plain(hit.right.text), "20%")
	check("search: the titles say so", f.mid.title.text, 'Bosses matching "smite"')
	f.right.scroll.vscroll = 30
	box.text = "smite's"
	box.scripts.OnTextChanged(box)
	check("a new search sends the panes to the top", f.right.scroll.vscroll, 0)
	box.text = "zzqq"
	box.scripts.OnTextChanged(box)
	check("search: nothing found says so", f.empty.text, "Nothing matches.")
	box.text = "rhahk"
	box.scripts.OnTextChanged(box)
	local rz = rowWith(f.mid, "Rhahk'zor, Deadmines")
	rz.scripts.OnClick(rz, "LeftButton")
	check("clicking a boss selects it", ns.db.npc, dm.list[1].npc)
	check("...and clears the search", box.text, "")
	check("...back to the instance's bosses", rowWith(f.mid, "1. Rhahk'zor") ~= nil, true)
	box.text = "smite"
	box.scripts.OnTextChanged(box)
	hit = rowWith(f.right, "Smite's Mighty Hammer")
	hit.scripts.OnClick(hit, "LeftButton")
	check("clicking an item selects its boss", ns.db.npc, dm.list[4].npc)
	check("...and clears the search", box.text, "")
	box.text = "smite"
	box.scripts.OnTextChanged(box)
	box.scripts.OnEscapePressed(box)
	check("Escape clears the box", box.text, "")
	box.scripts.OnTextChanged(box)
	check("...and the search", rowWith(f.mid, "4. Mr. Smite") ~= nil, true)
	box.text = "a"
	box.scripts.OnTextChanged(box)
	check("one letter is not a search", rowWith(f.mid, "4. Mr. Smite") ~= nil, true)
	box.text = ""

	-- The footer.
	check("footer note", f.note.text, "Classic drop data: Forever may have changed some drops.")
	local anchoredToGear = false
	for _, p in ipairs(f.note.points) do
		anchoredToGear = anchoredToGear or (p[1] == "RIGHT" and p[2] == f.gear)
	end
	check("the footer's right edge is on the gear button", anchoredToGear, true)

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
	check("/kwloot <part of a boss> opens on it", ns.db.npc, dm.list[7].npc)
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
end

realPrint(("%d checks, %d failed"):format(count, failures))
if failures > 0 then
	error(failures .. " Loot Browser check(s) failed")
end
