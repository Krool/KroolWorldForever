-- Map Icons: every map icon of the bundle in one feature (owner, 2026-12-08 and 2026-12-10,
-- docs/features/mapicons.md). Dungeon Entrances and Boats And Zeppelins are its parts
-- (root.ID.parts): they draw their own world map pins and keep their options, slash words and
-- saved slices, and they are on only while Map Icons is. Map Icons adds the townsfolk (Townsfolk.lua,
-- from QuestieDB), the minimap (Minimap.lua) and the grid (Grid.lua): every kind (Kinds.lua) with its
-- switches for zone maps, continent maps and the minimap, and its size and opacity.
--
-- KW Boats And Zeppelins and KW Dungeon Entrances stay their own addons too, and stay off next to
-- KW Map Icons (manifest yieldTo), as every standalone does next to the bundle.

local _, root = ...
local ns = root.Feature("mapicons")

ns.title = "Map Icons"
ns.description = "Icons on your world map and minimap: dungeon and raid entrances, boat docks, zeppelin towers, portals and the tram, "
	.. "and with the QuestieDB addon the townsfolk and vendors: flight masters, innkeepers, bankers, auctioneers, mailboxes, transmogrifiers, trainers, food and drink, reagents and more. "
	.. "Every kind has its own switches for zone maps, continent maps and the minimap, a size and an opacity, all in one grid (/kwmap, or the button on the world map). "
	.. "Click a townsfolk icon to put the map pin on it; /kwmap bank names the nearest banker. Turning Map Icons off takes every icon off."
