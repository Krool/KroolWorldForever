-- Immunities (0.66.0): the names and icons behind the immunity letters, shared by Kill Value's enemy
-- tooltips (Features/KillValue/Immune.lua) and Loot Browser's bosses and rares (the `imm` field in its
-- Data.lua). Both come from tools/killvalue-data/immunities.js (VMaNGOS's world database). Each entry:
-- { name, the spell whose icon it shows, its color (schools) or nil, the classes that use it }.
-- No game calls at file scope: icons are looked up when a line is built.

local _, root = ...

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
	M = { "Cast Slow", 1714, nil, "WARLOCK ROGUE" }, -- 0.66.0: Curse of Tongues, Mind-numbing Poison
	A = { "Disarm", 676, nil, "WARRIOR ROGUE" },
	G = { "Taunt", 355, nil, "WARRIOR DRUID" }, -- 0.66.0: Taunt, Growl
	B = { "Bleed", 772, nil, "WARRIOR ROGUE DRUID" },
	Q = { "Poison", 2823, nil, "ROGUE HUNTER" }, -- 0.65.1: Deadly Poison's icon; poisons and Serpent Sting
	V = { "Disease", 2944, nil, "PRIEST" }, -- 0.66.0: Devouring Plague
	Y = { "Curse", 702, nil, "WARLOCK" }, -- 0.66.0: Curse of Weakness (Forever names Curse of Agony a Bane)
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
root.IMMUNITY = IMMUNITY

local function Secret(v)
	return issecretvalue ~= nil and issecretvalue(v) and true or false
end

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

-- "[icon] Nature  [icon] Bleed" for the letters codes: every one with all, else the ones class uses.
-- nil when nothing is left.
function root.ImmuneText(codes, class, all)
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
