-- Loot Browser's factions tab: its checks (test.lua includes this file; LB carries check, ns, root, plain, capture).
-- The data is generated (tools/lootbrowser-data/gen-factions.js); these check its contract and sentinels
-- verified in Forever's tables, classic-db, ATT and ForeverDB when it was written.
do
	local check, ns = LB.check, LB.ns
	local d = ns.TabData.factions

	check("factions: the data file loaded", type(d), "table")
	if type(d) ~= "table" then
		return
	end
	check("factions: the tab is available", ns.TabAvailable("factions"), true)
	local shown = false
	for _, k in ipairs(ns.TabKeys()) do
		shown = shown or k == "factions"
	end
	check("factions: it is in the tab list", shown, true)
	check("factions: its text", d.label == "Factions" and d.title == "Factions" and d.col == "Price" and #d.colTip > 10, true)
	check("factions: search hint and footer note", type(d.search) == "string" and type(d.note) == "string", true)
	local credits = table.concat(d.credits, " ")
	check("factions: credits name ForeverDB, AllTheThings and classic-db", credits:find("ForeverDB.net", 1, true) ~= nil
		and credits:find("AllTheThings", 1, true) ~= nil and credits:find("classic-db", 1, true) ~= nil, true)
	check("factions: no em dashes in the player-facing text", (d.note .. d.colTip .. credits):find("\226\128\148", 1, true), nil)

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
		for _, e in ipairs(list and ns.CatalogItems(list) or {}) do
			if e.id == id then
				return e
			end
		end
	end

	-- Walk it: every faction has standings, every standing has items, every item has a name, a quality and a tip.
	local factions, lists, entries, bad = 0, 0, 0, 0
	local names, heads = {}, {}
	local order = { Neutral = 3, Friendly = 4, Honored = 5, Revered = 6, Exalted = 7 }
	for _, g in ipairs(d.groups) do
		if g.head then
			heads[#heads + 1] = g.head
		else
			factions = factions + 1
			names[g.name] = true
			if #g.lists == 0 or type(g.tip) ~= "string" then
				bad = bad + 1
			end
			local last = 0
			for _, l in ipairs(g.lists) do
				lists = lists + 1
				local items = ns.CatalogItems(l)
				if #items == 0 or not order[l.name] or order[l.name] <= last then
					bad = bad + 1
				end
				last = order[l.name] or last
				for _, e in ipairs(items) do
					entries = entries + 1
					if type(d.items[e.id]) ~= "string" or #d.items[e.id] < 2 or not d.items[e.id]:match("^%d") then
						bad = bad + 1
					end
					if type(d.tips[e.id]) ~= "string" or not d.tips[e.id]:find("^Needs ") then
						bad = bad + 1
					end
					if e.col:find("[,:]") then
						bad = bad + 1
					end
				end
			end
		end
	end
	check("factions: sections", table.concat(heads, ","), "Kalimdor,Eastern Kingdoms,Raids and Dungeons,Added in Forever,Cities")
	check("factions: factions, standings and entries are many and nothing is empty or unnamed", factions > 25 and lists > 60 and entries > 400 and bad == 0, true)
	for _, name in ipairs({ "Argent Dawn", "Thorium Brotherhood", "Cenarion Circle", "Zandalar Tribe", "Timbermaw Hold", "Brood of Nozdormu", "Barkskin Burrow", "Nightclaw Druids", "The Watchers", "Kirin Tor" }) do
		check("factions: has " .. name, names[name], true)
	end
	-- the battleground factions are PvP's
	check("factions: Warsong Outriders and The Defilers are left to PvP", names["Warsong Outriders"] == nil and names["The Defilers"] == nil and names["Darkspear Raiders"] == nil, true)

	-- Argent Dawn: Enriched Manna Biscuit, Friendly, 60s for a stack of 5, three quartermasters.
	local ad = Find("Argent Dawn", "Friendly")
	check("factions: Enriched Manna Biscuit is Argent Dawn Friendly at 60s", ad and Entry(ad, 13724) and Entry(ad, 13724).col, "60s")
	check("factions: and named", d.items[13724], "1Enriched Manna Biscuit")
	local tip = table.concat(ns.CatalogTips("factions", 13724), "\n")
	check("factions: its tip has the standing, the full price and a quartermaster", tip:find("Needs Friendly with Argent Dawn.", 1, true) ~= nil
		and tip:find("Cost: 60s for 5.", 1, true) ~= nil and tip:find("Argent Quartermaster Lightspark", 1, true) ~= nil, true)

	-- Thorium Brotherhood: a Honored pattern at 18g, sold in Blackrock Depths.
	local tb = Find("Thorium Brotherhood", "Honored")
	check("factions: Pattern: Flarecore Mantle is Thorium Brotherhood Honored at 18g", tb and Entry(tb, 17017) and Entry(tb, 17017).col, "18g")
	check("factions: its tip names Lokhtos in Blackrock Depths", table.concat(ns.CatalogTips("factions", 17017), "\n"):find("Lokhtos Darkbargainer <The Thorium Brotherhood>, Blackrock Depths", 1, true) ~= nil, true)

	-- A token cost (Forever's Hyjal vendor) and the cap on a price column.
	local bb = Find("Barkskin Burrow", "Revered")
	check("factions: Barkskin Baubles is Revered for 10 Beads", bb and Entry(bb, 274417) and Entry(bb, 274417).col, "10 Beads")
	check("factions: its tip names the full token", table.concat(ns.CatalogTips("factions", 274417), "\n"):find("Cost: 10 Deadwood Tribal Beads.", 1, true) ~= nil, true)
	local widest = 0
	for _, g in ipairs(d.groups) do
		for _, l in ipairs(g.lists or {}) do
			for _, e in ipairs(ns.CatalogItems(l)) do
				widest = math.max(widest, #e.col)
			end
		end
	end
	check("factions: the price column stays short", widest <= 11, true)

	-- Forever's trade reputation: a tabard for Exalted, paid in Merchant's Favor, with the Horde seller.
	local ds = Find("Durotar Supply and Logistics", "Exalted")
	check("factions: Durotar Supply Tabard is Exalted at 200 Favor", ds and Entry(ds, 262764) and Entry(ds, 262764).col, "200 Favor")

	-- A reputation reward that is not sold: it says so (a quest, a drop, or nothing known) instead of a price.
	local cc = Find("Cenarion Circle", "Revered")
	check("factions: a quest reward shows Quest instead of a price", cc and Entry(cc, 20451) and Entry(cc, 20451).col, "Quest")
	check("factions: and its tip names the quest", table.concat(ns.CatalogTips("factions", 20451), "\n"):find("Quest reward: ", 1, true) ~= nil, true)
	check("factions: an unsold item with no source says so", table.concat(ns.CatalogTips("factions", 22219), "\n"):find("No seller or source known yet.", 1, true) ~= nil, true)

	-- A non-reputation oddity stays out: Argent Dawn's two test items and the Alliance/Horde signposts.
	check("factions: the test items are left out", d.items[1164] == nil and d.items[4996] == nil, true)
	check("factions: the tradeskill signposts are left out", d.items[270868] == nil and d.items[270870] == nil, true)

	-- Search finds an item and a faction.
	local _, found = ns.CatalogFind("factions", { "manna", "biscuit" }, 10)
	check("factions: search finds Enriched Manna Biscuit once", #found == 1 and found[1].e.id == 13724, true)
	local l2 = ns.CatalogFind("factions", { "thorium", "honored" }, 10)
	check("factions: search finds a standing list by its faction", #l2 >= 1, true)

	check("factions: the tab keeps no saved data of its own", ns.db and ns.db.factions, nil)
end
