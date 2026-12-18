-- Minimal Forever client + QuestieDB environment for the Quest Trash feature under fengari (Lua 5.3).
-- Only what the addon touches. Tests mutate the fixture tables below.

function wipe(t)
	for k in pairs(t) do
		t[k] = nil
	end
	return t
end

function strtrim(s)
	return (s:gsub("^%s+", ""):gsub("%s+$", ""))
end

Enum = {
	ItemClass = { Questitem = 12, Key = 13, Tradegoods = 7 },
	TooltipDataType = { Item = 0, Unit = 2 },
	-- Forever's layout (BagIndexConstantsDocumentation, 71139): -1 is the keyring, not the bank.
	BagIndex = {
		Accountbanktab = -3,
		Characterbanktab = -2,
		Keyring = -1,
		Backpack = 0,
		CharacterBankTab_1 = 6,
		AccountBankTab_1 = 15,
	},
}
NUM_TOTAL_EQUIPPED_BAG_SLOTS = 5

-- ---------------------------------------------------------------- frames / events

-- Frames accept any method (unknown ones are no-ops) and keep what tests look at, so the Quest
-- Trash window builds here.
local Widget = {}
local WidgetMeta = {
	__index = function(_, k)
		return Widget[k] or function() end
	end,
}
local function NewWidget(name)
	local w = setmetatable({ scripts = {}, events = {}, shown = true, text = "" }, WidgetMeta)
	if name then
		_G[name] = w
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
function Widget:UnregisterEvent(e)
	self.events[e] = nil
end
function Widget:SetScript(which, fn)
	self.scripts[which] = fn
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
function Widget:GetText()
	return self.text
end
function Widget:Click()
	if self.scripts.OnClick then
		self.scripts.OnClick(self)
	end
end
function Widget:CreateFontString()
	return NewWidget()
end
function Widget:CreateTexture()
	return NewWidget()
end
function Widget:SetAtlas(a)
	self.atlas = a
end

-- Animation groups (the polish in Core/Widgets.lua): created, played, stopped. FinishAnimations()
-- runs what each played, non-looping group does when it ends.
Animations = {}
local AnimObj = {}
local AnimMeta = {
	__index = function(_, k)
		return AnimObj[k] or function() end
	end,
}
function Widget:CreateAnimationGroup()
	local g = setmetatable({ owner = self, anims = {}, scripts = {}, playing = false, plays = 0 }, AnimMeta)
	table.insert(Animations, g)
	return g
end
function AnimObj:CreateAnimation(kind)
	local a = setmetatable({ kind = kind, scripts = {} }, AnimMeta)
	table.insert(self.anims, a)
	return a
end
function AnimObj:Play()
	self.playing, self.plays = true, self.plays + 1
end
AnimObj.Restart = AnimObj.Play
function AnimObj:Stop()
	self.playing = false
end
function AnimObj:IsPlaying()
	return self.playing
end
function AnimObj:SetLooping(how)
	self.looping = how
end
function AnimObj:SetScript(which, fn)
	self.scripts[which] = fn
end
function FinishAnimations()
	for _, g in ipairs(Animations) do
		local looping = rawget(g, "looping")
		if g.playing and (looping == nil or looping == "NONE") then
			g.playing = false
			if g.scripts.OnFinished then
				g.scripts.OnFinished(g)
			end
		end
	end
