-- Where an item drops, on every item tooltip (owner, 2026-12-09: "sure i like wishlist, and the where it
-- drops"): your bags, chat links, the auction house. The dungeon and raid bosses, trash and zones that drop
-- it with their chances (Data.lua), then for gear its quests, vendors and other sources (the Upgrades data:
-- ns.GearSources), and whose wishlist it is on (Wishlist.lua). Three lines, or more with Shift held. The
-- window's own rows say all of this their own way, so their tooltips are left to Window.lua. First, for gear
-- you could wear, the points it would add or lose in its slot (0.51.0, Upgrades.lua's ns.SwapLines).

local _, root = ...
local ns = root.Feature("lootbrowser")

local SHORT, LONG = 3, 12 -- lines shown, and with Shift held
local CLOSED = " (not open yet)"

local function Secret(v)
	return issecretvalue ~= nil and issecretvalue(v) or false
end

local function Shift()
	local ok, down = pcall(IsShiftKeyDown)
	return ok and not Secret(down) and down == true
end

-- Where an item comes from: { { left, right, closed }, ... }. The dungeons and raids first, open ones
-- before those Forever has not opened, likeliest first; world drops are left out (a lockbox would list every
-- boss). Then gear's other sources, in the data's order.
function ns.WhereLines(id)
	local out = {}
	local open, closed = {}, {}
	for _, w in ipairs(ns.Drops(id)) do
		if not w.e.world then
			table.insert(w.inst.closed and closed or open, w)
		end
	end
	for _, list in ipairs({ open, closed }) do
		for _, w in ipairs(list) do
			local src = w.inst.list[w.n]
			local name = ns.SourceName(w.inst, src)
			local text = (src.kind == "trash" or src.kind == "zone") and name or (name .. ", " .. w.inst.name)
			out[#out + 1] = { text, w.e.unknown and "?" or ns.Chance(w.pct), w.inst.closed or nil }
		end
	end
	if type(ns.GearSources) == "function" then
		for _, s in ipairs(ns.GearSources(id) or {}) do
			out[#out + 1] = { s.text .. (s.k and " (Classic data)" or ""), s.pct and s.pct > 0 and ns.Chance(s.pct) or "" }
		end
	end
	return out
end

-- The tooltip's own link when it is this item's (a random suffix's stats), else nil. A recipe's data links the
-- item it makes (Disenchant Value's note): that link is not this item's.
local function OwnLink(tip, id)
	if type(tip.GetItem) ~= "function" then
		return nil
	end
	local ok, _, l = pcall(tip.GetItem, tip)
	if ok and not Secret(l) and type(l) == "string" and tonumber(l:match("item:(%d+)")) == id then
		return l
	end
	return nil
end

local function Annotate(tip, id, data)
	if ns.db.upTip ~= false and ns.SwapLines then
		for _, l in ipairs(ns.SwapLines(id, OwnLink(tip, id), data, Shift()) or {}) do
			if l[2] then
				tip:AddDoubleLine(l[1], l[2], l[3], l[4], l[5], 0.6, 0.6, 0.6)
			else
				tip:AddLine(l[1], l[3], l[4], l[5], l.wrap)
			end
		end
	end
	for _, l in ipairs(ns.WishLines(id)) do
		tip:AddLine(l[1], l[2], l[3], l[4])
	end
	if not ns.db.whereTip then
		return
	end
	local lines = ns.WhereLines(id)
	if #lines == 0 then
		return
	end
	local max = Shift() and LONG or SHORT
	tip:AddLine("Where it comes from:", 1, 0.82, 0)
	for i, l in ipairs(lines) do
		if i > max then
			local more = #lines - max
			tip:AddLine(max == SHORT and ("%d more: hold Shift"):format(more) or ("%d more: %s"):format(more, ns.slash[1]), 0.6, 0.6, 0.6)
			break
		end
		if l[3] then
			tip:AddDoubleLine(l[1] .. CLOSED, l[2], 1, 0.5, 0.25, 1, 0.5, 0.25)
		else
			tip:AddDoubleLine(l[1], l[2], 1, 1, 1, 1, 0.82, 0)
		end
	end
end

-- The item post-call: GameTooltip and chat links only, never the window's rows (Window.lua's hook adds
-- theirs). Hooks cannot be removed: it checks ns.enabled each time.
local function OnItemTooltip(tip, data)
	if (tip ~= GameTooltip and tip ~= ItemRefTooltip) or not ns.enabled or not ns.db or type(data) ~= "table" then
		return
	end
	if tip == GameTooltip and not root.TipsShown() then
		return -- the General page's Tooltip Lines key is not held
	end
	local id = data.id
	if Secret(id) or type(id) ~= "number" then
		return
	end
	local ok, owner = pcall(tip.GetOwner, tip)
	if ok and type(owner) == "table" and owner.lootRow == true then
		return
	end
	root.TryQuiet(ns, "tooltip", Annotate, tip, id, data)
end
ns.OnWhereTooltip = OnItemTooltip -- test seam

local hooked
function ns.OnEnable()
	if ns.WishChanged then
		ns.WishChanged() -- built before login, the Wishlist tab may not have known whose it is
	end
	if not hooked and TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall and Enum and Enum.TooltipDataType then
		hooked = pcall(TooltipDataProcessor.AddTooltipPostCall, Enum.TooltipDataType.Item, OnItemTooltip) or nil
	end
end
