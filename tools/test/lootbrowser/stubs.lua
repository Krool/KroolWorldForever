-- Loot Browser's client: Kill Value's (widgets that take any method, items, slash commands), plus
-- the tooltip calls the window makes, the game's modified click, the search box, the player's
-- instance and level, and what the player has.

__include("killvalue/stubs.lua")

TooltipLog = {}
function GameTooltip:SetOwner(owner)
	self.owner = owner
end
function GameTooltip:GetOwner()
	return self.owner
end
-- Like the client, drawing an item runs every item post-call (each feature's lines go in there).
function GameTooltip:SetItemByID(id)
	TooltipLog[#TooltipLog + 1] = "item:" .. tostring(id)
	local run = TooltipCallbacks[Enum.TooltipDataType.Item]
	if run then
		run(self, { id = id })
	end
end
function GameTooltip:SetSpellByID(id)
	TooltipLog[#TooltipLog + 1] = "spell:" .. tostring(id)
end
-- Only the link: a Crafting enchant's name comes from the data when the client has none.
C_Spell = C_Spell or {}
C_Spell.GetSpellLink = C_Spell.GetSpellLink or function(id)
	return "|cff71d5ff|Hspell:" .. tostring(id) .. "|h[spell " .. tostring(id) .. "]|h|r"
end
function GameTooltip:SetText(t)
	TooltipLog[#TooltipLog + 1] = "text:" .. tostring(t)
end
function GameTooltip:Show()
	self.shown = true
end
-- The least width and the OnHide hooks, like the client's (Item Tooltip Width).
GameTooltip.minWidth = 0
GameTooltip.hideHooks = {}
function GameTooltip:SetMinimumWidth(w)
	self.minWidth = w
end
function GameTooltip:GetMinimumWidth()
	return self.minWidth
end
function GameTooltip:HookScript(event, fn)
	if event == "OnHide" then
		table.insert(self.hideHooks, fn)
	end
end
function GameTooltip:Hide()
	self.shown = false
	for _, fn in ipairs(self.hideHooks) do
		fn(self)
	end
end
function GameTooltip:IsShown()
	return self.shown
end

ModifiedClicks = {}
function HandleModifiedItemClick(link)
	ModifiedClicks[#ModifiedClicks + 1] = link
	return true
end

C_Item.GetItemIconByID = function(id)
	return 134344
end

-- Equipment: ItemCache[id] = { equip = "INVTYPE_HEAD", subtype = "Plate" } (instant data, like the client).
INVTYPE_HEAD = "Head"
INVTYPE_WEAPON = "One-Hand"
INVTYPE_FINGER = "Finger"
C_Item.GetItemInfoInstant = function(id)
	local i = ItemCache[id]
	if not i then
		return nil
	end
	return id, "type", i.subtype or "", i.equip or "", 0, i.class or 15, i.sub or 0
end
Owned, Worn = {}, {} -- [id] = true: in the bags or bank / on the character
C_Item.GetItemCount = function(id)
	return Owned[id] and 3 or 0
end
C_Item.IsEquippedItem = function(id)
	return Worn[id] or false
end

-- GetInstanceInfo: the 8th value is the instance's map id (a world map outside an instance).
InstanceMapID = 0
function GetInstanceInfo()
	return "Somewhere", "party", 1, "Normal", 5, 0, false, InstanceMapID
end

-- The player's faction (hides the other faction's items by default).
PlayerFaction = "Alliance"
function UnitFactionGroup(unit)
	return PlayerFaction
end

ShiftDown, CtrlDown = false, false
function IsShiftKeyDown()
	return ShiftDown
end
function IsControlKeyDown()
	return CtrlDown
end

-- Frames from CreateFrame keep their text, hooked scripts and scroll position, for the window checks.
-- Font strings and frames also keep their anchors (.points), a font string's width and its font
-- template, which is how the checks see where text sits.
local function Points(w)
	w.points = {}
	w.SetPoint = function(self, ...)
		self.points[#self.points + 1] = { ... }
	end
	w.ClearAllPoints = function(self)
		self.points = {}
	end
end
local baseCreateFrame = CreateFrame
function CreateFrame(...)
	local f = baseCreateFrame(...)
	Points(f)
	f.HookScript = function(self, which, fn)
		self.scripts[which] = fn
	end
	f.GetText = function(self)
		return self.text
	end
	f.GetScript = function(self, which)
		return self.scripts[which]
	end
	f.SetAlpha = function(self, a)
		self.alpha = a
	end
	-- A slider, like the client's: the value stays in its range, and a change runs OnValueChanged.
	f.SetMinMaxValues = function(self, lo, hi)
		self.range = { lo, hi }
	end
	f.SetValue = function(self, v)
		if self.range then
			v = math.min(self.range[2], math.max(self.range[1], v))
		end
		local old = self.sliderValue
		self.sliderValue = v
		if v ~= old and self.scripts.OnValueChanged then
			self.scripts.OnValueChanged(self, v, false)
		end
	end
	f.GetValue = function(self)
		return self.sliderValue
	end
	f.SetVerticalScroll = function(self, v)
		self.vscroll = v
	end
	f.GetVerticalScroll = function(self)
		return self.vscroll or 0
	end
	f.Instructions = { SetText = function(self, t)
		self.text = t
	end }
	local baseFS = f.CreateFontString
	f.CreateFontString = function(self, ...)
		local fs = baseFS(self, ...)
		Points(fs)
		fs.template = select(3, ...)
		fs.SetWidth = function(s, w)
			s.width = w
		end
		return fs
	end
	return f
end
