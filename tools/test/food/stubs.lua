-- Food Reminder's client: the Quest Trash stubs (frames, animations, settings, the whole bundle
-- loads) plus the player's buffs, bags, combat, sounds and the kill experience chat strings.

__include("questtrash/stubs.lua")

function UnitFullName()
	return "Stone-God", "" -- Forever names are first and last; the realm is blank since 71037
end

InCombat = false
function InCombatLockdown()
	return InCombat
end
DeadOrGhost = false
function UnitIsDeadOrGhost()
	return DeadOrGhost
end
function IsShiftKeyDown()
	return false
end

-- time() is the real clock (the throttle); GetTime() the session clock (aura expiry).
Clock = 1000000
function time()
	return Clock
end
function GetTime()
	return 5000
end

-- Sounds played, in order.
Sounds = {}
SOUNDKIT = { UI_BNET_TOAST = 18019, IG_QUEST_LIST_OPEN = 875 }
function PlaySound(id)
	table.insert(Sounds, id)
end

function GameTooltip:SetText(text)
	self.lines = { text }
end

-- ---------------------------------------------------------------- buffs

-- Auras[spellId] = aura table; ByName[name] = aura table (the client's own name lookup).
-- AurasHidden: what C_Secrets.ShouldAurasBeSecret says (instances); a read then errors.
Auras = {}
ByName = {}
AurasHidden = false
AuraReads = 0
C_Secrets = {
	ShouldAurasBeSecret = function()
		return AurasHidden
	end,
}
C_UnitAuras = {
	GetPlayerAuraBySpellID = function(id)
		AuraReads = AuraReads + 1
		if AurasHidden then
			error("Auras cannot be accessed when secret while tainted")
		end
		return Auras[id]
	end,
	GetAuraDataBySpellName = function(unit, name, filter)
		AuraReads = AuraReads + 1
		if AurasHidden then
			error("Auras cannot be accessed when secret while tainted")
		end
		if unit == "player" and filter == "HELPFUL" then
			return ByName[name]
		end
		return nil
	end,
}
SpellNames = { [19705] = "Well Fed" }
C_Spell = {
	GetSpellName = function(id)
		return SpellNames[id]
	end,
}

-- ---------------------------------------------------------------- bags

BagCount = {} -- [itemID] = how many in the bags
FoodNames = {} -- [itemID] = the client's name; missing = not cached yet
C_Item.GetItemCount = function(id)
	return BagCount[id] or 0
end
C_Item.GetItemNameByID = function(id)
	return FoodNames[id]
end
C_Item.GetItemIconByID = function(id)
	return 130000 + (id % 1000)
end

-- ---------------------------------------------------------------- chat strings (enUS GlobalStrings, 71139)

COMBATLOG_XPGAIN_FIRSTPERSON = "%s dies, you gain %d experience."
COMBATLOG_XPGAIN_FIRSTPERSON_GROUP = "%s dies, you gain %d experience. (+%d group bonus)"
COMBATLOG_XPGAIN_FIRSTPERSON_RAID = "%s dies, you gain %d experience. (-%d raid penalty)"
COMBATLOG_XPGAIN_EXHAUSTION1 = "%s dies, you gain %d experience. (%s exp %s bonus)"
COMBATLOG_XPGAIN_EXHAUSTION1_GROUP = "%s dies, you gain %d experience. (%s exp %s bonus, +%d group bonus)"
COMBATLOG_XPGAIN_EXHAUSTION4 = "%s dies, you gain %d experience. (%s exp %s penalty)"
COMBATLOG_XPGAIN_FIRSTPERSON_UNNAMED = "You gain %d experience."
COMBATLOG_XPGAIN_QUEST = "You gain %d experience. (%s exp %s bonus)"
ERR_ZONE_EXPLORED_XP = "Discovered %s: %d experience gained"
