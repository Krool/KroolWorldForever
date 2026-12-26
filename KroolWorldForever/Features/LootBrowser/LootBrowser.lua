-- Loot Browser (owner, 2026-12-08: "can we just rebuild atlas?"): every dungeon and raid, its bosses
-- in order, its rares and its trash, and what each drops with the chance per kill. Its own window
-- (/kwloot, the hub card) and the hub's search: an item, a boss or a dungeon by name.
--
-- Data.lua is generated (tools/lootbrowser-data/gen-data.js): the instances Forever's dungeon finder
-- lists and the dungeons it added, with Classic's bosses, loot and chances, joined with what ForeverDB.net's and
-- Forever Drop Tables' players recorded in Forever (measured chances) and AllTheThings' Forever database. Data.lua's header
-- documents the loot string and its flags. Read only: nothing here loots, buys or changes anything.

local _, root = ...
local ns = root.Feature("lootbrowser")

ns.title = "Loot Browser"
ns.description = "Every dungeon and raid, its bosses in order, its rares and its trash, and what each drops "
	.. "with the chance per kill. /kwloot opens it; search finds an item, a boss or a dungeon by name. "
	.. "Hover an item for its tooltip, shift-click to link it, ctrl-click to try it on. "
	.. "Tabs under it: Crafting, Factions, PvP, Sets, World Drops, Upgrades (what beats your gear in your next few levels) and Wishlist. "
	.. "Alt-click any item to put it on your wishlist: its tab lists them by the dungeon or raid that drops them. "
	.. "Hover a boss or rare to see what it is immune to. "
	.. "Every item tooltip (your bags, chat links, the auction house) says where the item drops, and whose wishlist it is on, and gear how many Upgrades points it adds or loses against what you wear. "
	.. "Chances are measured in Forever where enough kills were recorded, else Classic data: "
	.. "Forever may have changed some drops."
ns.icon = 134344 -- the lockboxes' icon (Item.csv IconFileDataID of Ornate Bronze Lockbox, build 1.60.1.71309)
ns.blurb = "Boss loot for every dungeon and raid"
ns.slash = { "/kwloot", "/lootbrowser" }
ns.searchWhat = "dungeons, bosses and their loot"
ns.options = {
	{
		key = "trash",
		type = "toggle",
		label = "Show Trash Drops",
		tooltip = "List what the ordinary creatures of each dungeon and raid drop, at the best chance of any one of them, under the bosses, and the Zone Drops any creature there can give.",
		default = true,
	},
	{
		key = "minChance",
		type = "choice",
		label = "Hide Unlikely Drops",
		tooltip = "Leave out drops below this chance per kill from the window's boss lists. Off lists every drop, down to the 0.05% ones.",
		default = "0",
		choices = {
			{ value = "0", label = "Off" },
			{ value = "1", label = "Under 1%" },
			{ value = "5", label = "Under 5%" },
		},
	},
	{
		key = "bothFactions",
		type = "toggle",
		label = "Show Both Factions' Items",
		tooltip = "Some bosses drop one item for the Alliance and another for the Horde. Off lists only your faction's; on lists both.",
		default = false,
	},
	{
		key = "buyable",
		type = "toggle",
		label = "Show Only Buyable Items",
		tooltip = "The window lists only items Auctionator has an auction price for, on every tab: gear, recipes, boss drops. Each item's price is beside it in the list. The Buyable box in the window is the same switch. Without Auctionator it does nothing.",
		default = false,
	},
	{
		key = "whereTip",
		type = "toggle",
		label = "Show Where Items Drop On Tooltips",
		tooltip = "Every item's tooltip (your bags, chat links, the auction house) lists the bosses, trash and zones that drop it with their chances, and for gear its quests, vendors and other sources. Three lines; hold Shift for more.",
		default = true,
	},
	{
		key = "upTip",
		type = "toggle",
		label = "Show Upgrade Points On Tooltips",
		tooltip = "Gear you could wear shows, on its tooltip, how many points it would add or lose against what you wear in its slot, scored as the Upgrades tab scores (its spec weights or stats, the hit cap, and the set bonuses the swap breaks or completes). Hold Shift for each stat's part.",
		default = true,
	},
	{
		key = "world",
		type = "toggle",
		label = "Show World Drops On Bosses",
		tooltip = "A boss or rare also lists what creatures all over the world drop: random greens, gems and lockboxes at under 1%, and Forever's Waylaid Crates and Sealed Writs. Off leaves those out. The World Drops tab lists the rare and epic ones and the recipes either way.",
		default = false,
	},
	{
		key = "immune",
		type = "toggle",
		label = "Show Boss Immunities",
		tooltip = "A boss's or rare's tooltip in the window, and its search page, list what it is immune to (stun, fear, taunt, bleed, poison, a school ...), each with the icon of a spell it stops. From VMaNGOS's Classic creature data, so Forever may differ.",
		default = true,
	},
	{
		key = "tipWidth",
		type = "range",
		label = "Item Tooltip Width",
		tooltip = "How wide an item's tooltip is when you hover it in the window, at the least. Wider runs its long lines (where it comes from, upgrade points) across instead of down, so the tooltip is shorter.",
		default = 360,
		min = 240,
		max = 640,
		step = 20,
	},
	{
		key = "minimap",
		type = "toggle",
		label = "Minimap Button",
		tooltip = "A Loot Browser button on the minimap's edge: click to open the Loot Browser, right-click for these settings, drag it around the edge to move it. It follows square minimaps too. With LibDBIcon loaded (Questie, BugSack and many other addons bring it), minimap addons and button bars can gather it like any other.",
		default = true,
	},
}
-- Its own minimap button and broker launcher (Core/Launchers.lua), at 200 degrees: clear of the hub's.
ns.launcher = {
	option = "minimap",
	pos = 200,
	open = function()
		ns.ToggleWindow() -- (Window.lua)
	end,
}

