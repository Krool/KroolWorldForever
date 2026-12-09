# Loot Browser: Crafting tab

Held with Loot Browser (owner-only until the owner lifts the hold). Owner's request, 2026-12-09: "we need more
tabs like pvp, rep, crafting, sets/world epics". This is the Crafting tab: what each profession makes.
The tab shows when `KroolWorldForever/Features/LootBrowser/TabCrafting.lua` loads (contract: `Catalog.lua`).

## What it shows

- **Left, Professions:** Alchemy, Blacksmithing, Engineering, Leatherworking, Tailoring, Enchanting, then under
  "Secondary And Gathering": Cooking, First Aid, Poisons, Mining, Herbalism, Skinning, Fishing. Each row's tip gives
  its item count and how many Forever added.
  - Enchanting lists only the items it makes (rods, oils, wands, staves, orbs, relics, trinkets, camp stations). The
    171 enchants make no item and are left out.
  - Mining is smelting plus Forever's camp items (Lodestone, Rock Garden, Molten Foundry). Poisons is the rogue's
    list.
  - Herbalism, Skinning and Fishing make three camp items each in Forever (Greenhouse, Camp Chair, Fishing Hut...);
    their tips say "Camp items only."
- **Middle, categories** under section headers: Armor (cloth, leather, mail and plate by slot: Head, Shoulders,
  Chest, Wrists, Hands, Waist, Legs, Feet; then Cloaks, Shields, Shirts, Trinkets and the rest), Weapons (by kind),
  Consumables (potions, elixirs and flasks, food, bandages, enhancements, poisons), Bags And Ammunition, Tools And
  Devices (Gadgets, Toys And Tools), Materials And Reagents, Other. A category comes from the created item's class,
  subclass and slot in Forever's Item table. Chest holds robes too.
- **Specializations:** a last section per profession with one list per specialization: Armorsmith, Weaponsmith,
  Master Axesmith, Master Hammersmith, Master Swordsmith (Blacksmithing), Gnomish Engineer, Goblin Engineer,
  Dragonscale, Elemental and Tribal Leatherworking. These recipes are also in their normal category, with a `*`
  after the skill.
- **Right, items made**, sorted by the skill the recipe is learned at (the column).
  - `~` before the skill marks an estimate (208 recipes): Classic's trainer level, moved by as much as Forever moved
    the recipe's yellow skill (Reagent Uses does that shift). The tip says so. Nobody has seen these in game.
  - `?` means the skill is not recorded (31 recipes: Forever additions with no source and no skill anywhere, such as
    the Faction Banners and Mana Well); those sort by the recipe's yellow skill.
  - Item flags (`Catalog.lua`): `a` or `h` when only one side can learn it (21 Alliance, 14 Horde), `x` when every
    way to learn it is content Forever has not opened (35 items; the window dims them and adds `CLOSED_NOTE`). A
    list whose items are all `x` is `closed = true` (Engineering's Shields: Force Reactive Disk).
- **Tooltip lines**, in order: the profession and skill when an item is made by more than one recipe; "The skill is
  an estimate..."; "Needs the X specialization."; "Added in Forever.", or "Moved from Alchemy in Forever." (the six
  First Aid healing potions; the six Blacksmithing recipes Forever gave Leatherworking say Blacksmithing), or
  "Forever changed its reagents, its skill colors and what it makes."; how it is learned (taught by trainers with
  the fee; known from the start; learned from its Plans/Pattern/Recipe/Schematic, with the standing it needs, who
  sells it and "(limited supply)" when every seller has few; Merchant's Favor and how many Forever vendors players
  saw; what drops it; the lockbox or container it is found in; fished up; the quest); "Station:" for a station other
  than an anvil, forge or cooking fire; "Makes 5." when a craft makes more than one; then "Uses" and the reagents.

## Where each piece comes from

