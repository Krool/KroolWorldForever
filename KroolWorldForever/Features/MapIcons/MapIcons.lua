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
	.. "Every kind has its own switches for zone maps, continent maps and the minimap, a size and an opacity, all in one grid (/kwmap). A right click on the world map's button opens a quick menu of the kinds; a left click hides them all on the world map. "
	.. "Profession trainers, forges, anvils and moonwells show only for your professions, and forges and anvils only in towns (settings). "
	.. "Click a townsfolk icon to put the map pin on it; /kwmap bank names the nearest banker. Next to Questie, a kind Questie already draws is left to it. Turning Map Icons off takes every icon off."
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
		label = "Only For My Professions",
		tooltip = "Profession trainers show only for the professions this character has (riding trainers always), forges only to miners, anvils only to blacksmiths and engineers, and moonwells only to tailors, as Questie does. A character with no profession sees none of them until it learns one. Off: every one. Class trainers are always your class's.",
		default = true,
	},
	{
		key = "forgeTowns",
		type = "toggle",
		label = "Forges Only In Towns",
		tooltip = "Forges show only in towns and cities: within 250 yards of an innkeeper or a mailbox, or in a capital. Off: the ones at camps, mines, dig sites and ruins too.",
		default = true,
	},
	{
		key = "anvilTowns",
		type = "toggle",
		label = "Anvils Only In Towns",
		tooltip = "Anvils show only in towns and cities: within 250 yards of an innkeeper or a mailbox, or in a capital. Off: the ones at camps, mines, dig sites and ruins too.",
		default = true,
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
		key = "questieBoth",
		type = "toggle",
		label = "Show Both With Questie",
		tooltip = "Questie draws townsfolk too (the Townsfolk menu on its minimap button). Off: a kind Questie draws on a map is left to it there, so nothing shows twice. On: Map Icons draws its own as well.",
		default = false,
	},
	{
		key = "worldMapIcons",
		type = "toggle",
		label = "Icons On The World Map",
		tooltip = "Every Map Icons icon on the world map: townsfolk, vendors, dungeons, raids, boats and portals. Off hides them all and keeps each kind's switches, as Questie's map button does. A left click on the world map's button turns this off and on. The minimap keeps its icons.",
		default = true,
	},
	{
		key = "mapButton",
		type = "toggle",
		label = "Button On The World Map",
		tooltip = "A small button in the world map's corner: a left click hides or shows Map Icons' icons on the world map, a right click opens a menu of every kind, which stays open while the map changes.",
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

-- 0.48.0: Only For My Professions is on by default (owner, 2026-12-13: "if you are herbalist and not
-- mining youd see herbalist trainers"); it shipped off, and the load wrote that into every slice, so a
-- saved off is taken back once. Forges And Anvils became two kinds: the anvils take the forges' switches.
--
-- 0.49.0's quieter defaults (owner, 2026-12-13: "our default on icons is probably a bit too much" and
-- "our default icon sizes are a little too big"): on, Questie's four (flight masters, innkeepers,
-- mailboxes, meeting stones) and the trainers for your class and professions; bankers, auctioneers and
-- transmogrifiers off; townsfolk 12 big, not 16. A switch or size still at its old default takes the new
-- one (Init wrote the old one in; a changed one stays). Drink, Food And Drink's other half, starts as Food.
-- (A slice made new is at 49 already: ns.MIGRATED.)
ns.MIGRATED = 49
ns.OLD_ZONE = { bank = true, auction = true, transmog = true, meeting = false, classTrainer = false, profTrainer = false }
ns.OLD_FOLK_SIZE = 16
local CELLS = { "Zone", "Continent", "Minimap", "Size", "Alpha" }

local function Copy(d, to, from)
	for _, cell in ipairs(CELLS) do
		if d[to .. cell] == nil and d[from .. cell] ~= nil then
			d[to .. cell] = d[from .. cell]
		end
	end
end

function ns.MigrateSaved(sv)
	local d = type(sv) == "table" and type(sv.features) == "table" and sv.features.mapicons
	if type(d) ~= "table" then
		return
	end
	local at = tonumber(d.migrated) or (d.mine048 and 48 or 0)
	if at < 48 then
		if d.folkProfessions == false then
			d.folkProfessions = nil
		end
		Copy(d, "anvil", "forge")
	end
	if at < 49 then
		Copy(d, "drink", "food")
		for key, old in pairs(ns.OLD_ZONE) do
			if d[key .. "Zone"] == old then
				d[key .. "Zone"] = nil
			end
		end
		for _, k in ipairs(ns.KINDS) do
			if not k.part and d[k.key .. "Size"] == ns.OLD_FOLK_SIZE then
				d[k.key .. "Size"] = nil
			end
		end
	end
	d.migrated = ns.MIGRATED
	d.mine048 = nil
end

-- Does the world map show Map Icons' icons? (Icons On The World Map: the map button's left click, as
-- Questie's. Owner, 2026-12-13: "a main toggle here". The parts ask it too.)
function ns.WorldMapOn()
	return not (type(ns.db) == "table" and ns.db.worldMapIcons == false)
end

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

