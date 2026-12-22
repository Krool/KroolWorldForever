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

-- Pet food, bandages and repairs (0.57.0): whether a pet is out (PetOut), its diet as the client names it
-- (PetDiet) and its name; each worn slot's durability (Durability[slot] = { current, max }); whether the
-- open vendor repairs (VendorRepairs). First Aid's and Poisons' ranks are questtrash's SkillRanks.
PetOut, PetDiet, PetName = false, {}, "Fang"
function UnitExists(unit)
	if unit == "pet" then
		return PetOut
	end
	return nil
end
function UnitName(unit)
	if unit == "pet" and PetOut then
		return PetName
	end
	return nil
end
C_PetInfo = {
	GetPetFoodTypes = function()
		return PetOut and PetDiet or {}
	end,
}
Durability = {}
function GetInventoryItemDurability(slot)
	local d = Durability[slot]
	if d then
		return d[1], d[2]
	end
	return nil
end
VendorRepairs = false
function CanMerchantRepair()
	return VendorRepairs
end

-- 0.58.0: the pet's level (PetLevel; nil reads as unknown), each worn slot's link (WornLink[slot]), what
-- Shift-click linked (Linked), and the tooltip's owner and two-sided lines.
PetLevel = nil
local playerLevel = UnitLevel
function UnitLevel(unit)
	if unit == "pet" then
		return PetOut and PetLevel or nil
	end
	return playerLevel(unit)
end
WornLink = {}
function GetInventoryItemLink(unit, slot)
	return WornLink[slot]
end
Linked = nil
function HandleModifiedItemClick(link)
	Linked = link
	return true
end
function GameTooltip:AddDoubleLine(l, r)
	table.insert(self.lines, tostring(l) .. " = " .. tostring(r))
end
function GameTooltip:GetOwner()
	return self.owner
end

-- The review's cases (0.58.0): ids the client has no item for (NotAnItem[id]: no item info and an
-- empty tooltip), the tooltip's line count, abandoning the pet, and hooksecurefunc in both forms.
NotAnItem = {}
local itemInstant = C_Item.GetItemInfoInstant
C_Item.GetItemInfoInstant = function(id)
	if NotAnItem[id] then
		return nil
	end
	local a, b, c, d, e, class, sub = itemInstant(id)
	if a == nil then
		return id, "type", "subtype", "", 0, 15, 0 -- the client knows every real item
	end
	return a, b, c, d, e, class, sub
end
local setItem = GameTooltip.SetItemByID
function GameTooltip:SetItemByID(id)
	if NotAnItem[id] then
		self.lines, self.item = {}, id -- nothing to show: no post-call runs
		return
	end
	return setItem(self, id)
end
function GameTooltip:NumLines()
	return #self.lines
end
Abandoned = 0
C_PetInfo.PetAbandon = function()
	Abandoned = Abandoned + 1
	PetOut = false
end
function hooksecurefunc(a, b, c)
	if type(a) == "table" then
		local old = a[b]
		a[b] = function(...)
			local r = { old(...) }
			c(...)
			return (table.unpack or unpack)(r)
		end
	else
		local old = _G[a]
		_G[a] = function(...)
			local r = { old(...) }
			b(...)
			return (table.unpack or unpack)(r)
		end
	end
end

-- The Spirit Healer's cost (0.68.0): each item's quality, item level, class and subclass
-- (ItemFacts[id] = { quality, ilvl, class, sub }; others read as the base stub's), each bag slot's
-- durability (BagDurability[bag][slot] = { current, max }) and the level the game's no-penalty rule reads.
ItemFacts = {}
local baseInfo = C_Item.GetItemInfo
C_Item.GetItemInfo = function(id)
	local f = ItemFacts[id]
	if not f then
		return baseInfo(id)
	end
	return "Item" .. id, "link", f[1], f[2], 0, "type", "subtype", 1, "", 134400, 0, f[3], f[4], 0, 0, nil, false
end
BagDurability = {}
C_Container.GetContainerItemDurability = function(bag, slot)
	local d = BagDurability[bag] and BagDurability[bag][slot]
	if d then
		return d[1], d[2]
	end
	return nil
end
Constants = Constants or {}
Constants.LevelConstsExposed = { MIN_RES_SICKNESS_LEVEL = 10 }
