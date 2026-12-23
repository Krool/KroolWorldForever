-- Skill-Up Odds: who sells a recipe you have not learned (0.36.0, owner 2026-12-06: "i dont see
-- rapter hide harness on my night elf in darnassus, how can we clarify where to learn it").
--
-- The data's source letters said "vendor" and no more, and Forever's new recipes only "recipe".
-- The vendors come from QuestieDB when it is installed (root.QuestieDB, Core/QuestieDB.lua): its
-- Item.vendors for each recipe item that teaches the recipe (Reagent Uses' Data.teaches), and Npc
-- for each vendor's name, spawns and side. QuestieDB's Forever data lists Forever's new patterns too (Pattern: Forceful
-- Medium Armor Kit has eight vendors there, 2026-12-06).
--
-- A spawn is a zone (an AreaTable id) and x, y in percent of its map. The client names the zone
-- (C_Map.GetAreaInfo), and the zone's map is the Zone map of that name under the world map
-- (C_Map.GetMapChildrenInfo), both in the player's language. Its world position
-- (C_Map.GetWorldPosFromMapPos) gives the distance and the map pin (Core/Map.lua).
--
-- Vendors the player's side may use come first, nearest first; when only the other side's sell
-- it, the tooltip says so. Advice only: a click puts the game's map pin on the nearest.

local _, root = ...
local ns = root.Feature("skillup")
local Map = root.Map

local function Secret(v)
	return issecretvalue ~= nil and issecretvalue(v) and true or false
end

local function Num(v)
	return type(v) == "number" and not Secret(v) and v == v and v or nil
end

local function Text(v)
	return type(v) == "string" and not Secret(v) and v ~= "" and v or nil
end

-- QuestieDB's library (Core/QuestieDB.lua), or nil when it is not installed (or is a version
-- without the item and creature fields this reads).
local function Lib()
	local lib = root.QuestieDB()
	if not lib or type(lib.Item) ~= "table" or type(lib.Npc) ~= "table" then
		return nil
	end
	if type(lib.Item.vendors) ~= "function" or type(lib.Npc.spawns) ~= "function" or type(lib.Npc.name) ~= "function" then
		return nil
	end
	return lib
end

function ns.HasSellerData()
	return Lib() ~= nil
end

local function Read(fn, id)
	local ok, v = pcall(fn, id)
	return ok and v or nil
end

-- ------------------------------------------------------------------ the recipe items

local itemsOf -- [recipe] = { recipe item, ... }

local function RecipeItems(spell)
	if not itemsOf then
		itemsOf = {}
		local D = ns.LearnData()
		for item, recipe in pairs(D and type(D.teaches) == "table" and D.teaches or {}) do
			itemsOf[recipe] = itemsOf[recipe] or {}
			table.insert(itemsOf[recipe], item)
		end
		for _, list in pairs(itemsOf) do
			table.sort(list)
		end
	end
	return itemsOf[spell]
end

-- The items that teach a recipe (Plans, Patterns, Formulas), sorted, or nil.
function ns.RecipeItemsOf(spell)
	return RecipeItems(spell)
end

-- ------------------------------------------------------------------ zones

-- [zone name] = its Zone map, from the world map down. Built once.
local zoneMaps

local function WalkMaps(id, depth, seen)
	local api = Map.API()
	if depth > 4 or seen[id] or not api or type(api.GetMapChildrenInfo) ~= "function" then
		return
	end
	seen[id] = true
	local ok, kids = pcall(api.GetMapChildrenInfo, id)
	local zone, continent = Map.Kind("Zone"), Map.Kind("Continent")
	for _, k in ipairs(ok and type(kids) == "table" and kids or {}) do
		if type(k) == "table" and type(k.mapID) == "number" then
			if k.mapType == zone and Text(k.name) and zoneMaps[k.name] == nil then
				zoneMaps[k.name] = k.mapID
			end
			if k.mapType == zone or k.mapType == continent then
				WalkMaps(k.mapID, depth + 1, seen)
			end
		end
	end
