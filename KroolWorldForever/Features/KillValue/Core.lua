-- Kill Value: expected gold per kill on creature tooltips, for WoW Forever.
-- Built for the Forever Mainline client (Interface 16001).
--
-- value(npc) = average coin drop + sum(drop chance x average stack x item price)
--
-- Two data layers, blended per item:
--   baseline  Data.lua, generated from the cmangos classic-db vanilla world database
--             ("Era baseline": Forever may have rebalanced loot and has creatures it lacks).
--   learned   the feature's saved slice (db.learned), recorded from the loot windows you open on corpses.
--     estimate = (observed + K * baseline) / (corpses + K)        K = PSEUDO_KILLS
--   With no baseline, observed-only estimates are used once MIN_OBSERVED corpses are looted.
--
-- Prices: best of vendor (client item info, else the baseline price) and, when Auctionator is
-- installed, its price minus the auction house cut. Never an AH price for bind-on-pickup or
-- poor-quality (grey) items; quest items are worth 0.
--
-- Gathering (Skinning, Herbalism, Mining on creatures) comes from the baseline's gathering list,
-- else (a creature Forever added, or one the baseline says does not skin but you skinned) from a
-- guess for its kind: the mean yield of baseline creatures of its type and family at its level
-- (Data.skinPrior), read from its tooltip. Your own gathering windows are learned per creature
-- (db.skins) and blended in the same way as loot. It joins the total when the player knows the
-- profession with enough skill; a gathering loot window is never learned as corpse loot.
--
-- Nodes (herbs, mining veins, fishing pools, and loot objects anyone opens such as Un'Goro's power
-- crystals, 0.59.0; Nodes.lua, generated) are valued the same way:
-- expected quantity per node (every mine of a vein counted) times the item's price. Baseline
-- only: nothing is learned from node loot.
--
-- Midnight restrictions: any value that might be secret is checked with issecretvalue before it
-- is read, and every entry point that touches game data is wrapped in pcall by its caller.

local _, root = ...
local ns = root.Feature("killvalue")

local FKV = {}
root.public.KillValue = FKV -- public API: KroolWorldForever.KillValue.GetKillValue(npcID)
ns.FKV = FKV

local PSEUDO_KILLS = 10 -- weight of the baseline, in corpses
local COIN_KILLS = 10 -- kills a creature needs before its coin counts toward its level band's factor
local COIN_SHRINK = 4 -- creatures at which a band's factor has half its pull (fewer pull toward 1)
local MIN_OBSERVED = 3 -- corpses needed to trust observed-only data
local CACHE_MAX = 64 -- per-NPC breakdowns held
local CACHE_TTL = 600 -- seconds a breakdown or price stays valid (an Auctionator scan clears it)
local OLD_SHARE = 0.1 -- a kill value is marked "old prices" when this much of it comes from old auction prices
local REPORT_TOP, REPORT_RARE = 10, 5 -- contributor rows kept per breakdown
local MAX_NPCS = 2500 -- learned creatures kept
local MAX_ITEMS = 100 -- learned item rows kept per creature
local RECENT_MAX = 200 -- looted corpse GUIDs remembered for dedupe (and as many gathered ones)
local PRIOR_REACH = 5 -- levels beyond a kind's guessed range that still take its nearest guess
local SEEN_MAX = 1000 -- creatures whose tooltip kind and level are held this session
local SKILL_TTL = 60 -- seconds before gathering skills are read again (SKILL_LINES_CHANGED also does)
-- Skill lines per gathering kind: the profession and its Forever child line (SkillLine, 1.60.1.70790).
local GATHER_SKILLS = { S = { 393, 2947 }, H = { 182, 2944 }, M = { 186, 2946 } }

FKV.PSEUDO_KILLS, FKV.MIN_OBSERVED = PSEUDO_KILLS, MIN_OBSERVED

FKV.DEFAULTS = {
	detail = 3, -- top-N contributor lines under the total (0 = none)
	vendor = true, -- vendor sell price as fallback and floor
	ah = true, -- use Auctionator prices when it is installed
	cut = 5, -- auction house cut in percent, taken off AH values
	rare = 0.001, -- drops with expected quantity below this (0.1%) go to a "rare drops" line
	gather = true, -- add the gathering value to the total when the player can gather the creature
	skin = false, -- also show the gathering value of creatures the player cannot gather (not in the total)
	friendly = false, -- show the line on friendly (non-attackable) creatures too
	nodes = true, -- value line on herb, mining vein, fishing pool and loot object tooltips
	creatures = true, -- value line on creature (unit) tooltips
	minvalue = 0, -- silver: a creature line is left out when the kill's total is below this (0 = always show)
	learn = true, -- record loot from corpses you open
	hello = true, -- login message
	immune = "mine", -- immunities on enemy tooltips: "mine" (what the class uses), "all" or "off"
}
-- (the tooltip line's on/off is the bundle's per-feature Enabled switch)

local cfg = {}
for k, v in pairs(FKV.DEFAULTS) do
	cfg[k] = v
end
FKV.cfg = cfg

local function Now()
	return GetTime and GetTime() or 0
end

local function Secret(v)
	return issecretvalue ~= nil and issecretvalue(v) and true or false
end

-- -------------------------------------------------------------------- guid

