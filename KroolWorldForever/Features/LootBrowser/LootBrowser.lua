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
	.. "with the chance per kill. /kwloot opens it; search finds an item, a boss or a dungeon by name. "
	.. "Hover an item for its tooltip, shift-click to link it, ctrl-click to try it on. "
	.. "The drops and chances are Classic drop data: Forever may have changed some, and the dungeons "
	.. "Forever added are not in it yet."
ns.icon = 134344 -- the lockboxes' icon (Item.csv IconFileDataID of Ornate Bronze Lockbox, build 1.60.1.71309)
ns.blurb = "Boss loot for every dungeon and raid"
ns.slash = { "/kwloot", "/lootbrowser" }
ns.searchWhat = "dungeons, bosses and their loot"
ns.options = {
	{
		key = "trash",
		type = "toggle",
		label = "Show Trash Drops",
		tooltip = "List what the ordinary creatures of each dungeon and raid drop, at the best chance of any one of them, under the bosses.",
		default = true,
	},
	{
		key = "minChance",
		type = "choice",
		label = "Hide Rare Extras",
		tooltip = "Leave out drops below this chance per kill from the window's lists. Off lists every drop, down to the 0.05% ones.",
		default = "0",
		choices = {
			{ value = "0", label = "Off" },
			{ value = "1", label = "Under 1%" },
			{ value = "5", label = "Under 5%" },
		},
	},
}

