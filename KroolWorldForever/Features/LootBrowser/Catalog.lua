-- Loot Browser's other tabs (owner, 2026-12-09: "we need more tabs like pvp, rep, crafting, sets/world
-- epics"): each is a catalog that a generated data file fills, shown in the same three panes as the
-- dungeons: groups on the left, a group's lists in the middle, a list's items on the right. A tab shows
-- only when its data file loaded. Read only, like the rest of the feature.
--
-- A data file (tools/lootbrowser-data/gen-<key>.js writes it) sets:
--   ns.TabData = ns.TabData or {}
--   ns.TabData[key] = {
--     build = "1.60.1.71309",          -- the build its generator read (run.js checks it against the allowlist)
--     label = "Factions",              -- the tab's text
--     title = "Factions",              -- the left pane's title
--     col = "Cost", colTip = "...",    -- the right pane's column header and its tooltip line
--     search = "Search factions and items", -- unused since 0.60.0: the box searches every tab (Upgrades keeps its own)
--     note = "...",                    -- the footer line on this tab
--     credits = { "...", ... },        -- the footer's tooltip: the sources and their credit lines
--     groups = {                       -- the left pane, in order
--       { head = "Kalimdor" },         -- a section header
--       { name = "Argent Dawn", right = "short dim text", tip = "line\nline", lists = { -- the middle pane, in order
--         { head = "Armor" },          -- a section header
--         { name = "Honored", right = "", tip = "line\nline", items = "id:col[:flags],..." },
--       } },
--     },
--     items = { [id] = "<quality digit><name>" }, -- names for items the client has not loaded yet
--     tips = { [id] = "line\nline" },  -- extra tooltip lines for an item (what it costs, who sells it, ...); a line
--                                      -- "@item:count,..." is what a craft uses: ns.MatLines writes it out
--     mats = { [item] = "name;copper" }, -- those materials: the name, and what a vendor with an endless supply asks
--     subs = { [id] = "short text" },  -- optional: the dim text after an entry's name (what an enchant does)
--   }
-- An item is "id:col[:flags]": col is the right column's short text (no "," or ":", may be empty); flags
-- are letters: a Alliance only, h Horde only, x its only source is content Forever has not opened. Lists
-- keep the generator's order. An entry "s<spell>:col[:flags]" is a recipe that makes no item (an enchant): its
-- name, icon and tooltip are the spell's, and items, tips and subs key it by "s<spell>". A group's or list's `right` is optional: a list without one shows its item
-- count. A group or list with `closed = true` is all content Forever has not opened: it is dimmed and its
-- tooltip says so, and so do its items' (common.js CLOSED_MAPS is the generators' list).

local _, root = ...
local ns = root.Feature("lootbrowser")

ns.TabData = ns.TabData or {}

-- The order the tabs come in. Dungeons is always there; any other key a data file adds comes after these.
local ORDER = { "dungeons", "crafting", "factions", "pvp", "sets", "world", "upgrades", "wishlist" }

local function Rank(key)
	for i, k in ipairs(ORDER) do
		if k == key then
			return i
		end
	end
	return #ORDER + 1
end

-- Whether a tab has something to show: Dungeons always, Upgrades and Wishlist when their code loaded (an
-- empty wishlist says how to fill it), the rest when their data did.
function ns.TabAvailable(key)
	if key == "dungeons" then
		return true
	elseif key == "upgrades" then
		return type(ns.RefreshUpgrades) == "function"
	elseif key == "wishlist" then
		return type(ns.WishTab) == "function" and ns.WishTab() ~= nil
	end
	local d = ns.TabData[key]
	return type(d) == "table" and type(d.groups) == "table" and #d.groups > 0
end

