-- KW Map Icons and the two standalones it carries (KW Dungeon Entrances, KW Boats And Zeppelins) in
-- ONE Lua state, without the bundle: the two yield to KW Map Icons (manifest yieldTo) and say so,
-- and KW Map Icons runs with both as its parts. Globals set by run.js: __addons (list of { folder,
-- dir, files }, KW Map Icons last).

local failures, count = 0, 0
local realPrint = print
local function check(label, got, want)
	count = count + 1
	if got ~= want then
		failures = failures + 1
		realPrint("FAIL: [yieldTo] " .. label .. " (got " .. tostring(got) .. ", want " .. tostring(want) .. ")")
	else
		realPrint("ok:   [yieldTo] " .. label)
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
local function countLines(lines, needle)
	local n = 0
	for _, l in ipairs(lines) do
		if l:find(needle, 1, true) then
			n = n + 1
		end
	end
	return n
end

local by = {}
for _, a in ipairs(__addons) do
	a.ns = {}
	for _, f in ipairs(a.files) do
		local chunk, err = load(__readfile(a.dir .. "/" .. f), "@" .. a.folder .. "/" .. f, "t")
		if not chunk then
			error(err)
		end
		chunk(a.folder, a.ns)
	end
	FireEvent("ADDON_LOADED", a.folder)
	LoadedAddons[a.folder] = true
	by[a.folder] = a
end

local lines = capture(function()
	FireEvent("PLAYER_LOGIN")
end)

local map = by.KW_MapIcons.ns
check("KW Map Icons runs", map.yielded, nil)
check("KW Map Icons: Map Icons on", map.features.mapicons.enabled, true)
check("KW Map Icons: its dungeons on", map.features.entrances.enabled, true)
check("KW Map Icons: its boats on", map.features.transports.enabled, true)
check("KW Map Icons: one settings page", #Cats, 1)
check("KW Map Icons: the page is its own", Cats[1], "KW Map Icons")
check("KW Map Icons: /kwmap", rawget(_G, "SLASH_KW_MAPICONS1"), "/kwmap")
check("KW Map Icons: /kwe stays", rawget(_G, "SLASH_KW_MAPICONS_ENTRANCES1"), "/kwe")
check("KW Map Icons: /kwb stays", rawget(_G, "SLASH_KW_MAPICONS_TRANSPORTS1"), "/kwb")
for _, folder in ipairs({ "KW_DungeonEntrances", "KW_BoatsAndZeppelins" }) do
	local root = by[folder].ns
	check(folder .. " yields to KW Map Icons", root.yielded, true)
	check(folder .. " created no saved variables", rawget(_G, root.ID.db), nil)
	check(folder .. " says why once", countLines(lines, root.ID.title .. "|r is off: KW Map Icons already includes it"), 1)
end

realPrint(("%d checks, %d failed"):format(count, failures))
if failures > 0 then
	error(failures .. " check(s) failed")
end
