-- Loot Browser's Window Opacity: the option, the slider in the window's footer and the kit's
-- UI.Opacity (test.lua includes this file; LB carries check, ns, root, plain, capture).
do
	local check, ns, root = LB.check, LB.ns, LB.root
	local UI = root.UI

	local opt
	for _, o in ipairs(ns.options) do
		if o.key == "opacity" then
			opt = o
		end
	end
	check("opacity: an option", opt and opt.type, "range")
	check("opacity: solid by default", opt and opt.default, 100)
	check("opacity: never under 30", opt and opt.min, 30)

	ns.db.opacity = 100
	ns.OnOpen()
	local f = ns.WindowFrame()
	local sl = f.opacity
	check("opacity: the window starts solid", f.alpha, 1)
	check("opacity: the slider shows it", sl.sliderValue, 100)

	-- Dragging the slider sets the option, and the window follows. Nothing listed is redrawn.
	local refreshes = 0
	local refresh = ns.RefreshWindow
	ns.RefreshWindow = function(...)
		refreshes = refreshes + 1
		return refresh(...)
	end
	sl:SetValue(60)
	check("opacity: a drag sets the option", ns.db.opacity, 60)
	check("opacity: the window goes see-through", f.alpha, 0.6)
	check("opacity: no redraw of the lists", refreshes, 0)
	ns.RefreshWindow = refresh

	-- The mouse wheel moves it a step, inside its range.
	sl.scripts.OnMouseWheel(sl, 1)
	check("opacity: wheel up a step", ns.db.opacity, 65)
	check("opacity: wheel up, the window", f.alpha, 0.65)
	sl.scripts.OnMouseWheel(sl, -1)
	sl.scripts.OnMouseWheel(sl, -1)
	check("opacity: wheel down", ns.db.opacity, 55)
	sl:SetValue(100)
	sl.scripts.OnMouseWheel(sl, 1)
	check("opacity: no higher than solid", ns.db.opacity, 100)
	sl:SetValue(30)
	sl.scripts.OnMouseWheel(sl, -1)
	check("opacity: no lower than 30", ns.db.opacity, 30)
	check("opacity: at 30, the window", f.alpha, 0.3)

	-- The settings panel's slider: the window and its slider follow.
	local variable
	for v, s in pairs(RegisteredSettings) do
		if s.key == "opacity" and s.tbl == ns.db then
			variable = v
		end
	end
	check("opacity: in the settings panel", variable ~= nil, true)
	if variable then
		SetValueCalls[variable] = nil
		SettingsSet(variable, 45)
		check("opacity: the panel sets the window", f.alpha, 0.45)
		check("opacity: and moves the window's slider", sl.sliderValue, 45)
		check("opacity: the window's slider wrote nothing back", SetValueCalls[variable], nil)
		sl:SetValue(50)
		check("opacity: (a drag writes through the setting)", SetValueCalls[variable], 50)
		SettingsSet(variable, 45)
	end

	-- Its tooltip says the value, and follows a drag while it is up.
	GameTooltip:Reset()
	sl.scripts.OnEnter(sl)
	check("opacity: the tooltip's title", TooltipLog[#TooltipLog], "text:Window Opacity")
	check("opacity: the tooltip says the value", GameTooltip.left[1]:match("^45%%%.") ~= nil, true)
	GameTooltip:Reset()
	sl:SetValue(80)
	check("opacity: the tooltip follows a drag", GameTooltip.left[1] and GameTooltip.left[1]:match("^80%%%.") ~= nil, true)
	sl.scripts.OnLeave(sl)

	-- A saved value out of range, or not a number, is put back in it.
	ns.db.opacity = 10
	ns.ApplyOpacity()
	check("opacity: a saved 10 reads as 30", f.alpha, 0.3)
	ns.db.opacity = "junk"
	ns.ApplyOpacity()
	check("opacity: a saved word reads as solid", f.alpha, 1)

	-- UI.Opacity: the open animation fades in to the window's opacity, not past it, whichever came first.
	local function fake()
		local w = { anims = {} }
		function w:SetAlpha(a)
			self.alpha = a
		end
		function w:CreateAnimationGroup()
			local g = {}
			function g.CreateAnimation(_, kind)
				local a = { kind = kind }
				setmetatable(a, {
					__index = function()
						return function() end
					end,
				})
				a.SetToAlpha = function(self, v)
					self.to = v
				end
				table.insert(w.anims, a)
				return a
			end
			g.Restart = function() end
			return g
		end
		return w
	end
	local function fadeTo(w)
		for _, a in ipairs(w.anims) do
			if a.kind == "Alpha" then
				return a.to
			end
		end
	end
	local a = fake()
	UI.Intro(a)
	check("UI.Opacity: the open fade starts at solid", fadeTo(a), 1)
	UI.Opacity(a, 50)
	check("UI.Opacity: sets the window", a.alpha, 0.5)
	check("UI.Opacity: the open fade ends there", fadeTo(a), 0.5)
	local b = fake()
	UI.Opacity(b, 40)
	UI.Intro(b)
	check("UI.Opacity: set before the animation is built", fadeTo(b), 0.4)
	UI.Opacity(b, 5)
	check("UI.Opacity: never under 10", b.alpha, 0.1)
	UI.Opacity(b, nil)
	check("UI.Opacity: nil is solid", b.alpha, 1)

	ns.db.opacity = 100
	ns.ApplyOpacity()
	f:Hide()
end