end

-- The map and name of a zone (an AreaTable id), or nil.
local function Zone(area)
	local api = Map.API()
	if not api or type(api.GetAreaInfo) ~= "function" then
		return nil
	end
	local ok, name = pcall(api.GetAreaInfo, area)
	name = ok and Text(name)
	if not name then
		return nil
	end
	if not zoneMaps then
		zoneMaps = {}
		local seen = {}
		for _, top in ipairs({ 947, 1414, 1415 }) do -- Azeroth, then Kalimdor and the Eastern Kingdoms
			WalkMaps(top, 0, seen)
		end
	end
	return zoneMaps[name], name
end

-- A spot on a zone's map (x, y in percent) as a world position, or nil.
local function World(uiMap, x, y)
	local api = Map.API()
	local vec = Map.Vec(x / 100, y / 100)
	if not api or not vec or type(api.GetWorldPosFromMapPos) ~= "function" then
		return nil
	end
	local ok, continent, pos = pcall(api.GetWorldPosFromMapPos, uiMap, vec)
	if not ok or not Num(continent) or type(pos) ~= "table" or not Num(pos.x) or not Num(pos.y) then
		return nil
	end
	return continent, pos.x, pos.y
end

-- ------------------------------------------------------------------ vendors

-- [npc] = { name, side ("A", "H", nil for both), spots = { { continent, x, y, zone =, map = } } },
-- or false (hostile to both, or nowhere to stand).
local npcs = {}

local SIDES = { A = "A", H = "H", AH = true }

