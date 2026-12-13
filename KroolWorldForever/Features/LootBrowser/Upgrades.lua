-- Loot Browser's Upgrades tab (owner, 2026-12-09: "maybe another tab for searching for upgrade? like level
-- bands around your current level and you select slot and stats you want. could guess based on the stats
-- they are wearing."). Left: the equipment slots, with how many upgrades each has. Middle: a level band
-- around your level and the stats you care about (first guessed from your gear). Right: the slot's gear in
-- the band that your class can use, scored on those stats against what you wear, best first.
--
-- Data: TabUpgrades.lua (tools/lootbrowser-data/gen-upgrades.js): each candidate's level, the level it is
-- listed at, slot, kind, class limit, binding and sources, and the classes' armor and weapon rules. Its
-- stats are NOT in the data: the game says them (C_Item.GetItemStats on the item's link, asked for with
-- C_Item.RequestLoadItemDataByID and refreshed once when they arrive), plus the "Equip:" lines of the item's
-- tooltip for what the stat table leaves out. Advice only: nothing is equipped, bought or used from here.
-- docs/features/lootbrowser-upgrades.md.

local _, root = ...
local ns = root.Feature("lootbrowser")
local UI = root.UI

local FETCH_MAX = 40 -- item loads asked for in one pass (each arrival's refresh asks for more)
local COUNT_FETCH = 30 -- and for the other slots' counts, after the chosen slot's own
local SHOW_MAX = 150 -- rows listed on the right
local MIN_SHARE = 0.12 -- a stat carries your gear from this share of what it gives
local GUESS_MAX = 5
local LEVEL_MAX = 60 -- the bands stop at the level cap
local GREEN = "|cff4cff4c"

local function Secret(v)
	return issecretvalue ~= nil and issecretvalue(v) and true or false
end

-- ---------------------------------------------------------------- the tables

-- Slots: key, name, the inventory types (ItemSparse InventoryType) that fit, the equipment slots it covers.
local SLOTS = {
	{ key = "head", name = "Head", inv = { 1 }, equip = { 1 } },
	{ key = "neck", name = "Neck", inv = { 2 }, equip = { 2 } },
	{ key = "shoulder", name = "Shoulder", inv = { 3 }, equip = { 3 } },
	{ key = "back", name = "Back", inv = { 16 }, equip = { 15 } },
	{ key = "chest", name = "Chest", inv = { 5, 20 }, equip = { 5 } },
	{ key = "wrist", name = "Wrist", inv = { 9 }, equip = { 9 } },
	{ key = "hands", name = "Hands", inv = { 10 }, equip = { 10 } },
	{ key = "waist", name = "Waist", inv = { 6 }, equip = { 6 } },
	{ key = "legs", name = "Legs", inv = { 7 }, equip = { 7 } },
	{ key = "feet", name = "Feet", inv = { 8 }, equip = { 8 } },
	{ key = "finger", name = "Finger", inv = { 11 }, equip = { 11, 12 } },
	{ key = "trinket", name = "Trinket", inv = { 12 }, equip = { 13, 14 } },
	{ key = "main", name = "Main Hand", inv = { 13, 21, 17 }, equip = { 16 } }, -- one-handers, main-hand only, two-handers
	{ key = "off", name = "Off Hand", inv = { 13, 22, 14, 23 }, equip = { 17 } }, -- one-handers and off-hand only (dual wield), shields, held
	{ key = "ranged", name = "Ranged", inv = { 15, 25, 26, 28 }, equip = { 18 } }, -- bows, thrown, guns and wands, relics
}
local SLOT_BY_KEY = {}
for _, s in ipairs(SLOTS) do
	SLOT_BY_KEY[s.key] = s
end
local EQUIP_IDS = { 1, 2, 3, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18 }
local TWO_HAND = 17 -- InventoryType of a two-handed weapon

-- Level bands, around your level L: from L + lo to L + hi, kept within 1 and the level cap (hi 99: every level).
local BANDS = {
	{ name = "Your Level", lo = -5, hi = 0 },
	{ name = "Next 3 Levels", lo = -5, hi = 3 },
	{ name = "Next 5 Levels", lo = -5, hi = 5 },
	{ name = "Next 10 Levels", lo = -5, hi = 10 },
	{ name = "Any Level", lo = 0, hi = 99 },
}
local DEFAULT_BAND = 2

-- The stats, with what one point of each is worth next to a point of Strength (the same worth for every
-- class: you choose which stats count). Forever gives crit, hit, dodge, parry and block as ratings: a point
-- of rating is weighed, about a point of Strength for crit (14 is 1%).
local STATS = {
	{ key = "str", name = "Strength", w = 1, tip = "Attack power and block value." },
	{ key = "agi", name = "Agility", w = 1, tip = "Attack power, critical strikes, dodge and armor." },
	{ key = "sta", name = "Stamina", w = 1, tip = "Health." },
	{ key = "int", name = "Intellect", w = 1, tip = "Mana and spell critical strikes." },
	{ key = "spi", name = "Spirit", w = 1, tip = "Health and mana regeneration out of combat." },
	{ key = "armor", name = "Armor", w = 0.1, tip = "Less physical damage taken. Worth a tenth of a point of Strength, since it comes in hundreds." },
	{ key = "ap", name = "Attack Power", w = 0.5, tip = "Melee and ranged damage." },
	{ key = "sd", name = "Spell Damage", w = 1, tip = "Damage of your spells. Spell power counts, and so does one school's damage." },
	{ key = "heal", name = "Healing", w = 1, tip = "Healing of your spells (spell power counts)." },
	{ key = "mp5", name = "Mana Per 5 Sec", w = 2, tip = "Mana back during a fight." },
	{ key = "crit", name = "Critical Strike", w = 1, tip = "Critical strike rating: 14 is 1% more crits." },
	{ key = "hit", name = "Hit", w = 1.5, tip = "Hit rating: 10 is 1% fewer misses." },
	{ key = "def", name = "Defense", w = 1.5, tip = "Defense skill: harder to crit, fewer hits land." },
	{ key = "avoid", name = "Dodge, Parry, Block", w = 1, tip = "Avoidance rating: 12 dodge, 15 parry or 10 block is 1%." },
	{ key = "dps", name = "Weapon Damage Per Second", w = 5, tip = "How hard the weapon hits: most of a fighter's damage." },
}
local STAT_BY_KEY = {}
for _, s in ipairs(STATS) do
	STAT_BY_KEY[s.key] = s
end
-- Resistances are left out: the game's stat table gives them but they matter at the end of the game, not on the way.

-- The game's stat names (C_Item.GetItemStats) -> our stat. A stat several names carry takes the largest one
-- (the client may list a crit rating once as melee and once as spell); the others add up.
local RAW = {
	ITEM_MOD_STRENGTH_SHORT = "str",
	ITEM_MOD_AGILITY_SHORT = "agi",
	ITEM_MOD_STAMINA_SHORT = "sta",
	ITEM_MOD_INTELLECT_SHORT = "int",
	ITEM_MOD_SPIRIT_SHORT = "spi",
	ITEM_MOD_ATTACK_POWER_SHORT = "ap",
	ITEM_MOD_RANGED_ATTACK_POWER_SHORT = "rap", -- a hunter's (RawStats)
	ITEM_MOD_EXTRA_ARMOR_SHORT = "armor", -- bonus armor (ItemSparse stat 50)
	ITEM_MOD_SPELL_DAMAGE_DONE_SHORT = "sd",
	ITEM_MOD_SPELL_HEALING_DONE_SHORT = "heal",
	ITEM_MOD_SPELL_POWER_SHORT = "sp", -- both
	ITEM_MOD_CRIT_RATING_SHORT = "crit",
	ITEM_MOD_CRIT_MELEE_RATING_SHORT = "crit",
	ITEM_MOD_CRIT_RANGED_RATING_SHORT = "crit",
	ITEM_MOD_CRIT_SPELL_RATING_SHORT = "crit",
	ITEM_MOD_HIT_RATING_SHORT = "hit",
	ITEM_MOD_HIT_MELEE_RATING_SHORT = "hit",
	ITEM_MOD_HIT_RANGED_RATING_SHORT = "hit",
	ITEM_MOD_HIT_SPELL_RATING_SHORT = "hit",
	ITEM_MOD_DEFENSE_SKILL_RATING_SHORT = "def",
	ITEM_MOD_DODGE_RATING_SHORT = "avoid",
	ITEM_MOD_PARRY_RATING_SHORT = "avoid",
	ITEM_MOD_BLOCK_RATING_SHORT = "avoid",
	ITEM_MOD_MANA_REGENERATION_SHORT = "mp5",
	ITEM_MOD_POWER_REGEN0_SHORT = "mp5",
	ITEM_MOD_DAMAGE_PER_SECOND_SHORT = "dps",
	RESISTANCE0_NAME = "armor",
}
local TAKE_MAX = { ap = true, crit = true, hit = true, mp5 = true }
-- An "Equip:" line in percent, in rating (what Forever's items give for 1%).
local PER_PCT = { crit = 14, hit = 10, dodge = 12, parry = 15, block = 10 }

-- What the guess picks for a class whose gear gives it nothing to go on yet (a new character).
local CLASS_STATS = {
	WARRIOR = { "str", "sta", "armor" },
	PALADIN = { "str", "sta", "int" },
	HUNTER = { "agi", "sta", "ap" },
	ROGUE = { "agi", "sta", "str" },
	PRIEST = { "int", "spi", "sta" },
	SHAMAN = { "int", "sta", "spi" },
	MAGE = { "int", "sta", "sd" },
	WARLOCK = { "int", "sta", "sd" },
	DRUID = { "int", "sta", "spi" },
}
-- A guess led by these stats is a fighter's: weapon damage counts too.
local FIGHTER = { str = true, agi = true, ap = true }
-- Relic kinds (armor subclass 7, 8, 9) by class: ForeverDB's finder (GearFinder.lua) has the same.
local RELIC = { PALADIN = 7, DRUID = 8, SHAMAN = 9 }
-- Armor with no armor type (rings, necklaces, trinkets, cloaks, held items) and shields (6, 5 too).
local FREE_INV = { [2] = true, [11] = true, [12] = true, [16] = true, [23] = true }
-- The professions' skill lines (Classic's and Forever's), for gear that binds when crafted.
local PROF_LINES = {
	Alchemy = { 171, 2937 },
	Blacksmithing = { 164, 2938 },
	Enchanting = { 333, 2940 },
	Engineering = { 202, 2941 },
	Leatherworking = { 165, 2945 },
	Tailoring = { 197, 2948 },
}

-- How a source reads (a creature's drop, m or R, reads "Drops from <creature> (rare) in <zone>": SourceLines).
local PREFIX = { q = "Quest: ", V = "Vendor: ", c = "Crafted: ", d = "", x = "Container: ", o = "Object: ", r = "Reputation: ", p = "PvP: " }
-- A source the data could not name.
local NAMELESS = { q = "A quest", V = "A vendor", x = "A container", o = "An object", w = "World drop" }

-- ---------------------------------------------------------------- the game's side

local S = { cache = {}, requested = {}, inflight = {}, retried = {}, dead = {}, zones = {}, parsed = {} }

local function D()
	local d = ns.TabData and ns.TabData.upgrades
	return type(d) == "table" and type(d.info) == "table" and d or nil
end

local function PlayerLevel()
	if type(UnitLevel) ~= "function" then
		return 1
	end
	local ok, lv = pcall(UnitLevel, "player")
	if ok and not Secret(lv) and type(lv) == "number" and lv >= 1 then
		return lv
	end
	return 1
end

-- The player's class token (WARRIOR) and id (1..), nil when the game cannot say.
local function PlayerClass()
	if type(UnitClass) ~= "function" then
		return nil
	end
	local ok, _, token, id = pcall(UnitClass, "player")
	if not ok or Secret(token) or Secret(id) then
		return nil
	end
	return type(token) == "string" and token or nil, type(id) == "number" and id or nil
end

-- The player's skill in a profession (0: not learned, or the game cannot say). Read once per refresh.
local function ProfSkill(name)
	S.profs = S.profs or {}
	local v = S.profs[name]
	if v ~= nil then
		return v
	end
	v = 0
	local f = C_SkillInfo and C_SkillInfo.GetSkillLineInfoByID
	if type(f) == "function" then
		for _, id in ipairs(PROF_LINES[name] or {}) do
			local ok, info = pcall(f, id)
			if ok and not Secret(info) and type(info) == "table" then
				local r = info.rank
				if not Secret(r) and type(r) == "number" and r > v then
					v = r
				end
			end
		end
	end
	S.profs[name] = v
	return v
end

local function ItemId(link)
	return type(link) == "string" and tonumber(link:match("item:(%d+)")) or nil
end

-- An item's link once the client has it; nil while it has not (asked for with Request).
local function LinkOf(id)
	if not (C_Item and C_Item.GetItemInfo) then
		return nil
	end
	local ok, _, link = pcall(C_Item.GetItemInfo, id)
	if ok and not Secret(link) and type(link) == "string" then
		return link
	end
	return nil
end

-- The game's stat table for a link, in our stats: { str = 5, ... }.
local function RawStats(link)
	local f = C_Item and C_Item.GetItemStats
	if type(f) ~= "function" then
		return {}
	end
	local into = {}
	local ok, t = pcall(f, link, into)
	if ok and not Secret(t) and type(t) == "table" then
		into = t
	end
	local out = {}
	local token = PlayerClass()
	for k, v in pairs(into) do
		local key = not Secret(k) and type(k) == "string" and RAW[k]
		if key == "rap" then
			key = token == "HUNTER" and "ap" or nil
		end
		if key and not Secret(v) and type(v) == "number" and v ~= 0 then
			if TAKE_MAX[key] then
				out[key] = math.max(out[key] or 0, v)
			else
				out[key] = (out[key] or 0) + v
			end
		end
	end
	if out.sp then
		out.sd, out.heal = (out.sd or 0) + out.sp, (out.heal or 0) + out.sp
		out.sp = nil
	end
	return out
end

-- One "Equip:" line (lowercased, prefix off) into the stats the game's table did not have. Whole-line
-- wordings only (a line the list does not know scores nothing), and a percent becomes rating (PER_PCT).
-- school: the largest one-school damage line so far, { n = }; hunter: ranged stats count.
local function EquipLine(text, have, into, school, hunter)
	text = text:match("^%s*(.-)%s*$")
	local N = "(%d+%.?%d*)"
	local function add(k, v, per)
		v = tonumber(v)
		if v and v > 0 and have[k] == nil then
			into[k] = (into[k] or 0) + (per and v * per or v)
		end
	end
	-- Forever's own stat wordings (its TOOLTIP_ITEM_STAT_* formats, and the older spell wordings of crit, hit and
	-- mana), matched from the start of the line. Anything else scores nothing: procs, one spell's bonus, a pet's
	-- or an enemy's stat, conditions ("in Forest areas"), expertise and damage dealt when you block.
	local a, b = text:match("^%+" .. N .. " attack power%.")
	if a then
		return add("ap", a)
	end
	a = text:match("^increases melee and ranged attack power by " .. N .. "%.")
	if a then
		return add("ap", a)
	end
	a = text:match("^%+" .. N .. " ranged attack power%.")
	if a then
		return hunter and add("ap", a) or nil
	end
	a = text:match("^increases damage and healing done by magical spells and effects by up to " .. N .. "%.")
		or text:match("^increases damage and healing done by up to " .. N .. " for all magical spells and effects%.")
	if a then
		add("sd", a)
		return add("heal", a)
	end
	a = text:match("^increases healing done by magical spells and effects by up to " .. N .. "%.")
	if a then
		return add("heal", a)
	end
	a = text:match("^increases damage done by magical spells and effects by up to " .. N .. "%.")
	if a then
		return add("sd", a)
	end
	-- Healing first, then damage: "healing by up to 11 and damage by up to 4".
	a, b = text:match("^increases healing done by up to " .. N .. " and damage done by up to " .. N .. " for all magical spells and effects%.")
	if a then
		add("heal", a)
		return add("sd", b)
	end
	-- One school's damage: a spell has one school, so the largest line counts, once (see TooltipStats).
	a, b = text:match("^increases damage done by %a+ spells and effects by up to " .. N .. "%.")
	if a then
		a = tonumber(a)
		if a and a > school.n then
			school.n = a
		end
		return
	end
	-- Mana back is Mana Per 5 Sec. Health back ("Restores 15 health per 5 sec.") is no stat here: it counts nothing.
	a = text:match("^restores " .. N .. " mana per 5 sec%.")
	if a then
		return add("mp5", a)
	end
	a = text:match("^increased defense %+" .. N .. "%.")
	if a then
		return add("def", a)
	end
	a = text:match("^improves your chance to get a critical strike by " .. N .. "%%%.")
		or text:match("^improves your chance to get a critical strike with melee and ranged attacks by " .. N .. "%%%.")
		or text:match("^improves your chance to get a critical strike with spells by " .. N .. "%%%.")
	if a then
		return add("crit", a, PER_PCT.crit)
	end
	a = text:match("^improves your chance to hit by " .. N .. "%%%.") or text:match("^improves your chance to hit with spells by " .. N .. "%%%.")
	if a then
		return add("hit", a, PER_PCT.hit)
	end
	a = text:match("^improves your chance to hit with ranged weapons by " .. N .. "%%%.")
	if a then
		return hunter and add("hit", a, PER_PCT.hit) or nil
	end
	a = text:match("^increases your chance to dodge an attack by " .. N .. "%%%.")
	if a then
		return add("avoid", a, PER_PCT.dodge)
	end
	a = text:match("^increases your chance to parry an attack by " .. N .. "%%%.")
	if a then
		return add("avoid", a, PER_PCT.parry)
	end
	a = text:match("^increases your chance to block attacks with a shield by " .. N .. "%%%.")
	if a then
		return add("avoid", a, PER_PCT.block)
	end
end

-- The tooltip's "Equip:" lines (what C_TooltipInfo gives: data.lines[i].leftText) into stats.
local function TooltipStats(data, have)
	local into = {}
	if Secret(data) or type(data) ~= "table" or Secret(data.lines) or type(data.lines) ~= "table" then
		return into
	end
	local prefix = type(ITEM_SPELL_TRIGGER_ONEQUIP) == "string" and ITEM_SPELL_TRIGGER_ONEQUIP or "Equip:"
	local school = { n = 0 }
	-- Ranged hit and ranged attack power are a hunter's; no class known counts them for nobody.
	local hunter = PlayerClass() == "HUNTER"
	for _, line in ipairs(data.lines) do
		if not Secret(line) and type(line) == "table" then
			local text = line.leftText
			if not Secret(text) and type(text) == "string" and text:sub(1, #prefix) == prefix then
				EquipLine(text:sub(#prefix + 1):lower(), have, into, school, hunter)
			end
		end
	end
	if school.n > 0 and have.sd == nil then
		into.sd = (into.sd or 0) + school.n
	end
	return into
end

-- Everything the game says an item gives: the stat table plus the equip lines. tip: returns the tooltip data.
local function Collect(link, tip)
	local stats = RawStats(link)
	local ok, data = pcall(tip)
	if ok then
		local more = TooltipStats(data, stats)
		for k, v in pairs(more) do
			stats[k] = v
		end
	end
	return stats
end

-- A candidate's stats, or nil while the game has not sent the item (a load is asked for while budget lasts;
-- one that fails is asked for once more, then dropped: OnLoaded).
local function ItemStats(id, budget)
	local c = S.cache[id]
	if c then
		return c
	end
	local link = LinkOf(id)
	if not link then
		if budget.n > 0 and not S.requested[id] and C_Item and C_Item.RequestLoadItemDataByID then
			S.requested[id] = true
			S.inflight[id] = true
			budget.n = budget.n - 1
			pcall(C_Item.RequestLoadItemDataByID, id)
		end
		return nil
	end
	c = Collect(link, function()
		return C_TooltipInfo.GetItemByID(id)
	end)
	S.cache[id] = c
	return c
end

-- What you wear in an equipment slot: { id, link, stats, ilvl } or nil. Read once per refresh (S.worn).
local function WornIn(equip)
	local link
	if type(GetInventoryItemLink) == "function" then
		local ok, l = pcall(GetInventoryItemLink, "player", equip)
		if ok and not Secret(l) and type(l) == "string" then
			link = l
		end
	end
	if not link and type(GetInventoryItemID) == "function" then
		local ok, id = pcall(GetInventoryItemID, "player", equip)
		if ok and not Secret(id) and type(id) == "number" then
			link = LinkOf(id)
		end
	end
	if not link then
		return nil
	end
	local key = "w" .. equip .. link
	local stats = S.cache[key]
	if not stats then
		stats = Collect(link, function()
			return C_TooltipInfo.GetInventoryItem("player", equip)
		end)
		S.cache[key] = stats
	end
	local ilvl
	if C_Item and C_Item.GetDetailedItemLevelInfo then
		local ok, v = pcall(C_Item.GetDetailedItemLevelInfo, link)
		if ok and not Secret(v) and type(v) == "number" and v > 0 then
			ilvl = v
		end
	end
	return { id = ItemId(link), link = link, stats = stats, ilvl = ilvl }
end

local function Worn(equip)
	S.worn = S.worn or {}
	local w = S.worn[equip]
	if w == nil then
		w = WornIn(equip) or false
		S.worn[equip] = w
	end
	return w or nil
end

-- The zone a map id names (cached; "" when the game cannot say).
local function Zone(map)
	if not map or map == 0 then
		return ""
	end
	local z = S.zones[map]
	if z == nil then
		z = ""
		if C_Map and C_Map.GetMapInfo then
			local ok, info = pcall(C_Map.GetMapInfo, map)
			if ok and not Secret(info) and type(info) == "table" and not Secret(info.name) and type(info.name) == "string" then
				z = info.name
			end
		end
		S.zones[map] = z
	end
	return z
end

-- ---------------------------------------------------------------- choices (ns.db.up)

local function Up()
	if not ns.db then
		return { band = DEFAULT_BAND, slot = "head", stats = {}, guess = true }
	end
	local up = ns.db.up
	if type(up) ~= "table" then
		up = {}
		ns.db.up = up
	end
	if type(up.band) ~= "number" or not BANDS[up.band] then
		up.band = DEFAULT_BAND
	end
	if type(up.slot) ~= "string" or not SLOT_BY_KEY[up.slot] then
		up.slot = "head"
	end
	if type(up.stats) ~= "table" then
		up.stats = {}
	end
	for k in pairs(up.stats) do
		if not STAT_BY_KEY[k] then
			up.stats[k] = nil -- a stat this build does not know
		end
	end
	if up.guess == nil then
		up.guess = true -- the first time: the stats come from your gear
	end
	return up
end

-- What the gear you wear gives: the stats that carry it. Returns { key = true }, { key = share (0..1) }, "gear"
-- or "class" (nothing worn gave a number: the class's usual stats). Armor goes with the class and weapon
-- damage with the weapon, so neither leads; a fighter's guess takes weapon damage too.
local function Guess()
	local total, sum = {}, 0
	for _, equip in ipairs(EQUIP_IDS) do
		local w = Worn(equip)
		for key, v in pairs(w and w.stats or {}) do
			local st = STAT_BY_KEY[key]
			if st and key ~= "armor" and key ~= "dps" and v > 0 then
				total[key] = (total[key] or 0) + v * st.w
				sum = sum + v * st.w
			end
		end
	end
	local picks, shares, order = {}, {}, {}
	local source = "gear"
	if sum > 0 then
		for key, v in pairs(total) do
			shares[key] = v / sum
			order[#order + 1] = key
		end
		table.sort(order, function(a, b)
			if total[a] ~= total[b] then
				return total[a] > total[b]
			end
			return a < b
		end)
		for i, key in ipairs(order) do
			if i <= GUESS_MAX and (i == 1 or shares[key] >= MIN_SHARE) then
				picks[key] = true
			end
		end
	else
		source = "class"
		local token = PlayerClass()
		order = CLASS_STATS[token or ""] or {}
		for _, key in ipairs(order) do
			picks[key] = true
		end
	end
	if order[1] and FIGHTER[order[1]] then
		picks.dps = true
	end
	return picks, shares, source
end

-- ---------------------------------------------------------------- the data's items

-- A source string (d.src[n]): <side><kind><text>[^<uiMap>[^<chance>[^k]]] -> { side, kind, text, map, pct, k }.
local function Source(s)
	local text, map, pct, k = s:sub(3):match("^([^^]*)%^?(%d*)%^?([%d.]*)%^?(k?)$")
	return { side = s:sub(1, 1), kind = s:sub(2, 2), text = text or "", map = tonumber(map) or 0, pct = tonumber(pct), k = k == "k" }
end

-- Item records, parsed once per data table (the tests swap in their own): S.byInv[inventory type] = { rec, ... },
-- S.byId[id] = rec; rec = { id, lv, band, inv, cls, sub, mask, bop, srcs = { source, ... } }.
local function Index()
	local d = D()
	if S.byInv and S.info == (d and d.info) then
		return S.byInv
	end
	S.info = d and d.info
	S.byInv, S.byId = {}, {}
	local strings = d and type(d.src) == "table" and d.src or {}
	local parsed = {}
	for id, info in pairs(d and d.info or {}) do
		local lv, band, inv, kind, mask, flags, list = tostring(info):match("^(%d+);(%d*);(%d+);(%d+);(%d+);(%a*);([%d,]*)$")
		if lv then
			local srcs = {}
			for n in list:gmatch("%d+") do
				n = tonumber(n)
				if parsed[n] == nil then
					local s = strings[n]
					parsed[n] = type(s) == "string" and #s >= 2 and Source(s) or false
				end
				if parsed[n] then
					srcs[#srcs + 1] = parsed[n]
				end
			end
			lv, inv, kind = tonumber(lv), tonumber(inv), tonumber(kind)
			local rec = {
				id = id,
				lv = lv,
				band = math.max(1, tonumber(band) or lv),
				inv = inv,
				cls = math.floor(kind / 100),
				sub = kind % 100,
				mask = tonumber(mask),
				bop = flags:find("b", 1, true) ~= nil,
				srcs = srcs,
			}
			local list2 = S.byInv[inv] or {}
			S.byInv[inv] = list2
			list2[#list2 + 1] = rec
			S.byId[id] = rec
		end
	end
	return S.byInv
end

-- A class's rules from the data: { a = { [armor subclass] = level }, w = { [weapon subclass] = level }, dw = level }.
local function Rules(token)
	local d = D()
	local p = d and type(d.prof) == "table" and d.prof[token or ""]
	if type(p) ~= "table" then
		return nil
	end
	if S.parsed[token] then
		return S.parsed[token]
	end
	local r = { a = {}, w = {}, dw = tonumber(p.dw) or 0 }
	for sub, lv in tostring(p.a):gmatch("(%d+):(%d+)") do
		r.a[tonumber(sub)] = tonumber(lv)
	end
	for sub, lv in tostring(p.w):gmatch("(%d+):(%d+)") do
		r.w[tonumber(sub)] = tonumber(lv)
	end
	S.parsed[token] = r
	return r
end

-- Whether the class can use the item, and from which level (nil: never). slot: the slot being shown.
local function CanUse(rec, token, classId, rules, slot)
	if rec.mask ~= 0 and classId and math.floor(rec.mask / 2 ^ (classId - 1)) % 2 ~= 1 then
		return nil
	end
	if not rules then
		return 1 -- the game could not say who you are: everything is listed
	end
	if rec.cls == 4 then
		if FREE_INV[rec.inv] or rec.sub == 0 then
			return 1
		end
		if rec.sub >= 7 and rec.sub <= 9 then
			return RELIC[token or ""] == rec.sub and 1 or nil
		end
		return rules.a[(rec.sub == 5 or rec.sub == 6) and 6 or rec.sub]
	elseif rec.cls == 2 then
		if rec.sub == 20 then
			return nil -- a fishing pole is not an upgrade
		end
		local lv = rec.sub == 14 and 1 or rules.w[rec.sub]
		if lv and slot.key == "off" and (rec.inv == 13 or rec.inv == 22) then
			-- a weapon in the off hand is dual wielding
			return rules.dw > 0 and math.max(lv, rules.dw) or nil
		end
		return lv
	end
	return nil
end

-- Whether you can use a source: your faction's (unless Show Both Factions' Items), and gear that binds when
-- crafted only if you have the profession. Returns ok, and a note when your skill is short of the recipe's.
-- Show World Drops is about the boss lists: a world drop is a source here like any other.
local function Usable(s, rec)
	if not S.hide then
		-- once per refresh (RefreshUpgrades clears it): the option and your faction do not change mid-pass
		S.hide = { a = ns.Hidden({ faction = "Alliance" }), h = ns.Hidden({ faction = "Horde" }) }
	end
	if S.hide[s.side] then
		return false
	end
	if s.kind == "c" and rec.bop then
		local prof, need = s.text:match("^(%a+)"), tonumber(s.text:match("(%d+)$"))
		local have = prof and ProfSkill(prof) or 0
		if have <= 0 then
			return false
		end
		if need and have < need then
			return true, ("Binds when picked up: you make it yourself (you have %s %d)."):format(prof, have)
		end
		return true, "Binds when picked up: you make it yourself."
	end
	return true
end

-- How a source reads: "Quest: Prayer to Elune, Ashenvale", "Drops from Fernfeather (rare) in Zephras Isle".
local function SourceText(s)
	local text
	local zone = Zone(s.map)
	if s.kind == "m" or s.kind == "R" then
		text = "Drops from " .. (s.text ~= "" and s.text or (s.kind == "R" and "a rare creature" or "creatures")) .. (s.kind == "R" and s.text ~= "" and " (rare)" or "")
		if zone ~= "" then
			text = text .. " in " .. zone
		end
	else
		text = s.text ~= "" and ((PREFIX[s.kind] or "") .. s.text) or NAMELESS[s.kind] or PREFIX[s.kind] or ""
		if zone ~= "" and (s.kind == "q" or s.kind == "V") then
			text = text .. ", " .. zone
		end
	end
	return text
end

-- The sources you can use, as display text: { short, full, k, note }.
local function SourceLines(rec)
	local out = {}
	for _, s in ipairs(rec.srcs) do
		local ok, note = Usable(s, rec)
		if ok then
			local text = SourceText(s)
			local faction = s.side == "a" and "Alliance" or (s.side == "h" and "Horde" or nil)
			local full = text .. (s.pct and s.pct > 0 and (" (" .. ns.Chance(s.pct) .. ")") or "") .. (faction and (" [" .. faction .. "]") or "")
			out[#out + 1] = { short = text, full = full, k = s.k, note = note }
		end
	end
	return out
end

-- Where a piece of gear comes from, for item tooltips (Tooltip.lua): { { text = , pct = , k = }, ... } in the
-- data's order, or nil when the Upgrades data does not list the item. The other faction's sources are left out
-- (unless Show Both Factions' Items), and so are dungeon and raid bosses: the Dungeons data gives those, with
-- their chances. Crafted gear stays in whatever your professions: the tooltip says how it is made.
-- Reads only this item's record: a bag full of hovers never builds the Upgrades tab's index.
function ns.GearSources(id)
	local d = D()
	local info = d and d.info[id]
	local list = type(info) == "string" and info:match(";([%d,]*)$")
	if not list then
		return nil
	end
	local hide = { a = ns.Hidden({ faction = "Alliance" }), h = ns.Hidden({ faction = "Horde" }) }
	local out = {}
	for n in list:gmatch("%d+") do
		local str = type(d.src) == "table" and d.src[tonumber(n)]
		local src = type(str) == "string" and #str >= 2 and Source(str) or nil
		if src and src.kind ~= "d" and not hide[src.side] then
			local text = SourceText(src)
			if text ~= "" then
				out[#out + 1] = { text = text, pct = src.pct, k = src.k }
			end
		end
	end
	return out
end

-- Whether any source is one you can use (SourceLines without the text).
local function HasSource(rec)
	for _, s in ipairs(rec.srcs) do
		if Usable(s, rec) then
			return true
		end
	end
	return false
end

-- Whether a worn item is a two-handed weapon: the data says, else the game's instant info.
local function TwoHanded(w)
	if not (w and w.id) then
		return false
	end
	local rec = S.byId and S.byId[w.id]
	if rec then
		return rec.inv == TWO_HAND
	end
	if C_Item and C_Item.GetItemInfoInstant then
		local ok, _, _, _, loc = pcall(C_Item.GetItemInfoInstant, w.id)
		if ok and not Secret(loc) and loc == "INVTYPE_2HWEAPON" then
			return true
		end
	end
	return false
end

-- ---------------------------------------------------------------- scoring

local function Score(stats, chosen)
	local t = 0
	for key in pairs(chosen) do
		local st = STAT_BY_KEY[key]
		if st and stats[key] then
			t = t + st.w * stats[key]
		end
	end
	return t
end

local function Fmt(n)
	if math.abs(n) >= 10 then
		return ("%d"):format(math.floor(n + 0.5))
	end
	return ((("%.1f"):format(n):gsub("%.0$", "")))
end

local function Words(text)
	local out = {}
	for w in tostring(text or ""):lower():gmatch("%S+") do
		out[#out + 1] = w
	end
	return out
end

-- A worn item's name for a sentence.
local function WornName(w)
	local name = w and w.id and ns.Item(w.id) or ""
	return name ~= "" and name or "what you wear"
end

-- What a candidate must beat: { score, stats, name }. The lower of a pair of slots (rings, trinkets); a
-- two-hander takes the main and off hand together.
local function Base(slot, inv, chosen)
	if slot.key == "main" and inv == TWO_HAND then
		local m, o = Worn(16), Worn(17)
		if not o then
			return { score = m and Score(m.stats, chosen) or 0, stats = m and m.stats, name = m and WornName(m) }
		end
		local stats = {}
		for _, w in ipairs({ m or { stats = {} }, o }) do
			for k, v in pairs(w.stats) do
				stats[k] = (stats[k] or 0) + v
			end
		end
		return { score = Score(stats, chosen), stats = stats, name = m and (WornName(m) .. " and " .. WornName(o)) or WornName(o) }
	end
	local best
	for _, e in ipairs(slot.equip) do
		local w = Worn(e)
		local sc = w and Score(w.stats, chosen) or 0
		if not best or sc < best.score then
			best = { score = sc, stats = w and w.stats or nil, name = w and WornName(w) or nil }
		end
	end
	return best
end

-- ---------------------------------------------------------------- the candidates

-- A band's levels for your level L: lo, hi (0 and 999 for Any Level), and how to say them.
local function Range(b, L)
	if b.hi >= 99 then
		return 0, 999
	end
	return math.min(LEVEL_MAX, math.max(1, L + b.lo)), math.min(LEVEL_MAX, math.max(1, L + b.hi))
end

local function RangeText(lo, hi)
	if hi >= 999 then
		return "All"
	end
	return lo == hi and tostring(lo) or (lo .. "-" .. hi)
end

-- What every pass needs to know about you: { token, classId, rules, L, worn = { [item id] = true }, twoHand }.
local function Context(L)
	local token, classId = PlayerClass()
	local ctx = { token = token, classId = classId, rules = Rules(token), L = L, worn = {} }
	for _, e in ipairs(EQUIP_IDS) do
		local w = Worn(e)
		if w and w.id then
			ctx.worn[w.id] = true
		end
	end
	Index()
	ctx.twoHand = TwoHanded(Worn(16))
	return ctx
end

-- Calls fn(rec, wear) for each of the slot's items listed in lo..hi that your class can use by the band's
-- end, from a source you can use, that you do not wear already and that the game has not refused to send.
local function Each(slot, lo, hi, ctx, fn)
	for _, inv in ipairs(slot.inv) do
		for _, rec in ipairs(Index()[inv] or {}) do
			if rec.band >= lo and rec.band <= hi and not ctx.worn[rec.id] and not S.dead[rec.id] then
				local wear = CanUse(rec, ctx.token, ctx.classId, ctx.rules, slot)
				if wear and wear <= math.max(hi, ctx.L) and HasSource(rec) then
					fn(rec, wear)
				end
			end
		end
	end
end

-- How many of the slot's items beat what you wear, among those the game has sent so far (nil: none yet).
-- Reads (and asks the game for) every item in the band, not only those a visit to the slot has read, so a
-- new band or stat counts at once and fills in as items arrive.
local function CountUpgrades(slot, lo, hi, ctx, chosen, budget)
	local n, seen, bases = 0, 0, {}
	Each(slot, lo, hi, ctx, function(rec)
		local c = ItemStats(rec.id, budget)
		if c then
			seen = seen + 1
			bases[rec.inv] = bases[rec.inv] or Base(slot, rec.inv, chosen)
			if Score(c, chosen) - bases[rec.inv].score > 0.0001 then
				n = n + 1
			end
		end
	end)
	return seen > 0 and n or nil
end

-- ---------------------------------------------------------------- the panes

local function Tip(title, lines)
	return function()
		GameTooltip:SetText(title, 1, 0.82, 0)
		for _, l in ipairs(lines) do
			GameTooltip:AddLine(l, 1, 1, 1, true)
		end
	end
end

local function Choose(fn)
	return function(...)
		fn(...)
		if ns.WindowKit then
			local f = ns.WindowFrame and ns.WindowFrame()
			if f then
				local kit = ns.WindowKit()
				kit.Top(f.right)
			end
		end
		ns.RefreshWindow()
	end
end

local function LeftRows(up, kit, ctx, lo, hi, chosen)
	local rows = {}
	local anyStat = next(chosen) ~= nil
	local budget = { n = COUNT_FETCH }
	for _, slot in ipairs(SLOTS) do
		local lines = {}
		for _, e in ipairs(slot.equip) do
			local w = Worn(e)
			if w then
				lines[#lines + 1] = ("You wear %s%s."):format(WornName(w), w.ilvl and (", item level " .. w.ilvl) or "")
			end
		end
		if #lines == 0 then
			lines[1] = "Nothing worn here."
		end
		local n -- false: a two-hander fills it; nil: nothing to count yet
		if slot.key == "off" and ctx.twoHand then
			n = false
		elseif anyStat then
			n = CountUpgrades(slot, lo, hi, ctx, chosen, budget)
		end
		local mark = ""
		if n == false then
			mark = kit.DIM .. "-|r"
			lines[#lines + 1] = "Your two-handed weapon takes this hand."
		elseif n and n > 0 then
			mark = GREEN .. n .. "|r"
			lines[#lines + 1] = ("%d upgrade%s in this band for your stats, among the items the game has sent so far."):format(n, n == 1 and "" or "s")
		elseif n == 0 then
			mark = kit.DIM .. "0|r"
			lines[#lines + 1] = "No upgrade in this band for your stats, among the items the game has sent so far."
		end
		local key = slot.key
		rows[#rows + 1] = {
			text = slot.name,
			right = mark,
			selected = up.slot == key,
			onClick = Choose(function()
				up.slot = key
			end),
			onEnter = Tip(slot.name, lines),
		}
	end
	return rows
end

local function MidRows(up, kit, L, source, shares)
	local rows = { { head = "Levels" } }
	for i, b in ipairs(BANDS) do
		local lo, hi = Range(b, L)
		local n = i
		rows[#rows + 1] = {
			text = b.name,
			right = kit.DIM .. RangeText(lo, hi) .. "|r",
			selected = up.band == i,
			onClick = Choose(function()
				up.band = n
			end),
			onEnter = Tip(b.name, {
				hi >= 999 and "Every level." or (lo == hi and ("Items for level %d."):format(lo) or ("Items for levels %d to %d."):format(lo, hi)),
				"An item's level is the one it needs, or for one that needs none, the level of its quest.",
			}),
		}
	end
	rows[#rows + 1] = { head = "Stats" }
	rows[#rows + 1] = {
		text = "From Your Gear",
		right = up.guess and (UI.InlineAtlas(UI.ATLAS.ok, 12)) or "",
		selected = up.guess,
		onClick = Choose(function()
			up.guess = true
		end),
		onEnter = Tip("From Your Gear", {
			source == "class" and "Nothing you wear gave a number yet, so these are the usual stats for your class." or "Picks the stats that most of what you wear gives, and follows your gear when you change it.",
			"Click a stat to choose your own instead. Click here to go back to the guess.",
		}),
	}
	for _, st in ipairs(STATS) do
		local key = st.key
		local on = up.stats[key] and true or false
		rows[#rows + 1] = {
			text = st.name,
			right = on and (UI.InlineAtlas(UI.ATLAS.ok, 12)) or "",
			onClick = Choose(function()
				up.guess = false
				up.stats[key] = (not on) or nil
			end),
			onEnter = function()
				GameTooltip:SetText(st.name, 1, 0.82, 0)
				GameTooltip:AddLine(st.tip, 1, 1, 1, true)
				if up.guess and shares[key] then
					GameTooltip:AddLine(("From your gear: %d%% of what it gives."):format(math.floor(shares[key] * 100 + 0.5)), 0.2, 1, 0.6, true)
				end
			end,
		}
	end
	return rows
end

-- The per-stat lines of an item's tooltip: what it gives for each stat you chose, and what you have there.
local function ItemLines(rec, stats, base, gain, wearLv)
	local lines = {}
	lines[#lines + 1] = { ("Gain: %s%s"):format(gain >= 0 and "+" or "", Fmt(gain)), gain > 0 and 0.3 or 0.7, gain > 0 and 1 or 0.7, gain > 0 and 0.3 or 0.7 }
	lines[#lines + 1] = base.name and ("Compared with " .. base.name .. ".") or "Compared with an empty slot."
	for _, st in ipairs(STATS) do
		local v, b = stats[st.key], base.stats and base.stats[st.key]
		if (v and v ~= 0) or (b and b ~= 0) then
			lines[#lines + 1] = { ("%s: %s (you have %s)"):format(st.name, Fmt(v or 0), Fmt(b or 0)), 0.8, 0.8, 0.8 }
		end
	end
	if rec.lv > 0 then
		lines[#lines + 1] = ("Needs level %d."):format(rec.lv)
	else
		lines[#lines + 1] = ("No level needed. Listed with level %d gear."):format(rec.band)
	end
	if wearLv > math.max(rec.lv, 1) then
		lines[#lines + 1] = { ("Your class wears this kind from level %d."):format(wearLv), 1, 0.5, 0.3 }
	end
	return lines
end

-- The right pane's rows. Returns how many score above what you wear, how many wait for the game, how many
-- the band has, and the slot and band.
local function RightRows(up, kit, ctx, query, chosen, rows)
	local slot = SLOT_BY_KEY[up.slot]
	local band = BANDS[up.band]
	if slot.key == "off" and ctx.twoHand then
		return 0, 0, 0, slot, band
	end
	local lo, hi = Range(band, ctx.L)
	local words = query and Words(query) or {}
	local budget = { n = FETCH_MAX }
	local anyStat = next(chosen) ~= nil
	local bases = {}

	local scored, waiting, total = {}, 0, 0
	Each(slot, lo, hi, ctx, function(rec, wear)
		local name = ns.Item(rec.id)
		for _, w in ipairs(words) do
			if not name:lower():find(w, 1, true) then
				return
			end
		end
		total = total + 1
		local stats = {}
		if anyStat then
			stats = ItemStats(rec.id, budget) -- nil until the game has the item
		end
		if not stats then
			waiting = waiting + 1
			return
		end
		bases[rec.inv] = bases[rec.inv] or Base(slot, rec.inv, chosen)
		local base = bases[rec.inv]
		local gain = Score(stats, chosen) - base.score
		if gain > 0.0001 then
			scored[#scored + 1] = { rec = rec, stats = stats, gain = gain, base = base, wear = math.max(wear, rec.lv) }
		end
	end)
	table.sort(scored, function(a, b)
		if a.gain ~= b.gain then
			return a.gain > b.gain
		end
		if a.rec.band ~= b.rec.band then
			return a.rec.band > b.rec.band
		end
		return a.rec.id < b.rec.id
	end)

	for i, e in ipairs(scored) do
		if i > SHOW_MAX then
			break
		end
		local id = e.rec.id
		local owned = ns.Owned(id)
		local srcs = SourceLines(e.rec)
		local all = ItemLines(e.rec, e.stats, e.base, e.gain, e.wear)
		all[#all + 1] = "From:"
		for _, s in ipairs(srcs) do
			if s.k then
				all[#all + 1] = { s.full .. " (Classic data, not seen in Forever yet)", 0.7, 0.7, 0.7 }
			else
				all[#all + 1] = { s.full, 1, 0.82, 0 }
			end
			if s.note then
				all[#all + 1] = { s.note, 0.7, 0.7, 0.7 }
			end
		end
		rows[#rows + 1] = {
			icon = ns.ItemIconFile(id),
			text = kit.DIM .. (e.rec.lv > 0 and e.rec.lv or e.rec.band) .. "|r " .. ns.Colored(id),
			sub = srcs[1] and srcs[1].short or "",
			right = ns.Marks(id, owned) .. GREEN .. "+" .. Fmt(e.gain) .. "|r",
			item = id,
			owned = owned,
			lines = all,
			onEnter = kit.ItemTip,
			onClick = kit.ItemClick,
		}
	end
	if waiting > 0 then
		rows[#rows + 1] = {
			text = kit.DIM .. ("Loading %d more item%s from the game...|r"):format(waiting, waiting == 1 and "" or "s"),
			onEnter = Tip("Loading", { "The game sends an item's stats when asked. The list fills in as they arrive." }),
		}
	end
	return #scored, waiting, total, slot, band
end

-- What to say when the band has nothing for the slot: the next band that has something, if one does.
local function NothingText(up, ctx, slot)
	local lo, hi = Range(BANDS[up.band], ctx.L)
	for i = up.band + 1, #BANDS do
		local blo, bhi = Range(BANDS[i], ctx.L)
		local n = 0
		Each(slot, blo, bhi, ctx, function()
			n = n + 1
		end)
		if n > 0 then
			local at = lo == hi and ("level " .. lo) or ("levels " .. RangeText(lo, hi))
			return ("Nothing for your class at %s. %s has %d: pick it under Levels."):format(at, BANDS[i].name, n)
		end
	end
	return "Nothing your class can use for this slot here."
end

-- ---------------------------------------------------------------- the window's two entry points

local function Later()
	if S.scheduled or not (C_Timer and C_Timer.After) then
		return
	end
	S.scheduled = true
	C_Timer.After(0.3, function()
		S.scheduled = false
		if ns.enabled and ns.RefreshWindow then
			root.TryQuiet(ns, "upgrades", ns.RefreshWindow) -- any tab: an item another tab asked for may have come too
		end
	end)
end

-- An item arrived (or failed to). One of ours that failed is asked for once more on the next pass, then
-- dropped from the lists.
local function OnLoaded(_, id, success)
	if Secret(id) or type(id) ~= "number" then
		return
	end
	local mine = S.inflight[id]
	local theirs = ns.ItemArrived and ns.ItemArrived(id)
	if mine then
		S.inflight[id] = nil
		if not Secret(success) and success == false then
			if S.retried[id] then
				S.dead[id] = true
			else
				S.retried[id] = true
				S.requested[id] = nil
			end
		end
	end
	if mine or theirs then
		Later() -- one refresh for a run of arrivals
	end
end

local function OnWorn()
	S.worn = nil
	if ns.CurrentTab() == "upgrades" then
		Later()
	end
end

local function Watch()
	if S.watching then
		return
	end
	S.watching = true
	ns:RegisterEvent("GET_ITEM_INFO_RECEIVED", OnLoaded)
	ns:RegisterEvent("ITEM_DATA_LOAD_RESULT", OnLoaded)
	ns:RegisterEvent("PLAYER_EQUIPMENT_CHANGED", OnWorn)
	ns:RegisterEvent("PLAYER_LEVEL_UP", OnWorn)
end

-- The window watches item loads from its first open (ns.Item asks the game for names no data file has).
ns.WatchItems = Watch

function ns.UpgradesVisible(frame, shown)
	if shown then
		Watch()
	end
end

-- The tab's three lists and what to say when the right one is empty (Window.lua lays them out).
function ns.RefreshUpgrades(frame, query)
	Watch()
	S.worn, S.profs, S.hide = nil, nil, nil
	local kit = ns.WindowKit()
	local d = D()
	frame.left.title:SetText("Slots")
	frame.mid.title:SetText("Levels And Stats")
	if not d then
		frame.right.title:SetText("")
		return {}, {}, {}, "No upgrade data in this build."
	end
	local up = Up()
	local L = PlayerLevel()
	local ctx = Context(L)
	local guessed, shares, source = Guess()
	if up.guess and next(guessed) ~= nil then
		up.stats = guessed
	end
	local chosen = up.stats
	local right = {}
	local good, waiting, total, slot, band = RightRows(up, kit, ctx, query, chosen, right)
	frame.right.title:SetText(("%s, %s"):format(slot.name, band.name:lower()))
	local empty
	if slot.key == "off" and ctx.twoHand then
		empty = "You wear a two-handed weapon. An off-hand item needs a one-handed weapon in your main hand."
	elseif next(chosen) == nil then
		empty = "Pick at least one stat."
	elseif total == 0 then
		empty = query and "No item here matches that name." or NothingText(up, ctx, slot)
	elseif good == 0 and waiting == 0 then
		empty = ("%d item%s in this band, none better than what you wear for these stats. Try more stats or a wider band."):format(total, total == 1 and "" or "s")
	else
		empty = ""
	end
	local lo, hi = Range(band, L)
	return LeftRows(up, kit, ctx, lo, hi, chosen), MidRows(up, kit, L, source, shares), right, empty
end

ns.UPGRADES_NOTE = (D() and ns.TabData.upgrades.note) or "Gear that fits your class, scored on the stats you pick."
ns.UPGRADES_CREDITS = (D() and ns.TabData.upgrades.credits) or {}
