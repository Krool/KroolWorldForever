-- Transmog Light's client: the Quest Trash stubs (frames, settings, the whole bundle loads) plus
-- the Character panel's frames, a Transmogrifier's gossip dialog and C_TransmogOutfitInfo.

__include("questtrash/stubs.lua")

function UnitFullName()
	return "Stone-God", "" -- Forever names are first and last; the realm is blank since 71037
end

Clock = 1796000000
function time()
	return Clock
end

-- The shared widget ignores these calls; here they record what the light shows.
local meta = getmetatable(UIParent)
local base = meta.__index
local Extra = {}
meta.__index = function(t, k)
	return Extra[k] or base(t, k)
end
function Extra:SetDesaturated(v)
	self.desaturated = v and true or false
end
function Extra:SetAlpha(a)
	self.alpha = a
end
function Extra:SetPoint(point, rel, relPoint, x, y)
	self.point = { point, rel, relPoint, x, y }
end
function Extra:HookScript(which, fn)
	self.hooks = rawget(self, "hooks") or {}
	self.hooks[#self.hooks + 1] = { which, fn }
end

-- Runs a frame's hooks on a script, as the client does after the frame's own script.
function RunHooks(frame, which)
	for _, h in ipairs(rawget(frame, "hooks") or {}) do
		if h[1] == which then
			h[2](frame)
		end
	end
end

-- hooksecurefunc(table, name, fn): fn runs after the original, with its arguments.
HookCount = {}
function hooksecurefunc(tbl, name, fn)
	local orig = tbl[name]
	HookCount[name] = (HookCount[name] or 0) + 1
	tbl[name] = function(...)
		local r = { orig(...) }
		fn(...)
		return table.unpack(r)
	end
end

-- Blizzard's Character panel (Blizzard_UIPanels_Game/Camelot/PaperDollFrame.xml).
CreateFrame("Frame", "PaperDollFrame")
CreateFrame("Button", "CharacterHeadSlot")

-- The system switch: true on the owner's shaman even with transmog off (2026-12-11).
Transmog = { enabled = true, secret = false }
C_TransmogOutfitInfo = {
	IsTransmogEnabled = function()
		if Transmog.secret then
			return Secret(true)
		end
		return Transmog.enabled
	end,
}

-- A gossip dialog: Gossip.options is what GetOptions returns; Gossip.picked records the picks.
Gossip = { options = {}, picked = {} }
C_GossipInfo = {
	GetOptions = function()
		return Gossip.options
	end,
	SelectOption = function(id, text, confirmed)
		Gossip.picked[#Gossip.picked + 1] = id
	end,
	SelectOptionByIndex = function(index)
		Gossip.picked[#Gossip.picked + 1] = "#" .. tostring(index)
	end,
}

-- A Transmogrifier's dialog (Fyrenz Vishonar's, as the owner saw it): change appearance, then the
-- switch. offers "on" (the opt-in option: transmog is off) or "off" (opt-out: it is on).
function Transmogrifier(offers, menu)
	local optIn, optOut = 141520, 141521
	if menu == 2 then
		optIn, optOut = 141439, 141440
	end
	Gossip.options = {
		{ gossipOptionID = 141522, name = "I'd like to change the appearance of my equipment.", orderIndex = 0, flags = 0, icon = 1 },
		{
			gossipOptionID = offers == "on" and optIn or optOut,
			name = offers == "on" and "I'd like to enable transmogrification." or "I'd like to disable transmogrification.",
			orderIndex = 1,
			flags = 0,
			icon = 1,
		},
	}
end
