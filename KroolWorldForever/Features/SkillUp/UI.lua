-- Skill-Up Odds: the crafting window's side of it. A measured chance beside each recipe's skill-up
-- arrow (with the numbers behind it on hover), and a Next Skill Point panel docked to the right of
-- the professions window that ranks learned recipes by the gold a skill point costs on average.
-- Advice only: clicking a row selects the recipe; crafting stays the player's click.

local _, root = ...
local ns = root.Feature("skillup")
local UI = root.UI

local Num, Call = ns.Num, ns.Call
local Map = root.Map
local PANEL_ROWS = 8

local BAND_HEX = { orange = "ffff8040", yellow = "ffffff00", green = "ff40bf40", grey = "ff808080" }

local function Hex(band, text)
	return "|c" .. (BAND_HEX[band] or "ffffffff") .. text .. "|r"
end

local function Pct(x)
	return ("%d%%"):format(math.floor(x * 100 + 0.5))
end

local function Grey(text)
	return "|cffaaaaaa" .. text .. "|r"
end

-- A recipe you do not know: its name and tag in this blue, its icon greyed out.
local UNKNOWN_HEX = "ff7fbfff"

local function Blue(text)
	return "|c" .. UNKNOWN_HEX .. text .. "|r"
end

-- Where a recipe is learned, from the data's source letters: short for a panel row, long for the
-- tooltip.
local HOW_SHORT = { T = "trainer", V = "vendor", D = "drop", F = "fishing", Q = "quest", R = "recipe" }
local HOW_LONG = {
	T = "a trainer",
	V = "a recipe a vendor sells",
	D = "a recipe that drops",
	F = "a recipe fished up",
	Q = "a quest",
	R = "a recipe item",
}

