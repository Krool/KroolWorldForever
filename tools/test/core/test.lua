-- Core checks: the registry, lifecycle and slash commands (Registry.lua, Init.lua), the settings
-- plumbing (Settings.lua), prices and money (Prices.lua) and the hub (Hub.lua). A made-up feature,
-- "probe", is declared here before ADDON_LOADED, the way a feature file declares itself at load.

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

local root = __ns

-- ---------------------------------------------------------------- a feature of our own

local calls = { load = 0, enable = 0, disable = 0, event = 0, option = {} }
local probe = root.Feature("probe")
probe.title = "Probe"
probe.description = "A feature for the core suite."
probe.options = {
	{ key = "loud", type = "toggle", label = "Loud", default = true },
	{ key = "size", type = "range", label = "Size", default = 5, min = 1, max = 10 },
}
probe.slash = { "/probe" }
function probe.OnSlash(msg)
	calls.slash = msg
end
function probe.OnLoad()
	calls.load = calls.load + 1
end
function probe.OnEnable()
	calls.enable = calls.enable + 1
end
function probe.OnDisable()
	calls.disable = calls.disable + 1
end
function probe.OnOptionChanged(key, value)
	calls.option[#calls.option + 1] = key .. "=" .. tostring(value)
end
function probe.OnOpen()
	error("window broke")
end
function probe.HubStatus()
	return calls.status
end
probe:RegisterEvent("KW_PROBE", function(_, what)
	calls.event = calls.event + 1
	if what == "boom" then
		error("boom")
	end
end)
check("root.Feature returns the same table for a key", root.Feature("probe"), probe)

-- ---------------------------------------------------------------- lifecycle

FireEvent("ADDON_LOADED", "SomeOtherAddon")
check("another addon loading does nothing", calls.load, 0)
capture(function()
	FireEvent("ADDON_LOADED", "KroolWorldForever")
end)
local sv = KroolWorldForeverDB
check("saved variables created", type(sv.features), "table")
check("the feature's slice is its db", sv.features.probe, probe.db)
check("OnLoad ran once", calls.load, 1)
check("defaults: enabled", probe.db.enabled, true)
check("defaults: a toggle", probe.db.loud, true)
check("defaults: a range", probe.db.size, 5)
check("not enabled before login", probe.enabled, false)
root.Dispatch("KW_PROBE")
check("no events before login", calls.event, 0)
capture(function()
	FireEvent("PLAYER_LOGIN")
end)
check("enabled at login", probe.enabled, true)
check("OnEnable ran once", calls.enable, 1)
root.Dispatch("KW_PROBE")
check("events reach an enabled feature", calls.event, 1)

-- A saved choice survives the next load; a missing one gets its default.
probe.db.size = 9
probe.db.loud = nil
capture(function()
	FireEvent("ADDON_LOADED", "KroolWorldForever")
end)
check("a saved option is kept", probe.db.size, 9)
check("a missing option gets its default", probe.db.loud, true)
probe.db.size = 5

-- ---------------------------------------------------------------- on and off

local out = capture(function()
	SlashCmdList.KROOLWORLDFOREVER("probe off")
end)
check("/kw probe off: saved", probe.db.enabled, false)
check("/kw probe off: off now", probe.enabled, false)
check("/kw probe off: OnDisable ran", calls.disable, 1)
check("/kw probe off: says so", has(out, "off"), true)
root.Dispatch("KW_PROBE")
check("off: no events", calls.event, 1)
out = capture(function()
	SlashCmdList.KROOLWORLDFOREVER_PROBE("hello")
end)
check("off: its own slash command does not run", calls.slash, nil)
check("off: and says how to turn it on", has(out, "/kw probe on"), true)
capture(function()
	SlashCmdList.KROOLWORLDFOREVER("probe off")
end)
check("off twice: OnDisable only once", calls.disable, 1)
capture(function()
	SlashCmdList.KROOLWORLDFOREVER("probe on")
end)
check("/kw probe on: OnEnable ran again", calls.enable, 2)
SlashCmdList.KROOLWORLDFOREVER_PROBE("hello")
check("on: its own slash command runs", calls.slash, "hello")

-- Every real feature answers its switch.
for _, key in ipairs(root.featureOrder) do
	local F = root.features[key]
	capture(function()
		SlashCmdList.KROOLWORLDFOREVER(key .. " off")
	end)
	check("/kw " .. key .. " off", F.enabled == false and F.db.enabled == false, true)
	capture(function()
		SlashCmdList.KROOLWORLDFOREVER(key .. " on")
	end)
	check("/kw " .. key .. " on", F.enabled == true and F.db.enabled == true, true)
end
calls.enable, calls.disable = 0, 0

-- ---------------------------------------------------------------- options

root.SetOption(probe, "loud", false)
check("SetOption writes the value", probe.db.loud, false)
check("SetOption tells the feature once", table.concat(calls.option, " "), "loud=false")
check("SetOption goes through the panel's setting", RegisteredSettings["KroolWorldForever_probe_loud"].tbl.loud, false)
root.SetOption(probe, "enabled", false)
check("SetOption enabled=false turns the feature off", probe.enabled == false and calls.disable, 1)
root.SetOption(probe, "enabled", true)
check("and on again", probe.enabled == true and calls.enable, 1)
-- Before the panel exists (or for an option it does not show) the value is written directly.
local keep = probe.settingObjects
probe.settingObjects = nil
root.SetOption(probe, "size", 7)
probe.settingObjects = keep
check("SetOption without a panel setting still writes", probe.db.size, 7)
check("and still tells the feature", calls.option[#calls.option], "size=7")

-- ---------------------------------------------------------------- errors stay inside

sv.errors = nil
local ok
out = capture(function()
	ok = pcall(root.Dispatch, "KW_PROBE", "boom")
end)
check("an event handler's error does not escape", ok, true)
check("it prints once", has(out, "boom"), true)
check("it is logged with the feature and the event", sv.errors[1].feature .. "/" .. sv.errors[1].where, "probe/KW_PROBE")
out = capture(function()
	root.Dispatch("KW_PROBE", "boom")
end)
check("the same error does not print twice", has(out, "boom"), false)
check("but it is counted", sv.errors[1].count, 2)

out = capture(function()
	ok = pcall(SlashCmdList.KROOLWORLDFOREVER, "probe")
end)
check("/kw probe: a window that fails to open does not escape", ok, true)
check("and is reported", has(out, "window broke"), true)
out = capture(function()
	ok = pcall(SettingsButtons["Open Probe"].onClick)
end)
check("the settings page's Open button: the same", ok, true)
do -- while the feature is off, the button says so rather than nothing (0.58.1)
	local probe = root.features.probe
	local was = probe.enabled
	probe.enabled = false
	out = capture(function()
		SettingsButtons["Open Probe"].onClick()
	end)
	probe.enabled = was
	check("Open while off: says to tick Enabled first", has(out, "tick Enabled above"), true)
end

-- The startup load and the settings registration are caught and logged too.
local realBuild = root.BuildSettings
root.BuildSettings = function()
	error("panel broke")
end
out = capture(function()
	ok = pcall(FireEvent, "ADDON_LOADED", "KroolWorldForever")
end)
root.BuildSettings = realBuild
check("a settings registration error does not escape", ok, true)
check("and is logged", sv.errors[#sv.errors].where, "settings panel")
local session = sv.session
sv.session = nil
setmetatable(sv, {
	__newindex = function()
		error("saved data locked")
	end,
})
out = capture(function()
	ok = pcall(FireEvent, "ADDON_LOADED", "KroolWorldForever")
end)
setmetatable(sv, nil)
sv.session = session
check("a startup error does not escape", ok, true)
check("and is logged under startup", sv.errors[#sv.errors].where, "startup")

-- Damaged saved data does not stop the load (2026-12-02): a slice or the feature table that is not
-- a table starts over, and one feature's failing defaults leave the rest loading.
local features = sv.features
sv.features = 5
out = capture(function()
	ok = pcall(FireEvent, "ADDON_LOADED", "KroolWorldForever")
end)
check("a non-table feature table does not escape", ok, true)
check("it starts over as a table", type(KroolWorldForeverDB.features), "table")
check("and the features get their slices", KroolWorldForeverDB.features.probe, probe.db)
sv = KroolWorldForeverDB
sv.features.probe = "garbage"
out = capture(function()
	ok = pcall(FireEvent, "ADDON_LOADED", "KroolWorldForever")
end)
check("a non-table slice does not escape", ok, true)
check("it becomes an empty table with the defaults", type(probe.db) == "table" and probe.db.enabled == true and probe.db.size == 5, true)
check("and is the saved one", sv.features.probe, probe.db)
local realOptions = probe.options
probe.options = 5 -- its defaults throw
out = capture(function()
	ok = pcall(FireEvent, "ADDON_LOADED", "KroolWorldForever")
end)
probe.options = realOptions
check("a feature whose defaults throw does not stop the load", ok, true)
local sawDefaults = false
for _, e in ipairs(sv.errors) do
	sawDefaults = sawDefaults or e.where == "defaults"
end
check("it is logged under defaults", sawDefaults, true)
local lastKey = root.featureOrder[#root.featureOrder]
check("the features after it still got a slice", type(root.features[lastKey].db), "table")
local savedDb = probe.db
probe.db = nil -- the load stopped before this slice was made
out = capture(function()
	ok = pcall(FireEvent, "PLAYER_LOGIN")
end)
check("login with a feature that has no slice does not escape", ok, true)
check("it gets one", type(probe.db), "table")
check("and the others log in", root.features[lastKey].enabled, true)
probe.db = savedDb

-- Slash commands and the compartment click do not let a feature error out
local realOpenHub = root.OpenHub
root.OpenHub = function()
	error("hub broke")
end
out = capture(function()
	ok = pcall(SlashCmdList.KROOLWORLDFOREVER, "")
end)
check("/kw: an error does not escape", ok, true)
check("/kw: and is reported", has(out, "hub broke"), true)
out = capture(function()
	ok = pcall(_G[root.ID.addon .. "_OnCompartmentClick"])
end)
check("the compartment click: an error does not escape", ok, true)
root.OpenHub = realOpenHub
sv.errors = {}

local a, b, c = root.Try(nil, "a test", function(x)
	return x, "two"
end, "one")
check("Try returns what pcall would", tostring(a) .. tostring(b) .. tostring(c), "trueonetwo")
out = capture(function()
	a, b = root.TryQuiet(probe, "a quiet place", function()
		error("hush")
	end)
end)
check("TryQuiet returns false and the error", a == false and tostring(b):find("hush", 1, true) ~= nil, true)
check("TryQuiet prints nothing", #out, 0)
check("TryQuiet still logs", sv.errors[#sv.errors].where, "a quiet place")
capture(function()
	for i = 1, root.ERRORS_MAX + 5 do
		root.Report(probe, "flood", "error " .. i)
	end
end)
check("the log is capped", #sv.errors, root.ERRORS_MAX)
check("and keeps the newest", sv.errors[#sv.errors].message, "error " .. (root.ERRORS_MAX + 5))
out = capture(function()
	SlashCmdList.KROOLWORLDFOREVER("errors")
end)
check("/kw errors lists them", has(out, "error " .. (root.ERRORS_MAX + 5)), true)
capture(function()
	SlashCmdList.KROOLWORLDFOREVER("errors clear")
end)
check("/kw errors clear empties the log", #sv.errors, 0)
out = capture(function()
	SlashCmdList.KROOLWORLDFOREVER("nosuchfeature")
end)
check("an unknown feature is named", has(out, "unknown feature 'nosuchfeature'"), true)
out = capture(function()
	SlashCmdList.KROOLWORLDFOREVER("list")
end)
check("/kw list names every feature", has(out, "probe - Probe") and has(out, "questtrash"), true)

-- ---------------------------------------------------------------- hidden auras

AurasHidden = false
check("auras readable", root.AurasSecret(), false)
AurasHidden = true
check("auras hidden", root.AurasSecret(), true)
AurasHidden = Secret()
check("a secret answer counts as hidden", root.AurasSecret(), true)
AurasHidden = false
local realSecrets = C_Secrets
C_Secrets = {
	ShouldAurasBeSecret = function()
		error("no")
	end,
}
check("a failing predicate counts as hidden", root.AurasSecret(), true)
C_Secrets = nil
check("a client without the predicate has no hidden auras", root.AurasSecret(), false)
C_Secrets = realSecrets

-- ---------------------------------------------------------------- money and prices

local function plain(s)
	return (s:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""))
end
check("money: copper only", plain(root.Money(5)), "5c")
check("money: silver shows copper", plain(root.Money(120)), "1s 20c")
check("money: gold shows all three", plain(root.Money(12345)), "1g 23s 45c")
check("money: nothing", plain(root.Money(nil)), "0c")
check("money: rounds", plain(root.Money(99.6)), "1s 0c")
check("money: a negative amount keeps its size", plain(root.Money(-30)), "-30c")
check("money: negative gold", plain(root.Money(-12345)), "-1g 23s 45c")

Prices[100] = 250
LinkPrices["item:100::suffix"] = 900
Prices[101] = 0
check("price by id", root.AuctionPrice(100), 250)
check("price by link: the link's own price", root.AuctionPrice("item:100::suffix"), 900)
check("a zero price is no price", root.AuctionPrice(101), nil)
check("an unknown item has no price", root.AuctionPrice(102), nil)
Ages[100] = 0
check("age by id", root.AuctionAge(100), 0)
check("an unknown age", root.AuctionAge(102), nil)
check("not old at the limit", root.AuctionStale(root.STALE_DAYS), false)
check("old past it", root.AuctionStale(root.STALE_DAYS + 1), true)
check("an unknown age is never old", root.AuctionStale(nil), false)
check("seen today", root.SeenText(0), "seen today")
check("seen yesterday", root.SeenText(1), "seen yesterday")
check("seen days ago", root.SeenText(5), "seen 5 days ago")
check("seen: unknown", root.SeenText(nil), nil)

local scans = 0
check("scan listeners: Auctionator will call back", root.OnAuctionPrices(function()
	error("a listener that fails")
end), true)
root.OnAuctionPrices(function()
	scans = scans + 1
end)
check("registered with Auctionator once, however many listen", #ScanCallbacks, 1)
ok = pcall(AuctionatorScan)
check("a failing listener does not reach Auctionator", ok, true)
check("or stop the others", scans, 1)

AuctionatorOn(false)
check("no Auctionator: says so", root.HasAuctionator(), false)
check("no Auctionator: no price", root.AuctionPrice(100), nil)
check("no Auctionator: no age", root.AuctionAge(100), nil)
AuctionatorOn(true)
Auctionator.API.v1.GetAuctionPriceByItemID = function()
	error("auctionator broke")
end
check("an Auctionator error is no price", root.AuctionPrice(100), nil)
AuctionatorOn(true)

-- ---------------------------------------------------------------- hub

check("hub rows: the default screen fits eight", root.HubRows(768), 8)
check("hub rows: a short screen fits fewer", root.HubRows(600), 6)
check("hub rows: unknown height means the default", root.HubRows(nil), 8)
check("hub rows: never fewer than three", root.HubRows(100), 3)

local n = #root.CardOrder() -- (Map Icons' parts share its card)
check("this suite has more features than fit one screen", n > 8, true)
root.OpenHub()
local hub = root.HubFrame()
check("the hub opens", hub:IsShown(), true)
CheckOpacitySlider(check, hub, "hub")
check("one card per feature, parts sharing their host's", #hub.cards, n)
check("fewer cards than features: Map Icons' parts have none", n < #root.featureOrder, true)
check("the hub shows a screen of cards and scrolls the rest", hub.visibleCards, 8)
local card
for _, c2 in ipairs(hub.cards) do
	if c2.feature == probe then
		card = c2
	end
end
check("the card names its feature", card.title.text, "Probe")
calls.status = "doing fine"
root.RefreshHub()
check("the card shows the feature's status", card.status.text, "doing fine")
probe.HubStatus = function()
	error("status broke")
end
ok = pcall(root.RefreshHub)
check("a failing status does not break the hub", ok and card.status.text, "")
capture(function()
	SlashCmdList.KROOLWORLDFOREVER("probe off")
end)
check("an open hub follows the switch", card.status.text:find("Off", 1, true) ~= nil, true)
root.OpenHub()
check("opening it again closes it", hub:IsShown(), false)
capture(function()
	SlashCmdList.KROOLWORLDFOREVER("probe on")
end)
local asked = 0
probe.HubStatus = function()
	asked = asked + 1
	return "fine"
end
root.RefreshHub() -- a feature saying its bags changed, with the hub closed
check("a closed hub asks no feature for its status", asked, 0)
root.OpenHub()
check("opening the hub asks again", asked > 0 and card.status.text, "fine")

-- The search box (0.37.0): two letters or more swap the cards for what matches.
local pane = hub.pane
check("the hub has a search box", type(hub.search) == "table" and hub.search == pane.box, true)
pane.box.GetText = function(self)
	return self.text
end
pane.box:SetText("p")
pane.box.hooks.OnTextChanged(pane.box, true)
check("one letter searches nothing: the cards stay", hub.searching ~= true and hub.scroll:IsShown(), true)
pane.box:SetText("Probe")
pane.box.hooks.OnTextChanged(pane.box, true)
check("a word swaps the cards for the results", hub.searching == true and not hub.scroll:IsShown() and pane.list:IsShown(), true)
local first = pane.results[1]
check("a feature's name finds its card", first ~= nil and first.name == "Probe" and type(first.open) == "function", true)
local opened = 0
local realOnOpen = probe.OnOpen
probe.OnOpen = function()
	opened = opened + 1
end
pane.rows[1].scripts.OnClick(pane.rows[1], "LeftButton")
probe.OnOpen = realOnOpen
check("clicking it opens the feature, as its card does", opened == 1 and not hub:IsShown(), true)
root.OpenHub()
pane.SetText("zzqq")
check("nothing found: the list says so", #pane.results == 0 and pane.list.empty.text:find('Nothing matches "zzqq"', 1, true) ~= nil, true)
pane.SetText("")
check("an empty box brings the cards back", hub.searching == false and hub.scroll:IsShown() and not pane.list:IsShown(), true)

-- Resizing (0.37.0): the cards follow the window's width; the bar shows only when they do not fit.
local w, h = 700, 2000
-- These stubs do not record sizes: the widgets measured here get setters that do.
local function Sized(widget)
	widget.SetWidth = function(self, v)
		self.width = v
	end
	widget.SetSize = function(self, a, b)
		self.width, self.height = a, b
	end
end
Sized(hub.cards[1].blurb)
Sized(hub)
hub.GetWidth = function()
	return w
end
hub.GetHeight = function()
	return h
end
hub.hooks.OnSizeChanged(hub)
check("tall enough for every card: no scroll bar", hub.scrolls == false and not hub.more:IsShown(), true)
check("wider: the cards' text widens with it", hub.cards[1].blurb.width, 700 - 20 - 246)
h = 400
hub.hooks.OnSizeChanged(hub)
check("short: the cards scroll", hub.scrolls == true and hub.more:IsShown(), true)
check("...and give the bar its room", hub.cards[1].blurb.width, 700 - 20 - 24 - 246)

-- Columns (0.50.0): another each time a card of the hub's own width (450) fits beside the others.
check("450 wide: one column", root.HubColumns(450), 1)
check("905 wide: still one", root.HubColumns(905), 1)
check("906 wide: two cards of 450 and the gap", root.HubColumns(906), 2)
check("1362 wide: three", root.HubColumns(1362), 3)
do
	local at = {}
	for i = 1, 3 do
		local card = hub.cards[i]
		card.SetPoint = function(_, point, x, y)
			at[i] = { point, x, y }
		end
	end
	w, h = 960, 2000
	hub.hooks.OnSizeChanged(hub)
	check("960 wide: two columns", hub.columns, 2)
	check("...the second card beside the first", at[2] and at[2][2] > 0 and at[2][3] == 0, true)
	check("...the third under the first", at[3] and at[3][2] == 0 and at[3][3] < 0, true)
	check("...each card's text half the width", hub.cards[1].blurb.width, (960 - 20 - 6) / 2 - 246)
	w, h = 700, 400
	hub.hooks.OnSizeChanged(hub)
	check("back to 700: one column", hub.columns, 1)
end
local grip = hub.kwfGrip
check("the hub has a resize grip", type(grip) == "table", true)
local sized
hub.StartSizing = function(_, corner)
	sized = corner
end
grip.scripts.OnMouseDown(grip, "LeftButton")
check("dragging the grip sizes from the corner", sized, "BOTTOMRIGHT")
grip.scripts.OnMouseUp(grip, "LeftButton")
local sizes = KroolWorldForeverDB.sizes or {}
check("the size is saved for next time", sizes.hub and sizes.hub[1] == 700 and sizes.hub[2] == 400, true)
-- A dragged window keeps its place (0.42.5), under its frame name.
local hubName = hub:GetName()
check("the hub has a name to keep its place under", type(hubName), "string")
hub.GetPoint = function()
	return "TOPLEFT", UIParent, "TOPLEFT", 140.4, -60.6
end
hub.scripts.OnDragStop(hub)
local places = KroolWorldForeverDB.positions or {}
check("a dragged window's place is saved, rounded", places[hubName] and table.concat(places[hubName], " "), "TOPLEFT TOPLEFT 140 -61")
do
	-- A saved place comes back when the window is made (the stub frames do not keep anchors: record them).
	local again = hubName .. "Again"
	KroolWorldForeverDB.positions[again] = { "TOPLEFT", "TOPLEFT", 140, -61 }
	local real, anchored = CreateFrame, nil
	CreateFrame = function(kind, name, ...)
		local made = real(kind, name, ...)
		if name == again or name == again .. "2" then
			made.SetPoint = function(_, point, _, relPoint, x, y)
				anchored = table.concat({ tostring(point), tostring(relPoint), tostring(x), tostring(y) }, " ")
			end
		end
		return made
	end
	root.UI.Window(again, "Again", 300, 200)
	check("a saved place comes back when the window is made", anchored, "TOPLEFT TOPLEFT 140 -61")
	KroolWorldForeverDB.positions[again .. "2"] = { "TOPLEFT", 5, "x" }
	root.UI.Window(again .. "2", "Again", 300, 200)
	CreateFrame = real
	check("...and a broken one is ignored: the middle", anchored, "CENTER nil nil nil")
	KroolWorldForeverDB.positions[again], KroolWorldForeverDB.positions[again .. "2"] = nil, nil
end
grip.scripts.OnClick(grip, "RightButton")
check("right-click forgets it and goes back to the normal size", sizes.hub == nil and hub.width ~= 700, true)
check("...and the middle of the screen", places[hubName], nil)
hub.GetWidth, hub.GetHeight = nil, nil

-- A saved size comes back, kept between the minimum and the screen.
do
	local f = CreateFrame("Frame")
	Sized(f)
	f:SetSize(400, 300)
	f.GetWidth = function(self)
		return self.width
	end
	f.GetHeight = function(self)
		return self.height
	end
	KroolWorldForeverDB.sizes = { probe = { 640, 480 } }
	root.UI.Resizable(f, "probe", 300, 200)
	check("a saved size is restored", f.width == 640 and f.height == 480, true)
	local g = CreateFrame("Frame")
	Sized(g)
	g:SetSize(400, 300)
	g.GetWidth, g.GetHeight = f.GetWidth, f.GetHeight
	KroolWorldForeverDB.sizes.tiny = { 10, 10 }
	root.UI.Resizable(g, "tiny", 300, 200)
	check("never smaller than the minimum", g.width == 300 and g.height == 200, true)
end
root.OpenHub()

-- ---------------------------------------------------------------- general settings (0.50.0)

local g = KroolWorldForeverDB.general
check("general settings are made at load", type(g), "table")
check("general: tooltip lines Always", g.tips, "ALWAYS")
check("general: quiet chat off", g.quiet, false)
check("general: window sounds on", g.sounds, true)
check("general: window scale 100", g.scale, 100)
check("general: windows unlocked", g.lock, false)
check("general: no minimap button", g.minimap, false)
check("the general settings are on the top page", RegisteredSettings.KroolWorldForever_general_tips ~= nil, true)
check("...with a Reset Windows button", SettingsButtons["Reset Windows"] ~= nil, true)

g.scale, g.tips, g.quiet = 500, "BOGUS", "yes"
root.InitGeneral(KroolWorldForeverDB)
check("a scale out of range goes back to its default", g.scale, 100)
check("an unknown key goes back to Always", g.tips, "ALWAYS")
check("a toggle that is not true or false goes back too", g.quiet, false)

-- Tooltip lines: always, or while the chosen key is held.
check("Always: tooltip lines show", root.TipsShown(), true)
root.SetGeneral("tips", "SHIFT")
check("the setting goes through the panel's own setting", g.tips, "SHIFT")
ShiftDown = false
check("While Holding Shift: none while it is up", root.TipsShown(), false)
ShiftDown = true
check("...and they show while it is held", root.TipsShown(), true)
ShiftDown = false
root.SetGeneral("tips", "ALT")
check("a client without the key's call shows them", root.TipsShown(), true)
root.SetGeneral("tips", "ALWAYS")

-- Quiet chat: no line nobody asked for; replies and error notices still print.
root.SetGeneral("quiet", true)
out = capture(function()
	probe:Print("unasked")
	root.Say("a line under it")
	root.Print("a core notice")
end)
check("quiet chat leaves out unprompted lines", #out, 0)
out = capture(function()
	root.Answer(probe, "test", function()
		probe:Print("asked")
	end)
end)
check("a reply still prints", has(out, "asked"), true)
out = capture(function()
	SlashCmdList.KROOLWORLDFOREVER("list")
end)
check("a slash command's reply prints", has(out, "/kw opens the hub"), true)
out = capture(function()
	root.Try(probe, "quiet test", error, "a loud error")
end)
check("an error notice still prints", has(out, "a loud error"), true)
out = capture(function()
	root.UI.Safe(function()
		probe:Print("clicked")
	end)()
end)
check("a click's chat line prints", has(out, "clicked"), true)
check("the reply count is back to 0", root.answering, 0)
root.SetGeneral("quiet", false)
out = capture(function()
	probe:Print("unasked")
end)
check("with quiet chat off an unprompted line prints", has(out, "unasked"), true)

-- Window sounds: off silences the windows' sounds, not an alert's chime.
do
	local played, realPlay = 0, PlaySound
	PlaySound = function()
		played = played + 1
	end
	root.SetGeneral("sounds", false)
	root.UI.Sound("open")
	root.UI.Sound("click")
	root.UI.Sound("chime")
	check("window sounds off: only the chime plays", played, 1)
	root.SetGeneral("sounds", true)
	root.UI.Sound("close")
	check("...and back on", played, 2)
	PlaySound = realPlay
end

-- Window scale and lock, and /kw reset.
do
	local real = CreateFrame
	CreateFrame = function(...)
		local f = real(...)
		f.SetScale = function(self, s)
			self.scale = s
		end
		f.StopMovingOrSizing = function(self)
			self.stopped = true
		end
		f.SetPoint = function(self, p)
			self.point = p
		end
		return f
	end
	root.SetGeneral("scale", 120)
	local w = root.UI.Window("KroolWorldForeverGeneralTest", "Test", 300, 200)
	CreateFrame = real
	check("a new window takes the scale", w.scale, 1.2)
	root.SetGeneral("scale", 80)
	check("...and follows a change", w.scale, 0.8)
	root.SetGeneral("scale", 100)
	root.SetGeneral("lock", true)
	w.hooks.OnDragStart(w)
	check("a locked window stops as soon as it is dragged", w.stopped, true)
	w.stopped = nil
	root.SetGeneral("lock", false)
	w.hooks.OnDragStart(w)
	check("an unlocked one moves", rawget(w, "stopped"), nil)
	KroolWorldForeverDB.positions = { KroolWorldForeverGeneralTest = { "TOPLEFT", "TOPLEFT", 5, -5 } }
	KroolWorldForeverDB.sizes = { other = { 500, 400 } }
	w.point = nil
	out = capture(function()
		SlashCmdList.KROOLWORLDFOREVER("reset")
	end)
	check("/kw reset puts a dragged window back in the middle", w.point, "CENTER")
	check("...forgets where windows were dragged", next(KroolWorldForeverDB.positions), nil)
	check("...and their sizes", next(KroolWorldForeverDB.sizes), nil)
	check("...and says so", has(out, "back in the middle"), true)
	capture(SettingsButtons["Reset Windows"].onClick)
	check("the settings page's Reset Windows does the same", next(KroolWorldForeverDB.positions), nil)
end

-- Launchers: LibDataBroker and LibDBIcon when another addon has loaded them (LibStub).
do
	local objects, registered, shown = {}, {}, {}
	local LDB = {
		NewDataObject = function(_, name, obj)
			objects[name] = obj
			return obj
		end,
		GetDataObjectByName = function(_, name)
			return objects[name]
		end,
	}
	local DBI = {
		IsRegistered = function(_, name)
			return registered[name] ~= nil
		end,
		Register = function(_, name, _, db)
			registered[name] = db
		end,
		Show = function(_, name)
			shown[name] = true
		end,
		Hide = function(_, name)
			shown[name] = false
		end,
	}
	LibStub = setmetatable({}, {
		__call = function(_, name)
			if name == "LibDataBroker-1.1" then
				return LDB
			elseif name == "LibDBIcon-1.0" then
				return DBI
			end
		end,
	})
	root.StartLaunchers()
	local obj = objects.KroolWorldForever
	check("a LibDataBroker launcher is made", type(obj), "table")
	check("...of the launcher type", obj and obj.type, "launcher")
	check("no minimap button until it is turned on", registered.KroolWorldForever, nil)
	root.SetGeneral("minimap", true)
	check("turned on: the button is registered", type(registered.KroolWorldForever), "table")
	check("...and shown", shown.KroolWorldForever, true)
	root.SetGeneral("minimap", false)
	check("turned off: hidden", shown.KroolWorldForever, false)
	check("...and LibDBIcon's saved data says so", KroolWorldForeverDB.general.minimapIcon.hide, true)
	local opened, realOpen = 0, root.OpenHub
	root.OpenHub = function()
		opened = opened + 1
	end
	obj.OnClick(nil, "LeftButton")
	check("clicking the launcher opens the hub", opened, 1)
	root.OpenHub = realOpen

	-- Loot Browser's own launcher (0.55.0): on by default, at its own place, opening its window.
	local LB = root.features.lootbrowser
	local lbName = "KroolWorldForever_lootbrowser"
	local lbObj = objects[lbName]
	check("Loot Browser has its own broker launcher", type(lbObj), "table")
	check("...labeled with its title", lbObj and lbObj.label, "Loot Browser")
	check("...with its icon", lbObj and lbObj.icon, LB.icon)
	check("its minimap button is on by default", LB.db.minimap, true)
	check("...registered with LibDBIcon", type(registered[lbName]), "table")
	check("...and shown", shown[lbName], true)
	check("...at its own place, clear of the hub's", LB.db.minimapIcon.minimapPos, 200)
	local lbOpened, lbRealOpen = 0, LB.OnOpen
	LB.OnOpen = function()
		lbOpened = lbOpened + 1
	end
	local settingsFor, realSettings = nil, root.OpenSettings
	root.OpenSettings = function(F)
		settingsFor = F
	end
	lbObj.OnClick(nil, "LeftButton")
	check("clicking it opens the Loot Browser", lbOpened, 1)
	lbObj.OnClick(nil, "RightButton")
	check("right-clicking it opens Loot Browser's settings", settingsFor, LB)
	settingsFor = nil
	obj.OnClick(nil, "RightButton")
	check("the hub's right-click opens the top settings", settingsFor, nil)
	root.SetOption(LB, "minimap", false)
	check("Minimap Button off: hidden", shown[lbName], false)
	check("...and saved so", LB.db.minimapIcon.hide, true)
	root.SetOption(LB, "minimap", true)
	check("on again: shown", shown[lbName], true)
	root.SetEnabled(LB, false)
	check("Loot Browser turned off: its button goes too", shown[lbName], false)
	lbObj.OnClick(nil, "LeftButton")
	check("...and a click on its launcher opens its settings instead", settingsFor, LB)
	root.SetEnabled(LB, true)
	check("turned on again: back", shown[lbName], true)
	check("the hub's button stays as it was (off)", shown.KroolWorldForever, false)

	-- Where a button sits on the rim: a circle, or a square minimap's sides.
	local x, y = root.MinimapButtonOffset(225, 75, 75)
	check("round, 225 degrees: lower left on the circle", ("%.1f,%.1f"):format(x, y), "-53.0,-53.0")
	GetMinimapShape = function()
		return "SQUARE"
	end
	x, y = root.MinimapButtonOffset(225, 75, 75)
	check("square: in the corner", ("%.1f,%.1f"):format(x, y), "-75.0,-75.0")
	x, y = root.MinimapButtonOffset(200, 75, 75)
	check("square, 200 degrees: on the left side", ("%.1f,%.1f"):format(x, y), "-75.0,-27.3")
	GetMinimapShape = function()
		return "CORNER-TOPRIGHT"
	end
	x, y = root.MinimapButtonOffset(45, 75, 75)
	check("only the upper right round: on the circle there", ("%.1f,%.1f"):format(x, y), "53.0,53.0")
	x, y = root.MinimapButtonOffset(225, 75, 75)
	check("...and square below left", ("%.1f,%.1f"):format(x, y), "-75.0,-75.0")
	GetMinimapShape = function()
		return "SHAPE-NOBODY-KNOWS"
	end
	x, y = root.MinimapButtonOffset(225, 75, 75)
	check("an unknown shape reads as round", ("%.1f,%.1f"):format(x, y), "-53.0,-53.0")
	GetMinimapShape = nil

	-- Without LibDBIcon: the addon's own button, on the minimap.
	LibStub = nil
	out = capture(function()
		root.SetGeneral("minimap", true)
	end)
	check("no minimap frame: no button, and it says so", has(out, "no minimap"), true)
	root.SetGeneral("minimap", false)
	Minimap = CreateFrame("Frame", "Minimap")
	function Minimap:GetWidth()
		return 140
	end
	function Minimap:GetHeight()
		return 140
	end
	function Minimap:GetCenter()
		return 500, 400
	end
	function Minimap:GetEffectiveScale()
		return 2
	end
	root.SetOption(LB, "minimap", false)
	root.SetOption(LB, "minimap", true)
	local b = root._LauncherButton("lootbrowser")
	check("its own button is made", type(b), "table")
	check("...named for this copy", b and b:GetName(), "KroolWorldForeverMinimapButtonlootbrowser")
	check("...shown", b and b:IsShown(), true)
	root.SetGeneral("minimap", true)
	local hb = root._LauncherButton("hub")
	check("the hub's own button too", hb and hb:GetName(), "KroolWorldForeverMinimapButton")
	check("...a different frame", hb ~= b, true)
	opened = 0
	root.OpenHub = function()
		opened = opened + 1
	end
	hb.scripts.OnClick(hb, "LeftButton")
	check("clicking the own hub button opens the hub", opened, 1)
	root.OpenHub = realOpen
	lbOpened = 0
	b.scripts.OnClick(b, "LeftButton")
	check("clicking the own Loot Browser button opens it", lbOpened, 1)
	-- Dragging: the cursor straight above the minimap's center puts the button at 90 degrees.
	GetCursorPosition = function()
		return 1000, 1000 -- (500, 500) at scale 2: 100 above the center
	end
	b.scripts.OnDragStart(b)
	check("a drag follows the cursor", type(b.scripts.OnUpdate), "function")
	b.scripts.OnUpdate(b)
	check("...and keeps the angle", LB.db.minimapIcon.minimapPos, 90)
	b.scripts.OnDragStop(b)
	check("the drag ends", b.scripts.OnUpdate, nil)
	b.scripts.OnDragStart(b)
	b.scripts.OnHide(b)
	check("hidden mid-drag: it stops following the cursor", b.scripts.OnUpdate, nil)
	root.SetOption(LB, "minimap", false)
	check("Minimap Button off: the own button hides", b:IsShown(), false)
	root.SetOption(LB, "minimap", true)
	check("on again: shown", b:IsShown(), true)
	root.SetGeneral("minimap", false)
	check("the hub's own button hides with its switch", hb:IsShown(), false)
	root.OpenSettings = realSettings
	LB.OnOpen = lbRealOpen
	GetCursorPosition = nil
	Minimap = nil
end

-- ---------------------------------------------------------------- feedback window

do
	check("no feedback window before it is asked for", root.FeedbackFrame(), nil)
	check("the hub has a Send Feedback button", type(hub.feedback), "table")
	hub.feedback.scripts.OnClick(hub.feedback)
	local fb = root.FeedbackFrame()
	check("the button opens the feedback window", type(fb) == "table" and fb:IsShown(), true)
	check("Escape closes it (it is a special frame)", tostring(UISpecialFrames[#UISpecialFrames]):find("Feedback", 1, true) ~= nil, true)
	check("the link preselects this addon", root.FEEDBACK_URL, "https://krool.github.io/feedback.html?for=kw-forever")
	check("the hint says to copy", fb.hint.text, "Press Ctrl+C to copy")
	-- a stand-in edit box that records what the handlers do to it
	local typed = { text = "changed", set = nil, highlighted = 0 }
	function typed:GetText()
		return self.text
	end
	function typed:SetText(t)
		self.text = t
		self.set = t
	end
	function typed:HighlightText()
		self.highlighted = self.highlighted + 1
	end
	fb.box.scripts.OnTextChanged(typed)
	check("typing in the box puts the link back", typed.text, root.FEEDBACK_URL)
	check("...and keeps it selected", typed.highlighted, 1)
	local before = typed.highlighted
	fb.box.scripts.OnTextChanged(typed)
	check("the link itself is left as it is", typed.set, root.FEEDBACK_URL)
	check("...still selected", typed.highlighted, before + 1)
	fb.box.scripts.OnEscapePressed(fb.box)
	check("Escape in the box closes the window", fb:IsShown(), false)
	capture(function()
		SlashCmdList.KROOLWORLDFOREVER("feedback")
	end)
	check("/kw feedback opens it again", fb:IsShown(), true)
	capture(function()
		SlashCmdList.KROOLWORLDFOREVER("feedback")
	end)
	check("/kw feedback again closes it", fb:IsShown(), false)
end

-- Search folds case in the client's language (root.Lower, 0.58.1).
check("lower: ASCII", __ns.Lower("Linen Cloth"), "linen cloth")
check("lower: German", __ns.Lower("ÄPFEL Öl Über"), "äpfel öl über")
check("lower: French and Spanish", __ns.Lower("ÉPÉE Œil ÑANDÚ"), "épée œil ñandú")
check("lower: the multiplication sign stays", __ns.Lower("2×"), "2×")
check("lower: Russian", __ns.Lower("ЛЬНЯНОЙ ЁЖ Яблоко"), "льняной ёж яблоко")
check("lower: Korean and small letters stay", __ns.Lower("리넨 äö ß"), "리넨 äö ß")
check("lower: nil", __ns.Lower(nil), "")

realPrint(("%d checks, %d failed"):format(count, failures))
if failures > 0 then
	error(failures .. " check(s) failed")
end
