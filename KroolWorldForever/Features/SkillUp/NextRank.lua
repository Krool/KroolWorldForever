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
--
-- Which rank a classic trainer teaches comes from the classic-db, which Forever may not follow. So a
-- profession trainer's window teaches us too: Forever's lists the rank a trainer offers the player
-- as its own "skill step" (GetTrainerServiceStepIndex, Blizzard_TrainerUI's Mainline code on the
-- forever branch). One the data does not credit them with is kept account-wide in ns.db.taught and
-- listed from then on. Only what a trainer offers is kept: a rank it does not offer may be one the
-- player already has.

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

-- Whether the client speaks English: only another language gets the game's name in place of ours.
local function English()
	local locale = GetLocale and GetLocale()
	return locale == nil or locale == "enUS" or locale == "enGB"
end

-- A spell's name in the player's language on a client that is not English, else the data's English one.
local function SpellText(english, id)
	if English() or not id then
		return english
	end
	local S = C_Spell
	return S and Text(Call(S.GetSpellName, id)) or english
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
ns.PlayerSide = Side -- Sellers.lua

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

local dropPlaces = {} -- where a dropper stands (DropPlace, below)

function ns.ForgetPlaces()
	places = {}
	dropPlaces = {}
end

-- ------------------------------------------------------------------ learned from trainer windows

-- ns.db.taught[npc] = { name = English or the client's, at = { continent, x, y } (where the player
-- stood, beside them), side = "A" or "H" when only that side may use them, ranks = { [line] =
-- { [step] = the level it asks } } }.
local function Taught()
	local db = ns.db
	if type(db) ~= "table" then
		return nil
	end
	if type(db.taught) ~= "table" then
		db.taught = {}
	end
	return db.taught
end

local function TrainerId()
	local ok, guid = pcall(UnitGUID, "npc")
	if not ok or type(guid) ~= "string" or Secret(guid) then
		return nil
	end
	local kind, id = guid:match("^(%a+)%-%d+%-%w+%-%w+%-%w+%-(%d+)%-")
	return kind == "Creature" and tonumber(id) or nil
end

-- The profession line and step a trainer's step service names, by the rank spell's name in the
-- player's language: "Expert Tailoring", or a name and a "(Expert)" subtext either way round.
function ns.RankForService(name, sub)
	name = Text(name) and name:lower()
	if not name then
		return nil
	end
	sub = Text(sub) and (sub:lower():gsub("[()]", ""))
	local forms = { [name] = true }
	if sub and sub ~= "" then
		forms[name .. " " .. sub], forms[sub .. " " .. name] = true, true
	end
	local S = C_Spell
	for line, steps in pairs(ns.Trainers.ranks) do
		for step, rank in pairs(steps) do
			local spell = S and Text(Call(S.GetSpellName, rank.spell))
			if spell and forms[spell:lower()] then
				return line, step
			end
		end
	end
	return nil
end

-- TRAINER_SHOW. Keeps the rank a profession trainer offers when the data does not credit them with
-- it. Returns the line and step kept, or nil. A step the addon cannot name is kept in
-- ns.db.taughtMiss for /kwu status, so a client that words it otherwise shows up.
function ns.LearnTrainer()
	if type(IsTradeskillTrainer) ~= "function" or not Call(IsTradeskillTrainer) then
		return nil
	end
	local index = type(GetTrainerServiceStepIndex) == "function" and Num(Call(GetTrainerServiceStepIndex)) or nil
	local npc = TrainerId()
	if not index or not npc or type(GetTrainerServiceInfo) ~= "function" then
		return nil
	end
	local ok, name, _, _, level, sub = pcall(GetTrainerServiceInfo, index)
	if not ok then
		return nil
	end
	local line, step = ns.RankForService(name, sub)
	if not line then
		ns.db.taughtMiss = { name = Text(name), sub = Text(sub), npc = npc }
		return nil
	end
	for _, src in ipairs(ns.Trainers.ranks[line][step]) do
		if type(src) == "table" and src[1] == "T" and src[2] == npc then
			return nil -- the data has it already
		end
	end
	local continent, x, y = Map.PlayerSpot()
	if not continent then
		return nil -- nowhere to point the player at
	end
	local taught = Taught()
	local rec = type(taught[npc]) == "table" and taught[npc] or { ranks = {} }
	local okName, unitName = pcall(UnitName, "npc")
	local okSide, group = pcall(UnitFactionGroup, "npc")
	rec.name = okName and Text(unitName) or rec.name or ("#" .. npc)
	rec.at = { continent, math.floor(x * 10 + 0.5) / 10, math.floor(y * 10 + 0.5) / 10 }
	if okSide and not Secret(group) then
		rec.side = group == "Alliance" and "A" or group == "Horde" and "H" or nil
	end
	rec.ranks[line] = type(rec.ranks[line]) == "table" and rec.ranks[line] or {}
	rec.ranks[line][step] = Num(level) or 0
	taught[npc] = rec
	ns.ForgetPlaces()
	return line, step