-- Item quality colors (Blizzard's ITEM_QUALITY_COLORS), so a name is colored before the item loads.
local QUALITY = { [0] = "9d9d9d", "ffffff", "1eff00", "0070dd", "a335ee", "ff8000", "e6cc80", "00ccff" }
local DIM = "|cffaaaaaa"
local GOLD = "|cffffd100"
local ICON_INSTANCE = "Interface\\Icons\\INV_Misc_Map_01"
local ICON_BOSS = "Interface\\Icons\\INV_Misc_Bone_HumanSkull_01" -- Kill Value's creature icon
ns.ICON_INSTANCE, ns.ICON_BOSS = ICON_INSTANCE, ICON_BOSS
ns.NOTE = "Forever-measured chances where there are enough kills, else Classic data."
-- The sources and their credit lines (the footer's tooltip; the same credits sit in Data.lua and README.md).
ns.CREDITS = {
	"Data from ForeverDB.net (https://foreverdb.net): drops its players recorded in Forever.",
	"Data from Efficient Games (https://efficient.games), licensed under CC BY 4.0. Changed: joined with other sources.",
	"AllTheThings (MIT License): the dungeons and items Forever added.",
	"Classic drops: CMaNGOS classic-db (GPL-3.0).",
	"Drop counts: Forever Drop Tables contributors, https://github.com/valcheffnet/DropTables (CC BY-SA 4.0). Changed: made into chances, used where they rest on more kills.",
	"Boss immunities: VMaNGOS (GPL-2.0-or-later).",
}
ns.EXTRAS = "Rare Extras" -- the header over drops under 1%
-- Content Forever has not opened (Data.lua's closed raids; a catalog's closed groups, lists and x items):
-- listed for reference, filed apart and dimmed, with this line in the tooltip.
ns.CLOSED_HEAD = "Not Open Yet"
ns.CLOSED_LINE = "Not in Forever yet: Forever has not opened it."
ns.CLOSED_ITEM = "Not in Forever yet: where it comes from has not opened."
ns.CLOSED_COLOR = { 1, 0.5, 0.25 }
local OWN_MIN = 1 -- a boss's own drops: this chance or more

-- "Immune: [icon] Stun  [icon] Fear ...": every immunity of a boss or rare (0.66.0, owner: immunities "applies to
-- bosses and raids too"). Data.lua's imm letters (VMaNGOS's creature data), named by Core/Immunity.lua. nil when
-- none is known or Show Boss Immunities is off. Every one, not only the player's class's: a group fights it.
function ns.ImmuneLine(src)
	if not (ns.db and ns.db.immune ~= false) or type(src) ~= "table" or type(src.imm) ~= "string" then
		return nil
	end
	local text = root.ImmuneText and root.ImmuneText(src.imm, nil, true)
	return text and ("|cffff8040Immune:|r " .. text) or nil
end

-- The least width of an item's tooltip from the window (Item Tooltip Width, 0.67.0), kept in the option's range.
local TIP_WIDTH, TIP_MIN, TIP_MAX = 360, 240, 640
function ns.TipWidth()
	local w = tonumber(ns.db and ns.db.tipWidth) or TIP_WIDTH
	return math.max(TIP_MIN, math.min(TIP_MAX, w))
end

local function D()
	return ns.Data or { instances = {}, items = {}, newer = {} }
end

-- ---------------------------------------------------------------- long work, a slice of each frame (0.71.0)

-- Owner, 2026-12-25, of wide searches: "make it not lock up and have nice feedback". Reading every slot's gear or
-- searching every tab goes through thousands of items, so it runs as a coroutine: SLICE milliseconds of a frame, then
-- the game draws. Small work ends inside its first slice, at once. One job at a time: a new one drops the old.
-- The body calls ns.Breathe() in its loops, never inside a pcall or a sort (Lua 5.1 cannot yield through those), and
-- leaves whole results behind it at each call: a dropped job never comes back.
local SLICE = 8
local job

local function Now() -- milliseconds, or nil when the client has no clock (the work then runs in one go)
	if type(GetTimePreciseSec) ~= "function" then
		return nil
	end
	local ok, s = pcall(GetTimePreciseSec)
	return ok and type(s) == "number" and s * 1000 or nil
end
ns.Now = Now

function ns.Breathe()
	if job and job.running and job.til and Now() > job.til then
		coroutine.yield()
	end
end

local Slice
local function Soon(j)
	C_Timer.After(0, function()
		if job ~= j then
			return
		elseif not ns.enabled or (j.alive and not j.alive()) then
			job = nil -- switched off, or its window closed: the next refresh starts it again
			return
		end
		Slice(j)
		if j.tell then
			root.TryQuiet(ns, "work", j.tell, j)
		end
	end)
end

Slice = function(j)
	local now = C_Timer and C_Timer.After and Now()
	j.til = now and now + SLICE or nil
	j.running = true
	local ok, err = coroutine.resume(j.co)
	j.running = false
	if not ok then
		root.Report(ns, "work", err)
	end
	if not ok or coroutine.status(j.co) == "dead" then
		j.done, j.failed = true, not ok
		if job == j then
			job = nil
		end
	else
		Soon(j)
	end
end

-- Runs body in slices, the first one now. key: a job under the same key goes on instead. tell(job) runs after each
-- later slice; alive() says whether anyone still wants it. Returns the job: done when it ended in the first slice.
function ns.Work(key, body, tell, alive)
	if job and job.key == key then
		return job
	end
	local j = { key = key, co = coroutine.create(body), tell = tell, alive = alive, since = Now() }
	job = j
	Slice(j)
	return j
end

-- Drops the job under key, or whichever there is.
function ns.StopWork(key)
	if key == nil or (job and job.key == key) then
		job = nil
	end
end

-- ---------------------------------------------------------------- auction prices (Buyable, 0.71.0)

-- Auctionator's prices by item id, kept until its next scan (Window.lua clears them then): a wide list asks for
-- thousands. "No price" is kept only once some item had one: before that, Auctionator may still be loading.
local prices, anyPrice = {}, false
ns.priceScan = 0 -- counts the scans, so a list made with the old prices is made again

function ns.Price(id)
	local p = prices[id]
	if p == nil then
		p = root.AuctionPrice(id) or false
		anyPrice = anyPrice or p ~= false
		if anyPrice then
			prices[id] = p
		end
	end
	return p or nil
end

function ns.ForgetPrices()
	prices, anyPrice = {}, false
	ns.priceScan = ns.priceScan + 1
end

-- Whether the window lists only what has an auction price: Show Only Buyable Items, with Auctionator there to say.
function ns.BuyableOnly()
	return ns.db ~= nil and ns.db.buyable == true and root.HasAuctionator()
end

-- "12g 50s 0c, seen 5 days ago" for an item with an auction price, or nil.
function ns.PriceText(id)
	local p = ns.Price(id)
	if not p then
		return nil
	end
	local seen = root.SeenText(root.AuctionAge(id))
	return root.Money(p) .. (seen and (", " .. seen) or "")
end

local function Plural(n, one, many)
	return ("%d %s"):format(n, n == 1 and one or many)
end

-- ---------------------------------------------------------------- data

local asked = {} -- [item] = "queued" (below), true once the game was asked, "done" once it answered

-- The names a search needs (0.68.2). A client in another language matches the game's own names, and a search
-- reads every tab's items: about 5,000 the first time, all asked for in one go until 0.68.1. They are queued
-- instead and asked for NAME_BATCH at a time; the search matches what is here, the data's English names too,
-- and runs once more when the queue is through.
local NAME_BATCH, NAME_WAIT = 50, 0.2
local queue, queuedTo, loadingNames = {}, 0, false
local NamesStep
local function NamesSoon(wait)
	C_Timer.After(wait, function()
		root.TryQuiet(ns, "names", NamesStep)
	end)
end
NamesStep = function()
	if ns.enabled then
		for _ = 1, NAME_BATCH do
			local id = queue[queuedTo + 1]
			if not id then
				break
			end
			queuedTo = queuedTo + 1
			if asked[id] == "queued" then -- not asked for by a row meanwhile
				asked[id] = "done"
				pcall(C_Item.RequestLoadItemDataByID, id)
			end
		end
		if queuedTo < #queue then
			NamesSoon(NAME_WAIT)
			return
		end
	else
		for i = queuedTo + 1, #queue do
			asked[queue[i]] = nil -- switched off: a later search queues them again
		end
	end
	queue, queuedTo = {}, 0
	C_Timer.After(1, function() -- the last ones' answers
		if #queue > 0 then
			return
		end
		loadingNames = false
		if ns.enabled then
			if ns.RefreshSearching then
				root.TryQuiet(ns, "search", ns.RefreshSearching)
			end
			root.RefreshSearch()
		end
	end)
end

local function QueueName(id)
	if asked[id] or not (C_Item.RequestLoadItemDataByID and C_Timer and C_Timer.After) then
		return
	end
	asked[id] = "queued"
	queue[#queue + 1] = id
	if not loadingNames or (#queue == 1 and queuedTo == 0) then
		loadingNames = true
		NamesSoon(0)
	end
end

-- Whether names a search asked for are still on their way.
function ns.NamesLoading()
	return loadingNames
end

-- The game's own name and quality for an item no data file names (Forever's tier pieces): nil until the
-- client has it, asked for once (the window refreshes when items load). search: only a name to match (ns.LowItem),
-- so queued instead (above).
local function ClientItem(id, search)
	if not (C_Item and C_Item.GetItemNameByID) then
		return nil
	end
	local ok, name = pcall(C_Item.GetItemNameByID, id)
	if ok and not (issecretvalue and issecretvalue(name)) and type(name) == "string" and name ~= "" then
		local okQ, q = pcall(C_Item.GetItemQualityByID, id)
		if not okQ or (issecretvalue and issecretvalue(q)) or type(q) ~= "number" then
			q = 1
		end
		return name, q
	end
	if search then
		QueueName(id)
	elseif asked[id] == "done" then
		asked[id] = true -- a search asked: a row shows it now, so the window refreshes when it comes
	elseif asked[id] ~= true and C_Item.RequestLoadItemDataByID then
		asked[id] = true
		pcall(C_Item.RequestLoadItemDataByID, id)
	end
end

-- Whether an item that just loaded is one ns.Item asked the game for (once: the window refreshes for it).
function ns.ItemArrived(id)
	if asked[id] == true then
		asked[id] = "done"
		return true
	end
	return false
end

-- Whether the client speaks English: only another language gets the game's item names in place of ours.
local function EnglishClient()
	local locale = GetLocale and GetLocale()
	return locale == nil or locale == "enUS" or locale == "enGB"
end

-- An item's line in the data ("3Name": quality, then name), the dungeons' or any tab's, or nil.
local function DataItem(id)
	local s = D().items[id]
	if type(s) == "string" then
		return s
	end
	for _, t in pairs(ns.TabData or {}) do
		s = type(t) == "table" and type(t.items) == "table" and t.items[id] or nil
		if type(s) == "string" then
			return s
		end
	end
end

-- The data's own name for an item, English whatever the client speaks; nil when it has none.
function ns.DataName(id)
	local s = DataItem(id)
	return s and s:sub(2) or nil
end

-- name, quality of an item from the data, the dungeons' or any tab's, else the game's ("" and 1 when no
-- one has it yet).
function ns.Item(id)
	local s = DataItem(id)
	if not s then
		local name, q = ClientItem(id)
		if name then
			return name, q
		end
		return "", 1
	end
	local name = s:sub(2)
	if not EnglishClient() then
		name = ClientItem(id) or name -- the game's name in the player's language once it has the item
	end
	return name, tonumber(s:sub(1, 1)) or 1
end

-- A crafting material's name, given the data's: that on an English client, else the game's once it has the item.
function ns.MatName(id, name)
	name = name ~= "" and name or nil
	if name and EnglishClient() then
		return name
	end
	return ClientItem(id) or name or ("Item " .. tostring(id))
end

-- What a search matches an item by: its name in lower case, and in another language the data's English name too (nil
-- in English). Kept once it cannot change: the data's name on an English client, the game's own on any other.
local lows, plains, lowsFor = {}, {}, nil
function ns.LowItem(id)
	local locale = GetLocale and GetLocale() or "enUS"
	if lowsFor ~= locale then
		lows, plains, lowsFor = {}, {}, locale
	end
	if lows[id] then
		return lows[id], plains[id]
	end
	local data = ns.DataName(id)
	if data and EnglishClient() then
		lows[id] = root.Lower(data)
		return lows[id]
	end
	if data and not plains[id] then
		plains[id] = root.Lower(data)
	end
	local name = ClientItem(id, true)
	if name then
		lows[id] = root.Lower(name)
	end
	return lows[id] or plains[id] or "", plains[id]
end

-- A spell's name (a Crafting tab enchant): the game's, else the data's ("" when neither has it).
function ns.SpellName(id)
	if C_Spell and C_Spell.GetSpellName then
		local ok, name = pcall(C_Spell.GetSpellName, id)
		if ok and not (issecretvalue and issecretvalue(name)) and type(name) == "string" and name ~= "" then
			return name
		end
	end
	for _, t in pairs(ns.TabData or {}) do
		local s = type(t) == "table" and type(t.items) == "table" and t.items["s" .. tostring(id)] or nil
		if type(s) == "string" then
			return s:sub(2)
		end
	end
	return ""
end

-- A spell's icon, else Enchanting's.
function ns.SpellIconFile(id)
	if C_Spell and C_Spell.GetSpellTexture then
		local ok, file = pcall(C_Spell.GetSpellTexture, id)
		if ok and not (issecretvalue and issecretvalue(file)) and (type(file) == "number" or type(file) == "string") then
			return file
		end
	end
	return 136244 -- Trade_Engraving, Enchanting's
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
		if (a.closed or false) ~= (b.closed or false) then
			return not a.closed -- what Forever has not opened comes last
		end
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

-- A source's drops, parsed once: { { id, pct, kills, measured, seen, new, unknown, faction, world, quest,
-- starts }, ... }. A loot string is "item:chance[:flags[:kills]],..." (flags: Data.lua's header): m measured in
-- Forever over `kills` looted kills, s seen dropping in Forever, n a Forever addition, u no chance known,
-- a Alliance only, h Horde only, w a world drop, q only while on its quest, t starts a quest.
local parsed = {}
function ns.Loot(src)
	if not src then
		return {}
	end
	if parsed[src] then
		return parsed[src]
	end
	local list = {}
	for seg in tostring(src.loot or ""):gmatch("[^,]+") do
		local id, pct, flags, kills = seg:match("^(%d+):([%d%.]+):?(%a*):?(%d*)$")
		if id then
			list[#list + 1] = {
				id = tonumber(id),
				pct = tonumber(pct),
				kills = tonumber(kills) or 0,
				measured = flags:find("m", 1, true) ~= nil,
				seen = flags:find("s", 1, true) ~= nil,
				new = flags:find("n", 1, true) ~= nil,
				unknown = flags:find("u", 1, true) ~= nil,
				faction = flags:find("a", 1, true) and "Alliance" or (flags:find("h", 1, true) and "Horde" or nil),
				world = flags:find("w", 1, true) ~= nil,
				quest = flags:find("q", 1, true) ~= nil,
				starts = flags:find("t", 1, true) ~= nil,
			}
		end
	end
	parsed[src] = list
	return list
end

-- Whether a drop is left out by the options: the other faction's version (Show Both Factions' Items), a
-- world drop (Show World Drops).
function ns.Hidden(e)
	if e.world and not (ns.db and ns.db.world) then
		return true
	end
	if e.faction and not (ns.db and ns.db.bothFactions) then
		local mine = ns.Faction()
		if mine and e.faction ~= mine then
			return true
		end
	end
	return false
