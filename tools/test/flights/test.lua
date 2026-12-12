-- Flight Times behavior checks. Runs after stubs.lua and the whole bundle.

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
local function has(text, needle)
	return tostring(text):find(needle, 1, true) ~= nil
end

local root = __ns
local ns = root.features.flights

-- ---------------------------------------------------------------- lifecycle and data

FireEvent("ADDON_LOADED", "KroolWorldForever")
capture(function()
	FireEvent("PLAYER_LOGIN")
end)
local db = KroolWorldForeverDB.features.flights
check("feature slice kept", type(db), "table")
check("on by default", ns.enabled, true)
check("data: the build", ns.data.build, "1.60.1.71309")
check("data: Ironforge to Stormwind, in yards", ns.data.paths[6][2], 6352)
check("data: Stormwind's name", ns.data.nodes[2].name, "Stormwind, Elwynn")
check("data: Stormwind is Alliance", ns.data.nodes[2].side, 1)
check("data: a flight point you discover", ns.data.nodes[2].learn, true)
check("data: the Plaguewood tower's flight is not discovered", ns.data.nodes[84].learn, false)
-- Only what Forever flies: its own new flight points in, its unfinished and old ones out.
check("data: Forever's Rog'mar, Riverglades", ns.data.nodes[3203] and ns.data.nodes[3203].learn, true)
check("data: Forever's Farholde Keep, Riverglades", ns.data.nodes[3276] and ns.data.nodes[3276].learn, true)
check("data: Forever's Summit of Eternity, Mount Hyjal", ns.data.nodes[559] and ns.data.nodes[559].learn, true)
check("data: Forever's Tainted Foothills, Mount Hyjal", ns.data.nodes[3242] and ns.data.nodes[3242].learn, true)
check("data: not Tidegear Coast (no side, no path yet)", ns.data.nodes[3205], nil)
check("data: not Powderfuse Port's Horde master (no side, no path yet)", ns.data.nodes[3274], nil)
check("data: not Powderfuse Port's Alliance master", ns.data.nodes[3275], nil)
check("data: not the zzOLD Riverglades masters", (ns.data.nodes[3206] or ns.data.nodes[3207] or ns.data.nodes[3208]), nil)
check("data: not the zeppelins' generic target", ns.data.nodes[24], nil)
check("data: not Zephras Isle's quest path", ns.data.nodes[3361], nil)
local continents = {}
for _, node in pairs(ns.data.nodes) do
	continents[node.map] = true
end
check("data: Eastern Kingdoms, Kalimdor and Alterac Valley only", (function()
	for map in pairs(continents) do
		if map ~= 0 and map ~= 1 and map ~= 30 then
			return map
		end
	end
	return "none else"
end)(), "none else")
check("one hook on the cost line", HookCount.GameTooltip_AddMoneyLine, 1)
check("one hook on taking a flight", HookCount.TakeTaxiNode, 1)
check("one hook on landing early", HookCount.TaxiRequestEarlyLanding, 1)

check("a clock: seconds", ns.Clock(45), "0:45")
check("a clock: minutes", ns.Clock(245), "4:05")

-- ---------------------------------------------------------------- estimates under the cost

local lines = HoverPin(2)
check("Stormwind: the cost first", lines[2], "money 50")
check("Stormwind: the time under it", lines[3], "Flight time: about 3:20")
check("Stormwind: nothing more", lines[4], nil)
lines = HoverPin(3)
check("Sentinel Hill, two hops: the sum", lines[3], "Flight time: about 4:30")
check("Lakeshire, through Stormwind", HoverPin(4)[3], "Flight time: about 5:05")
check("a route the data does not know: no time", HoverPin(5)[3], nil)
check("this flight master: no cost, no time", HoverPin(1)[2], nil)
check("route: through Stormwind", table.concat(ns.Route(3), ">"), "6>2>4")

