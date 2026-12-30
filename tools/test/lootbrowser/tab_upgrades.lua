-- Loot Browser's upgrades tab: its checks (test.lua includes this file; LB carries check, ns, root, plain, capture).

do
	local check, ns, plain, capture = LB.check, LB.ns, LB.plain, LB.capture
	local d = ns.TabData.upgrades

	-- ------------------------------------------------------------ the generated data
	check("the tab's data is loaded", type(d) == "table" and type(d.info) == "table" and type(d.items) == "table" and type(d.src) == "table", true)
	check("the tab is listed", ns.TabAvailable("upgrades"), true)
	local keys = ns.TabKeys()
	local at = 0
	for i, k in ipairs(keys) do
		if k == "upgrades" then
			at = i
		end
	end
	check("...after Dungeons and the data tabs", at > 1, true)
	check("...labeled Upgrades", ns.TabLabel("upgrades"), "Upgrades")
	local n, bad, nameless, noInfo, low, badLevel, badBand, noSource, badSource = 0, 0, 0, 0, 0, 0, 0, 0, 0
	for id, info in pairs(d.info) do
		n = n + 1
		local lv, band, inv, kind, mask, flags, list, more = tostring(info):match("^(%d+);(%d*);(%d+);(%d+);(%d+);(%a*);([%d,]*)(.*)$")
		lv = (more == "" or tostring(more):match("^;[%w=%.,%-]*$")) and lv or nil -- (its stats: wide.lua)
		if not lv then
			bad = bad + 1
		else
			if tonumber(lv) > 60 then
				badLevel = badLevel + 1
			end
			local b = tonumber(band) or tonumber(lv)
			if b < 1 or b > 60 then
				badBand = badBand + 1
			end
			if list == "" then
				noSource = noSource + 1
			end
			for i in list:gmatch("%d+") do
				if type(d.src[tonumber(i)]) ~= "string" or not d.src[tonumber(i)]:match("^[-ah][qVcpdmRxorw]") then
					badSource = badSource + 1
				end
			end
		end
		local name, q = ns.Item(id)
		if name == "" then
			nameless = nameless + 1
		elseif q < 2 then
			low = low + 1
		end
	end
	for id in pairs(d.items) do
		if not d.info[id] then
			noInfo = noInfo + 1
		end
	end
	check("the data has thousands of items", n > 5000, true)
	check("every item's info has its level, band, slot, kind, class limit, flags and sources", bad, 0)
	check("...no level above 60", badLevel, 0)
	check("...every band level from 1 to 60", badBand, 0)
	check("...every item has a source", noSource, 0)
	check("...and every source index a source string", badSource, 0)
	check("...every item has a name (here or in another Loot Browser file)", nameless, 0)
	check("...and every name here an info line", noInfo, 0)
	check("...and nothing under uncommon", low, 0)

	-- What Forever added, from AllTheThings' lists (0.61.0; owner, 2026-12-20: "Do it all" after a sweep found 108 such
	-- items on no list): a dungeon quest's ring, the Undermine Trader's relic, a fishing prize, Tier 0.5's spec pieces.
	local function Says(id, text)
		for _, s in ipairs(ns.GearSources(id) or {}) do
			if tostring(s.text):find(text, 1, true) then
				return true
			end
		end
		return false
	end
	check("Forever's additions: Blackmaw Hold's quest ring names its quest", Says(260216, "Quest: Blackmaw Reclamation"), true)
	check("...the Undermine Trader's relic its vendor", Says(272432, "Vendor: Pix Xizzix"), true)
	check("...a fishing prize what it costs", Says(276272, "Vendor: Jang, for Extravagant Extravaganza Coin"), true)
	check("...a trade its trader and what it takes", Says(282283, "Vendor: Rethiel the Greenwarden, for Rotheap Innards"), true)
	local function Mask(id)
		return tonumber((tostring(d.info[id] or "")):match("^%d+;%d*;%d+;%d+;(%d+);"))
	end
	check("...Tier 0.5's spec piece is its class's alone (paladin)", Mask(226985), 2)
	check("...and so is ForeverDB's copy of a class quest's reward (druid)", Mask(226796), 1024)
	local closed, rank = 0, 0
	for _, s in ipairs(d.src) do
		if s:find("Molten Core", 1, true) or s:find("Blackwing Lair", 1, true) or s:find("Zul'Gurub", 1, true) or s:find("Ahn'Qiraj", 1, true) or s:find("Naxxramas", 1, true) then
			closed = closed + 1
		end
		if s:match("^.pRank") then
			rank = rank + 1
		end
	end
	check("no source in content Forever has not opened", closed, 0)
	-- Closed raids reached another way (0.50.2, owner: "i see a bunch of loot in loot browser i cant get like four
	-- horseman or aq gear"): a chest or creature only a closed raid has, a quest that needs a closed raid's drop or
	-- standing, a craft that needs Frozen Runes.
	local leaks = {}
	for _, s in ipairs(d.src) do
		for _, w in ipairs({ "Four Horsemen Chest", "Flamewaker", "Qiraji Lasher", "Paragons of Power", "The Perfect Poison", "The Changing of Paths", "The Heart of Hakkar", "Atiesh" }) do
			if s:find(w, 1, true) then
				leaks[#leaks + 1] = s
			end
		end
	end
	check("...nor one a closed raid stands behind (Four Horsemen Chest, Paragons of Power...)", table.concat(leaks, ", "), "")
	check("...so no Seal of the Damned, Ritssyn's Ring of Chaos, Glacial Vest or Ring of the Eternal Flame", (d.info[23025] or d.info[21836] or d.info[22652] or d.info[23237]) == nil, true)
	check("...while open gear stays: Mask of the Unforgiven", d.info[13404] ~= nil, true)
	check("no honor rank source (Forever sells only Premier gear)", rank, 0)
	local zephras = 0
	for _, s in ipairs(d.src) do
		if s:match("^[-ah][mR].*%^2521$") then
			zephras = zephras + 1
		end
	end
	check("Zephras Isle's creature drops are there (ATT's zone files)", zephras > 10, true)
	check("every class has its armor and weapon rules", (function()
		for _, c in ipairs({ "WARRIOR", "PALADIN", "HUNTER", "ROGUE", "PRIEST", "SHAMAN", "MAGE", "WARLOCK", "DRUID" }) do
			local p = d.prof[c]
			if type(p) ~= "table" or not tostring(p.a):find("1:1", 1, true) or type(p.w) ~= "string" then
				return c
			end
		end
		return true
	end)(), true)
	check("a warrior wears plate from 40 and a mage only cloth", d.prof.WARRIOR.a:find("4:40", 1, true) ~= nil and d.prof.MAGE.a == "1:1", true)
	-- Chance on hit (procstats.js): Forever's own amounts, Classic's rate or 1 a minute.
	check("chance on hit: hundreds of weapons", (function()
		local k = 0
		for _, v in pairs(d.proc or {}) do
			k = k + (tostring(v):match("ppm=[%d%.]+$") and 1 or 0)
		end
		return k > 300
	end)(), true)
	check("...Princess Theradras' Scepter wounds for Forever's 168 (Classic's 160) once a minute", d.proc[17766], "dps=2.8,ppm=1")
	check("...The Unstoppable Force only stuns: nothing", d.proc[19323], nil)
	check("...Arcanite Champion's 120 Strength for 30 sec, averaged", d.proc[12790], "str=47.22,ppm=1")
	check("...the Flurry Axe's extra attack at Classic's 1.8 a minute", d.proc[871], "haste=4.5,ppm=1.8")
	check("...the Empyrean Demolisher's 20% haste for 10 sec", d.proc[17112], "haste=3.07,ppm=1")

	-- Item sets and their bonuses (setbonus.js).
	do
		local sets, bonuses, scored, badKey, twice, badLine = 0, 0, 0, {}, 0, 0
		local KEYS = {}
		for k in ("str agi sta int spi armor ap sd heal sdArcane sdFire sdFrost sdHoly sdNature sdShadow mp5 hp5 bv def critp hitp dodgep parryp blockp"):gmatch("%S+") do
			KEYS[k] = true
		end
		local of = {}
		for sid, t in pairs(d.sets or {}) do
			sets = sets + 1
			for id in t[2]:gmatch("%d+") do
				twice = twice + (of[id] and 1 or 0)
				of[id] = sid
			end
			for i = 3, #t do
				local n, stats, text = t[i]:match("^(%d+);([^;]*);(.+)$")
				bonuses = bonuses + 1
				if not n then
					badLine = badLine + 1
				elseif stats ~= "" then
					scored = scored + 1
					for part in stats:gmatch("[^,]+") do
						local k = part:match("^(%w+)=[%d%.]+$")
						if not KEYS[k or ""] then
							badKey[#badKey + 1] = part
						end
					end
				end
			end
		end
		check("item sets: over 200, with hundreds of bonuses", sets > 200 and bonuses > 600, true)
		check("...over 250 of them flat stats the score can count", scored > 250, true)
		check("...every bonus has its pieces and its text", badLine, 0)
		check("...in stats Upgrades knows", table.concat(badKey, ", "), "")
		check("...and no item is in two sets", twice, 0)
		local e = d.sets[187]
		check("The Elements: 3 pieces give 18 damage and healing", e and e[1] .. "|" .. e[4], "The Elements|3;sd=18,heal=18;Increases damage and healing done by magical spells and effects by up to 18.")
		check("...the resistances of 2 are no stat the score counts", e and e[3], "2;;+8 All Resistances.")
		check("...and its gauntlets are a piece", of["16672"], 187)
		check("Jumanza Grips are in no set", of["18083"], nil)
		-- Forever's Dungeon Set 2 quest pieces (0.70.1): ForeverDB leaves their sets out, the client's own tables have them.
		local thunders = d.sets[1679] or {}
		check("The Five Thunders: 3 pieces give 8 mana per 5, 6 give 23 damage and healing", tostring(thunders[1]) .. "|" .. tostring(thunders[4]):match("^[^;]*;[^;]*") .. "|" .. tostring(thunders[7]):match("^[^;]*;[^;]*"), "The Five Thunders|3;mp5=8|6;sd=23,heal=23")
		check("...and a quest's piece is in it (Coif of The Five Thunders)", of["227002"], 1679)
		local none = {}
		for sid, t in pairs(d.sets) do
			if #t < 3 then
				none[#none + 1] = sid
			end
		end
		check("...one set has no bonus in any source (Goliaths' Adaptive Garments)", table.concat(none, ","), "1969")
	end

	-- ------------------------------------------------------------ stand-ins for the client
	-- Our own items replace the data (the real tables go back at the end), before the tab first indexes it.
	local realItems, realInfo, realSrc, realEquip, realProc, realSets = d.items, d.info, d.src, d.equip, d.proc, d.sets
	d.items, d.info, d.src = {}, {}, {}
	d.equip = {} -- the on-equip spell stats (gen-upgrades.js): filled below for the items that have them
	d.proc = {} -- and the chance on hit
	d.sets = {} -- and the item sets
	local function add(id, name, info, src)
		d.items[id] = name
		d.src[#d.src + 1] = src
		d.info[id] = info .. #d.src
	end
	add(900001, "3Test Helm One", "28;;1;403;0;;", "-qThe Plate Quest^1431")
	add(900002, "3Test Helm Two", "30;;1;403;0;;", "adTest Boss, Test Dungeon^^12.5")
	add(900003, "2Test Helm Cloth", "29;;1;401;0;;", "-VTest Vendor^1431")
	add(900004, "3Test Helm Late", "40;;1;403;0;;", "-cTailoring 150")
	add(900005, "3Test Helm Mage", "29;;1;403;128;;", "-mSomething")
	add(900006, "3Test Helm Horde", "29;;1;403;0;;", "hqHorde Quest^1431")
	add(900007, "3Test Helm Plate", "28;;1;404;0;;", "-mPlate Thing")
	add(900008, "3Test Helm Slow", "29;;1;403;0;;", "-mSlow Loader")
	add(900009, "3Test Helm Crit", "29;;1;403;0;;", "-w")
	add(900016, "3Test Helm Spell", "29;;1;401;0;;", "-wSpell")
	add(900017, "3Test Helm Ranged", "29;;1;401;0;;", "-wRanged")
	add(900010, "3Test Helm Secret", "29;;1;403;0;;", "-xA Box")
	add(900011, "3Test Chest", "29;;5;403;0;;", "-mA Chest Thing")
	add(900012, "3Test Helm Quest", "0;27;1;403;0;;", "-qOld Quest^^^k")
	add(900013, "3Test Helm Forged", "29;;1;403;0;b;", "-cBlacksmithing 200")
	add(900014, "3Test Helm Lost", "29;;1;403;0;;", "-mNever Sent")
	add(900015, "3Test Helm Rare", "29;;1;403;0;;", "-RFernfeather^2521")
	add(900020, "3Test Two-Hander", "29;;17;201;0;;", "-mBig Thing")
	add(900021, "3Test One-Hander", "29;;13;200;0;;", "-mSmall Thing")
	add(900040, "3Test Bracers Hit", "29;;9;401;0;;", "-wHit") -- the hit cap (0.50.2)
	d.items[900100], d.items[900103], d.items[900104] = "2Worn Helm", "2Old Axe", "2Old Shield"
	d.items[900041] = "2Worn Bracers Hit"

	local Loaded = { [900001] = true, [900002] = true, [900003] = true, [900004] = true, [900005] = true, [900006] = true, [900007] = true, [900009] = true, [900016] = true, [900010] = true, [900100] = true, [900101] = true, [900102] = true, [900011] = true, [900012] = true, [900013] = true, [900020] = true, [900021] = true, [900103] = true, [900104] = true, [900015] = true, [900040] = true, [900041] = true }
	local Stats = {
		[900015] = { ITEM_MOD_STAMINA_SHORT = 8 },
		[900001] = { ITEM_MOD_STRENGTH_SHORT = 10, ITEM_MOD_STAMINA_SHORT = 5, RESISTANCE0_NAME = 200 },
		[900002] = { ITEM_MOD_STRENGTH_SHORT = 4, ITEM_MOD_STAMINA_SHORT = 20 },
		[900003] = { ITEM_MOD_INTELLECT_SHORT = 20 },
		[900004] = { ITEM_MOD_STRENGTH_SHORT = 50 },
		[900005] = { ITEM_MOD_STRENGTH_SHORT = 100 },
		[900006] = { ITEM_MOD_STRENGTH_SHORT = 100 },
		[900007] = { ITEM_MOD_STRENGTH_SHORT = 100 },
		[900008] = { ITEM_MOD_STRENGTH_SHORT = 9, ITEM_MOD_STAMINA_SHORT = 9 },
		[900009] = {},
		[900016] = { ITEM_MOD_HEALTH_REGEN_SHORT = 6 }, -- health per 5 from the stat table (ItemSparse 46)
		[900017] = { ITEM_MOD_RANGED_ATTACK_POWER_SHORT = 30 },
		[900010] = { ITEM_MOD_STRENGTH_SHORT = Secret(), ITEM_MOD_STAMINA_SHORT = 30 },
		[900011] = { ITEM_MOD_AGILITY_SHORT = 5 },
		[900012] = { ITEM_MOD_STAMINA_SHORT = 12 },
		[900013] = { ITEM_MOD_STRENGTH_SHORT = 60 },
		[900020] = { ITEM_MOD_STRENGTH_SHORT = 20, ITEM_MOD_STAMINA_SHORT = 10, ITEM_MOD_DAMAGE_PER_SECOND_SHORT = 10 },
		[900021] = { ITEM_MOD_STRENGTH_SHORT = 12, ITEM_MOD_DAMAGE_PER_SECOND_SHORT = 6 },
		[900100] = { ITEM_MOD_STRENGTH_SHORT = 4, ITEM_MOD_STAMINA_SHORT = 3 },
		[900101] = { ITEM_MOD_STRENGTH_SHORT = 6, ITEM_MOD_STAMINA_SHORT = 8, RESISTANCE0_NAME = 100 },
		[900102] = { ITEM_MOD_INTELLECT_SHORT = 1 },
		[900103] = { ITEM_MOD_STRENGTH_SHORT = 5, ITEM_MOD_DAMAGE_PER_SECOND_SHORT = 5 },
		[900104] = { ITEM_MOD_STAMINA_SHORT = 6 },
		[900040] = { ITEM_MOD_HIT_RATING_SHORT = 20, ITEM_MOD_CRIT_RATING_SHORT = 14 },
		[900041] = { ITEM_MOD_HIT_RATING_SHORT = 10 },
	}
	local Worn = { [1] = 900100, [5] = 900101, [11] = 900102 }
	local Tips = {
		[900009] = { lines = {
			{ leftText = "Equip: Improves your chance to get a critical strike by 2%." },
			{ leftText = "Equip: Increases attack power by 40 against Undead." },
			{ leftText = "Equip: Restores 15 health per 5 sec." },
			{ leftText = "Equip: Restores 4 mana per 5 sec." },
			{ leftText = "Equip: Increases the block value of your shield by 18." },
			{ leftText = "Equip: Increases your expertise rating by 5." },
			-- Lines that are not the wearer's permanent stat score nothing (reviewed 2026-12-12).
			{ leftText = "Equip: Increases the critical strike chance of your Holy Shock spell by 6%." },
			{ leftText = "Equip: Increases your pet's critical strike chance by 2%." },
			{ leftText = "Equip: Reduces the target enemy's attack power by 60 for 10 sec." },
			{ leftText = "Equip: +30 Attack Power in Cat, Bear, and Dire Bear forms only." },
			{ leftText = "Equip: Restores 5 Mana per 5 sec to your Imp." },
			{ leftText = "Equip: Restores 5 Mana per 5 sec in Haunted areas." },
			{ leftText = "Equip: Increases the effects that healing and mana potions have on the wearer by 20%." },
			{ leftText = Secret() },
			{ leftText = "Use: Restores 100 health." },
		} },
	}
	Tips[900016] = { lines = {
		{ leftText = "Equip: Increases healing done by up to 11 and damage done by up to 4 for all magical spells and effects. This effect is doubled in Strongholds and Cities." },
		{ leftText = "Equip: Increases damage done by Fire spells and effects by up to 20." },
		{ leftText = "Equip: Increases damage done by Frost spells and effects by up to 30." },
		{ leftText = "Equip: Increases damage done by Frost spells and effects by up to 30." },
		{ leftText = "Equip: Chance on harmful spell cast to blast a target for 77 Fire damage." },
		{ leftText = "Equip: Harmful spell casts have a chance to deal 70 Fire damage." },
		{ leftText = "Equip: Increases the damage of your Moonfire spell by up to 33." },
		{ leftText = "Equip: Increases the damage of your Shock spells by 2%." },
		{ leftText = "Equip: Spell Damage received is reduced by 9." },
		{ leftText = "Equip: Improves your chance to hit with ranged weapons by 3.1%." },
		{ leftText = "Equip: Reduces chance to be Dodged or Parried by 1.0%." },
		{ leftText = "Equip: Deals 12 Holy damage every time you block." },
		{ leftText = "Equip: Increases your chance to block attacks with a shield by 2%." },
	} }
	Tips[900017] = { lines = {
		{ leftText = "Equip: Improves your chance to hit with ranged weapons by 3.1%." },
	} }
	-- Stats the data gives (d.equip), whatever language the tooltip speaks: a German client's "Ausruesten:" lines score
	-- nothing, so only the data can score these. A helm with data and a German tooltip; one whose English line
	-- disagrees with its data (the data wins); the worn helm with data; and a hunter's ranged stats.
	add(900030, "3Test Helm Data", "29;;1;401;0;;", "-wData")
	add(900031, "3Test Helm Data Wins", "29;;1;401;0;;", "-wDataWins")
	add(900032, "3Test Helm Data Hunter", "29;;1;401;0;;", "-wDataHunter")
	add(900034, "3Test Helm Data Archer", "29;;1;401;0;;", "-wDataArcher") -- 900032 again, loaded once the class is a hunter's (stats are kept per item)
	d.items[900033] = "2Worn Data Helm"
	d.equip[900030] = "ap=20,sd=10,critp=2"
	d.equip[900031] = "ap=8,critp=1"
	d.equip[900032] = "ap=10,rap=16,rhitp=2"
	d.equip[900033], d.equip[900034] = "ap=30", "ap=10,rap=16,rhitp=2"
	Stats[900030], Stats[900031], Stats[900032], Stats[900033], Stats[900034] = {}, {}, {}, {}, {}
	Tips[900030] = { lines = { { leftText = "Ausruesten: Erhoeht Angriffskraft um 99." }, { leftText = "Ausruesten: Verbessert Eure Chance, einen kritischen Treffer zu erzielen, um 9%." } } }
	Tips[900031] = { lines = { { leftText = "Equip: +90 Attack Power." }, { leftText = "Equip: Improves your chance to get a critical strike by 9%." } } }
	Tips[900033] = { lines = { { leftText = "Ausruesten: Erhoeht Angriffskraft um 1." } } }
	Loaded[900030], Loaded[900031], Loaded[900032], Loaded[900033] = true, true, true, true
	local function link(id)
		return "|cff1eff00|Hitem:" .. id .. "::::::::30:::::|h[Item " .. id .. "]|h|r"
	end
	local baseInfo = C_Item.GetItemInfo
	C_Item.GetItemInfo = function(id)
		if Loaded[id] then
			return "Item " .. id, link(id), 2, 12
		end
		return baseInfo(id)
	end
	C_Item.GetItemStats = function(l, into)
		local id = tonumber(tostring(l):match("item:(%d+)"))
		for k, v in pairs(Stats[id] or {}) do
			into[k] = v
		end
		return into
	end
	C_Item.GetDetailedItemLevelInfo = function(l)
		return 12
	end
	C_TooltipInfo = {
		GetItemByID = function(id)
			return Tips[id]
		end,
		GetInventoryItem = function()
			return nil
		end,
	}
	C_Map = { GetMapInfo = function(m)
		return m == 1431 and { name = "Duskwood" } or (m == 2521 and { name = "Zephras Isle" }) or nil
	end }
	function GetInventoryItemLink(_, slot)
		return Worn[slot] and link(Worn[slot]) or nil
	end
	local Class = { "Warrior", "WARRIOR", 1 }
	function UnitClass()
		return Class[1], Class[2], Class[3]
	end
	local Timers = {}
	C_Timer.After = function(_, fn)
		Timers[#Timers + 1] = fn
	end
	LoadRequests = {}
	Units.player = { level = 30 }
	local realWorld = ns.db.world
	ns.db.world = false -- Show World Drops off: Upgrades lists world drops all the same

	local function rowWith(pane, text)
		for _, r in ipairs(pane.rows) do
			if r.shown and plain(r.text.text) == text then
				return r
			end
		end
	end
	local function click(pane, text)
		local r = rowWith(pane, text)
		r.scripts.OnClick(r)
		return r
	end
	local function names(pane)
		local out = {}
		for _, r in ipairs(pane.rows) do
			if r.shown then
				out[#out + 1] = plain(r.text.text)
			end
		end
		return out
	end
	local function flat(lines)
		local out = {}
		for _, l in ipairs(lines or {}) do
			out[#out + 1] = type(l) == "table" and l[1] or l
		end
		return table.concat(out, "\n")
	end
	-- A row's own tooltip (not an item's): its title's color and its lines.
	local function hover(r)
		GameTooltip:Reset()
		local color
		local realSet = GameTooltip.SetText
		GameTooltip.SetText = function(self, t, cr, cg, cb)
			color = ("%s,%s,%s"):format(tostring(cr), tostring(cg), tostring(cb))
			return realSet(self, t)
		end
		r.scripts.OnEnter(r)
		GameTooltip.SetText = realSet
		return color, table.concat(GameTooltip.left, "\n")
	end

	-- ------------------------------------------------------------ opening
	capture(function()
		SlashCmdList.KROOLWORLDFOREVER_LOOTBROWSER("")
	end)
	local f = ns.WindowFrame()
	ns.db.up = nil
	ns.db.bothFactions = false
	ns.ShowTab("upgrades")
	check("Upgrades is the shown tab", ns.CurrentTab(), "upgrades")
	local tabbed = false
	for _, t in ipairs(f.tabs) do
		tabbed = tabbed or t.key == "upgrades"
	end
	check("the tab bar has it", tabbed, true)
	check("titles: slots, the choices, then the slot and band", f.left.title.text .. "|" .. f.mid.title.text .. "|" .. f.right.title.text, "Slots|Levels And Stats|Head, next 3 levels")
	check("the right column says Gain", f.right.colHead.text, "Gain")

	-- ------------------------------------------------------------ the slots
	local want = { "All", "Head", "Neck", "Shoulder", "Back", "Chest", "Wrist", "Hands", "Waist", "Legs", "Feet", "Finger", "Trinket", "Main Hand", "Off Hand", "Ranged" }
	check("All, then the fifteen slots, in order", table.concat(names(f.left), ","), table.concat(want, ","))
	check("a slot shows how many upgrades the game has sent so far", plain(rowWith(f.left, "Head").right.text), "5")
	check("a slot with nothing to count shows nothing", plain(rowWith(f.left, "Neck").right.text), "")
	-- Slots not opened yet are counted too (the window opened on Head), and a new band recounts them all.
	check("a slot never opened is counted: Main Hand's two weapons", plain(rowWith(f.left, "Main Hand").right.text), "2")
	check("...and Chest's one, no better than the worn chest", plain(rowWith(f.left, "Chest").right.text), "0")
	Units.player.level = 40 -- Your Level is then 35 to 40: the level 29 weapons leave the band
	click(f.mid, "Your Level")
	check("a new band recounts every slot without a click: Main Hand has none", plain(rowWith(f.left, "Main Hand").right.text), "")
	Units.player.level = 30
	click(f.mid, "Next 3 Levels")
	check("...and back", plain(rowWith(f.left, "Main Hand").right.text), "2")
	check("the chosen slot is marked", rowWith(f.left, "Head").entry.selected, true)
	do
		local color, text = hover(rowWith(f.left, "Head"))
		check("a slot's tooltip has a gold title, like the other tabs", color, "1,0.82,0")
		check("...names what you wear and its item level", text:find("You wear Worn Helm, item level 12.", 1, true) ~= nil, true)
		check("...and the upgrades", text:find("5 upgrades in this band", 1, true) ~= nil, true)
		local _, neck = hover(rowWith(f.left, "Neck"))
		check("...or that nothing is worn", neck, "Nothing worn here.")
	end

	-- ------------------------------------------------------------ the band and the stat guess
	check("band rows come first", table.concat({ names(f.mid)[1], names(f.mid)[2], names(f.mid)[3] }, ","), "Your Level,Next 3 Levels,Next 5 Levels")
	check("a band shows its levels around yours (30)", plain(rowWith(f.mid, "Next 3 Levels").right.text), "25-33")
	check("the default band is Next 3 Levels", rowWith(f.mid, "Next 3 Levels").entry.selected, true)
	check("saved as a number", ns.db.up.band, 2)
	check("the stats come from your gear first", ns.db.up.guess, true)
	check("...Strength and Stamina carry it", ns.db.up.stats.str == true and ns.db.up.stats.sta == true, true)
	check("...Intellect (1 of 22) does not", ns.db.up.stats.int, nil)
	check("...nor armor, which goes with the class", ns.db.up.stats.armor, nil)
	check("...nor weapon damage when Stamina leads", ns.db.up.stats.dps, nil)
	check("the guess row is marked", rowWith(f.mid, "From Your Gear").entry.selected, true)
	check("a chosen stat shows a check mark", (rowWith(f.mid, "Strength").right.text or ""):find("common-icon-checkmark", 1, true) ~= nil, true)
	check("an unchosen stat does not", rowWith(f.mid, "Intellect").right.text, "")
	TooltipLog = {}
	do
		local r = rowWith(f.mid, "Strength")
		local color = hover(r)
		check("a stat's tooltip names it", TooltipLog[#TooltipLog], "text:Strength")
		check("...in gold", color, "1,0.82,0")
		check("a band's tooltip is gold too", (hover(rowWith(f.mid, "Next 3 Levels"))), "1,0.82,0")
	end

	-- ------------------------------------------------------------ the list: level, class, order, gain
	local right = names(f.right)
	check("the best gain comes first (a secret Strength ignored, Stamina 30 - 7 = +23)", right[1], "29 Test Helm Secret")
	check("...then the next (24 - 7 = +17), then 15 - 7 = +8", right[2] .. "|" .. right[3], "30 Test Helm Two|28 Test Helm One")
	check("the gain shows in the right column", plain(rowWith(f.right, "30 Test Helm Two").right.text), "+17")
	check("an item above the band is left out", rowWith(f.right, "40 Test Helm Late"), nil)
	check("an item the class cannot wear yet (plate before 40) is left out", rowWith(f.right, "28 Test Helm Plate"), nil)
	check("an item for another class is left out", rowWith(f.right, "29 Test Helm Mage"), nil)
	check("the other faction's item is left out", rowWith(f.right, "29 Test Helm Horde"), nil)
	check("an item that is no better is left out (Intellect only)", rowWith(f.right, "29 Test Helm Cloth"), nil)
	check("a secret stat is ignored, the rest scored (30 - 7 = +23)", plain(rowWith(f.right, "29 Test Helm Secret").right.text), "+23")
	check("a quest source shows with its zone", plain(rowWith(f.right, "28 Test Helm One").sub.text), "Quest: The Plate Quest, Duskwood")
	check("a boss source reads Boss, Instance", plain(rowWith(f.right, "30 Test Helm Two").sub.text), "Test Boss, Test Dungeon")
	check("a creature drop reads Drops from, with (rare) and its zone (ATT zone files)", plain(rowWith(f.right, "29 Test Helm Rare").sub.text), "Drops from Fernfeather (rare) in Zephras Isle")
	check("a row carries its item for the tooltip and the click", rowWith(f.right, "30 Test Helm Two").itemID, 900002)
	do
		local text = flat(rowWith(f.right, "30 Test Helm Two").entry.lines)
		check("the tooltip shows the gain", text:find("Gain: +17", 1, true) ~= nil, true)
		check("...each stat against what you wear", text:find("Strength: 4 (you have 4)", 1, true) ~= nil and text:find("Stamina: 20 (you have 3)", 1, true) ~= nil, true)
		check("...the level and the source with its chance", text:find("Needs level 30.", 1, true) ~= nil and text:find("Test Boss, Test Dungeon (13%) [Alliance]", 1, true) ~= nil, true)
	end
	check("a stat you did not choose (armor) is not in the gain", flat(rowWith(f.right, "28 Test Helm One").entry.lines):find("Gain: +8", 1, true) ~= nil, true)
	do
		local r = rowWith(f.right, "27 Test Helm Quest")
		check("an item that needs no level is listed at its quest's level (27)", r ~= nil and plain(r.right.text), "+5")
		local text = flat(r and r.entry.lines)
		check("...its tooltip says so", text:find("No level needed. Listed with level 27 gear.", 1, true) ~= nil, true)
		check("...and marks a source only Classic's data has", text:find("Quest: Old Quest (Classic data, not seen in Forever yet)", 1, true) ~= nil, true)
	end
	check("gear that binds when crafted is left out without the profession", rowWith(f.right, "29 Test Helm Forged"), nil)
	SkillLines[2938] = { rank = 150 }
	ns.RefreshWindow()
	do
		local r = rowWith(f.right, "29 Test Helm Forged")
		check("...and listed with it (Forever's Blacksmithing line)", r ~= nil and plain(r.right.text), "+53")
		check("...with your skill when it is short of the recipe's", flat(r and r.entry.lines):find("you have Blacksmithing 150", 1, true) ~= nil, true)
	end
	SkillLines[2938] = nil

	-- ------------------------------------------------------------ owned, query, faction
	Owned[900002] = true
	ns.RefreshWindow()
	check("an item you have gets the owned mark", (rowWith(f.right, "30 Test Helm Two").right.text or ""):find("common-icon-checkmark", 1, true) ~= nil, true)
	check("...an item you do not has none", (rowWith(f.right, "28 Test Helm One").right.text or ""):find("common-icon-checkmark", 1, true), nil)
	Owned[900002] = nil
	f.search:SetText("helm one")
	f.search.scripts.OnTextChanged(f.search)
	check("the search box filters the right pane by name", table.concat(names(f.right), ","), "28 Test Helm One")
	f.search:SetText("zzzz")
	f.search.scripts.OnTextChanged(f.search)
	check("a query nothing matches says so", f.empty.text, "No item here matches that name.")
	f.search:SetText("")
	f.search.scripts.OnTextChanged(f.search)
	ns.db.bothFactions = true
	ns.RefreshWindow()
	check("Show Both Factions' Items brings the other side's in", rowWith(f.right, "29 Test Helm Horde") ~= nil, true)
	ns.db.bothFactions = false

	-- ------------------------------------------------------------ choosing
	click(f.left, "Chest")
	check("a slot click saves the slot", ns.db.up.slot, "chest")
	check("...and the right pane's title follows", f.right.title.text, "Chest, next 3 levels")
	check("a slot with nothing better says how many it looked at", f.empty.text, "1 item in this band, none better than what you wear for these stats. Try more stats or a wider band.")
	click(f.left, "Head")
	check("back to Head", ns.db.up.slot, "head")

	click(f.mid, "Intellect")
	check("a stat click turns it on", ns.db.up.stats.int, true)
	check("...and the guess off", ns.db.up.guess, false)
	check("Intellect counts now: the cloth helm (20 - 7 = +13) is listed", plain(rowWith(f.right, "29 Test Helm Cloth").right.text), "+13")
	click(f.mid, "Intellect")
	check("a second click turns it off", ns.db.up.stats.int, nil)
	check("the guess row goes back to your gear's stats", (function()
		click(f.mid, "Strength")
		local off = ns.db.up.stats.str
		click(f.mid, "From Your Gear")
		return off == nil and ns.db.up.guess == true and ns.db.up.stats.str == true
	end)(), true)

	click(f.mid, "Next 10 Levels")
	check("a band click saves the band", ns.db.up.band, 4)
	check("...a later item appears (50 - 7 = +43)", plain(rowWith(f.right, "40 Test Helm Late").right.text), "+43")
	check("...and plate, wearable at 40, the band top (but listed with that note)", rowWith(f.right, "28 Test Helm Plate") ~= nil, true)
	check("...the note says from which level", flat(rowWith(f.right, "28 Test Helm Plate").entry.lines):find("from level 40", 1, true) ~= nil, true)
	click(f.mid, "Your Level")
	check("Your Level keeps the item a level above out", rowWith(f.right, "40 Test Helm Late"), nil)
	click(f.mid, "Next 3 Levels")

	-- ------------------------------------------------------------ equip lines the stat table lacks, world drops
	click(f.mid, "Strength")
	click(f.mid, "Stamina")
	click(f.mid, "Critical Strike")
	check("Critical Strike alone: the equip line's 2% is 28 rating (+28)", plain(rowWith(f.right, "29 Test Helm Crit").right.text), "+28")
	check("...items with no Critical Strike are not listed", rowWith(f.right, "28 Test Helm One") == nil and rowWith(f.right, "30 Test Helm Two") == nil, true)
	check("...a world drop is listed with Show World Drops off", plain(rowWith(f.right, "29 Test Helm Crit").sub.text), "World drop")
	click(f.mid, "Attack Power")
	check("...an 'against Undead' line and a secret line add nothing", plain(rowWith(f.right, "29 Test Helm Crit").right.text), "+28")
	click(f.mid, "Mana Per 5 Sec")
	-- Unbridled Leggings (2026-12-12) ranked on their health per 5 sec, read as mana.
	check("Mana Per 5 Sec: the mana line's 4 counts twice, the health per 5 line not as mana (28 + 8 = +36)", plain(rowWith(f.right, "29 Test Helm Crit").right.text), "+36")
	click(f.mid, "Critical Strike")
	click(f.mid, "Attack Power")
	check("...with Mana Per 5 Sec alone, +8", plain(rowWith(f.right, "29 Test Helm Crit").right.text), "+8")
	-- Health per 5, Block Value and Expertise (0.65.0, owner: "i feel like i should get some weight to hp per 5 on
	-- protection warrior"): from the stat table or the item's English "Equip:" line.
	click(f.mid, "Mana Per 5 Sec")
	click(f.mid, "Health Per 5 Sec")
	check("Health Per 5 Sec: the equip line's 15, at half a point each (+7.5)", plain(rowWith(f.right, "29 Test Helm Crit").right.text), "+7.5")
	check("...and the stat table's 6 (ITEM_MOD_HEALTH_REGEN_SHORT, +3)", plain(rowWith(f.right, "29 Test Helm Spell").right.text), "+3")
	click(f.mid, "Health Per 5 Sec")
	click(f.mid, "Block Value")
	check("Block Value: the shield line's 18 (+18)", plain(rowWith(f.right, "29 Test Helm Crit").right.text), "+18")
	click(f.mid, "Block Value")
	click(f.mid, "Expertise")
	check("Expertise: the rating line's 5, at 1.5 (+7.5)", plain(rowWith(f.right, "29 Test Helm Crit").right.text), "+7.5")
	click(f.mid, "Expertise")
	click(f.mid, "Mana Per 5 Sec")
	-- Whole-line wordings only: Black Horn's line is healing 11 and spell damage 4; procs and one spell's bonus count
	-- nothing. One school's damage counts only for a class whose spells are of it (Shadoweave Mask's Shadow damage
	-- counted for a Shaman, 2026-12-13), the largest of them once (Frost 30, listed twice, not 20 + 30 + 30).
	click(f.mid, "Mana Per 5 Sec")
	click(f.mid, "Spell Damage")
	check("Spell Damage for a warrior: no school counts, the plain 4 (+4)", plain(rowWith(f.right, "29 Test Helm Spell").right.text), "+4")
	do
		local text = flat(rowWith(f.right, "29 Test Helm Spell").entry.lines)
		check("...its tooltip names the school and why it does not count", text:find("Frost Spell Damage: 30 (you have 0): not counted, your spells are not Frost", 1, true) ~= nil, true)
	end
	Class[1], Class[2], Class[3] = "Shaman", "SHAMAN", 7
	ns.RefreshWindow()
	check("...for a shaman: Fire counts, Frost not (4 + 20 = +24)", plain(rowWith(f.right, "29 Test Helm Spell").right.text), "+24")
	do
		local text = flat(rowWith(f.right, "29 Test Helm Spell").entry.lines)
		check("...its tooltip: Fire counted, Frost not", text:find("Fire Spell Damage: 20 (you have 0)\n", 1, true) ~= nil and text:find("Frost Spell Damage: 30 (you have 0): not counted", 1, true) ~= nil, true)
		local _, tip = hover(rowWith(f.mid, "Spell Damage"))
		check("...and the Spell Damage row says which schools count", tip:find("One school's damage counts for: Fire and Nature.", 1, true) ~= nil, true)
	end
	Class[1], Class[2], Class[3] = "Mage", "MAGE", 8
	ns.RefreshWindow()
	check("...for a mage: the largest school, Frost 30, once (+34)", plain(rowWith(f.right, "29 Test Helm Spell").right.text), "+34")
	Class[1], Class[2], Class[3] = "Warrior", "WARRIOR", 1
	ns.RefreshWindow()
	click(f.mid, "Spell Damage")
	click(f.mid, "Healing")
	check("Healing: Black Horn's line gives healing 11 (+11)", plain(rowWith(f.right, "29 Test Helm Spell").right.text), "+11")
	click(f.mid, "Healing")
	click(f.mid, "Hit")
	check("Hit: ranged-only hit counts for a warrior as nothing", rowWith(f.right, "29 Test Helm Spell"), nil)
	check("...and a ranged attack power stat is not a warrior's", rowWith(f.right, "29 Test Helm Ranged"), nil)
	click(f.mid, "Hit")
	click(f.mid, "Dodge, Parry, Block")
	check("Dodge, Parry, Block: 2% block is 10 rating (Forever gives 5 a percent); expertise and damage on a block count nothing", plain(rowWith(f.right, "29 Test Helm Spell").right.text), "+10")
	click(f.mid, "Dodge, Parry, Block")
	-- A hunter's ranged stats count.
	Class[1], Class[2], Class[3] = "Hunter", "HUNTER", 3
	Loaded[900017] = true
	ns.RefreshWindow()
	click(f.mid, "Hit")
	check("Hit for a hunter: ranged hit 3.1% is 31 rating, weighed 1.5 (+47)", plain(rowWith(f.right, "29 Test Helm Ranged").right.text), "+47")
	click(f.mid, "Hit")
	click(f.mid, "Attack Power")
	check("...and the ranged attack power stat counts as attack power (30 x 0.5 = +15)", plain(rowWith(f.right, "29 Test Helm Ranged").right.text), "+15")
	click(f.mid, "Attack Power")
	Class[1], Class[2], Class[3] = "Warrior", "WARRIOR", 1
	click(f.mid, "From Your Gear")

	-- ------------------------------------------------------------ hit counts up to the cap (0.50.2)
	-- Owner: "are you overcalculating hit? i see mask of unforgiven with 151 points higher but i dont see why". Test
	-- Bracers Hit give 20 hit and 14 crit. Your hit comes from the game as Forever's character sheet adds it.
	local Hit = { bonus = 0, mod = 0, rating = 0 }
	CR_HIT_MELEE, CR_HIT_RANGED, CR_HIT_SPELL = 6, 7, 8
	function GetCombatRatingBonus(cr)
		return cr == 6 and Hit.bonus or 0
	end
	function GetCombatRating(cr)
		return cr == 6 and Hit.rating or 0
	end
	function GetHitModifier()
		return Hit.mod
	end
	function GetRangedHitModifier()
		return 0
	end
	function GetSpellHitModifier()
		return 0
	end
	local function bracers()
		return rowWith(f.right, "29 Test Bracers Hit")
	end
	ns.db.up.guess, ns.db.up.weights, ns.db.up.stats, ns.db.up.slot = false, nil, { hit = true, crit = true }, "wrist"
	ns.RefreshWindow()
	check("hit: none yet, so all 20 count (20 x 1.5 + 14 = +44)", plain(bracers().right.text), "+44")
	do
		local text = flat(bracers().entry.lines)
		check("...its tooltip splits the gain by stat", text:find("Hit: 20 (you have 0), +30", 1, true) ~= nil and text:find("Critical Strike: 14 (you have 0), +14", 1, true) ~= nil, true)
		check("...and says nothing of the cap while all of it counts", text:find("the cap", 1, true), nil)
	end
	Hit.bonus, Hit.mod, Hit.rating = 5, 2, 50 -- 5% from 50 rating, 2% from talents
	ns.RefreshWindow()
	check("7% hit: 1% more reaches the cap, so 10 count (10 x 1.5 + 14 = +29); all 20 beside it (+44)", plain(bracers().right.text), "+29 (+44)")
	do
		local text = flat(bracers().entry.lines)
		check("...the tooltip gives both", text:find("Gain: +29", 1, true) ~= nil and text:find("Without the hit cap: +44", 1, true) ~= nil, true)
		check("...the tooltip says why", text:find("Your hit is 7.0% and the cap 8%: 10 of its 20 hit counts.", 1, true) ~= nil, true)
		check("...and the hit line counts only that", text:find("Hit: 20 (you have 0), +15", 1, true) ~= nil, true)
	end
	Hit.bonus, Hit.mod, Hit.rating = 7, 2, 70
	ns.RefreshWindow()
	check("9% hit: the hit counts nothing, the crit still does (+14, +44 without the cap)", plain(bracers().right.text), "+14 (+44)")
	ns.db.up.stats = { hit = true }
	ns.RefreshWindow()
	check("...so for hit alone they are no upgrade", bracers(), nil)
	-- What the slot wears leaves with it: 8% with the worn bracers' 10, 7% without.
	Worn[9] = 900041
	Hit.bonus, Hit.mod, Hit.rating = 6, 2, 60
	ns.RefreshWindow()
	check("swapping 10 hit for 20 at the cap gains nothing", bracers(), nil)
	Hit.bonus, Hit.mod, Hit.rating = 4, 2, 40
	ns.RefreshWindow()
	check("...below it, the 10 more count (+15)", plain(bracers().right.text), "+15")
	Worn[9] = nil
	Hit.bonus, Hit.mod, Hit.rating = 5, 2, 40 -- 8 rating to 1%: 7% is 56 of the cap's 64
	ns.RefreshWindow()
	check("the rating 1% takes comes from the game (8 of the 20 count, +12; +30 without the cap)", plain(bracers().right.text), "+12 (+30)")
	ns.db.up.stats = { sd = true, hit = true }
	ns.RefreshWindow()
	check("a caster's hit is spell hit, under its own 16% cap: all 20 count (+30)", plain(bracers().right.text), "+30")
	ns.db.up.stats = { hit = true }
	GetHitModifier = function()
		return Secret()
	end
	local okHit = pcall(ns.RefreshWindow)
	check("a secret hit modifier does not error", okHit, true)
	check("...your gear's hit stands in (none worn: all 20 count, +30)", plain(bracers().right.text), "+30")
	GetCombatRatingBonus, GetCombatRating, GetHitModifier, GetRangedHitModifier, GetSpellHitModifier = nil, nil, nil, nil, nil
	CR_HIT_MELEE, CR_HIT_RANGED, CR_HIT_SPELL = nil, nil, nil
	ns.db.up.slot = "head"

	-- ------------------------------------------------------------ equip effects from the data
	ns.db.up.guess, ns.db.up.weights, ns.db.up.stats = false, nil, { ap = true }
	ns.RefreshWindow()
	check("data: attack power 20 with a German tooltip scores 0.5 x 20 (+10)", plain(rowWith(f.right, "29 Test Helm Data").right.text), "+10")
	check("...the data's attack power, not the English line's 90 (+4)", plain(rowWith(f.right, "29 Test Helm Data Wins").right.text), "+4")
	ns.db.up.stats = { crit = true }
	ns.RefreshWindow()
	check("data: a percent becomes rating, 2% is 28 (+28), not the German line's 9%", plain(rowWith(f.right, "29 Test Helm Data").right.text), "+28")
	check("...and the data's 1% beats the English line's 9% (+14)", plain(rowWith(f.right, "29 Test Helm Data Wins").right.text), "+14")
	ns.db.up.stats = { sd = true }
	ns.RefreshWindow()
	check("data: spell damage 10 (+10)", plain(rowWith(f.right, "29 Test Helm Data").right.text), "+10")
	ns.db.up.stats = { hit = true }
	ns.RefreshWindow()
	check("data: a warrior gets no ranged hit", rowWith(f.right, "29 Test Helm Data Hunter"), nil)
	ns.db.up.stats = { ap = true }
	ns.RefreshWindow()
	check("...nor a ranged attack power over the melee one (10 x 0.5 = +5)", plain(rowWith(f.right, "29 Test Helm Data Hunter").right.text), "+5")
	Class[1], Class[2], Class[3] = "Hunter", "HUNTER", 3
	Loaded[900034] = true
	ns.RefreshWindow()
	check("...a hunter takes the larger of the two (16 x 0.5 = +8)", plain(rowWith(f.right, "29 Test Helm Data Archer").right.text), "+8")
	ns.db.up.stats = { hit = true }
	ns.RefreshWindow()
	check("...and ranged hit 2% is 20 rating, weighed 1.5 (+30)", plain(rowWith(f.right, "29 Test Helm Data Archer").right.text), "+30")
	Loaded[900034] = false
	Class[1], Class[2], Class[3] = "Warrior", "WARRIOR", 1
	ns.db.up.stats = { ap = true }
	Worn[1] = 900033
	ns.RefreshWindow()
	check("the worn piece's data counts too: 30 attack power worn, the 20 and 8 are no upgrade", rowWith(f.right, "29 Test Helm Data") == nil and rowWith(f.right, "29 Test Helm Data Wins") == nil, true)
	check("...but the hunter's 10 less 30 neither", rowWith(f.right, "29 Test Helm Data Hunter"), nil)
	Worn[1] = 900100
	ns.db.up.guess, ns.db.up.stats = true, {}
	ns.RefreshWindow()
	click(f.mid, "From Your Gear")

	-- ------------------------------------------------------------ weapons: two-handers, the off hand
	Worn[16], Worn[17] = 900103, 900104
	click(f.left, "Main Hand")
	check("a two-hander beats the main and off hand together (30 - 11 = +19)", plain(rowWith(f.right, "29 Test Two-Hander").right.text), "+19")
	check("...a one-hander beats the main hand alone (12 - 5 = +7)", plain(rowWith(f.right, "29 Test One-Hander").right.text), "+7")
	check("...the two-hander's tooltip names both", flat(rowWith(f.right, "29 Test Two-Hander").entry.lines):find("Compared with Old Axe and Old Shield.", 1, true) ~= nil, true)
	click(f.left, "Off Hand")
	check("a warrior past 20 may dual wield a one-hander (12 - 6 = +6)", plain(rowWith(f.right, "29 Test One-Hander").right.text), "+6")
	Worn[16], Worn[17] = 900020, nil
	ns.RefreshWindow()
	check("wearing a two-hander: the off hand lists nothing", #names(f.right), 0)
	check("...and says why", f.empty.text, "You wear a two-handed weapon. An off-hand item needs a one-handed weapon in your main hand.")
	check("...its slot row shows a dash", plain(rowWith(f.left, "Off Hand").right.text), "-")
	click(f.left, "Main Hand")
	check("an item you wear is not listed as its own upgrade", rowWith(f.right, "29 Test Two-Hander"), nil)
	Worn[16] = nil
	click(f.left, "Head")

	-- ------------------------------------------------------------ items the client has not sent
	check("unsent items wait in one row", plain(rowWith(f.right, "Loading 2 more items from the game...") and "yes" or "no"), "yes")
	local askedFor = false
	for _, id in ipairs(LoadRequests) do
		askedFor = askedFor or id == 900008
	end
	check("...and were asked for", askedFor, true)
	local asked = #LoadRequests
	ns.RefreshWindow()
	check("...only once", #LoadRequests, asked)
	local refreshes, realRefresh = 0, ns.RefreshWindow
	ns.RefreshWindow = function(...)
		refreshes = refreshes + 1
		return realRefresh(...)
	end
	Loaded[900008] = true
	capture(function()
		FireEvent("GET_ITEM_INFO_RECEIVED", 900008, true)
		FireEvent("ITEM_DATA_LOAD_RESULT", 900008, true)
		FireEvent("GET_ITEM_INFO_RECEIVED", 123456, true)
		FireEvent("ITEM_DATA_LOAD_RESULT", 900014, false)
	end)
	check("arrivals schedule one timer, not one per event", #Timers, 1)
	check("...nothing refreshed yet", refreshes, 0)
	Timers[1]()
	check("...then the window refreshes once", refreshes, 1)
	check("the loaded item is scored now (18 - 7 = +11)", plain(rowWith(f.right, "29 Test Helm Slow").right.text), "+11")
	local retried = 0
	for i = asked + 1, #LoadRequests do
		retried = retried + (LoadRequests[i] == 900014 and 1 or 0)
	end
	check("an item that failed to load is asked for once more", retried, 1)
	check("...and still waits", rowWith(f.right, "Loading 1 more item from the game...") ~= nil, true)
	capture(function()
		FireEvent("ITEM_DATA_LOAD_RESULT", 900014, false)
	end)
	check("...failing twice", #Timers, 2)
	Timers[2]()
	check("...it is dropped", rowWith(f.right, "Loading 1 more item from the game..."), nil)
	capture(function()
		FireEvent("ITEM_DATA_LOAD_RESULT", Secret(), false)
	end)
	check("a secret item id changes nothing", #Timers, 2)
	ns.RefreshWindow = realRefresh
	local before = #Timers
	capture(function()
		FireEvent("GET_ITEM_INFO_RECEIVED", 555555, true)
	end)
	check("an item we did not ask for schedules nothing", #Timers, before)

	-- ------------------------------------------------------------ the guess without a worn item, other classes
	Worn = {}
	ns.db.up.guess = true
	ns.RefreshWindow()
	check("nothing worn: the class's usual stats (a warrior: Strength, Stamina, Armor, and weapon damage)", ns.db.up.stats.str == true and ns.db.up.stats.sta == true and ns.db.up.stats.armor == true and ns.db.up.stats.dps == true, true)
	Class[1], Class[2], Class[3] = "Mage", "MAGE", 8
	ns.RefreshWindow()
	check("a mage: Intellect, Stamina, Spell Damage, no weapon damage", ns.db.up.stats.int == true and ns.db.up.stats.sd == true and ns.db.up.stats.str == nil and ns.db.up.stats.dps == nil, true)
	check("a mage sees the cloth helm and the mage-only one, not mail", rowWith(f.right, "29 Test Helm Cloth") ~= nil and rowWith(f.right, "29 Test Helm Mage") == nil, true)
	Class[1], Class[2], Class[3] = "Warrior", "WARRIOR", 1

	-- ------------------------------------------------------------ spec weights (owner, 2026-12-13)
	do
		local SW = ns.SpecWeights
		check("spec weights are loaded", type(SW) == "table" and type(SW.specs) == "table" and type(SW.classes) == "table", true)
		local badClass, badSpec, badUnit, badKey
		local UNITKEY = { ["Attack Power"] = "ap", Agility = "agi", ["Spell Damage"] = "sd", Healing = "heal", Stamina = "sta" }
		local KEYS = { str = 1, agi = 1, sta = 1, int = 1, spi = 1, armor = 1, ap = 1, sd = 1, heal = 1, mp5 = 1, hp5 = 1, crit = 1, hit = 1, def = 1, avoid = 1, bv = 1, exp = 1, dps = 1, dpsOff = 1, dpsRanged = 1 }
		for _, k in ipairs({ "sdArcane", "sdFire", "sdFrost", "sdHoly", "sdNature", "sdShadow" }) do
			KEYS[k] = 1
		end
		for _, c in ipairs({ "WARRIOR", "PALADIN", "HUNTER", "ROGUE", "PRIEST", "SHAMAN", "MAGE", "WARLOCK", "DRUID" }) do
			local trees = SW.classes[c]
			if type(trees) ~= "table" or #trees ~= 3 then
				badClass = c
			end
			for _, keys in ipairs(trees or {}) do
				for _, k in ipairs(keys) do
					local s = SW.specs[k]
					if type(s) ~= "table" or type(s.name) ~= "string" or not (s.role == "Damage" or s.role == "Healing" or s.role == "Tank") or type(s.from) ~= "string" or type(s.w) ~= "table" then
						badSpec = k
					elseif s.w[UNITKEY[s.unit] or "?"] ~= 1 then
						badUnit = k
					end
					for wk in pairs(type(s) == "table" and s.w or {}) do
						if not KEYS[wk] then
							badKey = k .. "." .. wk
						end
					end
				end
			end
		end
		check("every class has its three trees", badClass, nil)
		check("...each tree's spec a name, role, source and weights", badSpec, nil)
		check("...counted in its unit (that stat weighs 1)", badUnit, nil)
		check("...and only stats Upgrades reads", badKey, nil)
		check("Druid's Feral tree is Cat, then Bear", table.concat(SW.classes.DRUID[2], ","), "feralcat,feralbear")
		check("WoWSims' numbers: Arms hit 5.03, main-hand DPS 16.71", SW.specs.arms.w.hit == 5.03 and SW.specs.arms.w.dps == 16.71, true)
		check("...Protection Warrior: health per 5 0.061, block value 0.696, expertise 1.791 of a Stamina", SW.specs.protwarrior.w.hp5 == 0.061 and SW.specs.protwarrior.w.bv == 0.696 and SW.specs.protwarrior.w.exp == 1.791, true)
		check("...and spell penetration still not counted (the sim's boss resists)", SW.specs.shadow.w.spen == nil and SW.specs.shadow.skip, "spell penetration")
		check("...Elemental's schools: Nature 0.69, Fire 0.31, no Shadow", SW.specs.elemental.w.sdNature == 0.69 and SW.specs.elemental.w.sdFire == 0.31 and SW.specs.elemental.w.sdShadow == nil and table.concat(SW.specs.elemental.schools, ","), "sdFire,sdNature")
		check("...a borrowed caster's school by its spec (Fire mage: Fire; Destruction: Shadow and Fire)", SW.specs.fire.w.sdFire == 1 and SW.specs.fire.w.sdFrost == nil and SW.specs.destruction.w.sdShadow == 1 and SW.specs.destruction.w.sdFire == 1, true)
		check("...no school for a melee spec", SW.specs.arms.schools, nil)
		check("Fury has two-hander weights too (hit 5.17)", type(SW.specs.fury.twoHand) == "table" and SW.specs.fury.twoHand.w.hit, 5.17)
		check("a spec WoWSims lacks says so", SW.specs.fire.note:find("no Mage weights", 1, true) ~= nil and SW.specs.restodruid.note:find("no Restoration Druid weights", 1, true) ~= nil, true)
		check("the credit names WoWSims and its license", SW.credit:find("WoWSims", 1, true) ~= nil and SW.credit:find("MIT", 1, true) ~= nil, true)
		local credited = false
		for i, c in ipairs(ns.UPGRADES_CREDITS) do
			credited = credited or (c == SW.credit and i == #ns.UPGRADES_CREDITS - 1)
		end
		check("...and the footer lists it, before the closing line", credited, true)

		-- Forever's talent trees, the way its talent window reads them (out of order on purpose).
		local realCT, realT, realSI = C_ClassTalents, C_Traits, C_SpecializationInfo
		local Spent, Config = {}, 7
		C_ClassTalents = { GetActiveConfigID = function()
			return Config
		end }
		C_SpecializationInfo = {
			GetActiveSpecGroup = function()
				return 1
			end,
			GetCombatConfigIDForSpecGroup = function(g)
				return g == 1 and 7 or nil
			end,
		}
		C_Traits = {
			GetConfigInfo = function(cfg)
				return cfg == 7 and { treeIDs = { 1117 } } or nil
			end,
			GetGroupDisplayInfoByTreeID = function()
				return { { groupID = 11670, orderIndex = 2, displayName = "Protection" }, { groupID = 11650, orderIndex = 0, displayName = "Arms" }, { groupID = 11657, orderIndex = 1, displayName = "Fury" } }
			end,
			GetGroupCurrencyInfo = function(cfg, ids)
				local out = {}
				for _, id in ipairs(ids) do
					if Spent[id] then
						out[#out + 1] = { traitNodeGroupID = id, currencyInfos = { { spent = Spent[id] } } }
					end
				end
				return out
			end,
		}
		Worn = { [1] = 900100 }
		ns.RefreshWindow()
		local mid = names(f.mid)
		local at = 0
		for i, n in ipairs(mid) do
			at = n == "From Your Talents" and i or at
		end
		check("Weights: From Your Talents, then the class's specs, before the stats", at > 0 and table.concat({ mid[at + 1], mid[at + 2], mid[at + 3], mid[at + 4] }, ","), "Arms,Fury,Protection,From Your Gear")
		check("...a spec row shows its role", plain(rowWith(f.mid, "Protection").right.text), "Tank")
		check("no talent point yet: None Yet", plain(rowWith(f.mid, "From Your Talents").right.text), "None Yet")
		check("...and nothing in Weights is picked", rowWith(f.mid, "From Your Talents").entry.selected or rowWith(f.mid, "Fury").entry.selected, false)
		Spent = { [11650] = 5, [11657] = 21, [11670] = 0 }
		click(f.mid, "From Your Talents")
		check("From Your Talents: saved", ns.db.up.weights, "talents")
		check("...names the tree with the most points", plain(rowWith(f.mid, "From Your Talents").right.text), "Fury")
		check("...is the row picked, and From Your Gear is not", rowWith(f.mid, "From Your Talents").entry.selected == true and rowWith(f.mid, "From Your Gear").entry.selected == false, true)
		check("...a stat row shows its weight (Fury's hit 1.69)", plain(rowWith(f.mid, "Hit").right.text), "1.69")
		check("...and a stat Fury does not weigh shows nothing", plain(rowWith(f.mid, "Stamina").right.text), "")
		do
			local _, text = hover(rowWith(f.mid, "From Your Talents"))
			check("...its tooltip names the tree and its points", text:find("Your talents lead in Fury (21 points)", 1, true) ~= nil, true)
			_, text = hover(rowWith(f.mid, "Fury"))
			check("a spec's tooltip: its stats by worth, biggest first", text:find("Main-Hand Weapon DPS 12.59, Off-Hand Weapon DPS 2.66, Expertise 2.35, Critical Strike 2.26, Strength 2.2, Agility 1.7, Hit 1.69, Attack Power 1", 1, true) ~= nil, true)
			check("...where they come from", text:find("WoWSims' Pre-BiS Fury weights", 1, true) ~= nil and text:find("wowsims.com/forever", 1, true) ~= nil, true)
			check("...the hit cap", text:find("below the hit cap", 1, true) ~= nil, true)
			check("...what it does not count", text:find("Not counted: ", 1, true) ~= nil and text:find("haste", 1, true) ~= nil, true)
			check("...and that your talents lead there", text:find("Your talents lead here (21 points).", 1, true) ~= nil, true)
			_, text = hover(rowWith(f.mid, "Hit"))
			check("a stat's tooltip gives its worth to the spec", text:find("Fury: a point is worth 1.69 Attack Power.", 1, true) ~= nil, true)
		end
		-- Worn Helm: Strength 4 (8.8). Crit helm: 2% = 28 rating x 2.26 = 63.28, expertise 5 x 2.35 = 11.75 (0.65.0),
		-- its mp5, health per 5 and block value worth nothing to Fury.
		check("Fury scores by its weights (63.28 + 11.75 - 8.8 = +66)", plain(rowWith(f.right, "29 Test Helm Crit").right.text), "+66")
		check("...Stamina is worth nothing to it: the Stamina helm is no upgrade", rowWith(f.right, "30 Test Helm Two"), nil)
		check("...an item's tooltip says the unit", flat(rowWith(f.right, "29 Test Helm Crit").entry.lines):find("In points of Attack Power, by Fury's weights.", 1, true) ~= nil, true)
		local before = #Timers
		Spent[11670] = 31
		capture(function()
			FireEvent("TRAIT_CONFIG_UPDATED", 7)
		end)
		check("a talent change refreshes the tab", #Timers, before + 1)
		Timers[#Timers]()
		check("...and follows the new lead: Protection", plain(rowWith(f.mid, "From Your Talents").right.text), "Protection")
		check("...where Stamina counts: the Stamina helm is listed", rowWith(f.right, "30 Test Helm Two") ~= nil, true)

		click(f.mid, "Fury")
		check("a spec row picks that spec", ns.db.up.weights, "fury")
		check("...it is picked, and From Your Talents is not", rowWith(f.mid, "Fury").entry.selected == true and rowWith(f.mid, "From Your Talents").entry.selected == false, true)
		check("...whatever the talents lead", plain(rowWith(f.mid, "Hit").right.text), "1.69")
		-- Weapons: main hand 12.59, off hand 2.66 a point of DPS (Fury, dual wield).
		Worn[16], Worn[17] = 900103, 900104
		click(f.left, "Off Hand")
		check("off hand: weapon damage at the off hand's worth (26.4 + 6 x 2.66 = +42)", plain(rowWith(f.right, "29 Test One-Hander").right.text), "+42")
		click(f.left, "Main Hand")
		check("main hand: at the main hand's (26.4 + 75.54 - 73.95 = +28)", plain(rowWith(f.right, "29 Test One-Hander").right.text), "+28")
		check("...a two-hander against both hands, each at its own worth (169.9 - 73.95 = +96)", plain(rowWith(f.right, "29 Test Two-Hander").right.text), "+96")
		Worn[16], Worn[17] = 900020, nil
		ns.RefreshWindow()
		check("wearing a two-hander: Fury's two-hander weights (hit 5.17)", plain(rowWith(f.mid, "Hit").right.text), "5.17")
		do
			local _, text = hover(rowWith(f.mid, "Fury"))
			check("...and its tooltip says so", text:find("With a two-handed weapon", 1, true) ~= nil, true)
		end
		Worn[16] = nil
		click(f.left, "Head")

		-- Another class: a spec saved by an alt (the choices are account-wide) follows this one's talents.
		Class[1], Class[2], Class[3] = "Mage", "MAGE", 8
		Spent = { [11657] = 11 }
		ns.RefreshWindow()
		check("a mage sees its own specs", rowWith(f.mid, "Fire") ~= nil and rowWith(f.mid, "Arms") == nil, true)
		check("...a warrior's saved Fury counts as From Your Talents: Fire", plain(rowWith(f.mid, "From Your Talents").right.text) .. "|" .. tostring(rowWith(f.mid, "From Your Talents").entry.selected), "Fire|true")
		check("...the caster weights (hit 1.18)", plain(rowWith(f.mid, "Hit").right.text), "1.18")
		do
			local _, text = hover(rowWith(f.mid, "Fire"))
			check("...whose tooltip says WoWSims has no Mage weights", text:find("WoWSims has no Mage weights yet", 1, true) ~= nil, true)
		end
		Class[1], Class[2], Class[3] = "Druid", "DRUID", 11
		Spent = { [11657] = 20 }
		ns.RefreshWindow()
		check("a druid's Feral talents score as Feral Cat", plain(rowWith(f.mid, "From Your Talents").right.text), "Feral Cat")
		check("...with Feral Bear beside it", rowWith(f.mid, "Feral Bear") ~= nil, true)
		do
			local _, text = hover(rowWith(f.mid, "From Your Talents"))
			check("...and the tooltip points to it", text:find("Pick Feral Bear below", 1, true) ~= nil, true)
		end
		-- A shaman's Elemental weights: Fire at 0.31 of a point of spell damage, Frost nothing (4 + 0.31 x 20 = +10).
		Class[1], Class[2], Class[3] = "Shaman", "SHAMAN", 7
		Spent = { [11650] = 20 }
		ns.RefreshWindow()
		check("a shaman's Elemental talents", plain(rowWith(f.mid, "From Your Talents").right.text), "Elemental")
		check("...score one school's damage at its worth: 4 + 0.31 x 20 (+10)", plain(rowWith(f.right, "29 Test Helm Spell").right.text), "+10")
		do
			local text = flat(rowWith(f.right, "29 Test Helm Spell").entry.lines)
			check("...Frost not counted, by Elemental's spells", text:find("Frost Spell Damage: 30 (you have 0): not counted, Elemental's spells are not Frost", 1, true) ~= nil, true)
			local _, tip = hover(rowWith(f.mid, "Elemental"))
			check("...whose tooltip lists the schools and their worth", tip:find("Nature Spell Damage 0.69", 1, true) ~= nil and tip:find("only for Fire and Nature spells", 1, true) ~= nil, true)
		end
		Class[1], Class[2], Class[3] = "Warrior", "WARRIOR", 1

		-- Before the first point From Your Talents follows the gear; secrets and missing calls change nothing.
		ns.db.up.weights = "talents"
		Spent = {}
		ns.RefreshWindow()
		check("no points: From Your Talents stays picked", ns.db.up.weights .. "|" .. tostring(rowWith(f.mid, "From Your Talents").entry.selected), "talents|true")
		check("...and scores by the gear guess (Strength and Stamina ticked)", (rowWith(f.mid, "Strength").right.text or ""):find("common-icon-checkmark", 1, true) ~= nil, true)
		check("...so the Stamina helm is listed", rowWith(f.right, "30 Test Helm Two") ~= nil, true)
		do
			local _, text = hover(rowWith(f.mid, "From Your Talents"))
			check("...and the tooltip says why", text:find("No talent points spent yet", 1, true) ~= nil, true)
		end
		Spent = { [11657] = 21 }
		Config = nil
		ns.RefreshWindow()
		check("no active config: the spec group's combat config is read", plain(rowWith(f.mid, "From Your Talents").right.text), "Fury")
		Config = Secret()
		local ok = pcall(ns.RefreshWindow)
		check("a secret active config: the spec group's is read instead, no error", ok and plain(rowWith(f.mid, "From Your Talents").right.text), "Fury")
		Config = 7
		Spent = { [11657] = Secret() }
		ok = pcall(ns.RefreshWindow)
		check("...nor secret points", ok and plain(rowWith(f.mid, "From Your Talents").right.text), "None Yet")
		C_Traits = nil
		ok = pcall(ns.RefreshWindow)
		check("...nor a client without the talent calls", ok and plain(rowWith(f.mid, "From Your Talents").right.text), "None Yet")
		ns.db.up.weights = "nope"
		ns.RefreshWindow()
		check("a spec this build does not know is dropped", ns.db.up.weights, nil)
		ns.db.up.weights = "fury"
		click(f.mid, "Strength")
		check("ticking a stat leaves the weights", ns.db.up.weights == nil and ns.db.up.guess == false, true)
		ns.db.up.weights = "fury"
		click(f.mid, "From Your Gear")
		check("...and so does From Your Gear", ns.db.up.weights == nil and ns.db.up.guess == true, true)
		C_ClassTalents, C_Traits, C_SpecializationInfo = realCT, realT, realSI
		Worn = {}
		ns.RefreshWindow()
	end

	-- ------------------------------------------------------------ item tooltips: the swap's points (0.51.0)
	-- Owner: "when hovering gear to replace my gear, can we show the point value of the swap?" Any item tooltip
	-- (bags, quest rewards, vendors, chat links) says what the item adds or loses in its slot, as the tab scores it.
	do
		local bag = {}
		local function tip(id, shift)
			GameTooltip:SetOwner(bag)
			GameTooltip:Reset()
			ShiftDown = shift or false
			GameTooltip:SetItemByID(id)
			ShiftDown = false
			return GameTooltip.left, GameTooltip.right
		end
		local function swap(id, shift)
			local left, right = tip(id, shift)
			for i, l in ipairs(left) do
				if tostring(l):find("^Upgrades:") then
					return l, right[i], i, left
				end
			end
			return nil, nil, nil, left
		end
		Class[1], Class[2], Class[3] = "Warrior", "WARRIOR", 1
		Units.player.level = 30
		Worn = { [1] = 900100 } -- Worn Helm: 4 Strength, 3 Stamina
		ns.db.up.guess, ns.db.up.weights, ns.db.up.stats = false, nil, { str = true, sta = true }
		local l, r = swap(900001)
		check("tooltip: an upgrade's points over what you wear (10 + 5 - 7 = +8)", l, "Upgrades: +8 points")
		check("...scored on the stats you picked", r, "your stats")
		-- Still loading (0.58.1): its stats read empty then, and that score was kept for the session. Now no line until it
		-- has loaded (the next check, on the same item, needs its real score).
		do
			local real = Stats[900002]
			Stats[900002] = {}
			C_Item.IsItemDataCachedByID = function(id)
				return id ~= 900002
			end
			check("an item the game has not loaded yet: no line", (swap(900002)), nil)
			Stats[900002] = real
			C_Item.IsItemDataCachedByID = nil
		end
		check("...a better one (4 + 20 - 7 = +17)", (swap(900002)), "Upgrades: +17 points")
		check("...a worse one says what it loses (Intellect is not picked: -7)", (swap(900003)), "Upgrades: -7 points")
		check("...gear your class wears later says from when (plate at 40: 100 - 7)", (swap(900007)), "Upgrades: +93 points (level 40)")
		check("...not gear for another class (a mage's helm)", (swap(900005)), nil)
		check("...nor what you wear", (swap(900100)), nil)
		local saveStats = ns.db.up.stats
		ns.db.up.stats = {}
		check("...nor with no stat picked", (swap(900001)), nil)
		ns.db.up.stats = saveStats
		-- An item the data does not list: the game's instant info gives its slot and kind.
		ItemCache[900200] = { equip = "INVTYPE_HEAD", class = 4, sub = 3 }
		Stats[900200], Loaded[900200] = { ITEM_MOD_STRENGTH_SHORT = 12 }, true
		check("...an item the data does not list, from the game's info (12 - 7 = +5)", (swap(900200)), "Upgrades: +5 points")
		ItemCache[900201] = { equip = "INVTYPE_BAG", class = 1, sub = 0 }
		Loaded[900201] = true
		check("...nothing for a bag", (swap(900201)), nil)
		-- Shift: each stat's part.
		local _, _, at, left = swap(900002, true)
		local rest = table.concat(left, "\n", at + 1)
		check("Shift: what it is compared with", rest:find("Compared with Worn Helm.", 1, true) ~= nil, true)
		check("...and each stat's part", rest:find("Stamina: 20 (you have 3), +17", 1, true) ~= nil, true)
		check("...without Shift, one line", (function()
			local _, _, i, all = swap(900002)
			return #all == i or not tostring(all[i + 1]):find("Compared with", 1, true)
		end)(), true)
		-- Spec weights name the spec.
		ns.db.up.weights = "fury"
		local _, who = swap(900001)
		check("with spec weights the line names the spec", who, "Fury")
		ns.db.up.weights = nil
		-- Weapons: a one-hander goes where it gains most; a shield with a two-hander worn says why it cannot.
		Worn[16], Worn[17] = 900103, 900104 -- Old Axe (5 Strength), Old Shield (6 Stamina)
		check("a one-hander: main hand +7, off hand +6, so the main hand", (swap(900021)), "Upgrades: +7 points, main hand")
		Worn[16], Worn[17] = 900020, nil
		ItemCache[900202] = { equip = "INVTYPE_SHIELD", class = 4, sub = 6 }
		Stats[900202], Loaded[900202] = { ITEM_MOD_STAMINA_SHORT = 9 }, true
		check("a shield while you wear a two-hander", (swap(900202)), "Upgrades: you wear a two-handed weapon")
		Worn[16] = nil
		check("...and with a hand free it scores (9 - 0 = +9)", (swap(900202)), "Upgrades: +9 points")
		-- The option, and the General page's tooltip key.
		ns.db.upTip = false
		check("Show Upgrade Points On Tooltips off: no line", (swap(900001)), nil)
		ns.db.upTip = true
		-- Chance on hit (2026-12-17; owner: "we should try to account for proc on hit effects a little right?"): the data's
		-- proc[id] is what it gives on average over a fight, and it counts for a weapon you swing.
		ItemCache[900210] = { equip = "INVTYPE_WEAPON", class = 2, sub = 7 } -- one-handed swords
		ItemCache[900211] = { equip = "INVTYPE_WEAPON", class = 2, sub = 7 }
		ItemCache[900213] = { equip = "INVTYPE_WEAPON", class = 2, sub = 7 }
		ItemCache[900212] = { equip = "INVTYPE_2HWEAPON", class = 2, sub = 1 } -- a two-handed axe
		Stats[900210] = { ITEM_MOD_STRENGTH_SHORT = 5, ITEM_MOD_DAMAGE_PER_SECOND_SHORT = 10 }
		Stats[900211] = { ITEM_MOD_STRENGTH_SHORT = 5, ITEM_MOD_DAMAGE_PER_SECOND_SHORT = 10 } -- the same sword, no proc
		Stats[900213] = { ITEM_MOD_DAMAGE_PER_SECOND_SHORT = 10 }
		Stats[900212] = { ITEM_MOD_DAMAGE_PER_SECOND_SHORT = 20 }
		Loaded[900210], Loaded[900211], Loaded[900212], Loaded[900213] = true, true, true, true
		d.proc[900210] = "dps=2,ppm=1"
		d.proc[900213] = "str=40,critp=1,ppm=1"
		d.proc[900212] = "haste=5,ppm=1.8"
		Worn = { [1] = 900100 }
		ns.db.up.stats = { str = true, dps = true }
		check("chance on hit: 2 damage a second at 3/4 of a point of weapon DPS (5 + 50 + 0.75 x 2 x 5 = +63)", (swap(900210)), "Upgrades: +63 points, main hand")
		check("...the same sword without it (+55)", (swap(900211)), "Upgrades: +55 points, main hand")
		do
			local _, _, i, all = swap(900210, true)
			check("...Shift: what it does and its part", table.concat(all, "\n", i + 1):find("Chance On Hit: 2 damage a second, 1 proc a minute (you have none), +7.5", 1, true) ~= nil, true)
		end
		check("a buff's average stats count as those stats (50 + 40 Strength = +90; crit is not picked)", (swap(900213)), "Upgrades: +90 points, main hand")
		function UnitAttackPower()
			return 120, 20, 0
		end
		check("haste: 5% more swings of its 20 DPS and 140 attack power / 14 (100 + 0.05 x 30 x 5 = +108)", (swap(900212)), "Upgrades: +108 points")
		UnitAttackPower = nil
		Worn[16] = 900210
		check("the proc you wear counts too: the plain sword loses 7.5 in the main hand, so the off hand", (swap(900211)), "Upgrades: +55 points, off hand")
		-- Before you can dual wield (a warrior at 20) the off hand is no place for it (0.68.2).
		Units.player.level = 15
		check("...but not the off hand before you can dual wield: the main hand's loss", (swap(900211)), "Upgrades: -7.5 points, main hand")
		Units.player.level = 30
		-- A two-hander against two weapons: each stat's part adds up to the total, the off hand at its own worth (0.68.2).
		ItemCache[900214] = { equip = "INVTYPE_2HWEAPON", class = 2, sub = 1 }
		Stats[900214], Loaded[900214] = { ITEM_MOD_DAMAGE_PER_SECOND_SHORT = 20 }, true
		Worn[16], Worn[17] = 900211, 900021
		ns.db.up.weights = "fury"
		do
			local line, _, i, all = swap(900214, true)
			local parts, dps = 0, nil
			for k = i + 1, #all do
				local part = tostring(all[k]):match("%), ([%+%-][%d%.]+)$")
				parts = parts + (tonumber(part) or 0)
				dps = dps or (tostring(all[k]):find("Weapon Damage Per Second", 1, true) and all[k])
			end
			check("two hands: each one's damage a second", tostring(dps):find("(you have 10 and ", 1, true) ~= nil, true)
			check("two hands: the parts add up to the total", math.abs(parts - tonumber(line:match("([%+%-][%d%.]+) points"))) <= 1.5, true)
		end
		ns.db.up.weights = nil
		Worn[16], Worn[17] = nil, nil
		ns.db.up.stats = { str = true }
		check("not counted without Weapon Damage Per Second (+5)", (swap(900210)), "Upgrades: +5 points, main hand")
		do
			local _, _, i, all = swap(900210, true)
			check("...and the line says so", table.concat(all, "\n", i + 1):find("Chance On Hit: 2 damage a second, 1 proc a minute (you have none): not counted without Weapon Damage Per Second", 1, true) ~= nil, true)
		end
		-- Fury: the proc at 3/4 of main-hand weapon DPS (12.59), in either hand.
		ns.db.up.weights = "fury"
		check("Fury: 11 + 125.9 + 0.75 x 2 x 12.59 = +156", (swap(900210)), "Upgrades: +156 points, main hand")
		Worn[16] = 900211
		check("...in the off hand not cut to the off hand's 2.66 (11 + 26.6 + 18.9 = +56; the main hand gains only the proc)", (swap(900210)), "Upgrades: +56 points, off hand")
		Worn[16] = nil
		-- A caster does not swing it.
		Class[1], Class[2], Class[3] = "Mage", "MAGE", 8
		ns.db.up.weights = "fire"
		do
			local _, _, i, all = swap(900210, true)
			check("a caster's weights: not counted", table.concat(all, "\n", (i or 0) + 1):find("not counted, Fire does not fight with this hand", 1, true) ~= nil, true)
		end
		Class[1], Class[2], Class[3] = "Warrior", "WARRIOR", 1
		ns.db.up.weights = nil

		-- Mana per 5 from the data ("mp5" ends in a digit, which the reader could not match until 0.70.0).
		ItemCache[900220] = { equip = "INVTYPE_WRIST", class = 4, sub = 1 }
		Stats[900220], Loaded[900220] = {}, true
		d.equip[900220] = "mp5=5"
		Worn = {}
		ns.db.up.stats = { mp5 = true }
		check("an on-equip mana per 5 from the data counts (5 x 2 = +10)", (swap(900220)), "Upgrades: +10 points")

		-- ------------------------------------------------------------ set bonuses (0.70.0)
		-- Owner, 2026-12-24: "in the gear compare score, it doesnt know about set bonus breaking like taking off my 3
		-- piece elements set for jumanza grips for healing".
		local function piece(id, equip, stats, sub)
			ItemCache[id] = { equip = equip, class = 4, sub = sub or 1 }
			Stats[id], Loaded[id] = stats, true
		end
		local HEAL, HIT, CRIT = "ITEM_MOD_SPELL_HEALING_DONE_SHORT", "ITEM_MOD_HIT_RATING_SHORT", "ITEM_MOD_CRIT_RATING_SHORT"
		piece(900301, "INVTYPE_HAND", { [HEAL] = 5 }) -- the set's gloves
		piece(900302, "INVTYPE_WAIST", { [HEAL] = 5 })
		piece(900303, "INVTYPE_WRIST", { [HEAL] = 5 })
		piece(900304, "INVTYPE_FEET", { [HEAL] = 5 })
		piece(900310, "INVTYPE_HAND", { [HEAL] = 20 }) -- the grips: 15 better alone
		piece(900311, "INVTYPE_HAND", { [HEAL] = 30 })
		piece(900312, "INVTYPE_HAND", { [HEAL] = 9 }) -- other gloves of the set
		piece(900313, "INVTYPE_FEET", { [HEAL] = 6 })
		d.sets = { [7] = { "Test Elements", "900301,900302,900303,900304,900312", "2;;+8 All Resistances.", "3;sd=18,heal=18;Increases damage and healing by up to 18.", "4;mp5=8;Restores 8 mana per 5 sec." } }
		-- The lines under the headline, up to the next feature's.
		local function under(id, shift)
			local _, _, i, all = swap(id, shift)
			local out = {}
			for k = (i or #all) + 1, #all do
				if not tostring(all[k]):find("^  ") then
					break
				end
				out[#out + 1] = all[k]:sub(3)
			end
			return table.concat(out, "\n")
		end
		ns.db.up.stats = { heal = true }
		Worn = { [10] = 900301, [6] = 900302, [9] = 900303 }
		check("breaking a 3-piece bonus costs its 18 (20 - 5 - 18 = -3)", (swap(900310)), "Upgrades: -3 points")
		check("...and the tooltip says so without Shift", under(900310), "Loses Test Elements 3-piece bonus: -18, included")
		do
			local text = under(900310, true)
			check("...Shift says what the bonus is", text:find("3 pieces: Increases damage and healing by up to 18.", 1, true) ~= nil, true)
			check("...and the stat's own part leaves it out", text:find("Healing: 20 (you have 5), +15", 1, true) ~= nil, true)
		end
		check("gloves good enough still win (30 - 5 - 18 = +7)", (swap(900311)), "Upgrades: +7 points")
		check("another piece of the same set keeps the bonus (9 - 5 = +4)", (swap(900312)), "Upgrades: +4 points")
		check("...with no set line", under(900312), "")
		-- The tab lists and counts by the same score.
		ns.db.up.slot = "hands"
		add(900310, "3Test Grips", "29;;10;401;0;;", "-wGrips")
		add(900311, "3Test Better Grips", "29;;10;401;0;;", "-wBetterGrips")
		add(900312, "3Test Set Gloves", "29;;10;401;0;;", "-wSetGloves")
		do -- (a new info table: the tab indexes it again)
			local copy = {}
			for id, info in pairs(d.info) do
				copy[id] = info
			end
			d.info = copy
		end
		ns.RefreshWindow()
		check("the tab leaves out gloves that lose more than they give", rowWith(f.right, "29 Test Grips"), nil)
		check("...and lists the better pair at its real gain", plain(rowWith(f.right, "29 Test Better Grips").right.text), "+7")
		check("...beside another piece of the set, which keeps the bonus", plain(rowWith(f.right, "29 Test Set Gloves").right.text), "+4")
		check("...the slot counts those two", plain(rowWith(f.left, "Hands").right.text), "2")
		do
			local text = flat(rowWith(f.right, "29 Test Better Grips").entry.lines)
			check("...its tooltip names the bonus lost", text:find("Loses Test Elements 3-piece bonus: -18, included\n3 pieces: Increases damage and healing by up to 18.", 1, true) ~= nil, true)
		end
		-- Gaining one: two pieces on, the third in hand.
		Worn = { [10] = 900301, [6] = 900302 }
		check("the third piece brings the bonus (5 + 18 = +23)", (swap(900303)), "Upgrades: +23 points")
		check("...and says so", under(900303), "Adds Test Elements 3-piece bonus: +18, included")
		check("a bonus that is no stat: said, not counted (20 - 5 = +15)", (swap(900310)) .. "|" .. under(900310), "Upgrades: +15 points|Loses Test Elements 2-piece bonus: not counted")
		-- A bonus your stats do not count: mana per 5 for Healing alone.
		Worn = { [10] = 900301, [6] = 900302, [9] = 900303, [8] = 900304 }
		check("a bonus in a stat you did not pick: no points", (swap(900313)) .. "|" .. under(900313), "Upgrades: +1 points|Loses Test Elements 4-piece bonus: no points")
		ns.db.up.stats = { heal = true, mp5 = true }
		check("...picked, its 8 mana per 5 count (6 - 5 - 16 = -15)", (swap(900313)), "Upgrades: -15 points")
		-- Rings: the one to replace is the one whose place gains the most, its set bonus counted.
		piece(900320, "INVTYPE_FINGER", { [HEAL] = 3 }, 0) -- the weaker ring, but half of a set
		piece(900321, "INVTYPE_NECK", { [HEAL] = 3 }, 0)
		piece(900322, "INVTYPE_FINGER", { [HEAL] = 8 }, 0)
		piece(900323, "INVTYPE_FINGER", { [HEAL] = 12 }, 0)
		d.sets = { [8] = { "Test Pair", "900320,900321", "2;heal=20;+20." } }
		ns.db.up.stats = { heal = true }
		Worn = { [11] = 900320, [2] = 900321, [12] = 900322 }
		check("two rings: the set's weaker one stays, the other goes (12 - 8 = +4)", (swap(900323)) .. "|" .. under(900323), "Upgrades: +4 points|")
		piece(900324, "INVTYPE_FINGER", { [HEAL] = 4 }, 0)
		d.sets = { [8] = { "Test Pair", "900320,900324", "2;heal=20;+20." } }
		Worn = { [11] = 900320, [12] = 900322 }
		check("...the ring that completes the pair goes beside its other half, not over it (4 - 8 + 20 = +16)", (swap(900324)) .. "|" .. under(900324), "Upgrades: +16 points|Adds Test Pair 2-piece bonus: +20, included")
		-- A two-hander takes both hands: a pair of weapons loses its bonus.
		ItemCache[900330] = { equip = "INVTYPE_WEAPONMAINHAND", class = 2, sub = 7 }
		ItemCache[900331] = { equip = "INVTYPE_WEAPONOFFHAND", class = 2, sub = 7 }
		ItemCache[900332] = { equip = "INVTYPE_2HWEAPON", class = 2, sub = 1 }
		Stats[900330], Loaded[900330] = { ITEM_MOD_STRENGTH_SHORT = 4 }, true
		Stats[900331], Loaded[900331] = { ITEM_MOD_STRENGTH_SHORT = 5 }, true
		Stats[900332], Loaded[900332] = { ITEM_MOD_STRENGTH_SHORT = 40 }, true
		d.sets = { [9] = { "Test Arms", "900330,900331", "2;ap=50;+50 Attack Power." } }
		ns.db.up.stats = { str = true, ap = true }
		Worn = { [16] = 900330, [17] = 900331 }
		check("a two-hander over a set's two weapons (40 - 9 - 25 = +6)", (swap(900332)) .. "|" .. under(900332), "Upgrades: +6 points|Loses Test Arms 2-piece bonus: -25, included")
		d.sets = { [9] = { "Test Arms", "900331,900302", "2;ap=50;+50 Attack Power." } }
		Worn = { [16] = 900330, [17] = 900331, [6] = 900302 }
		check("...and the bonus only its off hand held (+6)", (swap(900332)) .. "|" .. under(900332), "Upgrades: +6 points|Loses Test Arms 2-piece bonus: -25, included")
		-- Hit under the cap: a lost hit bonus makes room for the new item's hit.
		piece(900340, "INVTYPE_HAND", { [CRIT] = 1 })
		piece(900341, "INVTYPE_WAIST", {})
		piece(900342, "INVTYPE_HAND", { [HIT] = 30 })
		d.sets = { [10] = { "Test Hit", "900340,900341", "2;hitp=2;Improves your chance to hit by 2.0%." } }
		ns.db.up.stats = { hit = true }
		Worn = { [10] = 900340, [6] = 900341 }
		CR_HIT_MELEE = 6
		function GetCombatRatingBonus()
			return 0
		end
		function GetCombatRating()
			return 0
		end
		function GetHitModifier()
			return 8 -- at the cap, 2% of it the set's
		end
		check("at the cap, 30 hit for a lost 2%: 20 count and 20 go (+0; without the cap 30 for 20, +15)", (swap(900342)) .. "|" .. under(900342), "Upgrades: +0 points (+15 without the hit cap)|Loses Test Hit 2-piece bonus: -30, included")
		GetHitModifier, GetCombatRatingBonus, GetCombatRating, CR_HIT_MELEE = nil, nil, nil, nil
		check("...the game cannot say: your gear's and set's hit stand in, all 30 count (45 - 30 = +15)", (swap(900342)), "Upgrades: +15 points")
		-- One bonus that gives crit for melee and for spells counts once.
		piece(900350, "INVTYPE_HAND", {})
		piece(900351, "INVTYPE_WAIST", {})
		piece(900352, "INVTYPE_HAND", { [CRIT] = 20 })
		d.sets = { [11] = { "Test Crit", "900350,900351", "2;critp=1;Melee crit.", "2;critp=1;Spell crit." } }
		ns.db.up.stats = { crit = true }
		Worn = { [10] = 900350, [6] = 900351 }
		check("crit for melee and for spells in one bonus counts once (20 - 14 = +6)", (swap(900352)), "Upgrades: +6 points")
		-- The owner's case on the real set data: a Restoration Shaman's three pieces of The Elements (item stats made up).
		piece(16672, "INVTYPE_HAND", { [HEAL] = 4 })
		piece(16673, "INVTYPE_WAIST", {})
		piece(16671, "INVTYPE_WRIST", {})
		piece(18083, "INVTYPE_HAND", { [HEAL] = 15 }) -- Jumanza Grips
		d.sets = realSets
		Class[1], Class[2], Class[3] = "Shaman", "SHAMAN", 7
		ns.db.up.weights = "restoshaman"
		Worn = { [10] = 16672, [6] = 16673, [9] = 16671 }
		check("The Elements at 3 pieces against Jumanza Grips (15 - 4 - 18 = -7)", (swap(18083)) .. "|" .. under(18083), "Upgrades: -7 points|Loses The Elements 3-piece bonus: -18, included")
		-- Trading it for its upgrade: the third piece of The Five Thunders in, the third of The Elements out.
		piece(227005, "INVTYPE_HAND", { [HEAL] = 20 })
		piece(227001, "INVTYPE_CHEST", {})
		piece(227006, "INVTYPE_FEET", {})
		Worn = { [10] = 16672, [6] = 16673, [9] = 16671, [5] = 227001, [8] = 227006 }
		check("a piece of The Five Thunders over one of The Elements: one bonus for the other (20 - 4 - 18 + 0.5 x 8 = +2)", (swap(227005)) .. "|" .. under(227005), "Upgrades: +2 points|Loses The Elements 3-piece bonus: -18, included\nAdds The Five Thunders 3-piece bonus: +4, included")
		Class[1], Class[2], Class[3] = "Warrior", "WARRIOR", 1
		ns.db.up.weights = nil
		Worn = { [10] = 900350, [6] = 900351 }
		-- ------------------------------------------------------------ weapon speed for Enhancement (0.72.0)
		-- Owner, 2026-12-30: "doesnt take into account any value for slow attack speed for my enhance shaman". Two maces of
		-- 50 damage a second, 3.8 and 2.8 speed. Stormstrike alone: 50 / 8 more damage a second, x 14.44 / 2.03 = 44.5;
		-- with Windfury rank 4: (50 + 0.4 x (50 + 333 / 14)) / 8 = 9.94, x 14.44 / 2.03 = 70.7.
		do
			local realSpeed, realBook, realAP, Known = d.speed, C_SpellBook, UnitAttackPower, {}
			local function mace(id)
				ItemCache[id] = { equip = "INVTYPE_WEAPON", class = 2, sub = 4 }
				Stats[id], Loaded[id] = { ITEM_MOD_DAMAGE_PER_SECOND_SHORT = 50 }, true
			end
			mace(900400)
			mace(900401)
			mace(900402)
			d.speed = { ["3.8"] = "900400", ["2.8"] = "900401" }
			C_SpellBook = { IsSpellKnown = function(id)
				return Known[id] == true
			end }
			function UnitAttackPower()
				return 0, 0, 0
			end
			Class[1], Class[2], Class[3] = "Shaman", "SHAMAN", 7
			ns.db.up.weights = "enhancement"
			Worn = { [16] = 900401 }
			local function all(id)
				local _, _, i, lines = swap(id, true)
				return table.concat(lines, "\n", (i or 0) + 1)
			end
			check("before Stormstrike speed is worth nothing", (swap(900400)), "Upgrades: +0 points, main hand")
			check("...and Shift says when it counts", all(900400):find("Weapon Speed: 3.8 (you have 2.8): counts once you know Stormstrike", 1, true) ~= nil, true)
			Known[17364] = true
			check("Stormstrike: 1 second slower at the same damage a second (+44)", (swap(900400)), "Upgrades: +44 points, main hand")
			Known[16362] = true
			check("...with Windfury Weapon (+71)", (swap(900400)), "Upgrades: +71 points, main hand")
			check("...and Shift gives its part", all(900400):find("Weapon Speed: 3.8 (you have 2.8), +71", 1, true) ~= nil, true)
			Worn = { [16] = 900400 }
			check("...a faster weapon loses it (-71)", (swap(900401)), "Upgrades: -71 points, main hand")
			C_SpellBook.IsSpellKnown = function()
				return Secret()
			end
			check("a secret answer counts as not known", (swap(900401)), "Upgrades: +0 points, main hand")
			C_SpellBook.IsSpellKnown = function(id)
				return Known[id] == true
			end
			ns.db.up.weights = "elemental"
			check("Elemental does not care", (swap(900401)), "Upgrades: +0 points, main hand")
			check("...and says nothing of speed", all(900401):find("Weapon Speed", 1, true), nil)
			-- A weapon in neither table: the game's tooltip has it.
			ns.db.up.weights = "enhancement"
			Worn = { [16] = 900401 }
			local realInfo = C_TooltipInfo.GetInventoryItem
			C_TooltipInfo.GetInventoryItem = function()
				return { lines = { { leftText = "100 - 180 Damage", rightText = "Speed 2.80" } } }
			end
			Worn = { [16] = 900402 }
			check("a speed only the tooltip knows is read there (+71)", (swap(900400)), "Upgrades: +71 points, main hand")
			C_TooltipInfo.GetInventoryItem = realInfo
			check("the data has Forever's speeds: The Unstoppable Force 3.6 (Classic 3.8), what the weights were measured with", ("," .. realSpeed["3.6"] .. ","):find(",19323,", 1, true) ~= nil and ("," .. realSpeed["3.8"] .. ","):find(",19323,", 1, true) == nil, true)
			check("...and Classic's where the client's table has none: Sulfuras 3.7", ("," .. realSpeed["3.7"] .. ","):find(",17182,", 1, true) ~= nil, true)
			d.speed, C_SpellBook, UnitAttackPower = realSpeed, realBook, realAP
			Class[1], Class[2], Class[3] = "Warrior", "WARRIOR", 1
			ns.db.up.weights = nil
			Worn = { [10] = 900350, [6] = 900351 }
		end
		-- Sets the data has no bonuses for, and pieces only the game puts in a set.
		d.sets = { [12] = { "", "900350,900351" } }
		C_Item.GetItemSetInfo = function(id)
			return id == 12 and "Test Thunders" or nil
		end
		check("a set with no known bonuses says so", under(900352), "Test Thunders, 2 to 1 pieces: its set bonuses are not known, so not counted")
		d.sets = { [13] = { "Test Game Set", "900350", "2;critp=1;Crit." } }
		do
			local real, sid = C_Item.GetItemInfo, 13
			C_Item.GetItemInfo = function(id)
				if id == 900351 then
					return "Item 900351", link(900351), 2, 12, 1, "", "", 1, "INVTYPE_WAIST", 1, 0, 4, 1, 0, 0, sid
				end
				return real(id)
			end
			check("a piece only the game knows as one counts (20 - 14 = +6)", (swap(900352)), "Upgrades: +6 points")
			sid = Secret()
			d.sets = { [13] = { "Test Game Set", "900350", "2;critp=1;Crit." } }
			check("...a secret set id is no set (+20)", (swap(900352)), "Upgrades: +20 points")
			C_Item.GetItemInfo = real
		end
		C_Item.GetItemSetInfo = nil
		d.sets = nil
		check("without set data the score is the items' own", (swap(900352)), "Upgrades: +20 points")
		d.sets = {}
		ns.db.up.slot = "head"
		Worn = {}
	end

	-- ------------------------------------------------------------ level 1, the cap, errors and secrets
	Units.player.level = Secret()
	local ok = pcall(ns.RefreshWindow)
	check("a secret level does not error (it counts as level 1)", ok, true)
	check("...a band at level 1 reads 1-4, not past it", plain(rowWith(f.mid, "Next 3 Levels").right.text) .. "|" .. plain(rowWith(f.mid, "Your Level").right.text), "1-4|1")
	check("...and points to the band that has items", f.empty.text, "Nothing for your class at levels 1-4. Any Level has 16: pick it under Levels.")
	Units.player.level = 60
	ns.RefreshWindow()
	check("at the cap a band stops at 60", plain(rowWith(f.mid, "Next 10 Levels").right.text), "55-60")
	Units.player.level = 30
	Worn = { [1] = 900100 }
	local realLink = GetInventoryItemLink
	function GetInventoryItemLink()
		return Secret()
	end
	ok = pcall(ns.RefreshWindow)
	check("a secret worn link does not error", ok, true)
	GetInventoryItemLink = realLink
	local saved = ns.TabData.upgrades
	ns.TabData.upgrades = nil
	local a, b, c, e = ns.RefreshUpgrades(f, nil)
	check("without data the tab says so", e, "No upgrade data in this build.")
	ns.TabData.upgrades = saved
	d.items, d.info, d.src, d.equip, d.proc, d.sets = realItems, realInfo, realSrc, realEquip, realProc, realSets

	-- ------------------------------------------------------------ off
	capture(function()
		SlashCmdList.KROOLWORLDFOREVER("lootbrowser off")
	end)
	before = #Timers
	capture(function()
		FireEvent("GET_ITEM_INFO_RECEIVED", 900008, true)
		FireEvent("PLAYER_EQUIPMENT_CHANGED", 1)
	end)
	check("/kw lootbrowser off: the tab's events do nothing", #Timers, before)
	capture(function()
		SlashCmdList.KROOLWORLDFOREVER("lootbrowser on")
	end)
	f:Hide()
	ns.db.tab = nil
	ns.db.world = realWorld
end
