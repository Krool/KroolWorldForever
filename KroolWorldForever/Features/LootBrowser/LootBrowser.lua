-- Loot Browser (owner, 2026-12-08: "can we just rebuild atlas?"): every dungeon and raid, its bosses
-- in order, its rares and its trash, and what each drops with the chance per kill. Its own window
-- (/kwloot, the hub card) and the hub's search: an item, a boss or a dungeon by name.
--
-- Data.lua is generated (tools/lootbrowser-data/gen-data.js): the instances Forever's dungeon finder
-- lists, with cmangos classic-db's bosses, loot and chances. Forever may have changed a drop, and the
-- dungeons it added have no loot here yet (Data.newer lists them). Read only: nothing here loots,
-- buys or changes anything.

local _, root = ...
local ns = root.Feature("lootbrowser")

ns.title = "Loot Browser"
ns.description = "Every dungeon and raid, its bosses in order, its rares and its trash, and what each drops "
	.. "with the chance per kill. Open it from the hub or with /kwloot; the hub's search finds an item, a boss "
	.. "or a dungeon by name. Hover an item for its tooltip, shift-click to link it, ctrl-click to try it on. "
	.. "The drops and chances are classic data (cmangos): Forever may have changed some, and the dungeons "
	.. "Forever added are not in it yet."
ns.icon = 134344 -- the lockboxes' icon (Item.csv IconFileDataID of Ornate Bronze Lockbox, build 1.60.1.71309)
ns.blurb = "Boss loot for every dungeon and raid"
ns.slash = { "/kwloot", "/lootbrowser" }
ns.searchWhat = "boss loot"

