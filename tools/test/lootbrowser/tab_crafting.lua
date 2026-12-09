-- Loot Browser's crafting tab: its checks (test.lua includes this file; LB carries check, ns, root, plain, capture).
-- The data is generated (tools/lootbrowser-data/gen-crafting.js); these check its contract and the sentinels
-- verified in Forever's tables when it was written.
do
	local check, ns = LB.check, LB.ns
	local d = ns.TabData.crafting

	check("crafting: the data file loaded", type(d), "table")
	if type(d) ~= "table" then
		return
	end
	check("crafting: the tab is available", ns.TabAvailable("crafting"), true)
	local shown = false
	for _, k in ipairs(ns.TabKeys()) do
		shown = shown or k == "crafting"
	end
	check("crafting: it is in the tab list", shown, true)
	check("crafting: its text", d.label == "Crafting" and d.title ~= nil and d.col == "Skill" and #d.colTip > 10, true)
	check("crafting: search hint and footer note", type(d.search) == "string" and type(d.note) == "string", true)
	check("crafting: credits name ForeverDB, AllTheThings and classic-db", #d.credits >= 3
		and table.concat(d.credits, " "):find("ForeverDB.net", 1, true) ~= nil
		and table.concat(d.credits, " "):find("AllTheThings", 1, true) ~= nil
		and table.concat(d.credits, " "):find("classic-db", 1, true) ~= nil, true)
	check("crafting: no em dashes in the player-facing text", (d.note .. d.colTip .. table.concat(d.credits)):find("\226\128\148", 1, true), nil)

	-- Walk it: every group has lists, every list has items, every item has a name and a skill.
	local groups, lists, entries, bad = 0, 0, 0, 0
	local profs = {}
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
	for _, g in ipairs(d.groups) do
		if not g.head then
			groups = groups + 1
			profs[g.name] = true
			local own = 0
			for _, l in ipairs(g.lists) do
				if not l.head then
					lists = lists + 1
					local items = ns.CatalogItems(l)
					if #items == 0 then
						bad = bad + 1
					end
					local last = 0
					for _, e in ipairs(items) do
						entries = entries + 1
						own = own + 1
						if type(d.items[e.id]) ~= "string" or #d.items[e.id] < 2 or not d.items[e.id]:match("^%d") then
							bad = bad + 1
						end
						if type(d.tips[e.id]) ~= "string" or d.tips[e.id] == "" then
							bad = bad + 1
						end
						-- sorted by the skill (the ? ones sort by the recipe's yellow, so they are not held to it)
						local skill = tonumber((e.col:gsub("%*", "")))
						if skill then
							if skill < last and not Entry(l, e.id).col:find("?", 1, true) then
								bad = bad + 1
							end
							last = skill
						end
					end
				end
			end
			if own == 0 or #g.lists == 0 then
				bad = bad + 1
			end
		end
	end
	check("crafting: professions", groups, 10)
	check("crafting: lists are many and none is empty, every item named and tipped", lists > 80 and bad == 0 and entries > 1500, true)
	for _, name in ipairs({ "Alchemy", "Blacksmithing", "Engineering", "Leatherworking", "Tailoring", "Enchanting", "Cooking", "First Aid" }) do
		check("crafting: has " .. name, profs[name], true)
	end

	-- Arcanite Reaper: Blacksmithing axes, learned at 300, and a Master Axesmith recipe (its Plans ask for it).
	local reaper = Find("Blacksmithing", "Axes")
	check("crafting: Arcanite Reaper is in Blacksmithing axes at 300, marked as a specialization", reaper and Entry(reaper, 12784) and Entry(reaper, 12784).col, "300*")
	check("crafting: and named", d.items[12784], "3Arcanite Reaper")
	check("crafting: and in the Master Axesmith list", Entry(Find("Blacksmithing", "Master Axesmith"), 12784) ~= nil, true)
	local tip = table.concat(ns.CatalogTips("crafting", 12784), "\n")
	check("crafting: its tip names the specialization and the reagents", tip:find("Master Axesmith", 1, true) ~= nil and tip:find("20 Arcanite Bar", 1, true) ~= nil, true)
	check("crafting: its tip says how the Plans are learned", tip:find("Plans", 1, true) ~= nil, true)

	-- Runecloth Bag: Tailoring bags.
	local bags = Find("Tailoring", "Bags And Pouches")
	check("crafting: Runecloth Bag is in Tailoring bags", bags and Entry(bags, 14046) ~= nil, true)
	check("crafting: Runecloth Bag's tip lists its reagents", table.concat(ns.CatalogTips("crafting", 14046), "\n"):find("Bolt of Runecloth", 1, true) ~= nil, true)

	-- Armor by type and slot, and the armorsmith's own.
	local gaunt = Find("Blacksmithing", "Plate Hands")
	check("crafting: Truesilver Gauntlets are plate hands, Armorsmith only", gaunt and Entry(gaunt, 7938) and Entry(gaunt, 7938).col, "200*")
	check("crafting: and in the Armorsmith list", Entry(Find("Blacksmithing", "Armorsmith"), 7938) ~= nil, true)
	check("crafting: Gnomish Death Ray needs the Gnomish Engineer", Entry(Find("Engineering", "Gnomish Engineer"), 10645) ~= nil, true)
	check("crafting: Dragonscale, Elemental and Tribal lists exist",
		Find("Leatherworking", "Dragonscale Leatherworking") ~= nil and Find("Leatherworking", "Elemental Leatherworking") ~= nil
		and Find("Leatherworking", "Tribal Leatherworking") ~= nil, true)

	-- A trainer recipe, a vendor-and-drop recipe, and one Forever added.
	check("crafting: Thorium Bar is smelted at 250 (Mining)", Entry(Find("Mining", "Bars And Stones"), 12359) and Entry(Find("Mining", "Bars And Stones"), 12359).col, "250")
	check("crafting: its tip says trainers teach it", table.concat(ns.CatalogTips("crafting", 12359), "\n"):find("Taught by trainers", 1, true) ~= nil, true)
	local mong = Find("Alchemy", "Elixirs And Flasks")
	check("crafting: Elixir of the Mongoose is an elixir at 280", mong and Entry(mong, 13452) and Entry(mong, 13452).col, "280")
	check("crafting: its tip says where the recipe drops", table.concat(ns.CatalogTips("crafting", 13452), "\n"):find("Drops from", 1, true) ~= nil, true)
	local smog = Find("Alchemy", "Potions")
	check("crafting: Caustic Smog Potion (added in Forever) is an Alchemy potion", smog and Entry(smog, 250951) ~= nil, true)
	check("crafting: its tip says Forever added it", table.concat(ns.CatalogTips("crafting", 250951), "\n"):find("Added in Forever.", 1, true) ~= nil, true)
	check("crafting: Lesser Magic Wand is an Enchanting wand", Entry(Find("Enchanting", "Wands"), 11287) ~= nil, true)

	-- Search finds a crafted item and a category.
	local lists_, items_ = ns.CatalogFind("crafting", { "arcanite", "reaper" }, 10)
	check("crafting: search finds Arcanite Reaper once", #items_ == 1 and items_[1].e.id == 12784, true)
	local l2 = ns.CatalogFind("crafting", { "plate", "hands" }, 10)
	check("crafting: search finds the Plate Hands list", #l2 >= 1, true)

	-- Off: the feature's own switch silences the window (the suite's other checks cover it); the data stays read only.
	check("crafting: the tab keeps no saved data of its own", ns.db and ns.db.crafting, nil)
end
