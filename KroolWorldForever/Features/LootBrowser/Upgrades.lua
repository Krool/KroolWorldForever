-- Loot Browser's Upgrades tab (owner, 2026-12-09: "maybe another tab for searching for upgrade? like level
-- bands around your current level and you select slot and stats you want. could guess based on the stats
-- they are wearing."). Left: the equipment slots, with how many upgrades each has. Middle: a level band
-- around your level and the stats you care about (first guessed from your gear). Right: the slot's gear in
-- the band that your class can use, scored on those stats against what you wear, best first.
--
-- Data: TabUpgrades.lua (tools/lootbrowser-data/gen-upgrades.js): each candidate's level, the level it is
-- listed at, slot, kind, class limit, binding, sources and stats, and the classes' armor and weapon rules. The data's
-- stats (0.71.0) score every slot at once, in slices of a frame (ReadAll, ns.Work); then the game's own numbers
-- (C_Item.GetItemStats on the item's link, asked for with C_Item.RequestLoadItemDataByID) take their place for the
-- rows shown, and only those are asked for (View). Until 0.70.1 every item in the band was, and every arrival read all
-- fifteen slots again. Forever's on-equip spells (attack power, spell damage, healing, mana per 5 and the like) are in
-- the data too (`equip`, from its ItemEffect and SpellEffect tables), so they score in any client language; only an
-- item the data does not cover is read from its English "Equip:" lines. A weapon's "Chance on hit:" as well (`proc`:
-- what it gives on average, ProcScore). A swap also counts the set bonuses it breaks or completes (`sets`, SetSwap).
-- Advice only: nothing is equipped, bought or used from here.
-- docs/features/lootbrowser-upgrades.md.

local _, root = ...
local ns = root.Feature("lootbrowser")
local UI = root.UI

