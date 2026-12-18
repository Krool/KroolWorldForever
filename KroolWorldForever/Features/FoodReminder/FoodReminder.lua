-- Food Reminder: after a kill that gives you experience, when you have no food buff, a small card
-- says so and names the best buff food in your bags. At most once every 15 minutes by default (an
-- option), per character, kept across reloads.
--
-- Only kill experience counts. The game says it in chat as "<name> dies, you gain N experience."
-- (COMBATLOG_XPGAIN_FIRSTPERSON and its rested, group and raid variants); quest and exploration
-- experience never name a creature. The patterns are built from the client's own strings, so every
-- locale reads its own (zhCN words two of them differently). The text can be secret: then nothing
-- happens. At max level kills give no experience, so the reminder stays quiet there.
--
-- The card waits for combat to end and fades in a second later, with a soft sound. It never eats
-- for you (advice only). Inside instances the game hides buffs (root.AurasSecret), so it is quiet.
--
-- Food buffs: Data.lua (tools/food-data/gen-data.js). Every "Well Fed" buff shares one name, and
-- the client gives it back in its own language, so one lookup by that name catches all of them,
-- a later build's new ones too; the few others go by spell id.

local _, root = ...
local ns = root.Feature("food")

local GOLD, GREY, GREEN = "|cffffd100", "|cff9d9d9d", "|cff33ff99"
ns.ICON = 136000 -- Spell_Misc_Food, the icon of 10 Well Fed spells (SpellMisc, build 1.60.1.71139)
ns.FADE_IN_AFTER = 1 -- seconds after combat ends
ns.HOLD = 9 -- seconds the card stays before it fades

local function Secret(v)
	return issecretvalue ~= nil and issecretvalue(v) == true
end

-- v when it is a readable value of that type, else nil.
local function Plain(v, kind)
	if Secret(v) or type(v) ~= kind then
		return nil
	end
	return v
end

local function Now()
	local ok, t = pcall(time)
	return ok and Plain(t, "number") or nil
end

local function InCombat()
	local ok, v = pcall(InCombatLockdown)
	return ok and Plain(v, "boolean") == true
end

local function Level()
	local ok, level = pcall(UnitLevel, "player")
	level = ok and Plain(level, "number") or nil
	return level and level > 0 and level or nil
end

local function Dead()
	if type(UnitIsDeadOrGhost) ~= "function" then
		return false
	end
	local ok, v = pcall(UnitIsDeadOrGhost, "player")
	return ok and Plain(v, "boolean") == true
end

-- -------------------------------------------------------------------- kill experience

-- The chat lines for kill experience (GlobalStrings). Each starts with the creature's name.
ns.KILL_STRINGS = {
	"COMBATLOG_XPGAIN_FIRSTPERSON",
	"COMBATLOG_XPGAIN_FIRSTPERSON_GROUP",
	"COMBATLOG_XPGAIN_FIRSTPERSON_RAID",
	"COMBATLOG_XPGAIN_EXHAUSTION1",
	"COMBATLOG_XPGAIN_EXHAUSTION1_GROUP",
	"COMBATLOG_XPGAIN_EXHAUSTION1_RAID",
	"COMBATLOG_XPGAIN_EXHAUSTION2",
	"COMBATLOG_XPGAIN_EXHAUSTION2_GROUP",
	"COMBATLOG_XPGAIN_EXHAUSTION2_RAID",
	"COMBATLOG_XPGAIN_EXHAUSTION4",
	"COMBATLOG_XPGAIN_EXHAUSTION4_GROUP",
	"COMBATLOG_XPGAIN_EXHAUSTION4_RAID",
	"COMBATLOG_XPGAIN_EXHAUSTION5",
	"COMBATLOG_XPGAIN_EXHAUSTION5_GROUP",
	"COMBATLOG_XPGAIN_EXHAUSTION5_RAID",
}
ns.KILL_FALLBACK = "%s dies, you gain %d experience." -- enUS, for a client without the strings

-- A format string as an anchored Lua pattern: %s (or %1$s) any text, %d a number, and koKR's
-- "|1이;가;" particle choice whichever it became.
function ns.Pattern(fmt)
	local s = fmt:gsub("|1[^;]*;[^;]*;", "\1")
	s = s:gsub("%%%d+%$s", "\2"):gsub("%%s", "\2"):gsub("%%%d+%$d", "\3"):gsub("%%d", "\3")
	s = s:gsub("[%^%$%(%)%.%[%]%*%+%-%?%%]", "%%%0")
	s = s:gsub("\1", ".-"):gsub("\2", ".+"):gsub("\3", "[%%d,%%.]+")
	return "^" .. s .. "$"
