-- QuestieDB, for the features that read its data: Quest Trash, Kill Value's search and Skill-Up
-- Odds' recipe sellers. QuestieDB is optional, so every caller handles nil.
--
-- QuestieDB 1.1.12 (contract 6) hands its library to each addon that asks by name with
-- GetLibQuestieDB, so it can tell a player which addon needs an update when its API changes
-- (asked by QuestieDB's maintainer, KroolWorldForever issue #1, 2026-12-09). Older QuestieDBs
-- have only the LibQuestieDB global, which is read only when GetLibQuestieDB is missing: QuestieDB
-- will name the addons that still read it in chat. Read entities as lib.Quest, lib.Npc, lib.Item
-- and lib.Object, never the QuestDB / NpcDB / ItemDB / ObjectDB globals: those skip the contract.
--
-- Asked on first use, not at load: file scope stays free of calls (Registry.lua), and an addon that
-- embeds one of these features without QuestieDB in its OptionalDeps can load before QuestieDB.

local addonName, root = ...

local CONTRACT = 6
local asked, granted -- GetLibQuestieDB is asked once: a refusal prints in chat, so never twice

-- The library or nil, and true when GetLibQuestieDB checked the contract. With false, the library
-- is the old global and a caller checks the contract it needs itself (RequireContract).
function root.QuestieDB()
	if asked then
		return granted, true
	end
	if type(GetLibQuestieDB) == "function" then
		asked = true
		local ok, lib = pcall(GetLibQuestieDB, CONTRACT, addonName)
		granted = ok and type(lib) == "table" and lib or nil
		return granted, true
	end
	local lib = _G.LibQuestieDB -- a QuestieDB from before 1.1.12
	return type(lib) == "table" and lib or nil, false
end

-- Tests only: forget the answer, so a test can install or remove QuestieDB.
function root._ForgetQuestieDB()
	asked, granted = nil, nil
end
