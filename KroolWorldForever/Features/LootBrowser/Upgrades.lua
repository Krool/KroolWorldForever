-- Loot Browser's Upgrades tab (owner, 2026-12-09: "maybe another tab for searching for upgrade? like level
-- bands around your current level and you select slot and stats you want. could guess based on the stats
-- they are wearing."). Left: the equipment slots, with what you wear in each. Middle: a level band around
-- your level and the stats you care about (first guessed from your gear). Right: the slot's gear in the
-- band that your class can use, scored on those stats against what you wear, best first.
--
-- Data: TabUpgrades.lua (tools/lootbrowser-data/gen-upgrades.js): each candidate's level, slot, kind, class
-- limit and sources, and the classes' armor and weapon rules. Its stats are NOT in the data: the game says
-- them (C_Item.GetItemStats on the item's link, asked for with C_Item.RequestLoadItemDataByID and
-- refreshed once when they arrive), plus the "Equip:" lines of the item's tooltip for what the stat table
-- leaves out. Advice only: nothing is equipped, bought or used from here. docs/features/lootbrowser-upgrades.md.

local _, root = ...
local ns = root.Feature("lootbrowser")
local UI = root.UI

local FETCH_MAX = 40 -- item loads asked for in one pass (the next pass asks for more)
local SHOW_MAX = 150 -- rows listed on the right
local UNLOADED_MAX = 40 -- of those, rows still waiting for the game's data
local MIN_SHARE = 0.12 -- a stat carries your gear from this share of what it gives
local GUESS_MAX = 5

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
	{ key = "off", name = "Off Hand", inv = { 13, 22, 14, 23 }, equip = { 17 } }, -- one-handers (dual wield), off-hand only, shields, held
	{ key = "ranged", name = "Ranged", inv = { 15, 25, 26, 28 }, equip = { 18 } }, -- bows, thrown, guns and wands, relics
}
local SLOT_BY_KEY = {}
for _, s in ipairs(SLOTS) do
	SLOT_BY_KEY[s.key] = s
end
local EQUIP_IDS = { 1, 2, 3, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18 }

-- Level bands, around your level L: from L + lo to L + hi (hi 99: no top).
local BANDS = {
	{ name = "Your Level", lo = -5, hi = 0 },
	{ name = "Next 3 Levels", lo = -5, hi = 3 },
	{ name = "Next 5 Levels", lo = -5, hi = 5 },
	{ name = "Next 10 Levels", lo = -5, hi = 10 },
	{ name = "Any Level", lo = 0, hi = 99 },
}
local DEFAULT_BAND = 2

