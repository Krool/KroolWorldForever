-- Loot Browser's wishlist (owner, 2026-12-09: "sure i like wishlist, and the where it drops"). Alt-click an
-- item anywhere in the window to wish for it, and again to take it off. Each character keeps its own list:
-- ns.db.wish[<roster key>] = { [item id] = the time it was added }. The Wishlist tab lists them by the dungeon
-- or raid that drops them, and every item tooltip says whose wishlist an item is on (Tooltip.lua). It only
-- marks items: nothing here loots, buys or clicks for the player.

local _, root = ...
local ns = root.Feature("lootbrowser")

-- The raid star, for the wishlist's mark (Rare Alert's raid markers use the same files).
ns.STAR = "Interface\\TargetingFrame\\UI-RaidTargetingIcon_1"

local dirty = true -- the tab's lists need building again
local myKey -- this character's roster key, once the game names it

local function Me()
	if myKey then
		return myKey
	end
	local key = root.CharKey()
	if key:sub(1, 1) ~= "?" then
		myKey = key
	end
	return key
end

local function Lists()
	if type(ns.db.wish) ~= "table" then
		ns.db.wish = {}
	end
	return ns.db.wish
end

-- This character's wishlist (made when create is set), and its roster key.
local function Mine(create)
	local key = Me()
	local all = Lists()
	local t = all[key]
	if type(t) ~= "table" then
		if not create then
			return nil, key
		end
		t = {}
		all[key] = t
	end
	return t, key
end

local function Name(key)
	local rec = root.Chars()[key]
	return type(rec) == "table" and type(rec.name) == "string" and rec.name ~= "" and rec.name or key
end

function ns.Wished(id)
	if not ns.db then
		return false
	end
	local t = Mine(false)
	return t ~= nil and t[id] ~= nil
end

-- Adds an item to this character's wishlist, or takes it off. Returns whether it is on the list now.
function ns.ToggleWish(id)
	if not ns.db or type(id) ~= "number" then
		return false
	end
	local t, key = Mine(true)
	if t[id] ~= nil then
		t[id] = nil
		if next(t) == nil then
			Lists()[key] = nil
		end
	else
		local ok, now = pcall(time)
		t[id] = ok and type(now) == "number" and now or 0
	end
	dirty = true
	return t[id] ~= nil
end

