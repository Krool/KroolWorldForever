-- Quest Trash: tells you when a quest item can be safely deleted.
-- Built for WoW Forever (Mainline client, Interface 16001).
--
-- Data: QuestieDB (its Quest and Item tables, from root.QuestieDB in Core/QuestieDB.lua) for
-- item-to-quest links and quest facts; the client itself (C_QuestLog.IsQuestFlaggedCompleted) for
-- completion. The native completion flag is authoritative, so there is no history to backfill or
-- repair.
--
-- Item links (role):
--   Item.startQuest              "start"  item begins the quest
--   Item.relatedQuests           "related" any quest QuestieDB ties to the item
--   Quest.objectives[3]          "obj"    collect objective
--   Quest.objectives[6][3]       "use"    item used for a spell objective
--   Quest.requiredSourceItems    "req"    carried, not an objective
--   Quest.sourceItemId           "prov"   handed out when the quest is accepted
--   Quest.nextQuestInChain       "next"   the quest after a done one, with no objectives of its
--                                         own: it may want the item carried there (DeliveryAfter)
--   C_Container.GetContainerItemQuestInfo "start" the quest a bag item starts, as the client
--                                reports it (the "!" on its slot); learned from the bags
-- The quest-side links need a full quest scan, which runs in slices after login. Until it
-- finishes, a verdict that would allow deletion is reported as "pending" instead.
--
-- Quest state, first match wins: active > repeat > event > done > never > closed > nodata > open.
-- "closed" means out of reach for good, for a reason the player's own progress proves: an
-- exclusive variant done, a breadcrumb's target taken, its window ended (availableUntilCompleted
-- done), over its level cap (requiredMaxLevel), or a prerequisite closed for one of those reasons.
-- A prerequisite that is only race/class-locked ("never") does not close the quest after it: that
-- would rest on the race masks alone.
-- Item verdict, most protective wins: active > farm > maybe > unknown > safe > notyours.
-- Everything unknown fails toward keep. A key (item class Key) that Forever's Lock table names
-- (Locks.lua) never reads safe or notyours: it reads keep. Only a quest item is told "delete"
-- (FQT.Advice); anything else no quest needs is told what the client knows of it: tradable, or
-- bound with or without a vendor price.

local _, root = ...
local ns = root.Feature("questtrash")

local FQT = {}
root.public.QuestTrash = FQT -- for bag addons: KroolWorldForever.QuestTrash.GetVerdict(itemID)
ns.FQT = FQT

-- Enum.raceMaskById (3) and Enum.classKeys (4). Checked here only on a QuestieDB from before
-- 1.1.12; a newer one checks contract 6, which has both, in GetLibQuestieDB.
local QUESTIEDB_CONTRACT = 4
local SCAN_SLICE = 250 -- quests indexed per frame during the background scan

-- Items never to advise deleting even if the data links them to completed quests:
-- keys, attunements, portal items, quintessences.
local NEVER_DELETE = {
	[17333] = true, -- Aqual Quintessence
	[22754] = true, -- Eternal Quintessence
	[17191] = true, -- Scepter of Celebras
	[12344] = true, -- Seal of Ascension
	[16309] = true, -- Drakefire Amulet
	[9240] = true, -- Mallet of Zul'Farrak
	[13704] = true, -- Skeleton Key (Scholomance)
	[11000] = true, -- Shadowforge Key
	[6893] = true, -- Workshop Key
	[5396] = true, -- Key to Searing Gorge
	[18249] = true, -- Crescent Key
	[12846] = true, -- Argent Dawn Commission
	[11511] = true, -- Cenarion Beacon
}

-- QuestSort ids (negative zoneOrSort) of holidays and recurring events. Their quests come
-- back every year (and Darkmoon turn-ins every month), so their items are never "done".
local EVENT_SORTS = {
	[-404] = true, -- Winter Veil
	[-402] = true, -- Harvest Festival
	[-378] = true, -- Children's Week
	[-376] = true, -- Love is in the Air
	[-375] = true, -- Pilgrim's Bounty
	[-374] = true, -- Noblegarden
	[-370] = true, -- Brewfest
	[-369] = true, -- Midsummer
	[-366] = true, -- Lunar Festival
	[-364] = true, -- Darkmoon Faire
	[-41] = true, -- Day of the Dead
	[-22] = true, -- Seasonal
	[-21] = true, -- Hallow's End
}

