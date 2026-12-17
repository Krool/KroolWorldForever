-- General settings, for every feature at once (0.50.0): the key that shows the lines features add to
-- tooltips, quiet chat, window sounds, window scale and lock, and the minimap button. Kept in
-- <saved table>.general (account-wide), not in a feature's slice, so Setups never copies them. The
-- bundle shows them on its top settings page; a standalone at the end of its one page, under
-- "General" (Settings.lua).
--
-- The launchers (the broker launcher and the minimap buttons) are Core/Launchers.lua's.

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
		tooltip = "A button on the minimap's edge: click to open, right-click for the settings, drag it around the edge to "
			.. "move it. It follows square minimaps too. With LibDBIcon loaded (Questie, BugSack and many other addons "
			.. "bring it), minimap addons and button bars can gather it like any other.",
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
		root.UpdateLaunchers(true)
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
