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
check("a route the data does not know: no time", HoverPin(5)[3], nil)
check("this flight master: no cost, no time", HoverPin(1)[2], nil)
check("route: through Stormwind", table.concat(ns.Route(3, Pin(3)), ">"), "6>2>4")

-- The old TaxiFrame's buttons.
local button = TaxiButton(4)
GameTooltip.lines = {}
GameTooltip:SetOwner(button)
GameTooltip:AddLine("Lakeshire, Redridge")
GameTooltip_AddMoneyLine(GameTooltip, 110)
check("the old taxi frame: Lakeshire's time", GameTooltip.lines[3], "Flight time: about 5:05")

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

-- ---------------------------------------------------------------- what the client will not say

local pin = Pin(2)
pin.taxiNodeData = { slotIndex = Secret(), nodeID = 2, state = 1 }
GameTooltip.lines = {}
GameTooltip:SetOwner(pin)
GameTooltip_AddMoneyLine(GameTooltip, 50)
check("a secret slot: no time", GameTooltip.lines[2], nil)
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

check("option: undiscovered on by default", db.undiscovered, true)
-- Blizzard_FlightMap loads on demand: its frame arrives later than this addon.
local map, canvas = MakeFlightMap()
FireEvent("ADDON_LOADED", "Blizzard_FlightMap")
local mapHooks = HookCount.OnMapChanged
FireEvent("ADDON_LOADED", "SomethingElse")
check("the flight map is hooked once", HookCount.OnMapChanged, mapHooks)
check("the flight map: its show and hide hooked", #map.hooks, 2)
map:Show()
RunHooks(map, "OnShow")
local names = Shown(ns.flightPins)
check("flight map: Alliance's undiscovered Eastern Kingdoms flight points", #names, 13)
check("flight map: Menethil Harbor", hasName(names, "Menethil Harbor, Wetlands"), true)
check("flight map: Farholde Keep, Forever's own", hasName(names, "Farholde Keep, Riverglades"), true)
check("flight map: not one it knows", hasName(names, "Stormwind, Elwynn"), false)
check("flight map: not the Horde's", hasName(names, "Undercity, Tirisfal"), false)
check("flight map: not a flight nobody discovers", hasName(names, "Plaguewood Tower, Eastern Plaguelands"), false)
check("flight map: not Kalimdor's", hasName(names, "Auberdine, Darkshore"), false)
local pin = PinFor(ns.flightPins, "Menethil Harbor, Wetlands")
local node7 = ns.data.nodes[7]
local mx, my = Project(node7.x, node7.y)
check("a pin: on the map's canvas", pin.point[2], canvas)
check("a pin: across, where the client puts it", near(pin.point[4], 1000 * mx), true)
check("a pin: down, where the client puts it", near(pin.point[5], -750 * my), true)
check("a pin: the world map's undiscovered mark", pin.icon.atlas, "TaxiNode_Undiscovered")
check("a pin: grey", pin.icon.desaturated, true)
check("a pin: dim", pin.alpha, ns.UNFOUND_ALPHA)
check("a pin: under the map's own flight points", pin.level, ns.UNFOUND_LEVEL)
GameTooltip.lines = {}
pin.scripts.OnEnter(pin)
check("a pin's tooltip: the place", GameTooltip.lines[1], "Menethil Harbor, Wetlands")
check("a pin's tooltip: what to do", has(GameTooltip.lines[2], "Not discovered yet"), true)
check("a pin's tooltip: no flight time", GameTooltip.lines[3], nil)
map.zoom = 2
map:OnCanvasScaleChanged()
check("zoomed in: the pin keeps its size", pin.scale, 0.5)
check("zoomed in: and its spot", near(pin.point[4], 2000 * mx), true)
map.zoom = 1
map:OnCanvasScaleChanged()

Faction = "Horde"
map:OnMapChanged()
names = Shown(ns.flightPins)
check("a Horde character: the Horde's", hasName(names, "Undercity, Tirisfal"), true)
check("a Horde character: not the Alliance's", hasName(names, "Menethil Harbor, Wetlands"), false)
check("a Horde character: Booty Bay's Horde master", #names, 13)
Faction = "Alliance"
map.mapID = 1414
map:OnMapChanged()
check("a map with none of the known flight points: no pins", #Shown(ns.flightPins), 0)
map.mapID = Taxi.mapID
map:OnMapChanged()
check("back: the pins", #Shown(ns.flightPins), 13)

root.SetOption(ns, "undiscovered", false)
check("Show Undiscovered unticked: no pins", #Shown(ns.flightPins), 0)
check("Show Undiscovered unticked: still the times", HoverPin(2)[3], "Flight time: 3:00 |cffaaaaaa(timed)|r")
root.SetOption(ns, "undiscovered", true)
check("ticked again: the pins", #Shown(ns.flightPins), 13)
map:Hide()
RunHooks(map, "OnHide")
check("the flight map closed: no pins", #Shown(ns.flightPins), 0)

-- The old TaxiFrame.
local taxi, bg = MakeTaxiFrame()
FireEvent("ADDON_LOADED", "Blizzard_UIPanels_Game")
check("the old taxi frame: hooked", #taxi.hooks, 2)
taxi:Show()
RunHooks(taxi, "OnShow")
names = Shown(ns.taxiPins)
check("old taxi frame: the same 13", #names, 13)
pin = PinFor(ns.taxiPins, "Menethil Harbor, Wetlands")
check("old taxi frame: on its picture", pin.point[2], bg)
check("old taxi frame: from its bottom left", pin.point[3], "BOTTOMLEFT")
check("old taxi frame: across, from the known points", pin.point[4], math.floor(mx * 580 + 0.5))
check("old taxi frame: up, from the known points", pin.point[5], math.floor((1 - my) * 580 + 0.5))
local all = Taxi.nodes
Taxi.nodes = { all[1], all[5] } -- Ironforge and one the data does not know: nothing to fit
RunHooks(taxi, "OnShow")
check("old taxi frame: one known point cannot place the rest", #Shown(ns.taxiPins), 0)
Taxi.nodes = all
RunHooks(taxi, "OnShow")
check("old taxi frame: back", #Shown(ns.taxiPins), 13)

-- ---------------------------------------------------------------- off

map:Show()
RunHooks(map, "OnShow")
capture(function()
	SlashCmdList.KROOLWORLDFOREVER("flights off")
end)
check("/kw flights off", ns.enabled, false)
check("off: no undiscovered pins on the flight map", #Shown(ns.flightPins), 0)
check("off: none on the old taxi frame", #Shown(ns.taxiPins), 0)
map:OnMapChanged()
RunHooks(taxi, "OnShow")
check("off: a map change brings none back", #Shown(ns.flightPins) + #Shown(ns.taxiPins), 0)
check("off: no time under the cost", HoverPin(3)[3], nil)
Fly(3, 240)
check("off: a flight is not timed", mine.routes["6>2>4"], nil)
capture(function()
	SlashCmdList.KROOLWORLDFOREVER("flights on")
end)
check("/kw flights on", ns.enabled, true)
check("on again: the time", HoverPin(2)[3], "Flight time: 3:00 |cffaaaaaa(timed)|r")
check("on again: still one hook on the cost line", HookCount.GameTooltip_AddMoneyLine, 1)
check("on again: still one hook on taking a flight", HookCount.TakeTaxiNode, 1)
check("on again: the pins come back", #Shown(ns.flightPins), 13)
check("on again: the flight map hooked once still", #map.hooks, 2)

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
