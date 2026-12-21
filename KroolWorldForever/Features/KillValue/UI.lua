local _, root = ...
local ns = root.Feature("killvalue")
local FKV = ns.FKV

local LINE_LABEL = "Kill value"
local Money, FmtQty = FKV.Money, FKV.FmtQty

local function Print(msg)
	ns:Print(msg)
end

local function Secret(v)
	return issecretvalue ~= nil and issecretvalue(v) and true or false
end

local SRC_TAG = { vendor = " (vendor)", quest = " (quest)", ah = " (AH)", contents = " (contents)" }
local OLD = "|cffff9955"

-- " (AH)", or " (AH, seen 5 days ago)" when the auction price is old.
local function SrcTag(c)
	if c.src == "ah" and root.AuctionStale(c.age) then
		return " (AH, " .. OLD .. root.SeenText(c.age) .. "|r)"
	end
	return SRC_TAG[c.src] or ""
end
local GATHER = { S = "skinning", H = "herbalism", M = "mining" }
local GATHER_TITLE = { S = "Skinning", H = "Herbalism", M = "Mining" }
local RANK_TAG = { [1] = " elite", [2] = " rare-elite", [3] = " BOSS", [4] = " rare" }

local function ItemName(id)
	local ok, name = pcall(C_Item.GetItemNameByID, id)
	if ok and name then
		return name
	end
	return "item:" .. id
end

-- A name, or nil after asking the server for it: Forever's own items (250000 and up) are not in the
-- client's cache until something asks (0.63.1; the line read "item:284086").
local function LoadedName(id)
	local ok, name = pcall(C_Item.GetItemNameByID, id)
	if ok and type(name) == "string" and name ~= "" and not Secret(name) then
		return name
	end
	if C_Item.RequestLoadItemDataByID then
		pcall(C_Item.RequestLoadItemDataByID, id)
	end
	return nil
end

