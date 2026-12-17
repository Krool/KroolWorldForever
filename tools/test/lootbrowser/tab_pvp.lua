-- Loot Browser's pvp tab: its checks (test.lua includes this file; LB carries check, ns, root, plain, capture).
-- The data is generated (tools/lootbrowser-data/gen-pvp.js); these check its contract and sentinels verified
-- in Forever's tables, classic-db, ATT and ForeverDB when it was written.
do
	local check, ns = LB.check, LB.ns
	local d = ns.TabData.pvp

	check("pvp: the data file loaded", type(d), "table")
	if type(d) ~= "table" then
		return
	end
	check("pvp: the tab is available", ns.TabAvailable("pvp"), true)
	local shown = false
	for _, k in ipairs(ns.TabKeys()) do
		shown = shown or k == "pvp"
	end
	check("pvp: it is in the tab list", shown, true)
	check("pvp: its text", d.label == "PvP" and d.title == "PvP" and d.col == "Cost" and #d.colTip > 10, true)
	check("pvp: search hint and footer note", type(d.search) == "string" and type(d.note) == "string", true)
	local credits = table.concat(d.credits, " ")
	check("pvp: credits name ForeverDB, AllTheThings and classic-db", credits:find("ForeverDB.net", 1, true) ~= nil
		and credits:find("AllTheThings", 1, true) ~= nil and credits:find("classic-db", 1, true) ~= nil, true)
	check("pvp: no em dashes in the player-facing text", (d.note .. d.colTip .. credits):find("\226\128\148", 1, true), nil)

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
	local function Tip(id)
		return table.concat(ns.CatalogTips("pvp", id), "\n")
	end

	-- Walk it: every group has lists, every list has items, every item has a name, quality and a tip.
	local groups, lists, entries, bad = 0, 0, 0, 0
	local heads, names = {}, {}
	for _, g in ipairs(d.groups) do
		if g.head then
			heads[#heads + 1] = g.head
		else
			groups = groups + 1
			names[g.name] = true
			local own = 0
			for _, l in ipairs(g.lists) do
				if not l.head then
					lists = lists + 1
					local items = ns.CatalogItems(l)
					if #items == 0 then
						bad = bad + 1
					end
					for _, e in ipairs(items) do
						entries = entries + 1
						own = own + 1
						if type(d.items[e.id]) ~= "string" or #d.items[e.id] < 2 or not d.items[e.id]:match("^%d") then
							bad = bad + 1
						end
						if type(d.tips[e.id]) ~= "string" or d.tips[e.id] == "" then
							bad = bad + 1
						end
						if e.col:find("[,:]") then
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
	check("pvp: sections", table.concat(heads, ","), "Battlegrounds,Honor Gear,Quartermasters")
	check("pvp: groups, lists and entries are many and nothing is empty or unnamed", groups == 8 and lists > 40 and entries > 1000 and bad == 0, true)
	for _, name in ipairs({ "Warsong Gulch", "Arathi Basin", "Alterac Valley", "Darkspear Islands", "Premier Alliance", "Premier Horde", "Alliance Quartermasters", "Horde Quartermasters" }) do
		check("pvp: has " .. name, names[name], true)
	end

	-- Warsong Gulch: a Revered sword from the Horde supply officer, flagged for the Horde.
	local rev = Find("Warsong Gulch", "Revered")
	local sword = Entry(rev, 19550)
	check("pvp: Legionnaire's Sword is Warsong Revered at 27g, Horde only", sword and sword.col .. "/" .. tostring(sword.faction), "27g/Horde")
	check("pvp: its Alliance twin is Protector's Sword, Alliance only", Entry(rev, 19554) and Entry(rev, 19554).faction, "Alliance")
	check("pvp: its tip has the standing, the full price and the seller", Tip(19550):find("Needs Revered with Warsong Outriders.", 1, true) ~= nil
		and Tip(19550):find("Cost: 27g 46s 11c.", 1, true) ~= nil and Tip(19550):find("Kelm Hargunth <Warsong Supply Officer>, The Barrens", 1, true) ~= nil, true)
	check("pvp: the Warsong Battle Tabard needs no standing", Entry(Find("Warsong Gulch", "Any Standing"), 19505) and Entry(Find("Warsong Gulch", "Any Standing"), 19505).col, "5g")

	-- Premier gear: a Rare set piece costs marks and honor; the epic set pieces have no cost yet.
	local hunter = Find("Premier Alliance", "Hunter")
	local weapons = Find("Premier Alliance", "Weapons")
	check("pvp: Premier Dreamhide Headguard costs 9000 honor in the Druid list", Entry(Find("Premier Alliance", "Druid"), 273374) and Entry(Find("Premier Alliance", "Druid"), 273374).col, "9000")
	check("pvp: its tip names the marks and the honor", Tip(273374):find("Cost: 15 Alterac Valley Mark of Honor and 9000 Honor Points.", 1, true) ~= nil, true)
	check("pvp: and the set and the quartermaster", Tip(273374):find("Part of the Rare set: Lieutenant Commander's Refuge.", 1, true) ~= nil
		and Tip(273374):find("Captain Dirgehammer", 1, true) ~= nil, true)
	check("pvp: Premier Grand Marshal's Aegis costs 10500 honor with Darkspear Islands marks, Alliance only", Entry(weapons, 272838) and Entry(weapons, 272838).col .. "/" .. tostring(Entry(weapons, 272838).faction), "10500/Alliance")
	check("pvp: it is also on the Darkspear Islands mark list", Entry(Find("Darkspear Islands", "Premier Gear"), 272838) ~= nil, true)
	check("pvp: and its tip names that mark", Tip(272838):find("10 Darkspear Islands Mark of Honor and 10500 Honor Points", 1, true) ~= nil, true)
	check("pvp: an epic set piece has no price yet and says so", Entry(Find("Premier Alliance", "Druid"), 273402) and Entry(Find("Premier Alliance", "Druid"), 273402).col, "")
	check("pvp: its tip says so", Tip(273402):find("No cost known yet.", 1, true) ~= nil, true)
	check("pvp: the Horde Premier gear is flagged Horde", Entry(Find("Premier Horde", "Weapons"), 278469) and Entry(Find("Premier Horde", "Weapons"), 278469).faction, "Horde")
	check("pvp: the Hunter list exists", hunter ~= nil, true)

	-- Premier: the accessories after a class are in no set; a piece both sides' quartermasters sell shows on both, unflagged;
	-- a piece ATT's list lacks (ForeverDB saw it sold) joins its neighbours' class.
	check("pvp: Premier Master Sergeant's Insignia names no set", Tip(274969):find("Part of the", 1, true), nil)
	local seal = Entry(Find("Premier Alliance", "Accessories"), 275244)
	check("pvp: an Emboldened seal is on both sides with no flag", Entry(Find("Premier Horde", "Accessories"), 275244) ~= nil and seal ~= nil and seal.faction == nil, true)
	check("pvp: Premier Chain Headguard is in the Horde Hunter list", Entry(Find("Premier Horde", "Hunter"), 272491) and Entry(Find("Premier Horde", "Hunter"), 272491).faction, "Horde")
	check("pvp: \"Dapper\" Danik Blackshaft is named, not NPC 32333", Tip(272699):find("\"Dapper\" Danik Blackshaft <Officer Accessories Quartermaster>, Alterac Mountains", 1, true) ~= nil
		and Tip(272699):find("NPC 32333", 1, true) == nil, true)
	check("pvp: the Alliance armor gear is sold in Stormwind and Alterac Mountains", Tip(273374):find("Captain Dirgehammer <Armor Quartermaster>, Stormwind City; Blazik Fireclaw <Armor Quartermaster>, Alterac Mountains", 1, true) ~= nil, true)

	-- Alterac Valley: Forever's item rows and ATT name no standing for its gear, but the supply officers ask classic's
	-- (the owner, 2026-12-17: Don Julio's Band needs Exalted). A shared reward is both sides', each its own faction.
	local avEx, avHon = Find("Alterac Valley", "Exalted"), Find("Alterac Valley", "Honored")
	check("pvp: The Unstoppable Force needs Exalted and is for both sides", avEx and Entry(avEx, 19323) and Entry(avEx, 19323).col .. "/" .. tostring(Entry(avEx, 19323).faction), "156g/nil")
	check("pvp: Don Julio's Band needs Exalted", avEx and Entry(avEx, 19325) ~= nil, true)
	check("pvp: a shared reward's tip names the battleground's faction", Tip(19325):find("Needs Exalted with the faction of the battleground that sells it.", 1, true) ~= nil, true)
	check("pvp: Stormpike Soldier's Cloak needs Honored, Alliance", avHon and Entry(avHon, 19084) and Entry(avHon, 19084).faction, "Alliance")
	check("pvp: its tip names Stormpike Guard", Tip(19084):find("Needs Honored with Stormpike Guard.", 1, true) ~= nil, true)
	check("pvp: no tip says Forever asks no standing", Tip(19084):find("asks none", 1, true) == nil and Tip(19323):find("asks none", 1, true) == nil, true)
	check("pvp: Alterac Valley's Any Standing keeps only the consumables", #ns.CatalogItems(Find("Alterac Valley", "Any Standing")), 3)
	check("pvp: the Silverwing and Warsong tabards are one side's each", Entry(Find("Warsong Gulch", "Any Standing"), 19506) and Entry(Find("Warsong Gulch", "Any Standing"), 19506).faction, "Alliance")

	-- The honor quartermasters: what they sell besides Premier gear. The classic rank gear (never implemented, per ATT) is gone.
	local karter = Find("Alliance Quartermasters", "Lieutenant Karter")
	check("pvp: Black War Steed Bridle is 100g from Lieutenant Karter, Alliance", karter and Entry(karter, 18241) and Entry(karter, 18241).col .. "/" .. tostring(Entry(karter, 18241).faction), "100g/Alliance")
	check("pvp: its tip gives classic's rank, unchecked in Forever", Tip(18241):find("Classic needed rank 11, Commander. Forever's item data names no rank; not yet checked in game.", 1, true) ~= nil, true)
	local biggins = Find("Alliance Quartermasters", "Master Sergeant Biggins")
	check("pvp: Greater Insignia of the Alliance costs 5250 honor and gold", biggins and Entry(biggins, 274445) and Entry(biggins, 274445).col, "5250+")
	check("pvp: the Horde's mounts come from Raider Bork", Entry(Find("Horde Quartermasters", "Raider Bork"), 18245) and Entry(Find("Horde Quartermasters", "Raider Bork"), 18245).faction, "Horde")
	check("pvp: the classic rank gear is not listed", d.items[12584] == nil and d.items[16342] == nil, true)
	check("pvp: a client leftover (Tabard Project) is not listed", d.items[215450], nil)

	local widest = 0
	for _, g in ipairs(d.groups) do
		for _, l in ipairs(g.lists or {}) do
			for _, e in ipairs(ns.CatalogItems(l)) do
				widest = math.max(widest, #e.col)
			end
		end
	end
	check("pvp: the cost column stays short", widest <= 11, true)

	-- Search finds a Premier piece and a battleground.
	local _, found = ns.CatalogFind("pvp", { "aegis" }, 10)
	check("pvp: search finds Premier Grand Marshal's Aegis", #found >= 1 and found[1].e.id == 272838, true)
	local l2 = ns.CatalogFind("pvp", { "warsong" }, 10)
	check("pvp: search finds the Warsong Gulch lists", #l2 >= 1, true)

	check("pvp: the tab keeps no saved data of its own", ns.db and ns.db.pvp, nil)
end