-- The keys of the tabs to show, in order.
function ns.TabKeys()
	local keys = {}
	for _, k in ipairs(ORDER) do
		if ns.TabAvailable(k) then
			keys[#keys + 1] = k
		end
	end
	local extra = {}
	for k in pairs(ns.TabData) do
		if Rank(k) > #ORDER and ns.TabAvailable(k) then
			extra[#extra + 1] = k
		end
	end
	table.sort(extra)
	for _, k in ipairs(extra) do
		keys[#keys + 1] = k
	end
	return keys
end

function ns.TabLabel(key)
	if key == "dungeons" then
		return "Dungeons"
	elseif key == "upgrades" then
		return "Upgrades"
	end
	local d = ns.TabData[key]
	return d and d.label or key
end

-- The tab the window shows: the saved one while it is available, else Dungeons.
function ns.CurrentTab()
	local key = ns.db and ns.db.tab
	if type(key) == "string" and ns.TabAvailable(key) then
		return key
	end
	return "dungeons"
end

-- ---------------------------------------------------------------- one catalog

local parsed = setmetatable({}, { __mode = "k" })

-- A list's items, parsed once: { { id, key, spell, col, faction, closed }, ... }. key is the id, or "s<id>" for
-- a spell (an enchant), whose id is a spell's, not an item's.
function ns.CatalogItems(list)
	if type(list) ~= "table" then
		return {}
	end
	if parsed[list] then
		return parsed[list]
	end
	local out = {}
	for seg in tostring(list.items or ""):gmatch("[^,]+") do
		local s, id, col, flags = seg:match("^(s?)(%d+):?([^:]*):?(%a*)$")
		if id then
			out[#out + 1] = {
				id = tonumber(id),
				key = s == "s" and ("s" .. id) or tonumber(id),
				spell = s == "s" or nil,
				col = col or "",
				faction = flags:find("a", 1, true) and "Alliance" or (flags:find("h", 1, true) and "Horde" or nil),
				closed = flags:find("x", 1, true) and true or nil,
			}
		end
	end
	parsed[list] = out
	return out
end

-- A list's items with the options applied (Show Both Factions' Items, Buyable).
function ns.CatalogShown(list)
	local out = {}
	for _, e in ipairs(ns.CatalogItems(list)) do
		if not ns.LeftOut(e) then
			out[#out + 1] = e
		end
	end
	return out
end

-- Whether the options hide every item of a list (the other faction's list with Show Both Factions' Items
-- off). Such a list is left out of the panes, not shown empty. A list with no items at all is not hidden, nor one
-- Buyable empties: it stays in its place, dimmed, with "0 items".
function ns.CatalogListHidden(list)
	local all = ns.CatalogItems(list)
	if #all == 0 then
		return false
	end
	for _, e in ipairs(all) do
		if not ns.Hidden(e) then
			return false
		end
	end
	return true
end

-- Whether the options hide every list of a group.
function ns.CatalogGroupHidden(g)
	local any = false
	for _, l in ipairs(g and g.lists or {}) do
		if not l.head then
			any = true
			if not ns.CatalogListHidden(l) then
				return false
			end
		end
	end
	return any
end

-- A group's items with the options applied, each once, and before them: shown, all.
function ns.CatalogGroupCount(g)
	local shown, all = {}, {}
	local nShown, nAll = 0, 0
	for _, l in ipairs(g and g.lists or {}) do
		if not l.head then
			for _, e in ipairs(ns.CatalogItems(l)) do
				local k = e.key or e.id
				if not all[k] then
					all[k] = true
					nAll = nAll + 1
				end
				if not shown[k] and not ns.LeftOut(e) then
					shown[k] = true
					nShown = nShown + 1
				end
			end
		end
	end
	return nShown, nAll
end

-- "line\nline" -> { "line", "line" } (nothing for a missing text).
function ns.TipLines(s)
	local out = {}
	if type(s) == "string" then
		for line in s:gmatch("[^\n]+") do
			out[#out + 1] = line
		end
	end
	return out
end

-- What a craft uses and what that costs now (0.71.0, owner: "i wish i could see mat cost when hovering enchant in loot
-- browser"), from a tip's "@item:count,..." line: { "Uses 3 Strange Dust (24s 0c), ...", "Materials cost ..." }. Each
-- material at the cheaper of its vendor and Auctionator prices, as in Skill-Up Odds: an old auction price never beats a
-- vendor's. No costs without a price for any; without Auctionator, only for a craft vendors sell everything for. craft:
-- the recipe makes items, maybe several at once, so the total says it is for one craft.
function ns.MatLines(d, spec, craft)
	local mats = type(d.mats) == "table" and d.mats or {}
	local list, sum, missing, oldest = {}, 0, false, nil
	for id, n in spec:gmatch("(%d+):(%d+)") do
		id, n = tonumber(id), tonumber(n)
		local name, vendor = tostring(mats[id] or ""):match("^([^;]*);?(.*)$")
		vendor = tonumber(vendor)
		local each = ns.Price(id)
		local age = each and root.AuctionAge(id)
		local sold = vendor ~= nil and (not each or vendor <= each or root.AuctionStale(age))
		if sold then
			each = vendor
		elseif root.AuctionStale(age) and (not oldest or age > oldest) then
			oldest = age
		end
		if each then
			sum = sum + each * n
		else
			missing = true
		end
		list[#list + 1] = { text = n .. " " .. ns.MatName(id, name), cost = each and each * n, sold = sold }
	end
	local auctions = root.HasAuctionator()
	local costs = sum > 0 and (auctions or not missing)
	local parts = {}
	for i, m in ipairs(list) do
		local cost = m.cost and root.Money(m.cost) .. (m.sold and ", vendor" or "") or "no price"
		parts[i] = m.text .. (costs and " (" .. cost .. ")" or "")
	end
	local out = { "Uses " .. table.concat(parts, ", ") }
	if costs then
		out[2] = "|cffffffffMaterials cost " .. (missing and "at least " or "") .. "|r" .. root.Money(sum) .. (craft and "|cffffffff a craft|r" or "")
			.. (oldest and "|cffb3b3b3 (oldest price " .. root.SeenText(oldest) .. ")|r" or "")
	elseif auctions and #list > 0 then
		out[2] = "|cffb3b3b3No auction price for its materials yet.|r"
	end
	return out
end

-- A catalog's extra tooltip lines for an entry (its key: an item id, or "s<spell>"): { "line", ... }. Made on hover:
-- a craft's materials are priced as it is asked.
function ns.CatalogTips(key, id)
	local d = ns.TabData[key]
	local out = {}
	for _, line in ipairs(ns.TipLines(d and type(d.tips) == "table" and d.tips[id] or nil)) do
		if line:sub(1, 1) == "@" then
			for _, l in ipairs(ns.MatLines(d, line, type(id) == "number")) do
				out[#out + 1] = l
			end
		else
			out[#out + 1] = line
		end
	end
	return out
end

-- A catalog's short text after an entry's name (what an enchant does), or nil.
function ns.CatalogSub(key, id)
	local d = ns.TabData[key]
	local s = d and type(d.subs) == "table" and d.subs[id] or nil
	return type(s) == "string" and s ~= "" and s or nil
end

-- An entry's name: an item's, or a spell's (an enchant).
function ns.EntryName(e)
	if e.spell then
		return ns.SpellName(e.id)
	end
	return (ns.Item(e.id))
end

-- The first group with lists, and the first list in a group (headers and hidden ones skipped; a group or
-- list that is all hidden only when nothing else is there).
local function FirstGroup(d)
	local any
	for i, g in ipairs(d.groups) do
		if not g.head then
			if not ns.CatalogGroupHidden(g) then
				return i
			end
			any = any or i
		end
	end
	return any
end
local function FirstList(g, name)
	local any
	for i, l in ipairs(g and g.lists or {}) do
		if not l.head and not ns.CatalogListHidden(l) and (name == nil or l.name == name) then
			return i
		end
		if not l.head then
			any = any or i
		end
	end
	return name == nil and any or nil
end

-- What the catalog shows: the group and list saved by name (they hold across builds), else the first ones.
-- Returns group, its index, list, its index (any may be nil when the data has none).
function ns.CatalogPick(key)
	local d = ns.TabData[key]
	if not (d and d.groups) then
		return nil
	end
	local sel = ns.db and type(ns.db.sel) == "table" and ns.db.sel[key] or nil
	local gi
	if type(sel) == "table" then
		for i, g in ipairs(d.groups) do
			if not g.head and g.name == sel.g and not ns.CatalogGroupHidden(g) then
				gi = i
				break
			end
		end
	end
	gi = gi or FirstGroup(d)
	local g = gi and d.groups[gi]
	local li
	if g and type(sel) == "table" and sel.g == g.name and type(sel.l) == "string" then
		li = FirstList(g, sel.l)
	end
	li = li or FirstList(g)
	return g, gi, g and li and g.lists[li], li
end

-- Saves the catalog's choice: a group and one of its lists. With no list given, the list of the same
-- name as the one shown before (Exalted stays Exalted from faction to faction), else the first.
function ns.CatalogSelect(key, gi, li)
	local d = ns.TabData[key]
	local g = d and d.groups and d.groups[gi]
	if not (g and ns.db) then
		return
	end
	if not li then
		local sel = type(ns.db.sel) == "table" and ns.db.sel[key] or nil
		li = type(sel) == "table" and type(sel.l) == "string" and FirstList(g, sel.l) or FirstList(g)
	end
	local l = li and g.lists[li]
	if type(ns.db.sel) ~= "table" then
		ns.db.sel = {}
	end
	ns.db.sel[key] = { g = g.name, l = l and l.name or nil }
end

local function Matches(text, words)
	for _, w in ipairs(words) do
		if not text:find(w, 1, true) then
			return false
		end
	end
	return true
end

-- A catalog's lists and entries in one run each, made on its first search (its groups table -> the run): what a search
-- reads, where it went through every list again on each letter until 0.71.0. Made a group at a time, so a search the
-- next letter drops leaves the groups it got through. Three flat arrays, not a table an entry: there are thousands.
local runs = setmetatable({}, { __mode = "k" })
local function Run(d)
	local r = runs[d.groups]
	if not r then
		r = { at = 0, lists = {}, e = {}, gi = {}, li = {} }
		runs[d.groups] = r
	end
	while r.at < #d.groups do
		local gi = r.at + 1
		local g = d.groups[gi]
		if not g.head then
			local gname = tostring(g.name or ""):lower()
			for li, l in ipairs(g.lists or {}) do
				if not l.head then
					r.lists[#r.lists + 1] = { gi = gi, li = li, list = l, low = tostring(l.name or ""):lower() .. " " .. gname }
					for _, e in ipairs(ns.CatalogItems(l)) do
						local n = #r.e + 1
						r.e[n], r.gi[n], r.li[n] = e, gi, li
					end
				end
			end
		end
		r.at = gi
		ns.Breathe()
	end
	return r
end

-- Lists whose name (or their group's) holds every word, and items whose name does, across one catalog:
-- { { gi, li }, ... }, { { gi, li, e }, ... } (an item once, at its first list shown), each capped at max. out(e):
-- whether an entry is left out (ns.Hidden, or the window's ns.LeftOut).
function ns.CatalogFind(key, words, max, out)
	local d = ns.TabData[key]
	local lists, items, seen = {}, {}, {}
	if not (d and d.groups) or #words == 0 then
		return lists, items
	end
	max, out = max or 1000, out or ns.Hidden
	local r = Run(d)
	for _, l in ipairs(r.lists) do
		if #lists >= max then
			break
		end
		if Matches(l.low, words) and not ns.CatalogListHidden(l.list) then
			lists[#lists + 1] = { gi = l.gi, li = l.li }
		end
	end
	for n, e in ipairs(r.e) do
		if #items >= max then
			break
		end
		if n % 50 == 0 then
			ns.Breathe()
		end
		local k = e.key or e.id
		if not seen[k] then
			-- In another language the data's English name counts as well: an item found by it before its own name loaded
			-- must not go once it has.
			local low, plain
			if e.spell then
				low = root.Lower(ns.SpellName(e.id))
			else
				low, plain = ns.LowItem(e.id)
			end
			if ((low ~= "" and Matches(low, words)) or (plain and Matches(plain, words))) and not out(e) then
				seen[k] = true
				items[#items + 1] = { gi = r.gi[n], li = r.li[n], e = e }
			end
		end
	end
	return lists, items
end