-- The tooltip lines that say whose wishlist an item is on: yours, then the other tracked characters'.
-- { { text, r, g, b }, ... }.
function ns.WishLines(id)
	local out = {}
	if not ns.db or type(id) ~= "number" then
		return out
	end
	local me = Me()
	local star = root.UI.InlineIcon(ns.STAR, 0, true)
	local others = {}
	for key, t in pairs(Lists()) do
		if type(t) == "table" and t[id] ~= nil then
			if key == me then
				out[#out + 1] = { star .. " On your wishlist.", 1, 0.82, 0 }
			elseif root.Tracked(key) then
				others[#others + 1] = Name(key)
			end
		end
	end
	table.sort(others)
	if #others == 1 then
		out[#out + 1] = { ("On %s's wishlist."):format(others[1]), 1, 0.82, 0 }
	elseif #others > 1 then
		out[#out + 1] = { ("On the wishlists of %s."):format(table.concat(others, ", ")), 1, 0.82, 0 }
	end
	return out
end

-- The marks before an item row's right column: a check for one you have, the star for one you wish for.
function ns.Marks(id, owned)
	local UI = root.UI
	return (owned and (UI.InlineAtlas(UI.ATLAS.ok, 12) .. " ") or "") .. (ns.Wished(id) and (UI.InlineIcon(ns.STAR, 12, true) .. " ") or "")
end

-- ---------------------------------------------------------------- the Wishlist tab

local NOTE = "Alt-click any item in Loot Browser to add it to your wishlist, or take it off."

-- The best chance of an item's drops, open content first ("" when no dungeon or raid drops it).
local function Best(drops)
	for _, w in ipairs(drops) do
		if not w.inst.closed then
			return w.e.unknown and "?" or ns.Chance(w.pct)
		end
	end
	local w = drops[1]
	return w and (w.e.unknown and "?" or ns.Chance(w.pct)) or ""
end

local function SortByName(ids)
	table.sort(ids, function(a, b)
		local na, nb = ns.Item(a), ns.Item(b)
		if na ~= nb then
			return na < nb
		end
		return a < b
	end)
end

-- One character's group: All Items, then each dungeon or raid that drops some of them, then Elsewhere.
local function Group(key, t, mine, tips)
	local ids = {}
	for id in pairs(t) do
		if type(id) == "number" then
			ids[#ids + 1] = id
		end
	end
	if #ids == 0 then
		return nil
	end
	SortByName(ids)
	local all, elsewhere, byInst = {}, {}, {}
	for _, id in ipairs(ids) do
		local drops = {}
		for _, w in ipairs(ns.Drops(id)) do
			if not w.e.world then
				drops[#drops + 1] = w
			end
		end
		all[#all + 1] = id .. ":" .. Best(drops)
		if #drops == 0 then
			elsewhere[#elsewhere + 1] = id .. ":"
		end
		local seen = {}
		for _, w in ipairs(drops) do -- likeliest first: an instance takes an item's best chance there
			if not seen[w.inst] then
				seen[w.inst] = true
				local list = byInst[w.inst] or {}
				byInst[w.inst] = list
				list[#list + 1] = { id = id, pct = w.e.unknown and -1 or w.pct, col = w.e.unknown and "?" or ns.Chance(w.pct) }
			end
		end
		if not tips[id] and type(ns.WhereLines) == "function" then
			local lines = {}
			for _, l in ipairs(ns.WhereLines(id)) do
				lines[#lines + 1] = l[2] ~= "" and (l[1] .. ": " .. l[2]) or l[1]
			end
			tips[id] = table.concat(lines, "\n")
		end
	end
	local name = mine and "You" or Name(key)
	local lists = {
		{
			name = "All Items",
			tip = "Every item on " .. (mine and "your" or (name .. "'s")) .. " wishlist, with the best chance of any one boss.",
			items = table.concat(all, ","),
		},
	}
	local insts = {}
	for _, inst in ipairs(ns.Instances()) do
		if byInst[inst] then
			insts[#insts + 1] = inst
		end
	end
	if #insts > 0 then
		lists[#lists + 1] = { head = "Where They Drop" }
		for _, inst in ipairs(insts) do
			local list = byInst[inst]
			table.sort(list, function(a, b)
				if a.pct ~= b.pct then
					return a.pct > b.pct
				end
				return a.id < b.id
			end)
			local items = {}
			for _, e in ipairs(list) do
				items[#items + 1] = e.id .. ":" .. e.col
			end
			lists[#lists + 1] = {
				name = inst.name,
				tip = "Wishlist items that drop here, likeliest first. Click one to open the boss.",
				items = table.concat(items, ","),
				closed = inst.closed or nil,
			}
		end
	end
	if #elsewhere > 0 then
		lists[#lists + 1] = {
			name = "Elsewhere",
			tip = "Wishlist items no dungeon or raid boss drops. Their tooltips say where they come from.",
			items = table.concat(elsewhere, ","),
		}
	end
	return {
		name = name,
		right = tostring(#ids),
		tip = mine and "Your wishlist." or (name .. "'s wishlist."),
		lists = lists,
	}
end

-- The Wishlist tab's data in the catalog's shape (Catalog.lua), built again after any change. Groups: you,
-- then the other tracked characters with a wishlist. With nothing wished for, no groups and the `empty` text.
function ns.WishTab()
	if not ns.db then
		return nil
	end
	if not dirty and ns.TabData.wishlist then
		return ns.TabData.wishlist
	end
	dirty = false
	local me = Me()
	local tips, groups = {}, {}
	local lists = Lists()
	local mine = type(lists[me]) == "table" and Group(me, lists[me], true, tips)
	if mine then
		groups[1] = mine
	end
	local others = {}
	for key, t in pairs(lists) do
		if key ~= me and type(t) == "table" and root.Tracked(key) then
			others[#others + 1] = key
		end
	end
	table.sort(others, function(a, b)
		return Name(a) < Name(b)
	end)
	for _, key in ipairs(others) do
		groups[#groups + 1] = Group(key, lists[key], false, tips)
	end
	ns.TabData.wishlist = {
		label = "Wishlist",
		title = "Wishlists",
		col = "Chance",
		colTip = "The best chance per kill of any one boss there.",
		search = "Search your wishlists",
		note = NOTE,
		credits = ns.CREDITS,
		empty = "Nothing on your wishlist yet. " .. NOTE,
		groups = groups,
		tips = tips,
	}
	return ns.TabData.wishlist
end

-- Builds the tab again on its next showing (an option, the roster or a wish changed).
function ns.WishChanged()
	dirty = true
end

function ns.OnLoad()
	Lists()
	root.OnForgetChar(function(key)
		Lists()[key] = nil
		dirty = true
	end)
	root.OnCharsChanged(function()
		dirty = true
	end)
end