end

local patterns
local function Patterns()
	if not patterns then
		patterns = {}
		for _, name in ipairs(ns.KILL_STRINGS) do
			local fmt = _G[name]
			if type(fmt) == "string" and fmt ~= "" then
				patterns[#patterns + 1] = ns.Pattern(fmt)
			end
		end
		if #patterns == 0 then
			patterns[1] = ns.Pattern(ns.KILL_FALLBACK)
		end
	end
	return patterns
end

-- True when a CHAT_MSG_COMBAT_XP_GAIN line is experience for a kill.
function ns.IsKill(text)
	if Secret(text) or type(text) ~= "string" then
		return false
	end
	for _, p in ipairs(Patterns()) do
		if text:find(p) then
			return true
		end
	end
	return false
end

-- -------------------------------------------------------------------- the food buff

local function Aura(spellId)
	local ok, aura = pcall(C_UnitAuras.GetPlayerAuraBySpellID, spellId)
	return ok and Plain(aura, "table") or nil
end

local wellFedName
local function WellFedName()
	if wellFedName == nil then
		local fn = C_Spell and C_Spell.GetSpellName
		local ok, name = false, nil
		if fn then
			ok, name = pcall(fn, ns.Data.WELL_FED)
		end
		wellFedName = ok and Plain(name, "string") or false
		if wellFedName == "" then
			wellFedName = false
		end
	end
	return wellFedName or nil
end

-- "fed" (and the buff's aura), "eating" (a buff food: the buff is on its way), "hidden" (the game
-- hides buffs here), or nil: no food buff.
function ns.FoodState()
	if root.AurasSecret() or not (C_UnitAuras and C_UnitAuras.GetPlayerAuraBySpellID) then
		return "hidden"
	end
	local name, byName = WellFedName(), C_UnitAuras.GetAuraDataBySpellName
	if name and byName then
		local ok, aura = pcall(byName, "player", name, "HELPFUL")
		aura = ok and Plain(aura, "table") or nil
		if aura then
			return "fed", aura
		end
	end
	for id in pairs(ns.Data.BUFFS) do
		local aura = Aura(id)
		if aura then
			return "fed", aura
		end
	end
	for id in pairs(ns.Data.EATING) do
		if Aura(id) then
			return "eating"
		end
	end
	return nil
end

local function MinutesLeft(aura)
	local ends = aura and Plain(aura.expirationTime, "number")
	local ok, now = pcall(GetTime)
	now = ok and Plain(now, "number") or nil
	if not ends or not now or ends <= 0 then
		return nil
	end
	return math.max(0, math.ceil((ends - now) / 60))
end

-- The buff food in your bags to suggest: the highest level you can eat, then the biggest pile.
-- Returns { id=, count=, name= } or nil.
function ns.BestFood(level)
	local count = C_Item and C_Item.GetItemCount
	if not count then
		return nil
	end
	level = level or Level() or 1
	local best
	for id, info in pairs(ns.Data.FOODS) do
		local need = info[1] or 0
		if need <= level then
			local ok, n = pcall(count, id)
			n = ok and Plain(n, "number") or 0
			if n > 0 then
				local better = not best
					or need > best.level
					or (need == best.level and (n > best.count or (n == best.count and id < best.id)))
				if better then
					best = { id = id, count = n, level = need }
				end
			end
		end
	end
	if best then
		local ok, name = false, nil
		if C_Item.GetItemNameByID then
			ok, name = pcall(C_Item.GetItemNameByID, best.id)
		end
		best.name = (ok and Plain(name, "string")) or ns.Data.FOODS[best.id][2]
	end
	return best
end

-- -------------------------------------------------------------------- the throttle

local sessionLast -- this session's last reminder, for a character the roster cannot name yet

local function Lasts()
	if type(ns.db.last) ~= "table" then
		ns.db.last = {}
	end
	return ns.db.last
end

local function Last()
	local key = root.CharKey()
	local saved = key and Plain(Lasts()[key], "number")
	return math.max(saved or 0, sessionLast or 0)
end

local function Remember(now)
	sessionLast = now
	local key = root.CharKey()
	if key then
		Lasts()[key] = now
	end
end

-- Forgets this session's last reminder, as a reload does (tests).
function ns.ResetSession()
	sessionLast = nil
end

local function Gap()
	local m = tonumber(ns.db.minutes) or 15
	return math.max(1, m) * 60
end

-- Seconds until a kill can bring the next reminder (0: now).
function ns.Wait(now)
	now = now or Now()
	local last = Last()
	if not now or last <= 0 then
		return 0
	end
	return math.max(0, last + Gap() - now)
end

-- -------------------------------------------------------------------- the card

local card

local function SavePosition(f)
	local point, _, _, x, y = f:GetPoint(1)
	if type(point) == "string" and type(x) == "number" and type(y) == "number" then
		ns.db.pos = { point, math.floor(x + 0.5), math.floor(y + 0.5) }
	end
end

local function Place(f)
	f:ClearAllPoints()
	local p = ns.db.pos
	if type(p) == "table" and type(p[1]) == "string" then
		f:SetPoint(p[1], UIParent, p[1], tonumber(p[2]) or 0, tonumber(p[3]) or 0)
	else
		f:SetPoint("BOTTOM", UIParent, "BOTTOM", 0, 250)
	end
end

-- An animation group on f, or nil where there is no animation support (the kit's rule).
local function Group(f)
	if type(f.CreateAnimationGroup) ~= "function" then
		return nil
	end
	local ok, ag = pcall(f.CreateAnimationGroup, f)
	if ok and type(ag) == "table" and type(ag.CreateAnimation) == "function" then
		return ag
	end
	return nil
end

local function Fade(ag, from, to, duration, order)
	local ok, a = pcall(ag.CreateAnimation, ag, "Alpha")
	if ok and type(a) == "table" then
		a:SetFromAlpha(from)
		a:SetToAlpha(to)
		a:SetDuration(duration)
		a:SetOrder(order)
		return a
	end
	return nil
end

-- The card's life as one animation: held unseen until combat has been over a moment, a rise
-- into view, a long hold, a slow fade. A second, shorter one runs after the mouse leaves it.
local function BuildAnimations(f)
	local life = Group(f)
	if life then
		f.wait = Fade(life, 0, 0, ns.FADE_IN_AFTER, 1)
		local fadeIn = Fade(life, 0, 1, 0.4, 2)
		if fadeIn then
			fadeIn:SetSmoothing("OUT")
		end
		local ok, rise = pcall(life.CreateAnimation, life, "Translation")
		if ok and type(rise) == "table" then
			rise:SetOffset(0, 10)
			rise:SetDuration(0.4)
			rise:SetOrder(2)
			rise:SetSmoothing("OUT")
		end
		Fade(life, 1, 1, ns.HOLD, 3)
		Fade(life, 1, 0, 1.2, 4)
		life:SetScript("OnFinished", function()
			f:Hide()
		end)
	end
	local linger = Group(f)
	if linger then
		Fade(linger, 1, 1, 2.5, 1)
		Fade(linger, 1, 0, 1, 2)
		linger:SetScript("OnFinished", function()
			f:Hide()
		end)
	end
	f.life, f.linger = life, linger
end

local function Card()
	if card then
		return card
	end
	local UI = root.UI
	local f = CreateFrame("Button", nil, UIParent)
	f:SetSize(300, 56)
	f:SetFrameStrata("HIGH")
	f:SetClampedToScreen(true)
	Place(f)
	f.bg = f:CreateTexture(nil, "BACKGROUND")
	f.bg:SetAllPoints()
	f.bg:SetColorTexture(0.07, 0.05, 0.03, 0.88)
	f.edge = f:CreateTexture(nil, "BORDER")
	f.edge:SetPoint("TOPLEFT")
	f.edge:SetPoint("TOPRIGHT")
	f.edge:SetHeight(2)
	f.edge:SetColorTexture(1, 0.72, 0.3, 0.9)
	-- A warm glow breathes behind the food (the minimap's looping glow, UI.ATLAS).
	f.glow = f:CreateTexture(nil, "BORDER")
	f.glow:SetSize(70, 70)
	f.glow:SetAtlas(UI.ATLAS.glow)
	f.glow:SetBlendMode("ADD")
	f.glow:SetVertexColor(1, 0.75, 0.35)
	f.icon = f:CreateTexture(nil, "ARTWORK")
	f.icon:SetSize(36, 36)
	f.icon:SetPoint("LEFT", 12, 0)
	f.glow:SetPoint("CENTER", f.icon, "CENTER")
	f.pulse = UI.Pulse(f.glow, 0.1, 0.55, 1.4)
	f.title = UI.Text(f, "GameFontNormal")
	f.title:SetPoint("TOPLEFT", f.icon, "TOPRIGHT", 10, -2)
	f.line = UI.Text(f, "GameFontHighlightSmall")
	f.line:SetPoint("BOTTOMLEFT", f.icon, "BOTTOMRIGHT", 10, 3)
	f.line:SetWordWrap(false)
	BuildAnimations(f)
	f:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	f:SetScript("OnClick", function()
		root.UI.Sound("click") -- the click is heard, like every button (0.58.1)
		root.Try(ns, "card", ns.HideCard)
	end)
	f:SetMovable(true)
	f:RegisterForDrag("LeftButton")
	f:SetScript("OnDragStart", function(self)
		if IsShiftKeyDown() then
			self:StartMoving()
		end
	end)
	f:SetScript("OnDragStop", function(self)
		self:StopMovingOrSizing()
		root.Try(ns, "card", SavePosition, self)
	end)
	-- While the mouse is on it, it stays; it fades a few seconds after the mouse leaves.
	f:SetScript("OnEnter", function(self)
		if self.life then
			pcall(self.life.Stop, self.life)
		end
		if self.linger then
			pcall(self.linger.Stop, self.linger)
		end
		if GameTooltip then
			GameTooltip:SetOwner(self, "ANCHOR_TOP")
			GameTooltip:SetText(ns.title, 1, 0.82, 0)
			GameTooltip:AddLine(
				("Shows after a kill when you have no food buff, at most once every %d minutes."):format(math.floor(Gap() / 60)),
				1,
				1,
				1,
				true
			)
			GameTooltip:AddLine("Click: hide it.  Shift-drag: move it.", 0.7, 0.7, 0.7, true)
			GameTooltip:Show()
		end
	end)
	f:SetScript("OnLeave", function(self)
		if GameTooltip then
			GameTooltip:Hide()
		end
		if self:IsShown() and self.linger then
			pcall(self.linger.Play, self.linger)
		end
	end)
	f:HookScript("OnShow", function(self)
		pcall(self.pulse.Start)
	end)
	f:HookScript("OnHide", function(self)
		pcall(self.pulse.Stop)
	end)
	f:Hide()
	card = f
	return f
end

-- The card's words for a suggested food (or none).
function ns.CardText(food)
	if food then
		local n = food.count > 1 and (" (" .. food.count .. ")") or ""
		return "No food buff", "Eat " .. food.name .. n .. ": it is in your bags."
	end
	return "No food buff", GREY .. "No buff food in your bags.|r"
end

local SOUND = { chime = "chime", page = "page" }

function ns.ShowCard(food)
	local f = Card()
	local title, line = ns.CardText(food)
	f.title:SetText(title)
	f.line:SetText(line)
	local file
	if food and C_Item and C_Item.GetItemIconByID then
		local ok, icon = pcall(C_Item.GetItemIconByID, food.id)
		file = ok and (Plain(icon, "number") or Plain(icon, "string")) or nil
	end
	root.UI.SetIcon(f.icon, file or ns.ICON)
	local w = f.line.GetStringWidth and f.line:GetStringWidth()
	if type(w) == "number" and w > 0 then
		f:SetWidth(math.min(math.max(w + 70, 240), 460))
	end
	if f.linger then
		pcall(f.linger.Stop, f.linger)
	end
	f:Show()
	if f.life then
		pcall(f.life.Restart, f.life)
	end
	if SOUND[ns.db.sound] then
		root.UI.Sound(SOUND[ns.db.sound])
	end
	if ns.db.chat then
		local _, words = ns.CardText(food)
		ns:Print("no food buff. " .. words)
	end
	return f
end

function ns.HideCard()
	if card then
		if card.life then
			pcall(card.life.Stop, card.life)
		end
		if card.linger then
			pcall(card.linger.Stop, card.linger)
		end
		card:Hide()
	end
end

-- The card, for tests.
function ns.CardFrame()
	return card
end

-- -------------------------------------------------------------------- the reminder

local pending = false -- a kill gave experience; check once combat is over

-- Whether to remind now, and shows the card if so. Returns true, or false and why not.
function ns.Check()
	pending = false
	if not ns.enabled then
		return false, "off"
	end
	local now = Now()
	if ns.Wait(now) > 0 then
		return false, "wait"
	end
	if Dead() then
		return false, "dead"
	end
	local state = ns.FoodState()
	if state then
		return false, state
	end
	local food = ns.BestFood()
	if ns.db.bagsOnly and not food then
		return false, "no food"
	end
	Remember(now)
	ns.ShowCard(food)
	return true
end

local function OnXP(_, text)
	if not ns.IsKill(text) then
		return
	end
	pending = true
	if not InCombat() then
		ns.Check()
	end
end

local function OnCombatOver()
	if pending then
		ns.Check()
	end
end

-- -------------------------------------------------------------------- the feature

ns.title = "Food Reminder"
ns.description = "After a kill that gives you experience, when you have no food buff, a small card says so and "
	.. "names the best buff food in your bags. Quest and exploration experience never count. It waits for combat "
	.. "to end, reminds at most once every 15 minutes (you set how often), and never eats for you. Inside instances "
	.. "the game hides your buffs, so it stays quiet there."
ns.icon = ns.ICON
ns.blurb = "Reminds you to eat after a kill"
ns.options = {
	{
		key = "minutes",
		type = "range",
		label = "Minutes Between Reminders",
		tooltip = "After a reminder, the next one waits at least this long, kill or no kill.",
		default = 15,
		min = 5,
		max = 60,
		step = 5,
	},
	{
		key = "sound",
		type = "choice",
		label = "Sound",
		tooltip = "What plays as the card shows.",
		default = "chime",
		choices = {
			{ value = "chime", label = "Soft Chime" },
			{ value = "page", label = "Page Turn" },
			{ value = "none", label = "None" },
		},
	},
	{
		key = "bagsOnly",
		type = "toggle",
		label = "Only With Buff Food In Bags",
		tooltip = "Reminds only when your bags hold buff food you can eat at your level.",
		default = false,
	},
	{
		key = "chat",
		type = "toggle",
		label = "Also Say It In Chat",
		tooltip = "Prints the reminder in chat as well as on the card.",
		default = false,
	},
}
ns.slash = { "/kwfood", "/foodreminder" }
ns.actions = {
	{
		label = "Show A Test Reminder",
		tooltip = "Shows the card now, as a kill would. Shift-drag it to move it.",
		fn = function()
			ns.ShowCard(ns.BestFood())
		end,
	},
}

local function StatusLine()
	local state, aura = ns.FoodState()
	if state == "hidden" then
		return GREY .. "Quiet here: the game hides your buffs|r"
	elseif state == "fed" then
		local m = MinutesLeft(aura)
		return GREEN .. "Well Fed" .. (m and (": " .. m .. " min left") or "") .. "|r"
	elseif state == "eating" then
		return GREEN .. "Eating|r"
	end
	local wait = ns.Wait()
	if wait > 0 then
		return "No food buff. " .. GREY .. "Next reminder in " .. math.ceil(wait / 60) .. " min|r"
	end
	return "No food buff. " .. GREY .. "Reminds after your next kill|r"
end

function ns.HubStatus()
	return StatusLine()
end

function ns.OnSlash(msg)
	msg = strtrim(msg or ""):lower()
	if msg == "options" or msg == "config" then
		root.OpenSettings(ns)
	elseif msg == "test" then
		ns.ShowCard(ns.BestFood())
	elseif msg == "help" then
		ns:Print(
			ns.slash[1]
				.. " - your food buff and the best buff food in your bags; "
				.. ns.slash[1]
				.. " test shows the card; "
				.. ns.slash[1]
				.. " options."
		)
	else
		ns:Print(StatusLine())
		local food = ns.BestFood()
		if food then
			print("  " .. root.UI.ItemIcon(food.id, 14) .. GOLD .. food.name .. "|r x" .. food.count .. " in your bags.")
		else
			print("  " .. GREY .. "No buff food in your bags for your level.|r")
		end
	end
end

function ns.OnLoad()
	if not ns.forgetHooked then
		ns.forgetHooked = true -- OnLoad can run again (tests); one listener is enough
		root.OnForgetChar(function(key)
			if type(ns.db.last) == "table" then
				ns.db.last[key] = nil
			end
		end)
	end
end

function ns.OnEnable()
	pending = false
end

function ns.OnDisable()
	pending = false
	ns.HideCard()
end

-- The core dispatcher runs these under root.Try, only while the feature is on.
ns:RegisterEvent("CHAT_MSG_COMBAT_XP_GAIN", OnXP)
ns:RegisterEvent("PLAYER_REGEN_ENABLED", OnCombatOver)