local SPECIAL_REPEATABLE = 1 -- QuestieDB specialFlags
local QUEST_FLAG_DAILY, QUEST_FLAG_WEEKLY, QUEST_FLAG_MONTHLY = 4096, 32768, 65536

-- Skyborne (95/96) quest masks are not live-validated in QuestieDB yet; a wrong mask would
-- read "not for your race" and advise deletion. Skip the race test for them until it is.
local UNVERIFIED_RACE_IDS = { [95] = true, [96] = true }

local CLASS_KEY = { DEATHKNIGHT = "DEATH_KNIGHT", DEMONHUNTER = "DEMON_HUNTER" }

-- -------------------------------------------------------------------- helpers

-- Masks can exceed 32 bits (Skyborne uses bits 32/33), so no bit library: plain arithmetic
-- is exact up to 2^53. bitValue must be a power of two.
local function HasBit(mask, bitValue)
	return mask ~= 0 and math.floor(mask / bitValue) % 2 == 1
end
FQT._HasBit = HasBit

local function Provider()
	return (root.QuestieDB())
end

function FQT.ProviderStatus()
	local lib, checked = root.QuestieDB()
	if not lib then
		-- checked: QuestieDB refused contract 6 and said why in chat
		return false, checked and "QuestieDB needs a newer version of this addon." or "QuestieDB is not loaded."
	end
	if not checked then
		local ok, message = lib.RequireContract(QUESTIEDB_CONTRACT)
		if not ok then
			return false, message or "QuestieDB is too old."
		end
	end
	return true, lib.readMode
end

-- -------------------------------------------------------------------- index

local reverseIndex = {} -- [itemID] = { {qid, role}, ... } from the quest scan
local scan = { done = false, position = 0, total = 0 }
ns.scan = scan

