-- Transmog Light behavior checks. Runs after stubs.lua and the whole bundle.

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
local function capture(fn)
	local out = {}
	print = function(...)
		local t = {}
		for i = 1, select("#", ...) do
			t[#t + 1] = tostring((select(i, ...)))
		end
		out[#out + 1] = table.concat(t, " ")
	end
	local ok, err = pcall(fn)
	print = realPrint
	if not ok then
		error(err)
	end
	return table.concat(out, "\n")
end
local function has(list, needle)
	if type(list) == "table" then
		for _, line in ipairs(list) do
			if tostring(line):find(needle, 1, true) then
				return true
			end
		end
		return false
	end
	return tostring(list):find(needle, 1, true) ~= nil
end

local root = __ns
local ns = root.features.transmog

local function Hover()
	GameTooltip.lines = {}
	ns.light.scripts.OnEnter(ns.light)
	return GameTooltip.lines
end

-- Opens a Transmogrifier's dialog offering to turn transmog "on" or "off".
local function Visit(offers, menu)
	Transmogrifier(offers, menu)
	FireEvent("GOSSIP_SHOW")
end
local function Close()
	Gossip.options = {}
	FireEvent("GOSSIP_CLOSED")
end

-- ---------------------------------------------------------------- lifecycle

-- A reading saved before 2026-12-11 came from IsTransmogEnabled(), which said true either way.
KroolWorldForeverDB = { features = { transmog = { chars = { ["Old-Reading"] = { on = true, at = 1 } } } } }
FireEvent("ADDON_LOADED", "KroolWorldForever")
local db = KroolWorldForeverDB.features.transmog
check("feature slice kept", type(db), "table")
check("on by default", db.enabled, true)
check("the grey light when off, by default", db.whenOff, true)
check("an old IsTransmogEnabled reading is dropped", db.chars["Old-Reading"], nil)
capture(function()
	FireEvent("PLAYER_LOGIN")
end)
check("enabled after login", ns.enabled, true)

local light = ns.light
check("the light is built", type(light), "table")
check("the light: the map's Transmogrifier icon", light.icon.atlas, "poi-transmogrifier")
check("the light: beside the head slot", light.point[2], CharacterHeadSlot)
check("the light: to its right", light.point[3], "TOPRIGHT")
check("the light: a ? mark", light.mark.text, "?")
check("one hook on the Character panel", #PaperDollFrame.hooks, 1)
check("one hook on picks by id", HookCount.SelectOption, 1)
check("one hook on picks by index", HookCount.SelectOptionByIndex, 1)

-- ---------------------------------------------------------------- not known yet

Transmog.enabled = true -- what the owner's shaman said with transmog off
FireEvent("PLAYER_ENTERING_WORLD")
check("unknown: IsTransmogEnabled true does not light it", ns.State(), nil)
check("unknown: the light shows", light:IsShown(), true)
check("unknown: grey", light.icon.desaturated, true)
check("unknown: faint", light.icon.alpha, ns.UNKNOWN_ALPHA)
check("unknown: the ? shows", light.mark:IsShown(), true)
local lines = Hover()
check("tooltip unknown: says so", lines[1], "Transmog: Not Known Yet")
check("tooltip unknown: how to learn it", has(lines, "Talk to any Transmogrifier once"), true)
check("hub: unknown", ns.HubStatus(), "Not known yet: visit a Transmogrifier")
check("/kwtmog: unknown", has(capture(function()
	SlashCmdList.KROOLWORLDFOREVER_TRANSMOG("")
end), "not known yet for this character"), true)

-- ---------------------------------------------------------------- the owner's shaman: offered to enable

Visit("on")
check("offered to enable: off", ns.State(), false)
check("offered to enable: grey", light.icon.desaturated, true)
check("offered to enable: dim", light.icon.alpha, ns.OFF_ALPHA)
check("offered to enable: no ?", light.mark:IsShown(), false)
check("offered to enable: kept", db.chars["Stone-God"].on, false)
check("offered to enable: from the dialog", db.chars["Stone-God"].src, "npc")
check("offered to enable: when", db.chars["Stone-God"].at, Clock)
lines = Hover()
check("tooltip off: says off", lines[1], "Transmog: Off")
check("tooltip off: when it was seen", has(lines, "A Transmogrifier showed this today."), true)
check("tooltip off: where it is switched", has(lines, "Talk to a Transmogrifier to turn it on or off."), true)
check("hub: off here", ns.HubStatus(), "Off for this character")
check("the light never picks an option", #Gossip.picked, 0)

-- The player enables it (Blizzard's dialog picks by index), the dialog closes.
C_GossipInfo.SelectOptionByIndex(1)
check("a pick waits for the dialog to close", ns.State(), false)
Close()
check("enabled at the dialog: on", ns.State(), true)
check("enabled at the dialog: lit", light.icon.desaturated, false)
check("enabled at the dialog: full strength", light.icon.alpha, 1)
lines = Hover()
check("tooltip: says on", lines[1], "Transmog: On")
check("tooltip: what that means", has(lines, "This character shows transmog appearances."), true)
local M = root.features.mapicons
check("tooltip: Map Icons finds the nearest, when it is on", has(lines, "/kwmap transmog names the nearest one."), M ~= nil and M.enabled == true)
check("hub: on here", ns.HubStatus(), "On for this character")

-- Picking "change appearance" changes nothing.
Visit("off")
C_GossipInfo.SelectOptionByIndex(0)
Close()
check("another option: still on", ns.State(), true)

-- ---------------------------------------------------------------- a confirm box

Visit("off")
check("offered to disable: on", ns.State(), true)
C_GossipInfo.SelectOptionByIndex(1)
FireEvent("GOSSIP_CONFIRM", 141521, "Are you sure?", 0)
Close() -- the player said no
check("a confirm box declined: still on", ns.State(), true)
Visit("off")
C_GossipInfo.SelectOptionByIndex(1)
FireEvent("GOSSIP_CONFIRM", 141521, "Are you sure?", 0)
C_GossipInfo.SelectOption(141521, "", true) -- the box's Accept
Close()
check("a confirm box accepted: off", ns.State(), false)

-- The other menu's ids.
Visit("off", 2)
check("the second menu's disable option: on", ns.State(), true)
Visit("on", 2)
check("the second menu's enable option: off", ns.State(), false)
Close()

-- A dialog that is not a Transmogrifier's changes nothing.
Gossip.options = { { gossipOptionID = 999, name = "Train me.", orderIndex = 0, flags = 0, icon = 1 } }
FireEvent("GOSSIP_SHOW")
C_GossipInfo.SelectOptionByIndex(0)
Close()
check("another NPC: still off", ns.State(), false)

-- ---------------------------------------------------------------- Show When Off

root.SetOption(ns, "whenOff", false)
check("Show When Off unticked: no light while off", light:IsShown(), false)
Visit("off")
Close()
RunHooks(PaperDollFrame, "OnShow")
check("on: the light again", light:IsShown(), true)
Visit("on")
Close()
check("off again: no light", light:IsShown(), false)
root.SetOption(ns, "whenOff", true)
check("Show When Off ticked again: the grey light", light:IsShown(), true)

-- ---------------------------------------------------------------- what the client will not say

Visit("off")
Close()
Transmogrifier("on")
Gossip.options[2].gossipOptionID = Secret(141520)
FireEvent("GOSSIP_SHOW")
check("a secret option id: ignored", ns.State(), true)
Gossip.options = Secret({})
FireEvent("GOSSIP_SHOW")
check("a secret option list: ignored", ns.State(), true)
Close()
local gossip = C_GossipInfo
C_GossipInfo = nil
FireEvent("GOSSIP_SHOW")
check("no gossip API: no change", ns.State(), true)
C_GossipInfo = gossip
Transmog.enabled = false
check("the system switched off: off", ns.State(), false)
Transmog.enabled = true
Transmog.secret = true
check("a secret system switch: the dialog's word", ns.State(), true)
Transmog.secret = false

-- ---------------------------------------------------------------- other characters

local roster = root.Chars()
roster["Alt-One"] = { level = 20 }
roster["Alt-Two"] = { level = 30 }
roster["Bank-Mule"] = { level = 1, track = false }
db.chars["Alt-One"] = { on = true, at = Clock, src = "npc" }
db.chars["Alt-Two"] = { on = false, at = Clock, src = "npc" }
db.chars["Bank-Mule"] = { on = true, at = Clock, src = "npc" }
check("hub: the others still on", ns.HubStatus(), "On for this character; on for 1 other")
check("tooltip: names the others still on", has(Hover(), "Also on for: Alt-One"), true)
check("tooltip: an untracked character is left out", has(GameTooltip.lines, "Bank-Mule"), false)
Clock = Clock + 3 * 86400
local out = capture(function()
	SlashCmdList.KROOLWORLDFOREVER_TRANSMOG("")
end)
check("/kwtmog: this character", has(out, "for this character (a Transmogrifier showed this 3 days ago)."), true)
check("/kwtmog: the others on", has(out, "On for: Alt-One"), true)
check("/kwtmog: the others off", has(out, "Off for: Alt-Two"), true)
check("/kwtmog: not the untracked", has(out, "Bank-Mule"), false)
root.ForgetChar("Alt-One")
check("forgetting a character drops its reading", db.chars["Alt-One"], nil)
check("hub: no others now", ns.HubStatus(), "On for this character")

-- ---------------------------------------------------------------- off

capture(function()
	SlashCmdList.KROOLWORLDFOREVER("transmog off")
end)
check("/kw transmog off", ns.enabled, false)
check("off: the light goes", light:IsShown(), false)
RunHooks(PaperDollFrame, "OnShow")
check("off: opening the panel brings no light", light:IsShown(), false)
FireEvent("PLAYER_ENTERING_WORLD")
check("off: a loading screen brings no light", light:IsShown(), false)
Visit("off")
C_GossipInfo.SelectOptionByIndex(1)
Close()
check("off: a pick is not watched", db.chars["Stone-God"].on, true)
capture(function()
	SlashCmdList.KROOLWORLDFOREVER("transmog on")
end)
check("/kw transmog on", ns.enabled, true)
check("on again: the light", light:IsShown(), true)
check("on again: still one hook on the panel", #PaperDollFrame.hooks, 1)
check("on again: still one hook on picks", HookCount.SelectOptionByIndex, 1)

-- The core catches every error; none may come from this feature.
local logged = {}
for _, e in ipairs(type(KroolWorldForeverDB.errors) == "table" and KroolWorldForeverDB.errors or {}) do
	if type(e) == "table" and e.feature == "transmog" then
		logged[#logged + 1] = tostring(e.where) .. ": " .. tostring(e.message)
	end
end
check("no errors logged by the feature", table.concat(logged, " | "), "")

realPrint(("%d checks, %d failed"):format(count, failures))
if failures > 0 then
	error(failures .. " check(s) failed")
end
