-- Feature registry. Every feature lives in Features/<Name>/ and gets one private table from
-- root.Feature(key), shared by that feature's files:
--
--   local _, root = ...
--   local ns = root.Feature("questtrash")
--   ns.title, ns.description          shown in the settings panel
--   ns.defaultEnabled                 default on/off (true when nil)
--   ns.options = { {key=, type="toggle"|"range"|"choice", label=, tooltip=, default=, min=, max=, step=,
--                   choices=}, ... }
--                                     a "choice" is a dropdown of string values:
--                                     choices = { {value="CTRL", label="Ctrl"}, ... }, default one of them
--                                     hidden = true: never on Blizzard's page (the feature's own window
--                                     sets it; Setups still saves it). grid = true: off the page only
--                                     where the feature is a part, as its host's grid sets it (Map Icons)
--   ns.slash = { "/fqt", "/questtrash" }; ns.OnSlash(msg)   (while the feature is off its commands
--                                     only answer "is off" and how to turn it on)
--   ns.OnLoad()                       saved variables ready (ns.db is the feature's slice)
--   ns.OnEnable() / ns.OnDisable()    after login, whenever the feature turns on/off
--   ns.OnOptionChanged(key, value)
--   ns.OnPartChanged(P)               optional, on a host (root.ID.parts): its part P turned on or off
--   ns.MigrateSaved(sv)               optional: runs before the slices are made, with the whole saved
--                                     table, to carry over what an older standalone build saved there
--   ns.MIGRATED                       optional number: a slice made new gets db.migrated = it, so a
--                                     MigrateSaved step for an older slice ("migrated" below N) skips it
--   ns:RegisterEvent(event, fn)       fn(event, ...) runs only while the feature is enabled
--   ns.OnOpen()                       optional: the feature's own window; /kw <key> opens it, the
--                                     hub card gets an Open button, and so does the settings page
--   ns.icon, ns.blurb                 the hub card: an icon file and one short line
--   ns.HubStatus()                    optional: one short line on the hub card, what it is doing now
--   ns.HubAction()                    optional: { label, tip, fn } for a button on the hub card, or nil
--                                     (features without their own window only)
--   ns.actions = { {label=, tooltip=, fn=}, ... }   optional buttons on the feature's settings page
--   ns:Print(msg)                     a chat line; quiet chat (Core/General.lua) leaves it out unless it
--                                     answers the player (a slash command or a click). A raw print that
--                                     can run unprompted goes through root.Say instead.
--   A tooltip hook asks root.TipsShown() first (the General page's Tooltip Lines key).
--
-- File scope must stay free of game calls so tools/settings-doc.js can load the definitions
-- outside the client. Do game work in OnLoad/OnEnable.

local addonName, root = ...

root.features = {}
root.featureOrder = {}
root.public = {}
_G[root.ID.addon] = root.public -- public API: KroolWorldForever.QuestTrash, .KillValue, ... (a standalone: <Folder>.QuestTrash)

-- Chat lines start with the addon's bag icon (border trimmed, sized to the chat font) and its name.
local PREFIX = "|TInterface\\Icons\\INV_Misc_Bag_10:0:0:0:0:64:64:5:59:5:59|t " .. root.ID.chat

-- Quiet chat (General.lua) leaves out a line nobody asked for; always = true prints it anyway (errors).
local function Quiet()
	return root.Quiet ~= nil and root.Quiet()
end

local function Print(self, msg, always)
	if not always and Quiet() then
		return
	end
	if root.ID.standalone and not self.embedded and not root.HostOf(self) then
		print(PREFIX .. ": " .. msg) -- the addon is the feature: its title is already the prefix
		return
	end
	print(PREFIX .. " " .. (self.title or self.key) .. ": " .. msg)
end

local function RegisterEvent(self, event, fn)
	self.events[event] = fn
	root.WatchEvent(event)
end

function root.Feature(key)
	local F = root.features[key]
	if not F then
		F = { key = key, options = {}, events = {}, enabled = false, Print = Print, RegisterEvent = RegisterEvent }
		for _, k in ipairs(root.ID.embedded) do
			F.embedded = F.embedded or k == key -- a data provider only: loads, never enables, no UI
		end
		root.features[key] = F
		root.featureOrder[#root.featureOrder + 1] = key
	end
	return F
end

-- The feature F is a part of (root.ID.parts), when that host is loaded; else nil.
function root.HostOf(F)
	local hostKey = F and root.ID.parts and root.ID.parts[F.key]
	local H = hostKey and root.features[hostKey]
	if H and H ~= F and not H.embedded then
		return H
	end
	return nil
end

-- F's parts, in feature order.
function root.PartsOf(F)
	local out = {}
	for _, key in ipairs(root.featureOrder) do
		local P = root.features[key]
		if root.HostOf(P) == F then
			out[#out + 1] = P
		end
	end
	return out
end

-- The features that get a hub card and their own settings page: neither embedded nor a part.
function root.CardOrder()
	local out = {}
	for _, key in ipairs(root.featureOrder) do
		local F = root.features[key]
		if not F.embedded and not root.HostOf(F) then
			out[#out + 1] = key
		end
	end
	return out
end

function root.Print(msg, always)
	if not always and Quiet() then
		return
	end
	print(PREFIX .. ": " .. msg)
end

-- The slash command players type for this addon ("/kw"; a standalone's own, set by Init), for help text.
root.cmd = "/kw"

-- The way in when there is no hub (a standalone, or Hub.lua not loaded): the feature's own window
-- while it is on, else its settings. Hub.lua replaces this in the bundle.
function root.OpenHub()
	for _, key in ipairs(root.featureOrder) do
		local F = root.features[key]
		if not F.embedded and not root.HostOf(F) then
			if F.OnOpen and F.enabled then
				root.Try(F, "opening", F.OnOpen)
			elseif root.OpenSettings then
				root.OpenSettings(F)
			end
			return
		end
	end
end

function root.Version()
	if not (C_AddOns and C_AddOns.GetAddOnMetadata) then
		return nil
	end
	local ok, v = pcall(C_AddOns.GetAddOnMetadata, addonName, "Version")
	return ok and type(v) == "string" and v or nil
end

-- -------------------------------------------------------------------- caught errors
-- The bundle never lets an error reach the client, so BugSack never sees one. root.Report prints
-- each distinct error once per session and logs it, with its stack and a count, to
-- KroolWorldForeverDB.errors (newest last): /kw errors in game, tools/bugs.js outside it.

root.ERRORS_MAX = 20
local printed = {} -- errors already in chat this session
local caught -- the stack of the error Catch saw last

local function Catch(err)
	caught = nil
	if type(debugstack) == "function" then
		local ok, s = pcall(debugstack, 2)
		caught = ok and type(s) == "string" and s or nil
	end
	return err
end

local function Text(v, max)
	local ok, s = pcall(tostring, v)
	s = ok and type(s) == "string" and s or "?"
	return #s > max and s:sub(1, max) or s
end

-- Records an error caught in F (nil: the core) while doing `where` ("UNIT_AURA", "tooltip", ...).
-- quiet: log only, no chat line (tooltips and hub lines, where a failure just shows nothing).
function root.Report(F, where, err, quiet)
	local stack = caught
	caught = nil
	local key, msg = F and F.key or "core", Text(err, 500)
	where = Text(where, 60)
	local sv = _G[root.ID.db]
	if type(sv) == "table" then
		local log = type(sv.errors) == "table" and sv.errors or {}
		sv.errors = log
		local okT, now = pcall(time)
		local entry
		for i, e in ipairs(log) do
			if type(e) == "table" and e.feature == key and e.where == where and e.message == msg then
				entry = table.remove(log, i)
				break
			end
		end
		entry = entry or { feature = key, where = where, message = msg, count = 0, first = okT and now or nil }
		entry.count = (tonumber(entry.count) or 0) + 1
		entry.last, entry.session, entry.version = okT and now or nil, root.session, root.Version()
		entry.stack = stack and Text(stack, 2000) or entry.stack
		log[#log + 1] = entry
		while #log > root.ERRORS_MAX do
			table.remove(log, 1)
		end
	end
	local id = key .. "\31" .. where .. "\31" .. msg
	if quiet or printed[id] then
		return
	end
	printed[id] = true
	local line = "|cffff5555error|r in " .. where .. ": " .. msg .. " |cffaaaaaa(shown once; " .. root.cmd .. " errors)|r"
	if F and F.Print then
		F:Print(line, true)
	else
		root.Print(line, true)
	end
end

local function Settle(F, where, quiet, ok, ...)
	if not ok then
		root.Report(F, where, (...), quiet)
	end
	return ok, ...
end

-- pcall(fn, ...) that reports a failure (with its stack): root.Try prints it once, root.TryQuiet
-- only logs it. Both return what pcall would.
function root.Try(F, where, fn, ...)
	return Settle(F, where, false, xpcall(fn, Catch, ...))
end
function root.TryQuiet(F, where, fn, ...)
	return Settle(F, where, true, xpcall(fn, Catch, ...))
end

-- /kw errors: the log, newest first. arg "clear" empties it.
function root.PrintErrors(arg)
	local sv = _G[root.ID.db]
	local log = type(sv) == "table" and type(sv.errors) == "table" and sv.errors or {}
	if arg == "clear" then
		if type(sv) == "table" then
			sv.errors = {}
		end
		for k in pairs(printed) do
			printed[k] = nil
		end
		root.Print("error log cleared")
		return
	end
	if #log == 0 then
		root.Print("no errors caught")
		return
	end
	root.Print(("%d error(s) caught, newest first (" .. root.cmd .. " errors clear empties the list):"):format(#log))
	for i = #log, 1, -1 do
		local e = log[i]
		if type(e) == "table" then
			local F = root.features[e.feature]
			local when = type(e.last) == "number" and type(date) == "function" and date("%b %d %H:%M", e.last) or "?"
			print(("  |cffff5555%s|r %s, %s, x%d (%s): %s"):format(F and F.title or tostring(e.feature), tostring(e.where), when, tonumber(e.count) or 1, tostring(e.version or "?"), tostring(e.message)))
		end
	end
end

-- True while the game hides aura data from addons (instances, Midnight's rules). Reading auras then
-- errors ("Auras cannot be accessed when secret while tainted") and the fields come back secret,
-- so features skip aura reads entirely. Unknown counts as hidden.
function root.AurasSecret()
	local S = C_Secrets
	if not (S and S.ShouldAurasBeSecret) then
		return false -- a client without the predicate has no secret auras
	end
	local ok, secret = pcall(S.ShouldAurasBeSecret)
	if not ok or (issecretvalue and issecretvalue(secret)) then
		return true
	end
	return secret == true
end

-- Events: one frame for the whole bundle, dispatched to enabled features.
local watched = {}
function root.WatchEvent(event)
	if root.frame and not watched[event] then
		watched[event] = true
		root.frame:RegisterEvent(event)
	end
end

function root.Dispatch(event, ...)
	if root.yielded then
		return
	end
	for _, key in ipairs(root.featureOrder) do
		local F = root.features[key]
		local fn = F.events[event]
		if fn and F.enabled then
			root.Try(F, event, fn, event, ...)
		end
	end
end

-- True when value is one of a "choice" option's declared values.
function root.ChoiceHas(opt, value)
	if type(value) ~= "string" then
		return false
	end
	for _, c in ipairs(opt.choices or {}) do
		if c.value == value then
			return true
		end
	end
	return false
end

-- Sets one declared option (or "enabled") the way the settings panel would: through the panel's
-- own setting object when it exists, so the panel shows the new value and its change callbacks run.
function root.SetOption(F, key, value)
	local setting = F.settingObjects and F.settingObjects[key]
	if setting and setting.SetValue then
		setting:SetValue(value, true) -- immediate: write now, not on the panel's Apply step
		return
	end
	if key == "enabled" then
		root.SetEnabled(F, value)
		return
	end
	F.db[key] = value
	if F.OnOptionChanged then
		root.Try(F, "option changed", F.OnOptionChanged, key, value)
	end
end

-- Turns a feature on or off after login. Persisted in its slice.
function root.SetEnabled(F, on)
	if F.embedded or root.yielded then
		return -- an embedded provider never enables; a yielded standalone does nothing
	end
	on = on and true or false
	F.db.enabled = on
	-- A part runs only while its host is on too; its own switch is kept either way.
	local H = root.HostOf(F)
	local live = on and (not H or (type(H.db) == "table" and H.db.enabled and true or false))
	if F.enabled == live or not root.loggedIn then
		F.enabled = live and root.loggedIn or false
	else
		F.enabled = live
		local hook = live and F.OnEnable or F.OnDisable
		if hook then
			root.Try(F, live and "turning on" or "turning off", hook)
		end
		if H and H.OnPartChanged then
			root.Try(H, "a part turning on or off", H.OnPartChanged, F) -- (Map Icons asks its parts again)
		end
	end
	for _, P in ipairs(root.PartsOf(F)) do
		if type(P.db) == "table" then
			root.SetEnabled(P, P.db.enabled) -- the host's switch reaches its parts
		end
	end
	if root.RefreshHub then
		pcall(root.RefreshHub) -- an open hub shows the new state
	end
	if root.UpdateLaunchers then
		root.UpdateLaunchers(false) -- a feature's own minimap button goes and comes with it (after login only)
	end
end

-- Lowercase for search, in the client's language too: string.lower changes only A-Z, so on a German, French,
-- Spanish, Italian, Portuguese or Russian client a capital Ä, É, Ñ or Д never matched its small letter (0.58.1).
-- Folds Latin-1's capitals (not the multiplication sign), Œ, and Cyrillic's А-Я and Ё; Korean and Chinese have
-- no case. Everything else is left as it was.
local function FoldPair(a, b)
	local x, y = a:byte(), b:byte()
	if x == 0xC3 then
		if y >= 0x80 and y <= 0x9E and y ~= 0x97 then
			return string.char(0xC3, y + 0x20) -- À-Þ to à-þ
		end
	elseif x == 0xC5 then
		if y == 0x92 then
			return "\197\147" -- Œ to œ
		end
	elseif x == 0xD0 then
		if y >= 0x90 and y <= 0x9F then
			return string.char(0xD0, y + 0x20) -- А-П to а-п
		elseif y >= 0xA0 and y <= 0xAF then
			return string.char(0xD1, y - 0x20) -- Р-Я to р-я
		elseif y == 0x81 then
			return "\209\145" -- Ё to ё
		end
	end
	return nil -- (keeps the pair)
end
function root.Lower(s)
	s = tostring(s or ""):lower()
	if s:find("[\195\197\208]") then
		s = s:gsub("([\195\197\208])([\128-\191])", FoldPair)
	end
	return s
end
