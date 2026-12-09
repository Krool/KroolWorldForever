-- Loot Browser's sets tab: its checks (test.lua includes this file; LB carries check, ns, root, plain, capture).
-- The data is generated (tools/lootbrowser-data/gen-sets.js); these check its contract and the sentinels
-- verified in ForeverDB's and Forever's tables when it was written.
do
	local check, ns = LB.check, LB.ns
	local d = ns.TabData.sets

	check("sets: the data file loaded", type(d), "table")
	if type(d) ~= "table" then
		return
	end
	check("sets: the tab is available", ns.TabAvailable("sets"), true)
	local shown = false
	for _, k in ipairs(ns.TabKeys()) do
		shown = shown or k == "sets"
	end
	check("sets: it is in the tab list", shown, true)
	check("sets: its text", d.label == "Sets" and d.title ~= nil and d.col == "Slot" and #d.colTip > 10, true)
	check("sets: search hint and footer note", type(d.search) == "string" and type(d.note) == "string", true)
	local credits = table.concat(d.credits, " ")
	check("sets: credits name ForeverDB", credits:find("ForeverDB.net", 1, true) ~= nil, true)
	check("sets: no em dashes in the player-facing text", (d.note .. d.colTip .. credits):find("\226\128\148", 1, true), nil)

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

	-- Every group has lists, every list has pieces, every piece has a name (Forever Tier excepted: the game names
	-- those), a slot and a quality.
	local groups, lists, entries, bad = 0, 0, 0, 0
	local seen = {}
	for _, g in ipairs(d.groups) do
		if not g.head then
			groups = groups + 1
			local own = 0
			for _, l in ipairs(g.lists) do
				if not l.head then
					lists = lists + 1
					local key = g.name .. "/" .. l.name
					if seen[key] then
						bad = bad + 1
					end
					seen[key] = true
					local items = ns.CatalogItems(l)
					if #items == 0 then
						bad = bad + 1
					end
					for _, e in ipairs(items) do
						entries = entries + 1
						local name, quality = ns.Item(e.id)
						if (name == "" and g.name ~= "Forever Tier") or quality < 1 or e.col == "" then
							bad = bad + 1
						end
					end
					own = own + 1
				end
			end
			if own == 0 then
				bad = bad + 1
			end
		end
	end
	check("sets: groups, lists and pieces are all there", groups >= 12 and lists >= 200 and entries >= 1000, true)
	check("sets: no empty group, empty list, duplicate list name or unnamed piece", bad, 0)

	-- Tier 1 Warrior: the Helm of Might, its slot, where it drops and the set's bonuses.
	local might = Find("Tier 1", "Battlegear of Might")
	check("sets: Battlegear of Might is in Tier 1", type(might), "table")
	if might then
		local helm = Entry(might, 16866)
		check("sets: Helm of Might is a head piece", helm and helm.col, "Head")
		check("sets: the set has eight pieces", #ns.CatalogItems(might), 8)
		check("sets: the list says Warrior", might.right, "Warrior")
		check("sets: its tip has the bonuses", might.tip:find("3 pieces: Increases the block value of your shield by 30.", 1, true) ~= nil, true)
		check("sets: Helm of Might's tip says where it drops", (ns.CatalogTips("sets", 16866)[1] or ""):find("Molten Core", 1, true) ~= nil, true)
		check("sets: its name", ns.Item(16866), "Helm of Might")
	end

	-- A dungeon set piece and where it drops.
	local mage = Find("Dungeon Set 1", "Magister's Regalia")
	check("sets: Magister's Regalia is in Dungeon Set 1", type(mage), "table")
	if mage then
		local crown = Entry(mage, 16686)
		check("sets: Magister's Crown is a head piece", crown and crown.col, "Head")
		check("sets: the set is for a Mage", mage.right, "Mage")
		local tip = table.concat(ns.CatalogTips("sets", 16686), " ")
		check("sets: the crown drops from Darkmaster Gandling in Scholomance", tip:find("Darkmaster Gandling in Scholomance", 1, true) ~= nil, true)
	end

	-- A crafted set says what makes it.
	local plate = Find("Crafted Sets", "Imperial Plate")
	check("sets: Imperial Plate is crafted", type(plate), "table")
	if plate then
		check("sets: Imperial Plate Helm's tip", table.concat(ns.CatalogTips("sets", 12427), " "):find("Made with Blacksmithing", 1, true) ~= nil, true)
	end

	-- Faction sets carry the faction flag on their pieces.
	local champion = Find("Lieutenant Commander and Champion", "Champion's Battlegear")
	local lieutenant = Find("Lieutenant Commander and Champion", "Lieutenant Commander's Battlegear")
	check("sets: both PvP warrior sets are there", type(champion) == "table" and type(lieutenant) == "table", true)
	if champion and lieutenant then
		check("sets: Champion's pieces are Horde only", ns.CatalogItems(champion)[1].faction, "Horde")
		check("sets: Lieutenant Commander's pieces are Alliance only", ns.CatalogItems(lieutenant)[1].faction, "Alliance")
		check("sets: the list says the side", champion.right, "Warrior, Horde")
	end

	-- Forever's own tier: pieces no table names are listed without a made-up name; the game names them.
	local mana = Find("Forever Tier", "Manaflare Regalia")
	check("sets: Manaflare Regalia is in Forever Tier", type(mana), "table")
	if mana then
		local e = ns.CatalogItems(mana)[1]
		check("sets: its first piece has no made-up name", ns.Item(e.id), "")
		check("...and reads as the item until the game names it", ns.Colored(e.id):find("Item " .. e.id, 1, true) ~= nil, true)
		local realName = C_Item.GetItemNameByID
		C_Item.GetItemNameByID = function(id)
			return id == e.id and "Manaflare Cowl" or nil
		end
		check("...then the game's name", ns.Item(e.id), "Manaflare Cowl")
		C_Item.GetItemNameByID = realName
	end

	-- Search finds a set and a piece.
	local found, items = ns.CatalogFind("sets", { "might" }, 50)
	check("sets: search finds the set and its piece", #found >= 1 and #items >= 1, true)
end
