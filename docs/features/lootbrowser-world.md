# Loot Browser, World Drops tab (key `world`, 2026-12-09, released in 0.43.0)

Owner, 2026-12-09: "sounds like for atlas loot we need more tabs like pvp, rep, crafting, sets/world epics, etc."
AtlasLoot calls this World Epics. The tab follows `Catalog.lua`'s contract (docs/features/lootbrowser.md, "Tabs").
Data file: `Features/LootBrowser/TabWorld.lua`, generated, about 93 KB.

## What it shows

- **Left:** under "Gear By Level", a band per ten required levels that has items (Levels 10-19 to 50-59 and Level 60;
  right text is the item count). Under "Recipes And More": Recipes (324, uncommon and better) and Cards And Other (33).
  Under "Forever": Added In Forever (104), Added To Zones (473, 0.60.0), Added To Dungeons (64) and Added Elsewhere (51,
  both 0.61.0), and Seen In Several Dungeons (53).
- **Middle (a gear band):** Armor (Cloth, Leather, Mail, Plate, Shields), Weapons (One-Handed, Two-Handed, Ranged),
  Other (Cloaks, Jewelry, Off Hands, Relics, Other Gear); only the kinds the band has. Recipes: a list per profession
  (Books are the class 9 books). Added In Forever and Seen In Several Dungeons: their recipes per profession and
  their other items.
- **Right:** best quality first (epic, then rare, then uncommon recipes), then the highest level, then name. The
  column is the level you must be, empty when the item has none; a recipe shows "Skill 250". The tip says "Dropped by
  creatures of levels 53 to 61." (a gear pool's creature levels), "Dropped by creatures of about level 26." (a recipe
  pool, whose levels are rough) or "of level 52 and up" (a book pool), "Drops from creatures all over Azeroth." (the
  Sealed Writs, from ATT), or "On AllTheThings' world drop list. Creature levels are not in the data." when classic-db
  has no pool for it; "Players saw it drop in 5 dungeons." (ForeverDB's and, since 0.69.0, Drop Tables' sightings) for the items in Seen In Several Dungeons; "Added in
  Forever." for Forever's; "Needs Blacksmithing 250." for a recipe. Faction flags `a`/`h`
  come from the item's race limits.

## Where it comes from

- **classic-db** (GPL-3.0): `reference_loot_template_names` entries "NPC LOOT (Blue World Drop) - (Item Levels: a-b) -
  (NPC Levels: c-d)" and "(Purple World Drop)": 130 pools (60200 to 60284 and 60300 to 60344) holding 279 items. An item's
  creature levels are the lowest and highest "NPC Levels" over the pools it is in. The creatures that reference the
  pools (2801) are counted as a check: 21 pools have creatures more than 3 levels outside the name's range (quest
  and special rows), so the names' ranges are used, not the creatures'. Also the 11 recipe and book pools ("LOOT (World
  Drop) - (RequiredSkillRank: a-b (Profession Recipes)) - (NPC Levels ~c)", "... NPC Levels 52+"): 230 items, their
  levels shown as "about" or "and up", used when no gear pool has the item.
- **AllTheThings** (MIT): `world drops/world drops.lua`, parsed as data (`sources.js` readAttWorld). 3589 items (every
  quality) after leaving out what is not a creature drop: the pickpocketing section, the Lockpicking header (junkbox
  contents such as Blackvenom Blade and Sliverblade) and items with a cost (Reforged Blade of Heroes, an exchange).
  They give the world drops classic-db's pools lack: recipes, Darkmoon cards, a few weapons. An item stamped
  `TIMELINE.ADDED_1_60_1` (or under a stamped group) is "Added in Forever", and any other item id 250000 or higher.
  Its expansion features say the Sealed Journeyman's, Expert's and Artisan's Writs "drop all over Azeroth" (readAttAllOver):
  those three are in Cards And Other.
- **Forever's tables:** names, quality, class, subclass, inventory type (Item), required level and skill (ItemSparse),
  with classic-db and ATT's ItemDB for what ItemSparse lacks.