| Piece | Source |
|---|---|
| Which recipes exist, what each makes, yellow and grey skill, reagents | Forever's own client tables (SkillLineAbility, SpellEffect, SpellReagents, TradeSkillCategory...), through Reagent Uses' generated `Data.lua` (read as text; `tools/reagents-data/gen-data.js`). The authority. Where it lost the item a recipe makes, ForeverDB's is used only when Forever's ItemSparse has that item (none at 71309; see Limits). |
| Learn skill | In order: known from the start (1); the recipe item's `RequiredSkillRank` in Forever's ItemSparse (1 and values above the yellow skill included); Reagent Uses' learn skill (a Classic trainer level, shifted: marked `~` when Forever moved the colors); a Classic trainer at skill 1; ForeverDB's. |
| Specializations | Skill-Up Odds' `Trainers.lua` (`taught` spec, `specs`); the recipe item's `RequiredAbility` in ItemSparse (the three Master weaponsmiths, spells 17039-17041, named from SpellName); and a recipe every classic-db trainer of which is that specialization's own (its quest givers, trainers whose `trainerspell` asks for it, and trainers with the same title): Goblin Mortar and Goblin Mining Helmet. A recipe item that asks for no specialization lets anyone learn the recipe, so no `*` and "Goblin Engineer trainers teach it too" (Goblin Rocket Boots). Only an item ItemSparse has and something places counts (AllTheThings' Forever database, or a classic-db seller, drop or container), so a Season of Discovery copy such as Goblin Mining Helmet's 221336 does not. |
| Item name, quality, class, subclass, slot | Forever's Item and ItemSparse tables via `common.js` (names of Forever's added items come from AllTheThings' exports, as in the other tabs) |
| Recipe item, drops (names), quests, trainer fee and trainers per side (`tn`), Merchant's Favor (`fav`), Forever vendors seen (`vf`), recipe item not in the client (`mi`), station (`fo`), yield, what Forever changed, "new in Forever" | ForeverDB.net's `Data/Recipes.lua` (GPL-3.0 with an attribution term; its credit line is copied into the file header). ForeverDB's recipe item wins over Reagent Uses' list, which keeps retired copies. |
| Standing a recipe item needs | Forever's ItemSparse (`MinFactionID`, `MinReputation`), then classic-db `item_template`. Names: gen-factions.js `FACTION_IDS` plus the city factions. |
| Who sells a recipe item, how many, which side | cmangos classic-db (`npc_vendor`, `npc_vendor_template` with `maxcount`; the seller's FactionTemplate `EnemyGroup` in Forever's table gives its side) |
| Drops, containers, fishing; trainers | classic-db loot tables (reference tables followed), `creature` spawns for closed maps, `npc_trainer` and `npc_trainer_template` |
| One side only | Forever's SkillLineAbility `RaceMasks`; else the sides of every way to learn it (sellers, ForeverDB's trainers per side, the quests' `RequiredRaces` in classic-db) |
| Added in Forever | ForeverDB's flag when it has the recipe; else AllTheThings' `crafted items/01 - Forever Release.lua` (items) or `ADDED_1_60_1` recipes in `professions/*.lua`, or a recipe spell classic-db does not have. "Moved from" when ForeverDB names Classic's profession (`wp`) or Classic Era's SkillLineAbility had another profession make the item. |
| Closed content (`x`) | `common.js`: `CLOSED_MAPS` (a creature whose every spawn is there), `CLOSED_NPCS`, `CLOSED_FACTIONS` (Zandalar Tribe, Brood of Nozdormu); and ForeverDB's `mi` (the recipe item is not in the client). |

