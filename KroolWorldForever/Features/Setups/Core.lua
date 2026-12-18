-- Setups: save a character's setup (action bars, keybindings, macros, Edit Mode layout, server-stored
-- interface settings, chat text size, addon list) and apply it to another character. Storage is
-- account-wide (ns.db.setups), so every character on this PC sees every saved setup.
--
-- Apply is the one feature that changes the player's UI; the owner asked for it explicitly. It only
-- runs out of combat, on a click, keeps an undo snapshot of the target first, and reports every slot
-- or binding it could not restore instead of failing.

local _, root = ...
local ns = root.Feature("setups")

ns.PARTS = {
	{ key = "bars", label = "Action Bars" },
	{ key = "bindings", label = "Keybindings" },
	{ key = "macros", label = "Macros" },
	{ key = "editmode", label = "Edit Mode Layout" },
	{ key = "cvars", label = "Interface Settings" },
	{ key = "chat", label = "Chat Text Size" },
	{ key = "addons", label = "Addon List" },
	{ key = "kwf", label = "Krool World Settings" },
}
ns.RELOAD_PARTS = { editmode = true, addons = true } -- take effect after /reload

local unpack = unpack or table.unpack -- the client's Lua 5.1 global; table.unpack in the test runner
local MAX_SLOTS = 180
local ACCOUNT_BINDINGS, CHARACTER_BINDINGS = 1, 2
local SELF = {} -- every folder this code ships as: the bundle and each standalone
for _, name in ipairs(root.ID.family) do
	SELF[name] = true
end

-- -------------------------------------------------------------------- identity

ns.CharKey = root.CharKey -- the roster's key (Core/Characters.lua)

local function Now()
	return time()
end
-- Tells one login session from the next (a /reload starts a new one). Set when the feature loads.
ns.session = nil

local function PlayerGUID()
	local guid = UnitGUID("player")
	if guid == nil or (issecretvalue and issecretvalue(guid)) then
		return nil
	end
	return guid
end

