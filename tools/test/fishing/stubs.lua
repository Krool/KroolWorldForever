-- Minimal Forever client for the One-Button Fishing feature: the Rare Alert stubs (secure button,
-- combat lockdown, CVars, timers) plus bindings, spells, the equipped pole and player state.

__include("rares/stubs.lua")

Enum = { TooltipDataType = { Unit = 2, Item = 0 }, ItemClass = { Weapon = 2 }, ItemWeaponSubclass = { Fishingpole = 20 } }
INVSLOT_MAINHAND = 16

-- The Pole Key is a dropdown (the Rare Alert stubs have no dropdowns).
Settings.VarType.String = "string"
Dropdowns = {}
Settings.CreateDropdown = function(_, setting, options)
	Dropdowns[setting.key] = options()
end
Settings.CreateControlTextContainer = function()
	local c = { data = {} }
	function c:Add(value, label)
		self.data[#self.data + 1] = { value = value, label = label }
	end
	function c:GetData()
		return self.data
	end
	return c
end

CVars.SoftTargetInteract = "1"
CVars.SoftTargetInteractArc = "0"
CVars.SoftTargetInteractRange = "10"
CVars.ActionButtonUseKeyDown = "1"

-- Key bindings: command -> { key1, key2 }
Binds = {}
function GetBindingKey(command)
	local k = Binds[command]
	if k then
		return k[1], k[2]
	end
end

-- Override bindings: a list of { owner, key, target, click, priority, button } in the order set.
-- Combat blocks them, except from secure code (a snippet or the state driver: SecureDepth > 0).
Overrides = {}
SecureDepth = 0
local function Override(owner, key, target, click, priority, button)
	if InCombat and SecureDepth == 0 then
		BlockedCalls[#BlockedCalls + 1] = "Override " .. key
		return
	end
	Overrides[#Overrides + 1] = { owner = owner, key = key, target = target, click = click, priority = priority, button = button }
end
function SetOverrideBinding(owner, priority, key, command)
	Override(owner, key, command, false, priority)
end
function SetOverrideBindingClick(owner, priority, key, buttonName, mouseButton)
	Override(owner, key, buttonName, true, priority, mouseButton)
end
function ClearOverrideBindings(owner)
	if InCombat and SecureDepth == 0 then
		BlockedCalls[#BlockedCalls + 1] = "ClearOverrideBindings"
		return
	end
	for i = #Overrides, 1, -1 do
		if Overrides[i].owner == owner then
			table.remove(Overrides, i)
		end
	end
end
function OverridesOf(owner)
	local out = {}
	for _, o in ipairs(Overrides) do
		if o.owner == owner then
			out[#out + 1] = o
		end
	end
	return out
end

WrappedScripts = {}
function SecureHandlerWrapScript(frame, script, header, body)
	WrappedScripts[#WrappedScripts + 1] = { frame = frame, script = script, header = header, body = body }
end

-- SecureHandlerAttributeTemplate (Blizzard_RestrictedAddOnEnvironment): a protected frame whose
-- "_onattributechanged" snippet runs on every attribute change but "_" ones, with a handle that
-- has the client's binding methods (RestrictedFrames.lua). Addon code cannot set its attributes
-- in combat; the snippet and the state driver can.
local function Handle(f)
	return {
		GetAttribute = function(_, k)
			return f.attrs[k]
		end,
		ClearBindings = function()
			ClearOverrideBindings(f)
		end,
		SetBinding = function(_, priority, key, action)
			SetOverrideBinding(f, priority, key, action)
		end,
		SetBindingClick = function(_, priority, key, name, button)
			if type(name) ~= "string" or name:find(":", 1, true) then
				error("Invalid click target name")
			end
			SetOverrideBindingClick(f, priority, key, name, button)
		end,
	}
end
local function SecureSet(f, k, v)
	f.attrs[k] = v
	local body = f.attrs._onattributechanged
	if type(k) == "string" and k:sub(1, 1) ~= "_" and body then
		-- The restricted environment has no addon globals: an empty one here.
		local chunk = assert(load("local self, name, value = ...\n" .. body, "=snippet", "t", {}))
		SecureDepth = SecureDepth + 1
		local ok, err = pcall(chunk, Handle(f), k, v)
		SecureDepth = SecureDepth - 1
		if not ok then
			error(err)
		end
	end
end
do
	local create = CreateFrame
	function CreateFrame(kind, name, parent, template)
		local f = create(kind, name, parent, template)
		if template == "SecureHandlerAttributeTemplate" then
			f.SetAttribute = function(self, k, v)
				if InCombat and SecureDepth == 0 then
					BlockedCalls[#BlockedCalls + 1] = "SetAttribute " .. tostring(k)
					return
				end
				SecureSet(self, k, v)
			end
		end
		return f
	end
end

-- The state driver (SecureStateDriver.lua): sets "state-<name>" from macro conditions when
-- registered and on each rescan (the client's is every 0.2 s and at once on combat start).
-- DriveStates() is that rescan. Only the conditions the addon uses are modeled; any other errors.
StateDrivers = {}
local function Holds(cond)
	if cond == "combat" then
		return InCombat
	elseif cond == "mounted" then
		return State.mounted
	elseif cond == "swimming" then
		return State.swimming
	elseif cond == "vehicleui" then
		return State.vehicle
	end
	local what = cond:match("^equipped:(.+)$")
	if what then
		return what == "Fishing Poles" and MainHand ~= nil and Subclasses[MainHand] == 20
	end
	error("macro condition not modeled: " .. cond)
end
function SecureCmdOptionParse(values)
	for clause in (values .. ";"):gmatch("([^;]*);") do
		local groups = {}
		local rest = clause:gsub("%[(.-)%]", function(g)
			groups[#groups + 1] = g
			return ""
		end)
		local match = #groups == 0
		for _, g in ipairs(groups) do
			local all = true
			for c in g:gmatch("[^,]+") do
				if not Holds(strtrim(c)) then
					all = false
				end
			end
			match = match or all
		end
		if match then
			return strtrim(rest)
		end
	end
end
local function Resolve(f, attr, values)
	local v = SecureCmdOptionParse(values)
	if v ~= nil and f.attrs[attr] ~= v then
		SecureDepth = SecureDepth + 1
		SecureSet(f, attr, v)
		SecureDepth = SecureDepth - 1
	end
end
function RegisterStateDriver(f, state, values)
	if InCombat then
		BlockedCalls[#BlockedCalls + 1] = "RegisterStateDriver"
		return
	end
	StateDrivers[f] = StateDrivers[f] or {}
	StateDrivers[f]["state-" .. state] = values
	Resolve(f, "state-" .. state, values)
end
function UnregisterStateDriver(f, state)
	if InCombat then
		BlockedCalls[#BlockedCalls + 1] = "UnregisterStateDriver"
		return
	end
	if StateDrivers[f] then
		StateDrivers[f]["state-" .. state] = nil
	end
end
function DriveStates()
	for f, drivers in pairs(StateDrivers) do
		for attr, values in pairs(drivers) do
			Resolve(f, attr, values)
		end
	end
end

-- Spells
KnownSpells = {}
C_SpellBook = {
	IsSpellKnown = function(id)
		return KnownSpells[id] == true
	end,
}

-- The equipped main hand: item id -> weapon subclass
MainHand = nil
Subclasses = { [6256] = 20, [2092] = 15 } -- Fishing Pole, Worn Dagger
function GetInventoryItemID(_, slot)
	if slot == INVSLOT_MAINHAND then
		return MainHand
	end
end
C_Item.GetItemInfoInstant = function(id)
	return id, "Weapon", "Subclass", "INVTYPE_2HWEAPON", 0, 2, Subclasses[id]
end
C_Item.GetItemSubClassInfo = function(class, sub)
	if class == 2 and sub == 20 then
		return "Fishing Poles", false
	end
end

-- Player state, all false/true by default so the double-click is allowed
State = { moving = false, mounted = false, flying = false, falling = false, swimming = false, stealthed = false, vehicle = false, control = true }
Loot = 0
MouseDown = {}
function IsPlayerMoving()
	return State.moving
end
function IsMounted()
	return State.mounted
end
function IsFlying()
	return State.flying
end
function IsFalling()
	return State.falling
end
function IsSwimming()
	return State.swimming
end
function IsStealthed()
	return State.stealthed
end
function UnitHasVehicleUI()
	return State.vehicle
end
function HasFullControl()
	return State.control
end
function GetNumLootItems()
	return Loot
end
function IsMouseButtonDown(b)
	return MouseDown[b] == true
end
-- What the mouse is over: nil = the game world, or a window's frame (a bag slot, a vendor item).
WorldFrame = { name = "WorldFrame" }
MouseFocus = nil
function GetMouseFoci()
	return { MouseFocus or WorldFrame }
end
Channel = nil -- spell id of the running channel
function UnitChannelInfo()
	if Channel then
		return "Fishing", "Fishing", 1, 0, 0, false, false, Channel
	end
end
