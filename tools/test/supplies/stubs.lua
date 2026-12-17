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

-- Ammo (0.56.0): what is worn (Worn[slot]: 18 the ranged slot, 20-23 the four bags), each item's
-- subclass (ItemSub; its class is questtrash's ItemClass) and a worn bag's slots (BagSlots[bag]).
Worn = {}
ItemSub = {}
BagSlots = {}
function GetInventoryItemID(_, slot)
	return Worn[slot]
end
local baseInstant = C_Item.GetItemInfoInstant
C_Item.GetItemInfoInstant = function(id)
	local a, b, c, d, e, class, sub = baseInstant(id)
	if a == nil then
		return nil
	end
	return a, b, c, d, e, class, ItemSub[id] or sub
end
C_Container.ContainerIDToInventoryID = function(bag)
	return 19 + bag
end
local baseSlots = C_Container.GetContainerNumSlots
C_Container.GetContainerNumSlots = function(bag)
	return BagSlots[bag] or baseSlots(bag)
end
