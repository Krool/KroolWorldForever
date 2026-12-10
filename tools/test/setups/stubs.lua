-- Minimal Forever client for the Setups feature under fengari (Lua 5.3): action bars and the cursor,
-- spells, items, mounts, macros, keybindings, server-stored CVars, the addon list, Edit Mode, and
-- generic widgets so the window can be built and clicked. Tests mutate the fixture tables below.

function wipe(t)
	for k in pairs(t) do
		t[k] = nil
	end
	return t
end

function strtrim(s)
	return (s:gsub("^%s+", ""):gsub("%s+$", ""))
end

tinsert = table.insert
Clock = 1000000
function time()
	return Clock
end
function date(fmt, t)
	return "T" .. tostring(t or Clock)
end
ACCEPT, CANCEL, YES, NO = "Accept", "Cancel", "Yes", "No"
MAX_ACCOUNT_MACROS = 120

Enum = {
	EditModeLayoutType = { Preset = 0, Account = 1, Character = 2 },
	EditModePresetLayouts = { Modern = 0, Classic = 1 },
	ConsoleCommandType = { Cvar = 0, Command = 1, Macro = 2, Script = 3 },
	TooltipDataType = { Item = 0, Unit = 2 },
	ItemClass = { Questitem = 12 },
	BagIndex = { Backpack = 0 },
}
Constants = { EditModeConsts = { EditModeMaxLayoutsPerType = 5 } }

-- ---------------------------------------------------------------- widgets

-- Every widget accepts any method (unknown ones are no-ops), and keeps what tests look at.
local Widget = {}
local WidgetMeta = {
	__index = function(_, k)
		local m = Widget[k]
		if m then
			return m
		end
		return function() end
	end,
}
local function NewWidget(kind, name)
	local w = setmetatable({ kind = kind, scripts = {}, hooked = {}, events = {}, shown = true, enabled = true, text = "", children = {} }, WidgetMeta)
	if name then
		_G[name] = w
		w.name = name
		w.globalName = name -- GetName's: a feature may set its own .name (Setups' label)
	end
	return w
end
function Widget:SetScript(which, fn)
	self.scripts[which] = fn
end
function Widget:GetScript(which)
	return self.scripts[which]
end
function Widget:RegisterEvent(e)
	self.events[e] = true
end
function Widget:UnregisterEvent(e)
	self.events[e] = nil
end
-- HookScript adds to the script like the client: the set script runs first, then each hook.
function Widget:HookScript(which, fn)
	self.hooked[which] = self.hooked[which] or {}
	table.insert(self.hooked[which], fn)
end
local function RunHooks(self, which)
	for _, fn in ipairs(self.hooked[which] or {}) do
		fn(self)
	end
end
function Widget:Show()
	local was = self.shown
	self.shown = true
	if not was then
		if self.scripts.OnShow then
			self.scripts.OnShow(self)
		end
		RunHooks(self, "OnShow") -- real frames fire OnShow when a hidden frame shows
	end
end
function Widget:Hide()
	local was = self.shown
	self.shown = false
	if was then
		if self.scripts.OnHide then
			self.scripts.OnHide(self) -- real frames fire OnHide when a shown frame hides
		end
		RunHooks(self, "OnHide")
	end
end
function Widget:SetAtlas(a)
	self.atlas = a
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
function Widget:SetChecked(v)
	self.checked = v and true or false
end
function Widget:GetChecked()
	return self.checked
end
function Widget:SetEnabled(v)
	self.enabled = v and true or false
end
function Widget:IsEnabled()
	return self.enabled
end
function Widget:GetName()
	return self.globalName
end
function Widget:CreateFontString()
	return NewWidget("FontString")
end
function Widget:CreateTexture()
	return NewWidget("Texture")
end
-- A click is a hardware event: protected calls made inside it are allowed (see Protected below).
HardwareDepth = 0
function Hardware(fn, ...)
	HardwareDepth = HardwareDepth + 1
	local ok, err = pcall(fn, ...)
	HardwareDepth = HardwareDepth - 1
	if not ok then
		error(err, 0)
	end
