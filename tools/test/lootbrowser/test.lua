-- Loot Browser behavior checks. Runs after stubs.lua and the whole bundle.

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
	return out
end
local function find(list, key)
	for _, e in ipairs(list or {}) do
		if e.key == key then
			return e
		end
	end
end
local function plain(s)
	return (tostring(s):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""))
end

local root = __ns
local ns = root.features.lootbrowser

-- ---------------------------------------------------------------- lifecycle
FireEvent("ADDON_LOADED", "KroolWorldForever")
check("feature slice created", type(KroolWorldForeverDB.features.lootbrowser), "table")
capture(function()
	FireEvent("PLAYER_LOGIN")
end)
check("enabled after login", ns.enabled, true)
check("slash registered", type(SlashCmdList.KROOLWORLDFOREVER_LOOTBROWSER), "function")
check("/kwloot alias", SLASH_KROOLWORLDFOREVER_LOOTBROWSER1, "/kwloot")

-- ---------------------------------------------------------------- shipped data sentinels
do
	local D = ns.Data
	check("Data.lua loaded", type(D), "table")
	check("data names its build", D.build:match("^%d+%.%d+%.%d+%.%d+$") ~= nil, true)
	check("20+ dungeons and raids", #D.instances >= 20, true)
	check("Forever's added dungeons listed", #D.newer >= 5, true)
	local dm = ns.Instance(36)
	check("Deadmines present", dm and dm.name, "Deadmines")
	check("Deadmines levels", ns.Levels(dm), "17-26")
	check("Deadmines first boss is Rhahk'zor", dm.list[1].name, "Rhahk'zor")
	check("Deadmines last boss is Edwin VanCleef", dm.list[7].name, "Edwin VanCleef")
	local smite = dm.list[4]
	check("Mr. Smite is the 4th", smite.name, "Mr. Smite")
	local hammer
	for _, e in ipairs(ns.Loot(smite)) do
		if e.id == 7230 then
			hammer = e
		end
	end
	check("Mr. Smite drops Smite's Mighty Hammer", hammer ~= nil, true)
	check("at 20% a kill", hammer and hammer.pct, 20)
	check("its name and quality come with the data", select(1, ns.Item(7230)), "Smite's Mighty Hammer")
	check("rare quality, from classic-db (the client table lacks it)", select(2, ns.Item(7230)), 3)
	check("colored blue", ns.Colored(7230), "|cff0070ddSmite's Mighty Hammer|r")
	local mc = ns.Instance(409)
	check("Molten Core is a raid", mc and mc.raid, true)
	local rag
	for _, s in ipairs(mc.list) do
		if s.name == "Ragnaros" then
			rag = s
		end
	end
	check("Ragnaros has loot", rag ~= nil and #ns.Loot(rag) > 5, true)
	local trash = dm.list[#dm.list]
	check("trash comes last", trash.kind, "trash")
	check("trash named for the instance", ns.SourceName(dm, trash), "Trash in Deadmines")
end

-- ---------------------------------------------------------------- helpers
check("chance over 10", ns.Chance(20), "20%")
check("chance under 10", ns.Chance(5.5), "5.5%")
check("small chance", ns.Chance(0.04), "0.04%")
check("whole chance under 10", ns.Chance(3), "3%")
do
	local list = ns.Instances()
	local sawRaid, order = false, true
	for _, i in ipairs(list) do
		if i.raid then
			sawRaid = true
		elseif sawRaid then
			order = false
		end
	end
	check("dungeons before raids", order and sawRaid, true)
	check("lowest dungeon first", list[1].min <= list[2].min, true)
end

-- ---------------------------------------------------------------- search
do
	local found = ns.Search({ "smite" })
	check("boss found by name", find(found, "b:36:4") ~= nil, true)
	check("item found by name", find(found, "i:7230") ~= nil, true)
	check("item row says where", plain(find(found, "i:7230").right), "Mr. Smite")
	check("instance found by name", find(ns.Search({ "deadmines" }), "m:36") ~= nil, true)
	check("words all count", #ns.Search({ "smite", "nothingsuch" }), 0)

	local page = ns.SearchPage("i:7230")
	check("item page", page and plain(page.title), "Smite's Mighty Hammer")
	check("item page lists the boss", find(page.rows, "b:36:4") ~= nil, true)
	check("with its chance and instance", plain(find(page.rows, "b:36:4").right), "20%, Deadmines")

	page = ns.SearchPage("b:36:4")
	check("boss page", page and plain(page.title), "Mr. Smite, Deadmines")
	check("boss page lists the hammer at 20%", find(page.rows, "i:7230") and find(page.rows, "i:7230").right, "20%")
	check("boss page notes the data", page.rows[#page.rows].note ~= nil, true)

	page = ns.SearchPage("m:36")
	check("instance page", page and plain(page.title), "Deadmines 17-26")
	check("instance page starts with bosses", page.rows[1].header, "Bosses")
	check("instance page lists Mr. Smite", find(page.rows, "b:36:4") ~= nil, true)
	check("unknown page", ns.SearchPage("b:1:1"), nil)
end

-- ---------------------------------------------------------------- window
do
	capture(function()
		SlashCmdList.KROOLWORLDFOREVER_LOOTBROWSER("")
	end)
	local f = ns.WindowFrame()
	check("window opens", f and f:IsShown(), true)
	local function rowWith(pane, text)
		for _, r in ipairs(pane.rows) do
			if r.shown and plain(r.text.text) == text then
				return r
			end
		end
	end
	check("instances listed", rowWith(f.left, "Deadmines") ~= nil, true)
	check("Forever's added dungeons listed, without loot", rowWith(f.left, ns.Data.newer[1]) ~= nil, true)
	rowWith(f.left, "Deadmines").scripts.OnClick(rowWith(f.left, "Deadmines"), "LeftButton")
	check("choosing an instance remembers it", ns.db.map, 36)
	check("its bosses listed", rowWith(f.mid, "Mr. Smite") ~= nil, true)
	local smite = rowWith(f.mid, "Mr. Smite")
	smite.scripts.OnClick(smite, "LeftButton")
	check("choosing a boss remembers it", ns.db.src, 4)
	local hammer = rowWith(f.right, "Smite's Mighty Hammer")
	check("its loot listed", hammer ~= nil, true)
	check("with the chance", hammer and hammer.right.text, "20%")
	hammer.scripts.OnEnter(hammer)
	check("hover shows the item's tooltip", TooltipLog[#TooltipLog], "item:7230")
	ItemCache[7230] = { name = "Smite's Mighty Hammer", quality = 2 }
	hammer.scripts.OnClick(hammer, "LeftButton")
	check("a click goes to the game's modified click", ModifiedClicks[#ModifiedClicks], "link")
	check("Deadmines row selected", rowWith(f.left, "Deadmines").sel.shown, true)
	check("other rows not selected", rowWith(f.left, "Molten Core").sel.shown, false)

	capture(function()
		SlashCmdList.KROOLWORLDFOREVER("lootbrowser off")
	end)
	check("/kw lootbrowser off", ns.enabled, false)
	check("off closes the window", f:IsShown(), false)
	local out = capture(function()
		SlashCmdList.KROOLWORLDFOREVER_LOOTBROWSER("")
	end)
	check("off: its command only says so", f:IsShown(), false)
	capture(function()
		SlashCmdList.KROOLWORLDFOREVER("lootbrowser on")
	end)
	check("/kw lootbrowser on", ns.enabled, true)
end

realPrint(("%d checks, %d failed"):format(count, failures))
if failures > 0 then
	error(failures .. " Loot Browser check(s) failed")
end
