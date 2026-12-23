-- Loot Browser's world drops tab: its checks (test.lua includes this file; LB carries check, ns, root, plain, capture).
-- The data is generated (tools/lootbrowser-data/gen-world.js); these check its contract and the sentinels
-- verified in classic-db's pools, ATT's list and Forever's tables when it was written.
do
	local check, ns = LB.check, LB.ns
	local d = ns.TabData.world

	check("world: the data file loaded", type(d), "table")
	if type(d) ~= "table" then
		return
	end
	check("world: the tab is available", ns.TabAvailable("world"), true)
	local shown = false
	for _, k in ipairs(ns.TabKeys()) do
		shown = shown or k == "world"
	end
	check("world: it is in the tab list", shown, true)
	check("world: its text", d.label == "World Drops" and d.title ~= nil and d.col == "Level" and #d.colTip > 10, true)
	check("world: search hint and footer note", type(d.search) == "string" and type(d.note) == "string", true)
	local credits = table.concat(d.credits, " ")
	check("world: credits name classic-db and AllTheThings", credits:find("classic-db", 1, true) ~= nil
		and credits:find("AllTheThings", 1, true) ~= nil, true)
	check("world: no em dashes in the player-facing text", (d.note .. d.colTip .. credits):find("\226\128\148", 1, true), nil)

	local function Find(groupName, listName)
		for _, g in ipairs(d.groups) do
			if g.name == groupName then
				for _, l in ipairs(g.lists) do
					if l.name == listName then
						return l
					end
				end
			end
		end
	end
	local function Entry(list, id)
		for _, e in ipairs(ns.CatalogItems(list)) do
			if e.id == id then
				return e
			end
		end
	end

	-- Every group has lists, every list has items, every item has a name and a rare or epic quality (a recipe: uncommon
	-- or better, in the Recipes group or a "... Recipes" list: Added In Forever's, or a zone's under Added To Zones).
	local groups, lists, entries, bad, greenRecipes = 0, 0, 0, 0, 0
	for _, g in ipairs(d.groups) do
		if not g.head then
			groups = groups + 1
			local own = 0
			for _, l in ipairs(g.lists) do
				if not l.head then
					own = own + 1
					lists = lists + 1
					local items = ns.CatalogItems(l)
					if #items == 0 then
						bad = bad + 1
					end
					local recipeList = g.name == "Recipes" or l.name:find(" Recipes$") ~= nil
					for _, e in ipairs(items) do
						entries = entries + 1
						local name, quality = ns.Item(e.id)
						if name == "" or quality < (recipeList and 2 or 3) or #ns.CatalogTips("world", e.id) == 0 then
							bad = bad + 1
						end
						greenRecipes = greenRecipes + ((recipeList and quality == 2) and 1 or 0)
					end
				end
			end
			if own == 0 then
				bad = bad + 1
			end
		end
	end
	check("world: groups, lists and items are all there", groups >= 8 and lists >= 30 and entries >= 400, true)
	check("world: no empty group or list, nameless, uncommon (recipes excepted) or tip-less item", bad, 0)
	check("world: uncommon recipes are listed (ATT's list and classic-db's recipe pools)", greenRecipes > 150, true)
	-- A recipe from classic-db's recipe pools: their creature levels are rough ("~26"), and said so.
	local rough = table.concat(ns.CatalogTips("world", 3396), " ") -- Recipe: Elixir of Lesser Agility (a ~26 pool)
	check("world: a recipe pool's levels read 'about'", rough:find("Dropped by creatures of about level", 1, true) ~= nil, true)
	-- Not drops: junkbox contents (ATT's Lockpicking section) and an exchange (Reforged Blade of Heroes has a cost).
	check("world: no junkbox-only or exchange item", ns.CatalogTips("world", 4446)[1] == nil and ns.CatalogTips("world", 9718)[1] == nil, true)
	-- An item with no required level leaves the column empty (Broken Blade of Heroes: 35 is a creature level).
	local broken
	for _, g in ipairs(d.groups) do
		for _, l in ipairs(g.lists or {}) do
			if not l.head then
				for _, e in ipairs(ns.CatalogItems(l)) do
					if e.id == 9719 then
						broken = e
					end
				end
			end
		end
	end
	check("world: Broken Blade of Heroes shows no required level", broken and broken.col, "")
	check("world: Sealed Writs drop all over Azeroth (ATT)", table.concat(ns.CatalogTips("world", 262888), " "):find("all over Azeroth", 1, true) ~= nil, true)

	-- Destiny: an epic two-hander that needs level 52 and drops from creatures of levels 53 to 61 (classic-db's purple pools).
	local band = Find("Levels 50-59", "Two-Handed Weapons")
	check("world: Levels 50-59 has Two-Handed Weapons", type(band), "table")
	if band then
		local e = Entry(band, 647)
		check("world: Destiny needs level 52", e and e.col, "52")
		local name, quality = ns.Item(647)
		check("world: Destiny is an epic", name .. quality, "Destiny4")
		check("world: Destiny's creature levels", ns.CatalogTips("world", 647)[1], "Dropped by creatures of levels 53 to 61.")
		check("world: epics come before rares in a list", ns.CatalogItems(band)[1].id ~= nil and select(2, ns.Item(ns.CatalogItems(band)[1].id)), 4)
	end
	-- Armor by type: a plate item is in the plate list of its band only.
	check("world: Levels 40-49 has Plate", type(Find("Levels 40-49", "Plate")), "table")

	-- What Forever added: a recipe on ATT's list stamped as added in Forever, with its skill in the column.
	local forever = Find("Added In Forever", "Blacksmithing Recipes")
	check("world: Added In Forever has Blacksmithing Recipes", type(forever), "table")
	if forever then
		local e = Entry(forever, 251407)
		check("world: Plans: Justicar's Gloves needs skill 250", e and e.col, "Skill 250")
		check("world: it is marked Added in Forever", table.concat(ns.CatalogTips("world", 251407), " "):find("Added in Forever.", 1, true) ~= nil, true)
		check("world: it needs Blacksmithing 250", table.concat(ns.CatalogTips("world", 251407), " "):find("Needs Blacksmithing 250.", 1, true) ~= nil, true)
	end
	-- A classic world drop is not marked as added.
	check("world: Destiny is not marked Added in Forever", table.concat(ns.CatalogTips("world", 647), " "):find("Added in Forever", 1, true), nil)

	-- Forever items players saw in 3 or more dungeons that ATT puts on no boss: world drops (Data.lua flags them w).
	local wide = Find("Seen In Several Dungeons", "Tailoring Recipes")
	check("world: Seen In Several Dungeons has Tailoring Recipes", type(wide), "table")
	check("world: Pattern: Filigreed Flame Leggings is in it", wide and Entry(wide, 253942) ~= nil, true)
	check("world: its tip gives the dungeon count", table.concat(ns.CatalogTips("world", 253942), " "):find("Players saw it drop in %d+ dungeons%.") ~= nil, true)
	check("world: credits name ForeverDB and Drop Tables", credits:find("ForeverDB", 1, true) ~= nil and credits:find("Forever Drop Tables contributors", 1, true) ~= nil, true)

	-- What Forever added to the zones, from ATT's zone files (owner, 2026-12-20: "i dont see malignant root anywhere").
	local wet = Find("Added To Zones", "Wetlands")
	check("world: Added To Zones has Wetlands", type(wet), "table")
	check("world: Malignant Root is in it", wet and Entry(wet, 282283) ~= nil, true)
	local rootTip = table.concat(ns.CatalogTips("world", 282283), " ")
	check("world: its tip says how to get it, from ATT", rootTip:find("Rethiel the Greenwarden", 1, true) ~= nil and rootTip:find("56.4, 41.3", 1, true) ~= nil, true)
	check("world: a rare's new drop names the rare", table.concat(ns.CatalogTips("world", 284086), " "):find("Dropped by Scarlet Executioner, a rare.", 1, true) ~= nil, true)
	check("world: a quest reward names the quest", table.concat(ns.CatalogTips("world", 281319), " "):find('Reward from the quest "Gleaning Our Future"', 1, true) ~= nil, true)
	check("world: a vendor's item says sold, not dropped", table.concat(ns.CatalogTips("world", 273976), " "):find("Sold by Aisarra Nightmeadow.", 1, true) ~= nil, true)
	local hyjal = Find("Added To Zones", "Mount Hyjal Recipes")
	check("world: a zone's recipes have a list of their own", hyjal and Entry(hyjal, 273976) ~= nil and Entry(Find("Added To Zones", "Mount Hyjal") or {}, 273976) == nil, true)

	-- What Forever added to dungeons and elsewhere (0.61.0; owner, 2026-12-20: "Do it all").
	local bh = Find("Added To Dungeons", "Blackmaw Hold")
	check("world: Added To Dungeons has Blackmaw Hold's quest rings", bh ~= nil and Entry(bh, 260216) ~= nil, true)
	check("world: ...their tip names the quest and the dungeon", table.concat(ns.CatalogTips("world", 260216), " "):find('Reward from the quest "Blackmaw Reclamation" in Blackmaw Hold.', 1, true) ~= nil, true)
	check("world: a class quest's reward says whose", table.concat(ns.CatalogTips("world", 277236), " "):find("Paladin only.", 1, true) ~= nil, true)
	local ut = Find("Added Elsewhere", "Undermine Trader")
	check("world: Added Elsewhere has the Undermine Trader's relics", ut ~= nil and Entry(ut, 272432) ~= nil, true)
	check("world: ...sold by Pix Xizzix", table.concat(ns.CatalogTips("world", 272432), " "):find("Sold by Pix Xizzix.", 1, true) ~= nil, true)
	local books = Find("Added Elsewhere", "Library Books")
	check("world: ...and the library books' rewards", books ~= nil and Entry(books, 281637) ~= nil, true)
	check("world: a file's name reads as a title", Find("Added Elsewhere", "Feast of the Winter Veil Recipes") ~= nil, true)
	local t05 = false
	for _, g in ipairs(d.groups) do
		if g.name == "Added To Dungeons" or g.name == "Added Elsewhere" then
			for _, l in ipairs(g.lists) do
				t05 = t05 or Entry(l, 226976) ~= nil
			end
		end
	end
	check("world: Tier 0.5's spec pieces are left to the Sets tab", t05, false)

	-- Search finds an item by name.
	local _, items = ns.CatalogFind("world", { "destiny" }, 50)
	check("world: search finds Destiny", #items >= 1 and items[1].e.id == 647, true)
	_, items = ns.CatalogFind("world", { "malignant" }, 50)
	check("world: search finds Malignant Root", #items >= 1 and items[1].e.id == 282283, true)
end
