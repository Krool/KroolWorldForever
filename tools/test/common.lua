-- Loaded before every suite's stubs.lua: what all the stub clients share.

-- The client's language: a test sets TestLocale to try another ("deDE").
TestLocale = "enUS"
function GetLocale()
	return TestLocale
end

-- Secret values. In the client a secret errors when addon code compares it, does math on it,
-- indexes it or calls it; the one safe thing is issecretvalue(v). Secret() errors the same way
-- wherever Lua lets a value object: an index, an assignment into it, a call, arithmetic,
-- concatenation, ordering, and equality against another table.
--
-- What Lua cannot trap, so the suites cannot see it: a truth test (`if v`, `v and x`), equality
-- against a number, string or nil, and use as a table key. Those error in the client too. The
-- rule in feature code stays: issecretvalue first, then anything else.
local secrets = setmetatable({}, { __mode = "k" })
local function Deny(what)
	return function()
		error("a secret value was " .. what .. " (check issecretvalue first)", 2)
	end
end
local SecretMeta = {
	__index = Deny("indexed"),
	__newindex = Deny("written to"),
	__call = Deny("called"),
	__eq = Deny("compared"),
	__lt = Deny("compared"),
	__le = Deny("compared"),
	__concat = Deny("concatenated"),
	__len = Deny("measured"),
	__unm = Deny("used in math"),
	__add = Deny("used in math"),
	__sub = Deny("used in math"),
	__mul = Deny("used in math"),
	__div = Deny("used in math"),
	__mod = Deny("used in math"),
	__pow = Deny("used in math"),
	__tostring = function()
		return "<secret>"
	end,
}
function Secret()
	local s = setmetatable({}, SecretMeta)
	secrets[s] = true
	return s
end
function issecretvalue(v)
	return type(v) == "table" and secrets[v] == true
end

-- A window's Opacity slider (Core/Widgets.lua, UI.OpacitySlider): there, labeled, and a drag keeps
-- the value for that window by its name. Call after the window is built; `check` is the suite's.
function CheckOpacitySlider(check, frame, what)
	local sl = frame.opacity
	check(what .. ": an Opacity slider", type(sl), "table")
	check(what .. ": labeled", type(frame.opacityText) == "table" and frame.opacityText.text, "Opacity")
	if type(sl) ~= "table" or type(sl.scripts) ~= "table" or type(sl.scripts.OnValueChanged) ~= "function" then
		return
	end
	local sv = _G[__ns.ID.db]
	sl.scripts.OnValueChanged(sl, 60)
	check(what .. ": a drag keeps the opacity for this window", (sv.opacity or {})[frame:GetName()], 60)
	sl.scripts.OnValueChanged(sl, 100)
	check(what .. ": solid keeps nothing", (sv.opacity or {})[frame:GetName()], nil)
end