local FETCH_MAX = 40 -- item loads asked for in one pass (each arrival's refresh asks for more)
local COUNT_FETCH = 30 -- and for the other slots' counts, after the chosen slot's own
local READ_MAX = 40 -- loaded items whose stats and tooltip are read in one pass (the next pass reads more)
local SHOW_MAX = 150 -- rows listed on the right
local EACH = 5 -- and for each slot under All
local DRAW_EVERY = 250 -- milliseconds between two drawings of the lists while the slots are read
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
-- Above them (owner, 2026-12-25: "lets add an All category for gear filter. only load the top ones from other
-- categories"): the best EACH of every slot, the slot with the biggest gain first.
local ALL = { key = "all", name = "All" }
local SLOT_BY_KEY = { all = ALL }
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
	{ key = "sd", name = "Spell Damage", w = 1, tip = "Damage of your spells. Spell power counts, and so does one school's damage when your spells are of that school (a Shaman's Nature and Fire, not Shadow)." },
	{ key = "heal", name = "Healing", w = 1, tip = "Healing of your spells (spell power counts)." },
	{ key = "mp5", name = "Mana Per 5 Sec", w = 2, tip = "Mana back during a fight." },
	-- Health per 5, Block Value and Expertise since 0.65.0 (owner, 2026-12-21: "i feel like i should get some weight to
	-- hp per 5 on protection warrior"): WoWSims weighs all three, and 32, 12 and 7 of Forever's items give them.
	{ key = "hp5", name = "Health Per 5 Sec", w = 0.5, tip = "Health back every 5 seconds, in a fight and out of one. Worth half a point of Strength." },
	{ key = "crit", name = "Critical Strike", w = 1, tip = "Critical strike rating: 14 is 1% more crits." },
	{ key = "hit", name = "Hit", w = 1.5, tip = "Hit rating: 10 is 1% fewer misses." },
	{ key = "def", name = "Defense", w = 1.5, tip = "Defense skill: harder to crit, fewer hits land." },
	{ key = "avoid", name = "Dodge, Parry, Block", w = 1, tip = "Avoidance rating: 12 dodge, 15 parry or 5 block is 1%." },
	{ key = "bv", name = "Block Value", w = 1, tip = "Damage a shield block stops, beyond the shield's own block value (which is not counted)." },
	{ key = "exp", name = "Expertise", w = 1.5, tip = "Expertise rating: fewer of your attacks dodged or parried." },
	{ key = "dps", name = "Weapon Damage Per Second", w = 5, tip = "How hard the weapon hits: most of a fighter's damage." },
}
local STAT_BY_KEY = {}
for _, s in ipairs(STATS) do
	STAT_BY_KEY[s.key] = s
end
-- One school's spell damage ("Increases damage done by Shadow spells and effects by up to 21."): a stat of its own,
-- since it counts only for spells of that school. Shadoweave Mask's Shadow damage counted for a Shaman (owner,
-- 2026-12-13). Spec weights give each school its worth (WoWSims': Elemental's Fire 0.31 and Nature 0.69, Shadow
-- nothing); ticked Spell Damage counts the largest of your spells' schools (S.schools, MySchools).
local SCHOOLS = {
	{ key = "sdArcane", word = "arcane", name = "Arcane" },
	{ key = "sdFire", word = "fire", name = "Fire" },
	{ key = "sdFrost", word = "frost", name = "Frost" },
	{ key = "sdHoly", word = "holy", name = "Holy" },
	{ key = "sdNature", word = "nature", name = "Nature" },
	{ key = "sdShadow", word = "shadow", name = "Shadow" },
}
local SCHOOL_BY_KEY, SCHOOL_BY_WORD, ALL_SCHOOLS = {}, {}, {}
for _, sc in ipairs(SCHOOLS) do
	SCHOOL_BY_KEY[sc.key], SCHOOL_BY_WORD[sc.word], ALL_SCHOOLS[sc.key] = sc, sc, true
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
	ITEM_MOD_HEALTH_REGEN_SHORT = "hp5", -- ItemSparse stat 46
	ITEM_MOD_HEALTH_REGENERATION_SHORT = "hp5",
	ITEM_MOD_BLOCK_VALUE_SHORT = "bv", -- 48
	ITEM_MOD_EXPERTISE_RATING_SHORT = "exp", -- 37
	ITEM_MOD_DAMAGE_PER_SECOND_SHORT = "dps",
	RESISTANCE0_NAME = "armor",
}
local TAKE_MAX = { ap = true, crit = true, hit = true, mp5 = true, hp5 = true }
-- An "Equip:" line in percent, in rating (what Forever's items give for 1%).
local PER_PCT = { crit = 14, hit = 10, dodge = 12, parry = 15, block = 5 }
-- Hit counts only up to the cap (0.50.2): the spec weights are what a point is worth below it (WoWSims measured Arms
-- and Fury 2H on gear at the 8% cap, "Hit is its value below it"), and past it a point is worth nothing. In percent:
-- 8 for melee and ranged, as WoWSims says; 16 for spells, Classic's spell cap against a raid boss.
local HIT_CAP = { melee = 8, ranged = 8, spell = 16 }
-- Your hit, as Forever's character sheet adds it (PaperDollFrameStats.lua, Camelot):
-- GetCombatRatingBonus(CR_HIT_*) + the kind's modifier (talents, buffs).
local HIT_API = {
	melee = { cr = "CR_HIT_MELEE", mod = "GetHitModifier" },
	ranged = { cr = "CR_HIT_RANGED", mod = "GetRangedHitModifier" },
	spell = { cr = "CR_HIT_SPELL", mod = "GetSpellHitModifier" },
}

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
local SchoolPart, SchoolNames -- (defined with the scoring and the panes)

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

-- The talent tree with the most points: { index = its place (1-3, the game's order), points }, or nil before the
-- first point or when the game cannot say. Forever's three trees are groups of one trait tree, read the way its
-- talent window reads them (Blizzard_PlayerSpells, Camelot/ClassTalents: GetGroupDisplayInfoByTreeID, then
-- GetGroupCurrencyInfo's spent points). A tie goes to the earlier tree. Read once per refresh (S.tree).
local function ReadTree()
	local function Call(f, ...)
		if type(f) ~= "function" then
			return nil
		end
		local ok, v = pcall(f, ...)
		if ok and not Secret(v) then
			return v
		end
	end
	local CT, T, SI = C_ClassTalents, C_Traits, C_SpecializationInfo
	if type(CT) ~= "table" or type(T) ~= "table" then
		return nil
	end
	local cfg = Call(CT.GetActiveConfigID)
	if type(cfg) ~= "number" and type(SI) == "table" then
		local group = Call(SI.GetActiveSpecGroup)
		if type(group) == "number" then
			cfg = Call(SI.GetCombatConfigIDForSpecGroup, group)
		end
	end
	if type(cfg) ~= "number" then
		return nil
	end
	local info = Call(T.GetConfigInfo, cfg)
	local ids = type(info) == "table" and info.treeIDs
	if Secret(ids) or type(ids) ~= "table" then
		return nil
	end
	local tree = ids[1]
	if Secret(tree) or type(tree) ~= "number" then
		return nil
	end
	local groups = Call(T.GetGroupDisplayInfoByTreeID, tree)
	if type(groups) ~= "table" then
		return nil
	end
	local list = {}
	for _, g in ipairs(groups) do
		if not Secret(g) and type(g) == "table" then
			local id, order = g.groupID, g.orderIndex
			if not Secret(id) and not Secret(order) and type(id) == "number" and type(order) == "number" then
				list[#list + 1] = { id = id, order = order }
			end
		end
	end
	table.sort(list, function(a, b)
		return a.order < b.order
	end)
	local wanted = {}
	for i, g in ipairs(list) do
		wanted[i] = g.id
	end
	local spent = {}
	local cur = #wanted > 0 and Call(T.GetGroupCurrencyInfo, cfg, wanted)
	for _, gi in ipairs(type(cur) == "table" and cur or {}) do
		if not Secret(gi) and type(gi) == "table" then
			local id, infos = gi.traitNodeGroupID, gi.currencyInfos
			local c = not Secret(infos) and type(infos) == "table" and infos[1]
			if not Secret(id) and type(id) == "number" and not Secret(c) and type(c) == "table" then
				local n = c.spent
				if not Secret(n) and type(n) == "number" then
					spent[id] = n
				end
			end
		end
	end
	local best, points = nil, 0
	for i, g in ipairs(list) do
		local n = spent[g.id] or 0
		if n > points then
			best, points = i, n
		end
	end
	return best and { index = best, points = points } or nil
end

local function TopTree()
	if S.tree == nil then
		local ok, t = pcall(ReadTree)
		S.tree = ok and t or false
	end
	return S.tree or nil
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
-- hunter: ranged stats count.
local function EquipLine(text, have, into, hunter)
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
	-- or an enemy's stat, conditions ("in Forest areas") and damage dealt when you block.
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
	-- One school's damage, as that school's stat (SCHOOLS). A line listed twice counts once.
	a, b = text:match("^increases damage done by (%a+) spells and effects by up to " .. N .. "%.")
	if a then
		local sc = SCHOOL_BY_WORD[a]
		b = tonumber(b)
		if sc and b and b > (into[sc.key] or 0) then
			into[sc.key] = b
		end
		return
	end
	-- Mana back is Mana Per 5 Sec; health back ("Restores 15 health per 5 sec.", Unbridled Leggings) is Health Per
	-- 5 Sec since 0.65.0 (it counted nothing from 0.45.3, and as mana before).
	a = text:match("^restores " .. N .. " mana per 5 sec%.")
	if a then
		return add("mp5", a)
	end
	a = text:match("^restores " .. N .. " health per 5 sec%.") or text:match("^restores " .. N .. " health every 5 sec%.")
	if a then
		return add("hp5", a)
	end
	a = text:match("^increases the block value of your shield by " .. N .. "%.")
	if a then
		return add("bv", a)
	end
	a = text:match("^increases your expertise rating by " .. N .. "%.") or text:match("^increases expertise rating by " .. N .. "%.")
	if a then
		return add("exp", a)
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
	-- Ranged hit and ranged attack power are a hunter's; no class known counts them for nobody.
	local hunter = PlayerClass() == "HUNTER"
	for _, line in ipairs(data.lines) do
		if not Secret(line) and type(line) == "table" then
			local text = line.leftText
			if not Secret(text) and type(text) == "string" and text:sub(1, #prefix) == prefix then
				EquipLine(text:sub(#prefix + 1):lower(), have, into, hunter)
			end
		end
	end
	return into
end

-- The data's equip-effect stats for an item (TabUpgrades.lua's equip[id] = "ap=14,sd=8,critp=1"), in our stats
-- and only for a stat the game's table did not give, like EquipLine. nil when the data does not cover the item.
-- Percents become rating (PER_PCT); a hunter's ranged stats (rap, rhitp) count for a hunter only.
local DATA_PCT = { critp = { "crit", PER_PCT.crit }, hitp = { "hit", PER_PCT.hit }, rhitp = { "hit", PER_PCT.hit, true }, dodgep = { "avoid", PER_PCT.dodge }, parryp = { "avoid", PER_PCT.parry }, blockp = { "avoid", PER_PCT.block } }
local function ReadStats(s, have, hunter)
	local into = {}
	local function add(k, v)
		if v > 0 and have[k] == nil then
			if TAKE_MAX[k] then
				into[k] = math.max(into[k] or 0, v)
			else
				into[k] = (into[k] or 0) + v
			end
		end
	end
	-- (%w: "mp5" and "hp5" end in a digit. With %a their items scored nothing for them, until 0.70.0.)
	for k, v in s:gmatch("(%w+)=([%d%.]+)") do
		v = tonumber(v)
		local pct = DATA_PCT[k]
		if not v then
			-- not a number: nothing
		elseif k == "rap" then
			if hunter then
				add("ap", v)
			end
		elseif pct then
			if hunter or not pct[3] then
				add(pct[1], v * pct[2])
			end
		elseif STAT_BY_KEY[k] or SCHOOL_BY_KEY[k] then
			add(k, v)
		end
	end
	return into
end
local function EquipData(id, have, hunter)
	local d = D()
	local s = d and type(d.equip) == "table" and id and d.equip[id]
	return type(s) == "string" and ReadStats(s, have, hunter) or nil
end

-- A weapon's "Chance on hit:" (2026-12-17; owner: "we should try to account for proc on hit effects a little
-- right?"): the data's proc[id] = "dps=2.8,haste=3.07,str=47.2,ppm=1" (procstats.js) is what it gives on average
-- over a fight: damage a second, melee haste in percent (extra attacks too), and a buff's stats times its uptime.
-- It goes into the item's stats under "p_" keys (p_dps, p_haste, p_str, p_crit ...), apart from the item's own, so
-- the per-stat lines stay the item's own; ProcScore weighs it. Only from the data: tooltips are not read for it.
local PROC_KEYS = { "str", "agi", "sta", "int", "spi", "ap", "sd", "heal", "sdArcane", "sdFire", "sdFrost", "sdHoly", "sdNature", "sdShadow", "crit" }
local function ProcData(id, hunter)
	local d = D()
	local s = d and type(d.proc) == "table" and id and d.proc[id]
	if type(s) ~= "string" then
		return nil
	end
	local into = {}
	for k, v in s:gmatch("(%a+)=([%d%.]+)") do
		v = tonumber(v)
		if not v or v <= 0 then
			-- nothing
		elseif k == "rap" then
			if hunter then
				into.p_ap = (into.p_ap or 0) + v
			end
		elseif k == "critp" then
			into.p_crit = v * PER_PCT.crit
		elseif k == "ppm" or k == "dps" or k == "haste" or STAT_BY_KEY[k] or SCHOOL_BY_KEY[k] then
			into["p_" .. k] = (into["p_" .. k] or 0) + v
		end
	end
	return into.p_ppm and into or nil
end

-- A melee weapon's speed in seconds, from the data's speed["3.8"] = "item,item,..."; nil for anything else. The index is
-- built once per data table (the tests swap in their own).
local function SpeedOf(id)
	local d = D()
	local src = d and type(d.speed) == "table" and d.speed or false
	if S.speedSrc ~= src then
		S.speedSrc, S.speedOf = src, {}
		for sec, list in pairs(src or {}) do
			for i in tostring(list):gmatch("%d+") do
				S.speedOf[tonumber(i)] = tonumber(sec)
			end
		end
	end
	return id and S.speedOf[id] or nil
end

-- The speed on a weapon's tooltip ("Speed 3.80", on the right of the damage line; the word is the client's own SPEED), for
-- the weapons neither the client's table nor classic-db has.
local function TipSpeed(data)
	local word = type(SPEED) == "string" and SPEED or "Speed"
	local lines = type(data) == "table" and data.lines
	if Secret(lines) or type(lines) ~= "table" then
		return nil
	end
	for _, l in ipairs(lines) do
		local text = type(l) == "table" and l.rightText
		if not Secret(text) and type(text) == "string" and text:find(word, 1, true) then
			local n = tonumber(((text:match("%d+[%.,]%d+") or ""):gsub(",", ".")))
			if n and n > 0.5 and n < 10 then
				return n
			end
		end
	end
	return nil
end

-- The stats in the data's line for an item (info's eighth field: "sta=4,int=10,armor=218,sp=6"), or nil when it does not
-- know them. Reads only this item's line.
local function StatText(id)
	local d = D()
	local info = d and id and d.info[id]
	return type(info) == "string" and info:match("^[^;]*;[^;]*;[^;]*;[^;]*;[^;]*;[^;]*;[^;]*;(.*)$") or nil
end

-- That text in our stats: what RawStats gives for the item, as ForeverDB read it. sp: spell power, both.
local function InfoStats(text, hunter)
	local out = {}
	for k, v in text:gmatch("(%w+)=(%-?[%d%.]+)") do
		v = tonumber(v)
		if k == "rap" then
			k = hunter and "ap" or nil
		end
		if not v or not k then
			-- not a number, or a hunter's stat
		elseif k == "sp" then
			out.sd, out.heal = (out.sd or 0) + v, (out.heal or 0) + v
		elseif TAKE_MAX[k] then
			out[k] = math.max(out[k] or 0, v)
		else
			out[k] = (out[k] or 0) + v
		end
	end
	return out
end

-- Everything the data says an item gives: its stats, its on-equip spells and its chance on hit.
local function DataStats(id, text, hunter)
	local stats = InfoStats(text, hunter)
	for k, v in pairs(EquipData(id, stats, hunter) or {}) do
		stats[k] = v
	end
	for k, v in pairs(ProcData(id, hunter) or {}) do
		stats[k] = v
	end
	stats.speed = SpeedOf(id)
	return stats
end

-- Everything the game says an item gives: the stat table plus the equip effects. The data first (no language
-- in it); an item it does not cover is read from its tooltip's "Equip:" lines. tip: returns the tooltip data. Then the
-- data's own line, for a stat neither named (one school's damage on a client that does not speak English).
local function Collect(link, tip)
	local stats = RawStats(link)
	local hunter = PlayerClass() == "HUNTER"
	local more = EquipData(ItemId(link), stats, hunter)
	if more == nil then
		local ok, data = pcall(tip)
		more = ok and TooltipStats(data, stats) or {}
	end
	for k, v in pairs(more) do
		stats[k] = v
	end
	local text = StatText(ItemId(link))
	for k, v in pairs(text and InfoStats(text, hunter) or {}) do
		if stats[k] == nil then
			stats[k] = v
		end
	end
	for k, v in pairs(ProcData(ItemId(link), hunter) or {}) do
		stats[k] = v
	end
	stats.speed = SpeedOf(ItemId(link))
	if not stats.speed and stats.dps then
		local ok, data = pcall(tip)
		stats.speed = ok and TipSpeed(data) or nil
	end
	return stats
end

-- A candidate's stats as the game gives them, or nil while it has not sent the item (a load is asked for while budget.n
-- lasts; one that fails is asked for once more, then dropped: OnLoaded) or this pass has read enough of them
-- (budget.read; budget.more then says another pass is due).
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
	if budget.read <= 0 then
		budget.more = true
		return nil
	end
	budget.read = budget.read - 1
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

-- ---- item sets (0.70.0). Owner, 2026-12-24: "it doesnt know about set bonus breaking like taking off my 3 piece
-- elements set for jumanza grips for healing". The data's sets[id] = { name, "item,item,...", "pieces;stats;text", ... }.

-- The data's sets, by item: S.setOf[item id] = set id. Built once per data table (the tests swap in their own).
local function SetIndex()
	local d = D()
	local src = d and type(d.sets) == "table" and d.sets or false
	if S.setSrc ~= src then
		S.setSrc, S.setOf, S.sets, S.setAsked = src, {}, {}, {}
		for sid, t in pairs(src or {}) do
			for id in tostring(t[2]):gmatch("%d+") do
				S.setOf[tonumber(id)] = sid
			end
		end
	end
	return S.setOf
end

-- GetItemInfo's set id (its 16th return): false for none, nil while the game has not sent the item.
local function GameSet(ok, name, ...)
	if not ok or Secret(name) or name == nil then
		return nil
	end
	local sid = select(15, ...)
	return not Secret(sid) and type(sid) == "number" and sid > 0 and sid or false
end

-- The set an item belongs to, or nil: the data's, else what the game says (pieces no table here lists). known: the data
-- knows the item, so its answer stands (asking the game about thousands of items would have it send them all).
local function SetOf(id, known)
	if not id then
		return nil
	end
	local sid = SetIndex()[id]
	if sid or known then
		return sid
	end
	sid = S.setAsked[id]
	if sid == nil and C_Item and C_Item.GetItemInfo then
		sid = GameSet(pcall(C_Item.GetItemInfo, id))
		S.setAsked[id] = sid
	end
	return sid or nil
end

-- A set: { name, known, at = { { n = pieces, stats, texts = { { text, scored }, ... } }, ... } }, fewest pieces first.
-- known: false when the data has no bonuses for it (a set only the game knows).
local function SetInfo(sid)
	SetIndex()
	local set = S.sets[sid]
	if set then
		return set
	end
	local t = S.setSrc and S.setSrc[sid]
	local name = type(t) == "table" and t[1] or ""
	if name == "" and C_Item and C_Item.GetItemSetInfo then
		local ok, n = pcall(C_Item.GetItemSetInfo, sid)
		name = ok and not Secret(n) and type(n) == "string" and n or ""
	end
	set = { name = name ~= "" and name or "An item set", known = false, at = {} }
	local byN = {}
	for i = 3, type(t) == "table" and #t or 0 do
		local n, stats, text = tostring(t[i]):match("^(%d+);([^;]*);(.*)$")
		n = tonumber(n)
		if n then
			set.known = true
			local b = byN[n]
			if not b then
				b = { n = n, stats = {}, texts = {} }
				byN[n] = b
				set.at[#set.at + 1] = b
			end
			-- One bonus may give crit twice, for melee and for spells: the larger, as an item's (RawStats).
			for k, v in pairs(ReadStats(stats, {}, PlayerClass() == "HUNTER")) do
				b.stats[k] = TAKE_MAX[k] and math.max(b.stats[k] or 0, v) or (b.stats[k] or 0) + v
			end
			b.texts[#b.texts + 1] = { text, stats ~= "" }
		end
	end
	table.sort(set.at, function(a, b)
		return a.n < b.n
	end)
	S.sets[sid] = set
	return set
end

-- How many pieces of each set you wear: { [set id] = n }. Read once per refresh (S.wornSets, with S.worn).
local function WornSets()
	if not S.wornSets then
		local t = {}
		for _, e in ipairs(EQUIP_IDS) do
			local w = Worn(e)
			local sid = w and SetOf(w.id)
			if sid then
				t[sid] = (t[sid] or 0) + 1
			end
		end
		S.wornSets = t
	end
	return S.wornSets
end

-- What taking off the items in these equipment slots, for an item of set sid (nil: of none), does to your set
-- bonuses: a list of { set, from, to = pieces before and after, dir = -1 lost or 1 gained, at = the bonuses, stats =
-- what they give together }, or nil when no bonus changes.
local function SetSwap(equip, sid)
	local by = {}
	for _, e in ipairs(equip) do
		local w = Worn(e)
		local s = w and SetOf(w.id)
		if s then
			by[s] = (by[s] or 0) - 1
		end
	end
	if sid then
		by[sid] = (by[sid] or 0) + 1
	end
	local ids = {}
	for s, n in pairs(by) do
		if n ~= 0 then
			ids[#ids + 1] = s
		end
	end
	table.sort(ids)
	local out = {}
	for _, s in ipairs(ids) do
		local set, from = SetInfo(s), WornSets()[s] or 0
		local to = from + by[s]
		local lo, hi = math.min(from, to), math.max(from, to)
		local e = { set = set, from = from, to = to, dir = to < from and -1 or 1, at = {}, stats = {} }
		for _, b in ipairs(set.at) do
			if b.n > lo and b.n <= hi then
				e.at[#e.at + 1] = b
				for k, v in pairs(b.stats) do
					e.stats[k] = (e.stats[k] or 0) + v
				end
			end
		end
		if #e.at > 0 or (not set.known and hi >= 2) then
			out[#out + 1] = e
		end
	end
	return #out > 0 and out or nil
end

-- The hit your swap's lost set bonuses take with them, in rating.
local function LostHit(swap)
	local n = 0
	for _, e in ipairs(swap or {}) do
		n = n + (e.dir < 0 and e.stats.hit or 0)
	end
	return n
end

-- A number a game function returns, or nil (missing, an error, a secret).
local function Num(f, ...)
	if type(f) ~= "function" then
		return nil
	end
	local ok, v = pcall(f, ...)
	if ok and not Secret(v) and type(v) == "number" then
		return v
	end
	return nil
end

-- Your hit of one kind now, in percent, and the rating one percent takes; nil when the game cannot say.
local function HitNow(kind)
	local api = HIT_API[kind]
	local cr = _G[api.cr]
	if type(cr) ~= "number" then
		return nil
	end
	local bonus, mod = Num(GetCombatRatingBonus, cr), Num(_G[api.mod])
	if not bonus or not mod then
		return nil
	end
	local rating = Num(GetCombatRating, cr)
	local per = (rating and rating > 0 and bonus > 0) and rating / bonus or PER_PCT.hit
	return bonus + mod, per
end

-- How much hit gear can still add: { kind, capPct, pct, cap, now } (cap and now in rating), or nil when the
-- chosen stats do not score hit. The kind follows the weights' unit (spell for casters and healers), else the
-- stats picked; a hunter's is ranged. When the game cannot say, your gear's hit stands in (talents then missed).
local function HitState(ctx, W, chosen)
	if not chosen.hit then
		return nil
	end
	local kind = ctx.token == "HUNTER" and "ranged" or "melee"
	if W then
		if W.spec.unit == "Spell Damage" or W.spec.unit == "Healing" then
			kind = "spell"
		end
	elseif (chosen.sd or chosen.heal) and not (chosen.str or chosen.agi or chosen.ap) then
		kind = "spell"
	end
	local pct, per = HitNow(kind)
	if not pct then
		local n = 0
		for _, e in ipairs(EQUIP_IDS) do
			local w = Worn(e)
			n = n + (w and w.stats.hit or 0)
		end
		for sid, pieces in pairs(WornSets()) do
			for _, b in ipairs(SetInfo(sid).at) do
				n = n + (b.n <= pieces and b.stats.hit or 0)
			end
		end
		pct, per = n / PER_PCT.hit, PER_PCT.hit
	end
	return { kind = kind, capPct = HIT_CAP[kind], pct = pct, cap = HIT_CAP[kind] * per, now = pct * per }
end

-- The hit a slot can still use, in rating: the cap less what you have without the slot's item (its hit, wornHit).
-- nil: hit counts in full (not scored, or no state).
local function HitRoom(wornHit)
	local h = S.hit
	if not h then
		return nil
	end
	return math.max(0, h.cap - (h.now - (wornHit or 0)))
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
	local SW = ns.SpecWeights
	if up.weights ~= nil and not (up.weights == "talents" or (SW and type(up.weights) == "string" and SW.specs[up.weights])) then
		up.weights = nil -- a spec this build does not know
	end
	return up
end

-- Your class's specs, flattened in tree order: { { key, tree = 1-3 }, ... } (Feral is two: Cat, then Bear).
local function ClassSpecs(token)
	local SW = ns.SpecWeights
	local out = {}
	for i, keys in ipairs(SW and SW.classes[token or ""] or {}) do
		for _, key in ipairs(keys) do
			out[#out + 1] = { key = key, tree = i }
		end
	end
	return out
end

-- The weights in use, when Weights has a row picked: { w = { stat = weight per point }, spec, key, talents = true
-- when it followed your talents }, or nil (the stats pane's choice scores). "From Your Talents" before the first
-- talent point is nil too: RefreshUpgrades uses the gear guess then. A spec saved by another class's character
-- (the choices are account-wide) counts as From Your Talents.
local function Weights(up, ctx)
	local SW = ns.SpecWeights
	if not (SW and up.weights) then
		return nil
	end
	local key = up.weights
	local mine = false
	for _, s in ipairs(ClassSpecs(ctx.token)) do
		mine = mine or s.key == key
	end
	local talents = not mine
	if talents then
		local t = TopTree()
		local trees = SW.classes[ctx.token or ""]
		key = t and trees and trees[t.index] and trees[t.index][1]
	end
	local spec = key and SW.specs[key]
	if not spec then
		return nil
	end
	local src = ctx.twoHand and spec.twoHand or spec
	local w = {}
	for k, v in pairs(src.w) do
		w[k] = v
	end
	return { w = w, spec = spec, key = key, talents = talents, twoHand = src ~= spec }
end

-- The schools your spells are: the spec's in use (its weights, else the one your talents lead), else every
-- school of your class's specs (none for a warrior, rogue or hunter). { sdFire = true, ... }; every school while
-- the class is not known.
local function MySchools(ctx, W)
	local SW = ns.SpecWeights
	if not (SW and ctx.token and SW.classes[ctx.token]) then
		return ALL_SCHOOLS
	end
	local spec = W and W.spec
	if not spec then
		local t = TopTree()
		local trees = SW.classes[ctx.token]
		local key = t and trees[t.index] and trees[t.index][1]
		spec = key and SW.specs[key]
	end
	local out = {}
	for _, k in ipairs(spec and spec.schools or {}) do
		out[k] = true
	end
	if next(out) then
		return out
	end
	for _, s in ipairs(ClassSpecs(ctx.token)) do
		for _, k in ipairs(SW.specs[s.key].schools or {}) do
			out[k] = true
		end
	end
	return out
end

-- An item's one-school damage that counts as spell damage: the largest of your spells' schools (a spell has one).
SchoolPart = function(stats)
	local best = 0
	for key in pairs(S.schools or ALL_SCHOOLS) do
		local v = stats[key]
		if type(v) == "number" and v > best then
			best = v
		end
	end
	return best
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
		local part = w and SchoolPart(w.stats) or 0 -- (your spells' school damage is spell damage)
		if part > 0 then
			total.sd = (total.sd or 0) + part * STAT_BY_KEY.sd.w
			sum = sum + part * STAT_BY_KEY.sd.w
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

-- Item records, parsed once per data table (the tests swap in their own): S.byInv[inventory type] = { rec, ... }; rec =
-- { id, lv, band, inv, cls, sub, mask, bop, srcs = { source, ... }, text = its stats (StatText's) or nil }. Thousands of
-- lines: a job gives the frame back between them, and where a dropped one left off the next goes on (S.at).
local function Index()
	local d = D()
	local info = d and d.info
	if S.info ~= info or not S.byInv then
		S.info, S.byInv, S.sources = info, {}, {}
		S.at, S.indexed, S.indexedAll = nil, 0, false
	end
	if S.indexedAll then
		return S.byInv
	end
	local strings = d and type(d.src) == "table" and d.src or {}
	local parsed = S.sources
	for id, line in next, info or {}, S.at do
		local lv, band, inv, kind, mask, flags, list, more, text = tostring(line):match("^(%d+);(%d*);(%d+);(%d+);(%d+);(%a*);([%d,]*)(;?)(.*)$")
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
			local list2 = S.byInv[inv] or {}
			S.byInv[inv] = list2
			list2[#list2 + 1] = {
				id = id,
				lv = lv,
				band = math.max(1, tonumber(band) or lv),
				inv = inv,
				cls = math.floor(kind / 100),
				sub = kind % 100,
				mask = tonumber(mask),
				bop = flags:find("b", 1, true) ~= nil,
				srcs = srcs,
				text = more == ";" and text or nil,
			}
		end
		S.at, S.indexed = id, S.indexed + 1
		if S.indexed % 20 == 0 then
			ns.Breathe()
		end
	end
	S.indexedAll = true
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
	local list = type(info) == "string" and info:match("^[^;]*;[^;]*;[^;]*;[^;]*;[^;]*;[^;]*;([%d,]*)")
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
	local d = D()
	local inv = d and tostring(d.info[w.id]):match("^%d+;%d*;(%d+);")
	if inv then
		return tonumber(inv) == TWO_HAND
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

-- An item's worth for the chosen stats. chosen = { key = true } (each stat at its STATS worth) or the spec
-- weights' { key = worth per point }, where weapon damage is worth dps in the main hand, dpsOff in the off hand
-- and dpsRanged in the ranged slot (slotKey: the slot the item goes in).
-- One school's damage: spec weights with schools (sdFire = ...) weigh each, as WoWSims does; otherwise Spell
-- Damage counts the largest of your spells' schools (SchoolPart). room: the hit that counts (HitRoom), nil for all.
-- A weapon's chance on hit adds its part (ProcScore).
local ProcScore, SpeedScore
local function Score(stats, chosen, slotKey, room)
	local t = 0
	local weighed = false
	for key, on in pairs(chosen) do
		local st = STAT_BY_KEY[key]
		if st and stats[key] then
			local w = st.w
			if type(on) == "number" then
				w = on
				if key == "dps" and slotKey == "off" then
					w = chosen.dpsOff or 0
				elseif key == "dps" and slotKey == "ranged" then
					w = chosen.dpsRanged or 0
				end
			end
			local v = stats[key]
			if key == "hit" and room then
				v = math.min(v, room)
			end
			t = t + w * v
		elseif SCHOOL_BY_KEY[key] and type(on) == "number" then
			weighed = true
			t = t + on * (stats[key] or 0)
		end
	end
	if not weighed and chosen.sd then
		t = t + (type(chosen.sd) == "number" and chosen.sd or STAT_BY_KEY.sd.w) * SchoolPart(stats)
	end
	return t + ProcScore(stats, chosen, slotKey) + SpeedScore(stats, chosen, slotKey)
end

-- Your attack power (ranged for the ranged slot), read once per refresh (S.ap); 0 when the game cannot say.
local function AttackPower(ranged)
	S.ap = S.ap or {}
	local k = ranged and "ranged" or "melee"
	if S.ap[k] == nil then
		local f = ranged and UnitRangedAttackPower or UnitAttackPower
		local v = 0
		if type(f) == "function" then
			local ok, base, pos, neg = pcall(f, "player")
			if ok and not Secret(base) and not Secret(pos) and not Secret(neg) then
				v = math.max(0, (tonumber(base) or 0) + (tonumber(pos) or 0) + (tonumber(neg) or 0))
			end
		end
		S.ap[k] = v
	end
	return S.ap[k]
end

-- Spec weights (numbers) or ticked stats (true)?
local function Weighed(chosen)
	local _, v = next(chosen)
	return type(v) == "number"
end

-- The weight of weapon damage in the slot's hand, when a proc there counts: the spec's dps, dpsOff or dpsRanged
-- (none for a caster or healer, 0 for a hunter's melee), or Weapon Damage Per Second ticked. nil: it does not.
local function ProcHand(chosen, slotKey)
	local w
	if Weighed(chosen) then
		if slotKey == "off" then
			w = chosen.dpsOff
		elseif slotKey == "ranged" then
			w = chosen.dpsRanged
		else
			w = chosen.dps
		end
	elseif chosen.dps then
		w = STAT_BY_KEY.dps.w
	end
	return type(w) == "number" and w > 0 and w or nil
end

-- A proc's damage a second, next to a point of the weapon's own DPS: weapon damage gains crits, talents and the
-- like that a proc's spell mostly does not (2026-12-17).
local PROC_SHARE = 0.75

-- What an item's chance on hit adds to its score (ProcData's p_ keys), for a weapon you swing (ProcHand):
-- damage a second at PROC_SHARE of a point of main-hand weapon DPS (ranged: the ranged weapon's; it is not the
-- off hand's lower worth, since a proc does not lose the off hand's half damage); haste and extra attacks as that
-- share more swings of the weapon (its DPS plus your attack power / 14) at its hand's worth; a buff's average stats
-- at the weights of the stats themselves.
ProcScore = function(stats, chosen, slotKey)
	if not (stats and stats.p_ppm) then
		return 0
	end
	local hand = ProcHand(chosen, slotKey)
	if not hand then
		return 0
	end
	local main = hand
	if Weighed(chosen) and slotKey ~= "ranged" then
		main = tonumber(chosen.dps) or hand
	end
	local t = PROC_SHARE * main * (stats.p_dps or 0)
	if (stats.p_haste or 0) > 0 then
		t = t + stats.p_haste / 100 * ((stats.dps or 0) + AttackPower(slotKey == "ranged") / 14) * hand
	end
	local buff = {}
	for _, k in ipairs(PROC_KEYS) do
		buff[k] = stats["p_" .. k]
	end
	return t + Score(buff, chosen, slotKey, nil)
end

-- Weapon speed for Enhancement (0.72.0; owner, 2026-12-30: "doesnt take into account any value for slow attack speed for my
-- enhance shaman"). Swings alone do not care: at the same damage a second a slow weapon hits harder and less often, and
-- Windfury off swings evens out the same way. Stormstrike does: every 8 seconds, whatever the speed, it hits for the
-- weapon's own damage (DPS x speed; its attack power part is normalized), and it can set off Windfury too. So in damage a
-- second, with speed s, weapon DPS D and attack power A:
--   swings and Windfury off them   (1 + W) x D
--   Stormstrike                    D x s / 8
--   Windfury off Stormstrike       W x s x (D + (A + Windfury's own) / 14) / 8
-- W = 0.4: a 20% chance of 2 extra attacks. The amounts are the client's (Stormstrike 17364, the four Windfury Weapon ranks and
-- the spells they set off, build 1.60.1.71619), the rules WoWSims' for Forever (sim/shaman at b493565). A point of weapon
-- DPS is worth the spec's dps weight, which WoWSims measured on The Unstoppable Force (3.6 in Forever, 3.8 in Classic): that turns damage into points, and a
-- weapon of that speed scores as before. Not modeled: misses and crits (alike for every part), Windfury's 1.5 second
-- cooldown (slow weapons lose a little less to it), Flurry, and the attack power two-handers get more of from Stormstrike.
local STORMSTRIKE, STORMSTRIKE_CD = 17364, 8
local WINDFURY = { { 16362, 333 }, { 10486, 249 }, { 8235, 119 }, { 8232, 46 } } -- spell, its extra attacks' attack power
local WINDFURY_HITS = 0.2 * 2
local SPEED_REF = 3.6

local function KnowsSpell(id)
	local f = C_SpellBook and C_SpellBook.IsSpellKnown
	if type(f) ~= "function" then
		return false
	end
	local ok, known = pcall(f, id)
	return ok and not Secret(known) and known == true
end

-- What speed is worth to you now: nil unless Enhancement's weights are in use, else { wf = the extra attacks a hit sets off,
-- ap = attack power behind them }, or { off = true } before Stormstrike.
local function Swing(W)
	if not (W and W.key == "enhancement") then
		return nil
	end
	if not KnowsSpell(STORMSTRIKE) then
		return { off = true }
	end
	for _, r in ipairs(WINDFURY) do
		if KnowsSpell(r[1]) then
			return { wf = WINDFURY_HITS, ap = AttackPower(false) + r[2] }
		end
	end
	return { wf = 0, ap = 0 }
end

SpeedScore = function(stats, chosen, slotKey)
	local sw = S.swing
	local s, dps = stats and stats.speed, stats and stats.dps
	if not sw or sw.off or slotKey ~= "main" or not (s and dps) or type(chosen.dps) ~= "number" then
		return 0
	end
	local perSecond = (dps + sw.wf * (dps + sw.ap / 14)) / STORMSTRIKE_CD -- damage a second for each second of speed
	return chosen.dps * (s - SPEED_REF) * perSecond / ((1 + WINDFURY_HITS) * (1 + SPEED_REF / STORMSTRIKE_CD))
end

-- Does one school's damage count in these weights or stats?
local function SchoolCounts(key, chosen)
	for k, v in pairs(chosen) do
		if SCHOOL_BY_KEY[k] and type(v) == "number" then
			return (tonumber(chosen[key]) or 0) > 0
		end
	end
	return (S.schools or ALL_SCHOOLS)[key] == true
end

local function Fmt(n)
	if math.abs(n) >= 10 then
		return ("%d"):format(math.floor(n + 0.5))
	end
	return ((("%.1f"):format(n):gsub("%.0$", "")))
end

local function Words(text)
	local out = {}
	for w in root.Lower(text):gmatch("%S+") do
		out[#out + 1] = w
	end
	return out
end

-- A worn item's name for a sentence.
local function WornName(w)
	local name = w and w.id and ns.Item(w.id) or ""
	return name ~= "" and name or "what you wear"
end

-- The hit still under the cap once an item's hit has taken its part.
local function RoomLeft(room, hit)
	return room and math.max(0, room - (hit or 0))
end

-- What the set bonuses a swap loses (dir -1) or gains (dir 1) are worth. room: the hit left to them. parts: takes each
-- one's points, signed.
local function SetPoints(swap, dir, chosen, slotKey, room, parts)
	local t = 0
	for _, e in ipairs(swap or {}) do
		if e.dir == dir then
			local v = Score(e.stats, chosen, slotKey, room)
			room = RoomLeft(room, e.stats.hit)
			t = t + v
			if parts then
				parts[e] = dir * v
			end
		end
	end
	return t
end

-- What a candidate must beat: { score, stats, name, room, proc, swap, left }. The lower of a pair of slots (rings,
-- trinkets); a two-hander takes the main and off hand together. room: the hit a candidate for the slot can use
-- (HitRoom). proc: the part of the score its chance on hit gives (ProcScore, each hand at its own). hands: the main and
-- off hand apart, { { stats, slot, room }, ... }, where stats adds them up. sid: the candidate's set. swap: the set
-- bonuses the swap changes (SetSwap); score holds those it loses, and Gain adds those it brings. left: the hit room the
-- lost ones had.
-- only: the equipment slot to compare with, where there are two.
local function Base(slot, inv, chosen, sid, only)
	if slot.key == "main" and inv == TWO_HAND then
		local m, o = Worn(16), Worn(17)
		local swap = SetSwap({ 16, 17 }, sid)
		local mHit = m and m.stats.hit or 0
		local room = HitRoom(mHit + (o and o.stats.hit or 0) + LostHit(swap))
		local left = RoomLeft(room, mHit)
		local score = m and Score(m.stats, chosen, "main", room) or 0
		local proc = m and ProcScore(m.stats, chosen, "main") or 0
		if not o then
			return { score = score + SetPoints(swap, -1, chosen, "main", left), stats = m and m.stats, name = m and WornName(m), room = room, proc = proc, swap = swap, left = left }
		end
		local stats = {}
		for _, w in ipairs({ m or { stats = {} }, o }) do
			for k, v in pairs(w.stats) do
				stats[k] = (stats[k] or 0) + v
			end
		end
		-- Each hand at its own worth: an off-hand weapon's damage counts as off-hand damage. The hands share the room.
		local hands = { { stats = m and m.stats or {}, slot = "main", room = room }, { stats = o.stats, slot = "off", room = left } }
		score = score + Score(o.stats, chosen, "off", left)
		proc = proc + ProcScore(o.stats, chosen, "off")
		left = RoomLeft(left, o.stats.hit)
		score = score + SetPoints(swap, -1, chosen, "main", left)
		return { score = score, stats = stats, name = m and (WornName(m) .. " and " .. WornName(o)) or WornName(o), room = room, proc = proc, hands = hands, swap = swap, left = left }
	end
	local best, least
	for _, e in ipairs(only and { only } or slot.equip) do
		local w = Worn(e)
		local swap = SetSwap({ e }, sid)
		local hit = w and w.stats.hit or 0
		local room = HitRoom(hit + LostHit(swap))
		local left = RoomLeft(room, hit)
		local sc = (w and Score(w.stats, chosen, slot.key, room) or 0) + SetPoints(swap, -1, chosen, slot.key, left)
		-- Of two rings or trinkets, the one whose place gains the most, its set bonuses counted.
		local net = sc - SetPoints(swap, 1, chosen, slot.key, room)
		if not best or net < least then
			least = net
			best = { equip = e, score = sc, stats = w and w.stats or nil, name = w and WornName(w) or nil, room = room, proc = w and ProcScore(w.stats, chosen, slot.key) or 0, swap = swap, left = left }
		end
	end
	return best
end

-- A Base and, while hit is scored, raw: the same one with no hit cap (0.72.0; owner, 2026-12-30: "when we have hit cap
-- issues ... we need to show upgrade value with and without the cap concern").
local function BaseBoth(slot, inv, chosen, sid)
	local base = Base(slot, inv, chosen, sid)
	local hit = S.hit
	if hit and base then
		S.hit = nil
		local ok, raw = pcall(Base, slot, inv, chosen, sid, base.equip)
		S.hit = hit
		base.raw = ok and raw or nil
	end
	return base
end

-- The Base of a slot's candidate, kept in bases for the others of its kind and set.
local function BaseFor(bases, slot, rec, chosen)
	local sid = SetOf(rec.id, rec.text ~= nil)
	local key = rec.inv + (sid or 0) * 100
	bases[key] = bases[key] or BaseBoth(slot, rec.inv, chosen, sid)
	return bases[key]
end

-- The points a candidate adds over its Base, the set bonuses it brings counted.
local function Gain(stats, base, chosen, slotKey)
	return Score(stats, chosen, slotKey, base.room) - base.score + SetPoints(base.swap, 1, chosen, slotKey, RoomLeft(base.room, stats.hit))
end

-- The same gain with no hit cap, or nil when the cap does not change it.
local function NoCap(stats, base, chosen, slotKey, gain)
	if not base.raw then
		return nil
	end
	local free = Gain(stats, base.raw, chosen, slotKey)
	return math.abs(free - gain) >= 0.05 and free or nil
end

local function Signed(n)
	return (n >= 0 and "+" or "") .. Fmt(n)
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
	ctx.twoHand = TwoHanded(Worn(16))
	return ctx
end

-- Calls fn(rec, wear) for each of the slot's items listed in lo..hi that your class can use by the band's
-- end, that you do not wear already and that the game has not refused to send: from a source you can use, or with
-- Buyable on, whatever has an auction price (the auction house is the source then). run: counts what it goes through.
local function Each(slot, lo, hi, ctx, fn, run)
	local buyable, n = ns.BuyableOnly(), 0
	for _, inv in ipairs(slot.inv) do
		for _, rec in ipairs(Index()[inv] or {}) do
			if rec.band >= lo and rec.band <= hi and not ctx.worn[rec.id] and not S.dead[rec.id] then
				local wear = CanUse(rec, ctx.token, ctx.classId, ctx.rules, slot)
				if wear and wear <= math.max(hi, ctx.L) then
					local from
					if buyable then
						from = ns.Price(rec.id) ~= nil
					else
						from = HasSource(rec)
					end
					if from then
						fn(rec, wear)
					end
				end
			end
			n = n + 1
			if run then
				run.n = run.n + 1
			end
			if n % 20 == 0 then
				ns.Breathe()
			end
		end
	end
end

-- ---------------------------------------------------------------- reading the slots (0.71.0)

-- A run is one reading of every slot for what counts now, kept while its signature holds (S.run): a wish, an item's
-- arrival or a click on another slot draws from it and scores nothing again. { sig, ctx, chosen, lo, hi, any = a stat is
-- chosen, slots = { [slot key] = reading }, n and of = items gone through and to go through (before: at the slot's
-- start), read = slots done, want = the slot shown, first = it reads the item records too, done }.
-- A reading: { slot, items = every candidate, list = those that beat what you wear, best first, waiting = those neither
-- the data nor the game has stats for yet, bases }. An entry of list: { rec, stats, gain, base, wear, exact = the stats
-- are the game's }.

local function Keys(t)
	local keys = {}
	for k in pairs(t) do
		keys[#keys + 1] = k
	end
	table.sort(keys)
	return keys
end

-- Everything a score or a list depends on, as one string.
local function Signature(ctx, chosen, lo, hi)
	local d = D()
	local p = {}
	local function add(v)
		p[#p + 1] = tostring(v)
	end
	for _, v in ipairs({ d.info, d.equip or 0, d.proc or 0, d.sets or 0, lo, hi, ctx.L, ctx.token or "-", ctx.classId or "-" }) do
		add(v)
	end
	for _, e in ipairs(EQUIP_IDS) do
		local w = Worn(e)
		add(w and w.link or "-")
	end
	for _, k in ipairs(Keys(chosen)) do
		add(k .. "=" .. tostring(chosen[k]))
	end
	add(table.concat(Keys(S.schools or {}), ","))
	local h = S.hit
	add(h and ("%s %.2f %.2f"):format(h.kind, h.cap, h.now) or "-")
	local sw = S.swing
	add(sw and ("%s %s"):format(tostring(sw.wf), tostring(sw.ap)) or "-")
	add(math.floor(AttackPower(false)) .. " " .. math.floor(AttackPower(true)))
	for _, name in ipairs(Keys(PROF_LINES)) do
		add(ProfSkill(name))
	end
	add(ns.Hidden({ faction = "Alliance" }))
	add(ns.Hidden({ faction = "Horde" }))
	add(ns.BuyableOnly() and ns.priceScan or "-")
	return table.concat(p, "|")
end

-- Best first; of two the same, the higher level.
local function Rank(list)
	table.sort(list, function(a, b)
		if a.gain ~= b.gain then
			return a.gain > b.gain
		end
		if a.rec.band ~= b.rec.band then
			return a.rec.band > b.rec.band
		end
		return a.rec.id < b.rec.id
	end)
end

-- Scores an item into a slot's reading: kept when it beats what you wear.
local function Put(run, r, rec, wear, stats, exact)
	local base = BaseFor(r.bases, r.slot, rec, run.chosen)
	local gain = Gain(stats, base, run.chosen, r.slot.key)
	if gain > 0.0001 then
		r.list[#r.list + 1] = { rec = rec, stats = stats, gain = gain, base = base, wear = math.max(wear, rec.lv), exact = exact }
	end
end

local function ReadSlot(run, slot)
	local r = { slot = slot, items = {}, list = {}, waiting = {}, bases = {} }
	if not (slot.key == "off" and run.ctx.twoHand) then
		local hunter = run.ctx.token == "HUNTER"
		Each(slot, run.lo, run.hi, run.ctx, function(rec, wear)
			r.items[#r.items + 1] = rec
			if run.any then
				local stats = S.cache[rec.id]
				if stats then
					Put(run, r, rec, wear, stats, true)
				elseif rec.text then
					Put(run, r, rec, wear, DataStats(rec.id, rec.text, hunter), false)
				else
					r.waiting[#r.waiting + 1] = { rec = rec, wear = wear }
				end
			end
		end, run)
	end
	Rank(r.list)
	run.slots[slot.key] = r
end

-- The slot to read next: the one shown, then the others in order.
local function NextSlot(run)
	local want = SLOT_BY_KEY[run.want]
	if want and want ~= ALL and not run.slots[want.key] then
		return want
	end
	for _, slot in ipairs(SLOTS) do
		if not run.slots[slot.key] then
			return slot
		end
	end
end

-- A run's work (ns.Work): the item records first, then slot after slot. A slot a dropped job was in is read again.
local function ReadAll(run)
	run.first = run.first or not (S.indexedAll and S.info == D().info)
	local byInv = Index()
	run.of = 0
	for _, slot in ipairs(SLOTS) do
		for _, inv in ipairs(slot.inv) do
			run.of = run.of + #(byInv[inv] or {})
		end
	end
	local slot = NextSlot(run)
	while slot do
		run.n = run.before
		ReadSlot(run, slot)
		run.before, run.read = run.n, run.read + 1
		slot = NextSlot(run)
	end
	run.done = true
end

-- How far a run is, 0 to 1. The first of a session starts with the item records: its first half.
local function Progress(run)
	if not S.indexedAll then
		local count = tonumber((D() or {}).count) or 0
		return count > 0 and math.min(0.5, 0.5 * (S.indexed or 0) / count) or 0
	end
	local f = run.of and run.of > 0 and run.n / run.of or 0
	return run.first and 0.5 + f / 2 or f
end

-- After each later slice: the bar moves, and the lists are drawn once the slot shown is read, then every DRAW_EVERY
-- while others are, and at the end.
local function Told(j)
	local run = S.run
	if not run or j.key ~= run then
		return
	elseif ns.CurrentTab() ~= "upgrades" then
		ns.StopWork(run)
		return
	end
	local shown = run.slots[run.want] ~= nil and run.drew ~= run.want
	if j.done or shown or (run.read > run.drawn and (ns.Now() or 0) - run.drawnAt >= DRAW_EVERY) then
		ns.RefreshWindow()
	elseif ns.ShowBusy then
		ns.ShowBusy(ns.UPGRADES_BUSY, Progress(run), j)
	end
end

local function Alive()
	local f = ns.WindowFrame and ns.WindowFrame()
	return f ~= nil and f:IsShown()
end

-- The run for what counts now, the one there is or a new one, its work going on or started.
local function RunFor(up, ctx, chosen, lo, hi)
	local sig = Signature(ctx, chosen, lo, hi)
	local run = S.run
	if not run or run.sig ~= sig then
		local copy = {} -- (the chosen stats are the saved table: a click changes it)
		for k, v in pairs(chosen) do
			copy[k] = v
		end
		run = { sig = sig, ctx = ctx, chosen = copy, lo = lo, hi = hi, any = next(copy) ~= nil, slots = {}, n = 0, before = 0, read = 0 }
		S.run = run
	end
	run.want = up.slot
	if not run.done then
		run.job = ns.Work(run, function()
			ReadAll(run)
		end, Told, Alive)
		if run.job.failed then
			run.done = true -- (the error is in the log: a short list, not the same error at every refresh)
		end
	end
	run.drawn, run.drawnAt = run.read, ns.Now() or 0
	run.drew = run.slots[run.want] and run.want or nil
	return run
end

-- Items the data has no stats for, once the game has sent them: into the slot's list. One it refused twice is dropped.
local function Arrivals(run, r, budget)
	if #r.waiting == 0 then
		return
	end
	local still, lost, got = {}, false, false
	for _, w in ipairs(r.waiting) do
		local id = w.rec.id
		local stats = not S.dead[id] and ItemStats(id, budget)
		if stats then
			Put(run, r, w.rec, w.wear, stats, true)
			got = true
		elseif S.dead[id] then
			lost = true
		else
			still[#still + 1] = w
		end
	end
	r.waiting = still
	if got then
		Rank(r.list)
	end
	if lost then
		local items = {}
		for _, rec in ipairs(r.items) do
			if not S.dead[rec.id] then
				items[#items + 1] = rec
			end
		end
		r.items = items
	end
end

-- Whether an item's name holds every word (its English name too, in another language).
local function Named(id, words)
	local low, plain = ns.LowItem(id)
	local function Has(text)
		for _, w in ipairs(words) do
			if not text:find(w, 1, true) then
				return false
			end
		end
		return true
	end
	return Has(low) or (plain ~= nil and Has(plain))
end

-- The entries of a slot's list whose names hold every word, best first, the first n of them with the game's own numbers
-- (the data's until it has sent the item). A row those numbers move or drop lets another up: that one's too.
local function View(run, r, words, n, budget)
	local view
	for _ = 1, 4 do
		view = r.list
		if #words > 0 then
			view = {}
			for _, e in ipairs(r.list) do
				if Named(e.rec.id, words) then
					view[#view + 1] = e
				end
			end
		end
		local moved = false
		for i = 1, math.min(n, #view) do
			local e = view[i]
			if not e.exact then
				local stats = ItemStats(e.rec.id, budget)
				if stats then
					local gain = Gain(stats, e.base, run.chosen, r.slot.key)
					moved = moved or math.abs(gain - e.gain) > 0.0001
					e.stats, e.gain, e.exact = stats, gain, true
				elseif S.dead[e.rec.id] then
					e.gain, moved = 0, true
				end
			end
		end
		if not moved then
			break
		end
		local list = {}
		for _, e in ipairs(r.list) do
			if e.gain > 0.0001 then
				list[#list + 1] = e
			end
		end
		Rank(list)
		r.list = list
	end
	return view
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

-- "7 upgrades in this band for your stats.", and how many items could still add to it.
local function CountText(n, waiting)
	local text = n > 0 and ("%d upgrade%s in this band for your stats"):format(n, n == 1 and "" or "s") or "No upgrade in this band for your stats"
	if waiting > 0 then
		return text .. (", with %d item%s still loading from the game."):format(waiting, waiting == 1 and "" or "s")
	end
	return text .. "."
end

local function CountMark(kit, n)
	return n > 0 and (GREEN .. n .. "|r") or (kit.DIM .. "0|r")
end

-- All, then the slots, each with how many upgrades it has. Returns the budget its reading had, too (ItemStats).
local function LeftRows(up, kit, run)
	local rows = {}
	local budget = { n = COUNT_FETCH, read = READ_MAX }
	local function Add(slot, mark, lines)
		local key = slot.key
		local row = {
			text = slot.name,
			right = mark,
			selected = up.slot == key,
			onClick = Choose(function()
				up.slot = key
			end),
			onEnter = Tip(slot.name, lines),
		}
		rows[#rows + 1] = row
		return row
	end
	local allLines = { ("The best %d for each slot, the slot with the biggest gain first."):format(EACH) }
	local all = Add(ALL, "", allLines)
	local sum, waiting, counted = 0, 0, false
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
		local mark = "" -- no stat picked, or nothing to count yet
		local r = run.slots[slot.key]
		if slot.key == "off" and run.ctx.twoHand then
			mark = kit.DIM .. "-|r"
			lines[#lines + 1] = "Your two-handed weapon takes this hand."
		elseif run.any and not r then
			mark = kit.DIM .. "...|r"
			lines[#lines + 1] = "Still being scored."
		elseif run.any then
			Arrivals(run, r, budget)
			waiting = waiting + #r.waiting
			if #r.items > #r.waiting then
				counted, sum = true, sum + #r.list
				mark = CountMark(kit, #r.list)
				lines[#lines + 1] = CountText(#r.list, #r.waiting)
			end
		end
		Add(slot, mark, lines)
	end
	if counted then
		all.right = CountMark(kit, sum)
		allLines[#allLines + 1] = CountText(sum, waiting)
	end
	return rows, budget
end

-- A weight for reading: 16.71, 2.2, 0.04.
local function WFmt(n)
	return (("%.2f"):format(n):gsub("0+$", ""):gsub("%.$", ""))
end

-- "Fire and Nature" for a list of school keys, or nil for none.
SchoolNames = function(keys)
	local names = {}
	for _, sc in ipairs(SCHOOLS) do
		for _, k in ipairs(keys or {}) do
			if k == sc.key then
				names[#names + 1] = sc.name
			end
		end
	end
	if #names == 0 then
		return nil
	end
	if #names == 1 then
		return names[1]
	end
	return table.concat(names, ", ", 1, #names - 1) .. " and " .. names[#names]
end

-- A spec's stats by worth, for its tooltip: "Hit 5.03, Main-Hand DPS 16.71, ..." (largest first).
local function Priority(w)
	local list = {}
	for key, v in pairs(w) do
		local name = (key == "dps" and "Main-Hand Weapon DPS") or (key == "dpsOff" and "Off-Hand Weapon DPS") or (key == "dpsRanged" and "Ranged Weapon DPS") or (STAT_BY_KEY[key] and STAT_BY_KEY[key].name) or (SCHOOL_BY_KEY[key] and (SCHOOL_BY_KEY[key].name .. " Spell Damage"))
		if name and v >= 0.01 then
			list[#list + 1] = { name = name, w = v }
		end
	end
	table.sort(list, function(a, b)
		if a.w ~= b.w then
			return a.w > b.w
		end
		return a.name < b.name
	end)
	local out = {}
	for _, e in ipairs(list) do
		out[#out + 1] = e.name .. " " .. WFmt(e.w)
	end
	return table.concat(out, ", ")
end

-- A spec row's tooltip lines.
local function SpecLines(spec, w, twoHand)
	local lines = {
		("%s. What a point of each stat is worth, in %s:"):format(spec.role, spec.unit),
		Priority(w),
		twoHand and spec.twoHand.from or spec.from,
	}
	if spec.note then
		lines[#lines + 1] = spec.note
	end
	if (w.hit or 0) > 0 then
		lines[#lines + 1] = "Hit is worth this much below the hit cap (8% for melee and ranged, 16% for spells) and nothing past it: Upgrades counts only the hit an item adds under the cap, from your hit now."
	end
	if spec == (ns.SpecWeights.specs or {}).enhancement then
		lines[#lines + 1] = "A slow main-hand weapon counts for more once you know Stormstrike: it hits for the weapon's damage every 8 seconds whatever the speed, and can set off Windfury Weapon."
	end
	if spec.schools then
		lines[#lines + 1] = ("One school's spell damage counts only for %s spells."):format(SchoolNames(spec.schools))
	end
	if spec.skip then
		lines[#lines + 1] = ("Not counted: %s (Upgrades does not read them; few of Forever's items have them)."):format(spec.skip)
	end
	lines[#lines + 1] = ("Measured at level 60 on pre-raid gear by WoWSims for Forever (wowsims.com/forever, MIT), commit %s."):format(ns.SpecWeights.commit)
	return lines
end

-- The Weights rows: From Your Talents, then each spec of your class.
local function WeightRows(up, kit, ctx, W, rows)
	local SW = ns.SpecWeights
	local specs = ClassSpecs(ctx.token)
	if not SW or #specs == 0 then
		return
	end
	rows[#rows + 1] = { head = "Weights" }
	local t = TopTree()
	local trees = SW.classes[ctx.token]
	local led = t and trees[t.index] and trees[t.index][1]
	local ledSpec = led and SW.specs[led]
	local mine = false
	for _, s in ipairs(specs) do
		mine = mine or s.key == up.weights
	end
	local lines
	if ledSpec then
		lines = { ("Your talents lead in %s (%d points): scores with its weights, and follows your talents when you change them."):format(ledSpec.name, t.points) }
		local other = trees[t.index][2]
		if other then
			lines[#lines + 1] = ("These talents score as %s. Pick %s below for its weights instead."):format(ledSpec.name, SW.specs[other].name)
		end
	else
		lines = { "No talent points spent yet: until you spend some, this follows your gear (From Your Gear)." }
	end
	lines[#lines + 1] = "Weights score every stat at its worth to the spec, instead of the stats you tick."
	rows[#rows + 1] = {
		text = "From Your Talents",
		right = kit.DIM .. (ledSpec and ledSpec.name or "None Yet") .. "|r",
		selected = up.weights ~= nil and not mine, -- another class's spec, saved by an alt, follows the talents too
		onClick = Choose(function()
			up.weights = "talents"
		end),
		onEnter = Tip("From Your Talents", lines),
	}
	for _, s in ipairs(specs) do
		local spec = SW.specs[s.key]
		local key = s.key
		local twoHand = ctx.twoHand and spec.twoHand ~= nil
		local specLines = SpecLines(spec, twoHand and spec.twoHand.w or spec.w, twoHand)
		if key == led then
			table.insert(specLines, 1, ("Your talents lead here (%d points)."):format(t.points))
		end
		rows[#rows + 1] = {
			text = spec.name,
			right = kit.DIM .. spec.role .. "|r",
			selected = up.weights == key,
			onClick = Choose(function()
				up.weights = key
			end),
			onEnter = Tip(spec.name, specLines),
		}
	end
end

local function MidRows(up, kit, L, source, shares, ctx, W, chosen)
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
	WeightRows(up, kit, ctx, W, rows)
	rows[#rows + 1] = { head = "Stats" }
	local gear = up.guess and not up.weights
	rows[#rows + 1] = {
		text = "From Your Gear",
		right = gear and (UI.InlineAtlas(UI.ATLAS.ok, 12)) or "",
		selected = gear,
		onClick = Choose(function()
			up.guess = true
			up.weights = nil
		end),
		onEnter = Tip("From Your Gear", {
			source == "class" and "Nothing you wear gave a number yet, so these are the usual stats for your class." or "Picks the stats that most of what you wear gives, and follows your gear when you change it.",
			"Click a stat to choose your own instead. Click here to go back to the guess.",
		}),
	}
	for _, st in ipairs(STATS) do
		local key = st.key
		local on = up.stats[key] and true or false
		local right
		if W then
			local v = W.w[key]
			right = v and v >= 0.01 and (kit.DIM .. WFmt(v) .. "|r") or ""
		else
			right = chosen[key] and (UI.InlineAtlas(UI.ATLAS.ok, 12)) or ""
		end
		rows[#rows + 1] = {
			text = st.name,
			right = right,
			onClick = Choose(function()
				up.guess = false
				up.weights = nil
				up.stats[key] = (not on) or nil
			end),
			onEnter = function()
				GameTooltip:SetText(st.name, 1, 0.82, 0)
				GameTooltip:AddLine(st.tip, 1, 1, 1, true)
				if W then
					local v = W.w[key] or 0
					local hands = key == "dps" and (" in the main hand (off hand %s, ranged %s)"):format(WFmt(W.w.dpsOff or 0), WFmt(W.w.dpsRanged or 0)) or ""
					local text = v >= 0.01 and ("%s: a point is worth %s %s%s."):format(W.spec.name, WFmt(v), W.spec.unit, hands) or ("%s's weights give it nothing%s."):format(W.spec.name, hands)
					GameTooltip:AddLine(text, 0.2, 1, 0.6, true)
					GameTooltip:AddLine("Click to tick your own stats instead.", 1, 1, 1, true)
				elseif gear and shares[key] then
					GameTooltip:AddLine(("From your gear: %d%% of what it gives."):format(math.floor(shares[key] * 100 + 0.5)), 0.2, 1, 0.6, true)
				end
				if key == "sd" and not W then
					local list = {}
					for k in pairs(S.schools or ALL_SCHOOLS) do
						list[#list + 1] = k
					end
					local names = SchoolNames(list)
					GameTooltip:AddLine(names and ("One school's damage counts for: %s."):format(names) or "No one school's damage counts for your class.", 0.8, 0.8, 0.8, true)
				end
			end,
		}
	end
	return rows
end

-- A chance on hit in words (ProcData's keys): "2.8 damage a second, 1 proc a minute"; nil for none.
local function ProcText(stats)
	if not (stats and stats.p_ppm) then
		return nil
	end
	local parts = {}
	if (stats.p_dps or 0) > 0 then
		parts[#parts + 1] = Fmt(stats.p_dps) .. " damage a second"
	end
	if (stats.p_haste or 0) > 0 then
		parts[#parts + 1] = Fmt(stats.p_haste) .. "% more swings"
	end
	for _, k in ipairs(PROC_KEYS) do
		local v = stats["p_" .. k]
		if v and v > 0 then
			local name = (STAT_BY_KEY[k] and STAT_BY_KEY[k].name) or (SCHOOL_BY_KEY[k] and (SCHOOL_BY_KEY[k].name .. " Spell Damage")) or k
			parts[#parts + 1] = ("%s %s"):format(Fmt(v), name)
		end
	end
	if #parts == 0 then
		return nil
	end
	return ("%s, %s proc%s a minute"):format(table.concat(parts, ", "), Fmt(stats.p_ppm), stats.p_ppm == 1 and "" or "s")
end

-- The per-stat lines of an item's tooltip: what it gives for each stat you chose, and what you have there.
-- One stat's part of a score (a STATS key but Spell Damage, which counts by school): how a gain splits by stat.
local function StatScore(key, stats, chosen, slotKey, room)
	if not stats or not stats[key] or key == "sd" then
		return 0
	end
	return Score({ [key] = stats[key] }, { [key] = chosen[key], dpsOff = chosen.dpsOff, dpsRanged = chosen.dpsRanged }, slotKey, room)
end

-- The same for what you wear: two hands each at its own worth (an off hand's damage counts for less), so the parts
-- add up to the gain (0.68.2).
local function BaseScore(key, base, chosen, slotKey)
	if not base.hands then
		return StatScore(key, base.stats, chosen, slotKey, base.room)
	end
	local t = 0
	for _, h in ipairs(base.hands) do
		t = t + StatScore(key, h.stats, chosen, h.slot, h.room)
	end
	return t
end

-- What you wear of a stat: "40 and 30" for two weapons' damage a second, which do not add up.
local function BaseText(key, base)
	local m, o = base.hands and base.hands[1].stats[key], base.hands and base.hands[2].stats[key]
	if key == "dps" and (m or 0) > 0 and (o or 0) > 0 then
		return Fmt(m) .. " and " .. Fmt(o)
	end
	return Fmt(base.stats and base.stats[key] or 0)
end

-- Each stat the item or what you wear gives, and its part of the gain, into lines; the hit the cap leaves out; each
-- school's damage and whether it counts. Item tooltips show these with Shift held (ns.SwapLines).
local function StatLines(lines, stats, base, W, chosen, slotKey)
	-- Each stat, and its part of the gain (0.50.2: "i see mask of unforgiven with 151 points higher but i dont see why").
	for _, st in ipairs(STATS) do
		local v, b = stats[st.key], base.stats and base.stats[st.key]
		if (v and v ~= 0) or (b and b ~= 0) then
			local text = ("%s: %s (you have %s)"):format(st.name, Fmt(v or 0), BaseText(st.key, base))
			if chosen[st.key] and st.key ~= "sd" then
				local part = StatScore(st.key, stats, chosen, slotKey, base.room) - BaseScore(st.key, base, chosen, slotKey)
				if math.abs(part) >= 0.05 then
					text = text .. (", %s%s"):format(part >= 0 and "+" or "", Fmt(part))
				end
			end
			lines[#lines + 1] = { text, 0.8, 0.8, 0.8 }
		end
	end
	local h = S.hit
	if h and (stats.hit or 0) > 0 and base.room and stats.hit > base.room then
		lines[#lines + 1] = { ("Your hit is %.1f%% and the cap %d%%: %s of its %s hit counts."):format(h.pct, h.capPct, Fmt(base.room), Fmt(stats.hit)), 1, 0.82, 0 }
	end
	for _, sc in ipairs(SCHOOLS) do
		local v, b = stats[sc.key], base.stats and base.stats[sc.key]
		if (v and v ~= 0) or (b and b ~= 0) then
			local text = ("%s Spell Damage: %s (you have %s)"):format(sc.name, Fmt(v or 0), Fmt(b or 0))
			if SchoolCounts(sc.key, chosen) then
				lines[#lines + 1] = { text, 0.8, 0.8, 0.8 }
			elseif W then
				lines[#lines + 1] = { ("%s: not counted, %s's spells are not %s"):format(text, W.spec.name, sc.name), 0.5, 0.5, 0.5 }
			else
				lines[#lines + 1] = { ("%s: not counted, your spells are not %s"):format(text, sc.name), 0.5, 0.5, 0.5 }
			end
		end
	end
	-- Weapon speed, where the spec cares (SpeedScore).
	local sw = S.swing
	if sw and slotKey == "main" and stats.speed then
		local m = base.hands and base.hands[1].stats or base.stats
		local text = ("Weapon Speed: %.1f (you have %s)"):format(stats.speed, m and m.speed and ("%.1f"):format(m.speed) or (m and m.dps and "one of unknown speed" or "none"))
		if sw.off then
			lines[#lines + 1] = { text .. ": counts once you know Stormstrike", 0.5, 0.5, 0.5 }
		else
			local part = SpeedScore(stats, chosen, slotKey) - (m and SpeedScore(m, chosen, slotKey) or 0)
			if math.abs(part) >= 0.05 then
				text = text .. ", " .. Signed(part)
			end
			lines[#lines + 1] = { text, 0.8, 0.8, 0.8 }
		end
	end
	-- A chance on hit, as an average over a fight, and its part of the gain (ProcScore).
	local mine, theirs = ProcText(stats), ProcText(base.stats)
	if mine or theirs then
		local text = ("Chance On Hit: %s (you have %s)"):format(mine or "none", theirs or "none")
		if ProcHand(chosen, slotKey) then
			local part = ProcScore(stats, chosen, slotKey) - (base.proc or 0)
			if math.abs(part) >= 0.05 then
				text = text .. (", %s%s"):format(part >= 0 and "+" or "", Fmt(part))
			end
			lines[#lines + 1] = { text, 0.8, 0.8, 0.8 }
		elseif W then
			lines[#lines + 1] = { ("%s: not counted, %s does not fight with this hand"):format(text, W.spec.name), 0.5, 0.5, 0.5 }
		else
			lines[#lines + 1] = { ("%s: not counted without Weapon Damage Per Second"):format(text), 0.5, 0.5, 0.5 }
		end
	end
	return lines
end

-- The set bonuses a swap loses or gains, and their part of the gain (which holds it already), into lines: "Loses The
-- Elements 3-piece bonus: -18, included". long: what each bonus says too.
local function SetLines(lines, stats, base, chosen, slotKey, long)
	local parts = {}
	SetPoints(base.swap, -1, chosen, slotKey, base.left, parts)
	SetPoints(base.swap, 1, chosen, slotKey, RoomLeft(base.room, stats.hit), parts)
	for _, e in ipairs(base.swap or {}) do
		if not e.set.known then
			lines[#lines + 1] = { ("%s, %d to %d pieces: its set bonuses are not known, so not counted"):format(e.set.name, e.from, e.to), 1, 0.82, 0 }
		else
			local pieces, scored = {}, false
			for _, b in ipairs(e.at) do
				pieces[#pieces + 1] = b.n
				scored = scored or next(b.stats) ~= nil
			end
			local part = parts[e] or 0
			local worth = not scored and "not counted" or (math.abs(part) < 0.05 and "no points" or ("%s%s, included"):format(part > 0 and "+" or "", Fmt(part)))
			local r, g, b = 1, 0.82, 0
			if part >= 0.05 then
				r, g, b = 0.3, 1, 0.3
			elseif part <= -0.05 then
				r, g, b = 1, 0.4, 0.4
			end
			lines[#lines + 1] = { ("%s %s %s-piece bonus%s: %s"):format(e.dir < 0 and "Loses" or "Adds", e.set.name, table.concat(pieces, " and "), #pieces > 1 and "es" or "", worth), r, g, b }
			for _, bonus in ipairs(long and e.at or {}) do
				for _, t in ipairs(bonus.texts) do
					lines[#lines + 1] = { ("%d pieces: %s%s"):format(bonus.n, t[1], t[2] and "" or " (not counted)"), 0.8, 0.8, 0.8 }
				end
			end
		end
	end
	return lines
end

local function ItemLines(rec, stats, base, gain, wearLv, W, chosen, slotKey)
	local lines = {}
	lines[#lines + 1] = { ("Gain: %s%s"):format(gain >= 0 and "+" or "", Fmt(gain)), gain > 0 and 0.3 or 0.7, gain > 0 and 1 or 0.7, gain > 0 and 0.3 or 0.7 }
	local free = NoCap(stats, base, chosen, slotKey, gain)
	if free then
		lines[#lines + 1] = { ("Without the hit cap: %s"):format(Signed(free)), 1, 0.82, 0 }
	end
	if W then
		lines[#lines + 1] = ("In points of %s, by %s's weights."):format(W.spec.unit, W.spec.name)
	end
	lines[#lines + 1] = base.name and ("Compared with " .. base.name .. ".") or "Compared with an empty slot."
	SetLines(lines, stats, base, chosen, slotKey, true)
	StatLines(lines, stats, base, W, chosen, slotKey)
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

-- An upgrade's row. Its tooltip's lines are written when they are asked for (a hover), not for every row at every
-- drawing. With Buyable on, the column beside the name is the price; the sources are in the tooltip either way.
local function UpRow(e, slot, chosen, W, kit, buyable)
	local rec = e.rec
	local free = NoCap(e.stats, e.base, chosen, slot.key, e.gain)
	local id = rec.id
	local owned = ns.Owned(id)
	local sub
	if buyable then
		sub = root.Money(ns.Price(id))
	else
		local srcs = SourceLines(rec)
		sub = srcs[1] and srcs[1].short or ""
	end
	return setmetatable({
		icon = ns.ItemIconFile(id),
		text = kit.DIM .. (rec.lv > 0 and rec.lv or rec.band) .. "|r " .. ns.Colored(id),
		sub = sub,
		right = ns.Marks(id, owned) .. GREEN .. "+" .. Fmt(e.gain) .. "|r" .. (free and (" " .. kit.DIM .. "(" .. Signed(free) .. ")|r") or ""),
		item = id,
		owned = owned,
		onEnter = kit.ItemTip,
		onClick = kit.ItemClick,
	}, {
		__index = function(row, k)
			if k ~= "lines" then
				return nil
			end
			local all = ItemLines(rec, e.stats, e.base, e.gain, e.wear, W, chosen, slot.key)
			all[#all + 1] = "From:"
			local price = buyable and ns.PriceText(id)
			if price then
				all[#all + 1] = { "Auction house: " .. price, 1, 0.82, 0 }
			end
			for _, s in ipairs(SourceLines(rec)) do
				if s.k then
					all[#all + 1] = { s.full .. " (Classic data, not seen in Forever yet)", 0.7, 0.7, 0.7 }
				else
					all[#all + 1] = { s.full, 1, 0.82, 0 }
				end
				if s.note then
					all[#all + 1] = { s.note, 0.7, 0.7, 0.7 }
				end
			end
			rawset(row, "lines", all)
			return all
		end,
	})
end

-- The right pane's rows. Returns how many score above what you wear, how many wait for the game, and how many the band
-- has (with a search: of that name). All: each slot's best EACH under its name, and a row that opens the rest.
local function RightRows(up, kit, run, query, rows, W, budget)
	local words = query and Words(query) or {}
	local buyable = ns.BuyableOnly()
	local all = up.slot == "all"
	local good, waiting, total = 0, 0, 0
	local sections = {}
	for i, slot in ipairs(all and SLOTS or { SLOT_BY_KEY[up.slot] }) do
		local r = run.slots[slot.key]
		if r then
			Arrivals(run, r, budget)
			local view = View(run, r, words, all and EACH or SHOW_MAX, budget)
			good = good + #view
			if #words == 0 then
				total, waiting = total + #r.items, waiting + #r.waiting
			else
				for _, rec in ipairs(r.items) do
					total = total + (Named(rec.id, words) and 1 or 0)
				end
				for _, w in ipairs(r.waiting) do
					waiting = waiting + (Named(w.rec.id, words) and 1 or 0)
				end
			end
			if #view > 0 then
				sections[#sections + 1] = { slot = slot, view = view, at = i }
			end
		end
	end
	table.sort(sections, function(a, b)
		if a.view[1].gain ~= b.view[1].gain then
			return a.view[1].gain > b.view[1].gain
		end
		return a.at < b.at
	end)
	for _, sec in ipairs(sections) do
		local n = #sec.view
		if all then
			rows[#rows + 1] = { head = sec.slot.name }
		end
		for i = 1, math.min(n, all and EACH or SHOW_MAX) do
			rows[#rows + 1] = UpRow(sec.view[i], sec.slot, run.chosen, W, kit, buyable)
		end
		if all and n > EACH then
			local key = sec.slot.key
			rows[#rows + 1] = {
				text = kit.DIM .. ("%d more for %s...|r"):format(n - EACH, sec.slot.name),
				onClick = Choose(function()
					up.slot = key
				end),
				onEnter = Tip(sec.slot.name, { "Click to list them all." }),
			}
		end
	end
	if waiting > 0 then
		rows[#rows + 1] = {
			text = kit.DIM .. ("Loading %d more item%s from the game...|r"):format(waiting, waiting == 1 and "" or "s"),
			onEnter = Tip("Loading", { "The game sends an item's stats when asked. The list fills in as they arrive." }),
		}
	end
	return good, waiting, total
end

-- What to say when the band has nothing for the slot: the next band that has something, if one does.
local function NothingText(up, ctx, slot)
	if ns.BuyableOnly() then
		return "Nothing your class can use here has an auction price in Auctionator. Untick Buyable (below) to see the rest, or pick a wider band under Levels."
	elseif slot == ALL then
		return "Nothing your class can use here. Pick a wider band under Levels."
	end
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
	S.worn, S.wornSets = nil, nil
	if S.run then
		ns.StopWork(S.run)
		S.run = nil
	end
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
	-- Talent points spent, refunded or swapped (From Your Talents follows the tree with the most).
	ns:RegisterEvent("TRAIT_CONFIG_UPDATED", OnWorn)
	ns:RegisterEvent("PLAYER_TALENT_UPDATE", OnWorn)
	ns:RegisterEvent("ACTIVE_COMBAT_CONFIG_CHANGED", OnWorn)
end

-- The window watches item loads from its first open (ns.Item asks the game for names no data file has).
ns.WatchItems = Watch

function ns.UpgradesVisible(frame, shown)
	if shown then
		Watch()
	end
end

-- What scoring needs, read fresh: your gear, talents and hit (S.worn, S.tree, S.hit, S.schools) and the choices.
-- Returns up, ctx, W, chosen and the guess's shares and source. keep: write the gear guess into the saved choices,
-- as the tab does; an item tooltip only reads it.
local function Prepare(keep)
	S.worn, S.wornSets, S.profs, S.hide, S.tree, S.hit, S.ap = nil, nil, nil, nil, nil, nil, nil
	local up = Up()
	local ctx = Context(PlayerLevel())
	local W = Weights(up, ctx)
	S.schools = MySchools(ctx, W) -- (before the guess: your spells' school damage is spell damage)
	local guessed, shares, source = Guess()
	local chosen
	if W then
		chosen = W.w
	elseif up.weights then
		chosen = guessed -- From Your Talents before the first talent point: the gear guess
	elseif up.guess and next(guessed) ~= nil then
		if keep then
			up.stats = guessed
		end
		chosen = guessed
	else
		chosen = up.stats
	end
	S.hit = HitState(ctx, W, chosen)
	S.swing = Swing(W)
	return up, ctx, W, chosen, shares, source
end

-- ---------------------------------------------------------------- item tooltips (0.51.0)

-- Owner, 2026-12-16: "when hovering gear to replace my gear, can we show the point value of the swap?" Any item
-- tooltip (bags, quest rewards, vendors, the auction house, chat links) gets one line: the points the item would
-- add or lose in its slot against what you wear there, scored as the Upgrades tab scores (its weights or stats,
-- the hit cap). Shift adds each stat's part. Not for gear your class cannot wear, nor for the item you wear.
local INVTYPE = {
	INVTYPE_HEAD = 1, INVTYPE_NECK = 2, INVTYPE_SHOULDER = 3, INVTYPE_CHEST = 5, INVTYPE_WAIST = 6, INVTYPE_LEGS = 7,
	INVTYPE_FEET = 8, INVTYPE_WRIST = 9, INVTYPE_HAND = 10, INVTYPE_FINGER = 11, INVTYPE_TRINKET = 12, INVTYPE_WEAPON = 13,
	INVTYPE_SHIELD = 14, INVTYPE_RANGED = 15, INVTYPE_CLOAK = 16, INVTYPE_2HWEAPON = 17, INVTYPE_ROBE = 20,
	INVTYPE_WEAPONMAINHAND = 21, INVTYPE_WEAPONOFFHAND = 22, INVTYPE_HOLDABLE = 23, INVTYPE_THROWN = 25,
	INVTYPE_RANGEDRIGHT = 26, INVTYPE_RELIC = 28,
}

-- An item's record for CanUse: the data's line when it lists the item (its class limit too), else the game's
-- instant info (slot, class and subclass) and level. nil for anything that is not gear for a slot.
local function RecOf(id)
	local d = D()
	local info = d and type(d.info) == "table" and d.info[id]
	if type(info) == "string" then
		local lv, inv, kind, mask = info:match("^(%d+);%d*;(%d+);(%d+);(%d+);")
		if lv then
			kind = tonumber(kind)
			return { id = id, lv = tonumber(lv), inv = tonumber(inv), cls = math.floor(kind / 100), sub = kind % 100, mask = tonumber(mask) }
		end
	end
	if not (C_Item and C_Item.GetItemInfoInstant) then
		return nil
	end
	local ok, _, _, _, loc, _, cls, sub = pcall(C_Item.GetItemInfoInstant, id)
	if not ok or Secret(loc) or Secret(cls) or Secret(sub) or type(cls) ~= "number" or type(sub) ~= "number" then
		return nil
	end
	local inv = INVTYPE[loc]
	if not inv then
		return nil
	end
	local lv = 0
	if C_Item.GetItemInfo then
		local ok2, _, _, _, _, minLv = pcall(C_Item.GetItemInfo, id)
		if ok2 and not Secret(minLv) and type(minLv) == "number" then
			lv = minLv
		end
	end
	return { id = id, lv = lv, inv = inv, cls = cls, sub = sub, mask = 0 }
end

local TIP_KEEP = 2000
local tipKept = 0

-- The lines for an item's tooltip: { { left, right, r, g, b }, ... } (right may be nil), or nil. link: the
-- tooltip's own (a random suffix's stats), else the item's; data: the tooltip's data, for "Equip:" lines.
function ns.SwapLines(id, link, data, shift)
	if not D() or type(id) ~= "number" then
		return nil
	end
	local rec = RecOf(id)
	if not rec then
		return nil
	end
	-- An item the game has not loaded scores as empty (its stats and "Equip:" lines come later), and the cache below
	-- would keep that empty score for the session: no line until it has loaded (the tooltip draws again then).
	if C_Item.IsItemDataCachedByID then
		local okC, cached = pcall(C_Item.IsItemDataCachedByID, id)
		if okC and not Secret(cached) and cached == false then
			return nil
		end
	end
	local _, ctx, W, chosen = Prepare(false)
	if next(chosen) == nil then
		return nil
	end
	link = link or LinkOf(id)
	if not link then
		return nil
	end
	local key = "t" .. link
	local stats = S.cache[key]
	if not stats then
		stats = Collect(link, function()
			return data
		end)
		-- One entry per link hovered: past TIP_KEEP the tooltip entries start over, so a long session stays small.
		if tipKept >= TIP_KEEP then
			for k in pairs(S.cache) do
				if type(k) == "string" and k:sub(1, 1) == "t" then
					S.cache[k] = nil
				end
			end
			tipKept = 0
		end
		S.cache[key] = stats
		tipKept = tipKept + 1
	end
	local best, blocked
	for _, slot in ipairs(SLOTS) do
		local fits = false
		for _, inv in ipairs(slot.inv) do
			fits = fits or inv == rec.inv
		end
		local wear = fits and CanUse(rec, ctx.token, ctx.classId, ctx.rules, slot)
		if wear then
			if slot.key == "off" and ctx.twoHand then
				blocked = true
			else
				for _, e in ipairs(rec.inv == TWO_HAND and { 16 } or slot.equip) do
					local w = Worn(e)
					if w and w.link == link then
						return nil -- the item you wear (or its twin): nothing to swap
					end
				end
				local base = BaseBoth(slot, rec.inv, chosen, SetOf(id))
				local gain = Gain(stats, base, chosen, slot.key)
				-- A slot you can use now before one you cannot yet (a one-hander's off hand until you can dual
				-- wield), else the one you can use first; between two the same, the bigger gain.
				local from = math.max(wear, rec.lv, ctx.L)
				if not best or from < best.from or (from == best.from and gain > best.gain) then
					best = { gain = gain, base = base, slot = slot, wear = math.max(wear, rec.lv), from = from }
				end
			end
		end
	end
	local whose = W and W.spec.name or "your stats"
	if not best then
		if blocked then
			return { { "Upgrades: you wear a two-handed weapon", whose, 0.6, 0.6, 0.6 } }
		end
		return nil
	end
	local g = best.gain
	local r, gr, b = 0.6, 0.6, 0.6
	if g > 0.05 then
		r, gr, b = 0.3, 1, 0.3
	elseif g < -0.05 then
		r, gr, b = 1, 0.4, 0.4
	end
	local text = ("Upgrades: %s%s points"):format(g >= 0 and "+" or "", Fmt(g))
	local free = NoCap(stats, best.base, chosen, best.slot.key, g)
	if free then
		text = text .. (" (%s without the hit cap)"):format(Signed(free))
	end
	if rec.inv == 13 then
		text = text .. ", " .. best.slot.name:lower()
	end
	if best.wear > ctx.L then
		text = text .. (" (level %d)"):format(best.wear)
	end
	local lines = { { text, whose, r, gr, b } }
	-- A set bonus the swap breaks or completes, with Shift held or not: it is why the points are what they are.
	for _, l in ipairs(SetLines({}, stats, best.base, chosen, best.slot.key, shift)) do
		lines[#lines + 1] = { "  " .. l[1], nil, l[2], l[3], l[4], wrap = shift or nil }
	end
	if shift then
		local more = {}
		more[#more + 1] = best.base.name and ("Compared with " .. best.base.name .. ".") or "Compared with an empty slot."
		StatLines(more, stats, best.base, W, chosen, best.slot.key)
		for _, l in ipairs(more) do
			if type(l) == "table" then
				lines[#lines + 1] = { "  " .. l[1], nil, l[2], l[3], l[4] }
			else
				lines[#lines + 1] = { "  " .. l, nil, 0.8, 0.8, 0.8 }
			end
		end
	end
	return lines
end

-- What the window says while the slots are read.
ns.UPGRADES_BUSY = "Scoring gear"

-- The tab's three lists, what to say when the right one is empty (Window.lua lays them out), and while slots are still
-- being read, how far that is (0 to 1) and its job.
function ns.RefreshUpgrades(frame, query)
	Watch()
	local kit = ns.WindowKit()
	frame.left.title:SetText("Slots")
	frame.mid.title:SetText("Levels And Stats")
	if not D() then
		S.worn, S.wornSets, S.profs, S.hide, S.tree, S.hit, S.ap, S.run = nil, nil, nil, nil, nil, nil, nil, nil
		frame.right.title:SetText("")
		return {}, {}, {}, "No upgrade data in this build."
	end
	local up, ctx, W, chosen, shares, source = Prepare(true)
	local slot, band = SLOT_BY_KEY[up.slot], BANDS[up.band]
	local lo, hi = Range(band, ctx.L)
	local run = RunFor(up, ctx, chosen, lo, hi)
	local right = {}
	local budget = { n = FETCH_MAX, read = READ_MAX }
	local good, waiting, total = RightRows(up, kit, run, query, right, W, budget)
	local left, others = LeftRows(up, kit, run)
	if budget.more or others.more then
		Later() -- loaded items this pass had no time to read
	end
	frame.right.title:SetText(("%s, %s"):format(slot == ALL and "All Slots" or slot.name, band.name:lower()))
	local empty = ""
	if slot.key == "off" and ctx.twoHand then
		empty = "You wear a two-handed weapon. An off-hand item needs a one-handed weapon in your main hand."
	elseif next(chosen) == nil then
		empty = "Pick at least one stat."
	elseif not run.done and not run.slots[slot.key] then
		empty = ns.UPGRADES_BUSY .. "..."
	elseif total == 0 then
		empty = query and "No item here matches that name." or NothingText(up, ctx, slot)
	elseif good == 0 and waiting == 0 then
		empty = ("%d item%s in this band%s, none better than what you wear for these stats. Try more stats or a wider band."):format(total, total == 1 and "" or "s", ns.BuyableOnly() and " with an auction price" or "")
	end
	local mid = MidRows(up, kit, ctx.L, source, shares, ctx, W, chosen)
	if run.done then
		return left, mid, right, empty
	end
	return left, mid, right, empty, Progress(run), run.job
end

ns.UPGRADES_NOTE = (D() and ns.TabData.upgrades.note) or "Gear that fits your class, scored on the stats you pick."
ns.UPGRADES_CREDITS = {}
for _, c in ipairs((D() and ns.TabData.upgrades.credits) or {}) do
	ns.UPGRADES_CREDITS[#ns.UPGRADES_CREDITS + 1] = c
end
if ns.SpecWeights then
	-- Before the closing "A gain is a guess" line.
	table.insert(ns.UPGRADES_CREDITS, math.max(1, #ns.UPGRADES_CREDITS), ns.SpecWeights.credit)
end
