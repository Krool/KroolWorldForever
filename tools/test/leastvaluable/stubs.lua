-- Minimal Forever client for the Least Valuable feature under fengari (Lua 5.3): the Disenchant
-- Value stubs plus bags (C_Container), the default bag frames and their item buttons,
-- hooksecurefunc and EventRegistry. Tests mutate the fixture tables below.

function wipe(t)
	for k in pairs(t) do
		t[k] = nil
	end
	return t
end

function strtrim(s)
	return (s:gsub("^%s+", ""):gsub("%s+$", ""))
end

Enum = { TooltipDataType = { Unit = 2, Item = 0 } }

-- Secret() and issecretvalue come from ..\common.lua.

Clock = 1000
function GetTime()
	return Clock
end
function IsInInstance()
	return false, "none"
end
InCombat = false -- the lockdown; StartCombat() and EndCombat() below move it like the client
function InCombatLockdown()
	return InCombat
end

-- ---------------------------------------------------------------- widgets

local Widget = {}
local WidgetMeta = {
	__index = function(_, k)
		return Widget[k] or function() end
	end,
}
local function NewWidget(name)
	local w = setmetatable({ scripts = {}, hooks = {}, events = {}, attrs = {}, shown = true, text = "" }, WidgetMeta)
	if name then
		_G[name] = w
		w.name = name
		w.globalName = name
	end
	return w
end
-- The global name it was made with, as the client's GetName (nil for an unnamed one).
function Widget:GetName()
	return self.globalName
end
function Widget:RegisterEvent(e)
	self.events[e] = true
end
function Widget:SetScript(which, fn)
	self.scripts[which] = fn
end
function Widget:HookScript(which, fn)
	self.hooks[which] = fn
end
function Widget:Show()
	self.shown = true
end
function Widget:Hide()
	self.shown = false
end
function Widget:SetShown(v)
	self.shown = v and true or false
end
function Widget:IsShown()
	return self.shown
end
function Widget:SetText(t)
	self.text = t
end
function Widget:CreateFontString()
	return NewWidget()
end
-- Unset keys read as no-op functions, so the fields below are read with rawget.
function Widget:CreateTexture()
	local t = NewWidget()
	local list = rawget(self, "textures") or {}
	self.textures = list
	table.insert(list, t)
	return t
end
function Widget:SetParent(p)
	self.parent = p
end
function Widget:GetParent()
	return rawget(self, "parent")
