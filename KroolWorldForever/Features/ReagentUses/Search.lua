-- Reagent Uses' search (0.37.0, owner 2026-12-07: a friend searches recipes to see what they need
-- from other professions, and AtlasLoot's search only filters the page it is on). Every recipe and
-- material in the data can be found by name from the hub's search box (Core/Search.lua), or with
-- /ru search in a standalone build. One result per item: a material, what a recipe makes, or both.
-- Its page says how it is made (each recipe: profession, skill, where it is learned, who knows it,
-- and its reagents, each a link to its own page) and which recipes use it, as the tooltip lists them.
-- Recipes that make no item (enchants) are results of their own. Names come from the client
-- (spell and item names), so they are in the game's language; an item the client has not loaded
-- yet is asked for, and the results redraw when it arrives.

local _, root = ...
local ns = root.Feature("reagents")
local Secret = ns.Secret

ns.searchWhat = "recipes and materials"

local GOLD, DIM, KNOWN, WHITE = "|cffffd100", "|cff8c8c8c", "|cff20ff20", "|cffffffff"
local COLOR = { orange = "|cffff8040", yellow = "|cffffff00", green = "|cff40bf40", grey = "|cff808080", red = "|cffff1a1a" }
local LIMIT = 200 -- results handed to the list (it shows fewer and counts the rest)

local index -- { { key, item or recipe, name, hay, done } }, built on the first search
local makers -- item -> { recipe, ... } that make it
local reagents -- recipe -> { item, count, item, count, ... }
local waiting = {} -- items asked of the server for their name

