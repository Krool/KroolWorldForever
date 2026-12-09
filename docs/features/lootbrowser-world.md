# Loot Browser, World Drops tab (key `world`, 2026-12-09, held)

Owner, 2026-12-09: "sounds like for atlas loot we need more tabs like pvp, rep, crafting, sets/world epics, etc."
AtlasLoot calls this World Epics. The tab follows `Catalog.lua`'s contract (docs/features/lootbrowser.md, "Tabs").
Data file: `Features/LootBrowser/TabWorld.lua`, generated, about 89 KB.

## What it shows

- **Left:** under "Gear By Level", a band per ten required levels that has items (Levels 10-19 to 50-59 and Level 60;
  right text is the item count). Under "Recipes And More": Recipes (324, uncommon and better) and Cards And Other (33).
  Under "Forever": Added In Forever (104).
- **Middle (a gear band):** Armor (Cloth, Leather, Mail, Plate, Shields), Weapons (One-Handed, Two-Handed, Ranged),
  Other (Cloaks, Jewelry, Off Hands, Relics, Other Gear); only the kinds the band has. Recipes: a list per profession
  (Books are the class 9 books). Added In Forever: its recipes per profession and its other items.
- **Right:** best quality first (epic, then rare, then uncommon recipes), then the highest level, then name. The
  column is the level you must be, empty when the item has none; a recipe shows "Skill 250". The tip says "Dropped by
  creatures of levels 53 to 61." (a gear pool's creature levels), "Dropped by creatures of about level 26." (a recipe
  pool, whose levels are rough) or "of level 52 and up" (a book pool), "Drops from creatures all over Azeroth." (the
  Sealed Writs, from ATT), or "On AllTheThings' world drop list. Creature levels are not in the data." when classic-db
  has no pool for it; "Added in Forever." for Forever's; "Needs Blacksmithing 250." for a recipe. Faction flags `a`/`h`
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
- No ForeverDB data since 2026-12-09: the tab took Forever items Data.lua tagged `w` (seen on bosses of two or more
  instances); that rule is gone from Data.lua, and the three items it alone added were the Sealed Writs.

## Counts (build 1.60.1.71309)

635 items: 278 gear, 324 recipes, 33 others; 502 from classic-db's pools, 133 only on ATT's list; 104 added in Forever.
89 KB. (Before 2026-12-09: 436 items, 283 gear, 121 recipes, 32 others, 93 added.)

## Decisions and limits

- **Rare (3) and epic (4) gear only; recipes from uncommon (2) up** (review, 2026-12-09: 196 green recipes on
  ATT's list and 186 in classic-db's recipe pools were missing). Uncommon gear stays out: classic-db has 130 more pools for
  it ("Green World Drop", item levels 7 and up) and ATT lists hundreds; that is a second large list and not what
  World Epics means. Add it as a tab option if wanted.
- **Band by required level**, not the creature's: it is what a player shopping for gear knows. The creature levels
  stay in the tip. Gear with no required level is banded by the lowest creature level and its column stays empty.
  Only weapons and armor go in a band; anything else (Broken Blade of Heroes, a quest part) is in Cards And Other.
- **Forever's additions are recipes and consumables, not gear:** every Forever-added world drop in ATT's list is a
  recipe (class 9) or a few rare consumables. No new gear world drop shows in the sources.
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

Needs classic-db (killvalue-data/sqlcache), the CSVs in killvalue-data's cache, ATT's `world drops` and `expansion
features` files and ItemDB export. It no longer reads Data.lua. It prints the counts and the pool check.
