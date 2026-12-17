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
	check("factions: its text", d.label == "Factions" and d.title == "Factions" and d.col == "Cost" and #d.colTip > 10, true)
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
	local function Group(name)
		for _, g in ipairs(d.groups) do
			if g.name == name then
				return g
			end
		end
	end
	local function Tip(id)
		return table.concat(ns.CatalogTips("factions", id), "\n")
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
	check("factions: factions, standings and entries are many and nothing is empty or unnamed", factions > 25 and lists > 60 and entries > 900 and bad == 0, true)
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
		and tip:find("Cost: 60s for 5.", 1, true) ~= nil and tip:find("Quartermaster Miranda Breechlock", 1, true) ~= nil, true)
	-- Hasana and Lightspark copy Miranda's stock through ATT's sym list ({ "select", "npcID" }, { "isnt", "questID" }, { "pop" }).
	check("factions: the Argent quartermasters who copy her stock are named", tip:find("Argent Quartermaster Hasana <The Argent Dawn>, Tirisfal Glades and 1 more.", 1, true) ~= nil, true)
	check("factions: an Exalted Argent Dawn item gains them too", Tip(18182):find("Argent Quartermaster Hasana", 1, true) ~= nil, true)

	-- Thorium Brotherhood: a Honored pattern at 18g, sold in Blackrock Depths.
	local tb = Find("Thorium Brotherhood", "Honored")
	check("factions: Pattern: Flarecore Mantle is Thorium Brotherhood Honored at 18g", tb and Entry(tb, 17017) and Entry(tb, 17017).col, "18g")
	-- Lokhtos is known only from classic data (ForeverDB has not seen him in Forever; ATT comments him out), so he is a classic vendor
	check("factions: its tip names Lokhtos in Blackrock Depths as a classic vendor", Tip(17017):find("Classic vendor: Lokhtos Darkbargainer <The Thorium Brotherhood>, Blackrock Depths", 1, true) ~= nil, true)
	check("factions: a vendor seen in Forever is not called classic", Tip(13724):find("Classic vendor", 1, true), nil)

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
	check("factions: Durotar Supply Tabard is Exalted at 200 Favor, Horde", ds and Entry(ds, 262764) and Entry(ds, 262764).col .. "/" .. tostring(Entry(ds, 262764).faction), "200 Favor/Horde")
	-- The trade factions' recipes come from ATT's standing tiers (bubbleDownClassicRep): each side's own faction.
	local enchant = Entry(Find("Azeroth Commerce Authority", "Friendly"), 249510)
	check("factions: Formula: Enchant Chest - Absorption is Friendly with the Commerce Authority, 120 Favor, Alliance", enchant and enchant.col .. "/" .. tostring(enchant.faction), "120 Favor/Alliance")
	local enchantH = Entry(Find("Durotar Supply and Logistics", "Friendly"), 249510)
	check("factions: and Friendly with Durotar Supply, Horde", enchantH and tostring(enchantH.faction), "Horde")
	check("factions: its tip names both sides' enchanting vendors", Tip(249510):find("Alynsia <Enchanter>, Redridge Mountains; Beneris <Enchanting>, The Barrens", 1, true) ~= nil, true)
	check("factions: the trade factions hold the recipes", #(Find("Azeroth Commerce Authority", "Honored") and ns.CatalogItems(Find("Azeroth Commerce Authority", "Honored")) or {}) > 50, true)
	-- A tier's vendor alone: Aendel Windspear's Forever patterns (no other source named them).
	check("factions: Pattern: Bileblister Claws is Cenarion Friendly from Aendel Windspear", Entry(Find("Cenarion Circle", "Friendly"), 275586) ~= nil
		and Tip(275586):find("Sold by Aendel Windspear, Silithus.", 1, true) ~= nil, true)
	-- A vendor's standing that other vendors do not ask is not a reputation reward: Timbermaw's innkeeper sells water.
	check("factions: Refreshing Spring Water is not a Timbermaw item", d.items[159], nil)

	-- The centaur clans' quartermasters sell the same recipes, each cheaper to its own clan.
	local gelkis, magram = Find("Gelkis Clan Centaur", "Friendly"), Find("Magram Clan Centaur", "Friendly")
	check("factions: Lesser Agility costs 15 totems under Gelkis and 60 under Magram", (Entry(gelkis, 249486) and Entry(gelkis, 249486).col or "") .. "/" .. (Entry(magram, 249486) and Entry(magram, 249486).col or ""), "15 Totem/60 Totem")
	check("factions: its tip gives each quartermaster's cost", Tip(249486):find("Cost: 15 Carved Centaur Totem at Molkar <Gelkis Clan Quartermaster>, Desolace.", 1, true) ~= nil
		and Tip(249486):find("Cost: 60 Carved Centaur Totem at Gorhak <Magram Clan Quartermaster>, Desolace.", 1, true) ~= nil, true)
	check("factions: the Gelkis group names its own quartermaster", Group("Gelkis Clan Centaur").tip:find("Molkar", 1, true) ~= nil and Group("Gelkis Clan Centaur").tip:find("Gorhak", 1, true) == nil, true)

	-- A city's mounts: Exalted, except for the city's own race (ATT's OnInit).
	local sw = Find("Stormwind", "Exalted")
	check("factions: Chestnut Mare Bridle is Stormwind Exalted, Alliance", sw and Entry(sw, 5655) and tostring(Entry(sw, 5655).faction), "Alliance")
	check("factions: and Humans need no standing", Tip(5655):find("Humans need no standing.", 1, true) ~= nil, true)
	check("factions: a one-standing faction says all Exalted, not Exalted to Exalted", Group("Stormwind").tip:find("all Exalted.", 1, true) ~= nil and Group("Stormwind").tip:find("Exalted to Exalted", 1, true) == nil, true)

	-- Content Forever has not opened: Zul'Gurub's and Ahn'Qiraj's factions are closed, their items flagged.
	check("factions: Zandalar Tribe and Brood of Nozdormu are closed", Group("Zandalar Tribe").closed == true and Group("Brood of Nozdormu").closed == true, true)
	check("factions: an open faction is not", Group("Argent Dawn").closed, nil)
	local zt = Entry(Find("Zandalar Tribe", "Friendly"), 20757)
	check("factions: a Zandalar recipe is flagged closed", zt and zt.closed, true)
	check("factions: a list of it is closed too", Find("Zandalar Tribe", "Friendly").closed, true)
	check("factions: an Ahn'Qiraj Cenarion plan is closed in an open faction", Entry(Find("Cenarion Circle", "Revered"), 22219) and Entry(Find("Cenarion Circle", "Revered"), 22219).closed, true)
	check("factions: an open item is not", Entry(ad, 13724).closed, nil)
	-- The Naxxramas frost patterns: their crafts need Frozen Runes, so they are closed and say where they come from.
	local glacial = Entry(Find("Argent Dawn", "Revered"), 22684)
	check("factions: Pattern: Glacial Gloves is closed", glacial and glacial.closed, true)
	check("factions: its tip names Naxxramas, not an unknown source", Tip(22684):find("From Naxxramas: the crafts it teaches need Frozen Runes.", 1, true) ~= nil
		and Tip(22684):find("No seller or source known yet.", 1, true) == nil, true)
	check("factions: Hydraxian Waterlords, holding only the frost bracers patterns, is closed", Group("Hydraxian Waterlords").closed, true)

	-- Left out: the client's leftovers (the Season of Discovery copies of the Brood ring). An item whose client row names
	-- no standing keeps classic's (0.52.1: the vendors still ask it).
	check("factions: Brood of Nozdormu has its 15 rings, not the client's copies", #ns.CatalogItems(Find("Brood of Nozdormu", "Neutral")) == 3 and d.items[234016] == nil, true)
	check("factions: Flame Mantle of the Dawn needs Revered (classic's standing; the client row names none)", Entry(Find("Argent Dawn", "Revered"), 18169) ~= nil, true)

	-- Text: a quest name's own ! is not doubled; a drop with many sources says so; a different price seen in Forever.
	check("factions: Avast Ye, Admiral! keeps one mark", Tip(12185):find("Quest reward: Avast Ye, Admiral!", 1, true) ~= nil and Tip(12185):find("!.", 1, true) == nil, true)
	check("factions: Dawnbringer Shoulders drop from more than Ragnaros", Tip(12698):find("Dropped by Ragnaros and 5 others", 1, true) ~= nil, true)
	check("factions: Misplaced Pantaloons shows the price seen in Forever", Tip(276201):find("Cost: 2g 94s 23c.\nSeen sold for 4g 71s 36c in Forever.", 1, true) ~= nil, true)

	-- A reputation reward that is not sold: it says so (a quest, a drop, or nothing known) instead of a price.
	local cc = Find("Cenarion Circle", "Revered")
	check("factions: a quest reward shows Quest instead of a price", cc and Entry(cc, 20451) and Entry(cc, 20451).col, "Quest")
	check("factions: and its tip names the quest", table.concat(ns.CatalogTips("factions", 20451), "\n"):find("Quest reward: ", 1, true) ~= nil, true)
	check("factions: an unsold item with no source says so", table.concat(ns.CatalogTips("factions", 275968), "\n"):find("No seller or source known yet.", 1, true) ~= nil, true)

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
