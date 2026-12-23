-- Shared window pieces for the hub and feature windows (root.UI). Same templates and art as the
-- Setups window: ButtonFrameTemplate, InsetFrameTemplate, UIPanelButtonTemplate,
-- UICheckButtonTemplate and UIPanelScrollFrameTemplate, all used by Blizzard's own UI on the
-- forever branch (build 70790). Nothing here runs at file scope; windows build on first open.
--
-- Polish lives here so every window gets it: an open animation and the open/close sounds Blizzard's
-- panels use, a click sound on buttons, an on/off sound on check buttons, pressed icons, list
-- highlights, a toast for "done", and small flash, pulse and pop effects. Every animation is an
-- AnimationGroup (no OnUpdate scripts, no timers), and every effect quietly does nothing where the
-- client (or a test stub) has no animation support.

local _, root = ...

local UI = {}
root.UI = UI

UI.ADDON_ICON = "Interface\\Icons\\INV_Misc_Bag_10"
UI.GEAR_ICON = "Interface\\Icons\\INV_Misc_Gear_01"
UI.WARN_ICON = "Interface\\DialogFrame\\UI-Dialog-Icon-AlertNew" -- Blizzard_UIPanels_Game PVPFrame.xml

-- Atlases. Each is in the forever client's atlas list (Ketho/BlizzardInterfaceResources forever,
-- AtlasInfo.lua) and used by Blizzard's own forever UI where noted.
UI.ATLAS = {
	hoverRow = "Options_List_Hover", -- Blizzard_Settings_Shared/Blizzard_CategoryList.lua
	hoverCard = "PetList-ButtonHighlight", -- Blizzard_Collections/Classic/Blizzard_MountCollection.xml
	selected = "PetList-ButtonSelect", -- same file, the selected mount
	divider = "Options_HorizontalDivider", -- Blizzard_HousingHouseSettings.xml
	ok = "common-icon-checkmark", -- Blizzard_UIPanels_Game/Mainline/DressUpFrames.lua
	fail = "groupfinder-icon-redx", -- already on the Setups window since 0.5.0
	glow = "GarrLanding-CircleGlow", -- Blizzard_Minimap/Mainline/Minimap.xml, a looping glow
	search = "common-search-magnifyingglass", -- Blizzard_SharedXML InputBoxTemplates.xml
}

-- -------------------------------------------------------------------- basics

-- Wraps a script handler so an error prints a line (once) and is logged instead of reaching the
-- client. F: the feature it belongs to (optional).
-- A click answers the player, so its chat lines print in quiet chat too (root.Answer).
function UI.Safe(fn, F)
	return function(...)
		root.Answer(F, "window", fn, ...)
	end
end

function UI.Text(parent, font, justify)
	local fs = parent:CreateFontString(nil, "OVERLAY", font)
	fs:SetJustifyH(justify or "LEFT")
	return fs
end

-- An Interface\Icons file with its border trimmed.
function UI.SetIcon(tex, file)
	tex:SetTexture(file)
	tex:SetTexCoord(0.08, 0.92, 0.08, 0.92)
end

-- Inline art for chat and tooltip text: "|T...|t" for a file or file id, "|A...|a" for an atlas.
-- size 0 follows the font. An Interface\Icons file has its border trimmed; raw = true shows any
-- other texture (a raid marker) whole. Returns "" for nothing. For chat, tooltips and still windows only: on a frame
-- that slides (a Translation: a card, a toast) it sat out of line with its words at every size, so give the icon a
-- texture of its own there (Supplies Check's card, 0.69.0).
function UI.InlineIcon(file, size, raw)
	if file == nil or file == "" then
		return ""
	end
	size = size or 0
	if raw then
		return ("|T%s:%d:%d|t"):format(tostring(file), size, size)
	end
	return ("|T%s:%d:%d:0:0:64:64:5:59:5:59|t"):format(tostring(file), size, size)
end

function UI.InlineAtlas(atlas, size)
	size = size or 14
	return ("|A:%s:%d:%d|a"):format(atlas, size, size)
end

-- An item's icon as inline text ("" when the client cannot say yet).
function UI.ItemIcon(id, size)
	if not (C_Item and C_Item.GetItemIconByID) or not id then
		return ""
	end
	local ok, file = pcall(C_Item.GetItemIconByID, id)
	if ok and file ~= nil and (type(file) == "number" or type(file) == "string") then
		return UI.InlineIcon(file, size) .. " "
	end
	return ""
end

-- -------------------------------------------------------------------- sound

-- Blizzard's panel sounds (SoundKitConstants.lua on the forever branch); the number is the fallback.
local SOUNDS = {
	open = { "IG_CHARACTER_INFO_OPEN", 839 },
	close = { "IG_CHARACTER_INFO_CLOSE", 840 },
	click = { "IG_MAINMENU_OPTION", 852 },
	on = { "IG_MAINMENU_OPTION_CHECKBOX_ON", 856 },
	off = { "IG_MAINMENU_OPTION_CHECKBOX_OFF", 857 },
	chime = { "UI_BNET_TOAST", 18019 }, -- a friend coming online: a soft two-note chime
	page = { "IG_QUEST_LIST_OPEN", 875 }, -- the quest log opening: a page turn
}

-- The window sounds the General page's Window Sounds switch turns off (the chime is an alert's).
local WINDOW_SOUND = { open = true, close = true, click = true, on = true, off = true, page = true }

