-- Supplies Check: as you walk out of a town (or an inn's rest area), and as a flight map opens, a
-- small card names what your bags are short of: the reagent a spell you know uses (Ankh for
-- Reincarnation, Fish Oil for Water Walking, Soul Shards, Symbols, Runes, Candles, Powders,
-- Seeds), arrows or bullets for a bow or gun, a rogue's poisons, a hunter's pet food, bandages with First
-- Aid, water on a class with mana, buff food, plain food (off by default), worn gear, and any item you add. At a vendor that sells one of them, the card
-- says which. A Spirit Healer's tooltip, and chat as you ask it to resurrect you, say what that adds to your repair
-- bill. Advice only: it never buys, uses or moves anything.
--
-- Each thing it checks is a "line": a key, the items that count for it, how many you have and how
-- many you want (1 unless you raise it). A line is short when you have fewer than you want.
-- Reagents: Data.lua (tools/supplies-data/gen-data.js), grouped by spell; a spell counts once you
-- know any of its ranks, and any reagent of a rank you know counts (a Maple Seed still casts
-- Rebirth rank 1). The line names the reagent of your highest rank, and spells that share a
-- reagent share a line (Soul Shard). Buff foods are Food Reminder's list (the standalone embeds it).
--
-- "Leaving town" is the rest state turning off (PLAYER_UPDATE_RESTING), the way the game ends rested
-- XP at a town's or inn's edge; not while on a flight, and not across a loading screen (a hearth or a
-- portal out of town has already left). The same warning does not repeat within
-- QUIET seconds unless something new is short. Per character: what you want of each line, the
-- lines you turned off, and the items you added.

local _, root = ...
local ns = root.Feature("supplies")

local GREY, GREEN, RED = "|cff9d9d9d", "|cff33ff99", "|cffff5555"
ns.ICON = 133439 -- the Ankh's icon (Item.IconFileDataID of 17030, build 1.60.1.71427)
ns.QUIET = 600 -- seconds before the same warning can show again
ns.MAX_NEED = 200
ns.FADE_IN_AFTER = 0.3
ns.HOLD = 10 -- seconds the card stays before it fades
ns.SHOWN = 4 -- entries on the card; the rest are "and N more" (its tooltip lists all)

-- Classes whose power is mana: water is checked for these.
local MANA = { DRUID = true, HUNTER = true, MAGE = true, PALADIN = true, PRIEST = true, SHAMAN = true, WARLOCK = true }
-- What a line shows when nothing for it is in the bags: Refreshing Spring Water, Tough Hunk of Bread,
-- Rough Arrow, Light Shot.
local WATER_ITEM, FOOD_ITEM = 159, 4540
local ARROW_ITEM, BULLET_ITEM = 2512, 2516
local BUFF_ICON = 136000 -- Spell_Misc_Food (Food Reminder's)

-- Ammunition (0.56.0; owner: "arrows?", "know what kind of bow/gun you are using", "if you have a quiver
-- or bandolier equipped", "a reasonable check for warriors / rogues too"). Any character whose ranged
-- slot holds a bow, crossbow or gun: arrows or bullets usable at its level. It wants a full quiver or
-- ammo pouch of that kind (its slots times a stack), else one stack, and warns once a whole stack is
-- missing. Every arrow and bullet stacks to 200 (ItemSparse.Stackable, build 1.60.1.71427).
ns.AMMO_STACK = 200
ns.AMMO_MAX = 40 * ns.AMMO_STACK
local RANGED_SLOT = 18
local FIRES = { [2] = "arrow", [18] = "arrow", [3] = "bullet" } -- weapon (class 2) subclass: bow, crossbow, gun
local HOLDS = { [2] = "arrow", [3] = "bullet" } -- container (class 11) subclass: quiver, ammo pouch

-- Pet food, poisons, bandages and repairs (0.57.0; owner: "let it be customizable with the sensible things
-- included", "activate only at relevant levels"). Each shows only where it applies: pet food on a hunter
-- who has had a pet, poisons on a rogue who learned Poisons, bandages once First Aid is learned, repairs
-- while something worn wears down. A pet's diet comes from C_PetInfo.GetPetFoodTypes while it is out,
-- kept per character for when it is not; the names are ItemPetFood's, and a client in another language
-- that names none of them counts every kind. A pet refuses food whose item level is 15 or more below its
-- own level (classic's rule: cmangos-classic Pet::GetCurrentFoodBenefitLevel), so that food does not count;
-- the pet's level is read while it is out (a dismissed pet does not level).
local DIET = { Meat = 1, Fish = 2, Cheese = 3, Bread = 4, Fungus = 5, Fruit = 6 }
local FIRST_AID = { 2942, 129 } -- First Aid's skill lines: Forever's, then classic's
local POISON_SKILL = { 40, 2988 }
-- Icons when none is in the bags: Tough Jerky, Instant Poison, Linen Bandage, Blacksmith Hammer.
local MEAT_ITEM, POISON_ITEM, BANDAGE_ITEM, HAMMER_ITEM = 117, 6947, 1251, 5956
-- What a line wants before you change it: 1, except these.
local DEFAULT_NEED = { petfood = 10, poisons = 10, bandage = 5 }
ns.PET_FOOD_BELOW = 14 -- a pet eats food at most this many levels below its own
-- Repair Below's choices, the steps of the repairs line's - and +.
ns.REPAIR_STEPS = { 25, 50, 75 }

local function Secret(v)
	return issecretvalue ~= nil and issecretvalue(v) == true
end

local function Plain(v, kind)
	if Secret(v) or type(v) ~= kind then
		return nil
	end
	return v
end

local function Call(fn, ...)
	if type(fn) ~= "function" then
		return nil
	end
	local ok, a = pcall(fn, ...)
	if not ok then
		return nil
	end
	return a
end

local function Now()
	return Plain(Call(time), "number")
end

local function Level()
	local level = Plain(Call(UnitLevel, "player"), "number")
	return level and level > 0 and level or 1
end

local function Class()
	if type(UnitClass) ~= "function" then
		return nil
	end
	local ok, _, file = pcall(UnitClass, "player")
	return ok and Plain(file, "string") or nil
end

local function Flag(fn, ...)
	return Plain(Call(fn, ...), "boolean") == true
end

local function Dead()
	return Flag(UnitIsDeadOrGhost, "player")
end

local function OnTaxi()
	return Flag(UnitOnTaxi, "player")
end

-- true or false; nil when the client will not say.
local function Resting()
	return Plain(Call(IsResting), "boolean")
end

-- How many are in the bags (not the bank).
local function Count(id)
	local fn = C_Item and C_Item.GetItemCount
	local n = Plain(Call(fn, id), "number")
	return n and n > 0 and n or 0
end

local function Knows(spell)
	local fn = C_SpellBook and C_SpellBook.IsSpellKnown
	return Plain(Call(fn, spell), "boolean") == true
end

-- Reagent Economy (0.72.0; owner, 2026-12-30: "i have the legacy talent to not need reagents sold by vendor"): a Legacy
-- talent, "Your class abilities no longer require reagents purchaseable from vendors." Its spell, else its node in the
-- Legacy tree (TraitNode 110309 of tree 1189, build 1.60.1.71619) in case the spellbook does not list a talent's passive.
ns.REAGENT_ECONOMY = { spell = 1225503, tree = 1189, node = 110309 }
function ns.HasReagentEconomy()
	local E = ns.REAGENT_ECONOMY
	if Knows(E.spell) then
		return true
	end
	local T = C_Traits
	local config = T and Plain(Call(T.GetConfigIDByTreeID, E.tree), "number")
	local info = config and Call(T.GetNodeInfo, config, E.node)
	local rank = not Secret(info) and type(info) == "table" and Plain(info.activeRank, "number")
	return rank and rank > 0 or false
end

function ns.ItemName(id, fallback)
	local name = C_Item and Plain(Call(C_Item.GetItemNameByID, id), "string")
	if name and name ~= "" then
		return name
	end
	return fallback or ns.Data.NAMES[id] or ns.Data.AMMO_NAMES[id] or ("item " .. tostring(id))
end

-- An item's class and subclass (GetItemInfoInstant: no cache needed), or nil.
local function ClassOf(id)
	if type(id) ~= "number" or not (C_Item and C_Item.GetItemInfoInstant) then
		return nil
	end
	local ok, _, _, _, _, _, class, sub = pcall(C_Item.GetItemInfoInstant, id)
	if not ok then
		return nil
	end
	return Plain(class, "number"), Plain(sub, "number")
end

-- What the ranged slot fires: "arrow" (a bow or crossbow), "bullet" (a gun), or nil.
function ns.AmmoKind()
	local id = Plain(Call(GetInventoryItemID, "player", RANGED_SLOT), "number")
	local class, sub = ClassOf(id)
	return class == 2 and FIRES[sub] or nil
end

-- How many rounds the quivers or ammo pouches you wear for this kind hold: their slots times a stack.
function ns.AmmoRoom(kind)
	local C = C_Container
	if not kind or type(C) ~= "table" then
		return 0
	end
	local room = 0
	for bag = 1, type(NUM_BAG_SLOTS) == "number" and NUM_BAG_SLOTS or 4 do
		local inv = Plain(Call(C.ContainerIDToInventoryID, bag), "number")
		local class, sub = ClassOf(inv and Plain(Call(GetInventoryItemID, "player", inv), "number"))
		if class == 11 and HOLDS[sub] == kind then
			room = room + (Plain(Call(C.GetContainerNumSlots, bag), "number") or 0) * ns.AMMO_STACK
		end
	end
	return room
end

local function AmmoClamp(n)
	local stack = ns.AMMO_STACK
	n = math.floor((tonumber(n) or stack) / stack + 0.5) * stack
	return math.max(stack, math.min(ns.AMMO_MAX, n))
end

-- A skill's rank (the best of these skill lines), 0 when not learned.
local function SkillRank(ids)
	local S = C_SkillInfo
	local best = 0
	for _, id in ipairs(ids) do
		local info = S and Call(S.GetSkillLineInfoByID, id)
		local rank = type(info) == "table" and Plain(info.rank, "number") or nil
		if rank and rank > best then
			best = rank
		end
	end
	return best
end

-- The gear you wear that wears down: { { slot, pct }, ... }, most worn first.
function ns.WornPieces()
	local out = {}
	if type(GetInventoryItemDurability) ~= "function" then
		return out
	end
	for slot = 1, 19 do
		local ok, cur, most = pcall(GetInventoryItemDurability, slot)
		cur, most = ok and Plain(cur, "number"), ok and Plain(most, "number")
		if cur and most and most > 0 then
			out[#out + 1] = { slot = slot, pct = math.floor(cur * 100 / most) } -- 29 of 100 is 29%, not 28%
		end
	end
	table.sort(out, function(a, b)
		if a.pct ~= b.pct then
			return a.pct < b.pct
		end
		return a.slot < b.slot
	end)
	return out
end

-- The lowest durability of the gear you wear, in percent; nil when nothing worn wears down.
function ns.Durability()
	local worst = ns.WornPieces()[1]
	return worst and worst.pct or nil
end

-- Repair Below, as a number (one of REPAIR_STEPS).
function ns.RepairAt()
	local at = tonumber(ns.db.repairAt)
	for _, v in ipairs(ns.REPAIR_STEPS) do
		if v == at then
			return at
		end
	end
	return 50
end

-- Repair Below a step up or down (the repairs line's + and -). It is a setting: every character.
function ns.StepRepairAt(dir)
	local steps, at = ns.REPAIR_STEPS, ns.RepairAt()
	for i, v in ipairs(steps) do
		if v == at then
			local to = steps[math.max(1, math.min(#steps, i + dir))]
			root.SetOption(ns, "repairAt", tostring(to))
			return to
		end
	end
	return at
end

-- -------------------------------------------------------------------- Spirit Healer
-- What resurrecting at a Spirit Healer adds to the repair bill (0.68.0; owner, 2026-12-22: "shows the cost of doing
-- the res at the spirit healer", "the 25% sum value of repairs", "account for being at like 10% and for inventory
-- items that get the effect"). Forever's own prompt says every item takes 25% durability damage, "equipped and
-- inventory", and that below level 10 there is no penalty (GlobalStrings CONFIRM_XP_LOSS and
-- CONFIRM_XP_LOSS_NO_SICKNESS_NO_DURABILITY, build 1.60.1.71427). The rules are the server's (VMaNGOS
-- Player::DurabilityLoss and DurabilityRepair): an item loses a quarter of its most, at least 1 point, never going
-- below 0, so one at 10% loses only what it has left and a broken one nothing; repairing an item costs
-- floor(points x REPAIR_COSTS[item level][subclass] x REPAIR_QUALITY[quality]) copper, at least 1. The bank keeps
-- its items' durability. Full price: a vendor's reputation discount comes off it.
ns.SPIRIT_LOSS = 0.25
ns.SPIRIT_HEALER = 6491 -- classic-db's Spirit Healer (npcflag 0x20); the battlegrounds' Spirit Guides cost nothing
ns.SPIRIT_FREE_BELOW = 10

-- The copper to repair `lost` points of an item, or nil when the data cannot price it.
function ns.RepairCost(lost, ilvl, quality, classID, subID)
	if lost <= 0 then
		return 0
	end
	local D = ns.Data or {}
	local row = D.REPAIR_COSTS and D.REPAIR_COSTS[ilvl]
	local q = D.REPAIR_QUALITY and D.REPAIR_QUALITY[quality]
	local col = (classID == 2 and subID + 1) or (classID == 4 and subID + 22) or nil -- weapon 0-20, armor 0-7
	local per = row and col and row[col]
	if not (per and q) then
		return nil
	end
	return math.max(1, math.floor(lost * per * q))
end

-- An item's quality, item level, class and subclass (C_Item.GetItemInfo), or nil while the client lacks it.
local function RepairFacts(id)
	if type(id) ~= "number" or not (C_Item and type(C_Item.GetItemInfo) == "function") then
		return nil
	end
	local ok, _, _, quality, ilvl, _, _, _, _, _, _, _, classID, subID = pcall(C_Item.GetItemInfo, id)
	quality, ilvl = ok and Plain(quality, "number"), ok and Plain(ilvl, "number")
	classID, subID = ok and Plain(classID, "number"), ok and Plain(subID, "number")
	if not (quality and ilvl and classID and subID) then
		return nil
	end
	return quality, ilvl, classID, subID
end

-- Everything the Spirit Healer's damage reaches: { { id, cur, most }, ... }, worn gear, then the backpack's and
-- bags' (1 to NUM_BAG_SLOTS).
local function DurableItems()
	local out = {}
	local function Add(id, cur, most)
		cur, most = Plain(cur, "number"), Plain(most, "number")
		if cur and most and most > 0 then
			out[#out + 1] = { id = Plain(id, "number"), cur = cur, most = most }
		end
	end
	if type(GetInventoryItemDurability) == "function" then
		for slot = 1, 19 do
			local ok, cur, most = pcall(GetInventoryItemDurability, slot)
			if ok then
				Add(Call(GetInventoryItemID, "player", slot), cur, most)
			end
		end
	end
	local Cn = C_Container
	if Cn and type(Cn.GetContainerItemDurability) == "function" then
		for bag = 0, Plain(NUM_BAG_SLOTS, "number") or 4 do
			for slot = 1, Plain(Call(Cn.GetContainerNumSlots, bag), "number") or 0 do
				local ok, cur, most = pcall(Cn.GetContainerItemDurability, bag, slot)
				if ok then
					Add(Call(Cn.GetContainerItemID, bag, slot), cur, most)
				end
			end
		end
	end
	return out
end

-- What resurrecting at a Spirit Healer would do to the repair bill now: { now, after, extra } in copper, pieces
-- (items that would lose durability), broken (items with none left to lose), unpriced (items the data cannot price, left out of the sums) and free (below
-- level 10, no penalty).
function ns.SpiritCost()
	local r = { now = 0, after = 0, extra = 0, pieces = 0, broken = 0, unpriced = 0 }
	local level = Plain(Call(UnitLevel, "player"), "number")
	local consts = Constants and Constants.LevelConstsExposed
	local floor = consts and Plain(consts.MIN_RES_SICKNESS_LEVEL, "number") or ns.SPIRIT_FREE_BELOW
	if level and level < floor then
		r.free = true
		return r
	end
	for _, it in ipairs(DurableItems()) do
		local lost = it.most - it.cur
		local loss = it.cur > 0 and math.min(it.cur, math.max(1, math.floor(it.most * ns.SPIRIT_LOSS))) or 0
		if loss > 0 then
			r.pieces = r.pieces + 1
		elseif lost > 0 then
			r.broken = r.broken + 1
		end
		local quality, ilvl, classID, subID = RepairFacts(it.id)
		local now = quality and ns.RepairCost(lost, ilvl, quality, classID, subID)
		local after = quality and ns.RepairCost(lost + loss, ilvl, quality, classID, subID)
		if now and after then
			r.now, r.after = r.now + now, r.after + after
		elseif lost + loss > 0 then
			r.unpriced = r.unpriced + 1
		end
	end
	r.extra = r.after - r.now
	return r
end

-- The Spirit Healer's cost as a line: "+2g 10s to your repairs (3g 45s in all)".
function ns.SpiritText(r)
	r = r or ns.SpiritCost()
	if r.free then
		return "free below level " .. ns.SPIRIT_FREE_BELOW
	end
	local text
	if r.pieces == 0 and r.broken > 0 then
		text = "nothing more to repair: it is all broken already" .. (r.after > 0 and (" (" .. root.Money(r.after) .. " in all)") or "")
	elseif r.pieces == 0 then
		text = "no repairs: nothing you carry wears down"
	else
		text = "+" .. root.Money(r.extra) .. " to your repairs (" .. root.Money(r.after) .. " in all)"
	end
	if r.unpriced > 0 then
		text = text .. (r.unpriced == 1 and ", 1 item not priced" or (", %d items not priced"):format(r.unpriced))
	end
	return text
end

-- The Spirit Healer's tooltip (a creature is one by its id in the GUID; graveyards are outdoors, where it reads).
local function AddSpiritLines(tooltip, data)
	local guid = Plain(data.guid, "string") or ""
	local kind, id = guid:match("^(%a+)%-%d+%-%d+%-%d+%-%d+%-(%d+)")
	if kind ~= "Creature" or tonumber(id) ~= ns.SPIRIT_HEALER then
		return
	end
	local r = ns.SpiritCost()
	tooltip:AddLine("|cffffd100Resurrect here:|r " .. ns.SpiritText(r), 1, 1, 1, true)
	if not r.free then
		tooltip:AddLine(GREY .. "Everything you wear and carry loses 25% durability. Your corpse costs nothing.|r", nil, nil, nil, true)
	end
end
local function OnUnitTooltip(tooltip, data)
	if tooltip ~= GameTooltip or not (ns.enabled and ns.db and ns.db.spirit ~= false) or type(data) ~= "table" or not root.TipsShown() then
		return
	end
	root.TryQuiet(ns, "spirit healer tooltip", AddSpiritLines, tooltip, data)
end
ns.OnUnitTooltip = OnUnitTooltip -- test seam

-- Talking to a Spirit Healer: the game asks before it resurrects you (CONFIRM_XP_LOSS). The cost goes in chat as
-- the answer to that talk, so quiet chat shows it too.
local function OnSpiritPrompt()
	if ns.db.spirit == false then
		return
	end
	local r = ns.SpiritCost()
	if r.free then
		return -- the game's own prompt says it is free
	end
	root.Answer(ns, "spirit healer", function()
		ns:Print("Spirit Healer: resurrecting here costs " .. ns.SpiritText(r) .. ". Your corpse costs nothing.")
	end)
end
ns.OnSpiritPrompt = OnSpiritPrompt -- test seam

local function MerchantRepairs()
	if type(CanMerchantRepair) ~= "function" then
		return false
	end
	local ok, can = pcall(CanMerchantRepair)
	return ok and not Secret(can) and can and true or false
end

-- The rounds this character wants: what it set, else a full quiver or pouch, else one stack.
local function AmmoAuto(kind)
	local room = ns.AmmoRoom(kind or ns.AmmoKind())
	return room > 0 and AmmoClamp(room) or ns.AMMO_STACK
end

local function ItemIcon(id)
	local fn = C_Item and C_Item.GetItemIconByID
	local v = Call(fn, id)
	return Plain(v, "number") or Plain(v, "string")
end

-- -------------------------------------------------------------------- per character

local session = {} -- for a character the roster cannot name yet

-- This character's choices: { need = { [key] = n }, skip = { [key] = true }, custom = { [item] = n } }.
function ns.Mine()
	if type(ns.db.chars) ~= "table" then
		ns.db.chars = {}
	end
	local key = root.CharKey()
	local t = key and ns.db.chars[key]
	if key and type(t) ~= "table" then
		t = {}
		ns.db.chars[key] = t
	end
	t = t or session
	for _, k in ipairs({ "need", "skip", "custom" }) do
		if type(t[k]) ~= "table" then
			t[k] = {}
		end
	end
	return t
end

local function Clamp(n)
	n = math.floor(tonumber(n) or 1)
	return math.max(1, math.min(ns.MAX_NEED, n))
end

function ns.Need(key)
	local mine = ns.Mine()
	if key == "ammo" then
		local set = tonumber(mine.need.ammo)
		return set and AmmoClamp(set) or AmmoAuto()
	end
	local id = key:match("^c:(%d+)$")
	if id then
		return Clamp(mine.custom[tonumber(id)])
	end
	return Clamp(mine.need[key] or DEFAULT_NEED[key])
end

function ns.SetNeed(key, n)
	local mine = ns.Mine()
	if key == "ammo" then
		n = AmmoClamp(n)
		mine.need.ammo = n ~= AmmoAuto() and n or nil -- the automatic amount follows the quiver you wear
		return n
	end
	local id = key:match("^c:(%d+)$")
	n = Clamp(n)
	if id then
		mine.custom[tonumber(id)] = n
	else
		mine.need[key] = n ~= (DEFAULT_NEED[key] or 1) and n or nil
	end
	return n
end

-- A line on or off on this character. The window's tick is this character's own; a line it has not
-- set follows its setting (Water for water, Class Reagents for every reagent; an added item is on).
-- mine.skip[key]: true off here, false on here, nil the setting's.
local OPTION_OF = {
	ammo = "ammo",
	poisons = "poisons",
	petfood = "petFood",
	water = "water",
	buff = "buffFood",
	food = "food",
	bandage = "bandages",
	repair = "repair",
}
-- The setting a line follows: "water", "reagents"; nil for an added item.
function ns.OptionOf(key)
	return OPTION_OF[key] or (type(key) == "string" and key:match("^i:") and "reagents") or nil
end

-- Whether a line is off on this character: its own tick, else its setting.
function ns.IsOff(key, mine)
	local own = (mine or ns.Mine()).skip[key]
	if type(own) == "boolean" then
		return own
	end
	local option = ns.OptionOf(key)
	return option ~= nil and ns.db[option] ~= true
end

function ns.SetWatched(key, on)
	on = on and true or false
	local option = ns.OptionOf(key)
	local default = option == nil or ns.db[option] == true
	if on == default then
		ns.Mine().skip[key] = nil -- the same as the setting: follow it
	else
		ns.Mine().skip[key] = not on
	end
end

-- A hunter's pet: read while one is out (its diet and name), else the last one seen; nil when this
-- character has had none.
function ns.Pet(mine)
	mine = mine or ns.Mine()
	if Class() ~= "HUNTER" then
		return nil -- a warlock's demon or a mage's elemental eats nothing
	end
	if Flag(UnitExists, "pet") and C_PetInfo then
		local types = Call(C_PetInfo.GetPetFoodTypes)
		if type(types) == "table" and #types > 0 then
			local diet, names = {}, {}
			for _, name in ipairs(types) do
				if not Secret(name) and type(name) == "string" then
					names[#names + 1] = name
					diet[#diet + 1] = DIET[name]
				end
			end
			if #diet == 0 then
				diet = { 1, 2, 3, 4, 5, 6 } -- names in another language: any pet food counts
			end
			local level = Plain(Call(UnitLevel, "pet"), "number")
			mine.pet = {
				diet = diet,
				names = table.concat(names, ", "),
				name = Plain(Call(UnitName, "pet"), "string"),
				level = level and level > 0 and level or nil,
			}
		end
	end
	local pet = mine.pet
	if type(pet) ~= "table" or type(pet.diet) ~= "table" then
		return nil
	end
	for _, k in ipairs({ "name", "names" }) do
		if type(pet[k]) ~= "string" then
			pet[k] = nil
		end
	end
	if type(pet.level) ~= "number" then
		pet.level = nil
	end
	return pet
end

-- The pet was abandoned: forget its diet, so its line goes (hooked on the game's abandon call).
function ns.ForgetPet()
	if ns.enabled then
		ns.Mine().pet = nil
		ns.RefreshWindow()
	end
end

-- Whether the client knows this id as an item (GetItemInfoInstant needs no cache). true when it cannot say.
function ns.IsItem(id)
	local fn = C_Item and C_Item.GetItemInfoInstant
	if type(fn) ~= "function" then
		return true
	end
	local ok, got = pcall(fn, id)
	return not ok or got ~= nil
end

function ns.AddItem(id, need)
	id = tonumber(id)
	if not id or id <= 0 then
		return false
	end
	ns.Mine().custom[id] = Clamp(need)
	return true
end

function ns.RemoveItem(id)
	id = tonumber(id)
	local mine = ns.Mine()
	if not id or mine.custom[id] == nil then
		return false
	end
	mine.custom[id] = nil
	mine.skip["c:" .. id] = nil
	return true
end

-- -------------------------------------------------------------------- lines

-- Buff foods by required level, from Food Reminder's data; {} without it.
local function BuffFoods()
	local F = root.features and root.features.food
	local list = type(F) == "table" and type(F.Data) == "table" and F.Data.FOODS
	local out = {}
	if type(list) == "table" then
		for id, info in pairs(list) do
			out[id] = type(info) == "table" and tonumber(info[1]) or 0
		end
	end
	return out
end

-- Of items { [id] = required level }: how many usable ones are in the bags, and the best of them
-- (highest level, then lowest id).
local function Sum(items, level)
	local total, best, bestLevel = 0, nil, -1
	for id, need in pairs(items) do
		need = tonumber(need) or 0
		if need <= level then
			local n = Count(id)
			if n > 0 then
				total = total + n
				if need > bestLevel or (need == bestLevel and id < best) then
					best, bestLevel = id, need
				end
			end
		end
	end
	return total, best
end

-- The reagent lines for this class, in Data order. Each: { key, kind, item, items = {[id]=0}, spells }.
local function ReagentLines(class)
	local lines, byItem = {}, {}
	for _, entry in ipairs(ns.Data.REAGENTS) do
		if entry[2] == class then
			local ranks, wanted, items = entry[3], nil, {}
			for i = 1, #ranks, 2 do
				if Knows(ranks[i]) then
					wanted = ranks[i + 1]
					items[wanted] = 0
				end
			end
			if wanted then
				local line = byItem[wanted]
				if not line then
					line = { key = "i:" .. wanted, kind = "reagent", item = wanted, items = {}, spells = {} }
					byItem[wanted] = line
					lines[#lines + 1] = line
				end
				for id in pairs(items) do
					line.items[id] = 0
				end
				line.spells[#line.spells + 1] = entry[1]
			end
		end
	end
	return lines
end

-- Every line for this character: reagents, ammo, poisons, pet food, water, buff food, food, bandages,
-- repairs, then added items. `all`: the lines turned off too (the window lists them unticked). Each
-- line: { key, kind, label, item (the best one in the bags), icon, have, need, off, spells, items (what
-- counts: { [id] = level or rank it needs }), free (Reagent Economy: never short), upto (the level or First Aid rank those are held to) }.
function ns.Lines(all)
	local mine = ns.Mine()
	local level, class = Level(), Class()
	local out = {}
	local function Add(line)
		local off = ns.IsOff(line.key, mine)
		if off and not all then
			return
		end
		line.off = off
		line.need = line.need or ns.Need(line.key)
		line.upto = line.upto or level
		out[#out + 1] = line
	end
	local economy = ns.HasReagentEconomy()
	for _, line in ipairs(ReagentLines(class)) do
		if mine.custom[line.item] == nil then -- an added item of the same id is the line instead
			line.label = ns.ItemName(line.item)
			line.icon = ItemIcon(line.item) or ns.ICON
			line.have = Sum(line.items, level)
			line.free = economy and ns.Data.SOLD[line.item] == true -- the talent: the spell does not take it
			Add(line)
		end
	end
	local ammo = ns.AmmoKind()
	if ammo then
		local items = ammo == "arrow" and ns.Data.ARROWS or ns.Data.BULLETS
		local have, best = Sum(items, level)
		Add({
			key = "ammo",
			kind = "ammo",
			label = ammo == "arrow" and "Arrows" or "Bullets",
			item = best,
			icon = ItemIcon(best or (ammo == "arrow" and ARROW_ITEM or BULLET_ITEM)),
			have = have,
			items = items,
			step = ns.AMMO_STACK, -- the window's - and + (Shift: 5 stacks)
			min = ns.AMMO_STACK,
			max = ns.AMMO_MAX,
			room = ns.AmmoRoom(ammo),
		})
	end
	if class == "ROGUE" and SkillRank(POISON_SKILL) > 0 then
		local have, best = Sum(ns.Data.POISONS, level)
		Add({
			key = "poisons",
			kind = "poisons",
			label = "Poisons",
			item = best,
			icon = ItemIcon(best or POISON_ITEM),
			have = have,
			items = ns.Data.POISONS,
		})
	end
	local pet = class == "HUNTER" and ns.Pet(mine) or nil
	if pet then
		local petLevel = math.min(tonumber(pet.level) or level, level)
		local lowest = petLevel - ns.PET_FOOD_BELOW -- the lowest item level it still eats
		local ilvl = ns.Data.PET_FOOD_ILVL or {}
		local items, refused = {}, {}
		for _, t in ipairs(pet.diet) do
			for id, need in pairs(ns.Data.PET_FOODS[t] or {}) do
				if (ilvl[id] or lowest) >= lowest then
					items[id] = need
				else
					refused[id] = need
				end
			end
		end
		local have, best = Sum(items, level)
		Add({
			key = "petfood",
			kind = "petfood",
			label = "Pet Food",
			item = best,
			icon = ItemIcon(best or MEAT_ITEM),
			have = have,
			items = items,
			spells = pet.name and { pet.name } or nil,
			pet = { name = pet.name, names = pet.names, level = petLevel, lowest = math.max(1, lowest) },
			refused = (Sum(refused, level)), -- in the bags, too low for it
			tooLow = refused,
		})
	end
	if class and MANA[class] then
		local have, best = Sum(ns.Data.DRINKS, level)
		Add({ key = "water", kind = "water", label = "Water", item = best, icon = ItemIcon(best or WATER_ITEM), have = have, items = ns.Data.DRINKS })
	end
	local buffs = BuffFoods()
	if next(buffs) then
		local have, best = Sum(buffs, level)
		Add({ key = "buff", kind = "buff", label = "Buff Food", item = best, icon = best and ItemIcon(best) or BUFF_ICON, have = have, items = buffs })
	end
	local foodHave, foodBest = Sum(ns.Data.FOODS, level)
	Add({ key = "food", kind = "food", label = "Food", item = foodBest, icon = ItemIcon(foodBest or FOOD_ITEM), have = foodHave, items = ns.Data.FOODS })
	local aid = SkillRank(FIRST_AID)
	if aid > 0 then
		local have, best = Sum(ns.Data.BANDAGES, aid)
		Add({
			key = "bandage",
			kind = "bandage",
			label = "Bandages",
			item = best,
			icon = ItemIcon(best or BANDAGE_ITEM),
			have = have,
			items = ns.Data.BANDAGES,
			upto = aid, -- a bandage counts by the First Aid it needs, not by level
		})
	end
	local pieces = ns.WornPieces()
	if pieces[1] then
		local at = ns.RepairAt()
		Add({
			key = "repair",
			kind = "repair",
			label = "Repairs",
			icon = ItemIcon(HAMMER_ITEM) or ns.ICON,
			have = pieces[1].pct,
			need = at,
			pieces = pieces,
			min = ns.REPAIR_STEPS[1],
			max = ns.REPAIR_STEPS[#ns.REPAIR_STEPS],
		})
	end
	local added = {}
	for id in pairs(mine.custom) do
		added[#added + 1] = { id = id, name = ns.ItemName(id) }
	end
	table.sort(added, function(a, b)
		return a.name < b.name
	end)
	for _, a in ipairs(added) do
		Add({ key = "c:" .. a.id, kind = "custom", label = a.name, item = a.id, icon = ItemIcon(a.id) or ns.ICON, have = Count(a.id), items = { [a.id] = 0 } })
	end
	return out
end

-- What counts for a line in your bags, most first: { { id, n }, ... }.
function ns.InBags(line)
	local out = {}
	for id, need in pairs(line.items or {}) do
		if (tonumber(need) or 0) <= (line.upto or Level()) then
			local n = Count(id)
			if n > 0 then
				out[#out + 1] = { id = id, n = n }
			end
		end
	end
	table.sort(out, function(a, b)
		if a.n ~= b.n then
			return a.n > b.n
		end
		return a.id < b.id
	end)
	return out
end
-- Whether a line wants more: fewer than wanted. Ammo is short only once a whole stack is missing (half
-- of it when it wants just one stack), so a quiver a few shots from full does not warn.
function ns.IsShort(line)
	if line.free then
		return false
	end
	if line.kind == "ammo" then
		return line.have <= line.need - math.min(ns.AMMO_STACK, line.need / 2)
	end
	return line.have < line.need
end

-- The lines that are on and short.
function ns.Short(lines)
	local out = {}
	for _, line in ipairs(lines or ns.Lines()) do
		if not line.off and ns.IsShort(line) then
			out[#out + 1] = line
		end
	end
	return out
end

-- Whole stacks to buy for a short ammo line: what still fits, at least one.
function ns.AmmoStacks(line)
	return math.max(1, math.floor((line.need - line.have) / ns.AMMO_STACK))
end

-- What the window and the chat list show for a line's count: "3 / 20"; "32% / 50%" for repairs (your
-- most worn piece, Repair Below).
function ns.CountText(line, sep)
	if line.free then
		return "not needed"
	end
	if line.kind == "repair" then
		return line.have .. "%" .. sep .. line.need .. "%"
	end
	return line.have .. sep .. line.need
end

-- "Ankh", or "Water (3 of 20)" when you want more than one; "Repairs (gear at 32%)".
function ns.Entry(line)
	if line.kind == "repair" then
		return ("%s (gear at %d%%)"):format(line.label, line.have)
	end
	if line.need > 1 then
		return ("%s (%d of %d)"):format(line.label, line.have, line.need)
	end
	return line.label
end

-- -------------------------------------------------------------------- the card

local card

local function SavePosition(f)
	local point, _, _, x, y = f:GetPoint(1)
	if type(point) == "string" and type(x) == "number" and type(y) == "number" then
		ns.db.pos = { point, math.floor(x + 0.5), math.floor(y + 0.5) }
	end
end

local function Place(f)
	f:ClearAllPoints()
	local p = ns.db.pos
	if type(p) == "table" and type(p[1]) == "string" then
		f:SetPoint(p[1], UIParent, p[1], tonumber(p[2]) or 0, tonumber(p[3]) or 0)
	else
		f:SetPoint("BOTTOM", UIParent, "BOTTOM", 0, 320)
	end
end

local function Group(f)
	if type(f.CreateAnimationGroup) ~= "function" then
		return nil
	end
	local ok, ag = pcall(f.CreateAnimationGroup, f)
	if ok and type(ag) == "table" and type(ag.CreateAnimation) == "function" then
		return ag
	end
	return nil
end

local function Fade(ag, from, to, duration, order)
	local ok, a = pcall(ag.CreateAnimation, ag, "Alpha")
	if ok and type(a) == "table" then
		a:SetFromAlpha(from)
		a:SetToAlpha(to)
		a:SetDuration(duration)
		a:SetOrder(order)
		return a
	end
	return nil
end

-- Rises into view, holds, fades; a shorter fade after the mouse leaves it. It starts RISE pixels low (unseen) and
-- ends where the player put it, so a mouse over it, which stops the animation, no longer drops it by the rise (0.69.0).
local RISE = 10
local function Slide(ag, y, duration, order)
	local ok, a = pcall(ag.CreateAnimation, ag, "Translation")
	if ok and type(a) == "table" then
		a:SetOffset(0, y)
		a:SetDuration(duration)
		a:SetOrder(order)
		return a
	end
	return nil
end

local function BuildAnimations(f)
	local life = Group(f)
	if life then
		Fade(life, 0, 0, ns.FADE_IN_AFTER, 1)
		local low = Slide(life, -RISE, ns.FADE_IN_AFTER, 1)
		local fadeIn = Fade(life, 0, 1, 0.4, 2)
		if fadeIn then
			fadeIn:SetSmoothing("OUT")
		end
		local rise = low and Slide(life, RISE, 0.4, 2)
		if rise then
			rise:SetSmoothing("OUT")
		end
		Fade(life, 1, 1, ns.HOLD, 3)
		Fade(life, 1, 0, 1.2, 4)
		life:SetScript("OnFinished", function()
			f:Hide()
		end)
	end
	local linger = Group(f)
	if linger then
		Fade(linger, 1, 1, 3, 1)
		Fade(linger, 1, 0, 1, 2)
		linger:SetScript("OnFinished", function()
			f:Hide()
		end)
	end
	f.life, f.linger = life, linger
end

local function Stop(ag)
	if ag then
		pcall(ag.Stop, ag)
	end
end

local function Card()
	if card then
		return card
	end
	local UI = root.UI
	local f = CreateFrame("Button", nil, UIParent)
	f:SetSize(320, 56)
	f:SetFrameStrata("HIGH")
	f:SetClampedToScreen(true)
	Place(f)
	f.bg = f:CreateTexture(nil, "BACKGROUND")
	f.bg:SetAllPoints()
	f.bg:SetColorTexture(0.05, 0.05, 0.07, 0.9)
	f.edge = f:CreateTexture(nil, "BORDER")
	f.edge:SetPoint("TOPLEFT")
	f.edge:SetPoint("TOPRIGHT")
	f.edge:SetHeight(2)
	f.edge:SetColorTexture(1, 0.6, 0.25, 0.9)
	f.glow = f:CreateTexture(nil, "BORDER")
	f.glow:SetSize(70, 70)
	f.glow:SetAtlas(UI.ATLAS.glow)
	f.glow:SetBlendMode("ADD")
	f.glow:SetVertexColor(1, 0.55, 0.25)
	f.icon = f:CreateTexture(nil, "ARTWORK")
	f.icon:SetSize(36, 36)
	f.icon:SetPoint("LEFT", 12, 0)
	f.glow:SetPoint("CENTER", f.icon, "CENTER")
	f.pulse = UI.Pulse(f.glow, 0.1, 0.55, 1.4)
	f.title = UI.Text(f, "GameFontNormal")
	f.title:SetPoint("TOPLEFT", f.icon, "TOPRIGHT", 10, -2)
	f.cells = {} -- the entries under the title: { icon, text } each (ns.LayEntries)
	f.more = UI.Text(f, "GameFontHighlightSmall")
	f.more:SetWordWrap(false)
	BuildAnimations(f)
	f:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	f:SetScript("OnClick", function(_, button)
		root.Answer(ns, "card", function()
			ns.HideCard()
			if button == "RightButton" and ns.OnOpen then
				ns.OnOpen()
			end
		end)
	end)
	f:SetMovable(true)
	f:RegisterForDrag("LeftButton")
	f:SetScript("OnDragStart", function(self)
		if IsShiftKeyDown() then
			self:StartMoving()
		end
	end)
	f:SetScript("OnDragStop", function(self)
		self:StopMovingOrSizing()
		root.Try(ns, "card", SavePosition, self)
	end)
	f:SetScript("OnEnter", function(self)
		Stop(self.life)
		Stop(self.linger)
		if GameTooltip then
			GameTooltip:SetOwner(self, "ANCHOR_TOP")
			GameTooltip:SetText(self.title:GetText() or ns.title, 1, 0.82, 0)
			for _, text in ipairs(self.all or {}) do
				GameTooltip:AddLine(text, 1, 1, 1, true)
			end
			GameTooltip:AddLine("Click: hide it.  Right-click: what it checks.  Shift-drag: move it.", 0.7, 0.7, 0.7, true)
			GameTooltip:Show()
		end
	end)
	f:SetScript("OnLeave", function(self)
		if GameTooltip then
			GameTooltip:Hide()
		end
		if self:IsShown() and self.linger then
			pcall(self.linger.Play, self.linger)
		end
	end)
	f:HookScript("OnShow", function(self)
		pcall(self.pulse.Start)
	end)
	f:HookScript("OnHide", function(self)
		pcall(self.pulse.Stop)
	end)
	f:Hide()
	card = f
	return f
end

-- An entry's icon is a texture of its own, its words centered beside it. Until 0.68.2 the icon was written into the
-- text (|T...|t) and sat low at every size (owner: "the smaller icon is too low", 2026-12-20; "off center and it bugs
-- me", 12-21; "why is this icon so hard to line up with the text?", 12-22). It sat about 10 pixels low, the height the
-- card rises (BuildAnimations): the client looks to move the words of a rising frame and leave an icon inside them behind.
local CELL_ICON, CELL_GAP, CELL_PAD, CARD_MAX = 14, 4, 12, 560
local CELLS_AT = 58 -- where the entries start: the card's icon (12 + 36) and the gap after it

local function Cell(f, i)
	local c = f.cells[i]
	if not c then
		c = { icon = f:CreateTexture(nil, "ARTWORK"), text = root.UI.Text(f, "GameFontHighlightSmall") }
		c.icon:SetSize(CELL_ICON, CELL_ICON)
		c.text:SetPoint("LEFT", c.icon, "RIGHT", CELL_GAP, 0)
		c.text:SetWordWrap(false)
		if i == 1 then
			c.icon:SetPoint("BOTTOMLEFT", f.icon, "BOTTOMRIGHT", 10, 2)
		else
			c.icon:SetPoint("LEFT", f.cells[i - 1].text, "RIGHT", CELL_PAD, 0)
		end
		f.cells[i] = c
	end
	return c
end

local function Width(fs)
	local w = fs.GetStringWidth and fs:GetStringWidth()
	return type(w) == "number" and w or 0
end

-- Lays up to SHOWN entries on the card, as many as fit CARD_MAX (one at least, cut short if it must be), then "and N
-- more". Returns the width they take.
function ns.LayEntries(f, entries)
	local room, used, shown = CARD_MAX - CELLS_AT - CELL_PAD, 0, 0
	for i = 1, math.min(#entries, ns.SHOWN) do
		local e, c = entries[i], Cell(f, i)
		root.UI.SetIcon(c.icon, e.icon)
		c.text:SetWidth(0)
		c.text:SetText(e.text)
		local w = Width(c.text)
		if i == 1 and w > room - CELL_ICON - CELL_GAP then
			w = room - CELL_ICON - CELL_GAP
			c.text:SetWidth(w)
		end
		local take = (i > 1 and CELL_PAD or 0) + CELL_ICON + CELL_GAP + w
		-- What is not on the card yet needs room for "and N more" too.
		local rest = 0
		if i < #entries then
			f.more:SetText("and " .. (#entries - i) .. " more")
			rest = CELL_PAD + Width(f.more)
		end
		if i > 1 and used + take + rest > room then
			break
		end
		used, shown = used + take, i
	end
	for i, c in ipairs(f.cells) do
		c.icon:SetShown(i <= shown)
		c.text:SetShown(i <= shown)
	end
	local left = #entries - shown
	f.more:SetShown(left > 0)
	if left > 0 then
		f.more:SetText(GREY .. "and " .. left .. " more|r")
		f.more:ClearAllPoints()
		f.more:SetPoint("LEFT", f.cells[shown].text, "RIGHT", CELL_PAD, 0)
		used = used + CELL_PAD + Width(f.more)
	end
	return used
end

local SOUND = { chime = "chime", page = "page" }

-- Shows the card: a title and entries { icon, text }.
function ns.ShowCard(title, entries)
	local f = Card()
	f.title:SetText(title)
	local w = ns.LayEntries(f, entries)
	f.all = {}
	for _, e in ipairs(entries) do
		f.all[#f.all + 1] = root.UI.InlineIcon(e.icon, 0) .. " " .. e.text
	end
	root.UI.SetIcon(f.icon, entries[1] and entries[1].icon or ns.ICON)
	f:SetWidth(math.min(math.max(CELLS_AT + w + CELL_PAD, 260), CARD_MAX))
	Stop(f.linger)
	f:Show()
	if f.life then
		pcall(f.life.Restart, f.life)
	end
	if SOUND[ns.db.sound] then
		root.UI.Sound(SOUND[ns.db.sound])
	end
	if ns.db.chat then
		local words = {}
		for _, e in ipairs(entries) do
			words[#words + 1] = e.text
		end
		ns:Print(title .. " " .. table.concat(words, ", "))
	end
	return f
end

function ns.HideCard()
	if card then
		Stop(card.life)
		Stop(card.linger)
		card:Hide()
	end
end

function ns.CardFrame()
	return card
end

-- -------------------------------------------------------------------- warnings

ns.TITLES = {
	leave = "Leaving town short on:",
	fly = "Flying out short on:",
	vendor = "This vendor sells what you are short on:",
	repair = "This vendor repairs:",
	test = "Supplies Check: you are short on",
}

local last = { at = nil, keys = {} } -- this session's last warning

local function Entries(lines)
	local out = {}
	for _, line in ipairs(lines) do
		out[#out + 1] = { icon = line.icon, text = ns.Entry(line) }
	end
	return out
end

-- Whether these short lines may warn now: always after QUIET, else only for something new.
local function Fresh(short, now)
	if not last.at or not now or now - last.at >= ns.QUIET then
		return true
	end
	for _, line in ipairs(short) do
		if not last.keys[line.key] then
			return true
		end
	end
	return false
end

-- Forgets the last warning, as a reload does (tests).
function ns.ResetSession()
	last = { at = nil, keys = {} }
end

-- Warns for "leave" or "fly" when something is short. Returns true, or false and why not.
function ns.Warn(reason)
	if not ns.enabled then
		return false, "off"
	end
	if Dead() then
		return false, "dead"
	end
	local short = ns.Short()
	if #short == 0 then
		return false, "stocked"
	end
	local now = Now()
	if not Fresh(short, now) then
		return false, "wait"
	end
	last.at, last.keys = now, {}
	for _, line in ipairs(short) do
		last.keys[line.key] = true
	end
	ns.ShowCard(ns.TITLES[reason] or ns.TITLES.leave, Entries(short))
	return true
end

-- -------------------------------------------------------------------- vendors

local visit = nil -- while a vendor is open: { [line key] = true } for what its card named

-- The vendor's items: { [id] = true }, or nil while the list is empty (not loaded yet).
function ns.VendorItems()
	local n = Plain(Call(GetMerchantNumItems), "number")
	if not n or n <= 0 then
		return nil
	end
	local out = {}
	for i = 1, n do
		local id = Plain(Call(GetMerchantItemID, i), "number")
		if id then
			out[id] = true
		end
	end
	return next(out) and out or nil
end

-- What this vendor sells for a line: the item id, or nil. The line's own item first, then the
-- highest-level item that counts for it.
local function Fix(line, sells, level)
	if line.item and sells[line.item] and (line.kind == "reagent" or line.kind == "custom") then
		return line.item
	end
	local items = line.items
	local best, bestLevel
	for id in pairs(sells) do
		local need = items and items[id]
		if need and need <= (line.upto or level) and (not best or need > bestLevel or (need == bestLevel and id < best)) then
			best, bestLevel = id, need
		end
	end
	return best
end

-- At an open vendor: a card for each short line it can fix that its card has not named yet this
-- visit. Returns true when it showed one.
function ns.CheckVendor()
	if not ns.enabled or not ns.db.vendors or not visit then
		return false
	end
	local sells = ns.VendorItems()
	if not sells then
		if not MerchantRepairs() then
			return false -- not loaded yet: MERCHANT_UPDATE asks again
		end
		sells = {} -- it repairs: say so now, whether or not it sells anything
	end
	local level, found, new, repairOnly = Level(), {}, false, true
	for _, line in ipairs(ns.Short()) do
		local id = line.kind ~= "repair" and Fix(line, sells, level) or nil
		if line.kind == "repair" and MerchantRepairs() then
			found[#found + 1] = { icon = line.icon, text = "Repair here " .. GREY .. ("(gear at %d%%)"):format(line.have) .. "|r" }
			new = new or not visit[line.key]
			visit[line.key] = true
		end
		repairOnly = repairOnly and not id
		if id then
			local name = ns.ItemName(id)
			local text = (line.kind == "reagent" or line.kind == "custom") and ns.Entry(line) or (name .. " " .. GREY .. "(" .. ns.Entry(line) .. ")|r")
			if line.kind == "ammo" then
				local stacks = ns.AmmoStacks(line)
				text = ("%s: %d %s %s(%s)|r"):format(name, stacks, stacks == 1 and "stack" or "stacks", GREY, ns.Entry(line))
			end
			found[#found + 1] = { icon = ItemIcon(id) or line.icon, text = text }
			new = new or not visit[line.key]
			visit[line.key] = true
		end
	end
	if not new then
		return false
	end
	ns.ShowCard(repairOnly and ns.TITLES.repair or ns.TITLES.vendor, found)
	return true
end

-- -------------------------------------------------------------------- events

local resting -- the rest state last seen: true, false or nil (not known)
local loading = false -- between PLAYER_LEAVING_WORLD and PLAYER_ENTERING_WORLD

local function OnWorld()
	loading = false
	resting = Resting()
	visit = nil
end

local function OnLeavingWorld()
	loading = true
end

local function OnRestChanged()
	local now = Resting()
	if resting == true and now == false and ns.db.leaving and not loading and not OnTaxi() then
		ns.Warn("leave")
	end
	if now ~= nil then
		resting = now
	end
end

local function OnFlightMap()
	if ns.db.flying then
		ns.Warn("fly")
	end
end

local function OnVendorOpen()
	visit = {}
	ns.CheckVendor()
end

local function OnVendorUpdate()
	if visit then
		ns.CheckVendor()
	end
end

local function OnVendorClosed()
	visit = nil
end

-- -------------------------------------------------------------------- the feature

ns.title = "Supplies Check"
ns.description = "As you walk out of a town or an inn's rest area, and as a flight map opens, a small card names "
	.. "what your bags are short of: the reagents your spells use (Ankh, Fish Oil, Soul Shards and the like), arrows "
	.. "or bullets for your bow or gun, poisons, pet food, bandages, water on a class with mana, buff food, gear that needs "
	.. "repairs, and any item you add. Each shows only where it applies. At a vendor that sells one of them, it says which. "
	.. "A Spirit Healer's tooltip says what resurrecting there adds to your repair bill. "
	.. "These settings are for every character; untick a line in the window to stop it on one. It never buys or uses "
	.. "anything for you."
ns.icon = ns.ICON
ns.blurb = "Warns before you leave town without reagents, ammo, food or repairs"
ns.options = {
	{
		key = "leaving",
		type = "toggle",
		label = "When You Leave Town",
		tooltip = "Warns as you walk out of a town or an inn's rest area (where rested experience starts and stops).",
		default = true,
	},
	{
		key = "flying",
		type = "toggle",
		label = "At Flight Masters",
		tooltip = "Warns as a flight map opens, before you fly out.",
		default = true,
	},
	{
		key = "vendors",
		type = "toggle",
		label = "At Vendors",
		tooltip = "When a vendor you talk to sells something you are short on, the card says which.",
		default = true,
	},
	{
		key = "reagents",
		type = "toggle",
		label = "Class Reagents",
		tooltip = "Checks the reagents of the spells you know: Ankh for Reincarnation, Fish Oil for Water Walking, "
			.. "Soul Shards, Symbols, Runes, Candles, Powders and Seeds.",
		default = true,
	},
	{
		key = "ammo",
		type = "toggle",
		label = "Ammo",
		tooltip = "With a bow, crossbow or gun in your ranged slot, checks its arrows or bullets at your level: enough to "
			.. "fill the quivers and ammo pouches you wear (200 a slot), else one stack. It warns once a whole stack is missing "
			.. "(half of it when it wants one stack).",
		default = true,
	},
	{
		key = "poisons",
		type = "toggle",
		label = "Poisons",
		tooltip = "On a rogue who has learned Poisons, checks for poisons you can use at your level. Wants 10 at first.",
		default = true,
	},
	{
		key = "petFood",
		type = "toggle",
		label = "Pet Food",
		tooltip = "On a hunter with a pet, checks for food your pet eats (its diet, read while the pet is out) that you can "
			.. "use at your level. Wants 10 at first.",
		default = true,
	},
	{
		key = "water",
		type = "toggle",
		label = "Water",
		tooltip = "Checks for a drink you can use at your level, on a class with mana.",
		default = true,
	},
	{
		key = "buffFood",
		type = "toggle",
		label = "Buff Food",
		tooltip = "Checks for food that gives a Well Fed buff at your level.",
		default = true,
	},
	{
		key = "food",
		type = "toggle",
		label = "Food",
		tooltip = "Checks for any food you can eat at your level.",
		default = false,
	},
	{
		key = "bandages",
		type = "toggle",
		label = "Bandages",
		tooltip = "Once you have learned First Aid, checks for bandages your First Aid can use (not the battleground ones). "
			.. "Wants 5 at first.",
		default = true,
	},
	{
		key = "repair",
		type = "toggle",
		label = "Repairs",
		tooltip = "Warns when a piece of gear you wear is worn below Repair Below, and says so at a vendor that repairs.",
		default = true,
	},
	{
		key = "repairAt",
		type = "choice",
		label = "Repair Below",
		tooltip = "How worn a piece of gear you wear may get before Repairs warns.",
		default = "50",
		choices = {
			{ value = "25", label = "25%" },
			{ value = "50", label = "50%" },
			{ value = "75", label = "75%" },
		},
	},
	{
		key = "spirit",
		type = "toggle",
		label = "Spirit Healer Cost",
		tooltip = "Adds to the Spirit Healer's tooltip, and says in chat as you ask it to resurrect you, what that adds to "
			.. "your repair bill: everything you wear and carry loses 25% durability (an item at 10% loses only what it has "
			.. "left). Full price, before a vendor's reputation discount. Free below level 10.",
		default = true,
	},
	{
		key = "sound",
		type = "choice",
		label = "Sound",
		tooltip = "What plays as the card shows.",
		default = "chime",
		choices = {
			{ value = "chime", label = "Soft Chime" },
			{ value = "page", label = "Page Turn" },
			{ value = "none", label = "None" },
		},
	},
	{
		key = "chat",
		type = "toggle",
		label = "Also Say It In Chat",
		tooltip = "Prints the warning in chat as well as on the card.",
		default = false,
	},
}
ns.slash = { "/kwsupplies", "/suppliescheck" }
ns.actions = {
	{
		label = "Show A Test Warning",
		tooltip = "Shows the card now with what you are short on. Shift-drag it to move it.",
		fn = function()
			ns.Test()
		end,
	},
}

function ns.Test()
	local short = ns.Short()
	if #short > 0 then
		ns.ShowCard(ns.TITLES.test, Entries(short))
		return
	end
	local entries = Entries(ns.Lines())
	for _, e in ipairs(entries) do
		e.text = GREEN .. e.text .. "|r"
	end
	ns.ShowCard("Supplies Check: nothing is short", entries)
end

local function Names(lines, most)
	local out = {}
	for i = 1, math.min(#lines, most) do
		out[#out + 1] = ns.Entry(lines[i])
	end
	local s = table.concat(out, ", ")
	if #lines > most then
		s = s .. " and " .. (#lines - most) .. " more"
	end
	return s
end

function ns.HubStatus()
	local lines = ns.Lines()
	local short = ns.Short(lines)
	if #short > 0 then
		return RED .. "Short on:|r " .. Names(short, 3)
	end
	if #lines == 0 then
		return GREY .. "Nothing to check on this character|r"
	end
	return GREEN .. "Stocked|r " .. GREY .. "(" .. #lines .. (#lines == 1 and " thing" or " things") .. " checked)|r"
end

-- An item id from a link, "item:123" or a bare number in text.
function ns.ParseItem(text)
	text = tostring(text or "")
	local id = text:match("item:(%d+)") or text:match("^%s*(%d+)")
	return tonumber(id)
end

local function Help()
	local c = ns.slash[1]
	ns:Print(
		c
			.. " opens the window; "
			.. c
			.. " list says in chat what is checked and what you are short on; "
			.. c
			.. " add <item> [count] watches an item (shift-click it into the line); "
			.. c
			.. " remove <item>; "
			.. c
			.. " test; "
			.. c
			.. " options."
	)
end

-- In chat: the hub line, then every line with what you have and want.
local function List()
	ns:Print(ns.HubStatus())
	for _, line in ipairs(ns.Lines(true)) do
		local color = line.off and GREY or (ns.IsShort(line) and RED or GREEN)
		local spells = line.spells and (" " .. GREY .. table.concat(line.spells, ", ") .. "|r") or ""
		print("  " .. root.UI.InlineIcon(line.icon, 14) .. " " .. color .. line.label .. " " .. ns.CountText(line, "/") .. "|r" .. (line.off and (GREY .. " (off)|r") or "") .. spells)
	end
end

function ns.OnSlash(msg)
	msg = strtrim(msg or "")
	local word, rest = msg:match("^(%S*)%s*(.-)$")
	word = (word or ""):lower()
	if word == "options" or word == "config" then
		root.OpenSettings(ns)
	elseif word == "test" then
		ns.Test()
	elseif word == "help" then
		Help()
	elseif word == "add" then
		local id = ns.ParseItem(rest)
		local after = rest:gsub("|c.-|r", ""):gsub("|H.-|h.-|h", "")
		local n = tonumber(after:match("(%d+)%s*$"))
		if rest:match("^%s*%d+%s*$") then
			n = nil -- a bare id, no count
		end
		if id and not ns.IsItem(id) then
			ns:Print(("there is no item %d. Shift-click the item into the line: %s add <item> [count]"):format(id, ns.slash[1]))
		elseif ns.AddItem(id, n) then
			ns:Print("watching " .. ns.ItemName(id) .. (n and n > 1 and (": wants " .. ns.Need("c:" .. id)) or "") .. ".")
			ns.RefreshWindow()
		else
			ns:Print("add what? " .. ns.slash[1] .. " add <shift-click an item> [count]")
		end
	elseif word == "remove" then
		local id = ns.ParseItem(rest)
		if ns.RemoveItem(id) then
			ns:Print("no longer watching " .. ns.ItemName(id) .. ".")
			ns.RefreshWindow()
		else
			ns:Print("that item is not on your list.")
		end
	elseif word == "list" or word == "status" then
		List()
	elseif word == "" and ns.OnOpen then
		ns.OnOpen()
	else
		Help()
	end
end

function ns.OnLoad()
	if not ns.abandonHooked and type(hooksecurefunc) == "function" then
		ns.abandonHooked = true
		-- The abandon popup calls one of these; hooks cannot be removed, so ForgetPet checks ns.enabled.
		if C_PetInfo and type(C_PetInfo.PetAbandon) == "function" then
			pcall(hooksecurefunc, C_PetInfo, "PetAbandon", ns.ForgetPet)
		end
		if type(PetAbandon) == "function" then
			pcall(hooksecurefunc, "PetAbandon", ns.ForgetPet)
		end
	end
	if not ns.forgetHooked then
		ns.forgetHooked = true
		root.OnForgetChar(function(key)
			if type(ns.db.chars) == "table" then
				ns.db.chars[key] = nil
			end
		end)
	end
end

function ns.OnEnable()
	-- Tooltip hooks cannot be removed: added once, they check ns.enabled each time.
	local kinds = TooltipDataProcessor and Enum and Enum.TooltipDataType
	if not ns.unitHooked and kinds and kinds.Unit then
		ns.unitHooked = true
		TooltipDataProcessor.AddTooltipPostCall(kinds.Unit, OnUnitTooltip)
	end
	loading = false
	resting = Resting()
	visit = nil
end

function ns.OnDisable()
	visit = nil
	ns.HideCard()
	if ns.CloseWindow then
		ns.CloseWindow()
	end
end

function ns.OnOptionChanged()
	ns.RefreshWindow()
end

-- RefreshWindow is Window.lua's; a no-op until it loads.
ns.RefreshWindow = ns.RefreshWindow or function() end

-- The core dispatcher runs these under root.Try, only while the feature is on.
ns:RegisterEvent("PLAYER_ENTERING_WORLD", OnWorld)
ns:RegisterEvent("PLAYER_LEAVING_WORLD", OnLeavingWorld)
ns:RegisterEvent("PLAYER_UPDATE_RESTING", OnRestChanged)
ns:RegisterEvent("TAXIMAP_OPENED", OnFlightMap)
ns:RegisterEvent("MERCHANT_SHOW", OnVendorOpen)
ns:RegisterEvent("MERCHANT_UPDATE", OnVendorUpdate)
ns:RegisterEvent("MERCHANT_CLOSED", OnVendorClosed)
ns:RegisterEvent("PLAYER_EQUIPMENT_CHANGED", function()
	ns.RefreshWindow() -- a bow for a gun, or a quiver put on: the ammo line changes
end)
ns:RegisterEvent("UNIT_PET", function(_, unit)
	if not Secret(unit) and unit == "player" then
		ns.Pet() -- a pet called: keep its diet for when it is not out
		ns.RefreshWindow()
	end
end)
ns:RegisterEvent("CONFIRM_XP_LOSS", OnSpiritPrompt)
ns:RegisterEvent("UPDATE_INVENTORY_DURABILITY", function()
	ns.RefreshWindow()
end)
ns:RegisterEvent("SKILL_LINES_CHANGED", function()
	ns.RefreshWindow() -- First Aid or Poisons learned
end)
ns:RegisterEvent("BAG_UPDATE_DELAYED", function()
	ns.RefreshWindow()
end)