-- Any other money line is left alone.
GameTooltip.lines = {}
GameTooltip:SetOwner(CreateFrame("Frame", "SomeVendorButton"))
GameTooltip_AddMoneyLine(GameTooltip, 99)
check("a vendor's price: no time", GameTooltip.lines[2], nil)
GameTooltip.lines = {}
GameTooltip:SetOwner(nil)
GameTooltip_AddMoneyLine(GameTooltip, 99)
check("no owner: no time", GameTooltip.lines[2], nil)

-- ---------------------------------------------------------------- timing a flight

check("hub: nothing timed", ns.HubStatus(), "No flights timed yet on this character")
check("/kwfly: nothing timed", has(capture(function()
	SlashCmdList.KROOLWORLDFOREVER_FLIGHTS("")
end), "no flights timed yet"), true)

HoverPin(2)
Fly(2, 180)
local mine = db.chars["Stone-God"]
check("a flight: kept for this character", type(mine), "table")
check("a flight: the route's time", mine.routes["6>2"], 180)
check("a flight: counted", mine.n, 1)
check("a flight: the estimate it had", mine.last.est, 199)
lines = HoverPin(2)
check("a flown route: its time", lines[3], "Flight time: 3:00 |cffaaaaaa(timed)|r")
check("an unflown route learns the pace", HoverPin(3)[3], "Flight time: about 4:05")
check("hub: one timed", ns.HubStatus(), "1 flight timed; 9% faster than the estimate")

-- Taken without a hover first (a keybind, or another addon): the taxi map is asked again.
HoverPin(2)
Fly(4, 290)
check("taken without hovering it: still timed", mine.routes["6>2>5"], 290)
check("two flights", mine.n, 2)

-- What is not a flight's time.
Fly(4, 100, { early = true })
check("landed early: not kept", mine.routes["6>2>5"], 290)
check("landed early: not counted", mine.n, 2)
Fly(4, 290, { wait = 30 })
check("left the ground long after the click: not kept", mine.n, 2)
Fly(4, 10)
check("far off the estimate: not kept", mine.n, 2)
Fly(5, 100)
check("a route the data does not know: not kept", mine.n, 2)
FireEvent("PLAYER_CONTROL_LOST") -- a stun, with no flight taken
Clock = Clock + 20
FireEvent("PLAYER_CONTROL_GAINED")
check("losing control without a flight: nothing", mine.n, 2)

local out = capture(function()
	SlashCmdList.KROOLWORLDFOREVER_FLIGHTS("")
end)
check("/kwfly: the count and pace", has(out, "2 flights timed on this character; they fly 7% faster than the estimate."), true)
check("/kwfly: the last flight", has(out, "Last: Ironforge > Stormwind > Lakeshire, 4:50 (estimate was"), true)
check("/kwfly: each route", has(out, "Ironforge > Stormwind: 3:00"), true)
check("/kwfly: no flight map yet", has(out, "open a flight map to see them"), true)

-- Another character: no flights of its own, so the account's pace.
Me = "Alt-One"
check("another character: the shared pace", HoverPin(2)[3], "Flight time: about 3:05")
check("another character: hub", ns.HubStatus(), "No flights timed yet on this character")
check("/kwfly: the shared pace", has(capture(function()
	SlashCmdList.KROOLWORLDFOREVER_FLIGHTS("")
end), "your other characters' flights: 7% faster"), true)
Me = "Stone-God"
root.Chars()["Alt-Two"] = { level = 20 }
db.chars["Alt-Two"] = { routes = { ["6>2"] = 150 }, ratios = { 0.75 }, n = 1 }
root.ForgetChar("Alt-Two")
check("forgetting a character drops its flights", db.chars["Alt-Two"], nil)

