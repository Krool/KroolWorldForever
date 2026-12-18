-- Builds the settings panel generically from each feature's declared options: one
-- subcategory per feature, an Enabled checkbox first, then its toggles and sliders. A new
-- feature only declares ns.options; nothing here changes.

local _, root = ...

local function OnChange(setting, fn)
	-- Retail settings expose the callback on the setting object; fall back to the registry.
	if setting and setting.SetValueChangedCallback then
		setting:SetValueChangedCallback(function(_, value)
			fn(value)
		end)
	elseif Settings.SetOnValueChangedCallback then
		Settings.SetOnValueChangedCallback(setting:GetVariable(), function(_, _, value)
			fn(value)
		end)
	end
end

local function AddOption(category, F, opt)
	local variable = root.ID.prefix .. "_" .. F.key .. "_" .. opt.key
	if opt.type == "toggle" then
		local setting = Settings.RegisterAddOnSetting(
			category,
			variable,
			opt.key,
			F.db,
			Settings.VarType.Boolean,
			opt.label,
			opt.default
		)
		Settings.CreateCheckbox(category, setting, opt.tooltip)
		return setting
	elseif opt.type == "range" then
		local setting = Settings.RegisterAddOnSetting(
			category,
			variable,
			opt.key,
			F.db,
			Settings.VarType.Number,
			opt.label,
			opt.default
		)
		local options = Settings.CreateSliderOptions(opt.min, opt.max, opt.step or 1)
		if options.SetLabelFormatter and MinimalSliderWithSteppersMixin then
			options:SetLabelFormatter(MinimalSliderWithSteppersMixin.Label.Right)
		end
		Settings.CreateSlider(category, setting, options, opt.tooltip)
		return setting
	elseif opt.type == "choice" then
		local setting = Settings.RegisterAddOnSetting(
			category,
			variable,
			opt.key,
			F.db,
			Settings.VarType.String,
			opt.label,
			opt.default
		)
		Settings.CreateDropdown(category, setting, function()
			local container = Settings.CreateControlTextContainer()
			for _, c in ipairs(opt.choices) do
				container:Add(c.value, c.label)
			end
			return container:GetData()
		end, opt.tooltip)
		return setting
	end
end

-- One feature's page: its Enabled checkbox, window button, actions, then its declared options. An
-- option marked hidden is never here, and one marked grid is not here on a host's page (hosted): the
-- host's own window sets those.
local function FillCategory(category, F, hosted)
	local key = F.key
	local enabled = Settings.RegisterAddOnSetting(
		category,
		root.ID.prefix .. "_" .. key .. "_enabled",
		"enabled",
		F.db,
		Settings.VarType.Boolean,
		"Enabled",
		F.defaultEnabled ~= false
	)
	Settings.CreateCheckbox(category, enabled, F.description)
	OnChange(enabled, function(value)
		root.SetEnabled(F, value)
	end)
	F.settingObjects = { enabled = enabled } -- root.SetOption goes through these
	if F.OnOpen and CreateSettingsButtonInitializer and SettingsPanel then
		local layout = SettingsPanel:GetLayout(category)
		layout:AddInitializer(CreateSettingsButtonInitializer("", "Open " .. (F.title or key), function()
			if F.enabled then
				SettingsPanel:Hide()
				root.Try(F, "opening", F.OnOpen)
			else
				-- (the hub greys its Open while off; this button cannot be greyed, so it says why)
				root.Answer(F, "opening", function()
					F:Print("it is off: tick Enabled above, then Open.")
				end)
			end
		end, F.description, true))
	end
	if F.actions and CreateSettingsButtonInitializer and SettingsPanel then
		local layout = SettingsPanel:GetLayout(category)
		for _, a in ipairs(F.actions) do
			layout:AddInitializer(CreateSettingsButtonInitializer("", a.label, root.UI.Safe(a.fn, F), a.tooltip, true))
		end
	end
	for _, opt in ipairs(F.options) do
		if not opt.hidden and not (hosted and opt.grid) then
			local setting = AddOption(category, F, opt)
			F.settingObjects[opt.key] = setting
			if setting and F.OnOptionChanged then
				OnChange(setting, function(value)
					root.Try(F, "option changed", F.OnOptionChanged, opt.key, value)
				end)
			end
		end
	end
