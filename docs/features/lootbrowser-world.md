# Loot Browser, World Drops tab (key `world`, 2026-12-09, held)

Owner, 2026-12-09: "sounds like for atlas loot we need more tabs like pvp, rep, crafting, sets/world epics, etc."
AtlasLoot calls this World Epics. The tab follows `Catalog.lua`'s contract (docs/features/lootbrowser.md, "Tabs").
Data file: `Features/LootBrowser/TabWorld.lua`, generated, about 61 KB.

## What it shows

- **Left:** under "Gear By Level", a band per ten required levels that has items (Levels 10-19 to 50-59 and Level 60;
  right text is the item count). Under "Recipes And More": Recipes (121) and Cards And Other (32). Under "Forever":
  Added In Forever (93).
- **Middle (a gear band):** Armor (Cloth, Leather, Mail, Plate, Shields), Weapons (One-Handed, Two-Handed, Ranged),
  Other (Cloaks, Jewelry, Off Hands, Relics, Other Gear); only the kinds the band has. Recipes: a list per profession
  (Books are the class 9 books). Added In Forever: its recipes per profession and its other items.
- **Right:** best quality first (epic, then rare), then the highest level, then name. The column is the level you
  must be; a recipe shows "Skill 250". The tip says "Dropped by creatures of levels 53 to 61." (the creature levels
  that can drop it), or "On AllTheThings' world drop list. Creature levels are not in the data." when classic-db has no
  pool for it; "Added in Forever." for Forever's; "Needs Blacksmithing 250." for a recipe. Faction flags `a`/`h` come
  from the item's race limits.

## Where it comes from

- **classic-db** (GPL-3.0): `reference_loot_template_names` entries "NPC LOOT (Blue World Drop) - (Item Levels: a-b) -
  (NPC Levels: c-d)" and "(Purple World Drop)": 130 pools (60200 to 60284 and 60300 to 60344) holding 279 items. An item's
  creature levels are the lowest and highest "NPC Levels" over the pools it is in. The creatures that reference the
  pools (2801) are counted as a check: 21 pools have creatures more than 3 levels outside the name's range (quest
  and special rows), so the names' ranges are used, not the creatures'.
- **AllTheThings** (MIT): `world drops/world drops.lua`, parsed as data (luatext.js). Its 3607 items (every
  quality) give the world drops classic-db's pools lack: 121 recipes, 29 Darkmoon cards, 4 weapons and a few more
  (rare or better only: 157 items). An item stamped `TIMELINE.ADDED_1_60_1` (or under a stamped group) is "Added in
  Forever" (90 items, 64 of them also in ForeverDB's data as seen on bosses of two or more instances), and any other item id 250000 or higher (3 more).
- **ForeverDB** (GPL-3.0 with an attribution term; credit line in the file): Data.lua's `w` flag on items 250000+
  (71 of them): 3 rare consumables not on ATT's list are added from it ("Seen on bosses in two or more instances in
  Forever.").
- **Forever's tables:** names, quality, class, subclass, inventory type (Item), required level and skill (ItemSparse),
  with classic-db and ATT's ItemDB for what ItemSparse lacks.

## Counts (build 1.60.1.71309)

436 items: 283 gear, 121 recipes, 32 others; 279 from the pools, 157 not in a pool; 93 added in Forever. 62 KB.

## Decisions and limits

- **Rare (3) and epic (4) only.** Uncommon (green) world drops are left out: classic-db has 130 more pools for them
  ("Green World Drop", item levels 7 and up) and ATT lists hundreds; that is a second large list and not what World Epics
  means. Add them as a tab option if wanted.
- **Band by required level**, not the creature's: it is what a player shopping for gear knows. The creature levels
  stay in the tip. An item with no required level (a recipe, a card) is not in a band.
- **Forever's additions are recipes and consumables, not gear:** every Forever-added world drop in ATT's list or
  ForeverDB's data is a recipe (class 9) or a few rare consumables. No new gear world drop shows in either source.
- **Drop chances are not shown.** The pools give about 0.1% (blue) and 0.01% (purple) per kill split over the
  pool's items, but ForeverDB has not measured them and Forever may differ.
- **Cards And Other** holds ATT's Darkmoon Faire cards (class 12) and Forever's 3 items; "Cloak of Flames" (3475)
  is on ATT's list with a note that it does not currently load, but the build's Item table has it, so it stays.
- Show World Drops (the dungeons' option) is unrelated: this tab has no option.

## Regenerate

```
node tools/lootbrowser-data/gen-world.js 1.60.1.71309
```

Needs classic-db (killvalue-data/sqlcache), the CSVs in killvalue-data's cache, ATT's `world drops` file and ItemDB
export, and Data.lua for the same build (run gen-data.js first). It prints the counts and the pool check.
