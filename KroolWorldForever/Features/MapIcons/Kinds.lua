-- Map Icons' kinds: every row of its grid (docs/features/mapicons.md, "The full plan"). Each kind has
-- five cells: Zone Maps, Continent Maps, Minimap, Size and Opacity, each an option of one feature.
--
-- part kinds: drawn by a part (Dungeon Entrances, Boats And Zeppelins), whose own options hold the
--   world map cells (cells = { zone =, continent =, size =, alpha = } name its option keys; a kind
--   without one has no such cell). The minimap cell is Map Icons' own option (minimap =).
-- townsfolk kinds: drawn by Map Icons itself (Townsfolk.lua) from QuestieDB. Their five options are
--   made here (<key>Zone, <key>Continent, <key>Minimap, <key>Size, <key>Alpha), kept off Blizzard's
--   page (hidden) and set in the grid. How each is found: flag (an NPC flag in QuestieDB's
--   Enum.npcFlags), title (an NPC's exact English subtitle), trainer ("class": the player's class's
--   trainers; "profession": a profession's), or objects (exact English object names). class: only
--   that class sees the row.
--
-- Atlases: all on the minimap icon sheet (UiTextureAtlas 647, build 71309, the forever atlas list:
-- tools/killvalue-data/cache/<build>/UiTextureAtlasMember.csv), the sheet of Boats And Zeppelins'
-- "flightmasterferry", which is seen in the game. Questie draws the same pictures on Forever from
-- Interface\Minimap\tracking (the owner's screenshot of its menu, 2026-12-10).

local _, root = ...
local ns = root.Feature("mapicons")

ns.GROUPS = { "Dungeons And Travel", "Townsfolk" }

ns.KINDS = {
	-- Dungeons And Travel: the parts' kinds.
	{
		key = "dungeon",
		label = "Dungeons",
		atlas = "dungeon",
		group = 1,
		part = "entrances",
		cells = { zone = "dungeonZone", continent = "dungeonContinent", size = "dungeonSize", alpha = "dungeonAlpha" },
		minimap = "minimapDungeons",
	},
	{
		key = "raid",
		label = "Raids",
		atlas = "raid",
		group = 1,
		part = "entrances",
		cells = { zone = "raidZone", continent = "raidContinent", size = "raidSize", alpha = "raidAlpha" },
		minimap = "minimapRaids",
	},
	{
		key = "boat",
		label = "Boats, Zeppelins And Airships",
		atlas = "flightmasterferry",
		group = 1,
		part = "transports",
		cells = { zone = "zone", continent = "continent", size = "size", alpha = "alpha" },
		minimap = "minimapBoats",
	},
	{
		key = "portal",
		label = "Portals And The Tram",
		atlas = "mageportalalliance",
		group = 1,
		part = "transports",
		cells = { zone = "portals" },
		minimap = "minimapPortals",
		tip = "Zone maps only: they stand in cities. Their size and opacity are the boats'.",
	},
	-- Townsfolk: QuestieDB's NPCs and objects.
	{ key = "flight", label = "Flight Masters", atlas = "flightmaster", group = 2, flag = "FLIGHT_MASTER", on = true },
	{ key = "inn", label = "Innkeepers", atlas = "innkeeper", group = 2, flag = "INNKEEPER", on = true },
	{ key = "bank", label = "Bankers", atlas = "banker", group = 2, flag = "BANKER", on = true },
	{ key = "auction", label = "Auctioneers", atlas = "auctioneer", group = 2, flag = "AUCTIONEER", on = true },
	{ key = "mail", label = "Mailboxes", atlas = "mailbox", group = 2, objects = { "Mailbox" }, on = true },
	{ key = "transmog", label = "Transmogrifiers", atlas = "poi-transmogrifier", group = 2, flag = "TRANSMOGRIFIER", on = true },
	{ key = "repair", label = "Repair", atlas = "repair", group = 2, flag = "REPAIR" },
	{ key = "classTrainer", label = "Class Trainers", atlas = "class", group = 2, trainer = "class", tip = "Your class's trainers." },
	{
		key = "profTrainer",
		label = "Profession Trainers",
		atlas = "profession",
		group = 2,
		trainer = "profession",
		tip = "Every profession's trainers, or only yours with Only Trainers Of My Professions.",
	},
	{ key = "weapon", label = "Weapon Masters", atlas = "class", group = 2, title = "Weapon Master" },
	{ key = "battle", label = "Battlemasters", atlas = "battlemaster", group = 2, flag = "BATTLEMASTER" },
	{ key = "barber", label = "Barbers", atlas = "barbershop-32x32", group = 2, flag = "BARBER" },
	{ key = "spirit", label = "Spirit Healers", atlas = "poi-graveyard-neutral", group = 2, flag = "SPIRIT_HEALER" },
	{ key = "forge", label = "Forges And Anvils", atlas = "upgradeitem-32x32", group = 2, objects = { "Forge", "Anvil" } },
	{ key = "meeting", label = "Meeting Stones", atlas = "warlockportal-yellow-32x32", group = 2, objects = { "Meeting Stone" } },
	{ key = "stable", label = "Stable Masters", atlas = "stablemaster", group = 2, flag = "STABLEMASTER", class = "HUNTER" },
	{ key = "portalTrainer", label = "Portal Trainers", atlas = "mageportalalliance", group = 2, title = "Portal Trainer", class = "MAGE" },
}

ns.KIND = {}
for _, k in ipairs(ns.KINDS) do
	ns.KIND[k.key] = k
end

-- The world map size and opacity ranges of a townsfolk kind.
ns.FOLK_SIZE = { min = 8, max = 32, step = 2, default = 16 }
ns.FOLK_ALPHA = { min = 10, max = 100, step = 10, default = 100 }

-- The option a cell of a kind is: its feature and key, or nil for a kind without that cell.
-- cell: "zone", "continent", "minimap", "size" or "alpha".
function ns.Cell(kind, cell)
	if kind.part then
		if cell == "minimap" then
			return ns, kind.minimap
		end
		local key = kind.cells and kind.cells[cell]
		local P = key and root.features[kind.part]
		if P then
			return P, key
		end
		return nil
	end
	return ns, kind.key .. cell:sub(1, 1):upper() .. cell:sub(2)
end

-- Is a townsfolk kind for this character's class (a class-only row)?
function ns.ForMyClass(kind)
	if not kind.class then
		return true
	end
	if type(UnitClass) ~= "function" then
		return false
	end
	local ok, _, token = pcall(UnitClass, "player")
	return ok and token == kind.class
end

-- Map Icons' options for the townsfolk: five per kind, none on Blizzard's page (the grid sets them).
function ns.FolkOptions()
	local out = {}
	for _, k in ipairs(ns.KINDS) do
		if not k.part then
			out[#out + 1] = { key = k.key .. "Zone", type = "toggle", hidden = true, label = k.label .. " On Zone Maps", default = k.on and true or false }
			out[#out + 1] = { key = k.key .. "Continent", type = "toggle", hidden = true, label = k.label .. " On Continent Maps", default = false }
			out[#out + 1] = { key = k.key .. "Minimap", type = "toggle", hidden = true, label = k.label .. " On The Minimap", default = false }
			out[#out + 1] = {
				key = k.key .. "Size",
				type = "range",
				hidden = true,
				label = k.label .. " Size",
				default = ns.FOLK_SIZE.default,
				min = ns.FOLK_SIZE.min,
				max = ns.FOLK_SIZE.max,
				step = ns.FOLK_SIZE.step,
			}
			out[#out + 1] = {
				key = k.key .. "Alpha",
				type = "range",
				hidden = true,
				label = k.label .. " Opacity",
				default = ns.FOLK_ALPHA.default,
				min = ns.FOLK_ALPHA.min,
				max = ns.FOLK_ALPHA.max,
				step = ns.FOLK_ALPHA.step,
			}
		end
	end
	return out
end