end
function Widget:Click()
	if self.scripts.OnClick then
		Hardware(self.scripts.OnClick, self)
	end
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
-- The animation groups made on one region.
function AnimationsOn(region)
	local out = {}
	for _, g in ipairs(Animations) do
		if g.owner == region then
			out[#out + 1] = g
		end
	end
	return out
end

-- Sounds: PlaySound records the id; SOUNDKIT carries the names the polish asks for.
Sounds = {}
function PlaySound(id)
	table.insert(Sounds, id)
end
SOUNDKIT = {
	IG_CHARACTER_INFO_OPEN = 839,
	IG_CHARACTER_INFO_CLOSE = 840,
	IG_MAINMENU_OPTION = 852,
	IG_MAINMENU_OPTION_CHECKBOX_ON = 856,
	IG_MAINMENU_OPTION_CHECKBOX_OFF = 857,
}
function HeardSound(id)
	for _, s in ipairs(Sounds) do
		if s == id then
			return true
		end
	end
	return false
end

CreatedFrames = {}
function CreateFrame(kind, name, parent, template)
	local f = NewWidget(kind, name)
	f.template = template
	table.insert(CreatedFrames, f)
	return f
end
UIParent = NewWidget("Frame")
UISpecialFrames = {}

function FireEvent(e, ...)
	for _, f in ipairs(CreatedFrames) do
		if f.events[e] and f.scripts.OnEvent then
			f.scripts.OnEvent(f, e, ...)
		end
	end
end

Timers = {}
C_Timer = {
	After = function(_, fn)
		table.insert(Timers, fn)
	end,
	NewTicker = function(_, fn)
		local t = { Cancel = function() end }
		return t
	end,
}
function RunTimers()
	local list = Timers
	Timers = {}
	for _, fn in ipairs(list) do
		fn()
	end
end

-- Popups: StaticPopup_Show records the last one; tests accept it with AcceptPopup(text).
StaticPopupDialogs = {}
LastPopup = nil
function StaticPopup_Show(which, text, _, data)
	LastPopup = { which = which, text = text, data = data }
end
function AcceptPopup(text)
	local p = LastPopup
	LastPopup = nil
	local box = NewWidget("EditBox")
	box.text = text or ""
	local dialog = NewWidget("Frame")
	dialog.which, dialog.data = p.which, p.data
	function dialog:GetEditBox()
		return box
	end
	Hardware(StaticPopupDialogs[p.which].OnAccept, dialog, p.data) -- the player clicked Accept
end

-- Tooltip: records what the last OnEnter showed.
GameTooltip = NewWidget("GameTooltip")
GameTooltip.lines = {}
function GameTooltip:SetOwner(owner)
	self.owner, self.lines = owner, {}
end
function GameTooltip:SetText(t)
	self.lines = { t }
end
function GameTooltip:AddLine(t)
	table.insert(self.lines, t)
end
function Hover(widget)
	GameTooltip.lines = {}
	if widget.scripts.OnEnter then
		widget.scripts.OnEnter(widget)
	end
	return GameTooltip.lines
end

-- Settings: same recorder as the other suites.
RegisteredSettings = {}
local function Category(name)
	return { name = name, GetID = function()
		return name
	end }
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
		function s:SetValue(value, immediate)
			SetValueCalls = (SetValueCalls or 0) + 1
			self.immediate = immediate
			self.tbl[self.key] = value -- AddOn settings write their table, then notify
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
function SettingsSet(variable, value)
	local s = RegisteredSettings[variable]
	s.tbl[s.key] = value
	if s.cb then
		s.cb(s, value)
	end
end
SettingsButtons = {}
SettingsPanel = {
	GetLayout = function(_, category)
		return { AddInitializer = function(_, init)
			SettingsButtons[category.name] = init
		end }
	end,
	Hide = function() end,
}
function CreateSettingsButtonInitializer(name, text, onClick)
	return { text = text, click = onClick }
end

SlashCmdList = {}
-- Protected functions run only inside a hardware event (a click or key press). Anywhere else (a
-- timer, an event handler) the live client blocks the call with ADDON_ACTION_BLOCKED and nothing
-- happens: recorded here so a test can assert none were blocked.
BlockedCalls = {}
local function Protected(name, fn)
	return function(...)
		if HardwareDepth == 0 then
			table.insert(BlockedCalls, name)
			return
		end
		return fn(...)
	end
end
C_UI = { Reload = Protected("C_UI.Reload", function()
	Reloaded = true
end) }
C_ClassColor = { GetClassColor = function()
	return nil
end }

-- ---------------------------------------------------------------- player / combat

Player = { name = "Kaptain", realm = "Realm", class = "WARRIOR", level = 10 }
function UnitFullName()
	return Player.name, Player.realm
end
function UnitName()
	return Player.name
end
function UnitClass()
	return Player.class, Player.class
end
function UnitLevel()
	return Player.level
end
function UnitXP()
	return Player.xp or 0
end
function GetMoney()
	return Player.money or 0
end
function GetNormalizedRealmName()
	return Player.realm
end
function UnitGUID()
	if Player.noGuid then
		return nil -- early in a login, before the character is ready
	end
	return Player.guid or ("Player-1-" .. Player.name)
end
InCombat = false
function InCombatLockdown()
	return InCombat
end

-- ---------------------------------------------------------------- action bars / cursor

Actions = {} -- [slot] = { kind, id }
Cursor = nil -- { kind, id }
KnownSpells = {} -- [spellID] = name
SpellByName = {} -- [name] = spellID the player knows under that name
OwnedItems = {} -- [itemID] = true
MountList = {} -- displayed order: { mountID, ... }

function GetActionInfo(slot)
	local a = Actions[slot]
	if a then
		return a[1], a[2]
	end
end
function GetCursorInfo()
	if Cursor then
		return Cursor[1], Cursor[2]
	end
end
function ClearCursor()
	Cursor = nil
end
function PlaceAction(slot)
	local old = Actions[slot]
	Actions[slot] = Cursor
	Cursor = old
end
function PickupAction(slot)
	Cursor = Actions[slot]
	Actions[slot] = nil
end
-- Action Bars 2-8 on/off, per character on the server.
BarToggles = { false, false, false, false, false, false, false }
ForcedBars = false
function GetActionBarToggles()
	return table.unpack(BarToggles)
end
function SetActionBarToggles(...)
	BarToggles = { ... }
end
C_GameRules = {
	IsMultiActionBarVisibilityForced = function()
		return ForcedBars
	end,
}

C_ActionBar = {
	HasAction = function(slot)
		return Actions[slot] ~= nil
	end,
	GetActionText = function(slot)
		local a = Actions[slot]
		if a and a[1] == "macro" then
			return (GetMacroInfo(a[2]))
		end
	end,
}
C_Spell = {
	GetSpellName = function(id)
		return KnownSpells[id] or SpellNameOf[id]
	end,
	-- Forever's PickupSpell takes any spell id, known or not: a shaman's Stormstrike went onto a
	-- paladin's bar (2026-11-16). By name it finds only a spell the player knows.
	PickupSpell = function(x)
		local id = type(x) == "number" and x or SpellByName[x]
		if id then
			Cursor = { "spell", id }
		end
	end,
	-- By name, modeled at its worst: it also resolves a spell the player does not know.
	GetSpellInfo = function(x)
		local id = type(x) == "number" and x or SpellByName[x]
		if not id then
			for sid, name in pairs(SpellNameOf) do
				if name == x then
					id = sid
				end
			end
		end
		if id then
			return { spellID = id, name = KnownSpells[id] or SpellNameOf[id] }
		end
	end,
}
C_SpellBook = {
	IsSpellKnown = function(id)
		return KnownSpells[id] ~= nil
	end,
}
SpellNameOf = {} -- names of spells the player does not know (for capture)

-- ---------------------------------------------------------------- chat windows

-- Each chat window's text size as the game stores it per character: 0 is the default.
CHAT_FRAME_DEFAULT_FONT_SIZE = 14
NUM_CHAT_WINDOWS = 10
ChatSizes = { 0, 0, 0, 0, 0, 0, 0, 0, 0, 0 }
for i = 1, NUM_CHAT_WINDOWS do
	_G["ChatFrame" .. i] = setmetatable({ chatId = i }, {
		__index = function(t, k)
			if k == "GetID" then
				return function()
					return t.chatId
				end
			end
			return function() end
		end,
	})
end
function GetChatWindowInfo(i)
	return "Window " .. i, ChatSizes[i] or 0
end
function FCF_SetChatWindowFontSize(_, frame, size)
	ChatSizes[frame:GetID()] = size
end
-- Global-function form only: the hook runs after the original, like the client's.
function hooksecurefunc(name, fn)
	local original = _G[name]
	_G[name] = function(...)
		original(...)
		fn(...)
	end
end
C_Item = {
	PickupItem = function(id)
		if OwnedItems[id] then
			Cursor = { "item", id }
		end
	end,
}
C_MountJournal = {
	GetNumDisplayedMounts = function()
		return #MountList
	end,
	GetDisplayedMountID = function(i)
		return MountList[i]
	end,
	Pickup = function(i)
		Cursor = { "summonmount", MountList[i] }
	end,
}

-- ---------------------------------------------------------------- macros

AccountMacros, CharMacros = {}, {} -- { name, icon, body }
MacroLimits = { account = 120, char = 18 }
function GetNumMacros()
	return #AccountMacros, #CharMacros
end
function GetMacroInfo(index)
	local m
	if index <= 120 then
		m = AccountMacros[index]
	else
		m = CharMacros[index - 120]
	end
	if m then
		return m.name, m.icon, m.body
	end
end
function GetMacroIndexByName(name)
	for i, m in ipairs(AccountMacros) do
		if m.name == name then
			return i
		end
	end
	for i, m in ipairs(CharMacros) do
		if m.name == name then
			return 120 + i
		end
	end
	return 0
end
function PickupMacro(index)
	if GetMacroInfo(index) then
		Cursor = { "macro", index }
	end
end
function CreateMacro(name, icon, body, perChar)
	local list = perChar and CharMacros or AccountMacros
	if #list >= (perChar and MacroLimits.char or MacroLimits.account) then
		error("too many macros")
	end
	table.insert(list, { name = name, icon = icon, body = body })
	return perChar and (120 + #list) or #list
end

-- ---------------------------------------------------------------- keybindings

BindingCommands = { "MOVEFORWARD", "MOVEBACKWARD", "JUMP", "ACTIONBUTTON1", "ACTIONBUTTON2", "TOGGLEBAG" }
Bound = {} -- [key] = command
BindingSet = 1
SavedBindingSet = nil
SavedSets = {} -- [set] = the keys on disk for that set (a copy, like the client's files)
SaveBindingsCalls = {}
local function CopyBound()
	local c = {}
	for k, v in pairs(Bound) do
		c[k] = v
	end
	return c
end
-- The first change to a loaded set remembers what was on disk, so a test can see what a save wrote.
local function Touch()
	if SavedSets[BindingSet] == nil then
		SavedSets[BindingSet] = CopyBound()
	end
end
local function KeysFor(command)
	local keys = {}
	for k, c in pairs(Bound) do
		if c == command then
			keys[#keys + 1] = k
		end
	end
	table.sort(keys)
	return keys[1], keys[2]
end
function GetNumBindings()
	return #BindingCommands
end
function GetBinding(i)
	local c = BindingCommands[i]
	return c, "category", KeysFor(c)
end
function SetBinding(key, command)
	Touch()
	if command == nil then
		Bound[key] = nil
		return true
	end
	for _, c in ipairs(BindingCommands) do
		if c == command then
			Bound[key] = command
			return true
		end
	end
	return false
end
function SaveBindings(set)
	SavedBindingSet = set
	BindingSet = set
	SaveBindingsCalls[#SaveBindingsCalls + 1] = set
	SavedSets[set] = CopyBound()
end
function LoadBindings(set)
	-- Reads the set back from disk: unsaved in-memory changes are dropped.
	if SavedSets[set] ~= nil then
		Bound = {}
		for k, v in pairs(SavedSets[set]) do
			Bound[k] = v
		end
	end
	BindingSet = set
end
function GetCurrentBindingSet()
	return BindingSet
end

-- ---------------------------------------------------------------- cvars

-- [name] = { value, default, account, character, locked, secure, readOnly }
CVars = {}
CVarHelp = {} -- [name] = help text
function ConsoleGetAllCommands()
	local out = {}
	for name in pairs(CVars) do
		out[#out + 1] = { command = name, commandType = 0, help = CVarHelp[name] or "", category = 0 }
	end
	out[#out + 1] = { command = "reloadui", commandType = 1 }
	table.sort(out, function(a, b)
		return a.command < b.command
	end)
	return out
end
C_CVar = {
	GetCVarInfo = function(name)
		local c = CVars[name]
		if c then
			return c[1], c[2], c[3], c[4], c[5], c[6], c[7]
		end
	end,
	SetCVar = function(name, value)
		local c = CVars[name]
		if c[6] then
			error("secure cvar")
		end
		if RefusedCVars and RefusedCVars[name] then
			return false -- the client refuses and says so with false
		end
		c[1] = tostring(value)
		return true
	end,
}

-- ---------------------------------------------------------------- addons

AddonNames = { "KroolWorldForever", "Questie", "Auctionator", "BugSack" }
AddonOn = {} -- [character] = { [name] = bool }
local function OnFor(char)
	AddonOn[char] = AddonOn[char] or { KroolWorldForever = true, Questie = true, Auctionator = true, BugSack = true }
	return AddonOn[char]
end
C_AddOns = {
	GetNumAddOns = function()
		return #AddonNames
	end,
	GetAddOnInfo = function(i)
		return AddonNames[i]
	end,
	GetAddOnEnableState = function(name, char)
		-- Blizzard's AddonList passes UnitGUID("player"); a name is not a valid character here.
		assert(tostring(char):find("^Player%-"), "addon enable state needs a GUID, got " .. tostring(char))
		return OnFor(char)[name] and 2 or 0
	end,
	EnableAddOn = function(name, char)
		OnFor(char)[name] = true
	end,
	DisableAddOn = function(name, char)
		OnFor(char)[name] = false
	end,
}

-- ---------------------------------------------------------------- edit mode

PresetLayouts = { { layoutName = "Modern", layoutType = 0 }, { layoutName = "Classic", layoutType = 0 } }
EditLayouts = { layouts = {}, activeLayout = 1 } -- saved layouts only, like C_EditMode.GetLayouts()
SaveLayoutsCalls = {}
local function Copy(t)
	if type(t) ~= "table" then
		return t
	end
	local o = {}
	for k, v in pairs(t) do
		o[k] = Copy(v)
	end
	return o
end
EditModePresetLayoutManager = {
	GetCopyOfPresetLayouts = function()
		return Copy(PresetLayouts)
	end,
}
C_EditMode = {
	GetLayouts = function()
		return Copy(EditLayouts)
	end,
	ConvertLayoutInfoToString = function(layout)
		return "LAYOUT:" .. layout.layoutName
	end,
	ConvertStringToLayoutInfo = function(s)
		local name = s:match("^LAYOUT:(.+)$")
		if name then
			return { layoutName = name, layoutType = 1, systems = {} }
		end
	end,
	SaveLayouts = function(info)
		table.insert(SaveLayoutsCalls, Copy(info))
		local saved = {}
		for _, l in ipairs(info.layouts) do
			if l.layoutType ~= 0 then
				saved[#saved + 1] = l
			end
		end
		EditLayouts.layouts = saved
	end,
	OnLayoutAdded = function(index, activate)
		if activate then
			EditLayouts.activeLayout = index
		end
	end,
	SetActiveLayout = function(i)
		EditLayouts.activeLayout = i
	end,
	IsValidLayoutName = function(name)
		return #name > 0 and #name <= 32
	end,
	GetAccountSettings = function()
		local out = {}
		for setting, value in pairs(EditAccount) do
			out[#out + 1] = { setting = setting, value = value }
		end
		return out
	end,
	SetAccountSetting = function(setting, value)
		EditAccount[setting] = value
	end,
}
EditAccount = { [3] = 1, [7] = 1, [24] = 0 } -- ShowTargetAndFocus, ShowCastBar, ShowPetFrame
EditModeManagerFrame = NewWidget("Frame")
EditModeManagerFrame:Hide()
