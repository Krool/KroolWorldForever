-- Loot Browser's wishlist and the lines it adds to every item tooltip (test.lua includes this file; LB carries
-- check, ns, root, plain, capture). Runs on the real Data.lua and TabUpgrades.lua.
do
	local check, ns, root, plain, capture = LB.check, LB.ns, LB.root, LB.plain, LB.capture

	AltDown = false
	function IsAltKeyDown()
		return AltDown
	end

	local function lines()
		return table.concat(GameTooltip.left, "|")
	end
	local function lineAt(text)
		for i, l in ipairs(GameTooltip.left) do
			if l == text then
				return i
			end
		end
	end
	-- An item tooltip that is not the window's (bags, chat, the auction house).
	local bag = {}
	local function hover(id)
		GameTooltip:SetOwner(bag)
		GameTooltip:Reset()
		GameTooltip:SetItemByID(id)
	end
	local function rowWith(pane, text)
		for _, r in ipairs(pane.rows) do
			if r.shown and plain(r.text.text) == text then
				return r
			end
		end
	end

	ns.db.wish = nil
	ns.WishChanged()
	ns.db.bothFactions = false

	-- ------------------------------------------------------------ the tooltip's lines
	hover(7230)
	local at = lineAt("Where it comes from:")
	check("where: a header under any item's tooltip", at ~= nil, true)
	check("where: the boss, its instance and its chance", at and GameTooltip.left[at + 1], "Mr. Smite, Deadmines")
	check("where: the chance on the right", at and GameTooltip.right[at + 1], "24%")
	check("where: no wishlist line before anything is wished for", lines():find("wishlist", 1, true), nil)

	-- An item many bosses drop: three lines, the rest behind Shift.
	local many, count
	for id in pairs(ns.Data.items) do
		local n = 0
		for _, w in ipairs(ns.Drops(id)) do
			n = n + (w.e.world and 0 or 1)
		end
		if n >= 5 then
			many, count = id, n
			break
		end
	end
	check("where: the data has an item five sources drop", many ~= nil, true)
	if many then
		hover(many)
		at = lineAt("Where it comes from:")
		local gear = ns.GearSources(many) or {}
		local total = count + #gear
		check("where: three lines, then how many more", at and GameTooltip.left[at + 4], (total - 3) .. " more: hold Shift")
		check("where: the likeliest first", at and tonumber((GameTooltip.right[at + 1]:gsub("%%", ""))) >= tonumber((GameTooltip.right[at + 2]:gsub("%%", ""))), true)
		ShiftDown = true
		hover(many)
		at = lineAt("Where it comes from:")
		local shown = math.min(total, 12)
		check("where: Shift shows up to twelve", at and GameTooltip.left[at + shown] ~= nil and not GameTooltip.left[at + shown]:find(" more:", 1, true), true)
		ShiftDown = false
	end

	-- Gear a quest gives (the Upgrades data), with no boss drop: its quest line.
	local up = ns.TabData.upgrades
	local quest
	for id, info in pairs(up.info) do
		for n in (tostring(info):match(";([%d,]*)$") or ""):gmatch("%d+") do
			local s = up.src[tonumber(n)]
			if type(s) == "string" and s:sub(1, 2) == "-q" and s:sub(3, 3) ~= "^" and #ns.Drops(id) == 0 then
				quest = id
			end
		end
		if quest then
			break
		end
	end
	check("where: the data has quest gear no boss drops", quest ~= nil, true)
	if quest then
		hover(quest)
		at = lineAt("Where it comes from:")
		local q = false
		for i = (at or #GameTooltip.left) + 1, #GameTooltip.left do
			q = q or GameTooltip.left[i]:find("^Quest: ") ~= nil
		end
		check("where: gear's quest", q, true)
	end
	-- The other faction's source is left out, like the window's lists.
	local horde
	for id, info in pairs(up.info) do
		local list = tostring(info):match(";([%d,]*)$") or ""
		local only = list ~= ""
		for n in list:gmatch("%d+") do
			local s = up.src[tonumber(n)]
			only = only and type(s) == "string" and s:sub(1, 1) == "h"
		end
		if only and #ns.Drops(id) == 0 then
			horde = id
			break
		end
	end
	if horde then
		hover(horde)
		check("where: a Horde-only source is left out for the Alliance", lineAt("Where it comes from:"), nil)
		ns.db.bothFactions = true
		hover(horde)
		check("...and listed with Show Both Factions' Items", lineAt("Where it comes from:") ~= nil, true)
		ns.db.bothFactions = false
	end

	root.SetOption(ns, "whereTip", false)
	hover(7230)
	check("Show Where Items Drop On Tooltips off: no lines", lineAt("Where it comes from:"), nil)
	root.SetOption(ns, "whereTip", true)

	GameTooltip:Reset()
	local ok = pcall(ns.OnWhereTooltip, GameTooltip, { id = Secret() })
	check("a secret item id adds nothing and does not error", ok and #GameTooltip.left, 0)

	-- ------------------------------------------------------------ the wishlist
	check("the Wishlist tab is there while it is empty", ns.TabAvailable("wishlist"), true)
	local d = ns.WishTab()
	check("...with no groups, and says how to fill it", #d.groups == 0 and d.empty:find("Alt-click", 1, true) ~= nil, true)
	ns.db.tab = "wishlist"
	ns.OnOpen()
	local f = ns.WindowFrame()
	check("...and the window says so", f.empty.text, d.empty)
	local tab
	for _, t in ipairs(f.tabs) do
		tab = t.key == "wishlist" and t or tab
	end
	check("...under the Wishlist tab", tab and tab.text, "Wishlist")

	-- Alt-click the hammer on Mr. Smite's list.
	local dm = ns.Instance(36)
	ns.db.tab = "dungeons"
	ns.Select(dm, ns.SourceIndex(dm, 646))
	ns.RefreshWindow()
	local hammer = rowWith(f.right, "Smite's Mighty Hammer")
	AltDown = true
	hammer.scripts.OnClick(hammer, "LeftButton")
	AltDown = false
	check("Alt-click puts it on your wishlist", ns.Wished(7230), true)
	check("...kept under this character", type(ns.db.wish[root.CharKey()]) == "table" and type(ns.db.wish[root.CharKey()][7230]), "number")
	check("...and stays on Dungeons", ns.CurrentTab(), "dungeons")
	hammer = rowWith(f.right, "Smite's Mighty Hammer")
	check("its row gets the star", hammer.right.text:find("UI-RaidTargetingIcon_1", 1, true) ~= nil, true)
	local function smiteRow()
		for _, r in ipairs(f.mid.rows) do
			if r.shown and plain(r.text.text):find("Mr. Smite", 1, true) then
				return r
			end
		end
	end
	check("...and so does the boss that drops it", smiteRow().right.text:find("UI-RaidTargetingIcon_1", 1, true) ~= nil, true)
	GameTooltip:Reset()
	smiteRow().scripts.OnEnter(smiteRow())
	check("...whose tooltip counts it", lines():find("1 on your wishlist.", 1, true) ~= nil, true)
	GameTooltip:Reset()
	hammer.scripts.OnEnter(hammer)
	check("its row's tooltip says so", lines():find("On your wishlist.", 1, true) ~= nil, true)
	check("...and how to take it off", GameTooltip.left[#GameTooltip.left], "Alt-click to take it off your wishlist")
	check("...without the every-tooltip lines", lineAt("Where it comes from:"), nil)
	hover(7230)
	check("any tooltip of it says it is on your wishlist", lines():find("On your wishlist.", 1, true) ~= nil, true)

	d = ns.WishTab()
	local you = d.groups[1]
	check("the tab: your group first", you and you.name, "You")
	check("...All Items, with its best chance", you.lists[1].name == "All Items" and you.lists[1].items, "7230:24%")
	local deadmines
	for _, l in ipairs(you.lists) do
		if l.name == dm.name then
			deadmines = l
		end
	end
	check("...and a list for the dungeon that drops it", deadmines and deadmines.items, "7230:24%")
	check("...under its header", you.lists[2].head, "Where They Drop")
	check("its tooltip in the tab says where", d.tips[7230]:find("Mr. Smite, Deadmines: 24%", 1, true) ~= nil, true)
	ns.ShowTab("wishlist")
	check("the window's Wishlist tab lists it", rowWith(f.right, "Smite's Mighty Hammer") ~= nil, true)

	-- Gear no boss drops goes under Elsewhere.
	if quest then
		ns.ToggleWish(quest)
		d = ns.WishTab()
		local last = d.groups[1].lists[#d.groups[1].lists]
		check("gear no boss drops: Elsewhere", last.name == "Elsewhere" and last.items, quest .. ":")
		ns.ToggleWish(quest)
	end

	-- Another tracked character's wishlist.
	root.Chars()["Ash-Vale"] = { name = "Ash", realm = "Vale", level = 20, seen = 1, track = true }
	ns.db.wish["Ash-Vale"] = { [7230] = 1 }
	ns.WishChanged()
	hover(7230)
	check("another character's wish shows on the tooltip", lines():find("On Ash's wishlist.", 1, true) ~= nil, true)
	check("...and is a group of the tab", ns.WishTab().groups[2] and ns.WishTab().groups[2].name, "Ash")
	root.SetTracked("Ash-Vale", false)
	hover(7230)
	check("untracked: its wish is hidden", lines():find("Ash", 1, true), nil)
	check("...and so is its group", ns.WishTab().groups[2], nil)
	check("...but kept", type(ns.db.wish["Ash-Vale"]), "table")
	root.ForgetChar("Ash-Vale")
	check("forgotten: its wishlist goes too", ns.db.wish["Ash-Vale"], nil)

	local found = false
	for _, e in ipairs(ns.Search({ "deadmines" })) do
		found = found or plain(e.right or "") == "Wishlist"
	end
	check("the hub search leaves your wishlist out", found, false)

	-- Alt-click again takes it off; the empty list goes from the saved data.
	ns.ShowTab("dungeons")
	hammer = rowWith(f.right, "Smite's Mighty Hammer")
	AltDown = true
	hammer.scripts.OnClick(hammer, "LeftButton")
	AltDown = false
	check("Alt-click again takes it off", ns.Wished(7230), false)
	check("...and an empty wishlist is not kept", ns.db.wish[root.CharKey()], nil)
	check("...the star goes", rowWith(f.right, "Smite's Mighty Hammer").right.text:find("RaidTargetingIcon", 1, true), nil)
	check("...from the boss too", smiteRow().right.text:find("RaidTargetingIcon", 1, true), nil)
	check("...and the tab is empty again", #ns.WishTab().groups, 0)

	-- Off: the tooltips stay as the game has them.
	ns.ToggleWish(7230)
	capture(function()
		SlashCmdList.KROOLWORLDFOREVER("lootbrowser off")
	end)
	hover(7230)
	check("/kw lootbrowser off: no tooltip lines", lines():find("wishlist", 1, true) == nil and lineAt("Where it comes from:") == nil, true)
	capture(function()
		SlashCmdList.KROOLWORLDFOREVER("lootbrowser on")
	end)
	ns.ToggleWish(7230)
	f:Hide()
	ns.db.tab = nil
end
