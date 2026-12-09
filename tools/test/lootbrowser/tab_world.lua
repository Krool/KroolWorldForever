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

	-- Every group has lists, every list has items, every item has a name and a rare or epic quality.
	local groups, lists, entries, bad = 0, 0, 0, 0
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
					for _, e in ipairs(items) do
						entries = entries + 1
						local name, quality = ns.Item(e.id)
						if name == "" or quality < 3 or #ns.CatalogTips("world", e.id) == 0 then
							bad = bad + 1
						end
					end
				end
			end
			if own == 0 then
				bad = bad + 1
			end
		end
	end
	check("world: groups, lists and items are all there", groups >= 8 and lists >= 30 and entries >= 400, true)
	check("world: no empty group or list, nameless, uncommon or tip-less item", bad, 0)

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

	-- Search finds an item by name.
	local _, items = ns.CatalogFind("world", { "destiny" }, 50)
	check("world: search finds Destiny", #items >= 1 and items[1].e.id == 647, true)
end
