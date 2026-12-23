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
-- Sets an option as the player would: its control on the settings page, or (an option the grid
-- sets, kept off the page) through root.SetOption, as the grid does.
local function set(key, value, feature)
	capture(function()
		local setting = RegisteredSettings["KroolWorldForever_" .. (feature or "mapicons") .. "_" .. key]
		if setting then
			setting:SetValue(value)
		else
			__ns.SetOption(__ns.features[feature or "mapicons"], key, value)
			if feature and feature ~= "mapicons" then
				__ns.features.mapicons.Redraw() -- (the grid does this after a part's option)
			end
		end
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
-- Questie 12.19.1's townsfolk pictures (QuestieMenu.lua's texture map, and tracking\<key> for the rest),
-- each in the client's file list (wago.tools /api/files, 2026-12-13).
local TRACK = "Interface\\Minimap\\tracking\\"
local QUESTIE_FILES = {}
for _, key in ipairs({ "flightmaster", "innkeeper", "banker", "auctioneer", "mailbox", "transmogrifier", "repair", "class", "profession", "battlemaster", "stablemaster", "reagents", "poisons", "ammunition" }) do
	QUESTIE_FILES[TRACK .. key] = true
end
QUESTIE_FILES["Interface\\raidframe\\raid-icon-rez"] = true
-- The game's icons Map Icons draws (Questie's choices; each in the client's file list, 2026-12-13).
for _, icon in ipairs({ "Spell_Fire_FlameBlades", "INV_Hammer_20", "INV_Fabric_Moonrag_01", "Ability_DualWield", "ClassIcon_Mage", "ClassIcon_Shaman" }) do
	QUESTIE_FILES["Interface\\Icons\\" .. icon] = true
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

-- One page: Map Icons' own options, then each part under a header, with its Enabled box. What the
-- grid sets (every kind's cells) is not on the page.
local page = RegisteredSettings.KroolWorldForever_mapicons_minimapSize.category
check("Map Icons has its page", page and page.name, "Map Icons")
check("Dungeon Entrances' switch is on Map Icons' page", RegisteredSettings.KroolWorldForever_entrances_enabled.category, page)
check("Boats And Zeppelins' switch is on Map Icons' page", RegisteredSettings.KroolWorldForever_transports_enabled.category, page)
check("its options the grid does not set are too", RegisteredSettings.KroolWorldForever_transports_openMap.category, page)
check("a part's grid option is off the page", RegisteredSettings.KroolWorldForever_entrances_dungeonSize, nil)
check("so is the boats' size", RegisteredSettings.KroolWorldForever_transports_size, nil)
check("a minimap switch is off the page", RegisteredSettings.KroolWorldForever_mapicons_minimapDungeons, nil)
check("a townsfolk cell is off the page", RegisteredSettings.KroolWorldForever_mapicons_bankZone, nil)
check("whose townsfolk show is on it", RegisteredSettings.KroolWorldForever_mapicons_folkFaction.category, page)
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
out = kw("entrances on")
check("a part turned on while Map Icons is off stays stopped", E.enabled, false)
check("and says Map Icons is what is off", has(out, "Map Icons is off"), true)
kw("mapicons on")
check("/kw mapicons on", ns.enabled, true)
check("on: Dungeon Entrances runs again", E.enabled, true)
check("on: Boats And Zeppelins runs again", T.enabled, true)
check("on: one ticker again", LiveTickers(), 1)
kw("entrances off")
check("a part can be off on its own", E.enabled, false)
check("its kinds want no minimap then", ns.Wants("dungeon"), false)
check("the other part's still do", ns.Wants("boat"), true)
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

-- Square minimaps (0.50.0): a minimap addon's GetMinimapShape. 240 yards north-east on each axis is
-- 0.8 of the radius each way: past the circle, inside the square.
check("no GetMinimapShape: round", ns.MinimapShape()[1], true)
check("a corner icon past the circle is hidden on a round minimap", ns.Offset(0, 0, 240, -240, 300, nil, ns.MinimapShape()), nil)
GetMinimapShape = function()
	return "SQUARE"
end
local square = ns.MinimapShape()
check("SQUARE: every quarter square", square[1] == false and square[4] == false, true)
rx, ry = ns.Offset(0, 0, 240, -240, 300, nil, square)
near("...so the corner icon shows, right", rx, 0.8)
near("...and up", ry, 0.8)
check("...but past the square's side it is hidden", ns.Offset(0, 0, 280, 0, 300, nil, square), nil)
rx, ry = ns.EdgeOffset(0, 0, 1000, -1000, nil, square)
near("an edge icon to the north-east waits in the square's corner, right", rx, ns.EDGE)
near("...and up", ry, ns.EDGE)
rx, ry = ns.EdgeOffset(0, 0, 1000, -1000, nil, nil)
near("on a round minimap it waits on the circle", rx, ns.EDGE / math.sqrt(2))
GetMinimapShape = function()
	return "CORNER-TOPRIGHT"
end
local corner = ns.MinimapShape()
check("CORNER-TOPRIGHT: the upper right quarter round", corner[3], true)
check("...so the north-east corner icon stays hidden there", ns.Offset(0, 0, 240, -240, 300, nil, corner), nil)
check("...and shows in the square south-west", ns.Offset(0, 0, -240, 240, 300, nil, corner) ~= nil, true)
GetMinimapShape = function()
	return "BLOB"
end
check("an unknown shape counts as round", ns.MinimapShape()[2], true)
GetMinimapShape = nil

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

-- Between sweeps the pins follow the player every frame (HereBeDragons' way, 2026-12-13): 30 yards
-- nearer the door, the same pin is lower, with no sweep.
do
	local drive = ns.MinimapDriver()
	check("a frame on the minimap moves the pins between sweeps", drive ~= nil and drive.parent == Minimap and type(drive.scripts.OnUpdate), "function")
	PlayerPos = { x = -11277.8, y = 1681.2, continent = 0 }
	drive.scripts.OnUpdate(drive, 0.016)
	local again = PinTitled("Deadmines")
	check("...the same pin, moved without a sweep", again == dm, true)
	if again then
		near("...to 70 yards north: up by 70/300 of the half height", again.py, 70 * 70 / 300)
	end
	RunTickers()
	check("...and a sweep keeps it on that pin (a pin keeps its icon)", PinTitled("Deadmines") == dm, true)
	-- A rebuild (every ns.REBUILD sweeps) asks the parts again and gets new tables for the same icons: the pins
	-- stay and their art is not set again (0.58.1).
	local realArt, arts = ns.SetArt, 0
	ns.SetArt = function(...)
		arts = arts + 1
		return realArt(...)
	end
	for _ = 1, ns.REBUILD + 1 do
		RunTickers()
	end
	ns.SetArt = realArt
	check("...a rebuild keeps the pin", PinTitled("Deadmines") == dm, true)
	check("...and sets no art again", arts, 0)
	-- Two icons of one place, look and kind (0.68.2): each keeps its own pin, and the sweeps make no more.
	local realPins = E.MinimapPins
	E.MinimapPins = function(...)
		local out = realPins(...)
		for i = 1, #out do
			out[#out + 1] = out[i]
		end
		return out
	end
	for _ = 1, ns.REBUILD + 1 do
		RunTickers()
	end
	local shown, made = #Shown(), #ns.MinimapPinsShown()
	for _ = 1, 10 do
		RunTickers()
	end
	check("two icons alike: both shown, and no pin is lost a sweep", shown >= 2 and #Shown() == shown and #ns.MinimapPinsShown() == made, true)
	E.MinimapPins = realPins
	for _ = 1, ns.REBUILD + 1 do
		RunTickers()
	end
end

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
check("portals still on: the ticker runs", LiveTickers(), 1)
set("minimapPortals", false)
check("no kind on the minimap: no ticker", LiveTickers(), 0)
check("and no icons", #Shown(), 0)
check("...and nothing moves them each frame", ns.MinimapDriver().scripts.OnUpdate, nil)
set("minimapBoats", true)
check("a kind on: one ticker", LiveTickers(), 1)
set("minimapDungeons", true)
set("minimapRaids", true)
set("minimapPortals", true)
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
	SlashCmdList.KROOLWORLDFOREVER_MAPICONS("help")
end)
check("/kwmap help names /kwe", has(out, "/kwe"), true)
check("/kwmap help names /kwb", has(out, "/kwb"), true)
OpenedCategory = nil
capture(function()
	SlashCmdList.KROOLWORLDFOREVER_MAPICONS("settings")
end)
check("/kwmap settings opens Map Icons' page", OpenedCategory, "Map Icons")
local status = ns.HubStatus()
check("hub status: the dungeons", status:find("dungeons and raids", 1, true) ~= nil or status:find("Here:", 1, true) ~= nil, true)
kw("entrances off")
kw("transports off")
check("hub status: both parts off, the townsfolk say what they need", ns.HubStatus(), "townsfolk need QuestieDB")
kw("entrances on")
kw("transports on")
out = capture(function()
	SlashCmdList.KROOLWORLDFOREVER_MAPICONS("bank")
end)
check("/kwmap bank without QuestieDB: says it needs it", has(out, "need the QuestieDB addon"), true)

-- ---------------------------------------------------------------- the zone table

local Z = ns.Zones
check("zones: from the allowlist's build", type(Z.build), "string")
check("zones: Stormwind City's area is its map", Z[1519] and Z[1519].ui, 1453)
check("zones: Orgrimmar's", Z[1637] and Z[1637].ui, 1454)
check("zones: a dungeon's own map is left out (the Deadmines, 1581)", Z[1581], nil)
-- Alterac Mountains (area 36): OpenMap's spot for City of Dalaran's door, 8.5 by 59.3, is where
-- Dungeon Entrances put it (393.1, 545.3).
local zc, zx, zy = ns.WorldOf(36, 8.5, 59.3)
check("zones: a spot to the world: the continent", zc, 0)
check("zones: world x", math.abs(zx - 393.1) < 0.2, true)
check("zones: world y", math.abs(zy - 545.3) < 0.2, true)
check("zones: an area with no map: nothing", ns.WorldOf(99999, 50, 50), nil)

-- ---------------------------------------------------------------- townsfolk

-- The test world's maps (transports/world.lua) in place of the game's: Stormwind City, Ironforge,
-- Durotar.
ns.Zones = {
	build = Z.build,
	[1519] = { ui = 1453, continent = 0, top = -8100, bottom = -9300, left = 1700, right = 100 },
	[1537] = { ui = 1455, continent = 0, top = -4600, bottom = -5100, left = -1000, right = -1700 },
	[14] = { ui = 1411, continent = 1, top = 2000, bottom = -1500, left = -3700, right = -5600 },
}
-- Stormwind (50, 50) is world -8700, 900.
local wc, wx, wy = ns.WorldOf(1519, 50, 50)
check("a Stormwind spot: Eastern Kingdoms", wc, 0)
near("its world x", wx, -8700)
near("its world y", wy, 900)

-- The player: an Alliance mage who knows Blacksmithing.
function UnitClass()
	return "Mage", "MAGE", 8
end
Skills = { [164] = 75 }
C_SkillInfo = {
	GetSkillLineInfoByID = function(id)
		return { rank = Skills[id] or 0, modifier = 0 }
	end,
}

-- QuestieDB: a few NPCs and objects, read as QuestieDB hands them over (lib.Npc, lib.Object, flags in
-- lib.Enum.npcFlags). subName answers in QuestieDB's language (l10n.currentLocale: Spanish here
-- until the end), corrections included; GetRaw gives the English base row.
local F = {
	VENDOR = 128,
	TRAINER = 16,
	REPAIR = 4096,
	FLIGHT_MASTER = 8192,
	SPIRIT_HEALER = 16384,
	INNKEEPER = 65536,
	BANKER = 131072,
	BATTLEMASTER = 1048576,
	AUCTIONEER = 2097152,
	STABLEMASTER = 4194304,
	BARBER = 268435456,
	TRANSMOGRIFIER = 536870912,
}
local SW = 1519
local NPCS = {
	[1] = { "Dungar Longdrink", "Gryphon Master", F.FLIGHT_MASTER + 1, "A", { [SW] = { { 50, 50 }, { 50, 50 } } } }, -- (a spawn listed twice)
	[2] = { "Innkeeper Allison", nil, F.INNKEEPER + F.VENDOR, "A", { [SW] = { { 52, 50 } } } },
	[3] = { "Olivia Burgess", "Banker", F.BANKER, "A", { [SW] = { { 55, 50 } } } },
	[4] = { "Auctioneer Jaxon", "Auctioneer", F.AUCTIONEER, "AH", { [SW] = { { 57, 50 } } } },
	[5] = { "Spellweaver Thaldris", "Transmogrifier", F.TRANSMOGRIFIER, "A", { [SW] = { { 60, 50 } } } },
	[6] = { "Doras", "Wind Rider Master", F.FLIGHT_MASTER, "H", { [14] = { { 50, 50 } } } },
	[7] = { "Jennea Cannon", "Mage Trainer", F.TRAINER, "A", { [SW] = { { 40, 40 } } }, "Entrenadora de magos" },
	[8] = { "Ander Germaine", "Warrior Trainer", F.TRAINER, "A", { [SW] = { { 41, 40 } } } },
	[9] = { "Therum Deepforge", "Expert Blacksmith", F.TRAINER + F.REPAIR, "A", { [SW] = { { 42, 40 } } } },
	[10] = { "Lilyssia Nightbreeze", "Journeyman Alchemist", F.TRAINER, "A", { [SW] = { { 43, 40 } } } },
	[11] = { "Woo Ping", "Weapon Master", F.TRAINER, "A", { [SW] = { { 44, 40 } } } },
	[12] = { "Larimaine Purdue", "Portal Trainer", F.TRAINER, "A", { [SW] = { { 45, 40 } } } },
	[13] = { "Jenn Langston", "Stable Master", F.STABLEMASTER, "A", { [SW] = { { 46, 40 } } } },
	[14] = { "A Peddler", "General Goods", F.VENDOR, "A", { [SW] = { { 47, 40 } } } },
	[15] = { "A Townsperson", nil, 0, "A", { [SW] = { { 48, 40 } } } },
	[16] = { "Spirit Healer", nil, F.SPIRIT_HEALER, "AH", { [SW] = { { 30, 30 } }, [1537] = { { 50, 50 } } } },
	[17] = { "Banker In A Dungeon", "Banker", F.BANKER, "A", { [99999] = { { 50, 50 } } } },
	[18] = { "Cobbler", "Fishing Trainer", F.TRAINER, "A", { [SW] = { { 49, 40 } } } },
	[19] = { "Stylist", "Barber", F.BARBER, "A", { [SW] = { { 35, 35 } } } },
	[20] = { "Battle Herald", "Battlemaster", F.BATTLEMASTER, "A", { [SW] = { { 36, 35 } } } },
	[21] = { "Thomas Miller", "Baker", F.VENDOR, "A", { [SW] = { { 60, 60 } } } },
	[22] = { "Tannysa", "Reagent Vendor", F.VENDOR, "A", { [SW] = { { 61, 60 } } } },
	[23] = { "Shady Steve", "Poison Vendor", F.VENDOR, "A", { [SW] = { { 62, 60 } } } },
	[24] = { "Thurman Grant", "Bowyer", F.VENDOR, "A", { [SW] = { { 63, 60 } } } },
	[25] = { "Brother Kristoff", "Trade Supplies", F.VENDOR, "A", { [SW] = { { 64, 60 } } } },
	[26] = { "Hunter Pet Master", "Pet Trainer", F.TRAINER, "A", { [SW] = { { 65, 65 } } } },
	[27] = { "Laurena", "High Priest", F.TRAINER, "A", { [SW] = { { 66, 65 } } } },
	[28] = { "Spackle", "Demon Trainer", F.VENDOR, "A", { [SW] = { { 67, 65 } } } },
	[29] = { "Randal Worth", "Horse Riding Instructor", F.TRAINER, "A", { [SW] = { { 68, 65 } } } },
	[30] = { "Winter Veil Vendor", "Smokywood Pastures", F.VENDOR, "A", { [SW] = { { 69, 65 } } } },
	[31] = { "Bag Seller", "General Goods", F.VENDOR, "A", { [SW] = { { 70, 65 } } } },
	[32] = { "Potion Seller", "Alchemy Supplies", F.VENDOR, "A", { [SW] = { { 71, 65 } } } },
	[33] = { "Katherine the Pure", "Church of the Holy Light", F.TRAINER, "A", { [SW] = { { 72, 65 } } } },
}
-- Who sells what: QuestieDB's lib.Item.vendors.
local SOLD = {
	[159] = { 2, 21, 30 }, -- Refreshing Spring Water: the innkeeper, the baker, Winter Veil's vendor
	[4540] = { 21 }, -- Tough Hunk of Bread
	[17020] = { 22 }, -- Arcane Powder (a mage's)
	[5565] = { 22 }, -- Infernal Stone (a warlock's)
	[2928] = { 23 }, -- Dust of Decay
	[2512] = { 24 }, -- Rough Arrow
	[2320] = { 25, 9 }, -- Coarse Thread: the trade vendor and the blacksmith
	[4496] = { 31 }, -- Small Brown Pouch
	[858] = { 32 }, -- Lesser Healing Potion
}
local OBJECTS = {
	[142075] = { "Mailbox", { [SW] = { { 51, 51 } }, [1537] = { { 50, 50 } }, [14] = { { 40, 40 } } } },
	-- Forges and anvils: entries on Questie's lists, whatever their name; an "Anvil" off them is not taken.
	[1685] = { "Forge", { [SW] = { { 42, 41 } } } },
	[1744] = { "Anvil", { [SW] = { { 42, 42 } } } },
	[17191] = { "Heavy Anvil", { [SW] = { { 30, 30 } } } },
	[103] = { "Anvil", { [SW] = { { 70, 70 } } } },
	-- Durotar (area 14, no capital): an anvil 64 yards from its mailbox (40, 40), and a forge and an anvil
	-- 70 yards from Doras, a flight master, the mailbox 530 yards off (Forges/Anvils Only In Towns).
	[2726] = { "Anvil", { [14] = { { 41, 41 } } } },
	[2727] = { "Forge", { [14] = { { 50, 52 } } } },
	[2729] = { "Anvil", { [14] = { { 50, 52 } } } },
	[104] = { "Meeting Stone", { [1537] = { { 40, 40 } } } },
	[105] = { "Barrel", { [SW] = { { 20, 20 } } } },
	-- A second entry for Stormwind's mailbox, 0.1% (about 2 yards) from 142075's: one mailbox, not a fourth.
	[144131] = { "Mailbox", { [SW] = { { 51.1, 51.1 } } } },
	-- A "Mailbox" entry not on Questie's list (QuestieDB's later ones that Forever does not have).
	[696264] = { "Mailbox", { [SW] = { { 60, 60 }, { 62, 64 } } } },
}
local function Ids(t)
	local ids = {}
	for id in pairs(t) do
		ids[#ids + 1] = id
	end
	table.sort(ids)
	return ids
end
NpcReads = 0
RawReads = 0
local CORRECTED = {} -- (what QuestieDB's corrections say, through the getters only)
local L10N = { currentLocale = "esES", onLocaleChanged = {} }
local function English()
	return L10N.currentLocale == "enUS"
end
local Npc = {
	GetAllIds = function()
		return Ids(NPCS)
	end,
	name = function(id)
		return NPCS[id] and NPCS[id][1]
	end,
	subName = function(id)
		local n = NPCS[id]
		return n and (not English() and n[6] or CORRECTED[id] or n[2])
	end,
	npcFlags = function(id)
		NpcReads = NpcReads + 1
		return NPCS[id] and NPCS[id][3] or 0
	end,
	friendlyToFaction = function(id)
		return NPCS[id] and NPCS[id][4]
	end,
	spawns = function(id)
		return NPCS[id] and NPCS[id][5]
	end,
	GetRaw = function(id, key)
		RawReads = RawReads + 1
		local n = NPCS[id]
		if not n then
			return nil
		end
		if key == "subName" then
			return n[2]
		end
		if key == "name" then
			return n[1]
		end
		return nil
	end,
}
local Object = {
	GetAllIds = function()
		return Ids(OBJECTS)
	end,
	name = function(id)
		return OBJECTS[id] and OBJECTS[id][1]
	end,
	spawns = function(id)
		return OBJECTS[id] and OBJECTS[id][2]
	end,
	GetRaw = function(id, key)
		RawReads = RawReads + 1
		return key == "name" and OBJECTS[id] and OBJECTS[id][1] or nil
	end,
}
local Item = {
	vendors = function(id)
		return SOLD[id]
	end,
}
FakeQuestieDB = { Npc = Npc, Object = Object, Item = Item, Enum = { npcFlags = F }, l10n = L10N }
-- Questie sets QuestieDB's language at login: QuestieDB calls its listeners bare, no pcall.
local function SetQuestieLocale(locale)
	L10N.currentLocale = locale
	for _, listener in ipairs(L10N.onLocaleChanged) do
		listener(locale)
	end
end
GetLibQuestieDB = function()
	return FakeQuestieDB
end
root._ForgetQuestieDB()

-- Durotar stands in for a Horde capital: its mailbox is the Horde's.
ns.CAPITALS[14] = "H"

-- The scan: a slice a frame on its own ticker, started when Map Icons comes on.
ns.FOLK_SLICE = 6
kw("mapicons off")
kw("mapicons on")
check("townsfolk: the scan starts", ns.FolkScanning(), true)
check("townsfolk: on its own ticker", LiveTickers(), 2)
check("townsfolk: not all at once", NpcReads <= 6, true)
RunTickers(10)
check("townsfolk: the scan ends", ns.FolkScanning(), false)
check("townsfolk: its ticker stops", LiveTickers(), 1)
local found = ns.FolkFound()
check("found: the flight master", found.flight and #found.flight, 2)
check("found: the inn", found.inn and #found.inn, 1)
check("found: a banker in a dungeon has no place", found.bank and #found.bank, 1)
check("found: the mailboxes (objects, three spawns)", found.mail and #found.mail, 3)
check("found: a second entry's mailbox a few yards from another is the same one", (function()
	for _, m in ipairs(found.mail) do
		if m.id == 144131 then
			return "kept"
		end
	end
	return "merged"
end)(), "merged")
check("found: a spawn listed twice is one", #found.flight, 2)
check("found: a Mailbox entry not on Questie's list is left out", (function()
	for _, m in ipairs(found.mail) do
		if m.id == 696264 then
			return "kept"
		end
	end
	return "left out"
end)(), "left out")
-- Objects take the side of the townsfolk around them (0.51.0, owner: "a mailbox icon shows for me as alliance
-- in the west horde city in desolace"): Shadowprey Village's mailbox is the Horde's.
do
	local function npc(side, x, y)
		return { npc = true, side = side, continent = 1, x = x, y = y, uid = "n" .. x .. ":" .. y }
	end
	local function obj(x, y)
		return { object = true, continent = 1, x = x, y = y, uid = "o" .. x .. ":" .. y }
	end
	local horde, lone, booty, mixed, far, capital = obj(1000, 1000), obj(5000, 5000), obj(9000, 9000), obj(13000, 13000), obj(20000, 20000), obj(30000, 30000)
	capital.side = "A"
	local out = {
		inn = { npc("H", 1010, 1000), npc("AH", 9010, 9000), npc("A", 13010, 13000) },
		flight = { npc("H", 1100, 1050), npc("H", 5100, 5000), npc("AH", 9100, 9000), npc("H", 13100, 13000), npc("H", 20300, 20000), npc("H", 20400, 20000), npc("H", 30010, 30000), npc("H", 30020, 30000) },
		vendor = { npc("H", 1200, 1000), npc("AH", 1210, 1000) },
		mail = { horde, lone, booty, mixed, far, capital },
	}
	check("sides: one object takes a side", ns.SideObjects(out), 1)
	check("...a mailbox among Horde townsfolk is the Horde's (3 Horde, 1 neutral)", horde.side, "H")
	check("...one Horde NPC is not enough", lone.side, nil)
	check("...neutral townsfolk leave it to both (Booty Bay)", booty.side, nil)
	check("...so do both factions' together", mixed.side, nil)
	check("...townsfolk past 250 yards do not count", far.side, nil)
	check("...a capital's side stays", capital.side, "A")
	check("...nothing to read, nothing taken", ns.SideObjects(nil), 0)
end
check("Questie's list: 55 mailbox entries", (function()
	local n = 0
	for _ in pairs(ns.MAILBOXES) do
		n = n + 1
	end
	return n
end)(), 55)
check("an object in a Horde capital is the Horde's", (function()
	for _, m in ipairs(found.mail) do
		if m.area == 14 then
			return m.side
		end
	end
end)(), "H")
check("found: the transmogrifier (Forever's own flag)", found.transmog and #found.transmog, 1)
check("found: the class trainers, a hunter's pet trainer, a high priest, a demon trainer, a paladin's", found.classTrainer and #found.classTrainer, 6)
check("class of a title: Church of the Holy Light", ns.ClassOfTitle("Church of the Holy Light", true), "Paladin")
check("found: four profession trainers, the riding instructor with them", found.profTrainer and #found.profTrainer, 4)
check("class of a title: Pet Trainer", ns.ClassOfTitle("Pet Trainer", true), "Hunter")
check("class of a title: High Priest", ns.ClassOfTitle("High Priest", true), "Priest")
check("class of a title: Grand Master Rogue", ns.ClassOfTitle("Grand Master Rogue", true), "Rogue")
check("class of a title: Demon Trainer, a vendor", ns.ClassOfTitle("Demon Trainer", false), "Warlock")
check("class of a title: not a trainer", ns.ClassOfTitle("Mage Trainer", false), nil)
check("class of a title: a profession", ns.ClassOfTitle("Expert Blacksmith", true), nil)
check("riding instructors are a profession's trainers", ns.ProfessionOf("Kodo Riding Instructor"), "Riding")
check("so is the gnomes' pilot", ns.ProfessionOf("Mechanostrider Pilot"), "Riding")
check("a fisher", ns.ProfessionOf("Fisher"), "Fishing")
check("Winter Veil's vendor is no food vendor", (function()
	for _, f in ipairs(found.food) do
		if f.name == "Winter Veil Vendor" then
			return true
		end
	end
	return false
end)(), false)
check("found: the weapon master (by title)", found.weapon and #found.weapon, 1)
check("found: the portal trainer", found.portalTrainer and #found.portalTrainer, 1)
check("found: the forges (Questie's list): Stormwind's and Durotar's", found.forge and #found.forge, 2)
check("found: four anvils, one named otherwise; not the one off Questie's list", found.anvil and #found.anvil, 4)
check("found: the meeting stone", found.meeting and #found.meeting, 1)
check("found: the spirit healer, twice", found.spirit and #found.spirit, 2)
check("found: the blacksmith repairs too", found.repair and #found.repair, 1)
check("found: no plain vendor kind", found.vendor, nil)
check("vendors: food", found.food and #found.food, 1)
check("vendors: drink, the innkeeper's water (Questie's own row since 0.49.0)", found.drink and #found.drink, 2)
check("vendors: a mage's reagents", found.reagent and #found.reagent, 1)
check("vendors: the poison vendor", found.poison and #found.poison, 1)
check("vendors: the bowyer", found.ammo and #found.ammo, 1)
check("vendors: thread, the blacksmith's too", found.trade and #found.trade, 2)
check("vendors: bags", found.bags and #found.bags, 1)
check("vendors: potions", found.potion and #found.potion, 1)
-- A kind's art is an atlas or a texture file.
local art = {}
local tex = {
	SetAtlas = function(_, a)
		art.atlas = a
	end,
	SetTexture = function(_, t)
		art.file = t
	end,
	SetTexCoord = function(_, a, b, c, d)
		art.coords = { a, b, c, d }
	end,
}
-- Questie's pictures (2026-12-13): its tracking files, and item icons (by file id) with their dark border,
-- as Questie draws them, so they read on the parchment.
ns.SetArt(tex, ns.KIND.bags.atlas)
check("the bag kind's art is Questie's bag icon (by file id)", art.file, 133634)
check("...an item icon, its border kept", art.coords and art.coords[1] == 0 and art.coords[2] == 1, true)
ns.SetArt(tex, ns.KIND.mail.atlas)
check("a mailbox: Questie's tracking picture", art.file, "Interface\\Minimap\\tracking\\mailbox")
check("...whole", art.coords and art.coords[1] == 0 and art.coords[2] == 1, true)
ns.SetArt(tex, ns.KIND.bags.atlas)
ns.SetArt(tex, ns.KIND.barber.atlas)
check("the barber kind's an atlas (Questie's is its own picture)", art.atlas, "barbershop-32x32")
check("a pin that showed an item icon shows the atlas whole", art.coords and art.coords[1] == 0 and art.coords[2] == 1, true)
check("a file inline", ns.InlineArt(ns.KIND.bags.atlas, 14):sub(1, 2), "|T")
check("a tracking file inline, whole", ns.InlineArt(ns.KIND.mail.atlas, 14), "|TInterface\\Minimap\\tracking\\mailbox:14:14|t")
for _, kind in ipairs(ns.KINDS) do
	if type(kind.atlas) == "string" and kind.atlas:find("^Interface") then
		check(kind.key .. ": a file in the client", QUESTIE_FILES[kind.atlas], true)
	end
end
for _, p in ipairs(ns.PROFESSIONS) do
	check(p.name .. " trainers: the profession's icon (a file id)", type(p.icon), "number")
end
check("an atlas inline", ns.InlineArt("food", 14):sub(1, 2), "|A")
check("a vendor of only another class's goods is no reagent vendor", ns.SellsFor(ns.KIND.reagent)[1], 17020)
check("poisons are a rogue's: not a mage's", ns.Wants("poison"), false)
check("arrows and shot: not a mage's", ns.ForMyClass(ns.KIND.ammo), false)
check("reagents: a mage's", ns.ForMyClass(ns.KIND.reagent), true)
local mage
for _, spot in ipairs(found.classTrainer) do
	if spot.name == "Jennea Cannon" then
		mage = spot
	end
end
check("matched by the English title, whatever the player's language", mage ~= nil, true)
check("the tooltip's title is the player's language", mage and mage.title, "Entrenadora de magos")
check("not English: matched on the base row", RawReads > 0, true)
check("Map Icons listens for QuestieDB's language", #L10N.onLocaleChanged, 1)
check("a class trainer's class", mage and mage.classOf, "Mage")
check("a profession trainer's profession", found.profTrainer[1].prof ~= nil, true)

-- The world map: Stormwind City shows what is on by default (since 0.49.0, owner: "our default on icons
-- is probably a bit too much"): Questie's four (flight masters, innkeepers, mailboxes, meeting stones) and
-- the trainers of your class and professions.
local DEFAULT_SW = 6
local function FolkShown()
	local names, n = {}, 0
	for _, pin in ipairs(ns.FolkPins()) do
		if pin:IsShown() and rawget(pin, "spot") then
			names[pin.spot.name] = pin
			n = n + 1
		end
	end
	return names, n
end
OpenMap(1453)
local shown, n = FolkShown()
check("Stormwind: the default kinds", n, DEFAULT_SW)
check("Stormwind: the flight master", shown["Dungar Longdrink"] ~= nil, true)
check("Stormwind: a mailbox", shown["Mailbox"] ~= nil, true)
check("Stormwind: the mage trainer, a mage's class trainer", shown["Jennea Cannon"] ~= nil, true)
check("Stormwind: not the bankers (off by default since 0.49.0)", shown["Olivia Burgess"], nil)
set("bankZone", true)
shown, n = FolkShown()
check("Stormwind: Bankers on, the banker too", n, DEFAULT_SW + 1)
local pin = shown["Olivia Burgess"]
check("a banker's icon: Questie's", pin and pin.icon.file, TRACK .. "banker")
check("its size: 12 (Questie's are about that; 16 before 0.49.0)", pin and pin.width, 12)
check("on the map's canvas", pin and pin.anchor, MapCanvas)
near("where the banker stands: across", pin and pin.px, 550)
near("and down", pin and pin.py, -300)
set("bankSize", 24)
check("Bankers' size", shown["Olivia Burgess"].width, 24)
set("bankAlpha", 50)
near("Bankers' opacity", shown["Olivia Burgess"].alpha, 0.5)
set("bankAlpha", 100)
ZoomMap(2)
near("zoomed: the pin keeps its size on screen", pin.scale, 0.5)
near("zoomed: and its place", pin.px, 1100)
ZoomMap(1)

-- Its tooltip, and a click puts the game's map pin on it.
GameTooltip:Reset()
GameTooltip.title = nil
pin.scripts.OnEnter(pin)
check("tooltip: the name", GameTooltip.title, "Olivia Burgess")
check("tooltip: the title", has(GameTooltip.lines, "<Banker>"), true)
check("tooltip: the zone", has(GameTooltip.lines, "Stormwind City"), true)
check("tooltip: the click", has(GameTooltip.lines, "Click"), true)
Waypoint = nil
pin.scripts.OnClick(pin, "LeftButton")
check("a click: the map pin on Stormwind's map", Waypoint and Waypoint.uiMapID, 1453)
near("at the banker", Waypoint and Waypoint.x, 0.55)
do -- in combat the map stays: its state set from addon code then taints (as Boats And Zeppelins' pins, 0.58.1)
	local at = WorldMapFrame:GetMapID()
	InCombat = true
	pin.scripts.OnClick(pin, "RightButton")
	check("a right-click in combat: the map stays", WorldMapFrame:GetMapID(), at)
	InCombat = false
end
pin.scripts.OnClick(pin, "RightButton")
check("a right-click zooms out, as the map's own", WorldMapFrame:GetMapID(), 1415)
check("the continent: no townsfolk (off by default)", select(2, FolkShown()), 0)
set("flightContinent", true)
shown, n = FolkShown()
check("Flight Masters On Continent Maps: Stormwind's shows", shown["Dungar Longdrink"] ~= nil, true)
check("not the Horde's, on Kalimdor", shown["Doras"], nil)
check("only flight masters", n, 1)
-- Towns: on a continent map the townsfolk of a town share one icon.
set("innContinent", true)
set("bankContinent", true)
local town
for _, p in ipairs(ns.FolkPins()) do
	if p:IsShown() and type(rawget(p, "town")) == "table" then
		town = p
	end
end
check("towns: Stormwind's flight master, innkeeper and banker share one icon", town ~= nil, true)
check("towns: and nothing else shows", select(2, FolkShown()), 0)
if town then
	check("towns: the town marker", town.icon.atlas, "poi-town")
	check("towns: three in it", #town.town.spots, 3)
	GameTooltip:Reset()
	GameTooltip.title = nil
	town.scripts.OnEnter(town)
	check("towns: the tooltip names the zone", GameTooltip.title, "Stormwind City")
	check("towns: and lists the bankers", has(GameTooltip.left, "Bankers"), true)
	check("towns: and the flight masters", has(GameTooltip.left, "Flight Masters"), true)
	check("towns: the click hint", has(GameTooltip.lines, "Click: open its map."), true)
	InCombat = true
	GameTooltip:Reset()
	town.scripts.OnEnter(town)
	check("towns: no click hint in combat (the map does not move then)", has(GameTooltip.lines, "Click: open its map."), false)
	InCombat = false
	town.scripts.OnClick(town, "LeftButton")
	check("towns: a click opens the town's zone map", WorldMapFrame:GetMapID(), 1453)
	OpenMap(1415)
end
set("foodContinent", true)
local twice = false
for _, t in ipairs(ns.Towns()) do
	local uids = {}
	for _, spot in ipairs(t.spots) do
		twice = twice or uids[spot.uid] == true
		uids[spot.uid] = true
	end
end
check("towns: an NPC of two kinds counts once", twice, false)
set("foodContinent", false)
set("folkTowns", false)
check("Townsfolk As Towns off: an icon each", select(2, FolkShown()), 3)
set("folkTowns", true)
set("innContinent", false)
set("bankContinent", false)
set("flightContinent", false)

-- Each kind's own switch.
OpenMap(1453)
set("classTrainerZone", true)
shown = FolkShown()
check("Class Trainers: a mage sees the mage trainer", shown["Jennea Cannon"] ~= nil, true)
check("not the warrior trainer", shown["Ander Germaine"], nil)
check("...in its class's icon", shown["Jennea Cannon"] and shown["Jennea Cannon"].icon.file, "Interface\\Icons\\ClassIcon_Mage")
check("Only For My Professions: on at first (0.48.0)", ns.db.folkProfessions, true)
do -- 0.48.0's one-time move: a saved off (the load wrote the old default) is taken back; the anvils take
	-- the old Forges And Anvils row's switches; a choice made after it stays.
	local sv = { features = { mapicons = { folkProfessions = false, forgeZone = true, forgeSize = 20 } } }
	ns.MigrateSaved(sv)
	local d = sv.features.mapicons
	check("move: the saved off goes, so the new default holds", d.folkProfessions, nil)
	check("move: the anvils take the forges' switches", d.anvilZone == true and d.anvilSize == 20, true)
	d.folkProfessions = false
	ns.MigrateSaved(sv)
	check("move: once only (an off chosen after it stays)", d.folkProfessions, false)
	ns.MigrateSaved({})
	ns.MigrateSaved({ features = {} })
	check("move: nothing saved yet is fine", true, true)
end
do -- 0.49.0's quieter defaults: a switch or size still at its old default takes the new one, a changed
	-- one stays; Drink starts as Food (its other half); a 0.48.0 slice skips 0.48.0's move.
	local d = {
		mine048 = true,
		folkProfessions = false,
		bankZone = true,
		auctionZone = false,
		meetingZone = false,
		classTrainerZone = true,
		innSize = 16,
		mailSize = 20,
		foodZone = true,
		foodMinimap = true,
		foodSize = 16,
	}
	ns.MigrateSaved({ features = { mapicons = d } })
	check("0.49.0: bankers, on by the old default, go to the new (off)", d.bankZone, nil)
	check("...auctioneers, turned off, stay off", d.auctionZone, false)
	check("...meeting stones, off by the old default, go to the new (on)", d.meetingZone, nil)
	check("...class trainers, turned on, stay on", d.classTrainerZone, true)
	check("...a size at 16 takes the new 12", d.innSize, nil)
	check("...a size of 20 stays", d.mailSize, 20)
	check("...Drink takes Food's switches", d.drinkZone == true and d.drinkMinimap == true, true)
	check("...and its size the new default", d.drinkSize, nil)
	check("...a 0.48.0 slice skips 0.48.0's move (an off chosen since stays)", d.folkProfessions, false)
	check("...marked done", d.migrated, ns.MIGRATED)
	d.bankZone = true
	ns.MigrateSaved({ features = { mapicons = d } })
	check("...once only", d.bankZone, true)
	local E, T = root.features.entrances, root.features.transports
	local e, t = { dungeonSize = 24, raidSize = 30 }, { size = 22 }
	E.MigrateSaved({ features = { entrances = e } })
	T.MigrateSaved({ features = { transports = t } })
	check("...dungeons at 24 take the new 20", e.dungeonSize, nil)
	check("...raids at 30 stay", e.raidSize, 30)
	check("...boats at 22 take the new 18", t.size, nil)
	check("a slice made new has nothing to move", ns.db.migrated, ns.MIGRATED)
end
set("folkProfessions", false)
set("profTrainerZone", true)
shown = FolkShown()
check("Profession Trainers: the blacksmith", shown["Therum Deepforge"] ~= nil, true)
check("...in Blacksmithing's icon (Forever's SkillLine 164)", shown["Therum Deepforge"] and shown["Therum Deepforge"].icon.file, 136241)
check("...the alchemist in Alchemy's", shown["Lilyssia Nightbreeze"] and shown["Lilyssia Nightbreeze"].icon.file, 136240)
check("Profession Trainers: the alchemist", shown["Lilyssia Nightbreeze"] ~= nil, true)
set("folkProfessions", true)
shown = FolkShown()
check("Only Trainers Of My Professions: the blacksmith stays", shown["Therum Deepforge"] ~= nil, true)
check("the alchemist goes", shown["Lilyssia Nightbreeze"], nil)
check("so does the fishing trainer", shown["Cobbler"], nil)
check("the riding instructor stays", shown["Randal Worth"] ~= nil, true)
-- Forever keeps a profession's rank on its child skill line (Alchemy's 2937).
Skills = { [2937] = 40 }
Clock = Clock + 31
set("folkProfessions", false)
set("folkProfessions", true)
shown = FolkShown()
check("a rank on Forever's child line counts", shown["Lilyssia Nightbreeze"] ~= nil, true)
check("and the blacksmith, unlearned, goes", shown["Therum Deepforge"], nil)
-- No profession at all: none of their trainers until one is learned (owner, 2026-12-14; it saw them all
-- before 0.49.5). Riding's stay.
Skills = {}
Clock = Clock + 31
set("folkProfessions", false)
set("folkProfessions", true)
shown = FolkShown()
check("no profession: no profession trainer", shown["Therum Deepforge"] == nil and shown["Lilyssia Nightbreeze"] == nil, true)
check("...the riding instructor stays", shown["Randal Worth"] ~= nil, true)
-- Learning one redraws at once (SKILL_LINES_CHANGED), with no wait for the 30 second re-read.
Skills = { [164] = 75 }
FireEvent("SKILL_LINES_CHANGED")
check("a profession learned: its trainer shows at once", FolkShown()["Therum Deepforge"] ~= nil, true)
check("...not another's", FolkShown()["Lilyssia Nightbreeze"], nil)
check("a skill-up that changes no profession does not redraw", ns.ProfessionsChanged(), false)
-- A client with no C_SkillInfo cannot say: every trainer shows.
do
	local real = C_SkillInfo
	C_SkillInfo = nil
	Clock = Clock + 31
	set("folkProfessions", false)
	set("folkProfessions", true)
	check("the client cannot say: every trainer", FolkShown()["Lilyssia Nightbreeze"] ~= nil, true)
	C_SkillInfo = real
end
Clock = Clock + 31
set("folkProfessions", false)
set("profTrainerZone", false)
-- Forges and anvils: their own kinds, Smelting's icon and Questie's hammer; with Only For My Professions,
-- a forge for a miner, an anvil for a blacksmith or an engineer (Forever's recipes; Questie the same).
set("forgeZone", true)
set("anvilZone", true)
shown = FolkShown()
check("Forges: the forge", shown["Forge"] and shown["Forge"].icon.file, "Interface\\Icons\\Spell_Fire_FlameBlades")
check("Anvils: the anvil", shown["Anvil"] and shown["Anvil"].icon.file, "Interface\\Icons\\INV_Hammer_20")
check("...and the one named otherwise", shown["Heavy Anvil"] ~= nil, true)
set("folkProfessions", true)
shown = FolkShown()
check("Only For My Professions, a blacksmith: the anvils stay", shown["Anvil"] ~= nil and shown["Heavy Anvil"] ~= nil, true)
check("...the forge goes (no Mining)", shown["Forge"], nil)
Skills = { [186] = 30 }
Clock = Clock + 31
set("folkProfessions", false)
set("folkProfessions", true)
shown = FolkShown()
check("a miner: the forge", shown["Forge"] ~= nil, true)
check("...not the anvils", shown["Anvil"], nil)
Skills = {}
Clock = Clock + 31
set("folkProfessions", false)
set("folkProfessions", true)
shown = FolkShown()
check("no profession: no forge or anvil", shown["Forge"] == nil and shown["Anvil"] == nil and shown["Heavy Anvil"] == nil, true)
Skills = { [164] = 75 }
Clock = Clock + 31
set("folkProfessions", false)
-- Only in towns (0.49.5, owner: "split out as separate options"): within ns.TOWN_LINK of an innkeeper or
-- a mailbox, or in a capital; flight masters alone do not make a town.
do
	local found = ns.FolkFound()
	local function Spot(kind, id)
		for _, s in ipairs(found[kind] or {}) do
			if s.id == id then
				return s
			end
		end
	end
	local byMail, forge, anvil, capital = Spot("anvil", 2726), Spot("forge", 2727), Spot("anvil", 2729), Spot("forge", 1685)
	check("Durotar's three stations are found", byMail ~= nil and forge ~= nil and anvil ~= nil, true)
	-- This test world makes Durotar a Horde capital (above); here it is a zone, its stations no side's.
	ns.CAPITALS[14] = nil
	for _, s in ipairs({ byMail, forge, anvil }) do
		s.side, s.inTown = nil, nil
	end
	check("Forges Only In Towns: on at first", ns.db.forgeTowns, true)
	check("Anvils Only In Towns: on at first", ns.db.anvilTowns, true)
	check("an anvil by a mailbox is in a town", ns.InTown(byMail), true)
	check("one by only a flight master is not", ns.InTown(anvil), false)
	check("a capital's forge is", ns.InTown(capital), true)
	check("...and shows", ns.FolkShows(capital), true)
	check("the forge out of town does not show", ns.FolkShows(forge), false)
	check("...nor the anvil", ns.FolkShows(anvil), false)
	check("the anvil in town does", ns.FolkShows(byMail), true)
	set("forgeTowns", false)
	check("Forges Only In Towns off: the forge out of town shows", ns.FolkShows(forge), true)
	check("...the anvil out of town still does not (its own switch)", ns.FolkShows(anvil), false)
	set("anvilTowns", false)
	check("Anvils Only In Towns off: it shows", ns.FolkShows(anvil), true)
	set("forgeTowns", true)
	check("...and the forge's switch leaves it", ns.FolkShows(anvil), true)
	set("anvilTowns", true)
	-- An innkeeper makes a town as a mailbox does: a made-up station 50 yards from Innkeeper Allison, in
	-- no capital, with the mailboxes taken away for the check.
	local mails = found.mail
	found.mail = {}
	local fake = { continent = capital.continent, x = found.inn[1].x + 50, y = found.inn[1].y, area = 14 }
	check("by an innkeeper is in a town", ns.InTown(fake), true)
	found.mail = mails
	local far = { continent = capital.continent, x = found.inn[1].x + 5000, y = found.inn[1].y, area = 14 }
	check("far from both is not", ns.InTown(far), false)
	ns.CAPITALS[14] = "H"
	for _, s in ipairs({ byMail, forge, anvil }) do
		s.side, s.inTown = "H", nil
	end
end
set("forgeZone", false)
set("anvilZone", false)
set("tradeZone", true)
shown = FolkShown()
check("Trade Supplies On Zone Maps: the trade vendor", shown["Brother Kristoff"] ~= nil, true)
check("its icon", shown["Brother Kristoff"] and shown["Brother Kristoff"].icon.file, 132912)
set("tradeZone", false)
set("classTrainerZone", false)
set("bankZone", false)
check("Bankers On Zone Maps off: the banker goes", FolkShown()["Olivia Burgess"], nil)
set("bankZone", true)
-- An NPC of several kinds shows once: the innkeeper sells food too.
set("drinkZone", true)
set("foodZone", true)
shown, n = FolkShown()
local inns = 0
for _, p in ipairs(ns.FolkPins()) do
	if p:IsShown() and rawget(p, "spot") and p.spot.name == "Innkeeper Allison" then
		inns = inns + 1
	end
end
check("one NPC, two kinds on: one icon", inns, 1)
check("as the first of them, the innkeeper", shown["Innkeeper Allison"].icon.file, TRACK .. "innkeeper")
GameTooltip:Reset()
shown["Innkeeper Allison"].scripts.OnEnter(shown["Innkeeper Allison"])
check("its tooltip names the other", has(GameTooltip.lines, "Also: Drink"), true)
check("the baker has his own", shown["Thomas Miller"] ~= nil, true)
set("foodZone", false)
set("drinkZone", false)
-- A zone map shows its own zone's: Stormwind's are not crowded into Elwynn Forest's corner.
OpenMap(1429)
check("Elwynn Forest: none of Stormwind's", select(2, FolkShown()), 0)
OpenMap(1453)
check("stable masters are a hunter's: not a mage's", ns.Wants("stable"), false)
set("stableMinimap", true)
check("not even switched on", ns.Wants("stable"), false)
set("stableMinimap", false)

-- The other faction: off by default, shown in red when asked for.
OpenMap(1411)
check("Durotar: the Horde flight master is left out", FolkShown()["Doras"], nil)
check("and the Horde capital's mailbox", FolkShown()["Mailbox"], nil)
set("folkFaction", false)
pin = FolkShown()["Doras"]
check("Only Your Faction's Townsfolk off: he shows", pin ~= nil, true)
check("and the mailbox", FolkShown()["Mailbox"] ~= nil, true)
if pin then
	GameTooltip:Reset()
	pin.scripts.OnEnter(pin)
	check("his tooltip names his faction", has(GameTooltip.lines, "Horde"), true)
end
set("folkFaction", true)
CloseMap()
check("the map closed: no townsfolk pins", select(2, FolkShown()), 0)

-- The minimap: a kind switched on there shows when near.
set("bankMinimap", true)
PlayerPos = { x = -8800, y = 820, continent = 0 } -- 100 yards south of the banker
RunTickers()
local bank
for _, p in ipairs(Shown()) do
	if p.icon.file == TRACK .. "banker" then
		bank = p
	end
end
check("Bankers On The Minimap: shown", bank ~= nil, true)
near("north of the player", bank and bank.py, 70 / 3)
check("under the parts' icons", bank and bank.level, Minimap:GetFrameLevel() + 4)
if bank then
	local tip = TipOf(bank)
	check("its tooltip", tip.title, "Olivia Burgess")
	check("no click line on the minimap", has(tip.lines, "Click"), false)
end
-- Far away, the nearest banker waits on the edge, when asked for.
PlayerPos = { x = -10700, y = 820, continent = 0 } -- 2000 yards south of the banker
RunTickers()
local function EdgeBank()
	for _, p in ipairs(Shown()) do
		if p.icon.file == TRACK .. "banker" then
			return p
		end
	end
	return nil
end
check("far: no banker on the minimap", EdgeBank(), nil)
set("minimapEdge", true)
RunTickers()
local edge = EdgeBank()
check("Nearest Townsfolk On The Minimap's Edge: the banker waits there", edge ~= nil and edge.edge, true)
near("on the edge, to the north", edge and edge.py, 0.9 * 70)
near("fainter", edge and edge.alpha, 0.6)
PlayerPos = { x = -8800, y = 820, continent = 0 }
RunTickers()
edge = EdgeBank()
check("near again: in place, not on the edge", edge ~= nil and edge.edge, false)
set("minimapEdge", false)
set("bankMinimap", false)
RunTickers()
bank = nil
for _, p in ipairs(Shown()) do
	if p.icon.file == TRACK .. "banker" then
		bank = p
	end
end
check("off again: gone", bank, nil)

-- /kwmap <kind>: the nearest, and go: the map pin on it.
out = capture(function()
	SlashCmdList.KROOLWORLDFOREVER_MAPICONS("bank")
end)
check("/kwmap bank: the nearest banker", has(out, "Olivia Burgess"), true)
check("/kwmap bank: how far", has(out, "100 yards"), true)
check("/kwmap bank: the zone", has(out, "Stormwind City"), true)
Waypoint = nil
capture(function()
	SlashCmdList.KROOLWORLDFOREVER_MAPICONS("go mailbox")
end)
check("/kwmap go mailbox: the map pin", Waypoint and Waypoint.uiMapID, 1453)
out = capture(function()
	SlashCmdList.KROOLWORLDFOREVER_MAPICONS("food")
end)
check("/kwmap food: the nearest food and drink", has(out, "Innkeeper Allison") or has(out, "Thomas Miller"), true)
out = capture(function()
	SlashCmdList.KROOLWORLDFOREVER_MAPICONS("ah")
end)
check("/kwmap ah: the auctioneer", has(out, "Auctioneer Jaxon"), true)
out = capture(function()
	SlashCmdList.KROOLWORLDFOREVER_MAPICONS("wibble")
end)
check("/kwmap <no such kind>: says so", has(out, "No kind called"), true)
out = capture(function()
	SlashCmdList.KROOLWORLDFOREVER_MAPICONS("an")
end)
check("/kwmap with two letters: no guess", has(out, "No kind called"), true)
out = capture(function()
	SlashCmdList.KROOLWORLDFOREVER_MAPICONS("stable")
end)
check("/kwmap stable for a mage: not for your class", has(out, "not for your class"), true)
PlayerPos = { x = 0, y = 0, continent = 1 }
out = capture(function()
	SlashCmdList.KROOLWORLDFOREVER_MAPICONS("transmog")
end)
check("/kwmap on another continent: none here", has(out, "No transmogrifiers"), true)
PlayerPos = { x = -11307.8, y = 1681.2, continent = 0 }
check("hub status: the townsfolk count", ns.HubStatus():find("townsfolk", 1, true) ~= nil, true)

-- The hub's search: a kind by its name or a word for it, and townsfolk by name.
local results = ns.Search({ "transmog" })
check("search transmog: the kind", results[1] and results[1].key, "transmog")
check("search transmog: where the nearest is", results[1] and results[1].right:find("Stormwind City", 1, true) ~= nil, true)
local page = ns.SearchPage("transmog")
check("its page: the nearest", page and page.title, "Transmogrifiers")
check("its page: a header and the one", page and #page.rows, 2)
Waypoint = nil
page.rows[2].open()
check("a row's click: the map pin on it", Waypoint and Waypoint.uiMapID, 1453)
results = ns.Search({ "olivia" })
check("search a name: the banker", results[1] and results[1].name, "Olivia Burgess")
local allison = 0
for _, r in ipairs(ns.Search({ "allison" })) do
	if r.name == "Innkeeper Allison" then
		allison = allison + 1
	end
end
check("search a name: an NPC of two kinds once", allison, 1)
check("search: the poison vendor stays a rogue's", #ns.Search({ "poisons" }), 0)
check("search: nothing for a word no kind has", #ns.Search({ "zzzz" }), 0)
PlayerPos = { x = 0, y = 0, continent = 1 }
page = ns.SearchPage("transmog")
check("on another continent: none here", page.rows[1].note ~= nil, true)
PlayerPos = { x = -11307.8, y = 1681.2, continent = 0 }

-- Beside Questie: one note, once.
local LoadedAddOns = { Questie = true }
C_AddOns = C_AddOns or {}
local hadLoaded = C_AddOns.IsAddOnLoaded
C_AddOns.IsAddOnLoaded = function(name)
	return LoadedAddOns[name] == true
end
db.questieNoted = nil
out = kw("mapicons off")
out = kw("mapicons on")
check("beside Questie: a note that some kinds show twice", has(out, "Questie shows townsfolk"), true)
out = kw("mapicons off")
out = kw("mapicons on")
check("only once", has(out, "Questie shows townsfolk"), false)
RunTickers(10)

-- Questie's own townsfolk: a kind it draws is left to it, map by map; Show Both With Questie draws both.
local realQuestie = rawget(_G, "Questie")
local QP = { enabled = true, enableMapIcons = true, enableMiniMapIcons = true, hideIconsOnContinents = false, townsfolkConfig = { Mailbox = true, Forge = true } }
Questie = { db = { profile = QP } }
set("mailMinimap", true)
check("Questie draws mailboxes: on zone maps", ns.QuestieDraws(ns.KIND.mail, "zone"), true)
check("...on continent maps", ns.QuestieDraws(ns.KIND.mail, "continent"), true)
check("...and the minimap", ns.QuestieDraws(ns.KIND.mail, "minimap"), true)
check("...so Map Icons does not, though its switch is on", ns.CellOn(ns.KIND.mail, "zone") and not ns.Showing(ns.KIND.mail, "zone"), true)
check("...nor on the minimap", ns.Wants("mail"), false)
check("...the minimap still ticks (Questie's choices can change)", ns.AnyOnMinimap(), true)
OpenMap(1453)
local qShown = FolkShown()
check("...Stormwind's map has no mailbox of ours", qShown["Mailbox"], nil)
check("...but still its banker (Questie's Banker is off)", qShown["Olivia Burgess"] ~= nil, true)
check("forges: Questie's Forge ticked, it draws them", ns.QuestieDraws(ns.KIND.forge, "zone"), true)
check("anvils: its Anvil is not", ns.QuestieDraws(ns.KIND.anvil, "zone"), false)
QP.townsfolkConfig.Anvil = true
check("...ticked: it draws them", ns.QuestieDraws(ns.KIND.anvil, "zone"), true)
QP.hideIconsOnContinents = true
check("Questie's Hide Icons On Continents: ours show on continent maps", ns.QuestieDraws(ns.KIND.mail, "continent"), false)
QP.enableMiniMapIcons = false
check("its Minimap Icons off: ours show on the minimap", ns.Wants("mail"), true)
QP.enableMapIcons = false
check("its Map Icons off: ours show on zone maps", ns.Showing(ns.KIND.mail, "zone"), true)
QP.enableMapIcons, QP.enableMiniMapIcons, QP.hideIconsOnContinents = true, true, false
QP.enabled = false
check("Questie turned off: ours show", ns.QuestieDraws(ns.KIND.mail, "zone"), false)
QP.enabled = true
set("questieBoth", true)
check("Show Both With Questie: ours show beside Questie's", ns.Showing(ns.KIND.mail, "zone") and ns.Wants("mail"), true)
OpenMap(1453)
check("...on Stormwind's map too", FolkShown()["Mailbox"] ~= nil, true)
set("questieBoth", false)
-- Questie's profession trainers: those it draws (its Profession Trainers menu ticks a profession by its skill
-- line; Known Professions adds the character's own) are left to it, trainer by trainer.
local hadSkills = Skills
set("profTrainerZone", true)
set("profTrainerMinimap", true)
set("profTrainerContinent", true)
OpenMap(1453)
check("no profession ticked in Questie: our blacksmith shows", FolkShown()["Therum Deepforge"] ~= nil, true)
check("...none left to it", ns.QuestieTrainers("zone"), nil)
QP.townsfolkConfig[164] = true
OpenMap(1453)
qShown = FolkShown()
check("Questie's Blacksmithing trainers ticked: our blacksmith is left to it", qShown["Therum Deepforge"], nil)
check("...the alchemist stays ours", qShown["Lilyssia Nightbreeze"] ~= nil, true)
local function MinimapArt(file)
	local n = 0
	for _, p in ipairs(ns.FolkMinimapPins(function(k)
		return k == "profTrainer"
	end)) do
		if p.atlas == file then
			n = n + 1
		end
	end
	return n
end
check("...on the minimap too", MinimapArt(136241), 0)
check("...where the alchemist stays", MinimapArt(136240) > 0, true)
local function InTown(name)
	for _, t in ipairs(ns.Towns()) do
		for _, s in ipairs(t.spots) do
			if s.name == name then
				return true
			end
		end
	end
	return false
end
check("...and out of the continent map's towns", InTown("Therum Deepforge"), false)
check("...where the alchemist stays", InTown("Lilyssia Nightbreeze"), true)
QP.hideIconsOnContinents = true
check("...Questie's Hide Icons On Continents: back in the towns", InTown("Therum Deepforge"), true)
QP.hideIconsOnContinents = false
QP.townsfolkConfig[164] = nil
QP.townsfolkKnownProfessions = true
Skills = { [171] = 40 }
Clock = Clock + 31
OpenMap(1453)
qShown = FolkShown()
check("Questie's Known Professions: an alchemist's alchemy trainer is left to it", qShown["Lilyssia Nightbreeze"], nil)
check("...the blacksmith, not known, stays ours", qShown["Therum Deepforge"] ~= nil, true)
QP.townsfolkConfig[762] = true
OpenMap(1453)
check("Questie's Riding trainers ticked (762): the riding instructor is left to it", FolkShown()["Randal Worth"], nil)
set("questieBoth", true)
qShown = FolkShown()
check("Show Both With Questie: every trainer ours again", qShown["Lilyssia Nightbreeze"] ~= nil and qShown["Randal Worth"] ~= nil, true)
set("questieBoth", false)
QP.townsfolkConfig[762], QP.townsfolkKnownProfessions = nil, nil
Skills = hadSkills
Clock = Clock + 31
set("profTrainerZone", false)
set("profTrainerMinimap", false)
set("profTrainerContinent", false)
check("parts' kinds are never Questie's", ns.QuestieDraws(ns.KIND.dungeon, "zone"), false)
Questie = { db = "broken" }
check("a Questie without its settings: ours show", ns.QuestieDraws(ns.KIND.mail, "zone"), false)
Questie = { db = { profile = QP } }
LoadedAddOns.Questie = nil
check("Questie not loaded: ours show", ns.QuestieDraws(ns.KIND.mail, "zone"), false)
Questie = realQuestie
set("mailMinimap", false)
LoadedAddOns.Questie = nil
C_AddOns.IsAddOnLoaded = hadLoaded
RunTickers(10) -- (the scan, begun again by the switch, ends)

-- ---------------------------------------------------------------- the grid

local function Click(cb, on)
	cb.GetChecked = function()
		return on
	end
	cb.scripts.OnClick(cb)
end
capture(function()
	SlashCmdList.KROOLWORLDFOREVER_MAPICONS("")
end)
local grid = ns.GridFrame()
check("/kwmap opens the grid", grid and grid:IsShown(), true)
check("the grid's window name comes from the identity", grid and grid:GetName(), "KroolWorldForeverMapIconsFrame")
local rows = {}
for _, r in ipairs(grid.rows) do
	rows[r.kind.key] = r
end
check("a mage's grid: every kind but the stable masters, poisons and arrows", #grid.rows, #ns.KINDS - 3)
check("no poisons row", rows.poison, nil)
check("the reagents row", rows.reagent ~= nil, true)
check("the vendors' group says where they come from", grid.headers[3].note.text, "from QuestieDB")
check("no stable masters row", rows.stable, nil)
check("the portal trainers row", rows.portalTrainer ~= nil, true)
check("portals have no continent cell", rows.portal.cells.continent, nil)
check("nor a size of their own", rows.portal.cells.size, nil)
check("a townsfolk row has all five", rows.bank.cells.zone ~= nil and rows.bank.cells.continent ~= nil and rows.bank.cells.minimap ~= nil and rows.bank.cells.size ~= nil and rows.bank.cells.alpha ~= nil, true)
OpenMap(1453)
Click(rows.bank.cells.zone, false)
check("grid: Bankers' zone cell off", db.bankZone, false)
check("grid: the banker leaves the open map", FolkShown()["Olivia Burgess"], nil)
Click(rows.bank.cells.zone, true)
check("grid: and back", FolkShown()["Olivia Burgess"] ~= nil, true)
rows.bank.cells.size.scripts.OnValueChanged(rows.bank.cells.size, 20)
check("grid: the size slider", db.bankSize, 20)
check("grid: the size shows", rows.bank.cells.size.value.text, "20")
rows.bank.cells.alpha.scripts.OnValueChanged(rows.bank.cells.alpha, 70)
check("grid: the opacity slider", db.bankAlpha, 70)
check("grid: shown as a percent", rows.bank.cells.alpha.value.text, "70%")
Click(rows.dungeon.cells.zone, false)
check("grid: a part's cell is the part's option", E.db.dungeonZone, false)
Click(rows.dungeon.cells.zone, true)
check("grid: and back", E.db.dungeonZone, true)
Click(rows.raid.cells.minimap, false)
check("grid: a part kind's minimap cell is Map Icons'", db.minimapRaids, false)
Click(rows.raid.cells.minimap, true)
rows.boat.cells.size.scripts.OnValueChanged(rows.boat.cells.size, 26)
check("grid: the boats' size is Boats And Zeppelins'", T.db.size, 26)
rows.boat.cells.size.scripts.OnValueChanged(rows.boat.cells.size, 20)
local partSwitch = grid.headers[1].parts[1]
check("grid: the parts' own switches head the first group", partSwitch and partSwitch.P, E)
Click(partSwitch.cb, false)
check("grid: a part's switch turns it off", E.enabled, false)
Click(partSwitch.cb, true)
check("grid: and on", E.enabled, true)
check("grid: the townsfolk group says where they come from", grid.headers[2].note.text, "from QuestieDB")
ns.HideGrid()

-- The world map's button, as Questie's (2026-12-13): a left click hides or shows every Map Icons icon on
-- the world map, its parts' too; a right click opens the quick menu, which stays open while the map
-- redraws under it ("theirs is responsive when i select things the maps changes").
WorldMapFrame.ScrollContainer = CreateFrame("Frame")
local pinButton = CreateFrame("Button") -- Blizzard's map pin button, which Forever puts top left
pinButton:Show()
WorldMapFrame.WorldMapTrackingPinButton = pinButton
ns.RefreshMapButton()
local button = ns.MapButton()
local function At(x, y)
	return rawget(button, "point") == "TOPLEFT" and rawget(button, "anchor") == WorldMapFrame.ScrollContainer and rawget(button, "px") == x and rawget(button, "py") == y
end
check("the world map has Map Icons' button", button and button:IsShown(), true)
check("...top left, under Blizzard's map pin button (off the quest log toggle, bottom right)", At(3, -32), true)
-- Questie's two buttons stack under the pin button through Krowi_WorldMapButtons-1.4 (2026-12-14:
-- "can we be near the questie spot?"): this one goes under them, read from the library's own list.
do
	local q1, q2 = CreateFrame("Button"), CreateFrame("Button")
	q1:Show()
	q2:Show()
	local krowi = { AnchorPoint = "TOPLEFT", XOffset = 3, YOffset = 0, IsMainline = true, Buttons = { pinButton, q1, q2 } }
	LibStub = setmetatable({
		GetLibrary = function(_, name)
			return name == "Krowi_WorldMapButtons-1.4" and krowi or nil
		end,
	}, {
		__call = function(self, ...)
			return self:GetLibrary(...)
		end,
	})
	OpenMap(1453)
	check("beside Questie: under its two buttons", At(3, -96), true)
	q2:Hide()
	OpenMap(1453)
	check("...one hidden: up a place when the map opens again", At(3, -64), true)
	krowi.Buttons[#krowi.Buttons + 1] = button
	OpenMap(1453)
	check("...never counting itself", At(3, -64), true)
	krowi.XOffset, krowi.YOffset = 5, -4
	OpenMap(1453)
	check("...the library's offsets win", At(5, -68), true)
	krowi.AnchorPoint = "TOPRIGHT" -- (a library that stacks elsewhere: not followed)
	OpenMap(1453)
	check("...a library stacking elsewhere is not followed", At(3, -32), true)
	LibStub = nil
	pinButton:Hide()
	OpenMap(1453)
	check("no library and no pin button: the corner", At(3, 0), true)
	pinButton:Show()
	OpenMap(1453)
	check("...the pin button back: under it", At(3, -32), true)
	CloseMap()
end
local played = {}
local savedSound = PlaySound
PlaySound = function(id)
	played[#played + 1] = id
end
button.scripts.OnClick(button, "RightButton")
check("a right click opens the quick menu", MenuStub.opened, 1)
check("...not the grid", ns.GridFrame():IsShown(), false)
check("...with no click sound of its own on the menu's", #played, 0)
PlaySound = savedSound
do
	local M = MenuStub.Find
	check("...its title", MenuStub.last.children[1].text, "Map Icons")
	check("...the world map's switch", M("Icons On The World Map") and M("Icons On The World Map").kind, "checkbox")
	local mine = M("Only For My Professions")
	local was = ns.db.folkProfessions
	check("...Only For My Professions, as saved", mine.isSelected(), was ~= false)
	mine.setSelected()
	check("...a click flips it", ns.db.folkProfessions, was == false)
	mine.setSelected()
	check("...and back", ns.db.folkProfessions ~= false, was ~= false)
	local forges, anvils = M("Forges Only In Towns"), M("Anvils Only In Towns")
	check("...Forges and Anvils Only In Towns, each its own", forges ~= nil and anvils ~= nil and forges ~= anvils, true)
	forges.setSelected()
	check("...a click flips the forges' alone", ns.db.forgeTowns == false and ns.db.anvilTowns ~= false, true)
	forges.setSelected()
	local inn = M("Innkeepers")
	check("...a row per townsfolk kind, in its icon", inn and inn.text:find("|T") ~= nil, true)
	check("...on (a default)", inn.isSelected(), true)
	check("...a class's row only for that class (no Stable Masters for a mage)", M("Stable Masters"), nil)
	check("...the vendors in a submenu", M("Vendors").kind == "button" and M("Food", M("Vendors")) ~= nil, true)
	check("...Dungeons And Travel too, the parts' switches first", M("Dungeons And Travel").children[1].text, E.title)
	OpenMap(1453)
	local before = select(2, FolkShown())
	inn.setSelected()
	check("a click turns innkeepers off on zone maps", ns.db.innZone, false)
	check("...and the open map loses them at once", select(2, FolkShown()) < before, true)
	check("...the menu reads the new state", inn.isSelected(), false)
	inn.setSelected()
	check("...a second click: back", select(2, FolkShown()), before)
	local tip = { lines = {} }
	function tip:SetText(t)
		self.title = t
	end
	function tip:AddLine(t)
		self.lines[#self.lines + 1] = t
	end
	inn.tooltip(tip)
	check("...each row has the grid's tooltip", tip.title, "Innkeepers")
	M("More Options (/kwmap)").callback()
	check("its last line opens the grid", ns.GridFrame():IsShown(), true)
	ns.HideGrid()
	local saved = MenuUtil
	MenuUtil = nil
	button.scripts.OnClick(button, "RightButton")
	check("without Blizzard's menu a right click opens the grid", ns.GridFrame():IsShown(), true)
	MenuUtil = saved
	ns.HideGrid()
end
do
	local function PartPins(P)
		local n = 0
		for _, p in ipairs(P.Pins()) do
			if p:IsShown() then
				n = n + 1
			end
		end
		return n
	end
	OpenMap(1453)
	local folk, doors, docks = select(2, FolkShown()), PartPins(E), PartPins(T)
	check("Stormwind: townsfolk, a door and a dock to hide", folk > 0 and doors > 0 and docks > 0, true)
	GameTooltip:Reset()
	button.scripts.OnEnter(button)
	check("its tooltip: Left Click", GameTooltip.left[1], "Left Click")
	check("...Hide Map Icons", GameTooltip.right[1], "Hide Map Icons")
	check("...Right Click: the grid", GameTooltip.left[2] == "Right Click" and GameTooltip.right[2]:find("Choose Icons") ~= nil, true)
	RunTickers()
	local mini = #Shown()
	local clicks, savedSound = 0, PlaySound
	PlaySound = function()
		clicks = clicks + 1
	end
	button.scripts.OnClick(button, "LeftButton")
	PlaySound = savedSound
	check("a left click: Icons On The World Map off", ns.db.worldMapIcons, false)
	check("...with a click", clicks, 1)
	check("...the townsfolk leave the map", select(2, FolkShown()), 0)
	check("...the doors too (Dungeon Entrances, its part)", PartPins(E), 0)
	check("...and the docks (Boats And Zeppelins)", PartPins(T), 0)
	OpenMap(1453)
	check("...a map opened again shows none", select(2, FolkShown()) + PartPins(E) + PartPins(T), 0)
	RunTickers()
	check("...the minimap keeps its icons", #Shown(), mini)
	check("...the button greys", rawget(button.kwfIcon, "desaturated"), true)
	check("...the hub card says so", ns.HubStatus():find("^Hidden on the world map") ~= nil, true)
	GameTooltip:Reset()
	button.scripts.OnEnter(button)
	check("its tooltip now: Show Map Icons", GameTooltip.right[1], "Show Map Icons")
	button.scripts.OnClick(button, "LeftButton")
	check("a second left click: all back", select(2, FolkShown()) == folk and PartPins(E) == doors and PartPins(T) == docks, true)
	check("...in colour", rawget(button.kwfIcon, "desaturated"), false)
end
set("mapButton", false)
check("Button On The World Map off: hidden", button:IsShown(), false)
set("mapButton", true)
check("on: back", button:IsShown(), true)

-- ---------------------------------------------------------------- off

RunTickers()
check("on: icons shown", #Shown() >= 1, true)
OpenMap(1453)
check("on: townsfolk on the map", select(2, FolkShown()) > 0, true)
kw("mapicons off")
check("/kwf mapicons off", ns.enabled, false)
check("off: the minimap icons go at once", #Shown(), 0)
check("off: the townsfolk leave the map", select(2, FolkShown()), 0)
check("off: so does the world map's button", button:IsShown(), false)
WorldMapFrame:OnMapChanged()
check("off: a new map brings none back", select(2, FolkShown()), 0)
RunTickers()
check("off: no ticker brings them back", #Shown(), 0)
out = capture(function()
	SlashCmdList.KROOLWORLDFOREVER_MAPICONS("")
end)
check("off: /kwmap says it is off", has(out, "is off"), true)
kw("mapicons on")
RunTickers()
check("/kwf mapicons on: back", #Shown() >= 1, true)

-- QuestieDB turns English: Map Icons reads again, matching on the getters as they stand
-- (corrections included), with no base-row reads.
CORRECTED[8] = "Mage Trainer" -- (the getter says so; the base row says Warrior Trainer)
RawReads = 0
SetQuestieLocale("enUS")
RunTickers(10)
local again = ns.FolkFound()
local function Named(list, name)
	for _, spot in ipairs(list or {}) do
		if spot.name == name then
			return spot
		end
	end
end
check("a language change: read again", again ~= nil and again ~= found, true)
check("English: no base-row reads", RawReads, 0)
check("English: a corrected title counts", Named(again.classTrainer, "Ander Germaine") and Named(again.classTrainer, "Ander Germaine").classOf, "Mage")
check("English: the tooltip's title too", Named(again.classTrainer, "Jennea Cannon") and Named(again.classTrainer, "Jennea Cannon").title, "Mage Trainer")
check("English: every class trainer still", #again.classTrainer, 6)
check("English: the mailboxes still", again.mail and #again.mail, 3)
check("still one listener", #L10N.onLocaleChanged, 1)
local forget = ns.ForgetFolk
ns.ForgetFolk = function()
	error("boom")
end
check("an error in Map Icons' listener stays out of Questie's start-up", pcall(SetQuestieLocale, "deDE"), true)
ns.ForgetFolk = forget
CORRECTED[8] = nil

realPrint(("%d checks, %d failed"):format(count, failures))
if failures > 0 then
	error(failures .. " check(s) failed")
end
