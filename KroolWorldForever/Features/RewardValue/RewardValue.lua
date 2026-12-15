-- Quest Reward Value: a gold coin on the quest reward choice worth the most. Each choice is
-- worth its stack (vendor price times the count) at the best of the vendor's price, the auction
-- house's and the disenchant value, priced the way Least Valuable does (Disenchant Value's
-- Evaluate and Best, so the 5% auction cut comes off the last two). A reward that binds when
-- picked up (bind type 1, or 4 for a quest item) has no auction price. A disenchant counts only when
-- you can disenchant yourself, bound or not (owner, 2026-12-05). Advice only: it never selects or accepts a reward.
--
-- No mark with fewer than two choices, while any choice is still loading, when every choice is
-- worth nothing, or when the top two are worth the same.
--
-- Where the buttons are (Blizzard's Mainline QuestInfo.lua, forever branch, read 2026-11-13):
-- QuestInfo_ShowRewards lays out QuestInfoFrame.rewardsFrame (global QuestInfoRewardsFrame),
-- taking each button from QuestInfo_GetRewardButton, which keeps them in
-- rewardsFrame.RewardButtons (globals QuestInfoRewardsFrameQuestInfoItem<n>). A choice button has
-- .type == "choice" and :GetID() the choice index; its tooltip is
-- GameTooltip:SetQuestItem("choice", index), owned by that button.
-- QuestInfo_ShowRewards is hooked through QuestInfo_Display, not by name: the QUEST_TEMPLATE_*
-- tables hold the function itself in .elements, and QuestInfo_Display calls it from there
-- (elementsTable[i](parentFrame)), so a hook on the global never runs. QuestFrame.lua calls
-- QuestInfo_Display(QUEST_TEMPLATE_REWARD / QUEST_TEMPLATE_DETAIL, ...).
--
-- The quest log (0.26.0; read at build 71139, 2026-11-26): QuestMapFrame.lua calls the same
-- QuestInfo_Display with templates that have questLog = true (QUEST_TEMPLATE_LOG, and
-- QUEST_TEMPLATE_MAP_DETAILS then QUEST_TEMPLATE_MAP_REWARDS with mapView set, which swaps
-- QuestInfoFrame.rewardsFrame to MapQuestInfoRewardsFrame). The buttons are laid out the same
-- way, but the choices are the selected quest's and come from other calls:
-- GetNumQuestLogChoices(questID, true), GetQuestLogChoiceInfoLootType(i),
-- GetQuestLogChoiceInfo(i) (name, texture, count, quality, usable, item id) and
-- GetQuestLogItemLink("choice", n). There the button's id is not the choice index: items and
-- currencies are numbered apart (questItem:SetID(choiceItemIndex)), and the link and the tooltip
-- (GameTooltip:SetQuestLogItem) take the item number. button.objectType tells the two apart.
-- Those calls are plain globals, absent from the API docs: Blizzard's own code is the proof.

local _, root = ...
local ns = root.Feature("rewardvalue")

-- Blizzard's gold coin (Mainline MoneyFrame.xml, forever branch; "Coin-Gold" in the forever atlas
-- list). Gold for the most, against Least Valuable's copper coin for the least: one coin for both
-- said opposite things (owner, 2026-12-02).
local MARK_ATLAS = "coin-gold"
local MARK_SIZE = 15
local GREY, OLD, GOLD = "|cffaaaaaa", "|cffff9955", "|cffffd27f"
local HOW = { vendor = "vendor", auction = "Auction House", disenchant = "disenchanted" }
-- Enum.ItemBind: BoP 1, quest item 4, account-bound 7, 8 and 9 (no auction for any of them).
local BIND_ON_PICKUP = { [1] = true, [4] = true, [7] = true, [8] = true, [9] = true }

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

-- -------------------------------------------------------------------- value

-- A value the client handed over, when it is the wanted type and not secret; nil otherwise.
local function Plain(kind, ok, v)
	if ok and not Secret(v) and type(v) == kind then
		return v
	end
	return nil
end