local function Split(s, sep)
	local parts, pos = {}, 1
	while true do
		local at = s:find(sep, pos, true)
		if not at then
			parts[#parts + 1] = s:sub(pos)
			return parts
		end
		parts[#parts + 1] = s:sub(pos, at - 1)
		pos = at + #sep
	end
end

-- "Creature-0-<server>-<instance>-<zone>-<npcID>-<spawn>". Forever obfuscates the server and
-- spawn parts, so only the kind and the 6th field are read. Returns npcID (or nil) and the
-- kind word. Pets, players, objects, secret and malformed values all give nil.
function FKV.ParseGUID(guid)
	if Secret(guid) or guid == nil or type(guid) ~= "string" then
		return nil
	end
	local parts = Split(guid, "-")
	local kind = parts[1]
	if kind ~= "Creature" and kind ~= "Vehicle" then
		return nil, kind
	end
	local field = parts[6]
	if not field or not field:match("^%d+$") then
		return nil, kind
	end
	local id = tonumber(field)
	if not id or id <= 0 then
		return nil, kind
	end
	return id, kind
end

-- "GameObject-0-<server>-<instance>-<zone>-<entry>-<spawn>": the template entry, or nil.
function FKV.ParseObjectGUID(guid)
	if Secret(guid) or type(guid) ~= "string" then
		return nil
	end
	local parts = Split(guid, "-")
	local field = parts[6]
	if parts[1] ~= "GameObject" or not field or not field:match("^%d+$") then
		return nil
	end
	local id = tonumber(field)
	return id and id > 0 and id or nil
end

-- -------------------------------------------------------------------- formatting

FKV.Money = root.Money -- Core/Prices.lua

function FKV.FmtQty(q)
	if q >= 1 then
		return ("x%.1f"):format(q)
	elseif q >= 0.01 then
		return ("%.0f%%"):format(q * 100)
	end
	return ("%.2f%%"):format(q * 100)
end

-- -------------------------------------------------------------------- baseline data

local mobCache, refCache = {}, {}

local function ParsePairs(s)
	local list = {}
	if not s or s == "" then
		return list
	end
	for id, q in s:gmatch("(%d+):([%d%.e%-]+)") do
		list[#list + 1] = { tonumber(id), tonumber(q) }
	end
	return list
end

local function GetRef(refId)
	local r = refCache[refId]
	if r then
		return r
	end
	r = ParsePairs(ns.Data and ns.Data.ref and ns.Data.ref[refId])
	refCache[refId] = r
	return r
end

local function ParseMob(s)
	local coin, drops, refs, skin, info = s:match("^([^|]*)|([^|]*)|([^|]*)|([^|]*)|?(.*)$")
	if not coin then
		return nil
	end
	local gather = "S"
	local g, rest = skin:match("^([HM]):(.*)$")
	if g then
		gather, skin = g, rest
	end
	local cmin, cmax = coin:match("^(%d+):(%d+)$")
	local lvl, rank, hp = info:match("^(%d+):(%d+):(%d+)$")
	return {
		coinMin = tonumber(cmin) or 0,
		coinMax = tonumber(cmax) or 0,
		drops = ParsePairs(drops),
		refs = ParsePairs(refs),
		skin = ParsePairs(skin),
		gather = gather,
		lvl = tonumber(lvl),
		rank = tonumber(rank),
		hp = tonumber(hp),
	}
end

local function GetMob(npcId)
	local m = mobCache[npcId]
	if m ~= nil then
		return m or nil
	end
	local s = ns.Data and ns.Data.mob and ns.Data.mob[npcId]
	m = s and ParseMob(s) or nil
	mobCache[npcId] = m or false
	return m
end

-- -------------------------------------------------------------------- gathering

local gatherItems -- itemId -> "S" | "H" | "M": what any baseline creature yields to gathering

local function GatherItems()
	if gatherItems then
		return gatherItems
	end
	gatherItems = {}
	for _, s in pairs((ns.Data and ns.Data.mob) or {}) do
		local seg = type(s) == "string" and s:match("^[^|]*|[^|]*|[^|]*|([^|]*)")
		if seg and seg ~= "" then
			local kind, rest = seg:match("^([HM]):(.*)$")
			kind, seg = kind or "S", rest or seg
			for id in seg:gmatch("(%d+):") do
				id = tonumber(id)
				gatherItems[id] = gatherItems[id] or kind
			end
		end
	end
	return gatherItems
end

-- Items the creature's baseline lists as corpse loot (direct drops and reference pools).
local function LootSet(npcId)
	local set, base = {}, GetMob(npcId)
	if base then
		for _, d in ipairs(base.drops) do
			set[d[1]] = true
		end
		for _, r in ipairs(base.refs) do
			for _, d in ipairs(GetRef(r[1])) do
				set[d[1]] = true
			end
		end
	end
	return set
end

-- Trade goods subclasses (Enum.ItemClass.Tradegoods) that gathering yields: 6 Leather (Skinning),
-- 7 Metal & Stone (Mining), 9 Herb. Forever's own skinning items (Fel Leather, Pristine Hide and
-- Pristine Scale, 248824 to 249429) are Leather there; no baseline creature yields them.
local TRADE_GATHER = { [6] = "S", [7] = "M", [9] = "H" }

local function ClassKind(itemId)
	if not (C_Item and C_Item.GetItemInfoInstant) then
		return nil
	end
	local ok, _, _, _, _, _, class, sub = pcall(C_Item.GetItemInfoInstant, itemId)
	if ok and not Secret(class) and not Secret(sub) and class == Enum.ItemClass.Tradegoods then
		return TRADE_GATHER[sub]
	end
	return nil
end

-- A gathering yield, not loot: some creature gathers into it (or, with byClass, it is leather,
-- ore, stone or a herb) and this one does not drop it. Checked against every creature, because
-- the baseline lacks some creatures' gathering lists.
local function GatherKind(itemId, loot, byClass)
	local kind = GatherItems()[itemId] or (byClass and ClassKind(itemId)) or nil
	if kind and not loot[itemId] then
		return kind
	end
	return nil
end

-- A loot window from Skinning, Herbalism or Mining on a corpse: no coins, and every item is a
-- gathering yield of the kind. Returns the kind, or nil for corpse loot.
local function GatherWindow(npcId, e)
	if e.coin > 0 then
		return nil
	end
	local loot, kind = LootSet(npcId), nil
	for id in pairs(e.items) do
		local k = GatherKind(id, loot, true)
		if not k or (kind and k ~= kind) then
			return nil
		end
		kind = k
	end
	return kind
end

local skills, skillsAt, skillSig = nil, nil, "" -- kind -> effective skill, 0 = not learned

local function ReadSkill(ids)
	local best = 0
	for _, id in ipairs(ids) do
		local ok, info = pcall(C_SkillInfo.GetSkillLineInfoByID, id)
		if ok and type(info) == "table" and not Secret(info.rank) and type(info.rank) == "number" then
			local mod = info.modifier
			if Secret(mod) or type(mod) ~= "number" then
				mod = 0
			end
			best = math.max(best, info.rank + mod)
		end
	end
	return best
end

-- Reads the player's gathering skills. Without C_SkillInfo they stay unknown (nil).
function FKV.RefreshSkills()
	skillsAt = Now()
	if not (C_SkillInfo and C_SkillInfo.GetSkillLineInfoByID) then
		skills, skillSig = nil, ""
		return
	end
	skills = {}
	for kind, ids in pairs(GATHER_SKILLS) do
		skills[kind] = ReadSkill(ids)
	end
	skillSig = skills.S .. ":" .. skills.H .. ":" .. skills.M
end

local function SkillSig()
	if not skillsAt or Now() - skillsAt > SKILL_TTL then
		FKV.RefreshSkills()
	end
	return skillSig
end

-- Effective skill (rank plus bonuses) in the profession that gathers `kind` ("S", "H", "M"):
-- 0 = not learned, nil = unknown.
function FKV.GatherSkill(kind)
	SkillSig()
	return skills and skills[kind]
end

-- Skill a creature of `level` needs, by the classic rule (cmangos): (level - 10) x 10 below
-- level 20, level x 5 from 20 on. A level 25 beast needs 125.
function FKV.GatherNeed(level)
	level = level or 1
	if level < 20 then
		return math.max(1, (level - 10) * 10)
	end
	return level * 5
end

-- Before 0.6.0 a corpse gathered before it was looted had the gathering yield recorded as its
-- loot. Strips those items once. The corpse count stays: such a corpse had nothing to loot.
-- Returns the number of creatures cleaned.
local function CleanGatherLoot(db)
	if db.gatherClean or not (ns.Data and ns.Data.mob) then
		return 0
	end
	db.gatherClean = true
	local cleaned = 0
	for npcId, rec in pairs(db.learned) do
		if type(rec) == "table" and type(rec.items) == "table" then
			local loot, hit = LootSet(npcId), false
			for id in pairs(rec.items) do
				if GatherKind(id, loot) then
					rec.items[id] = nil
					hit = true
				end
			end
			if hit then
				cleaned = cleaned + 1 -- AttachDB has just emptied the breakdown cache
			end
		end
	end
	return cleaned
end

-- -------------------------------------------------------------------- learned data

local recentList, recentSet = {}, {}
local skinList, skinSet = {}, {} -- gathered corpse GUIDs, for dedupe
local emptyList, emptySet = {}, {} -- kills counted with nothing to loot (FKV.RecordEmpty)

-- The era baseline's coin runs off by level on Forever (the owner's 129 creatures with 10+ kills:
-- observed / baseline 0.71 at levels 1-9 up to 2.25 at 40-49). A factor per 10 levels, from the
-- player's own creatures with COIN_KILLS or more kills: the geometric mean of observed over baseline
-- coin, pulled toward 1 while the band has few creatures. Built at load; nothing is hard-coded.
local coinFactor = {} -- [level div 10] = multiplier

function FKV.BuildCoinFactors(db)
	local sum, count = {}, {}
	for npcId, rec in pairs(db.learned or {}) do
		if type(rec) == "table" and type(rec.n) == "number" and rec.n >= COIN_KILLS and type(rec.coin) == "number" and rec.coin > 0 then
			local base = GetMob(npcId)
			local coin = base and base.lvl and (base.coinMin + base.coinMax) / 2 or 0
			if coin > 0 then
				local band = math.floor(base.lvl / 10)
				sum[band] = (sum[band] or 0) + math.log(rec.coin / rec.n / coin)
				count[band] = (count[band] or 0) + 1
			end
		end
	end
	coinFactor = {}
	for band, total in pairs(sum) do
		local c = count[band]
		coinFactor[band] = math.exp(total / (c + COIN_SHRINK)) -- mean log x c / (c + shrink)
	end
	FKV.coinFactors = coinFactor
end

-- What the baseline coin of a creature of this level is multiplied by (1 without learned data).
function FKV.CoinFactor(lvl)
	return type(lvl) == "number" and coinFactor[math.floor(lvl / 10)] or 1
end

-- Drops run off on Forever the same way, pool by pool and item by item (the owner's 189 creatures
-- with 10+ kills, 2026-12-05: the green world-drop pools up to 4.7 times the baseline, white world
-- gear a fifth to a third of it, 1 world recipe of 16 expected, 0 bags of 10; Copper and Tin Ore,
-- which 1.12 miners and kobolds drop, 0 of 67 expected). Two sets of factors from
-- the player's creatures with LOOT_KILLS or more kills: one per reference pool (shared tables:
-- world drops, greys, recipes, bags), one per item for creatures' own drops. Each is (seen +
-- LOOT_SHRINK) / (expected + LOOT_SHRINK), so little evidence stays near 1. An item a creature gets
-- from several sources counts toward each in proportion to what that source gives. Built at load;
-- they move every creature that shares the pool or the drop, killed or not. Checked on the owner's
-- data by building them from half the creatures: the other half's loot fit 7% better (Poisson
-- deviance).
local LOOT_KILLS = 10
local LOOT_SHRINK = 5
local poolFactor, itemFactor = {}, {}

