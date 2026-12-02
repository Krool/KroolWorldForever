-- Skill-Up Odds: where to learn a profession's next rank once it is at its cap, nearest first.
--
-- Trainers.lua holds, per profession and rank, who teaches it and where they stand: a trainer, the
-- vendor of a book that teaches it (Expert Cooking, First Aid and Fishing), or the giver of a quest
-- that does (Artisan Cooking, First Aid and Fishing). Each rank adds 75 to the cap, so the cap names
-- the rank to learn next: 75 Journeyman, 150 Expert, 225 Artisan; 300 is the top.
--
-- Only NPCs the player's side may use are listed. The distance is a straight line on the player's
-- continent (Core/Map.lua); one on another continent has none. A click on one puts the game's map
-- pin on it: the player's own ask. Advice only otherwise.

local _, root = ...
local ns = root.Feature("skillup")
local Map = root.Map

ns.RANK_SIZE = 75 -- each rank adds this much to the cap
ns.TOP_STEP = 4 -- Artisan, 300: no rank beyond it

local Num, Call = ns.Num, ns.Call

local function Secret(v)
	return issecretvalue ~= nil and issecretvalue(v) and true or false
end

local function Text(v)
	return type(v) == "string" and not Secret(v) and v ~= "" and v or nil
end

-- The player's side ("A" or "H") and level, or nil where the client will not say.
local function Side()
	if type(UnitFactionGroup) ~= "function" then
		return nil
	end
	local ok, group = pcall(UnitFactionGroup, "player")
	if not ok or Secret(group) then
		return nil
	end
	return group == "Alliance" and "A" or group == "Horde" and "H" or nil
end

local function Level()
	return type(UnitLevel) == "function" and Num(Call(UnitLevel, "player")) or nil
end

-- What comes after a cap: "top" at Artisan's cap, the rank table and its step, or nil (a profession
-- or cap the data does not know, such as a skill whose cap grows with your level).
function ns.NextRank(line, max)
	local T = ns.Trainers
	local ranks = T and T.ranks and T.ranks[line]
	if not ranks or not Num(max) or max <= 0 or max % ns.RANK_SIZE ~= 0 then
		return nil
	end
	local step = max / ns.RANK_SIZE + 1
	if step > ns.TOP_STEP then
		return "top"
	end
	return ranks[step], step
end

-- The rank in the player's language ("Expert Blacksmith"), from the rank's own spell; the English
-- rank word and the profession's name when the client does not say.
function ns.RankName(rank, profName)
	local S = C_Spell
	local name = S and Text(Call(S.GetSpellName, rank.spell))
	if name then
		return name
	end
	return profName and (rank[1] .. " " .. profName) or rank[1]
end

-- The place an NPC stands, as a short name: the town by its flight master, else the zone the client
-- names; for one inside a dungeon, "Uldaman (Badlands)". Cached: neither moves.
local places = {}
local function Place(npc, i, spot)
	local key = npc .. ":" .. i
	if places[key] == nil then
		local zone = Map.ZoneAt(spot[1], spot[2], spot[3])
		local place
		if spot.inside then
			place = zone and (spot.inside .. " (" .. zone .. ")") or spot.inside
		else
			place = spot[4] or zone
		end
		places[key] = place or false
	end
	return places[key] or nil
end

function ns.ForgetPlaces()
	places = {}
end

-- Where to learn the next rank: { rank, name (the rank's), step, list = { { kind, npc, name, level,
-- item, quest, spot, place, yards }, ... } }, nearest first, those on another continent after them
-- (alphabetical), at most `limit` with their place filled in. "top" or nil as ns.NextRank says.
function ns.WhereToLearn(line, max, profName, limit)
	local rank, step = ns.NextRank(line, max)
	if type(rank) ~= "table" then
		return rank
	end
	local npcs = ns.Trainers.npcs
	local side = Side()
	local continent, px, py = Map.PlayerSpot()
	local list = {}
	for _, src in ipairs(rank) do
		local npc = type(src) == "table" and npcs[src[2]] or nil -- rank[1] is its name
		if npc and (not npc.side or not side or npc.side == side) then
			-- An NPC with several spawns counts at the nearest one.
			local best, bestYards, bestI
			for i, spot in ipairs(npc) do
				if type(spot) == "table" then
					local yards
					if continent and spot[1] == continent then
						yards = math.sqrt((spot[2] - px) ^ 2 + (spot[3] - py) ^ 2)
					end
					if not best or (yards and (not bestYards or yards < bestYards)) then
						best, bestYards, bestI = spot, yards, i
					end
				end
			end
			if best then
				list[#list + 1] = {
					kind = src[1],
					npc = src[2],
					name = npc[1],
					level = src[3],
					item = src.item,
					quest = src.quest,
					spot = best,
					spotIndex = bestI,
					yards = bestYards,
				}
			end
		end
	end
	table.sort(list, function(a, b)
		if (a.yards ~= nil) ~= (b.yards ~= nil) then
			return a.yards ~= nil
		end
		if a.yards and a.yards ~= b.yards then
			return a.yards < b.yards
		end
		return a.name < b.name
	end)
	for i = 1, math.min(limit or #list, #list) do
		local s = list[i]
		s.place = Place(s.npc, s.spotIndex, s.spot)
	end
	return { rank = rank, step = step, name = ns.RankName(rank, profName), list = list, level = Level() }
end

-- A book's name in the player's language, else nil.
function ns.BookName(item)
	local I = C_Item
	return I and Text(Call(I.GetItemNameByID, item)) or nil
end

-- What the NPC does for the rank: "trains it", "sells Expert Cookbook, which teaches it", "gives
-- the quest Clamlette Surprise, which teaches it".
function ns.HowText(s)
	if s.kind == "V" then
		return "sells " .. (ns.BookName(s.item) or "the book") .. ", which teaches it"
	elseif s.kind == "Q" then
		return "gives the quest " .. (s.quest or "?") .. ", which teaches it"
	end
	return "trains it"
end

-- "Ironforge (1,240 yards)", "Tanaris", or nil.
function ns.WhereText(s)
	if s.place and s.yards then
		return s.place .. " (" .. Map.Yards(s.yards) .. ")"
	end
	return s.place or (s.yards and Map.Yards(s.yards)) or nil
end

-- Puts the game's map pin on a teacher. Returns true when it is set.
function ns.PinTeacher(s)
	return s and s.spot and Map.Pin(s.spot[1], s.spot[2], s.spot[3]) or false
end
