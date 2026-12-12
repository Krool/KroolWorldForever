-- Transmog Light's client: the Quest Trash stubs (frames, settings, the whole bundle loads) plus
-- the Character panel's frames and C_TransmogOutfitInfo.

__include("questtrash/stubs.lua")

function UnitFullName()
	return "Stone-God", "" -- Forever names are first and last; the realm is blank since 71037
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

-- Blizzard's Character panel (Blizzard_UIPanels_Game/Camelot/PaperDollFrame.xml).
CreateFrame("Frame", "PaperDollFrame")
CreateFrame("Button", "CharacterHeadSlot")

-- The switch a Transmogrifier turns: on, off, or a secret the client will not show.
Transmog = { on = true, gear = false, secret = false }
C_TransmogOutfitInfo = {
	IsTransmogEnabled = function()
		if Transmog.secret then
			return Secret(true)
		end
		return Transmog.on
	end,
	IsEquippedGearOutfitDisplayed = function()
		return Transmog.gear
	end,
}
