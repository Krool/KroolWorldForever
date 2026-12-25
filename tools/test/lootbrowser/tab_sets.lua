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
	check("sets: its text", d.label == "Sets" and d.title ~= nil and d.col == "Level" and #d.colTip > 10, true)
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
	local function Group(name)
		for _, g in ipairs(d.groups) do
			if g.name == name then
				return g
			end
		end
		return {}
	end
	local function Tip(id)
		return table.concat(ns.CatalogTips("sets", id), " ")
	end
	local function Entry(list, id)
		for _, e in ipairs(ns.CatalogItems(list)) do
			if e.id == id then
				return e
			end
		end
	end

	-- Every group has lists, every list has pieces, every piece has a name (Forever Tier excepted: the game names
	-- those) and a quality; the column is the level a piece needs, a number or blank. A group is closed only when
	-- each of its lists is, and a list only when each of its pieces is.
	local groups, lists, entries, bad, levels, closedBad = 0, 0, 0, 0, 0, 0
	local seen = {}
	local headOf = {}
	local head
	for _, g in ipairs(d.groups) do
		if g.head then
			head = g.head
		else
			headOf[g.name] = head
			local allClosed = true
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
					local listClosed = true
					for _, e in ipairs(items) do
						entries = entries + 1
						local name, quality = ns.Item(e.id)
						if (name == "" and g.name ~= "Forever Tier") or quality < 1 or not e.col:match("^%d*$") then
							bad = bad + 1
						end
						if e.col ~= "" then
							levels = levels + 1
						end
						listClosed = listClosed and e.closed == true
					end
					if (l.closed == true) ~= listClosed then
						closedBad = closedBad + 1
					end
					allClosed = allClosed and listClosed
					own = own + 1
				end
			end
			if own == 0 then
				bad = bad + 1
			end
			if (g.closed == true) ~= allClosed then
				closedBad = closedBad + 1
			end
		end
	end
	check("sets: groups, lists and pieces are all there", groups >= 12 and lists >= 200 and entries >= 1000, true)
	check("sets: no empty group, empty list, duplicate list name or unnamed piece", bad, 0)
	check("sets: most pieces show the level they need", levels > entries * 0.7, true)
	check("sets: a set or group is marked closed exactly when all of it is", closedBad, 0)
	check("sets: Forever Tier is not filed under Raids", headOf["Forever Tier"] ~= nil and headOf["Forever Tier"] ~= "Raids", true)
	check("sets: Tier 1 sits under Raids", headOf["Tier 1"], "Raids")

	-- Tier 1 Warrior: the Helm of Might, its slot, where it drops and the set's bonuses.
	local might = Find("Tier 1", "Battlegear of Might")
	check("sets: Battlegear of Might is in Tier 1", type(might), "table")
	if might then
		local helm = Entry(might, 16866)
		check("sets: Helm of Might needs level 60", helm and helm.col, "60")
		check("sets: Molten Core is closed, so the helm is marked", helm and helm.closed, true)
		check("...and so are the set and Tier 1", might.closed == true and Group("Tier 1").closed == true, true)
		check("sets: the set has eight pieces", #ns.CatalogItems(might), 8)
		check("sets: the list says Warrior", might.right, "Warrior")
		check("sets: its tip has the bonuses", might.tip:find("3 pieces: Increases the block value of your shield by 30.", 1, true) ~= nil, true)
		-- Forever's Dungeon Set 2: the client's own tables have the bonuses (0.70.1).
		local quest, bare = nil, 0
		for _, g in ipairs(ns.TabData.sets.groups) do
			for _, l in ipairs(g.name == "Forever's Dungeon Set 2" and g.lists or {}) do
				quest = l.name == "The Five Thunders" and l or quest
				bare = bare + (l.tip:find("\n6 pieces: ", 1, true) and 0 or 1)
			end
		end
		check("sets: The Five Thunders' quest pieces have their bonuses", quest and quest.tip:find("\n3 pieces: Restores 8 mana per 5 sec.", 1, true) ~= nil, true)
		check("sets: ...and so has every class's", bare, 0)
		check("sets: Helm of Might's tip says where it drops", (ns.CatalogTips("sets", 16866)[1] or ""):find("Molten Core", 1, true) ~= nil, true)
		check("sets: its name", ns.Item(16866), "Helm of Might")
	end

	-- A dungeon set piece and where it drops.
	local mage = Find("Dungeon Set 1", "Magister's Regalia")
	check("sets: Magister's Regalia is in Dungeon Set 1", type(mage), "table")
	if mage then
		local crown = Entry(mage, 16686)
		check("sets: Magister's Crown needs level 57", crown and crown.col, "57")
		check("sets: an open dungeon's piece is not marked closed", crown and crown.closed, nil)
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

	-- Forever's own tier: its pieces are encrypted in the client, so their names come from ForeverDB's list of
	-- new items (71427; before, none had a name). A piece no table names is listed without a made-up name, and
	-- the game names it.
	local mana = Find("Forever Tier", "Manaflare Regalia")
	check("sets: Manaflare Regalia is in Forever Tier", type(mana), "table")
	if mana then
		local e = ns.CatalogItems(mana)[1]
		check("sets: its first piece has ForeverDB's name", ns.Item(e.id), "Manaflare Crown")
	end
	local nameless = 999999 -- (no table names it)
	check("sets: a piece no table names has no made-up name", ns.Item(nameless), "")
	check("...and reads as the item until the game names it", ns.Colored(nameless):find("Item " .. nameless, 1, true) ~= nil, true)
	local realName = C_Item.GetItemNameByID
	C_Item.GetItemNameByID = function(id)
		return id == nameless and "Manaflare Cowl" or nil
	end
	check("...then the game's name", ns.Item(nameless), "Manaflare Cowl")
	C_Item.GetItemNameByID = realName

	-- Tier 2 is open: Onyxia's helms are. The rest of a set (Blackwing Lair, Ragnaros) is marked piece by piece.
	local wrath = Find("Tier 2", "Battlegear of Wrath")
	check("sets: Battlegear of Wrath is in Tier 2", type(wrath), "table")
	if wrath then
		check("sets: Tier 2 and the set are not closed", Group("Tier 2").closed == nil and wrath.closed == nil, true)
		check("sets: Onyxia's helm is open", (Entry(wrath, 16963) or {}).closed, nil)
		check("sets: a Blackwing Lair piece is closed", (Entry(wrath, 16961) or {}).closed, true)
	end

	-- A set with one open piece and three closed ones (Molten Core, Azuregos, Lord Kazzak).
	local esk = Find("Other Sets", "Spirit of Eskhandar")
	check("sets: Spirit of Eskhandar is in Other Sets", type(esk), "table")
	if esk then
		check("sets: it is not closed: the collar drops from Onyxia", esk.closed == nil and (Entry(esk, 18205) or {}).closed == nil, true)
		check("sets: the left claw is closed and says Azuregos", (Entry(esk, 18202) or {}).closed == true and Tip(18202):find("Azuregos", 1, true) ~= nil, true)
	end

	-- The Scourge Invasion's sets are closed.
	local slaying = Find("Other Sets", "Battlegear of Undead Slaying")
	check("sets: Battlegear of Undead Slaying is closed", slaying and slaying.closed, true)

	-- Arathi Basin's sets take their side from the PvP tab.
	local highlander = Find("Arathi Basin", "The Highlander's Resolution")
	check("sets: The Highlander's Resolution is in Arathi Basin", type(highlander), "table")
	if highlander then
		check("sets: its pieces are Alliance only", (Entry(highlander, 20057) or {}).faction, "Alliance")
		check("sets: the list says Alliance", highlander.right:find("Alliance", 1, true) ~= nil, true)
		check("sets: its piece says who sells it", Tip(20057):find("Samuel Hawke", 1, true) ~= nil, true)
	end

	-- A crafted piece the client's ItemSet puts in a set ForeverDB lists without it.
	local storm = Find("Forever Tier", "The Spiritcaller's Storm")
	check("sets: The Spiritcaller's Storm lists the crafted Spiritcaller Kilt", storm and Entry(storm, 276538) ~= nil, true)
	check("sets: the kilt is made with Leatherworking", Tip(276538):find("Made with Leatherworking", 1, true) ~= nil, true)

	-- Left out: a Season of Discovery set, and classic rank pieces no quartermaster sells (their Premier versions are
	-- listed instead).
	local gone = { [246055] = true, [16485] = true, [16489] = true, [17610] = true, [16498] = true }
	local found = 0
	for _, g in ipairs(d.groups) do
		for _, l in ipairs(g.lists or {}) do
			for _, e in ipairs(ns.CatalogItems(l)) do
				if gone[e.id] then
					found = found + 1
				end
			end
		end
	end
	check("sets: Inquisition Shockplate and the unsold classic rank sets are left out", found, 0)

	-- A piece no source places says so; one other tabs place says what they say.
	check("sets: Thero-shan's armor has no source known", Tip(7950):find("not known yet", 1, true) ~= nil, true)
	check("sets: Defender of the Barkskin is sold for Barkskin Burrow beads", Tip(268873):find("Dala Fairmaw", 1, true) ~= nil, true)
	check("sets: a Premier piece names its PvP tab seller", Tip(272786):find("Sold by Captain Dirgehammer", 1, true) ~= nil, true)

	-- The text: no set bonus left with the client's "?" for a number, and "1 of 2 pieces has".
	local odd = 0
	for _, g in ipairs(d.groups) do
		for _, l in ipairs(g.lists or {}) do
			local t = l.tip or ""
			if t:find("?", 1, true) or t:find("\n1 of %d+ pieces have") or t:find("\226\128\148", 1, true) then
				odd = odd + 1
			end
		end
	end
	check("sets: no list tip with a '?', a '1 of N pieces have' or an em dash", odd, 0)

	-- Forever's Tier 0.5 (0.61.0): the spec pieces Forever's quests give; classic's Dungeon Set 2 has no Forever source.
	local sf = Find("Forever's Dungeon Set 2", "Soulforge Armor")
	check("sets: Forever's Dungeon Set 2 has the paladin's spec pieces", sf ~= nil and Entry(sf, 226976) ~= nil and Entry(sf, 226989) ~= nil, true)
	check("sets: ...a piece names its quest and choice", Tip(226976):find("Saving the Best for Last (in the Radiant Helm and Chestpiece choice)", 1, true) ~= nil, true)
	check("sets: ...same-slot picks say one of several", Tip(226985):find("one of 3 to choose", 1, true) ~= nil, true)
	check("sets: ...pieces a quest gives together say no choice", Tip(226929):find("choose", 1, true), nil)
	check("sets: ...all nine classes", #Group("Forever's Dungeon Set 2").lists, 9)
	check("sets: classic's Dungeon Set 2 is marked closed, and says why", Group("Dungeon Set 2").closed == true and Tip(22091):find("Forever's Dungeon Set 2", 1, true) ~= nil, true)

	-- Search finds a set and a piece.
	local found, items = ns.CatalogFind("sets", { "might" }, 50)
	check("sets: search finds the set and its piece", #found >= 1 and #items >= 1, true)
end