-- Questie's own settings (Questie.db.profile), when Questie is loaded: read, never changed.
local function QuestieProfile()
	local api = type(C_AddOns) == "table" and C_AddOns or nil
	if not api or type(api.IsAddOnLoaded) ~= "function" then
		return nil
	end
	local ok, loaded = pcall(api.IsAddOnLoaded, "Questie")
	if not ok or loaded ~= true then
		return nil
	end
	local Q = _G.Questie
	local db = type(Q) == "table" and Q.db
	local profile = type(db) == "table" and db.profile
	return type(profile) == "table" and profile or nil
end

-- Questie's settings when it draws townsfolk on this map ("zone", "continent" or "minimap"), else nil: as
-- Questie decides it (Questie 12.19.1, MapIconVisibility.lua), Questie on, and its Map Icons (zone and
-- continent maps, continent maps unless Hide Icons On Continents) or Minimap Icons on.
local function QuestieOn(surface)
	local p = QuestieProfile()
	if not p or not p.enabled or type(p.townsfolkConfig) ~= "table" then
		return nil
	end
	if surface == "minimap" then
		if not p.enableMiniMapIcons then
			return nil
		end
	elseif not p.enableMapIcons or (surface == "continent" and p.hideIconsOnContinents) then
		return nil
	end
	return p
end

-- Does Questie draw this kind on this map? Every one of the kind's keys ticked in its Townsfolk menu
-- (QuestieMenu.lua). Show Both With Questie turns this off.
function ns.QuestieDraws(kind, surface)
	if ns.db.questieBoth == true or type(kind) ~= "table" or type(kind.questie) ~= "table" then
		return false
	end
	local ok, yes = pcall(function()
		local p = QuestieOn(surface)
		if not p then
			return false
		end
		for _, key in ipairs(kind.questie) do
			if p.townsfolkConfig[key] ~= true then
				return false
			end
		end
		return true
	end)
	return ok and yes == true
end

-- The professions whose trainers Questie draws on this map: { ["Alchemy"] = true, ... }, or nil for none.
-- Its Profession Trainers menu ticks each profession by its skill line (QuestieProfessions.professionKeys:
-- Alchemy 171 ... Riding 762), and its Known Professions adds the character's own (QuestieMenu.lua,
-- isTracked). Those trainers are left to it, as a whole kind is (Townsfolk.lua).
function ns.QuestieTrainers(surface)
	if ns.db.questieBoth == true or type(ns.PROFESSIONS) ~= "table" then
		return nil
	end
	local ok, set = pcall(function()
		local p = QuestieOn(surface)
		if not p then
			return nil
		end
		local mine = p.townsfolkKnownProfessions == true and ns.MyProfessions() or nil
		local out, any = {}, false
		for _, prof in ipairs(ns.PROFESSIONS) do
			if p.townsfolkConfig[prof.skill or prof.lines[1]] == true or (mine and mine[prof.name]) then
				out[prof.name], any = true, true
			end
		end
		return any and out or nil
	end)
	return ok and set or nil
end

-- Does Map Icons draw this kind on this map: its switch on, and Questie not drawing it there?
function ns.Showing(kind, surface)
	return ns.CellOn(kind, surface) and not ns.QuestieDraws(kind, surface)
end

-- Is the minimap switch of this kind on (a key of ns.KIND: "dungeon", "boat", "flight", ...)?
local function OnMinimap(key)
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

-- Does the minimap show this kind: its switch on, and Questie not drawing it there?
function ns.Wants(key)
	return OnMinimap(key) and not ns.QuestieDraws(ns.KIND[key], "minimap")
end

-- Is any minimap switch on? (The ticker runs then, Questie or not: its choices can change any time.)
function ns.AnyOnMinimap()
	for _, kind in ipairs(ns.KINDS) do
		if OnMinimap(kind.key) then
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
	if not ns.WorldMapOn() then
		table.insert(bits, 1, "Hidden on the world map")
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
	if (key == "folkFaction" or key == "folkProfessions" or key == "forgeTowns" or key == "anvilTowns") and ns.ForgetFolk then
		ns.ForgetFolk() -- (who shows changed: sort them again)
	end
	ns.Redraw()
	if key == "worldMapIcons" then
		for _, P in ipairs(root.PartsOf(ns)) do -- (their pins ask ns.WorldMapOn)
			if P.enabled and type(P.Refresh) == "function" then
				root.TryQuiet(ns, "the parts' pins", P.Refresh)
			end
		end
	end
	if ns.enabled and ns.StartFolk then
		ns.StartFolk() -- (a kind just turned on may need the scan)
	end
end

-- A profession learned or dropped changes who shows with Only For My Professions: redraw then, not on
-- every skill-up (0.49.5).
ns:RegisterEvent("SKILL_LINES_CHANGED", function()
	if ns.ProfessionsChanged and ns.ProfessionsChanged() and ns.db.folkProfessions == true then
		ns.Redraw()
	end
end)

-- A part turned on or off (its own switch, or this one's reaching it): ask the parts again.
function ns.OnPartChanged()
	if ns.enabled then
		ns.Redraw()
	end
end

-- Questie draws townsfolk on the map too. Said once, when Map Icons first shows townsfolk beside it.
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
	ns:Print("Questie shows townsfolk on the map too: a kind Questie draws (its Townsfolk menu) is left to it, so nothing shows twice. To draw Map Icons' as well, turn on Show Both With Questie in Map Icons' settings.")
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