function UI.Sound(kind)
	local s = SOUNDS[kind]
	if not s or type(PlaySound) ~= "function" then
		return
	end
	if WINDOW_SOUND[kind] and root.General and root.General("sounds") == false then
		return
	end
	local id = (type(SOUNDKIT) == "table" and SOUNDKIT[s[1]]) or s[2]
	pcall(PlaySound, id)
end

-- -------------------------------------------------------------------- animation

-- What the kit keeps per region (its animations, its toast), outside the region itself: nothing is
-- written onto Blizzard's frames, and an unknown field never reads as something it is not.
local state = setmetatable({}, { __mode = "k" })
local function State(region)
	local s = state[region]
	if not s then
		s = {}
		state[region] = s
	end
	return s
end

-- An AnimationGroup on `region` (frame or texture), or nil where there is no animation support.
local function Group(region)
	if not region or type(region.CreateAnimationGroup) ~= "function" then
		return nil
	end
	local ok, ag = pcall(region.CreateAnimationGroup, region)
	if ok and type(ag) == "table" and type(ag.CreateAnimation) == "function" then
		return ag
	end
	return nil
end

local function Anim(ag, kind, duration, order)
	local ok, a = pcall(ag.CreateAnimation, ag, kind)
	if not (ok and type(a) == "table") then
		return nil
	end
	a:SetDuration(duration)
	if order then
		a:SetOrder(order)
	end
	return a
end

local function Fade(ag, from, to, duration, order)
	local a = Anim(ag, "Alpha", duration, order)
	if a then
		a:SetFromAlpha(from)
		a:SetToAlpha(to)
	end
	return a
end

local function Play(ag)
	if ag then
		pcall(ag.Restart, ag)
	end
end

-- The region's animation group named `key`, built once by build(ag); false when there is none.
local function Cached(region, key, build)
	local s = State(region)
	local ag = s[key]
	if ag == nil then
		ag = Group(region) or false
		s[key] = ag
		if ag then
			build(ag, s)
		end
	end
	return ag or nil, s
end

-- Fades a window in while it grows from 96% to full size: the open animation. It fades up to the
-- window's opacity (UI.Opacity), not past it.
function UI.Intro(frame)
	return Cached(frame, "intro", function(ag, s)
		local fade = Fade(ag, 0, s.alpha or 1, 0.16)
		if fade then
			fade:SetSmoothing("OUT")
			s.fade = fade
		end
		local grow = Anim(ag, "Scale", 0.16)
		if grow then
			grow:SetScaleFrom(0.96, 0.96)
			grow:SetScaleTo(1, 1)
			grow:SetSmoothing("OUT")
		end
	end)
end

-- How see-through a window is: pct 100 is solid; never under 10. The open animation ends there too.
function UI.Opacity(frame, pct)
	pct = tonumber(pct) or 100
	local a = math.min(1, math.max(0.1, pct / 100))
	local _, s = UI.Intro(frame) -- its state, even where there is no animation
	s.alpha = a
	if s.fade then
		s.fade:SetToAlpha(a)
	end
	frame:SetAlpha(a)
end