- **ForeverDB** (GPL-3.0 with an attribution term; credit line in the file's header): Loot.lua, read directly
  (`sources.js` fdbSeenIn), not through Data.lua. Owner's call, 2026-12-09: a Forever item (not in classic-db) that
  ATT places in no instance and that ForeverDB saw drop in 3 or more instances is a world drop. Data.lua flags its
  boss rows `w`; this tab lists the recipes and rare or better ones under Seen In Several Dungeons, with the count
  in the tip. 71309: 46 items (43 Plans and Patterns, the 3 Sealed Writs), all also on ATT's world list, so none is new
  to the tab. Below that quality they stay out, as elsewhere on the tab: the Scroll of Imbue Flame (uncommon, 4
  dungeons), the Waylaid Crates, Pristine Hide.

- **Added To Zones** (0.60.0; owner, 2026-12-20: "i dont see malignant root anywhere"): what Forever added outdoors,
  from ATT's zone files (`zones/<continent>/<zone>.lua`, read by `sources.js` readAttZones): every item stamped
  `TIMELINE.ADDED_1_60_1` (on it or a node above it) or with a Forever id (250000 and up), by the tab's quality rule.
  The middle pane is a list per zone under its continent (Eastern Kingdoms, Kalimdor, then Elsewhere: Zephras Isle),
  the zone's recipes in a list of their own ("Mount Hyjal Recipes"). Zone names are Forever's UiMap names through
  ATT's `.config/constants/maps.lua`; Deeprun Tram and Timbermaw Hold, which ATT names by a constant that file lacks
  or by their continent alone, take their file's name. The tip says what gives the item, from where ATT files it:
  its own description when it has one (Malignant Root: trade the Rotheap Innards to Rethiel the Greenwarden), else
  "Reward from the quest ..." (under a quest), "Sold by ..." (under the VENDORS header or with a cost; ATT has not
  entered every vendor's cost yet), "Dropped by ..., a rare" (a creature, under RARES or not), "Found in ..." (an
  object), "Drops from creatures in ..." (ZONE_DROPS), with the position of the item or its creature ("one of 3
  spots" for a rare with several). Names are ATT's comments after `n(`, `q(`, `o(` and `cr =`. An item already on
  the tab keeps its tip with the zone's line added (1 in 71427). An item ATT gives a `provider` (who trades it) says
  "Traded by ... for ..." when it has no description.
- **Added To Dungeons** and **Added Elsewhere** (0.61.0; owner, 2026-12-20, "Do it all", after a sweep found
  Blackmaw Hold's quest rings, the Undermine Trader's relics and the library books on no list): ATT's other folders
  (`dungeons & raids`, `expansion features`, `holidays`, `pvp`, `secrets`, `character`, read by `sources.js`
  readAttForever). An item counts when it carries Forever's ids (200000 and up) or an ADDED stamp of its own: a
  battleground or vendor Forever brought back stamps the classic items under it (724 such rows left out), by the same
  quality rule (mounts too), and when no other tab lists it (Data.lua, TabCrafting, TabFactions, TabPvP and TabSets
  by their names tables; 1,548 left out, Tier 0.5's spec pieces among them: they are on Sets). A dungeon's items
  (`instanceroot`, named by ATT's comment) are a list per dungeon, mostly quest rewards; the rest a list per file
  ("Undermine Trader", "Library Books", "Feast of the Winter Veil Recipes"). The tip: "Reward from the quest
  \"Blackmaw Reclamation\" in Blackmaw Hold.", "Sold by Pix Xizzix.", "Sold by Jang for Extravagant Extravaganza
  Coin.", "Dropped by Ambassador Bloodrage in Razorfen Downs.", with "Paladin only." for a class quest's reward.
  Darkmoon Faire's file builds Lua code in strings that luatext does not read: it is skipped (its rewards are
  tickets' and on the Factions tab).

## Counts (build 1.60.1.71309)

635 items: 278 gear, 324 recipes, 33 others; 502 from classic-db's pools, 133 only on ATT's list; 104 added in Forever;
46 seen in 3+ instances by ForeverDB (none on no other list). 93 KB. (Before 2026-12-09: 436 items, 283 gear, 121 recipes, 32 others, 93 added.)

Added To Zones (71427, 0.60.0): 473 items from 53 zone files, in 39 zones' lists (171 gear and other items) and 39
recipe lists (302 recipes). By what the tip says: 220 sold by a vendor, 92 quest rewards, 156 creature drops (64 from
rares), 3 zone drops, 1 trade. The file grew to 165 KB.

Added To Dungeons and Added Elsewhere (71427, 0.61.0): 64 items in 20 dungeons' lists, 51 in 6 other lists (the
Undermine Trader's 35 relics and belts among them). 182 KB.

## Decisions and limits

- **Rare (3) and epic (4) gear only; recipes from uncommon (2) up** (review, 2026-12-09: 196 green recipes on
  ATT's list and 186 in classic-db's recipe pools were missing). Uncommon gear stays out: classic-db has 130 more pools for
  it ("Green World Drop", item levels 7 and up) and ATT lists hundreds; that is a second large list and not what
  World Epics means. Add it as a tab option if wanted.
- **Band by required level**, not the creature's: it is what a player shopping for gear knows. The creature levels
  stay in the tip. Gear with no required level is banded by the lowest creature level and its column stays empty.
  Only weapons and armor go in a band; anything else (Broken Blade of Heroes, a quest part) is in Cards And Other.
- **Forever's additions are recipes and consumables, not gear:** every Forever-added world drop in ATT's list is a
  recipe (class 9) or a few rare consumables. No new gear world drop shows in the sources. Forever's new gear outdoors
  comes from named creatures, quests and vendors, which ATT files under the zones: Added To Zones lists it. Its
  uncommon gear (about 600 items) stays out by the tab's rule.
- **Drop chances are not shown.** The pools give about 0.1% (blue) and 0.01% (purple) per kill split over the
  pool's items, but ForeverDB has not measured them and Forever may differ.
- **Cards And Other** holds ATT's Darkmoon Faire cards (class 12), the Sealed Writs and other non-gear; "Cloak of
  Flames" (3475) is on ATT's list with a note that it does not currently load, but the build's Item table has it, so
  it stays.
- Show World Drops (the dungeons' option) is unrelated: this tab has no option.

## Regenerate

```
node tools/lootbrowser-data/gen-world.js 1.60.1.71309
```

Needs classic-db (killvalue-data/sqlcache), the CSVs in killvalue-data's cache (UiMap for the zone names), ATT's `world drops`,
`expansion features`, `zones`, `dungeons & raids`, `holidays`, `pvp`, `secrets` and `character` files, its ItemDB
export and `.config/constants/maps.lua`, and ForeverDB's Loot.lua. Since 0.61.0 it reads the names tables of Data.lua and
the Crafting, Factions, PvP and Sets tabs (what they list stays off Added To Dungeons and Added Elsewhere): run it after
gen-sets. It prints the counts and the pool check.