end

-- A feature's page, then each of its parts (root.ID.parts) under a header with the part's title:
-- the part's own Enabled box, buttons and options (not those its host's grid sets). A part opens to
-- its host's page.
local function FillHost(category, F)
	FillCategory(category, F)
	for _, P in ipairs(root.PartsOf(F)) do
		root.Try(P, "settings", function()
			P.category = category
			if CreateSettingsListSectionHeaderInitializer and SettingsPanel then
				SettingsPanel:GetLayout(category):AddInitializer(CreateSettingsListSectionHeaderInitializer(P.title or P.key, P.description))
			end
			FillCategory(category, P, true)
		end)
	end
end

-- The General settings (Core/General.lua) under a "General" header, then a Reset Windows button: on the
-- bundle's top page, and at the end of a standalone's page.
local function FillGeneral(category)
	local g = root.general
	if type(g) ~= "table" then
		return
	end
	local layout = SettingsPanel and SettingsPanel.GetLayout and SettingsPanel:GetLayout(category)
	if layout and CreateSettingsListSectionHeaderInitializer then
		layout:AddInitializer(CreateSettingsListSectionHeaderInitializer("General", "Settings for the whole addon."))
	end
	local G = { key = "general", db = g }
	root.generalSettings = {}
	-- A standalone whose feature has its own minimap button (Launchers.lua) has no second one.
	local skip = root.OwnLauncher and root.OwnLauncher() and "minimap"
	for _, opt in ipairs(root.GENERAL) do
		local setting = opt.key ~= skip and AddOption(category, G, opt) or nil
		root.generalSettings[opt.key] = setting
		if setting then
			OnChange(setting, function(value)
				root.Answer(nil, "settings", root.OnGeneralChanged, opt.key, value)
			end)
		end
	end
	if layout and CreateSettingsButtonInitializer then
		layout:AddInitializer(CreateSettingsButtonInitializer("", "Reset Windows", root.UI.Safe(root.UI.ResetWindows),
			"Puts every window you moved or resized back in the middle of the screen, at its own size.", true))
	end
end

-- The bundle: a parent category with a hub button and one subcategory per feature. A standalone
-- (one feature, plus embedded providers that have no page, and parts that share its page): a
-- single top-level category named for the addon, holding that feature's page.
function root.BuildSettings()
	if root.ID.standalone then
		for _, key in ipairs(root.featureOrder) do
			local F = root.features[key]
			if not F.embedded and not root.HostOf(F) then
				root.Try(F, "settings", function()
					local category = Settings.RegisterVerticalLayoutCategory(root.ID.title)
					F.category = category
					root.category = category
					FillHost(category, F)
					root.Try(nil, "general settings", FillGeneral, category)
					Settings.RegisterAddOnCategory(category)
				end)
				return
			end
		end
		return
	end
	local parent = Settings.RegisterVerticalLayoutCategory(root.ID.title)
	root.category = parent
	if CreateSettingsButtonInitializer and SettingsPanel then
		pcall(function()
			SettingsPanel:GetLayout(parent):AddInitializer(CreateSettingsButtonInitializer("", "Open Krool World", function()
				SettingsPanel:Hide()
				root.OpenHub()
			end, "Every feature with its switch and the way in. Also /kw.", true))
		end)
	end
	root.Try(nil, "general settings", FillGeneral, parent)
	for _, key in ipairs(root.CardOrder()) do
		local F = root.features[key]
		root.Try(F, "settings", function()
			local category = Settings.RegisterVerticalLayoutSubcategory(parent, F.title or key)
			F.category = category
			FillHost(category, F)
		end)
	end
	Settings.RegisterAddOnCategory(parent)
end

function root.OpenSettings(F)
	local category = (F and F.category) or root.category
	if category then
		Settings.OpenToCategory(category:GetID())
	end
end
