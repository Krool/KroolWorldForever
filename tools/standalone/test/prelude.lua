-- Loaded after a suite's stubs and before any addon file: records what the standalone tests need to
-- see (settings categories, named frames, SlashCmdList and StaticPopupDialogs writes) and gives
-- C_AddOns.IsAddOnLoaded a state the test sets.

-- The character roster (Core/Characters.lua) runs in every standalone; fill what a feature suite's
-- stubs may leave out, the way the client has it.
time = time or function()
	return 1800000000
end
UnitFullName = UnitFullName or function()
	return "Tester", "TestRealm"
end
GetNormalizedRealmName = GetNormalizedRealmName or function()
	return "TestRealm"
end
UnitClass = UnitClass or function()
	return "Mage", "MAGE", 8
end
UnitLevel = UnitLevel or function()
	return 20
end

LoadedAddons = {}
C_AddOns = C_AddOns or {}
C_AddOns.IsAddOnLoaded = function(name)
	return LoadedAddons[name] == true
end

Cats, Subcats, AddOnCats = {}, {}, {}
do
	local S = Settings
	local rc, rs, ra = S.RegisterVerticalLayoutCategory, S.RegisterVerticalLayoutSubcategory, S.RegisterAddOnCategory
	S.RegisterVerticalLayoutCategory = function(name, ...)
		Cats[#Cats + 1] = name
		return rc(name, ...)
	end
	S.RegisterVerticalLayoutSubcategory = function(parent, name, ...)
		Subcats[#Subcats + 1] = name
		return rs(parent, name, ...)
	end
	S.RegisterAddOnCategory = function(c, ...)
		AddOnCats[#AddOnCats + 1] = c
		return ra(c, ...)
	end
	-- A "choice" option builds a dropdown; suites written before choices existed have no stub for
	-- it, and Settings.lua errored there (Reagent Uses' modifier key, in the collision runs).
	S.VarType = S.VarType or {}
	S.VarType.String = S.VarType.String or "string"
	S.CreateControlTextContainer = S.CreateControlTextContainer
		or function()
			local c = { data = {} }
			function c:Add(value, label)
				self.data[#self.data + 1] = { value = value, label = label }
			end
			function c:GetData()
				return self.data
			end
			return c
		end
	S.CreateDropdown = S.CreateDropdown or function(_, _, options)
		options()
	end
end

-- Who is running: set by the collision test around each addon's work (nil elsewhere).
CurrentAddon = nil
WrittenBy = {} -- name -> { [addon] = true }: globals, slash ids, popup names, frame names
function NoteWrite(kind, name)
	local key = kind .. ":" .. tostring(name)
	WrittenBy[key] = WrittenBy[key] or {}
	WrittenBy[key][CurrentAddon or "?"] = true
end

-- SlashCmdList and StaticPopupDialogs through proxies that note each key written.
StaticPopupDialogs = StaticPopupDialogs or {}
RealSlashCmdList, RealPopups = SlashCmdList, StaticPopupDialogs
local function Proxy(real, kind)
	return setmetatable({}, {
		__index = real,
		__newindex = function(_, k, v)
			NoteWrite(kind, k)
			real[k] = v
		end,
		__pairs = function()
			return pairs(real)
		end,
	})
end
SlashCmdList = Proxy(RealSlashCmdList, "slash")
StaticPopupDialogs = Proxy(RealPopups, "popup")

local createFrame = CreateFrame
FrameNames = {}
function CreateFrame(kind, name, ...)
	if name then
		FrameNames[#FrameNames + 1] = name
		NoteWrite("frame", name)
	end
	return createFrame(kind, name, ...)
end