local function BuildIndex()
	makers, reagents, index = {}, {}, {}
	for item, list in pairs(ns.Data.uses) do
		for i = 1, #list, 2 do
			local r = reagents[list[i]] or {}
			reagents[list[i]] = r
			r[#r + 1] = item
			r[#r + 1] = list[i + 1]
		end
	end
	for id, r in pairs(ns.Data.recipes) do
		if r[4] > 0 then
			local m = makers[r[4]] or {}
			makers[r[4]] = m
			m[#m + 1] = id
		else
			index[#index + 1] = { key = "r:" .. id, recipe = id }
		end
	end
	local seen = {}
	local function Add(item)
		if not seen[item] then
			seen[item] = true
			index[#index + 1] = { key = "i:" .. item, item = item }
		end
	end
	for item in pairs(makers) do
		Add(item)
	end
	for item in pairs(ns.Data.uses) do
		Add(item)
	end
	for _, m in pairs(makers) do
		table.sort(m, function(a, b)
			local ra, rb = ns.Data.recipes[a], ns.Data.recipes[b]
			if ra[6] ~= rb[6] then
				return ra[6] < rb[6]
			end
			return a < b
		end)
	end
end

local function Ready()
	if not index then
		BuildIndex()
	end
end

-- The item's name, or nil while the client has not loaded it (asked for once; ItemLoaded redraws).
local function ItemName(item)
	local n = ns.Str(ns.Call(C_Item and C_Item.GetItemNameByID, item))
	if n then
		return n
	end
	if not waiting[item] then
		waiting[item] = true
		ns.Call(C_Item and C_Item.RequestLoadItemDataByID, item)
	end
	return nil
end

local function ItemIcon(item)
	local file = ns.Call(C_Item and C_Item.GetItemIconByID, item)
	if file ~= nil and not Secret(file) and (type(file) == "number" or type(file) == "string") then
		return file
	end
	return 134400 -- the question mark
end

local function SpellIcon(id)
	local file = ns.Call(C_Spell and C_Spell.GetSpellTexture, id)
	if file ~= nil and not Secret(file) and (type(file) == "number" or type(file) == "string") then
		return file
	end
	return 134400
end

-- An entry's name and what its words are matched against: the item's name and the names of the
-- recipes that make it ("smelt" finds the bars). An item still loading goes by its recipe's name.
local function Fill(e)
	if e.done then
		return true
	end
	if e.recipe then
		e.name = ns.RecipeName(e.recipe)
		e.hay = e.name and root.Lower(e.name)
		e.done = e.name ~= nil
		return e.done
	end
	local spells = {}
	for _, id in ipairs(makers[e.item] or {}) do
		spells[#spells + 1] = ns.RecipeName(id)
	end
	local n = ItemName(e.item)
	e.name = n or spells[1]
	if not e.name then
		return false
	end
	e.hay = root.Lower(e.name .. "\n" .. table.concat(spells, "\n"))
	e.done = n ~= nil
	return true
end

local function Known(line, id)
	local mine = ns.MyRecords()
	return mine ~= nil and type(mine[line]) == "table" and mine[line][id] == true
end

-- Of the recipes that make an item, the one to describe it by: one of your professions first, then
-- the lowest learn level.
local function MainMaker(item)
	local list = makers[item]
	if not list then
		return nil
	end
	for _, id in ipairs(list) do
		if ns.MySkill(ns.Data.recipes[id][1]) then
			return id
		end
	end
	return list[1]
end

local function SkillOf(r)
	return r[6] > 0 and r[6] or r[2]
end

local function Colored(name, id)
	local r = ns.Data.recipes[id]
	local band = ns.Band(ns.MySkill(r[1]), r, Known(r[1], id))
	return (band and COLOR[band] or WHITE) .. name .. "|r"
end

-- The result row for an index entry.
local function Entry(e)
	local out = { key = e.key, name = e.name }
	local id = e.recipe or (e.item and MainMaker(e.item))
	if e.item then
		out.item, out.icon = e.item, ItemIcon(e.item)
	else
		out.spell, out.icon = e.recipe, SpellIcon(e.recipe)
	end
	if id then
		local r = ns.Data.recipes[id]
		out.text = Colored(e.name, id)
		out.right = (Known(r[1], id) and (KNOWN .. "Known|r  ") or "") .. GOLD .. ns.LineName(r[1]) .. "|r " .. SkillOf(r)
		out.mine = ns.MySkill(r[1]) ~= nil
	else
		local n = ns.UseCount(e.item)
		out.text = WHITE .. e.name .. "|r"
		out.right = DIM .. "Material, used in " .. n .. "|r"
		out.mine = false
	end
	return out
end

-- F.Search: every entry whose name (or maker's name) holds all the words. Names that start with
-- the query come first, then ones with a word starting with it, then the rest; your professions
-- first within each; then by name.
function ns.Search(words)
	Ready()
	if #words == 0 then
		return {}
	end
	local query = table.concat(words, " ")
	local found = {}
	for _, e in ipairs(index) do
		if Fill(e) then
			local all = true
			for _, w in ipairs(words) do
				if not e.hay:find(w, 1, true) then
					all = false
					break
				end
			end
			if all then
				local lower = root.Lower(e.name)
				local rank = 2
				if lower:sub(1, #query) == query then
					rank = 0
				elseif lower:find("%f[%w]" .. words[1]:gsub("%p", "%%%0")) then
					rank = 1
				end
				local out = Entry(e)
				out.rank = rank
				found[#found + 1] = out
			end
		end
	end
	table.sort(found, function(a, b)
		if a.rank ~= b.rank then
			return a.rank < b.rank
		end
		if a.mine ~= b.mine then
			return a.mine
		end
		if a.name ~= b.name then
			return a.name < b.name
		end
		return a.key < b.key
	end)
	for i = LIMIT + 1, #found do
		found[i] = nil
	end
	return found
end

-- ------------------------------------------------------------------ pages

-- Who knows a recipe: "you" and your other tracked characters, or nil.
local function KnownBy(line, id)
	local names = {}
	if Known(line, id) then
		names[1] = "you"
	end
	if ns.db.alts then
		for _, a in ipairs(ns.AltsKnowing(ns.OtherChars(), line, id) or {}) do
			names[#names + 1] = a.name
		end
	end
	return #names > 0 and table.concat(names, ", ") or nil
end

-- One recipe's rows: what it takes and where it is learned, then its reagents. title: a header naming
-- the recipe (when the page lists more than one, or the page is the recipe itself).
local function RecipeRows(rows, id, title)
	local r = ns.Data.recipes[id]
	local line = r[1]
	local rank = ns.MySkill(line)
	if title then
		rows[#rows + 1] = { header = title }
	end
	local where = ns.SourceText({ r = r }, rank)
	local skill = GOLD .. ns.LineName(line) .. "|r " .. SkillOf(r)
	rows[#rows + 1] = {
		note = skill .. (where ~= "" and ("  " .. where) or "") .. DIM .. ("  yellow %d, grey %d"):format(r[2], r[3]) .. "|r",
	}
	local who = KnownBy(line, id)
	if who then
		rows[#rows + 1] = { note = KNOWN .. "Known by " .. who .. "|r" }
	elseif rank then
		rows[#rows + 1] = { note = DIM .. "You have " .. ns.LineName(line) .. " " .. rank .. " and do not know it.|r" }
	end
	local list = reagents[id] or {}
	local mats = {}
	for i = 1, #list, 2 do
		mats[#mats + 1] = { item = list[i], count = list[i + 1], name = ItemName(list[i]) }
	end
	table.sort(mats, function(a, b)
		if (a.name ~= nil) ~= (b.name ~= nil) then
			return a.name ~= nil
		end
		return (a.name or "") < (b.name or "") or (a.name == b.name and a.item < b.item)
	end)
	for _, m in ipairs(mats) do
		local by = {}
		local seen = {}
		for _, mid in ipairs(makers[m.item] or {}) do
			local l = ns.Data.recipes[mid][1]
			if not seen[l] then
				seen[l] = true
				by[#by + 1] = ns.LineName(l)
			end
		end
		rows[#rows + 1] = {
			key = "i:" .. m.item,
			item = m.item,
			icon = ItemIcon(m.item),
			indent = true,
			text = (m.name and (WHITE .. m.name) or (DIM .. "Item " .. m.item)) .. "|r" .. DIM .. " x" .. m.count .. "|r",
			right = #by > 0 and (DIM .. "made with " .. table.concat(by, ", ") .. "|r") or "",
		}
	end
end

-- The recipes that use an item, by profession, as the tooltip groups them.
local function UsedRows(rows, item)
	local groups, total = ns.Collect(item)
	local n = ns.UseCount(item)
	if n == 0 then
		return
	end
	rows[#rows + 1] = { header = n == 1 and "Used in 1 recipe" or ("Used in " .. n .. " recipes") }
	if not groups or total == 0 then
		rows[#rows + 1] = { note = DIM .. "Hide Grey Recipes is on, and every one is grey to you.|r" }
		return
	end
	for _, g in ipairs(groups) do
		rows[#rows + 1] = { note = GOLD .. ns.LineName(g.line) .. "|r" .. (g.rank and (WHITE .. " " .. g.rank .. "|r") or "") }
		for _, e in ipairs(g.list) do
			local made = e.r[4]
			rows[#rows + 1] = {
				key = made > 0 and ("i:" .. made) or ("r:" .. e.id),
				item = made > 0 and made or nil,
				spell = made == 0 and e.id or nil,
				icon = made > 0 and ItemIcon(made) or SpellIcon(e.id),
				indent = true,
				text = (e.band and COLOR[e.band] or WHITE) .. e.name .. "|r" .. (e.count > 1 and (DIM .. " x" .. e.count .. "|r") or ""),
				right = ns.RightText(e, g.rank),
			}
		end
	end
end

-- F.SearchPage: "i:<item>" or "r:<recipe>".
function ns.SearchPage(key)
	Ready()
	local kind, id = tostring(key):match("^(%a):(%d+)$")
	id = tonumber(id)
	if not id then
		return nil
	end
	local rows = {}
	if kind == "r" then
		if not ns.Data.recipes[id] then
			return nil
		end
		RecipeRows(rows, id, "Reagents")
		return { title = ns.RecipeName(id) or ("Recipe " .. id), icon = SpellIcon(id), spell = id, rows = rows }
	end
	if kind ~= "i" or not (makers[id] or ns.Data.uses[id]) then
		return nil
	end
	local name = ItemName(id)
	local list = makers[id]
	if list then
		for _, rid in ipairs(list) do
			local rname = ns.RecipeName(rid) or ("Recipe " .. rid)
			RecipeRows(rows, rid, #list > 1 and ("Made by " .. rname) or "Reagents")
		end
	else
		rows[#rows + 1] = { note = DIM .. "No recipe makes it: it is gathered, looted or bought.|r" }
	end
	UsedRows(rows, id)
	return { title = name or (list and ns.RecipeName(list[1])) or ("Item " .. id), icon = ItemIcon(id), item = id, rows = rows }
end

-- An item the search asked for has loaded: redraw once the burst is over.
local refreshQueued = false
local function ItemLoaded(_, item)
	if Secret(item) or type(item) ~= "number" or not waiting[item] then
		return
	end
	waiting[item] = nil
	if refreshQueued then
		return
	end
	refreshQueued = true
	local after = C_Timer and C_Timer.After
	local function Run()
		refreshQueued = false
		if root.RefreshSearch then
			root.Try(ns, "search", root.RefreshSearch)
		end
	end
	if after then
		after(0.3, Run)
	else
		Run()
	end
end
ns:RegisterEvent("GET_ITEM_INFO_RECEIVED", ItemLoaded)
ns:RegisterEvent("ITEM_DATA_LOAD_RESULT", ItemLoaded)

-- Test seams.
function ns.SearchIndex()
	Ready()
	return index, makers, reagents
end
function ns.SearchWaiting()
	return waiting
end