-- The stats, with what one point of each is worth next to a point of Strength (the same worth for every
-- class: you choose which stats count). A stat the game gives in rating or percent is weighed per unit it gives.
local STATS = {
	{ key = "str", name = "Strength", w = 1, tip = "Attack power and block value." },
	{ key = "agi", name = "Agility", w = 1, tip = "Attack power, critical strikes, dodge and armor." },
	{ key = "sta", name = "Stamina", w = 1, tip = "Health." },
	{ key = "int", name = "Intellect", w = 1, tip = "Mana and spell critical strikes." },
	{ key = "spi", name = "Spirit", w = 1, tip = "Health and mana regeneration out of combat." },
	{ key = "armor", name = "Armor", w = 0.1, tip = "Less physical damage taken. Worth a tenth of a point of Strength, since it comes in hundreds." },
	{ key = "ap", name = "Attack Power", w = 0.5, tip = "Melee and ranged damage." },
	{ key = "sd", name = "Spell Damage", w = 1, tip = "Damage of your spells (a spell power item counts)." },
	{ key = "heal", name = "Healing", w = 1, tip = "Healing of your spells (a spell power item counts)." },
	{ key = "mp5", name = "Mana Per 5 Sec", w = 2, tip = "Mana back during a fight." },
	{ key = "crit", name = "Critical Strike", w = 3, tip = "Chance to crit." },
	{ key = "hit", name = "Hit", w = 3, tip = "Fewer misses." },
	{ key = "def", name = "Defense", w = 1.5, tip = "Harder to crit, fewer hits land." },
	{ key = "avoid", name = "Dodge, Parry, Block", w = 3, tip = "Chance to avoid a hit." },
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
	ITEM_MOD_RANGED_ATTACK_POWER_SHORT = "ap",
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
-- Relic kinds (armor subclass 7, 8, 9) by class: ForeverDB's finder (GearFinder.lua) has the same.
local RELIC = { PALADIN = 7, DRUID = 8, SHAMAN = 9 }
-- Armor with no armor type (rings, necklaces, trinkets, cloaks, held items) and shields (6, 5 too).
local FREE_INV = { [2] = true, [11] = true, [12] = true, [16] = true, [23] = true }

local PREFIX = { q = "Quest: ", V = "Vendor: ", c = "Crafted: ", d = "", m = "Drop: ", R = "Rare: ", x = "Container: ", o = "Object: ", r = "Reputation: ", p = "PvP: ", w = "World drop" }

-- ---------------------------------------------------------------- the game's side

local S = { cache = {}, requested = {}, inflight = {}, zones = {}, parsed = {} }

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
	if ok and type(t) == "table" and not Secret(t) then
		into = t
	end
	local out = {}
	for k, v in pairs(into) do
		local key = type(k) == "string" and not Secret(k) and RAW[k]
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

-- One "Equip:" line (lowercased, prefix off) into the stats the game's table did not have. Plain phrases
-- only, and never a line about a condition ("against Undead", "when ..."): the numbers are the first in the line.
local function EquipLine(text, have, into)
	if text:find(" against ", 1, true) or text:find(" when ", 1, true) or text:find(" while ", 1, true) or text:find("chance to ", 1, true) and text:find(" on ", 1, true) then
		return
	end
	local n = tonumber(text:match("(%d+%.?%d*)"))
	if not n or n <= 0 then
		return
	end
	local function add(k)
		if have[k] == nil then
			into[k] = (into[k] or 0) + n
		end
	end
	if text:find("attack power", 1, true) then
		add("ap")
	elseif text:find("healing", 1, true) and text:find("damage", 1, true) then
		add("sd")
		add("heal")
	elseif text:find("healing", 1, true) then
		add("heal")
	elseif text:find("damage", 1, true) and (text:find("spell", 1, true) or text:find("magic", 1, true)) then
		add("sd")
	elseif text:find("per 5", 1, true) then
		add("mp5")
	elseif text:find("critical strike", 1, true) then
		add("crit")
	elseif text:find("chance to hit", 1, true) or text:find("hit rating", 1, true) then
		add("hit")
	elseif text:find("block value", 1, true) then
		return
	elseif text:find("dodge", 1, true) or text:find("parry", 1, true) or text:find("block", 1, true) then
		add("avoid")
	elseif text:find("defense", 1, true) then
		add("def")
	end
end

-- The tooltip's "Equip:" lines (what C_TooltipInfo gives: data.lines[i].leftText) into stats.
local function TooltipStats(data, have)
	local into = {}
	if type(data) ~= "table" or Secret(data) or type(data.lines) ~= "table" or Secret(data.lines) then
		return into
	end
	local prefix = type(ITEM_SPELL_TRIGGER_ONEQUIP) == "string" and ITEM_SPELL_TRIGGER_ONEQUIP or "Equip:"
	for _, line in ipairs(data.lines) do
		if type(line) == "table" and not Secret(line) then
			local text = line.leftText
			if not Secret(text) and type(text) == "string" and text:sub(1, #prefix) == prefix then
				EquipLine(text:sub(#prefix + 1):lower(), have, into)
			end
		end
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

-- A candidate's stats, or nil while the game has not sent the item (a load is asked for while budget lasts).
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
			if ok and type(info) == "table" and not Secret(info) and not Secret(info.name) and type(info.name) == "string" then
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
-- or "class" (nothing worn gave a number: the class's usual stats).
local function Guess()
	local total, sum = {}, 0
	for _, equip in ipairs(EQUIP_IDS) do
		local w = Worn(equip)
		for key, v in pairs(w and w.stats or {}) do
			local st = STAT_BY_KEY[key]
			if st and key ~= "armor" and v > 0 then -- armor goes with the class, not the choice
				total[key] = (total[key] or 0) + v * st.w
				sum = sum + v * st.w
			end
		end
	end
	local picks, shares = {}, {}
	if sum > 0 then
		local order = {}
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
		return picks, shares, "gear"
	end
	local token = PlayerClass()
	for _, key in ipairs(CLASS_STATS[token or ""] or {}) do
		picks[key] = true
	end
	return picks, shares, "class"
end

-- ---------------------------------------------------------------- the data's items

-- Item records, parsed once: S.byInv[inventory type] = { { id, lv, inv, kind, mask, srcs = { { side, kind, text, map, pct } } }, ... }.
local function Index()
	if S.byInv then
		return S.byInv
	end
	local d = D()
	S.byInv = {}
	for id, info in pairs(d and d.info or {}) do
		local lv, inv, kind, mask, rest = tostring(info):match("^(%d+);(%d+);(%d+);(%d+);(.*)$")
		if lv then
			local srcs = {}
			for seg in (rest .. "~"):gmatch("(.-)~") do
				if #seg >= 2 then
					local text, map, pct = seg:sub(3):match("^([^^]*)%^?(%d*)%^?([%d.]*)$")
					srcs[#srcs + 1] = { side = seg:sub(1, 1), kind = seg:sub(2, 2), text = text or "", map = tonumber(map) or 0, pct = tonumber(pct) }
				end
			end
			local list = S.byInv[tonumber(inv)] or {}
			S.byInv[tonumber(inv)] = list
			list[#list + 1] = { id = id, lv = tonumber(lv), inv = tonumber(inv), cls = math.floor(tonumber(kind) / 100), sub = tonumber(kind) % 100, mask = tonumber(mask), srcs = srcs }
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
		if lv and slot.key == "off" and rec.inv == 13 then
			-- a one-hander in the off hand is dual wielding
			return rules.dw > 0 and math.max(lv, rules.dw) or nil
		end
		return lv
	end
	return nil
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

-- The sources the player can use (the other faction's hidden unless Show Both Factions' Items), as display text.
local function SourceLines(rec)
	local out = {}
	for _, s in ipairs(rec.srcs) do
		local faction = s.side == "a" and "Alliance" or (s.side == "h" and "Horde" or nil)
		if not ns.Hidden({ faction = faction, world = s.kind == "w" }) then
			local text = (PREFIX[s.kind] or "") .. s.text
			local zone = (s.kind == "q" or s.kind == "V") and Zone(s.map) or ""
			if zone ~= "" then
				text = text .. ", " .. zone
			end
			local full = text .. (s.pct and s.pct > 0 and (" (" .. ns.Chance(s.pct) .. ")") or "") .. (faction and (" [" .. faction .. "]") or "")
			out[#out + 1] = { short = text, full = full }
		end
	end
	return out
end

-- ---------------------------------------------------------------- the panes

local function Tip(title, lines)
	return function()
		GameTooltip:SetText(title, 1, 1, 1)
		for _, l in ipairs(lines) do
			GameTooltip:AddLine(l, 1, 0.82, 0, true)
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

local function LeftRows(up, kit)
	local rows = {}
	for _, slot in ipairs(SLOTS) do
		local low
		local empty = false
		for _, e in ipairs(slot.equip) do
			local w = Worn(e)
			if w and w.ilvl then
				low = low and math.min(low, w.ilvl) or w.ilvl
			elseif not w then
				empty = true
			end
		end
		local mark = low and tostring(low) or (empty and (kit.DIM .. "-|r") or "")
		local key = slot.key
		rows[#rows + 1] = {
			text = slot.name,
			right = mark,
			selected = up.slot == key,
			onClick = Choose(function()
				up.slot = key
			end),
			onEnter = Tip(slot.name, { low and ("You wear item level " .. low .. " here.") or "Nothing worn here." }),
		}
	end
	return rows
end

local function MidRows(up, kit, L, source, shares)
	local rows = { { head = "Levels" } }
	for i, b in ipairs(BANDS) do
		local lo, hi = math.max(1, L + b.lo), L + b.hi
		local range = b.hi >= 99 and "All" or (lo .. "-" .. hi)
		local n = i
		rows[#rows + 1] = {
			text = b.name,
			right = kit.DIM .. range .. "|r",
			selected = up.band == i,
			onClick = Choose(function()
				up.band = n
			end),
			onEnter = Tip(b.name, { b.hi >= 99 and "Every level." or ("Items that need level " .. lo .. " to " .. hi .. ".") }),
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
				GameTooltip:SetText(st.name, 1, 1, 1)
				GameTooltip:AddLine(st.tip, 1, 0.82, 0, true)
				if up.guess and shares[key] then
					GameTooltip:AddLine(("From your gear: %d%% of what it gives."):format(math.floor(shares[key] * 100 + 0.5)), 0.2, 1, 0.6, true)
				end
			end,
		}
	end
	return rows
end

-- The per-stat lines of an item's tooltip: what it gives for each stat you chose, and what you have there.
local function ItemLines(rec, stats, baseStats, baseName, gain, wearLv, lv, token)
	local lines = {}
	lines[#lines + 1] = { ("Gain: %s%s"):format(gain >= 0 and "+" or "", Fmt(gain)), gain > 0 and 0.3 or 0.7, gain > 0 and 1 or 0.7, gain > 0 and 0.3 or 0.7 }
	lines[#lines + 1] = baseName and ("Compared with " .. baseName .. ".") or "Compared with an empty slot."
	for _, st in ipairs(STATS) do
		local v, b = stats[st.key], baseStats and baseStats[st.key]
		if (v and v ~= 0) or (b and b ~= 0) then
			lines[#lines + 1] = { ("%s: %s (you have %s)"):format(st.name, Fmt(v or 0), Fmt(b or 0)), 0.8, 0.8, 0.8 }
		end
	end
	lines[#lines + 1] = ("Needs level %d."):format(lv)
	if wearLv > lv then
		lines[#lines + 1] = { ("Your class wears this kind from level %d."):format(wearLv), 1, 0.5, 0.3 }
	end
	return lines
end

local function RightRows(up, kit, L, query, chosen, rows)
	local slot = SLOT_BY_KEY[up.slot]
	local band = BANDS[up.band]
	local lo, hi = band.hi >= 99 and 0 or math.max(0, L + band.lo), band.hi >= 99 and 999 or L + band.hi
	local token, classId = PlayerClass()
	local rules = Rules(token)
	local words = query and Words(query) or {}
	local budget = { n = FETCH_MAX }

	-- What you wear here: the lowest score of the slots it covers (an empty one scores nothing).
	local base, baseStats, baseName = nil, nil, nil
	for _, e in ipairs(slot.equip) do
		local w = Worn(e)
		local sc = w and Score(w.stats, chosen) or 0
		if base == nil or sc < base then
			base, baseStats = sc, w and w.stats or nil
			baseName = w and w.id and ns.Item(w.id) ~= "" and ns.Item(w.id) or (w and "what you wear") or nil
		end
	end
	base = base or 0

	local scored, waiting, total = {}, {}, 0
	local anyStat = next(chosen) ~= nil
	for _, inv in ipairs(slot.inv) do
		for _, rec in ipairs(Index()[inv] or {}) do
			if rec.lv >= lo and rec.lv <= hi then
				local wear = CanUse(rec, token, classId, rules, slot)
				-- Usable by the time the band ends, and from a source your faction can use (or none known).
				if wear and wear <= math.max(hi, L) then
					local srcs = SourceLines(rec)
					if #srcs > 0 or #rec.srcs == 0 then
						local name = ns.Item(rec.id)
						local match = true
						for _, w in ipairs(words) do
							if not name:lower():find(w, 1, true) then
								match = false
								break
							end
						end
						if match then
							total = total + 1
							local stats = {}
							if anyStat then
								stats = ItemStats(rec.id, budget) -- nil until the game has the item
							end
							local entry = { rec = rec, srcs = srcs, wear = math.max(wear, rec.lv), name = name }
							if stats then
								entry.stats, entry.score = stats, Score(stats, chosen)
								entry.gain = entry.score - base
								if entry.gain > 0.0001 then
									scored[#scored + 1] = entry
								end
							else
								waiting[#waiting + 1] = entry
							end
						end
					end
				end
			end
		end
	end
	table.sort(scored, function(a, b)
		if a.gain ~= b.gain then
			return a.gain > b.gain
		end
		if a.rec.lv ~= b.rec.lv then
			return a.rec.lv > b.rec.lv
		end
		return a.rec.id < b.rec.id
	end)
	table.sort(waiting, function(a, b)
		if a.rec.lv ~= b.rec.lv then
			return a.rec.lv > b.rec.lv
		end
		return a.rec.id < b.rec.id
	end)

	local function Row(e, right, lines)
		local id = e.rec.id
		local owned = ns.Owned(id)
		local first = e.srcs[1]
		local sources = {}
		for _, s in ipairs(e.srcs) do
			sources[#sources + 1] = { s.full, 1, 0.82, 0 }
		end
		local all = {}
		for _, l in ipairs(lines) do
			all[#all + 1] = l
		end
		if #sources == 0 then
			all[#all + 1] = { "Where it comes from: not known yet.", 0.7, 0.7, 0.7 }
		else
			all[#all + 1] = "From:"
			for _, s in ipairs(sources) do
				all[#all + 1] = s
			end
		end
		rows[#rows + 1] = {
			icon = ns.ItemIconFile(id),
			text = kit.DIM .. e.rec.lv .. "|r " .. ns.Colored(id),
			sub = first and first.short or (kit.DIM .. "Source unknown|r"),
			right = (owned and (UI.InlineAtlas(UI.ATLAS.ok, 12) .. " ") or "") .. right,
			item = id,
			owned = owned,
			lines = all,
			onEnter = kit.ItemTip,
			onClick = kit.ItemClick,
		}
	end

	local shown = 0
	for _, e in ipairs(scored) do
		if shown >= SHOW_MAX then
			break
		end
		shown = shown + 1
		Row(e, "|cff4cff4c+" .. Fmt(e.gain) .. "|r", ItemLines(e.rec, e.stats, baseStats, baseName, e.gain, e.wear, e.rec.lv, token))
	end
	for i, e in ipairs(waiting) do
		if i > UNLOADED_MAX then
			break
		end
		Row(e, kit.DIM .. "...|r", { "The game is still loading this item.", { "Its stats appear in a moment.", 0.7, 0.7, 0.7 } })
	end
	return #scored, #waiting, total, slot, band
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

local function OnLoaded(_, id)
	if Secret(id) or type(id) ~= "number" then
		return
	end
	if S.inflight[id] or (ns.ItemArrived and ns.ItemArrived(id)) then
		S.inflight[id] = nil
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
	S.worn = nil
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
	local guessed, shares, source = Guess()
	if up.guess and next(guessed) ~= nil then
		up.stats = guessed
	end
	local chosen = up.stats
	local right = {}
	local good, waiting, total, slot, band = RightRows(up, kit, L, query, chosen, right)
	frame.right.title:SetText(("%s, %s"):format(slot.name, band.name:lower()))
	local empty
	if next(chosen) == nil then
		empty = "Pick at least one stat."
	elseif total == 0 then
		empty = query and "No item here matches that name." or "Nothing for your class in this level band."
	elseif waiting > 0 then
		empty = "Loading items from the game..."
	else
		empty = ("%d item%s in this band, none better than what you wear for these stats. Try more stats or a wider band."):format(total, total == 1 and "" or "s")
	end
	return LeftRows(up, kit), MidRows(up, kit, L, source, shares), right, empty
end

ns.UPGRADES_NOTE = (D() and ns.TabData.upgrades.note) or "Gear that fits your class, scored on the stats you pick."
ns.UPGRADES_CREDITS = (D() and ns.TabData.upgrades.credits) or {}
