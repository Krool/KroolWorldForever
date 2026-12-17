-- Lifecycle: saved variables, login, slash commands. Loaded last so every feature has
-- declared itself before ADDON_LOADED.

local addonName, root = ...
local ID = root.ID

local function ApplyDefaults(F)
	local db = F.db
	if db.enabled == nil then
		db.enabled = F.defaultEnabled ~= false
	end
	for _, opt in ipairs(F.options) do
		if db[opt.key] == nil or (opt.type == "choice" and not root.ChoiceHas(opt, db[opt.key])) then
			db[opt.key] = opt.default -- a saved choice that is no longer on offer falls back too
		end
	end
end

local function Load()
	if type(_G[ID.db]) ~= "table" then
		_G[ID.db] = {}
	end
	local sv = _G[ID.db]
	if type(sv.features) ~= "table" then
		sv.features = {}
	end
	for _, key in ipairs(root.featureOrder) do
		local F = root.features[key]
		if F.MigrateSaved then
			root.Try(F, "migrating saved data", F.MigrateSaved, sv) -- before the roster and slices read it
		end
	end
	sv.session = (tonumber(sv.session) or 0) + 1 -- one per load, to tell this session's errors apart
	root.session = sv.session
	root.Try(nil, "character roster", root.InitChars, sv)
	root.Try(nil, "general settings", root.InitGeneral, sv)
	for _, key in ipairs(root.featureOrder) do
		local F = root.features[key]
		local fresh = type(sv.features[key]) ~= "table"
		if fresh then
			sv.features[key] = {} -- (new, or damaged saved data: start the slice over rather than abort the load)
		end
		F.db = sv.features[key]
		if fresh and F.MIGRATED then
			F.db.migrated = F.MIGRATED -- (a new slice has nothing to migrate: MigrateSaved's steps skip it)
		end
		root.Try(F, "defaults", ApplyDefaults, F)
		if F.OnLoad then
			root.Try(F, "load", F.OnLoad)
		end
	end
	root.Try(nil, "settings panel", root.BuildSettings)
end

local function Login()
	root.loggedIn = true
	for _, key in ipairs(root.featureOrder) do
		local F = root.features[key]
		F.enabled = false
		if not F.embedded then
			root.Try(F, "login", function()
				if type(F.db) ~= "table" then
					F.db = { migrated = F.MIGRATED } -- the load stopped before this slice was made
					ApplyDefaults(F)
				end
				root.SetEnabled(F, F.db.enabled)
			end)
		end
	end
	root.Try(nil, "launchers", root.StartLaunchers) -- every addon is loaded now: LibStub knows its libraries
end

-- -------------------------------------------------------------------- slash

local function FeatureState(F)
	return F.db.enabled and "|cff33ff99on|r" or "|cffff5555off|r"
end

-- How to turn a feature on again, for the "is off" line.
local function HowOn(F)
	local H = root.HostOf(F)
	if H and type(H.db) == "table" and not H.db.enabled then
		-- a part whose own switch is on: its host is what is off
		if ID.standalone then
			return (H.title or H.key) .. " is off. Turn it on in Options > AddOns > " .. ID.title .. "."
		end
		return (H.title or H.key) .. " is off. Turn it on with /kw " .. H.key .. " on"
	end
	if ID.standalone then
		return "Turn it on in Options > AddOns > " .. ID.title .. "."
	end
	return "Turn it on with /kw " .. F.key .. " on"
end

local function MainSlash(msg)
	local key, arg = strtrim(msg or ""):lower():match("^(%S*)%s*(.-)$")
	local F = root.features[key]
	if key == "" then
		root.OpenHub()
	elseif key == "settings" or key == "options" then
		root.OpenSettings()
	elseif key == "chars" or key == "characters" then
		root.OpenCharacters()
	elseif key == "track" or key == "untrack" or key == "forget" then
		root.CharsCommand(key, arg)
	elseif key == "errors" then
		root.PrintErrors(arg)
	elseif key == "feedback" then
		root.OpenFeedback()
	elseif key == "search" or key == "find" then
		root.OpenSearch(arg)
	elseif key == "reset" then
		root.UI.ResetWindows()
	elseif key == "list" or key == "help" then
		root.Print("/kw opens the hub; /kw search [words]; /kw settings; /kw errors; /kw feedback; /kw chars; /kw track|untrack [name]; /kw forget <name>; /kw reset (windows back in the middle); /kw <feature> [on|off]:")
		for _, k in ipairs(root.featureOrder) do
			local f = root.features[k]
			print(("  %s - %s %s"):format(k, f.title or k, FeatureState(f)))
		end
	elseif F and (arg == "on" or arg == "off") then
		root.SetEnabled(F, arg == "on")
		-- a part switched on while its host is off stays off: say what to turn on
		F:Print(FeatureState(F) .. ((F.db.enabled and not F.enabled and root.HostOf(F)) and (". " .. HowOn(F)) or ""))
	elseif F and F.OnOpen and F.enabled then
		root.Try(F, "opening", F.OnOpen) -- features with their own window open it
	elseif F then
		root.OpenSettings(F)
	else
		root.Print("unknown feature '" .. key .. "'. /kw list")
	end
end

-- A standalone's one command (the feature's own words): settings, errors and chars are answered
-- here, whether the feature is on or not; everything else is the feature's.
local function StandaloneSlash(F)
	return function(msg)
		local word, arg = strtrim(msg or ""):lower():match("^(%S*)%s*(.-)$")
		if word == "settings" then
			root.OpenSettings(F)
		elseif word == "errors" then
			root.PrintErrors(arg)
		elseif word == "chars" or word == "characters" then
			root.Try(nil, "characters", root.OpenCharacters)
		elseif word == "track" or word == "untrack" or word == "forget" then
			root.Try(nil, "characters", root.CharsCommand, word, arg)
		elseif not F.enabled then
			F:Print("is off. " .. HowOn(F))
		elseif F.OnSlash then
			root.Try(F, "slash command", F.OnSlash, msg)
		elseif F.OnOpen then
			root.Try(F, "opening", F.OnOpen)
		else
			root.OpenSettings(F)
		end
	end