-- The client's on-taxi flag lags the control events, both ways (InFlight waits for it too).
HoverPin(3)
TakeTaxiNode(3)
Clock = Clock + 1
Taxi.onTaxi = false
FireEvent("PLAYER_CONTROL_LOST") -- not on the taxi yet
Taxi.onTaxi = true
RunAfters() -- a moment later it is
Clock = Clock + 240
FireEvent("PLAYER_CONTROL_GAINED") -- control back, the flag not cleared yet
check("landing with the flag still set: not kept yet", mine.routes["6>2>4"], nil)
Clock = Clock + 1
Taxi.onTaxi = false
RunAfters()
check("the flag lagging both ways: timed, to the landing", mine.routes["6>2>4"], 240)
check("three flights", mine.n, 3)

-- A stop on the way (control back, still on the taxi): the flight goes on to the last landing.
HoverPin(4)
TakeTaxiNode(4)
Clock = Clock + 1
Taxi.onTaxi = true
FireEvent("PLAYER_CONTROL_LOST")
Clock = Clock + 100
FireEvent("PLAYER_CONTROL_GAINED")
RunAfters() -- still on the taxi a moment later
check("a stop on the way: not the end", mine.routes["6>2>5"], 290)
Clock = Clock + 180
Taxi.onTaxi = false
FireEvent("PLAYER_CONTROL_GAINED")
check("a stop on the way: the whole flight", mine.routes["6>2>5"], 280)
check("four flights", mine.n, 4)

-- A click that flew nowhere, then a stun that never put the player on a taxi.
TakeTaxiNode(2)
Clock = Clock + 2
Taxi.onTaxi = false
FireEvent("PLAYER_CONTROL_LOST")
RunAfters()
Clock = Clock + 190
FireEvent("PLAYER_CONTROL_GAINED")
check("a stun after a click, never on a taxi: not kept", mine.n, 4)
check("a stun after a click: the route keeps its time", mine.routes["6>2"], 180)

-- Another flight master: the last one's hovered route is never lent to this one's click.
HoverPin(3)
FireEvent("TAXIMAP_CLOSED")
FireEvent("TAXIMAP_OPENED")
Taxi.secretNodes = true -- a map this addon cannot read
Fly(3, 250)
Taxi.secretNodes = nil
check("another flight master: not timed as the last one's route", mine.n, 4)
HoverPin(3)
HoverPin(5) -- a route the data does not know
Taxi.secretNodes = true
Fly(5, 250)
Taxi.secretNodes = nil
check("hovering a route with no time forgets the last hover", mine.n, 4)

-- Forever's Frequent Flier talent learned since a route was flown: that time, scaled, is an estimate.
local ratios = mine.ratios
mine.ratios = { 0.7, 0.7, 0.7 }
check("the pace moved since: the flown route scaled", HoverPin(2)[3], "Flight time: about 2:20")
mine.ratios = ratios
check("the pace back: the flown route's own time", HoverPin(2)[3], "Flight time: 3:00 |cffaaaaaa(timed)|r")

-- ---------------------------------------------------------------- what the client will not say

local button = TaxiButton(2)
local realID = button.GetID
button.GetID = function()
	return Secret()
end
check("a secret slot: no time", HoverPin(2)[3], nil)
button.GetID = realID
Taxi.secretNodes = true
check("a secret node list: no time", HoverPin(2)[3], nil)
Taxi.secretNodes = nil
local api = C_TaxiMap
C_TaxiMap = nil
check("no taxi map API: no time", HoverPin(2)[3], nil)
C_TaxiMap = api

-- ---------------------------------------------------------------- undiscovered flight points

local function near(a, b)
	return type(a) == "number" and math.abs(a - b) < 0.01
end
local function hasName(list, name)
	for _, n in ipairs(list) do
		if n == name then
			return true
		end
	end
	return false
end
local function Report()
	return capture(function()
		SlashCmdList.KROOLWORLDFOREVER_FLIGHTS("")
	end)
end

