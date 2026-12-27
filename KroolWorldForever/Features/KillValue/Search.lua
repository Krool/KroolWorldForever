-- Kill Value's drop search (owner 2026-12-07: AtlasLoot's use, "what drops where, what a boss drops",
-- without its browser). Three kinds of result in the hub's search box (Core/Search.lua), or from
-- /fkv search <text>:
--   an item   -> the creatures that drop it, best chance first, then (QuestieDB) the objects and
--                items that hold it and the vendors that sell it
--   a creature -> its loot, best chance first (the boss view), with level, rank and zone
--   a zone    -> its bosses, rare elites and rares (QuestieDB's zone for each), each opening its loot
-- The numbers are Kill Value's baseline (Data.lua, classic 1.12 loot): Forever may differ, and the
-- pages say so. Chances are per kill and count the average stack, as the tooltip's values do.
-- The loot the player has seen (ns.db.learned, 0.40.1) is indexed beside it: a creature or item
-- the baseline lacks is found, and a row you have kills for uses the tooltip's blend
-- (FKV.DropEstimate) and says "seen by you". The learned part is rebuilt when FKV.learnedRev moves.
--
-- Names and places come from QuestieDB when it is installed (the way Skill-Up's Sellers.lua reads
-- it). Without it items are found by the client's own names, creatures cannot be named, and the
-- page says what is missing.
--
-- Indexes are built on the first search, never at load: one pass over the loot strings (compact
-- numbers only), then names. A reference pool used by many creatures is a world drop: the page
-- shows the best few and counts the rest.

local _, root = ...
local ns = root.Feature("killvalue")

ns.searchWhat = "where items drop and what creatures drop (classic data and your loot)"

local DIM, GOLD, WHITE = "|cff8c8c8c", "|cffffd100", "|cffffffff"
local QUALITY = { [0] = "|cff9d9d9d", "|cffffffff", "|cff1eff00", "|cff0070dd", "|cffa335ee", "|cffff8000", "|cffe6cc80" }
local RANK_NAME = { [1] = "Elite", [2] = "Rare Elite", [3] = "Boss", [4] = "Rare" }
local RANK_COLOR = { [1] = "|cffffffff", [2] = "|cffc0c0ff", [3] = "|cffff6060", [4] = "|cff80c0ff" }
local ZONE_RANKS = { 3, 2, 4 } -- the zone page's groups, in order
local ZONE_HEAD = { [3] = "Bosses", [2] = "Rare elites", [4] = "Rares" }
local ICON_CREATURE = "Interface\\Icons\\INV_Misc_Bone_HumanSkull_01"
local ICON_ZONE = "Interface\\Icons\\INV_Misc_Map_01"
local UNKNOWN_ICON = 134400
local LIMIT = 200 -- results handed to the list
local WORLD = 40 -- an item whose pools reach more creatures than this is a world drop
local WORLD_SHOW = 5 -- creatures shown for the world pools
local ROW_CAP = 40 -- creature rows on an item page
local LOOT_CAP = 60 -- item rows on a creature page
local ZONE_CAP = 80 -- creature rows on a zone page
local VENDOR_CAP = 10
local OTHER_CAP = 10
local RETRY = 60 -- seconds before names the client lacked are asked for again
local NEED_QUESTIE = "Install QuestieDB for creature names and zones."

local function Secret(v)
	return issecretvalue ~= nil and issecretvalue(v) and true or false
end

local function Num(v)
	return type(v) == "number" and not Secret(v) and v == v and v or nil
end

local function Text(v)
	return type(v) == "string" and not Secret(v) and v ~= "" and v or nil
end

local function Now()
	return GetTime and GetTime() or 0
end

-- QuestieDB's library (Core/QuestieDB.lua), or nil when it is not installed (or is a version
-- without the item and creature tables).
local function Lib()
	local lib = root.QuestieDB()
	if not lib or type(lib.Item) ~= "table" or type(lib.Npc) ~= "table" then
		return nil
	end
	if type(lib.Item.name) ~= "function" or type(lib.Npc.name) ~= "function" then
		return nil
	end
	return lib
end

local function Read(fn, id)
	if type(fn) ~= "function" then
		return nil
	end
	local ok, v = pcall(fn, id)
	return ok and v or nil
end

-- ------------------------------------------------------------------ the index