end

-- A slash handler run as a reply to the player: its chat lines print in quiet chat too.
local function Answering(fn)
	return function(msg)
		root.Answer(nil, "slash command", fn, msg)
	end
end

local function RegisterSlash()
	if ID.standalone then
		for _, key in ipairs(root.featureOrder) do
			local F = root.features[key]
			if not F.embedded and not root.HostOf(F) then
				local words = F.slash or ID.slash
				for i, cmd in ipairs(words) do
					_G["SLASH_" .. ID.slashId .. i] = cmd
				end
				root.cmd = words[1]
				SlashCmdList[ID.slashId] = Answering(StandaloneSlash(F))
				-- its parts keep their own words (KW Map Icons: /kwe, /kwb)
				for _, P in ipairs(root.PartsOf(F)) do
					if P.slash and P.OnSlash then
						local id = ID.slashId .. "_" .. P.key:upper()
						for i, cmd in ipairs(P.slash) do
							_G["SLASH_" .. id .. i] = cmd
						end
						SlashCmdList[id] = Answering(StandaloneSlash(P))
					end
				end
				return
			end
		end
		return
	end
	for i, cmd in ipairs(ID.mainSlash) do
		_G["SLASH_" .. ID.slashId .. i] = cmd
	end
	SlashCmdList[ID.slashId] = Answering(MainSlash)
	for _, key in ipairs(root.featureOrder) do
		local F = root.features[key]
		if F.slash and F.OnSlash and not F.embedded then
			local id = ID.slashId .. "_" .. key:upper()
			for i, cmd in ipairs(F.slash) do
				_G["SLASH_" .. id .. i] = cmd
			end
			SlashCmdList[id] = Answering(function(msg)
				if not F.enabled then
					F:Print("is off. " .. HowOn(F))
					return
				end
				root.Try(F, "slash command", F.OnSlash, msg)
			end)
		end
	end
end

_G[ID.addon .. "_OnCompartmentClick"] = function()
	if not root.yielded then
		root.Answer(nil, "hub", root.OpenHub)
	end
end

-- -------------------------------------------------------------------- frame

-- A standalone next to the bundle: the bundle already has this feature, so stay fully off (no
-- settings, slash, hooks or frames) and say why once.
local function Yield(by)
	root.yielded = true
	root.frame:UnregisterAllEvents()
	print(ID.chat .. " is off: " .. (by or "Krool World Forever") .. " already includes it. Disable one of them in the AddOns list.")
end

-- The addon (bundle, or one of ID.yieldTo) that already carries this standalone, by title; else nil.
local function CarriedBy()
	local ok, bundleLoaded = pcall(C_AddOns.IsAddOnLoaded, ID.bundle)
	if ok and bundleLoaded then
		return "Krool World Forever"
	end
	for _, other in ipairs(ID.yieldTo or {}) do
		local okO, loaded = pcall(C_AddOns.IsAddOnLoaded, other.folder)
		if okO and loaded then
			return other.title or other.folder
		end
	end
	return nil
end

local frame = CreateFrame("Frame")
root.frame = frame
for _, key in ipairs(root.featureOrder) do
	for event in pairs(root.features[key].events) do
		root.WatchEvent(event)
	end
end
frame:RegisterEvent("ADDON_LOADED")
frame:RegisterEvent("PLAYER_LOGIN")
frame:RegisterEvent("PLAYER_LEVEL_UP") -- the character roster (Characters.lua)
frame:RegisterEvent("PLAYER_LEVEL_CHANGED")
frame:RegisterEvent("PLAYER_LOGOUT")
frame:SetScript("OnEvent", function(self, event, ...)
	if event == "PLAYER_LEVEL_UP" or event == "PLAYER_LEVEL_CHANGED" or event == "PLAYER_LOGOUT" then
		root.Try(nil, "character roster", root.CharsOnEvent, event, ...)
	elseif event == "ADDON_LOADED" then
		-- The bundle starts now; a standalone waits for login, when it can tell whether the bundle is loaded.
		if ... == addonName and not ID.standalone then
			root.Try(nil, "startup", Load)
			RegisterSlash()
		end
	elseif event == "PLAYER_LOGIN" then
		if ID.standalone then
			local by = CarriedBy()
			if by then
				Yield(by)
				return
			end
			root.Try(nil, "startup", Load)
			RegisterSlash()
		end
		-- After Load: a standalone's roster only exists from here.
		root.Try(nil, "character roster", root.CharsOnEvent, event, ...)
		Login()
	end
	root.Dispatch(event, ...)
end)
