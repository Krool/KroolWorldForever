# Loot Browser (feature `lootbrowser`, started 2026-12-08, held)

Owner, 2026-12-08: "can we just rebuild atlas?" An AtlasLoot Classic Forever fork could not take the
best Forever data (AtlasLoot is GPLv2-only), so the bundle was relicensed GPL-3.0 (0.41.1) and the
browser is written here from scratch. No AtlasLoot code or tables are used. Held: on the owner's
install only until the hold is lifted.

## What it shows

- **Window** (`/kwloot`, `/lootbrowser`, the hub card): dungeons then raids by level on the left;
  the chosen one's bosses in encounter order (under their wing where the data has wings), then its
  rares, then its trash and Zone Drops in the middle; the chosen list's drops on the right, best
  quality first, then likeliest, with the chance per kill. Hover an item for its tooltip;
  shift-click links it and ctrl-click tries it on, through the game's `HandleModifiedItemClick`.
  The last choice is kept as `ns.db.map` / `ns.db.src` (the entry's stable id; older saves kept
  `npc` / `name`, still read as a fallback). The 9 dungeons Forever added have their own lists now;
  `Data.newer` (greyed, no loot) stays for a future build and is empty.
- **Marks**: a green star beside a chance measured in Forever ("Measured in Forever: N kills.");
  "Seen dropping in Forever." (the chance is Classic's); a dim "?" with "No drop rate yet."; "Added in
  Forever." for an item Forever put on a classic boss. A boss's `note` shows in its tooltip ("One of
  these each run." on Ring of Law's six and Edge of Madness's four).
- **Options**: Show Trash Drops (also Zone Drops), Hide Unlikely Drops, Show Both Factions' Items (off:
  the other faction's version of an item is hidden, `UnitFactionGroup("player")`), Show World Drops
  On Bosses (off; the World Drops tab is not affected).
- **Not open yet** (2026-12-09): raids Forever has not opened (`common.js` CLOSED_MAPS: Zul'Gurub, Molten Core,
  Blackwing Lair, the Ahn'Qiraj raids, Naxxramas; ForeverDB's raid list says the first are The Barrow Deeps, Hyjal
  Summit and Onyxia's Lair) are filed last under "Not Open Yet", dimmed, and say so in every tooltip. Catalogs mark a
  group or list `closed` and an item `x` the same way.
- **Hub search**: an item, a boss or a dungeon by name. Pages: `i:<item>`, `b:<map>:<id>` (id: a
  creature id, `go<entry>` for a chest, `trash`, `zone`; stable across builds), `m:<map>`.
- The footer says "Forever-measured chances where there are enough kills, else Classic data."; its
  tooltip lists the sources' credits.

## Tabs (owner, 2026-12-09)

"sounds like for atlas loot we need more tabs like pvp, rep, crafting, sets/world epics, etc." and
"maybe another tab for searching for upgrade? like level bands around your current level and you select
slot and stats you want. could guess based on the stats they are wearing."

- Tabs hang under the window (`PanelTabButtonTemplate`, Forever's SharedXML), in the order Dungeons,
  Crafting, Factions, PvP, Sets, World Drops, Upgrades. A tab shows only when its data loaded, so the
  bar grows as the generators land. The choice is `ns.db.tab`; a catalog's group and list are saved by
  name in `ns.db.sel[key]`.
- Every tab but Dungeons and Upgrades is a catalog: `Catalog.lua`'s header is the contract its data
  file fills (`ns.TabData[key]`: groups on the left, a group's lists in the middle, a list's items
  `id:col[:flags]` on the right, with the column header, footer, credits and search hint per tab).
  Search on such a tab finds its lists and items. Show Both Factions' Items applies (`a`, `h`).
- Data files are `Features/LootBrowser/Tab<Name>.lua`, one generator each
  (`tools/lootbrowser-data/gen-<key>.js <build>`). Until one runs, its file is a placeholder that sets no
  tab; run.js checks the build of every one that does.
- Upgrades (`Upgrades.lua`, `TabUpgrades.lua`) builds its own rows: `ns.RefreshUpgrades(frame, query)`
  returns left, mid, right and the empty text, and sets the pane titles; the window lays them out.
  `ns.WindowKit()` gives the item tooltip and click; `ns.UpgradesVisible(frame, shown)` shows or hides
  any control of its own. Its data sets `ns.TabData.upgrades` without `groups` (not a catalog).
- Each tab's own notes: docs/features/lootbrowser-<key>.md.

## Data (`tools/lootbrowser-data/gen-data.js <build>`)

The generator reads text only (`luatext.js` parses ATT's Lua as data, nothing is executed) and throws
on a shape it does not know. Downloads go by hand into `tools/lootbrowser-data/cache/` (git-ignored):
ForeverDB's `ForeverDB/Data/Loot.lua` and `ForeverDB_Helper/Data/Dungeons.lua`, EG Link's
`data/wowf/<build>/encounters.json`, ATT's `.contrib/.db/forever/dungeons & raids`. Where from
(2026-12-08): `foreverdb/ForeverDB.zip` from https://foreverdb.net/api/dl/companion (8.7 MB, extracted
beside it); `eglink/` from github.com/JIVESCORP/eg-link-output-wowf; `att/` the files under
`.contrib/.db/forever/` of github.com/ATTWoWAddon/AllTheThings (12.8 MB). Forever's Item,
ItemSparse and LFGDungeons CSVs come from wago.tools into killvalue-data's cache (quoted newlines
handled).

- Instances: Dungeon Entrances' Data.lua (Forever's dungeon finder), plus its 9 `missing` dungeons
  (levels from ForeverDB, else ATT). 32 for 71309 (23 before).
- Classic bosses: classic-db `instance_dungeon_encounters` (order) and `instance_encounters`, named by
  the creature (not the encounter). Spawns come from `creature`, `creature_spawn_entry` and
  `spawn_group_spawn`; creatures only an event spawns are skipped. Every encounter must produce an
  entry (the generator throws otherwise). Empty-list encounter bosses are kept. Stand-ins and a
  hand table (by creature or chest id, per map) cover bosses no spawn row places (Mograine, Doomgrip,
  the Dire Maul chests...); an unresolved id throws.
- Wings: `instance_encounters.lastencounterdungeon` marks a wing's last boss. Names come from
  Forever's LFGDungeons where it has them, else a hand table. Deviation: Forever has no LFG id for some
  wings (Scarlet Monastery, Dire Maul), so those names are by hand.
- Rares and extra bosses: creatures spawned in the map with rank 2 to 4 that have loot.
- Trash: what the map's other creatures drop that no creature outside the dungeons and raids drops.
- Zone Drops: the "<Dungeon> - Zone Drop" reference pools (30001-30010), pooled by name or majority
  use, exempt from the chance floor.
- Chances follow cmangos' `LootTemplate::Process` for the dump `ClassicDB_1_12_1_z2815` (pre-2024
  model, the generator asserts the dump name): ungrouped rows roll alone; a group gives at most one
  item (chances take slices, chance-0 rows share the rest); a reference row rolls on its own and
  then processes the referenced template `max` times, so an item reached `n` times has
  1 - (1 - q)^n. A group over 100% throws. Quest-only and condition-dropped rows still take their
  group slice.