ns.icon = "Interface\\Icons\\INV_Misc_Map_01"
ns.blurb = "Dungeons, travel, townsfolk and vendors on your maps"
ns.options = {
	{
		key = "minimapSize",
		type = "range",
		label = "Minimap Icon Size",
		tooltip = "How big the icons are on the minimap.",
		default = 16,
		min = 10,
		max = 28,
		step = 2,
	},
	{
		key = "folkFaction",
		type = "toggle",
		label = "Only Your Faction's Townsfolk",
		tooltip = "Leaves out the townsfolk of the other faction. Off: they show too, their faction named in red.",
		default = true,
	},
	{
		key = "folkProfessions",
		type = "toggle",
		label = "Only Trainers Of My Professions",
		tooltip = "Profession Trainers shows only the trainers of the professions this character has, and the riding trainers. Off: every profession's. A character with no profession yet sees them all.",
		default = false,
	},
	{
		key = "folkTowns",
		type = "toggle",
		label = "Townsfolk As Towns On Continent Maps",
		tooltip = "On continent maps, the townsfolk of a town share one icon, its tooltip listing who is there; a click opens the town's zone map. Off: an icon each.",
		default = true,
	},
	{
		key = "minimapEdge",
		type = "toggle",
		label = "Nearest Townsfolk On The Minimap's Edge",
		tooltip = "When none of a townsfolk kind you show on the minimap is in sight, its nearest one waits on the minimap's edge, the way to go.",
		default = false,
	},
	{
		key = "mapButton",
		type = "toggle",
		label = "Button On The World Map",
		tooltip = "A small button in the world map's corner that opens the grid.",
		default = true,
	},
	-- The minimap switches of the parts' kinds (the grid sets them).
	{ key = "minimapDungeons", type = "toggle", hidden = true, label = "Dungeons On The Minimap", default = true },
	{ key = "minimapRaids", type = "toggle", hidden = true, label = "Raids On The Minimap", default = true },
	{ key = "minimapBoats", type = "toggle", hidden = true, label = "Boats On The Minimap", default = true },
	{ key = "minimapPortals", type = "toggle", hidden = true, label = "Portals On The Minimap", default = true },
}
for _, opt in ipairs(ns.FolkOptions()) do
	ns.options[#ns.options + 1] = opt
end
ns.slash = { "/kwmap", "/kwmapicons" }

-- Is a cell of a kind on? (A kind without that cell: false.)
function ns.CellOn(kind, cell)
	local F, key = ns.Cell(kind, cell)
	if not F or type(F.db) ~= "table" then
		return false
	end
	local v = F.db[key]
	if v == nil then
		for _, opt in ipairs(F.options) do
			if opt.key == key then
				return opt.default and true or false
			end
		end
		return false
	end
	return v and true or false
end

-- A size or opacity cell's value.
function ns.CellValue(kind, cell)
	local F, key = ns.Cell(kind, cell)
	if not F or type(F.db) ~= "table" then
		return nil
	end
	return tonumber(F.db[key])
end

-- Does the minimap show this kind (a key of ns.KIND: "dungeon", "boat", "flight", ...)?
function ns.Wants(key)
	local kind = ns.KIND[key]
	if not kind or (not kind.part and not ns.ForMyClass(kind)) then
		return false
	end
	local P = kind.part and root.features[kind.part]
	if kind.part and not (P and P.enabled) then
		return false -- (its part is off: nothing of it can show, so no ticker for it)
	end
	return ns.CellOn(kind, "minimap")
end

function ns.AnyOnMinimap()
	for _, kind in ipairs(ns.KINDS) do
		if ns.Wants(kind.key) then
			return true
		end
	end
	return false
end

local function PartLine(P)
	local word = P.slash and P.slash[1] or nil
	local state = P.enabled and "" or " (off)"
	return "  " .. (word and (word .. ": ") or "") .. (P.title or P.key) .. state
end

function ns.OnSlash(msg)
	local text = strtrim(msg or "")
	local word = text:lower()
	if word == "" then
		ns.OpenGrid()
	elseif word == "help" then
		ns:Print("dungeons, travel and townsfolk on your maps.")
		print("  " .. ns.slash[1] .. ": the grid, every kind's switches")
		print("  " .. ns.slash[1] .. " <kind>: the nearest one (bank, mailbox, inn, flight, ...)")
		print("  " .. ns.slash[1] .. " go <kind>: puts the game's map pin on the nearest one")
		print("  " .. ns.slash[1] .. " settings: the settings page")
		for _, P in ipairs(root.PartsOf(ns)) do
			print(PartLine(P))
		end
	elseif word == "settings" or word == "options" or word == "config" then
		root.OpenSettings(ns)
	elseif ns.SlashNearest then
		ns.SlashNearest(text)
	end
end

-- "29 doors; 27 docks; 412 townsfolk" from what each part and the townsfolk show.
function ns.HubStatus()
	local bits = {}
	for _, P in ipairs(root.PartsOf(ns)) do
		if P.enabled and type(P.HubStatus) == "function" then
			local ok, s = pcall(P.HubStatus)
			if ok and type(s) == "string" and s ~= "" then
				bits[#bits + 1] = s
			end
		end
	end
	if ns.FolkStatus then
		local s = ns.FolkStatus()
		if s then
			bits[#bits + 1] = s
		end
	end
	if #bits == 0 then
		return "No kind is on"
	end
	return table.concat(bits, "; ")
end

-- Everything that shows an option's effect: the minimap, the townsfolk's world map pins, the grid.
function ns.Redraw()
	if ns.RefreshMinimap then
		ns.RefreshMinimap()
	end
	if ns.RefreshFolk then
		ns.RefreshFolk()
	end
	if ns.RefreshGrid then
		ns.RefreshGrid()
	end
	if ns.RefreshMapButton then
		ns.RefreshMapButton()
	end
end

function ns.OnOptionChanged(key)
	if (key == "folkFaction" or key == "folkProfessions") and ns.ForgetFolk then
		ns.ForgetFolk() -- (who shows changed: sort them again)
	end
	ns.Redraw()
	if ns.enabled and ns.StartFolk then
		ns.StartFolk() -- (a kind just turned on may need the scan)
	end
end

-- A part turned on or off (its own switch, or this one's reaching it): ask the parts again.
function ns.OnPartChanged()
	if ns.enabled then
		ns.Redraw()
	end
end

-- Questie draws townsfolk on the map too. Said once, when Map Icons first shows townsfolk beside it:
-- Questie's choices are its own, never read or changed here.
function ns.NoteQuestie()
	if ns.db.questieNoted or not ns.AnyFolkOn() then
		return
	end
	local api = type(C_AddOns) == "table" and C_AddOns or nil
	if not api or type(api.IsAddOnLoaded) ~= "function" then
		return
	end
	local ok, loaded = pcall(api.IsAddOnLoaded, "Questie")
	if not ok or loaded ~= true then
		return
	end
	ns.db.questieNoted = true
	ns:Print("Questie shows townsfolk on the map too. Where you see one twice, turn that kind off in Questie's map menu or in Map Icons' grid (" .. ns.slash[1] .. ").")
end

-- The settings page's button: the grid.
function ns.OnOpen()
	ns.OpenGrid()
end

function ns.OnEnable()
	if ns.StartMinimap then
		ns.StartMinimap()
	end
	if ns.HookFolkMap then
		ns.HookFolkMap()
	end
	if ns.StartFolk then
		ns.StartFolk()
	end
	if ns.RefreshMapButton then
		ns.RefreshMapButton()
	end
	ns.NoteQuestie()
end

function ns.OnDisable()
	if ns.StopMinimap then
		ns.StopMinimap()
	end
	if ns.StopFolk then
		ns.StopFolk()
	end
	if ns.HideGrid then
		ns.HideGrid()
	end
	if ns.RefreshMapButton then
		ns.RefreshMapButton()
	end
end
