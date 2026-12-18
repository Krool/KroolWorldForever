-- Food Reminder behavior checks. Runs after stubs.lua and the whole bundle.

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
local ns = root.features.food
local D = ns.Data

local MACKEREL, DUMPLINGS, SUNFRUIT = 787, 20452, 13810
local KILL = "Kobold Vermin dies, you gain 45 experience."

local function Shown()
	local f = ns.CardFrame()
	return f ~= nil and f:IsShown() == true
end
-- A kill in combat, then combat ends: the way the reminder normally comes.
local function KillThenCalm(text)
	InCombat = true
	FireEvent("CHAT_MSG_COMBAT_XP_GAIN", text or KILL, "")
	InCombat = false
	FireEvent("PLAYER_REGEN_ENABLED")
end
local function Reset()
	ns.HideCard()
	wipe(Auras)
	wipe(ByName)
	wipe(BagCount)
	wipe(FoodNames)
	wipe(Sounds)
	AurasHidden, DeadOrGhost, InCombat = false, false, false
	Player.level = 20
	ns.db.last = {}
	ns.db.sound, ns.db.chat, ns.db.bagsOnly, ns.db.minutes = "chime", false, false, 15
	Clock = Clock + 100000 -- far past any earlier reminder's wait
	ns.ResetSession()
end

-- ---------------------------------------------------------------- lifecycle

FireEvent("ADDON_LOADED", "KroolWorldForever")
local db = KroolWorldForeverDB.features.food
check("feature slice created", type(db), "table")
check("on by default", db.enabled, true)
check("15 minutes by default", db.minutes, 15)
check("soft chime by default", db.sound, "chime")
check("reminds without buff food by default", db.bagsOnly, false)
check("chat line off by default", db.chat, false)
capture(function()
	FireEvent("PLAYER_LOGIN")
end)
check("enabled after login", ns.enabled, true)

-- ---------------------------------------------------------------- data

check("data: a Well Fed buff", D.BUFFS[19705], "Well Fed")
check("data: Dirge's chops' stamina buff", D.BUFFS[25661], "Increased Stamina")
check("data: Blessed Sunfruit's buff", D.BUFFS[18125], "Blessed Sunfruit")
check("data: the name lookup spell is Well Fed", D.BUFFS[D.WELL_FED], "Well Fed")
check("data: Smoked Desert Dumplings, level 45", D.FOODS[DUMPLINGS][1], 45)
check("data: Slitherskin Mackerel feeds you in Forever", D.FOODS[MACKEREL][1], 1)
check("data: plain Haunch of Meat is no buff food", D.FOODS[2287], nil)
check("data: eating Smoked Desert Dumplings", D.EATING[1248401], 1)

-- ---------------------------------------------------------------- kill experience only

check("kill", ns.IsKill(KILL), true)
check("kill, rested", ns.IsKill("Kobold Vermin dies, you gain 90 experience. (45 exp Rested bonus)"), true)
check("kill, group", ns.IsKill("Defias Thug dies, you gain 60 experience. (+12 group bonus)"), true)
check("kill, raid", ns.IsKill("Defias Thug dies, you gain 20 experience. (-40 raid penalty)"), true)
check("kill, rested in a group", ns.IsKill("Defias Thug dies, you gain 90 experience. (30 exp Rested bonus, +12 group bonus)"), true)
check("kill, name with a hyphen and dots", ns.IsKill("Mr. Smite-Jr. dies, you gain 300 experience."), true)
check("quest experience", ns.IsKill("You gain 1250 experience."), false)
check("quest experience, rested", ns.IsKill("You gain 1250 experience. (625 exp Rested bonus)"), false)
check("exploration", ns.IsKill("Discovered Goldshire: 85 experience gained"), false)
check("a secret line", ns.IsKill(Secret("Kobold Vermin dies, you gain 45 experience.")), false)
check("no text", ns.IsKill(nil), false)
check("a different sentence", ns.IsKill("Kobold Vermin dies."), false)

-- Other locales' own strings (GlobalStrings, 71139).
local de = ns.Pattern("%1$s stirbt, Ihr bekommt %2$d Erfahrung.")
check("deDE kill", ("Kobold stirbt, Ihr bekommt 45 Erfahrung."):find(de) ~= nil, true)
check("deDE quest", ("Ihr bekommt 45 Erfahrung."):find(de) ~= nil, false)
local ko = ns.Pattern("%s|1이;가; 죽었습니다. %d의 경험치를 획득했습니다.")
check("koKR kill (particle resolved)", ("코볼트가 죽었습니다. 45의 경험치를 획득했습니다."):find(ko) ~= nil, true)
local zh = ns.Pattern("%s死亡，你获得%d点经验值。")
check("zhCN kill", ("狗头人死亡，你获得45点经验值。"):find(zh) ~= nil, true)
local fr = ns.Pattern("%s meurt, vous gagnez %d points d'expérience. (%s exp. bonus %s)")
check("frFR rested kill", ("Kobold meurt, vous gagnez 90 points d'expérience. (45 exp. bonus reposé)"):find(fr) ~= nil, true)