- Conditions: quest, event, aura and skill rows are dropped; team conditions tag the item for one
  faction (`a`, `h`); instance-script conditions (Gordok Tribute) pass.
- Quest drops (owner, 2026-12-09: "the unsent letter doesnt understand it always drops if you need it"):
  a quest-only row (negative chance) is listed at its size, tagged `q`; an item that starts a quest
  (ItemSparse `StartQuestID`, else classic-db `startquest`) is tagged `t`. ForeverDB's rate never
  replaces Classic's for them, since it counts every looted kill (An Unsent Letter measured 34% over
  41 kills, Head of VanCleef 27%: both are 100% for whoever needs them). The chance reads `! 100%` and
  the tooltip names the quest (`quests` in Data.lua, from classic-db's quest_template). Before this,
  Head of VanCleef and about 120 other classic quest drops were shown as Forever additions.
- World drops (`w`): under 1% and also dropped outside the dungeons and raids, or an item Forever added
  seen on bosses of two or more instances and in no ATT list (280 of those).
- ForeverDB (GPL-3.0 with an attribution term): per boss and trash, `item:pct:src:h:kills:seen`. With 10
  or more kills on the boss and kills and a chance on the row, the chance replaces Classic's
  (`m`, 532 rows); otherwise the row only marks the item `s` (829). Rows Classic lacks are additions
  `n` (853); with no usable chance they are `u`. The `h` field is about tooltip stats, not drops.
- ATT (MIT): the nine dungeons' bosses and rares, and 42 Forever additions on classic bosses, matched by
  creature id; item names fall back from ItemSparse to ATT's ItemSearchName and ItemDB, then classic-db.
- Per-item flags are documented in Data.lua's header. Its header also carries the credits: ForeverDB's
  line verbatim, EG Link's CC BY 4.0 credit with "Changed: joined with other sources", ATT's full MIT
  notice and classic-db. README's License section repeats them.
- Counts for 71309 (before in brackets): 32 instances (23), 357 loot lists (244), 2707 items (about 1860).
- run.js fails when Data.lua's build is not the allowlist's, like the other generated files.

## Limits and next steps

- Chances are measured only where ForeverDB has 10 or more kills on a boss; the rest is Classic data,
  which Forever may have changed. The footer says so.
- The Shaper's Terrace shares items between bosses in ForeverDB's data (the same rows on several
  bosses); they are listed as given.
- Two Dalaran bosses (Mana Wraith, Deathless Guardians) have no known drops yet and stay empty.
- Summoned bosses that no spawn row places in the map are missing unless an encounter or the hand
  table names them.
- Hidden flag: not used. ForeverDB's `h` marks hidden item stats, not hidden drops.
- The other tabs (sets, factions, PvP, crafting, world drops, upgrades) landed 2026-12-09: see "Tabs" and
  docs/features/lootbrowser-<key>.md. Regenerate after a build in this order: Entrances, Reagent Uses, then
  gen-data.js, then gen-crafting, gen-factions, gen-pvp, gen-sets, gen-world, gen-upgrades (sets, world and
  upgrades read Data.lua; crafting reads Reagent Uses' Data.lua). Sources and licenses:
  docs/features/killvalue.md, "Outside Forever loot data".