-- Fades in after `delay` seconds: staggered rows and cards. The wait is part of the animation (held
-- at alpha 0), so the region's own alpha is never touched and a stopped animation leaves it visible.
function UI.FadeIn(region, delay)
	local ag, s = Cached(region, "fadeIn", function(g, s)
		s.wait = Fade(g, 0, 0, 0.01, 1)
		local a = Fade(g, 0, 1, 0.2, 2)
		if a then
			a:SetSmoothing("OUT")
		end
	end)
	if ag then
		if s.wait then
			s.wait:SetDuration(math.max(0.01, delay or 0))
		end
		Play(ag)
	end
end

-- A quick dip and return: draws the eye to something that just changed.
function UI.Flash(region)
	Play((Cached(region, "flash", function(ag)
		Fade(ag, 1, 0.3, 0.1, 1)
		Fade(ag, 0.3, 1, 0.3, 2)
	end)))
end

-- Grows from small to full size, overshooting a little: something that just appeared.
function UI.Pop(region)
	Play((Cached(region, "pop", function(ag)
		local up = Anim(ag, "Scale", 0.14, 1)
		if up then
			up:SetScaleFrom(0.5, 0.5)
			up:SetScaleTo(1.15, 1.15)
			up:SetSmoothing("OUT")
		end
		local down = Anim(ag, "Scale", 0.1, 2)
		if down then
			down:SetScaleFrom(1.15, 1.15)
			down:SetScaleTo(1, 1)
			down:SetSmoothing("IN")
		end
	end)))
end

-- A slow breathing glow between two alphas until stopped. Returns a control: :Start(), :Stop().
function UI.Pulse(region, low, high, period)
	local ag = Group(region)
	if ag then
		pcall(ag.SetLooping, ag, "BOUNCE")
		local a = Fade(ag, low or 0.25, high or 0.9, period or 0.8)
		if a then
			a:SetSmoothing("IN_OUT")
		end
	end
	local pulse = {}
	function pulse.Start()
		region:Show()
		if ag and not ag:IsPlaying() then
			pcall(ag.Play, ag)
		end
	end
	function pulse.Stop()
		if ag then
			pcall(ag.Stop, ag)
		end
		region:Hide()
	end
	return pulse
end

-- -------------------------------------------------------------------- controls

function UI.Button(parent, text, width, onClick, atlas)
	local b = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
	b:SetSize(width, 22)
	b:SetText(text)
	local handler = UI.Safe(onClick)
	b:SetScript("OnClick", function(...)
		UI.Sound("click")
		handler(...)
	end)
	b.kwfIcon = false
	if atlas then
		-- A small icon before the label.
		local icon = b:CreateTexture(nil, "ARTWORK")
		icon:SetSize(14, 14)
		icon:SetAtlas(atlas)
		local label = b:GetFontString()
		if label then
			label:ClearAllPoints()
			label:SetPoint("CENTER", 8, 0)
			icon:SetPoint("RIGHT", label, "LEFT", -4, 0)
		end
		b.kwfIcon = icon
	end
	return b
end

-- Pressed look for an icon: it sinks a pixel and darkens while the mouse button is down.
function UI.Press(button, icon)
	if type(button.HookScript) ~= "function" then
		return
	end
	button:HookScript("OnMouseDown", function(self)
		if self.IsEnabled and not self:IsEnabled() then
			return
		end
		icon:ClearAllPoints()
		icon:SetPoint("TOPLEFT", 1, -1)
		icon:SetPoint("BOTTOMRIGHT", -1, 1)
		icon:SetVertexColor(0.75, 0.75, 0.75)
	end)
	button:HookScript("OnMouseUp", function()
		icon:ClearAllPoints()
		icon:SetAllPoints()
		icon:SetVertexColor(1, 1, 1)
	end)
end

-- A bare icon that glows under the mouse and sinks when pressed.
-- iconFile: an Interface\Icons file (border trimmed) or another texture (raw = true).
function UI.IconButton(parent, size, file, onClick, raw)
	local b = CreateFrame("Button", nil, parent)
	b:SetSize(size, size)
	b.kwfIcon = b:CreateTexture(nil, "ARTWORK")
	b.kwfIcon:SetAllPoints()
	local glow = b:CreateTexture(nil, "HIGHLIGHT")
	glow:SetAllPoints()
	if raw then
		b.kwfIcon:SetTexture(file)
		glow:SetTexture(file)
	else
		UI.SetIcon(b.kwfIcon, file)
		UI.SetIcon(glow, file)
	end
	glow:SetBlendMode("ADD")
	glow:SetAlpha(0.5)
	local handler = UI.Safe(onClick)
	b:SetScript("OnClick", function(...)
		UI.Sound("click")
		handler(...)
	end)
	UI.Press(b, b.kwfIcon)
	return b