-- ---------------------------------------------------------------- the reminder

Reset()
BagCount[MACKEREL] = 3
FoodNames[MACKEREL] = "Slitherskin Mackerel"
InCombat = true
FireEvent("CHAT_MSG_COMBAT_XP_GAIN", KILL, "")
check("in combat: no card yet", Shown(), false)
InCombat = false
FireEvent("PLAYER_REGEN_ENABLED")
check("combat over: the card shows", Shown(), true)
local card = ns.CardFrame()
check("card: says no food buff", card.title.text, "No food buff")
check("card: names the food in the bags", has(card.line.text, "Slitherskin Mackerel (3)"), true)
check("card: a soft chime", Sounds[1], 18019)
check("card: one sound", #Sounds, 1)
check("card: its life animation plays", card.life ~= nil and card.life.playing, true)
check("card: held unseen for a moment first", card.wait ~= nil, true)
check("throttle saved for this character", db.last["Stone-God"], Clock)

-- the card goes by itself
FinishAnimations()
check("card: gone when its animation ends", Shown(), false)

-- a second kill within 15 minutes: quiet
wipe(Sounds)
Clock = Clock + 14 * 60
KillThenCalm()
check("14 minutes later: no card", Shown(), false)
check("14 minutes later: no sound", #Sounds, 0)
check("status: next reminder in 1 min", has(ns.HubStatus(), "Next reminder in 1 min"), true)
Clock = Clock + 60
KillThenCalm()
check("15 minutes later: the card again", Shown(), true)

-- the wait follows the option
Reset()
db.last["Stone-God"] = Clock - 6 * 60
check("6 minutes after: waits at 15", select(2, ns.Check()), "wait")
root.SetOption(ns, "minutes", 5)
check("6 minutes after: shows at 5", ns.Check(), true)

-- the wait survives a reload: it is saved, not only kept in memory
Reset()
db.last["Stone-God"] = Clock - 60
ns.ResetSession()
check("a reminder a minute ago, before a reload: still waits", select(2, ns.Check()), "wait")

-- kill experience out of combat counts at once
Reset()
FireEvent("CHAT_MSG_COMBAT_XP_GAIN", KILL, "")
check("kill out of combat: the card shows at once", Shown(), true)

-- quest and exploration experience never remind
Reset()
FireEvent("CHAT_MSG_COMBAT_XP_GAIN", "You gain 1250 experience.", "")
FireEvent("PLAYER_REGEN_ENABLED")
check("quest experience: no card", Shown(), false)
FireEvent("CHAT_MSG_COMBAT_XP_GAIN", "You gain 1250 experience. (625 exp Rested bonus)", "")
check("rested quest experience: no card", Shown(), false)
FireEvent("CHAT_MSG_COMBAT_XP_GAIN", Secret(KILL), "")
FireEvent("PLAYER_REGEN_ENABLED")
check("a secret line: no card", Shown(), false)
check("nothing claimed the wait", db.last["Stone-God"], nil)

-- combat ending without a kill does nothing
Reset()
FireEvent("PLAYER_REGEN_ENABLED")
check("combat over without a kill: no card", Shown(), false)

-- ---------------------------------------------------------------- when not to remind

Reset()
ByName["Well Fed"] = { expirationTime = 5000 + 23 * 60 }
KillThenCalm()
check("Well Fed (by its name): no card", Shown(), false)
check("Well Fed: the wait is not used up", db.last["Stone-God"], nil)
check("status: Well Fed with minutes left", has(ns.HubStatus(), "Well Fed: 23 min left"), true)

Reset()
Auras[18125] = { expirationTime = 0 }
KillThenCalm()
check("Blessed Sunfruit (by spell id): no card", Shown(), false)

Reset()
Auras[1249519] = { expirationTime = 0 } -- the name lookup misses (ByName is empty): the ids still find it
check("Well Fed by spell id alone", (ns.FoodState()), "fed")

Reset()
Auras[1248401] = { expirationTime = 0 }
KillThenCalm()
check("eating buff food: no card", Shown(), false)
check("status: eating", has(ns.HubStatus(), "Eating"), true)

Reset()
AurasHidden = true
AuraReads = 0
KillThenCalm()
check("buffs hidden (an instance): no card", Shown(), false)
check("buffs hidden: not one aura read", AuraReads, 0)
check("status: quiet here", has(ns.HubStatus(), "Quiet here"), true)
check("buffs hidden: still no aura read", AuraReads, 0)

Reset()
DeadOrGhost = true
KillThenCalm()
check("dead: no card", Shown(), false)

-- Only With Buff Food In Bags
Reset()
root.SetOption(ns, "bagsOnly", true)
KillThenCalm()
check("bags only, no buff food: no card", Shown(), false)
BagCount[DUMPLINGS] = 4 -- level 45: not for a level 20
KillThenCalm()
check("bags only, food above your level: no card", Shown(), false)
BagCount[MACKEREL] = 1
KillThenCalm()
check("bags only, food you can eat: the card", Shown(), true)
root.SetOption(ns, "bagsOnly", false)

-- ---------------------------------------------------------------- the food it names

Reset()
BagCount[MACKEREL], BagCount[DUMPLINGS] = 6, 4
FoodNames[DUMPLINGS] = "Smoked Desert Dumplings"
FoodNames[MACKEREL] = "Slitherskin Mackerel"
check("level 20: the food you can eat", ns.BestFood().id, MACKEREL)
Player.level = 50
check("level 50: the highest level food", ns.BestFood().id, DUMPLINGS)
check("its count", ns.BestFood().count, 4)
BagCount[SUNFRUIT] = 9 -- also level 45: the bigger pile wins
check("same level: the bigger pile", ns.BestFood().id, SUNFRUIT)
check("an uncached name: the English one", ns.BestFood().name, "Blessed Sunfruit")
wipe(BagCount)
check("no food: nil", ns.BestFood(), nil)
local title, line = ns.CardText(nil)
check("no food: the card says so", has(line, "No buff food in your bags"), true)

-- ---------------------------------------------------------------- feedback options

Reset()
root.SetOption(ns, "sound", "page")
KillThenCalm()
check("Page Turn sound", Sounds[1], 875)
Reset()
root.SetOption(ns, "sound", "none")
KillThenCalm()
check("no sound", #Sounds, 0)
check("no sound: the card still shows", Shown(), true)
root.SetOption(ns, "sound", "chime")

Reset()
local out = capture(function()
	KillThenCalm()
end)
check("chat line off: nothing printed", out, "")
Reset()
root.SetOption(ns, "chat", true)
out = capture(function()
	KillThenCalm()
end)
check("chat line on: printed", has(out, "no food buff"), true)
root.SetOption(ns, "chat", false)

-- ---------------------------------------------------------------- the card

Reset()
KillThenCalm()
card = ns.CardFrame()
card.scripts.OnEnter(card)
check("hover: the card stops fading", card.life.playing, false)
check("hover: a tooltip", GameTooltip.lines[1], "Food Reminder")
card.scripts.OnLeave(card)
check("mouse leaves: it lingers, then fades", card.linger.playing, true)
FinishAnimations()
check("mouse leaves: gone after", Shown(), false)
KillThenCalm() -- within the wait: nothing
check("hidden card does not come back within the wait", Shown(), false)
ns.ShowCard(nil)
wipe(Sounds)
card.scripts.OnClick(card)
check("click hides it", Shown(), false)
check("...with the click sound", Sounds[#Sounds], 852)

-- ---------------------------------------------------------------- slash, hub, forgetting

Reset()
BagCount[MACKEREL] = 2
FoodNames[MACKEREL] = "Slitherskin Mackerel"
out = capture(function()
	SlashCmdList.KROOLWORLDFOREVER_FOOD("")
end)
check("/kwfood: the status", has(out, "No food buff"), true)
check("/kwfood: the food in the bags", has(out, "Slitherskin Mackerel|r x2"), true)
capture(function()
	SlashCmdList.KROOLWORLDFOREVER_FOOD("test")
end)
check("/kwfood test: the card", Shown(), true)
check("/kwfood test: the wait is not used up", db.last["Stone-God"], nil)
check("hub: an icon", ns.icon, 136000)
check("hub: a blurb", type(ns.blurb), "string")
check("status: reminds after the next kill", has(ns.HubStatus(), "Reminds after your next kill"), true)

Reset()
KroolWorldForeverDB.chars["Old-Alt"] = { level = 12 }
db.last["Old-Alt"] = Clock
root.ForgetChar("Old-Alt")
check("forgetting a character drops its wait", db.last["Old-Alt"], nil)

-- ---------------------------------------------------------------- off

Reset()
KillThenCalm()
check("on: the card", Shown(), true)
capture(function()
	SlashCmdList.KROOLWORLDFOREVER("food off")
end)
check("/kw food off", ns.enabled, false)
check("off: the card goes", Shown(), false)
Clock = Clock + 100000
KillThenCalm()
check("off: no card after a kill", Shown(), false)
check("off: no sound", #Sounds, 1)
capture(function()
	SlashCmdList.KROOLWORLDFOREVER("food on")
end)
check("/kw food on", ns.enabled, true)
Reset()
KillThenCalm()
check("on again: the card", Shown(), true)

realPrint(("%d checks, %d failed"):format(count, failures))
if failures > 0 then
	error(failures .. " check(s) failed")
end
