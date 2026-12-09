# Loot Browser: Crafting tab

Held with Loot Browser (owner-only until the owner lifts the hold). Owner's request, 2026-12-09: "we need more
tabs like pvp, rep, crafting, sets/world epics". This is the Crafting tab: what each profession makes.
The tab shows when `KroolWorldForever/Features/LootBrowser/TabCrafting.lua` loads (contract: `Catalog.lua`).

## What it shows

- **Left, Professions:** Alchemy, Blacksmithing, Engineering, Leatherworking, Tailoring, Enchanting, then under
  "Secondary And Gathering": Cooking, First Aid, Poisons, Mining. Each row's tip gives its item count and how many
  Forever added.
  - Enchanting lists only the items it makes (rods, oils, wands, and the odd trinket Forever's table gives it). The
    171 enchants themselves make no item and are left out.
  - Mining is smelting (bars and stones). Poisons is the rogue's list. Both are small and cost nothing to carry.
  - Herbalism, Skinning and Fishing make nothing and are not listed.
- **Middle, categories** under section headers: Armor (cloth, leather, mail and plate by slot: Head, Shoulders,
  Chest, Wrists, Hands, Waist, Legs, Feet; then Cloaks, Shields, Shirts, Trinkets and the rest), Weapons (by kind),
  Consumables (potions, elixirs and flasks, food, bandages, enhancements, poisons), Bags And Ammunition, Tools And
  Devices (Gadgets, Toys And Tools), Materials And Reagents, Other. A category comes from the created item's class,
  subclass and slot in Forever's Item table. Chest holds robes too.
- **Specializations:** a last section per profession with one list per specialization: Armorsmith, Weaponsmith,
  Master Axesmith, Master Hammersmith, Master Swordsmith (Blacksmithing), Gnomish Engineer, Goblin Engineer,
  Dragonscale, Elemental and Tribal Leatherworking. These recipes are also in their normal category, with a `*`
  after the skill.
- **Right, items made**, sorted by the skill the recipe is learned at (the column). `?` means the skill is not
  recorded (47 recipes: vendor and quest recipes whose recipe item carries no skill, and Forever additions with no
  source); those sort by the recipe's yellow skill.
- **Tooltip lines**, in order: the profession and skill when an item is made by more than one recipe; "Needs the
  X specialization."; "Added in Forever." or "Forever changed this recipe: reagents, skill."; how it is learned
  (taught by trainers with the fee, known from the start, learned from its Plans/Pattern/Recipe/Schematic, who sells
  that, what drops it and how many sources, the quest, the reputation); then "Uses" and the reagents.

## Where each piece comes from

| Piece | Source |
|---|---|
| Which recipes exist, what each makes, yellow and grey skill, learn skill, reagents | Forever's own client tables (SkillLineAbility, SpellEffect, SpellReagents, TradeSkillCategory...), through Reagent Uses' generated `Data.lua` (read as text; `tools/reagents-data/gen-data.js`). The authority. |
| Specializations | Skill-Up Odds' `Trainers.lua` (`taught` spec, `specs`), plus the recipe item's `RequiredAbility` in ItemSparse for what trainers do not teach: the three Master weaponsmiths (spells 17039-17041, named from SpellName) |
| Item name, quality, class, subclass, slot | Forever's Item and ItemSparse tables via `common.js` (names of Forever's added items come from AllTheThings' exports, as in the other tabs) |
| Recipe item, drops, quests, reputation id, trainer fee, what Forever changed, "new in Forever" | ForeverDB.net's `Data/Recipes.lua` (GPL-3.0 with an attribution term; its credit line is copied into the file header) |
| Who sells a recipe item | cmangos classic-db (`npc_vendor`, `npc_vendor_template`) |
| Rank needed from a faction | classic-db `item_template` plus a faction-name list in the generator (see Limits) |
| Added in Forever | any of: ForeverDB's flag, AllTheThings' `crafted items/01 - Forever Release.lua` (items) or `ADDED_1_60_1` recipes in `professions/*.lua`, a recipe spell classic-db does not have. Run 71309: 838 recipes, the three signals agree within 20. |

Credits (ForeverDB, Forever's tables, AllTheThings MIT, classic-db GPL-3.0) are in the file's header and in the tab's
footer tooltip. Nothing is downloaded: the generator throws when a cached file is missing.

## Counts (build 1.60.1.71309)

- 10 professions, 119 lists, 1,925 list entries, 1,922 distinct items (6 are made by two recipes, such as Gordok
  Ogre Suit, which shows under Tailoring and Leatherworking). 1,928 recipes kept; 241 skipped for making no item
  (Enchanting 171, Leatherworking 32, Blacksmithing 21, Tailoring 16, Engineering 1).
- Items per profession: Alchemy 176, Blacksmithing 405, Engineering 239, Leatherworking 464, Tailoring 394,
  Enchanting 54, Cooking 123, First Aid 31, Poisons 22, Mining 17.
- 117 recipes need a specialization. 838 recipes were added in Forever.
- File size about 385 KB (about 310 KB of it tips and 70 KB item names). Item strings `id:skill[*]`, not tables.

## Limits and decisions

- **Reagents come with the recipe, not the result.** An item made by two recipes gets both blocks in one tip.
- **Armor is split by slot always**, so lists are many (119) and some hold one item. A search by the list name
  ("plate hands") finds them.
- **Specialization recipes appear twice** (category and specialization list) so a player looking for plate chests
  sees Armorsmith plate, marked `*`. The search shows an item once.
- **The faction list is hand-written** (21 vanilla faction ids in `FACTIONS`). ForeverDB names three ids this
  list lacks (2758, 2740, 2787, Forever's own); those recipes simply carry no reputation line. A recipe item's
  classic-db reputation requirement is shown only for a known faction.
- **Drops** are ForeverDB's creature names, two shown and a count of the rest; classic-db's loot tables are not
  walked. **Vendors** are classic-db's, so vendors Forever added are not named (a vendor count is used if ForeverDB
  has one and classic-db none).
- **Recipe items are the one-to-one ones.** Reagent Uses leaves out an item that teaches two recipes, so ForeverDB's
  recipe item fills that in.
- The trainer fee is ForeverDB's, seen at a Forever trainer. "Taught by trainers" does not say which rank of
  trainer: Skill-Up Odds has that.
- No yellow, green or grey line: Skill-Up Odds shows those, and they cost 75 KB here.

## Regenerate

When a build changes recipes, regenerate Reagent Uses' `Data.lua` and Skill-Up's `Trainers.lua` first (the generator
checks both for the same build), then:

```
node tools\lootbrowser-data\gen-crafting.js <build>          # writes Features/LootBrowser/TabCrafting.lua
node tools\lootbrowser-data\gen-crafting.js <build> --hist    # also prints what each profession's categories hold
cd tools\test; node run.js lootbrowser
```

`run.js` checks the file's `build` against the API allowlist like the other data files. Tests:
`tools/test/lootbrowser/tab_crafting.lua`.