Credits (ForeverDB, Forever's tables, AllTheThings MIT, classic-db GPL-3.0) are in the file's header and in the tab's
footer tooltip. Nothing is downloaded: the generator throws when a cached file is missing.

## Counts (build 1.60.1.71309)

- 13 professions, 122 lists, 1,927 list entries, 1,924 distinct items (6 are made by two recipes, such as Gordok
  Ogre Suit, which shows under Tailoring and Leatherworking). 1,930 recipes kept.
- Items per profession: Alchemy 176, Blacksmithing 405, Engineering 237, Leatherworking 464, Tailoring 391,
  Enchanting 54, Cooking 123, First Aid 30, Poisons 21, Mining 17, Herbalism 3, Skinning 3, Fishing 3.
- 241 recipes skipped for making no item the client has: 170 enchants, and 71 recipes whose item Forever's
  ItemSparse lacks (Reagent Uses zeroes them; ForeverDB names the item): 68 of Forever's skill-300 set pieces
  (Justice, Glory, Grovekeeper, Wildstalker, Grimstitch, Spiritcaller, Manaflare, Conviction, Demonheart), the
  classic Demon Forged Breastplate and Smoking Heart of the Mountain, and Forever's Serrated Strap. They come back
  when the client has the items.
- Left out: 1 NYI name (Gnomish Weather Machine NYI), 5 Season of Discovery leftovers ForeverDB marks `sp` with no
  sign Forever sells, trains or gives them, and Occult Poison II (no source, no ForeverDB row, not a Classic spell).
- 119 recipes need a specialization; 208 skills are estimates; 31 are not recorded; 822 recipes were added in
  Forever, 12 moved from another profession.
- 143 tips still name no way to learn the recipe (584 before this pass): the recipe item has no seller, drop or quest
  in any local source (the Lunar Festival rockets, Stormcloth, Icebane and Obsidian plans).
- File size about 440 KB. Item strings `id:skill[*][:flags]`, not tables.

## Limits and decisions

- **Reagents come with the recipe, not the result.** An item made by two recipes gets both blocks in one tip.
- **Armor is split by slot always**, so lists are many (122) and some hold one item. A search by the list name
  ("plate hands") finds them.
- **Specialization recipes appear twice** (category and specialization list) so a player looking for plate chests
  sees Armorsmith plate, marked `*`. The search shows an item once.
- **Estimates are marked, not fixed.** ForeverDB's own skill differs on many of the 208 (Fine Leather Cloak: 50
  here, 70 there, 85 in Classic); neither is seen in game, so the shifted figure stays with a `~`.
- **Drops** are ForeverDB's creature names when it has them, else classic-db's loot tables; two are shown and a
  count of the rest. **Vendors** are classic-db's, named; Forever's are a count from ForeverDB (`vf`), as ForeverDB
  does not name them.
- **Closed** needs every way to be closed: a recipe that also drops in the open world or sells for open reputation
  stays open. A creature with no spawn in classic-db counts as open. Hydraxian Waterlords, Thorium Brotherhood,
  Argent Dawn and Cenarion Circle recipes are open (only `CLOSED_FACTIONS` close a reputation).
- The trainer fee is ForeverDB's, seen at a Forever trainer. Skill-Up Odds shows classic-db's fee, which differs on
  257 of 363 recipes (199 exactly 10/9 apart); not settled here.
- No yellow, green or grey line: Skill-Up Odds shows those.

## Regenerate

When a build changes recipes, regenerate Reagent Uses' `Data.lua` and Skill-Up's `Trainers.lua` first (the generator
checks both for the same build). It also reads Classic Era's SkillLineAbility from Reagent Uses' cache
(`tools/reagents-data/cache/1.15.9.70576/`) and gen-factions.js's faction names. Then:

```
node tools\lootbrowser-data\gen-crafting.js <build>          # writes Features/LootBrowser/TabCrafting.lua
node tools\lootbrowser-data\gen-crafting.js <build> --hist    # also prints what each profession's categories hold
cd tools\test; node run.js lootbrowser
```

Regenerate the Sets tab after it (gen-sets.js reads this file's lists for crafted pieces). `run.js` checks the file's `build` against the API allowlist like the other data files. Tests:
`tools/test/lootbrowser/tab_crafting.lua`.