end

-- How many teachers and ranks the trainer windows have added.
function ns.TaughtCount()
	local npcs, ranks = 0, 0
	for _, rec in pairs(Taught() or {}) do
		if type(rec) == "table" and type(rec.ranks) == "table" then
			npcs = npcs + 1
			for _, steps in pairs(rec.ranks) do
				for _ in pairs(type(steps) == "table" and steps or {}) do
					ranks = ranks + 1
				end
			end
		end
	end
	return npcs, ranks
end

-- The rank's sources, plus the ones trainer windows taught: { src, npc record } pairs.
local function Sources(rank, line, step)
	local npcs = ns.Trainers.npcs
	local out, seen = {}, {}
	for _, src in ipairs(rank) do
		if type(src) == "table" then -- rank[1] is its name
			out[#out + 1] = { src, npcs[src[2]] }
			if src[1] == "T" then
				seen[src[2]] = true
			end
		end
	end
	for npc, rec in pairs(Taught() or {}) do
		local steps = type(rec) == "table" and type(rec.ranks) == "table" and rec.ranks[line]
		local level = type(steps) == "table" and Num(steps[step])
		if level and not seen[npc] and type(rec.at) == "table" then
			local known = npcs[npc]
			out[#out + 1] = { { "T", npc, level }, known or { rec.name or ("#" .. npc), rec.at, side = rec.side } }
		end
	end
	return out
end

-- Where to learn the next rank: { rank, name (the rank's), step, list = { { kind, npc, name, level,
-- item, quest, spot, place, yards }, ... } }, nearest first, those on another continent after them
-- (alphabetical), at most `limit` with their place filled in. "top" or nil as ns.NextRank says.
function ns.WhereToLearn(line, max, profName, limit)
	local rank, step = ns.NextRank(line, max)
	if type(rank) ~= "table" then
		return rank
	end
	local side = Side()
	local continent, px, py = Map.PlayerSpot()
	local list = {}
	for _, pair in ipairs(Sources(rank, line, step)) do
		local src, npc = pair[1], pair[2]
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
	return s and s.spot and Map.Pin(s.spot[1], s.spot[2], s.spot[3], nil, s.name) or false
end

-- ------------------------------------------------------------------ recipes that drop (0.62.0)

-- Owner, 2026-12-20: "on the tooltip for sterling silver breastplate i could find its origin and it
-- comes from thousand needles mob drop, why dont we say that?", "and for other recipes like that where
-- they are bop", "if the list is long we can try to summarize". Trainers.lua's drops: who drops a
-- recipe's item, each at one spot, and whether it binds when picked up.

function ns.DropInfo(recipe)
	local T = ns.Trainers
	local d = T and type(T.drops) == "table" and T.drops[recipe]
	return type(d) == "table" and d or nil
end

-- Whether a recipe item binds when picked up (no one can sell it).
function ns.RecipeBound(item)
	local T = ns.Trainers
	return T and type(T.bound) == "table" and T.bound[item] == true or false
end

-- Where a dropper stands: the instance it is in, else the zone the client names. Cached.
local function DropPlace(x)
	if type(x[2]) ~= "number" then
		return nil
	end
	if x[5] then
		return x[5]
	end
	local key = x[2] .. ":" .. x[3] .. ":" .. x[4]
	if dropPlaces[key] == nil then
		dropPlaces[key] = Map.ZoneAt(x[2], x[3], x[4]) or false
	end
	return dropPlaces[key] or nil
end

local function Names(list)
	if #list <= 1 then
		return list[1] or ""
	end
	return table.concat(list, ", ", 1, #list - 1) .. " and " .. list[#list]
end

-- The droppers by place, most spawns first: { { place, names } }, and those with no place.
local function ByPlace(d)
	local order, at, loose = {}, {}, {}
	for _, x in ipairs(d) do
		local place = DropPlace(x)
		if place then
			if not at[place] then
				at[place] = {}
				order[#order + 1] = { place = place, names = at[place] }
			end
			table.insert(at[place], x[1])
		else
			loose[#loose + 1] = x[1]
		end
	end
	return order, loose
end

-- Tooltip lines: who drops it and where, summed up when more than three kinds of creature do, and
-- whether it binds when picked up. Empty when it does not drop.
function ns.DropLines(recipe)
	local d = ns.DropInfo(recipe)
	if not d then
		return {}
	end
	local out = {}
	local levels = d.lo and d.hi and (d.lo == d.hi and ("level " .. d.lo) or ("levels " .. d.lo .. " to " .. d.hi)) or nil
	if d.world then
		out[1] = ("A world drop: any of %d kinds of creature%s."):format(d.n, levels and (", " .. levels) or "")
	else
		local order, loose = ByPlace(d)
		if d.n <= 3 and #d >= d.n then
			local bits = {}
			for _, g in ipairs(order) do
				bits[#bits + 1] = Names(g.names) .. " (" .. g.place .. ")"
			end
			if #loose > 0 then
				bits[#bits + 1] = Names(loose)
			end
			out[1] = "Drops from " .. table.concat(bits, "; ") .. "."
		else
			local places = {}
			for i = 1, math.min(3, #order) do
				places[i] = order[i].place
			end
			local more = #order - #places
			local where = #places > 0 and (" in " .. table.concat(places, ", ") .. (more > 0 and (" and " .. more .. (more == 1 and " more place" or " more places")) or "")) or ""
			out[1] = ("Drops from %d kinds of creature%s%s."):format(d.n, where, levels and (", " .. levels) or "")
			local top = {}
			for i = 1, math.min(3, #d) do
				top[i] = d[i][1]
			end
			if #top > 0 then
				out[2] = "|cff999999Among them: " .. Names(top) .. ".|r"
			end
		end
	end
	if d.bop then
		out[#out + 1] = "|cffff9955Binds when picked up:|r the auction house will not have it."
	end
	return out
end

-- The tag's place for a recipe that drops from a few kinds of creature: the first one's place.
function ns.DropPlaceOf(recipe)
	local d = ns.DropInfo(recipe)
	if not d or d.world or d.n > 3 then
		return nil
	end
	for _, x in ipairs(d) do
		local place = DropPlace(x)
		if place then
			return place
		end
	end
	return nil
end

-- Puts the game's map pin on where the recipe's commonest dropper stands. Returns its name.
function ns.PinDropper(recipe)
	local d = ns.DropInfo(recipe)
	if not d or d.world then
		return nil
	end
	for _, x in ipairs(d) do
		if type(x[2]) == "number" and Map.Pin(x[2], x[3], x[4], nil, x[1]) then
			return x[1], DropPlace(x)
		end
	end
	return nil
end

-- ------------------------------------------------------------------ recipes few trainers teach

-- 0.42.4 (owner, 2026-12-08: "where is dragonscale gauntlets learned? i dont see where its from"):
-- "Learn it from a trainer" read as any trainer of the profession, but only two teach Dragonscale
-- Gauntlets, and only to Dragonscale Leatherworkers. Trainers.lua's `taught` names the teachers of a
-- recipe only trainers teach and 6 or fewer do; `specs` the specialization some need and the quest
-- that grants it. Everything else stays "a trainer".

-- Whether the player knows a spell: true, false, or nil when the client will not say.
local function KnowsSpell(spell)
	local fn = C_SpellBook and C_SpellBook.IsSpellKnown
	if type(fn) ~= "function" then
		return nil
	end
	local ok, known = pcall(fn, spell)
	if not ok or Secret(known) or type(known) ~= "boolean" then
		return nil
	end
	return known
end

-- One NPC of Trainers.npcs placed against the player: { npc, name, title, side, spot, spotIndex,
-- yards } at its nearest spawn on the player's continent, else its first. nil for an unknown NPC.
local function Placed(id, continent, px, py)
	local npc = ns.Trainers.npcs[id]
	if type(npc) ~= "table" then
		return nil
	end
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
	if not best then
		return nil
	end
	return { npc = id, name = npc[1], title = npc.title, side = npc.side, spot = best, spotIndex = bestI, yards = bestYards }
end

-- Nearest first (those with no distance after, by name).
local function Nearer(a, b)
	if (a.yards ~= nil) ~= (b.yards ~= nil) then
		return a.yards ~= nil
	end
	if a.yards and a.yards ~= b.yards then
		return a.yards < b.yards
	end
	return a.name < b.name
end

-- Who teaches a recipe only a few trainers teach, or nil for any other recipe:
-- { mine = { teacher, ... }, other = { teacher, ... }, otherSide = "Horde", spec = { id, name, who,
--   line, known (true, false or nil), level, skill, quests = { giver, ... } } or nil }.
-- Each teacher is Placed's, with `place` filled in. mine are the player's side's (or either's), nearest
-- first; other the other side's. A specialization's quest givers are ordered the same way, the
-- player's side's first (level and skill: the lowest those ask).
function ns.WhereTaught(recipe)
	local T = ns.Trainers
	local rec = T and T.taught and T.taught[recipe]
	if type(rec) ~= "table" then
		return nil
	end
	local side = Side()
	local continent, px, py = Map.PlayerSpot()
	local out = { mine = {}, other = {} }
	for _, id in ipairs(rec) do
		local s = Placed(id, continent, px, py)
		if s then
			s.place = Place(s.npc, s.spotIndex, s.spot)
			if not s.side or not side or s.side == side then
				table.insert(out.mine, s)
			else
				table.insert(out.other, s)
				out.otherSide = s.side == "A" and "Alliance" or "Horde"
			end
		end
	end
	table.sort(out.mine, Nearer)
	table.sort(out.other, Nearer)
	local spec = rec.spec and T.specs and T.specs[rec.spec]
	if type(spec) == "table" then
		local quests, mine = {}, {}
		for i = 2, #spec do -- spec[1] is its name
			local q = spec[i]
			local s = Placed(q[1], continent, px, py)
			if s then
				s.place = Place(s.npc, s.spotIndex, s.spot)
				s.level, s.skill = q[2], q[3]
				table.insert(quests, s)
				if not s.side or not side or s.side == side then
					table.insert(mine, s)
				end
			end
		end
		quests = #mine > 0 and mine or quests
		table.sort(quests, Nearer)
		local level, skill
		for _, q in ipairs(quests) do
			level = level and math.min(level, q.level) or q.level
			skill = skill and math.min(skill, q.skill) or q.skill
		end
		out.spec = {
			id = rec.spec,
			name = SpellText(spec[1], rec.spec),
			who = spec.who or SpellText(spec[1], rec.spec),
			line = spec.line,
			known = KnowsSpell(rec.spec),
			level = level,
			skill = skill,
			quests = quests,
		}
	end
	return out
end

-- Whether the player cannot learn the recipe now, or at all: it needs a specialization they lack, or
-- only the other side's trainers teach it. False for every other recipe, and when the client does
-- not say whether they know the specialization: nothing is hidden on a guess.
function ns.CannotLearn(recipe)
	local t = ns.WhereTaught(recipe)
	if not t then
		return false
	end
	if t.spec and t.spec.known == false then
		return true
	end
	return #t.mine == 0 and #t.other > 0
end

-- "Peter Galen, Master Dragonscale Leatherworker, Azshara (1,240 yards)".
function ns.TeacherText(s)
	local text = s.name
	if s.title then
		text = text .. ", " .. s.title
	end
	local where = ns.WhereText(s)
	return where and (text .. ", " .. where) or text
end

-- Puts the game's map pin on the nearest teacher of the player's side. Returns the teacher or nil.
function ns.PinNearestTeacher(recipe)
	local t = ns.WhereTaught(recipe)
	local s = t and t.mine[1]
	if s and ns.PinTeacher(s) then
		return s
	end
	return nil
end
