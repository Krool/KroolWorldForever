-- General settings, for every feature at once (0.50.0): the key that shows the lines features add to
-- tooltips, quiet chat, window sounds, window scale and lock, and the minimap button. Kept in
-- <saved table>.general (account-wide), not in a feature's slice, so Setups never copies them. The
-- bundle shows them on its top settings page; a standalone at the end of its one page, under
-- "General" (Settings.lua).
--
-- Launchers: a LibDataBroker launcher whenever another addon has loaded LibDataBroker-1.1 (Titan
-- Panel, ElvUI's data texts and the like list it), and a minimap button through LibDBIcon-1.0 when
-- one is loaded (Questie, BugSack and many other addons carry it). Neither library ships here: both
-- are looked up with LibStub at login and skipped when missing.

local _, root = ...

root.GENERAL = {
	{
		key = "tips",
		type = "choice",
		label = "Tooltip Lines",
		tooltip = "When the lines this addon adds to tooltips show: always, or only while you hold a key as you point at "
			.. "something. Covers items, creatures, herbs, veins, camp objects and buffs. Bag items update as you press the key; "
			.. "elsewhere, hold it before you point.",
		default = "ALWAYS",
		choices = {
			{ value = "ALWAYS", label = "Always" },
			{ value = "SHIFT", label = "While Holding Shift" },
			{ value = "CTRL", label = "While Holding Ctrl" },
			{ value = "ALT", label = "While Holding Alt" },
		},
	},
	{
		key = "quiet",
		type = "toggle",
		label = "Quiet Chat",
		tooltip = "Leaves out the chat lines features print on their own: alerts, reminders and notices. Replies to your "
			.. "commands and clicks still show, and so does an error notice.",
		default = false,
	},
	{
		key = "sounds",
		type = "toggle",
		label = "Window Sounds",
		tooltip = "The open, close and click sounds of this addon's windows. Alerts keep their own sound settings.",
		default = true,
	},
	{
		key = "scale",
		type = "range",
		label = "Window Scale",
		tooltip = "The size of this addon's windows, in percent.",
		default = 100,
		min = 70,
		max = 150,
		step = 5,
	},
	{
		key = "lock",
		type = "toggle",
		label = "Lock Windows",
		tooltip = "Windows stay where they are: dragging them does nothing.",
		default = false,
	},
	{
		key = "minimap",
		type = "toggle",
		label = "Minimap Button",
		tooltip = "A button on the minimap edge: click to open, right-click for the settings, drag to move it. It needs "
			.. "LibDBIcon, which Questie, BugSack and many other addons bring; without one there is no button.",
		default = false,
	},
}

local defaults = {}
for _, opt in ipairs(root.GENERAL) do
	defaults[opt.key] = opt
end

-- A general setting's value (its default before the saved data loads).
function root.General(key)
	local g = root.general
	if type(g) == "table" and g[key] ~= nil then
		return g[key]
	end
	return defaults[key] and defaults[key].default
end

-- Makes <saved table>.general and fills in what is missing or no longer valid. Init's Load.
function root.InitGeneral(sv)
	if type(sv.general) ~= "table" then
		sv.general = {}
	end
	local g = sv.general
	for _, opt in ipairs(root.GENERAL) do
		local v = g[opt.key]
		local bad = v == nil
			or (opt.type == "choice" and not root.ChoiceHas(opt, v))
			or (opt.type == "toggle" and type(v) ~= "boolean")
			or (opt.type == "range" and (type(v) ~= "number" or v < opt.min or v > opt.max))
		if bad then
			g[opt.key] = opt.default
		end
	end
	root.general = g
	return g
end

-- -------------------------------------------------------------------- tooltip lines

local HELD = { SHIFT = "IsShiftKeyDown", CTRL = "IsControlKeyDown", ALT = "IsAltKeyDown" }

-- Whether features add their lines to the tooltip being built now: always, or while the chosen key is
-- held. Every tooltip hook asks this first.
function root.TipsShown()
	local fn = HELD[root.General("tips")]
	fn = fn and _G[fn]
	if type(fn) ~= "function" then
		return true -- Always (or a client without the call)
	end
	local ok, down = pcall(fn)
	return ok and down and true or false
end

-- -------------------------------------------------------------------- quiet chat

-- While above 0, chat lines answer the player (a slash command, a click) and print even in quiet chat.
root.answering = 0

-- True when an unprompted chat line should be left out.
function root.Quiet()
	return root.answering == 0 and root.General("quiet") == true
end

-- A chat line a feature prints on its own (a continuation of an alert or notice): nothing in quiet chat.
function root.Say(msg)
	if not root.Quiet() then
		print(msg)
	end
end

-- Runs fn(...) as a reply to the player under root.Try: its chat lines print in quiet chat too.
function root.Answer(F, where, fn, ...)
	root.answering = root.answering + 1
	root.Try(F, where, fn, ...)
	root.answering = math.max(0, root.answering - 1)
end

-- -------------------------------------------------------------------- changes

-- A general setting changed (the settings panel, or root.SetGeneral).
function root.OnGeneralChanged(key, value)
	if key == "scale" or key == "lock" then
		root.UI.ApplyWindowSettings()
	elseif key == "minimap" then
		root.UpdateMinimapButton(true)
	end
end

function root.SetGeneral(key, value)
	local setting = root.generalSettings and root.generalSettings[key]
	if setting and setting.SetValue then
		setting:SetValue(value, true)
		return
	end
	if type(root.general) == "table" then
		root.general[key] = value
	end
	root.OnGeneralChanged(key, value)
end

-- -------------------------------------------------------------------- launchers

local function Lib(name)
	local LS = _G.LibStub
	if LS == nil then
		return nil
	end
	local ok, lib = pcall(LS, name, true)
	return ok and type(lib) == "table" and lib or nil
end

-- The launcher's icon: the bundle's bag, or a standalone's own feature icon.
local function LauncherIcon()
	if root.ID.standalone then
		for _, key in ipairs(root.CardOrder()) do
			local F = root.features[key]
			if F.icon then
				return F.icon
			end
		end
	end
	return root.UI.ADDON_ICON
end

local broker -- our LibDataBroker data object, once made

local function Click(_, button)
	if button == "RightButton" then
		root.Answer(nil, "settings", root.OpenSettings)
	else
		root.Answer(nil, "hub", root.OpenHub)
	end
end

local function TooltipShow(tip)
	if type(tip) ~= "table" or type(tip.AddLine) ~= "function" then
		return
	end
	tip:AddLine(root.ID.title)
	tip:AddLine("Click to open. Right-click for the settings.", 1, 1, 1)
end

-- The LibDataBroker launcher (when the library is loaded), made once at login.
function root.MakeLauncher()
	if broker then
		return broker
	end
	local ldb = Lib("LibDataBroker-1.1")
	if not ldb or type(ldb.NewDataObject) ~= "function" then
		return nil
	end
	local name = root.ID.addon -- each copy its own: the bundle and every standalone differ
	broker = ldb:GetDataObjectByName(name)
		or ldb:NewDataObject(name, {
			type = "launcher",
			label = root.ID.title,
			icon = LauncherIcon(),
			OnClick = Click,
			OnTooltipShow = TooltipShow,
		})
	return broker
end

local warned

-- Shows or hides the minimap button to match the setting. answering: say so in chat when the
-- setting is on but no LibDBIcon is loaded (only when the player just turned it on).
function root.UpdateMinimapButton(answering)
	local on = root.General("minimap") == true
	local icon = Lib("LibDBIcon-1.0")
	local obj = root.MakeLauncher()
	if not (icon and obj) then
		if on and answering and not warned then
			warned = true
			root.Print("the minimap button needs LibDBIcon, which comes with Questie, BugSack and many other addons. None is loaded.")
		end
		return false
	end
	local g = root.general
	if type(g) ~= "table" then
		return false
	end
	if type(g.minimapIcon) ~= "table" then
		g.minimapIcon = {} -- LibDBIcon keeps the button's place here (minimapPos)
	end
	g.minimapIcon.hide = not on
	local name = root.ID.addon
	if not (icon.IsRegistered and icon:IsRegistered(name)) then
		if not on then
			return true -- never shown, nothing to hide
		end
		icon:Register(name, obj, g.minimapIcon)
	end
	if on then
		icon:Show(name)
	else
		icon:Hide(name)
	end
	return true
end

-- At login, after the features: the launcher and, if wanted, the button.
function root.StartLaunchers()
	root.MakeLauncher()
	root.UpdateMinimapButton(false)
end