function FKV.BuildLootFactors(db)
	local poolSeen, poolExp, itemSeen, itemExp = {}, {}, {}, {}
	for npcId, rec in pairs(db.learned or {}) do
		local base = type(rec) == "table" and type(rec.n) == "number" and rec.n >= LOOT_KILLS and type(rec.items) == "table" and GetMob(npcId)
		if base then
			local total = {} -- the baseline's expected quantity per item, every source together
			for _, d in ipairs(base.drops) do
				total[d[1]] = (total[d[1]] or 0) + d[2]
			end
			for _, r in ipairs(base.refs) do
				for _, d in ipairs(GetRef(r[1])) do
					total[d[1]] = (total[d[1]] or 0) + d[2] * r[2]
				end
			end
			local function Share(id, q) -- what was seen of `id`, credited to a source giving q of it
				local seenQ, all = rec.items[id], total[id]
				return seenQ and all and all > 0 and seenQ * q / all or 0
			end
			for _, d in ipairs(base.drops) do
				itemExp[d[1]] = (itemExp[d[1]] or 0) + d[2] * rec.n
				itemSeen[d[1]] = (itemSeen[d[1]] or 0) + Share(d[1], d[2])
			end
			for _, r in ipairs(base.refs) do
				local ref = r[1]
				for _, d in ipairs(GetRef(ref)) do
					local q = d[2] * r[2]
					poolExp[ref] = (poolExp[ref] or 0) + q * rec.n
					poolSeen[ref] = (poolSeen[ref] or 0) + Share(d[1], q)
				end
			end
		end
	end
	poolFactor, itemFactor = {}, {}
	for ref, e in pairs(poolExp) do
		poolFactor[ref] = (poolSeen[ref] + LOOT_SHRINK) / (e + LOOT_SHRINK)
	end
	for id, e in pairs(itemExp) do
		itemFactor[id] = (itemSeen[id] + LOOT_SHRINK) / (e + LOOT_SHRINK)
	end
	FKV.poolFactors, FKV.itemFactors = poolFactor, itemFactor
end

-- What a reference pool's (or a creature's own drop of an item) baseline is multiplied by.
function FKV.PoolFactor(ref)
	return poolFactor[ref] or 1
end
function FKV.ItemFactor(id)
	return itemFactor[id] or 1
end

-- Called with the feature's saved slice once it exists (and by tests after swapping it).
function FKV.AttachDB(db)
	ns.db = db
	for k, v in pairs(FKV.DEFAULTS) do
		if db[k] == nil then
			db[k] = v
		end
	end
	cfg = db -- the generic settings panel writes into this table, so it is the live config
	FKV.cfg = db
	FKV.ClearPriceCache()
	db.learned = db.learned or {}
	db.recent = db.recent or {}
	recentList, recentSet = db.recent, {}
	for _, g in ipairs(recentList) do
		recentSet[g] = true
	end
	db.skins = db.skins or {}
	db.recentSkin = db.recentSkin or {}
	skinList, skinSet = db.recentSkin, {}
	for _, g in ipairs(skinList) do
		skinSet[g] = true
	end
	db.recentEmpty = db.recentEmpty or {}
	emptyList, emptySet = db.recentEmpty, {}
	for _, g in ipairs(emptyList) do
		emptySet[g] = true
	end
	FKV.learnedRev = (FKV.learnedRev or 0) + 1 -- the drop search rebuilds its learned index
	FKV.cleaned = CleanGatherLoot(db) -- creatures cleaned now (reported at login)
	FKV.BuildCoinFactors(db)
	FKV.BuildLootFactors(db)