-- Forever's new drops on a creature (Added.lua, from AllTheThings): named, not counted, no chance
-- known. Shown whatever else the tooltip shows (0.63.1): the 59 creatures classic never had, a
-- creature still being learned and one under Minimum Value had lost it.
local function AddedLine(tooltip, npcId, indent)
	local extra = ns.ADDED and ns.ADDED[npcId]
	if type(extra) ~= "string" then
		return
	end
	local list, loading = {}, 0
	for id in extra:gmatch("%d+") do
		id = tonumber(id)
		local name = LoadedName(id)
		if name then
			list[#list + 1] = root.UI.ItemIcon(id, 12) .. name
		else
			loading = loading + 1
		end
	end
	if loading > 0 then
		list[#list + 1] = ("%d more loading"):format(loading)
	end
	if #list > 0 then
		tooltip:AddLine((indent and "  " or "") .. "Forever adds " .. table.concat(list, ", ") .. " |cff888888(chance not known)|r", 0.7, 0.7, 0.7, true)
	end
end

-- -------------------------------------------------------------------- tooltip

local function TooltipUnit(tooltip)
	if tooltip.GetUnit then
		local ok, _, unit = pcall(tooltip.GetUnit, tooltip)
		if ok and type(unit) == "string" and not Secret(unit) then
			return unit
		end
	end
	return "mouseover"
end

-- A player's summon (an enemy warlock's Infernal, a Battle Chicken) has a creature id with loot
-- gold in the baseline, but drops nothing.
local function PlayerControlled(unit)
	if type(UnitPlayerControlled) ~= "function" then
		return false
	end
	local ok, yes = pcall(UnitPlayerControlled, unit)
	return ok and not Secret(yes) and yes == true
end

local function IsAttackable(unit)
	if PlayerControlled(unit) then
		return false
	end
	if FKV.cfg.friendly then
		return true
	end
	local ok, dead = pcall(UnitIsDead, unit)
	if ok and not Secret(dead) and dead then
		-- Corpses show (the dead cannot be attacked), except a friendly one: it is not yours to loot.
		local okF, friend = pcall(UnitIsFriend, "player", unit)
		return not (okF and not Secret(friend) and friend == true)
	end
	local ok2, can = pcall(UnitCanAttack, "player", unit)
	if ok2 and not Secret(can) then
		return can and true or false
	end
	return true
end

-- "skinning", "skinning (guess)" or "skinning (4 skins)": where the gathering value comes from.
local function GatherLabel(acc)
	local label = GATHER[acc.gather] or GATHER.S
	if acc.skinSrc == "guess" then
		return label .. " (guess)"
	elseif acc.skinSrc == "skins" then
		return label .. (" (%d %s)"):format(acc.skins, acc.skins == 1 and "corpse" or "corpses")
	end
	return label
end
FKV.GatherLabel = GatherLabel

-- The gathering line shows outside the total when you know the profession at too low a skill,
-- when the option shows it anyway, or (no total yet) when you can gather it.
local function GatherShown(acc, cfg)
	return (acc.skin or 0) > 0 and not acc.skinCounted and (acc.canGather == false or cfg.skin or (acc.learning and acc.canGather)) or false
end

local function AddGatherLine(tooltip, acc, cfg)
	if not GatherShown(acc, cfg) then
		return
	end
	local label = "  " .. GatherLabel(acc)
	if acc.canGather == false then
		label = label .. ", needs " .. acc.need -- the player knows it, at too low a skill
	end
	tooltip:AddDoubleLine(label, "+" .. Money(acc.skin), 0.6, 0.6, 0.6, 0.7, 0.7, 0.7)
end

local function AddLines(tooltip, data)
	local cfg = FKV.cfg
	if cfg.creatures == false then
		return
	end
	local npcId = FKV.ParseGUID(data and data.guid)
	local unit = TooltipUnit(tooltip)
	if not npcId or not IsAttackable(unit) then
		return
	end
	FKV.NoteUnit(npcId, unit) -- its kind and level, for the skinning guess
	local acc = FKV.Compute(npcId)
	if not acc then
		AddedLine(tooltip, npcId, false)
		return
	end
	local tag = "|cff888888(" .. FKV.SourceTag(acc) .. ")|r"
	if acc.learning then
		if (acc.kills or 0) == 0 and not GatherShown(acc, cfg) then
			AddedLine(tooltip, npcId, false)
			return -- known only by a skinning value it would not show
		end
		tooltip:AddDoubleLine(LINE_LABEL, tag, 0.2, 1, 0.6, 1, 1, 1)
		AddedLine(tooltip, npcId, true)
		AddGatherLine(tooltip, acc, cfg)
		return
	end
	-- A creature still learning has no total to compare, so it keeps its line (above): the line
	-- is what tells the player it is being learned.
	if type(acc.total) == "number" and acc.total < (cfg.minvalue or 0) * 100 then
		AddedLine(tooltip, npcId, false)
		return
	end
	if acc.known == 0 and acc.unknown > 0 and acc.gold <= 0 then
		tag = "|cff888888(no prices)|r"
	elseif acc.stale then
		tag = "|cff888888(" .. FKV.SourceTag(acc) .. ", " .. OLD .. "old prices|cff888888)|r"
	end
	tooltip:AddDoubleLine(LINE_LABEL, Money(acc.total) .. " " .. tag, 0.2, 1, 0.6, 1, 1, 1)
	if cfg.detail > 0 then
		if acc.gold > 0 then
			tooltip:AddDoubleLine("  coins", Money(acc.gold), 0.7, 0.7, 0.7, 0.8, 0.8, 0.8)
		end
		local n = 0
		for _, c in ipairs(acc.top) do
			if n >= cfg.detail or c.value < 1 then
				break
			end
			tooltip:AddDoubleLine(
				"  " .. root.UI.ItemIcon(c.id, 12) .. ItemName(c.id) .. " " .. FmtQty(c.qty) .. SrcTag(c),
				Money(c.value),
				0.7,
				0.7,
				0.7,
				0.8,
				0.8,
				0.8
			)
			n = n + 1
		end
		if acc.skinCounted then
			tooltip:AddDoubleLine("  " .. GatherLabel(acc), Money(acc.skin), 0.7, 0.7, 0.7, 0.8, 0.8, 0.8)
		end
		if acc.rare >= 100 then
			tooltip:AddDoubleLine(
				"  rare drops (<" .. (cfg.rare * 100) .. "%)",
				"+" .. Money(acc.rare),
				0.6,
				0.6,
				0.6,
				0.7,
				0.7,
				0.7
			)
		end
	end
	AddedLine(tooltip, npcId, true)
	AddGatherLine(tooltip, acc, cfg)
end

-- -------------------------------------------------------------------- node tooltip

local NODE_LABEL = { H = "Herb value", M = "Vein value", F = "Pool value", O = "Loot value" }
local NODE_WORD = { H = "herb", M = "vein", F = "pool", O = "loot" }
local OPEN_WORD = { M = "mines", F = "catches" }

local function Plain(v, kind)
	if Secret(v) or type(v) ~= kind then
		return nil
	end
	return v
end

-- Evidence for matching nodes by entry on every client: when a node is matched by its name, note
-- whether the tooltip data carried a GameObject GUID and its entry. ns.db.nodeProbe =
-- { named = matches, guid = of those with a GUID, entries = { [name] = entry } (capped) }.
local PROBE_NAMES = 40
local function ProbeNode(data, text)
	local db = ns.db
	if not db or Secret(text) or type(text) ~= "string" then
		return
	end
	local probe = type(db.nodeProbe) == "table" and db.nodeProbe or { named = 0, guid = 0, entries = {} }
	db.nodeProbe = probe
	probe.named = (probe.named or 0) + 1
	local entry = FKV.ParseObjectGUID(data.guid)
	if not entry then
		return
	end
	probe.guid = (probe.guid or 0) + 1
	probe.entries = type(probe.entries) == "table" and probe.entries or {}
	local known = probe.entries[text] ~= nil
	local count = 0
	for _ in pairs(probe.entries) do
		count = count + 1
	end
	if known or count < PROBE_NAMES then
		probe.entries[text] = entry
	end
end

-- The node a world tooltip shows: by the GUID's template entry when the data carries one (any
-- client language), else by the name on its first line.
local function NodeName(data)
	local byId = FKV.NodeById(FKV.ParseObjectGUID(data.guid))
	if byId then
		return byId
	end
	local lines = Plain(data.lines, "table")
	local first = lines and Plain(lines[1], "table")
	local text = first and Plain(first.leftText, "string")
	if not text then
		return nil
	end
	text = text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
	return strtrim(text)
