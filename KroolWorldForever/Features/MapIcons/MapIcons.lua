-- Map Icons: every map icon of the bundle in one feature (owner, 2026-12-08 and 2026-12-10,
-- docs/features/mapicons.md). Dungeon Entrances and Boats And Zeppelins are its parts
-- (root.ID.parts): they draw their own world map pins and keep their options, slash words and
-- saved slices; their switches and options show on this page, and they are on only while Map Icons
-- is. Map Icons adds the minimap (Minimap.lua): which kinds show there, and how big.
--
-- KW Boats And Zeppelins and KW Dungeon Entrances stay their own addons too, and stay off next to
-- KW Map Icons (manifest yieldTo), as every standalone does next to the bundle.

local _, root = ...
local ns = root.Feature("mapicons")

ns.title = "Map Icons"
ns.description = "Icons on your world map and minimap: dungeon and raid entrances, boat docks, zeppelin towers, portals and the tram. "
	.. "Dungeons and raids each have switches for zone maps and continent maps, a size and an opacity; boats and zeppelins a continent map switch and a size. "
	.. "Each kind can show on the minimap or not. Turning Map Icons off takes every one of them off."
ns.icon = "Interface\\Icons\\INV_Misc_Map_01"
ns.blurb = "Dungeon, raid, boat and zeppelin icons on your maps"
ns.options = {
	{
		key = "minimapDungeons",
		type = "toggle",
		label = "Dungeons On The Minimap",
		tooltip = "Shows dungeon entrances on the minimap when one is near.",
		default = true,
	},
	{
		key = "minimapRaids",
		type = "toggle",
		label = "Raids On The Minimap",
		tooltip = "Shows raid entrances on the minimap when one is near.",
		default = true,
	},
	{
		key = "minimapBoats",
		type = "toggle",
		label = "Boats And Zeppelins On The Minimap",
		tooltip = "Shows boat docks, zeppelin towers, portals and the tram on the minimap when one is near.",
		default = true,
	},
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
}
ns.slash = { "/kwmap", "/kwmapicons" }

-- Does the minimap show this kind ("dungeon", "raid", "boat")?
function ns.Wants(kind)
	if kind == "dungeon" then
		return ns.db.minimapDungeons ~= false
	elseif kind == "raid" then
		return ns.db.minimapRaids ~= false
	elseif kind == "boat" then
		return ns.db.minimapBoats ~= false
	end
	return false
end

function ns.AnyOnMinimap()
	return ns.Wants("dungeon") or ns.Wants("raid") or ns.Wants("boat")
end

local function PartLine(P)
	local word = P.slash and P.slash[1] or nil
	local state = P.enabled and "" or " (off)"
	return "  " .. (word and (word .. ": ") or "") .. (P.title or P.key) .. state
end

function ns.OnSlash(msg)
	local word = strtrim(msg or ""):lower()
	if word == "" or word == "help" then
		ns:Print("dungeons, raids, boats and zeppelins on your maps. Each kind has its own command:")
		for _, P in ipairs(root.PartsOf(ns)) do
			print(PartLine(P))
		end
		print("  " .. ns.slash[1] .. " settings: switches for each map and the minimap")
	else
		root.OpenSettings(ns)
	end
end

-- "23 doors, 27 docks. Minimap on." from what the parts show.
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
	if #bits == 0 then
		return "No kind is on"
	end
	return table.concat(bits, "; ")
end

function ns.OnOptionChanged()
	if ns.RefreshMinimap then
		ns.RefreshMinimap()
	end
end

-- A part turned on or off (its own switch, or this one's reaching it): ask the parts again.
function ns.OnPartChanged()
	if ns.enabled and ns.RefreshMinimap then
		ns.RefreshMinimap()
	end
end

function ns.OnEnable()
	if ns.StartMinimap then
		ns.StartMinimap()
	end
end

function ns.OnDisable()
	if ns.StopMinimap then
		ns.StopMinimap()
	end
end
