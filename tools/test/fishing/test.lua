-- One-Button Fishing behavior checks. Runs after stubs.lua and the whole bundle.

local failures, count = 0, 0
local realPrint = print
local function check(label, got, want)
	count = count + 1
	if got ~= want then
		failures = failures + 1
		realPrint("FAIL: " .. label .. " (got " .. tostring(got) .. ", want " .. tostring(want) .. ")")
	else
		realPrint("ok:   " .. label)
	end
end
local function quiet(fn)
	print = function() end
	local ok, err = pcall(fn)
	print = realPrint
	if not ok then
		error(err)
	end
end

local ns = __ns.features.fishing
local BINDING = "CLICK KroolWorldForeverFishButton:LeftButton"
local function Button()
	return _G.KroolWorldForeverFishButton
end
local function Reel()
	return _G.KroolWorldForeverFishReel
end
local function Targets(list)
	local out = {}
	for _, o in ipairs(list) do
		out[#out + 1] = o.key .. "=" .. o.target
	end
	return table.concat(out, ",")
end
local function ChannelStart(id)
	Channel = id
	FireEvent("UNIT_SPELLCAST_CHANNEL_START", "player", "cast-guid", id)
end
-- The line comes in and no loot window opens: the reel keys go after their short wait.
local function LineIn(id)
	Channel = nil
	FireEvent("UNIT_SPELLCAST_CHANNEL_STOP", "player", "cast-guid", id)
end
local function ChannelStop(id)
	LineIn(id)
	Clock = Clock + 1
	RunTimers()
end
local function RightDown(gap)
	Clock = Clock + gap
	FireEvent("GLOBAL_MOUSE_DOWN", "RightButton")
end
local function RightUp()
	FireEvent("GLOBAL_MOUSE_UP", "RightButton")
end
local function DoubleClick()
	Clock = Clock + 5 -- past any debounce
	RightDown(0)
	RightDown(0.2)
end
local function reset()
	InCombat = false
	BlockedCalls = {}
	Channel = nil
	MainHand = nil
	Loot = 0
	MouseDown = {}
	MouseFocus = nil
	for k in pairs(State) do
		State[k] = false
	end
	State.control = true
	ns.db.doubleClick = true
end

-- ---------------------------------------------------------------- lifecycle
KnownSpells[7620] = true
Binds[BINDING] = { "F", "SHIFT-F" }
FireEvent("ADDON_LOADED", "KroolWorldForever")
local db = KroolWorldForeverDB.features.fishing
check("feature slice created", type(db), "table")
check("on by default", db.enabled, true)
check("double-click on by default", db.doubleClick, true)
quiet(function()
	FireEvent("PLAYER_LOGIN")
end)
check("enabled after login", ns.enabled, true)
check("key binding named", _G["BINDING_NAME_" .. BINDING], "Fish: Cast Or Reel In")
check("binding header shared", BINDING_HEADER_KROOLWORLDFOREVER, "Krool World")
check("button built", type(Button()), "table")
check("button casts a spell on left click", Button().attrs.type1, "spell")
check("button casts Fishing", Button().attrs.spell1, 7620)
check("click-clearing snippet wrapped on PostClick", WrappedScripts[1] and WrappedScripts[1].script, "PostClick")
check("snippet spends the override on the press", WrappedScripts[1].body:find("if down then", 1, true) ~= nil, true)
check("the button acts on the press, whatever ActionButtonUseKeyDown says", Button().attrs.useOnKeyDown, true)
check("hub icon is a file path", ns.icon, "Interface\\Icons\\Trade_Fishing")
check("hub card shows the key", ns.HubStatus():find("Key: F", 1, true) ~= nil, true)
check("hub card shows no pole", ns.HubStatus():find("no pole equipped", 1, true) ~= nil, true)
MainHand = 6256
check("hub card shows the pole", ns.HubStatus():find("pole equipped", 1, true) ~= nil and ns.HubStatus():find("no pole", 1, true) == nil, true)
MainHand = nil
Binds[BINDING] = nil
check("hub card says to bind a key", ns.HubStatus():find("No key: set one in Key Bindings", 1, true) ~= nil, true)
Binds[BINDING] = { "F", "SHIFT-F" }

-- ---------------------------------------------------------------- the spell
KnownSpells[7620] = false
KnownSpells[131474], KnownSpells[7732] = true, true
FireEvent("SPELLS_CHANGED")
check("the highest known rank wins", Button().attrs.spell1, 131474)
InCombat = true
KnownSpells[131474] = false
BlockedCalls = {}
FireEvent("SPELLS_CHANGED")
check("combat: attributes untouched", Button().attrs.spell1, 131474)
check("combat: nothing blocked (never tried)", #BlockedCalls, 0)
InCombat = false
FireEvent("PLAYER_REGEN_ENABLED")
check("after combat: attributes catch up", Button().attrs.spell1, 7732)
KnownSpells[7732] = false
FireEvent("SPELLS_CHANGED")
check("no known spell: nothing to cast", Button().attrs.spell1, nil)
KnownSpells[7620] = true
FireEvent("SPELLS_CHANGED")
check("learned again", Button().attrs.spell1, 7620)

-- ---------------------------------------------------------------- reeling in
reset()
CVars.SoftTargetInteract, CVars.SoftTargetInteractArc, CVars.SoftTargetInteractRange = "1", "0", "10"
ChannelStart(12345)
check("a channel that is not fishing is ignored", #Overrides, 0)
ChannelStart(7620)
check("reel: every bound key goes to INTERACTTARGET", Targets(OverridesOf(Reel())), "F=INTERACTTARGET,SHIFT-F=INTERACTTARGET")
check("reel: SoftTargetInteract 3", CVars.SoftTargetInteract, "3")
check("reel: SoftTargetInteractArc 2", CVars.SoftTargetInteractArc, "2")
check("reel: SoftTargetInteractRange 60", CVars.SoftTargetInteractRange, "60")
check("reel: nothing on the click owner", #OverridesOf(Button()), 0)
local heldNow = ns.HeldCVars()
check("held: the originals are exposed while the bobber is out", heldNow and heldNow.SoftTargetInteract .. heldNow.SoftTargetInteractArc .. heldNow.SoftTargetInteractRange, "1010")
ChannelStop(7620)
check("held: nothing exposed once restored", ns.HeldCVars(), nil)
check("stop: overrides cleared", #Overrides, 0)
check("stop: SoftTargetInteract restored", CVars.SoftTargetInteract, "1")
check("stop: SoftTargetInteractArc restored", CVars.SoftTargetInteractArc, "0")
check("stop: SoftTargetInteractRange restored", CVars.SoftTargetInteractRange, "10")

-- a second cast keeps the player's original values, not ours
ChannelStart(7620)
ChannelStart(7620)
ChannelStop(7620)
check("recast: still restores the original", CVars.SoftTargetInteractRange, "10")

-- combat defers the clearing
ChannelStart(7620)
InCombat = true
BlockedCalls = {}
ChannelStop(7620)
check("combat: stop does not touch bindings", #BlockedCalls, 0)
check("combat: reel overrides still there", #Overrides, 2)
check("combat: CVars still held", CVars.SoftTargetInteract, "3")
InCombat = false
FireEvent("PLAYER_REGEN_ENABLED")
check("combat over: overrides cleared", #Overrides, 0)
check("combat over: CVars restored", CVars.SoftTargetInteractRange, "10")

-- a cast that starts in combat sets nothing
InCombat = true
BlockedCalls = {}
ChannelStart(7620)
check("channel start in combat: no overrides", #Overrides, 0)
check("channel start in combat: CVars untouched", CVars.SoftTargetInteract, "1")
check("channel start in combat: nothing attempted", #BlockedCalls, 0)
InCombat = false
Channel = nil

-- a CVar the player changed while we held it survives the restore
ChannelStart(7620)
CVars.SoftTargetInteractRange = "25"
ChannelStop(7620)
check("player's own value kept", CVars.SoftTargetInteractRange, "25")
check("untouched ones still restored", CVars.SoftTargetInteract, "1")
CVars.SoftTargetInteractRange = "10"

-- logout restores
ChannelStart(7620)
FireEvent("PLAYER_LOGOUT")
check("logout: CVars restored", CVars.SoftTargetInteract, "1")
check("logout: overrides cleared", #Overrides, 0)
Channel = nil

-- a session that ends in combat with the line out: the next load puts the originals back
ChannelStart(7620)
InCombat = true
BlockedCalls = {}
FireEvent("PLAYER_LOGOUT")
check("logout in combat: nothing protected attempted", #BlockedCalls, 0)
check("logout in combat: CVars stay (the restore cannot run)", CVars.SoftTargetInteract, "3")
check("logout in combat: the originals are in the saved variables", db.held and db.held.SoftTargetInteract and db.held.SoftTargetInteract.orig, "1")
InCombat = false
Channel = nil
Overrides = {} -- the session ended: the client drops override bindings by itself
ns.OnLoad()
check("next load: originals restored", CVars.SoftTargetInteract .. CVars.SoftTargetInteractArc .. CVars.SoftTargetInteractRange, "1010")
check("next load: nothing left held", next(db.held), nil)

-- the client may store a value in its own form: the restore still recognizes ours
local realSet = C_CVar.SetCVar
C_CVar.SetCVar = function(name, value)
	if name == "SoftTargetInteractRange" and not InCombat then
		CVars[name] = ("%.6f"):format(tonumber(value))
		return true
	end
	return realSet(name, value)
end
CVars.SoftTargetInteractRange = "10.000000"
ChannelStart(7620)
check("client form: stored as the client writes it", CVars.SoftTargetInteractRange, "60.000000")
ChannelStop(7620)
check("client form: still restored", CVars.SoftTargetInteractRange, "10.000000")
C_CVar.SetCVar = realSet
CVars.SoftTargetInteractRange = "10"

-- the catch's loot window: the reel keys wait for it, so the key does not cast over the loot
ChannelStart(7620)
LineIn(7620)
check("line in: the reel keys stay a moment", #OverridesOf(Reel()), 2)
FireEvent("LOOT_OPENED")
Loot = 1
Clock = Clock + 1
RunTimers()
check("loot window open: the key still interacts", #OverridesOf(Reel()), 2)
check("loot window open: CVars still held", CVars.SoftTargetInteract, "3")
Loot = 0
FireEvent("LOOT_CLOSED")
check("loot closed: the keys go back", #Overrides, 0)
check("loot closed: CVars go back", CVars.SoftTargetInteract, "1")
ChannelStart(7620)
LineIn(7620)
ChannelStart(7620) -- recast during the wait
check("recast during the wait: one set of reel keys", #OverridesOf(Reel()), 2)
Clock = Clock + 1
RunTimers()
check("recast during the wait: the old wait does not clear the new line", #OverridesOf(Reel()), 2)
ChannelStop(7620)
check("then its own stop clears them", #Overrides, 0)

-- ---------------------------------------------------------------- double right-click
reset()
DoubleClick()
check("no pole: a double click does nothing", #Overrides, 0)

MainHand = 2092
DoubleClick()
check("other weapon: nothing", #Overrides, 0)

MainHand = 6256
DoubleClick()
check("pole: BUTTON2 goes to the fish button", Targets(OverridesOf(Button())), "BUTTON2=KroolWorldForeverFishButton")
check("pole: it is a click override", Overrides[1].click, true)
check("pole: nothing on the reel owner", #OverridesOf(Reel()), 0)
RightUp()
check("a cast override waits for its click (the snippet clears it)", #OverridesOf(Button()), 1)
Clock = Clock + 1
RunTimers()
check("an override its click never spent is taken back after the mouse up", #OverridesOf(Button()), 0)
Overrides = {}

-- a double-click on a window (bag slots at a vendor) never arms the right button
reset()
MainHand = 6256
MouseFocus = { name = "ContainerFrame1Item3" }
DoubleClick()
check("over a window: nothing", #Overrides, 0)
MouseFocus = nil
Clock = Clock + 5
RightDown(0)
MouseFocus = { name = "ContainerFrame1Item3" }
RightDown(0.2)
check("second click over a window: nothing", #Overrides, 0)
MouseFocus = nil

-- timing
reset()
MainHand = 6256
Clock = Clock + 5
RightDown(0)
RightDown(0.02)
check("too fast: nothing", #Overrides, 0)
Clock = Clock + 5
RightDown(0)
RightDown(0.5)
check("too slow: nothing", #Overrides, 0)
Clock = Clock + 5
RightDown(0)
RightDown(0.1)
check("in the window: acts", #Overrides, 1)
Overrides = {}
RightDown(0.1)
check("debounce: a third quick click does nothing", #Overrides, 0)
Overrides = {}

-- every gate
local gates = {
	{ "left button held", function() MouseDown.LeftButton = true end },
	{ "loot window open", function() Loot = 2 end },
	{ "in combat", function() InCombat = true end },
	{ "moving", function() State.moving = true end },
	{ "mounted", function() State.mounted = true end },
	{ "flying", function() State.flying = true end },
	{ "falling", function() State.falling = true end },
	{ "swimming", function() State.swimming = true end },
	{ "stealthed", function() State.stealthed = true end },
	{ "in a vehicle", function() State.vehicle = true end },
	{ "without full control", function() State.control = false end },
	{ "option off", function() ns.db.doubleClick = false end },
}
for _, g in ipairs(gates) do
	reset()
	MainHand = 6256
	g[2]()
	DoubleClick()
	check("blocked: " .. g[1], #Overrides, 0)
end
reset()

-- already fishing: BUTTON2 becomes INTERACTTARGET, cleared on the mouse up
MainHand = 6256
ChannelStart(7620)
DoubleClick()
check("fishing: BUTTON2 interacts with the target", Targets(OverridesOf(Button())), "BUTTON2=INTERACTTARGET")
check("fishing: separate owners (reel keys stay on the reel owner)", #OverridesOf(Reel()), 2)
RightUp()
check("mouse up clears the click owner", #OverridesOf(Button()), 0)
check("mouse up leaves the reel keys", #OverridesOf(Reel()), 2)
ChannelStop(7620)
check("stop clears the reel keys", #Overrides, 0)

-- mouse up in combat waits
reset()
MainHand = 6256
ChannelStart(7620)
DoubleClick()
InCombat = true
BlockedCalls = {}
RightUp()
check("combat: mouse up does not clear", #OverridesOf(Button()), 1)
check("combat: nothing attempted", #BlockedCalls, 0)
InCombat = false
FireEvent("PLAYER_REGEN_ENABLED")
check("after combat: the click override is cleared", #OverridesOf(Button()), 0)
check("after combat: the line is still out, reel keys stay", #OverridesOf(Reel()), 2)
ChannelStop(7620)
check("then the stop clears them", #Overrides, 0)
reset()

-- ---------------------------------------------------------------- the Pole Key
-- A key with a job of its own (Space jumps) that fishes only with a pole: an override on a secure
-- frame, switched by a state driver so combat takes it back without addon code.
local function Pole()
	return _G.KroolWorldForeverFishPoleKey
end
local function SetPoleKey(v)
	__ns.SetOption(ns, "poleKey", v)
end
check("pole key: off by default", db.poleKey, "none")
check("pole key: a dropdown on the options page", Dropdowns.poleKey and #Dropdowns.poleKey > 1, true)
local spaceListed = false
for _, c in ipairs(Dropdowns.poleKey or {}) do
	spaceListed = spaceListed or (c.value == "SPACE" and c.label == "Space Bar")
end
check("pole key: Space Bar is a choice", spaceListed, true)
check("pole key: none chosen, no secure frame built", Pole(), nil)
check("pole key: none chosen, no state driver", next(StateDrivers), nil)

SetPoleKey("SPACE")
check("pole key: the secure frame is built", type(Pole()), "table")
check("pole key: on the attribute-handler template", Pole().template, "SecureHandlerAttributeTemplate")
check("pole key: the key is handed to the frame", Pole().attrs.polekey, "SPACE")
local cond = StateDrivers[Pole()] and StateDrivers[Pole()]["state-pole"]
check("pole key: driver on with a pole, by the client's own name for it", cond and cond:find("[equipped:Fishing Poles] on", 1, true) ~= nil, true)
check("pole key: driver off in combat, mounted, swimming or a vehicle", cond and cond:find("[combat][mounted][swimming][vehicleui] off", 1, true) == 1, true)
check("pole key: no pole, Space keeps its job", #OverridesOf(Pole()), 0)
check("hub card names the pole key", ns.HubStatus():find("Key: F, Space Bar with a pole", 1, true) ~= nil, true)

MainHand = 6256
DriveStates()
check("pole equipped: Space clicks the fish button", Targets(OverridesOf(Pole())), "SPACE=KroolWorldForeverFishButton")
check("pole equipped: a click override with the left button", Overrides[#Overrides].click and Overrides[#Overrides].button, "LeftButton")
check("pole equipped: a priority override (wins over other addons' plain ones)", Overrides[#Overrides].priority, true)
check("pole equipped: the Key Bindings key is untouched", #OverridesOf(Reel()) + #OverridesOf(Button()), 0)
MainHand = 2092
DriveStates()
check("another weapon: Space jumps again", #OverridesOf(Pole()), 0)
MainHand = 6256
DriveStates()
for _, s in ipairs({ { "mounted", "mounted" }, { "swimming", "swimming" }, { "in a vehicle", "vehicle" } }) do
	State[s[2]] = true
	DriveStates()
	check("pole key: off while " .. s[1], #OverridesOf(Pole()), 0)
	State[s[2]] = false
	DriveStates()
	check("pole key: back after " .. s[1], Targets(OverridesOf(Pole())), "SPACE=KroolWorldForeverFishButton")
end

-- combat: the driver takes it back with no addon code (nothing blocked), and a weapon swap holds
InCombat = true
BlockedCalls = {}
DriveStates()
check("combat: Space jumps again", #OverridesOf(Pole()), 0)
check("combat: done by secure code, nothing blocked", #BlockedCalls, 0)
MainHand = 2092
DriveStates()
check("combat weapon swap: still no fishing key", #OverridesOf(Pole()), 0)
InCombat = false
FireEvent("PLAYER_REGEN_ENABLED")
DriveStates()
check("after combat with the weapon: Space still jumps", #OverridesOf(Pole()), 0)
MainHand = 6256
DriveStates()
check("pole back on: Space fishes", Targets(OverridesOf(Pole())), "SPACE=KroolWorldForeverFishButton")

-- reeling: the line out turns Space into interact, through the loot window like the bound key
ChannelStart(7620)
check("line out: Space reels in", Targets(OverridesOf(Pole())), "SPACE=INTERACTTARGET")
check("line out: the bound keys reel too", #OverridesOf(Reel()), 2)
LineIn(7620)
FireEvent("LOOT_OPENED")
Loot = 1
Clock = Clock + 1
RunTimers()
check("loot window open: Space still interacts (no cast over the loot)", Targets(OverridesOf(Pole())), "SPACE=INTERACTTARGET")
Loot = 0
FireEvent("LOOT_CLOSED")
check("loot closed: Space casts again", Targets(OverridesOf(Pole())), "SPACE=KroolWorldForeverFishButton")
check("loot closed: the bound keys go back", #OverridesOf(Reel()), 0)

-- a fight starts with the line out: Space jumps for the fight, and casts after it
ChannelStart(7620)
InCombat = true
BlockedCalls = {}
DriveStates()
check("fight with the line out: Space jumps", #OverridesOf(Pole()), 0)
ChannelStop(7620)
check("fight: the stop waits, nothing blocked", #BlockedCalls, 0)
InCombat = false
DriveStates() -- the driver may beat the addon's own combat-end handler
FireEvent("PLAYER_REGEN_ENABLED")
check("fight over: Space casts, not interacts", Targets(OverridesOf(Pole())), "SPACE=KroolWorldForeverFishButton")
check("fight over: the reel keys are cleared", #OverridesOf(Reel()), 0)

-- another key, and a change made in combat waits for it to end
SetPoleKey("BUTTON4")
check("another key: Mouse Button 4 fishes instead", Targets(OverridesOf(Pole())), "BUTTON4=KroolWorldForeverFishButton")
InCombat = true
BlockedCalls = {}
SetPoleKey("SPACE")
check("changed in combat: nothing attempted", #BlockedCalls, 0)
check("changed in combat: the old key stays for now", Targets(OverridesOf(Pole())), "BUTTON4=KroolWorldForeverFishButton")
InCombat = false
FireEvent("PLAYER_REGEN_ENABLED")
check("combat over: the new key", Targets(OverridesOf(Pole())), "SPACE=KroolWorldForeverFishButton")
check("a value not in the list is no key", (function()
	db.poleKey = "CTRL-F"
	ns.OnOptionChanged("poleKey")
	local n = #OverridesOf(Pole())
	SetPoleKey("SPACE")
	return n
end)(), 0)

-- feature off: the key is handed back; on again: it fishes again
quiet(function()
	SlashCmdList.KROOLWORLDFOREVER("fishing off")
end)
DriveStates()
check("off: Space keeps its job even with a pole", #OverridesOf(Pole()), 0)
check("off: the driver is unregistered", StateDrivers[Pole()]["state-pole"], nil)
quiet(function()
	SlashCmdList.KROOLWORLDFOREVER("fishing on")
end)
check("on again: Space fishes", Targets(OverridesOf(Pole())), "SPACE=KroolWorldForeverFishButton")

-- back to none: everything handed back
SetPoleKey("none")
DriveStates()
check("none: Space keeps its job", #OverridesOf(Pole()), 0)
check("none: the driver is unregistered", StateDrivers[Pole()]["state-pole"], nil)
check("none: no overrides left anywhere", #Overrides, 0)
reset()

-- ---------------------------------------------------------------- secrets
local secretOk = pcall(FireEvent, "UNIT_SPELLCAST_CHANNEL_START", "player", "g", Secret())
check("a secret spell id is ignored without error", secretOk and #Overrides == 0, true)
secretOk = pcall(FireEvent, "GLOBAL_MOUSE_DOWN", Secret())
check("a secret mouse button is ignored without error", secretOk, true)

-- ---------------------------------------------------------------- off
reset()
MainHand = 6256
ChannelStart(7620)
DoubleClick()
check("before off: overrides set", #Overrides > 0, true)
quiet(function()
	SlashCmdList.KROOLWORLDFOREVER("fishing off")
end)
check("/kwf fishing off disables", ns.enabled, false)
check("off: every override cleared", #Overrides, 0)
check("off: CVars restored", CVars.SoftTargetInteract, "1")
check("off: button casts nothing", Button().attrs.spell1, nil)
ChannelStart(7620)
check("off: a fishing channel changes nothing", #Overrides, 0)
check("off: CVars untouched", CVars.SoftTargetInteract, "1")
DoubleClick()
check("off: double click does nothing", #Overrides, 0)
Channel = nil
quiet(function()
	SlashCmdList.KROOLWORLDFOREVER("fishing on")
end)
check("on again", ns.enabled, true)
check("on again: button casts", Button().attrs.spell1, 7620)
-- Off while a loot window is open, then on again: the next line with nothing to loot still gives the keys back
-- (0.58.1: the flag stayed set while off, so the key kept interacting).
ChannelStart(7620)
LineIn(7620)
FireEvent("LOOT_OPENED")
quiet(function()
	SlashCmdList.KROOLWORLDFOREVER("fishing off")
end)
FireEvent("LOOT_CLOSED") -- (not heard while off)
quiet(function()
	SlashCmdList.KROOLWORLDFOREVER("fishing on")
end)
Loot = 0
ChannelStart(7620)
LineIn(7620)
Clock = Clock + 1
RunTimers()
check("off with loot open, then on: a line with no loot gives the keys back", #Overrides, 0)
Channel = nil

-- off in combat: deferred, then done by the retry timer
reset()
ChannelStart(7620)
InCombat = true
BlockedCalls = {}
quiet(function()
	SlashCmdList.KROOLWORLDFOREVER("fishing off")
end)
check("off in combat: nothing attempted", #BlockedCalls, 0)
check("off in combat: overrides wait", #Overrides, 2)
InCombat = false
Clock = Clock + 10
RunTimers()
check("combat over: overrides cleared", #Overrides, 0)
check("combat over: CVars restored", CVars.SoftTargetInteract, "1")
check("combat over: button off", Button().attrs.spell1, nil)
quiet(function()
	SlashCmdList.KROOLWORLDFOREVER("fishing on")
end)

-- ---------------------------------------------------------------- missed stop, reload, leftovers
-- CHANNEL_STOP swallowed by a loading screen: the world entry settles it against the channel
reset()
MainHand = 6256
ChannelStart(7620)
Channel = nil
FireEvent("PLAYER_ENTERING_WORLD")
check("missed stop: entering the world clears the reel keys", #Overrides, 0)
check("missed stop: CVars restored", CVars.SoftTargetInteract, "1")
ChannelStart(7620)
FireEvent("PLAYER_ENTERING_WORLD")
check("world entry with the line still out: reel keys stay", #OverridesOf(Reel()), 2)
ChannelStop(7620)
-- no stop, no world entry: the channel, not the stale flag, decides a double click
ChannelStart(7620)
Channel = nil
DoubleClick()
check("missed stop: a double click casts, it does not interact", Targets(OverridesOf(Button())), "BUTTON2=KroolWorldForeverFishButton")
RightUp()
Clock = Clock + 5
RunTimers()
FireEvent("PLAYER_ENTERING_WORLD")
reset()
check("missed stop: all clear", #Overrides, 0)

-- a reload with the line out: the key reels again
reset()
Channel = 7620
ns.OnEnable()
check("reload with the line out: reel keys re-armed", Targets(OverridesOf(Reel())), "F=INTERACTTARGET,SHIFT-F=INTERACTTARGET")
check("reload with the line out: CVars held", CVars.SoftTargetInteract, "3")
Channel = nil
FireEvent("PLAYER_ENTERING_WORLD")
check("reload re-arm: cleared when the line is gone", #Overrides, 0)
Channel = 7620
InCombat = true
BlockedCalls = {}
ns.OnEnable()
check("reload in combat: nothing armed or attempted", #Overrides + #BlockedCalls, 0)
InCombat = false
Channel = nil
ns.OnEnable()
check("reload with no line: nothing armed", #Overrides, 0)

-- leftovers found at load while the feature is off and the player is in combat: the timer finishes
quiet(function()
	SlashCmdList.KROOLWORLDFOREVER("fishing off")
end)
reset()
CVars.SoftTargetInteract = "3"
db.held = { SoftTargetInteract = { orig = "1", mine = "3" } }
InCombat = true
ns.OnLoad()
check("off + combat: leftovers wait", CVars.SoftTargetInteract, "3")
InCombat = false
Clock = Clock + 10
RunTimers()
check("off + combat over: the retry timer restores them", CVars.SoftTargetInteract, "1")
quiet(function()
	SlashCmdList.KROOLWORLDFOREVER("fishing on")
end)

realPrint(("\n%d checks, %d failed"):format(count, failures))
if failures > 0 then
	error(failures .. " check(s) failed")
end
