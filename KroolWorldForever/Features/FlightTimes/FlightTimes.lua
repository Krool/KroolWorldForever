-- Flight Times: how long a flight takes, under its cost on the flight map (owner, 2026-12-12: "can
-- we know how long a flight path is going to take? like show it under the cost?").
--
-- No call says how long a flight is. Forever's tables say how long each path is (Data.lua, yards a
-- hop), and the server flies a player at one speed, so a flight's yards over that speed is the
-- estimate. Each character's own flights correct it: the feature times every flight it takes (from
-- leaving the flight master to landing), keeps the time for that route, and learns how far off the
-- estimate runs for that character (Forever's Frequent Flier talent flies 20% faster).
-- docs/features/flights.md.
--
-- Forever opens the old flight map, TaxiFrame (Blizzard_UIPanels_Game/Shared/TaxiFrame.lua): its UiMap
-- table has a Taxi map for each continent with flight masters (1463 Eastern Kingdoms, 1464
-- Kalimdor, 2665 Zephras Isle), and the owner's screenshot (2026-12-12) shows it. Its buttons add
-- the cost with GameTooltip_AddMoneyLine, so a hook there puts the time right under it. It never
-- takes a flight for the player.

local _, root = ...
local ns = root.Feature("flights")

ns.KEEP = 10 -- the last flights whose ratio sets a character's correction
ns.MIN_RATIO, ns.MAX_RATIO = 0.4, 2.5 -- a timed flight this far off its estimate is not kept
ns.START_WITHIN = 20 -- seconds from the click to leaving the ground
ns.ON_TAXI_CHECK = 2 -- seconds after leaving the ground to look again for the taxi
ns.LANDED_CHECK = 1 -- seconds after control comes back to look again for the ground
ns.DRIFT = 0.1 -- a timed route this far off the character's pace since is shown scaled to it

local function Secret(v)
	return issecretvalue ~= nil and issecretvalue(v) and true or false
end

local function Num(v)
	return v ~= nil and not Secret(v) and type(v) == "number" and v or nil
end

local function Now()
	if type(GetTime) ~= "function" then
		return nil
	end
	local ok, t = pcall(GetTime)
	return ok and Num(t) or nil
end

local function Chars()
	if type(ns.db.chars) ~= "table" then
		ns.db.chars = {}
	end
	return ns.db.chars
end

local function MyKey()
	local key = root.CharKey()
	return key:sub(1, 2) ~= "?-" and key or nil
end

local function After(secs, fn)
	if type(C_Timer) == "table" and type(C_Timer.After) == "function" then
		C_Timer.After(secs, function()
			root.TryQuiet(ns, "timer", fn)
		end)
	end
end

-- 1 Alliance, 2 Horde, or nil when the client does not say (TaxiNodes' side flags).
function ns.MySide()
	if type(UnitFactionGroup) ~= "function" then
		return nil
	end
	local ok, faction = pcall(UnitFactionGroup, "player")
	if not ok or faction == nil or Secret(faction) then
		return nil
	end
	return faction == "Alliance" and 1 or faction == "Horde" and 2 or nil
end

-- This character's record: { routes = { ["2>6"] = seconds }, paces = { ["2>6"] = Factor() then },
-- ratios = { ... }, n, last }.
local function Mine(create)
	local key = MyKey()
	if not key then
		return nil
	end
	local rec = Chars()[key]
	if type(rec) ~= "table" and create then
		rec = { routes = {}, ratios = {}, n = 0 }
		Chars()[key] = rec
	end
	if type(rec) ~= "table" then
		return nil
	end
	rec.routes = type(rec.routes) == "table" and rec.routes or {}
	rec.paces = type(rec.paces) == "table" and rec.paces or {}
	rec.ratios = type(rec.ratios) == "table" and rec.ratios or {}
	return rec
end

-- "2:04"
function ns.Clock(secs)
	secs = math.floor(secs + 0.5)
	return ("%d:%02d"):format(math.floor(secs / 60), secs % 60)
end

local function Median(list)
	local t = {}
	for _, v in ipairs(list) do
		if type(v) == "number" then
			t[#t + 1] = v
		end
	end
	if #t == 0 then
		return nil
	end
	table.sort(t)
	local mid = math.floor((#t + 1) / 2)
	return #t % 2 == 1 and t[mid] or (t[mid] + t[mid + 1]) / 2
end

-- How this character's flights run against the estimate (1.1: 10% longer). Before its first timed
-- flight, every character's flights together; before any, 1.
function ns.Factor()
	local rec = Mine(false)
	local own = rec and Median(rec.ratios)
	if own then
		return own, "own"
	end
	local all = {}
	for _, r in pairs(Chars()) do
		if type(r) == "table" and type(r.ratios) == "table" then
			for _, v in ipairs(r.ratios) do
				all[#all + 1] = v
			end
		end
	end
	local shared = Median(all)
	if shared then
		return shared, "shared"
	end
	return 1, "none"
end

-- ---------------------------------------------------------------- routes

local function RouteKey(chain)
	return table.concat(chain, ">")
end

-- Yards of a flight through these flight masters (TaxiNodes ids), or nil when a hop is not known.
function ns.Yards(chain)
	local paths = ns.data and ns.data.paths
	if type(paths) ~= "table" or type(chain) ~= "table" or #chain < 2 then
		return nil
	end
	local total = 0
	for i = 2, #chain do
		local hop = paths[chain[i - 1]] and paths[chain[i - 1]][chain[i]]
		if type(hop) ~= "number" then
			return nil
		end
		total = total + hop
	end
	return total
end

-- The flight's base estimate in seconds, before a character's correction.
local function Base(chain)
	local yards = ns.Yards(chain)
	local speed = ns.data and ns.data.speed
	if not yards or type(speed) ~= "number" or speed <= 0 then
		return nil
	end
	return yards / speed
end

-- How long the flight through chain takes: seconds and "timed" (this character flew this route) or
-- "estimate"; nil when neither is known. A route flown before the character's pace moved by more
-- than DRIFT (Forever's Frequent Flier talent learned since) is its time scaled to the new pace,
-- an estimate until flown again.
function ns.Time(chain)
	if type(chain) ~= "table" or #chain < 2 then
		return nil
	end
	local rec = Mine(false)
	local key = RouteKey(chain)
	local timed = rec and rec.routes[key]
	if type(timed) == "number" then
		local was = rec.paces[key]
		local now = ns.Factor()
		if type(was) == "number" and was > 0 and math.abs(now / was - 1) > ns.DRIFT then
			return timed * now / was, "estimate"
		end
		return timed, "timed"
	end
	local base = Base(chain)
	if not base then
		return nil
	end
	return base * ns.Factor(), "estimate"
end

-- The taxi map's flight masters: slot -> TaxiNodes id. Every slot the client lists, the ones
-- TaxiFrame does not draw ("NONE") too.
local function SlotNodes()
	local api = C_TaxiMap
	if type(api) ~= "table" or type(api.GetAllTaxiNodes) ~= "function" or type(GetTaxiMapID) ~= "function" then
		return nil
	end
	local okID, mapID = pcall(GetTaxiMapID)
	mapID = okID and Num(mapID) or nil
	if not mapID then
		return nil
	end
	local ok, nodes = pcall(api.GetAllTaxiNodes, mapID)
	if not ok or Secret(nodes) or type(nodes) ~= "table" then
		return nil
	end
	local out = {}
	for _, n in ipairs(nodes) do
		if type(n) == "table" then
			local slot, id = Num(n.slotIndex), Num(n.nodeID)
			if slot and id then
				out[slot] = id
			end
		end
	end
	return out
end
ns.SlotNodes = SlotNodes

-- The flight masters a flight to the taxi map's slot passes through, start first (Blizzard's own
-- route lines: GetNumRoutes and TaxiGetNodeSlot, one hop each), or nil.
function ns.Route(slot)
	slot = Num(slot)
	if not slot or type(GetNumRoutes) ~= "function" or type(TaxiGetNodeSlot) ~= "function" then
		return nil
	end
	local ok, hops = pcall(GetNumRoutes, slot)
	hops = ok and Num(hops) or nil
	if not hops or hops < 1 then
		return nil
	end
	local nodes = SlotNodes()
	if not nodes then
		return nil
	end
	local chain = {}
	for hop = 1, hops do
		local ok1, src = pcall(TaxiGetNodeSlot, slot, hop, true)
		local ok2, dst = pcall(TaxiGetNodeSlot, slot, hop, false)
		src, dst = ok1 and Num(src) or nil, ok2 and Num(dst) or nil
		local a, b = src and nodes[src], dst and nodes[dst]
		if not a or not b then
			return nil
		end
		if #chain == 0 then
			chain[1] = a
		elseif chain[#chain] ~= a then
			return nil -- the hops do not join up
		end
		chain[#chain + 1] = b
	end
	return chain
end

-- ---------------------------------------------------------------- the tooltip

local lastHover -- { slot, chain }: the route under the cursor, for the click that takes it

-- The taxi slot a tooltip owner stands for: one of TaxiFrame's buttons (TaxiButton<i>, its ID).
local function SlotOf(owner)
	if type(owner) ~= "table" or type(owner.GetName) ~= "function" or type(owner.GetID) ~= "function" then
		return nil
	end
	local ok, name = pcall(owner.GetName, owner)
	if ok and not Secret(name) and type(name) == "string" and name:match("^TaxiButton%d+$") then
		local ok2, id = pcall(owner.GetID, owner)
		return ok2 and Num(id) or nil
	end
	return nil
end

function ns.TooltipLine(slot)
	lastHover = nil -- a route this flight master cannot name must not lend the last one's
	local chain = ns.Route(slot)
	if not chain then
		return nil
	end
	lastHover = { slot = slot, chain = chain }
	local secs, how = ns.Time(chain)
	if not secs then
		return nil
	end
	if how == "timed" then
		return "Flight time: " .. ns.Clock(secs) .. " |cffaaaaaa(timed)|r"
	end
	return "Flight time: about " .. ns.Clock(math.floor(secs / 5 + 0.5) * 5)
end

local function AfterMoney(tip)
	if not ns.enabled or type(GameTooltip) ~= "table" or tip ~= GameTooltip or type(tip.GetOwner) ~= "function" then
		return
	end
	local slot = SlotOf(tip:GetOwner())
	if not slot then
		return
	end
	local line = ns.TooltipLine(slot)
	if line then
		tip:AddLine(line, 1, 1, 1)
	end
end

-- ---------------------------------------------------------------- timing a flight

local pending -- { key, chain, base, clicked, start, seen }

local function Took(slot)
	if not ns.enabled then
		return
	end
	slot = Num(slot)
	-- The route the player hovered is the one the map showed; else ask the taxi map again.
	local chain = slot and lastHover and lastHover.slot == slot and lastHover.chain or nil
	if not chain and slot then
		chain = ns.Route(slot)
	end
	local base = chain and Base(chain)
	pending = nil
	if base then
		pending = { key = RouteKey(chain), chain = chain, base = base, clicked = Now() }
	end
end

local function OnTaxi()
	if type(UnitOnTaxi) ~= "function" then
		return nil
	end
	local ok, v = pcall(UnitOnTaxi, "player")
	if not ok or Secret(v) then
		return nil
	end
	return v and true or false
end

-- Keeps a timed flight: the route's time, and how it ran against the estimate.
function ns.Record(chain, secs)
	local base = Base(chain)
	if not base or type(secs) ~= "number" or secs < 5 then
		return false
	end
	local ratio = secs / base
	if ratio < ns.MIN_RATIO or ratio > ns.MAX_RATIO then
		return false
	end
	local rec = Mine(true)
	if not rec then
		return false
	end
	local key = RouteKey(chain)
	local est = base * ns.Factor()
	rec.routes[key] = math.floor(secs + 0.5)
	table.insert(rec.ratios, ratio)
	while #rec.ratios > ns.KEEP do
		table.remove(rec.ratios, 1)
	end
	rec.paces[key] = ns.Factor()
	rec.n = (type(rec.n) == "number" and rec.n or 0) + 1
	rec.last = { route = key, secs = math.floor(secs + 0.5), est = math.floor(est + 0.5) }
	return true
end

-- The flight ends where control came back (landed), once the taxi is gone: still on it, a stop on
-- the way, so the next landing ends it. Kept only if the taxi was seen at all (not a stun).
local function Land(p, landed)
	if pending ~= p or OnTaxi() == true then
		return
	end
	pending = nil
	if p.seen then
		ns.Record(p.chain, landed - p.start)
	end
end

-- UnitOnTaxi can lag the control events by a moment, both ways (InFlight waits for it too), so
-- each is looked at again a moment later.
ns:RegisterEvent("PLAYER_CONTROL_LOST", function()
	local p, now = pending, Now()
	if not p or p.start or not now or not p.clicked then
		return
	end
	if now - p.clicked > ns.START_WITHIN then
		pending = nil
		return
	end
	p.start = now
	p.seen = OnTaxi() == true
	if not p.seen then
		After(ns.ON_TAXI_CHECK, function()
			if pending == p and OnTaxi() == true then
				p.seen = true
			end
		end)
	end
end)

ns:RegisterEvent("PLAYER_CONTROL_GAINED", function()
	local p, landed = pending, Now()
	if not p or not p.start then
		return
	end
	if not landed then
		pending = nil
		return
	end
	if OnTaxi() == true then
		p.seen = true
		After(ns.LANDED_CHECK, function()
			Land(p, landed)
		end)
	else
		Land(p, landed)
	end
end)

ns:RegisterEvent("PLAYER_ENTERING_WORLD", function()
	pending = nil
end)

-- A new flight map: the last one's hover is not this one's.
ns:RegisterEvent("TAXIMAP_OPENED", function()
	lastHover = nil
end)
ns:RegisterEvent("TAXIMAP_CLOSED", function()
	lastHover = nil
end)

-- Hooks cannot be removed: set once, each checks ns.enabled.
local function Hook()
	if ns.hooked or type(hooksecurefunc) ~= "function" then
		return
	end
	ns.hooked = true
	if type(GameTooltip_AddMoneyLine) == "function" then
		hooksecurefunc("GameTooltip_AddMoneyLine", function(tip)
			root.TryQuiet(ns, "tooltip", AfterMoney, tip)
		end)
	end
	if type(TakeTaxiNode) == "function" then
		hooksecurefunc("TakeTaxiNode", function(slot)
			root.TryQuiet(ns, "take", Took, slot)
		end)
	end
	-- Landing early cuts the flight short: not a time for the route.
	if type(TaxiRequestEarlyLanding) == "function" then
		hooksecurefunc("TaxiRequestEarlyLanding", function()
			pending = nil
		end)
	end
end

-- ---------------------------------------------------------------- feature

ns.title = "Flight Times"
ns.description = "Shows how long a flight takes, under its cost on the flight map. The first time is an "
	.. "estimate from the length of the route; each flight you take is timed, so a route you have flown shows its "
	.. "real time, and the estimates for the rest learn how fast this character flies. The flight map also shows "
	.. "the flight points you have not discovered yet, grey. It never takes a flight for you."
ns.icon = "Interface\\Icons\\Ability_Mount_Gryphon_01"
ns.blurb = "Flight times, and the flight points not found yet"
ns.slash = { "/kwfly", "/flighttimes" }
ns.options = {
	{
		key = "undiscovered",
		type = "toggle",
		label = "Show Undiscovered Flight Points",
		tooltip = "On the flight map, show the flight points this character has not discovered yet, grey. Hover "
			.. "one for its name.",
		default = true,
	},
}

local function Names(key)
	local nodes = ns.data and ns.data.nodes or {}
	local out = {}
	for id in tostring(key):gmatch("%d+") do
		local node = nodes[tonumber(id)]
		local name = type(node) == "table" and node.name or ("#" .. id)
		out[#out + 1] = name:match("^([^,]+)") or name
	end
	return table.concat(out, " > ")
end

local function Off(factor)
	local pct = math.floor(math.abs(factor - 1) * 100 + 0.5)
	if pct < 1 then
		return "right on the estimate"
	end
	return pct .. "% " .. (factor < 1 and "faster" or "slower") .. " than the estimate"
end

function ns.HubStatus()
	local rec = Mine(false)
	local n = rec and type(rec.n) == "number" and rec.n or 0
	if n == 0 then
		return "No flights timed yet on this character"
	end
	return ("%d flight%s timed; %s"):format(n, n == 1 and "" or "s", Off((ns.Factor())))
end

function ns.OnSlash(msg)
	msg = strtrim(msg or ""):lower()
	if msg == "options" or msg == "config" then
		root.OpenSettings(ns)
		return
	end
	if msg == "help" then
		ns:Print(ns.slash[1] .. " - this character's timed flights and how they run against the estimates.")
		return
	end
	local rec = Mine(false)
	local n = rec and type(rec.n) == "number" and rec.n or 0
	local factor, from = ns.Factor()
	if n == 0 then
		ns:Print("no flights timed yet on this character. Hover a flight master on the flight map: the time "
			.. "under the cost is an estimate until you fly that route.")
		if from == "shared" then
			print("  Estimates use your other characters' flights: " .. Off(factor) .. ".")
		end
		if ns.MapReport then
			print("  " .. ns.MapReport())
		end
		return
	end
	ns:Print(("%d flight%s timed on this character; they fly %s."):format(n, n == 1 and "" or "s", Off(factor)))
	if ns.MapReport then -- Undiscovered.lua: what the last flight map showed
		print("  " .. ns.MapReport())
	end
	local last = rec.last
	if type(last) == "table" and type(last.secs) == "number" then
		print("  Last: " .. Names(last.route) .. ", " .. ns.Clock(last.secs)
			.. (type(last.est) == "number" and (" (estimate was " .. ns.Clock(last.est) .. ")") or "") .. ".")
	end
	local keys = {}
	for key in pairs(rec.routes) do
		keys[#keys + 1] = key
	end
	table.sort(keys, function(a, b)
		return Names(a) < Names(b)
	end)
	for _, key in ipairs(keys) do
		print("  " .. Names(key) .. ": " .. ns.Clock(rec.routes[key]))
	end
end

function ns.OnEnable()
	Hook()
	if ns.HookMap then -- Undiscovered.lua
		ns.HookMap()
		ns.RefreshUnfound()
	end
end

function ns.OnDisable()
	pending, lastHover = nil, nil
	if ns.HideUnfound then
		ns.HideUnfound()
	end
end

function ns.OnOptionChanged()
	if ns.RefreshUnfound then
		ns.RefreshUnfound()
	end
end

function ns.OnLoad()
	if not ns.forgetHooked then
		ns.forgetHooked = true -- OnLoad can run again (tests); one listener is enough
		root.OnForgetChar(function(key)
			Chars()[key] = nil
		end)
	end
end
