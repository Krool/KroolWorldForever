-- Transmog Light: a small light in the Character panel that says whether transmog is on for this
-- character (owner, 2026-12-11: "a transmog on/off indicator light ... somewhere not annoying in the
-- character panel", so you know to go turn it off).
--
-- Forever's transmog is per character: Classic Mode starts a character with it off, and a
-- Transmogrifier's dialog turns it on or off (GossipNpcOption TransmogOptOut). An addon can choose
-- a dialog option only while that dialog is open, so the light only tells; it never switches.
-- C_TransmogOutfitInfo.IsTransmogEnabled() reads the switch: Blizzard's forever spellbook shows the
-- outfit spells only while it is true, and the owner's /dump on a character with transmog on said
-- true (2026-12-11). Each character's last reading is kept, so the tooltip and the slash command
-- name the others that still have it on. docs/features/transmog.md.

local _, root = ...
local ns = root.Feature("transmog")

-- The map's Transmogrifier icon: in the forever client's atlas list (Ketho/BlizzardInterfaceResources
-- forever, AtlasInfo.lua), and Map Icons draws it for transmogrifiers (MapIcons/Kinds.lua).
ns.ATLAS = "poi-transmogrifier"
ns.SIZE = 20
ns.OFF_ALPHA = 0.45

local GREY, GOLD = "|cffaaaaaa", "|cffffd100"

local function Secret(v)
	return issecretvalue ~= nil and issecretvalue(v) and true or false
end

-- A yes or no from C_TransmogOutfitInfo, or nil when the client cannot say (no such call, an
-- error, a secret value).
local function Ask(name)
	local api = C_TransmogOutfitInfo
	if type(api) ~= "table" or type(api[name]) ~= "function" then
		return nil
	end
	local ok, v = pcall(api[name])
	if not ok or Secret(v) or type(v) ~= "boolean" then
		return nil
	end
	return v
end

-- true when transmog is on for this character, false when off, nil when the client cannot say.
function ns.Read()
	return Ask("IsTransmogEnabled")
end

-- true when the character shows its equipped gear rather than an outfit.
function ns.ShowingGear()
	return Ask("IsEquippedGearOutfitDisplayed")
end

local function Now()
	if type(time) ~= "function" then
		return nil
	end
	local ok, t = pcall(time)
	return ok and not Secret(t) and type(t) == "number" and t or nil
end

local function Chars()
	if type(ns.db.chars) ~= "table" then
		ns.db.chars = {}
	end
	return ns.db.chars
end

-- The roster's key (Core/Characters.lua), or nil when the client does not say who this is.
local function MyKey()
	local key = root.CharKey()
	return key:sub(1, 2) ~= "?-" and key or nil
end

-- ---------------------------------------------------------------- the light

local light

-- Lit when on, grey and dim when off (or hidden, by the option), hidden when the client cannot say.
function ns.Paint(on)
	if not light then
		return
	end
	if not ns.enabled or on == nil or (on == false and not ns.db.whenOff) then
		light:Hide()
		return
	end
	light.icon:SetDesaturated(not on)
	light.icon:SetAlpha(on and 1 or ns.OFF_ALPHA)
	light.on = on
	light:Show()
end

-- Reads the switch, keeps the reading for this character and paints the light. Returns it.
function ns.Refresh()
	local on = ns.Read()
	local key = MyKey()
	if on ~= nil and key then
		Chars()[key] = { on = on, at = Now() }
	end
	ns.Paint(on)
	return on
end

-- The other tracked characters whose last reading was on (or off), sorted.
function ns.Others(want)
	local mine, out = MyKey(), {}
	for key, rec in pairs(Chars()) do
		if key ~= mine and root.Tracked(key) and type(rec) == "table" and rec.on == want then
			out[#out + 1] = key
		end
	end
	table.sort(out)
	return out
end

-- Map Icons' command that names the nearest Transmogrifier, when Map Icons is here and on.
local function NearestHint()
	local M = root.features.mapicons
	local slash = M and M.enabled and type(M.slash) == "table" and M.slash[1]
	return slash and (slash .. " transmog names the nearest one.") or nil
end

function ns.ShowTip(owner)
	if type(GameTooltip) ~= "table" then
		return
	end
	local on = ns.Refresh()
	GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
	if on then
		GameTooltip:AddLine("Transmog: On", 1, 0.82, 0)
		GameTooltip:AddLine("This character shows transmog appearances.", 1, 1, 1, true)
		local gear = ns.ShowingGear()
		if gear == true then
			GameTooltip:AddLine("Right now it shows your equipped gear.", 0.67, 0.67, 0.67, true)
		elseif gear == false then
			GameTooltip:AddLine("Right now it shows an outfit.", 0.67, 0.67, 0.67, true)
		end
	else
		GameTooltip:AddLine("Transmog: Off", 0.67, 0.67, 0.67)
		GameTooltip:AddLine("This character does not use transmog.", 1, 1, 1, true)
	end
	GameTooltip:AddLine("Talk to a Transmogrifier to turn it on or off.", 0.67, 0.67, 0.67, true)
	local hint = NearestHint()
	if hint then
		GameTooltip:AddLine(hint, 0.67, 0.67, 0.67, true)
	end
	local others = ns.Others(true)
	if #others > 0 then
		GameTooltip:AddLine("Also on for: " .. table.concat(others, ", "), 1, 0.82, 0, true)
	end
	GameTooltip:Show()
end

-- Beside the head slot, in the model's top-left corner: clear of the slots, the level line and the
-- model's own controls (Blizzard_UIPanels_Game/Camelot/PaperDollFrame.xml, forever branch).
local function Anchor(f)
	f:ClearAllPoints()
	local head = _G.CharacterHeadSlot
	if type(head) == "table" then
		f:SetPoint("TOPLEFT", head, "TOPRIGHT", 6, -2)
	else
		f:SetPoint("TOPLEFT", PaperDollFrame, "TOPLEFT", 72, -62)
	end
end

local function Build()
	if light or type(PaperDollFrame) ~= "table" or type(CreateFrame) ~= "function" then
		return light
	end
	local f = CreateFrame("Button", nil, PaperDollFrame)
	f:SetSize(ns.SIZE, ns.SIZE)
	f:SetFrameLevel(110) -- above the item slots' frame (100)
	local icon = f:CreateTexture(nil, "ARTWORK")
	icon:SetAllPoints()
	icon:SetAtlas(ns.ATLAS)
	f.icon = icon
	f:SetScript("OnEnter", function(self)
		root.TryQuiet(ns, "tooltip", ns.ShowTip, self)
	end)
	f:SetScript("OnLeave", function()
		if type(GameTooltip) == "table" then
			GameTooltip:Hide()
		end
	end)
	Anchor(f)
	f:Hide()
	light = f
	ns.light = f
	-- A hook cannot be removed: it checks ns.enabled, and reads the switch each time the panel opens.
	if type(PaperDollFrame.HookScript) == "function" then
		PaperDollFrame:HookScript("OnShow", function()
			if ns.enabled then
				root.TryQuiet(ns, "panel", ns.Refresh)
			end
		end)
	end
	return f
end

-- ---------------------------------------------------------------- feature

ns.title = "Transmog Light"
ns.description = "A small light in the Character panel, beside your head slot, says whether transmog is on for "
	.. "this character: lit when it is on, grey when it is off. Hover it for which, and for your other characters "
	.. "that still have it on. Forever sets transmog per character at a Transmogrifier, so the light only tells; "
	.. "it never turns transmog on or off."
ns.icon = "Interface\\Icons\\INV_Shirt_White_01"
ns.blurb = "Shows if transmog is on for a character"
ns.options = {
	{
		key = "whenOff",
		type = "toggle",
		label = "Show When Off",
		tooltip = "Show the light, grey, when transmog is off too. Turn this off to see the light only while "
			.. "transmog is on.",
		default = true,
	},
}
ns.slash = { "/kwtmog", "/transmoglight" }

function ns.HubStatus()
	local on = ns.Read()
	local text = on == true and "On for this character" or on == false and "Off for this character" or "Cannot tell here"
	local others = #ns.Others(true)
	if others > 0 then
		text = text .. ("; on for %d other%s"):format(others, others == 1 and "" or "s")
	end
	return text
end

function ns.OnSlash(msg)
	msg = strtrim(msg or ""):lower()
	if msg == "options" or msg == "config" then
		root.OpenSettings(ns)
		return
	end
	if msg == "help" then
		ns:Print(ns.slash[1] .. " - whether transmog is on for this character and your others; " .. ns.slash[1] .. " options.")
		return
	end
	local on = ns.Refresh()
	if on == nil then
		ns:Print("the game does not say here whether transmog is on.")
	else
		ns:Print("transmog is " .. (on and (GOLD .. "on|r") or (GREY .. "off|r")) .. " for this character.")
	end
	local onList, offList = ns.Others(true), ns.Others(false)
	if #onList > 0 then
		print("  On for: " .. table.concat(onList, ", "))
	end
	if #offList > 0 then
		print("  " .. GREY .. "Off for: " .. table.concat(offList, ", ") .. "|r")
	end
	local hint = NearestHint()
	if on and hint then
		print("  " .. GREY .. hint .. "|r")
	end
end

local function Refresh()
	ns.Refresh()
end
ns:RegisterEvent("PLAYER_ENTERING_WORLD", function()
	Build()
	Refresh()
end)
ns:RegisterEvent("GOSSIP_CLOSED", Refresh) -- after a Transmogrifier's dialog, where it is switched
ns:RegisterEvent("TRANSMOG_DISPLAYED_OUTFIT_CHANGED", Refresh)

function ns.OnEnable()
	Build()
	ns.Refresh()
end

function ns.OnDisable()
	if light then
		light:Hide()
	end
end

function ns.OnOptionChanged()
	ns.Paint(ns.Read())
end

function ns.OnLoad()
	Chars()
	if not ns.forgetHooked then
		ns.forgetHooked = true -- OnLoad can run again (tests); one listener is enough
		root.OnForgetChar(function(key)
			Chars()[key] = nil
		end)
	end
end
