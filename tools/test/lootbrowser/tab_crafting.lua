-- Loot Browser's crafting tab: its checks (test.lua includes this file; LB carries check, ns, root, plain, capture).
-- The data is generated (tools/lootbrowser-data/gen-crafting.js); these check its contract and the sentinels
-- verified in Forever's tables when it was written.
do
	local check, ns, root, plain = LB.check, LB.ns, LB.root, LB.plain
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
						if type(d.items[e.key]) ~= "string" or #d.items[e.key] < 2 or not d.items[e.key]:match("^%d") then
							bad = bad + 1
						end
						if type(d.tips[e.key]) ~= "string" or d.tips[e.key] == "" then
							bad = bad + 1
						end
						-- sorted by the skill (the ? ones sort by the recipe's yellow, so they are not held to it; ~ marks an estimate)
						local skill = tonumber((e.col:gsub("[%*~]", "")))
						if skill then
							if skill < last and not e.col:find("?", 1, true) then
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
	check("crafting: professions", groups, 13)
	check("crafting: lists are many and none is empty, every item named and tipped", lists > 80 and bad == 0 and entries > 1500, true)
	for _, name in ipairs({ "Alchemy", "Blacksmithing", "Engineering", "Leatherworking", "Tailoring", "Enchanting", "Cooking", "First Aid", "Mining", "Herbalism", "Skinning", "Fishing" }) do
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
	check("crafting: Truesilver Gauntlets are plate hands, Armorsmith only, at an estimated 200", gaunt and Entry(gaunt, 7938) and Entry(gaunt, 7938).col, "~200*")
	check("crafting: its tip says the skill is an estimate", table.concat(ns.CatalogTips("crafting", 7938), "\n"):find("estimate", 1, true) ~= nil, true)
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

	-- Fixes from the 2026-12-09 review: each a sentinel checked in Forever's tables when it was written.
	local function Tip(id)
		return table.concat(ns.CatalogTips("crafting", id), "\n")
	end
	-- Guardian Cloak's pattern needs 160 (ItemSparse); the retired "OLD" copy (125) is not used.
	check("crafting: Guardian Cloak is learned at 160", Entry(Find("Leatherworking", "Cloaks"), 5965) and Entry(Find("Leatherworking", "Cloaks"), 5965).col, "160")
	check("crafting: and its tip names no retired item", Tip(5965):find("OLD", 1, true), nil)
	local retired = 0
	for _, n in pairs(d.items) do
		if n:find("NYI", 1, true) or n:find(" OLD", 1, true) or n:find("Deprecated", 1, true) then
			retired = retired + 1
		end
	end
	check("crafting: no NYI, OLD or Deprecated item is listed", retired, 0)
	-- Merchant's Favor, the yield, a station, trainers Forever has.
	check("crafting: Idol of the Dream costs Merchant's Favor", Tip(220606):find("240 Merchant's Favor", 1, true) ~= nil, true)
	check("crafting: and needs an Arcane Forge", Tip(220606):find("Station: Arcane Forge", 1, true) ~= nil, true)
	check("crafting: Crafted Light Shot makes 200", Tip(8067):find("Makes 200.", 1, true) ~= nil, true)
	check("crafting: Mana Well is taught by trainers", Tip(279956):find("Taught by trainers", 1, true) ~= nil, true)
	check("crafting: Minor Healing Potion moved from Alchemy to First Aid", Tip(118):find("Moved from Alchemy in Forever.", 1, true) ~= nil and Tip(118):find("Added in Forever", 1, true) == nil, true)
	-- Reputation from Forever's ItemSparse, with names Forever added.
	local nightclaw = 0
	for _, t in pairs(d.tips) do
		if t:find("with Nightclaw Druids", 1, true) then
			nightclaw = nightclaw + 1
		end
	end
	check("crafting: Nightclaw Druids recipes say so", nightclaw > 20, true)
	-- Goblin Mortar: only Goblin Engineer trainers teach it.
	check("crafting: Goblin Mortar needs the Goblin Engineer", Entry(Find("Engineering", "Trinkets"), 10577) and Entry(Find("Engineering", "Trinkets"), 10577).col, "205*")
	-- Goblin Rocket Boots: its Schematic (7192) asks for no specialization, so anyone can learn it.
	local boots = Entry(Find("Engineering", "Cloth Feet"), 7189)
	check("crafting: Goblin Rocket Boots need no specialization", boots and boots.col, "130")
	check("crafting: and Goblin Engineer trainers teach it too", Tip(7189):find("Goblin Engineer trainers teach it too", 1, true) ~= nil and Tip(7189):find("Needs the", 1, true) == nil, true)
	check("crafting: and it is not in the Goblin Engineer list", Entry(Find("Engineering", "Goblin Engineer"), 7189), nil)
	-- The camp items of the gathering professions.
	local camp = Entry(Find("Herbalism", "Other Consumables"), 279964)
	check("crafting: Herbalism makes the Greenhouse, learned at 140", camp and camp.col, "140")
	-- One side only: the Faction Banners (SkillLineAbility race masks), Kendor Kabonka's recipes (Stormwind).
	local banners = Find("Tailoring", "Other Consumables")
	check("crafting: the Horde's Faction Banner is marked Horde", banners and Entry(banners, 279972) and Entry(banners, 279972).faction, "Horde")
	check("crafting: the Alliance's Faction Banner is marked Alliance", banners and Entry(banners, 279973) and Entry(banners, 279973).faction, "Alliance")
	check("crafting: Seasoned Wolf Kabob is Alliance only", Entry(Find("Cooking", "Food And Drink"), 1017) and Entry(Find("Cooking", "Food And Drink"), 1017).faction, "Alliance")
	check("crafting: Elixir of the Mongoose is for both sides", (Entry(mong, 13452) or {}).faction, nil)
	-- Closed: Molten Core drops, Zandalar Tribe reputation, a recipe item not in the client.
	check("crafting: Force Reactive Disk (Molten Core) is closed", Entry(Find("Engineering", "Shields"), 18168) and Entry(Find("Engineering", "Shields"), 18168).closed, true)
	check("crafting: and its list is closed", (Find("Engineering", "Shields") or {}).closed, true)
	check("crafting: Bloodvine Vest (Zandalar Tribe) is closed", Entry(Find("Tailoring", "Cloth Chest"), 19682) and Entry(Find("Tailoring", "Cloth Chest"), 19682).closed, true)
	check("crafting: SAF-T Teleport's schematic is not in the client", Tip(260830):find("not in Forever's client yet", 1, true) ~= nil, true)
	check("crafting: Elixir of the Mongoose is open", (Entry(mong, 13452) or { closed = 1 }).closed, nil)

	-- Enchants make no item: each is listed as its recipe, "s<spell>", under the slot it enchants (owner,
	-- 2026-12-12: "the enchanting part of the loot browser needs the actual enchants listed too").
	local function EntryKey(list, k)
		for _, e in ipairs(list and ns.CatalogItems(list) or {}) do
			if e.key == k then
				return e
			end
		end
	end
	local blast = EntryKey(Find("Enchanting", "Two-Hand Weapon Enchants"), "s1219580")
	check("crafting: Spellblasting is a two-hand weapon enchant learned at 300", blast and blast.col, "300")
	check("crafting: ...a spell entry, keyed apart from items", blast and blast.spell == true and blast.id == 1219580 and blast.key, "s1219580")
	check("crafting: ...named from the data while the client has no name", ns.EntryName(blast or {}), "Enchant 2H Weapon - Spellblasting")
	check("crafting: ...it adds 65 Spell Power (the spell's own number)", ns.CatalogSub("crafting", "s1219580"), "Add 65 Spell Power")
	local blastTip = table.concat(ns.CatalogTips("crafting", "s1219580"), "\n")
	check("crafting: ...its tip: its Formula, for Merchant's Favor, and the reagents", blastTip:find("Learned from its Formula", 1, true) ~= nil
		and blastTip:find("240 Merchant's Favor", 1, true) ~= nil and blastTip:find("6 Purple Lotus", 1, true) ~= nil, true)
	check("crafting: Fiery Weapon's number comes from the spell its text names", ns.CatalogSub("crafting", "s13898"), "Often strike for 40 additional fire damage")
	local enchants, ench = 0, nil
	for _, g in ipairs(d.groups) do
		if g.name == "Enchanting" then
			ench = g
			for _, l in ipairs(g.lists) do
				for _, e in ipairs(l.head and {} or ns.CatalogItems(l)) do
					enchants = enchants + (e.spell and 1 or 0)
				end
			end
		end
	end
	check("crafting: Enchanting lists its enchants", enchants >= 150, true)
	check("crafting: ...its tip counts them and no longer says they are left out", ench and ench.tip:find(" enchants.", 1, true) ~= nil and ench.tip:find("not listed", 1, true) == nil, true)
	check("crafting: only Enchanting lists spells", (function()
		for _, g in ipairs(d.groups) do
			for _, l in ipairs(g.lists or {}) do
				for _, e in ipairs(l.head and {} or ns.CatalogItems(l)) do
					if e.spell and g.name ~= "Enchanting" then
						return g.name
					end
				end
			end
		end
	end)(), nil)
	-- Forever's class sets: Forever's ItemSparse lacks the item (the server sends it), but the recipe makes it.
	check("crafting: Justice Leggings (Forever's paladin set) are plate legs", Entry(Find("Blacksmithing", "Plate Legs"), 273908) ~= nil, true)
	check("crafting: ...named and epic", d.items[273908], "4Justice Leggings")
	check("crafting: Grovekeeper Trousers are leather legs", Entry(Find("Leatherworking", "Leather Legs"), 273884) ~= nil, true)
	check("crafting: Manaflare Pants are cloth legs", Entry(Find("Tailoring", "Cloth Legs"), 273904) ~= nil, true)

	-- Search finds a crafted item and a category.
	local lists_, items_ = ns.CatalogFind("crafting", { "arcanite", "reaper" }, 10)
	check("crafting: search finds Arcanite Reaper once", #items_ == 1 and items_[1].e.id == 12784, true)
	local _, spells_ = ns.CatalogFind("crafting", { "enchant", "spellblasting" }, 10)
	check("crafting: search finds an enchant by name", #spells_ == 1 and spells_[1].e.key, "s1219580")
	local _, both_ = ns.CatalogFind("crafting", { "spellblasting" }, 20)
	local potions = 0
	for _, m in ipairs(both_) do
		potions = potions + (m.e.spell and 0 or 1)
	end
	check("crafting: ...and the potions of the same name beside it", #both_ == potions + 1 and potions >= 6, true)
	local l2 = ns.CatalogFind("crafting", { "plate", "hands" }, 10)
	check("crafting: search finds the Plate Hands list", #l2 >= 1, true)

	-- What a craft uses and costs (owner, 2026-12-26: "i wish i could see mat cost when hovering enchant in loot browser").
	do
		local unnamed, crafts, sold = 0, 0, 0
		for _, tip in pairs(d.tips) do
			for spec in tip:gmatch("@([%d:,]+)") do
				crafts = crafts + 1
				for id in spec:gmatch("(%d+):%d+") do
					if not (d.mats[tonumber(id)] or ""):match("^[^;]+") then
						unnamed = unnamed + 1
					end
				end
			end
		end
		for _, m in pairs(d.mats) do
			sold = sold + (m:match(";[%d%.]+$") and 1 or 0)
		end
		check("crafting: every craft names its materials", crafts > 2000 and unnamed, 0)
		check("crafting: a vendor's price only for some materials", sold > 40 and sold < 100, true)
		check("crafting: ...for one, where vendors sell five at a time", d.mats[3371], "Empty Vial;4")
		check("crafting: ...from the vendors Forever added too", d.mats[247786], "Mote of Magic;10")
		check("crafting: ...not for a limited supply", d.mats[10940], "Strange Dust")
		check("crafting: ...nor one vendor's 50 gold a Black Lotus", d.mats[13468], "Black Lotus")

		local oldAuctionator, oldLocale, oldName = Auctionator, GetLocale, C_Item.GetItemNameByID
		local prices, ages = {}, {}
		local function auctions(on)
			Auctionator = on and { API = { v1 = {
				GetAuctionPriceByItemID = function(_, id)
					return prices[id]
				end,
				GetAuctionAgeByItemID = function(_, id)
					return ages[id]
				end,
			} } } or nil
			ns.ForgetPrices()
		end
		-- The lines from "Uses" on, plain.
		local function Cost(id)
			local out, on = {}, false
			for _, l in ipairs(ns.CatalogTips("crafting", id)) do
				on = on or l:find("^Uses ") ~= nil
				if on then
					out[#out + 1] = plain(l)
				end
			end
			return table.concat(out, " / ")
		end
		auctions(false)
		check("cost: without Auctionator, only what it uses", Cost("s13380"), "Uses 3 Strange Dust, 1 Lesser Astral Essence")
		check("cost: ...a craft vendors sell everything for still has one", Cost("s7418"), "Uses 1 Mote of Magic (10c, vendor) / Materials cost 10c")
		check("cost: ...a thread's price alone is not the craft's", Cost(2300), "Uses 8 Light Leather, 4 Coarse Thread")
		auctions(true)
		check("cost: no price for any of them says so", Cost("s13380"), "Uses 3 Strange Dust, 1 Lesser Astral Essence / No auction price for its materials yet.")
		prices[10940], ages[10940] = 800, 0
		auctions(true)
		check("cost: a material without a price is marked, the total a floor", Cost("s13380"),
			"Uses 3 Strange Dust (24s 0c), 1 Lesser Astral Essence (no price) / Materials cost at least 24s 0c")
		prices[10998], ages[10998] = 850, 5
		auctions(true)
		check("cost: every material and the total, with the oldest price's age", Cost("s13380"),
			"Uses 3 Strange Dust (24s 0c), 1 Lesser Astral Essence (8s 50c) / Materials cost 32s 50c (oldest price seen 5 days ago)")
		ages[10998] = 3
		auctions(true)
		check("cost: ...said only once it is old", Cost("s13380"):match("Materials.*"), "Materials cost 32s 50c")
		prices[2318], prices[2320] = 100, 500
		auctions(true)
		check("cost: a vendor's price where the auction house asks more, for one craft", Cost(2300),
			"Uses 8 Light Leather (8s 0c), 4 Coarse Thread (40c, vendor) / Materials cost 8s 40c a craft")
		prices[2320], ages[2320] = 5, 0
		auctions(true)
		check("cost: ...the auction house's where it asks less", Cost(2300),
			"Uses 8 Light Leather (8s 0c), 4 Coarse Thread (20c) / Materials cost 8s 20c a craft")
		ages[2320] = 30
		auctions(true)
		check("cost: ...but not an old one", Cost(2300), "Uses 8 Light Leather (8s 0c), 4 Coarse Thread (40c, vendor) / Materials cost 8s 40c a craft")
		C_Item.GetItemNameByID = function(id)
			return id == 10940 and "Seltsamer Staub" or nil
		end
		check("cost: an English client's names come from the data, without asking the game", Cost("s13380"):match("^Uses 3 ([%a ]+)"), "Strange Dust ")
		function GetLocale()
			return "deDE"
		end
		check("cost: another language gets the game's names, the data's until they come", Cost("s13380"):match("^[^/]*"),
			"Uses 3 Seltsamer Staub (24s 0c), 1 Lesser Astral Essence (8s 50c) ")
		GetLocale, C_Item.GetItemNameByID, Auctionator = oldLocale, oldName, oldAuctionator
		ns.ForgetPrices()
	end

	-- Off: the feature's own switch silences the window (the suite's other checks cover it); the data stays read only.
	check("crafting: the tab keeps no saved data of its own", ns.db and ns.db.crafting, nil)
end
