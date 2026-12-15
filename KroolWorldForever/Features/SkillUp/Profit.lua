-- Skill-Up Odds' recipe profit (0.35.0, owner 2026-12-06: "when i look at a recipe, i see vendor
-- price, auctino price, but i also want to see recipe profit listed below that"). On a recipe
-- item's tooltip (Plans, Pattern, Formula, Recipe, Schematic, Manual), under Auctionator's Vendor
-- and Auction lines: what one craft earns, the crafted item's price less its materials.
--
-- - Which recipe: Reagent Uses' Data.teaches (recipe item -> recipe, from Forever's ItemEffect).
-- - Materials: ns.CraftCost, priced as the Next Skill Point panel prices them (the cheaper of a
--   vendor price seen at a merchant and Auctionator's), bought for BATCH_CRAFTS crafts, so a searched
--   material's depth and a low listing count as there (0.39.0). The client's schematic first, Reagent Uses'
--   data when the client has none (then a craft is taken to make one).
-- - The result: its Auctionator price after the 5% cut, or its vendor price when that is more,
--   times what a craft makes. Unlike the panel (Value Gear At Auction Too, off by default), gear's
--   auction price counts here: on a recipe's tooltip it is the only price there is.
-- - Old auction prices (over root.STALE_DAYS) are used and marked. An enchant makes no item: no line.

local _, root = ...
local ns = root.Feature("skillup")

local LABEL = "Craft Profit"
local GREY, OLD, GAIN, LOSS = "|cffaaaaaa", "|cffff9955", "|cff40ff40", "|cffff5555"

local function Secret(v)
	return issecretvalue ~= nil and issecretvalue(v) and true or false
end

local function Num(v)
	if Secret(v) or type(v) ~= "number" then
		return nil
	end
	return v
end

-- The recipe a recipe item teaches, and that recipe's Reagent Uses entry.
local function Taught(item)
	local D = ns.LearnData()
	local spell = D and type(D.teaches) == "table" and D.teaches[item]
	local rec = spell and D.recipes[spell]
	if type(rec) ~= "table" then
		return nil
	end
	return spell, rec
end

-- The vendor price of one, or nil (also while the client has not loaded the item).
local function SellPrice(id)
	if not (C_Item and C_Item.GetItemInfo) then
		return nil
	end
	local ok, name, _, _, _, _, _, _, _, _, _, sell = pcall(C_Item.GetItemInfo, id)
	if ok and name then
		return Num(sell)
	end
	if C_Item.RequestLoadItemDataByID then
		pcall(C_Item.RequestLoadItemDataByID, id)
	end
	return nil
end

-- One craft of the recipe an item teaches: { spell, out, qty, cost, sells, source ("ah" or
-- "vendor"), profit, stale (oldest old auction price used, in days), missing (a material with no
-- price), unpriced (the result has none) }. nil: not a recipe item, or it makes no item.
function ns.RecipeProfit(item)
	local spell, rec = Taught(item)
	local out = spell and Num(rec[4])
	if not (out and out > 0) then
		return nil
	end
	local c = ns.CraftCost(spell, true)
	if type(c) ~= "table" or #c.reagents == 0 then
		local sch = ns.DataSchematic(spell)
		c = sch and ns.CraftCost(spell, true, sch)
	end
	if type(c) ~= "table" or #c.reagents == 0 then
		return nil
	end
	local r = { spell = spell, out = out, qty = (c.out == out and c.outQty) or 1, cost = c.cost, stale = c.stale, missing = c.missing }
	local each
	local q = ns.AuctionOf(out) -- option prices: current or usual (0.38.0)
	local ah, age, usual = q and q.price, q and q.age, q and q.usual
	local vendor = SellPrice(out)
	r.low, r.short = c.low, c.short -- materials priced for BATCH_CRAFTS crafts (0.39.0)
	if ah and (not vendor or ah * (1 - ns.CUT) > vendor) then
		each, r.source, r.usual = ah * (1 - ns.CUT), "ah", usual or nil
		if root.AuctionStale(age) and (not r.stale or age > r.stale) then
			r.stale = age
		end
	elseif vendor and vendor > 0 then
		each, r.source = vendor, "vendor"
	end
	if not each then
		r.unpriced = ns.ItemName(out)
		return r
	end
	r.sells = each * r.qty
	if r.cost then
		r.profit = r.sells - r.cost
	end
	return r
end

local function QtyText(q)
	return q == math.floor(q) and ("%d"):format(q) or ("%.1f"):format(q)
end

function ns.ProfitLines(tooltip, item)
	local r = ns.RecipeProfit(item)
	if not r then
		return
	end
	if not root.HasAuctionator() and (r.unpriced or r.missing) then
		tooltip:AddDoubleLine(LABEL, GREY .. "needs Auctionator prices|r")
		return
	end
	if r.unpriced or r.missing then
		tooltip:AddDoubleLine(LABEL, GREY .. "no price for " .. (r.unpriced or r.missing) .. "|r")
		return
	end
	local value = r.profit >= 0 and (GAIN .. "+|r" .. root.Money(r.profit)) or (LOSS .. "-|r" .. root.Money(-r.profit))
	local note = r.stale and "(old prices)"
		or r.short and "(not enough listed)"
		or r.low and "(low listing)"
		or ns.db.prices == "usual" and "(usual prices)"
		or nil
	tooltip:AddDoubleLine(LABEL, value .. (note and (" " .. (note == "(usual prices)" and GREY or OLD) .. note .. "|r") or ""))
	local made = r.qty ~= 1 and (QtyText(r.qty) .. " made sell for ") or "Sells for "
	tooltip:AddLine(
		"  "
			.. GREY
			.. made
			.. "|r"
			.. root.Money(r.sells)
			.. (r.source == "vendor" and (GREY .. " to a vendor|r") or "")
			.. GREY
			.. ", materials|r "
			.. root.Money(r.cost)
	)
end

-- Every item tooltip. Secret first: a truth test on a secret value errors, and this runs outside
-- TryQuiet. Only recipe items Reagent Uses knows get a line.
local function OnItemTooltip(tooltip, data)
	if tooltip ~= GameTooltip and tooltip ~= ItemRefTooltip then
		return
	end
	if not (ns.enabled and ns.db and ns.db.profit) or type(data) ~= "table" or (tooltip == GameTooltip and not root.TipsShown()) then
		return
	end
	local item = data.id
	if Secret(item) or type(item) ~= "number" or not Taught(item) then
		return
	end
	root.TryQuiet(ns, "recipe profit", ns.ProfitLines, tooltip, item)
end
ns.OnProfitTooltip = OnItemTooltip -- test seam

-- Tooltip hooks cannot be removed: added once, and OnItemTooltip checks ns.enabled.
function ns.HookProfit()
	if ns.profitHooked then
		return
	end
	if TooltipDataProcessor and Enum and Enum.TooltipDataType and Enum.TooltipDataType.Item then
		TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item, OnItemTooltip)
		ns.profitHooked = true
	end
end