end

local names = {} -- npc -> the name its tooltip showed this session (bounded like `seen`)
local nameCount = 0

local function Learned(npcId)
	local rec = ns.db and ns.db.learned and ns.db.learned[npcId]
	if rec and rec.n and rec.n > 0 then
		return rec
	end
	return nil
end
FKV.GetLearned = Learned

local function EvictNPCs(keep)
	local count, worst, worstN = 0, nil, nil
	for id, rec in pairs(ns.db.learned) do
		count = count + 1
		if id ~= keep and (not worstN or rec.n < worstN) then
			worst, worstN = id, rec.n
		end
	end
	if count > MAX_NPCS and worst then
		ns.db.learned[worst] = nil
	end
end

local function TrimItems(rec, keep)
	local count, worst, worstQ = 0, nil, nil
	for id, q in pairs(rec.items) do
		count = count + 1
		if id ~= keep and (not worstQ or q < worstQ) then
			worst, worstQ = id, q
		end
	end
	if count > MAX_ITEMS and worst then
		rec.items[worst] = nil
	end
end

-- Counts one looted corpse. Returns false when the GUID was already counted (reopened window,
-- LOOT_READY plus LOOT_OPENED, skinning after looting) or there is nowhere to store it. A corpse
-- already counted as a kill with nothing to loot (FKV.RecordEmpty) had loot after all: its loot
-- joins that kill, which stops counting as empty.
function FKV.RecordCorpse(npcId, guid, coin, items)
	if not (ns.db and ns.db.learned) or not npcId or type(guid) ~= "string" then
		return false
	end
	if recentSet[guid] then
		return false
	end
	recentSet[guid] = true
	recentList[#recentList + 1] = guid
	while #recentList > RECENT_MAX do
		recentSet[table.remove(recentList, 1)] = nil
	end
	local wasEmpty = emptySet[guid]
	emptySet[guid] = nil -- its emptyList entry goes when the list is trimmed
	local rec = ns.db.learned[npcId]
	if not rec then
		rec = { n = 0, coin = 0, items = {} }
		ns.db.learned[npcId] = rec
		EvictNPCs(npcId)
	end
	rec.name = rec.name or names[npcId] -- for the drop search, when QuestieDB cannot name it
	FKV.learnedRev = (FKV.learnedRev or 0) + 1
	if wasEmpty and rec.n > 0 and (rec.empty or 0) > 0 then
		rec.empty = rec.empty - 1
	else
		rec.n = rec.n + 1
	end
	rec.coin = rec.coin + (coin or 0)
	for id, q in pairs(items or {}) do
		rec.items[id] = (rec.items[id] or 0) + q
		TrimItems(rec, id)
	end
	FKV.Invalidate(npcId)
	return true
end

-- -------------------------------------------------------------------- kills with nothing to loot

-- A corpse with nothing on it opens no loot window. Until 0.50.3 only corpses with loot counted, so a
-- creature that often leaves nothing read high, and a drop Forever took off a creature with no coin
-- never faded (Whirlwind Stormwalker: the baseline's 84% Elemental Air, none in the owner's 6 kills,
-- 2026-12-16). Now your own killing blow (PARTY_KILL by you or your pet), played solo, on a creature
-- you have the tap on is looked at again EMPTY_DELAY seconds later (the server marks a corpse
-- lootable as it dies): CanLootUnit's hasLoot false is a kill with nothing to loot. Only for a
-- creature with a baseline or learned loot, so a critter or a totem gets no record. Not in a group:
-- a party member may loot the corpse first, or the loot may be theirs.
local EMPTY_DELAY = 2

-- Counts a kill whose corpse had nothing to loot. Returns false when the GUID was already counted
-- or the creature has neither a baseline nor learned loot.
function FKV.RecordEmpty(npcId, guid)
	if not (ns.db and ns.db.learned) or not npcId or type(guid) ~= "string" then
		return false
	end
	if recentSet[guid] or emptySet[guid] then
		return false
	end
	local rec = ns.db.learned[npcId]
	if not rec then
		if not GetMob(npcId) then
			return false
		end
		rec = { n = 0, coin = 0, items = {} }
		ns.db.learned[npcId] = rec
		EvictNPCs(npcId)
	end
	emptySet[guid] = true
	emptyList[#emptyList + 1] = guid
	while #emptyList > RECENT_MAX do
		emptySet[table.remove(emptyList, 1)] = nil
	end
	rec.name = rec.name or names[npcId]
	FKV.learnedRev = (FKV.learnedRev or 0) + 1
	rec.n = rec.n + 1
	rec.empty = (rec.empty or 0) + 1
	FKV.Invalidate(npcId)
	return true
end

-- The unit token a creature that just died is still on, or nil.
local function KillToken(guid)
	local function on(token)
		local ok, g = pcall(UnitGUID, token)
		return ok and not Secret(g) and g == guid
	end
	for _, token in ipairs({ "target", "mouseover", "focus" }) do
		if on(token) then
			return token
		end
	end
	for i = 1, 40 do
		if on("nameplate" .. i) then
			return "nameplate" .. i
		end
	end
	return nil
end

local function Mine(attacker)
	for _, token in ipairs({ "player", "pet" }) do
		local ok, g = pcall(UnitGUID, token)
		if ok and not Secret(g) and g ~= nil and g == attacker then
			return true
		end
	end
	return false
end

-- PARTY_KILL. Schedules the look at the corpse when the kill is yours. Returns true when it did.
function FKV.OnPartyKill(attacker, target)
	if not (ns.db and cfg.learn) or Secret(attacker) or Secret(target) or type(target) ~= "string" then
		return false
	end
	if not (C_Timer and C_Timer.After and CanLootUnit and IsInGroup and UnitIsTapDenied) then
		return false
	end
	if not Mine(attacker) then
		return false
	end
	local okG, grouped = pcall(IsInGroup)
	if not okG or Secret(grouped) or grouped ~= false then
		return false
	end
	local npcId = FKV.ParseGUID(target)
	if not npcId or not (Learned(npcId) or GetMob(npcId)) then
		return false
	end
	local token = KillToken(target)
	if not token then
		return false
	end
	local okT, denied = pcall(UnitIsTapDenied, token)
	if not okT or Secret(denied) or denied ~= false then
		return false
	end
	local okC, controlled = pcall(UnitPlayerControlled, token)
	if not okC or Secret(controlled) or controlled ~= false then
		return false
	end
	C_Timer.After(EMPTY_DELAY, function()
		root.Try(ns, "empty corpse", FKV.CheckEmpty, npcId, target)
	end)
	return true
end

-- The look at the corpse: counts it when it has nothing to loot. Returns true when it counted.
function FKV.CheckEmpty(npcId, guid)
	if not (ns.enabled and ns.db and cfg.learn) then
		return false
	end
	local ok, hasLoot = pcall(CanLootUnit, guid)
	if not ok or Secret(hasLoot) or hasLoot ~= false then
		return false
	end
	return FKV.RecordEmpty(npcId, guid)
end

-- Kills counted with nothing to loot, over every learned creature.
function FKV.EmptyKills()
	local n = 0
	for _, rec in pairs((ns.db and ns.db.learned) or {}) do
		n = n + (type(rec) == "table" and type(rec.empty) == "number" and rec.empty or 0)
	end
	return n
end

-- -------------------------------------------------------------------- what the tooltip saw

-- Per creature, this session: its kind ("type:family", the client's creature type and family
-- ids, as Data.skinPrior is keyed) and the highest level seen. A Forever creature has no baseline
-- level or kind; its tooltip gives both. db.skins keeps them for creatures you have gathered.
local seen, seenCount = {}, 0

local function Plain(v)
	if Secret(v) then
		return nil
	end
	return v
end

-- Reads the hovered unit's creature type, family and level. Any secret value reads as unknown.
function FKV.NoteUnit(npcId, unit)
	if not npcId or type(unit) ~= "string" then
		return
	end
	local okN, name = pcall(UnitName, unit)
	if okN and not Secret(name) and type(name) == "string" and name ~= "" and names[npcId] ~= name then
		if names[npcId] == nil then
			if nameCount >= SEEN_MAX then
				names, nameCount = {}, 0
			end
			nameCount = nameCount + 1
		end
		names[npcId] = name
		local rec = ns.db and ns.db.learned and ns.db.learned[npcId]
		if type(rec) == "table" and rec.name ~= name then
			rec.name = name
			FKV.learnedRev = (FKV.learnedRev or 0) + 1
		end
	end
	local okT, _, typeId = pcall(UnitCreatureType, unit)
	local okF, _, familyId = pcall(UnitCreatureFamily, unit)
	local okL, level = pcall(UnitLevel, unit)
	typeId, familyId, level = okT and Plain(typeId), okF and Plain(familyId), okL and Plain(level)
	if type(typeId) ~= "number" then
		return
	end
	local kind = typeId .. ":" .. (type(familyId) == "number" and familyId or 0)
	local s = seen[npcId]
	level = type(level) == "number" and level > 0 and level or nil
	if s and s.k == kind and (not level or (s.lvl and s.lvl >= level)) then
		return
	end
	if not s then
		if seenCount >= SEEN_MAX then
			seen, seenCount = {}, 0
		end
		seenCount = seenCount + 1
		s = {}
		seen[npcId] = s
	end
	s.k = kind
	if level and (not s.lvl or level > s.lvl) then
		s.lvl = level
	end
	local rec = ns.db and ns.db.skins and ns.db.skins[npcId]
	if type(rec) == "table" then
		rec.k, rec.lvl = s.k, math.max(rec.lvl or 0, s.lvl or 0)
	end
	FKV.Invalidate(npcId)
end

-- Kind and level for a creature: this session's tooltip, else what its gathering record kept
-- (also when this session's tooltip gave no level).
local function UnitInfo(npcId)
	local s = seen[npcId]
	if s and s.lvl then
		return s
	end
	local rec = ns.db and ns.db.skins and ns.db.skins[npcId]
	if type(rec) == "table" and rec.k then
		return rec
	end
	return s
end
FKV.UnitInfo = UnitInfo

local function GatheredRec(npcId)
	local rec = ns.db and ns.db.skins and ns.db.skins[npcId]
	if type(rec) == "table" and type(rec.n) == "number" and rec.n > 0 and type(rec.items) == "table" then
		return rec
	end
	return nil
end
FKV.GetGathered = GatheredRec

-- Counts one gathered corpse (a Skinning, Herbalism or Mining window) and what it gave. The same
-- caps as loot: MAX_NPCS creatures, MAX_ITEMS items each, the last RECENT_MAX corpses deduped.
function FKV.RecordSkin(npcId, guid, kind, items)
	if not (ns.db and ns.db.skins) or not npcId or type(guid) ~= "string" or skinSet[guid] then
		return false
	end
	skinSet[guid] = true
	skinList[#skinList + 1] = guid
	while #skinList > RECENT_MAX do
		skinSet[table.remove(skinList, 1)] = nil
	end
	local skins = ns.db.skins
	local rec = skins[npcId]
	if type(rec) ~= "table" or type(rec.items) ~= "table" then
		rec = { n = 0, items = {} }
		skins[npcId] = rec
		local count, worst, worstN = 0, nil, nil
		for id, r in pairs(skins) do
			count = count + 1
			if id ~= npcId and (not worstN or (r.n or 0) < worstN) then
				worst, worstN = id, r.n or 0
			end
		end
		if count > MAX_NPCS and worst then
			skins[worst] = nil
		end
	end
	rec.n = (rec.n or 0) + 1
	rec.kind = kind
	local s = seen[npcId]
	if s then
		rec.k, rec.lvl = s.k, math.max(rec.lvl or 0, s.lvl or 0)
	end
	for id, q in pairs(items or {}) do
		rec.items[id] = (rec.items[id] or 0) + q
		TrimItems(rec, id)
	end
	FKV.Invalidate(npcId)
	return true
end

-- A loot window opened on a live creature is a pickpocket, not a corpse.
local function IsLiveUnit(guid)
	for _, token in ipairs({ "target", "mouseover", "focus" }) do
		local ok, g = pcall(UnitGUID, token)
		if ok and not Secret(g) and g == guid then
			local ok2, dead = pcall(UnitIsDead, token)
			if ok2 and not Secret(dead) and dead == false then
				return true
			end
		end
	end
	return false
end

-- Reads the open loot window and attributes every slot to its source corpse. Only creature
-- GUIDs count (fishing, objects and item containers have other kinds). Any secret value
-- aborts the whole capture. A gathering window is not loot when the player knows that
-- gathering profession (or it cannot be told): it is recorded as gathering instead (skinning
-- first means the corpse had nothing to loot, or someone else looted it).
-- Returns the number of corpses newly recorded as loot (gathered ones are in db.skins).
function FKV.CaptureLoot()
	if not (ns.db and cfg.learn) then
		return 0
	end
	if IsFishingLoot then
		local fishing = IsFishingLoot()
		if Secret(fishing) or fishing then -- secret first: even a truth test on a secret errors
			return 0
		end
	end
	local num = GetNumLootItems()
	if Secret(num) or type(num) ~= "number" or num < 1 then
		return 0
	end
	local per, order = {}, {}
	local function entry(guid)
		local e = per[guid]
		if not e then
			e = { coin = 0, items = {} }
			per[guid] = e
			order[#order + 1] = guid
		end
		return e
	end
	local Slot = Enum.LootSlotType
	for slot = 1, num do
		local kind = GetLootSlotType(slot)
		if Secret(kind) then
			return 0
		end
		if kind == Slot.Item or kind == Slot.Money then
			local src = { GetLootSourceInfo(slot) }
			local itemId
			if kind == Slot.Item then
				local link = GetLootSlotLink(slot)
				if Secret(link) then
					return 0
				end
				itemId = type(link) == "string" and tonumber(link:match("item:(%d+)")) or nil
			end
			for i = 1, #src, 2 do
				local guid, q = src[i], src[i + 1]
				if Secret(guid) or Secret(q) then
					return 0
				end
				if type(guid) == "string" then
					local e = entry(guid)
					q = type(q) == "number" and q or 0
					if kind == Slot.Money then
						e.coin = e.coin + q
					elseif itemId then
						e.items[itemId] = (e.items[itemId] or 0) + math.max(q, 1)
					end
				end
			end
		end
	end
	local recorded = 0
	for _, guid in ipairs(order) do
		local npcId = FKV.ParseGUID(guid)
		if npcId and not IsLiveUnit(guid) then
			local e = per[guid]
			local kind = GatherWindow(npcId, e)
			local gathered = kind ~= nil and FKV.GatherSkill(kind) ~= 0
			if gathered then
				FKV.RecordSkin(npcId, guid, kind, e.items)
			elseif FKV.RecordCorpse(npcId, guid, e.coin, e.items) then
				recorded = recorded + 1
			end
		end
	end
	return recorded
end

-- -------------------------------------------------------------------- blending

-- Estimated quantity per kill. `baseline` is nil when the creature has no baseline entry.
-- Returns the estimate and a source word: "baseline", "blended", "learned" or nil (not enough data).
function FKV.Blend(observed, corpses, baseline)
	corpses = corpses or 0
	if baseline ~= nil then
		local est = ((observed or 0) + PSEUDO_KILLS * baseline) / (corpses + PSEUDO_KILLS)
		return est, corpses > 0 and "blended" or "baseline"
	end
	if corpses >= MIN_OBSERVED then
		return (observed or 0) / corpses, "learned"
	end
	return nil, nil
end

-- What the tooltip would count per kill of `itemId` from creature `npcId`: baseQ is the baseline
-- quantity (nil when the baseline lacks the item). Returns the estimate (nil: too little seen),
-- the item quantity you have seen and your corpse count. The drop search shows the same number.
function FKV.DropEstimate(npcId, itemId, baseQ)
	local L = Learned(npcId)
	local n = L and L.n or 0
	local itemBase = baseQ
	if itemBase == nil and n < MIN_OBSERVED and GetMob(npcId) then
		itemBase = 0 -- as Compute: a baseline of 0 for an item the baseline lacks, until trusted
	end
	local seenQ = L and type(L.items) == "table" and L.items[itemId] or 0
	return (FKV.Blend(seenQ, n, itemBase)), seenQ, n
end

-- -------------------------------------------------------------------- prices

local priceCache = {} -- itemId -> { t, sig, price, src }
local requested, pending = {}, {} -- item load requests already sent / still outstanding

local function Sig()
	return table.concat({
		tostring(cfg.vendor),
		tostring(cfg.ah),
		tostring(cfg.cut),
		tostring(cfg.rare),
		tostring(cfg.detail),
		tostring(cfg.skin),
		tostring(cfg.gather),
		SkillSig(),
	}, "|")
end

-- Auctionator is optional (Core/Prices.lua checks every step).
function FKV.AuctionPrice(itemId)
	return root.AuctionPrice(itemId)
end

-- Quality, bonding, vendor price, quest flag. Client item info when cached; otherwise ask the
-- client to load it and fall back to the baseline tables.
local function ItemFacts(itemId)
	local ok, name, _, quality, _, _, _, _, _, _, _, sellPrice, classID, _, bindType =
		pcall(C_Item.GetItemInfo, itemId)
	if ok and name then
		-- A Quest-class item that is not bound trades like any other: the Map Fragments in Tanaris'
		-- Pirate's Footlocker sell at auction (0.49.4).
		return quality, bindType or 0, sellPrice or 0, classID == 12 and (bindType or 0) ~= 0
	end
	if not requested[itemId] then
		requested[itemId] = true
		pending[itemId] = true
		pcall(C_Item.RequestLoadItemDataByID, itemId)
	end
	local D, N = ns.Data, ns.Nodes
	local meta = (D and D.meta and D.meta[itemId]) or (N and N.meta and N.meta[itemId])
	local sell = (D and D.sell and D.sell[itemId]) or (N and N.sell and N.sell[itemId])
	if meta then
		return math.floor(meta / 16), meta % 16, sell or 0, false
	end
	return nil, nil, sell, false
end

-- What opening a container gives, in copper: its coin and the priced items inside, by the
-- baseline's Data.contents (0.49.4). nil when it holds nothing or is being priced already.
local opening = {}
local function ContentsValue(itemId)
	local s = ns.Data and ns.Data.contents and ns.Data.contents[itemId]
	if type(s) ~= "string" or opening[itemId] then
		return nil
	end
	local coin, items = s:match("^([^|]*)|(.*)$")
	local lo, hi = (coin or ""):match("^(%d+):(%d+)$")
	local total = lo and (tonumber(lo) + tonumber(hi)) / 2 or 0
	opening[itemId] = true
	for _, p in ipairs(ParsePairs(items)) do
		local price = FKV.Price(p[1])
		if price then
			total = total + p[2] * price
		end
	end
	opening[itemId] = nil
	return total > 0 and total or nil
end

-- Unit price in copper and its source ("ah", "vendor", "quest", "contents"), or nil when unknown.
-- For an auction price, also the days since Auctionator last saw the item (nil when it cannot say).
-- A container is worth the better of itself and what opening it gives.
local function PriceUncached(itemId)
	local quality, bind, vendor, isQuest = ItemFacts(itemId)
	if bind == 4 or isQuest then
		return 0, "quest"
	end
	local best, src, age
	if cfg.ah and bind ~= 1 and quality ~= 0 then
		local ah = FKV.AuctionPrice(itemId)
		if ah then
			best, src, age = ah * (1 - (cfg.cut or 0) / 100), "ah", root.AuctionAge(itemId)
		end
	end
	if cfg.vendor and vendor and vendor > 0 and (not best or vendor > best) then
		best, src, age = vendor, "vendor", nil
	end
	local inside = ContentsValue(itemId)
	if inside and (not best or inside > best) then
		best, src, age = inside, "contents", nil
	end
	return best, src, age
end

function FKV.Price(itemId)
	local sig, now = Sig(), Now()
	local hit = priceCache[itemId]
	if hit and hit.sig == sig and now - hit.t < CACHE_TTL then
		return hit.price, hit.src, hit.age
	end
	local price, src, age = PriceUncached(itemId)
	priceCache[itemId] = { t = now, sig = sig, price = price, src = src, age = age }
	return price, src, age
end

-- -------------------------------------------------------------------- compute

local computeCache, computeCount = {}, 0
local nodeCache, nodeValues = {}, {} -- name -> parsed node; name -> { t, sig, acc }

function FKV.Invalidate(npcId)
	if computeCache[npcId] then
		computeCache[npcId] = nil
		computeCount = computeCount - 1
	end
end

function FKV.ClearPriceCache()
	priceCache = {}
	computeCache, computeCount = {}, 0
	nodeValues = {}
end

function FKV.ClearCaches()
	FKV.ClearPriceCache()
	mobCache, refCache, gatherItems, nodeCache = {}, {}, nil, {}
	skillsAt = nil
	seen, seenCount = {}, 0
end

-- Called when the client delivers item data we asked for: prices that fell back to the
-- baseline may now differ, so drop the caches once per outstanding item.
function FKV.ItemLoaded(itemId)
	if pending[itemId] then
		pending[itemId] = nil
		FKV.ClearPriceCache()
	end
end

local function AddQty(acc, id, qty)
	local c = acc.byItem[id]
	if c then
		c.qty = c.qty + qty
	else
		c = { id = id, qty = qty }
		acc.byItem[id] = c
		acc.all[#acc.all + 1] = c
	end
end

local function ByValue(a, b)
	if a.value ~= b.value then
		return a.value > b.value
	end
	return a.id < b.id
end

-- The skinning guess for a creature's kind at its level (Data.skinPrior), or nil: the nearest
-- guessed level within PRIOR_REACH. Only kinds that nearly always skin have guesses.
local function SkinPrior(info)
	local byLevel = info and info.k and ns.Data and ns.Data.skinPrior and ns.Data.skinPrior[info.k]
	local lvl = info and info.lvl
	if type(byLevel) ~= "table" or type(lvl) ~= "number" or lvl < 1 then
		return nil
	end
	for d = 0, PRIOR_REACH do
		local s = byLevel[lvl - d] or byLevel[lvl + d]
		if s then
			return ParsePairs(s)
		end
	end
	return nil
end

-- Gathering yield per corpse, item by item, into acc: skin (value), gather (kind), skinSrc
-- ("baseline", "guess" or "skins"), skins (corpses you gathered), need and canGather.
-- The baseline's gathering list is the prior; without one, the guess for the creature's kind,
-- but for a baseline creature only once you have gathered it (the baseline says it does not
-- skin). Your gathered corpses blend in as loot does; with no prior they count from
-- MIN_OBSERVED on. Returns the part of the value priced from old auction data and its age.
local function AddGathering(acc, npcId, base)
	local G = GatheredRec(npcId)
	local n = G and G.n or 0
	local prior, kind, src
	if base and #base.skin > 0 then
		prior, kind, src = base.skin, base.gather, "baseline"
	elseif not base or n > 0 then
		local guess = SkinPrior(UnitInfo(npcId))
		if guess and (not G or G.kind == "S") then
			prior, kind, src = guess, "S", "guess"
		end
	end
	if G and not kind then
		kind = G.kind
	end
	local qty, ids = {}, {}
	for _, d in ipairs(prior or {}) do
		qty[d[1]] = (qty[d[1]] or 0) + d[2]
		ids[d[1]] = true
	end
	if G and G.kind == kind then
		for id in pairs(G.items) do
			ids[id] = true
		end
	else
		n = 0 -- gathered another way than the prior says: the prior alone
	end
	local old, oldAge = 0, nil
	for id in pairs(ids) do
		local itemPrior = qty[id]
		if prior and itemPrior == nil and n < MIN_OBSERVED then
			itemPrior = 0
		end
		local est = FKV.Blend(n > 0 and G.items[id] or 0, n, itemPrior)
		if est and est > 0 then
			local price, _, age = FKV.Price(id)
			if price then
				acc.skin = acc.skin + est * price
				if root.AuctionStale(age) then
					old, oldAge = old + est * price, math.max(oldAge or 0, age)
				end
			end
		end
	end
	if acc.skin <= 0 then
		return 0, nil
	end
	acc.gather = kind or "S"
	acc.skins = n
	acc.skinSrc = n > 0 and "skins" or src
	local info = UnitInfo(npcId)
	acc.lvl = acc.lvl or (info and type(info.lvl) == "number" and info.lvl > 0 and info.lvl) or nil
	local skill = FKV.GatherSkill(acc.gather)
	if skill and skill > 0 then
		acc.need = FKV.GatherNeed(acc.lvl)
		acc.canGather = skill >= acc.need
	end
	return old, oldAge
end

-- Returns nil (nothing known) or a breakdown:
--   { total, gold, loot, rare, skin, gather, need, canGather, skinCounted, known, unknown,
--     kills, source, top = { {id, qty, value, src, age}... }, raretop = { same, below the rare threshold },
--     stale, staleValue }
-- stale: days old of the oldest old auction price, set when old prices make up a tenth of the total.
-- source: "baseline" | "blended" | "learned" | "learning" (then total is nil).
-- total = gold + loot, plus skin when skinCounted (the player can gather it and the option is on).
-- need/canGather are set when the player knows the profession; rare drops stay outside the total.
function FKV.Compute(npcId)
	local sig, now = Sig(), Now()
	local hit = computeCache[npcId]
	if hit and hit.sig == sig and now - hit.t < CACHE_TTL then
		return hit.acc
	end
	local base = GetMob(npcId)
	local L = Learned(npcId)
	local n = L and L.n or 0
	local acc
	if not base and n < MIN_OBSERVED then
		-- Too little loot to say, but its skinning may be known (gathered, or guessed for its kind).
		acc = { learning = true, source = "learning", kills = n, known = 0, unknown = 0, top = {}, raretop = {}, skin = 0 }
		AddGathering(acc, npcId, nil)
		if n == 0 and acc.skin <= 0 then
			return nil
		end
	else
		acc = {
			rare = 0,
			loot = 0,
			skin = 0,
			known = 0,
			unknown = 0,
			kills = n,
			top = {},
			raretop = {},
			all = {},
			byItem = {},
			gather = base and base.gather or "S",
			lvl = base and base.lvl,
			rank = base and base.rank,
			hp = base and base.hp,
		}
		-- baseline quantities per item (an item can arrive via several pools)
		local baseQty = {}
		if base then -- with the learned factors for Forever (FKV.BuildLootFactors)
			for _, d in ipairs(base.drops) do
				baseQty[d[1]] = (baseQty[d[1]] or 0) + d[2] * FKV.ItemFactor(d[1])
			end
			for _, r in ipairs(base.refs) do
				local f = FKV.PoolFactor(r[1])
				for _, d in ipairs(GetRef(r[1])) do
					baseQty[d[1]] = (baseQty[d[1]] or 0) + d[2] * r[2] * f
				end
			end
		end
		local source
		local coinBase = base and (base.coinMin + base.coinMax) / 2 * FKV.CoinFactor(base.lvl) or nil
		acc.gold, source = FKV.Blend(L and L.coin or 0, n, coinBase)
		acc.source = source
		local ids = {}
		for id in pairs(baseQty) do
			ids[id] = true
		end
		if L then
			for id in pairs(L.items) do
				ids[id] = true
			end
		end
		for id in pairs(ids) do
			-- An item the baseline lacks (Forever added it) is judged by what was seen once the
			-- creature has MIN_OBSERVED corpses, as for a creature with no baseline: a baseline of
			-- 0 would pull an always-dropping item down to observed / (n + K).
			local itemBase
			if base then
				itemBase = baseQty[id]
				if itemBase == nil and n < MIN_OBSERVED then
					itemBase = 0
				end
			end
			local est = FKV.Blend(L and L.items[id] or 0, n, itemBase)
			if est and est > 0 then
				AddQty(acc, id, est)
			end
		end
		for _, c in ipairs(acc.all) do
			local price, src, age = FKV.Price(c.id)
			if price then
				c.value, c.src, c.age = c.qty * price, src, age
				acc.known = acc.known + 1
				if c.qty < cfg.rare then
					acc.rare = acc.rare + c.value
					acc.raretop[#acc.raretop + 1] = c
				else
					acc.loot = acc.loot + c.value
					acc.top[#acc.top + 1] = c
				end
			else
				acc.unknown = acc.unknown + 1
			end
		end
		-- skinning value, and the part of it priced from old auction data
		local skinOld, skinAge = AddGathering(acc, npcId, base)
		acc.total = acc.gold + acc.loot
		if acc.skin > 0 and acc.canGather and cfg.gather then
			acc.skinCounted = true
			acc.total = acc.total + acc.skin
		end
		-- Old prices: the part of the total priced from auction data over root.STALE_DAYS old.
		local old, oldest = 0, nil
		for _, c in ipairs(acc.top) do
			if root.AuctionStale(c.age) then
				old, oldest = old + c.value, math.max(oldest or 0, c.age)
			end
		end
		if acc.skinCounted and skinAge then
			old, oldest = old + skinOld, math.max(oldest or 0, skinAge)
		end
		if oldest and acc.total > 0 and old >= OLD_SHARE * acc.total then
			acc.stale, acc.staleValue = oldest, old
		end
		table.sort(acc.top, ByValue)
		table.sort(acc.raretop, ByValue)
		acc.byItem, acc.all = nil, nil
		local keepTop = math.max(REPORT_TOP, cfg.detail or 0)
		while #acc.top > keepTop do
			table.remove(acc.top)
		end
		while #acc.raretop > REPORT_RARE do
			table.remove(acc.raretop)
		end
	end
	if not computeCache[npcId] then
		if computeCount >= CACHE_MAX then
			computeCache, computeCount = {}, 0
		end
		computeCount = computeCount + 1
	end
	computeCache[npcId] = { t = now, sig = sig, acc = acc }
	return acc
end

function FKV.CacheStats()
	return computeCount
end

-- Public: expected copper per kill, or nil.
function FKV.GetKillValue(npcId)
	local ok, acc = pcall(FKV.Compute, npcId)
	return ok and acc and acc.total or nil
end

function FKV.SourceTag(acc)
	if acc.source == "baseline" then
		return "baseline"
	elseif acc.source == "learned" then
		return ("learned, %d kills"):format(acc.kills or 0)
	elseif acc.source == "blended" then
		return "blended"
	elseif (acc.kills or 0) == 0 then
		return "no loot seen yet" -- a creature known only by its skinning
	end
	return ("learning (%d kills)"):format(acc.kills or 0)
end

-- -------------------------------------------------------------------- nodes

-- Nodes.node[name] = "kind:skill:opens|item:qty,..." (see Nodes.lua). Returns the parsed node or nil.
local function GetNode(name)
	if type(name) ~= "string" then
		return nil
	end
	local n = nodeCache[name]
	if n then
		return n
	end
	-- Every hovered object passes through here (mailboxes, chairs): only real nodes are cached.
	local s = ns.Nodes and ns.Nodes.node and ns.Nodes.node[name]
	local kind, skill, opens, items
	if type(s) == "string" then
		kind, skill, opens, items = s:match("^([HMFO]):(%d+):([%d%.]+)|(.*)$")
	end
	if not kind then
		return nil
	end
	n = { kind = kind, skill = tonumber(skill), opens = tonumber(opens), items = ParsePairs(items) }
	nodeCache[name] = n
	return n
end

-- The node name for a GameObject template entry (from a GUID), or nil.
function FKV.NodeById(entry)
	return entry and ns.Nodes and ns.Nodes.id and ns.Nodes.id[entry] or nil
end

-- The node's exact name for any capitalization ("copper vein" from a slash command), or nil.
function FKV.FindNode(text)
	text = type(text) == "string" and text:lower() or nil
	for name in pairs((ns.Nodes and ns.Nodes.node) or {}) do
		if name:lower() == text then
			return name
		end
	end
	return nil
end

-- Returns nil (not a known node) or a breakdown:
--   { name, kind ("H" herb, "M" vein, "F" pool, "O" loot object), opens, need, total, known, unknown,
--     top = { {id, qty, value, src, age}... }, skill, canGather, stale, staleValue }
-- qty and total count every open (a vein is mined 2 to 4 times). need is the Herbalism or
-- Mining skill (0 for pools); skill and canGather are set when the player's skill can be read.
function FKV.ComputeNode(name)
	local sig, now = Sig(), Now()
	local hit = nodeValues[name]
	if hit and hit.sig == sig and now - hit.t < CACHE_TTL then
		return hit.acc
	end
	local node = GetNode(name)
	if not node then
		return nil
	end
	local acc = { name = name, kind = node.kind, opens = node.opens, need = node.skill, total = 0, known = 0, unknown = 0, top = {} }
	local old, oldest = 0, nil
	for _, d in ipairs(node.items) do
		local price, src, age = FKV.Price(d[1])
		if price then
			local c = { id = d[1], qty = d[2], value = d[2] * price, src = src, age = age }
			acc.total = acc.total + c.value
			acc.known = acc.known + 1
			acc.top[#acc.top + 1] = c
			if root.AuctionStale(age) then
				old, oldest = old + c.value, math.max(oldest or 0, age)
			end
		else
			acc.unknown = acc.unknown + 1
		end
	end
	if oldest and acc.total > 0 and old >= OLD_SHARE * acc.total then
		acc.stale, acc.staleValue = oldest, old
	end
	table.sort(acc.top, ByValue)
	if node.kind == "H" or node.kind == "M" then -- (a pool or a loot object needs no gathering skill)
		acc.skill = FKV.GatherSkill(node.kind)
		if acc.skill then
			acc.canGather = acc.skill > 0 and acc.skill >= node.skill
		end
	end
	nodeValues[name] = { t = now, sig = sig, acc = acc }
	return acc
end

-- Public: expected copper for one herb, vein, pool or loot object by its tooltip name, or nil.
function FKV.GetNodeValue(name)
	local ok, acc = pcall(FKV.ComputeNode, name)
	return ok and acc and acc.total or nil
end