local function Npc(id, npcDB)
	if npcs[id] ~= nil then
		return npcs[id] or nil
	end
	local side = SIDES[Read(npcDB.friendlyToFaction or function() end, id) or ""]
	local rec = false
	if side then
		rec = { name = Text(Read(npcDB.name, id)) or ("#" .. id), side = side ~= true and side or nil, spots = {} }
		local spawns = Read(npcDB.spawns, id)
		for area, list in pairs(type(spawns) == "table" and spawns or {}) do
			local uiMap, zone = Zone(area)
			for _, p in ipairs(type(list) == "table" and list or {}) do
				local px, py = type(p) == "table" and Num(p[1]), type(p) == "table" and Num(p[2])
				if px and py and px >= 0 and py >= 0 then
					local c, wx, wy
					if uiMap then
						c, wx, wy = World(uiMap, px, py)
					end
					rec.spots[#rec.spots + 1] = { c, wx, wy, zone = zone, map = uiMap }
				end
			end
		end
		if #rec.spots == 0 then
			rec = false
		end
	end
	npcs[id] = rec
	return rec or nil
end

-- [recipe] = { { npc, item, rec }, ... }: every vendor of every item that teaches it.
local sellers = {}

local function Vendors(spell)
	if sellers[spell] == nil then
		local lib = Lib()
		if not lib then
			return {} -- not kept: QuestieDB may yet answer
		end
		local list, seen = {}, {}
		for _, item in ipairs(RecipeItems(spell) or {}) do
			local vendors = Read(lib.Item.vendors, item)
			for _, npc in ipairs(type(vendors) == "table" and vendors or {}) do
				local id = Num(npc)
				if id and not seen[id] then
					seen[id] = true
					local rec = Npc(id, lib.Npc)
					if rec then
						list[#list + 1] = { npc = id, item = item, rec = rec }
					end
				end
			end
		end
		sellers[spell] = list
	end
	return sellers[spell]
end

-- Whether QuestieDB names any vendor for the recipe, on either side.
function ns.HasSellers(spell)
	return Lib() ~= nil and Num(spell) ~= nil and #Vendors(spell) > 0
end

-- Whether only the other side can buy the recipe (0.37.0, owner 2026-12-07: "its still showing
-- raptor hide harness on my Night elf"): every vendor QuestieDB names is the other side's, and the
-- data's letters know no other way to learn it (trainer, drop, fishing, quest). The Next Skill
-- Point panel leaves such a recipe out. False without QuestieDB or the player's side, and for a
-- recipe no vendor sells: nothing is hidden on a guess.
function ns.OtherSideOnly(spell, src)
	return not tostring(src or ""):find("[TDFQ]") and ns.OtherSideSells(spell)
end

-- Whether every vendor QuestieDB names for the recipe is the other side's, whatever else teaches it:
-- Plan Route never buys such a recipe from a vendor (Strider Stew, a drop too, is sold only by a Horde
-- vendor; 12 Cooking recipes only by Kendor Kabonka of Stormwind).
function ns.OtherSideSells(spell)
	if not Lib() or not Num(spell) then
		return false
	end
	local side = ns.PlayerSide and ns.PlayerSide()
	local list = side and Vendors(spell) or {}
	if #list == 0 then
		return false
	end
	for _, v in ipairs(list) do
		if not v.rec.side or v.rec.side == side then
			return false
		end
	end
	return true
end

-- Who sells the recipe: { mine = { seller, ... }, other = { seller, ... }, otherSide = "Horde" },
-- each { npc, name, item, spot, place, yards }, the player's side's nearest first (those on
-- another continent after them, by name); the other side's by name. nil without QuestieDB, or
-- when no vendor sells it.
function ns.WhereToBuy(spell)
	if not Lib() or not Num(spell) then
		return nil
	end
	local list = Vendors(spell)
	if #list == 0 then
		return nil
	end
	local side = ns.PlayerSide and ns.PlayerSide()
	local continent, px, py = Map.PlayerSpot()
	local out = { mine = {}, other = {} }
	for _, v in ipairs(list) do
		local best, bestYards
		for _, spot in ipairs(v.rec.spots) do
			local yards
			if continent and spot[1] == continent and spot[2] then
				yards = math.sqrt((spot[2] - px) ^ 2 + (spot[3] - py) ^ 2)
			end
			if not best or (yards and (not bestYards or yards < bestYards)) then
				best, bestYards = spot, yards
			end
		end
		local s = { npc = v.npc, name = v.rec.name, item = v.item, spot = best, place = best.zone, yards = bestYards }
		if not v.rec.side or not side or v.rec.side == side then
			table.insert(out.mine, s)
		else
			table.insert(out.other, s)
			out.otherSide = v.rec.side == "A" and "Alliance" or "Horde"
		end
	end
	table.sort(out.mine, function(a, b)
		if (a.yards ~= nil) ~= (b.yards ~= nil) then
			return a.yards ~= nil
		end
		if a.yards and a.yards ~= b.yards then
			return a.yards < b.yards
		end
		return a.name < b.name
	end)
	table.sort(out.other, function(a, b)
		return a.name < b.name
	end)
	return out
end

-- "Saenorion, Darnassus (240 yards)".
function ns.SellerText(s)
	local where = s.place
	if s.yards then
		where = (where and (where .. " (" .. Map.Yards(s.yards) .. ")")) or Map.Yards(s.yards)
	end
	return where and (s.name .. ", " .. where) or s.name
end

-- Puts the game's map pin on a vendor, on the map of the zone QuestieDB places them in (a city
-- inside another zone's outline, like Darnassus in Teldrassil's, keeps its own map), else where
-- the client places the spot. Returns true when it is set.
function ns.PinSeller(s)
	local spot = s and s.spot
	if not (spot and spot[1] and spot[2]) then
		return false
	end
	if spot.map and Map.Pin(spot[1], spot[2], spot[3], { spot.map }, s.name) then
		return true
	end
	return Map.Pin(spot[1], spot[2], spot[3], nil, s.name)
end

-- Test seam: forget what was read (QuestieDB loaded late, another map list).
function ns.ForgetSellers()
	itemsOf, zoneMaps, npcs, sellers = nil, nil, {}, {}
end