end
function AnimationsOn(region)
	local out = {}
	for _, g in ipairs(Animations) do
		if g.owner == region then
			out[#out + 1] = g
		end
	end
	return out
end

UIParent = NewWidget()
UISpecialFrames = {}

CreatedFrames = {}
function CreateFrame(_, name)
	local f = NewWidget(name)
	table.insert(CreatedFrames, f)
	return f
end

function FireEvent(e, ...)
	for _, f in ipairs(CreatedFrames) do
		if f.events[e] and f.scripts.OnEvent then
			f.scripts.OnEvent(f, e, ...)
		end
	end
end

Tickers = {}
Afters = {} -- C_Timer.After calls not run yet: { seconds, fn }
C_Timer = {
	NewTicker = function(_, fn)
		local t = { fn = fn, cancelled = false }
		function t:Cancel()
			self.cancelled = true
		end
		table.insert(Tickers, t)
		return t
	end,
	After = function(seconds, fn)
		table.insert(Afters, { seconds, fn })
	end,
}

-- Lets the time pass: runs every C_Timer.After waiting. Returns how many ran.
function RunAfters()
	local waiting = Afters
	Afters = {}
	for _, a in ipairs(waiting) do
		a[2]()
	end
	return #waiting
end

function RunTickers()
	for _ = 1, 1000 do
		local any = false
		for _, t in ipairs(Tickers) do
			if not t.cancelled then
				any = true
				t.fn()
			end
		end
		if not any then
			return
		end
	end
	error("ticker never finished")
end

-- ---------------------------------------------------------------- tooltip / settings / UI

-- Like the client, every post-call registered for a tooltip type runs, in order.
TooltipCallbacks = {}
TooltipChains = {}
TooltipDataProcessor = {
	AddTooltipPostCall = function(kind, fn)
		local chain = TooltipChains[kind] or {}
		TooltipChains[kind] = chain
		table.insert(chain, fn)
		TooltipCallbacks[kind] = function(...)
			for _, f in ipairs(chain) do
				f(...)
			end
		end
	end,
}

GameTooltip = { lines = {} }
function GameTooltip:AddLine(text)
	table.insert(self.lines, text)
end
function GameTooltip:SetOwner(owner)
	self.owner = owner
end
function GameTooltip:GetOwner()
	return self.owner
end
function GameTooltip:SetItemByID(id) -- the client builds the item tooltip, then our hook adds the verdict
	self.lines, self.item = {}, id
	TooltipCallbacks[Enum.TooltipDataType.Item](self, { id = id })
end
function GameTooltip:Show() end
function GameTooltip:Hide() end
ItemRefTooltip = { lines = {}, AddLine = GameTooltip.AddLine }

ShiftDown = false
function IsShiftKeyDown()
	return ShiftDown
end
Linked = {} -- what HandleModifiedItemClick was given
function HandleModifiedItemClick(link)
	Linked[#Linked + 1] = link
	return true
end

function HoverItem(itemID)
	GameTooltip.lines, GameTooltip.owner = {}, nil -- (a bag slot's tooltip: not a window row)
	TooltipCallbacks[Enum.TooltipDataType.Item](GameTooltip, { id = itemID })
	return GameTooltip.lines
end

-- Settings: records every registered setting by variable name; SettingsSet(variable, value)
-- simulates the player clicking it (writes the table, then fires the change callback).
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
function SettingsSet(variable, value)
	local s = RegisteredSettings[variable]
	s.tbl[s.key] = value
	if s.cb then
		s.cb(s, value)
	end
end

SlashCmdList = {}

-- ---------------------------------------------------------------- player / quests / items

Player = { raceID = 1, classFile = "WARRIOR", level = 20 } -- level 20 Human Warrior
function UnitRace()
	return "Human", "Human", Player.raceID
end
function UnitLevel()
	return Player.level
end
function UnitClass()
	return "Warrior", Player.classFile
end

QuestLog = {} -- [qid] = true while in the log
Completed = {} -- [qid] = true once turned in
LogEntries = {} -- the quest log rows, see C_QuestLog.GetNumQuestLogEntries below
C_QuestLog = {
	IsQuestFlaggedCompleted = function(qid)
		return Completed[qid] == true
	end,
	GetLogIndexForQuestID = function(qid)
		return QuestLog[qid] and 1 or nil
	end,
	GetTitleForQuestID = function()
		return nil
	end,
	-- the log as the client reports it: LogEntries = { { questID, { "Name: 1/4", ... } }, ... }
	GetNumQuestLogEntries = function()
		return #LogEntries
	end,
	GetInfo = function(i)
		local e = LogEntries[i]
		return e and { questID = e[1], isHeader = false } or nil
	end,
	GetQuestObjectives = function(qid)
		for _, e in ipairs(LogEntries) do
			if e[1] == qid then
				local out = {}
				for _, text in ipairs(e[2]) do
					out[#out + 1] = { text = text, type = "item", numFulfilled = 0, numRequired = 1, finished = false }
				end
				return out
			end
		end
		return {}
	end,
}

QuestText = {} -- [log index] = { description, objectives }, for GetQuestLogQuestText
function GetQuestLogQuestText(index)
	local e = QuestText[index]
	if e then
		return e[1], e[2]
	end
end

ItemClass = {} -- [itemID] = classID; missing = not cached
ItemBind = {} -- [itemID] = Enum.ItemBind value (default 0, none; 1 binds when picked up, 4 quest)
SellPrice = {} -- [itemID] = what a vendor pays, in copper (default 0)
NoItemInfo = {} -- [itemID] = true: the client knows its class but not the rest yet
CraftingReagent = {} -- [itemID] = true: GetItemInfo's isCraftingReagent
C_Item = {
	GetItemInfoInstant = function(itemID)
		local classID = ItemClass[itemID]
		if classID == nil then
			return nil
		end
		return itemID, "type", "subtype", "", 0, classID, 0
	end,
	-- name, link, quality, level, minLevel, type, subType, stack, equipLoc, texture, sellPrice,
	-- classID, subclassID, bindType, expansionID, setID, isCraftingReagent
	GetItemInfo = function(itemID)
		if ItemClass[itemID] == nil or NoItemInfo[itemID] then
			return nil
		end
		return "Item" .. itemID, "link", 1, 1, 0, "type", "subtype", 20, "", 134400, SellPrice[itemID] or 0, ItemClass[itemID], 0,
			ItemBind[itemID] or 0, 0, nil, CraftingReagent[itemID] == true
	end,
	GetItemNameByID = function(itemID)
		return "Item" .. itemID
	end,
}

Bags = {} -- [bag] = { itemID, ... }
Stacks = {} -- [itemID] = stack size of each slot holding it (default 1)
ClientStarts = {} -- [itemID] = the quest the client says the item starts (the "!" on its slot)
C_Container = {
	GetContainerItemQuestInfo = function(bag, slot)
		local id = Bags[bag] and Bags[bag][slot]
		return { isQuestItem = id ~= nil and ItemClass[id] == 12, questID = id and ClientStarts[id], isActive = false }
	end,
	GetContainerNumSlots = function(bag)
		return Bags[bag] and #Bags[bag] or 0
	end,
	GetContainerItemID = function(bag, slot)
		return Bags[bag] and Bags[bag][slot]
	end,
	GetContainerItemInfo = function(bag, slot)
		local id = Bags[bag] and Bags[bag][slot]
		return id and { itemID = id, stackCount = Stacks[id] or 1, iconFileID = 134400 } or nil
	end,
}

-- ---------------------------------------------------------------- fake QuestieDB

Quests = {} -- [qid] = { name=, objectives=, specialFlags=, ... } using QuestieDB field names
Items = {} -- [itemID] = { name=, startQuest=, relatedQuests= }

local NUMERIC = {
	specialFlags = true,
	questFlags = true,
	zoneOrSort = true,
	requiredRaces = true,
	requiredClasses = true,
	breadcrumbForQuestId = true,
	sourceItemId = true,
	startQuest = true,
	requiredMaxLevel = true,
	availableUntilCompleted = true,
	questLevel = true,
	requiredLevel = true,
	nextQuestInChain = true,
}

-- Professions and reputations, for what an open quest asks of the player.
SkillNames = { [202] = "Engineering" }
SkillRanks = {} -- [skill line] = the player's rank; missing = not learned
C_TradeSkillUI = {
	GetTradeSkillDisplayName = function(id)
		return SkillNames[id]
	end,
}
C_SkillInfo = {
	GetSkillLineInfoByID = function(id)
		return SkillRanks[id] and { rank = SkillRanks[id] } or nil
	end,
}
Factions = { [576] = { name = "Timbermaw Hold", currentStanding = 0 } }
C_Reputation = {
	GetFactionDataByID = function(id)
		return Factions[id]
	end,
}

-- QuestieDB semantics: numeric fields read 0 when absent, unknown ids read nil everywhere.
local function Read(store, id, key)
	local e = store[id]
	if not e then
		return nil
	end
	local v = e[key]
	if v == nil and NUMERIC[key] then
		return 0
	end
	return v
end

local function Entity(store)
	local E = {}
	function E.Get(id, key)
		return Read(store, id, key)
	end
	function E.GetAll(id, keys)
		if not store[id] then
			return nil
		end
		local out = { n = #keys }
		for i, k in ipairs(keys) do
			out[i] = Read(store, id, k)
		end
		return out
	end
	function E.GetAllIds()
		local ids = {}
		for id in pairs(store) do
			ids[#ids + 1] = id
		end
		table.sort(ids)
		return ids
	end
	setmetatable(E, {
		__index = function(_, field)
			return function(id)
				return Read(store, id, field)
			end
		end,
	})
	return E
end

-- QuestieDB 1.1.12 and later: the library comes from GetLibQuestieDB (Core/QuestieDB.lua), which
-- records who asked. No QuestDB / ItemDB / LibQuestieDB globals, so code that reads them fails.
QuestieLib = {
	readMode = "source",
	contractVersion = 6,
	RequireContract = function(v)
		if v <= QuestieLib.contractVersion then
			return true
		end
		return false, "QuestieDB contract too old"
	end,
	Enum = {
		raceMaskById = { [1] = 1, [2] = 2, [95] = 4294967296, [96] = 8589934592 },
		classKeys = { WARRIOR = 1, MAGE = 128 },
	},
	Quest = Entity(Quests),
	Item = Entity(Items),
}
QuestieAsked = {}
GetLibQuestieDB = function(contract, addon)
	QuestieAsked[#QuestieAsked + 1] = { contract, addon }
	if contract > QuestieLib.contractVersion then
		return nil, "QuestieDB contract too old"
	end
	return QuestieLib
end