check("option: undiscovered on by default", db.undiscovered, true)
-- TaxiFrame comes with Blizzard_UIPanels_Game: here it arrives after this addon.
local taxi, bg = MakeTaxiFrame()
FireEvent("ADDON_LOADED", "Blizzard_UIPanels_Game")
FireEvent("ADDON_LOADED", "SomethingElse")
check("the flight map: its show and hide hooked once", #taxi.hooks, 2)
taxi:Show()
RunHooks(taxi, "OnShow")
local names = Shown(ns.pins)
check("Alliance's undiscovered Eastern Kingdoms flight points", #names, 13)
check("one the client lists but the map does not draw: grey", hasName(names, "Menethil Harbor, Wetlands"), true)
check("Farholde Keep, Forever's own", hasName(names, "Farholde Keep, Riverglades"), true)
check("not one it knows", hasName(names, "Stormwind, Elwynn"), false)
check("not the Horde's", hasName(names, "Undercity, Tirisfal"), false)
check("not a flight nobody discovers", hasName(names, "Plaguewood Tower, Eastern Plaguelands"), false)
check("not Kalimdor's", hasName(names, "Auberdine, Darkshore"), false)
local pin = PinFor(ns.pins, "Menethil Harbor, Wetlands")
local node7 = ns.data.nodes[7]
local mx, my = Project(node7.x, node7.y)
check("a pin: on the map's picture", pin.point[2], bg)
check("a pin: from its bottom left, as TaxiFrame places its buttons", pin.point[3], "BOTTOMLEFT")
check("a pin: across, where the client puts it", pin.point[4], math.floor(mx * 580 + 0.5))
check("a pin: up, where the client puts it", pin.point[5], math.floor((1 - my) * 580 + 0.5))
check("a pin: the world map's undiscovered mark", pin.icon.atlas, "TaxiNode_Undiscovered")
check("a pin: grey", pin.icon.desaturated, true)
check("a pin: dim", pin.alpha, ns.UNFOUND_ALPHA)
check("a pin: under the known buttons", pin.level, TaxiRouteMap:GetFrameLevel())
GameTooltip.lines = {}
pin.scripts.OnEnter(pin)
check("a pin's tooltip: the place", GameTooltip.lines[1], "Menethil Harbor, Wetlands")
check("a pin's tooltip: what to do", has(GameTooltip.lines[2], "Not discovered yet"), true)
check("a pin's tooltip: no flight time", GameTooltip.lines[3], nil)
check("/kwfly: what the map showed", has(Report(), "Last flight map: 5 flight points known, 13 not discovered yet (grey, placed by the map)."), true)

-- A projection that misses the buttons: the known buttons place the rest.
ProjectionOff = 0.05
RunHooks(taxi, "OnShow")
pin = PinFor(ns.pins, "Menethil Harbor, Wetlands")
check("projection off: still 13", #Shown(ns.pins), 13)
check("projection off: placed from the known buttons", pin.point[4], math.floor(mx * 580 + 0.5))
check("/kwfly: placed from the known ones", has(Report(), "(grey, placed from the known ones)"), true)
ProjectionOff = 0

-- Only the flight master itself known (a new character's first): the map still places the rest.
local all = Taxi.nodes
Taxi.nodes = { all[1], all[5], all[6] }
RunHooks(taxi, "OnShow")
check("one known flight point: the rest grey", #Shown(ns.pins), 16)
local cmap = C_Map
C_Map = nil
RunHooks(taxi, "OnShow")
check("one known point and no projection: nothing to place them by", #Shown(ns.pins), 0)
check("/kwfly: could not be placed", has(Report(), "(grey, could not be placed)"), true)
C_Map = cmap
Taxi.nodes = all

Faction = "Horde"
RunHooks(taxi, "OnShow")
names = Shown(ns.pins)
check("a Horde character: the Horde's", hasName(names, "Undercity, Tirisfal"), true)
check("a Horde character: Forever's Rog'mar", hasName(names, "Rog'mar, Riverglades"), true)
check("a Horde character: not the Alliance's", hasName(names, "Menethil Harbor, Wetlands"), false)
check("a Horde character: Booty Bay's Horde master", #names, 13)
Faction = "Alliance"

-- Kalimdor's flight map: Kalimdor's only (no projection here, so placed from the known buttons).
Taxi.nodes = {
	{ slotIndex = 1, nodeID = 26, name = "Auberdine, Darkshore", state = 0, type = "CURRENT" },
	{ slotIndex = 2, nodeID = 27, name = "Rut'theran Village, Teldrassil", state = 1, type = "REACHABLE" },
	{ slotIndex = 3, nodeID = 28, name = "Astranaar, Ashenvale", state = 1, type = "REACHABLE" },
}
RunHooks(taxi, "OnShow")
names = Shown(ns.pins)
check("Kalimdor: Forever's Summit of Eternity", hasName(names, "Summit of Eternity, Mount Hyjal"), true)
check("Kalimdor: Forever's Tainted Foothills", hasName(names, "Tainted Foothills, Mount Hyjal"), true)
check("Kalimdor: Feathermoon", hasName(names, "Feathermoon, Feralas"), true)
check("Kalimdor: not the Eastern Kingdoms'", hasName(names, "Menethil Harbor, Wetlands"), false)
check("Kalimdor: not the druids' Nighthaven", hasName(names, "Nighthaven, Moonglade"), false)
check("Kalimdor: the ones on the picture", #names, 12)
Taxi.nodes = all

root.SetOption(ns, "undiscovered", false)
RunHooks(taxi, "OnShow")
check("Show Undiscovered unticked: no pins", #Shown(ns.pins), 0)
check("Show Undiscovered unticked: still the times", HoverPin(2)[3], "Flight time: 3:00 |cffaaaaaa(timed)|r")
check("/kwfly: turned off", has(Report(), "Undiscovered flight points: turned off."), true)
root.SetOption(ns, "undiscovered", true)
check("ticked again: the pins", #Shown(ns.pins), 13)
taxi:Hide()
RunHooks(taxi, "OnHide")
check("the flight map closed: no pins", #Shown(ns.pins), 0)

-- ---------------------------------------------------------------- off

taxi:Show()
RunHooks(taxi, "OnShow")
capture(function()
	SlashCmdList.KROOLWORLDFOREVER("flights off")
end)
check("/kw flights off", ns.enabled, false)
check("off: no undiscovered pins", #Shown(ns.pins), 0)
RunHooks(taxi, "OnShow")
check("off: opening the map brings none back", #Shown(ns.pins), 0)
check("off: no time under the cost", HoverPin(3)[3], nil)
Fly(3, 240)
check("off: a flight is not timed", mine.n, 4)
capture(function()
	SlashCmdList.KROOLWORLDFOREVER("flights on")
end)
check("/kw flights on", ns.enabled, true)
check("on again: the time", HoverPin(2)[3], "Flight time: 3:00 |cffaaaaaa(timed)|r")
check("on again: still one hook on the cost line", HookCount.GameTooltip_AddMoneyLine, 1)
check("on again: still one hook on taking a flight", HookCount.TakeTaxiNode, 1)
check("on again: the pins come back", #Shown(ns.pins), 13)
check("on again: the flight map hooked once still", #taxi.hooks, 2)

-- The core catches every error; none may come from this feature.
local logged = {}
for _, e in ipairs(type(KroolWorldForeverDB.errors) == "table" and KroolWorldForeverDB.errors or {}) do
	if type(e) == "table" and e.feature == "flights" then
		logged[#logged + 1] = tostring(e.where) .. ": " .. tostring(e.message)
	end
end
check("no errors logged by the feature", table.concat(logged, " | "), "")

realPrint(("%d checks, %d failed"):format(count, failures))
if failures > 0 then
	error(failures .. " check(s) failed")
end