-- What the open panel offers, by choice index: { index, button, link, count, id } for an item
-- and { index, currency = true, value = 0 } for a currency. button is the id of the reward button
-- that shows it. A currency has no item link: it is skipped, or the scan would wait for an item
-- that never loads. Loot type 1 is LOOT_LIST_CURRENCY (Blizzard's forever QuestInfo.lua).

-- The quest giver's window.
local function DialogChoices()
	local out = {}
	local n = Plain("number", Call(GetNumQuestChoices)) or 0
	for i = 1, n do
		if Plain("number", Call(GetQuestItemInfoLootType, "choice", i)) == 1 then
			out[i] = { index = i, currency = true, value = 0 }
		else
			local okI, _, _, count = Call(GetQuestItemInfo, "choice", i)
			out[i] = {
				index = i,
				button = i,
				link = Plain("string", Call(GetQuestItemLink, "choice", i)),
				count = Plain("number", okI, count),
			}
		end
	end
	return out
end

-- The quest log and the map's quest view: the selected quest's choices.
local function LogChoices()
	local out = {}
	local Q = C_QuestLog
	local questID = Plain("number", Call(Q and Q.GetSelectedQuest))
	if not questID or questID == 0 then
		return out
	end
	-- Blizzard lays no rewards out when this says no (QuestInfo_ShowRewards).
	if Plain("boolean", Call(Q.ShouldShowQuestRewards, questID)) == false then
		return out
	end
	local n = Plain("number", Call(GetNumQuestLogChoices, questID, true)) or 0
	local items = 0
	for i = 1, n do
		if Plain("number", Call(GetQuestLogChoiceInfoLootType, i)) == 1 then
			out[i] = { index = i, currency = true, value = 0 }
		else
			items = items + 1
			local okI, _, _, count, _, _, id = Call(GetQuestLogChoiceInfo, i)
			out[i] = {
				index = i,
				button = items,
				link = Plain("string", Call(GetQuestLogItemLink, "choice", items)),
				count = Plain("number", okI, count),
				id = Plain("number", okI, id),
			}
		end
	end
	return out
end

-- One choice's facts from its link: { index, button, id, link, name, count, unit, value, how,
-- stale } or { index, button, id, pending = true } while the item is not cached.
local function Price(c, ctx)
	if c.currency then
		return c
	end
	local i, link = c.index, c.link
	if not link then
		return { index = i, button = c.button, id = c.id, pending = true }
	end
	local count = c.count
	if not count or count < 1 then
		count = 1
	end
	local id = tonumber(link:match("item:(%d+)")) or c.id
	local okG, name, _, quality, itemLevel, _, _, _, _, _, _, sell, classID, _, bindType =
		Call(C_Item and C_Item.GetItemInfo, link)
	if not (okG and type(name) == "string") then
		return { index = i, button = c.button, id = id, link = link, pending = true }
	end
	local bound = BIND_ON_PICKUP[bindType] == true
	local vendor = type(sell) == "number" and sell > 0 and sell or nil
	local auction, age, de, deStale, deUnsure
	if not bound then
		auction = root.AuctionPrice(link)
		age = auction and root.AuctionAge(link) or nil
	end
	if ctx.DE and ctx.DE.Evaluate and ctx.canDE then
		local e = ctx.DE.Evaluate(id, quality, classID, itemLevel)
		de = e and e.value or nil
		deStale = e and e.stale or nil
		deUnsure = e and e.unsure or nil -- a low blue: unmeasured on Forever
	end
	local how, unit
	if ctx.DE and ctx.DE.Best then
		how, unit = ctx.DE.Best(de, auction, vendor)
	elseif vendor then
		how, unit = "vendor", vendor
	end
	local r = { index = i, button = c.button, id = id, link = link, name = name, count = count }
	if how then
		r.how, r.unit, r.value = how, unit, unit * count
		if how == "auction" and root.AuctionStale(age) then
			r.stale = age
		elseif how == "disenchant" then
			r.stale = deStale
			r.unsure = deUnsure
		end
	else
		r.value = 0
	end
	return r
end

-- Prices every choice of the panel on show: the quest log's (ns.log) or the quest giver's.
-- Returns the list (index order), the best choice or nil, and the ids of items still loading.
-- The best is nil unless it is the only one at its value and above zero.
function ns.Scan()
	local list, best, waiting = {}, nil, {}
	local choices = ns.log and LogChoices() or DialogChoices()
	local n = #choices
	if n < 1 then
		return list, nil, waiting
	end
	local DE = root.features.disenchant
	local ctx = { DE = DE, canDE = DE and DE.CanDisenchant and DE.CanDisenchant() or false }
	local tie, anyPending = false, false
	for i = 1, n do
		local r = Price(choices[i], ctx)
		list[i] = r
		if r.pending then
			anyPending = true
			if r.id then
				waiting[r.id] = true
			else
				waiting.any = true -- no id to wait on: any item arriving is worth another look
			end
		elseif not best or r.value > best.value then
			best, tie = r, false
		elseif r.value == best.value then
			tie = true
		end
	end
	if n < 2 or anyPending or tie or not best or best.value <= 0 then
		best = nil
	end
	return list, best, waiting
