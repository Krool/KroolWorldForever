-- Transmog Light: a small light in the Character panel that says whether transmog is on for this
-- character (owner, 2026-12-11: "a transmog on/off indicator light ... somewhere not annoying in the
-- character panel", so you know to go turn it off).
--
-- Forever's transmog is per character: a Transmogrifier's dialog offers to turn it on (when it is
-- off) or off (when it is on). No call reads that switch: C_TransmogOutfitInfo.IsTransmogEnabled()
-- answered true on the owner's shaman while the Transmogrifier offered to enable it (2026-12-11), so
-- it says the system is there, not that this character uses it. What the dialog offers is the
-- truth, so the light remembers it per character: it watches the dialog and the option the player
-- picks, and never picks one itself. docs/features/transmog.md.

local _, root = ...
local ns = root.Feature("transmog")

-- The map's Transmogrifier icon: in the forever client's atlas list (Ketho/BlizzardInterfaceResources
-- forever, AtlasInfo.lua), and Map Icons draws it for transmogrifiers (MapIcons/Kinds.lua).
ns.ATLAS = "poi-transmogrifier"
ns.SIZE = 20
ns.OFF_ALPHA = 0.45
ns.UNKNOWN_ALPHA = 0.3

-- The Transmogrifier's two switch options, by gossip option id. Forever's GossipNPCOption table
-- (wago.tools, build 1.60.1.71309) gives GossipNpcOption 68 TransmogOptIn and 69 TransmogOptOut,
-- two menus each. A new build can add ids: rerun that lookup (docs/features/transmog.md).
ns.OPT_IN = { [141439] = true, [141520] = true } -- "I'd like to enable transmogrification."
ns.OPT_OUT = { [141440] = true, [141521] = true }

local GREY, GOLD = "|cffaaaaaa", "|cffffd100"

local function Secret(v)
	return issecretvalue ~= nil and issecretvalue(v) and true or false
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

-- A record the dialog confirmed (the readings before 2026-12-11 came from IsTransmogEnabled).
local function Known(rec)
	return type(rec) == "table" and rec.src == "npc" and type(rec.on) == "boolean"
end

-- ---------------------------------------------------------------- the dialog

-- The open gossip dialog's options, or an empty list.
local function Options()
	local api = C_GossipInfo
	if type(api) ~= "table" or type(api.GetOptions) ~= "function" then
		return {}
	end
	local ok, opts = pcall(api.GetOptions)
	if not ok or Secret(opts) or type(opts) ~= "table" then
		return {}
	end
	return opts
end

-- What one option id says: true for "turn it off" (so it is on), false for "turn it on", else nil.
local function Says(id)
	if id == nil or Secret(id) or type(id) ~= "number" then
		return nil
	end
	if ns.OPT_IN[id] then
		return false
	end
	if ns.OPT_OUT[id] then
		return true
	end
	return nil
end

-- What the open dialog offers: true (transmog is on), false (off), nil (not a Transmogrifier).
function ns.FromDialog()
	for _, o in ipairs(Options()) do
		if type(o) == "table" then
			local said = Says(o.gossipOptionID)
			if said ~= nil then
				return said
			end
		end
	end
	return nil
end

local function Save(on)
	local key = MyKey()
	if key and on ~= nil then
		Chars()[key] = { on = on, at = Now(), src = "npc" }
	end
end

-- This character's state, as a Transmogrifier last showed it: true, false, or nil (not seen yet),
-- and when. IsTransmogEnabled() false (the system off) counts as off.
function ns.State()
	local api = C_TransmogOutfitInfo
	if type(api) == "table" and type(api.IsTransmogEnabled) == "function" then
		local ok, v = pcall(api.IsTransmogEnabled)
		if ok and not Secret(v) and v == false then
			return false
		end
	end
	local key = MyKey()
	local rec = key and Chars()[key]
	if Known(rec) then
		return rec.on, rec.at
	end
	return nil
end

-- The switch the player picked in the dialog, kept until the dialog closes. A confirm box drops it:
-- its Accept picks the option again.
local pending
-- The shown dialog's option ids by their index, for a pick by index after the options are gone.
local shown = {}

local function Picked(id)
	if not ns.enabled then
		return
	end
	local said = Says(id)
	if said ~= nil then
		pending = not said -- "turn it on" leaves it on
	end
end

local function IndexOf(o)
	local i = type(o) == "table" and o.orderIndex
	return i ~= nil and not Secret(i) and type(i) == "number" and i or nil
end

local function PickedIndex(index)
	if not ns.enabled or index == nil or Secret(index) then
		return
	end
	if shown[index] then
		return Picked(shown[index])
	end
	for _, o in ipairs(Options()) do
		if IndexOf(o) == index then
			return Picked(o.gossipOptionID)
		end
	end
end

-- ---------------------------------------------------------------- the light

local light

-- Lit when on, grey and dim when off (or hidden, by the option), faint with a "?" when no
-- Transmogrifier has said yet.
function ns.Paint(on)
	if not light then
		return
	end
	if not ns.enabled or (on == false and not ns.db.whenOff) then
		light:Hide()
		return
	end
	light.icon:SetDesaturated(on ~= true)
	light.icon:SetAlpha(on == true and 1 or on == false and ns.OFF_ALPHA or ns.UNKNOWN_ALPHA)
	if type(light.mark) == "table" then
		if on == nil then
			light.mark:Show()
		else
			light.mark:Hide()
		end
	end
	light.on = on
	light:Show()
end

function ns.Refresh()
	local on, at = ns.State()
	ns.Paint(on)
	return on, at
end

-- The other tracked characters a Transmogrifier last showed on (or off), sorted.
function ns.Others(want)
	local mine, out = MyKey(), {}
	for key, rec in pairs(Chars()) do
		if key ~= mine and root.Tracked(key) and Known(rec) and rec.on == want then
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

local function Ago(at)
	local now = Now()
	if not at or not now or now < at then
		return nil
	end
	local days = math.floor((now - at) / 86400)
	return days < 1 and "today" or days == 1 and "yesterday" or (days .. " days ago")
end

function ns.ShowTip(owner)
	if type(GameTooltip) ~= "table" then
		return
	end
	local on, at = ns.State()
	GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
	if on == true then
		GameTooltip:AddLine("Transmog: On", 1, 0.82, 0)
		GameTooltip:AddLine("This character shows transmog appearances.", 1, 1, 1, true)
	elseif on == false then
		GameTooltip:AddLine("Transmog: Off", 0.67, 0.67, 0.67)
		GameTooltip:AddLine("This character does not use transmog.", 1, 1, 1, true)
	else
		GameTooltip:AddLine("Transmog: Not Known Yet", 0.67, 0.67, 0.67)
		GameTooltip:AddLine("Talk to any Transmogrifier once: the light remembers what it offers.", 1, 1, 1, true)
	end
	local when = Ago(at)
	if when then
		GameTooltip:AddLine("A Transmogrifier showed this " .. when .. ".", 0.67, 0.67, 0.67, true)
	end
	if on ~= nil then
		GameTooltip:AddLine("Talk to a Transmogrifier to turn it on or off.", 0.67, 0.67, 0.67, true)
	end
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
	local mark = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	if type(mark) == "table" then
		mark:SetPoint("CENTER", f, "CENTER", 0, 0)
		mark:SetText("?")
		mark:Hide()
		f.mark = mark
	end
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
	-- A hook cannot be removed: it checks ns.enabled, and repaints each time the panel opens.
	if type(PaperDollFrame.HookScript) == "function" then
		PaperDollFrame:HookScript("OnShow", function()
			if ns.enabled then
				root.TryQuiet(ns, "panel", ns.Refresh)
			end
		end)
	end
	return f
end

-- Watches the options the player picks (Blizzard's dialog picks by index; its confirm box by id).
-- Hooks cannot be removed: set once, each checks ns.enabled.
local function HookPicks()
	if ns.picksHooked or type(hooksecurefunc) ~= "function" or type(C_GossipInfo) ~= "table" then
		return
	end
	ns.picksHooked = true
	if type(C_GossipInfo.SelectOption) == "function" then
		hooksecurefunc(C_GossipInfo, "SelectOption", function(id)
			root.TryQuiet(ns, "pick", Picked, id)
		end)
	end
	if type(C_GossipInfo.SelectOptionByIndex) == "function" then
		hooksecurefunc(C_GossipInfo, "SelectOptionByIndex", function(index)
			root.TryQuiet(ns, "pick", PickedIndex, index)
		end)
	end
end

-- ---------------------------------------------------------------- feature

ns.title = "Transmog Light"
ns.description = "A small light in the Character panel, beside your head slot, says whether transmog is on for "
	.. "this character: lit when it is on, grey when it is off. The game only shows that at a Transmogrifier, so "
	.. "the light learns it from what a Transmogrifier offers you, and remembers it for each character. Hover it "
	.. "for which, and for your other characters that still have it on. It never turns transmog on or off."
ns.icon = "Interface\\Icons\\INV_Shirt_White_01"
ns.blurb = "Shows if transmog is on for a character"
ns.options = {
	{
		key = "whenOff",
		type = "toggle",
		label = "Show When Off",
		tooltip = "Show the light, grey, when transmog is off too. Turn this off to see the light only while "
			.. "transmog is on (or not known yet).",
		default = true,
	},
}
ns.slash = { "/kwtmog", "/transmoglight" }

function ns.HubStatus()
	local on = ns.State()
	local text = on == true and "On for this character" or on == false and "Off for this character"
		or "Not known yet: visit a Transmogrifier"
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
	local on, at = ns.Refresh()
	if on == nil then
		ns:Print("not known yet for this character: talk to any Transmogrifier once and the light remembers.")
	else
		local when = Ago(at)
		ns:Print("transmog is " .. (on and (GOLD .. "on|r") or (GREY .. "off|r")) .. " for this character"
			.. (when and (" (a Transmogrifier showed this " .. when .. ")") or "") .. ".")
	end
	local onList, offList = ns.Others(true), ns.Others(false)
	if #onList > 0 then
		print("  On for: " .. table.concat(onList, ", "))
	end
	if #offList > 0 then
		print("  " .. GREY .. "Off for: " .. table.concat(offList, ", ") .. "|r")
	end
	local hint = NearestHint()
	if on ~= false and hint then
		print("  " .. GREY .. hint .. "|r")
	end
end

-- A Transmogrifier's dialog opened or changed: what it offers is the truth.
local function DialogShown()
	shown = {}
	for _, o in ipairs(Options()) do
		local i = IndexOf(o)
		if i and Says(o.gossipOptionID) ~= nil then
			shown[i] = o.gossipOptionID
		end
	end
	local on = ns.FromDialog()
	if on ~= nil then
		pending = nil
		Save(on)
		ns.Refresh()
	end
end

ns:RegisterEvent("PLAYER_ENTERING_WORLD", function()
	Build()
	ns.Refresh()
end)
ns:RegisterEvent("GOSSIP_SHOW", DialogShown)
ns:RegisterEvent("GOSSIP_OPTIONS_REFRESHED", DialogShown)
ns:RegisterEvent("GOSSIP_CONFIRM", function()
	pending = nil
end)
ns:RegisterEvent("GOSSIP_CLOSED", function()
	if pending ~= nil then
		Save(pending)
		pending = nil
	end
	shown = {}
	ns.Refresh()
end)
ns:RegisterEvent("TRANSMOG_DISPLAYED_OUTFIT_CHANGED", function()
	ns.Refresh()
end)

function ns.OnEnable()
	Build()
	HookPicks()
	ns.Refresh()
end

function ns.OnDisable()
	pending, shown = nil, {}
	if light then
		light:Hide()
	end
end

function ns.OnOptionChanged()
	ns.Paint(ns.State())
end

function ns.OnLoad()
	-- Readings saved before 2026-12-11 came from IsTransmogEnabled(), which said true either way.
	for key, rec in pairs(Chars()) do
		if not Known(rec) then
			Chars()[key] = nil
		end
	end
	if not ns.forgetHooked then
		ns.forgetHooked = true -- OnLoad can run again (tests); one listener is enough
		root.OnForgetChar(function(key)
			Chars()[key] = nil
		end)
	end
end