local function HowList(src, words)
	local out = {}
	for letter in tostring(src or ""):gmatch("%u") do
		if words[letter] then
			out[#out + 1] = words[letter]
		end
	end
	return out
end

-- The recipe's source letters, with "vendor" where QuestieDB names a vendor and the data did not
-- (Forever's new patterns read only "recipe item": R).
local function Src(o)
	local src = tostring(o.src or "")
	if o.unknown and not src:find("V", 1, true) and ns.HasSellers(o.id) then
		src = "V" .. src:gsub("R", "")
	end
	-- A recipe item whose source the data did not know (R), that Trainers.lua's drops name (0.62.0).
	if o.unknown and not src:find("D", 1, true) and ns.DropInfo(o.id) then
		src = src:gsub("R", "") .. "D"
	end
	return src
end

-- "not known: vendor, Darnassus" for a panel row: the nearest vendor's zone when QuestieDB names
-- one of the player's side, "Horde vendor" when only the other side's sell it, else the letters.
function ns.UnknownTag(o)
	-- A recipe few trainers teach (0.42.4): the specialization it needs, or the nearest teacher's place.
	local taught = ns.WhereTaught(o.id)
	if taught then
		local spec, first = taught.spec, taught.mine[1]
		if spec and spec.known == false then
			return Blue("not known") .. Grey(": needs " .. spec.name)
		elseif first then
			return Blue("not known") .. Grey(": trainer" .. (first.place and (", " .. first.place) or ""))
		elseif taught.otherSide then
			return Blue("not known") .. Grey(": " .. taught.otherSide .. " trainer")
		end
	end
	local buy = ns.WhereToBuy(o.id)
	local first = buy and buy.mine[1]
	if first then
		return Blue("not known") .. Grey(": vendor" .. (first.place and (", " .. first.place) or ""))
	end
	local src = Src(o)
	if buy and buy.otherSide then
		src = src:gsub("[VR]", "")
	end
	local dropAt = src:find("D", 1, true) and not src:find("[TV]") and ns.DropPlaceOf(o.id)
	if dropAt then
		return Blue("not known") .. Grey(": drop, " .. dropAt)
	end
	local how = HowList(src, HOW_SHORT)
	if buy and buy.otherSide then
		table.insert(how, 1, buy.otherSide .. " vendor")
	end
	return Blue("not known") .. Grey(": " .. (#how > 0 and table.concat(how, "/") or "where unknown"))
end

-- Who sells it, for the tooltip: the nearest three of the player's side, or the other side's when
-- only they sell it. Without QuestieDB, a line on what it would add.
function ns.SellerLines(o)
	local out = {}
	local buy = ns.WhereToBuy(o.id)
	if not buy then
		if not ns.HasSellerData() and Src(o):find("[VR]") then
			out[1] = Grey("With QuestieDB installed, this names who sells it.")
		end
		return out
	end
	if #buy.mine > 0 then
		out[1] = "Sold by:"
		for i = 1, math.min(3, #buy.mine) do
			out[#out + 1] = "  " .. ns.SellerText(buy.mine[i])
		end
		if #buy.mine > 3 then
			out[#out + 1] = Grey(("  and %d more"):format(#buy.mine - 3))
		end
		out[#out + 1] = Grey("Click for a map pin on the nearest.")
		return out
	end
	local names = {}
	for i = 1, math.min(2, #buy.other) do
		names[i] = ns.SellerText(buy.other[i])
	end
	if #buy.other > 2 then
		names[#names + 1] = ("%d more"):format(#buy.other - 2)
	end
	out[1] = ("|cffff9955Only %s vendors sell it:|r %s."):format(buy.otherSide, table.concat(names, "; "))
	return out
end

-- The tooltip's first line for a recipe you do not know: how and from what skill you learn it.
function ns.LearnLine(o)
	local how = HowList(Src(o), HOW_LONG)
	local text = Blue("You do not know this recipe.") .. " "
	local learn = o.learn
	local taught = ns.WhereTaught(o.id)
	if taught and taught.spec then
		-- The specialization's quest asks more than the recipe does (Dragonscale Gauntlets: 200, the
		-- quest 225), and the quest comes first: that is the skill to reach.
		text = text .. ("Only %ss can learn it"):format(taught.spec.who)
		local spec = taught.spec
		if spec.known == false and spec.skill and spec.skill > learn then
			learn = spec.skill
		end
	elseif taught then
		text = text .. "Only some trainers teach it"
	elseif #how > 0 then
		text = text .. "Learn it from " .. table.concat(how, " or ")
	else
		text = text .. "Where it is learned is not in the data"
	end
	if o.learnGuessed and learn == o.learn then
		return text .. (". The data has no skill for it, so it shows from its yellow skill (%d)."):format(o.learn)
	end
	return text .. (", from skill %d."):format(learn)
end

-- "Peter Galen, Azshara or Thorkaf Dragoneye, Badlands": up to two quest givers.
local function GiverText(quests)
	local names = {}
	for i = 1, math.min(2, #quests) do
		local where = ns.WhereText(quests[i])
		names[i] = where and (quests[i].name .. ", " .. where) or quests[i].name
	end
	return table.concat(names, " or ")
end

-- Who teaches a recipe few trainers teach, for the tooltip (0.42.4): what specialization it needs
-- and how to get it, then the nearest three teachers of the player's side, or the other side's when
-- only they teach it. Empty for any other recipe.
function ns.TeacherLines(o)
	local out = {}
	local t = ns.WhereTaught(o.id)
	if not t then
		return out
	end
	local spec = t.spec
	if spec and spec.known == false then
		local prof = ns.OpenProfession and ns.OpenProfession()
		local skill = (prof and prof.line == spec.line and prof.name or "skill") .. " " .. tostring(spec.skill or "?")
		local from = #spec.quests > 0 and ("a quest from " .. GiverText(spec.quests)) or "a quest"
		out[#out + 1] = ("|cffff9955Needs %s first:|r %s at level %s and %s."):format(spec.name, from, tostring(spec.level or "?"), skill)
	elseif spec and spec.known then
		out[#out + 1] = Grey(("You know %s."):format(spec.name))
	end
	if #t.mine > 0 then
		out[#out + 1] = "Taught by:"
		for i = 1, math.min(3, #t.mine) do
			out[#out + 1] = "  " .. ns.TeacherText(t.mine[i])
		end
		if #t.mine > 3 then
			out[#out + 1] = Grey(("  and %d more"):format(#t.mine - 3))
		end
		out[#out + 1] = Grey("Click for a map pin on the nearest.")
	elseif #t.other > 0 then
		local names = {}
		for i = 1, math.min(2, #t.other) do
			names[i] = ns.TeacherText(t.other[i])
		end
		if #t.other > 2 then
			names[#names + 1] = ("%d more"):format(#t.other - 2)
		end
		out[#out + 1] = ("|cffff9955Only %s trainers teach it:|r %s."):format(t.otherSide, table.concat(names, "; "))
	end
	return out
end

-- -------------------------------------------------------------------- text

local function Round(x)
	return math.floor(x + 0.5)
end

-- "7% above the curve" for the scale your crafts put on it.
local function Shift(k)
	local d = Round((k - 1) * 100)
	if d > 0 then
		return d .. "% above the curve"
	elseif d < 0 then
		return -d .. "% below the curve"
	end
	return "on the curve"
end

-- One line on how the odds are made, for the side tab and the hub.
local function ScaleText(S)
	if S.n == 0 then
		return "Odds: 100% at yellow, falling to 8% just before grey. Your yellow and green crafts will tune it."
	end
	return ("Odds: 100%% at yellow, falling to 8%% just before grey, tuned by %d crafts on this account: %s."):format(S.n, Shift(S.k))
end

-- The short label beside the arrow: "63%", or "?%" when the skill does not match the arrow.
function ns.OddsText(o)
	if not o or o.capped or o.band == "grey" then
		return nil
	end
	if o.chance then
		return Hex(o.band, Pct(o.chance))
	end
	return Grey("?%")
end

local function PerPointText(o)
	if o.perPoint then
		if o.perPoint < 0 then
			return "|cff33ff99+" .. root.Money(-o.perPoint) .. "|r" .. Grey(" a point")
		end
		return root.Money(o.perPoint) .. Grey(" a point")
	end
	if o.craft and o.craft.net then
		return Grey("no odds")
	end
	return Grey("no price")
end

local SOURCE = { vendor = "vendor", ah = "auction" }

-- "vendor", "auction", "auction, today", "auction, 5 days old".
local function SourceText(rg)
	if rg.source == "ah" and (rg.usual or rg.low) then
		return "auction, usual" -- option prices "usual" (0.38.0), or past a low listing (0.39.0)
	elseif rg.source == "ah" and type(rg.depth) == "table" then
		return ("auction, cheapest %d"):format(rg.depth.need) -- from a search (0.39.0)
	elseif rg.source ~= "ah" or rg.age == nil then
		return SOURCE[rg.source] or "?"
	elseif rg.age == 0 then
		return "auction, today"
	elseif rg.age == 1 then
		return "auction, 1 day old"
	end
	return ("auction, %d days old"):format(rg.age)
end

-- "auction, today" for what the result sells for; "vendor" otherwise.
local function ResaleSource(c)
	if c.resaleSource == "ah" then
		return SourceText({ source = "ah", age = c.resaleAge, usual = c.resaleUsual })
	end
	return SOURCE[c.resaleSource] or "vendor"
end

-- One line on what a crafted item counts for, for the side tab.
local function ResaleText()
	if not ns.db.resale then
		return "Results count for nothing: a craft costs its reagents."
	end
	if ns.db.resaleAH and root.HasAuctionator() then
		if ns.db.resaleGear then
			return "Results count at their auction price after the 5% cut (gear at no more than its usual price), or the vendor's when that pays more."
		end
		return "Results that stack count at their auction price after the 5% cut, the rest at the vendor's. A craft that pays shows in green."
	end
	return "Results count at their vendor price."
end

-- What learning an unknown recipe costs (0.42.4, owner: "on these unknown things like tough scorpoid
-- breastplate that is a buyable recipe i wish it showed the recipe cost when hovered"): "40s at a
-- vendor, 1g 20s at auction", or nil when nothing is known. The vendor's price is the recipe item's
-- BuyPrice and the trainer's the fee (Trainers.lua `costs`), each only where the data (or, for a
-- vendor, QuestieDB) says that is how it is learned; the auction price is Auctionator's, for the cheapest item that teaches it,
-- marked old like the other auction prices.
function ns.CostText(o)
	local parts = {}
	local C = ns.Trainers and ns.Trainers.costs
	local src = Src(o)
	local buy = C and C.buy and C.buy[o.id]
	if buy and (src:find("V", 1, true) or ns.HasSellers(o.id)) then
		parts[#parts + 1] = root.Money(buy) .. " at a vendor"
	end
	local fee = C and C.fee and C.fee[o.id]
	if fee and src:find("T", 1, true) then
		parts[#parts + 1] = root.Money(fee) .. " at a trainer"
	end
	local best, bestItem
	for _, item in ipairs(ns.RecipeItemsOf(o.id) or {}) do
		local price = root.AuctionPrice(item)
		if price and (not best or price < best) then
			best, bestItem = price, item
		end
	end
	if best then
		parts[#parts + 1] = root.Money(best) .. " at auction" .. (root.AuctionStale(root.AuctionAge(bestItem)) and " (old)" or "")
	end
	return #parts > 0 and table.concat(parts, ", ") or nil
end

-- Tooltip title and lines for one evaluated recipe.
function ns.TipLines(o)
	local lines = {}
	local function add(t)
		lines[#lines + 1] = t
	end
	local r = o.r
	local title
	if o.capped then
		title = "Skill-Up Odds: at your skill cap"
	elseif o.chance and not o.rule and not o.line then
		title = "Skill-Up Odds: " .. Hex(o.band, Pct(o.chance)) .. " measured"
	elseif o.chance then
		title = "Skill-Up Odds: " .. Hex(o.band, Pct(o.chance))
	else
		title = "Skill-Up Odds: unknown"
	end
	if o.unknown then
		title = title .. " " .. Blue("(not known)")
		add(ns.LearnLine(o))
		for _, line in ipairs(ns.DropLines(o.id)) do
			add(line)
		end
		for _, line in ipairs(ns.SellerLines(o)) do
			add(line)
		end
		for _, line in ipairs(ns.TeacherLines(o)) do
			add(line)
		end
	end
	add(
		("%s at %d, %s at %d, %s at %d. Your skill: %d."):format(
			Hex("yellow", "Yellow"),
			r.y,
			Hex("green", "green"),
			ns.Green(r),
			Hex("grey", "grey"),
			r.g,
			o.skill or 0
		)
	)
	if o.capped then
		for _, line in ipairs(ns.CapLines(o.r.line, o.cap)) do
			add(line)
		end
	elseif o.band == "orange" and o.rule then
		add("Orange always gives a point (the game's rule).")
		if (o.n or 0) > 0 then
			add(Grey(("Measured so far: %d of %d crafts gave a point."):format(o.up, o.n)))
		end
	elseif o.line then
		local S = o.scale
		add(("The curve gives %s at your skill: 100%% at yellow, falling to 8%% just before grey."):format(Pct(o.curve)))
		if S.n == 0 then
			add(Grey("No yellow or green crafts on this account yet. Every one, on any character, tunes the curve."))
		else
			add(
				("Your %d crafts gave %d points where the curve expected %d, so these odds run %s."):format(
					S.n,
					S.pts,
					Round(S.exp),
					Shift(S.k)
				)
			)
		end
		local here = o.here
		if here and here.n > 0 then
			add(
				Grey(
					("Here (%s of the way from yellow to grey): %d of %d crafts gave a point; the curve expected %d."):format(
						ns.BinRange(o.bin),
						here.up,
						here.n,
						Round(ns.Expected(here))
					)
				)
			)
		end
	elseif o.chance then
		add(("Measured on your account: %d of %d crafts gave a point on orange recipes."):format(o.up, o.n))
		add(Grey(("Likely between %s and %s."):format(Pct(o.lo), Pct(o.hi))))
	else
		add("Your skill does not match the arrow the game shows for this recipe, so there are no odds.")
	end
	local rc = ns.Stats().recipes[o.id]
	if rc and rc.n > 0 then
		add(Grey(("This recipe: %d of %d crafts gave a point."):format(rc.up, rc.n)))
	end
	local c = o.craft
	if c then
		add(" ")
		if c.cost then
			local parts = {}
			for _, rg in ipairs(c.reagents) do
				parts[#parts + 1] = ("%s%s x%d (%s)"):format(UI.ItemIcon(rg.id, 14), ns.ItemName(rg.id), rg.qty, SourceText(rg))
			end
			add("A craft costs " .. root.Money(c.cost) .. Grey(": " .. table.concat(parts, ", ")))
			if c.stale then
				add(("|cffff9955Auction prices up to %d days old.|r"):format(c.stale) .. Grey(" Scan the auction house for fresh ones."))
			end
			if c.low then
				local parts = {}
				for _, rg in ipairs(c.low) do
					parts[#parts + 1] = ("%s %s, usually %s"):format(ns.ItemName(rg.id), root.Money(rg.low), root.Money(rg.unit))
				end
				add("|cffff9955Low listing:|r " .. table.concat(parts, "; "))
				add(Grey("Far under the usual price, likely a listing or two that would not last the grind: priced at the usual. At the auction house, Check Prices shows what the grind's worth really costs."))
			end
			if c.short then
				local parts = {}
				for _, rg in ipairs(c.short) do
					parts[#parts + 1] = ("%s %d of %d"):format(ns.ItemName(rg.id), rg.short, rg.need)
				end
				add("|cffff9955Not enough listed:|r " .. table.concat(parts, "; ") .. Grey((" for %d crafts"):format(c.crafts)))
			end
			if c.depth then
				add(Grey(("Searched at the auction house: priced at what %d crafts' worth costs, cheapest listings first."):format(c.crafts)))
			end
			if c.resale and c.resale > 0 then
				add("The result sells for " .. root.Money(c.resale) .. Grey(" (" .. ResaleSource(c) .. ")"))
				if c.resaleHalf and c.resaleFirst and c.resale < c.resaleFirst * c.outQty - 0.5 then
					-- Selling many fades the price (Market.lua): say how, and what one alone makes.
					add(Grey(("That is the average over the %d crafts of the next points: the first sells for %s, each one more for a little less, toward the vendor's %s."):format(
						c.crafts,
						root.Money(c.resaleFirst),
						root.Money(c.resaleSell or 0)
					)))
					add(Grey(("The gain over the vendor halves every %d sold: %s."):format(
						c.resaleHalf,
						c.resaleListed and c.resaleListed > 0 and (("about %d are usually listed"):format(c.resaleListed))
							or c.resaleListed and "your scans have seen none listed"
							or "no full scan has seen how many are listed yet"
					)))
					local one = c.cost and (c.resaleFirst * c.outQty - c.cost)
					if one and one >= 0.5 then
						add(("One craft alone: |cff33ff99%s ahead|r."):format(root.Money(one)))
					end
				end
				if c.resaleGear then
					add(Grey(c.resaleCapped and "Gear: counted at its usual price, under today's listing. Gear sells slower than potions."
						or "Gear: one listing can set this price, and gear sells slower than potions."))
				end
			end
			if c.unsold then
				add(Grey("At auction it lists for " .. root.Money(c.unsold) .. " after the cut. Not counted: it does not stack, so one listing sets that price."))
			end
			if o.perPoint then
				add("A point costs " .. PerPointText(o) .. Grey(" on average"))
			end
		else
			add("|cffff9955No price for " .. tostring(c.missing) .. "|r" .. Grey(": scan the auction house or visit a vendor that sells it."))
		end
		if c.fromData then
			add(Grey("The game gave no reagents for a recipe you do not know, so these come from the recipe data. What the result sells for is not counted."))
		end
	end
	if o.unknown then
		local cost = ns.CostText(o)
		if cost then
			add("Learning it costs " .. cost .. Grey(", not counted in a point's cost."))
		end
	end
	return title, lines
end

local function ShowTip(owner, o)
	if not (GameTooltip and o) then
		return
	end
	local title, lines = ns.TipLines(o)
	GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
	GameTooltip:SetText(title, 1, 0.82, 0)
	for _, line in ipairs(lines) do
		GameTooltip:AddLine(line, 1, 1, 1, true)
	end
	GameTooltip:Show()
end

-- What a recipe's tooltip says at the cap: the rank to learn next and the nearest who teaches it.
function ns.CapLines(line, max)
	local where = ns.WhereToLearn(line, max, nil, 1)
	if where == "top" then
		return { "No point can come: this is the profession's top rank." }
	end
	if type(where) ~= "table" then
		return { "No point can come until you train the next rank." }
	end
	local out = { ("No point can come until you learn %s."):format(where.name) }
	local s = where.list[1]
	if s then
		out[#out + 1] = Grey(("Nearest: %s, %s."):format(s.name, ns.WhereText(s) or "place unknown"))
	end
	return out
end

-- A teacher row's tooltip: who, how, where, and the level they ask for.
local function ShowTeacherTip(owner, s, where)
	if not (GameTooltip and s) then
		return
	end
	GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
	GameTooltip:SetText(where and where.name or s.name, 1, 0.82, 0)
	GameTooltip:AddLine(s.name .. " " .. ns.HowText(s) .. ".", 1, 1, 1, true)
	local at = ns.WhereText(s)
	if at then
		GameTooltip:AddLine(at .. (s.yards and " away." or "."), 1, 1, 1, true)
	elseif not s.yards then
		GameTooltip:AddLine(Grey("On another continent."), 1, 1, 1, true)
	end
	if s.level and s.level > 0 then
		local short = where and where.level and where.level < s.level
		GameTooltip:AddLine((short and "|cffff5555" or "|cffaaaaaa") .. ("Asks for level %d.|r"):format(s.level), 1, 1, 1, true)
	end
	GameTooltip:AddLine(Grey("Click to put a pin on your map."), 1, 1, 1, true)
	GameTooltip:Show()
end

-- -------------------------------------------------------------------- recipe rows

local function RowInfo(node)
	local data = type(node) == "table" and node.GetData and node:GetData() or nil
	local info = type(data) == "table" and data.recipeInfo or nil
	return type(info) == "table" and info or nil
end

-- Runs after Blizzard's own row setup (ScrollBox OnInitializedFrame): the measured chance at the
-- row's right edge, the recipe name kept clear of it.
local function DecorateRow(_, row, node)
	if type(row) ~= "table" or not row.CreateFontString then
		return
	end
	local fs = row.kwfOdds
	if not fs then
		fs = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
		fs:SetPoint("RIGHT", row, "RIGHT", -6, 0)
		fs:SetJustifyH("RIGHT")
		row.kwfOdds = fs
		-- Hover only: a click goes through to the row and selects the recipe. Not
		-- SetPropagateMouseClicks: the game blocks it in combat (HasRestrictions), and rows are
		-- built whenever the list fills, combat included (BugGrabber, 2026-11-27).
		local hit = CreateFrame("Frame", nil, row)
		hit:SetAllPoints(fs)
		hit:SetMouseMotionEnabled(true)
		hit:SetMouseClickEnabled(false)
		hit:SetScript("OnEnter", function(self)
			root.TryQuiet(ns, "tooltip", function()
				if row.kwfUnknown then
					ShowTip(self, ns.EvaluateUnknown(row.kwfRecipe, nil, true))
				else
					ShowTip(self, ns.Evaluate(row.kwfRecipe, nil, nil, true))
				end
			end)
		end)
		hit:SetScript("OnLeave", function()
			if GameTooltip then
				GameTooltip:Hide()
			end
		end)
		row.kwfHit = hit
	end
	fs:Hide()
	row.kwfHit:Hide()
	row.kwfRecipe, row.kwfUnknown = nil, nil
	if not (ns.enabled and ns.db and ns.db.list) then
		return
	end
	local info = RowInfo(node)
	if not info then
		return
	end
	local id = Num(info.recipeID)
	local o
	if info.learned then
		if not info.canSkillUp then
			return
		end
		o = id and ns.Evaluate(id, info, nil, false)
	elseif ns.db.unknown and id then
		-- The window's own Unlearned filter lists it: odds only when you could learn it now.
		o = ns.EvaluateUnknown(id, nil, false, info)
	end
	local text = ns.OddsText(o)
	if not text then
		return
	end
	fs:SetText(text)
	fs:Show()
	row.kwfHit:Show()
	row.kwfRecipe, row.kwfUnknown = id, o.unknown
	local label = row.Label
	local width = Num(row.GetWidth and row:GetWidth())
	local textWidth = Num(fs.GetStringWidth and fs:GetStringWidth()) or 24
	if label and width and label.GetWidth then
		local skill = row.SkillUps and Num(row.SkillUps:GetWidth()) or 0
		local count = row.Count and row.Count.IsShown and row.Count:IsShown() and Num(row.Count:GetStringWidth()) or 0
		local room = width - skill - count - textWidth - 22
		local current = Num(label:GetWidth())
		if current and room > 20 and current > room then
			label:SetWidth(room)
		end
	end
end

local function RecipeBox()
	local page = ProfessionsFrame and ProfessionsFrame.CraftingPage
	local list = page and page.RecipeList
	return list and list.ScrollBox
end

-- Redraws the rows on screen (an option changed, a craft was counted).
function ns.RedecorateRows()
	local box = RecipeBox()
	if box and box.ForEachFrame then
		box:ForEachFrame(function(frame, node)
			root.TryQuiet(ns, "recipe list", DecorateRow, nil, frame, node)
		end)
	end
end

-- -------------------------------------------------------------------- next point panel

local panel, tab
local refreshQueued = false

local function SelectRecipe(id)
	if C_TradeSkillUI and C_TradeSkillUI.OpenRecipe then
		pcall(C_TradeSkillUI.OpenRecipe, id)
	end
end

-- A row's click selects its recipe in the list (SelectInList, 0.35.2), and asks the client through
-- C_TradeSkillUI.OpenRecipe only when the list cannot be read. Before 0.35.2 it always asked, and
-- Blizzard's own code handled the answer (OPEN_RECIPE_RESPONSE) by rebuilding the list.
-- Two things made that miss (owner, 2026-12-05: "sometimes it shows it and sometimes it doesnt";
-- Blizzard_Professions and Blizzard_SharedXML, wow-ui-source forever 71309):
-- - The answer rebuilds the list with the categories that were collapsed when the window last
--   closed (CraftingPage.collapses, stored on hide), and the list then selects only among expanded
--   rows (the tree view finds with ExcludeCollapsed). A recipe under such a category was never
--   selected. Its categories are taken out of that stored set first, so the rebuild opens them: an
--   entry removed, never one added.
-- - A recipe the list's search or filters leave out is not in the list at all. Those are the
--   player's settings, so a toast says what hides it.

-- The recipe's node in the list as it stands, collapsed categories included, and whether the list
-- could be searched (false: no list yet, so just ask the client).
local function ListedRecipe(id)
	local box = RecipeBox()
	local dp = box and Call(box.GetDataProvider, box)
	if type(dp) ~= "table" or type(dp.FindElementDataByPredicate) ~= "function" then
		return nil, false
	end
	if type(dp.IsEmpty) == "function" and Call(dp.IsEmpty, dp) == true then
		return nil, false
	end
	local ok, node = pcall(dp.FindElementDataByPredicate, dp, function(n)
		local d = type(n) == "table" and (type(n.GetData) == "function" and n:GetData() or n.data)
		local r = type(d) == "table" and d.recipeInfo
		return type(r) == "table" and r.recipeID == id and not r.favoritesInstance
	end, false) -- false: TreeDataProviderConstants.IncludeCollapsed
	if not ok then
		return nil, false
	end
	return type(node) == "table" and node or nil, true
end

local function OpenCategories(node)
	local page = ProfessionsFrame and ProfessionsFrame.CraftingPage
	local stored = type(page) == "table" and page.collapses
	if type(stored) ~= "table" then
		return
	end
	local p = node.parent
	while type(p) == "table" do
		local d = p.data
		local cat = type(d) == "table" and type(d.categoryInfo) == "table" and d.categoryInfo.categoryID
		if cat ~= nil and cat ~= false and stored[cat] then
			stored[cat] = nil
		end
		p = p.parent
	end
end

local function HiddenWhy()
	local page = ProfessionsFrame and ProfessionsFrame.CraftingPage
	local list = type(page) == "table" and page.RecipeList
	local search = type(list) == "table" and list.SearchBox
	local text = type(search) == "table" and Call(search.GetText, search)
	if type(text) == "string" and text ~= "" then
		return "Your search hides it: clear the search box."
	end
	return "The list's filters hide it."
end

-- Selects the recipe's row as the player's own click on it would (0.35.2). The client's answer to
-- C_TradeSkillUI.OpenRecipe did not come in time: the owner's click log (2026-12-06) had 11 of 13
-- clicks on a recipe the list held end on the recipe shown before. Blizzard's handler puts the
-- answer off while the list's data is changing, or when the answer names a profession line other
-- than the one shown, until the next list update. So: open the row's categories in the list as it
-- stands, then the list's own SelectRecipe, which shows the recipe and scrolls to it. Returns true
-- when the list selected it.
local function SelectInList(node)
	local page = ProfessionsFrame and ProfessionsFrame.CraftingPage
	local list = type(page) == "table" and page.RecipeList
	if type(list) ~= "table" or type(list.SelectRecipe) ~= "function" then
		return false
	end
	local p = node.parent
	while type(p) == "table" do
		if type(p.IsCollapsed) == "function" and type(p.SetCollapsed) == "function" then
			local ok, collapsed = pcall(p.IsCollapsed, p)
			if ok and collapsed == true then
				pcall(p.SetCollapsed, p, false)
			end
		end
		p = p.parent
	end
	local d = type(node.GetData) == "function" and node:GetData() or node.data
	local info = type(d) == "table" and d.recipeInfo
	if type(info) ~= "table" then
		return false
	end
	local ok, picked = pcall(list.SelectRecipe, list, info, true)
	return ok and picked ~= nil
end

-- "Learn it from a recipe a vendor sells." for a recipe the list cannot show; "Only Horde vendors
-- sell it: Tunkk, Arathi Highlands." when QuestieDB names only the other side's.
function ns.LearnShort(o)
	local taught = ns.WhereTaught(o.id)
	if taught then
		local spec, first = taught.spec, taught.mine[1]
		if spec and spec.known == false then
			return ("Only %ss can learn it: get %s first (level %s)."):format(spec.who, spec.name, tostring(spec.level or "?"))
		elseif first then
			return "Learn it from a trainer: " .. ns.TeacherText(first) .. "."
		elseif taught.other[1] then
			return ("Only %s trainers teach it: %s."):format(taught.otherSide, ns.TeacherText(taught.other[1]))
		end
	end
	local buy = ns.WhereToBuy(o.id)
	if buy and #buy.mine == 0 and buy.other[1] then
		return ("Only %s vendors sell it: %s."):format(buy.otherSide, ns.SellerText(buy.other[1]))
	end
	local how = HowList(Src(o), HOW_LONG)
	if #how == 0 then
		return "Where it is learned is not in the data."
	end
	return "Learn it from " .. table.concat(how, " or ") .. "."
end

-- The last clicks (ns.db.clicks, 20): the recipe, what the click did ("selected" in the list;
-- "found" in the list but asked of the client; "unread": no list to look in, asked of the client;
-- "hidden" by the search or filters; "unknown": not learned, so not in Forever's list), and what
-- the crafting window showed half a second later. Evidence for the next report on clicks, read
-- from SavedVariables (0.34.3).
local CLICK_LOG = 20
local function LogClick(id, where)
	local log = ns.db.clicks
	if type(log) ~= "table" then
		log = {}
		ns.db.clicks = log
	end
	local e = { id = id, list = where }
	log[#log + 1] = e
	while #log > CLICK_LOG do
		table.remove(log, 1)
	end
	if C_Timer and C_Timer.After then
		C_Timer.After(0.5, function()
			local page = ProfessionsFrame and ProfessionsFrame.CraftingPage
			local form = type(page) == "table" and page.SchematicForm
			local info = type(form) == "table" and Call(form.GetRecipeInfo, form)
			e.showing = type(info) == "table" and Num(info.recipeID) or nil
			e.landed = e.showing == id
		end)
	end
end

-- Opens the row's recipe in the crafting window. Returns false when the list cannot show it.
-- Forever's list never holds a recipe you have not learned: its Camelot
-- Professions.GenerateCraftingDataProvider turns Unlearned off on every rebuild
-- (SetShowUnlearned(GetDefaultShowUnlearned()), false), and its filter menu has no Unlearned
-- entry. So an unknown recipe's click puts the map pin on the nearest vendor of the player's side
-- that sells it (Sellers.lua, 0.36.0), or says how to learn it.
function ns.ShowRecipe(o)
	if o.unknown then
		local buy = ns.WhereToBuy(o.id)
		local s = buy and buy.mine[1]
		if s and ns.PinSeller(s) then
			LogClick(o.id, "pinned")
			UI.Toast(panel, ("Map pin on %s: sells %s."):format(ns.SellerText(s), ns.BookName(s.item) or "its recipe"), "ok")
			return false
		end
		local teacher = not s and ns.PinNearestTeacher(o.id)
		if teacher then
			LogClick(o.id, "pinned")
			UI.Toast(panel, ("Map pin on %s: teaches %s."):format(ns.TeacherText(teacher), o.name or "it"), "ok")
			return false
		end
		local dropper, place = not teacher and ns.PinDropper(o.id)
		if dropper then
			LogClick(o.id, "pinned")
			UI.Toast(panel, ("Map pin on %s%s: drops %s."):format(dropper, place and (", " .. place) or "", o.name or "it"), "ok")
			return false
		end
		LogClick(o.id, "unknown")
		UI.Toast(panel, (o.name or "That recipe") .. ": you have not learned it. " .. ns.LearnShort(o), "warn")
		return false
	end
	local node, searched = ListedRecipe(o.id)
	if searched and not node then
		LogClick(o.id, "hidden")
		UI.Toast(panel, (o.name or "That recipe") .. " is not in the list. " .. HiddenWhy(), "warn")
		return false
	end
	if node then
		OpenCategories(node)
		if SelectInList(node) then
			LogClick(o.id, "selected")
			return true
		end
	end
	LogClick(o.id, node and "found" or "unread")
	SelectRecipe(o.id)
	return true
end

local function BuildRow(parent, i)
	local b = CreateFrame("Button", nil, parent)
	b:SetHeight(40)
	b:SetPoint("TOPLEFT", 0, -(i - 1) * 42)
	b:SetPoint("RIGHT", parent, "RIGHT", 0, 0)
	b.best = UI.Selected(b) -- the cheapest point stands out
	UI.Hover(b)
	b.rank = UI.Text(b, "GameFontNormalSmall", "CENTER")
	b.rank:SetPoint("LEFT", 2, 0)
	b.rank:SetWidth(16)
	b.icon = b:CreateTexture(nil, "ARTWORK")
	b.icon:SetSize(30, 30)
	b.icon:SetPoint("LEFT", 20, 0)
	b.name = UI.Text(b, "GameFontNormal")
	b.name:SetPoint("TOPLEFT", b.icon, "TOPRIGHT", 6, -1)
	b.name:SetPoint("RIGHT", b, "RIGHT", -4, 0)
	b.name:SetWordWrap(false)
	b.cost = UI.Text(b, "GameFontHighlight", "RIGHT")
	b.cost:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", -4, 5)
	b.detail = UI.Text(b, "GameFontHighlightSmall")
	b.detail:SetPoint("BOTTOMLEFT", b.icon, "BOTTOMRIGHT", 6, 1)
	b.detail:SetPoint("RIGHT", b.cost, "LEFT", -6, 0)
	b.detail:SetWordWrap(false)
	b:SetScript("OnEnter", function(self)
		if self.teacher then
			root.TryQuiet(ns, "tooltip", ShowTeacherTip, self, self.teacher, self.where)
		else
			root.TryQuiet(ns, "tooltip", ShowTip, self, self.o)
		end
	end)
	b:SetScript("OnLeave", function()
		if GameTooltip then
			GameTooltip:Hide()
		end
	end)
	b:SetScript(
		"OnClick",
		UI.Safe(function(self)
			if self.teacher then
				-- The player's own click: the game's map pin on the teacher.
				if ns.PinTeacher(self.teacher) then
					UI.Sound("click")
					UI.Toast(panel, "Map pin on " .. self.teacher.name, "ok")
				else
					UI.Toast(panel, "No map pin there: " .. (ns.WhereText(self.teacher) or "place unknown"), "warn")
				end
			elseif self.o then
				UI.Sound("click")
				ns.ShowRecipe(self.o)
			end
		end, ns)
	)
	return b
end

-- Forever's crafting window has a column of profession tabs down its right edge (Camelot
-- Blizzard_ProfessionsFrame.xml: ProfessionsOverviewTab at TOPRIGHT y -60, then the shown
-- rightProfessionTabs below it, each a LargeSideTabButtonTemplate). The panel docks past that
-- column, and its own tab joins the bottom of it. Returns the column's first and lowest shown tab.
local function SideTabs()
	local pf = ProfessionsFrame
	local first = pf and pf.ProfessionsOverviewTab
	if type(first) ~= "table" or type(first.GetWidth) ~= "function" then
		return nil
	end
	local last = first
	if type(pf.rightProfessionTabs) == "table" then
		for _, t in ipairs(pf.rightProfessionTabs) do
			if type(t) == "table" and t ~= tab and type(t.IsShown) == "function" and t:IsShown() then
				last = t
			end
		end
	end
	return first, last
end

local function DockPanel()
	local first = SideTabs()
	local column = first and Num(Call(first.GetWidth, first)) or 0
	panel:ClearAllPoints()
	panel:SetPoint("TOPLEFT", ProfessionsFrame, "TOPRIGHT", column + 2, 0)
end

local function PlaceTab()
	if not tab then
		return
	end
	local _, last = SideTabs()
	tab:ClearAllPoints()
	if last then
		tab:SetPoint("TOPLEFT", last, "BOTTOMLEFT", 0, -2) -- the same step as Blizzard's tabs
	else
		tab:SetPoint("TOPLEFT", ProfessionsFrame, "TOPRIGHT", 4, -60)
	end
end

-- The panel is as tall as its rows: title bar, the rows (40 high, 42 apart), a small margin, and
-- the check box for recipes you do not know.
local PANEL_TOP, PANEL_BOTTOM, ROW_STEP, FOOTER = 30, 8, 42, 24
local PageTip
local CHECK_ROW = 26 -- Check Prices, over the footer while the auction house is open (0.39.0)

-- Plan Route sits on that row too, always (0.62.0); Check Prices joins it at the auction house.
local function PanelHeight(rows)
	return PANEL_TOP + math.max(rows, 1) * ROW_STEP - 2 + PANEL_BOTTOM + FOOTER + CHECK_ROW
end

local UNKNOWN_TIP = "Also ranks the recipes you could learn at your skill but have not: a grey icon, a blue name, "
	.. "and where to learn it. What learning one costs is not counted."
local PRICES_TIP = "Ranks by each material's usual price, the median of up to a week of Market Movers' daily "
	.. "record, instead of what buying the grind's materials costs now. Off: current prices, where a listing far "
	.. "under the usual price is taken for bait and marked low listing."
local CHECK_TIP = "Searches the auction house for the materials of the recipes above, best first (up to 12), and "
	.. "prices each at what the grind's worth costs: the cheapest listings that cover the crafts of the next 10 "
	.. "points, so one cheap listing no longer sets the price. Only searches; it buys nothing. A search of your own "
	.. "in the Buy tab counts too, for 12 hours."

local ROUTE_TIP = "The cheapest expected way from your skill to 300 at your saved prices: what to craft and how "
	.. "many, in parts of 75 points, each with its shopping list and trainer visits, as a checklist. Only plans; it "
	.. "buys nothing."

-- Under the rows: Show recipes you don't know (option unknown).
local function BuildFooter(f)
	local cb = UI.Check(f, 22, function(_, on)
		root.SetOption(ns, "unknown", on)
	end)
	cb:SetPoint("BOTTOMLEFT", 8, 6)
	UI.Tip(cb, function()
		return "Recipes You Don't Know", { UNKNOWN_TIP }
	end)
	local label = UI.Text(f, "GameFontHighlightSmall")
	label:SetPoint("LEFT", cb, "RIGHT", 2, 1)
	label:SetText("Show recipes you don't know")
	f.unknownCheck, f.unknownLabel = cb, label

	-- Usual prices (option prices, 0.38.0): only where Market Movers keeps the record it reads.
	local pc = UI.Check(f, 22, function(_, on)
		root.SetOption(ns, "prices", on and "usual" or "now")
	end)
	pc:SetPoint("BOTTOMRIGHT", -78, 6)
	UI.Tip(pc, function()
		return "Usual Prices", { PRICES_TIP }
	end)
	local plabel = UI.Text(f, "GameFontHighlightSmall")
	plabel:SetPoint("LEFT", pc, "RIGHT", 2, 1)
	plabel:SetText("Usual prices")
	local has = type(root.features.movers) == "table"
	pc:SetShown(has)
	plabel:SetShown(has)
	f.pricesCheck, f.pricesLabel = pc, plabel
end

-- The pager's tooltip: which recipes a click shows.
PageTip = function(dir)
	local page = (panel and panel.page or 1) + dir
	local total = panel and panel.total or 0
	local first = (page - 1) * PANEL_ROWS + 1
	return ("Shows recipes %d to %d of %d. The mouse wheel over the panel turns the pages too."):format(first, math.min(total, first + PANEL_ROWS - 1), total)
end

local function BuildPanel()
	local f = CreateFrame("Frame", root.ID.prefix .. "SkillUpPanel", ProfessionsFrame, "ButtonFrameTemplate")
	f:SetSize(300, PanelHeight(1))
	f:SetClampedToScreen(true)
	f:EnableMouse(true)
	if ButtonFrameTemplate_HidePortrait then
		pcall(ButtonFrameTemplate_HidePortrait, f)
	end
	if f.SetTitle then
		f:SetTitle("Next Skill Point")
	end
	if f.CloseButton and f.CloseButton.HookScript then
		f.CloseButton:HookScript(
			"OnClick",
			UI.Safe(function()
				root.SetOption(ns, "panel", false)
			end, ns)
		)
	end
	-- Just the title bar and the list: the inset where Blizzard's ButtonFrameTemplate_HideAttic and
	-- _HideButtonBar put it (PANEL_INSET_TOP_OFFSET -24, PANEL_INSET_BOTTOM_OFFSET 4). The skill is
	-- on the crafting window's own bar; the rest is in the tooltips.
	local inset = f.Inset
	if type(inset) == "table" and inset.ClearAllPoints then
		inset:ClearAllPoints()
		inset:SetPoint("TOPLEFT", 4, -PANEL_TOP + 6)
		inset:SetPoint("BOTTOMRIGHT", -6, 4)
	end
	local list = CreateFrame("Frame", nil, f)
	list:SetPoint("TOPLEFT", 10, -PANEL_TOP)
	list:SetPoint("BOTTOMRIGHT", -12, PANEL_BOTTOM + FOOTER)
	BuildFooter(f)
	f.list = list
	local check = UI.Button(f, "Check Prices", 140, function()
		ns.StartCheck()
	end)
	check:SetPoint("BOTTOM", -66, PANEL_BOTTOM + FOOTER - 2)
	UI.Tip(check, function()
		return "Check Prices", { CHECK_TIP }
	end)
	check:Hide()
	f.checkButton = check
	local route = UI.Button(f, "Plan Route", 110, function()
		ns.OpenRoute()
	end)
	route:SetPoint("BOTTOM", 0, PANEL_BOTTOM + FOOTER - 2)
	UI.Tip(route, function()
		return "Plan Route", { ROUTE_TIP }
	end)
	f.routeButton = route
	f.rows = {}
	for i = 1, PANEL_ROWS do
		f.rows[i] = BuildRow(list, i)
	end
	-- Pages of 8 (owner, 2026-12-20: "id like to page down and see results 9-16"): < and > at the
	-- title bar's left, and the mouse wheel over the panel. The rank column says where you are.
	local function Pager(text, dir, x)
		local b = UI.Button(f, text, 24, function()
			ns.PanelPage(dir)
		end)
		b:SetHeight(20)
		b:SetPoint("TOPLEFT", x, -2)
		UI.Tip(b, function()
			return dir < 0 and "Earlier Recipes" or "Later Recipes", { PageTip(dir) }
		end)
		b:Hide()
		return b
	end
	f.pageUp = Pager("<", -1, 6)
	f.pageDown = Pager(">", 1, 32)
	f:EnableMouseWheel(true)
	f:SetScript(
		"OnMouseWheel",
		UI.Safe(function(_, delta)
			ns.PanelPage(delta > 0 and -1 or 1)
		end, ns)
	)
	f.message = UI.Text(list, "GameFontDisable", "CENTER")
	f.message:SetPoint("TOPLEFT", 0, -2)
	f.message:SetPoint("BOTTOMRIGHT", 0, 2)
	-- At the cap: the rank to learn, over the teachers in rows 2 and on.
	f.header = UI.Text(list, "GameFontNormal", "CENTER")
	f.header:SetPoint("TOPLEFT", 0, -2)
	f.header:SetPoint("RIGHT", list, "RIGHT", 0, 0)
	f.header:SetHeight(38)
	f.header:Hide()
	UI.ToastAt(f, 0, -36) -- just under the panel, clear of the rows
	-- The kit's open animation; no open sound: the crafting window just played its own.
	f:SetScript("OnShow", function(self)
		local intro = UI.Intro(self)
		if intro then
			pcall(intro.Restart, intro)
		end
		self.fresh = true -- the next fill staggers its rows in
		ns.QueueRefresh()
	end)
	f:Hide() -- shown by UpdatePanel, so even the first show animates
	return f
end

local TAB_TIP = "Ranks your recipes by the gold the next skill point costs: a craft's cost over the points it gives."

local function TabLines()
	return {
		TAB_TIP,
		ResaleText(),
		ScaleText(ns.Scale()),
		Grey(ns.db.panel and "Click to hide the panel." or "Click to show the panel."),
	}
end

local function TogglePanel()
	root.SetOption(ns, "panel", not ns.db.panel)
end

-- A side tab like the profession tabs above it (Blizzard's own template and art). It toggles the
-- panel; the template plays the tab sound. Where the window has no tab column, a plain icon button.
local function BuildTab()
	local ok, t = pcall(CreateFrame, "Frame", nil, ProfessionsFrame, "LargeSideTabButtonTemplate")
	if ok and type(t) == "table" and type(t.Icon) == "table" and type(t.SetCustomOnMouseUpHandler) == "function" then
		t.Icon:SetTexture(ns.tabIcon)
		if type(t.SetFillToInterior) == "function" then
			pcall(t.SetFillToInterior, t, true) -- as the profession tabs: the icon fills the tab
		end
		if type(t.SetChecked) == "function" then
			pcall(t.SetChecked, t, false) -- "selected" belongs to the open profession
		end
		t.tooltipText = "Next Skill Point"
		function t.GetTooltipTextSetupFunction()
			return function(tooltip)
				tooltip:SetText("Next Skill Point")
				for _, line in ipairs(TabLines()) do
					tooltip:AddLine(line, 1, 1, 1, true)
				end
				return true
			end
		end
		t:SetCustomOnMouseUpHandler(UI.Safe(function(_, button, upInside)
			if button == "LeftButton" and upInside ~= false then
				TogglePanel()
			end
		end, ns))
		return t
	end
	local b = UI.IconButton(ProfessionsFrame, 32, ns.tabIcon, TogglePanel)
	UI.Tip(b, function()
		return "Next Skill Point", TabLines()
	end)
	return b
end

-- One line in place of the rows (nil: the rows are showing), and the panel fits what it shows.
-- Check Prices shows only at the auction house; the list makes room for it.
local function SyncCheck()
	local on = ns.enabled and ns.AuctionOpen() and true or false
	panel.checkShown = on
	panel.checkButton:SetShown(on)
	panel.list:SetPoint("BOTTOMRIGHT", -12, PANEL_BOTTOM + FOOTER + CHECK_ROW)
	panel.routeButton:ClearAllPoints()
	panel.routeButton:SetPoint("BOTTOM", on and 66 or 0, PANEL_BOTTOM + FOOTER - 2)
	local prof = ns.OpenProfession()
	panel.routeButton:SetShown(prof ~= nil and ns.Routable(prof.line))
	if not ns.Checking() then
		panel.checkButton:SetText("Check Prices")
	end
end

-- The pager shows when the ranking runs past one page.
local function SyncPager(total)
	local pages = math.max(1, math.ceil(total / PANEL_ROWS))
	panel.total, panel.pages = total, pages
	panel.page = math.min(math.max(panel.page or 1, 1), pages)
	local on = pages > 1
	panel.pageUp:SetShown(on)
	panel.pageDown:SetShown(on)
	UI.Enable(panel.pageUp, panel.page > 1)
	UI.Enable(panel.pageDown, panel.page < pages)
end

-- Turns the panel's page (the < and > buttons, the mouse wheel).
function ns.PanelPage(dir)
	if not (panel and panel:IsShown()) then
		return
	end
	local page = math.min(math.max((panel.page or 1) + dir, 1), panel.pages or 1)
	if page == panel.page then
		return
	end
	panel.page = page
	panel.paged = true
	ns.RefreshPanel()
end

local function Fit(rows, message)
	panel.message:SetText(message or "")
	panel.message:SetShown(message ~= nil)
	panel.rowsShown = rows
	panel:SetHeight(PanelHeight(rows))
end

function ns.UpdateCheckButton()
	if panel then
		SyncCheck()
		panel:SetHeight(PanelHeight(panel.rowsShown or 1))
	end
	if ns.SyncRouteCheck then
		ns.SyncRouteCheck()
	end
end

-- Check Prices: the click, /kwu check. Returns what it told the player.
function ns.StartCheck()
	if not ns.AuctionOpen() then
		ns:Print("Check Prices searches the auction house: open it first, with a profession's crafting window.")
		return "closed"
	end
	local list = panel and panel:IsShown() and panel.list.ranked or ns.Rank()
	if type(list) ~= "table" then
		ns:Print("Open a profession's crafting window first: Check Prices searches the materials of its recipes.")
		return "noprof"
	end
	local n, why = ns.CheckPrices(list)
	if why == "busy" then
		return "busy"
	elseif n == 0 then
		if panel then
			UI.Toast(panel, "Checked in the last 10 minutes")
		end
		return "fresh"
	end
	return n
end

function ns.OnCheckStep(done, total)
	if panel then
		panel.checkButton:SetText(("Checking %d of %d"):format(done, total))
	end
	if ns.RouteCheckStep then
		ns.RouteCheckStep(done, total)
	end
end

function ns.OnCheckDone(n)
	if panel then
		panel.checkButton:SetText("Check Prices")
		if n and n > 0 then
			UI.Toast(panel, ("Checked %d %s"):format(n, n == 1 and "material" or "materials"))
		end
	end
	ns.QueueRefresh()
	if ns.RouteCheckDone then
		root.Try(ns, "route", ns.RouteCheckDone, n)
	end
end

local TEACHER_ROWS = 3

-- At the cap, in place of the recipes: the rank to learn next and who teaches it, nearest first.
-- A click on one puts the game's map pin on them.
local function ShowTeachers(prof, fresh)
	local where = ns.WhereToLearn(prof.line, prof.max, prof.name, TEACHER_ROWS)
	if where == "top" then
		Fit(1, ("|cffff9955At %d: the top rank. No point can come.|r"):format(prof.max))
		return
	end
	if type(where) ~= "table" or #where.list == 0 then
		Fit(1, "|cffff9955At your cap: train the next rank.|r")
		return
	end
	panel.header:SetText(("|cffff9955At your cap: learn %s.|r\n"):format(where.name) .. Grey("Nearest first. Click one for a map pin."))
	panel.header:Show()
	local icon = C_Spell and Num(Call(C_Spell.GetSpellTexture, where.rank.spell)) or ns.icon
	local shown = 0
	for i = 1, math.min(TEACHER_ROWS, #where.list) do
		local s = where.list[i]
		local row = panel.rows[i + 1]
		row.teacher, row.where = s, where
		row.rank:SetText("")
		local own = s.kind == "V" and C_Item and Num(Call(C_Item.GetItemIconByID, s.item))
		UI.SetIcon(row.icon, own or icon)
		row.name:SetText(s.name)
		row.cost:SetText(s.yards and Map.Yards(s.yards) or "")
		local bits = { s.place or Grey("place unknown") }
		if s.kind == "V" then
			bits[#bits + 1] = Grey("sells the book")
		elseif s.kind == "Q" then
			bits[#bits + 1] = Grey("a quest")
		end
		if s.level and where.level and s.level > where.level then
			bits[#bits + 1] = ("|cffff5555level %d|r"):format(s.level)
		end
		row.detail:SetText(table.concat(bits, Grey("  ")))
		row.used = true
		row:Show()
		if fresh then
			UI.FadeIn(row, i * 0.04)
		end
		shown = shown + 1
	end
	Fit(shown + 1, nil)
end

local function FillPanel()
	local list, prof = ns.Rank()
	panel.list.ranked = list -- what Check Prices searches
	SyncCheck()
	local fresh = panel.fresh
	panel.fresh = false
	local flash = ns.flashRecipe
	ns.flashRecipe = nil
	panel.unknownCheck:SetChecked(ns.db.unknown and true or false)
	if type(panel.pricesCheck) == "table" then
		panel.pricesCheck:SetChecked(ns.db.prices == "usual")
		-- Only where Market Movers is on to keep its record (in the bundle).
		local has = ns.HasUsual()
		panel.pricesCheck:SetShown(has)
		panel.pricesLabel:SetShown(has)
	end
	for _, row in ipairs(panel.rows) do
		row.o, row.teacher, row.where, row.used = nil, nil, nil, false
		row.best:Hide()
		row.icon:SetDesaturated(false)
	end
	panel.header:Hide()
	local paged = panel.paged
	panel.paged = false
	if not prof then
		SyncPager(0)
		Fit(1, "Open a crafting profession.")
		return
	end
	if prof.max and prof.max > 0 and prof.lvl >= prof.max then
		SyncPager(0)
		ShowTeachers(prof, fresh)
		return
	end
	-- Keep the order on screen unless a recipe has clearly earned a higher place. A fresh panel or
	-- another profession starts from the plain ranking, on its first page.
	local same = not fresh and panel.orderLine == prof.line
	local prev = same and panel.order or nil
	list, panel.order = ns.Steady(list or {}, prev)
	panel.orderLine = prof.line
	if not same then
		panel.page = 1
	end
	SyncPager(#(list or {}))
	local first = (panel.page - 1) * PANEL_ROWS
	local shown = 0
	for k = 1, PANEL_ROWS do
		local i = first + k
		local o = list[i]
		if not o then
			break
		end
		local row = panel.rows[k]
		row.o = o
		row.rank:SetText(o.perPoint and not o.unknown and ("|cffffd100" .. i .. "|r") or Grey(tostring(i)))
		UI.SetIcon(row.icon, o.icon or ns.icon)
		row.icon:SetDesaturated(o.unknown and true or false)
		row.name:SetText(o.unknown and Blue(o.name or "?") or (o.name or "?"))
		row.cost:SetText(PerPointText(o))
		local bits = {}
		if o.unknown then
			bits[1] = ns.UnknownTag(o)
		end
		local odds = ns.OddsText(o)
		if odds then
			bits[#bits + 1] = odds
		end
		if o.craft and o.craft.net then
			-- Below zero: the result sells for more than its reagents cost, so the craft pays.
			local net = o.craft.net
			bits[#bits + 1] = (net < 0 and ("|cff33ff99+" .. root.Money(-net) .. "|r") or root.Money(net)) .. Grey(" a craft")
		end
		if o.craft and o.craft.stale then
			bits[#bits + 1] = "|cffff9955old prices|r"
		elseif o.craft and o.craft.short then
			bits[#bits + 1] = "|cffff9955not enough listed|r"
		elseif o.craft and o.craft.low then
			bits[#bits + 1] = "|cffff9955low listing|r"
		end
		local have = not o.unknown and C_TradeSkillUI and Num(Call(C_TradeSkillUI.GetCraftableCount, o.id))
		if have and have > 0 then
			bits[#bits + 1] = Grey("[" .. have .. "]")
		end
		row.detail:SetText(table.concat(bits, Grey("  ")))
		row.best:SetShown(i == 1 and o.perPoint ~= nil)
		row.used = true
		row:Show()
		if fresh or paged then
			UI.FadeIn(row, (k - 1) * 0.04) -- rows arrive one after another
		elseif flash and o.id == flash then
			UI.Flash(row.cost) -- the recipe just crafted: its numbers moved
		end
		shown = shown + 1
	end
	if shown == 0 then
		Fit(1, ns.db.unknown and "No recipe you know or could learn here can give a point." or "No learned recipe here can give a point.")
	else
		Fit(shown, nil)
	end
end

-- Refills the rows in place. Until 0.34.3 every refresh hid all the rows and showed them again,
-- and the client drops a click whose button is hidden while the mouse is down. Refreshes come on
-- every bag change (each craft), each auction scan and each item the client loads, so clicks were
-- lost now and then (owner, 2026-12-05: "doesnt respond to clicks well"). Now only rows left
-- unused are hidden, and a row whose tooltip is up gets its new content.
function ns.RefreshPanel()
	if not (panel and panel:IsShown()) then
		return
	end
	FillPanel()
	for _, row in ipairs(panel.rows) do
		if not row.used then
			row:Hide()
		elseif GameTooltip and Call(GameTooltip.IsOwned, GameTooltip, row) == true then
			local enter = row:GetScript("OnEnter")
			if enter then
				enter(row)
			end
		end
	end
end

function ns.QueueRefresh()
	if refreshQueued or not (panel and panel:IsShown()) then
		return -- one refresh at a time, and only for a panel on screen
	end
	if not (C_Timer and C_Timer.After) then
		root.Try(ns, "panel", ns.RefreshPanel)
		return
	end
	refreshQueued = true
	C_Timer.After(0.2, function()
		refreshQueued = false
		root.Try(ns, "panel", ns.RefreshPanel)
	end)
end

function ns.UpdatePanel()
	if not ProfessionsFrame then
		return
	end
	local want = ns.enabled and ns.db.panel and ProfessionsFrame:IsShown()
	if want and not panel then
		panel = BuildPanel()
	end
	if not tab and ns.enabled then
		tab = BuildTab()
		if type(ProfessionsFrame.RefreshRightTabs) == "function" and hooksecurefunc then
			-- Learning or dropping a profession changes the column; follow its new bottom.
			hooksecurefunc(ProfessionsFrame, "RefreshRightTabs", function()
				pcall(PlaceTab)
			end)
		end
	end
	if panel then
		if want then
			DockPanel()
		end
		panel:SetShown(want and true or false)
	end
	if tab then
		PlaceTab()
		tab:SetShown(ns.enabled and true or false)
	end
	if want then
		ns.QueueRefresh()
	end
end

function ns.Panel()
	return panel
end

-- -------------------------------------------------------------------- hooking the window

local hooked = false
function ns.SetupProfessions()
	if hooked then
		return true
	end
	local box = RecipeBox()
	if not (box and ScrollUtil and ScrollUtil.AddInitializedFrameCallback) then
		return false
	end
	hooked = true
	ScrollUtil.AddInitializedFrameCallback(box, UI.Safe(DecorateRow, ns), ns, false)
	-- Since 70938 a row's [n] craftable count can change without its setup running again (spending a
	-- talent point with the window open): redraw a frame later so the name stays clear of the odds.
	if type(EventRegistry) == "table" and type(EventRegistry.RegisterCallback) == "function" then
		pcall(EventRegistry.RegisterCallback, EventRegistry, "ProfessionsRecipeListMixin.Event.RefreshCraftableCount", function()
			C_Timer.After(0, function()
				root.TryQuiet(ns, "recipe list", ns.RedecorateRows)
			end)
		end, ns)
	end
	ns.RedecorateRows()
	return true
end

-- -------------------------------------------------------------------- definition

ns.title = "Skill-Up Odds"
ns.description = "In the crafting window: the chance each recipe gives a skill point, and a Next Skill Point panel that "
	.. "ranks your recipes by the gold a point costs. Blizzard never published the chance, so it runs from 100% at yellow "
	.. "to 8% just before grey (the common straight line, lifted near grey to fit 1,100 measured crafts), tuned by "
	.. "every yellow or green craft on your characters. Turn on Show Recipes You Don't Know to rank the recipes you "
	.. "could learn now as well, marked and with where to learn them: with QuestieDB installed, the vendors of your "
	.. "side that sell the recipe, nearest first, and a click puts a map pin on one. At your skill cap the panel names the rank to "
	.. "learn next and the nearest who teach it, with a map pin a click away. On a recipe's tooltip, Craft Profit "
	.. "says what one craft earns: the crafted item's price less its materials. Auction prices come from Auctionator. "
	.. "At the auction house, Check Prices under the panel searches the materials and prices each at what the grind's "
	.. "worth costs, cheapest listings first, so one cheap listing does not set the price. With Market Movers on (the "
	.. "bundle), a listing far under the usual price is marked low listing and priced at the usual, and Auction "
	.. "Prices can rank by the usual price (the median of a week) instead. The panel pages past its first 8 recipes. A "
	.. "recipe you don't know says who drops it and where, and whether it binds when picked up. Plan Route under the "
	.. "panel plans the cheapest expected way from your skill to the skill you pick (up to 300) at your saved prices: "
	.. "what to craft and how many, in parts of 75 points, each with its shopping list and trainer visits, as a "
	.. "checklist that ticks itself as you go: a Spend and a Net column, buying priced along the auction's listings "
	.. "after Check Prices, and the auction price of what you make fading a little with each one more you sell. "
	.. "Click an item on it at the auction house to search for it."
ns.icon = "Interface\\Icons\\Trade_BlackSmithing"
-- The Next Skill Point tab sits in the column of profession tabs, so it must not wear a profession's
-- icon (the anvil read as a second Blacksmithing tab; owner, 2026-11-15). A plus: "+1 skill point".
-- In the 1.60.1.70938 client (ManifestInterfaceData, fileID 135769).
ns.tabIcon = "Interface\\Icons\\Spell_ChargePositive"
ns.blurb = "Skill-up odds, the cheapest next point, and where to learn"
ns.options = {
	{
		key = "list",
		type = "toggle",
		label = "Show Odds In The Recipe List",
		tooltip = "Puts the skill-up chance beside each recipe's arrow. Hover it for how it is worked out and what a point costs.",
		default = true,
	},
	{
		key = "panel",
		type = "toggle",
		label = "Show The Next Skill Point Panel",
		tooltip = "Docks a panel beside the crafting window that ranks your learned recipes by the gold a skill point costs on average. At your skill cap it names the next rank and who teaches it, nearest first.",
		default = true,
	},
	{
		key = "unknown",
		type = "toggle",
		label = "Show Recipes You Don't Know",
		tooltip = "Adds the recipes you could learn at your skill but have not to the Next Skill Point panel, ranked by the same odds and costs, with a grey icon, a blue name and where to learn them. With QuestieDB installed, it names the vendors of your side that sell the recipe, nearest first, and leaves out a recipe only the other side's vendors sell; click one of these recipes for a map pin on the nearest. What learning one costs is not counted. The check box under the panel turns this on and off as well.",
		default = false,
	},
	{
		key = "prices",
		type = "choice",
		label = "Auction Prices",
		tooltip = "Current: what buying the materials for the next 10 points costs now. A material searched at the "
			.. "auction house (Check Prices under the panel, or your own search) is priced at its cheapest listings "
			.. "that cover them; another at its lowest listing, unless that is far under its usual price: then it is "
			.. "taken for a lone low listing, priced at the usual and marked low listing. "
			.. "Usual: the median of up to a week of daily prices, so one cheap or costly listing does not reorder the "
			.. "panel. The usual price comes from Market Movers' record (the Krool World Forever bundle with Market "
			.. "Movers on) and needs a scan before today; until then the current price stands in. The check box under "
			.. "the panel switches this as well.",
		default = "now",
		choices = {
			{ value = "now", label = "Current" },
			{ value = "usual", label = "Usual (Median Of A Week)" },
		},
	},
	{
		key = "profit",
		type = "toggle",
		label = "Show Craft Profit On Recipe Tooltips",
		tooltip = "On a recipe's tooltip (Plans, Patterns, Formulas and the like), under its Vendor and Auction lines: "
			.. "what one craft earns. That is the crafted item's Auctionator price after the 5% cut, or its vendor price "
			.. "when that is more, less its materials at the cheaper of their auction and vendor prices. Gear counts at "
			.. "its auction price here, where one listing can set it.",
		default = true,
	},
	{
		key = "resale",
		type = "toggle",
		label = "Subtract What The Result Sells For",
		tooltip = "Takes the crafted item's vendor price off the cost of a craft.",
		default = true,
	},
	{
		key = "resaleAH",
		type = "toggle",
		label = "Value The Result At Auction",
		tooltip = "Uses the crafted item's Auctionator price (after the 5% cut) when it beats the vendor price and is at most 3 days old, for results that stack, like potions and bars. A craft that sells for more than its reagents shows in green. Turn it off if you vendor what you craft.",
		default = true,
	},
	{
		key = "resaleGear",
		type = "toggle",
		label = "Value Gear At Auction Too",
		tooltip = "Also uses the auction price for a result that does not stack, like armor, weapons and bags, at no more than its usual price when Market Movers knows it. One listing can set the price of such an item, and it sells slower: turn this off to count gear at the vendor price.",
		default = true,
	},
	{
		key = "routeVendor",
		type = "toggle",
		label = "Route: Buy Vendor Recipes",
		tooltip = "Lets Plan Route take up a recipe you buy from a vendor, at the vendor's price, up to Route: Most To Pay For A Recipe. Off: the route uses only the recipes you know and the ones trainers teach (and auction recipes when that is on).",
		default = true,
	},
	{
		key = "routeAuction",
		type = "toggle",
		label = "Route: Buy Recipes At Auction",
		tooltip = "Lets Plan Route take up a recipe that drops, or one no vendor of yours sells, when Auctionator has a price for its recipe item, at that price, up to Route: Most To Pay For A Recipe. Off by default: one listing may be all there is.",
		default = false,
	},
	{
		key = "routeMax",
		type = "range",
		label = "Route: Most To Pay For A Recipe (Gold)",
		tooltip = "The most Plan Route pays for a recipe item, from a vendor or at auction. A dearer one is left out of the route. Trainer fees are not limited.",
		default = 10,
		min = 1,
		max = 100,
		step = 1,
	},
	{
		key = "learn",
		type = "toggle",
		label = "Measure Your Crafts",
		tooltip = "Records each craft's skill before and after, account-wide. Your yellow and green crafts tune the odds.",
		default = true,
	},
}
ns.slash = { "/kwu", "/skillup" }

local function CounterText(c)
	if c.n == 0 then
		return Grey("none yet")
	end
	local lo, hi = ns.Wilson(c.up, c.n)
	return ("%d of %d gave a point (%s, likely %s-%s)"):format(c.up, c.n, Pct(c.up / c.n), Pct(lo), Pct(hi))
end

local function PrintTable()
	local st, S = ns.Stats(), ns.Scale()
	ns:Print(ScaleText(S))
	if S.n > 0 then
		print(("  %d yellow and green crafts gave %d points; the curve expected %d."):format(S.n, S.pts, Round(S.exp)))
	end
	print("  Measured, by where your skill was between a recipe's yellow and grey:")
	print("  " .. Hex("orange", "orange") .. ": " .. CounterText(st.orange))
	local empty = {}
	for i = 1, ns.BINS do
		local c = st.bins[i]
		if c.n > 0 then
			local band = (i <= ns.BINS / 2) and "yellow" or "green"
			print("  " .. Hex(band, ns.BinRange(i)) .. ": " .. CounterText(c) .. Grey(("; the curve expected %d"):format(Round(ns.Expected(c)))))
		else
			empty[#empty + 1] = ns.BinRange(i)
		end
	end
	if #empty > 0 then
		print("  " .. Grey("no crafts yet at " .. table.concat(empty, ", ")))
	end
	print("  " .. Hex("grey", "grey") .. ": " .. CounterText(st.grey))
end

local function PrintStatus()
	local st = ns.Stats()
	local vendors = 0
	for _ in pairs(ns.db.vendor) do
		vendors = vendors + 1
	end
	ns:Print(("recipe data from build %s; %d crafts logged, %d skipped (no reading before the cast, capped), %d where the arrow disagreed."):format(
		tostring(ns.Data and ns.Data.build),
		#st.log,
		st.skipped,
		st.mismatch
	))
	print(("  skill read through: %s; vendor prices known: %d; Auctionator: %s"):format(
		tostring(ns.source or "not yet"),
		vendors,
		not root.HasAuctionator() and "no" or ns.auctionHooked and "yes, the panel refreshes after its scans" or "yes"
	))
	local prof = ns.OpenProfession()
	if prof then
		print(("  open now: %s %d / %d (bonus %d)"):format(prof.name or "?", prof.lvl, prof.max or 0, prof.mod or 0))
	end
	local npcs, ranks = ns.TaughtCount()
	print(("  trainer data from build %s; trainer windows added %d ranks at %d trainers"):format(tostring(ns.Trainers and ns.Trainers.build), ranks, npcs))
	local miss = ns.db.taughtMiss
	if type(miss) == "table" then
		print(("  a trainer's rank it could not name: %q %q (NPC %s)"):format(tostring(miss.name), tostring(miss.sub), tostring(miss.npc)))
	end
	if ns.last then
		print(("  last craft: recipe %d at %d, +%d (%s)"):format(ns.last.id, ns.last.before, ns.last.gain, tostring(ns.last.band)))
	end
end

function ns.OnSlash(msg)
	msg = strtrim(msg or ""):lower()
	if msg == "options" or msg == "config" then
		root.OpenSettings(ns)
	elseif msg == "status" then
		PrintStatus()
	elseif msg == "panel" then
		root.SetOption(ns, "panel", not ns.db.panel)
	elseif msg == "unknown" then
		root.SetOption(ns, "unknown", not ns.db.unknown)
		ns:Print(ns.db.unknown and "the panel also ranks recipes you could learn now." or "the panel ranks the recipes you know only.")
	elseif msg == "prices" or msg == "usual" then
		if not ns.HasUsual() then
			ns:Print("usual prices come from Market Movers' record: the Krool World Forever bundle, with Market Movers on.")
			return
		end
		root.SetOption(ns, "prices", ns.db.prices == "usual" and "now" or "usual")
		ns:Print(
			ns.db.prices == "usual" and "costs use usual prices (the median of up to a week)."
				or "costs use current prices: what buying the next 10 points' materials costs."
		)
	elseif msg == "check" then
		ns.StartCheck()
	elseif msg == "route" then
		ns.OpenRoute()
	elseif msg == "help" then
		ns:Print(
			"/kwu - the measured odds; /kwu status; /kwu panel shows or hides the Next Skill Point panel; /kwu unknown adds or removes recipes you don't know; /kwu prices switches between current and usual prices; /kwu check searches the materials at the open auction house; /kwu route plans the way to 300; /kwu options."
		)
	else
		PrintTable()
	end
end

function ns.HubStatus()
	local st, S = ns.Stats(), ns.Scale()
	local total = S.n + st.orange.n + st.grey.n
	if total == 0 then
		return "|cffff9955No crafts measured yet: craft a yellow or green recipe|r"
	end
	if S.n == 0 then
		return ("%d crafts measured; none yellow or green yet"):format(total)
	end
	return ("%d crafts measured; the odds run %s"):format(total, Shift(S.k))
end

-- -------------------------------------------------------------------- lifecycle

function ns.OnRecorded(last)
	ns.flashRecipe = last and last.id
	ns.ForgetProfession()
	ns.QueueRefresh()
end

-- Usual prices need Market Movers' record: in the bundle, with Market Movers on.
function ns.HasUsual()
	local M = root.features and root.features.movers
	return type(M) == "table" and M.enabled and true or false
end

function ns.OnLoad()
	ns.db.vendor = type(ns.db.vendor) == "table" and ns.db.vendor or {}
	ns.LoadDepth()
	-- A build without Market Movers (KW Skill-Up Odds) has no usual price: no Auction Prices setting.
	if type(root.features.movers) ~= "table" then
		for i = #ns.options, 1, -1 do
			if ns.options[i].key == "prices" then
				table.remove(ns.options, i)
			end
		end
		ns.db.prices = "now"
	end
	ns.Stats()
	-- Value The Result At Auction is on by default since 0.28.0. An "off" saved before that cannot be
	-- told from the old default, so it is turned on once; turning it off afterwards sticks.
	if ns.db.auctionDefault ~= 1 then
		ns.db.auctionDefault = 1
		root.SetOption(ns, "resaleAH", true)
	end
	-- Value Gear At Auction Too is on by default since 0.42.3 (owner: "just using vendor for gear
	-- feels wrong"); the old default "off" is turned on once, and turning it off afterwards sticks.
	if ns.db.gearDefault ~= 1 then
		ns.db.gearDefault = 1
		root.SetOption(ns, "resaleGear", true)
	end
	-- A scan that lands while the crafting window is open re-prices the panel at once.
	-- Skill-Up's own record of what recipes make (Market.lua, 0.63.0) takes each full scan first.
	ns.WatchBrowse()
	ns.auctionHooked = root.OnAuctionPrices(function()
		if ns.enabled then
			root.TryQuiet(ns, "market record", ns.RecordMarket)
			ns.QueueRefresh()
		end
	end)
	ns:RegisterEvent("UNIT_SPELLCAST_START", function(_, unit, guid, spellID)
		ns.OnCastStart(unit, guid, spellID)
	end)
	ns:RegisterEvent("UNIT_SPELLCAST_SUCCEEDED", function(_, unit, guid, spellID)
		ns.OnCastSucceeded(unit, guid, spellID)
	end)
	ns:RegisterEvent("SKILL_LINES_CHANGED", function()
		ns.OnSkillChanged()
		ns.ForgetProfession()
		ns.QueueRefresh()
		root.Try(ns, "route", ns.RefreshRoute)
	end)
	ns:RegisterEvent("TRADE_SKILL_LIST_UPDATE", function()
		ns.OnSkillChanged()
		ns.ForgetProfession()
		ns.QueueRefresh()
		root.Try(ns, "route", ns.RefreshRoute)
	end)
	ns:RegisterEvent("ADDON_LOADED", function(_, name)
		if name == "Blizzard_Professions" then
			ns.SetupProfessions()
		end
	end)
	ns:RegisterEvent("TRADE_SKILL_SHOW", function()
		ns.SetupProfessions()
		ns.ForgetProfession()
		ns.UpdatePanel()
	end)
	ns:RegisterEvent("TRADE_SKILL_DATA_SOURCE_CHANGED", function()
		ns.ForgetProfession()
		ns.QueueRefresh()
	end)
	-- A profession trainer's window says which rank they teach (NextRank.lua).
	ns:RegisterEvent("TRAINER_SHOW", function()
		root.Try(ns, "trainer", ns.LearnTrainer)
	end)
	ns:RegisterEvent("TRADE_SKILL_CLOSE", function()
		if panel then
			panel:Hide()
		end
	end)
	ns:RegisterEvent("BAG_UPDATE_DELAYED", function()
		if panel and panel:IsShown() then
			ns.QueueRefresh()
		end
		root.Try(ns, "route", ns.RefreshRoute) -- the shopping list's counts
	end)
	-- A result the client had not cached was valued at nothing: re-price once it arrives. An item
	-- the server has no answer for ends the wait without a refresh, or the two would chase each other.
	ns:RegisterEvent("GET_ITEM_INFO_RECEIVED", function(_, itemID, success)
		local id = Num(itemID)
		if id and ns.waiting and ns.waiting[id] then
			ns.waiting[id] = nil
			local secret = issecretvalue ~= nil and issecretvalue(success)
			if secret or success ~= false then
				ns.QueueRefresh()
				root.Try(ns, "route", ns.RefreshRoute) -- a name it showed as "item <id>"
			end
		end
	end)
	ns:RegisterEvent("MERCHANT_SHOW", function()
		if ns.LearnMerchant() > 0 then
			ns.QueueRefresh()
		end
	end)
end

function ns.OnEnable()
	ns.HookProfit()
	ns.SetupProfessions()
	ns.UpdatePanel()
	ns.RedecorateRows()
end

function ns.OnDisable()
	ns.UpdatePanel()
	ns.RedecorateRows()
	ns.CloseRoute()
end

function ns.OnOptionChanged(key)
	if key == "list" then
		ns.RedecorateRows()
	elseif key == "panel" then
		ns.UpdatePanel()
	elseif key == "routeVendor" or key == "routeAuction" or key == "routeMax" then
		ns.OnRouteOption()
	else
		ns.QueueRefresh()
		ns.RedecorateRows()
	end
end
