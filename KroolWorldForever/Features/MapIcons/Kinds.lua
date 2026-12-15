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
--   trainers; "profession": a profession's), objects (exact English object names), or sells (a
--   vendor: an NPC QuestieDB lists as a seller of one of these items, lib.Item.vendors; byClass: a
--   list per class, the player's own). class: only that class (or, a set, those classes) sees the row.
--   ids: the only object entries the kind takes (mailboxes: ns.MAILBOXES); with no objects, it takes them
--   whatever their name (forges and anvils). forProf: the professions that use it (Only For My
--   Professions: shown only to a character with one, as Questie does). townsOnly: the option that keeps it to towns (ns.InTown).
--   questie: the keys of Questie's
--   Townsfolk menu that draw the same kind (all of them on: Questie draws it; MapIcons.lua, QuestieDraws).
--   The item lists are the game's standard vendor goods, each checked against QuestieDB's Forever
--   data with tools/mapicons-data/probe-questiedb.js (2026-12-10: every id has 18 or more sellers).
--
-- Art: the townsfolk and vendors look as Questie draws them (owner, 2026-12-13: "can we match the questie
-- icons?"): the same files as Questie 12.19.1's Townsfolk menu and map icons (QuestieMenu.lua: its texture
-- map, and Interface\Minimap\tracking\<key> for the rest; the vendors by file id), which it draws on
-- Forever; each file is in the client's file list (wago.tools /api/files, 2026-12-13). Where Questie draws
-- its own picture (weapon masters, barbers, meeting stones), or a file the client lacks
-- (portal trainers: Interface\Minimap\vehicle-alliancemageportal is not in the file list), the kind keeps an atlas on
-- the minimap icon sheet (UiTextureAtlas 647, build 71309, the forever atlas list:
-- tools/killvalue-data/cache/<build>/UiTextureAtlasMember.csv), as do the parts' kinds. Forges and anvils
-- take the game's icons Questie's station pictures copy (Spell_Fire_FlameBlades, Smelting's; INV_Hammer_20).
-- A spot can wear its own (Townsfolk.lua, ns.SpotArt): a profession trainer its profession's, a class
-- trainer the class's (Interface\Icons\ClassIcon_<Class>, in the file list).

local _, root = ...
local ns = root.Feature("mapicons")

local TRACK = "Interface\\Minimap\\tracking\\"

ns.GROUPS = { "Dungeons And Travel", "Townsfolk", "Vendors" }

-- Vendor goods (item ids).
ns.SELLS = {
	-- Drink: water, milk and juice.
	drink = { 159, 1179, 1205, 1708, 1645, 8766 },
	-- Food: breads, cheeses, meats, fish, fruit and mushrooms.
	food = {
		4540, 4541, 4542, 4544, 4601, 8950, 2070, 414, 422, 1707, 3927, 8932,
		117, 2287, 3770, 3771, 4599, 8952, 787, 4592, 4593, 4594, 21552, 8957,
		4536, 4537, 4538, 4539, 4602, 8953, 4604, 4605, 4606, 4607, 4608, 8948,
	},
	-- Each class's spell reagents.
	reagent = {
		MAGE = { 17020, 17031, 17032 }, -- Arcane Powder, Runes of Teleportation and Portals
		PRIEST = { 17028, 17029 }, -- Holy and Sacred Candles
		PALADIN = { 21177, 17033 }, -- Symbols of Kings and Divinity
		SHAMAN = { 17030 }, -- Ankh
		DRUID = { 17034, 17035, 17036, 17037, 17038, 17026, 17021 }, -- seeds, Wild Thornroot, Wild Berries
		WARLOCK = { 5565, 16583 }, -- Infernal Stone, Demonic Figurine
		ROGUE = { 5140 }, -- Flash Powder
	},
	-- Poison makings: Dust of Decay, Essence of Pain, Deathweed, Essence of Agony, Dust of Deterioration
	-- (not the vials, which every trade vendor sells).
	poison = { 2928, 2930, 5173, 8923, 8924 },
	-- Arrows and shot.
	ammo = { 2512, 2515, 3030, 11285, 2516, 2519, 3033, 11284 },
	-- Bags: Small Brown Pouch, Heavy Brown Bag, Brown Leather Satchel, Huge Brown Sack.
	bags = { 4496, 4497, 4498, 4499 },
	-- Healing and mana potions (Lesser to Superior; Minor and Major have no seller on Forever's data).
	potion = { 858, 929, 1710, 3928, 2455, 3385, 3827, 6149, 13443 },
	-- Thread, dyes, flux, salt and spices, vials, rods, wood and stocks.
	trade = {
		2320, 2321, 4291, 8343, 14341, 2324, 2325, 2604, 4340, 6260, 2880, 3466, 4289,
		2678, 2692, 3713, 3371, 3372, 8925, 18256, 6217, 4470, 4471, 4399, 4400,
	},
}

-- Mailboxes: the object entries Questie draws as mailboxes on Forever (Questie 12.19.1,
-- Modules/QuestieMenu/Mailboxes.lua, its list for every game but Mists: "SELECT entry from
-- gameobject_template WHERE name = 'Mailbox'"; Questie is GPL-3.0). QuestieDB names 149 objects
-- "Mailbox", 73 of them later entries that are not in Forever: Stormwind had 42 mailboxes where Questie
-- draws its 4, and the owner's map shows Questie's are right (2026-12-13). 54 spawns, every entry in
-- QuestieDB's Forever data.
ns.MAILBOXES = {}
for _, id in ipairs({
	32349, 142075, 142089, 142093, 142094, 142095, 142102, 142103, 142109, 142110, 142111, 142117, 142119, 143981,
	143982, 143983, 143984, 143985, 143986, 143987, 143988, 143989, 143990, 144011, 144112, 144125, 144126, 144127,
	144128, 144129, 144131, 153578, 153716, 157637, 163313, 163645, 164618, 164840, 171556, 171699, 171752, 173047,
	173221, 176319, 176324, 176404, 177044, 178864, 179895, 179896, 180451, 181236, 181639, 187260, 188123,
}) do
	ns.MAILBOXES[id] = true
end

-- Forges and anvils: Questie's lists (Questie 12.19.1, Modules/Map/ProfessionStations.lua, every game's
-- entries; GPL-3.0), kept to those with spawns in QuestieDB's Forever data (2026-12-13: 68 forges,
-- 160 anvils). Every object QuestieDB names "Forge" or "Anvil" is on them; they add a few named
-- otherwise. Forever's recipes say who needs them (SpellCastingRequirements.RequiresSpellFocus, build
-- 71309: an anvil, focus 1, for Blacksmithing and Engineering; a forge, focus 3, for Mining's smelting).
local function Set(list)
	local out = {}
	for _, id in ipairs(list) do
		out[id] = true
	end
	return out
end
-- Moonwells, for a tailor's Mooncloth: Questie's list (the same file), kept to those with Forever spawns
-- (2026-12-13: 16 entries, 29 spawns, Kalimdor's and Stormwind's). Its Alchemy Labs are left out: all 4
-- spawns stand in Scholomance and Blackwing Lair, which have no open-world map.
ns.MOONWELLS = Set({
	19549, 19550, 19551, 19552, 20806, 148501, 174795, 400010, 177272, 177273, 177275, 177277, 177278, 177279,
	177280, 177281,
})
ns.FORGES = Set({
	1685, 1743, 1745, 1749, 1797, 1896, 2015, 2573, 2575, 2727, 2728, 3223, 4090, 17190,
	19902, 20738, 20986, 21679, 23304, 23305, 24745, 24746, 34571, 34572, 38491, 50831, 50983, 50984,
	50985, 51949, 52175, 52176, 56897, 92490, 113754, 130668, 138317, 141838, 141841, 142078, 144133, 147285,
	148960, 152034, 152042, 152045, 153459, 169969, 171716, 171717, 173063, 173064, 173095, 174045, 175144, 175851,
	176509, 176895, 178684, 179844, 179863, 179886, 179924, 180913, 181130, 184617, 186630, 617854,
})
ns.ANVILS = Set({
	1744, 1748, 1796, 1897, 2010, 2014, 2572, 2574, 2726, 2729, 3187, 3222, 4087, 4088,
	4089, 17191, 19874, 20689, 20739, 21678, 21701, 23302, 23303, 32570, 32571, 32572, 32573, 32574,
	32578, 32580, 32581, 32582, 32583, 32584, 32585, 32590, 32591, 32592, 32593, 32594, 32595, 32596,
	32847, 32848, 32849, 32850, 32851, 32852, 34025, 34026, 34027, 34028, 34029, 34030, 34031, 34032,
	34033, 34034, 34035, 34036, 34037, 34038, 38492, 38493, 38494, 38495, 40303, 50468, 50830, 51702,
	51703, 51704, 51705, 51706, 51707, 51948, 61035, 61036, 77813, 92419, 92489, 104555, 113753, 123244,
	130666, 130667, 138316, 141839, 141840, 142077, 144132, 146441, 147036, 147037, 147038, 147039, 147040, 147041,
	147042, 147043, 147044, 147045, 147046, 147047, 147048, 147049, 147279, 147282, 147283, 147284, 147786, 147787,
	147792, 147793, 148956, 148957, 148958, 148959, 152032, 152033, 152041, 152046, 153240, 153460, 161489, 169966,
	169968, 171713, 171714, 171715, 172911, 173065, 173066, 173094, 175078, 175145, 175383, 175743, 175744, 175852,
	176508, 176894, 178685, 179391, 179392, 179393, 179394, 179395, 179396, 179397, 179862, 179864, 179887, 180914,
	181131, 181234, 181596, 184616, 186631, 617856,
})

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
	{ key = "flight", label = "Flight Masters", atlas = TRACK .. "flightmaster", group = 2, flag = "FLIGHT_MASTER", on = true, questie = { "Flight Master" } },
	{ key = "inn", label = "Innkeepers", atlas = TRACK .. "innkeeper", group = 2, flag = "INNKEEPER", on = true, questie = { "Innkeeper" } },
	{ key = "bank", label = "Bankers", atlas = TRACK .. "banker", group = 2, flag = "BANKER", questie = { "Banker" } },
	{ key = "auction", label = "Auctioneers", atlas = TRACK .. "auctioneer", group = 2, flag = "AUCTIONEER", questie = { "Auctioneer" } },
	{ key = "mail", label = "Mailboxes", atlas = TRACK .. "mailbox", group = 2, ids = ns.MAILBOXES, on = true, questie = { "Mailbox" } },
	{ key = "transmog", label = "Transmogrifiers", atlas = TRACK .. "transmogrifier", group = 2, flag = "TRANSMOGRIFIER", questie = { "Transmogrifier" } },
	{ key = "repair", label = "Repair", atlas = TRACK .. "repair", group = 2, flag = "REPAIR", questie = { "Repair" } },
	{
		key = "classTrainer",
		label = "Class Trainers",
		atlas = TRACK .. "class",
		group = 2,
		trainer = "class",
		on = true,
		questie = { "Class Trainer" },
		tip = "Your class's trainers; a hunter's pet trainers and a warlock's demon trainers too.",
	},
	{
		key = "profTrainer",
		label = "Profession Trainers",
		atlas = TRACK .. "profession",
		group = 2,
		trainer = "profession",
		on = true,
		tip = "Every profession's trainers and the riding trainers, or only your professions' with Only For My Professions (riding trainers stay). Each in its profession's icon.",
	},
	{ key = "weapon", label = "Weapon Masters", atlas = "Interface\\Icons\\Ability_DualWield", group = 2, title = "Weapon Master", questie = { "Weapon Master" } },
	{ key = "battle", label = "Battlemasters", atlas = TRACK .. "battlemaster", group = 2, flag = "BATTLEMASTER", questie = { "Battlemaster" } },
	{ key = "barber", label = "Barbers", atlas = "barbershop-32x32", group = 2, flag = "BARBER", questie = { "Barber" } },
	{ key = "spirit", label = "Spirit Healers", atlas = "Interface\\raidframe\\raid-icon-rez", group = 2, flag = "SPIRIT_HEALER", questie = { "Spirit Healer" } },
	-- (Forges: Smelting's icon; anvils: Questie's, a smith's hammer.)
	{
		key = "forge",
		label = "Forges",
		atlas = "Interface\\Icons\\Spell_Fire_FlameBlades",
		group = 2,
		ids = ns.FORGES,
		forProf = { "Mining" },
		townsOnly = "forgeTowns",
		questie = { "Forge" },
		tip = "For smelting. With Only For My Professions, only a miner sees them; with Forges Only In Towns, only those in towns and cities.",
	},
	{
		key = "anvil",
		label = "Anvils",
		atlas = "Interface\\Icons\\INV_Hammer_20",
		group = 2,
		ids = ns.ANVILS,
		forProf = { "Blacksmithing", "Engineering" },
		townsOnly = "anvilTowns",
		questie = { "Anvil" },
		tip = "For blacksmiths and engineers. With Only For My Professions, only they see them; with Anvils Only In Towns, only those in towns and cities.",
	},
	{
		key = "moonwell",
		label = "Moonwells",
		atlas = "Interface\\Icons\\INV_Fabric_Moonrag_01",
		group = 2,
		ids = ns.MOONWELLS,
		forProf = { "Tailoring" },
		questie = { "Moonwell" },
		tip = "For a tailor's Mooncloth. With Only For My Professions, only a tailor sees them.",
	},
	{ key = "meeting", label = "Meeting Stones", atlas = "warlockportal-yellow-32x32", group = 2, objects = { "Meeting Stone" }, on = true, questie = { "Meeting Stones" } },
	{ key = "stable", label = "Stable Masters", atlas = TRACK .. "stablemaster", group = 2, flag = "STABLEMASTER", class = "HUNTER", questie = { "Stable Master" } },
	{ key = "portalTrainer", label = "Portal Trainers", atlas = "mageportalalliance", group = 2, title = "Portal Trainer", class = "MAGE", questie = { "Portal Trainer" } },
	-- Vendors: by what they sell.
	{ key = "food", label = "Food", atlas = 133964, group = 3, sells = "food", questie = { "Food" }, tip = "Vendors of bread, cheese, meat, fish, fruit and mushrooms (a hunter's pet food too)." },
	{ key = "drink", label = "Drink", atlas = 134712, group = 3, sells = "drink", questie = { "Drink" }, tip = "Vendors of water, milk and juice." },
	-- (Food, drink, bags, potions and trade supplies: the item icons Questie draws for them, by file id.)
	{ key = "bags", label = "Bags", atlas = 133634, group = 3, sells = "bags", questie = { "Bags" }, tip = "Vendors of the four brown bags, 6 to 12 slots." },
	{ key = "potion", label = "Potions", atlas = 134831, group = 3, sells = "potion", questie = { "Potions" }, tip = "Vendors of healing and mana potions." },
	{
		key = "reagent",
		label = "Reagents",
		atlas = TRACK .. "reagents",
		group = 3,
		sells = "reagent",
		byClass = true,
		questie = { "Reagents" },
		class = { MAGE = true, PRIEST = true, PALADIN = true, SHAMAN = true, DRUID = true, WARLOCK = true, ROGUE = true },
		tip = "Vendors of your class's reagents.",
	},
	{ key = "poison", label = "Poisons", atlas = TRACK .. "poisons", group = 3, sells = "poison", class = "ROGUE", questie = { "Poisons" }, tip = "Vendors of poison makings." },
	{
		key = "ammo",
		label = "Arrows And Shot",
		atlas = TRACK .. "ammunition",
		group = 3,
		sells = "ammo",
		class = { HUNTER = true, WARRIOR = true, ROGUE = true },
		questie = { "Ammo" },
	},
	{
		key = "trade",
		label = "Trade Supplies",
		atlas = 132912,
		group = 3,
		sells = "trade",
		questie = { "Trade Goods" },
		tip = "Vendors of thread, dyes, flux, spices, vials and the like.",
	},
}

-- A kind's art is an atlas, a texture file ("Interface\\Minimap\\tracking\\mailbox") or an item icon (a file id,
-- or "Interface\\Icons\\..."): put it on a texture, or inline. On a map an item icon keeps its dark border, as
-- Questie's do, so it reads as an icon on the parchment (owner's screenshots, 2026-12-13); inline, in a line of
-- text, its border is cropped.
local function IsFile(art)
	return type(art) == "number" or (type(art) == "string" and art:find("^Interface\\") ~= nil)
