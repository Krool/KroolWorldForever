-- The windows' Opacity slider (Core/Widgets.lua: UI.OpacitySlider, UI.Slider, UI.Opacity), on
-- Loot Browser's window (test.lua includes this file; LB carries check, ns, root, plain, capture).
do
	local check, ns, root = LB.check, LB.ns, LB.root
	local UI = root.UI

	for _, o in ipairs(ns.options) do
		check("opacity: not a setting any more (" .. o.key .. ")", o.key ~= "opacity", true)
	end

	ns.OnOpen()
	local f = ns.WindowFrame()
	local sl = f.opacity
	local name = f:GetName()
	local saved = function()
		return (KroolWorldForeverDB.opacity or {})[name]
	end
	check("opacity: the window has the slider", type(sl), "table")
	check("opacity: and its label", f.opacityText.text, "Opacity")
	check("opacity: 0.44.1's setting was taken over", ns.db.opacity, nil)
	check("opacity: the window starts solid", f.alpha, 1)
	check("opacity: the slider shows it", sl.sliderValue, 100)
	check("opacity: solid saves nothing", saved(), nil)

	-- A drag: the window follows, and the value is kept for this window. Nothing listed is redrawn.
	local refreshes = 0
	local refresh = ns.RefreshWindow
	ns.RefreshWindow = function(...)
		refreshes = refreshes + 1
		return refresh(...)
	end
	sl:SetValue(60)
	check("opacity: a drag makes the window see-through", f.alpha, 0.6)
	check("opacity: kept for this window", saved(), 60)
	check("opacity: no redraw of the lists", refreshes, 0)
	ns.RefreshWindow = refresh
	sl:SetValue(64.99)
	check("opacity: kept as a whole number", saved(), 65)

	-- The mouse wheel moves it a step, inside its range.
	sl:SetValue(60)
	sl.scripts.OnMouseWheel(sl, 1)
	check("opacity: wheel up a step", saved(), 65)
	check("opacity: wheel up, the window", f.alpha, 0.65)
	sl.scripts.OnMouseWheel(sl, -1)
	sl.scripts.OnMouseWheel(sl, -1)
	check("opacity: wheel down", saved(), 55)
	sl:SetValue(100)
	sl.scripts.OnMouseWheel(sl, 1)
	check("opacity: no higher than solid", f.alpha, 1)
	check("opacity: back to solid saves nothing", saved(), nil)
	sl:SetValue(30)
	sl.scripts.OnMouseWheel(sl, -1)
	check("opacity: no lower than 30", saved(), 30)
	check("opacity: at 30, the window", f.alpha, 0.3)

	-- Its tooltip says the value, and follows a drag while it is up.
	GameTooltip:Reset()
	sl.scripts.OnEnter(sl)
	check("opacity: the tooltip's title", TooltipLog[#TooltipLog], "text:Window Opacity")
	check("opacity: the tooltip says the value", GameTooltip.left[1]:match("^30%%%.") ~= nil, true)
	GameTooltip:Reset()
	sl:SetValue(80)
	check("opacity: the tooltip follows a drag", GameTooltip.left[1] and GameTooltip.left[1]:match("^80%%%.") ~= nil, true)
	sl.scripts.OnLeave(sl)
	GameTooltip:Reset()
	sl:SetValue(75)
	check("opacity: closed, the tooltip stays shut", #GameTooltip.left, 0)

	-- UI.SliderSet moves it without saving.
	UI.SliderSet(sl, 50)
	check("opacity: SliderSet moves the slider", sl.sliderValue, 50)
	check("opacity: SliderSet saves nothing", saved(), 75)
	UI.SliderSet(sl, 75)

	-- Another window: its own value, and `start` (a value from before) only when it has none saved.
	local function Window(id)
		local w = CreateFrame("Frame", "KroolWorldForeverOpacityTest" .. id)
		w.SetAlpha = function(self, a)
			self.alpha = a
		end
		return w
	end
	local a = Window("A")
	UI.OpacitySlider(a, 40)
	check("opacity: start is kept for a window with nothing saved", KroolWorldForeverDB.opacity[a:GetName()], 40)
	check("opacity: start shows at once", a.alpha, 0.4)
	check("opacity: Loot Browser's own is untouched", saved(), 75)
	local b = Window("B")
	KroolWorldForeverDB.opacity[b:GetName()] = 70
	UI.OpacitySlider(b, 40)
	check("opacity: a saved value wins over start", b.alpha, 0.7)
	local c = Window("C")
	KroolWorldForeverDB.opacity[c:GetName()] = 5
	UI.OpacitySlider(c)
	check("opacity: a saved value under 30 reads as 30", c.alpha, 0.3)
	local d = Window("D")
	KroolWorldForeverDB.opacity[d:GetName()] = "junk"
	UI.OpacitySlider(d)
	check("opacity: a saved word reads as solid", d.alpha, 1)
	local e = Window("E")
	UI.OpacitySlider(e, 100)
	check("opacity: a solid start saves nothing", KroolWorldForeverDB.opacity[e:GetName()], nil)

	-- UI.Opacity: the open animation fades in to the window's opacity, not past it, whichever came first.
	local function fake()
		local w = { anims = {} }
		function w:SetAlpha(v)
			self.alpha = v
		end
		function w:CreateAnimationGroup()
			local g = {}
			function g.CreateAnimation(_, kind)
				local an = { kind = kind }
				setmetatable(an, {
					__index = function()
						return function() end
					end,
				})
				an.SetToAlpha = function(self, v)
					self.to = v
				end
				table.insert(w.anims, an)
				return an
			end
			g.Restart = function() end
			return g
		end
		return w
	end
	local function fadeTo(w)
		for _, an in ipairs(w.anims) do
			if an.kind == "Alpha" then
				return an.to
			end
		end
	end
	local p = fake()
	UI.Intro(p)
	check("UI.Opacity: the open fade starts at solid", fadeTo(p), 1)
	UI.Opacity(p, 50)
	check("UI.Opacity: sets the window", p.alpha, 0.5)
	check("UI.Opacity: the open fade ends there", fadeTo(p), 0.5)
	local q = fake()
	UI.Opacity(q, 40)
	UI.Intro(q)
	check("UI.Opacity: set before the animation is built", fadeTo(q), 0.4)
	UI.Opacity(q, 5)
	check("UI.Opacity: never under 10", q.alpha, 0.1)
	UI.Opacity(q, nil)
	check("UI.Opacity: nil is solid", q.alpha, 1)

	sl:SetValue(100)
	KroolWorldForeverDB.opacity = nil
	f:Hide()
end
