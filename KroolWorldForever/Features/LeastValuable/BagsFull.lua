-- Bags Full card for Least Valuable. When a full bag stops a pickup ("Inventory is full", "No room
-- to loot") a small card shows your least valuable item, priced exactly as the bag mark prices it
-- (ns.Scan), and what the loot is worth, so you can decide what is worth making room for.
--
-- Nothing here acts by itself: no event, timer or scan ever picks up, drops, deletes, sells, uses
-- or loots. (Owner, 2026-11-12: "i definitely dont want auto delete anywhere".) The two actions
-- are buttons the player clicks: Delete and Use.
--
-- The Delete button (owner's request, 2026-11-18): it deletes the item the card
-- shows, and only from the player's own click on the card. DeleteNow is the only place that calls
-- PickupContainerItem, DeleteCursorItem or ClearCursor, and only the two click handlers reach it.
-- It asks first (option Confirm Before Deleting; a rare or better item always asks), reads the
-- slot again before it touches it, and never deletes what the cursor already held. Option Delete
-- Button On The Card takes the button away.
--
-- The Use button (owner's request, 2026-12-04: "could disable when it doesnt work, but yea lets try
-- it"): when the card's item is a potion, elixir, flask or scroll this character can use, a Use
-- button on the hint line uses one, on the player's click. Using an item is protected, so the
-- click lands on a SecureActionButtonTemplate button laid over it ("item" = "bag slot", the call a
-- right-click in the bags makes, on the player): the game uses the item, the addon only points the
-- button. The game locks that button in combat, so combat hides it (PLAYER_REGEN_DISABLED, which
-- comes before the lockdown starts, and a "[combat] hide" visibility driver) and the card's Use
-- greys out until the fight ends. It is parented to UIParent and placed by position, never
-- anchored to the card, so the card never becomes protected. Option Use Button On The Card takes
-- it away.
--
-- The card docks beside the loot window when there is one, else it sits near the top of the screen
-- (herbs, quest objects and mail have no loot window). It keeps off the open default bags: when
-- its place would cover one, it goes beside them. A card the player drags stays put until it
-- closes. It hides when the loot window closes, when a bag slot frees up, and when the feature or
-- the option is turned off.
--
-- Special bags (0.30.7; 0.30.6 had the reagent bag alone): a reagent bag takes only crafting
-- reagents, a specialty bag (herb, mining, skinning, enchanting, soul) only its own bag family.
-- Forever's reagent bag slot (bag 5) holds any of them: reagent, soul and mining bags at least
-- (guides; the owner, 2026-12-02). Their free slots do not stop the card. A special bag's items
-- are candidates only when deleting one makes room (the bag is full, and the loot all fits it or
-- an item in a general bag can move in), and the card says which to move. With room in one
-- already, the card says that moving an item there is enough.

local _, root = ...
local ns = root.Feature("leastvaluable")
local UI = root.UI

-- 262 until 0.30.6 (the hint line above the verdict), 280 until 0.30.7 (room for a bag's name
-- in it: "into your Apprentice's Skinning Satchel" takes the hint to two lines)
local W, H = 330, 292
local GREEN, RED, GREY, GOLD = "|cff55ff55", "|cffff7755", "|cffaaaaaa", "|cffffd27f"
local UNCOMMON = 2
local RARE = 3 -- a rare or better item always asks before it is deleted
local GAP = 8 -- between the card and the bags it keeps off
local BIND_ON_PICKUP = 1
-- The same coin the bag mark uses (LeastValuable.lua, MARK_ATLAS).
local MARK_ATLAS, MARK_SIZE = "coin-copper", 15
local USE_W = 52 -- the Use button, at the right end of the hint line
local USE_BUTTON = root.ID.prefix .. "BagsFullUse" -- the secure button laid over it

local function Secret(v)
	return issecretvalue ~= nil and issecretvalue(v) and true or false
end

-- pcall for a function that may be missing: false when it is.
local function Call(fn, ...)
	if type(fn) ~= "function" then
		return false
	end
	return pcall(fn, ...)
end

local state = { list = {}, idx = 1 } -- list: the bag candidates, cheapest first
local ui -- the card and its parts, nil until built
local lootOpen = false
local waiting = {} -- item ids the card waits on for GET_ITEM_INFO_RECEIVED
local useBtn, useFor -- the secure Use button (nil until built) and the candidate it points at
local fighting = false -- from PLAYER_REGEN_DISABLED to PLAYER_REGEN_ENABLED
local SyncUse, HideUse -- forward: the Use button

-- Combat, from the moment PLAYER_REGEN_DISABLED fires (the lockdown starts just after it).
local function InCombat()
	if fighting then
		return true
	end
	local ok, v = Call(InCombatLockdown)
	return ok and v == true
end

-- -------------------------------------------------------------------- reading

local CONTAINER, REAGENT_CONTAINER = 1, 11 -- Enum.ItemClass.Container, Enum.ItemContainerSubclass.Reagent

-- Whether two bag family masks share a bit. Arithmetic: the addon uses no bit library.
local function Overlap(a, b)
	if type(a) ~= "number" or type(b) ~= "number" then
		return false
	end
	while a > 0 and b > 0 do
		if a % 2 == 1 and b % 2 == 1 then
			return true
		end
		a, b = math.floor(a / 2), math.floor(b / 2)
	end
	return false
end

-- Whether the bag in a bag slot is a reagent bag (class 1, subclass 11). Forever's reagent bags
-- have bag family 0 like a plain bag (ItemSparse, 71139), so only the bag item tells them apart.
-- Unreadable: yes in the reagent bag slot (a family 0 bag there is a reagent bag), else no.
local function IsReagentBag(bag)
	local okI, inv = Call(C_Container and C_Container.ContainerIDToInventoryID, bag)
	if okI and not Secret(inv) and type(inv) == "number" then
		local okE, id = Call(GetInventoryItemID, "player", inv)
		if okE and not Secret(id) and type(id) == "number" then
			local okT, _, _, _, _, _, class, sub = Call(C_Item and C_Item.GetItemInfoInstant, id)
			if okT and not Secret(class) and not Secret(sub) and type(class) == "number" then
				return class == CONTAINER and sub == REAGENT_CONTAINER
			end
		end
	end
	return bag == ns.REAGENT_BAG
end

-- Every bag the mark scans, by what it takes. Returns:
--   general: bag -> true. Bag family 0 (the second return of GetContainerNumFreeSlots) and not a
--     reagent bag: any loot fits.
--   free: the general bags' free slots, or nil when one will not say (then the card cannot tell
--     full from not). The reagent bag slot never holds a general bag, so it cannot make this nil.
--   special: the other bags with slots, in bag order: { bag, free, family, reagent, name }. A
--     reagent bag (reagent = true) takes crafting reagents; a specialty bag the items sharing its
--     bag family (herbs 0x20, enchanting 0x40, mining 0x400, skinning 0x2000000, soul shards 0x4).
local function Layout()
	local general, special, free = {}, {}, 0
	local C = C_Container
	if not (C and C.GetContainerNumFreeSlots) then
		return general, nil, special
	end
	for _, bag in ipairs(ns.Bags()) do
		local ok, f, family = Call(C.GetContainerNumFreeSlots, bag)
		if not ok or Secret(f) or Secret(family) or type(f) ~= "number" then
			if bag ~= ns.REAGENT_BAG then
				free = nil
			end
		else
			family = type(family) == "number" and family or 0
			if family == 0 and (bag == 0 or not IsReagentBag(bag)) then
				general[bag] = true
				free = free and free + f
			else
				local okN, n = Call(C.GetContainerNumSlots, bag)
				if okN and not Secret(n) and type(n) == "number" and n > 0 then
					local okB, name = Call(C.GetBagName, bag)
					name = okB and not Secret(name) and type(name) == "string" and name ~= "" and name or nil
					special[#special + 1] = { bag = bag, free = f, family = family, reagent = family == 0, name = name }
				end
			end
		end
	end
	return general, free, special
end

-- Free slots in the general bags, or nil when the client will not say.
local function FreeSlots()
	local _, free = Layout()
	return free
end

-- An item's bag family (C_Item.GetItemFamily), or 0.
local function ItemFamily(id)
	local ok, family = Call(C_Item and C_Item.GetItemFamily, id)
	if ok and not Secret(family) and type(family) == "number" then
		return family
	end
	return 0
end

-- Whether a special bag takes an item. reagent: GetItemInfo's isCraftingReagent (ns.Facts);
-- family: ItemFamily. The reagent bag checks the item's tradeskill flag (ItemSparse Flags_1
-- 0x80000000, which every classic material carries on Forever); a specialty bag its bag family.
local function Fits(sb, reagent, family)
	if sb.reagent then
		return reagent == true
	end
	return Overlap(family, sb.family)
end

-- Items in general bags that a special bag takes, in bag order. Returns now, the first that fits
-- a special bag with a free slot ({ item, sb }: moving it is all the room the loot needs), and
-- moveFor: bag -> the first item that bag takes (it can fill a slot freed there). Items are
-- { bag, slot, id, link, name, count }. Skipped items count too (a material kept by Never Mark
-- Crafting Materials moves as well as any). An item two bags take goes to the first in bag order.
local function Moves(ctx, general, special)
	local now, moveFor, found = nil, {}, 0
	local C = C_Container
	if #special == 0 or not (C and C.GetContainerNumSlots and C.GetContainerItemInfo) then
		return now, moveFor
	end
	for _, bag in ipairs(ns.Bags()) do
		local okN, n = Call(C.GetContainerNumSlots, bag)
		n = general[bag] and okN and not Secret(n) and type(n) == "number" and n or 0
		for slot = 1, n do
			local ok, info = Call(C.GetContainerItemInfo, bag, slot)
			if ok and type(info) == "table" then
				local id, link, count = info.itemID, info.hyperlink, info.stackCount
				if not Secret(id) and not Secret(link) and not Secret(count) and type(id) == "number" then
					link = type(link) == "string" and link or nil
					local f = ns.Facts(ctx, link, id)
					local family = ItemFamily(id)
					local item
					for _, sb in ipairs(special) do
						if Fits(sb, f.reagent, family) then
							count = type(count) == "number" and count > 0 and count or 1
							item = item or { bag = bag, slot = slot, id = id, link = link, name = f.name, count = count }
							if not moveFor[sb.bag] then
								moveFor[sb.bag], found = item, found + 1
							end
							if not now and sb.free > 0 then
								now = { item = item, sb = sb }
							end
						end
					end
					if now and found == #special then
						return now, moveFor
					end
				end
			end
		end
	end
	return now, moveFor
end

-- Whether every loot slot fits a special bag: then a slot freed there takes the loot.
local function AllFit(loot, sb)
	if type(loot) ~= "table" or #loot == 0 then
		return false
	end
	for _, e in ipairs(loot) do
		if not Fits(sb, e.reagent, e.family) then
			return false
		end
	end
	return true
end

-- Every bag candidate in the order /kwl lists them: cheapest first, ties in bag order. Items in
-- general bags (FreeSlots counts the same bags), and a special bag's when deleting one makes room:
-- the bag is full, and the loot all fits it or an item in a general bag can move into the freed
-- slot. Also returns room: { now, moveFor, special = bag -> special bag } for the hint line.
local function Candidates(loot)
	local scanned, _, _, pending = ns.Scan()
	local general, _, special = Layout()
	local now, moveFor = Moves(ns.Context(), general, special)
	local from, byBag = {}, {}
	for _, sb in ipairs(special) do
		byBag[sb.bag] = sb
		from[sb.bag] = sb.free == 0 and (moveFor[sb.bag] ~= nil or AllFit(loot, sb))
	end
	local list = {}
	for _, e in ipairs(scanned) do
		if general[e.bag] or from[e.bag] then
			list[#list + 1] = e
		end
	end
	local order = {}
	for i, e in ipairs(list) do
		order[e] = i
	end
	table.sort(list, function(a, b)
		if a.value ~= b.value then
			return a.value < b.value
		end
		return order[a] < order[b]
	end)
	for id in pairs(pending or {}) do
		waiting[id] = true
	end
	return list, { now = now, moveFor = moveFor, special = byBag }
end

-- One loot slot priced like a bag slot: { link, id, count, how, unit, value } with a value, or
-- { link, id, count, take = true, label = } for loot worth taking whatever the bags hold (quest
-- items, kept items) and for loot with no price we can know.
local function LootEntry(ctx, link, id, count, isQuest)
	local e = { link = link, id = id, count = count }
	local f = ns.Facts(ctx, link, id)
	if f.pending then
		waiting[id] = true
		e.take, e.label = true, "value unknown"
		return e
	end
	e.name = f.name
	e.reagent, e.family = f.reagent, ItemFamily(id) -- which special bags take it (Fits)
	if isQuest or f.skip == "quest" then
		e.take, e.label = true, "quest item"
		return e
	end
	if f.skip then
		e.take, e.label = true, f.skip == "bufffood" and "buff food" or "value unknown"
		return e
	end
	local bound = f.bind == BIND_ON_PICKUP
	local vendor = f.sell
	local auction = not bound and f.auction or nil
	local de = ctx.canDE and f.de or nil -- only an enchanter's disenchant counts
	if not bound and f.quality >= UNCOMMON and not auction and not de then
		e.take, e.label = true, "value unknown" -- the same items the bag mark leaves out
		return e
	end
	local how, unit = ns.Best(ctx, de, auction, vendor)
	if not how then
		e.take, e.label = true, "value unknown"
		return e
	end
	e.how, e.unit, e.value = how, unit, unit * count
	e.unsure = how == "disenchant" and f.deUnsure or nil
	e.low = how == "auction" and f.lowAuction or nil -- see Facts: a lone low listing, valued at the usual price
	e.usual = how == "auction" and f.usualAuction or nil
	return e
end

-- The item slots of the open loot window, priced. Money and currency are ignored.
local function Loot()
	local out = {}
	local ok, n = Call(GetNumLootItems)
	if not ok or Secret(n) or type(n) ~= "number" or n < 1 then
		return out
	end
	local ctx = ns.Context()
	for slot = 1, n do
		local okT, kind = Call(GetLootSlotType, slot)
		local isItem = true -- money and currency slots have no item to price
		local slotTypes = Enum and Enum.LootSlotType
		if okT and not Secret(kind) and kind ~= nil and type(slotTypes) == "table" and slotTypes.Item ~= nil then
			isItem = kind == slotTypes.Item
		end
		local okL, link = Call(GetLootSlotLink, slot)
		if isItem and okL and not Secret(link) and type(link) == "string" then
			local id = tonumber(link:match("item:(%d+)"))
			local okI, _, _, quantity, _, _, _, isQuest = Call(GetLootSlotInfo, slot)
			if okI and (Secret(quantity) or Secret(isQuest)) then
				id = nil -- unreadable: leave the slot out
			end
			if id then
				quantity = type(quantity) == "number" and quantity > 0 and quantity or 1
				out[#out + 1] = LootEntry(ctx, link, id, quantity, okI and isQuest == true)
			end
		end
	end
	return out
end

-- The verdict. least: the cheapest bag candidate (or nil). loot: LootEntry list. Returns
-- "worth" or "notworth" (or nil when there is nothing to judge), and the loot entry to show.
function ns.BagsFullVerdict(least, loot)
	if #loot == 0 then
		return nil, nil
	end
	local best, take
	for _, e in ipairs(loot) do
		if e.take then
			take = take or e
		elseif not best or e.value > best.value then
			best = e
		end
	end
	if take then
		-- worth taking whatever the bags hold; still show a known item when it is the better sight
		return "worth", (best and least and best.value > least.value) and best or take
	end
	if not least then
		return nil, best -- nothing in the bags to make room with
	end
	return best.value > least.value and "worth" or "notworth", best
end

-- -------------------------------------------------------------------- the card

local function ItemText(e)
	return UI.ItemIcon(e.id, 16) .. (e.link or e.name or ("item " .. e.id)) .. (e.count > 1 and (" x" .. e.count) or "")
end

local function FindButton(bag, slot)
	local ok, button = Call(ContainerFrameUtil_GetItemButtonAndContainer, bag, slot)
	return ok and type(button) == "table" and button or nil
end

-- Marks the browsed bag slot with the coin, when the default bags are open. Our own frame: the
-- bag mark itself stays on the cheapest slot.
local function Highlight(c)
	if not ui then
		return
	end
	local button = c and FindButton(c.bag, c.slot) or nil
	if not button then
		ui.mark:Hide()
		return
	end
	local moved = ui.markButton ~= button or ui.mark:IsShown() ~= true
	if ui.markButton ~= button then
		ui.mark:SetParent(button)
		ui.mark:ClearAllPoints()
		ui.mark:SetAllPoints(button)
		ui.markButton = button
	end
	local ok, level = Call(button.GetFrameLevel, button)
	if ok and type(level) == "number" then
		ui.mark:SetFrameLevel(level + 3)
	end
	ui.mark:Show()
	if moved then
		UI.Flash(ui.mark) -- not on every redraw of the bags
	end
end

-- A shown frame's rectangle in screen pixels { l, b, r, t }, or nil when it is hidden or the
-- client will not say.
local function Rect(f)
	if type(f) ~= "table" then
		return nil
	end
	local okS, shown = Call(f.IsShown, f)
	if not okS or Secret(shown) or shown ~= true then
		return nil
	end
	local ok, l, b, w, h = Call(f.GetScaledRect, f)
	if not ok or Secret(l) or Secret(b) or Secret(w) or Secret(h) then
		return nil
	end
	if type(l) ~= "number" or type(b) ~= "number" or type(w) ~= "number" or type(h) ~= "number" or w <= 0 or h <= 0 then
		return nil
	end
	return { l = l, b = b, r = l + w, t = b + h }
end

local function Overlaps(a, b)
	return a.l < b.r and b.l < a.r and a.b < b.t and b.b < a.t
end

-- Moves the card off the open default bags, when the place it was just given would cover one (or
-- would not fit the screen beside the loot window). A place it cannot work out leaves the card
-- where it is. lootShown: the card is docked to the loot window.
local function KeepOffBags(lootShown)
	local screen = Rect(UIParent)
	local okC, scale = Call(ui.card.GetEffectiveScale, ui.card)
	if not screen or not okC or Secret(scale) or type(scale) ~= "number" or scale <= 0 then
		return
	end
	local bags, all = {}, nil -- all: one rectangle around every open bag
	for _, f in ipairs(ns.BagFrames()) do
		local r = Rect(f)
		if r then
			bags[#bags + 1] = r
			all = all or { l = r.l, b = r.b, r = r.r, t = r.t }
			all.l, all.b = math.min(all.l, r.l), math.min(all.b, r.b)
			all.r, all.t = math.max(all.r, r.r), math.max(all.t, r.t)
		end
	end
	if not all then
		return
	end
	local loot = lootShown and Rect(LootFrame) or nil
	if lootShown and not loot then
		return -- docked to a window we cannot measure
	end
	local w, h, gap = W * scale, H * scale, GAP * scale
	local function At(l, t)
		return { l = l, b = t - h, r = l + w, t = t }
	end
	local function Free(r, awayFromLoot)
		if r.l < screen.l or r.r > screen.r or r.b < screen.b or r.t > screen.t then
			return false
		end
		for _, bag in ipairs(bags) do
			if Overlaps(r, bag) then
				return false
			end
		end
		return not (awayFromLoot and loot and Overlaps(r, loot))
	end
	local now = loot and At(loot.r + 4 * scale, loot.t) or At((screen.l + screen.r - w) / 2, screen.t - 140 * scale)
	if Free(now) then
		return
	end
	local top = math.max(math.min(now.t, screen.t), screen.b + h) -- the same height, kept on the screen
	local tries = {
		loot and At(loot.l - 4 * scale - w, loot.t) or false, -- the loot window's other side
		At(all.l - gap - w, top), -- left of the bags
		At(all.l - gap - w, math.min(all.t, screen.t)), -- left of the bags, level with their top
		At(all.r - w, all.t + gap + h), -- above the bags
		At(all.r + gap, top), -- right of the bags
	}
	for i, r in ipairs(tries) do
		if r and Free(r, i > 1) then
			ui.card:ClearAllPoints()
			ui.card:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", (r.l - screen.l) / scale, (r.t - screen.b) / scale)
			ui.avoiding = true
			return
		end
	end
end

local function Dock()
	if state.moved then
		return -- the player dragged it: it stays there until it closes
	end
	ui.card:ClearAllPoints()
	ui.avoiding = false
	local docked = false
	if lootOpen and type(LootFrame) == "table" then
		local ok, shown = Call(LootFrame.IsShown, LootFrame)
		if ok and shown == true then
			ui.card:SetPoint("TOPLEFT", LootFrame, "TOPRIGHT", 4, 0)
			docked = true
		end
	end
	if not docked then
		ui.card:SetPoint("TOP", UIParent, "TOP", 0, -140)
	end
	KeepOffBags(docked)
	SyncUse() -- the Use button follows the card
end

local function Build()
	local card = UI.Window(root.ID.prefix .. "BagsFullCard", "Bags Full", W, H, ns.icon)
	ui = { card = card }
	card:SetFrameStrata("DIALOG")

	ui.head = UI.Text(card, "GameFontNormalSmall")
	ui.head:SetPoint("TOPLEFT", 16, -62)
	ui.head:SetText(GOLD .. "Least valuable:|r")

	ui.least = UI.Text(card, "GameFontHighlight")
	ui.least:SetPoint("TOPLEFT", 16, -78)
	ui.least:SetWidth(W - 32)
	ui.least:SetWordWrap(true)

	ui.prev = UI.Button(card, "<", 28, function()
		ns.BagsFullBrowse(-1)
	end)
	ui.prev:SetPoint("TOPLEFT", 16, -122)
	ui.next = UI.Button(card, ">", 28, function()
		ns.BagsFullBrowse(1)
	end)
	ui.next:SetPoint("LEFT", ui.prev, "RIGHT", 4, 0)
	ui.pos = UI.Text(card, "GameFontDisableSmall")
	ui.pos:SetPoint("LEFT", ui.next, "RIGHT", 8, 0)
	ui.never = UI.Button(card, "Never Mark", 96, function()
		ns.BagsFullNeverMark()
	end)
	ui.never:SetPoint("TOPRIGHT", -16, -122)
	UI.Tip(ui.never, function()
		return "Never Mark", { "Stops this item from being marked as least valuable. /kwl unignore brings it back." }
	end)
	ui.delete = UI.Button(card, "Delete", 64, function()
		ns.BagsFullDelete()
	end)
	ui.delete:SetPoint("RIGHT", ui.never, "LEFT", -4, 0)
	UI.Tip(ui.delete, function()
		local c = state.list[state.idx]
		local asks = c == nil or ns.BagsFullAsks(c)
		return "Delete",
			{
				"Deletes this item from your bags to make room. It cannot be brought back.",
				asks and "It asks first." or "One click: Confirm Before Deleting is off.",
			}
	end)
	-- The question takes the row's place. Yes, Delete sits away from where Delete was, so a double
	-- click on Delete cannot land on it.
	ui.yes = UI.Button(card, "Yes, Delete", 110, function()
		ns.BagsFullConfirm(true)
	end)
	ui.yes:SetPoint("TOPLEFT", 16, -122)
	ui.cancel = UI.Button(card, "Cancel", 80, function()
		ns.BagsFullConfirm(false)
	end)
	ui.cancel:SetPoint("TOPRIGHT", -16, -122)
	ui.yes:Hide()
	ui.cancel:Hide()
	UI.Tip(ui.prev, function()
		return "Previous", { "A less valuable candidate." }
	end)
	UI.Tip(ui.next, function()
		return "Next", { "The next most valuable candidate." }
	end)

	UI.Divider(card, W - 32)
	ui.lootHead = UI.Text(card, "GameFontNormalSmall")
	ui.lootHead:SetPoint("TOPLEFT", 16, -158)
	ui.lootHead:SetText(GOLD .. "Best loot:|r")
	ui.loot = UI.Text(card, "GameFontHighlight")
	ui.loot:SetPoint("TOPLEFT", 16, -174)
	ui.loot:SetWidth(W - 32)
	ui.loot:SetWordWrap(true)
	ui.hint = UI.Text(card, "GameFontHighlightSmall") -- how a special bag makes room, when it does
	ui.hint:SetPoint("BOTTOMLEFT", 16, 40)
	ui.hint:SetWidth(W - 32)
	ui.hint:SetWordWrap(true)
	-- The Use button's look. Its click lands on the secure button laid over it (SyncUse), so its
	-- own handler does nothing; it is enabled only while that button is in place.
	ui.use = UI.Button(card, "Use", USE_W, function() end)
	ui.use:SetPoint("BOTTOMRIGHT", -16, 35)
	ui.use:Hide()
	UI.Tip(ui.use, function()
		local c = state.list[state.idx]
		if not c then
			return nil
		end
		if InCombat() then
			return "Use", { "Locked in combat: the game lets an addon's button change only out of combat. Right-click it in your bags instead." }
		end
		if not ui.use:IsEnabled() then
			return "Use", { "Not ready: right-click it in your bags instead." }
		end
		return "Use",
			{
				"Uses one, as a right-click in your bags does. A scroll goes on you, not on your target.",
				c.count > 1 and (c.count .. " uses free the slot.") or "That frees the slot.",
			}
	end)
	ui.verdict = UI.Text(card, "GameFontNormalLarge")
	ui.verdict:SetPoint("BOTTOMLEFT", 16, 14)
	ui.verdict:SetWidth(W - 32)

	ui.mark = CreateFrame("Frame")
	ui.mark:Hide()
	local tex = ui.mark:CreateTexture(nil, "OVERLAY")
	tex:SetAtlas(MARK_ATLAS)
	tex:SetSize(MARK_SIZE, MARK_SIZE)
	tex:SetPoint("TOPRIGHT", -1, -1)

	card:HookScript("OnHide", function()
		ui.mark:Hide()
		state.moved, state.confirm = nil, nil
		HideUse()
	end)
	card:HookScript("OnDragStart", function()
		HideUse() -- placed by position: it comes back where the card stops
	end)
	card:HookScript("OnDragStop", function()
		state.moved = true
		SyncUse()
	end)
	-- Window Scale and Reset Windows move the card without a drag: the Use button follows (0.58.1).
	card.OnWindowMoved = function()
		SyncUse()
	end
end

-- "your Apprentice's Mining Pack": the bag's own name, else what it is.
local function BagText(sb)
	return "your " .. (sb.name or (sb.reagent and "reagent bag" or "specialty bag"))
end

-- Whether this character can use the item now (level, class): C_Item.IsUsableItem.
local function Usable(id)
	local ok, usable = Call(C_Item and C_Item.IsUsableItem, id)
	return ok and not Secret(usable) and usable == true
end

-- A potion, elixir, flask or scroll this character can use: using it frees the slot as well as a
-- delete does, and gets its worth (owner, 2026-12-03: "OR USE scroll of stamina"). button: the
-- card's Use button works now (the option, out of combat); without it the line says to right-click
-- the item in the bags.
local function UseHint(c, button)
	if not (c and c.use and Usable(c.id)) then
		return nil
	end
	if button then
		return GREEN .. "Or use it:|r " .. (c.count > 1 and (c.count .. " uses free the slot.") or "one use frees the slot.")
	end
	local how = c.count > 1 and ("right-click it in your bags (" .. c.count .. " uses free the slot).")
		or "right-click it in your bags to free the slot."
	return GREEN .. "Or use it:|r " .. how
end

-- The line above the verdict: how a special bag makes room, else whether to use the item, or "".
-- With room in one and an item it takes in a general bag, moving that is enough. A candidate from
-- a special bag needs that move after the delete, unless the loot fits the bag and goes into the
-- freed slot itself. The second return is true when the line is about using the item.
local function Hint(c, button)
	local room = state.room or {}
	if room.now then
		return GREEN .. "No need to delete:|r move " .. ItemText(room.now.item) .. " into " .. BagText(room.now.sb) .. "."
	end
	local sb = c and room.special and room.special[c.bag]
	if sb then
		local move = room.moveFor and room.moveFor[c.bag]
		if move then
			return GREY .. "It is in " .. BagText(sb) .. ". Then move|r " .. ItemText(move) .. GREY .. " into the freed slot.|r"
		end
		return GREY .. "It is in " .. BagText(sb) .. ": the loot goes into the freed slot.|r"
	end
	local use = UseHint(c, button)
	return use or "", use ~= nil
end

-- Draws the state into the card.
local function Render()
	local c = state.list[state.idx]
	local asking = c ~= nil and state.confirm == c -- "delete this?": the question takes the row
	local offer = ns.db.bagsfulluse == true and not asking -- the Use button, when the line is about using
	local hint, isUse = Hint(c, offer and not InCombat())
	ui.hint:SetText(hint)
	ui.use:SetShown(offer and isUse == true)
	ui.hint:SetWidth(ui.use:IsShown() and (W - 36 - USE_W) or (W - 32))
	if c then
		ui.least:SetText(ItemText(c) .. "\n" .. root.Money(c.value) .. "  " .. ns.Detail(c))
		ui.pos:SetText(state.idx .. " of " .. #state.list)
	else
		ui.least:SetText(GREY .. "Nothing in your bags can be marked.|r")
		ui.pos:SetText("")
	end
	UI.Enable(ui.prev, c ~= nil and state.idx > 1)
	UI.Enable(ui.next, c ~= nil and state.idx < #state.list)
	UI.Enable(ui.never, c ~= nil)
	UI.Enable(ui.delete, c ~= nil and not state.busy)
	-- Asking "delete this?": the question and its two buttons take the row's place.
	ui.head:SetText(asking and (RED .. "Delete this? It cannot be brought back.|r") or (GOLD .. "Least valuable:|r"))
	ui.prev:SetShown(not asking)
	ui.next:SetShown(not asking)
	ui.pos:SetShown(not asking)
	ui.never:SetShown(not asking)
	ui.delete:SetShown(not asking and ns.db.bagsfulldelete == true)
	ui.yes:SetShown(asking)
	ui.cancel:SetShown(asking)
	Highlight(c)
	SyncUse()

	if #state.loot == 0 then
		ui.loot:SetText(GREY .. "Nothing to loot here. Make room, then try again.|r")
		ui.verdict:SetText("")
	else
		local e = state.shown
		if e then
			local worth = e.take and (GREY .. e.label .. "|r") or (root.Money(e.value) .. "  " .. ns.Detail(e))
			ui.loot:SetText(ItemText(e) .. "\n" .. worth)
		else
			ui.loot:SetText("")
		end
		if state.verdict == "worth" then
			ui.verdict:SetText(GREEN .. "Worth making room|r")
		elseif state.verdict == "notworth" then
			ui.verdict:SetText(RED .. "Not worth picking up|r")
		else
			ui.verdict:SetText(GREY .. "No bag item to make room with|r")
		end
	end
end

-- Reads the bags and the loot again. keep: keep the browsed position.
local function Gather(keep)
	local was = state.list[state.idx]
	local asked = was ~= nil and state.confirm == was
	state.confirm, state.busy = nil, nil
	wipe(waiting)
	state.loot = lootOpen and Loot() or {} -- first: which bags the loot fits decides the candidates
	state.list, state.room = Candidates(state.loot)
	state.idx = 1
	if keep and was then
		for i, e in ipairs(state.list) do
			if e.bag == was.bag and e.slot == was.slot and e.id == was.id then
				state.idx = i
				if asked and e.count == was.count then
					state.confirm = e -- the same stack: the question stands
				end
				break
			end
		end
	end
	state.verdict, state.shown = ns.BagsFullVerdict(state.list[1], state.loot)
end

local function Update(keep)
	Gather(keep)
	Dock()
	Render()
end

-- -------------------------------------------------------------------- the Use button

-- Whether c's slot still holds c's item.
local function SlotHolds(c)
	local ok, info = Call(C_Container and C_Container.GetContainerItemInfo, c.bag, c.slot)
	return ok and type(info) == "table" and not Secret(info.itemID) and info.itemID == c.id
end

-- The secure button, built once, out of combat. The game does the using ("item" = "bag slot");
-- this code only points it and puts it in place.
local function BuildUse()
	if useBtn then
		return useBtn
	end
	if InCombat() then
		return nil -- secure frames cannot be set up in combat
	end
	local ok, b = Call(CreateFrame, "Button", USE_BUTTON, UIParent, "SecureActionButtonTemplate")
	if not ok or type(b) ~= "table" then
		return nil
	end
	b:Hide()
	b:SetFrameStrata("FULLSCREEN_DIALOG") -- above the card, which raises itself when clicked
	b:RegisterForClicks("LeftButtonUp", "LeftButtonDown") -- works whichever way ActionButtonUseKeyDown is set
	b:SetAttribute("type1", "item")
	b:SetAttribute("unit1", "player") -- a scroll goes on you, not on your target
	if type(RegisterStateDriver) == "function" then
		-- Secure code hides it in combat; out of combat the driver leaves it alone.
		RegisterStateDriver(b, "visibility", "[combat] hide")
	end
	-- Just before the game acts: the slot must still hold the item the card shows. When it does not,
	-- this click uses nothing, and the card reads the bags again when the click ends.
	b:SetScript("PreClick", function(self)
		if InCombat() then
			return -- hidden in combat; nothing may touch it there
		end
		root.Try(ns, "use", function()
			local c = useFor
			if c and ns.enabled and ns.db.bagsfulluse == true and SlotHolds(c) then
				return
			end
			self:SetAttribute("item1", nil)
			state.resync = true
		end)
	end)
	b:SetScript("PostClick", function(_, _, down)
		if down then
			return
		end
		root.Try(ns, "use", function()
			UI.Sound("click")
			if state.resync and not InCombat() then
				state.resync = nil
				if ns.BagsFullShown() then
					Update(true) -- points it anew
				end
			end
		end)
	end)
	-- The card's Use button shows the hover, the press and the tooltip.
	b:SetScript("OnEnter", UI.Safe(function()
		ui.use:LockHighlight()
		local onEnter = ui.use:GetScript("OnEnter")
		if onEnter then
			onEnter(ui.use)
		end
	end, ns))
	b:SetScript("OnLeave", UI.Safe(function()
		ui.use:UnlockHighlight()
		ui.use:SetButtonState("NORMAL")
		if GameTooltip then
			GameTooltip:Hide()
		end
	end, ns))
	b:SetScript("OnMouseDown", UI.Safe(function()
		ui.use:SetButtonState("PUSHED")
	end, ns))
	b:SetScript("OnMouseUp", UI.Safe(function()
		ui.use:SetButtonState("NORMAL")
	end, ns))
	useBtn = b
	return b
end

-- Points the secure button at the card's item and lays it over the card's Use button, or puts it
-- away. Out of combat only: in combat the game refuses, and the button is hidden already.
function SyncUse()
	if not ui then
		return
	end
	if InCombat() then
		UI.Enable(ui.use, false)
		return
	end
	local c = state.list[state.idx]
	local want = c ~= nil and ui.use:IsShown() == true and ns.BagsFullShown()
	local b = want and BuildUse() or useBtn
	local r = want and b and Rect(ui.use) or nil
	local screen = r and Rect(UIParent) or nil
	local okS, s = Call(b and b.GetEffectiveScale, b)
	if not (screen and okS and not Secret(s) and type(s) == "number" and s > 0) then
		if b then
			b:Hide()
			b:SetAttribute("item1", nil)
		end
		useFor = nil
		UI.Enable(ui.use, false)
		return
	end
	b:SetAttribute("item1", c.bag .. " " .. c.slot)
	useFor = c
	b:ClearAllPoints()
	b:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", (r.l - screen.l) / s, (r.b - screen.b) / s)
	b:SetSize((r.r - r.l) / s, (r.t - r.b) / s)
	b:Show()
	UI.Enable(ui.use, true)
end

-- Takes the secure button away (the card hid or is being dragged). In combat it is hidden already.
function HideUse()
	useFor = nil
	if ui then
		ui.use:UnlockHighlight()
		ui.use:SetButtonState("NORMAL")
	end
	if useBtn and not InCombat() then
		useBtn:Hide()
	end
end

function ns.BagsFullShown()
	return ui ~= nil and ui.card:IsShown() == true
end

function ns.BagsFullHide()
	state.moved, state.confirm = nil, nil
	if ui and ui.card:IsShown() then
		ui.card:Hide()
	end
	HideUse() -- the card's OnHide does it too
end

-- Shows the card (or refreshes it, with a flash, when it is up already).
local function Open()
	local fresh = not ns.BagsFullShown()
	if not ui then
		Build()
	end
	Update(not fresh)
	if fresh then
		ui.card:Show()
		SyncUse() -- the card has a place on the screen now
		if C_Timer and C_Timer.After then
			C_Timer.After(0, function() -- and once more when the frame has laid it out
				root.Try(ns, "bags full", SyncUse)
			end)
		end
	else
		UI.Flash(ui.card)
	end
end

function ns.BagsFullBrowse(step)
	if not ui then
		return
	end
	local idx = state.idx + step
	if idx >= 1 and idx <= #state.list then
		state.idx = idx
		state.confirm = nil
		Render()
	end
end

function ns.BagsFullNeverMark()
	local c = state.list[state.idx]
	if not (ui and c) then
		return
	end
	ns.Ignore(c.id, c.name)
	Gather(false)
	state.idx = math.min(state.idx, math.max(#state.list, 1))
	Render()
	UI.Toast(ui.card, "Never marked again", "ok")
end

-- -------------------------------------------------------------------- delete

-- Whether deleting c asks first: the option, and always for a rare or better item.
function ns.BagsFullAsks(c)
	return ns.db.bagsfullconfirm ~= false or (type(c.quality) == "number" and c.quality or RARE) >= RARE
end

-- A delete that did not happen: why in chat, and in short on the card the player is looking at (0.58.1: chat
-- only, so a refused Delete looked like a dead button).
local function Refuse(text, short)
	ns:Print(text)
	Update(true)
	if ui and ui.card then
		UI.Toast(ui.card, short or "Not deleted: see chat", "warn")
	end
	return false
end

-- What the cursor holds: nil for nothing, else its kind and id ("?" when the client will not say).
local function CursorHolds()
	local ok, kind, id = Call(GetCursorInfo)
	if not ok or Secret(kind) or Secret(id) then
		return "?"
	end
	return kind, id
end

-- Deletes the stack in c's slot. Reached only from the player's click on Delete or on Yes, Delete:
-- the game itself refuses DeleteCursorItem outside a click. Every step is checked, and a step that
-- fails puts the item back and says so.
local function DeleteNow(c)
	if not (ns.enabled and ns.db and ns.db.bagsfull and ns.db.bagsfulldelete == true) then
		return false
	end
	local C = C_Container
	-- restricted-ok: DeleteNow runs only from the player's click on Delete or Yes, Delete.
	if not (C and C.PickupContainerItem and C.GetContainerItemInfo) or type(DeleteCursorItem) ~= "function" then
		return Refuse("this client has no way to delete it for you.", "This client cannot delete it")
	end
	if CursorHolds() ~= nil then
		return Refuse("put down what your cursor holds first.", "Put down what you hold first")
	end
	-- The slot as it is now: still the same stack, and still one that can be marked.
	local e = ns.SlotValue(c.bag, c.slot)
	if not e or e.id ~= c.id or e.count ~= c.count then
		return Refuse("that slot changed. Look again.", "That slot changed: look again")
	end
	local okI, info = Call(C.GetContainerItemInfo, c.bag, c.slot)
	if not (okI and type(info) == "table") or Secret(info.isLocked) or info.isLocked == true then
		return Refuse("that item is locked (in a trade, or being moved).", "That item is locked")
	end
	if not Call(C.PickupContainerItem, c.bag, c.slot) then
		return Refuse("could not pick that item up.", "Could not pick it up")
	end
	local kind, id = CursorHolds()
	if kind ~= "item" or id ~= c.id then
		Call(ClearCursor) -- whatever it is goes back where it was
		return Refuse("could not pick that item up.", "Could not pick it up")
	end
	local okD = Call(DeleteCursorItem) -- restricted-ok: the player's click (see above)
	if not okD or CursorHolds() ~= nil then
		Call(ClearCursor)
		return Refuse("the game did not delete it. It is back in its slot.", "Not deleted: it is back in its slot")
	end
	state.confirm, state.busy = nil, true -- until the bags report the change
	ns:Print("deleted " .. ItemText(c) .. " (" .. root.Money(c.value) .. " " .. ns.Detail(c) .. ")")
	Render()
	if ui and ui.card then
		UI.Toast(ui.card, "Deleted", "ok")
	end
	return true
end

-- The Delete button: asks, or deletes at once when asking is switched off.
function ns.BagsFullDelete()
	local c = state.list[state.idx]
	if not (ui and c) or state.busy or ns.db.bagsfulldelete ~= true then
		return
	end
	if ns.BagsFullAsks(c) then
		state.confirm = c
		Render()
		return
	end
	return DeleteNow(c)
end

-- Yes, Delete and Cancel.
function ns.BagsFullConfirm(yes)
	local c = state.list[state.idx]
	local asked = ui ~= nil and c ~= nil and state.confirm == c
	state.confirm = nil
	if asked and yes then
		return DeleteNow(c)
	end
	if ui then
		Render()
	end
end

-- The default bags opened, closed or were redrawn: the card moves off them and the coin goes on
-- the browsed slot. Once more on the next frame, when the bags have their place.
local again = false
function ns.BagsFullBagsChanged()
	if not ns.BagsFullShown() then
		return
	end
	Dock()
	Highlight(state.list[state.idx])
	if again or not (C_Timer and C_Timer.After) then
		return
	end
	again = true
	C_Timer.After(0, function()
		again = false
		root.Try(ns, "bags full", function()
			if ns.BagsFullShown() then
				Dock()
			end
		end)
	end)
end

-- Test seams.
function ns.BagsFullUI()
	return ui
end
function ns.BagsFullState()
	return state
end

-- -------------------------------------------------------------------- events

-- Runs ours inside root.Try, then the handler LeastValuable.lua registered for the same event
-- (an event holds one handler).
local function Chain(event, fn)
	local prev = ns.events[event]
	return function(...)
		root.Try(ns, "bags full", fn, ...)
		if prev then
			return prev(...)
		end
	end
end

local function IsFullMessage(message)
	return type(message) == "string"
		and ((ERR_INV_FULL ~= nil and message == ERR_INV_FULL) or (ERR_LOOT_NO_SPACE ~= nil and message == ERR_LOOT_NO_SPACE))
end

-- The secret checks come first: nothing else may touch an argument before them.
ns:RegisterEvent("UI_ERROR_MESSAGE", function(_, errorType, message)
	if Secret(errorType) or Secret(message) then
		return
	end
	if not (ns.enabled and ns.db and ns.db.bagsfull) or not IsFullMessage(message) then
		return
	end
	if FreeSlots() ~= 0 then
		return -- free slots (or unknown): the error was about something else
	end
	Open()
end)
ns:RegisterEvent("LOOT_OPENED", function()
	lootOpen = true
end)
ns:RegisterEvent("LOOT_CLOSED", function()
	lootOpen = false
	ns.BagsFullHide()
end)
ns:RegisterEvent(
	"BAG_UPDATE_DELAYED",
	Chain("BAG_UPDATE_DELAYED", function()
		if not ns.BagsFullShown() then
			return
		end
		local _, free, special = Layout()
		local fits = false -- a slot freed up in a special bag the loot all fits
		for _, sb in ipairs(special) do
			fits = fits or (sb.free > 0 and AllFit(state.loot, sb))
		end
		if free == nil or free > 0 or fits then
			ns.BagsFullHide() -- a slot freed up
		else
			Update(true)
		end
	end)
)
-- Combat locks the Use button. PLAYER_REGEN_DISABLED fires just before the lockdown starts: the
-- last moment addon code may hide it (the visibility driver hides it too). The card's Use greys out
-- and the line says right-click again until PLAYER_REGEN_ENABLED.
ns:RegisterEvent(
	"PLAYER_REGEN_DISABLED",
	Chain("PLAYER_REGEN_DISABLED", function()
		HideUse()
		fighting = true
		if ns.BagsFullShown() then
			Render()
		end
	end)
)
ns:RegisterEvent(
	"PLAYER_REGEN_ENABLED",
	Chain("PLAYER_REGEN_ENABLED", function()
		fighting = false
		if ns.BagsFullShown() then
			Render()
		end
	end)
)
ns:RegisterEvent(
	"GET_ITEM_INFO_RECEIVED",
	Chain("GET_ITEM_INFO_RECEIVED", function(_, itemId)
		if not Secret(itemId) and waiting[itemId] and ns.BagsFullShown() then
			Update(true)
		end
	end)
)

-- Off and option-off take the card away.
local onDisable, onOption = ns.OnDisable, ns.OnOptionChanged
function ns.OnDisable()
	ns.BagsFullHide()
	HideUse()
	lootOpen, fighting = false, false -- PLAYER_REGEN_ENABLED may come while it is off
	if onDisable then
		onDisable()
	end
end
function ns.OnOptionChanged(...)
	if not (ns.db and ns.db.bagsfull) then
		ns.BagsFullHide()
	elseif ns.BagsFullShown() then
		if ns.db.bagsfulldelete ~= true then
			state.confirm = nil
		end
		Render() -- the Delete and Use buttons come or go
	end
	if onOption then
		return onOption(...)
	end
end
