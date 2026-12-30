-- Supplies Check behavior checks. Runs after stubs.lua and the whole bundle.

local failures, count = 0, 0
local realPrint = print
local function check(label, got, want)
	count = count + 1
	if got ~= want then
		failures = failures + 1
		realPrint("FAIL: " .. label .. " (got " .. tostring(got) .. ", want " .. tostring(want) .. ")")
	else
		realPrint("ok:   " .. label)
	end
end
local function capture(fn)
	local out = {}
	print = function(...)
		local t = {}
		for i = 1, select("#", ...) do
			t[#t + 1] = tostring((select(i, ...)))
		end
		out[#out + 1] = table.concat(t, " ")
	end
	local ok, err = pcall(fn)
	print = realPrint
	if not ok then
		error(err)
	end
	return table.concat(out, "\n")
end
local function has(text, needle)
	return tostring(text):find(needle, 1, true) ~= nil
end

local root = __ns
local ns = root.features.supplies
local D = ns.Data

local ANKH, FISH_OIL, SCALES, SOUL_SHARD = 17030, 17058, 17057, 6265
local REINCARNATION, WATER_WALKING = 20608, 546
local SPRING_WATER, MORNING_DEW, BREAD, MACKEREL, DUMPLINGS = 159, 8766, 4540, 787, 20452
local LINEN = 2589

local function Shown()
	local f = ns.CardFrame()
	return f ~= nil and f:IsShown() == true
end
local function CardText()
	local f = ns.CardFrame()
	if not f then
		return ""
	end
	local parts = { f.title:GetText() or "", "|" }
	for _, c in ipairs(f.cells) do
		if c.text:IsShown() then
			parts[#parts + 1] = c.text:GetText()
		end
	end
	if f.more:IsShown() then
		parts[#parts + 1] = f.more:GetText()
	end
	return table.concat(parts, " ")
end
local function Keys(lines)
	local out = {}
	for _, l in ipairs(lines) do
		out[#out + 1] = l.key
	end
	return table.concat(out, ",")
end
-- Walks out of town: the rest state goes from on to off.
local function LeaveTown()
	RestingNow = true
	FireEvent("PLAYER_UPDATE_RESTING")
	RestingNow = false
	FireEvent("PLAYER_UPDATE_RESTING")
end
local function Reset()
	ns.HideCard()
	wipe(BagCount)
	wipe(Known)
	wipe(Merchant)
	wipe(Sounds)
	Player.classFile, Player.level = "SHAMAN", 55
	Known[REINCARNATION], Known[WATER_WALKING] = true, true
	RestingNow, OnTaxiNow, DeadOrGhost, InCombat, ShiftDown = true, false, false, false, false
	Cursor = nil
	ns.db.chars = {}
	ns.db.leaving, ns.db.flying, ns.db.vendors, ns.db.reagents = true, true, true, true
	ns.db.water, ns.db.buffFood, ns.db.food = true, true, false
	ns.db.sound, ns.db.chat = "chime", false
	Clock = Clock + 100000
	ns.ResetSession()
	wipe(Worn)
	wipe(BagSlots)
	wipe(Durability)
	wipe(SkillRanks)
	PetOut, PetDiet, VendorRepairs, PetLevel, Linked = false, {}, false, nil, nil
	wipe(NotAnItem)
	wipe(WornLink)
	ns.db.ammo, ns.db.poisons, ns.db.petFood, ns.db.bandages, ns.db.repair = true, true, true, true, true
	ns.db.repairAt = "50"
	FireEvent("MERCHANT_CLOSED")
	FireEvent("PLAYER_ENTERING_WORLD")
end
-- Everything a level 55 shaman is asked for, in the bags.
local function Stock()
	BagCount[ANKH], BagCount[FISH_OIL], BagCount[MORNING_DEW], BagCount[DUMPLINGS] = 1, 1, 5, 2
end

-- ---------------------------------------------------------------- lifecycle and data

FireEvent("ADDON_LOADED", "KroolWorldForever")
local db = KroolWorldForeverDB.features.supplies
check("feature slice created", type(db), "table")
check("on by default", db.enabled, true)
check("leaving town on by default", db.leaving, true)
check("flight masters on by default", db.flying, true)
check("vendors on by default", db.vendors, true)
check("reagents, water and buff food on by default", db.reagents and db.water and db.buffFood, true)
check("plain food off by default", db.food, false)
check("soft chime by default", db.sound, "chime")
capture(function()
	FireEvent("PLAYER_LOGIN")
end)
check("enabled after login", ns.enabled, true)

local byName = {}
for _, e in ipairs(D.REAGENTS) do
	byName[e[1] .. "/" .. e[2]] = e[3]
end
check("data: Reincarnation takes an Ankh", byName["Reincarnation/SHAMAN"] and byName["Reincarnation/SHAMAN"][2], ANKH)
check("data: Water Walking takes Fish Oil", byName["Water Walking/SHAMAN"] and byName["Water Walking/SHAMAN"][2], FISH_OIL)
check("data: Rebirth has five ranks, five seeds", byName["Rebirth/DRUID"] and #byName["Rebirth/DRUID"], 10)
check("data: Soul Fire takes a Soul Shard", byName["Soul Fire/WARLOCK"] and byName["Soul Fire/WARLOCK"][2], SOUL_SHARD)
check("data: no Engraving spells (they use nothing)", byName["Engrave Gloves - Lava Burst/SHAMAN"], nil)
check("data: reagent names", D.NAMES[ANKH], "Ankh")
check("data: Refreshing Spring Water is a drink at 1", D.DRINKS[SPRING_WATER], 1)
check("data: Morning Glory Dew is a drink at 45", D.DRINKS[MORNING_DEW], 45)
check("data: Tough Hunk of Bread is food", D.FOODS[BREAD], 1)
check("data: Forever's trigger-aura foods are food (Slitherskin Mackerel)", D.FOODS[MACKEREL], 1)
check("data: Scroll of Arcane Recovery is no drink", D.DRINKS[211953], nil)
check("data: no Deprecated items", D.DRINKS[2071], nil)
check("hub: an icon", ns.icon, 133439)
check("hub: a blurb", type(ns.blurb), "string")

-- ---------------------------------------------------------------- the lines

Reset()
local lines = ns.Lines()
check("shaman 55: Ankh, Fish Oil, water, buff food", Keys(lines), "i:17030,i:17058,water,buff")

-- Reagent Economy (0.72.0; owner, 2026-12-30: "i have the legacy talent to not need reagents sold by vendor").
do
	local function Free(list)
		local out = {}
		for _, l in ipairs(list) do
			if l.free then
				out[#out + 1] = l.key
			end
		end
		return table.concat(out, ",")
	end
	check("data: vendors sell Ankhs, not Fish Oil, Fish Scales or Soul Shards", D.SOLD[ANKH] == true and not D.SOLD[FISH_OIL] and not D.SOLD[SCALES] and not D.SOLD[SOUL_SHARD], true)
	check("without the talent nothing is free", Free(ns.Lines()), "")
	check("...and the Ankh is short", has(Keys(ns.Short()), "i:17030"), true)
	Known[1225503] = true
	check("Reagent Economy: the Ankh is not needed, Fish Oil (no vendor) still is", Free(ns.Lines()), "i:17030")
	check("...so only the Fish Oil is short", has(Keys(ns.Short()), "i:17030") == false and has(Keys(ns.Short()), "i:17058"), true)
	check("...the list says so", ns.CountText(ns.Lines()[1], " / "), "not needed")
	Known[1225503] = nil
	local real = C_Traits
	local rank = 1
	C_Traits = {
		GetConfigIDByTreeID = function(tree)
			return tree == 1189 and 55 or nil
		end,
		GetNodeInfo = function(config, node)
			return config == 55 and node == 110309 and { activeRank = rank } or nil
		end,
	}
	check("the talent's node counts when the spellbook does not list it", Free(ns.Lines()), "i:17030")
	rank = 0
	check("...unspent it does not", Free(ns.Lines()), "")
	rank = Secret()
	check("...nor a secret rank", Free(ns.Lines()), "")
	C_Traits = real
end
check("a spell not known is not checked (Water Breathing)", has(Keys(lines), "i:" .. SCALES), false)
check("the line names its spell", lines[1].spells[1], "Reincarnation")
check("all short with empty bags", #ns.Short(lines), 4)
Stock()
check("stocked: nothing short", #ns.Short(), 0)
BagCount[MORNING_DEW], BagCount[SPRING_WATER] = 0, 3
check("a level 1 drink counts at 55", #ns.Short(), 0)
BagCount[SPRING_WATER] = 0
check("no drink: water short", Keys(ns.Short()), "water")
Player.level = 40
BagCount[MORNING_DEW] = 5
check("a level 45 drink does not count at 40 (nor level 45 buff food)", Keys(ns.Short()), "water,buff")

Reset()
Player.classFile = "WARRIOR"
check("warrior: no water line, buff food only", Keys(ns.Lines()), "buff")
ns.db.food = true
check("plain food on: a food line", Keys(ns.Lines()), "buff,food")
BagCount[BREAD] = 4
check("bread is food, not buff food", Keys(ns.Short()), "buff")

Reset()
Player.classFile = "DRUID"
wipe(Known)
Known[20484], Known[20739] = true, true -- Rebirth ranks 1 and 2
lines = ns.Lines()
check("druid: Rebirth names the seed of its highest rank (Stranglethorn Seed)", lines[1].key, "i:17035")
BagCount[17034] = 1 -- a Maple Seed still casts rank 1
check("druid: a lower rank's seed counts", ns.Short(lines)[1] and ns.Short()[1].key ~= "i:17035", true)

Reset()
Player.classFile = "WARLOCK"
wipe(Known)
Known[6353], Known[697], Known[5699] = true, true, true
lines = ns.Lines()
check("warlock: spells sharing a reagent share a line", lines[1].key, "i:6265")
check("warlock: the line names each spell", #lines[1].spells, 3)

-- ---------------------------------------------------------------- how many you want

Reset()
Stock()
ns.SetNeed("water", 20)
check("wanting 20 water with 5: short", Keys(ns.Short()), "water")
local water
for _, l in ipairs(ns.Lines()) do
	if l.key == "water" then
		water = l
	end
end
check("the entry says how many", ns.Entry(water), "Water (5 of 20)")
check("wanting 1 says just the name", ns.Entry({ label = "Ankh", have = 0, need = 1 }), "Ankh")
check("wanting is kept per character", ns.db.chars["Stone-God"].need.water, 20)
check("never under 1", ns.SetNeed("water", 0), 1)
check("never over the cap", ns.SetNeed("water", 999), ns.MAX_NEED)
ns.SetNeed("water", 1)
check("back to 1: not stored", ns.db.chars["Stone-God"].need.water, nil)

-- ---------------------------------------------------------------- lines off

Reset()
ns.SetWatched("i:" .. FISH_OIL, false)
check("a reagent line off: not short", has(Keys(ns.Short()), "17058"), false)
check("a reagent line off: still listed for the window", has(Keys(ns.Lines(true)), "17058"), true)
ns.SetWatched("i:" .. FISH_OIL, true)
check("back on", has(Keys(ns.Short()), "17058"), true)
ns.SetWatched("water", false)
check("water unticked: off on this character", ns.Mine().skip.water, true)
check("...the setting stays on", db.water, true)
check("water off: not short", has(Keys(ns.Short()), "water"), false)
root.SetOption(ns, "water", false)
root.SetOption(ns, "water", true)
check("...and stays off here when the setting changes", has(Keys(ns.Short()), "water"), false)
ns.SetWatched("water", true)
check("ticked again: it follows the setting", ns.Mine().skip.water, nil)
root.SetOption(ns, "reagents", false)
check("Class Reagents off: no reagent lines", Keys(ns.Short()), "water,buff")
ns.SetWatched("i:" .. FISH_OIL, true)
check("a reagent ticked here while Class Reagents is off: on here", has(Keys(ns.Short()), "17058"), true)
ns.SetWatched("i:" .. FISH_OIL, false)
check("...unticked again: the setting's", ns.Mine().skip["i:" .. FISH_OIL], nil)
root.SetOption(ns, "reagents", true)
check("Food off in the settings: no food line", has(Keys(ns.Short()), "food"), false)
ns.SetWatched("food", true)
check("Food ticked here: on for this character", ns.Mine().skip.food, false)
check("...short of food", has(Keys(ns.Short()), "food"), true)
ns.db.chars["Other-Alt"] = { need = {}, skip = {}, custom = {} }
check("...another character keeps the setting", ns.IsOff("food", ns.db.chars["Other-Alt"]), true)
ns.SetWatched("food", false)
check("...unticked: the setting's again", ns.Mine().skip.food, nil)

-- ---------------------------------------------------------------- your own items

Reset()
Stock()
check("add an item", ns.AddItem(LINEN, 10), true)
check("an added item is a line", Keys(ns.Short()), "c:" .. LINEN)
BagCount[LINEN] = 10
check("enough of it: stocked", #ns.Short(), 0)
check("added items are per character", ns.db.chars["Stone-God"].custom[LINEN], 10)
ns.AddItem(ANKH, 3)
check("an added reagent replaces its reagent line", Keys(ns.Lines()), "i:17058,water,buff,c:" .. ANKH .. ",c:" .. LINEN)
check("remove it", ns.RemoveItem(ANKH), true)
check("removed: the reagent line is back", Keys(ns.Lines()), "i:17030,i:17058,water,buff,c:" .. LINEN)
check("removing what is not there", ns.RemoveItem(12345), false)
check("parse a link", ns.ParseItem("|cffffffff|Hitem:2589::::::::|h[Linen Cloth]|h|r"), LINEN)
check("parse a bare id", ns.ParseItem(" 2589 "), LINEN)

Reset()
capture(function()
	SlashCmdList.KROOLWORLDFOREVER_SUPPLIES("add |cffffffff|Hitem:2589::::::::|h[Linen Cloth]|h|r 20")
end)
check("/kwsupplies add <link> 20", ns.Mine().custom[LINEN], 20)
capture(function()
	SlashCmdList.KROOLWORLDFOREVER_SUPPLIES("add 2592")
end)
check("/kwsupplies add <id>: wants 1", ns.Mine().custom[2592], 1)
capture(function()
	SlashCmdList.KROOLWORLDFOREVER_SUPPLIES("remove 2592")
end)
check("/kwsupplies remove <id>", ns.Mine().custom[2592], nil)
local out = capture(function()
	SlashCmdList.KROOLWORLDFOREVER_SUPPLIES("list")
end)
check("/kwsupplies list: the status", has(out, "Short on:"), true)
check("/kwsupplies list: each line", has(out, "Fish Oil"), true)
capture(function()
	SlashCmdList.KROOLWORLDFOREVER_SUPPLIES("")
end)
check("/kwsupplies alone opens the window", ns.WindowFrame() ~= nil and ns.WindowFrame():IsShown(), true)
capture(function()
	SlashCmdList.KROOLWORLDFOREVER_SUPPLIES("")
end)
check("and again closes it", ns.WindowFrame():IsShown(), false)
out = capture(function()
	SlashCmdList.KROOLWORLDFOREVER_SUPPLIES("what")
end)
check("/kwsupplies <unknown word>: the help", has(out, "opens the window"), true)

-- ---------------------------------------------------------------- leaving town

Reset()
LeaveTown()
check("leaving town short: the card", Shown(), true)
check("leaving town: its title", has(CardText(), "Leaving town short on:"), true)
check("leaving town: names the Ankh", has(CardText(), "Ankh"), true)
check("leaving town: names the Fish Oil", has(CardText(), "Fish Oil"), true)
check("leaving town: names water", has(CardText(), "Water"), true)
check("leaving town: a chime", Sounds[1], 18019)

ns.HideCard()
LeaveTown()
check("again within the wait, nothing new: quiet", Shown(), false)
ns.AddItem(LINEN, 1)
LeaveTown()
check("again within the wait, something new: the card", Shown(), true)
ns.HideCard()
Clock = Clock + ns.QUIET
LeaveTown()
check("after the wait: the card again", Shown(), true)

Reset()
Stock()
LeaveTown()
check("stocked: no card", Shown(), false)

Reset()
RestingNow = false
FireEvent("PLAYER_ENTERING_WORLD")
FireEvent("PLAYER_UPDATE_RESTING")
check("logged in out of town: nothing", Shown(), false)

Reset()
RestingNow = true
FireEvent("PLAYER_UPDATE_RESTING")
OnTaxiNow = true
RestingNow = false
FireEvent("PLAYER_UPDATE_RESTING")
check("flying out of town: no leaving card", Shown(), false)

Reset()
FireEvent("PLAYER_LEAVING_WORLD")
RestingNow = false
FireEvent("PLAYER_UPDATE_RESTING")
check("a hearth or portal out of town: no leaving card", Shown(), false)
FireEvent("PLAYER_ENTERING_WORLD")
RestingNow = true
FireEvent("PLAYER_UPDATE_RESTING")
LeaveTown()
check("after the loading screen, walking out warns again", Shown(), true)

Reset()
DeadOrGhost = true
LeaveTown()
check("dead or a ghost: quiet", Shown(), false)

Reset()
ns.db.leaving = false
LeaveTown()
check("When You Leave Town off: quiet", Shown(), false)

Reset()
RestingNow = nil -- the client will not say
FireEvent("PLAYER_UPDATE_RESTING")
check("rest state unknown: nothing, no error", Shown(), false)

-- ---------------------------------------------------------------- flight masters

Reset()
FireEvent("TAXIMAP_OPENED")
check("flight map: the card", Shown(), true)
check("flight map: its title", has(CardText(), "Flying out short on:"), true)
Reset()
ns.db.flying = false
FireEvent("TAXIMAP_OPENED")
check("At Flight Masters off: quiet", Shown(), false)

-- ---------------------------------------------------------------- vendors

Reset()
Stock()
BagCount[FISH_OIL] = 0
Merchant = { SPRING_WATER, ANKH, FISH_OIL }
FireEvent("MERCHANT_SHOW")
check("a vendor that sells what you lack: the card", Shown(), true)
check("vendor: its title", has(CardText(), "This vendor sells"), true)
check("vendor: names the Fish Oil", has(CardText(), "Fish Oil"), true)
check("vendor: not the Ankh you have", has(CardText(), "Ankh"), false)
ns.HideCard()
FireEvent("MERCHANT_UPDATE")
check("vendor: once a visit", Shown(), false)
FireEvent("MERCHANT_CLOSED")

Reset()
BagCount[ANKH], BagCount[FISH_OIL], BagCount[DUMPLINGS] = 1, 1, 1
FoodNames[MORNING_DEW] = "Morning Glory Dew"
Merchant = { SPRING_WATER, MORNING_DEW, BREAD }
FireEvent("MERCHANT_SHOW")
check("vendor water: the best drink it sells for your level", has(CardText(), "Morning Glory Dew"), true)
check("vendor water: says it is for water", has(CardText(), "(Water)"), true)
FireEvent("MERCHANT_CLOSED")

Reset()
Stock()
Merchant = { SPRING_WATER, ANKH }
FireEvent("MERCHANT_SHOW")
check("stocked at a vendor: no card", Shown(), false)
FireEvent("MERCHANT_CLOSED")

Reset()
Merchant = {}
FireEvent("MERCHANT_SHOW")
check("vendor list not loaded: nothing yet", Shown(), false)
Merchant = { ANKH }
FireEvent("MERCHANT_UPDATE")
check("vendor list loads: the card", Shown(), true)
FireEvent("MERCHANT_CLOSED")
ns.HideCard()
FireEvent("MERCHANT_UPDATE")
check("vendor closed: updates do nothing", Shown(), false)

Reset()
ns.db.vendors = false
Merchant = { ANKH }
FireEvent("MERCHANT_SHOW")
check("At Vendors off: quiet", Shown(), false)
FireEvent("MERCHANT_CLOSED")

-- ---------------------------------------------------------------- the card

Reset()
ns.db.chat = true
out = capture(function()
	LeaveTown()
end)
check("chat on: printed", has(out, "Leaving town short on: Ankh"), true)
ns.db.chat = false
local card = ns.CardFrame()
card.scripts.OnEnter(card)
check("hover: the card stops fading", card.life.playing, false)
check("hover: the tooltip lists each", has(table.concat(GameTooltip.lines or {}, "\n"), "Leaving town"), true)
card.scripts.OnLeave(card)
check("mouse leaves: it lingers", card.linger.playing, true)
FinishAnimations()
check("mouse leaves: gone after", Shown(), false)
local many = {}
for i = 1, 6 do
	many[i] = { icon = 1, text = "thing " .. i }
end
ns.ShowCard("t", many)
check("more than four: the rest counted", has(CardText(), "thing 4 |cff") and has(CardText(), "and 2 more"), true)
-- 0.69.0 (owner, 2026-12-22: "why is this icon so hard to line up with the text?"): an icon in the text of a card that
-- slides is left behind by the slide, so each is a texture of its own.
check("the card's small icons are textures beside the words, none in the text", type(card.cells[1].icon) == "table" and not has(CardText(), "|T"), true)
do
	local widths, points = {}, {}
	for i, c in ipairs(card.cells) do
		c.text.GetStringWidth = function(self)
			return 7 * #tostring(self.text)
		end
		c.text.SetWidth = function(_, w)
			widths[i] = w
		end
	end
	card.more.GetStringWidth = function(self)
		return 5 * #tostring(self.text)
	end
	card.more.SetPoint = function(_, ...)
		points[#points + 1] = { ... }
	end
	local wide = {}
	for i = 1, 4 do
		wide[i] = { icon = 1, text = ("wide entry %d "):format(i) .. ("x"):rep(20) } -- 34 letters, 238 wide
	end
	ns.ShowCard("t", wide)
	check("entries that do not fit the card are counted, not run off it", has(CardText(), "wide entry 1") and not has(CardText(), "wide entry 2") and has(CardText(), "and 3 more"), true)
	check("...right after the last one shown", points[#points][2] == card.cells[1].text, true)
	ns.ShowCard("t", { { icon = 1, text = ("y"):rep(200) } })
	check("one entry too long for the card is cut to fit it", widths[1] > 300 and widths[1] < 560, true)
	ns.ShowCard("t", { { icon = 1, text = "short" } })
	check("...and the next one gets its own width back", widths[1], 0)
	check("...with nothing left over from the longer card", CardText(), "t | short")
	local slides = 0
	for _, a in ipairs(card.life.anims) do
		slides = slides + (a.kind == "Translation" and 1 or 0)
	end
	check("the card starts low and rises to its place, so hovering does not drop it", slides, 2)
end
ns.ShowCard("t", many)
card.scripts.OnClick(card, "LeftButton")
check("click hides it", Shown(), false)
ns.ShowCard("t", many)
card.scripts.OnClick(card, "RightButton")
check("right-click opens the window", ns.WindowFrame() ~= nil and ns.WindowFrame():IsShown(), true)
ns.CloseWindow()

-- ---------------------------------------------------------------- the window

Reset()
ns.OnOpen()
local win = ns.WindowFrame()
check("window opens", win:IsShown(), true)
check("window: a row per line", win.rows[4] ~= nil and win.rows[4]:IsShown(), true)
check("window: the Ankh row", win.rows[1].key, "i:17030")
check("window: count shows short in red", has(win.rows[1].count:GetText(), "ff5555"), true)
check("window: banner", has(win.banner:GetText(), "Short on 4 things"), true)
win.rows[3].plus.scripts.OnClick(win.rows[3].plus)
check("window: + wants one more", ns.Need("water"), 2)
ShiftDown = true
win.rows[3].plus.scripts.OnClick(win.rows[3].plus)
ShiftDown = false
check("window: shift + wants five more", ns.Need("water"), 7)
win.rows[3].minus.scripts.OnClick(win.rows[3].minus)
check("window: - wants one fewer", ns.Need("water"), 6)
win.rows[2].check.scripts.OnClick(win.rows[2].check)
check("window: untick turns the line off", ns.Mine().skip["i:17058"], true)
Cursor = LINEN
win.drop.scripts.OnReceiveDrag(win.drop)
check("window: drop an item to watch it", ns.Mine().custom[LINEN], 1)
check("window: the item goes back", Cursor == nil and Cleared > 0, true)
local last = 0
for i, r in ipairs(win.rows) do
	if r:IsShown() then
		last = i
	end
end
check("window: the dropped item has a row", win.rows[last].key, "c:" .. LINEN)
win.rows[last].remove.scripts.OnClick(win.rows[last].remove)
check("window: remove stops watching it", ns.Mine().custom[LINEN], nil)
ns.OnOpen()
check("window toggles closed", win:IsShown(), false)

-- ---------------------------------------------------------------- hub, forgetting

Reset()
check("status: short on", has(ns.HubStatus(), "Short on:"), true)
Stock()
check("status: stocked", has(ns.HubStatus(), "Stocked"), true)
KroolWorldForeverDB.chars["Old-Alt"] = { level = 12 }
ns.db.chars["Old-Alt"] = { need = {}, skip = {}, custom = { [LINEN] = 5 } }
root.ForgetChar("Old-Alt")
check("forgetting a character drops its lists", ns.db.chars["Old-Alt"], nil)

-- ---------------------------------------------------------------- ammo (0.56.0)

local BOW, GUN, THROWN, QUIVER, POUCH = 2504, 2508, 2947, 7371, 7372
local ROUGH, RAZOR, LIGHT_SHOT, HEAVY_SHOT = 2512, 3030, 2516, 2519
ItemClass[BOW], ItemSub[BOW] = 2, 2
ItemClass[GUN], ItemSub[GUN] = 2, 3
ItemClass[THROWN], ItemSub[THROWN] = 2, 16
ItemClass[QUIVER], ItemSub[QUIVER] = 11, 2
ItemClass[POUCH], ItemSub[POUCH] = 11, 3
local function AmmoLine()
	for _, l in ipairs(ns.Lines(true)) do
		if l.key == "ammo" then
			return l
		end
	end
	return nil
end

check("ammo on by default", db.ammo, true)
check("data: Rough Arrow is an arrow anyone can fire", D.ARROWS[ROUGH], 1)
check("data: Heavy Shot is a bullet at 10", D.BULLETS[HEAVY_SHOT], 10)
check("data: no test arrows", D.ARROWS[2103], nil)
Reset()
Player.classFile = "WARRIOR"
check("no ranged weapon: no ammo line", AmmoLine(), nil)
Worn[18] = THROWN
check("a thrown weapon takes no ammo", AmmoLine(), nil)
Worn[18] = BOW
local a = AmmoLine()
check("a warrior's bow: an Arrows line", a and a.label, "Arrows")
check("...wanting one stack without a quiver", a and a.need, 200)
check("...short with none", a and ns.IsShort(a), true)
BagCount[ROUGH] = 150
check("150 arrows: one stack wanted, half of it still there", ns.IsShort(AmmoLine()), false)
BagCount[ROUGH] = 101
check("101: not yet", ns.IsShort(AmmoLine()), false)
BagCount[ROUGH] = 100
check("half a stack gone: short", ns.IsShort(AmmoLine()), true)
BagCount[ROUGH] = 200
check("a full stack: stocked", ns.IsShort(AmmoLine()), false)
BagCount[RAZOR] = 400
Player.level = 20
check("arrows above your level do not count", AmmoLine().have, 200)
Player.level = 55
check("...and do once you can fire them", AmmoLine().have, 600)
BagCount[RAZOR] = nil
BagCount[LIGHT_SHOT] = 1000
check("bullets do not count for a bow", AmmoLine().have, 200)
Worn[20], BagSlots[1] = QUIVER, 14
a = AmmoLine()
check("a 14-slot quiver: wants it full", a.need, 2800)
check("...200 of 2800 is short", ns.IsShort(a), true)
BagCount[ROUGH] = 2601
check("less than a stack missing: stocked", ns.IsShort(AmmoLine()), false)
BagCount[ROUGH] = 2600
check("a whole stack missing: short", ns.IsShort(AmmoLine()), true)
Worn[21], BagSlots[2] = POUCH, 10
check("an ammo pouch holds no arrows", AmmoLine().room, 2800)
Worn[18] = GUN
a = AmmoLine()
check("a gun: a Bullets line", a.label, "Bullets")
check("...the pouch is its room", a.need, 2000)
check("...counting bullets only", a.have, 1000)
ns.SetNeed("ammo", 1000)
check("set to five stacks", ns.Need("ammo"), 1000)
ns.SetNeed("ammo", 1050)
check("...rounded to a stack", ns.Need("ammo"), 1000)
ns.SetNeed("ammo", 50)
check("...at least one stack", ns.Need("ammo"), 200)
ns.SetNeed("ammo", 2000)
check("set to the pouch's own: it follows the pouch again", ns.Mine().need.ammo, nil)
BagCount[LIGHT_SHOT] = 400
LeaveTown()
check("leaving town short of bullets: the card", has(CardText(), "Bullets (400 of 2000)"), true)
ns.HideCard()
Merchant = { LIGHT_SHOT, HEAVY_SHOT }
FireEvent("MERCHANT_SHOW")
check("vendor: the best shot it sells, in whole stacks", has(CardText(), "Heavy Shot: 8 stacks"), true)
FireEvent("MERCHANT_CLOSED")
ns.SetWatched("ammo", false)
check("Ammo unticked: off on this character", ns.Mine().skip.ammo, true)
check("...the line stays in the window, off", AmmoLine().off, true)
check("...and is never short", has(Keys(ns.Short()), "ammo"), false)
Reset()
-- ---------------------------------------------------------------- poisons, pet food, bandages, repairs (0.57.0)

local INSTANT, INSTANT_II, JERKY, HAUNCH, LINEN_BANDAGE, MAGEWEAVE_BANDAGE = 6947, 6949, 117, 2287, 1251, 8544
local function LineOf(key)
	for _, l in ipairs(ns.Lines(true)) do
		if l.key == key then
			return l
		end
	end
	return nil
end

check("new checks on by default", db.poisons and db.petFood and db.bandages and db.repair, true)
check("Repair Below: 50% by default", db.repairAt, "50")
check("data: Instant Poison at 20", D.POISONS[INSTANT], 20)
check("data: Blinding Powder is not a poison", D.POISONS[5530], nil)
check("data: Silk Bandage needs 100 First Aid", D.BANDAGES[6450], 100)
check("data: Dense Runecloth Bandage is a bandage", D.BANDAGES[232433], 300)
check("data: battleground bandages left out", D.BANDAGES[19068], nil)
check("data: Tough Jerky is meat", D.PET_FOODS[1][JERKY], 1)
check("data: Slitherskin Mackerel is fish", D.PET_FOODS[2][MACKEREL] ~= nil, true)

-- Poisons: a rogue who learned them.
Reset()
Player.classFile = "ROGUE"
check("a rogue without Poisons: no poisons line", LineOf("poisons"), nil)
SkillRanks[40] = 1
check("Poisons learned: the line", LineOf("poisons") ~= nil, true)
check("...wanting 10 at first", LineOf("poisons").need, 10)
BagCount[INSTANT] = 10
check("10 Instant Poison: stocked", ns.IsShort(LineOf("poisons")), false)
BagCount[INSTANT], BagCount[INSTANT_II] = nil, 10
Player.level = 25
check("poisons above your level do not count", LineOf("poisons").have, 0)
ns.SetNeed("poisons", 4)
check("wanting fewer is kept", ns.Need("poisons"), 4)
ns.SetNeed("poisons", 10)
check("back to 10: the default again", ns.Mine().need.poisons, nil)
Player.classFile = "SHAMAN"
check("not a rogue: no poisons line", LineOf("poisons"), nil)

-- Pet food: a hunter's pet, its diet read while it is out.
Reset()
Player.classFile, Player.level = "HUNTER", 18
check("a hunter who never had a pet: no pet food line", LineOf("petfood"), nil)
PetOut, PetDiet, PetLevel = true, { "Meat" }, 18
FireEvent("UNIT_PET", "player")
local pf = LineOf("petfood")
check("a pet out: the line", pf ~= nil, true)
check("...named for the pet", pf and pf.spells and pf.spells[1], "Fang")
check("...its diet", pf and pf.pet.names, "Meat")
check("...its level", pf and pf.pet.level, 18)
check("...wanting 10", pf and pf.need, 10)
check("data: Tough Jerky's item level", D.PET_FOOD_ILVL[JERKY], 5)
BagCount[MACKEREL] = 20
check("fish does not count for a meat eater", LineOf("petfood").have, 0)
BagCount[JERKY] = 12
check("meat does", LineOf("petfood").have, 12)
PetOut = false
check("pet dismissed: the last one's diet is kept", LineOf("petfood") and LineOf("petfood").have, 12)
FoodNames[HAUNCH] = "Haunch of Meat"
PetOut, PetDiet = true, { "Viande" }
check("a diet named in another language: any pet food counts", LineOf("petfood").have, 32)
PetOut, PetDiet = true, { "Meat" }
FireEvent("UNIT_PET", "player")
PetOut = false
wipe(BagCount)
FoodNames[HAUNCH] = "Haunch of Meat"
Merchant = { JERKY, HAUNCH }
FireEvent("MERCHANT_SHOW")
check("a vendor with meat: the best for your level", has(CardText(), "Haunch of Meat"), true)
FireEvent("MERCHANT_CLOSED")
-- A pet refuses food 15 or more levels below its own.
BagCount[JERKY], BagCount[HAUNCH] = 12, 4
Player.level, PetOut, PetLevel = 25, true, 25
FireEvent("UNIT_PET", "player")
pf = LineOf("petfood")
check("a level 25 pet: Tough Jerky (item level 5) does not count", pf.have, 4)
check("...the jerky is named as too low", pf.refused, 12)
PetOut = false
Player.level = 30
check("dismissed, it keeps the level it had", LineOf("petfood").pet.level, 25)
Merchant = { JERKY, HAUNCH }
FireEvent("MERCHANT_SHOW")
check("a vendor: only food the pet still eats", has(CardText(), "Haunch of Meat") and not has(CardText(), "Jerky"), true)
FireEvent("MERCHANT_CLOSED")
ns.OnOpen()
local petRow
for _, r in ipairs(ns.WindowFrame().rows) do
	if r:IsShown() and r.key == "petfood" then
		petRow = r
	end
end
petRow.scripts.OnEnter(petRow)
local tip = table.concat(GameTooltip.lines, " | ")
check("the pet food tooltip: its diet and level rule", has(tip, "Fang eats Meat.") and has(tip, "15 or more levels below"), true)
check("...what in the bags is too low", has(tip, "Too low for Fang now, not counted: 12"), true)
ns.CloseWindow()
Player.classFile = "SHAMAN"
check("not a hunter: no pet food line", LineOf("petfood"), nil)
Reset()
Player.classFile = "WARLOCK"
PetOut, PetDiet = true, { "Meat" }
FireEvent("UNIT_PET", "player")
check("a warlock's demon: nothing saved", ns.Mine().pet, nil)

-- Bandages: once First Aid is learned, by its rank.
Reset()
check("no First Aid: no bandage line", LineOf("bandage"), nil)
SkillRanks[2942] = 110
check("First Aid learned: the line", LineOf("bandage") ~= nil, true)
check("...wanting 5", LineOf("bandage").need, 5)
BagCount[LINEN_BANDAGE], BagCount[MAGEWEAVE_BANDAGE] = 3, 10
check("bandages beyond your First Aid do not count", LineOf("bandage").have, 3)
check("...3 of 5 is short", ns.IsShort(LineOf("bandage")), true)
SkillRanks[2942], SkillRanks[129] = nil, 160
check("classic's First Aid line counts too", LineOf("bandage").have, 13)

-- Repairs: the most worn piece against Repair Below.
Reset()
check("nothing worn that wears: no repairs line", LineOf("repair"), nil)
Durability[1], Durability[5] = { 30, 60 }, { 90, 100 }
check("the most worn piece", LineOf("repair").have, 50)
check("at 50%: not below 50%", ns.IsShort(LineOf("repair")), false)
Durability[1] = { 20, 60 }
check("33%: short", ns.IsShort(LineOf("repair")), true)
check("its entry", ns.Entry(LineOf("repair")), "Repairs (gear at 33%)")
check("its count: the piece and Repair Below", ns.CountText(LineOf("repair"), " / "), "33% / 50%")
check("the pieces, most worn first", LineOf("repair").pieces[1].slot .. "," .. LineOf("repair").pieces[2].slot, "1,5")
check("Repair Below a step up", ns.StepRepairAt(1), 75)
check("...as the setting", db.repairAt, "75")
check("...not past 75%", ns.StepRepairAt(1), 75)
ns.StepRepairAt(-1)
check("...and down", ns.StepRepairAt(-1), 25)
check("...not under 25%", ns.StepRepairAt(-1), 25)
root.SetOption(ns, "repairAt", "50")
root.SetOption(ns, "repairAt", "25")
check("Repair Below 25%: 33% is fine", ns.IsShort(LineOf("repair")), false)
root.SetOption(ns, "repairAt", "50")
Stock()
LeaveTown()
check("leaving town worn: the card says so", has(CardText(), "Repairs (gear at 33%)"), true)
ns.HideCard()
VendorRepairs = true
Merchant = { LINEN }
FireEvent("MERCHANT_SHOW")
check("a vendor that repairs: its own title", has(CardText(), "This vendor repairs:"), true)
check("...and how worn", has(CardText(), "Repair here"), true)
FireEvent("MERCHANT_CLOSED")
VendorRepairs = false
ns.HideCard()
Merchant = { LINEN }
FireEvent("MERCHANT_SHOW")
check("a vendor that does not repair: no card for it", Shown() and has(CardText(), "Repair here"), false)
FireEvent("MERCHANT_CLOSED")
WornLink[1] = "|cff1eff00|Hitem:1:|h[Worn Helm]|h|r"
ns.OnOpen()
local repairRow
for _, r in ipairs(ns.WindowFrame().rows) do
	if r:IsShown() and r.key == "repair" then
		repairRow = r
	end
end
check("the window's repairs row", repairRow ~= nil and has(repairRow.count:GetText(), "33% / 50%"), true)
repairRow.plus.scripts.OnClick(repairRow.plus)
check("its + raises Repair Below", db.repairAt, "75")
repairRow.minus.scripts.OnClick(repairRow.minus)
check("its - lowers it", db.repairAt, "50")
repairRow.scripts.OnEnter(repairRow)
tip = table.concat(GameTooltip.lines, " | ")
check("its tooltip lists the pieces, worn first", has(tip, "[Worn Helm]|h|r = 33%"), true)
check("...and what a Spirit Healer would add", has(tip, "Spirit Healer: +"), true)
db.spirit = false
repairRow.scripts.OnEnter(repairRow)
check("...not with Spirit Healer Cost off", has(table.concat(GameTooltip.lines, " | "), "Spirit Healer"), false)
db.spirit = true
ShiftDown = true
repairRow.scripts.OnClick(repairRow)
ShiftDown = false
check("Shift-click links the most worn piece", Linked, WornLink[1])
ns.CloseWindow()
ns.SetWatched("repair", false)
check("Repairs unticked: off on this character", ns.Mine().skip.repair, true)
check("...never short", has(Keys(ns.Short()), "repair"), false)
Reset()

-- The review's cases (0.58.0).
Durability[1] = { 29, 100 }
check("29 of 100 reads 29%", ns.Durability(), 29)
wipe(Durability)
Durability[1] = { 10, 100 }
VendorRepairs = true
Merchant = {}
FireEvent("MERCHANT_SHOW")
check("a vendor that repairs and sells nothing: it says so", has(CardText(), "Repair here"), true)
FireEvent("MERCHANT_CLOSED")
ns.HideCard()
VendorRepairs = false
FireEvent("MERCHANT_SHOW")
check("a vendor that sells nothing and does not repair: no card", Shown(), false)
FireEvent("MERCHANT_CLOSED")
wipe(Durability)
Player.classFile = "HUNTER"
ns.Mine().pet = { diet = { 1 }, name = true, names = {}, level = "x" }
check("saved pet data of the wrong types: the line still builds", LineOf("petfood") ~= nil and LineOf("petfood").pet.name, nil)
ns.OnOpen()
check("...and the window fills", ns.WindowFrame().rows[1]:IsShown(), true)
ns.CloseWindow()
PetOut, PetDiet = true, { "Meat" }
FireEvent("UNIT_PET", "player")
C_PetInfo.PetAbandon()
check("abandoning the pet: the game's call ran", Abandoned, 1)
check("...and its pet food line goes", LineOf("petfood"), nil)
Player.classFile = "SHAMAN"
ns.Mine().skip.water = 1
check("a tick saved as something else: the setting's", ns.IsOff("water"), false)
ns.Mine().skip.water = nil
NotAnItem[20] = true
local said = capture(function()
	SlashCmdList.KROOLWORLDFOREVER_SUPPLIES("add 20")
end)
check("/kwsupplies add <an id that is no item>: refused", ns.Mine().custom[20] == nil and has(said, "there is no item 20"), true)
ns.AddItem(20, 2)
ns.OnOpen()
local ghost
for _, r in ipairs(ns.WindowFrame().rows) do
	if r:IsShown() and r.key == "c:20" then
		ghost = r
	end
end
ghost.scripts.OnEnter(ghost)
check("a watched id the client has nothing for: a plain tooltip, not an empty one", has(table.concat(GameTooltip.lines, " | "), "Wanted: 2. In your bags: 0."), true)
ns.db.leaving = false
ns.RefreshWindow()
check("the banner: leaving town off, flight masters on", has(ns.WindowFrame().banner:GetText(), "Warns at flight masters."), true)
ns.db.leaving, ns.db.flying, ns.db.vendors = false, false, false
ns.RefreshWindow()
check("...all three off", has(ns.WindowFrame().banner:GetText(), "warnings are off"), true)
ns.CloseWindow()
Reset()

-- The window's tooltips and Shift-click (0.58.0).
Stock()
BagCount[SPRING_WATER] = 9
check("in your bags: what counts, most first", (function()
	local t = {}
	for _, e in ipairs(ns.InBags(LineOf("water"))) do
		t[#t + 1] = e.id .. "x" .. e.n
	end
	return table.concat(t, ",")
end)(), SPRING_WATER .. "x9," .. MORNING_DEW .. "x5")
ns.OnOpen()
local win2 = ns.WindowFrame()
check("the Ankh row first", win2.rows[1].key, "i:" .. ANKH)
win2.rows[1].scripts.OnEnter(win2.rows[1])
check("a reagent row: the item, then its lines", has(table.concat(GameTooltip.lines, " | "), "Wanted: 1. In your bags: 1."), true)
GameTooltip:SetItemByID(ANKH) -- the game redraws it (the item arrived, a modifier key)
check("...which a redraw keeps", has(table.concat(GameTooltip.lines, " | "), "Used by: Reincarnation"), true)
local waterRow
for _, r in ipairs(win2.rows) do
	if r:IsShown() and r.key == "water" then
		waterRow = r
	end
end
waterRow.scripts.OnEnter(waterRow)
check("a water row lists what counts", has(table.concat(GameTooltip.lines, " | "), " = 9"), true)
ItemClass[ANKH] = 0
ShiftDown = true
win2.rows[1].scripts.OnClick(win2.rows[1])
ShiftDown = false
check("Shift-click a row: links it", Linked, "link")
Linked = nil
win2.rows[1].scripts.OnClick(win2.rows[1])
check("...a plain click links nothing", Linked, nil)
ItemClass[ANKH] = nil
ns.CloseWindow()
Reset()
-- ---------------------------------------------------------------- Spirit Healer

-- What a Spirit Healer's resurrection adds to the repair bill (0.68.0): 25% of each item's most, at least 1,
-- never past what it has left; priced per point by item level, subclass and quality.
Reset()
check("Spirit Healer Cost on by default", db.spirit, true)
check("a point of epic plate at item level 60: 55 x 2.5", ns.RepairCost(25, 60, 4, 4, 4), 3437)
check("a rare two-hander: 88 x 1.25", ns.RepairCost(12, 60, 3, 2, 8), 1320)
check("nothing lost costs nothing", ns.RepairCost(0, 60, 4, 4, 4), 0)
check("a poor item's point rounds up to 1 copper", ns.RepairCost(1, 1, 0, 4, 1), 1)
check("an item level the table lacks: not priced", ns.RepairCost(5, 500, 4, 4, 4), nil)
check("a class that is not weapon or armor: not priced", ns.RepairCost(5, 60, 4, 15, 0), nil)
check("nothing that wears: no pieces", ns.SpiritCost().pieces, 0)
check("...and says so", ns.SpiritText(), "no repairs: nothing you carry wears down")

-- Worn: epic plate chest, whole; a rare two-hander at 10%; broken uncommon leather legs.
Worn[5], Worn[16], Worn[7] = 9001, 9002, 9003
ItemFacts[9001], ItemFacts[9002], ItemFacts[9003] = { 4, 60, 4, 4 }, { 3, 60, 2, 8 }, { 2, 60, 4, 2 }
Durability[5], Durability[16], Durability[7] = { 100, 100 }, { 12, 120 }, { 0, 75 }
-- Carried: common mail (loses 12 of 50), a poor 3-point cloth (loses the 1-point floor), an item the client
-- cannot price yet.
BagSlots[0], BagSlots[1] = 2, 2
Bags[0], Bags[1] = { 0, 9004 }, { 9005, 9006 }
ItemFacts[9004], ItemFacts[9005] = { 1, 60, 4, 3 }, { 0, 1, 4, 1 }
BagDurability[0] = { [2] = { 50, 50 } }
BagDurability[1] = { [1] = { 3, 3 }, [2] = { 40, 40 } }
local r = ns.SpiritCost()
check("repairs now: the two-hander's 108 points and the broken legs", r.now, 11880 + 4125)
check("after: the chest's 25, the two-hander's last 12, the bag's mail and cloth", r.after, 3437 + 13200 + 4125 + 528 + 1)
check("what the resurrection adds", r.extra, 3437 + 1320 + 528 + 1)
check("the pieces that lose durability: the broken legs do not", r.pieces, 5)
check("the item it cannot price", r.unpriced, 1)
check("not free at 55", r.free, nil)
check("the line", ns.SpiritText(r), "+" .. root.Money(5286) .. " to your repairs (" .. root.Money(21291) .. " in all), 1 item not priced")

-- Everything broken already (0.68.2): nothing more to lose, but repairs are owed.
do
	local worn, bags = {}, { BagDurability[0], BagDurability[1] }
	for slot, d in pairs(Durability) do
		worn[slot] = d
	end
	wipe(Durability)
	wipe(BagDurability)
	Durability[7] = { 0, 75 }
	local b = ns.SpiritCost()
	check("all broken: no piece loses more", b.pieces == 0 and b.broken, 1)
	check("...the line says so, and what is owed", ns.SpiritText(b), "nothing more to repair: it is all broken already (" .. root.Money(4125) .. " in all)")
	for slot, d in pairs(worn) do
		Durability[slot] = d
	end
	BagDurability[0], BagDurability[1] = bags[1], bags[2]
end

-- The Spirit Healer's tooltip, and chat as you ask it to resurrect you.
GameTooltip.lines = {}
ns.OnUnitTooltip(GameTooltip, { guid = "Creature-0-1-0-1-6491-0000ABCD" })
check("the Spirit Healer's tooltip: two lines", #GameTooltip.lines, 2)
check("...the cost", has(GameTooltip.lines[1], "Resurrect here:") and has(GameTooltip.lines[1], root.Money(5286)), true)
check("...what it does", has(GameTooltip.lines[2], "loses 25% durability"), true)
GameTooltip.lines = {}
ns.OnUnitTooltip(GameTooltip, { guid = "Creature-0-1-0-1-13116-0000ABCD" })
check("a battleground's Spirit Guide: nothing", #GameTooltip.lines, 0)
ns.OnUnitTooltip(GameTooltip, { guid = "Player-1-0000ABCD" })
check("a player: nothing", #GameTooltip.lines, 0)
ns.OnUnitTooltip(GameTooltip, { guid = Secret("Creature-0-1-0-1-6491-0000ABCD") })
check("a secret GUID: nothing, no error", #GameTooltip.lines, 0)
local said = capture(function()
	FireEvent("CONFIRM_XP_LOSS")
end)
check("asking to resurrect: the cost in chat", has(said, "Spirit Healer: resurrecting here costs +" .. root.Money(5286)), true)
root.SetGeneral("quiet", true)
said = capture(function()
	FireEvent("CONFIRM_XP_LOSS")
end)
check("...in quiet chat too: it answers the player", has(said, "Spirit Healer:"), true)
root.SetGeneral("quiet", false)

Player.level = 9
check("below level 10: free", ns.SpiritCost().free, true)
GameTooltip.lines = {}
ns.OnUnitTooltip(GameTooltip, { guid = "Creature-0-1-0-1-6491-0000ABCD" })
check("...the tooltip says so, in one line", #GameTooltip.lines == 1 and has(GameTooltip.lines[1], "free below level 10"), true)
check("...and chat says nothing: the game's prompt says it", capture(function()
	FireEvent("CONFIRM_XP_LOSS")
end), "")
Player.level = 55

db.spirit = false
GameTooltip.lines = {}
ns.OnUnitTooltip(GameTooltip, { guid = "Creature-0-1-0-1-6491-0000ABCD" })
check("Spirit Healer Cost off: no tooltip line", #GameTooltip.lines, 0)
check("...and no chat", capture(function()
	FireEvent("CONFIRM_XP_LOSS")
end), "")
db.spirit = true
wipe(ItemFacts)
wipe(BagDurability)
Bags[0], Bags[1] = nil, nil
GameTooltip.lines = {}
-- ---------------------------------------------------------------- off

Reset()
LeaveTown()
check("on: the card", Shown(), true)
capture(function()
	SlashCmdList.KROOLWORLDFOREVER("supplies off")
end)
check("/kw supplies off", ns.enabled, false)
check("off: the card goes", Shown(), false)
Clock = Clock + 100000
ns.ResetSession()
LeaveTown()
check("off: no card leaving town", Shown(), false)
Merchant = { ANKH }
FireEvent("MERCHANT_SHOW")
check("off: no card at a vendor", Shown(), false)
check("off: no sound", #Sounds, 1)
Worn[5], Durability[5], ItemFacts[9001] = 9001, { 100, 100 }, { 4, 60, 4, 4 }
GameTooltip.lines = {}
ns.OnUnitTooltip(GameTooltip, { guid = "Creature-0-1-0-1-6491-0000ABCD" })
check("off: no Spirit Healer line", #GameTooltip.lines, 0)
check("off: no chat as you ask to resurrect", capture(function()
	FireEvent("CONFIRM_XP_LOSS")
end), "")

realPrint(("%d checks, %d failed"):format(count, failures))
if failures > 0 then
	error(failures .. " supplies checks failed")
end