-- Item quality colors (Blizzard's ITEM_QUALITY_COLORS), so a name is colored before the item loads.
local QUALITY = { [0] = "9d9d9d", "ffffff", "1eff00", "0070dd", "a335ee", "ff8000", "e6cc80", "00ccff" }
local DIM = "|cffaaaaaa"

local function D()
	return ns.Data or { instances = {}, items = {}, newer = {} }
end

-- ---------------------------------------------------------------- data

-- name, quality of an item from the data ("" and 1 when it is not there).
function ns.Item(id)
	local s = D().items[id]
	if type(s) ~= "string" then
		return "", 1
	end
	return s:sub(2), tonumber(s:sub(1, 1)) or 1
end

function ns.Colored(id)
	local name, q = ns.Item(id)
	if name == "" then
		name = "Item " .. tostring(id)
	end
	return "|cff" .. (QUALITY[q] or QUALITY[1]) .. name .. "|r"
end

-- "12%", "0.4%": a chance in percent, as the data has it.
function ns.Chance(pct)
	if type(pct) ~= "number" then
		return ""
	end
	if pct >= 10 then
		return ("%d%%"):format(math.floor(pct + 0.5))
	end
	return (("%.2f"):format(pct):gsub("0+$", ""):gsub("%.$", "")) .. "%"
end

-- The instances in the order the window lists them: dungeons by level, then raids by level.
local sorted
function ns.Instances()
	if sorted then
		return sorted
	end
	sorted = {}
	for _, inst in ipairs(D().instances) do
		sorted[#sorted + 1] = inst
	end
	table.sort(sorted, function(a, b)
		if (a.raid or false) ~= (b.raid or false) then
			return not a.raid
		end
		if a.min ~= b.min then
			return a.min < b.min
		end
		return a.name < b.name
	end)
	return sorted
end

function ns.Instance(map)
	for _, inst in ipairs(D().instances) do
		if inst.map == map then
			return inst
		end
	end
end

-- A source's drops: { { id, pct }, ... }, parsed once.
local parsed = {}
function ns.Loot(src)
	if not src then
		return {}
	end
	if parsed[src] then
		return parsed[src]
	end
	local list = {}
	for id, pct in tostring(src.loot or ""):gmatch("(%d+):([%d%.]+)") do
		list[#list + 1] = { id = tonumber(id), pct = tonumber(pct) }
	end
	parsed[src] = list
	return list
end

function ns.Levels(inst)
	if not inst or not inst.min or inst.min <= 0 then
		return ""
	end
	if inst.max and inst.max > inst.min then
		return ("%d-%d"):format(inst.min, inst.max)
	end
	return tostring(inst.min)
end

-- item -> { { inst, n (the source's index), pct }, ... }, built on the first search.
local drops
function ns.Drops(id)
	if not drops then
		drops = {}
		for _, inst in ipairs(D().instances) do
			for n, src in ipairs(inst.list or {}) do
				for _, e in ipairs(ns.Loot(src)) do
					drops[e.id] = drops[e.id] or {}
					table.insert(drops[e.id], { inst = inst, n = n, pct = e.pct })
				end
			end
		end
		for _, list in pairs(drops) do
			table.sort(list, function(a, b)
				return a.pct > b.pct
			end)
		end
	end
	return drops[id] or {}
end

function ns.SourceName(inst, src)
	if src.kind == "trash" then
		return "Trash in " .. inst.name
	end
	return src.name
end

-- ---------------------------------------------------------------- search (Core/Search.lua)

local function Matches(text, words)
	text = text:lower()
	for _, w in ipairs(words) do
		if not text:find(w, 1, true) then
			return false
		end
	end
	return true
end

local function Icon(id)
	if C_Item and C_Item.GetItemIconByID then
		local ok, file = pcall(C_Item.GetItemIconByID, id)
		if ok and (type(file) == "number" or type(file) == "string") then
			return file
		end
	end
	return "Interface\\Icons\\INV_Misc_QuestionMark"
end
ns.ItemIconFile = Icon

local function ItemEntry(id, right)
	local name = ns.Item(id)
	return { key = "i:" .. id, name = name, text = ns.Colored(id), right = right, icon = Icon(id), item = id }
end

local function SourceEntry(inst, n, right)
	local src = inst.list[n]
	return {
		key = "b:" .. inst.map .. ":" .. n,
		name = ns.SourceName(inst, src),
		text = ns.SourceName(inst, src) .. (src.kind == "rare" and (" " .. DIM .. "(rare)|r") or ""),
		right = right,
		icon = ns.icon,
		tip = { ns.SourceName(inst, src), { inst.name } },
	}
end

local function InstanceEntry(inst)
	return {
		key = "m:" .. inst.map,
		name = inst.name,
		text = inst.name,
		right = DIM .. (inst.raid and "Raid" or "Dungeon") .. " " .. ns.Levels(inst) .. "|r",
		icon = ns.icon,
		tip = { inst.name, { ("%d bosses and rares with loot"):format(#(inst.list or {})) } },
	}
end

function ns.Search(words)
	local out = {}
	for _, inst in ipairs(ns.Instances()) do
		if Matches(inst.name, words) then
			out[#out + 1] = InstanceEntry(inst)
		end
		for n, src in ipairs(inst.list or {}) do
			if src.kind ~= "trash" and Matches(src.name, words) then
				out[#out + 1] = SourceEntry(inst, n, DIM .. inst.name .. "|r")
			end
		end
	end
	local found = {}
	for id, s in pairs(D().items) do
		if type(s) == "string" and Matches(s:sub(2), words) then
			found[#found + 1] = id
		end
	end
	table.sort(found, function(a, b)
		return ns.Item(a) < ns.Item(b)
	end)
	for _, id in ipairs(found) do
		local where = ns.Drops(id)[1]
		local right = where and (DIM .. ns.SourceName(where.inst, where.inst.list[where.n]) .. "|r") or ""
		if #ns.Drops(id) > 1 then
			right = right .. DIM .. (" +%d|r"):format(#ns.Drops(id) - 1)
		end
		out[#out + 1] = ItemEntry(id, right)
	end
	return out
end

local NOTE = "Classic drop data: Forever may have changed some drops."

function ns.SearchPage(key)
	local kind, a, b = tostring(key):match("^(%a):(%d+):?(%d*)$")
	a, b = tonumber(a), tonumber(b)
	if kind == "m" then
		local inst = ns.Instance(a)
		if not inst then
			return nil
		end
		local rows = {}
		local last
		for n, src in ipairs(inst.list or {}) do
			local head = src.kind == "boss" and "Bosses" or src.kind == "rare" and "Rares" or "Trash"
			if head ~= last then
				rows[#rows + 1] = { header = head }
				last = head
			end
			rows[#rows + 1] = SourceEntry(inst, n, DIM .. ("%d items|r"):format(#ns.Loot(src)))
		end
		rows[#rows + 1] = { note = NOTE }
		return { title = inst.name .. " " .. DIM .. ns.Levels(inst) .. "|r", icon = ns.icon, rows = rows }
	elseif kind == "b" then
		local inst = ns.Instance(a)
		local src = inst and inst.list and inst.list[b]
		if not src then
			return nil
		end
		local rows = {}
		for _, e in ipairs(ns.Loot(src)) do
			rows[#rows + 1] = ItemEntry(e.id, ns.Chance(e.pct))
		end
		rows[#rows + 1] = { note = NOTE }
		return { title = ns.SourceName(inst, src) .. DIM .. ", " .. inst.name .. "|r", icon = ns.icon, rows = rows }
	elseif kind == "i" then
		local rows = {}
		for _, w in ipairs(ns.Drops(a)) do
			rows[#rows + 1] = SourceEntry(w.inst, w.n, ns.Chance(w.pct) .. DIM .. ", " .. w.inst.name .. "|r")
		end
		if #rows == 0 then
			return nil
		end
		rows[#rows + 1] = { note = NOTE }
		return { title = ns.Colored(a), icon = Icon(a), item = a, rows = rows }
	end
	return nil
end

-- ---------------------------------------------------------------- feature

function ns.OnSlash(msg)
	msg = strtrim(tostring(msg or ""))
	if msg == "" then
		ns.OnOpen()
	else
		root.OpenSearch(msg)
	end
end

function ns.HubStatus()
	return ("%d dungeons and raids"):format(#D().instances)
end

function ns.OnDisable()
	if ns.CloseWindow then
		ns.CloseWindow()
	end
end