end

-- Enables or greys out a button, and its icon with it.
function UI.Enable(b, on)
	on = on and true or false
	b:SetEnabled(on)
	if b.kwfIcon then -- set by Button and IconButton; false when there is none
		b.kwfIcon:SetDesaturated(not on)
		b.kwfIcon:SetAlpha(on and 1 or 0.45)
	end
end

-- A UICheckButtonTemplate check box that makes Blizzard's on/off sound. onClick(self, checked).
function UI.Check(parent, size, onClick)
	local cb = CreateFrame("CheckButton", nil, parent, "UICheckButtonTemplate")
	cb:SetSize(size or 26, size or 26)
	local handler = UI.Safe(onClick)
	cb:SetScript("OnClick", function(self, ...)
		local on = self:GetChecked() and true or false
		UI.Sound(on and "on" or "off")
		handler(self, on, ...)
	end)
	return cb
end

-- A small horizontal slider: Blizzard's MinimalSliderTemplate (Blizzard_SharedXML/Shared/Slider in
-- the forever branch, the settings panel's). onChange(value) runs when the player drags it or turns
-- the mouse wheel over it (a step a notch), never on UI.SliderSet or UI.SliderRange.
function UI.Slider(parent, width, min, max, step, onChange)
	local sl = CreateFrame("Slider", nil, parent, "MinimalSliderTemplate")
	sl:SetWidth(width)
	sl:SetMinMaxValues(min, max)
	sl:SetValueStep(step)
	local handler = UI.Safe(onChange)
	sl:SetScript("OnValueChanged", function(self, value)
		if not State(self).quiet and type(value) == "number" then
			handler(value)
		end
	end)
	sl:EnableMouseWheel(true)
	sl:SetScript("OnMouseWheel", function(self, delta)
		local v = self:GetValue()
		if type(v) == "number" and type(delta) == "number" then
			self:SetValue(math.min(max, math.max(min, v + (delta > 0 and step or -step))))
		end
	end)
	return sl
end

-- Moves a UI.Slider without running its onChange (the value came from elsewhere).
function UI.SliderSet(sl, value)
	local s = State(sl)
	s.quiet = true
	pcall(sl.SetValue, sl, value)
	s.quiet = nil
end

-- Changes a UI.Slider's ends without running its onChange: the client moves a value the new ends leave
-- out, and that move is not the player's.
function UI.SliderRange(sl, min, max)
	local s = State(sl)
	s.quiet = true
	pcall(sl.SetMinMaxValues, sl, min, max)
	s.quiet = nil
end

-- The highlight for clickable rows: Blizzard's list hover ("row") or its larger list button
-- highlight ("card").
function UI.Hover(parent, style)
	local hl = parent:CreateTexture(nil, "HIGHLIGHT")
	hl:SetAllPoints()
	hl:SetAtlas(style == "card" and UI.ATLAS.hoverCard or UI.ATLAS.hoverRow)
	hl:SetAlpha(style == "card" and 0.6 or 0.8)
	return hl
end

-- The look of a selected row (hidden until shown).
function UI.Selected(parent)
	local sel = parent:CreateTexture(nil, "BACKGROUND")
	sel:SetAllPoints()
	sel:SetAtlas(UI.ATLAS.selected)
	sel:SetAlpha(0.8)
	sel:Hide()
	return sel
end

-- A thin divider line under a section header.
function UI.Divider(parent, width)
	local line = parent:CreateTexture(nil, "ARTWORK")
	line:SetAtlas(UI.ATLAS.divider)
	line:SetSize(width or 200, 1)
	line:SetAlpha(0.6)
	return line
end

-- fn(widget) returns the tooltip's title and its lines (or nothing for no tooltip).
function UI.Tip(widget, fn)
	widget:SetScript("OnEnter", function(self)
		local ok, title, lines = pcall(fn, self)
		if not ok or not title or not GameTooltip then
			return
		end
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:SetText(title, 1, 0.82, 0)
		for _, line in ipairs(lines or {}) do
			GameTooltip:AddLine(line, 1, 1, 1, true)
		end
		GameTooltip:Show()
	end)
	widget:SetScript("OnLeave", function()
		if GameTooltip then
			GameTooltip:Hide()
		end
	end)
	if widget.SetMotionScriptsWhileDisabled then
		widget:SetMotionScriptsWhileDisabled(true) -- a disabled button still says why
	end