end

-- "Vein value (~3 mines)": a vein or pool opens more than once, and the numbers count them all.
local function NodeLabel(acc)
	local word = OPEN_WORD[acc.kind]
	if word and acc.opens >= 1.5 then
		return ("%s (~%d %s)"):format(NODE_LABEL[acc.kind], math.floor(acc.opens + 0.5), word)
	end
	return NODE_LABEL[acc.kind]
end

-- "needs Mining 175", or nil when the player can gather it (or the skill is unknown).
local function NodeNeed(acc)
	if acc.canGather ~= false then
		return nil
	end
	local text = "needs " .. GATHER_TITLE[acc.kind] .. (acc.need > 1 and (" " .. acc.need) or "")
	if acc.skill and acc.skill > 0 then
		text = text .. ", you have " .. acc.skill
	end
	return text
end

local function AddNodeLines(tooltip, data)
	local cfg = FKV.cfg
	local name = cfg.nodes and NodeName(data)
	local acc = name and FKV.ComputeNode(name)
	if not acc then
		return
	end
	if not FKV.NodeById(FKV.ParseObjectGUID(data.guid)) then
		pcall(ProbeNode, data, name) -- matched by its name
	end
	local tag = "|cff888888(baseline)|r"
	if acc.known == 0 then
		tag = "|cff888888(no prices)|r"
	elseif acc.stale then
		tag = "|cff888888(baseline, " .. OLD .. "old prices|cff888888)|r"
	end
	tooltip:AddDoubleLine(NodeLabel(acc), Money(acc.total) .. " " .. tag, 0.2, 1, 0.6, 1, 1, 1)
	local n = 0
	for _, c in ipairs(acc.top) do
		if n >= cfg.detail or c.value < 1 then
			break
		end
		tooltip:AddDoubleLine(
			"  " .. root.UI.ItemIcon(c.id, 12) .. ItemName(c.id) .. " " .. FmtQty(c.qty) .. SrcTag(c),
			Money(c.value),
			0.7,
			0.7,
			0.7,
			0.8,
			0.8,
			0.8
		)
		n = n + 1
	end
	local need = NodeNeed(acc)
	if need then
		tooltip:AddLine("  " .. need, 1, 0.6, 0.33)
	end
end

local lastObject