-- Item quality colors (Blizzard's ITEM_QUALITY_COLORS), so a name is colored before the item loads.
local QUALITY = { [0] = "9d9d9d", "ffffff", "1eff00", "0070dd", "a335ee", "ff8000", "e6cc80", "00ccff" }
local DIM = "|cffaaaaaa"
local GOLD = "|cffffd100"
local ICON_INSTANCE = "Interface\\Icons\\INV_Misc_Map_01"
local ICON_BOSS = "Interface\\Icons\\INV_Misc_Bone_HumanSkull_01" -- Kill Value's creature icon
ns.ICON_INSTANCE, ns.ICON_BOSS = ICON_INSTANCE, ICON_BOSS
ns.NOTE = "Classic drop data: Forever may have changed some drops."
ns.EXTRAS = "Rare Extras" -- the header over drops under 1%
local OWN_MIN = 1 -- a boss's own drops: this chance or more

local function D()
	return ns.Data or { instances = {}, items = {}, newer = {} }
end

local function Plural(n, one, many)
	return ("%d %s"):format(n, n == 1 and one or many)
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

-- The same, in gold (Kill Value's pages color its chances so).
function ns.GoldChance(pct)
	return GOLD .. ns.Chance(pct) .. "|r"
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

-- The drops the window lists: Hide Rare Extras applied.
function ns.WindowLoot(src)
	local all = ns.Loot(src)
	local min = tonumber(ns.db and ns.db.minChance) or 0
	if min <= 0 then
		return all
	end
	local out = {}
	for _, e in ipairs(all) do
		if e.pct >= min then
			out[#out + 1] = e
		end
	end
	return out
end

-- A boss's own drops (1% or more, best quality then likeliest) and its rare extras (likeliest first).
function ns.Split(list)
	local own, extra = {}, {}
	for _, e in ipairs(list) do
		local t = e.pct >= OWN_MIN and own or extra
		t[#t + 1] = e
	end
	table.sort(own, function(a, b)
		local _, qa = ns.Item(a.id)
		local _, qb = ns.Item(b.id)
		if qa ~= qb then
			return qa > qb
		end
		if a.pct ~= b.pct then
			return a.pct > b.pct
		end
		return a.id < b.id
	end)
	table.sort(extra, function(a, b)
		if a.pct ~= b.pct then
			return a.pct > b.pct
		end
		return a.id < b.id
	end)
	return own, extra
end

-- "17-26", or "55+" for a dungeon with no top level (the data has max 0).
function ns.Levels(inst)
	if not inst or not inst.min or inst.min <= 0 then
		return ""
	end
	if inst.max == 0 then
		return tostring(inst.min) .. "+"
	end
	if inst.max and inst.max > inst.min then
		return ("%d-%d"):format(inst.min, inst.max)
	end
	return tostring(inst.min)
end

-- Bosses and rares of an instance (the trash entry is neither).
function ns.Counts(inst)
	local bosses, rares = 0, 0
	for _, s in ipairs(inst.list or {}) do
		if s.kind == "boss" then
			bosses = bosses + 1
		elseif s.kind == "rare" then
			rares = rares + 1
		end
	end
	return bosses, rares
end

-- The instance's tooltip lines: Dungeon or Raid with its levels, and how many bosses (rares too).
function ns.InstanceLines(inst)
	local bosses, rares = ns.Counts(inst)
	local kind = inst.raid and "Raid" or "Dungeon"
	local lv = ns.Levels(inst)
	local line = bosses == 1 and "1 boss" or ("%d bosses"):format(bosses)
	if rares > 0 then
		line = line .. ", " .. Plural(rares, "rare", "rares")
	end
	return { lv ~= "" and (kind .. ", levels " .. lv) or kind, line }
end

-- The instance's list in the order shown: { head = text } or { n = list index, src, no = boss number }.
-- Bosses sit under their wing when the data names one, else under "Bosses"; rares under "Rares"; the
-- trash entry, when wanted, comes last under whatever section ended the list, with no header of its own.
function ns.Sections(inst, trash)
	local out, section, no = {}, nil, 0
	for n, s in ipairs(inst.list or {}) do
		if s.kind ~= "trash" then
			local head = s.kind == "rare" and "Rares" or s.wing or "Bosses"
			if head ~= section then
				out[#out + 1] = { head = head }
				section = head
			end
			if s.kind == "boss" then
				no = no + 1
			end
			out[#out + 1] = { n = n, src = s, no = s.kind == "boss" and no or nil }
		elseif trash then
			out[#out + 1] = { n = n, src = s }
		end
	end
	return out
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

-- A source's name where its instance is shown beside it.
local function ShortName(src)
	return src.kind == "trash" and "Trash Drops" or src.name
end

-- Which entry of inst.list a saved choice (npc id, or name for a chest and the trash) points at.
function ns.SourceIndex(inst, npc, name)
	for n, s in ipairs(inst and inst.list or {}) do
		if (type(npc) == "number" and npc > 0 and s.npc == npc) or ((not npc or npc == 0) and name and s.npc == 0 and s.name == name) then
			return n
		end
	end
	return 1
end

-- Saves the choice the window opens on: an instance and one of its entries (the first by default).
function ns.Select(inst, n)
	local src = inst and inst.list and inst.list[n or 1]
	if not (inst and ns.db) then
		return
	end
	ns.db.map = inst.map
	ns.db.npc = src and src.npc or 0
	ns.db.name = src and src.name or nil
end

-- ---------------------------------------------------------------- where the player is

local function Secret(v)
	return issecretvalue ~= nil and issecretvalue(v) and true or false
end

-- The instance the player stands in, when the data has it.
function ns.Here()
	if type(GetInstanceInfo) ~= "function" then
		return nil
	end
	local ok, _, _, _, _, _, _, _, id = pcall(GetInstanceInfo)
	if not ok or Secret(id) or type(id) ~= "number" then
		return nil
	end
	return ns.Instance(id)
end

-- What a window with no saved choice opens on: where you are, else the first dungeon for your level.
function ns.DefaultInstance()
	local here = ns.Here()
	if here then
		return here
	end
	local ok, level = pcall(UnitLevel, "player")
	level = ok and not Secret(level) and type(level) == "number" and level or 0
	for _, inst in ipairs(ns.Instances()) do
		if not inst.raid and level >= (inst.min or 0) and (inst.max == 0 or level <= (inst.max or inst.min or 0)) then
			return inst
		end
	end
	return ns.Instances()[1]
end

-- ---------------------------------------------------------------- items

-- "Head, Plate" / "One-Hand, Sword": the slot and type of a piece of equipment ("" for anything else).
local slots = {}
function ns.Slot(id)
	if slots[id] then
		return slots[id]
	end
	if not (C_Item and C_Item.GetItemInfoInstant) then
		return ""
	end
	local ok, _, _, sub, loc = pcall(C_Item.GetItemInfoInstant, id)
	if not ok or type(loc) ~= "string" or loc == "" then
		return "" -- not equipment, or not known yet (asked again next time)
	end
	local slot = type(_G[loc]) == "string" and _G[loc] or nil
	if not slot then
		slots[id] = ""
		return ""
	end
	local text = slot
	if type(sub) == "string" and sub ~= "" and sub ~= slot and sub ~= "Miscellaneous" then
		text = slot .. ", " .. sub
	end
	slots[id] = text
	return text
end

-- Whether the player has or wears this item.
function ns.Owned(id)
	if C_Item and C_Item.GetItemCount then
		local ok, n = pcall(C_Item.GetItemCount, id, true)
		if ok and type(n) == "number" and n > 0 then
			return true
		end
	end
	if C_Item and C_Item.IsEquippedItem then
		local ok, worn = pcall(C_Item.IsEquippedItem, id)
		if ok and worn == true then
			return true
		end
	end
	return false
end

-- ---------------------------------------------------------------- finding by name

-- Lowercased names, built on the first search (never per keystroke).
local index
local function Index()
	if index then
		return index
	end
	index = { bosses = {}, items = {} }
	for _, inst in ipairs(ns.Instances()) do
		for n, src in ipairs(inst.list or {}) do
			if src.kind ~= "trash" then
				index.bosses[#index.bosses + 1] = { inst = inst, n = n, low = src.name:lower() }
			end
		end
	end
	for id, s in pairs(D().items) do
		if type(s) == "string" then
			index.items[#index.items + 1] = { id = id, low = s:sub(2):lower() }
		end
	end
	table.sort(index.items, function(a, b)
		if a.low ~= b.low then
			return a.low < b.low
		end
		return a.id < b.id
	end)
	return index
end

local function Matches(text, words)
	for _, w in ipairs(words) do
		if not text:find(w, 1, true) then
			return false
		end
	end
	return true
end

local function Words(text)
	local out = {}
	for w in tostring(text):lower():gmatch("%S+") do
		out[#out + 1] = w
	end
	return out
end

-- Bosses and rares, and items that drop somewhere, whose names hold every word: { {inst, n}, ... },
-- { {id, inst, n, pct (its likeliest source)}, ... }, each capped at max.
function ns.Find(text, max)
	local words = type(text) == "table" and text or Words(text)
	local bosses, items = {}, {}
	if #words == 0 then
		return bosses, items
	end
	local ix = Index()
	for _, b in ipairs(ix.bosses) do
		if #bosses >= (max or 1000) then
			break
		end
		if Matches(b.low, words) then
			bosses[#bosses + 1] = { inst = b.inst, n = b.n }
		end
	end
	for _, it in ipairs(ix.items) do
		if #items >= (max or 1000) then
			break
		end
		if Matches(it.low, words) then
			local where = ns.Drops(it.id)[1]
			if where then
				items[#items + 1] = { id = it.id, inst = where.inst, n = where.n, pct = where.pct }
			end
		end
	end
	return bosses, items
end

-- An instance or boss a /kwloot word names: exact name first, else a substring only one matches.
-- Returns inst, n (nil n: the instance itself).
local function Resolve(text)
	local low = text:lower()
	local exact, part = {}, {}
	for _, inst in ipairs(ns.Instances()) do
		local nm = inst.name:lower()
		if nm == low then
			exact[#exact + 1] = { inst = inst }
		elseif nm:find(low, 1, true) then
			part[#part + 1] = { inst = inst }
		end
		for n, src in ipairs(inst.list or {}) do
			if src.kind ~= "trash" then
				local sn = src.name:lower()
				if sn == low then
					exact[#exact + 1] = { inst = inst, n = n }
				elseif sn:find(low, 1, true) then
					part[#part + 1] = { inst = inst, n = n }
				end
			end
		end
	end
	local pick = #exact == 1 and exact[1] or (#exact == 0 and #part == 1 and part[1]) or nil
	if pick then
		return pick.inst, pick.n
	end
end
ns.Resolve = Resolve

-- ---------------------------------------------------------------- search (Core/Search.lua)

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
	local short = ShortName(src)
	return {
		key = "b:" .. inst.map .. ":" .. n,
		name = short,
		text = short .. (src.kind == "rare" and (" " .. DIM .. "(rare)|r") or ""),
		right = right,
		icon = src.kind == "trash" and ICON_INSTANCE or ICON_BOSS,
		tip = { short, { inst.name } },
	}
end

local function InstanceEntry(inst)
	local lv = ns.Levels(inst)
	return {
		key = "m:" .. inst.map,
		name = inst.name,
		text = inst.name,
		right = DIM .. (inst.raid and "Raid" or "Dungeon") .. (lv ~= "" and (" " .. lv) or "") .. "|r",
		icon = ICON_INSTANCE,
		tip = { inst.name, ns.InstanceLines(inst) },
	}
end

-- Kill Value already lists items by name in the same search, so while it is on this lists only
-- instances and bosses; its item pages still link here.
local function KillValueLists()
	local kv = root.features.killvalue
	return kv ~= nil and kv.enabled and not kv.embedded and true or false
end

function ns.Search(words)
	local out = {}
	local bosses, items = ns.Find(words)
	local byInst = {}
	for _, b in ipairs(bosses) do
		byInst[b.inst] = byInst[b.inst] or {}
		table.insert(byInst[b.inst], b.n)
	end
	for _, inst in ipairs(ns.Instances()) do
		if Matches(inst.name:lower(), words) then
			out[#out + 1] = InstanceEntry(inst)
		end
		for _, n in ipairs(byInst[inst] or {}) do
			out[#out + 1] = SourceEntry(inst, n, DIM .. inst.name .. "|r")
		end
	end
	if KillValueLists() then
		return out
	end
	for _, it in ipairs(items) do
		local list = ns.Drops(it.id)
		local where = list[1]
		local right = DIM .. ns.SourceName(where.inst, where.inst.list[where.n]) .. "|r"
		if #list > 1 then
			right = right .. DIM .. (" +%d|r"):format(#list - 1)
		end
		out[#out + 1] = ItemEntry(it.id, right)
	end
	return out
end

-- The rows for a list of drops: the boss's own, then "Rare Extras" for those under 1%.
local function DropRows(rows, list)
	local own, extra = ns.Split(list)
	for _, e in ipairs(own) do
		rows[#rows + 1] = ItemEntry(e.id, ns.GoldChance(e.pct))
	end
	if #extra > 0 then
		rows[#rows + 1] = { header = ns.EXTRAS }
		for _, e in ipairs(extra) do
			rows[#rows + 1] = ItemEntry(e.id, ns.GoldChance(e.pct))
		end
	end
end

function ns.SearchPage(key)
	local kind, a, b = tostring(key):match("^(%a):(%d+):?(%d*)$")
	a, b = tonumber(a), tonumber(b)
	if kind == "m" then
		local inst = ns.Instance(a)
		if not inst then
			return nil
		end
		local rows = {}
		for _, s in ipairs(ns.Sections(inst, true)) do
			if s.head then
				rows[#rows + 1] = { header = s.head }
			else
				rows[#rows + 1] = SourceEntry(inst, s.n, DIM .. Plural(#ns.Loot(s.src), "item", "items") .. "|r")
			end
		end
		rows[#rows + 1] = { note = ns.NOTE }
		local lv = ns.Levels(inst)
		return { title = inst.name .. (lv ~= "" and (" " .. DIM .. lv .. "|r") or ""), icon = ICON_INSTANCE, rows = rows }
	elseif kind == "b" then
		local inst = ns.Instance(a)
		local src = inst and inst.list and inst.list[b]
		if not src then
			return nil
		end
		local rows = {}
		DropRows(rows, ns.Loot(src))
		rows[#rows + 1] = { note = ns.NOTE }
		return {
			title = (src.kind == "trash" and "Trash" or src.name) .. DIM .. ", " .. inst.name .. "|r",
			icon = src.kind == "trash" and ICON_INSTANCE or ICON_BOSS,
			rows = rows,
		}
	elseif kind == "i" then
		local rows = {}
		for _, w in ipairs(ns.Drops(a)) do
			rows[#rows + 1] = SourceEntry(w.inst, w.n, ns.GoldChance(w.pct) .. DIM .. ", " .. w.inst.name .. "|r")
		end
		if #rows == 0 then
			return nil
		end
		rows[#rows + 1] = { note = ns.NOTE }
		return { title = ns.Colored(a), icon = Icon(a), item = a, rows = rows }
	end
	return nil
end

-- ---------------------------------------------------------------- feature

local function Help()
	local c = ns.slash[1]
	ns:Print(("%s opens the window; %s <name> opens that dungeon, raid or boss, or searches for it; %s options opens the settings; %s errors shows what went wrong."):format(c, c, c, root.cmd))
end

function ns.OnSlash(msg)
	msg = strtrim(tostring(msg or ""))
	local word = msg:lower()
	if msg == "" then
		ns.OnOpen()
	elseif word == "help" then
		Help()
	elseif word == "options" or word == "config" then
		root.OpenSettings(ns)
	else
		local inst, n = Resolve(msg)
		if inst then
			ns.Select(inst, n)
			ns.OnOpen()
		else
			root.OpenSearch(msg)
		end
	end
end

function ns.HubStatus()
	local here = ns.Here()
	if here then
		return DIM .. "Here: " .. here.name .. "|r"
	end
	local inst = ns.db and ns.Instance(ns.db.map)
	if inst and type(ns.db.name) == "string" then
		local src = inst.list[ns.SourceIndex(inst, ns.db.npc, ns.db.name)]
		return DIM .. "Last: " .. ShortName(src) .. ", " .. inst.name .. "|r"
	end
	return DIM .. ("%d dungeons and raids"):format(#D().instances) .. "|r"
end

function ns.OnOptionChanged()
	if ns.RefreshWindow then
		root.TryQuiet(ns, "refresh", ns.RefreshWindow)
	end
end

function ns.OnDisable()
	if ns.CloseWindow then
		ns.CloseWindow()
	end
end