end

-- -------------------------------------------------------------------- toast

local TOAST = {
	ok = { atlas = UI.ATLAS.ok, color = { 0.2, 1, 0.6 } },
	fail = { atlas = UI.ATLAS.fail, color = { 1, 0.4, 0.35 } },
	warn = { file = UI.WARN_ICON, color = { 1, 0.82, 0 } },
}

-- A short message that rises in at the bottom of a window and fades away by itself: "Saved",
-- "Applied". kind: "ok" (default), "warn" or "fail". One per window, reused.
function UI.Toast(parent, text, kind)
	local style = TOAST[kind or "ok"] or TOAST.ok
	local s = State(parent)
	local t = s.toast
	if not t then
		t = CreateFrame("Frame", nil, parent)
		t:SetSize(260, 30)
		t:SetPoint("BOTTOM", parent, "BOTTOM", s.toastX or 0, s.toastY or 34)
		if t.SetFrameLevel and parent.GetFrameLevel then
			local level = parent:GetFrameLevel()
			if type(level) == "number" then
				t:SetFrameLevel(level + 30)
			end
		end
		t.bg = t:CreateTexture(nil, "BACKGROUND")
		t.bg:SetAllPoints()
		t.bg:SetColorTexture(0.05, 0.05, 0.05, 0.9)
		t.edge = t:CreateTexture(nil, "BORDER")
		t.edge:SetPoint("TOPLEFT")
		t.edge:SetPoint("TOPRIGHT")
		t.edge:SetHeight(2)
		t.icon = t:CreateTexture(nil, "ARTWORK")
		t.icon:SetSize(16, 16)
		t.icon:SetPoint("LEFT", 10, 0)
		t.text = UI.Text(t, "GameFontHighlight")
		t.text:SetPoint("LEFT", t.icon, "RIGHT", 6, 0)
		t.text:SetWordWrap(false)
		local ag = Group(t)
		if ag then
			Fade(ag, 0, 1, 0.18, 1)
			local rise = Anim(ag, "Translation", 0.18, 1)
			if rise then
				rise:SetOffset(0, 8)
				rise:SetSmoothing("OUT")
			end
			Fade(ag, 1, 1, 1.8, 2) -- hold
			Fade(ag, 1, 0, 0.5, 3)
			ag:SetScript("OnFinished", function()
				t:Hide()
			end)
		end
		t.anim = ag or false
		s.toast = t
	end
	if style.atlas then
		t.icon:SetTexCoord(0, 1, 0, 1)
		t.icon:SetAtlas(style.atlas)
	else
		t.icon:SetTexture(style.file)
		t.icon:SetTexCoord(0, 1, 0, 1)
	end
	t.edge:SetColorTexture(style.color[1], style.color[2], style.color[3], 0.9)
	t.text:SetText(text)
	t.kind = kind or "ok"
	local w = t.text.GetStringWidth and t.text:GetStringWidth()
	if type(w) == "number" and w > 0 then
		t:SetWidth(math.min(math.max(w + 46, 140), 460))
	end
	t:Show()
	Play(t.anim or nil)
	return t
end

-- The toast a window last showed (nil before the first): for tests and for chaining.
function UI.ToastOf(parent)
	return state[parent] and state[parent].toast or nil
end

-- Where a window's toast sits, from the middle of its bottom edge (default 0, 34): for windows
-- whose bottom holds something the toast must not cover. Call before the first toast.
function UI.ToastAt(parent, x, y)
	local s = State(parent)
	s.toastX, s.toastY = x, y
end

-- -------------------------------------------------------------------- windows

-- Every window the kit knows, for the General page's Window Scale and Lock Windows (0.50.0).
local windows = setmetatable({}, { __mode = "k" })

local function Scale()
	local pct = root.General and tonumber(root.General("scale")) or 100
	return math.min(150, math.max(70, pct or 100)) / 100
end

local function Locked()
	return root.General ~= nil and root.General("lock") == true
end