end
-- An atlas and a texture file replace each other, as in the client (Map Icons' pins show both).
function Widget:SetAtlas(atlas)
	self.atlas = atlas
	self.file = nil
end
function Widget:SetTexture(file)
	self.file = file
	self.atlas = nil
end
function Widget:SetDesaturated(on)
	self.desaturated = on and true or false
end
function Widget:SetPoint(point, ...)
	self.point = point
	self.anchor = { point, ... }
end
-- Screen rectangles: a test sets w.rect = { left, bottom, width, height } and w.scale.
function Widget:GetScaledRect()
	local r = rawget(self, "rect")
	if r then
		return r[1], r[2], r[3], r[4]
	end
end
function Widget:GetEffectiveScale()
	return rawget(self, "scale") or 1
end
function Widget:SetSize(w, h)
	self.width, self.height = w, h
end
function Widget:CreateAnimationGroup()
	self.animated = true
	return NewWidget()
end
function Widget:SetFrameLevel(n)
	self.level = n
end
function Widget:GetFrameLevel()
	return rawget(self, "level") or 1
end
-- Like the client: a region shows only while it and every parent are shown.
function Widget:IsVisible()
	local w = self
	while type(w) == "table" do
		if not rawget(w, "shown") then
			return false
		end
		w = rawget(w, "parent")
	end
	return true
end
function Widget:SetAttribute(k, v)
	self.attrs[k] = v
end
function Widget:GetAttribute(k)
	return self.attrs[k]
end
function Widget:GetScript(which)
	return self.scripts[which]
end
function Widget:SetEnabled(v)
	self.on = v and true or false
end
function Widget:IsEnabled()
	return rawget(self, "on") ~= false
end
UIParent = NewWidget()
UISpecialFrames = {}

-- A frame from a secure template is protected: in combat the client refuses addon code that shows,
-- hides, moves, sizes, re-points or scripts it (logged in BlockedCalls, below). Secure code (the
-- state driver) is not refused.
local PROTECTED = { "Show", "Hide", "SetShown", "SetPoint", "ClearAllPoints", "SetSize", "SetAttribute", "SetScript",
	"SetFrameStrata", "SetFrameLevel", "RegisterForClicks" }
SecureDepth = 0
local function Protect(f)
	for _, m in ipairs(PROTECTED) do
		local orig = Widget[m] or function() end
		f[m] = function(self, ...)
			if InCombat and SecureDepth == 0 then
				table.insert(BlockedCalls, m)
				return
			end
			return orig(self, ...)
		end
	end
end

CreatedFrames = {}
function CreateFrame(_, name, parent, template)
	local f = NewWidget(name)
	f.parent = parent
	f.template = template
	if type(template) == "string" and template:find("Secure", 1, true) then
		Protect(f)
	end
	table.insert(CreatedFrames, f)
	return f
end

-- The state driver (SecureStateDriver.lua). Only "[combat] hide" on "visibility" is modeled: the
-- client hides the frame from secure code at combat start and leaves it alone out of combat.
StateDrivers = {}
function RegisterStateDriver(f, state, values)
	if InCombat then
		table.insert(BlockedCalls, "RegisterStateDriver")
		return
	end
	if state ~= "visibility" or values ~= "[combat] hide" then
		error("state driver not modeled: " .. state .. " " .. values)
	end
	StateDrivers[f] = values
end
function DriveStates()
	for f in pairs(StateDrivers) do
		if InCombat then
			SecureDepth = SecureDepth + 1
			f:Hide()
			SecureDepth = SecureDepth - 1
		end
	end
end
-- Like the client: PLAYER_REGEN_DISABLED fires, then the lockdown starts (and the driver hides
-- what it drives); the lockdown ends, then PLAYER_REGEN_ENABLED fires.
function StartCombat()
	FireEvent("PLAYER_REGEN_DISABLED")
	InCombat = true
	DriveStates()
end
function EndCombat()
	InCombat = false
	DriveStates()
	FireEvent("PLAYER_REGEN_ENABLED")
end

-- Like the client: the hook runs after the original, with the same arguments.
function hooksecurefunc(tbl, name, fn)
	if type(tbl) == "string" then
		tbl, name, fn = _G, tbl, name
	end
	local orig = tbl[name]
	tbl[name] = function(...)
		local r = { orig(...) }
		fn(...)
		return table.unpack(r)
	end
end

-- EventRegistry: callbacks run with their owner first.
Callbacks = {}
EventRegistry = {
	RegisterCallback = function(_, event, fn, owner)
		Callbacks[event] = Callbacks[event] or {}
		table.insert(Callbacks[event], { fn = fn, owner = owner })
	end,
}
function TriggerCallback(event, ...)
	for _, c in ipairs(Callbacks[event] or {}) do
		c.fn(c.owner, ...)
	end
end

function FireEvent(e, ...)
	for _, f in ipairs(CreatedFrames) do
		if f.events[e] and f.scripts.OnEvent then
			f.scripts.OnEvent(f, e, ...)
		end
	end
end

-- After runs its function at once: the tests have no frames to wait for.
C_Timer = {
	After = function(_, fn)
		fn()
	end,
	NewTicker = function()
		return { Cancel = function() end }
	end,
}

ShiftDown = false
function IsShiftKeyDown()
	return ShiftDown
end

-- ---------------------------------------------------------------- settings

RegisteredSettings = {}
local function Category(name)
	return {
		name = name,
		GetID = function()
			return name
		end,
	}
end
Settings = {
	VarType = { Boolean = "boolean", Number = "number" },
	RegisterVerticalLayoutCategory = Category,
	RegisterVerticalLayoutSubcategory = function(_, name)
		return Category(name)
	end,
	RegisterAddOnSetting = function(category, variable, key, tbl, varType, label, default)
		local s = { category = category, key = key, tbl = tbl, label = label, default = default }
		function s:SetValueChangedCallback(fn)
			self.cb = fn
		end
		function s:SetValue(value)
			self.tbl[self.key] = value
			if self.cb then
				self.cb(self, value)
			end
		end
		RegisteredSettings[variable] = s
		return s
	end,
	CreateCheckbox = function() end,
	CreateSliderOptions = function(min, max, step)
		return { min = min, max = max, step = step }
	end,
	CreateSlider = function() end,
	RegisterAddOnCategory = function() end,
	OpenToCategory = function(id)
		OpenedCategory = id
	end,
}
SettingsButtons = {}
function CreateSettingsButtonInitializer(name, text, onClick, tooltip)
	return { text = text, onClick = onClick, tooltip = tooltip }
end
SettingsPanel = {
	GetLayout = function()
		return {
			AddInitializer = function(_, init)
				SettingsButtons[init.text] = init
			end,
		}
	end,
	Hide = function() end,
}
SlashCmdList = {}

-- ---------------------------------------------------------------- tooltips

-- Like the client, every post-call registered for a tooltip type runs, in order.
TooltipChains = {}
TooltipDataProcessor = {
	AddTooltipPostCall = function(kind, fn)
		TooltipChains[kind] = TooltipChains[kind] or {}
		table.insert(TooltipChains[kind], fn)
	end,
}

GameTooltip = { left = {}, right = {}, lines = {} }
function GameTooltip:Reset()
	self.left, self.right, self.lines, self.link = {}, {}, {}, nil
end
function GameTooltip:AddLine(t)
	table.insert(self.lines, t)
end
function GameTooltip:AddDoubleLine(l, r)
	table.insert(self.left, l)
	table.insert(self.right, r)
end
function GameTooltip:GetItem()
	return "name", self.link
end
TooltipOwner = nil -- the frame the tooltip is shown for (a bag button)
function GameTooltip:GetOwner()
	return TooltipOwner
end
function GameTooltip:SetOwner() end
function GameTooltip:SetText() end
function GameTooltip:Show() end
function GameTooltip:Hide() end
ItemRefTooltip = { AddLine = GameTooltip.AddLine, AddDoubleLine = GameTooltip.AddDoubleLine }

-- Shows an item tooltip the way the client does: builds it, then runs the post-calls.
-- extra: fields merged into the tooltip data (lines = { {leftText=}, ... }).
function ShowItem(id, extra, tooltip)
	tooltip = tooltip or GameTooltip
	GameTooltip:Reset()
	GameTooltip.link = type(id) == "number" and ("item:" .. id) or nil
	local data = { id = id, lines = {} }
	for k, v in pairs(extra or {}) do
		data[k] = v
	end
	for _, fn in ipairs(TooltipChains[Enum.TooltipDataType.Item] or {}) do
		fn(tooltip, data)
	end
	return GameTooltip
end

ITEM_SOULBOUND = "Soulbound"
ITEM_ACCOUNTBOUND = "Account Bound"

-- ---------------------------------------------------------------- items and prices

-- id -> { name=, quality=, ilvl=, sell=, class=, sub=, bind=, reagent= }   (class 2 weapon, 4 armor;
-- reagent: the reagent bag takes it, GetItemInfo's 17th return)
Items = {}
ItemInfoErrors = false
local function IdOf(item)
	if type(item) == "number" then
		return item
	end
	return tonumber(tostring(item):match("item:(%d+)"))
end
C_Item = {
	GetItemInfo = function(item)
		if ItemInfoErrors then
			error("item info failed")
		end
		local i = Items[IdOf(item)]
		if not i then
			return nil
		end
		return i.name, "item:" .. IdOf(item), i.quality, i.ilvl or 1, 1, "", "", 1, "", 0, i.sell or 0, i.class, i.sub or 0, i.bind or 2,
			0, nil, i.reagent == true
	end,
	GetItemNameByID = function(id)
		return ItemNames[id] or (Items[id] and Items[id].name)
	end,
	GetItemIconByID = function()
		return 134400
	end,
	RequestLoadItemDataByID = function() end,
	-- Whether the player can use it now; UsableItems[id] = false for one they cannot (level, class).
	IsUsableItem = function(item)
		return UsableItems[IdOf(item)] ~= false, false
	end,
}
ItemNames = {}
UsableItems = {}

CanDisenchant = false
C_SpellBook = {
	ContainsAnyDisenchantSpell = function()
		return CanDisenchant
	end,
}

-- Auctionator's public API. AuctionatorOn(false) uninstalls it.
Prices = {} -- item id -> copper
LinkPrices = {} -- item link -> copper (the link API tells apart suffixes and levels)
Ages = {} -- item id -> days since Auctionator last saw it (missing: it cannot say)
LinkAges = {} -- item link -> days
function AuctionatorOn(on)
	if on == false then
		Auctionator = nil
		return
	end
	Auctionator = {
		API = {
			v1 = {
				GetAuctionPriceByItemID = function(_, id)
					return Prices[id]
				end,
				GetAuctionPriceByItemLink = function(_, link)
					return LinkPrices[link] or Prices[IdOf(link)]
				end,
				GetAuctionAgeByItemID = function(_, id)
					return Ages[id]
				end,
				GetAuctionAgeByItemLink = function(_, link)
					return LinkAges[link] or Ages[IdOf(link)]
				end,
			},
		},
	}
end
AuctionatorOn(true)

-- ---------------------------------------------------------------- bags

NUM_TOTAL_EQUIPPED_BAG_SLOTS = 4
BagSizes = { [0] = 16 }
-- Bag[bag][slot] = { id=, count=, bound=, noValue=, loot=, quest=, questID=, set=, link=, secret= }
Bag = { [0] = {} }
function Put(bag, slot, s)
	Bag[bag] = Bag[bag] or {}
	Bag[bag][slot] = s
end
function EmptyBags()
	for _, b in pairs(Bag) do
		wipe(b)
	end
end
local function SlotOf(bag, slot)
	return Bag[bag] and Bag[bag][slot]
end
C_Container = {
	GetContainerNumSlots = function(bag)
		return BagSizes[bag] or 0
	end,
	GetContainerItemInfo = function(bag, slot)
		local s = SlotOf(bag, slot)
		if not s then
			return nil
		end
		local i = Items[s.id] or {}
		return {
			iconFileID = 134400,
			stackCount = s.count or 1,
			isLocked = s.locked or false,
			quality = i.quality,
			isReadable = false,
			hasLoot = s.loot or false,
			hyperlink = s.link or ("|cffffffff|Hitem:" .. s.id .. "::::::::|h[" .. (i.name or "?") .. "]|h|r"),
			isFiltered = false,
			hasNoValue = s.noValue or (i.sell or 0) == 0,
			itemID = s.secret and Secret() or s.id,
			isBound = s.bound or false,
			itemName = i.name or "",
		}
	end,
	GetContainerItemQuestInfo = function(bag, slot)
		local s = SlotOf(bag, slot) or {}
		return { isQuestItem = s.quest or false, questID = s.questID, isActive = false }
	end,
	GetContainerItemEquipmentSetInfo = function(bag, slot)
		local s = SlotOf(bag, slot) or {}
		return s.set or false, s.set and "PvP" or ""
	end,
}

-- The default bag frames: the combined one and the separate ones, each with an item button per
-- slot of its bags, created and redrawn the way ContainerFrame.lua does (UpdateItems).
local function NewButton(frame, bag, slot)
	local b = NewWidget()
	b.parent, b.bagID, b.slot = frame, bag, slot
	b.level = 10
	function b:GetBagID()
		return self.bagID
	end
	function b:GetID()
		return self.slot
	end
	return b
end
local function NewBagFrame(name, bags)
	local f = NewWidget(name)
	f.shown, f.bags, f.buttons = false, bags, {}
	function f:MatchesBagID(id)
		for _, b in ipairs(self.bags) do
			if b == id then
				return true
			end
		end
		return false
	end
	-- Buttons come from a pool: a redraw hands them out afresh, so a slot can move to another one.
	function f:Layout()
		local old = self.buttons
		self.buttons = {}
		local n = 0
		for _, bag in ipairs(self.bags) do
			for slot = 1, BagSizes[bag] or 0 do
				n = n + 1
				local b = old[#old - n + 1] or NewButton(self, bag, slot)
				b.bagID, b.slot, b.shown = bag, slot, true
				self.buttons[#self.buttons + 1] = b
			end
		end
	end
	function f:UpdateItems() end
	function f:Open()
		self.shown = true
		self:Layout()
		self:UpdateItems()
	end
	function f:Close()
		self.shown = false
		TriggerCallback("ContainerFrame.CloseBag", self)
	end
	return f
end
ContainerFrameCombinedBags = NewBagFrame("ContainerFrameCombinedBags", { 0, 1, 2, 3, 4 })
ContainerFrame1 = NewBagFrame("ContainerFrame1", { 0 })
ContainerFrame2 = NewBagFrame("ContainerFrame2", { 1 })
-- The reagent bag has a frame of its own, beside the combined bags too (Mainline ContainerFrame.lua).
ContainerFrame6 = NewBagFrame("ContainerFrame6", { 5 })
ContainerFrameContainer = { ContainerFrames = { ContainerFrame1, ContainerFrame2, ContainerFrame6 } }

function ContainerFrameUtil_GetItemButtonAndContainer(bag, slot)
	for _, f in ipairs({ ContainerFrameCombinedBags, ContainerFrame1, ContainerFrame2, ContainerFrame6 }) do
		if f:IsShown() and f:MatchesBagID(bag) then
			for _, b in ipairs(f.buttons) do
				if b:GetBagID() == bag and b:GetID() == slot then
					return b, f
				end
			end
		end
	end
end
function ButtonFor(bag, slot)
	return (ContainerFrameUtil_GetItemButtonAndContainer(bag, slot))
end

-- ---------------------------------------------------------------- Bags Full card

ERR_INV_FULL = "Inventory is full."
ERR_LOOT_NO_SPACE = "No room to loot."
Enum.LootSlotType = { None = 0, Item = 1, Money = 2, Currency = 3 }
function GetLootSourceInfo() end

-- Free slots: a bag's size less the slots Put into it. FreeSlotsSecret makes the count secret.
FreeSlotsSecret = false
-- BagFamily[bag]: the bag's family mask (0 general, 32 herbs, 128 soul...); unset reads 0.
BagFamily = {}
C_Container.GetContainerNumFreeSlots = function(bag)
	if FreeSlotsSecret then
		return Secret(), 0
	end
	local used = 0
	for _ in pairs(Bag[bag] or {}) do
		used = used + 1
	end
	return math.max((BagSizes[bag] or 0) - used, 0), BagFamily[bag] or 0
end

-- The bag item in each bag slot: EquippedBags[bag] = an item id in Items (class 1; sub 11 is a
-- reagent bag). Unset reads as an empty slot, so the card falls back on the slot: bag 5 is a
-- reagent bag. Items[id].family is the item's bag family (C_Item.GetItemFamily), unset 0.
EquippedBags = {}
C_Container.ContainerIDToInventoryID = function(bag)
	return 30 + bag -- the client's CONTAINER_BAG_OFFSET: bag 1 is inventory slot 31
end
function GetInventoryItemID(_, slot)
	return EquippedBags[slot - 30]
end
C_Container.GetBagName = function(bag)
	local id = EquippedBags[bag]
	return id and Items[id] and Items[id].name or nil
end
C_Item.GetItemInfoInstant = function(item)
	local id = IdOf(item)
	local i = Items[id]
	if not i then
		return nil
	end
	return id, "", "", "", 134400, i.class, i.sub or 0
end
C_Item.GetItemFamily = function(item)
	local i = Items[IdOf(item)]
	return i and (i.family or 0) or nil
end

-- The open loot window: LootSlots[i] = { kind=, link=, qty=, quest=, secret= }.
LootSlots = {}
function GetNumLootItems()
	return #LootSlots
end
function GetLootSlotType(i)
	return LootSlots[i].kind or Enum.LootSlotType.Item
end
function GetLootSlotLink(i)
	return LootSlots[i].link
end
function GetLootSlotInfo(i)
	local s = LootSlots[i]
	if s.secret then
		return 134400, "x", Secret(), nil, 1, false, Secret()
	end
	return 134400, "x", s.qty or 1, nil, 1, false, s.quest or false
end
LootFrame = NewWidget("LootFrame")
LootFrame.shown = false

-- Every call that would loot, use, sell or pick up something outside the bags fails the suite.
ForbiddenCalls = {}
for _, name in ipairs({ "LootSlot", "ConfirmLootSlot", "PickupItem", "UseContainerItem", "SellCursorItem" }) do
	_G[name] = function()
		table.insert(ForbiddenCalls, name)
	end
	if C_Container then
		C_Container[name] = _G[name]
	end
end

-- The cursor and the three calls the Bags Full card's Delete button makes. ItemCalls logs each one.
-- Like the client, DeleteCursorItem does nothing outside a click (HardwareDepth 0): the call is
-- logged in BlockedCalls and the item stays on the cursor. Click(button) is the player's click.
ItemCalls, BlockedCalls, Deleted = {}, {}, {}
HardwareDepth = 0
Cursor = nil -- { kind=, id=, bag=, slot= }
PickupFails = false -- the pickup leaves the cursor empty
DeleteFails = false -- the server refuses: the item stays on the cursor
function Click(button)
	HardwareDepth = HardwareDepth + 1
	local ok, err = pcall(button.scripts.OnClick, button)
	HardwareDepth = HardwareDepth - 1
	if not ok then
		error(err)
	end
end
function GetCursorInfo()
	if Cursor then
		return Cursor.kind, Cursor.id
	end
end
function ClearCursor()
	table.insert(ItemCalls, "ClearCursor")
	if Cursor and Cursor.bag and Bag[Cursor.bag] and Bag[Cursor.bag][Cursor.slot] then
		Bag[Cursor.bag][Cursor.slot].locked = nil
	end
	Cursor = nil
end
C_Container.PickupContainerItem = function(bag, slot)
	table.insert(ItemCalls, "Pickup " .. bag .. ":" .. slot)
	local s = SlotOf(bag, slot)
	if s and not Cursor and not PickupFails then
		Cursor = { kind = "item", id = s.id, bag = bag, slot = slot }
		s.locked = true
	end
end
function DeleteCursorItem()
	table.insert(ItemCalls, "Delete")
	if HardwareDepth < 1 then
		table.insert(BlockedCalls, "DeleteCursorItem")
		return
	end
	if Cursor and Cursor.bag and not DeleteFails then
		local s = Bag[Cursor.bag][Cursor.slot]
		table.insert(Deleted, s.id .. "x" .. (s.count or 1))
		Bag[Cursor.bag][Cursor.slot] = nil
		Cursor = nil
	end
end

-- A mouse click on a secure button, as the client runs it (SecureTemplates.lua,
-- SecureActionButton_OnClick): PreClick, OnClick and PostClick on the press, then again on the
-- release. ActionButtonUseKeyDown (on by default) picks which of the two acts. A hidden button
-- takes no click. The "item" action with "bag slot" is C_Container.UseContainerItem(bag, slot, unit)
-- from Blizzard's code, logged in SecureUses; it uses one of the stack. Returns whether it clicked.
SecureUses = {}
UseKeyDown = true
function SecureClick(b)
	if not b:IsVisible() then
		return false
	end
	HardwareDepth = HardwareDepth + 1
	for _, down in ipairs({ true, false }) do
		if b.scripts.PreClick then
			b.scripts.PreClick(b, "LeftButton", down)
		end
		if down == UseKeyDown and b.attrs.type1 == "item" and b.attrs.item1 then
			local bag, slot = tostring(b.attrs.item1):match("^(%d+)%s+(%d+)$")
			bag, slot = tonumber(bag), tonumber(slot)
			local s = bag and Bag[bag] and Bag[bag][slot]
			table.insert(SecureUses, ("%s %s>%s"):format(bag, slot, tostring(b.attrs.unit1)) .. (s and (":" .. s.id) or ":empty"))
			if s then
				s.count = (s.count or 1) - 1
				if s.count < 1 then
					Bag[bag][slot] = nil
				end
			end
		end
		if b.scripts.PostClick then
			b.scripts.PostClick(b, "LeftButton", down)
		end
	end
	HardwareDepth = HardwareDepth - 1
	return true
end
