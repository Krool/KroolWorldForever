-- Supplies Check's client: Food Reminder's stubs (frames, animations, bags, sounds, the whole bundle
-- loads) plus the spellbook, the rest state, flights, the vendor's list and the cursor.

__include("food/stubs.lua")

Player.classFile = "SHAMAN"
Player.level = 55
function UnitClass()
	return "Shaman", Player.classFile
end

-- Spells known: Known[spellId] = true.
Known = {}
C_SpellBook = {
	IsSpellKnown = function(id)
		return Known[id] == true
	end,
}

RestingNow = true
function IsResting()
	return RestingNow
end
OnTaxiNow = false
function UnitOnTaxi()
	return OnTaxiNow
end

-- The open vendor's items, in order (item ids).
Merchant = {}
function GetMerchantNumItems()
	return #Merchant
end
function GetMerchantItemID(i)
	return Merchant[i]
end

-- The item on the cursor (an id) and how often it was put back.
Cursor = nil
Cleared = 0
function GetCursorInfo()
	if Cursor then
		return "item", Cursor, "|cffffffff|Hitem:" .. Cursor .. "::::::::|h[Item]|h|r"
	end
	return nil
end
function ClearCursor()
	Cursor = nil
	Cleared = Cleared + 1
end

ShiftDown = false
function IsShiftKeyDown()
	return ShiftDown
end