end
local function IsIcon(art)
	return type(art) == "number" or (type(art) == "string" and art:lower():find("^interface\\icons\\") ~= nil)
end
function ns.SetArt(tex, art)
	if IsFile(art) then
		tex:SetTexture(art)
		tex:SetTexCoord(0, 1, 0, 1) -- (whole: an item icon keeps its border on the map)
	else
		tex:SetAtlas(art)
	end
end
function ns.InlineArt(art, size)
	if IsFile(art) then
		return root.UI.InlineIcon(art, size, not IsIcon(art))
	end
	return root.UI.InlineAtlas(art, size)
end

ns.KIND = {}
for _, k in ipairs(ns.KINDS) do
	ns.KIND[k.key] = k
end

-- The world map size and opacity ranges of a townsfolk kind.
ns.FOLK_SIZE = { min = 8, max = 32, step = 2, default = 12 } -- (12 since 0.49.0: Questie draws its at about 10)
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

-- The character's class token ("MAGE"), read once it answers (it never changes in a session).
local myClass
function ns.MyClass()
	if myClass or type(UnitClass) ~= "function" then
		return myClass
	end
	local ok, _, token = pcall(UnitClass, "player")
	if ok and not (issecretvalue and issecretvalue(token)) and type(token) == "string" then
		myClass = token
	end
	return myClass
end

-- Is a townsfolk kind for this character's class (a class-only row)?
function ns.ForMyClass(kind)
	if not kind.class then
		return true
	end
	local token = ns.MyClass()
	if not token then
		return false
	end
	if type(kind.class) == "table" then
		return kind.class[token] == true
	end
	return token == kind.class
end

-- The items a vendor kind is found by, for this character: a list of item ids, or nil.
function ns.SellsFor(kind)
	local list = kind.sells and ns.SELLS[kind.sells]
	if type(list) ~= "table" then
		return nil
	end
	if kind.byClass then
		local token = ns.MyClass()
		return token and list[token] or nil
	end
	return list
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
