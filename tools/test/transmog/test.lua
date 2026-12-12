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

-- ---------------------------------------------------------------- lifecycle

FireEvent("ADDON_LOADED", "KroolWorldForever")
local db = KroolWorldForeverDB.features.transmog
check("feature slice created", type(db), "table")
check("on by default", db.enabled, true)
check("the grey light when off, by default", db.whenOff, true)
capture(function()
	FireEvent("PLAYER_LOGIN")
end)
check("enabled after login", ns.enabled, true)

local light = ns.light
check("the light is built", type(light), "table")
check("the light: the map's Transmogrifier icon", light.icon.atlas, "poi-transmogrifier")
check("the light: beside the head slot", light.point[2], CharacterHeadSlot)
check("the light: to its right", light.point[3], "TOPRIGHT")
check("one hook on the Character panel", #PaperDollFrame.hooks, 1)

-- ---------------------------------------------------------------- on

Transmog.on, Transmog.gear = true, false
FireEvent("PLAYER_ENTERING_WORLD")
check("on: the light shows", light:IsShown(), true)
check("on: in full color", light.icon.desaturated, false)
check("on: full strength", light.icon.alpha, 1)
check("on: kept for this character", db.chars["Stone-God"].on, true)
local lines = Hover()
check("tooltip: says on", lines[1], "Transmog: On")
check("tooltip: what that means", has(lines, "This character shows transmog appearances."), true)
check("tooltip: an outfit is shown", has(lines, "Right now it shows an outfit."), true)
check("tooltip: where it is switched", has(lines, "Talk to a Transmogrifier to turn it on or off."), true)
local M = root.features.mapicons
check("tooltip: Map Icons finds the nearest, when it is on", has(lines, "/kwmap transmog names the nearest one."), M ~= nil and M.enabled == true)
Transmog.gear = true
check("tooltip: the equipped gear is shown", has(Hover(), "Right now it shows your equipped gear."), true)
check("hub: on here", ns.HubStatus(), "On for this character")

-- ---------------------------------------------------------------- off

Transmog.on = false
FireEvent("GOSSIP_CLOSED") -- the Transmogrifier's dialog closes after the switch
check("off: the light stays", light:IsShown(), true)
check("off: grey", light.icon.desaturated, true)
check("off: dim", light.icon.alpha, ns.OFF_ALPHA)
check("off: kept for this character", db.chars["Stone-God"].on, false)
lines = Hover()
check("tooltip off: says off", lines[1], "Transmog: Off")
check("tooltip off: no outfit line", has(lines, "Right now it shows"), false)
check("hub: off here", ns.HubStatus(), "Off for this character")

root.SetOption(ns, "whenOff", false)
check("Show When Off unticked: no light while off", light:IsShown(), false)
Transmog.on = true
RunHooks(PaperDollFrame, "OnShow") -- the panel opens: the switch is read again
check("the panel reads it on opening: lit again", light:IsShown(), true)
check("the panel reads it on opening: in color", light.icon.desaturated, false)
Transmog.on = false
root.SetOption(ns, "whenOff", true)
check("Show When Off ticked again: the grey light", light:IsShown(), true)

-- ---------------------------------------------------------------- the client cannot say

Transmog.on = true
FireEvent("PLAYER_ENTERING_WORLD")
Transmog.secret = true
FireEvent("PLAYER_ENTERING_WORLD")
check("a secret answer: no light", light:IsShown(), false)
check("a secret answer: the last reading is kept", db.chars["Stone-God"].on, true)
check("a secret answer: the hub says so", ns.HubStatus(), "Cannot tell here")
Transmog.secret = false
local api = C_TransmogOutfitInfo
C_TransmogOutfitInfo = nil
FireEvent("PLAYER_ENTERING_WORLD")
check("no such call: no light", light:IsShown(), false)
C_TransmogOutfitInfo = api
FireEvent("PLAYER_ENTERING_WORLD")
check("back: the light", light:IsShown(), true)

-- ---------------------------------------------------------------- other characters

local roster = root.Chars()
roster["Alt-One"] = { level = 20 }
roster["Alt-Two"] = { level = 30 }
roster["Bank-Mule"] = { level = 1, track = false }
db.chars["Alt-One"] = { on = true }
db.chars["Alt-Two"] = { on = false }
db.chars["Bank-Mule"] = { on = true }
check("hub: the others still on", ns.HubStatus(), "On for this character; on for 1 other")
check("tooltip: names the others still on", has(Hover(), "Also on for: Alt-One"), true)
check("tooltip: an untracked character is left out", has(GameTooltip.lines, "Bank-Mule"), false)
local out = capture(function()
	SlashCmdList.KROOLWORLDFOREVER_TRANSMOG("")
end)
check("/kwtmog: this character", has(out, "for this character."), true)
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
capture(function()
	SlashCmdList.KROOLWORLDFOREVER("transmog on")
end)
check("/kw transmog on", ns.enabled, true)
check("on again: the light", light:IsShown(), true)
check("on again: still one hook on the panel", #PaperDollFrame.hooks, 1)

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
