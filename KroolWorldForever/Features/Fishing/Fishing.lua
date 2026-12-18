-- One-Button Fishing: one key casts the line and, while the line is out, the same key reels the
-- bite in. With a fishing pole in your main hand, a double right-click does the same.
--
-- Casting and reeling always come from your own key press or click. The key is a CLICK binding on
-- a secure button that casts Fishing (the game itself refuses without a pole). While the line is
-- out the addon only re-points your keys at "interact with target" (and turns on the soft-target
-- CVars that find the bobber); when the line is in, everything goes back. Bindings, attributes
-- and CVars change only out of combat; what combat holds up waits for it to end.
--
-- The Pole Key (0.31.0; owner's request, 2026-12-02: "space bar ... only when my fishing rod is
-- out") is a key that keeps its own job (Space jumps) and fishes only while a pole is equipped. It
-- cannot be a Key Bindings entry, which would take Space from Jump for good, so it is an override
-- binding on a secure frame. A state driver (secure macro conditions) turns it on with a pole and
-- off in combat, mounted, swimming or in a vehicle; the frame's own snippet sets the binding. In
-- combat the driver only ever turns it off, so a weapon swap mid-fight gives Space back to Jump.
--
-- Mechanics follow BetterFishing (third-party, proven on Forever); this is a fresh write. Unlike
-- it, the key is a CLICK binding, so it casts on the first press (no "arm, then cast" step).

local _, root = ...
local ns = root.Feature("fishing")

local BUTTON = root.ID.prefix .. "FishButton"
local REEL_OWNER = root.ID.prefix .. "FishReel" -- owns the reel overrides
local POLE_OWNER = root.ID.prefix .. "FishPoleKey" -- owns the Pole Key's override (secure)
local BINDING = "CLICK " .. BUTTON .. ":LeftButton"
-- The Pole Key's choices: keys with a job of their own that comes back without a pole.
local POLE_KEYS = {
	{ value = "none", label = "None" },
	{ value = "SPACE", label = "Space Bar" },
	{ value = "BUTTON3", label = "Middle Mouse Button" },
	{ value = "BUTTON4", label = "Mouse Button 4" },
	{ value = "BUTTON5", label = "Mouse Button 5" },
}
-- Runs in the secure environment on every change to the driver's state or the frame's own
-- attributes, so the driver can take the key back in combat. "reel" is set while the reel keys
-- are on (the line is out, or its loot window is open), out of combat only.
local POLE_SNIPPET = ([[
	if name ~= "state-pole" and name ~= "polekey" and name ~= "reel" then
		return
	end
	self:ClearBindings()
	local key = self:GetAttribute("polekey")
	if not key or self:GetAttribute("state-pole") ~= "on" then
		return
	end
	if self:GetAttribute("reel") then
		self:SetBinding(true, key, "INTERACTTARGET")
	else
		self:SetBindingClick(true, key, %q, "LeftButton")
	end
]]):format(BUTTON)
-- Fishing ranks and variants; the highest one the character knows is cast (tried from the end).
local CAST_IDS = { 7620, 7731, 7732, 18248, 33095, 51294, 88868, 110410, 131474, 158743 }
local IS_FISHING = {}
for _, id in ipairs(CAST_IDS) do
	IS_FISHING[id] = true
end
-- Soft-target settings that make the bobber the interact target.
local REEL_CVARS = { { "SoftTargetInteract", 3 }, { "SoftTargetInteractArc", 2 }, { "SoftTargetInteractRange", 60 } }
local DOUBLE_MIN, DOUBLE_MAX = 0.04, 0.4 -- seconds between the two right-clicks
local DEBOUNCE = 0.5 -- after acting, ignore clicks this long
local CLICK_GRACE = 0.3 -- a double-click's cast override is cleared this long after the mouse up
local LOOT_WAIT = 0.3 -- after the line comes in, how long the reel keys wait for a loot window

-- Key Bindings > AddOns (Bindings.xml). The header is set by Rare Alert too; same text. A
-- standalone's header is its own title, so every "where to bind" text is built from HEADER.
local HEADER = root.ID.standalone and root.ID.title or "Krool World"
local WHERE_TO_BIND = "Key Bindings > AddOns > " .. HEADER
_G["BINDING_HEADER_" .. root.ID.slashId] = HEADER
_G["BINDING_NAME_" .. BINDING] = "Fish: Cast Or Reel In"

local button, reelOwner
local poleFrame -- the Pole Key's secure frame, built when a key is first chosen
local poleDriven = false -- its state driver is registered
local reelOn = false -- the reel overrides are set (mirrored to the pole frame's "reel")
local reeling = false -- a fishing channel is running (by our events)
local stopping = false -- the line is in; the reel keys wait for the loot window (or LOOT_WAIT)
local lootOpen = false
local clickBound = false -- BUTTON2 is overridden by a double-click
local interactBound = false -- ... to INTERACTTARGET (cleared on the mouse up)
local dirty = false -- something waits for combat to end
local lastDown, lastAct = nil, nil
local retry = false

local function Secret(v)
	return issecretvalue ~= nil and issecretvalue(v) and true or false
end

local function InCombat()
	return InCombatLockdown and InCombatLockdown() and true or false
end

local function Now()
	return GetTime and GetTime() or 0
end

-- A value from the client, or nil when the call fails or the value is secret.
local function Read(fn, ...)
	if type(fn) ~= "function" then
		return nil
	end
	local ok, v = pcall(fn, ...)
	if not ok or Secret(v) then
		return nil
	end
	return v
end

-- true when the condition holds or cannot be told (secret): the safe answer for a "not while" test.
local function Is(fn, ...)
	if type(fn) ~= "function" then
		return false
	end
	local ok, v = pcall(fn, ...)
	if not ok then
		return false
	end
	if Secret(v) then
		return true
	end
	return v and true or false
end

local function BindingKeys()
	local ok, a, b = pcall(GetBindingKey, BINDING)
	if not ok then
		return nil, nil
	end
	if type(a) ~= "string" or a == "" then
		a = nil
	end
	if type(b) ~= "string" or b == "" then
		b = nil
	end
	return a, b
end

local function CastId()
	if not (C_SpellBook and C_SpellBook.IsSpellKnown) then
		return nil
	end
	for i = #CAST_IDS, 1, -1 do
		if Read(C_SpellBook.IsSpellKnown, CAST_IDS[i]) == true then
			return CAST_IDS[i]
		end
	end
	return nil
end

local function PoleEquipped()
	local slot = INVSLOT_MAINHAND or 16
	local itemId = Read(GetInventoryItemID, "player", slot)
	if type(itemId) ~= "number" or not (C_Item and C_Item.GetItemInfoInstant) then
		return false
	end
	local ok, _, _, _, _, _, _, subclass = pcall(C_Item.GetItemInfoInstant, itemId)
	if not ok or Secret(subclass) then
		return false
	end
	local pole = Enum and Enum.ItemWeaponSubclass and Enum.ItemWeaponSubclass.Fishingpole
	return pole ~= nil and subclass == pole
end

-- Is a fishing channel running? true / false, or nil when the client will not say.
local function ChannelFishing()
	if type(UnitChannelInfo) ~= "function" then
		return nil
	end
	local ok, name, _, _, _, _, _, _, id = pcall(UnitChannelInfo, "player")
	if not ok or Secret(name) or Secret(id) then
		return nil
	end
	if name == nil then
		return false
	end
	if type(id) ~= "number" then
		return nil
	end
	return IS_FISHING[id] == true
end

-- The channel wins when it is readable: a missed CHANNEL_STOP (a loading screen mid-channel) must
-- not leave `reeling` true for the rest of the session.
local function IsFishing()
	local ch = ChannelFishing()
	if ch ~= nil then
		return ch
	end
	return reeling
end

-- -------------------------------------------------------------------- CVars

local function GetCVarValue(name)
	if not (C_CVar and C_CVar.GetCVar) then
		return nil
	end
	local v = Read(C_CVar.GetCVar, name)
	return type(v) == "string" and v or nil
end

-- cvar -> { orig = value before us, mine = the value we set, as the client reads it back }. Kept in
-- the saved variables: a reload or disconnect while the line is out (or in combat, when the
-- restore has to wait) leaves our values in Config.wtf, and the next load puts the originals back.
-- A crash writes no saved variables, so nothing can be put back after one.
local function Held()
	if type(ns.db) ~= "table" then
		return {}
	end
	if type(ns.db.held) ~= "table" then
		ns.db.held = {}
	end
	return ns.db.held
end

local function HoldCVars()
	local held = Held()
	for _, c in ipairs(REEL_CVARS) do
		local name, want = c[1], tostring(c[2])
		local cur = GetCVarValue(name)
		if held[name] then
			if cur ~= held[name].mine then
				held[name].mine = nil -- the player changed it while we hold it: leave their value
			end
		elseif cur ~= nil then
			held[name] = { orig = cur, mine = want }
		end
		if held[name] and held[name].mine and C_CVar and C_CVar.SetCVar then
			pcall(C_CVar.SetCVar, name, want)
			-- The client may store it in its own form ("60.000000"): compare against what it reads back.
			held[name].mine = GetCVarValue(name) or want
		end
	end
end

-- The values we are holding the soft-interact CVars away from: { [cvar] = original } while the
-- bobber is out, nil otherwise. Setups' snapshot reads it so it never records our temporary values.
function ns.HeldCVars()
	local out
	for name, h in pairs(Held()) do
		if h.mine ~= nil then
			out = out or {}
			out[name] = h.orig
		end
	end
	return out
end

-- Puts back what we changed, unless the player has changed it since. Out of combat only.
local function RestoreCVars()
	if InCombat() then
		return false
	end
	local held = Held()
	for name, h in pairs(held) do
		if h.mine ~= nil and GetCVarValue(name) == h.mine and C_CVar and C_CVar.SetCVar then
			pcall(C_CVar.SetCVar, name, h.orig)
		end
		held[name] = nil
	end
	return true
end

-- -------------------------------------------------------------------- the button

-- The button acts on the press, whatever ActionButtonUseKeyDown says (its "useOnKeyDown" attribute
-- wins over the CVar: SecureActionButton_ShouldUseOnKeyDown). The release then does nothing, so the
-- reel key's release cannot recast, and the double-click override is spent on the press.
-- Clears the double-click override after its one click. It runs in the secure environment, so it
-- works in combat too.
local CLEAR_SNIPPET = [[
	if down then
		self:ClearBindings()
	end
]]

local function Build()
	if button then
		return button
	end
	if InCombat() then
		return nil
	end
	local b = CreateFrame("Button", BUTTON, UIParent, "SecureActionButtonTemplate")
	b:RegisterForClicks("AnyUp", "AnyDown")
	b:SetAttribute("useOnKeyDown", true)
	b:SetAttribute("type1", "spell")
	if SecureHandlerWrapScript then
		SecureHandlerWrapScript(b, "PostClick", b, CLEAR_SNIPPET)
	end
	reelOwner = reelOwner or CreateFrame("Frame", REEL_OWNER, UIParent)
	button = b
	return b
end

-- Points the button at the first fishing spell the character knows (nothing while the feature is
-- off). Out of combat only; combat sets `dirty`.
local function SyncButton()
	if InCombat() then
		dirty = true
		return
	end
	local b = Build()
	if not b then
		dirty = true
		return
	end
	b:SetAttribute("spell1", ns.enabled and CastId() or nil)
end

-- -------------------------------------------------------------------- the Pole Key

-- The key the player picked and its label, or nil for none (or a value not in the list).
local function PoleKey()
	local k = type(ns.db) == "table" and ns.db.poleKey or nil
	if k == "none" then
		return nil
	end
	for _, c in ipairs(POLE_KEYS) do
		if c.value == k then
			return k, c.label
		end
	end
	return nil
end

-- The client's name for fishing poles, as [equipped:] matches it (localized).
local function PoleTypeName()
	local class = Enum and Enum.ItemClass and Enum.ItemClass.Weapon
	local sub = Enum and Enum.ItemWeaponSubclass and Enum.ItemWeaponSubclass.Fishingpole
	if class and sub and C_Item and C_Item.GetItemSubClassInfo then
		local name = Read(C_Item.GetItemSubClassInfo, class, sub)
		if type(name) == "string" and name ~= "" and not name:find("[%[%];,]") then
			return name
		end
	end
	return "Fishing Poles"
end

-- On with a pole in the main hand, except where the key's own job matters more: Space jumps,
-- swims up and flies up. Combat comes first, so a mid-fight weapon swap needs no insecure code.
local function PoleCondition()
	return "[combat][mounted][swimming][vehicleui] off; [equipped:" .. PoleTypeName() .. "] on; off"
end

local function BuildPole()
	if poleFrame then
		return poleFrame
	end
	if InCombat() or type(RegisterStateDriver) ~= "function" then
		return nil
	end
	local f = CreateFrame("Frame", POLE_OWNER, UIParent, "SecureHandlerAttributeTemplate")
	f:SetAttribute("_onattributechanged", POLE_SNIPPET)
	poleFrame = f
	return f
end

-- Mirrors the reel overrides onto the pole frame, so the Pole Key reels while the line is out.
local function SetPoleReel()
	if poleFrame and not InCombat() then
		poleFrame:SetAttribute("reel", reelOn or nil)
	end
end

-- Points the pole frame at the chosen key (nothing while the feature is off), with the driver
-- registered only while there is a key. Out of combat only; combat sets `dirty`.
local function SyncPole()
	local key = ns.enabled and (PoleKey()) or nil
	if not key and not poleFrame then
		return
	end
	if InCombat() then
		dirty = true
		return
	end
	local f = BuildPole()
	if not f then
		return
	end
	f:SetAttribute("reel", reelOn or nil)
	f:SetAttribute("polekey", key)
	if key and not poleDriven then
		RegisterStateDriver(f, "pole", PoleCondition())
		poleDriven = true
	elseif not key and poleDriven then
		UnregisterStateDriver(f, "pole")
		poleDriven = false
	end
end

-- -------------------------------------------------------------------- overrides

local function ClearReel()
	if reelOwner then
		ClearOverrideBindings(reelOwner)
	end
	reelOn = false
	SetPoleReel()
end

local function ClearClick()
	if button then
		ClearOverrideBindings(button)
	end
	clickBound, interactBound = false, false
end

-- The line is out: my keys reel the bite in.
local function StartReel()
	if InCombat() then
		return
	end
	Build()
	reeling, stopping = true, false
	HoldCVars()
	if reelOwner then
		ClearOverrideBindings(reelOwner) -- a recast while the last line's keys still wait: set them once
	end
	local k1, k2 = BindingKeys()
	for _, key in ipairs({ k1 or false, k2 or false }) do
		if key then
			SetOverrideBinding(reelOwner, true, key, "INTERACTTARGET")
		end
	end
	reelOn = true
	SetPoleReel() -- the Pole Key reels too
end

-- The line is in (or the feature went off): everything back. Combat defers it.
local function StopReel()
	reeling, stopping = false, false
	if InCombat() then
		dirty = true
		return
	end
	ClearReel()
	RestoreCVars()
end

-- The line came in. The reel keys stay on "interact" until the catch's loot window closes (or
-- LOOT_WAIT passes with none), so pressing the key again over the loot does not cast a new line.
local function LineIn()
	reeling, stopping = false, true
	if not (C_Timer and C_Timer.After) then
		StopReel()
		return
	end
	C_Timer.After(LOOT_WAIT, function()
		if stopping and not reeling and not lootOpen and (Read(GetNumLootItems) or 0) == 0 then
			StopReel()
		end
	end)
end

local function Cleanup()
	if InCombat() then
		dirty = true
		return false
	end
	dirty, stopping = false, false
	ClearReel()
	ClearClick()
	RestoreCVars()
	SyncButton()
	SyncPole()
	return true
end

-- -------------------------------------------------------------------- double right-click

local function CanFish()
	if IsMouseButtonDown and Is(IsMouseButtonDown, "LeftButton") then
		return false
	end
	if InCombat() then
		return false
	end
	if (Read(GetNumLootItems) or 0) ~= 0 then
		return false
	end
	if Is(IsPlayerMoving) or Is(IsMounted) or Is(IsFlying) or Is(IsFalling) or Is(IsSwimming) or Is(IsStealthed) then
		return false
	end
	if Is(UnitHasVehicleUI, "player") then
		return false
	end
	if type(HasFullControl) == "function" and Read(HasFullControl) ~= true then
		return false
	end
	return true
end

-- The mouse is over the game world, not a window: a click a frame (bags, a vendor) takes never
-- reaches a binding, so an override set for it would wait for the next right-click anywhere.
local function OverWorld()
	if type(GetMouseFoci) ~= "function" then
		return false
	end
	local ok, foci = pcall(GetMouseFoci)
	if not ok or type(foci) ~= "table" then
		return false
	end
	local top = foci[1]
	return top == nil or top == WorldFrame
end

local function OnMouseDown(_, which)
	if Secret(which) or which ~= "RightButton" then
		return
	end
	if not ns.db.doubleClick or not PoleEquipped() or not OverWorld() then
		lastDown = nil
		return
	end
	local now = Now()
	local gap = lastDown and (now - lastDown) or nil
	lastDown = now
	if not gap or gap < DOUBLE_MIN or gap > DOUBLE_MAX then
		return
	end
	if lastAct and now - lastAct < DEBOUNCE then
		return
	end
	if not CanFish() then
		return
	end
	if IsFishing() then
		Build()
		if not button then
			return
		end
		SetOverrideBinding(button, true, "BUTTON2", "INTERACTTARGET")
		clickBound, interactBound = true, true
		lastDown, lastAct = nil, now
	elseif CastId() then
		SyncButton()
		if not button or InCombat() then
			return
		end
		SetOverrideBindingClick(button, true, "BUTTON2", BUTTON)
		clickBound = true
		lastDown, lastAct = nil, now
	end
end

-- A cast override the snippet did not spend (the click went somewhere else) is taken back shortly
-- after the button comes up, so it can never wait for a later right-click.
local function ClearUnspentClick()
	if not clickBound or interactBound then
		return
	end
	if InCombat() then
		dirty = true
		return
	end
	ClearClick()
end

local function OnMouseUp(_, which)
	if Secret(which) or which ~= "RightButton" then
		return
	end
	if clickBound and not interactBound then
		if C_Timer and C_Timer.After then
			C_Timer.After(CLICK_GRACE, ClearUnspentClick)
		end
		return
	end
	if not interactBound then
		return
	end
	if InCombat() then
		dirty = true
		return
	end
	ClearClick()
end

-- -------------------------------------------------------------------- definition

ns.title = "One-Button Fishing"
ns.description = "One key casts your line and reels in the bite: set it in " .. WHERE_TO_BIND .. ". "
	.. "With a fishing pole in your main hand a double right-click does the same, and so does the Pole Key you pick (such as Space Bar), which keeps its usual job without a pole. "
	.. "Every cast and reel is your own key press or click; the addon only re-points keys, and only out of combat (a fight gives the Pole Key back to its usual job)."
ns.icon = "Interface\\Icons\\Trade_Fishing"
ns.blurb = "One key to cast and reel in"
ns.options = {
	{
		key = "doubleClick",
		type = "toggle",
		label = "Double Right-Click To Fish",
		tooltip = "While a fishing pole is in your main hand, a quick double right-click casts, and reels in when the line is out. Not while moving, mounted, swimming, stealthed, in a vehicle or in combat.",
		default = true,
	},
	{
		key = "poleKey",
		type = "choice",
		label = "Pole Key",
		tooltip = "A key that casts and reels in only while a fishing pole is in your main hand. Without a pole it keeps its usual job, so Space Bar still jumps. It also keeps its job in combat and while mounted, swimming or in a vehicle. Works alongside the key from Key Bindings.",
		default = "none",
		choices = POLE_KEYS,
	},
}
ns.slash = { "/kwfish" }

function ns.HubStatus()
	local key = BindingKeys()
	local _, pole = PoleKey()
	local line
	if key and pole then
		line = "Key: " .. key .. ", " .. pole .. " with a pole"
	elseif key then
		line = "Key: " .. key
	elseif pole then
		line = "Key: " .. pole .. " with a pole"
	else
		line = "No key: set one in Key Bindings"
	end
	return "|cffaaaaaa" .. line .. "  ·  " .. (PoleEquipped() and "pole equipped" or "no pole equipped") .. "|r"
end

function ns.OnSlash(msg)
	local key = BindingKeys()
	local _, pole = PoleKey()
	if key then
		ns:Print("press " .. key .. " to cast, and again to reel in")
	elseif not pole then
		ns:Print("no key yet: set one in " .. WHERE_TO_BIND .. ", or pick a Pole Key in the options")
	end
	if pole then
		ns:Print(pole .. " casts and reels in while a fishing pole is equipped (not in combat, mounted, swimming or in a vehicle)")
	end
	print("  fishing pole: " .. (PoleEquipped() and "equipped" or "not equipped") .. "; double right-click " .. (ns.db.doubleClick and "on" or "off"))
end

-- Combat held something up while the feature was off: no events reach it, so look again.
local function Retry()
	retry = false
	if reeling then
		return
	end
	if Cleanup() then
		return
	end
	if not ns.enabled and C_Timer then
		retry = true
		C_Timer.After(2, Retry)
	end
end

-- Values held when the last session ended (a reload with the line out, or a logout in
-- combat): put the originals back, unless a line is out right now.
local function RestoreLeftovers()
	if next(Held()) == nil or reeling or IsFishing() then
		return
	end
	if not RestoreCVars() then
		dirty = true
		-- A disabled feature gets no events, so `dirty` alone would wait for the next load.
		if not ns.enabled and not retry and C_Timer then
			retry = true
			C_Timer.After(2, Retry)
		end
	end
end

-- Saved variables are ready, on or off: an earlier session's leftovers go back either way.
function ns.OnLoad()
	RestoreLeftovers()
end

-- A reload with the line out: the channel runs on, but PLAYER_LOGOUT put everything back, so the
-- key would recast. Point it at the bobber again.
local function Rearm()
	if not reeling and not InCombat() and ChannelFishing() == true then
		StartReel()
	end
end

function ns.OnEnable()
	SyncButton()
	SyncPole()
	RestoreLeftovers()
	Rearm()
end

function ns.OnDisable()
	reeling = false
	lastDown = nil
	-- Off, it hears no LOOT_CLOSED: a loot window open now would leave this set, and the next line that comes in
	-- with nothing to loot would keep the key on interact (0.58.1).
	lootOpen = false
	if not Cleanup() and not retry and C_Timer then
		retry = true
		C_Timer.After(2, Retry)
	end
end

function ns.OnOptionChanged(key)
	if key == "poleKey" then
		SyncPole()
	elseif key == "doubleClick" and not ns.db.doubleClick then
		lastDown = nil
		if clickBound then
			if InCombat() then
				dirty = true
			else
				ClearClick()
			end
		end
	end
end

ns:RegisterEvent("SPELLS_CHANGED", function()
	SyncButton()
end)
ns:RegisterEvent("PLAYER_REGEN_ENABLED", function()
	if dirty then
		dirty = false
		if clickBound then
			ClearClick() -- the right button came up in combat, or a cast override went unspent
		end
		if reeling then
			SyncButton() -- still fishing: keep the reel keys, only the button and Pole Key catch up
			SyncPole()
		else
			Cleanup()
		end
	end
end)
ns:RegisterEvent("UNIT_SPELLCAST_CHANNEL_START", function(_, unit, _, spellId)
	if Secret(unit) or unit ~= "player" or Secret(spellId) or not IS_FISHING[spellId] then
		return
	end
	StartReel()
end)
ns:RegisterEvent("UNIT_SPELLCAST_CHANNEL_STOP", function(_, unit, _, spellId)
	if Secret(unit) or unit ~= "player" or Secret(spellId) or not IS_FISHING[spellId] then
		return
	end
	LineIn()
end)
-- A loading screen can swallow CHANNEL_STOP (or the channel may only read after a reload):
-- settle `reeling` against the channel itself.
ns:RegisterEvent("PLAYER_ENTERING_WORLD", function()
	local ch = ChannelFishing()
	if reeling and ch == false then
		StopReel()
	elseif ch == true then
		Rearm()
	end
end)
ns:RegisterEvent("LOOT_OPENED", function()
	lootOpen = true
end)
ns:RegisterEvent("LOOT_CLOSED", function()
	lootOpen = false
	if stopping and not reeling then
		StopReel()
	end
end)
-- In combat the restore cannot run: the values stay in the saved variables for the next load.
ns:RegisterEvent("PLAYER_LOGOUT", function()
	reeling, stopping = false, false
	if not InCombat() then
		pcall(ClearReel) -- protected in combat; override bindings end with the session anyway
	end
	pcall(RestoreCVars)
end)
ns:RegisterEvent("GLOBAL_MOUSE_DOWN", OnMouseDown)
ns:RegisterEvent("GLOBAL_MOUSE_UP", OnMouseUp)