end

-- A source's drops with the options applied (what the search pages list).
function ns.Shown(src)
	local out = {}
	for _, e in ipairs(ns.Loot(src)) do
		if not ns.Hidden(e) then
			out[#out + 1] = e
		end
	end
	return out
end

-- Whether the window leaves an entry (a drop, or a catalog's) out: ns.Hidden, or Buyable is on and it has no auction
-- price. The hub's search and the item tooltips go by ns.Hidden alone: Buyable is the window's.
function ns.LeftOut(e)
	return ns.Hidden(e) or (ns.BuyableOnly() and (e.spell or not ns.Price(e.id))) or false
end

-- The drops the window lists: the options applied, Buyable, and Hide Unlikely Drops (a drop with no chance known stays).
function ns.WindowLoot(src)
	local all = ns.Shown(src)
	local min = tonumber(ns.db and ns.db.minChance) or 0
	local buyable = ns.BuyableOnly()
	if min <= 0 and not buyable then
		return all
	end
	local out = {}
	for _, e in ipairs(all) do
		if (e.unknown or e.pct >= min) and not (buyable and not ns.Price(e.id)) then
			out[#out + 1] = e
		end
	end
	return out
end

-- A drop's chance as shown: gold, "?" in dim text when no chance is known, a green star beside a chance
-- measured in Forever, a gold "!" before one that holds only for those who need it (a quest's).
function ns.ChanceText(e)
	if e.unknown then
		return DIM .. "?|r"
	end
	local need = (e.quest or e.starts) and (GOLD .. "!|r ") or ""
	return need .. ns.GoldChance(e.pct) .. (e.measured and "|cff3ddc84*|r" or "")
end

-- The quest an item starts or drops for, when the data names it.
function ns.QuestName(id)
	local name = D().quests and D().quests[id]
	return type(name) == "string" and name or nil
end

-- The tooltip lines a drop's flags earn: { { text, r, g, b }, ... }.
function ns.FlagLines(e)
	local out = {}
	if e.measured then
		out[#out + 1] = { (e.kills == 1 and "Measured in Forever: 1 kill." or ("Measured in Forever: %d kills."):format(e.kills)), 0.24, 0.86, 0.52 }
	elseif e.seen then
		out[#out + 1] = { "Seen dropping in Forever.", 0.24, 0.86, 0.52 }
	end
	if e.unknown then
		out[#out + 1] = { "No drop rate yet.", 0.7, 0.7, 0.7 }
	end
	if e.new then
		out[#out + 1] = { "Added in Forever.", 0.24, 0.86, 0.52 }
	end
	if e.faction then
		out[#out + 1] = { e.faction .. " only.", 0.7, 0.7, 0.7 }
	end
	if e.world then
		out[#out + 1] = { "A world drop: creatures all over the world drop it too.", 0.7, 0.7, 0.7 }
	end
	if e.starts or e.quest then
		local name = ns.QuestName(e.id)
		local line
		if e.starts then
			line = (name and ("Starts the quest %s: "):format(name) or "Starts a quest: ") .. "it drops for anyone who has not done it and does not carry one."
		else
			line = (name and ("For the quest %s: "):format(name) or "For a quest: ") .. "it drops only while you are on it."
		end
		out[#out + 1] = { line, 1, 0.82, 0 }
		if e.measured then
			out[#out + 1] = { "The measured rate counts every kill, by those who did not need it too.", 0.7, 0.7, 0.7 }
		end
	end
	return out
end

-- A boss's own drops (1% or more, best quality then likeliest) and its rare extras (likeliest first).
function ns.Split(list)
	local own, extra = {}, {}
	for _, e in ipairs(list) do
		local t = (e.unknown or e.pct >= OWN_MIN) and own or extra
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
	local out = { lv ~= "" and (kind .. ", levels " .. lv) or kind, line }
	if inst.closed then
		out[#out + 1] = ns.CLOSED_LINE .. " Its loot here is Classic's, for reference."
	end
	return out
end

-- The instance's list in the order shown: { head = text } or { n = list index, src, no = boss number }.
-- Bosses sit under their wing when the data names one, else under "Bosses"; rares under "Rares"; the
-- trash and Zone Drops entries, when wanted, come last under whatever section ended the list, with no header of their own.
function ns.Sections(inst, trash)
	local out, section, no = {}, nil, 0
	for n, s in ipairs(inst.list or {}) do
		if s.kind ~= "trash" and s.kind ~= "zone" then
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

-- item -> { { inst, n (the source's index), pct, e (the drop) }, ... }, built on the first search; the
-- options (world drops, the other faction's items) are applied when asked.
local drops
-- Builds that table: a search in the window in slices, whoever else comes first in one go.
local function WarmDrops()
	if drops then
		return
	end
	local all = {}
	for _, inst in ipairs(D().instances) do
		for n, src in ipairs(inst.list or {}) do
			for _, e in ipairs(ns.Loot(src)) do
				all[e.id] = all[e.id] or {}
				table.insert(all[e.id], { inst = inst, n = n, pct = e.pct, e = e })
			end
			ns.Breathe()
		end
	end
	for _, list in pairs(all) do
		table.sort(list, function(a, b)
			return a.pct > b.pct
		end)
	end
	drops = all
end
function ns.Drops(id)
	WarmDrops()
	local out = {}
	for _, w in ipairs(drops[id] or {}) do
		if not ns.Hidden(w.e) then
			out[#out + 1] = w
		end
	end
	return out
end

-- Whether the window's Dungeons tab lists this source's drop with your options: not when Show Trash Drops
-- hides the list, nor Hide Unlikely Drops or Buyable the item in it.
function ns.Listed(w)
	if ns.IsPool(w.inst.list[w.n]) and ns.db and ns.db.trash == false then
		return false
	end
	if ns.BuyableOnly() and not ns.Price(w.e.id) then
		return false
	end
	local min = tonumber(ns.db and ns.db.minChance) or 0
	return min <= 0 or w.e.unknown or w.e.pct >= min
end

-- The source a click on an item opens (ns.Drops' entry): an open dungeon's or raid's before one Forever has not
-- opened, one your options show before one they hide (0.68.2), then the likeliest (ns.Drops is sorted so).
function ns.BestDrop(id)
	local best, rank
	for _, w in ipairs(ns.Drops(id)) do
		local r = (w.inst.closed and 2 or 0) + (ns.Listed(w) and 0 or 1)
		if not best or r < rank then
			best, rank = w, r
		end
	end
	return best
end

-- "Click to open Mr. Smite, Deadmines.", and why the item will not be in the list when your options hide it there.
function ns.OpenHint(where, w)
	local hint = "Click to open " .. where .. "."
	if ns.Listed(w) then
		return hint
	elseif ns.IsPool(w.inst.list[w.n]) and ns.db.trash == false then
		return hint .. " Its list is hidden: Show Trash Drops is off (the gear below)."
	elseif ns.BuyableOnly() and not ns.Price(w.e.id) then
		return hint .. " The item is not in its list: Buyable is on (below), and it has no auction price."
	end
	return hint .. " The item is not in its list: Hide Unlikely Drops leaves it out (the gear below)."
end

function ns.SourceName(inst, src)
	if src.kind == "trash" then
		return "Trash in " .. inst.name
	elseif src.kind == "zone" then
		return "Zone Drops in " .. inst.name
	end
	return src.name
end

-- A source's name where its instance is shown beside it.
local function ShortName(src)
	if src.kind == "trash" then
		return "Trash Drops"
	end
	return src.name
end

-- The entries that list what any creature (trash) or a part of the zone gives, not a boss or rare.
function ns.IsPool(src)
	return src ~= nil and (src.kind == "trash" or src.kind == "zone")
end

-- Which entry of inst.list a saved choice points at: its stable id (a creature id, "go<entry>", "trash",
-- "zone"), else what older saves kept: an npc id, or a name for a chest and the trash.
function ns.SourceIndex(inst, id, npc, name)
	local list = inst and inst.list or {}
	if id ~= nil then
		for n, s in ipairs(list) do
			if s.id == id then
				return n
			end
		end
	end
	for n, s in ipairs(list) do
		if (type(npc) == "number" and npc > 0 and s.npc == npc) or ((not npc or npc == 0) and name and s.npc == 0 and s.name == name) then
			return n
		end
	end
	return 1
end

-- The index of the entry with this id as a search key spells it ("3886", "go179564", "trash").
function ns.SourceByKey(inst, key)
	for n, s in ipairs(inst and inst.list or {}) do
		if tostring(s.id) == tostring(key) then
			return n
		end
	end
end

-- Saves the choice the window opens on: an instance and one of its entries (the first by default).
function ns.Select(inst, n)
	local src = inst and inst.list and inst.list[n or 1]
	if not (inst and ns.db) then
		return
	end
	ns.db.map = inst.map
	ns.db.src = src and src.id or nil
	ns.db.npc, ns.db.name = nil, nil -- what older versions saved
end

-- ---------------------------------------------------------------- where the player is

local function Secret(v)
	return issecretvalue ~= nil and issecretvalue(v) and true or false
end

-- "Alliance" or "Horde" for the player's character; nil when the game cannot say (everything is then listed).
function ns.Faction()
	if type(UnitFactionGroup) ~= "function" then
		return nil
	end
	local ok, group = pcall(UnitFactionGroup, "player")
	if not ok or Secret(group) or (group ~= "Alliance" and group ~= "Horde") then
		return nil
	end
	return group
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
			if not ns.IsPool(src) then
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
	for w in root.Lower(text):gmatch("%S+") do
		out[#out + 1] = w
	end
	return out
end

-- Bosses and rares, and items that drop somewhere, whose names hold every word: { {inst, n}, ... },
-- { {id, inst, n, pct, e (the source a click opens, ns.BestDrop)}, ... }, each capped at max. buyable: only items with
-- an auction price (the window's Buyable).
function ns.Find(text, max, buyable)
	local words = type(text) == "table" and text or Words(text)
	local bosses, items = {}, {}
	if #words == 0 then
		return bosses, items
	end
	WarmDrops()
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
		if Matches(it.low, words) and (not buyable or ns.Price(it.id)) then
			local where = ns.BestDrop(it.id)
			if where then
				items[#items + 1] = { id = it.id, inst = where.inst, n = where.n, pct = where.pct, e = where.e }
			end
			ns.Breathe()
		end
	end
	return bosses, items
end

-- An instance or boss a /kwloot word names: exact name first, else a substring only one matches.
-- Returns inst, n (nil n: the instance itself).
local function Resolve(text)
	local low = root.Lower(text)
	local exact, part = {}, {}
	for _, inst in ipairs(ns.Instances()) do
		local nm = inst.name:lower()
		if nm == low then
			exact[#exact + 1] = { inst = inst }
		elseif nm:find(low, 1, true) then
			part[#part + 1] = { inst = inst }
		end
		for n, src in ipairs(inst.list or {}) do
			if not ns.IsPool(src) then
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
		key = "b:" .. inst.map .. ":" .. tostring(src.id),
		name = short,
		text = short .. (src.kind == "rare" and (" " .. DIM .. "(rare)|r") or "") .. (inst.closed and (" " .. DIM .. "(not open)|r") or ""),
		right = right,
		icon = ns.IsPool(src) and ICON_INSTANCE or ICON_BOSS,
		tip = { short, { inst.name, inst.closed and ns.CLOSED_LINE or nil } },
	}
end

local function InstanceEntry(inst)
	local lv = ns.Levels(inst)
	return {
		key = "m:" .. inst.map,
		name = inst.name,
		text = inst.closed and (DIM .. inst.name .. "|r") or inst.name,
		right = DIM .. (inst.raid and "Raid" or "Dungeon") .. (lv ~= "" and (" " .. lv) or "") .. (inst.closed and ", not open" or "") .. "|r",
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

-- The other tabs' groups and lists by name (a set, a faction, a battleground, a profession's list), each
-- opening the window there; a group that matches stands for its lists. Up to 8 a tab.
local function CatalogResults(out, words)
	for _, key in ipairs(ns.TabKeys()) do
		local d = key ~= "wishlist" and ns.TabData[key] or nil -- your own wishlist is not a search result
		if type(d) == "table" and type(d.groups) == "table" then
			local n, label = 0, ns.TabLabel(key)
			local function Add(gi, li, name, where)
				n = n + 1
				out[#out + 1] = {
					name = name,
					text = name .. (where and (DIM .. ", " .. where .. "|r") or ""),
					right = DIM .. label .. "|r",
					icon = ns.icon,
					tip = { name, { (where and (where .. ", ") or "") .. "Loot Browser's " .. label .. " tab.", "Click to open it there." } },
					open = function()
						ns.OpenAt(key, gi, li)
					end,
				}
			end
			for gi, g in ipairs(d.groups) do
				if n >= 8 then
					break
				end
				if not g.head and not ns.CatalogGroupHidden(g) then
					local gname = tostring(g.name or "")
					if Matches(gname:lower(), words) then
						Add(gi, nil, gname, nil)
					else
						for li, l in ipairs(g.lists or {}) do
							if n < 8 and not l.head and not ns.CatalogListHidden(l) and Matches((tostring(l.name or "") .. " " .. gname):lower(), words) then
								Add(gi, li, tostring(l.name), gname)
							end
						end
					end
				end
			end
		end
	end
end

-- The other tabs' items by name (Malignant Root, a vendor's recipe, a faction's reward, a set piece), each opening
-- the window on its list; up to 8 a tab. Owner, 2026-12-20, after "i dont see malignant root anywhere" (0.61.0). An
-- item the rows above list (a dungeon's) or Kill Value's search lists is left to that row: one row an item.
local function CatalogItems(out, words, skip)
	local kv = KillValueLists() and root.features.killvalue or nil
	local kvHas = kv and type(kv.SearchHasItem) == "function" and kv.SearchHasItem or nil
	for _, key in ipairs(ns.TabKeys()) do
		local d = key ~= "wishlist" and ns.TabData[key] or nil -- your own wishlist is not a search result
		if type(d) == "table" and type(d.groups) == "table" then
			local label = ns.TabLabel(key)
			-- Every match, then 8 of those shown: the ones left to other rows must not use up the 8 (0.63.1).
			local _, found = ns.CatalogFind(key, words)
			local shown = 0
			for _, m in ipairs(found) do
				if shown >= 8 then
					break
				end
				local id = m.e.id
				if type(id) == "number" and not skip[id] and not (kvHas and kvHas(id)) then
					skip[id] = true
					shown = shown + 1
					local lst = d.groups[m.gi].lists[m.li]
					local gi, li = m.gi, m.li
					out[#out + 1] = {
						name = ns.EntryName(m.e),
						text = ns.Colored(id) .. DIM .. ", " .. tostring(lst.name) .. "|r",
						right = DIM .. label .. "|r",
						icon = Icon(id),
						item = id,
						open = function()
							ns.OpenAt(key, gi, li)
						end,
					}
				end
			end
		end
	end
end

-- A page's first row: the same thing in the window.
local function OpenRow(key, a, b)
	return {
		name = "Open in Loot Browser",
		text = "Open in Loot Browser",
		icon = ns.icon,
		tip = { "Open in Loot Browser", { "The window, on this." } },
		open = function()
			ns.OpenAt(key, a, b)
		end,
	}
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
	CatalogResults(out, words)
	local skip = {}
	if KillValueLists() then
		CatalogItems(out, words, skip)
		return out
	end
	for _, it in ipairs(items) do
		skip[it.id] = true
		local list = ns.Drops(it.id)
		local where = list[1]
		local right = DIM .. ns.SourceName(where.inst, where.inst.list[where.n]) .. "|r"
		if #list > 1 then
			right = right .. DIM .. (" +%d|r"):format(#list - 1)
		end
		out[#out + 1] = ItemEntry(it.id, right)
	end
	CatalogItems(out, words, skip)
	return out
end

-- The rows for a list of drops: the boss's own, then "Rare Extras" for those under 1%.
local function DropRows(rows, list)
	local own, extra = ns.Split(list)
	for _, e in ipairs(own) do
		rows[#rows + 1] = ItemEntry(e.id, ns.ChanceText(e))
	end
	if #extra > 0 then
		rows[#rows + 1] = { header = ns.EXTRAS }
		for _, e in ipairs(extra) do
			rows[#rows + 1] = ItemEntry(e.id, ns.ChanceText(e))
		end
	end
end

-- Keys: i:<item>, m:<map>, b:<map>:<id> (id: a creature id, "go<entry>", "trash" or "zone").
function ns.SearchPage(key)
	local kind, a, b = tostring(key):match("^(%a):(%d+):?(%w*)$")
	a = tonumber(a)
	if kind == "m" then
		local inst = ns.Instance(a)
		if not inst then
			return nil
		end
		local rows = { OpenRow("dungeons", inst, 1) }
		for _, s in ipairs(ns.Sections(inst, true)) do
			if s.head then
				rows[#rows + 1] = { header = s.head }
			else
				rows[#rows + 1] = SourceEntry(inst, s.n, DIM .. Plural(#ns.Shown(s.src), "item", "items") .. "|r")
			end
		end
		rows[#rows + 1] = { note = ns.NOTE }
		local lv = ns.Levels(inst)
		return { title = inst.name .. (lv ~= "" and (" " .. DIM .. lv .. "|r") or ""), icon = ICON_INSTANCE, rows = rows }
	elseif kind == "b" then
		local inst = ns.Instance(a)
		local src = inst and inst.list and inst.list[ns.SourceByKey(inst, b) or 0]
		if not src then
			return nil
		end
		local rows = { OpenRow("dungeons", inst, ns.SourceByKey(inst, b)) }
		local imm = ns.ImmuneLine(src)
		if imm then
			rows[#rows + 1] = { note = imm }
		end
		DropRows(rows, ns.Shown(src))
		rows[#rows + 1] = { note = ns.NOTE }
		return {
			title = (src.kind == "trash" and "Trash" or src.name) .. DIM .. ", " .. inst.name .. "|r",
			icon = ns.IsPool(src) and ICON_INSTANCE or ICON_BOSS,
			rows = rows,
		}
	elseif kind == "i" then
		local rows = {}
		for _, w in ipairs(ns.Drops(a)) do
			rows[#rows + 1] = SourceEntry(w.inst, w.n, ns.ChanceText(w.e) .. DIM .. ", " .. w.inst.name .. "|r")
		end
		if #rows == 0 then
			return nil
		end
		local best = ns.BestDrop(a)
		table.insert(rows, 1, OpenRow("dungeons", best.inst, best.n))
		rows[#rows + 1] = { note = ns.NOTE }
		return { title = ns.Colored(a), icon = Icon(a), item = a, rows = rows }
	end
	return nil
end

-- ---------------------------------------------------------------- feature

local function Help()
	local c = ns.slash[1]
	ns:Print(("%s opens the window; %s <name> opens that dungeon, raid or boss, or searches for it; %s options opens the settings; %s errors shows what went wrong. Alt-click an item in the window to put it on your wishlist."):format(c, c, c, root.cmd))
end

function ns.OnSlash(msg)
	msg = strtrim(tostring(msg or ""))
	local word = root.Lower(msg)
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
	if inst and (ns.db.src ~= nil or type(ns.db.name) == "string") then
		local src = inst.list[ns.SourceIndex(inst, ns.db.src, ns.db.npc, ns.db.name)]
		return DIM .. "Last: " .. ShortName(src) .. ", " .. inst.name .. "|r"
	end
	return DIM .. ("%d dungeons and raids"):format(#D().instances) .. "|r"
end

function ns.OnOptionChanged(key)
	if key == "minimap" then
		root.UpdateLaunchers(true)
		return
	end
	if ns.WishChanged then
		ns.WishChanged() -- Show Both Factions' Items changes what the wishlist's chances come from
	end
	if ns.RefreshWindow then
		root.TryQuiet(ns, "refresh", ns.RefreshWindow)
	end
end

function ns.OnDisable()
	if ns.CloseWindow then
		ns.CloseWindow()
	end
end