-- Runs on every world object tooltip (Camp Guide's hook sees the same ones); any failure must
-- degrade to no line. Object names are not secret outside instances; inside, Plain drops them.
local function OnObjectTooltip(tooltip, data)
	if tooltip ~= GameTooltip or not (ns.enabled and ns.db) or not root.TipsShown() then
		return
	end
	if type(data) ~= "table" or data == lastObject then
		return -- the same tooltip data processed twice would repeat our lines
	end
	lastObject = data
	root.TryQuiet(ns, "node tooltip", AddNodeLines, tooltip, data)
end
ns.OnObjectTooltip = OnObjectTooltip -- test seam

-- -------------------------------------------------------------------- immunities (0.52.0)
-- Owner, 2026-12-16: "possible to show immunities on enemies in their tooltip? like with icons maybe?"
-- ns.IMMUNE (Immune.lua, from classic-db's creature masks) gives what each open-world creature is
-- immune to, a letter each. The line lists, each with the icon of a spell it stops, the ones the
-- player's class has a spell for ("immune" option "mine"), or every one ("all"). Each entry:
-- { name, the spell whose icon it shows, its color (schools) or nil, the classes that use it }.
local IMMUNITY = {
	p = { "Physical", 78, "ffffff00", "WARRIOR ROGUE HUNTER DRUID PALADIN SHAMAN" },
	h = { "Holy", 635, "ffffe680", "PALADIN PRIEST" },
	f = { "Fire", 133, "ffff8000", "MAGE WARLOCK SHAMAN HUNTER" },
	n = { "Nature", 403, "ff4dff4d", "SHAMAN DRUID HUNTER ROGUE" },
	o = { "Frost", 116, "ff80ffff", "MAGE SHAMAN" },
	s = { "Shadow", 686, "ff8080ff", "PRIEST WARLOCK" },
	a = { "Arcane", 5143, "ffff80ff", "MAGE DRUID HUNTER" },
	T = { "Stun", 853, nil, "WARRIOR ROGUE PALADIN DRUID HUNTER MAGE PRIEST" },
	F = { "Fear", 5782, nil, "WARRIOR PRIEST WARLOCK HUNTER" },
	R = { "Root", 339, nil, "DRUID HUNTER MAGE WARRIOR" },
	W = { "Slow", 1715, nil, "WARRIOR ROGUE MAGE HUNTER SHAMAN PRIEST WARLOCK" },
	Z = { "Freeze", 3355, nil, "MAGE HUNTER" },
	L = { "Sleep", 2637, nil, "DRUID HUNTER" },
	K = { "Incapacitate", 1776, nil, "ROGUE PALADIN" },
	X = { "Sap", 6770, nil, "ROGUE" },
	D = { "Disorient", 2094, nil, "ROGUE HUNTER" },
	P = { "Polymorph", 118, nil, "MAGE" },
	S = { "Silence", 15487, nil, "PRIEST WARLOCK ROGUE MAGE" },
	I = { "Interrupt", 1766, nil, "WARRIOR ROGUE MAGE SHAMAN DRUID" },
	A = { "Disarm", 676, nil, "WARRIOR ROGUE" },
	B = { "Bleed", 772, nil, "WARRIOR ROGUE DRUID" },
	Q = { "Poison", 2823, nil, "ROGUE HUNTER" }, -- 0.65.1: Deadly Poison's icon; poisons and Serpent Sting
	N = { "Banish", 710, nil, "WARLOCK" },
	H = { "Shackle", 9484, nil, "PRIEST" },
	U = { "Turn Undead", 2878, nil, "PALADIN" },
	O = { "Horror", 6789, nil, "WARLOCK" },
	C = { "Charm", 605, nil, "PRIEST WARLOCK" },
}
for _, e in pairs(IMMUNITY) do
	local set = {}
	for class in e[4]:gmatch("%u+") do
		set[class] = true
	end
	e[4] = set
end
FKV.IMMUNITY = IMMUNITY -- test seam

-- "|T<icon>:0|t " for a spell, from the game's own spell data (so never a missing texture); "" when
-- the game gives none. Kept per spell.
local icons = {}
local function SpellIcon(spell)
	local icon = icons[spell]
	if icon == nil then
		icon = false
		local get = C_Spell and C_Spell.GetSpellTexture
		if get then
			local ok, tex = pcall(get, spell)
			if ok and not Secret(tex) and (type(tex) == "number" or type(tex) == "string") then
				icon = "|T" .. tex .. ":0|t "
			end
		end
		icons[spell] = icon
	end
	return icon or ""
end

local function PlayerClass()
	local ok, _, class = pcall(UnitClass, "player")
	if ok and not Secret(class) and type(class) == "string" then
		return class
	end
	return nil
end

-- "[icon] Nature  [icon] Bleed": what creature npcId is immune to, every one with all, else the ones
-- class uses. nil when nothing is left.
function FKV.ImmuneText(npcId, class, all)
	local codes = ns.IMMUNE and ns.IMMUNE[npcId]
	if type(codes) ~= "string" then
		return nil
	end
	local parts = {}
	for code in codes:gmatch(".") do
		local e = IMMUNITY[code]
		if e and (all or (class and e[4][class])) then
			parts[#parts + 1] = SpellIcon(e[2]) .. (e[3] and ("|c" .. e[3] .. e[1] .. "|r") or e[1])
		end
	end
	if #parts == 0 then
		return nil
	end
	return table.concat(parts, "  ")
end

-- The line goes on creatures you can attack, alive, and not a player's pet or summon.
local function AddImmuneLine(tooltip, data)
	local mode = FKV.cfg.immune
	if mode == "off" then
		return
	end
	local npcId = FKV.ParseGUID(data and data.guid)
	if not npcId then
		return
	end
	local unit = TooltipUnit(tooltip)
	if PlayerControlled(unit) then
		return
	end
	local ok, can = pcall(UnitCanAttack, "player", unit)
	if not ok or Secret(can) or can ~= true then
		return
	end
	local text = FKV.ImmuneText(npcId, PlayerClass(), mode == "all")
	if text then
		tooltip:AddLine("|cffff8040Immune:|r " .. text, 1, 1, 1, true)
	end
end

local lastData

-- Runs on every unit tooltip; any failure must degrade to "no line", never an error popup.
-- Inside instances unit tooltip data is secret, so nothing is looked up there.
local function OnUnitTooltip(tooltip, data)
	if tooltip ~= GameTooltip or not (ns.enabled and ns.db) or not root.TipsShown() then
		return
	end
	if type(data) ~= "table" or data == lastData then
		return -- the same tooltip data processed twice would repeat our lines
	end
	local inInstance = IsInInstance()
	if Secret(inInstance) or inInstance then
		return
	end
	lastData = data
	root.TryQuiet(ns, "tooltip", AddLines, tooltip, data)
	root.TryQuiet(ns, "immunities", AddImmuneLine, tooltip, data)
end
ns.OnUnitTooltip = OnUnitTooltip -- test seam

-- -------------------------------------------------------------------- reports

local function Report(npcId, label)
	local ok, acc = root.Try(ns, "/fkv report", FKV.Compute, npcId)
	if not ok then
		return
	end
	if not acc then
		Print("no loot data for " .. label .. " (creature " .. npcId .. "), baseline or learned")
		return
	end
	local cfg = FKV.cfg
	if acc.learning then
		Print(("%s (creature %d): %s"):format(label, npcId, FKV.SourceTag(acc)))
		if acc.skin > 0 then
			local why = acc.canGather == false and (", needs " .. acc.need) or ""
			Print("  " .. GatherLabel(acc) .. why .. ": +" .. Money(acc.skin))
		end
		return
	end
	Print(
		label
			.. " (creature "
			.. npcId
			.. "): "
			.. Money(acc.total)
			.. " per kill "
			.. "|cff888888("
			.. FKV.SourceTag(acc)
			.. ")|r"
			.. (acc.lvl and (" [L" .. acc.lvl .. (RANK_TAG[acc.rank or 0] or "") .. ", " .. (acc.hp or "?") .. " hp]") or "")
	)
	if acc.gold > 0 then
		Print("  coins: " .. Money(acc.gold))
	end
	local n = 0
	for _, c in ipairs(acc.top) do
		if n >= 10 or c.value < 1 then
			break
		end
		Print("  " .. ItemName(c.id) .. " " .. FmtQty(c.qty) .. SrcTag(c) .. ": " .. Money(c.value))
		n = n + 1
	end
	if acc.rare > 0 then
		Print("  rare drops (<" .. (cfg.rare * 100) .. "%, not in total): +" .. Money(acc.rare))
		n = 0
		for _, c in ipairs(acc.raretop) do
			if n >= 5 or c.value < 1 then
				break
			end
			Print("    " .. ItemName(c.id) .. " " .. FmtQty(c.qty) .. SrcTag(c) .. ": " .. Money(c.value))
			n = n + 1
		end
	end
	if acc.skinCounted then
		Print("  " .. GatherLabel(acc) .. ", you can, in total: " .. Money(acc.skin))
	elseif acc.skin > 0 then
		local why = acc.canGather == false and ("needs " .. acc.need .. ", not in total") or "not in total"
		Print("  " .. GatherLabel(acc) .. ", " .. why .. ": +" .. Money(acc.skin))
	end
	if acc.unknown > 0 then
		Print("  " .. acc.unknown .. " drop(s) have no known price")
	end
	if acc.stale then
		Print(
			("  %sold prices|r: %s of this is priced from auctions last seen over %d days ago (up to %d). Scan the auction house."):format(
				OLD,
				Money(acc.staleValue),
				root.STALE_DAYS,
				acc.stale
			)
		)
	end
end

local function ReportNode(name)
	local ok, acc = root.Try(ns, "/fkv node", FKV.ComputeNode, name)
	if not ok or not acc then
		return
	end
	local per = NODE_WORD[acc.kind]
	local opens = OPEN_WORD[acc.kind] and acc.opens >= 1.5 and (", about %.1f %s"):format(acc.opens, OPEN_WORD[acc.kind]) or ""
	Print(("%s: %s per %s%s |cff888888(baseline)|r"):format(name, Money(acc.total), per, opens))
	local n = 0
	for _, c in ipairs(acc.top) do
		if n >= 10 or c.value < 1 then
			break
		end
		Print("  " .. ItemName(c.id) .. " " .. FmtQty(c.qty) .. SrcTag(c) .. ": " .. Money(c.value))
		n = n + 1
	end
	local need = NodeNeed(acc)
	if need then
		Print("  " .. need)
	elseif acc.kind ~= "F" and acc.need > 1 then
		Print("  needs " .. GATHER_TITLE[acc.kind] .. " " .. acc.need)
	end
	if acc.unknown > 0 then
		Print("  " .. acc.unknown .. " item(s) have no known price")
	end
	if acc.stale then
		Print(("  %sold prices|r: %s of this is priced from auctions last seen over %d days ago (up to %d). Scan the auction house."):format(
			OLD,
			Money(acc.staleValue),
			root.STALE_DAYS,
			acc.stale
		))
	end
end

local function Status()
	local D = ns.Data or {}
	local npcs, corpses = 0, 0
	for _, rec in pairs((ns.db and ns.db.learned) or {}) do
		npcs = npcs + 1
		corpses = corpses + (rec.n or 0)
	end
	local hasAH = root.HasAuctionator()
	Print(
		("baseline: %s creatures, %s items. Source: %s"):format(
			tostring(D.creatures or 0),
			tostring(D.items or 0),
			tostring(D.source or "none")
		)
	)
	Print(("learned: %d creatures, %d kills, %d of them with nothing to loot (learning %s)"):format(npcs, corpses, FKV.EmptyKills(), FKV.cfg.learn and "on" or "off"))
	local gNpcs, gCorpses = 0, 0
	for _, rec in pairs((ns.db and ns.db.skins) or {}) do
		gNpcs = gNpcs + 1
		gCorpses = gCorpses + (rec.n or 0)
	end
	Print(("gathered: %d creatures, %d corpses skinned, herbed or mined"):format(gNpcs, gCorpses))
	local N = ns.Nodes or {}
	Print(("nodes: %d herbs, %d veins, %d fishing pools, %d loot objects (skills from Forever build %s; tooltips %s)"):format(
		N.herbs or 0,
		N.veins or 0,
		N.pools or 0,
		N.objects or 0,
		tostring(N.build or "none"),
		FKV.cfg.nodes and "on" or "off"
	))
	Print("Auctionator prices: " .. (hasAH and (ns.auctionHooked and "available, refreshed after its scans" or "available") or "not installed (vendor prices only)"))
	FKV.RefreshSkills()
	local known = {}
	for _, kind in ipairs({ "S", "H", "M" }) do
		local skill = FKV.GatherSkill(kind)
		if skill and skill > 0 then
			known[#known + 1] = GATHER_TITLE[kind] .. " " .. skill
		end
	end
	if FKV.GatherSkill("S") == nil then
		Print("gathering: skill info unavailable")
	else
		Print("gathering: " .. (#known > 0 and table.concat(known, ", ") or "none (Skinning, Herbalism, Mining)"))
	end
end

-- -------------------------------------------------------------------- options
-- Declarative: the bundle's core builds the settings panel from this. The tooltip line's
-- on/off is the feature's own Enabled checkbox.

ns.title = "Kill Value"
ns.description = "Adds the expected gold per kill to creature tooltips: coins plus drop table times vendor or Auctionator prices. "
	.. "Herbs, mining veins, fishing pools and things you click to pick up, such as Un'Goro's power crystals, show what they yield the same way. "
	.. "Enemies also show what they are immune to (Nature, stun, bleed ...), with icons, for the spells your class has. "
	.. "The search box finds where an item drops and what a creature or boss drops (classic drop data plus the loot you have seen)."
ns.icon = "Interface\\Icons\\INV_Misc_Coin_02"
ns.blurb = "Gold per kill, herb, vein, pool and crystal"

-- The hub card: how much it has learned, and what feeds the numbers.
function ns.HubStatus()
	local npcs = 0
	for _ in pairs((ns.db and ns.db.learned) or {}) do
		npcs = npcs + 1
	end
	local parts = { ("%d creatures learned"):format(npcs) }
	local skin = FKV.GatherSkill("S")
	if skin and skin > 0 then
		parts[#parts + 1] = "Skinning " .. skin
	end
	if root.HasAuctionator() and FKV.cfg.ah then
		parts[#parts + 1] = "AH prices"
	end
	return "|cffaaaaaa" .. table.concat(parts, "  ·  ") .. "|r"
end
ns.options = {
	{ key = "learn", type = "toggle", label = "Learn From My Loot", tooltip = "Records what corpses drop, and what you skin, herb or mine from them, so new or rebalanced creatures get real numbers. Playing solo, your kills that leave nothing to loot count too.", default = FKV.DEFAULTS.learn },
	{ key = "vendor", type = "toggle", label = "Use Vendor Prices", tooltip = "Vendor sell price as fallback and floor.", default = FKV.DEFAULTS.vendor },
	{ key = "ah", type = "toggle", label = "Use Auctionator Prices", tooltip = "If Auctionator is installed, price drops from the auction house minus the cut.", default = FKV.DEFAULTS.ah },
	{ key = "gather", type = "toggle", label = "Add My Skinning To The Total", tooltip = "When you know Skinning (or Herbalism or Mining, for creatures gathered that way) with enough skill for the creature, its skinning value is part of the total.", default = FKV.DEFAULTS.gather },
	{ key = "skin", type = "toggle", label = "Show Skinning Value", tooltip = "Also shows the skinning value of creatures you cannot skin (not part of the total). A creature the 1.12 tables lack shows a guess from its kind (dragonkin, wolf, cat ...) at its level, marked (guess), until you have skinned it.", default = FKV.DEFAULTS.skin },
	{ key = "friendly", type = "toggle", label = "Show On Friendly Creatures", tooltip = "Also adds the line to creatures you cannot attack.", default = FKV.DEFAULTS.friendly },
	{ key = "nodes", type = "toggle", label = "Show On Herbs, Veins, Pools And Objects", tooltip = "Adds the expected value of a herb, mining vein, fishing pool or a thing anyone can click to pick up (Un'Goro's power crystals and dirt piles, supply crates) to its tooltip: everything it yields at vendor or Auctionator prices. A vein counts all its mines (2 to 4), a pool all its catches. Says so when your Herbalism or Mining is too low.", default = FKV.DEFAULTS.nodes },
	{ key = "creatures", type = "toggle", label = "Show On Creatures", tooltip = "Adds the kill value line to creature tooltips. Turn it off to keep the herb, vein, pool and object lines and the drop search without a line on every creature.", default = FKV.DEFAULTS.creatures },
	{ key = "minvalue", type = "range", label = "Minimum Value (Silver)", tooltip = "Leaves out the creature line when the estimated kill is worth less than this many silver (100 silver = 1 gold). 0 shows every creature. A creature still being learned has no total yet, so it keeps its line.", default = FKV.DEFAULTS.minvalue, min = 0, max = 200, step = 5 },
	{
		key = "immune",
		type = "choice",
		label = "Show Immunities",
		tooltip = "Adds what an enemy is immune to under its name, each with the icon of a spell it stops: a school (Nature, Fire, Frost ...) or an effect (stun, fear, root, slow, bleed ...). Ones My Class Uses leaves out what your class has no spell for. From Classic's creature data, so Forever may differ. In dungeons and raids the game hides which creature it is, so no line shows there.",
		default = FKV.DEFAULTS.immune,
		choices = { { value = "mine", label = "Ones My Class Uses" }, { value = "all", label = "All" }, { value = "off", label = "Off" } },
	},
	{ key = "hello", type = "toggle", label = "Login Message", tooltip = "Prints one line at login.", default = FKV.DEFAULTS.hello },
	{ key = "detail", type = "range", label = "Contributor Lines", tooltip = "Top drops listed under the total (0 = none).", default = FKV.DEFAULTS.detail, min = 0, max = 10, step = 1 },
	{ key = "cut", type = "range", label = "Auction House Cut %", tooltip = "Taken off Auctionator prices.", default = FKV.DEFAULTS.cut, min = 0, max = 100, step = 1 },
}

function ns.OnOptionChanged()
	FKV.ClearPriceCache() -- every option feeds the cached values
end

local TOGGLES = {
	learn = { "learn", "learning from loot" },
	vendor = { "vendor", "vendor price fallback/floor" },
	ah = { "ah", "Auctionator prices" },
	gather = { "gather", "your skinning in the total" },
	skin = { "skin", "skinning line for creatures you cannot skin" },
	friendly = { "friendly", "line on friendly creatures" },
	nodes = { "nodes", "herb, vein, pool and object values" },
	creatures = { "creatures", "line on creature tooltips" },
	hello = { "hello", "login message" },
}

local CONFIG_ORDER = { "detail", "cut", "rare", "minvalue", "learn", "vendor", "ah", "gather", "skin", "friendly", "nodes", "creatures", "hello" }
local CONFIG_HELP = {
	detail = "contributor lines under the total",
	cut = "auction house cut %",
	rare = "drops below this go to the rare line",
	learn = "record loot from corpses",
	vendor = "vendor price as fallback/floor",
	ah = "use Auctionator prices",
	gather = "your skinning in the total, when you can skin it",
	skin = "skinning line when you cannot (not in total)",
	friendly = "show on friendly creatures",
	nodes = "value on herb, vein, pool and object tooltips",
	creatures = "value line on creature tooltips",
	minvalue = "silver: no creature line below this total",
	hello = "login message",
}

local function TargetNpc()
	local ok, guid = pcall(UnitGUID, "target")
	if not ok or Secret(guid) or guid == nil then
		return nil
	end
	return FKV.ParseGUID(guid)
end

local function Help()
	Print("commands:")
	Print("  /fkv                    breakdown for your target")
	Print("  /fkv id <npcId>         breakdown for any creature")
	Print("  /fkv node <name>        value of a herb, vein, fishing pool or loot object (Copper Vein)")
	Print("  /fkv search <text>      where an item drops, what a creature or boss drops, a zone's bosses")
	Print("  /fkv status | config | options | reset [learned] | help")
	Print("  /fkv detail <0-10> | cut <pct> | rare <pct>")
	Print("  /fkv learn | vendor | ah | gather | skin | friendly | nodes | hello    (on/off switches)")
	Print(root.ID.standalone and "  turn the whole feature on or off in Options > AddOns > " .. root.ID.title or "  turn the whole feature on or off with /kw killvalue on|off")
end

-- Through the settings panel's own objects, so an open panel and OnOptionChanged stay in sync.
local function Set(key, value)
	root.SetOption(ns, key, value)
end

function ns.OnSlash(msg)
	msg = strtrim(msg or ""):lower()
	local cmd, arg = msg:match("^(%S*)%s*(.*)$")
	local cfg = FKV.cfg
	if not ns.db then
		Print("not loaded yet")
	elseif cmd == "search" or cmd == "find" then
		root.OpenSearch(arg) -- the hub's box in the bundle, a window of its own in the standalone
	elseif TOGGLES[cmd] then
		local key = TOGGLES[cmd][1]
		Set(key, not cfg[key])
		Print(TOGGLES[cmd][2] .. " " .. (cfg[key] and "on" or "off"))
	elseif cmd == "detail" then
		local n = tonumber(arg)
		if n then
			Set("detail", math.max(0, math.min(10, math.floor(n))))
		elseif arg ~= "" then
			Print("usage: /fkv detail <0-10>")
		end
		Print("detail lines: " .. cfg.detail)
	elseif cmd == "cut" then
		local pct = tonumber(arg)
		if pct then
			Set("cut", math.max(0, math.min(100, pct)))
		elseif arg ~= "" then
			Print("usage: /fkv cut <0-100>")
		end
		Print("auction house cut: " .. cfg.cut .. "%")
	elseif cmd == "rare" then
		local pct = tonumber(arg)
		if pct then
			Set("rare", math.max(0, math.min(100, pct)) / 100)
		end
		Print("drops below " .. (cfg.rare * 100) .. "% are listed as rare, outside the total")
	elseif cmd == "status" then
		Status()
	elseif cmd == "config" then
		for _, k in ipairs(CONFIG_ORDER) do
			local v = cfg[k]
			if type(v) == "boolean" then
				v = v and "on" or "off"
			elseif k == "rare" then
				v = (cfg.rare * 100) .. "%"
			end
			Print(("  %-9s %-6s %s"):format(k, tostring(v), CONFIG_HELP[k] or ""))
		end
	elseif cmd == "options" then
		root.OpenSettings(ns)
	elseif cmd == "reset" then
		if arg == "learned" then
			ns.db.learned = {}
			ns.db.recent = {}
			ns.db.skins = {}
			ns.db.recentSkin = {}
			FKV.AttachDB(ns.db)
			Print("learned loot and gathering data erased")
		else
			for k, v in pairs(FKV.DEFAULTS) do
				Set(k, v)
			end
			Print("settings restored to defaults (/fkv reset learned erases learned loot)")
		end
	elseif cmd == "id" then
		local id = tonumber(arg)
		if id then
			Report(id, "creature")
		else
			Print("usage: /fkv id <npcId>")
		end
	elseif cmd == "node" then
		local name = FKV.FindNode(arg)
		if name then
			ReportNode(name)
		elseif arg == "" then
			Print("usage: /fkv node <name>, for example /fkv node copper vein")
		else
			Print("no herb, vein, fishing pool or loot object named '" .. arg .. "'")
		end
	elseif cmd == "help" then
		Help()
	elseif cmd == "" or cmd == "target" then
		local npcId = TargetNpc()
		if npcId then
			Report(npcId, UnitName("target") or "target")
		else
			Print("no creature targeted (or its id is unreadable here); /fkv help")
		end
	else
		Print("unknown command '" .. cmd .. "'; /fkv help")
	end
end
ns.Slash = ns.OnSlash -- test seam

ns.slash = { "/fkv", "/killvalue" }

-- -------------------------------------------------------------------- lifecycle

function ns.OnLoad()
	FKV.AttachDB(ns.db)
	-- New prices from a scan reach the next tooltip at once, not only when the auction house closes.
	ns.auctionHooked = root.OnAuctionPrices(function()
		FKV.ClearPriceCache()
	end)
end

-- The tooltip hook cannot be removed, so it is registered once and checks ns.enabled itself.
local hooked, greeted = false, false
function ns.OnEnable()
	if not hooked then
		hooked = true
		local kinds = Enum.TooltipDataType
		TooltipDataProcessor.AddTooltipPostCall(kinds.Unit, OnUnitTooltip)
		if kinds.Object then
			TooltipDataProcessor.AddTooltipPostCall(kinds.Object, OnObjectTooltip)
		end
	end
	if not greeted then
		greeted = true
		if ns.db and FKV.cfg.hello then
			Print("loaded. Hover a creature, herb or vein for its value; /fkv help for commands.")
		end
	end
	if (FKV.cleaned or 0) > 0 then
		Print(("removed skinning items from the learned loot of %d creatures (recorded as loot before 0.6.0)."):format(FKV.cleaned))
		FKV.cleaned = 0
	end
end

function ns.OnDisable()
	FKV.ClearPriceCache()
end

ns:RegisterEvent("LOOT_READY", function()
	root.Try(ns, "loot", FKV.CaptureLoot)
end)
ns:RegisterEvent("LOOT_OPENED", function()
	root.Try(ns, "loot", FKV.CaptureLoot)
end)
ns:RegisterEvent("PARTY_KILL", function(_, attacker, target)
	root.Try(ns, "kill", FKV.OnPartyKill, attacker, target)
end)
ns:RegisterEvent("GET_ITEM_INFO_RECEIVED", function(_, itemId)
	if not Secret(itemId) and itemId then -- the secret check first: testing a secret errors
		FKV.ItemLoaded(itemId)
		if ns.SearchItemLoaded then
			ns.SearchItemLoaded(itemId) -- Search.lua: a name its pages asked for
		end
	end
end)
ns:RegisterEvent("AUCTION_HOUSE_CLOSED", function()
	FKV.ClearPriceCache()
end)
ns:RegisterEvent("SKILL_LINES_CHANGED", function()
	FKV.RefreshSkills() -- a skill-up changes what you can skin; the new skill signature refreshes the caches
end)
