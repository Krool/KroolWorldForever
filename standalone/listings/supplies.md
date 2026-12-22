# KW Supplies Check

- **Folder:** KW_SuppliesCheck
- **CurseForge:** project 1882784, https://www.curseforge.com/wow/addons/kw-supplies-check (created 2026-12-17)
- **Main category:** Bags & Inventory. **More:** Quests & Leveling.
- **Relations:** none.
- **Logo:** `standalone/logos/supplies.png`

## Summary

Warns before you leave town short of supplies in WoW Forever: your spells' reagents, ammo, poisons, pet food, bandages, water, buff food, worn gear or any item you add. It checks at flight masters too, and names what a vendor sells that you lack.

## Description

- As you walk out of a town or an inn's rest area (where rested experience starts and stops), a small card names what your bags are short of. Opening a flight map checks too, before you fly out.
- It stays quiet when you hearth, take a portal or teleport out, while you fly and while you are dead. The same warning does not come back for 10 minutes unless something new runs short.
- It checks the reagents of the spells you know: Ankh for Reincarnation, Fish Oil for Water Walking, Shiny Fish Scales, Soul Shards, Symbols, Candles, Runes, Arcane Powder, Light Feathers, a druid's seeds and berries, a rogue's powders and more, from the game's own data. A spell counts once you have learned it.
- With a bow, crossbow or gun in your ranged slot, warriors and rogues too, it checks your arrows or bullets at your level. It wants enough to fill the quivers and ammo pouches you wear (200 a slot), else one stack, and warns once a whole stack is missing (half of it when it wants one stack). A vendor card says how many stacks to buy.
- A rogue who has learned Poisons is asked for poisons usable at their level (10 at first). A hunter is asked for food their pet eats, by the pet's own diet and level: food too low for the pet does not count (10 at first). Anyone who knows First Aid is asked for bandages they can use (5 at first; not the battleground ones).
- It checks water on a class with mana, and buff food that makes you Well Fed at your level. Plain food is a setting, off at first.
- Repairs: it warns when a piece of gear you wear is worn below 50% (Repair Below: 25%, 50% or 75%), and a vendor that repairs says so.
- Spirit Healer: hover one to see what resurrecting there adds to your repair bill, and it says so in chat as you ask. Everything you wear and carry loses 25% durability, and an item at 10% loses only what it has left, so it prices each item from the game's own repair tables. Full price, before a reputation discount. Below level 10 it is free.
- Each check shows only where it applies: a shaman without Reincarnation is never asked for an Ankh, a character without First Aid for bandages.
- At a vendor that sells something you are short on, the card names it: the reagent, or the best drink, food, pet food or ammo the vendor has for your level. A vendor that repairs says so when your gear is worn.
- `/kwsupplies` opens a window with everything it checks on this character, how many you carry and how many you want. Each wants 1 at first: - and + change that (Shift: 5 at a time), so you can ask for 20 water. Ammo moves a stack at a time. Untick a line to stop checking it on that character, or tick one the settings leave off. Hover a line to see what in your bags counts toward it; Shift-click it to link the item. Your choices are kept per character.
- Drop any item on the box at the bottom of the window to watch it too, or type `/kwsupplies add`, shift-click the item and add a count.
- Hover the card to keep it, click it to hide it, right-click it for the window, shift-drag it to move it.
- Options: when it warns (leaving town, flight masters, vendors), what it checks (class reagents, ammo, poisons, pet food, water, buff food, food, bandages, repairs and how worn, the Spirit Healer's cost), the sound (Soft Chime, Page Turn or None), and a chat line as well.
- It counts your bags, not the bank. It never buys, uses or moves anything.
- `/kwsupplies list` puts the check in chat. `/kwsupplies test` shows the card.

Settings: Esc > Options > AddOns > KW Supplies Check.

Part of [Krool World Forever](https://www.curseforge.com/wow/addons/krool-world-ui), the bundle with every KW addon in one. Its page links each of them. Install one or the other: next to the bundle, this copy switches itself off.

**Found a bug, or want something added?** Comment on this page, or open an issue on [GitHub](https://github.com/Krool/KroolWorldForever/issues). For a bug, type `/kwsupplies errors` in game and include what it prints.

Open source (GPL-3.0): https://github.com/Krool/KroolWorldForever

[Donate](https://ko-fi.com/kroolworld)
