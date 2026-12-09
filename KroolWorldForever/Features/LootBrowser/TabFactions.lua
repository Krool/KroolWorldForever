-- Loot Browser's Factions data: not generated yet (tools/lootbrowser-data/gen-factions.js writes this file).
-- Until then the tab stays hidden (Catalog.lua).

local _, root = ...
local ns = root.Feature("lootbrowser")

ns.TabData = ns.TabData or {}