end

-- -------------------------------------------------------------------- the coin

-- The reward button with a choice's button id, or nil. The panel on show owns
-- QuestInfoFrame.rewardsFrame (the map view has its own). In the quest log a currency choice can
-- carry the same id as an item choice, so a currency button never matches.
local function FindButton(i)
	local rf = type(QuestInfoFrame) == "table" and QuestInfoFrame.rewardsFrame or QuestInfoRewardsFrame
	local buttons = type(rf) == "table" and rf.RewardButtons
	local function Match(b)
		return type(b) == "table" and b.type == "choice" and b.objectType ~= "currency" and b:GetID() == i
	end
	if type(buttons) == "table" then
		for _, b in ipairs(buttons) do
			if Match(b) then
				return b
			end
		end
		return nil
	end
	for n = 1, 12 do
		local b = _G["QuestInfoRewardsFrameQuestInfoItem" .. n]
		if Match(b) then
			return b
		end
	end
	return nil
end

local coin -- our frame, false when it could not be made
local function Coin()
	if coin == nil then
		coin = false
		local f = CreateFrame("Frame")
		f:Hide()
		local tex = f:CreateTexture(nil, "OVERLAY")
		tex:SetAtlas(MARK_ATLAS)
		tex:SetSize(MARK_SIZE, MARK_SIZE)
		tex:SetPoint("TOPRIGHT", -2, -2)
		coin = f
	end
	return coin or nil
end
ns.Coin = function()
	return coin or nil
end -- test seam

-- Puts the coin on the marked choice's button, or takes it away. It takes no mouse.
function ns.Place()
	local m = ns.enabled and ns.db and ns.db.mark and ns.best or nil
	local button = m and FindButton(m.button) or nil
	if not button then
		if coin then
			coin:Hide()
		end
		ns.markButton = nil
		return
	end
	local c = Coin()
	if not c then
		return
	end
	if ns.markButton ~= button then
		c:SetParent(button)
		c:ClearAllPoints()
		c:SetAllPoints(button)
		ns.markButton = button
	end
	local ok, level = Call(button.GetFrameLevel, button)
	if ok and type(level) == "number" then
		c:SetFrameLevel(level + 2)
	end
	c:Show()
end

local pending = {} -- item ids a re-price waits on

local function Refresh()
	local list, best, waiting = ns.Scan()
	ns.list, ns.best, pending = list, best, waiting
	ns.Place()
end
ns.Refresh = Refresh

local function Clear()
	ns.list, ns.best, pending = nil, nil, {}
	ns.Place()
end

-- -------------------------------------------------------------------- tooltip

local function Annotate(tooltip, data)
	local owner = tooltip.GetOwner and tooltip:GetOwner()
	if type(owner) ~= "table" or owner.type ~= "choice" or type(owner.GetID) ~= "function" then
		return
	end
	local i = owner:GetID()
	if Secret(i) or type(i) ~= "number" then
		return
	end
	if owner.objectType == "currency" then
		return
	end
	local list, best = ns.Scan()
	local r
	for _, c in ipairs(list) do
		if c.button == i then
			r = c
			break
		end
	end
	if not r or r.pending or r.id ~= data.id or not r.how then
		return
	end
	local what = root.Money(r.value) .. GREY .. " (" .. HOW[r.how] .. ")|r"
	local text
	if best and best.index == r.index then
		text = root.UI.InlineIcon(ns.icon, 14) .. " " .. GOLD .. "Best value:|r " .. what
	else
		text = GREY .. "Worth|r " .. what
	end
	if r.unsure then
		text = text .. " " .. OLD .. "(unconfirmed)|r"
	end
	if r.stale then
		text = text .. " " .. OLD .. "(price " .. root.SeenText(r.stale) .. ")|r"
	end
	if not root.HasAuctionator() then
		text = text .. " " .. OLD .. "(no Auctionator: vendor only)|r"
	end
	tooltip:AddLine(text)
end

