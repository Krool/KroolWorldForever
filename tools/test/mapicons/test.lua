-- Map Icons behavior checks: its parts (Dungeon Entrances, Boats And Zeppelins), its settings page
-- and the minimap. Runs after stubs.lua and the whole bundle.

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
local function near(label, got, want)
	check(label, type(got) == "number" and math.abs(got - want) < 0.01, true)
end
local function has(list, needle)
	for _, l in ipairs(list) do
		if tostring(l):find(needle, 1, true) then
			return true
		end
	end
	return false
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
	return out
end
local function kw(msg)
	return capture(function()
		SlashCmdList.KROOLWORLDFOREVER(msg)
	end)
end
local function set(key, value, feature)
	capture(function()
		RegisteredSettings["KroolWorldForever_" .. (feature or "mapicons") .. "_" .. key]:SetValue(value)
	end)
end

local root = __ns
local ns = root.features.mapicons
local E = root.features.entrances
local T = root.features.transports

-- The minimap's shown pins, and the one holding a dungeon or dock by name.
local function Shown()
	local out = {}
	for _, pin in ipairs(ns.MinimapPinsShown()) do
		if pin:IsShown() and rawget(pin, "item") then
			out[#out + 1] = pin
		end
	end
	return out
end
local function TipOf(pin)
	GameTooltip:Reset()
	GameTooltip.title = nil
	pin.scripts.OnEnter(pin)
	return GameTooltip
end
local function PinTitled(title)
	for _, pin in ipairs(Shown()) do
		local tip = TipOf(pin)
		if tip.title == title or has(tip.left, title) then
			return pin
		end
	end
	return nil
end

-- ---------------------------------------------------------------- lifecycle

FireEvent("ADDON_LOADED", "KroolWorldForever")
local db = KroolWorldForeverDB.features.mapicons
check("feature slice created", type(db), "table")
check("on by default", db.enabled, true)
check("dungeons on the minimap by default", db.minimapDungeons, true)
check("raids on the minimap by default", db.minimapRaids, true)
check("boats on the minimap by default", db.minimapBoats, true)
check("minimap icon size default", db.minimapSize, 16)
capture(function()
	FireEvent("PLAYER_LOGIN")
end)
check("enabled after login", ns.enabled, true)
check("its part Dungeon Entrances is on", E.enabled, true)
check("its part Boats And Zeppelins is on", T.enabled, true)
check("/kwmap registered", SLASH_KROOLWORLDFOREVER_MAPICONS1, "/kwmap")
check("the parts keep /kwe", SLASH_KROOLWORLDFOREVER_ENTRANCES1, "/kwe")
check("the parts keep /kwb", SLASH_KROOLWORLDFOREVER_TRANSPORTS1, "/kwb")
check("hub icon", type(ns.icon), "string")
check("hub blurb", type(ns.blurb), "string")
check("one ticker for the minimap", LiveTickers(), 1)

-- ---------------------------------------------------------------- parts

check("Dungeon Entrances is a part of Map Icons", root.HostOf(E), ns)
check("Boats And Zeppelins is a part of Map Icons", root.HostOf(T), ns)
check("Map Icons is nobody's part", root.HostOf(ns), nil)
local parts = root.PartsOf(ns)
check("Map Icons has two parts", #parts, 2)
local cards = table.concat(root.CardOrder(), ",")
check("hub: a Map Icons card", cards:find("mapicons", 1, true) ~= nil, true)
check("hub: no Dungeon Entrances card", cards:find("entrances", 1, true), nil)
check("hub: no Boats And Zeppelins card", cards:find("transports", 1, true), nil)
check("hub: the other features keep theirs", cards:find("lootbrowser", 1, true) ~= nil, true)

-- One page: Map Icons' own options, then each part under a header, with its Enabled box.
local page = RegisteredSettings.KroolWorldForever_mapicons_minimapDungeons.category
check("Map Icons has its page", page and page.name, "Map Icons")
check("Dungeon Entrances' switch is on Map Icons' page", RegisteredSettings.KroolWorldForever_entrances_enabled.category, page)
check("its options too", RegisteredSettings.KroolWorldForever_entrances_dungeonSize.category, page)
check("Boats And Zeppelins' switch is on Map Icons' page", RegisteredSettings.KroolWorldForever_transports_enabled.category, page)
check("its options too", RegisteredSettings.KroolWorldForever_transports_size.category, page)
check("a header names Dungeon Entrances", SettingsButtons["header: Dungeon Entrances"] ~= nil, true)
check("a header names Boats And Zeppelins", SettingsButtons["header: Boats And Zeppelins"] ~= nil, true)
check("a part opens Map Icons' page", E.category, page)
check("the bundle's other features keep their own pages", RegisteredSettings.KroolWorldForever_lootbrowser_enabled.category ~= page, true)

-- Map Icons' switch reaches its parts; their own switches are kept.
kw("mapicons off")
check("/kw mapicons off", ns.enabled, false)
check("off: Dungeon Entrances stops", E.enabled, false)
check("off: Boats And Zeppelins stops", T.enabled, false)
check("off: Dungeon Entrances' own switch is kept", E.db.enabled, true)
check("off: Boats And Zeppelins' own switch is kept", T.db.enabled, true)
check("off: the minimap ticker stops", LiveTickers(), 0)
local out = capture(function()
	SlashCmdList.KROOLWORLDFOREVER_ENTRANCES("")
end)
check("off: /kwe says Map Icons is off", has(out, "Map Icons is off"), true)
check("off: and how to turn it on", has(out, "/kw mapicons on"), true)
kw("entrances on")
check("a part turned on while Map Icons is off stays stopped", E.enabled, false)
kw("mapicons on")
check("/kw mapicons on", ns.enabled, true)
check("on: Dungeon Entrances runs again", E.enabled, true)
check("on: Boats And Zeppelins runs again", T.enabled, true)
check("on: one ticker again", LiveTickers(), 1)
kw("entrances off")
check("a part can be off on its own", E.enabled, false)
check("the other part runs", T.enabled, true)
check("Map Icons stays on", ns.enabled, true)
kw("mapicons off")
kw("mapicons on")
check("Map Icons' switch keeps a part's own off", E.enabled, false)
out = capture(function()
	SlashCmdList.KROOLWORLDFOREVER_ENTRANCES("")
end)
check("a part off on its own says so, not Map Icons", has(out, "/kw entrances on"), true)
kw("entrances on")
check("and back on", E.enabled, true)

-- ---------------------------------------------------------------- the math

near("due north: up", select(2, ns.Offset(0, 0, 100, 0, 300)), 1 / 3)
near("due north: centered", (ns.Offset(0, 0, 100, 0, 300)), 0)
near("due east (lower y): right", (ns.Offset(0, 0, 0, -100, 300)), 1 / 3)
near("due west: left", (ns.Offset(0, 0, 0, 100, 300)), -1 / 3)
near("due south: down", select(2, ns.Offset(0, 0, -100, 0, 300)), -1 / 3)
check("past 90% of the radius: hidden", ns.Offset(0, 0, 280, 0, 300), nil)
check("just inside: shown", ns.Offset(0, 0, 260, 0, 300) ~= nil, true)
-- Turned with the player: facing east (3/2 pi), an icon to the east is straight up.
local rx, ry = ns.Offset(0, 0, 0, -100, 300, 1.5 * math.pi)
near("rotated, facing east: an east icon is centered", rx, 0)
near("rotated, facing east: and up", ry, 1 / 3)
rx, ry = ns.Offset(0, 0, 100, 0, 300, 1.5 * math.pi)
near("rotated, facing east: a north icon is left", rx, -1 / 3)
near("rotated, facing east: and level", ry, 0)
rx, ry = ns.Offset(0, 0, 100, 0, 300, 0)
near("facing north: unchanged", ry, 1 / 3)

-- ---------------------------------------------------------------- the minimap

-- 100 yards south of the Deadmines' door (-11207.8, 1681.2), on the Eastern Kingdoms.
PlayerPos = { x = -11307.8, y = 1681.2, continent = 0 }
ViewRadius = 300
RunTickers()
local dm = PinTitled("Deadmines")
check("the Deadmines shows on the minimap", dm ~= nil, true)
if dm then
	near("north of the player: up by a third of the half height", dm.py, 70 / 3)
	near("and centered", dm.px, 0)
	check("on the minimap", dm.anchor, Minimap)
	check("its dungeon icon", dm.icon.atlas, "dungeon")
	check("Map Icons' size", dm.width, 16)
	check("over the minimap", dm.level > Minimap:GetFrameLevel(), true)
	local tip = TipOf(dm)
	check("tooltip: the dungeon", tip.title, "Deadmines")
	check("tooltip: its kind", has(tip.lines, "Dungeon"), true)
	check("hover only: a click is the minimap's", dm.clicks, false)
end
check("only what is near", #Shown(), 1)

-- The player walks 100 yards west of the door instead: it is to the right (east).
PlayerPos = { x = -11207.8, y = 1781.2, continent = 0 }
RunTickers()
dm = PinTitled("Deadmines")
check("east of the player: shown", dm ~= nil, true)
if dm then
	near("east: right", dm.px, 70 / 3)
	near("east: level", dm.py, 0)
end

-- Rotate Minimap: facing east, the door ahead is up.
CVars.rotateMinimap = "1"
PlayerFacing = 1.5 * math.pi
RunTickers()
dm = PinTitled("Deadmines")
if dm then
	near("rotated: ahead is up", dm.py, 70 / 3)
	near("rotated: centered", dm.px, 0)
end
CVars.rotateMinimap = "0"
PlayerFacing = 0

-- Zoomed in: the door is past the edge.
ViewRadius = 100
RunTickers()
check("zoomed in: the door is past the edge", #Shown(), 0)
ViewRadius = 300

-- Another continent: none of Eastern Kingdoms' icons.
PlayerPos = { x = -11207.8, y = 1781.2, continent = 1 }
RunTickers()
check("another continent: nothing", #Shown(), 0)

-- Inside an instance the client keeps the position: nothing.
PlayerPos = nil
RunTickers()
check("no position: nothing", #Shown(), 0)

-- Options: the size, and a kind off.
PlayerPos = { x = -11307.8, y = 1681.2, continent = 0 }
set("minimapSize", 24)
RunTickers()
dm = PinTitled("Deadmines")
check("Minimap Icon Size", dm and dm.width, 24)
set("dungeonAlpha", 50, "entrances")
set("minimapSize", 16) -- (an option change asks the parts again)
RunTickers()
dm = PinTitled("Deadmines")
near("the dungeon's opacity follows Dungeon Icon Opacity", dm and dm.alpha, 0.5)
set("dungeonAlpha", 100, "entrances")
set("minimapDungeons", false)
RunTickers()
check("Dungeons On The Minimap off: the Deadmines goes", PinTitled("Deadmines"), nil)
set("minimapDungeons", true)
RunTickers()
check("and comes back", PinTitled("Deadmines") ~= nil, true)

-- Blackrock Mountain holds two dungeons and two raids: with dungeons off it is a raid icon.
PlayerPos = { x = -7300, y = -1000, continent = 0 }
set("minimapDungeons", false)
RunTickers()
local brm
for _, pin in ipairs(Shown()) do
	if pin.icon.atlas == "raid" then
		brm = pin
	end
end
check("dungeons off, raids on: Blackrock Mountain shows as a raid", brm ~= nil, true)
if brm then
	local tip = TipOf(brm)
	check("its tooltip lists the raids", has(tip.left, "Molten Core"), true)
	check("not the dungeons", has(tip.left, "Blackrock Depths"), false)
end
set("minimapRaids", false)
RunTickers()
check("raids off too: nothing there", #Shown(), 0)
set("minimapDungeons", true)
set("minimapRaids", true)

-- Boats: Menethil Harbor's docks (-3905.2, -585.8 and -3709.5, -575.1).
PlayerPos = { x = -3800, y = -580, continent = 0 }
RunTickers()
local boats = 0
for _, pin in ipairs(Shown()) do
	if pin.icon.atlas == T.ATLAS.boat then
		boats = boats + 1
	end
end
check("Menethil's docks show", boats >= 1, true)
local boat
for _, pin in ipairs(Shown()) do
	if pin.icon.atlas == T.ATLAS.boat then
		boat = pin
	end
end
if boat then
	local tip = TipOf(boat)
	check("a dock's tooltip: its kind", tip.title, "Boat")
	check("no click line on the minimap", has(tip.lines, "Click"), false)
end
set("minimapBoats", false)
RunTickers()
check("Boats And Zeppelins On The Minimap off: the docks go", #Shown(), 0)
set("minimapBoats", true)
RunTickers()
check("and come back", #Shown() >= 1, true)

-- A part off: its icons leave the minimap at the next ask.
kw("transports off")
set("minimapSize", 16)
RunTickers()
check("Boats And Zeppelins off: no docks on the minimap", #Shown(), 0)
kw("transports on")
set("minimapSize", 16)
RunTickers()
check("on again: back", #Shown() >= 1, true)

-- Every kind off: the ticker stops; one on: it runs.
set("minimapDungeons", false)
set("minimapRaids", false)
set("minimapBoats", false)
check("no kind on the minimap: no ticker", LiveTickers(), 0)
check("and no icons", #Shown(), 0)
set("minimapBoats", true)
check("a kind on: one ticker", LiveTickers(), 1)
set("minimapDungeons", true)
set("minimapRaids", true)
check("still one ticker", LiveTickers(), 1)

-- The minimap hidden: nothing.
Minimap.shown = false
RunTickers()
check("minimap hidden: nothing", #Shown(), 0)
Minimap.shown = true
RunTickers()
check("shown again: back", #Shown() >= 1, true)

-- ---------------------------------------------------------------- commands and the hub

out = capture(function()
	SlashCmdList.KROOLWORLDFOREVER_MAPICONS("")
end)
check("/kwmap names /kwe", has(out, "/kwe"), true)
check("/kwmap names /kwb", has(out, "/kwb"), true)
OpenedCategory = nil
capture(function()
	SlashCmdList.KROOLWORLDFOREVER_MAPICONS("settings")
end)
check("/kwmap settings opens Map Icons' page", OpenedCategory, "Map Icons")
local status = ns.HubStatus()
check("hub status: the dungeons", status:find("dungeons and raids", 1, true) ~= nil or status:find("Here:", 1, true) ~= nil, true)
kw("entrances off")
kw("transports off")
check("hub status: no kind on", ns.HubStatus(), "No kind is on")
kw("entrances on")
kw("transports on")

-- ---------------------------------------------------------------- off

RunTickers()
check("on: icons shown", #Shown() >= 1, true)
kw("mapicons off")
check("/kwf mapicons off", ns.enabled, false)
check("off: the minimap icons go at once", #Shown(), 0)
RunTickers()
check("off: no ticker brings them back", #Shown(), 0)
out = capture(function()
	SlashCmdList.KROOLWORLDFOREVER_MAPICONS("")
end)
check("off: /kwmap says it is off", has(out, "is off"), true)
kw("mapicons on")
RunTickers()
check("/kwf mapicons on: back", #Shown() >= 1, true)

realPrint(("%d checks, %d failed"):format(count, failures))
if failures > 0 then
	error(failures .. " check(s) failed")
end