-- Registers this character and says whether it is new. A name can come back as a different
-- character (deleted and remade, or the stress test's characters reused at launch): the GUID tells
-- them apart. The earlier character's auto snapshot is kept as a named setup, so it can be applied.
function ns.Identify()
	local key, guid = ns.CharKey(), PlayerGUID()
	local c = ns.db.chars[key]
	if c and guid and c.guid and c.guid ~= guid then
		local old = ns.Get(c.auto)
		if old then
			old.auto = nil
			old.name = ("%s (earlier character)"):format(key)
		end
		if ns.db.undo then
			ns.db.undo[key] = nil
		end
		c = nil
	end
	local isNew = c == nil
	if not c then
		c = { first = Now() }
		ns.db.chars[key] = c
	end
	c.guid = c.guid or guid
	return isNew, c
end

-- -------------------------------------------------------------------- capture

local capture = {}

function capture.bars()
	local out, n = {}, 0
	for slot = 1, MAX_SLOTS do
		local kind, id = GetActionInfo(slot)
		local e
		if kind == "spell" then
			e = { t = "spell", id = id, name = C_Spell.GetSpellName(id) }
		elseif kind == "item" then
			e = { t = "item", id = id }
		elseif kind == "macro" then
			local name = C_ActionBar.GetActionText(slot)
			if name and name ~= "" then
				e = { t = "macro", name = name }
			end
		elseif kind == "summonmount" then
			e = { t = "mount", id = id }
		elseif kind then
			e = { t = kind, id = id } -- kept for the report; not restorable
		end
		if e then
			out[slot] = e
			n = n + 1
		end
	end
	-- Which of Action Bars 2-8 are switched on: separate from the slots, stored per character.
	out.toggles = { GetActionBarToggles() }
	return out, n
end

local function HasSlots(data)
	for slot = 1, MAX_SLOTS do
		if data[slot] then
			return true
		end
	end
	return false
end

function capture.bindings()
	local out = {}
	for i = 1, GetNumBindings() do
		local command, _, key1, key2 = GetBinding(i)
		if command and key1 then
			out[#out + 1] = { command, key1, key2 }
		end
	end
	return out, #out
end

function capture.macros()
	local out = {}
	local numAccount, numChar = GetNumMacros()
	local function add(index, perChar)
		local name, icon, body = GetMacroInfo(index)
		if name then
			out[#out + 1] = { name = name, icon = icon, body = body or "", char = perChar }
		end
	end
	for i = 1, numAccount or 0 do
		add(i, false)
	end
	local charStart = (MAX_ACCOUNT_MACROS or 120) + 1
	for i = charStart, charStart + (numChar or 0) - 1 do
		add(i, true)
	end
	return out, #out
end

-- Blizzard's built-in layouts. C_EditMode.GetLayouts() returns only saved layouts, but its
-- activeLayout index and SaveLayouts() count the built-in ones first (EditModeManager does the same).
local function Presets()
	local mgr = EditModePresetLayoutManager
	if mgr and mgr.GetCopyOfPresetLayouts then
		local ok, presets = pcall(mgr.GetCopyOfPresetLayouts, mgr)
		if ok and type(presets) == "table" then
			return presets
		end
	end
end

local function PresetCount()
	local presets = Presets()
	if presets then
		return #presets
	end
	local n = 0
	for _ in pairs(Enum.EditModePresetLayouts or {}) do
		n = n + 1
	end
	return n > 0 and n or 2
end

-- Edit Mode's own checkboxes (Show Target and Focus, Cast Bar, Party Frames, Pet Frame...): account
-- settings, separate from the layout. setting enum -> number.
local function EditModeAccountSettings()
	local out = {}
	for _, s in ipairs(C_EditMode.GetAccountSettings() or {}) do
		out[s.setting] = s.value
	end
	return out
end

function capture.editmode()
	local info = C_EditMode.GetLayouts()
	if not info or not info.activeLayout then
		return nil, 0
	end
	local account = EditModeAccountSettings()
	local presets = PresetCount()
	if info.activeLayout <= presets then
		-- Built-in Modern or Classic: the layout itself is just which one.
		return { preset = info.activeLayout, account = account }, 1
	end
	local layout = info.layouts[info.activeLayout - presets]
	if not layout then
		return nil, 0
	end
	return { name = layout.layoutName, str = C_EditMode.ConvertLayoutInfoToString(layout), account = account }, 1
end

-- Server-stored CVars that are game state, not preferences: copying them would carry tutorial
-- progress, "seen" flags or collapsed lists between characters, and resetting them would replay
-- tutorials. Lua patterns, matched against the lowercased name. Not "shown": it would also match
-- preferences like nameplateShowNeutral ("showneutral").
local STATE_CVARS = {
	"tutorial", "seen", "collapsed", "closedinfoframes", "needs", "flagged", "^cache", "^last", "^latest",
	"^highest", "acknowledged", "actioned", "tracked", "alreadyshown",
}
-- The same, recognized by the CVar's help text (ConsoleGetAllCommands gives it at runtime).
-- Not a bare "^stores": "Stores whether to ..." also describes real preferences (showQuestLevel).
-- Checked against Forever's full CVar list (Ketho dump, build 70338): excludes ~90 state CVars and
-- keeps preferences such as the cast-audio options ("Stores the voice to use ...").
local STATE_HELP = {
	"^internal", "^%(internal", "serialized", "already shown", "has been shown", "^stores the last",
	"^stores the number", "^saves current", "pending completion",
}

local function IsStateCVar(name, help)
	local lower = name:lower()
	for _, pattern in ipairs(STATE_CVARS) do
		if lower:find(pattern) then
			return true
		end
	end
	help = (help or ""):lower()
	for _, pattern in ipairs(STATE_HELP) do
		if help:find(pattern) then
			return true
		end
	end
	return false
end

-- Only settings Blizzard stores on its servers: those are the interface choices that follow a
-- character, and the ones a wipe or a new character loses. Graphics and sound live in Config.wtf.
-- Which CVars qualify does not change during a session, so the console's full command list (several
-- thousand entries) is filtered once; later snapshots read only the values of the ones kept.
local serverCVarNames

local function Qualifies(name)
	local value, _, account, character, locked, secure, readOnly = C_CVar.GetCVarInfo(name)
	-- Per-character only: an account-wide CVar is shared already, so "copying" it would only roll
	-- it back for every character.
	return value ~= nil and character and not account and not (locked or secure or readOnly)
end

local function ServerCVars()
	if not serverCVarNames then
		local names = {}
		local cvarType = Enum.ConsoleCommandType and Enum.ConsoleCommandType.Cvar or 0
		for _, cmd in ipairs(ConsoleGetAllCommands() or {}) do
			if cmd.commandType == cvarType and not IsStateCVar(cmd.command, cmd.help) and Qualifies(cmd.command) then
				names[#names + 1] = cmd.command
			end
		end
		serverCVarNames = names
	end
	local list = {}
	for _, name in ipairs(serverCVarNames) do
		local value, default = C_CVar.GetCVarInfo(name)
		if value ~= nil then
			list[#list + 1] = { name = name, value = value, default = default }
		end
	end
	return list
end

function capture.cvars()
	local out, n = {}, 0
	-- One-Button Fishing sets a few CVars while the bobber is out: record the values it will put back.
	local fishing = root.features and root.features.fishing
	local held = fishing and fishing.HeldCVars and fishing.HeldCVars() or {}
	for _, c in ipairs(ServerCVars()) do
		local value = held[c.name]
		if value == nil then
			value = c.value
		end
		if value ~= c.default then
			out[c.name] = value
			n = n + 1
		end
	end
	return out, n
end

-- Chat text size, per chat window: what the chat tab's Font Size menu sets. The game keeps it per
-- character (chat-cache.txt), so a new character starts at the default (owner, 2026-11-16).
-- Every window is saved, 0 (the default) included, so Undo can put a default back.
local function ChatWindows()
	local c = Constants and Constants.ChatFrameConstants
	return c and c.MaxChatWindows or NUM_CHAT_WINDOWS or 10
end

-- The size a window shows: 0 means the game's default.
local function ChatSize(size)
	if type(size) ~= "number" or size <= 0 then
		return CHAT_FRAME_DEFAULT_FONT_SIZE or 14
	end
	return size
end

function capture.chat()
	local out, n = {}, 0
	for i = 1, ChatWindows() do
		local _, size = GetChatWindowInfo(i)
		if type(size) == "number" then
			out[i] = size
			n = n + (size > 0 and 1 or 0)
		end
	end
	return out, n
end

function capture.addons()
	local out, n = {}, 0
	local me = PlayerGUID() -- Blizzard's AddonList passes the GUID
	if not me then
		-- Without a GUID the calls would read (and an apply change) the list for every character.
		-- A failed capture leaves no undo point, so Apply skips the part.
		error("the character is not ready yet; apply again in a moment", 0)
	end
	for i = 1, C_AddOns.GetNumAddOns() do
		local name = C_AddOns.GetAddOnInfo(i)
		if name then
			out[name] = (C_AddOns.GetAddOnEnableState(name, me) or 0) > 0
			n = n + 1
		end
	end
	return out, n
end

-- This bundle's own settings: every feature's Enabled switch and declared ns.options, so a new
-- option is included without touching Setups. Learned data (Kill Value's loot counts and the like)
-- is not an option and is never copied.
function capture.kwf()
	local out, n = {}, 0
	for _, key in ipairs(root.featureOrder) do
		local F = root.features[key]
		-- Not Setups itself: its options (auto default, auto reload...) say how setups behave, and an
		-- old setup must never switch them back.
		if F.db and key ~= "setups" and not F.embedded then
			local values = { enabled = F.db.enabled }
			for _, opt in ipairs(F.options) do
				values[opt.key] = F.db[opt.key]
			end
			out[key] = values
			n = n + 1
		end
	end
	return out, n
end

-- Captures the given parts (all when nil). Returns parts, counts, failed: failed[key] is true for
-- a part whose capture threw (logged; /kw errors shows it).
function ns.Capture(which)
	local parts, counts, failed = {}, {}, {}
	for _, p in ipairs(ns.PARTS) do
		if not which or which[p.key] then
			local ok, data, n = pcall(capture[p.key])
			if ok then
				parts[p.key], counts[p.key] = data, n or 0
			else
				counts[p.key] = 0
				failed[p.key] = true
				root.Report(ns, "capture " .. p.key, data, true)
			end
		end
	end
	return parts, counts, failed
end

-- -------------------------------------------------------------------- apply

local apply = {}

-- Marks how the part being applied went, for the window: "warn" when something was skipped, "fail"
-- when nothing was applied. A fail is never downgraded to a warn.
local function Flag(report, level)
	if report.flag ~= "fail" then
		report.flag = level
	end
end

local function Same(slot, want)
	local kind, id = GetActionInfo(slot)
	if not want then
		return kind == nil
	end
	if want.t == "macro" then
		return kind == "macro" and C_ActionBar.GetActionText(slot) == want.name
	end
	local map = { spell = "spell", item = "item", mount = "summonmount" }
	-- Any other type (equipment set, flyout) is saved under the client's own name for it.
	return kind == (map[want.t] or want.t) and id == want.id
end

-- The action types Pickup can put back. A slot holding anything else (an equipment set, a flyout)
-- is left alone by Apply: Undo could not restore it, and Undo promises to.
local RESTORABLE = { spell = true, item = true, macro = true, summonmount = true }
local function Unrestorable(slot)
	local kind = GetActionInfo(slot)
	return kind ~= nil and not RESTORABLE[kind]
end

local function MountIndex(mountID)
	for i = 1, C_MountJournal.GetNumDisplayedMounts() do
		if C_MountJournal.GetDisplayedMountID(i) == mountID then
			return i
		end
	end
end

-- Forever's C_Spell.PickupSpell puts any spell id on the cursor, known or not: a shaman's setup put
-- Stormstrike on a paladin's and a rogue's bars (owner, 2026-11-16). So a spell is placed only when
-- this character knows it.
local function KnownSpell(id)
	if type(id) ~= "number" then
		return false
	end
	local fn = C_SpellBook and C_SpellBook.IsSpellKnown
	if not fn then
		return false -- never place a spell that may not be known
	end
	local ok, known = pcall(fn, id)
	return ok and known == true
end

-- The spell to place for a saved one: its own id when known, else the known spell of that name
-- (another rank, or a renamed id). nil when this character knows neither.
local function SpellToPlace(want)
	if KnownSpell(want.id) then
		return want.id
	end
	if want.name then
		local ok, info = pcall(C_Spell.GetSpellInfo, want.name)
		local id = ok and type(info) == "table" and info.spellID or nil
		if KnownSpell(id) then
			return id
		end
	end
end

-- Puts the action on the cursor. Returns true when something is on it. exact (Undo): the spell
-- was on this character's own bar, so its saved id goes back without the known-spell check.
local function Pickup(want, exact)
	ClearCursor()
	if want.t == "spell" then
		local id = exact and type(want.id) == "number" and want.id or SpellToPlace(want)
		if id then
			C_Spell.PickupSpell(id)
		end
	elseif want.t == "item" then
		C_Item.PickupItem(want.id)
	elseif want.t == "macro" then
		local index = GetMacroIndexByName(want.name)
		if index and index > 0 then
			PickupMacro(index)
		end
	elseif want.t == "mount" then
		local index = MountIndex(want.id)
		if index then
			C_MountJournal.Pickup(index)
		end
	end
	return GetCursorInfo() ~= nil
end

local function Describe(want)
	if want.t == "spell" then
		return want.name or ("spell " .. tostring(want.id))
	elseif want.t == "macro" then
		return "macro " .. tostring(want.name)
	end
	return want.t .. " " .. tostring(want.id)
end

-- A slot whose action this character cannot use (unknown spell, item not owned) keeps whatever
-- the character already has there; only slots the setup leaves empty are cleared (clearEmpty).
function apply.bars(data, opts, report, setup)
	local toggles = data.toggles
	if type(toggles) == "table" and #toggles > 0 and not C_GameRules.IsMultiActionBarVisibilityForced() then
		local now, differs, shown = { GetActionBarToggles() }, false, 0
		for i = 1, #toggles do
			differs = differs or (now[i] and true or false) ~= (toggles[i] and true or false)
			shown = shown + (toggles[i] and 1 or 0)
		end
		if differs then
			SetActionBarToggles(unpack(toggles, 1, #toggles))
			report.lines[#report.lines + 1] = ("Action Bars: %d extra bars switched on, as in the setup"):format(shown)
		end
	end
	if not HasSlots(data) and not opts.isUndo then
		-- Clearing every slot from an empty capture is never what anyone wants. (Undo may: it puts
		-- back bars that really were empty.)
		report.lines[#report.lines + 1] = "Action Bars: the setup has no bar slots saved; left your bars alone"
		Flag(report, "warn")
		return
	end
	-- Slots 73-144 are class bonus bars (stances, forms, stealth) and override/possess bars: another
	-- class's setup has nothing valid there, so they are neither placed nor cleared.
	local _, myClass = UnitClass("player")
	local otherClass = setup and setup.class and myClass and setup.class ~= myClass
	local placed, cleared, kept, skipped = 0, 0, 0, {}
	for slot = 1, MAX_SLOTS do
		local want = data[slot]
		if otherClass and slot >= 73 and slot <= 144 then
			-- left alone
		elseif Same(slot, want) then
			-- already as the setup has it
		elseif Unrestorable(slot) then
			kept = kept + 1
		elseif want then
			if Pickup(want, opts.isUndo) then
				PlaceAction(slot)
				placed = placed + 1
			else
				skipped[#skipped + 1] = ("slot %d: %s"):format(slot, Describe(want))
			end
			ClearCursor()
		elseif opts.clearEmpty and C_ActionBar.HasAction(slot) then
			ClearCursor()
			PickupAction(slot)
			ClearCursor()
			cleared = cleared + 1
		end
	end
	report.lines[#report.lines + 1] = ("Action Bars: %d placed, %d cleared, %d not available"):format(placed, cleared, #skipped)
	if otherClass then
		report.lines[#report.lines + 1] = "  - class bars (slots 73-144) left alone: the setup is from another class"
	end
	if kept > 0 then
		report.lines[#report.lines + 1] = ("  - %d %s left alone: an equipment set or flyout button, which Undo could not put back"):format(kept, kept == 1 and "slot" or "slots")
	end
	if #skipped > 0 then
		Flag(report, "warn")
	end
	for i = 1, math.min(#skipped, 12) do
		report.lines[#report.lines + 1] = "  - " .. skipped[i]
	end
	if #skipped > 12 then
		report.lines[#report.lines + 1] = ("  - and %d more"):format(#skipped - 12)
	end
end

function apply.bindings(data, opts, report)
	if #data == 0 and not opts.isUndo then
		report.lines[#report.lines + 1] = "Keybindings: the setup has no keybindings saved; left yours alone"
		Flag(report, "warn")
		return
	end
	if opts.isUndo and not opts.perCharBinds then
		-- The character was on the account set before the apply, and the apply only ever wrote its own
		-- set. Go back to the account set as it is on disk; never write the snapshot into it, which
		-- would overwrite the keys of every character on that set (and any change made since).
		if type(LoadBindings) ~= "function" then
			report.lines[#report.lines + 1] = "Keybindings: could not switch back to the account set; left yours alone"
			Flag(report, "warn")
			return
		end
		LoadBindings(ACCOUNT_BINDINGS)
		SaveBindings(ACCOUNT_BINDINGS)
		report.lines[#report.lines + 1] = "Keybindings: back on the account keybindings, as before the apply"
		return
	end
	-- Full replace: clear every current key, then bind the setup's. The undo snapshot has the old set.
	for i = 1, GetNumBindings() do
		local _, _, key1, key2 = GetBinding(i)
		if key1 then
			SetBinding(key1)
		end
		if key2 then
			SetBinding(key2)
		end
	end
	local bound, failed = 0, 0
	for _, b in ipairs(data) do
		for k = 2, 3 do
			local key = b[k]
			if key then
				if SetBinding(key, b[1]) then
					bound = bound + 1
				else
					failed = failed + 1
				end
			end
		end
	end
	-- Always the character's own set: the account set belongs to every character on it. A character
	-- on the account set moves to its own (the client copies nothing else); Undo moves it back.
	SaveBindings(CHARACTER_BINDINGS)
	if failed > 0 then
		Flag(report, "warn")
	end
	report.lines[#report.lines + 1] = ("Keybindings: %d keys bound%s, saved for this character"):format(
		bound,
		failed > 0 and (", " .. failed .. " for commands not available (an addon not loaded?)") or ""
	)
end

-- The automatic apply (opts.auto) creates character macros only: an account-wide macro belongs to
-- every character, and one the player deleted on purpose must not come back by itself.
function apply.macros(data, opts, report)
	local created, kept, failed, skipped = 0, {}, {}, 0
	for _, m in ipairs(data) do
		local index = GetMacroIndexByName(m.name)
		if opts and opts.auto and not m.char and not (index and index > 0) then
			skipped = skipped + 1
		elseif index and index > 0 then
			local _, _, body = GetMacroInfo(index)
			if (body or "") ~= m.body then
				kept[#kept + 1] = m.name
			end
		else
			local ok = pcall(CreateMacro, m.name, m.icon or "INV_MISC_QUESTIONMARK", m.body, m.char)
			if ok and (GetMacroIndexByName(m.name) or 0) > 0 then
				created = created + 1
			else
				failed[#failed + 1] = m.name
			end
		end
	end
	report.lines[#report.lines + 1] = ("Macros: %d created"):format(created)
	if skipped > 0 then
		report.lines[#report.lines + 1] = ("  - %d account-wide %s left out: apply the setup yourself to add %s"):format(
			skipped,
			skipped == 1 and "macro" or "macros",
			skipped == 1 and "it" or "them"
		)
	end
	if #kept > 0 then
		report.lines[#report.lines + 1] = "  - kept your existing macro with the same name: " .. table.concat(kept, ", ")
	end
	if #failed > 0 then
		report.lines[#report.lines + 1] = "  - could not create (macro slots full?): " .. table.concat(failed, ", ")
		Flag(report, "warn")
	end
end

local function UniqueLayoutName(layouts, name)
	local taken = {}
	for _, l in ipairs(layouts) do
		taken[l.layoutName] = true
	end
	local candidate, n = name, 2
	while taken[candidate] do
		candidate = name .. " " .. n
		n = n + 1
	end
	return candidate
end

function apply.editmode(data, opts, report)
	if EditModeManagerFrame and EditModeManagerFrame:IsShown() then
		-- Its in-memory layouts (and any unsaved changes) would fight ours.
		report.lines[#report.lines + 1] = "Edit Mode: close Edit Mode first, then apply again"
		Flag(report, "fail")
		return
	end
	-- Every change below takes effect after a reload; the failures that change nothing do not ask for one.
	local function Done(line)
		report.lines[#report.lines + 1] = line
		report.needReload = true
	end
	local function Fail(line)
		report.lines[#report.lines + 1] = line
		Flag(report, "fail")
	end
	-- Account-wide: shared already, so only Undo (which may reverse an older version's apply) sets it.
	if data.account and opts.isUndo then
		local changed = 0
		local now = EditModeAccountSettings()
		for setting, value in pairs(data.account) do
			if now[setting] ~= nil and now[setting] ~= value and pcall(C_EditMode.SetAccountSetting, setting, value) then
				changed = changed + 1
			end
		end
		if changed > 0 then
			Done(("Edit Mode: %d options changed (frames shown, snap, grid...)"):format(changed))
		end
	end
	-- A layout that is already the active one changes nothing, so it asks for no reload.
	local function Active(index)
		local ok, info = pcall(C_EditMode.GetLayouts)
		return ok and type(info) == "table" and info.activeLayout == index
	end
	if data.preset or data.restore then
		local target = data.preset or data.restore
		if Active(target) then
			report.lines[#report.lines + 1] = "Edit Mode: that layout is already active"
			return
		end
		C_EditMode.SetActiveLayout(target)
		Done(data.preset and "Edit Mode: switched to a built-in layout" or "Edit Mode: switched back to the previous layout")
		return
	end
	local layout = data.str and C_EditMode.ConvertStringToLayoutInfo(data.str)
	if not layout then
		Fail("Edit Mode: the saved layout could not be read")
		return
	end
	local presets = Presets()
	if not presets then
		Fail("Edit Mode: Blizzard's layout list is not loaded; open Edit Mode once and apply again")
		return
	end
	local info = C_EditMode.GetLayouts()
	local saved = info.layouts or {}
	-- The same layout already saved here (e.g. a character re-applying its own setup): switch to it.
	for i, l in ipairs(saved) do
		local ok, str = pcall(C_EditMode.ConvertLayoutInfoToString, l)
		if ok and str == data.str then
			if Active(#presets + i) then
				report.lines[#report.lines + 1] = ('Edit Mode: your layout "%s" is already active'):format(l.layoutName)
				return
			end
			C_EditMode.SetActiveLayout(#presets + i)
			Done(('Edit Mode: switched to your existing layout "%s"'):format(l.layoutName))
			return
		end
	end
	local count = 0
	for _, l in ipairs(saved) do
		if l.layoutType == Enum.EditModeLayoutType.Character then
			count = count + 1
		end
	end
	local max = Constants and Constants.EditModeConsts and Constants.EditModeConsts.EditModeMaxLayoutsPerType or 5
	if count >= max then
		Fail(("Edit Mode: this character already has %d layouts; delete one in Edit Mode and apply again"):format(max))
		return
	end
	layout.layoutType = Enum.EditModeLayoutType.Character
	layout.layoutName = UniqueLayoutName(saved, data.name or "Setup")
	if not C_EditMode.IsValidLayoutName(layout.layoutName) then
		layout.layoutName = UniqueLayoutName(saved, "Setup")
	end
	-- Same shape EditModeManagerFrameMixin:MakeNewLayout saves: built-in layouts first, then saved ones.
	local all = presets
	for _, l in ipairs(saved) do
		all[#all + 1] = l
	end
	all[#all + 1] = layout
	C_EditMode.SaveLayouts({ layouts = all, activeLayout = info.activeLayout })
	C_EditMode.OnLayoutAdded(#all, true, true)
	Done(('Edit Mode: added layout "%s" for this character'):format(layout.layoutName))
end

function apply.cvars(data, _, report)
	local set, failed = 0, 0
	for _, c in ipairs(ServerCVars()) do
		local want = data[c.name]
		if want == nil then
			want = c.default -- copying a setup also resets what it left at default
		end
		if c.value ~= want then
			local ok, accepted = pcall(C_CVar.SetCVar, c.name, want)
			if ok and accepted == true then
				set = set + 1
			else
				failed = failed + 1
			end
		end
	end
	if failed > 0 then
		Flag(report, "warn")
	end
	report.lines[#report.lines + 1] = ("Interface Settings: %d changed%s"):format(set, failed > 0 and (", " .. failed .. " refused") or "")
end

function apply.chat(data, _, report)
	local changed = 0
	for i = 1, ChatWindows() do
		local want = data[i]
		local frame = _G["ChatFrame" .. i]
		if type(want) == "number" and type(frame) == "table" then
			local _, now = GetChatWindowInfo(i)
			if ChatSize(now) ~= ChatSize(want) then
				FCF_SetChatWindowFontSize(nil, frame, ChatSize(want))
				changed = changed + 1
			end
		end
	end
	report.lines[#report.lines + 1] = ("Chat Text Size: %d %s changed"):format(changed, changed == 1 and "window" or "windows")
end

function apply.addons(data, _, report)
	local me = PlayerGUID() -- Blizzard's AddonList passes the GUID
	if not me then
		-- nil would mean every character: the addon list is per character only.
		error("the character is not ready yet; apply again in a moment", 0)
	end
	local changed, missing = 0, {}
	local installed = {}
	for i = 1, C_AddOns.GetNumAddOns() do
		installed[(C_AddOns.GetAddOnInfo(i))] = true
	end
	for name, on in pairs(data) do
		if not installed[name] then
			if on then
				missing[#missing + 1] = name
			end
		elseif not SELF[name] then
			local now = (C_AddOns.GetAddOnEnableState(name, me) or 0) > 0
			if now ~= on then
				if on then
					C_AddOns.EnableAddOn(name, me)
				else
					C_AddOns.DisableAddOn(name, me)
				end
				changed = changed + 1
			end
		end
	end
	table.sort(missing)
	report.lines[#report.lines + 1] = ("Addon List: %d changed"):format(changed)
	report.needReload = changed > 0 -- an addon list that already matches needs no reload
	if #missing > 0 then
		report.lines[#report.lines + 1] = "  - not installed here: " .. table.concat(missing, ", ")
		Flag(report, "warn")
	end
end

-- A saved value that still fits the option as declared now (types and ranges change between versions).
local function Fit(opt, value)
	if opt.type == "toggle" then
		return value, type(value) == "boolean"
	elseif opt.type == "range" then
		if type(value) ~= "number" then
			return nil, false
		end
		return math.min(opt.max, math.max(opt.min, value)), true
	elseif opt.type == "choice" then
		return value, root.ChoiceHas(opt, value)
	end
	return value, true
end

function apply.kwf(data, _, report)
	local changed, unknown = 0, 0
	for key, values in pairs(data) do
		local F = root.features[key]
		if key == "setups" then
			-- Saved by 0.3.0; Setups' own options are never applied (see capture.kwf).
		elseif not F or not F.db or F.embedded then
			unknown = unknown + 1
		else
			for _, opt in ipairs(F.options) do
				local saved = values[opt.key]
				if saved ~= nil then
					local value, fits = Fit(opt, saved)
					if not fits then
						unknown = unknown + 1
					elseif F.db[opt.key] ~= value then
						root.SetOption(F, opt.key, value)
						changed = changed + 1
					end
				end
			end
			if type(values.enabled) == "boolean" and F.db.enabled ~= values.enabled then
				root.SetOption(F, "enabled", values.enabled)
				changed = changed + 1
			end
		end
	end
	report.lines[#report.lines + 1] = ("Krool World Settings: %d changed%s"):format(
		changed,
		unknown > 0 and (", " .. unknown .. " not in this version (skipped)") or ""
	)
end

local LABEL = {}
for _, p in ipairs(ns.PARTS) do
	LABEL[p.key] = p.label
end

-- One part's outcome, from the report lines it added: its last top-level line is the summary (the
-- "Label: " prefix dropped), everything else (earlier top-level lines, "  - " detail lines) goes in
-- details. level is ok, warn or fail (see Flag).
local function Outcome(report, first)
	local out = { level = report.flag or "ok", details = {} }
	for i = first, #report.lines do
		local line = report.lines[i]
		local detail = line:match("^%s+%-%s*(.*)$")
		if not detail and out.text then
			detail = out.text -- an earlier summary line becomes a detail
		end
		if detail then
			out.details[#out.details + 1] = detail
		end
		if not line:match("^%s+%-") then
			out.text = line:match("^[^:]+:%s*(.*)$") or line
		end
	end
	out.text = out.text or "already matches"
	return out
end

-- Applies the chosen parts of a setup to the current character.
-- Returns report { ok, lines, reload, parts } where reload means a /reload finishes the job and
-- parts[key] is that part's Outcome.
function ns.Apply(setup, which, opts)
	local report = { ok = false, lines = {}, reload = false, parts = {} }
	if InCombatLockdown() then
		report.lines[1] = "Not in combat. Try again when combat ends."
		report.refused = "combat" -- (the window's toast says why)
		return report
	end
	if GetCursorInfo() then
		report.lines[1] = "Your cursor is holding something. Drop it and try again."
		report.refused = "cursor"
		return report
	end
	opts = opts or {}
	-- Undo first: everything this apply may touch, as it is now. Macros are never changed (only
	-- created), and Edit Mode is undone by switching back, not by re-adding the old layout. Edit
	-- Mode's account-wide options are not saved: no apply changes them (only entries an older version
	-- made carry them, and Undo still puts those back).
	-- Within one login session the first apply's undo point stays: a later apply only adds the parts
	-- it lacks, so Undo returns to the state before the session's first apply.
	local noUndo = {}
	if not opts.isUndo then
		local undoParts, _, failed = ns.Capture(which)
		noUndo = failed
		noUndo.macros = nil -- macros are only ever created, so they need no undo point
		undoParts.macros = nil
		if undoParts.editmode then
			local info = C_EditMode.GetLayouts()
			undoParts.editmode = info and info.activeLayout and { restore = info.activeLayout } or nil
		end
		ns.db.undo = ns.db.undo or {}
		local key = ns.CharKey()
		local u = ns.db.undo[key]
		if u and u.session and u.session == ns.session and type(u.parts) == "table" then
			for part, data in pairs(undoParts) do
				if u.parts[part] == nil then
					u.parts[part] = data
					if part == "bindings" then
						-- The set those keys were in, read now: the first apply may not have had keybindings (0.58.1:
						-- Undo put back whichever set the first apply found, and lost these keys).
						u.charBinds = GetCurrentBindingSet() == CHARACTER_BINDINGS
					end
				end
			end
		else
			ns.db.undo[key] = {
				at = Now(),
				from = setup.name,
				parts = undoParts,
				charBinds = GetCurrentBindingSet() == CHARACTER_BINDINGS,
				session = ns.session,
			}
		end
	end

	-- Macros before bars, so macro buttons find their macro.
	for _, key in ipairs({ "macros", "bars", "bindings", "cvars", "chat", "addons", "kwf", "editmode" }) do
		local data = setup.parts and setup.parts[key]
		if which[key] and data then
			local first = #report.lines + 1
			report.flag, report.needReload = nil, nil
			local ok, err = true, nil
			if noUndo[key] then
				-- Never change what Undo could not put back.
				report.lines[#report.lines + 1] = ("%s: not applied (could not save an undo point for it)"):format(LABEL[key])
				Flag(report, "fail")
			else
				ok, err = pcall(apply[key], data, opts, report, setup)
			end
			if not ok then
				report.lines[#report.lines + 1] = ("%s: failed (%s)"):format(LABEL[key], tostring(err))
				Flag(report, "fail")
			elseif ns.RELOAD_PARTS[key] and report.needReload then
				report.reload = true
			end
			report.parts[key] = Outcome(report, first)
		end
	end
	report.flag, report.needReload = nil, nil
	ClearCursor()
	-- Failed outright only when something was tried and every part failed.
	local tried, worked = 0, 0
	for _, outcome in pairs(report.parts) do
		tried = tried + 1
		if outcome.level ~= "fail" then
			worked = worked + 1
		end
	end
	report.ok = tried == 0 or worked > 0
	if not report.ok then
		report.lines[#report.lines + 1] = "Nothing was applied."
	end
	return report
end

-- -------------------------------------------------------------------- storage

-- Every setup worth listing: the auto snapshots of untracked characters stay saved but are hidden
-- (they come back when the character is tracked again).
function ns.List()
	local list = {}
	for _, s in pairs(ns.db.setups) do
		if not (s.auto and not root.Tracked(s.source)) then
			list[#list + 1] = s
		end
	end
	table.sort(list, function(a, b)
		if (a.auto and true or false) ~= (b.auto and true or false) then
			return not a.auto -- named setups first
		end
		return (a.updated or 0) > (b.updated or 0)
	end)
	return list
end

function ns.Get(id)
	return id and ns.db.setups[id]
end

local function Stamp(s, parts, counts)
	local _, classFile = UnitClass("player")
	s.parts, s.counts = parts, counts
	s.source, s.class, s.level, s.updated = ns.CharKey(), classFile, UnitLevel("player"), Now()
end

-- Saves the current character as a new named setup. Returns it.
function ns.SaveNew(name)
	ns.db.nextId = (ns.db.nextId or 0) + 1
	local s = { id = ns.db.nextId, name = name, created = Now() }
	Stamp(s, ns.Capture())
	ns.db.setups[s.id] = s
	return s
end

-- Overwrites a setup with the current character.
function ns.Update(id)
	local s = ns.Get(id)
	if s then
		Stamp(s, ns.Capture())
	end
	return s
end

function ns.Rename(id, name)
	local s = ns.Get(id)
	if s and name and name ~= "" then
		s.name = name
	end
end

function ns.Delete(id)
	local gone = ns.db.setups[id]
	ns.db.setups[id] = nil
	-- The player deleted a snapshot of a character that is not on the roster (a stale beta character,
	-- which nothing else can remove): its undo point and Setups record go with it. Never the current
	-- character's, and never without this click.
	local src = gone and gone.auto and gone.source
	if src and src ~= ns.CharKey() and root.Chars()[src] == nil then
		if ns.db.undo then
			ns.db.undo[src] = nil
		end
		ns.db.chars[src] = nil
	end
	if ns.db.default == id then
		ns.db.default = nil
	end
	for _, c in pairs(ns.db.chars) do
		if c.auto == id then
			c.auto = nil
		end
	end
end

function ns.SetDefault(id)
	ns.db.default = (ns.db.default ~= id) and id or nil -- clicking the default again clears it
end

-- The per-character auto snapshot: one entry per character, refreshed after login and after changes.
-- An untracked character gets none (nil).
function ns.AutoSnapshot()
	local key = ns.CharKey()
	if not root.Tracked(key) then
		return nil
	end
	local c = ns.db.chars[key] or {}
	ns.db.chars[key] = c
	local s = ns.Get(c.auto)
	if not s then
		ns.db.nextId = (ns.db.nextId or 0) + 1
		s = { id = ns.db.nextId, auto = true, created = Now() }
		ns.db.setups[s.id] = s
		c.auto = s.id
	end
	s.name = key .. " (auto)"
	local parts, counts = ns.Capture()
	-- An empty bar read while the old snapshot had slots means the client was not ready (or was
	-- tearing down): keep the old bars rather than saving an empty setup over a real one.
	if (counts.bars or 0) == 0 and s.counts and (s.counts.bars or 0) > 0 then
		parts.bars, counts.bars = s.parts.bars, s.counts.bars
	end
	Stamp(s, parts, counts)
	return s
end

function ns.Undo()
	local u = ns.db.undo and ns.db.undo[ns.CharKey()]
	if not u then
		return nil
	end
	local which = {}
	for k in pairs(u.parts) do
		which[k] = true
	end
	-- Restore exactly: empty slots stay empty, bindings go back to the set they were saved in.
	local report = ns.Apply({ name = "undo", parts = u.parts }, which, {
		isUndo = true,
		clearEmpty = true,
		perCharBinds = u.charBinds,
	})
	-- One level of undo: what it put back is done with. A part that failed (Edit Mode open, say) or was not tried (the
	-- whole undo refused: combat, a held item) stays, so Undo can try it again (0.58.1: the whole undo point went
	-- when any one part worked).
	local left = {}
	for k, data in pairs(u.parts) do
		local outcome = report.parts and report.parts[k]
		if not outcome or outcome.level == "fail" then
			left[k] = data
		end
	end
	if next(left) == nil then
		ns.db.undo[ns.CharKey()] = nil
	else
		u.parts = left
	end
	return report
end

-- Setups worth offering on this character: everything except its own auto snapshot.
function ns.Offers()
	local key, out = ns.CharKey(), {}
	for _, s in ipairs(ns.List()) do
		if not (s.auto and s.source == key) then
			out[#out + 1] = s
		end
	end
	return out
end

function ns.OnLoad()
	ns.db.setups = ns.db.setups or {}
	ns.db.chars = ns.db.chars or {}
	ns.db.version = ns.db.version or 1
	ns.session = time and Now() or 0
end