local function AddLink(list, qid, role)
	if not qid or qid == 0 then
		return
	end
	for _, link in ipairs(list) do
		if link[1] == qid then
			return -- one link per quest is enough; the first role found wins
		end
	end
	list[#list + 1] = { qid, role }
end

local function AddReverse(itemID, qid, role)
	if not itemID or itemID == 0 then
		return
	end
	local list = reverseIndex[itemID]
	if not list then
		list = {}
		reverseIndex[itemID] = list
	end
	AddLink(list, qid, role)
end

local QUEST_SCAN_FIELDS = { "objectives", "requiredSourceItems", "sourceItemId" }

local function IndexQuest(qid)
	local v = Provider().Quest.GetAll(qid, QUEST_SCAN_FIELDS)
	if not v then
		return
	end
	local objectives, required, provided = v[1], v[2], v[3]
	if objectives then
		for _, o in ipairs(objectives[3] or {}) do
			AddReverse(o[1], qid, "obj")
		end
		for _, o in ipairs(objectives[6] or {}) do
			AddReverse(o[3], qid, "use")
		end
	end
	for _, itemID in ipairs(required or {}) do
		AddReverse(itemID, qid, "req")
	end
	AddReverse(provided, qid, "prov")
end

-- Runs one slice of the background scan. Returns true when the scan is complete.
function FQT.ScanStep(sliceSize)
	if scan.done then
		return true
	end
	if not scan.ids then
		scan.ids = Provider().Quest.GetAllIds() -- shared, read-only list
		scan.total = #scan.ids
	end
	local last = math.min(scan.position + (sliceSize or SCAN_SLICE), scan.total)
	for i = scan.position + 1, last do
		IndexQuest(scan.ids[i])
	end
	scan.position = last
	if last >= scan.total then
		scan.done = true
		scan.ids = nil
		FQT.ClearCache()
	end
	return scan.done
end

local function Secret(v)
	return issecretvalue ~= nil and issecretvalue(v) and true or false
end

-- The quest each bag item starts, as the client reports it: [itemID] = questID. It fills in for
-- items QuestieDB has no starter link for (new Forever items). Learned per session from the bags.
local clientStarts = {}
local cache = {} -- verdicts, [itemID] = { verdict, links }

function FQT.LearnSlot(bag, slot, itemID)
	if not (C_Container and C_Container.GetContainerItemQuestInfo) or type(itemID) ~= "number" then
		return
	end
	local ok, info = pcall(C_Container.GetContainerItemQuestInfo, bag, slot)
	if not ok or type(info) ~= "table" then
		return
	end
	local qid = info.questID
	if Secret(qid) or type(qid) ~= "number" or qid <= 0 then
		return
	end
	if clientStarts[itemID] ~= qid then
		clientStarts[itemID] = qid
		cache[itemID] = nil
	end
end

local function LinksFor(itemID)
	local links = {}
	local Item = Provider().Item
	AddLink(links, Item.startQuest(itemID), "start")
	AddLink(links, clientStarts[itemID], "start")
	for _, l in ipairs(reverseIndex[itemID] or {}) do
		AddLink(links, l[1], l[2])
	end
	for _, qid in ipairs(Item.relatedQuests(itemID) or {}) do
		AddLink(links, qid, "related")
	end
	return links
end

-- -------------------------------------------------------------------- state

local player = {}

function FQT.InitPlayer()
	local enum = Provider().Enum
	local _, _, raceID = UnitRace("player")
	local _, classFile = UnitClass("player")
	player.raceMask = (raceID and not UNVERIFIED_RACE_IDS[raceID]) and enum.raceMaskById[raceID] or nil
	player.classMask = classFile and enum.classKeys[CLASS_KEY[classFile] or classFile] or nil
end

local function IsCompleted(qid)
	return C_QuestLog.IsQuestFlaggedCompleted(qid) == true
end

local function IsActive(qid)
	return C_QuestLog.GetLogIndexForQuestID(qid) ~= nil
end

local function PlayerLevel()
	local level = UnitLevel("player")
	if Secret(level) or type(level) ~= "number" then
		return nil
	end
	return level
end

local QUEST_STATE_FIELDS = {
	"specialFlags",
	"questFlags",
	"zoneOrSort",
	"requiredRaces",
	"requiredClasses",
	"exclusiveTo",
	"breadcrumbForQuestId",
	"requiredMaxLevel",
	"availableUntilCompleted",
	"preQuestGroup",
	"preQuestSingle",
}

local PREREQ_DEPTH = 6 -- how far back a chain is followed to find a closed prerequisite

-- state, why. why says what closed it: exclusive | breadcrumb | expired | maxlevel | prereq.
local function StateOf(qid, depth, seen)
	if IsActive(qid) then
		return "active"
	end
	local v = Provider().Quest.GetAll(qid, QUEST_STATE_FIELDS)
	if not v then
		return "nodata" -- not in the database: assume it still matters
	end
	local special, flags, sort, races, classes, exclusive, breadcrumbFor = v[1], v[2], v[3], v[4], v[5], v[6], v[7]
	local maxLevel, untilDone, group, single = v[8], v[9], v[10], v[11]
	if
		ns.EXTRA_REPEATABLE[qid]
		or HasBit(special, SPECIAL_REPEATABLE)
		or HasBit(flags, QUEST_FLAG_DAILY)
		or HasBit(flags, QUEST_FLAG_WEEKLY)
		or HasBit(flags, QUEST_FLAG_MONTHLY)
	then
		return "repeat"
	end
	if EVENT_SORTS[sort] or ns.EXTRA_EVENT[qid] then
		return "event"
	end
	if IsCompleted(qid) then
		return "done"
	end
	if races ~= 0 and player.raceMask and not HasBit(races, player.raceMask) then
		return "never"
	end
	if classes ~= 0 and player.classMask and not HasBit(classes, player.classMask) then
		return "never"
	end
	-- Mutually exclusive variants: completing one closes the rest for good.
	for _, other in ipairs(exclusive or {}) do
		if other ~= qid and IsCompleted(other) then
			return "closed", "exclusive"
		end
	end
	-- A breadcrumb is dead once the quest it leads to is taken or done.
	if breadcrumbFor and breadcrumbFor ~= 0 and (IsCompleted(breadcrumbFor) or IsActive(breadcrumbFor)) then
		return "closed", "breadcrumb"
	end
	-- Offered only until another quest is done, and that one is.
	if untilDone and untilDone ~= 0 and IsCompleted(untilDone) then
		return "closed", "expired"
	end
	-- A level cap: levels only go up.
	local level = PlayerLevel()
	if maxLevel and maxLevel ~= 0 and level and level > maxLevel then
		return "closed", "maxlevel"
	end
	-- Prerequisites: closed when one the quest needs (group) or every one it could use (single)
	-- is closed. Unknown, open, race/class-locked and repeat prerequisites leave it open.
	if depth < PREREQ_DEPTH then
		seen[qid] = true
		for _, p in ipairs(group or {}) do
			if not seen[p] and StateOf(p, depth + 1, seen) == "closed" then
				seen[qid] = nil
				return "closed", "prereq"
			end
		end
		if type(single) == "table" and #single > 0 then
			local allClosed = true
			for _, p in ipairs(single) do
				if seen[p] or StateOf(p, depth + 1, seen) ~= "closed" then
					allClosed = false
					break
				end
			end
			if allClosed then
				seen[qid] = nil
				return "closed", "prereq"
			end
		end
		seen[qid] = nil
	end
	return "open"
end

-- "active" | "repeat" | "event" | "done" | "never" | "closed" | "nodata" | "open", and for
-- "closed" why (exclusive | breadcrumb | expired | maxlevel | prereq).
function FQT.QuestState(qid)
	return StateOf(qid, 0, {})
end

-- The quest after a done one in its chain, when that quest has no objectives of its own: a "return
-- to someone" quest that may want the item carried there (0.50.1). The Big Payback (95326) takes
-- back Ruzzgot's Shipment, and the quest after it, All's Well That Ends Well (95327), carries it
-- to the Riverglades, yet QuestieDB links no item to 95327 and its text does not name the
-- shipment. A game takes a quest's items at the turn-in, so one still in the bags may be owed to
-- the next quest. nil when there is no next quest or it asks for something of its own.
local function DeliveryAfter(qid)
	local v = Provider().Quest.GetAll(qid, { "nextQuestInChain" })
	local nextQid = v and v[1]
	if type(nextQid) ~= "number" or nextQid == 0 or nextQid == qid then
		return nil
	end
	local w = Provider().Quest.GetAll(nextQid, { "objectives" })
	if not w then
		return nextQid -- not in the database: it reads "nodata", which keeps the item
	end
	local objectives = w[1]
	if type(objectives) == "table" then
		for _, part in pairs(objectives) do
			if type(part) == "table" and next(part) ~= nil then
				return nil
			end
		end
	end
	return nextQid
end
FQT.DeliveryAfter = DeliveryAfter

-- -------------------------------------------------------------------- verdict

local logItems -- [lowercase item name] = questID, from the player's quest log; nil = rebuild
-- { { questID, lowercase objectives text }, ... }: a quest that asks you to carry an item somewhere
-- ("Deliver Friz's Secret Stash to Tazzik", Forever's own) names it only there, not in an objective.
local logTexts

function FQT.ClearCache()
	wipe(cache)
	logItems, logTexts = nil, nil -- QUEST_LOG_UPDATE comes through here
end

-- The player's own quest log, read through the client: the items its objectives ask for, by name
-- ("Name: 3/8"). QuestieDB only links the quests it knows, so a Forever-only quest (ids 90000+)
-- is seen here and nowhere else. Built once per log change, not per tooltip.
local function LogItems()
	if logItems then
		return logItems, logTexts
	end
	local found, texts = {}, {}
	logItems, logTexts = found, texts
	local Q = C_QuestLog
	if type(Q) ~= "table" or type(Q.GetNumQuestLogEntries) ~= "function" or type(Q.GetQuestObjectives) ~= "function" then
		return found, texts
	end
	local okN, n = pcall(Q.GetNumQuestLogEntries)
	if not okN or Secret(n) or type(n) ~= "number" then
		return found, texts
	end
	-- A global, not a C_ call: the quest's description and objectives text by log index, without
	-- selecting the quest (ForeverDB's Companion reads it in Forever the same way).
	local questText = rawget(_G, "GetQuestLogQuestText")
	for i = 1, n do
		local qid
		if type(Q.GetInfo) == "function" then
			local okI, info = pcall(Q.GetInfo, i)
			if okI and not Secret(info) and type(info) == "table" then
				if not (Secret(info.isHeader) or info.isHeader) and not Secret(info.questID) then
					qid = info.questID
				end
			end
		elseif type(Q.GetQuestIDForLogIndex) == "function" then
			local okQ, id = pcall(Q.GetQuestIDForLogIndex, i)
			qid = okQ and id or nil
		end
		if not Secret(qid) and type(qid) == "number" and qid > 0 then
			local okO, objs = pcall(Q.GetQuestObjectives, qid)
			if okO and not Secret(objs) and type(objs) == "table" then
				for _, o in ipairs(objs) do
					local text = type(o) == "table" and o.text or nil
					if not Secret(text) and type(text) == "string" then
						-- "Name: 3/8" (classic) or "3/8 Name" (the modern client's QUEST_ITEMS_NEEDED);
						-- Questie reads both orders too.
						local name = text:match("^(.-)%s*:%s*%d+%s*/%s*%d+") or text:match("^%d+%s*/%s*%d+%s+(.-)%s*$")
						if name and name ~= "" then
							found[name:lower()] = qid
						end
					end
				end
			end
			if type(questText) == "function" then
				local okT, _, objText = pcall(questText, i)
				if okT and not Secret(objText) and type(objText) == "string" and objText ~= "" then
					texts[#texts + 1] = { qid, objText:lower() }
				end
			end
		end
	end
	return found, texts
end

-- The log quest that wants this item, by the name its objective carries: questID, or nil. The
-- second result is true when the log has item objectives but the client has not named the item
-- yet, so it cannot be told apart (keep for now).
function FQT.LogNeeds(itemID)
	local items, texts = LogItems()
	if next(items) == nil and #texts == 0 then
		return nil, false
	end
	local waits = next(items) ~= nil -- only an item objective makes an unnamed item wait
	local name = C_Item and C_Item.GetItemNameByID and C_Item.GetItemNameByID(itemID)
	if name == nil and type(C_Item) == "table" and type(C_Item.GetItemInfo) == "function" then
		local ok, n = pcall(C_Item.GetItemInfo, itemID)
		name = ok and n or nil
	end
	if name == nil then
		return nil, waits
	end
	if Secret(name) or type(name) ~= "string" then
		return nil, waits
	end
	local low = name:lower()
	local qid = items[low]
	if not qid and #low >= 4 then
		-- Named in a quest's objectives text: a delivery. Only ever keeps an item, never frees one.
		for _, t in ipairs(texts) do
			if t[2]:find(low, 1, true) then
				qid = t[1]
				break
			end
		end
	end
	return qid, false
end

local function ItemClassOf(itemID)
	return select(6, C_Item.GetItemInfoInstant(itemID))
end

-- true / false / nil (nil = the client does not know the item yet)
function FQT.IsQuestItem(itemID)
	local classID = ItemClassOf(itemID)
	if classID == nil then
		return nil
	end
	return classID == Enum.ItemClass.Questitem
end

-- A key (item class Key). true / false / nil like IsQuestItem.
function FQT.IsKey(itemID)
	local classID = ItemClassOf(itemID)
	if classID == nil then
		return nil
	end
	return classID == Enum.ItemClass.Key
end

-- Whether a row of Forever's Lock table names the item (Locks.lua, generated per build): true /
-- false, or nil when the bundle has no lock data. A key that opens nothing there is a quest key.
function FQT.OpensLock(itemID)
	local locks = ns.LOCKS
	if type(locks) ~= "table" or type(locks.items) ~= "table" then
		return nil
	end
	return locks.items[itemID] ~= nil
end

-- What the client knows of an item beyond its class: bound (it binds when picked up, or is bound
-- to a quest) and price (what a vendor pays for one, in copper). nil until the client has the item.
-- Enum.ItemBind: OnAcquire 1, Quest 4, and the account bindings ToWoWAccount 7, ToBnetAccount 8,
-- ToBnetAccountUntilEquipped 9 (none of them can be sold to another player).
local BOUND = { [1] = true, [4] = true, [7] = true, [8] = true, [9] = true }
function FQT.ItemFacts(itemID)
	if type(C_Item) ~= "table" or type(C_Item.GetItemInfo) ~= "function" then
		return nil
	end
	local r = { pcall(C_Item.GetItemInfo, itemID) }
	if not r[1] or r[2] == nil then
		return nil
	end
	local price, bind = r[12], r[15] -- sellPrice and bindType, after pcall's own result
	if Secret(price) or type(price) ~= "number" then
		price = 0
	end
	if Secret(bind) or type(bind) ~= "number" then
		return nil
	end
	return { bound = BOUND[bind] == true, price = price }
end

-- A crafting material: true / false / nil (nil = the client has not loaded the item yet). The
-- client's own isCraftingReagent (GetItemInfo's 17th value; Forever's ItemSparse Flags_1 bit 31
-- marks 80% of the materials Reagent Uses lists and 0.2% of other items), or in the bundle a
-- material in Reagent Uses' recipe data (potions and gear some recipe uses lack the flag).
function FQT.IsReagent(itemID)
	local reagents = root.features and root.features.reagents
	local data = reagents and reagents.Data
	if type(data) == "table" and type(data.uses) == "table" and data.uses[itemID] then
		return true
	end
	if type(C_Item) ~= "table" or type(C_Item.GetItemInfo) ~= "function" then
		return nil
	end
	local r = { pcall(C_Item.GetItemInfo, itemID) }
	if not r[1] or r[2] == nil then
		return nil
	end
	local flag = r[18] -- isCraftingReagent, after pcall's own result
	if Secret(flag) then
		return nil
	end
	return flag == true
end

-- What to say of an item no quest needs (verdict safe or notyours), and for "vendor" its price:
--   "delete"  a quest item: there is nothing else to do with it
--   "trade"   it can be sold or traded
--   "vendor"  bound to you, and a vendor pays for it
--   "bound"   bound to you, and no vendor pays for it
--   "wait"    the client does not know the item yet
-- Only "delete" is ever told to delete.
function FQT.Advice(itemID)
	local isQuest = FQT.IsQuestItem(itemID)
	if isQuest == nil then
		return "wait"
	end
	local facts = FQT.ItemFacts(itemID)
	if isQuest then
		-- Not before the client has the item: until then it cannot say whether it is a reagent.
		return facts and "delete" or "wait"
	end
	if not facts then
		return "wait"
	end
	if not facts.bound then
		return "trade"
	end
	if facts.price > 0 then
		return "vendor", facts.price
	end
	return "bound"
end

-- What an open quest asks of the player, as short notes: its level, a level the player has not
-- reached, a profession or a reputation the player does not have. For the tooltip, so a quest
-- the player will never do can be told from one still ahead. Never changes a verdict.
local QUEST_NOTE_FIELDS = { "questLevel", "requiredLevel", "requiredSkill", "requiredMinRep" }

local function SkillName(id)
	local T = type(C_TradeSkillUI) == "table" and C_TradeSkillUI or nil
	if T and type(T.GetTradeSkillDisplayName) == "function" then
		local ok, name = pcall(T.GetTradeSkillDisplayName, id)
		if ok and not Secret(name) and type(name) == "string" and name ~= "" then
			return name
		end
	end
	return "a profession"
end

-- The player's rank in a skill line, or nil when the client does not say.
local function SkillRank(id)
	local S = type(C_SkillInfo) == "table" and C_SkillInfo or nil
	if not S or type(S.GetSkillLineInfoByID) ~= "function" then
		return nil
	end
	local ok, info = pcall(S.GetSkillLineInfoByID, id)
	if not ok or type(info) ~= "table" or Secret(info.rank) or type(info.rank) ~= "number" then
		return nil
	end
	return info.rank
end

-- A faction's name and the player's standing with it, or nil.
local function Faction(id)
	local R = type(C_Reputation) == "table" and C_Reputation or nil
	if not R or type(R.GetFactionDataByID) ~= "function" then
		return nil
	end
	local ok, data = pcall(R.GetFactionDataByID, id)
	if not ok or type(data) ~= "table" or Secret(data.name) or type(data.name) ~= "string" then
		return nil
	end
	local standing = data.currentStanding
	if Secret(standing) or type(standing) ~= "number" then
		standing = nil
	end
	return data.name, standing
end

function FQT.QuestNotes(qid)
	local notes = {}
	local v = Provider().Quest.GetAll(qid, QUEST_NOTE_FIELDS)
	if not v then
		return notes
	end
	local questLevel, needLevel, skill, rep = v[1], v[2], v[3], v[4]
	local level = PlayerLevel()
	if type(needLevel) == "number" and level and needLevel > level then
		notes[#notes + 1] = "from level " .. needLevel
	elseif type(questLevel) == "number" and questLevel > 0 then
		notes[#notes + 1] = "level " .. questLevel
	end
	if type(skill) == "table" and type(skill[1]) == "number" and skill[1] ~= 0 then
		local want = type(skill[2]) == "number" and skill[2] or 0
		local rank = SkillRank(skill[1])
		if not rank or rank < math.max(want, 1) then
			notes[#notes + 1] = "needs " .. SkillName(skill[1]) .. (want > 1 and (" " .. want) or "")
		end
	end
	if type(rep) == "table" and type(rep[1]) == "number" and rep[1] ~= 0 then
		local want = type(rep[2]) == "number" and rep[2] or 0
		local name, standing = Faction(rep[1])
		if not standing or standing < want then
			notes[#notes + 1] = "needs " .. (name and (name .. " reputation") or "a reputation")
		end
	end
	return notes
end

-- Returns verdict, links ({ {qid, role, state, why}, ... }); nil for items no quest uses that
-- are not quest items. Verdicts: keep, active, farm, maybe, pending, safe, notyours, unknown,
-- reagent. "keep" is the never-delete list (no links) or a key whose quests are over (with its
-- links) that still opens a door or a chest in Forever (FQT.OpensLock). "reagent" is a
-- crafting material whose quests are over or not yours (0.28.3): Fine Thread's one quest is
-- Alliance only, and Dig Rat, a quest item, is what Dig Rat Stew is cooked from.
function FQT.GetVerdict(itemID)
	local hit = cache[itemID]
	if hit then
		return hit[1], hit[2]
	end
	local verdict, out, unsure
	if NEVER_DELETE[itemID] then
		verdict, out = "keep", {}
	else
		local links = LinksFor(itemID)
		if #links == 0 then
			if FQT.IsQuestItem(itemID) then
				verdict, out = scan.done and "unknown" or "pending", {}
			end
		else
			local has, linked, after = {}, {}, {}
			out = {}
			for _, link in ipairs(links) do
				local state, why = FQT.QuestState(link[1])
				out[#out + 1] = { link[1], link[2], state, why }
				has[state] = true
				linked[link[1]] = true
				if state == "done" then
					after[#after + 1] = DeliveryAfter(link[1])
				end
			end
			-- The next quest of a done one, while it is not done itself (DeliveryAfter): one that is
			-- done, closed or not yours left the item behind, so it adds nothing.
			for _, qid in ipairs(after) do
				if not linked[qid] then
					linked[qid] = true
					local state, why = FQT.QuestState(qid)
					if state ~= "done" and state ~= "closed" and state ~= "never" then
						out[#out + 1] = { qid, "next", state, why }
						has[state] = true
					end
				end
			end
			if has.active then
				verdict = "active"
			elseif has["repeat"] or has.event then
				verdict = "farm"
			elseif has.open then
				verdict = "maybe"
			elseif has.nodata then
				verdict = "unknown" -- a quest QuestieDB does not have: keep
			elseif not scan.done then
				verdict = "pending" -- a quest-side link may still turn up
			elseif has.done or has.closed then
				verdict = "safe"
			else
				verdict = "notyours"
			end
			-- A key is kept while it may open something: when Forever's Lock table names it, or
			-- when there is no lock data to ask. A quest key that opens nothing reads like any
			-- other item no quest needs (never "delete": it is not a quest item).
			if (verdict == "safe" or verdict == "notyours") and FQT.IsKey(itemID) and FQT.OpensLock(itemID) ~= false then
				verdict = "keep"
			end
			if verdict == "safe" or verdict == "notyours" then
				local reagent = FQT.IsReagent(itemID)
				if reagent then
					verdict = "reagent"
				elseif reagent == nil then
					unsure = true -- not loaded yet: ask again next time
				end
			end
		end
	end
	-- The player's own quest log has the last word: a quest QuestieDB does not link to the item
	-- (Forever's own, ids 90000+) may still be asking for it. No verdict that permits deleting
	-- survives that; with the item unnamed so far, it waits.
	if not NEVER_DELETE[itemID] and verdict ~= "active" then
		local logQid, wait = FQT.LogNeeds(itemID)
		if logQid then
			verdict = "active"
			out = out or {}
			out[#out + 1] = { logQid, "obj", "active" }
		elseif wait and (verdict == "safe" or verdict == "notyours") then
			verdict = "pending"
			unsure = true
		end
	end
	if verdict and not unsure then
		cache[itemID] = { verdict, out }
	end
	return verdict, out
end

function FQT.QuestName(qid)
	local lib = Provider()
	local name = lib and lib.Quest.name(qid)
	if not name or name == "" then
		name = C_QuestLog.GetTitleForQuestID(qid)
	end
	return name or ("quest #" .. qid)
end
