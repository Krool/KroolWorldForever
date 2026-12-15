-- Dungeon Entrances behavior checks. Runs after stubs.lua and the whole bundle.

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
-- Sets an option as the player would: its control on the settings page, or, for one Map Icons' grid
-- sets (kept off the page while Dungeon Entrances is its part), through root.SetOption as the grid does.
local function set(key, value)
	capture(function()
		local setting = RegisteredSettings["KroolWorldForever_entrances_" .. key]
		if setting then
			setting:SetValue(value)
		else
			__ns.SetOption(__ns.features.entrances, key, value)
		end
	end)
end
local function slash(msg)
	return capture(function()
		SlashCmdList.KROOLWORLDFOREVER_ENTRANCES(msg)
	end)
end

local root = __ns
local ns = root.features.entrances

-- The pins the map shows now.
local function Shown()
	local out = {}
	for _, pin in ipairs(ns.Pins()) do
		if pin:IsShown() and rawget(pin, "entrance") then
			out[#out + 1] = pin
		end
	end
	return out
end
-- The shown pin that holds this instance, or nil.
local function PinOf(name)
	for _, pin in ipairs(Shown()) do
		for _, m in ipairs(pin.entrance.members) do
			if m.name == name then
				return pin
			end
		end
	end
	return nil
end
local function Tip(pin)
	GameTooltip:Reset()
	GameTooltip.title = nil
	pin.scripts.OnEnter(pin)
	return GameTooltip
end

-- ---------------------------------------------------------------- lifecycle

FireEvent("ADDON_LOADED", "KroolWorldForever")
local db = KroolWorldForeverDB.features.entrances
check("feature slice created", type(db), "table")
check("on by default", db.enabled, true)
check("dungeons on zone maps by default", db.dungeonZone, true)
check("dungeons on continent maps by default", db.dungeonContinent, true)
check("raids on zone maps by default", db.raidZone, true)
check("raids on continent maps by default", db.raidContinent, true)
check("dungeon icon size default", db.dungeonSize, 20)
check("raid icon size default", db.raidSize, 20)
check("dungeon opacity default", db.dungeonAlpha, 100)
check("raid opacity default", db.raidAlpha, 100)
capture(function()
	FireEvent("PLAYER_LOGIN")
end)
check("enabled after login", ns.enabled, true)
check("/kwe registered", SLASH_KROOLWORLDFOREVER_ENTRANCES1, "/kwe")
check("hub icon", type(ns.icon), "string")
check("hub blurb", type(ns.blurb), "string")
local changed = WorldMapFrame.OnMapChanged
ns.OnEnable()
check("the map is hooked once only", WorldMapFrame.OnMapChanged, changed)
check("no pins before the map opens", #Shown(), 0)

-- ---------------------------------------------------------------- data

check("data: build", type(ns.Data.build), "string")
check("data: 32 instances", #ns.Data.instances, 32)
local raids, doors, names = 0, 0, {}
for _, inst in ipairs(ns.Data.instances) do
	raids = raids + (inst.raid and 1 or 0)
	local ok = type(inst.map) == "number" and (inst.continent == 0 or inst.continent == 1) and type(inst.x) == "number" and type(inst.y) == "number"
	doors = doors + (ok and 1 or 0)
	names[#names + 1] = inst.name
end
check("data: 4 raids", raids, 4)
check("data: every instance has its door", doors, 32)
check("data: the Deadmines", has(names, "Deadmines"), true)
check("data: Molten Core", has(names, "Molten Core"), true)
check("data: no Ahn'Qiraj, which Forever's finder does not list", has(names, "Ahn'Qiraj"), false)
check("data: no unused map", has(names, "<unused>"), false)
check("data: Forever's new dungeons have doors", has(names, "City of Dalaran"), true)
local hand = 0
for _, inst in ipairs(ns.Data.instances) do
	hand = hand + (inst.hand and 1 or 0)
end
check("data: nine doors placed from OpenMap's map", hand, 9)
check("data: none missing", #ns.Data.missing, 0)
local leveled, wingsOf = 0, {}
for _, inst in ipairs(ns.Data.instances) do
	local ok = type(inst.min) == "number" and type(inst.max) == "number" and inst.min >= 1 and inst.max >= inst.min and inst.max <= 60
	leveled = leveled + (ok and 1 or 0)
	wingsOf[inst.name] = inst
end
check("data: every instance has its levels (0.45.4)", leveled, 32)
check("data: the levels are the client's, as Loot Browser shows (Wailing Caverns 15-24)", ns.Levels(wingsOf["Wailing Caverns"]), "15-24")
check("data: a new dungeon's, from Blizzard's list (Alcaz Prison 48-53)", ns.Levels(wingsOf["Alcaz Prison"]), "48-53")
check("data: Scarlet Monastery spans its wings", ns.Levels(wingsOf["Scarlet Monastery"]), "30-46")
check("data: its four wings, lowest first", #wingsOf["Scarlet Monastery"].wings .. " " .. wingsOf["Scarlet Monastery"].wings[1].name, "4 Graveyard")
check("data: Stratholme's two gates share a range, so no wings", wingsOf["Stratholme"].wings, nil)
check("one level reads as one number", ns.Levels({ min = 60, max = 60 }), "60")
check("no levels: nothing", ns.Levels({}), nil)
check("no levels: the kind alone", ns.KindLevels({ raid = true }), "Raid")
check("a raid of one level", ns.KindLevels(wingsOf["Molten Core"]), "Raid, level 60")

-- ---------------------------------------------------------------- entrances

local list = ns.Entrances()
check("29 entrances: Blackrock Mountain's four doors share one", #list, 29)
check("built once", ns.Entrances(), list)
local brm
for _, e in ipairs(list) do
	if #e.members > 1 then
		brm = e
	end
end
check("one shared entrance", brm ~= nil, true)
check("Blackrock Mountain: four doors", #brm.members, 4)
check("Blackrock Mountain: by name", brm.members[1].name .. "," .. brm.members[2].name .. "," .. brm.members[3].name .. "," .. brm.members[4].name, "Blackrock Depths,Blackrock Spire,Blackwing Lair,Molten Core")
near("Blackrock Mountain: the pin in the middle of its doors (x)", brm.x, -7468.65)
near("Blackrock Mountain: the pin in the middle of its doors (y)", brm.y, -1104.25)
check("Blackrock Mountain's zone", ns.Zone(brm), "Searing Gorge")

-- ---------------------------------------------------------------- zone maps

OpenMap(1436)
check("Westfall: the Deadmines", #Shown(), 1)
local pin = Shown()[1]
check("a dungeon's icon", pin.icon.atlas, "dungeon")
check("the pin is on the map's canvas", pin.anchor, MapCanvas)
check("the pin is anchored by its middle", pin.point, "CENTER")
near("placed across: (2200 - 1681.2) / 1700 of 1000", pin.px, 305.18)
near("placed down: (-10200 + 11207.8) / 1600 of 600", pin.py, -377.925)
check("icon size from the option", pin.width, 20)
check("solid by default", pin.alpha, 1)
check("a click goes through to the map", pin.clicks, false)
local tip = Tip(pin)
check("tooltip: its name", tip.title, "Deadmines")
check("tooltip: a dungeon and its levels", has(tip.lines, "Dungeon, levels 17-26"), true)
check("tooltip: its zone", has(tip.lines, "Westfall"), true)
ZoomMap(2)
check("zoomed in: the pin shrinks against the canvas", pin.scale, 0.5)
near("zoomed in: its place is counted in its own scale", pin.px, 610.36)
ZoomMap(1)

OpenMap(1434)
check("Stranglethorn: Zul'Gurub, the Drowned City, and the Deadmines at the map's edge", #Shown(), 3)
check("Stranglethorn: Forever's new dungeon has its pin", PinOf("The Drowned City") ~= nil, true)
check("a new dungeon's tooltip: its zone", has(Tip(PinOf("The Drowned City")).lines, "Stranglethorn Vale"), true)

OpenMap(1427)
check("Searing Gorge: Blackrock Mountain's one pin", #Shown(), 1)
pin = Shown()[1]
check("a pin with dungeons and raids looks like a dungeon", pin.icon.atlas, "dungeon")
tip = Tip(pin)
check("tooltip: a shared pin says what it holds", tip.title, "Dungeons and raids")
check("tooltip: every door, by name", table.concat(tip.left, ","), "Blackrock Depths,Blackrock Spire,Blackwing Lair,Molten Core")
check("tooltip: each one's kind and levels", table.concat(tip.right, ","), "Dungeon 52-60,Dungeon 55-60,Raid 60,Raid 60")
check("tooltip: the zone", has(tip.lines, "Searing Gorge"), true)
OpenMap(1428)
check("Burning Steppes: the same mountain", #Shown(), 1)

OpenMap(1445)
check("Dustwallow Marsh: Onyxia's Lair, Alcaz Prison, and Razorfen Downs at the map's edge", #Shown(), 3)
check("a raid's icon", PinOf("Onyxia's Lair").icon.atlas, "raid")
check("tooltip: a raid", has(Tip(PinOf("Onyxia's Lair")).lines, "Raid, level 60"), true)
do -- a lone instance with wings lists them (Scarlet Monastery's door), between its kind and its zone
	local sm
	for _, e in ipairs(ns.Entrances()) do
		if e.members[1].name == "Scarlet Monastery" then
			sm = e
		end
	end
	GameTooltip:Reset()
	ns.Tip(UIParent, sm.members, sm)
	check("tooltip: Scarlet Monastery's levels span its wings", has(GameTooltip.lines, "Dungeon, levels 30-46"), true)
	check("tooltip: its wings, lowest first", table.concat(GameTooltip.left, ","), "Graveyard,Library,Armory,Cathedral")
	check("tooltip: each wing's levels", table.concat(GameTooltip.right, ","), "30-38,33-41,36-44,38-46")
end

OpenMap(1439)
check("Darkshore has no door", #Shown(), 0)
OpenMap(1600)
check("a cave's map shows none", #Shown(), 0)

-- ---------------------------------------------------------------- continent and world maps

OpenMap(1415)
check("Eastern Kingdoms: 17 entrances", #Shown(), 17)
OpenMap(1414)
check("Kalimdor: 12 entrances, none of the other continent's", #Shown(), 12)
OpenMap(947)
check("the world map: all 29", #Shown(), 29)

-- ---------------------------------------------------------------- switches

OpenMap(1427)
set("raidZone", false)
check("raids off on zone maps: saved", db.raidZone, false)
check("raids off on zone maps: the shared pin stays for its dungeons", #Shown(), 1)
tip = Tip(Shown()[1])
check("raids off on zone maps: the tooltip names the dungeons only", tip.title, "Dungeons")
check("raids off on zone maps: two lines", #tip.left, 2)
OpenMap(1445)
check("raids off on zone maps: Onyxia's Lair goes", PinOf("Onyxia's Lair"), nil)
check("raids off on zone maps: the dungeons stay", #Shown(), 2)
OpenMap(1414)
check("raids off on zone maps: continents keep them", #Shown(), 12)
set("raidZone", true)

OpenMap(1427)
set("dungeonZone", false)
check("dungeons off on zone maps: the shared pin shows its raids", #Shown(), 1)
check("dungeons off on zone maps: it looks like a raid", Shown()[1].icon.atlas, "raid")
check("dungeons off on zone maps: the tooltip says raids", Tip(Shown()[1]).title, "Raids")
OpenMap(1436)
check("dungeons off on zone maps: Westfall shows none", #Shown(), 0)
set("dungeonZone", true)
check("dungeons back on: Westfall at once", #Shown(), 1)

OpenMap(1415)
set("dungeonContinent", false)
check("dungeons off on continent maps: the Eastern Kingdoms' raids only (Zul'Gurub, Blackrock)", #Shown(), 2)
OpenMap(1427)
check("dungeons off on continent maps: zone maps keep them", Tip(Shown()[1]).title, "Dungeons and raids")
OpenMap(947)
set("raidContinent", false)
check("both off on continent maps: the world map shows none", #Shown(), 0)
set("dungeonContinent", true)
set("raidContinent", true)
check("both back on: the world map at once", #Shown(), 29)

OpenMap(1445)
set("raidSize", 30)
set("raidAlpha", 50)
check("raid icon size changes at once", PinOf("Onyxia's Lair").width, 30)
check("raid opacity changes at once", PinOf("Onyxia's Lair").alpha, 0.5)
check("the dungeon beside it keeps its own size", PinOf("Razorfen Downs").width, 20)
OpenMap(1436)
check("a dungeon keeps its own size", Shown()[1].width, 20)
check("a dungeon keeps its own opacity", Shown()[1].alpha, 1)
set("dungeonSize", 16)
set("dungeonAlpha", 70)
check("dungeon icon size changes at once", Shown()[1].width, 16)
near("dungeon opacity changes at once", Shown()[1].alpha, 0.7)
OpenMap(1427)
check("a shared pin with a dungeon takes the dungeon's size", Shown()[1].width, 16)

-- The client draws its own entrances on a map: ours stay off it.
GameEntrances[1436] = { { areaPoiID = 1, name = "Deadmines" } }
OpenMap(1436)
check("the game's own entrances: none of ours on that map", #Shown(), 0)
GameEntrances[1436] = nil
OpenMap(1436)
check("the game's own entrances gone: ours again", #Shown(), 1)
CloseMap()
check("the map closed: the pins go", #Shown(), 0)

-- ---------------------------------------------------------------- commands

PlayerMapID = 1436
PlayerPos = { 0.4, 0.5 }
local out = slash("")
check("/kwe: the zone's doors", has(out, "Westfall: Deadmines"), true)
check("hub: the zone's doors", ns.HubStatus(), "Here: Deadmines")

PlayerMapID = 1439
PlayerPos = { 0.5, 0.5 }
out = slash("")
check("/kwe in a zone with none says so", has(out, "No dungeon or raid door in Darkshore"), true)
check("/kwe names the nearest on the continent", has(out, "Nearest: Blackfathom Deeps |cffaaaaaa(Dungeon, levels 24-32)|r, Ashenvale |cffaaaaaa(2,111 yards)|r"), true)
check("hub: how many", ns.HubStatus(), "32 dungeons and raids on the map")

out = slash("all")
check("/kwe all: the count", has(out, "28 dungeons and 4 raids (game data " .. ns.Data.build .. "):"), true)
check("/kwe all: a raid's line", has(out, "Molten Core |cffaaaaaa(Raid, level 60)|r, Searing Gorge"), true)
check("/kwe all: a new dungeon's line", has(out, "City of Dalaran |cffaaaaaa(Dungeon, levels 28-35)|r"), true)
check("/kwe all: no line for doors it lacks", has(out, "No door"), false)

out = slash("molten")
check("/kwe <name>: where it is", has(out, "Molten Core |cffaaaaaa(Raid, level 60)|r, Searing Gorge"), true)
out = slash("razorfen")
check("/kwe <name>: every match, nearest first", out[1]:find("Razorfen Kraul", 1, true) ~= nil and out[2]:find("Razorfen Downs", 1, true) ~= nil, true)
check("/kwe <name>: how to mark it", has(out, "/kwe go razorfen marks it on your map"), true)
out = slash("xyzzy")
check("/kwe <nothing>", has(out, "No dungeon or raid called \"xyzzy\""), true)
out = slash("help")
check("/kwe help names go", has(out, "/kwe go [name]"), true)

Waypoint, Tracked = nil, false
out = slash("go molten core")
check("/kwe go <name>: marked", has(out, "Marked on your map: Molten Core"), true)
check("/kwe go <name>: the game's pin on the raid's own door, in its zone", Waypoint and Waypoint.uiMapID, 1428)
check("/kwe go <name>: followed", Tracked, true)
-- TomTom loaded (0.50.0): its arrow on the same spot, named, and the last one replaced.
do
	local added, removed = {}, {}
	TomTom = {
		AddWaypoint = function(_, m, x, y, opts)
			added[#added + 1] = { m = m, x = x, y = y, title = opts and opts.title }
			return #added
		end,
		RemoveWaypoint = function(_, uid)
			removed[#removed + 1] = uid
		end,
	}
	slash("go molten core")
	check("TomTom: an arrow on the same map", added[1] and added[1].m, 1428)
	check("...named for the door", added[1] and added[1].title, "Molten Core")
	slash("go molten core")
	check("...and the next one replaces it", removed[1], 1)
	TomTom = nil
	added = {}
	slash("go molten core")
	check("without TomTom only the game's pin", #added, 0)
end

Waypoint, Tracked = nil, false
out = slash("go")
check("/kwe go: the nearest", has(out, "Marked on your map: Blackfathom Deeps"), true)
PlayerPos = nil -- a dungeon: the client will not say where the player is
out = slash("go")
check("place unknown: /kwe go says so", has(out, "Cannot tell where you are here."), true)
out = slash("")
check("place unknown: no nearest line", has(out, "Nearest:"), false)
local saved = { C_Map.SetUserWaypoint, UiMapPoint }
C_Map.SetUserWaypoint, UiMapPoint = nil, nil
out = slash("go deadmines")
check("a client without map pins: says so", has(out, "The map takes no pin there: Deadmines"), true)
C_Map.SetUserWaypoint, UiMapPoint = saved[1], saved[2]

-- The client's own names, in the player's language.
ZoneTexts[36] = "Las Minas de la Muerte"
OpenMap(1436)
check("the client's name in the tooltip", Tip(Shown()[1]).title, "Las Minas de la Muerte")
out = slash("minas")
check("/kwe finds the client's name", has(out, "Las Minas de la Muerte"), true)
out = slash("deadmines")
check("/kwe finds the English name too", has(out, "Las Minas de la Muerte"), true)
issecretvalue = function(v)
	return v == "secret"
end
ZoneTexts[33] = "secret"
check("a secret name: the English one", ns.Name(ns.Data.instances[1]), "Shadowfang Keep")
issecretvalue = nil

-- ---------------------------------------------------------------- off

OpenMap(1436)
check("on: pins shown", #Shown(), 1)
capture(function()
	SlashCmdList.KROOLWORLDFOREVER("entrances off")
end)
check("/kwf entrances off", ns.enabled, false)
check("off: the pins go at once", #Shown(), 0)
OpenMap(947)
check("off: another map shows none", #Shown(), 0)
ZoomMap(2)
check("off: zooming shows none", #Shown(), 0)
ZoomMap(1)
out = slash("")
check("off: /kwe says it is off", has(out, "is off"), true)
capture(function()
	SlashCmdList.KROOLWORLDFOREVER("entrances on")
end)
check("/kwf entrances on", ns.enabled, true)
check("on again: the open map gets its pins", #Shown(), 29)

-- OpenMap (another addon) swaps in its own stitched map with its own icons: the pins stand aside
-- while it is on and come back when it goes off.
local here = WorldMapFrame:GetMapID()
local before = #Shown()
check("OpenMap: the test starts with pins", before > 0, true)
local stitched, watched = false, {}
OpenMapAPI = {
	IsStitched = function()
		return stitched
	end,
	Showing = function()
		return stitched and "stitched" or false
	end,
	RegisterCallback = function(owner, event, fn)
		watched[#watched + 1] = { owner = owner, event = event, fn = fn }
	end,
}
-- (every feature of the bundle registers; OpenMap calls each, as CallbackHandler does)
local function Mine()
	local n, event = 0, nil
	for _, w in ipairs(watched) do
		if w.owner == ns then
			n, event = n + 1, w.event
		end
	end
	return n, event
end
local function Fire(on)
	for _, w in ipairs(watched) do
		w.fn("OpenMap_StitchedChanged", on)
	end
end
FireEvent("ADDON_LOADED", "OpenMap")
check("OpenMap: watched once it loads", (Mine()), 1)
check("OpenMap: watches its stitched map", select(2, Mine()), "OpenMap_StitchedChanged")
FireEvent("ADDON_LOADED", "SomeOtherAddon")
check("OpenMap: watched only once", (Mine()), 1)
stitched = true
Fire(true)
check("OpenMap on: the pins go at once", #Shown(), 0)
OpenMap(here)
check("OpenMap on: opening the map shows none", #Shown(), 0)
stitched = false
Fire(false)
check("OpenMap off: the pins come back at once", #Shown(), before)
OpenMapAPI.Showing = function()
	return "pad"
end
OpenMap(here)
check("OpenMap's controller view: none", #Shown(), 0)
OpenMapAPI = {
	IsStitched = function()
		error("broken")
	end,
}
OpenMap(here)
check("OpenMap erroring: the pins show", #Shown(), before)
OpenMapAPI = nil
OpenMap(here)
check("no OpenMap: the pins show", #Shown(), before)

local mine = 0
for _, err in ipairs(KroolWorldForeverDB.errors or {}) do
	if err.feature == "entrances" then
		mine = mine + 1
		realPrint("  caught: " .. tostring(err.where) .. ": " .. tostring(err.message))
	end
end
check("no errors caught in Dungeon Entrances", mine, 0)

realPrint(("%d checks, %d failed"):format(count, failures))
if failures > 0 then
	error(failures .. " check(s) failed")
end