local built
local direct -- item -> { npc, qty, npc, qty, ... }
local viaRef -- item -> { refId, qty, refId, qty, ... }
local refUsers -- refId -> { npc, times, npc, times, ... }
local added = {} -- item -> { npc, ... }: Forever's new drops (Added.lua), no chance known (0.61.0)
local level, rank = {}, {} -- npc -> level, rank (from the info segment)
local items -- { item, ... } every item with a drop source
local itemName, itemHay = {}, {}
local creatures -- { npc, ... }
local creatureName, creatureHay = {}, {}
local zones, zoneName, zoneHay, zoneNpcs = {}, {}, {}, {} -- zones: { area, ... }
local namesAt, unnamed = nil, 0
local waiting = {} -- items asked of the server for their name
local baseItems, baseItemSet, baseCreatures, baseCreatureSet -- the baseline's lists, before learned ones
local lrnItem, lrnNpc = {}, {} -- item -> { npc, ... } and npc -> learned record, from ns.db.learned
local learnedAt, newLearned = nil, false -- FKV.learnedRev the learned index was built at
local creatureTried, fromLearned = {}, {} -- creatures QuestieDB was asked for; names taken from the record

local function Push(t, k, a, b)
	local list = t[k]
	if not list then
		list = {}
		t[k] = list
	end
	list[#list + 1] = a
	list[#list + 1] = b
end

local builds = 0 -- index and name passes, for the tests (ns.SearchBuilds)

local function BuildIndex()
	built = true
	builds = builds + 1
	direct, viaRef, refUsers, items, creatures, added = {}, {}, {}, {}, {}, {}
	for npc, s in pairs(ns.ADDED or {}) do
		if type(npc) == "number" and type(s) == "string" then
			for id in s:gmatch("%d+") do
				local list = added[tonumber(id)] or {}
				list[#list + 1] = npc
				added[tonumber(id)] = list
			end
		end
	end
	local D = ns.Data
	if not D then
		return
	end
	for refId, s in pairs(D.ref or {}) do
		if type(s) == "string" then
			for id, q in s:gmatch("(%d+):([%d%.e%-]+)") do
				Push(viaRef, tonumber(id), refId, tonumber(q))
			end
		end
	end
	for npc, s in pairs(D.mob or {}) do
		if type(s) == "string" then
			local drops, refs = s:match("^[^|]*|([^|]*)|([^|]*)|")
			for id, q in (drops or ""):gmatch("(%d+):([%d%.e%-]+)") do
				Push(direct, tonumber(id), npc, tonumber(q))
			end
			for id, t in (refs or ""):gmatch("(%d+):([%d%.e%-]+)") do
				Push(refUsers, tonumber(id), npc, tonumber(t))
			end
			local lvl, rk = s:match("|(%d+):(%d+):%d+$")
			level[npc], rank[npc] = tonumber(lvl), tonumber(rk)
			creatures[#creatures + 1] = npc
		end
	end
	-- Forever's own creatures (Added.lua names them; classic has no record): searchable too (0.63.1).
	for npc in pairs(ns.ADDED or {}) do
		if type(npc) == "number" and not (D.mob and D.mob[npc]) then
			creatures[#creatures + 1] = npc
		end
	end
	local seen = {}
	for item in pairs(direct) do
		seen[item] = true
	end
	for item in pairs(added) do
		seen[item] = true
	end
	for item, list in pairs(viaRef) do
		for i = 1, #list, 2 do
			if refUsers[list[i]] then
				seen[item] = true
				break
			end
		end
	end
	for item in pairs(seen) do
		items[#items + 1] = item
	end
	table.sort(items)
	table.sort(creatures)
end

-- The player's own loot beside the baseline: every learned creature and item joins the lists the
-- search scans. Cheap (one pass over ns.db.learned), so it reruns whenever FKV.learnedRev moved.
local function MergeLearned()
	local FKV = ns.FKV
	learnedAt, newLearned = FKV and FKV.learnedRev, true
	baseItems = baseItems or items
	baseCreatures = baseCreatures or creatures
	if not baseItemSet then
		baseItemSet, baseCreatureSet = {}, {}
		for _, id in ipairs(baseItems) do
			baseItemSet[id] = true
		end
		for _, id in ipairs(baseCreatures) do
			baseCreatureSet[id] = true
		end
	end
	lrnItem, lrnNpc = {}, {}
	local newItems, newCreatures = {}, {}
	for npc, rec in pairs(ns.db and ns.db.learned or {}) do
		if type(npc) == "number" and type(rec) == "table" and Num(rec.n) and rec.n > 0 and type(rec.items) == "table" then
			lrnNpc[npc] = rec
			if not baseCreatureSet[npc] then
				newCreatures[#newCreatures + 1] = npc
			end
			for id, q in pairs(rec.items) do
				if type(id) == "number" and Num(q) and q > 0 then
					local list = lrnItem[id]
					if not list then
						list = {}
						lrnItem[id] = list
						if not baseItemSet[id] then
							newItems[#newItems + 1] = id
						end
					end
					list[#list + 1] = npc
				end
			end
		end
	end
	items, creatures = {}, {}
	for _, id in ipairs(baseItems) do
		items[#items + 1] = id
	end
	for _, id in ipairs(newItems) do
		items[#items + 1] = id
	end
	for _, id in ipairs(baseCreatures) do
		creatures[#creatures + 1] = id
	end
	for _, id in ipairs(newCreatures) do
		creatures[#creatures + 1] = id
	end
	table.sort(items)
	table.sort(creatures)
end

local function ItemIcon(item)
	local ok, file = pcall(function()
		return C_Item and C_Item.GetItemIconByID and C_Item.GetItemIconByID(item)
	end)
	if ok and file ~= nil and not Secret(file) and (type(file) == "number" or type(file) == "string") then
		return file
	end
	return UNKNOWN_ICON
end

-- The name QuestieDB, else the client, gives an item (the client may not have loaded it).
local function NameOf(item)
	local lib = Lib()
	if lib then
		local n = Text(Read(lib.Item.name, item))
		if n then
			return n
		end
	end
	if C_Item and C_Item.GetItemNameByID then
		return Text(Read(C_Item.GetItemNameByID, item))
	end
	return nil
end

-- As NameOf, and asks the server once for an item nobody names (the page redraws on arrival).
local function ItemName(item)
	local n = NameOf(item)
	if n then
		return n
	end
	if not waiting[item] and C_Item and C_Item.RequestLoadItemDataByID then
		waiting[item] = true
		pcall(C_Item.RequestLoadItemDataByID, item)
	end
	return nil
end

local function BuildZones()
	zones, zoneName, zoneHay, zoneNpcs = {}, {}, {}, {}
	local api = root.Map and root.Map.API()
	local lib = Lib()
	if not (lib and api and type(api.GetAreaInfo) == "function" and type(lib.Npc.zoneID) == "function") then
		return
	end
	for _, npc in ipairs(creatures) do
		local rk = rank[npc]
		if rk == 2 or rk == 3 or rk == 4 then
			local area = Num(Read(lib.Npc.zoneID, npc))
			if area and area > 0 then
				if zoneName[area] == nil then
					local n = Text(Read(api.GetAreaInfo, area))
					zoneName[area] = n or false
					if n then
						zoneHay[area] = root.Lower(n)
						zones[#zones + 1] = area
						zoneNpcs[area] = {}
					end
				end
				if zoneName[area] then
					local list = zoneNpcs[area]
					list[#list + 1] = npc
				end
			end
		end
	end
	table.sort(zones)
end

-- Names, once; the ones the client lacked are tried again after a minute.
local function BuildNames()
	local fresh = namesAt == nil
	local lib = Lib()
	unnamed = 0
	for _, item in ipairs(items) do
		if not itemHay[item] then
			local n = NameOf(item)
			if n then
				itemName[item], itemHay[item] = n, root.Lower(n)
			else
				unnamed = unnamed + 1
			end
		end
	end
	if lib then
		for _, npc in ipairs(creatures) do
			if not creatureTried[npc] then
				creatureTried[npc] = true
				local n = Text(Read(lib.Npc.name, npc))
				if n then
					creatureName[npc], creatureHay[npc], fromLearned[npc] = n, root.Lower(n), nil
				end
			end
		end
		if fresh then
			BuildZones()
		end
	end
	-- a creature QuestieDB cannot name (Forever added it) goes by the name its tooltip showed
	for npc, rec in pairs(lrnNpc) do
		local n = Text(rec.name)
		if n and (creatureName[npc] == nil or fromLearned[npc]) then
			creatureName[npc], creatureHay[npc], fromLearned[npc] = n, root.Lower(n), true
		end
	end
	-- ...and one neither knows by the name Added.lua gives it (from AllTheThings)
	for npc, n in pairs(ns.ADDED_NAMES or {}) do
		n = Text(n)
		if n and creatureName[npc] == nil then
			creatureName[npc], creatureHay[npc] = n, root.Lower(n)
		end
	end
	newLearned = false
	namesAt = Now()
end

local function Ready()
	if not built then
		BuildIndex()
		learnedAt = nil
	end
	local rev = ns.FKV and ns.FKV.learnedRev
	if learnedAt == nil or learnedAt ~= rev then
		MergeLearned()
	end
	if namesAt == nil or newLearned or (unnamed > 0 and Now() - namesAt >= RETRY) then
		BuildNames()
	end
end

-- ------------------------------------------------------------------ text

local function Quality(item)
	local meta = ns.Data and ns.Data.meta and Num(ns.Data.meta[item])
	return meta and math.floor(meta / 16) or 1
end

local function Colored(item, name)
	return (QUALITY[Quality(item)] or WHITE) .. name .. "|r"
end

-- A drop chance per kill: 5%, 0.25%, or x1.5 when it averages more than one.
local function Chance(q)
	if q >= 1 then
		return ("x%.1f"):format(q)
	end
	local pct = q * 100
	local t = pct >= 10 and ("%.0f"):format(pct) or pct >= 1 and ("%.1f"):format(pct):gsub("%.0$", "") or ("%.2f"):format(pct)
	return t .. "%"
end

local function CreatureLabel(npc)
	return creatureName[npc] or (ns.ADDED_NAMES and ns.ADDED_NAMES[npc]) or ("Creature " .. npc)
end

local function LevelText(npc)
	local parts = {}
	if level[npc] and level[npc] > 0 then
		parts[#parts + 1] = "L" .. level[npc]
	end
	local rk = rank[npc]
	if rk and RANK_NAME[rk] then
		parts[#parts + 1] = (RANK_COLOR[rk] or WHITE) .. RANK_NAME[rk] .. "|r" .. DIM
	end
	return table.concat(parts, " ")
end

-- The zone name of an area id, from the client (cached).
local areaNames = {}
local function AreaName(area)
	area = Num(area)
	if not area or area <= 0 then
		return nil
	end
	if areaNames[area] == nil then
		local api = root.Map and root.Map.API()
		areaNames[area] = api and type(api.GetAreaInfo) == "function" and Text(Read(api.GetAreaInfo, area)) or false
	end
	return areaNames[area] or nil
end

local function ZoneOf(npc)
	local lib = Lib()
	if not lib then
		return nil
	end
	return AreaName(Read(lib.Npc.zoneID, npc))
end

-- ------------------------------------------------------------------ search

local function Count(item)
	local n = 0
	local d = direct[item]
	if d then
		n = #d / 2
	end
	local r = viaRef[item]
	for i = 1, r and #r or 0, 2 do
		local u = refUsers[r[i]]
		n = n + (u and #u / 2 or 0)
	end
	if n == 0 and lrnItem[item] then
		n = #lrnItem[item] -- the baseline lacks it: the creatures you have seen drop it
	end
	if n == 0 and added[item] then
		n = #added[item] -- Forever's new drop: the creatures AllTheThings names
	end
	return n
end

-- ------------------------------------------------------------------ your own drops

-- What you have seen of `item` on creature `npc`, as the row says it, or nil without kills.
local function SeenText(npc, item)
	local rec = lrnNpc[npc]
	if not rec then
		return nil
	end
	local q = type(rec.items) == "table" and Num(rec.items[item]) or 0
	return DIM .. ("  seen by you: %d %s %d kills"):format(q, q > rec.n and "in" or "of", rec.n) .. "|r"
end

-- The chance per kill the tooltip would use for `item` on `npc` (baseQ: the baseline's, with the
-- learned factors; nil when the baseline lacks it). A creature you have no kills of keeps baseQ.
local function Estimate(npc, item, baseQ)
	if not lrnNpc[npc] then
		return baseQ
	end
	local est, seenQ, n = ns.FKV.DropEstimate(npc, item, baseQ)
	if est == nil and n > 0 then
		est = seenQ / n -- too few kills to trust alone: still show what was seen
	end
	return est
end

local function ItemEntry(item)
	local n = Count(item)
	return {
		key = "i:" .. item,
		name = itemName[item],
		text = Colored(item, itemName[item]),
		right = DIM .. (n > WORLD and "world drop" or ("drops from %d"):format(n)) .. "|r",
		item = item,
		icon = ItemIcon(item),
	}
end

local function CreatureEntry(npc)
	local zone = ZoneOf(npc)
	return {
		key = "c:" .. npc,
		name = creatureName[npc],
		text = WHITE .. creatureName[npc] .. "|r",
		right = DIM .. LevelText(npc) .. (zone and (" " .. zone) or "") .. "|r",
		icon = ICON_CREATURE,
	}
end

local function ZoneEntry(area)
	local n = #zoneNpcs[area]
	return {
		key = "z:" .. area,
		name = zoneName[area],
		text = GOLD .. zoneName[area] .. "|r",
		right = DIM .. n .. (n == 1 and " boss or rare" or " bosses and rares") .. "|r",
		icon = ICON_ZONE,
	}
end

-- F.Search: items, creatures and zones whose name holds all the words. Names that start with the
-- query come first, then ones with a word starting with it, then the rest.
function ns.Search(words)
	if #words == 0 then
		return {}
	end
	Ready()
	local query = table.concat(words, " ")
	local first = "%f[%w]" .. words[1]:gsub("%p", "%%%0")
	local found = {}
	local function Scan(list, hay, name, make, kind)
		for _, id in ipairs(list) do
			local h = hay[id]
			if h then
				local all = true
				for _, w in ipairs(words) do
					if not h:find(w, 1, true) then
						all = false
						break
					end
				end
				if all then
					local rk = 2
					if h:sub(1, #query) == query then
						rk = 0
					elseif h:find(first) then
						rk = 1
					end
					local e = make(id)
					e.rank, e.kind, e.sort = rk, kind, name[id]
					found[#found + 1] = e
				end
			end
		end
	end
	Scan(zones, zoneHay, zoneName, ZoneEntry, 1)
	Scan(creatures, creatureHay, creatureName, CreatureEntry, 2)
	Scan(items, itemHay, itemName, ItemEntry, 3)
	table.sort(found, function(a, b)
		if a.rank ~= b.rank then
			return a.rank < b.rank
		end
		if a.kind ~= b.kind then
			return a.kind < b.kind
		end
		if a.sort ~= b.sort then
			return a.sort < b.sort
		end
		return a.key < b.key
	end)
	for i = LIMIT + 1, #found do
		found[i] = nil
	end
	return found
end

-- ------------------------------------------------------------------ pages

local function SortedByQty(map)
	local list = {}
	for id, q in pairs(map) do
		list[#list + 1] = { id = id, q = q }
	end
	table.sort(list, function(a, b)
		if a.q ~= b.q then
			return a.q > b.q
		end
		return a.id < b.id
	end)
	return list
end

local function CreatureRow(npc, q, indent, item)
	local zone = ZoneOf(npc)
	local lt = LevelText(npc)
	return {
		key = "c:" .. npc,
		icon = ICON_CREATURE,
		indent = indent,
		text = WHITE .. CreatureLabel(npc) .. "|r" .. (zone and (DIM .. "  " .. zone .. "|r") or "") .. (item and SeenText(npc, item) or ""),
		right = (lt ~= "" and (DIM .. lt .. "  |r") or "") .. GOLD .. Chance(q) .. "|r",
	}
end

local function Missing(rows)
	rows[#rows + 1] = { note = DIM .. NEED_QUESTIE .. "|r" }
end

local function ItemPage(item)
	local rows = {}
	local lib = Lib()
	local indexed = direct[item] ~= nil or viaRef[item] ~= nil
	local own, world = {}, {}
	local FKV = ns.FKV
	for i = 1, direct[item] and #direct[item] or 0, 2 do
		local npc = direct[item][i]
		own[npc] = (own[npc] or 0) + direct[item][i + 1] * FKV.ItemFactor(item)
	end
	-- One world drop can sit in many pools, some small (Data.lua's one-item pools, 0.71.0): judged together.
	local r, reach = viaRef[item], 0
	for i = 1, r and #r or 0, 2 do
		reach = reach + #(refUsers[r[i]] or {}) / 2
	end
	for i = 1, r and #r or 0, 2 do
		local users = refUsers[r[i]]
		if users then
			local target = reach > WORLD and world or own
			local f = FKV.PoolFactor(r[i])
			for j = 1, #users, 2 do
				target[users[j]] = (target[users[j]] or 0) + users[j + 1] * r[i + 1] * f
			end
		end
	end
	-- a creature you have kills of reads as the tooltip does; the ones only you have seen drop it follow
	for _, map in ipairs({ own, world }) do
		for npc, q in pairs(map) do
			map[npc] = Estimate(npc, item, q)
		end
	end
	local mine = {}
	for _, npc in ipairs(lrnItem[item] or {}) do
		if own[npc] == nil and world[npc] == nil then
			mine[npc] = Estimate(npc, item, nil)
		end
	end
	local ownList = SortedByQty(own)
	if #ownList > 0 then
		rows[#rows + 1] = { header = "Drops from (classic drop data)" }
		for i = 1, math.min(#ownList, ROW_CAP) do
			rows[#rows + 1] = CreatureRow(ownList[i].id, ownList[i].q, true, item)
		end
		if #ownList > ROW_CAP then
			rows[#rows + 1] = { note = DIM .. ("and %d more creatures with a lower chance"):format(#ownList - ROW_CAP) .. "|r" }
		end
	end
	local worldList = SortedByQty(world)
	if #worldList > 0 then
		rows[#rows + 1] = { header = "World drop" }
		rows[#rows + 1] = {
			note = DIM .. ("%d creatures can drop it (best %d shown)"):format(#worldList, math.min(WORLD_SHOW, #worldList)) .. "|r",
		}
		for i = 1, math.min(#worldList, WORLD_SHOW) do
			rows[#rows + 1] = CreatureRow(worldList[i].id, worldList[i].q, true, item)
		end
	end
	local mineList = SortedByQty(mine)
	if #mineList > 0 then
		rows[#rows + 1] = { header = "Seen in your loot (not in the classic data)" }
		for i = 1, math.min(#mineList, ROW_CAP) do
			rows[#rows + 1] = CreatureRow(mineList[i].id, mineList[i].q, true, item)
		end
		if #mineList > ROW_CAP then
			rows[#rows + 1] = { note = DIM .. ("and %d more creatures"):format(#mineList - ROW_CAP) .. "|r" }
		end
	end
	-- Forever's new drops on these creatures (Added.lua, from AllTheThings): no chance is known.
	local fresh = {}
	for _, npc in ipairs(added[item] or {}) do
		if own[npc] == nil and world[npc] == nil and mine[npc] == nil then
			fresh[#fresh + 1] = npc
		end
	end
	if #fresh > 0 then
		rows[#rows + 1] = { header = "Added in Forever" }
		for i = 1, math.min(#fresh, ROW_CAP) do
			local row = CreatureRow(fresh[i], 0, true, item)
			local lt = LevelText(fresh[i])
			row.right = (lt ~= "" and (DIM .. lt .. "  |r") or "") .. DIM .. "chance not known|r"
			rows[#rows + 1] = row
		end
		if #fresh > ROW_CAP then
			rows[#rows + 1] = { note = DIM .. ("and %d more creatures"):format(#fresh - ROW_CAP) .. "|r" }
		end
	end
	if #ownList == 0 and #worldList == 0 and #mineList == 0 and #fresh == 0 and indexed then
		rows[#rows + 1] = { note = DIM .. "No creature in the classic data drops it.|r" }
	end
	if lib then
		local objs, held = Read(lib.Item.objectDrops, item), Read(lib.Item.itemDrops, item)
		local shown = 0
		local contained = {}
		for _, id in ipairs(type(objs) == "table" and objs or {}) do
			local n = type(lib.Object) == "table" and Text(Read(lib.Object.name, id))
			if n then
				contained[#contained + 1] = { text = WHITE .. n .. "|r", right = DIM .. "object|r" }
			end
		end
		for _, id in ipairs(type(held) == "table" and held or {}) do
			local n = Text(Read(lib.Item.name, id))
			if n then
				local c = { text = WHITE .. n .. "|r", right = DIM .. "item|r", item = id, icon = ItemIcon(id) }
				if direct[id] or viaRef[id] then
					c.key = "i:" .. id
				end
				contained[#contained + 1] = c
			end
		end
		if #contained > 0 then
			rows[#rows + 1] = { header = "Contained in" }
			for _, c in ipairs(contained) do
				if shown >= OTHER_CAP then
					rows[#rows + 1] = { note = DIM .. ("and %d more"):format(#contained - OTHER_CAP) .. "|r" }
					break
				end
				shown = shown + 1
				c.indent = true
				rows[#rows + 1] = c
			end
		end
		local vendors = Read(lib.Item.vendors, item)
		local sold = {}
		for _, id in ipairs(type(vendors) == "table" and vendors or {}) do
			local n = Text(Read(lib.Npc.name, id))
			if n then
				local side = Read(lib.Npc.friendlyToFaction, id)
				local zone = AreaName(Read(lib.Npc.zoneID, id))
				sold[#sold + 1] = {
					indent = true,
					icon = ICON_CREATURE,
					text = WHITE .. n .. "|r" .. (zone and (DIM .. "  " .. zone .. "|r") or ""),
					right = DIM .. (side == "A" and "Alliance" or side == "H" and "Horde" or "both sides") .. "|r",
				}
			end
		end
		if #sold > 0 then
			rows[#rows + 1] = { header = "Sold by" }
			for i = 1, math.min(#sold, VENDOR_CAP) do
				rows[#rows + 1] = sold[i]
			end
			if #sold > VENDOR_CAP then
				rows[#rows + 1] = { note = DIM .. ("and %d more vendors"):format(#sold - VENDOR_CAP) .. "|r" }
			end
		end
	else
		Missing(rows)
	end
	if #rows == 0 then
		rows[1] = { note = DIM .. "Nothing is known about where it comes from.|r" }
	end
	local name = ItemName(item)
	return { title = name and Colored(item, name) or ("Item " .. item), icon = ItemIcon(item), item = item, rows = rows }
end

local function CreaturePage(npc)
	local s = ns.Data and ns.Data.mob and ns.Data.mob[npc]
	local learned = lrnNpc[npc]
	local extra = ns.ADDED and ns.ADDED[npc]
	if type(s) ~= "string" and not learned and type(extra) ~= "string" then
		return nil
	end
	local FKV = ns.FKV
	local loot, fromBase = {}, {}
	if type(s) == "string" then
		local drops, refs = s:match("^[^|]*|([^|]*)|([^|]*)|")
		for id, q in (drops or ""):gmatch("(%d+):([%d%.e%-]+)") do
			id = tonumber(id)
			loot[id] = (loot[id] or 0) + tonumber(q) * FKV.ItemFactor(id)
		end
		for rid, times in (refs or ""):gmatch("(%d+):([%d%.e%-]+)") do
			local pool = ns.Data.ref and ns.Data.ref[tonumber(rid)]
			local f = FKV.PoolFactor(tonumber(rid))
			for id, q in (type(pool) == "string" and pool or ""):gmatch("(%d+):([%d%.e%-]+)") do
				id = tonumber(id)
				loot[id] = (loot[id] or 0) + tonumber(times) * tonumber(q) * f
			end
		end
	end
	for id in pairs(loot) do
		fromBase[id] = true
		loot[id] = Estimate(npc, id, loot[id])
	end
	local mine = {} -- items only your loot has shown
	for id, q in pairs(learned and learned.items or {}) do
		if not fromBase[id] and type(id) == "number" and Num(q) and q > 0 then
			loot[id] = Estimate(npc, id, nil)
			mine[id] = true
		end
	end
	local rows = {}
	local zone = ZoneOf(npc)
	local lt = LevelText(npc)
	local what = type(s) == "string" and "  Classic drop data" or "  Not in the classic data"
	rows[1] = {
		note = DIM .. (lt ~= "" and (lt .. "  ") or "") .. (zone or "") .. "|r" .. DIM .. what .. (learned and " and your own loot" or "") .. ": Forever may differ.|r",
	}
	if not Lib() then
		Missing(rows)
	end
	local list = SortedByQty(loot)
	if #list == 0 then
		if type(s) == "string" or type(extra) ~= "string" then
			rows[#rows + 1] = { note = DIM .. "It drops no items in the classic data.|r" }
		end
	else
		rows[#rows + 1] = { header = "Drops, per kill" }
	end
	for i = 1, math.min(#list, LOOT_CAP) do
		local item, q = list[i].id, list[i].q
		local name = ItemName(item)
		rows[#rows + 1] = {
			key = "i:" .. item,
			item = item,
			icon = ItemIcon(item),
			indent = true,
			text = (name and Colored(item, name) or (DIM .. "Item " .. item .. "|r"))
				.. (learned and (SeenText(npc, item) or "") .. (mine[item] and (DIM .. " (not in classic data)|r") or "") or ""),
			right = GOLD .. Chance(q) .. "|r",
		}
	end
	if #list > LOOT_CAP then
		rows[#rows + 1] = { note = DIM .. ("and %d more items with a lower chance"):format(#list - LOOT_CAP) .. "|r" }
	end
	-- Forever's new drops on it (Added.lua): the item pages link here, so the creature lists them too.
	local fresh = {}
	for id in (type(extra) == "string" and extra or ""):gmatch("%d+") do
		id = tonumber(id)
		if not loot[id] then
			fresh[#fresh + 1] = id
		end
	end
	if #fresh > 0 then
		rows[#rows + 1] = { header = "Added in Forever" }
		for i = 1, math.min(#fresh, LOOT_CAP) do
			local item = fresh[i]
			local name = ItemName(item)
			rows[#rows + 1] = {
				key = "i:" .. item,
				item = item,
				icon = ItemIcon(item),
				indent = true,
				text = name and Colored(item, name) or (DIM .. "Item " .. item .. "|r"),
				right = DIM .. "chance not known|r",
			}
		end
		if #fresh > LOOT_CAP then
			rows[#rows + 1] = { note = DIM .. ("and %d more"):format(#fresh - LOOT_CAP) .. "|r" }
		end
	end
	return { title = CreatureLabel(npc), icon = ICON_CREATURE, rows = rows }
end

local function ZonePage(area)
	local npcs = zoneNpcs and zoneNpcs[area]
	if not npcs then
		return nil
	end
	local rows = { { note = DIM .. "Bosses, rare elites and rares QuestieDB places here. Classic data.|r" } }
	local shown = 0
	for _, rk in ipairs(ZONE_RANKS) do
		local group = {}
		for _, npc in ipairs(npcs) do
			if rank[npc] == rk then
				group[#group + 1] = npc
			end
		end
		table.sort(group, function(a, b)
			local la, lb = level[a] or 0, level[b] or 0
			if la ~= lb then
				return la > lb
			end
			return CreatureLabel(a) < CreatureLabel(b)
		end)
		if #group > 0 then
			rows[#rows + 1] = { header = ZONE_HEAD[rk] }
			for _, npc in ipairs(group) do
				if shown >= ZONE_CAP then
					break
				end
				shown = shown + 1
				local lt = LevelText(npc)
				rows[#rows + 1] = {
					key = "c:" .. npc,
					icon = ICON_CREATURE,
					indent = true,
					text = WHITE .. CreatureLabel(npc) .. "|r",
					right = DIM .. lt .. "|r",
				}
			end
		end
	end
	if shown >= ZONE_CAP then
		rows[#rows + 1] = { note = DIM .. "More are here than fit; search a name to find the rest.|r" }
	end
	return { title = zoneName[area] or "Zone", icon = ICON_ZONE, rows = rows }
end

-- F.SearchPage: "i:<item>", "c:<creature>" or "z:<zone>".
function ns.SearchPage(key)
	Ready()
	local kind, id = tostring(key):match("^(%a):(%d+)$")
	id = tonumber(id)
	if not id then
		return nil
	end
	if kind == "i" then
		if direct[id] or viaRef[id] or lrnItem[id] or added[id] or Lib() then
			return ItemPage(id)
		end
	elseif kind == "c" then
		return CreaturePage(id)
	elseif kind == "z" then
		return ZonePage(id)
	end
	return nil
end

-- An item the pages asked for has loaded: redraw once the burst is over.
local refreshQueued = false
function ns.SearchItemLoaded(item)
	if Secret(item) or type(item) ~= "number" or not waiting[item] then
		return
	end
	waiting[item] = nil
	if refreshQueued then
		return
	end
	refreshQueued = true
	local function Run()
		refreshQueued = false
		if root.RefreshSearch then
			root.Try(ns, "search", root.RefreshSearch)
		end
	end
	local after = C_Timer and C_Timer.After
	if after then
		after(0.3, Run)
	else
		Run()
	end
end

-- Whether the search lists this item: Loot Browser's search leaves those to it, one row an item (0.61.0).
-- Only a named one: the search shows an item once its name is known, so an unnamed one stays
-- Loot Browser's (0.63.1).
function ns.SearchHasItem(id)
	Ready()
	return (((baseItemSet and baseItemSet[id]) or lrnItem[id]) and itemHay[id]) and true or false
end

-- Test seams.
function ns.SearchIndex()
	Ready()
	return { items = items, creatures = creatures, zones = zones, direct = direct, viaRef = viaRef, refUsers = refUsers }
end
function ns.SearchWaiting()
	return waiting
end
function ns.SearchBuilds()
	return builds
end

function ns.SearchReset()
	built, namesAt, unnamed = nil, nil, 0
	itemName, itemHay, creatureName, creatureHay = {}, {}, {}, {}
	zones, zoneName, zoneHay, zoneNpcs = {}, {}, {}, {}
	areaNames, waiting = {}, {}
	baseItems, baseItemSet, baseCreatures, baseCreatureSet = nil, nil, nil, nil
	lrnItem, lrnNpc, learnedAt, newLearned = {}, {}, nil, false
	creatureTried, fromLearned = {}, {}
end
