# Loot Browser (feature `lootbrowser`, started 2026-12-08, held)

Owner, 2026-12-08: "can we just rebuild atlas?" An AtlasLoot Classic Forever fork could not take the
best Forever data (AtlasLoot is GPLv2-only), so the bundle was relicensed GPL-3.0 (0.41.1) and the
browser is written here from scratch. No AtlasLoot code or tables are used. Held: on the owner's
install only until the hold is lifted.

## What it shows

- **Window** (`/kwloot`, `/lootbrowser`, the hub card): dungeons then raids by level on the left;
  the chosen one's bosses in encounter order, then its rares, then its trash in the middle; the
  chosen list's drops on the right, best quality first, then likeliest, with the chance per kill.
  Hover an item for its tooltip; shift-click links it and ctrl-click tries it on, through the
  game's `HandleModifiedItemClick`. The last choice is kept in `ns.db.map` / `ns.db.src`. The 9
  dungeons Forever added are listed under "Added By Forever", greyed, with no loot yet.
- **Hub search**: an item, a boss or a dungeon by name. Pages: `i:<item>` (who drops it, with
  chance and instance), `b:<map>:<n>` (a boss's drops), `m:<map>` (an instance's lists).

## Data (`tools/lootbrowser-data/gen-data.js <build>`)

- Instances: Dungeon Entrances' Data.lua (Forever's dungeon finder), same build. 23 for 71309.
- Bosses: classic-db `instance_dungeon_encounters` (order) and `instance_encounters` (the creature
  each encounter credits). Encounters that credit nothing with loot have stand-ins: Ring of Law's
  six challengers, Edge of Madness's four, Chest of The Seven, Cache of the Firelord.
- Rares and extra bosses: creatures spawned in the map with rank 2, 3 or 4 that have loot.
- Trash: what the map's other creatures drop that no creature outside the dungeons and raids drops.
- Chances follow cmangos' `LootTemplate::Process`: a reference row rolls on its own whatever its
  group and, on success, processes only the referenced template's group `row.group` (all of it
  when 0), `max` times. Kill Value's generator treats references inside groups as group members,
  which undercounts multi-reference bosses (Magmadar); not changed there.
- Shared reference pools (the world's random greens and blues) are left out of a boss's list: a
  pool counts only when every spawned creature using it is in that one map.
- Listed: uncommon or better, every recipe and quest item, chance 0.05% or more, and only items in
  Forever's Item table. Names and quality from Forever's ItemSparse, else classic-db (the client's
  ItemSparse holds 19k of its 32k items).
- run.js fails when Data.lua's build is not the allowlist's, like the other generated files.

## Limits and next steps

- Classic data: Forever may have changed drops. The window and every search page say so.
- Summoned bosses that no spawn row places in the map are missing unless an encounter names them.
- Next: Forever's added dungeons and Forever's changes from ForeverDB.net (GPL-3.0), AllTheThings'
  Forever database (MIT) and EG Link (CC BY 4.0); tier sets from Forever's ItemSet table; PvP and
  reputation vendors. Each needs its credit in README's License section. Sources and licenses:
  docs/features/killvalue.md, "Outside Forever loot data".