local function OnItemTooltip(tooltip, data)
	if tooltip ~= GameTooltip or not (ns.enabled and ns.db and ns.db.tooltip) or not root.TipsShown() then
		return
	end
	-- Secret first: even a truth test on a secret value errors, and this runs outside TryQuiet.
	local id
	if type(data) == "table" then
		id = data.id
	end
	if Secret(id) or id == nil then
		return
	end
	root.TryQuiet(ns, "tooltip", Annotate, tooltip, data)
end
ns.OnItemTooltip = OnItemTooltip -- test seam

-- -------------------------------------------------------------------- definition

ns.title = "Quest Reward Value"
ns.description = "Marks the quest reward choice worth the most, with a coin on its button, at the quest giver and in "
	.. "the quest log: each choice at the best of its vendor price, Auction House price (Auctionator) and, for an "
	.. "enchanter, disenchant value. It only marks; you still pick the reward. Without Auctionator it counts vendor prices only."
ns.icon = "Interface\\Icons\\INV_Misc_Coin_02"
ns.blurb = "Marks the quest reward worth the most"
ns.options = {
	{
		key = "mark",
		type = "toggle",
		label = "Mark Best Reward",
		tooltip = "A gold coin on the reward choice worth the most, counting the whole stack at its best price "
			.. "(vendor, Auction House or disenchant). Nothing is marked when choices tie or are worth nothing.",
		default = true,
	},
	{
		key = "tooltip",
		type = "toggle",
		label = "Value On Reward Tooltips",
		tooltip = "Adds what a reward choice is worth, and at which price, to its tooltip, at the quest giver and in "
			.. "the quest log.",
		default = true,
	},
}

-- The quest log has no "closed" event: its best reward counts only while its button is on screen.
local function BestOnShow()
	if not ns.best then
		return false
	end
	if not ns.log then
		return true
	end
	local button = FindButton(ns.best.button)
	return button ~= nil and button:IsVisible() == true
end

function ns.HubStatus()
	if BestOnShow() then
		return "Best reward: " .. root.UI.ItemIcon(ns.best.id, 0) .. ns.best.name .. ", " .. root.Money(ns.best.value)
	end
	local text = GREY .. "Marks the best reward when you choose one|r"
	if not root.HasAuctionator() then
		text = text .. " " .. OLD .. "(vendor prices only)|r"
	end
	return text
end

-- -------------------------------------------------------------------- lifecycle

local function Shown()
	if ns.enabled then
		root.Try(ns, "rewards", Refresh)
	end
end

-- QuestInfo_Display(template, ...) lays a quest panel out: the quest giver's window, or the quest
-- log and the map view (their templates have questLog = true). Which one decides whose choices
-- Scan reads. The hook runs after Blizzard's function, so QuestInfoFrame.questLog is set too.
local function Displayed(template)
	local log = type(template) == "table" and template.questLog == true
	if not log and type(QuestInfoFrame) == "table" and QuestInfoFrame.questLog == true then
		log = true
	end
	ns.log = log
	Shown()
end

-- The quest giver's events fire before its panel is laid out: they are that window's for sure.
local function Offered()
	ns.log = false
	Shown()
end

-- The quest giver's window closed. A mark in the quest log is not its to take away.
local function Finished()
	if not ns.log then
		Clear()
	end
end

-- Tooltip and layout hooks cannot be removed, so they are added once and check ns.enabled.
function ns.OnEnable()
	if not ns.tooltipHooked and TooltipDataProcessor and Enum and Enum.TooltipDataType then
		ns.tooltipHooked = true
		TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item, OnItemTooltip)
	end
	-- The buttons are set up after QUEST_COMPLETE fires, when QuestInfo_Display runs.
	if not ns.layoutHooked and type(hooksecurefunc) == "function" and type(QuestInfo_Display) == "function" then
		ns.layoutHooked = pcall(hooksecurefunc, "QuestInfo_Display", Displayed)
	end
	Shown()
end

function ns.OnDisable()
	Clear()
end

function ns.OnOptionChanged()
	ns.Place()
end

ns:RegisterEvent("QUEST_DETAIL", Offered)
ns:RegisterEvent("QUEST_COMPLETE", Offered)
ns:RegisterEvent("QUEST_ITEM_UPDATE", Shown)
ns:RegisterEvent("QUEST_FINISHED", Finished)
ns:RegisterEvent("GET_ITEM_INFO_RECEIVED", function(_, itemId)
	-- The secret check first: testing a secret errors.
	if not Secret(itemId) and itemId ~= nil and (pending[itemId] or pending.any) then
		Shown()
	end
end)