-- Puts a window under the General page's scale and lock: UI.Window and UI.Polish call it. Panels
-- parented to Blizzard's windows (Market Movers' price graph on the auction house) keep their scale.
function UI.Track(frame)
	if type(frame) ~= "table" or windows[frame] then
		return
	end
	windows[frame] = true
	if frame.SetScale then
		frame:SetScale(Scale())
	end
	if frame.HookScript then
		-- After the window's own drag start: a locked window stops at once and stays where it was.
		frame:HookScript("OnDragStart", function(self)
			if Locked() and self.StopMovingOrSizing then
				self:StopMovingOrSizing()
			end
		end)
	end
end

-- A window that places something by its own position (Bags Full's secure Use button, which is not its child)
-- sets frame.OnWindowMoved, and hears when Window Scale or Reset Windows moved it.
local function Moved(frame)
	local fn = rawget(frame, "OnWindowMoved")
	if type(fn) == "function" then
		pcall(fn, frame)
	end
end

-- The scale changed (the lock is read on every drag).
function UI.ApplyWindowSettings()
	local s = Scale()
	for frame in pairs(windows) do
		if frame.SetScale then
			pcall(frame.SetScale, frame, s)
		end
		Moved(frame)
	end
end

-- The open animation and Blizzard's open/close sounds for a window built elsewhere (Setups).
function UI.Polish(frame)
	UI.Track(frame)
	local intro = UI.Intro(frame)
	if type(frame.HookScript) ~= "function" then
		return
	end
	frame:HookScript("OnShow", function()
		UI.Sound("open")
		Play(intro)
	end)
	frame:HookScript("OnHide", function(self)
		if State(self).quiet then
			return -- handing over to another window: that one makes the sound
		end
		UI.Sound("close")
	end)
end

-- Hides a window without its close sound, when another window opens in its place.
function UI.HandOff(frame)
	if frame and frame:IsShown() then
		local s = State(frame)
		s.quiet = true
		frame:Hide()
		s.quiet = nil
	end
end

-- A movable ButtonFrameTemplate window that Escape closes. Hidden until shown.
-- Where the player last dragged each window, account-wide: <saved table>.positions[frame name] =
-- { point, relPoint, x, y } (0.42.5). A window that sets an OnDragStop of its own keeps its own place
-- instead (Market Movers'). Right-click a window's resize grip to put it back in the middle.
local function Positions()
	local sv = _G[root.ID.db]
	if type(sv) ~= "table" then
		return nil
	end
	if type(sv.positions) ~= "table" then
		sv.positions = {}
	end
	return sv.positions
end

local function SavePosition(f)
	local name = f.GetName and f:GetName()
	local list = Positions()
	if type(name) ~= "string" or not list then
		return
	end
	local point, _, relPoint, x, y = f:GetPoint(1)
	if type(point) == "string" and type(x) == "number" and type(y) == "number" then
		list[name] = { point, type(relPoint) == "string" and relPoint or point, math.floor(x + 0.5), math.floor(y + 0.5) }
	end
end

function UI.Window(name, title, w, h, portrait)
	local f = CreateFrame("Frame", name, UIParent, "ButtonFrameTemplate")
	f:SetSize(w, h)
	f:SetPoint("CENTER")
	local list = Positions()
	local at = list and list[name]
	if type(at) == "table" and type(at[1]) == "string" and type(at[2]) == "string" and type(at[3]) == "number" and type(at[4]) == "number" then
		f:ClearAllPoints()
		f:SetPoint(at[1], UIParent, at[2], at[3], at[4])
	end
	f:SetFrameStrata("HIGH")
	f:SetToplevel(true)
	f:SetMovable(true)
	f:EnableMouse(true)
	f:RegisterForDrag("LeftButton")
	f:SetScript("OnDragStart", f.StartMoving)
	f:SetScript("OnDragStop", function(self)
		self:StopMovingOrSizing()
		SavePosition(self)
	end)
	f:SetClampedToScreen(true)
	f:Hide()
	table.insert(UISpecialFrames, name) -- Escape closes it
	if f.SetTitle then
		f:SetTitle(title)
	end
	if f.SetPortraitToAsset then
		pcall(f.SetPortraitToAsset, f, portrait or UI.ADDON_ICON)
	end
	UI.Polish(f)
	return f
end

-- Window sizes the player chose, account-wide: <saved table>.sizes[key] = { w, h }.
local function Sizes()
	local sv = _G[root.ID.db]
	if type(sv) ~= "table" then
		return nil
	end
	if type(sv.sizes) ~= "table" then
		sv.sizes = {}
	end
	return sv.sizes
end

local GRIP = "Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-" -- the chat window's (FloatingChatFrame.xml)
local resizable = setmetatable({}, { __mode = "k" }) -- frame -> { key, w, h }: its sizes key and own size

-- /kw reset and the General page's Reset Windows: every window that was dragged or resized goes back
-- to the middle of the screen at its own size, now if it is built and next time if not. Windows that
-- keep their own place (Market Movers beside the auction house) and opacity are left alone.
function UI.ResetWindows()
	local places, sizes = Positions(), Sizes()
	for frame in pairs(windows) do
		local name = frame.GetName and frame:GetName()
		if places and type(name) == "string" and places[name] ~= nil then
			frame:ClearAllPoints()
			frame:SetPoint("CENTER")
		end
		local r = resizable[frame]
		if r and sizes and sizes[r.key] ~= nil then
			frame:SetSize(r.w, r.h)
		end
		Moved(frame)
	end
	local sv = _G[root.ID.db]
	if type(sv) == "table" then
		sv.positions, sv.sizes = {}, {}
	end
	root.Print("windows are back in the middle of the screen, at their own size.")
end

-- Lets the player resize a window from a grip in its bottom-right corner (0.37.0). The size is saved
-- under key and comes back next time; right-click the grip for the window's own size again. Never
-- smaller than minW x minH or larger than the screen. onSize(frame) lays the window out again; it runs
-- now and on every change. Returns the grip.
function UI.Resizable(frame, key, minW, minH, onSize)
	local defW, defH = frame:GetWidth(), frame:GetHeight()
	defW = type(defW) == "number" and defW > 0 and defW or minW
	defH = type(defH) == "number" and defH > 0 and defH or minH
	local function Bounds()
		local maxW = UIParent and UIParent.GetWidth and UIParent:GetWidth()
		local maxH = UIParent and UIParent.GetHeight and UIParent:GetHeight()
		maxW = type(maxW) == "number" and maxW > minW and maxW or math.max(minW, defW) * 2
		maxH = type(maxH) == "number" and maxH > minH and maxH or math.max(minH, defH) * 2
		return maxW, maxH
	end
	local function Fit(w, h)
		local maxW, maxH = Bounds()
		return math.min(maxW, math.max(minW, w)), math.min(maxH, math.max(minH, h))
	end
	frame:SetResizable(true)
	if frame.SetResizeBounds then
		frame:SetResizeBounds(minW, minH, Bounds())
	end
	local saved = Sizes()
	local s = saved and saved[key]
	if type(s) == "table" and type(s[1]) == "number" and type(s[2]) == "number" then
		frame:SetSize(Fit(s[1], s[2]))
	end

	local grip = CreateFrame("Button", nil, frame)
	grip:SetSize(16, 16)
	grip:SetPoint("BOTTOMRIGHT", -4, 4)
	if grip.SetFrameLevel and frame.GetFrameLevel then
		local level = frame:GetFrameLevel()
		if type(level) == "number" then
			grip:SetFrameLevel(level + 20)
		end
	end
	grip:SetNormalTexture(GRIP .. "Up")
	grip:SetHighlightTexture(GRIP .. "Highlight")
	grip:SetPushedTexture(GRIP .. "Down")
	if grip.RegisterForClicks then
		grip:RegisterForClicks("RightButtonUp")
	end
	grip:SetScript("OnMouseDown", function(_, button)
		if button == "LeftButton" then
			frame:StartSizing("BOTTOMRIGHT")
		end
	end)
	grip:SetScript("OnMouseUp", function(_, button)
		if button ~= "LeftButton" then
			return
		end
		frame:StopMovingOrSizing()
		local w, h = frame:GetWidth(), frame:GetHeight()
		local list = Sizes()
		if list and type(w) == "number" and type(h) == "number" then
			list[key] = { math.floor(w + 0.5), math.floor(h + 0.5) }
		end
	end)
	grip:SetScript("OnClick", UI.Safe(function()
		local list = Sizes()
		if list then
			list[key] = nil
		end
		frame:SetSize(defW, defH)
		local name = frame.GetName and frame:GetName()
		local places = Positions()
		if places and type(name) == "string" and places[name] then
			places[name] = nil
			frame:ClearAllPoints()
			frame:SetPoint("CENTER")
		end
		UI.Sound("click")
	end))
	UI.Tip(grip, function()
		return "Resize", { "Drag to resize the window. It keeps its size next time.", "|cffaaaaaaRight-click for its normal size, in the middle of the screen.|r" }
	end)
	resizable[frame] = { key = key, w = defW, h = defH }
	if onSize then
		-- Hooked, not set: the window's template may have a handler of its own.
		frame:HookScript("OnSizeChanged", UI.Safe(function(self)
			onSize(self)
		end))
		root.Try(nil, "window", onSize, frame)
	end
	frame.kwfGrip = grip
	return grip
end

-- How see-through each window is, account-wide: <saved table>.opacity[frame name] = 30 to 95; a
-- solid window has no entry (0.44.2).
local OPACITY_MIN = 30
local function Opacities()
	local sv = _G[root.ID.db]
	if type(sv) ~= "table" then
		return nil
	end
	if type(sv.opacity) ~= "table" then
		sv.opacity = {}
	end
	return sv.opacity
end

local function KeepOpacity(name, pct)
	local list = Opacities()
	if list and type(name) == "string" then
		list[name] = pct < 100 and pct or nil
	end
end

-- An "Opacity" label and slider for a window (UI.Window's, or one with UI.Polish), so the player can
-- let the world show through it: drag it, or turn the mouse wheel over it. Kept per window, by its
-- name, and put back now. `start`: the opacity to keep when the window has none saved yet (Loot
-- Browser's 0.44.1 setting). Place it by the slider; the label sits to its left. Returns slider, label.
function UI.OpacitySlider(frame, start)
	local name = frame:GetName()
	local sl
	sl = UI.Slider(frame, 64, OPACITY_MIN, 100, 5, function(pct)
		pct = math.floor(pct + 0.5)
		KeepOpacity(name, pct)
		UI.Opacity(frame, pct)
		-- Its tooltip says the new value while it is up.
		if GameTooltip and GameTooltip.GetOwner and GameTooltip:GetOwner() == sl and GameTooltip:IsShown() then
			local enter = sl:GetScript("OnEnter")
			if type(enter) == "function" then
				enter(sl)
			end
		end
	end)
	local label = UI.Text(frame, "GameFontHighlightSmall")
	label:SetPoint("RIGHT", sl, "LEFT", -6, 1)
	label:SetText("Opacity")
	UI.Tip(sl, function()
		local pct = math.floor((State(frame).alpha or 1) * 100 + 0.5)
		return "Window Opacity", {
			("%d%%. Drag, or turn the mouse wheel over it, to let the world show through this window."):format(pct),
		}
	end)
	local list = Opacities()
	if start ~= nil and list and type(name) == "string" and list[name] == nil then
		KeepOpacity(name, math.min(100, math.max(OPACITY_MIN, tonumber(start) or 100)))
	end
	local pct = list and type(name) == "string" and tonumber(list[name]) or 100
	pct = math.min(100, math.max(OPACITY_MIN, pct))
	UI.SliderSet(sl, pct)
	UI.Opacity(frame, pct)
	return sl, label
end

-- A vertical scroll list filling the window's inset; returns the scroll child.
function UI.ScrollList(f, top, bottom)
	local inset = f.Inset
	if type(inset) == "table" then
		inset:ClearAllPoints()
		inset:SetPoint("TOPLEFT", 4, top)
		inset:SetPoint("BOTTOMRIGHT", -6, bottom)
	end
	local scroll = CreateFrame("ScrollFrame", nil, f, "UIPanelScrollFrameTemplate")
	scroll:SetPoint("TOPLEFT", 10, top - 6)
	scroll:SetPoint("BOTTOMRIGHT", -30, bottom + 6)
	local content = CreateFrame("Frame", nil, scroll)
	content:SetSize(10, 10)
	scroll:SetScrollChild(content)
	f.scroll = scroll
	return content
end

-- An empty-list message with a faded picture above it. Returns the text; the picture is .art.
function UI.Empty(parent, atlas, width)
	local art = parent:CreateTexture(nil, "ARTWORK")
	art:SetSize(48, 48)
	art:SetPoint("TOP", 0, -36)
	if atlas then
		art:SetAtlas(atlas)
	end
	art:SetAlpha(0.35)
	local fs = UI.Text(parent, "GameFontDisable", "CENTER")
	fs:SetPoint("TOP", art, "BOTTOM", 0, -8)
	fs:SetWidth(width or 300)
	fs.art = art
	return fs
end
