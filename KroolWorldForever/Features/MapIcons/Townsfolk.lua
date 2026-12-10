-- Map Icons' townsfolk: flight masters, innkeepers, bankers, mailboxes, trainers and the rest of
-- Kinds.lua's townsfolk rows, from QuestieDB (docs/features/mapicons.md, "The full plan").
--
-- QuestieDB is read through root.QuestieDB() and never copied. Its NPCs are matched by their flags
-- (lib.Enum.npcFlags, which has Forever's own TRANSMOGRIFIER bit) or their English subtitle
-- (GetRaw: base data, not the player's language), its objects by their English name. A spawn is a
-- spot on its zone's map, 0 to 100, by area id; Zones.lua (generated from Forever's own map table)
-- puts it in the world.
--
-- The scan reads every NPC and object once per session, ns.FOLK_SLICE ids a frame on one ticker,
-- and only once a townsfolk kind is on. Who shows is decided when drawn (faction, class, the
-- player's professions), so a switch needs no new scan.
--
-- World map pins are our own frames on the map's canvas, placed as Dungeon Entrances' are, under
-- the parts' pins. A click puts the game's map pin on one (the player's click, as /kwb go does); a
-- right-click zooms out, as the map's own would. On OpenMap's map they step aside.

local _, root = ...
local ns = root.Feature("mapicons")

ns.FOLK_SLICE = 250 -- QuestieDB ids read per frame of the scan (about 2 ms in the client)
ns.FOLK_LEVEL = 2050 -- world map frame level: over the map's own points (2000), under the parts' (2100)

local GREY = "|cffaaaaaa"
local RED = "|cffff5555"

local Maps = root.Map

local function Secret(v)
	return issecretvalue ~= nil and issecretvalue(v) and true or false
end

local function Num(v)
	return type(v) == "number" and v == v and not Secret(v)
end

-- Has a flag set this bit? (Arithmetic: the masks pass 2^31.)
local function Has(flags, bit)
	return Num(flags) and Num(bit) and bit > 0 and math.floor(flags / bit) % 2 == 1
end

-- ---------------------------------------------------------------- matching

local CLASS_NAME = {
	WARRIOR = "Warrior",
	PALADIN = "Paladin",
	HUNTER = "Hunter",
	ROGUE = "Rogue",
	PRIEST = "Priest",
	SHAMAN = "Shaman",
	MAGE = "Mage",
	WARLOCK = "Warlock",
	DRUID = "Druid",
}

-- Profession trainers by their English subtitle: { profession, skill line id, words }.
ns.PROFESSIONS = {
	{ "Alchemy", 171, { "Alchemist", "Alchemy" } },
	{ "Blacksmithing", 164, { "Blacksmith", "Armorsmith", "Armor Crafter", "Weapon Crafter" } },
	{ "Enchanting", 333, { "Enchanter", "Enchanting" } },
	{ "Engineering", 202, { "Engineer" } },
	{ "Herbalism", 182, { "Herbalist", "Herbalism" } },
	{ "Leatherworking", 165, { "Leatherworker", "Leatherworking" } },
	{ "Mining", 186, { "Miner", "Mining" } },
	{ "Skinning", 393, { "Skinner", "Skinning" } },
	{ "Tailoring", 197, { "Tailor" } },
	{ "Cooking", 185, { "Cook", "Chef" } },
	{ "Fishing", 356, { "Fisherman", "Fishing" } },
	{ "First Aid", 129, { "First Aid", "Physician", "Medic", "Surgeon", "Doctor" } },
}

-- The profession an English trainer subtitle names, or nil.
function ns.ProfessionOf(title)
	if type(title) ~= "string" then
		return nil
	end
	for _, p in ipairs(ns.PROFESSIONS) do
		for _, w in ipairs(p[3]) do
			if title:find(w, 1, true) then
				return p[1]
			end
		end
	end
	return nil
end

-- Which townsfolk kinds an NPC is: a list of kind keys (and its profession, for a profession
-- trainer). flags: its npcFlags; title: its English subtitle.
function ns.FolkKindsOf(flags, title, enum)
	local out, prof = {}, nil
	local trainer = Has(flags, enum.TRAINER)
	for _, k in ipairs(ns.KINDS) do
		if not k.part then
			local hit = false
			if k.flag then
				hit = Has(flags, enum[k.flag])
			elseif k.title then
				hit = title == k.title
			elseif k.trainer == "class" then
				hit = trainer and type(title) == "string" and title:match("^(%a+) Trainer$") ~= nil and CLASS_NAME[title:match("^(%a+) Trainer$"):upper()] ~= nil
			elseif k.trainer == "profession" then
				prof = trainer and ns.ProfessionOf(title) or nil
				hit = prof ~= nil
			end
			if hit then
				out[#out + 1] = k.key
			end
		end
	end
	return out, prof
end

-- Object kinds by exact English name: { ["Mailbox"] = "mail", ... }.
local function ObjectKinds()
	local by = {}
	for _, k in ipairs(ns.KINDS) do
		for _, name in ipairs(k.objects or {}) do
			by[name] = k.key
		end
	end
	return by
end

-- ---------------------------------------------------------------- places

-- A QuestieDB spawn (area id, x and y from 0 to 100) in the world: continent, x, y, or nil where
-- Zones.lua has no open-world map for the area (a dungeon's own, the tram).
function ns.WorldOf(area, sx, sy)
	local z = type(ns.Zones) == "table" and ns.Zones[area]
	if type(z) ~= "table" or not Num(sx) or not Num(sy) or sx < 0 or sy < 0 then
		return nil
	end
	local u, v = sx / 100, sy / 100
	return z.continent, z.top - v * (z.top - z.bottom), z.left - u * (z.left - z.right)
end

-- ---------------------------------------------------------------- the scan

local found -- { [kind key] = { spot, ... } } once the scan is done
local scan -- the scan under way: { lib, enum, ids, i, phase, out, objects }
ns.folkMissing = nil -- true: a townsfolk kind is on and QuestieDB is not there

function ns.FolkFound()
	return found
end

function ns.FolkScanning()
	return scan ~= nil
end

-- Is any townsfolk kind on anywhere (so the scan is needed)?
function ns.AnyFolkOn()
	for _, k in ipairs(ns.KINDS) do
		if not k.part and ns.ForMyClass(k) then
			if ns.CellOn(k, "zone") or ns.CellOn(k, "continent") or ns.CellOn(k, "minimap") then
				return true
			end
		end
	end
	return false
end

local function Read(fn, id)
	if type(fn) ~= "function" then
		return nil
	end
	local ok, v = pcall(fn, id)
	if ok and not Secret(v) then
		return v
	end
	return nil
end

local function Raw(entity, id, key)
	if type(entity.GetRaw) == "function" then
		local ok, v = pcall(entity.GetRaw, id, key)
		if ok and v ~= nil and not Secret(v) then
			return v
		end
	end
	return Read(entity[key], id)
end

-- Every spawn of one NPC or object, as spots of each of its kinds.
local function AddSpots(out, kinds, base, spawns)
	if type(spawns) ~= "table" then
		return
	end
	for area, list in pairs(spawns) do
		if type(list) == "table" then
			for _, at in ipairs(list) do
				if type(at) == "table" then
					local continent, x, y = ns.WorldOf(area, at[1], at[2])
					if continent then
						for _, key in ipairs(kinds) do
							local spot = { kind = key, continent = continent, x = x, y = y, area = area }
							for k, v in pairs(base) do
								spot[k] = v
							end
							out[key] = out[key] or {}
							table.insert(out[key], spot)
						end
					end
				end
			end
		end
	end
end

local function NpcStep(s, id)
	local lib = s.lib
	local flags = Read(lib.Npc.npcFlags, id)
	if not Num(flags) or flags <= 0 then
		return
	end
	local title = Raw(lib.Npc, id, "subName")
	local kinds, prof = ns.FolkKindsOf(flags, type(title) == "string" and title or nil, s.enum)
	local sells = s.sellers[id]
	if sells then
		for _, k in ipairs(ns.KINDS) do
			if sells[k.key] then
				kinds[#kinds + 1] = k.key
			end
		end
	end
	if #kinds == 0 then
		return
	end
	local side = Read(lib.Npc.friendlyToFaction, id)
	local base = {
		id = id,
		npc = true,
		name = Read(lib.Npc.name, id),
		title = Read(lib.Npc.subName, id), -- (in the player's language, for the tooltip)
		side = type(side) == "string" and side or nil,
		prof = prof,
		classOf = type(title) == "string" and title:match("^(%a+) Trainer$") or nil, -- (English: "Mage")
	}
	AddSpots(s.out, kinds, base, Read(lib.Npc.spawns, id))
end

local function ObjectStep(s, id)
	local lib = s.lib
	local key = s.objects[Raw(lib.Object, id, "name") or ""]
	if not key then
		return
	end
	AddSpots(s.out, { key }, { id = id, object = true, name = Read(lib.Object.name, id) }, Read(lib.Object.spawns, id))
end

local function Finish()
	local s = scan
	scan = nil
	if s and s.ticker and type(s.ticker.Cancel) == "function" then
		s.ticker:Cancel()
	end
	if s then
		found = s.out
		ns.Redraw()
	end
end

-- One frame's slice of the scan: NPCs, then objects.
function ns.FolkStep()
	local s = scan
	if not s then
		return
	end
	local stop = s.i + ns.FOLK_SLICE
	while s.i < stop do
		s.i = s.i + 1
		local id = s.ids[s.i]
		if id == nil then
			if s.phase == "npc" then
				s.phase, s.i = "object", 0
				local ok, ids = pcall(s.lib.Object.GetAllIds)
				s.ids = ok and type(ids) == "table" and ids or {}
				stop = ns.FOLK_SLICE
			else
				Finish()
				return
			end
		elseif s.phase == "npc" then
			NpcStep(s, id)
		else
			ObjectStep(s, id)
		end
	end
end

local function Tick()
	local ok = root.Try(ns, "reading the townsfolk", ns.FolkStep)
	if not ok and scan then
		Finish() -- (an error: keep what was read rather than try every frame)
	end
end

-- Who sells each vendor kind's goods: { [npc id] = { [kind key] = true } }, from QuestieDB's item
-- sellers (a few dozen items: read at once).
local function Sellers(lib)
	local out = {}
	if type(lib.Item) ~= "table" or type(lib.Item.vendors) ~= "function" then
		return out
	end
	for _, kind in ipairs(ns.KINDS) do
		for _, item in ipairs(ns.SellsFor(kind) or {}) do
			local list = Read(lib.Item.vendors, item)
			if type(list) == "table" then
				for _, npc in ipairs(list) do
					if Num(npc) then
						out[npc] = out[npc] or {}
						out[npc][kind.key] = true
					end
				end
			end
		end
	end
	return out
end

-- Begins the scan, or notes that QuestieDB is not there to read.
local function Begin()
	local lib = root.QuestieDB()
	local qenum = type(lib) == "table" and lib.Enum -- (QuestieDB's own enums, not the client's Enum)
	local flags = type(qenum) == "table" and qenum.npcFlags or nil
	if type(flags) ~= "table" or type(lib.Npc) ~= "table" or type(lib.Object) ~= "table" then -- (flags first: nil when lib is)
		ns.folkMissing = true
		return
	end
	ns.folkMissing = nil
	local ok, ids = pcall(lib.Npc.GetAllIds)
	scan = { lib = lib, enum = flags, ids = ok and type(ids) == "table" and ids or {}, i = 0, phase = "npc", out = {}, objects = ObjectKinds(), sellers = Sellers(lib) }
	if type(C_Timer) == "table" and type(C_Timer.NewTicker) == "function" then
		scan.ticker = C_Timer.NewTicker(0.01, Tick)
	else
		while scan do
			ns.FolkStep()
		end
	end
end

-- Starts the scan when a townsfolk kind is on and nothing is read yet.
function ns.StartFolk()
	if not ns.enabled or found or scan or not ns.AnyFolkOn() then
		ns.folkMissing = nil
		return
	end
	Begin()
end

-- The scan, even with no townsfolk kind on (a /kwmap <kind> question).
function ns.StartFolkNow()
	if found or scan or not ns.enabled then
		return
	end
	Begin()
end

function ns.StopFolk()
	if scan and scan.ticker and type(scan.ticker.Cancel) == "function" then
		scan.ticker:Cancel()
	end
	scan = nil
	ns.HideFolkPins()
end

-- A switch changed who shows: the world map's places are worked out again.
function ns.ForgetFolk()
	ns.folkPlaces = {}
end
ns.folkPlaces = {}

-- ---------------------------------------------------------------- who shows

local function MySide()
	if type(UnitFactionGroup) ~= "function" then
		return nil
	end
	local ok, group = pcall(UnitFactionGroup, "player")
	if not ok or Secret(group) then
		return nil
	end
	return group == "Alliance" and "A" or group == "Horde" and "H" or nil
end

-- Is a spot's NPC on the other side ("A" or "H", and not both)?
function ns.Hostile(spot)
	local mine = MySide()
	return mine ~= nil and (spot.side == "A" or spot.side == "H") and spot.side ~= mine
end

local myProfs, myProfsAt = nil, nil
-- The professions this character has: { ["Alchemy"] = true, ... }, or nil when the client will not say.
function ns.MyProfessions()
	local now = type(GetTime) == "function" and GetTime() or 0
	if myProfs and myProfsAt and now - myProfsAt < 30 then
		return myProfs
	end
	local S = type(C_SkillInfo) == "table" and C_SkillInfo or nil
	if not S or type(S.GetSkillLineInfoByID) ~= "function" then
		return nil
	end
	myProfs, myProfsAt = {}, now
	for _, p in ipairs(ns.PROFESSIONS) do
		local ok, info = pcall(S.GetSkillLineInfoByID, p[2])
		if ok and type(info) == "table" and Num(info.rank) and info.rank > 0 then
			myProfs[p[1]] = true
		end
	end
	return myProfs
end

-- Does a spot show, by the switches that are not per map (faction, class, professions)?
function ns.FolkShows(spot)
	local kind = ns.KIND[spot.kind]
	if not kind or not ns.ForMyClass(kind) then
		return false
	end
	if ns.db.folkFaction ~= false and ns.Hostile(spot) then
		return false
	end
	if kind.trainer == "class" then
		local ok, _, token = false, nil, nil
		if type(UnitClass) == "function" then
			ok, _, token = pcall(UnitClass, "player")
		end
		local mine = ok and not Secret(token) and CLASS_NAME[token] or nil
		return mine ~= nil and spot.classOf == mine
	end
	if kind.trainer == "profession" and ns.db.folkProfessions == true then
		local mine = ns.MyProfessions()
		return mine == nil or (spot.prof ~= nil and mine[spot.prof] == true)
	end
	return true
end

-- The kind's look: atlas, size, alpha (0 to 1).
function ns.FolkStyle(kind)
	local size = tonumber(ns.db[kind.key .. "Size"]) or ns.FOLK_SIZE.default
	local alpha = math.max(0.1, math.min(1, (tonumber(ns.db[kind.key .. "Alpha"]) or 100) / 100))
	return kind.atlas, size, alpha
end

-- ---------------------------------------------------------------- the minimap

-- For the minimap (Minimap.lua): every spot of a kind want(key) takes, that shows.
function ns.FolkMinimapPins(want)
	local out = {}
	if not found then
		return out
	end
	for _, kind in ipairs(ns.KINDS) do
		if not kind.part and want(kind.key) then
			local atlas, _, alpha = ns.FolkStyle(kind)
			for _, spot in ipairs(found[kind.key] or {}) do
				if ns.FolkShows(spot) then
					out[#out + 1] = {
						continent = spot.continent,
						x = spot.x,
						y = spot.y,
						atlas = atlas,
						alpha = alpha,
						kind = kind.key, -- (its nearest can wait on the edge)
						level = -1, -- (under the parts' icons)
						tip = function(owner)
							ns.FolkTip(owner, spot, false)
						end,
					}
				end
			end
		end
	end
	return out
end

-- ---------------------------------------------------------------- tooltips and the map pin

local function ZoneName(spot)
	local z = type(ns.Zones) == "table" and ns.Zones[spot.area]
	local info = z and Maps.Info(z.ui)
	return info and type(info.name) == "string" and info.name or nil
end

-- How far the player is from a spot, in yards, or nil (another continent, or unknown).
function ns.YardsTo(spot)
	local continent, px, py = ns.PlayerWorld()
	if not continent or continent ~= spot.continent then
		return nil
	end
	return math.sqrt((spot.x - px) ^ 2 + (spot.y - py) ^ 2)
end

function ns.FolkTip(owner, spot, clickable)
	if type(GameTooltip) ~= "table" or not spot then
		return
	end
	local kind = ns.KIND[spot.kind]
	GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
	GameTooltip:SetText(spot.name or (kind and kind.label) or "?")
	if spot.title and spot.title ~= "" then
		GameTooltip:AddLine("<" .. spot.title .. ">", 0.67, 0.67, 0.67)
	elseif kind then
		GameTooltip:AddLine(kind.label, 0.67, 0.67, 0.67)
	end
	if spot.prof then
		GameTooltip:AddLine(spot.prof, 1, 1, 1)
	end
	if ns.Hostile(spot) then
		GameTooltip:AddLine(spot.side == "H" and "Horde" or "Alliance", 1, 0.33, 0.33)
	end
	local zone = ZoneName(spot)
	local yards = ns.YardsTo(spot)
	if zone or yards then
		GameTooltip:AddLine((zone or "") .. (zone and yards and ", " or "") .. (yards and Maps.Yards(yards) or ""), 0.67, 0.67, 0.67)
	end
	if clickable then
		GameTooltip:AddLine("Click: put the map pin on it.", 0.5, 0.8, 1)
	end
	GameTooltip:Show()
end

-- Puts the game's own map pin on a spot (the player's click or command only).
function ns.PinSpot(spot)
	if not spot then
		return false
	end
	local ok = Maps.Pin(spot.continent, spot.x, spot.y)
	if ok then
		root.UI.Sound("click")
	end
	return ok
end

-- ---------------------------------------------------------------- the world map

local pins = {}

local function Map()
	local map = WorldMapFrame
	return type(map) == "table" and map or nil
end

local continentOf = {}
local function ContinentOf(uiMapID)
	if continentOf[uiMapID] == nil then
		local api, mid = Maps.API(), Maps.Vec(0.5, 0.5)
		if api and mid and type(api.GetWorldPosFromMapPos) == "function" then
			local ok, continent = pcall(api.GetWorldPosFromMapPos, uiMapID, mid)
			if ok and Num(continent) then
				continentOf[uiMapID] = continent
			end
		end
	end
	return continentOf[uiMapID]
end

-- Where a spot falls on a map (0 to 1), worked out once per map: x, y or nil.
local function PlaceOn(uiMapID, spot)
	local per = ns.folkPlaces[uiMapID]
	if not per then
		per = {}
		ns.folkPlaces[uiMapID] = per
	end
	local at = per[spot]
	if at == nil then
		local x, y = Maps.OnMap(spot.continent, spot.x, spot.y, uiMapID)
		at = x and { x, y } or false
		per[spot] = at
	end
	if at then
		return at[1], at[2]
	end
	return nil
end

-- The townsfolk a map shows: a list of { spot, x, y }, by each kind's zone or continent switch.
-- Never a dungeon's or a cave's map.
function ns.FolkOn(uiMapID)
	local out = {}
	if not found then
		return out
	end
	local info = Maps.Info(uiMapID)
	if not info then
		return out
	end
	local kindOf = info.mapType
	local wide = kindOf == Maps.Kind("Continent") or kindOf == Maps.Kind("World")
	if not (wide or kindOf == Maps.Kind("Zone")) then
		return out
	end
	local here = kindOf ~= Maps.Kind("World") and ContinentOf(uiMapID) or nil
	if wide and ns.db.folkTowns ~= false then
		for _, town in ipairs(ns.Towns()) do
			if not here or here == town.continent then
				if #town.spots == 1 then
					local x, y = PlaceOn(uiMapID, town.spots[1])
					if x then
						out[#out + 1] = { spot = town.spots[1], x = x, y = y }
					end
				else
					local at = town.at[uiMapID]
					if at == nil then
						local x, y = Maps.OnMap(town.continent, town.x, town.y, uiMapID)
						at = x and { x, y } or false
						town.at[uiMapID] = at
					end
					if at then
						out[#out + 1] = { town = town, x = at[1], y = at[2] }
					end
				end
			end
		end
		return out
	end
	for _, kind in ipairs(ns.KINDS) do
		if not kind.part and ns.CellOn(kind, wide and "continent" or "zone") then
			for _, spot in ipairs(found[kind.key] or {}) do
				if (not here or here == spot.continent) and ns.FolkShows(spot) then
					local x, y = PlaceOn(uiMapID, spot)
					if x then
						out[#out + 1] = { spot = spot, x = x, y = y }
					end
				end
			end
		end
	end
	return out
end

-- ---------------------------------------------------------------- towns

ns.TOWN_YARDS = 500 -- a town: the townsfolk of one zone within this of its first one

-- What decides the towns: which kinds are on for continent maps, and who shows.
local function TownSig()
	local bits = { tostring(found), tostring(ns.db.folkFaction), tostring(ns.db.folkProfessions) }
	for _, kind in ipairs(ns.KINDS) do
		if not kind.part and ns.CellOn(kind, "continent") then
			bits[#bits + 1] = kind.key
		end
	end
	return table.concat(bits, ",")
end

local towns -- { sig =, list = { town, ... } }

-- The townsfolk on continent maps, gathered into towns: { continent, area, x, y (their middle),
-- spots = { spot, ... }, at = { [uiMapID] = { x, y } or false } }. Kept until what decides them changes.
function ns.Towns()
	local sig = TownSig()
	if towns and towns.sig == sig then
		return towns.list
	end
	local list = {}
	local reach = ns.TOWN_YARDS * ns.TOWN_YARDS
	for _, kind in ipairs(ns.KINDS) do
		if not kind.part and ns.CellOn(kind, "continent") then
			for _, spot in ipairs(found and found[kind.key] or {}) do
				if ns.FolkShows(spot) then
					local home
					for _, t in ipairs(list) do
						if t.continent == spot.continent and t.area == spot.area and (t.x0 - spot.x) ^ 2 + (t.y0 - spot.y) ^ 2 <= reach then
							home = t
							break
						end
					end
					if not home then
						home = { continent = spot.continent, area = spot.area, x0 = spot.x, y0 = spot.y, sx = 0, sy = 0, spots = {}, at = {} }
						list[#list + 1] = home
					end
					home.spots[#home.spots + 1] = spot
					home.sx, home.sy = home.sx + spot.x, home.sy + spot.y
				end
			end
		end
	end
	for _, t in ipairs(list) do
		t.x, t.y = t.sx / #t.spots, t.sy / #t.spots
	end
	towns = { sig = sig, list = list }
	return list
end

-- A town's look: the town marker, as big and as solid as the biggest and most solid of its kinds.
local function TownStyle(town)
	local size, alpha = 0, 0
	for _, spot in ipairs(town.spots) do
		local _, s, a = ns.FolkStyle(ns.KIND[spot.kind])
		size, alpha = math.max(size, s), math.max(alpha, a)
	end
	return "poi-town", size, alpha
end

function ns.TownTip(owner, town)
	if type(GameTooltip) ~= "table" or not town then
		return
	end
	GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
	GameTooltip:SetText(ZoneName(town.spots[1]) or "Town")
	for _, kind in ipairs(ns.KINDS) do
		local names = {}
		for _, spot in ipairs(town.spots) do
			if spot.kind == kind.key then
				names[#names + 1] = spot.name or kind.label
			end
		end
		if #names > 0 then
			GameTooltip:AddDoubleLine(root.UI.InlineAtlas(kind.atlas, 14) .. " " .. kind.label, #names == 1 and names[1] or tostring(#names), 1, 1, 1, 0.67, 0.67, 0.67)
		end
	end
	GameTooltip:AddLine("Click: open its map.", 0.5, 0.8, 1)
	GameTooltip:Show()
end

local function Place(map, pin)
	local canvas = map:GetCanvas()
	local zoom = map:GetCanvasScale()
	local scale = Num(zoom) and zoom > 0 and 1 / zoom or 1
	local w, h = canvas:GetWidth(), canvas:GetHeight()
	if not Num(w) or not Num(h) then
		return
	end
	pin:SetScale(scale)
	pin:ClearAllPoints()
	pin:SetPoint("CENTER", canvas, "TOPLEFT", w * pin.x / scale, -h * pin.y / scale)
end

local function Click(pin, button)
	if button == "RightButton" then
		local map = Map()
		if map and not Maps.OpenMapShowing() and type(map.NavigateToParentMap) == "function" then
			map:NavigateToParentMap()
		end
		return
	end
	if type(pin.town) == "table" then
		local z = type(ns.Zones) == "table" and ns.Zones[pin.town.area]
		if z then
			Maps.ShowMap(z.ui)
		end
		return
	end
	ns.PinSpot(pin.spot)
end

local function Tip(pin)
	if type(pin.town) == "table" then
		ns.TownTip(pin, pin.town)
	else
		ns.FolkTip(pin, pin.spot, true)
	end
end

local function NewPin(canvas)
	local pin = CreateFrame("Button", nil, canvas)
	pin.icon = pin:CreateTexture(nil, "OVERLAY")
	pin.icon:SetAllPoints()
	pin:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	pin:SetScript("OnClick", function(self, button)
		root.TryQuiet(ns, "townsfolk click", Click, self, button)
	end)
	pin:SetScript("OnEnter", function(self)
		root.TryQuiet(ns, "townsfolk tooltip", Tip, self)
	end)
	pin:SetScript("OnLeave", function()
		if type(GameTooltip) == "table" then
			GameTooltip:Hide()
		end
	end)
	return pin
end

function ns.HideFolkPins(from)
	for i = from or 1, #pins do
		pins[i].spot, pins[i].town = nil, nil
		pins[i]:Hide()
	end
end

function ns.FolkPins()
	return pins
end

-- Puts the townsfolk of the map being looked at where they belong, and hides the rest.
function ns.RefreshFolk()
	local map = Map()
	if not map then
		return
	end
	if not ns.enabled or not found or not map:IsShown() or Maps.OpenMapShowing() then
		ns.HideFolkPins(1)
		return
	end
	local id = map:GetMapID()
	local list = Num(id) and ns.FolkOn(id) or {}
	local canvas = map:GetCanvas()
	for i, at in ipairs(list) do
		local pin = pins[i] or NewPin(canvas)
		pins[i] = pin
		pin.spot, pin.town, pin.x, pin.y = at.spot, at.town, at.x, at.y
		local atlas, size, alpha
		if at.town then
			atlas, size, alpha = TownStyle(at.town)
		else
			atlas, size, alpha = ns.FolkStyle(ns.KIND[at.spot.kind])
		end
		pin:SetSize(size, size)
		pin:SetAlpha(alpha)
		pin:SetFrameLevel(ns.FOLK_LEVEL)
		pin.icon:SetAtlas(atlas)
		Place(map, pin)
		pin:Show()
	end
	ns.HideFolkPins(#list + 1)
end

local function Replace()
	local map = Map()
	if not map or not ns.enabled then
		return
	end
	for _, pin in ipairs(pins) do
		if type(pin.spot) == "table" or type(pin.town) == "table" then
			Place(map, pin)
		end
	end
end

local function Refresh()
	root.TryQuiet(ns, "townsfolk refresh", ns.RefreshFolk)
end

-- Hooks cannot be removed: added once, they do nothing while the feature is off. OpenMap can load
-- after this addon, so watching it is tried again each call until it takes.
function ns.HookFolkMap()
	local map = Map()
	if not ns.folkHooked and map and type(hooksecurefunc) == "function" then
		ns.folkHooked = true
		local function replace()
			root.TryQuiet(ns, "townsfolk place", Replace)
		end
		hooksecurefunc(map, "OnMapChanged", Refresh)
		hooksecurefunc(map, "OnCanvasScaleChanged", replace)
		hooksecurefunc(map, "OnCanvasSizeChanged", replace)
		map:HookScript("OnShow", Refresh)
		map:HookScript("OnHide", Refresh)
	end
	if not ns.folkOpenMap then
		ns.folkOpenMap = Maps.WatchOpenMap(ns, Refresh)
	end
end

-- ---------------------------------------------------------------- nearest

-- Words that name a kind for /kwmap <kind>: its key, its label, and these.
local WORDS = {
	flight = { "flight", "fly", "taxi", "gryphon", "wind rider" },
	inn = { "inn", "innkeeper", "hearth" },
	bank = { "bank", "banker" },
	auction = { "ah", "auction", "auctioneer", "auction house" },
	mail = { "mail", "mailbox", "post" },
	transmog = { "transmog", "transmogrifier", "tmog", "xmog" },
	repair = { "repair" },
	classTrainer = { "trainer", "class trainer" },
	profTrainer = { "profession", "profession trainer" },
	weapon = { "weapon", "weapon master" },
	battle = { "battle", "battlemaster", "bg" },
	barber = { "barber" },
	spirit = { "spirit", "spirit healer", "graveyard", "rez" },
	forge = { "forge", "anvil" },
	meeting = { "meeting", "meeting stone", "stone", "summon" },
	stable = { "stable", "stable master" },
	portalTrainer = { "portal trainer" },
	food = { "food", "drink", "water" },
	reagent = { "reagent", "reagents" },
	poison = { "poison", "poisons" },
	ammo = { "ammo", "arrows", "bullets", "shot" },
	trade = { "trade", "thread", "supplies" },
}

-- The townsfolk kind a word names, or nil.
function ns.KindNamed(text)
	text = (text or ""):lower()
	if text == "" then
		return nil
	end
	for _, kind in ipairs(ns.KINDS) do
		if not kind.part then
			for _, w in ipairs(WORDS[kind.key] or {}) do
				if w == text then
					return kind
				end
			end
		end
	end
	for _, kind in ipairs(ns.KINDS) do
		if not kind.part and (kind.label:lower():find(text, 1, true) or kind.key:lower() == text) then
			return kind
		end
	end
	return nil
end

-- The nearest spot of a kind that shows, on the player's continent: spot, yards; or nil.
function ns.Nearest(kind)
	local continent, px, py = ns.PlayerWorld()
	if not found or not continent then
		return nil
	end
	local best, bestD
	for _, spot in ipairs(found[kind.key] or {}) do
		if spot.continent == continent and ns.FolkShows(spot) then
			local d = (spot.x - px) ^ 2 + (spot.y - py) ^ 2
			if not bestD or d < bestD then
				best, bestD = spot, d
			end
		end
	end
	return best, bestD and math.sqrt(bestD) or nil
end

-- /kwmap <kind> and /kwmap go <kind>.
function ns.SlashNearest(text)
	local go = false
	local rest = text:match("^[Gg][Oo]%s+(.+)$")
	if rest then
		go, text = true, rest
	end
	local kind = ns.KindNamed(strtrim(text))
	if not kind then
		ns:Print("No kind called \"" .. text .. "\". " .. GREY .. ns.slash[1] .. " help lists the commands; " .. ns.slash[1] .. " opens the grid.|r")
		return
	end
	if not found then
		if ns.folkMissing or type(root.QuestieDB()) ~= "table" then
			ns:Print("Townsfolk need the QuestieDB addon.")
		else
			ns:Print("Still reading the townsfolk; ask again in a moment.")
			if not scan then
				ns.StartFolkNow()
			end
		end
		return
	end
	local spot, yards = ns.Nearest(kind)
	if not spot then
		ns:Print("No " .. kind.label:lower() .. " on this continent" .. (ns.PlayerWorld() and "" or " (the game keeps your position hidden here)") .. ".")
		return
	end
	local zone = ZoneName(spot)
	ns:Print((spot.name or kind.label) .. (spot.title and (" " .. GREY .. "<" .. spot.title .. ">|r") or "") .. ", " .. (zone and (zone .. ", ") or "") .. Maps.Yards(yards) .. ".")
	if go then
		if ns.PinSpot(spot) then
			print("  " .. GREY .. "The map pin is on it.|r")
		end
	else
		print("  " .. GREY .. ns.slash[1] .. " go " .. text .. " puts the map pin on it.|r")
	end
end

-- The hub card's line: how many townsfolk, or why none.
function ns.FolkStatus()
	if ns.folkMissing then
		return "townsfolk need QuestieDB"
	end
	if scan then
		return "reading townsfolk"
	end
	if not found then
		return nil
	end
	local n = 0
	for _, kind in ipairs(ns.KINDS) do
		if not kind.part and (ns.CellOn(kind, "zone") or ns.CellOn(kind, "continent") or ns.CellOn(kind, "minimap")) then
			for _, spot in ipairs(found[kind.key] or {}) do
				if ns.FolkShows(spot) then
					n = n + 1
				end
			end
		end
	end
	return n .. " townsfolk"
end

-- ---------------------------------------------------------------- the hub's search

ns.searchWhat = "townsfolk and vendors"
local DIM = "|cff8c8c8c"

local function Holds(text, words)
	for _, w in ipairs(words) do
		if not text:find(w, 1, true) then
			return false
		end
	end
	return true
end

-- Where a spot is, for a search row: "Stormwind City, 320 yards".
local function WhereText(spot)
	local zone, yards = ZoneName(spot), ns.YardsTo(spot)
	return DIM .. (zone or "") .. (zone and yards and ", " or "") .. (yards and Maps.Yards(yards) or "") .. "|r"
end

local function SpotEntry(spot)
	local kind = ns.KIND[spot.kind]
	return {
		name = spot.name or kind.label,
		text = root.UI.InlineAtlas(kind.atlas, 14) .. " " .. (spot.name or kind.label) .. (spot.title and (DIM .. " <" .. spot.title .. ">|r") or ""),
		right = WhereText(spot),
		tip = { spot.name or kind.label, { kind.label, "Click: put the map pin on it." } },
		open = function()
			ns.PinSpot(spot)
		end,
	}
end

-- The kinds of townsfolk on the player's continent, nearest first: { spot, ... } (at most n).
local function NearestOf(kind, n)
	local continent, px, py = ns.PlayerWorld()
	local list = {}
	for _, spot in ipairs(found and found[kind.key] or {}) do
		if ns.FolkShows(spot) and (not continent or spot.continent == continent) then
			list[#list + 1] = spot
		end
	end
	if continent then
		table.sort(list, function(a, b)
			return (a.x - px) ^ 2 + (a.y - py) ^ 2 < (b.x - px) ^ 2 + (b.y - py) ^ 2
		end)
	end
	local out = {}
	for i = 1, math.min(n, #list) do
		out[i] = list[i]
	end
	return out, #list
end

-- F.Search: a kind whose name holds the words ("transmog", "bank"), and townsfolk by name.
function ns.Search(words)
	local out = {}
	if not found then
		if ns.enabled and not scan then
			ns.StartFolkNow() -- (ready for the next keystroke)
		end
		return out
	end
	for _, kind in ipairs(ns.KINDS) do
		if not kind.part and ns.ForMyClass(kind) then
			local text = (kind.label .. " " .. table.concat(WORDS[kind.key] or {}, " ")):lower()
			if Holds(text, words) then
				local near, n = NearestOf(kind, 1)
				out[#out + 1] = {
					key = kind.key,
					name = kind.label,
					text = root.UI.InlineAtlas(kind.atlas, 14) .. " " .. kind.label,
					right = near[1] and WhereText(near[1]) or (DIM .. n .. " in the world|r"),
					tip = { kind.label, { "The nearest " .. kind.label:lower() .. " on this continent." } },
				}
			end
		end
	end
	local named = 0
	for _, kind in ipairs(ns.KINDS) do
		for _, spot in ipairs(not kind.part and ns.ForMyClass(kind) and found[kind.key] or {}) do
			if named < 20 and spot.name and Holds(spot.name:lower(), words) and ns.FolkShows(spot) then
				named = named + 1
				out[#out + 1] = SpotEntry(spot)
			end
		end
	end
	return out
end

-- F.SearchPage: a kind's ten nearest on this continent, a click for the map pin on one.
function ns.SearchPage(key)
	local kind = ns.KIND[key]
	if not kind or kind.part or not found then
		return nil
	end
	local near, n = NearestOf(kind, 10)
	local rows = {}
	if #near == 0 then
		rows[1] = { note = "None on this continent." }
	else
		rows[1] = { header = ("The nearest %d of %d"):format(#near, n) }
		for _, spot in ipairs(near) do
			rows[#rows + 1] = SpotEntry(spot)
		end
	end
	return { title = kind.label, rows = rows }
end
