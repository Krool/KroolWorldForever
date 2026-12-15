# KW Reagent Uses

- **Folder:** ReagentUses (kept from before it joined the bundle, so first users update in place)
- **CurseForge:** project 1804597, slug `reagent-uses` (the one KW page without "kw-" in its address)
- **Main category:** Professions. **More:** Tooltip.
- **Relations:** none.
- **Logo:** the one made for the old ReagentUses repo, already on the CurseForge page (none in `standalone/logos/`).

## Summary

Hold Ctrl over a crafting material to see every recipe that uses it, or search any recipe for its reagents and who makes each one. Colored by your skill, with where each recipe is learned. Built from WoW Forever's own recipe data.

## Description

Hold Ctrl over a crafting material and its tooltip lists every recipe that uses it, grouped by profession. Your own professions come first.

- Recipe names take the crafting window's colors for your skill: orange, yellow, green, grey. Red means your skill is still below the level the recipe is learned at.
- The right side says who knows the recipe: you, and your other characters. Otherwise it says where the recipe is learned (Starter, Trainer, Vendor, Drop, Fishing, Quest, Recipe) and at what skill.
- "x4" is how many of the material a recipe takes. "(used in 95)" means what the recipe makes goes into 95 more recipes, so Silk Cloth leads you to Bolt of Silk Cloth.
- A clicked chat link shows the list without the key.

**Search** (`/ru search`, or the search box at the top of the Krool World hub in the bundle)

Type part of a name: a recipe, what it makes, or a material. Every profession is searched at once, not just the one you have open. Click a result for its page:

- **How it is made:** the profession and skill, where the recipe is learned, its yellow and grey levels, and who of your characters knows it.
- **Its reagents,** with how many of each and which profession makes them. Click one to open its own page, so Inlaid Mithril Cylinder leads to Mithril Bar and on to Smelt Mithril. Back returns.
- **What uses it,** grouped by profession, as the tooltip lists it.

Shift-click a result to link it in chat. The window resizes from its corner and remembers the size.

**Settings** (Esc > Options > AddOns > KW Reagent Uses, or type /ru)

- **Show With:** Ctrl (the default), Alt, Shift, or Always Show.
- **Show Hint:** a one-line hint while the key is up.
- **Show Other Characters:** name your other characters who know each recipe.
- **Hide Grey Recipes:** leave out recipes that give no skill points (off by default).
- **Recipes Shown:** how many recipes the tooltip lists, 5 to 50 (15 by default).

Your other characters show up after each one opens its own profession window once. `/ru chars` lists them: untick a bank alt to leave it out.

The recipe data comes from WoW Forever's own game files, including the roughly 900 recipes Forever added to the Vanilla set. Trainer levels and recipe sources come from the cmangos classic database. A recipe whose source isn't known yet shows as "Recipe".

Inspired by MasterTradeSkills for Vanilla and Turtle WoW. This is a fresh write for Forever.

Part of [Krool World Forever](https://www.curseforge.com/wow/addons/krool-world-ui), the bundle with every KW addon in one. Its page links each of them. Install one or the other: next to the bundle, this copy switches itself off.

**Found a bug, or want something added?** Comment on this page, or open an issue on [GitHub](https://github.com/Krool/KroolWorldForever/issues). For a bug, type `/ru errors` in game and include what it prints.

Open source (GPL-3.0): https://github.com/Krool/KroolWorldForever

[Donate](https://ko-fi.com/kroolworld)
