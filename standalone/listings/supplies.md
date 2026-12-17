# KW Supplies Check

- **Folder:** KW_SuppliesCheck
- **CurseForge:** project 1882784, https://www.curseforge.com/wow/addons/kw-supplies-check (created 2026-12-17)
- **Main category:** Bags & Inventory. **More:** Quests & Leveling.
- **Relations:** none.
- **Logo:** `standalone/logos/supplies.png`

## Summary

Warns before you leave town short of supplies in WoW Forever: your spells' reagents (Ankh, Fish Oil, Soul Shards), arrows or bullets, water, buff food or any item you add. It checks at flight masters too, and names what a vendor sells that you lack.

## Description

- As you walk out of a town or an inn's rest area (where rested experience starts and stops), a small card names what your bags are short of. Opening a flight map checks too, before you fly out.
- It stays quiet when you hearth, take a portal or teleport out, while you fly and while you are dead. The same warning does not come back for 10 minutes unless something new runs short.
- It checks the reagents of the spells you know: Ankh for Reincarnation, Fish Oil for Water Walking, Shiny Fish Scales, Soul Shards, Symbols, Candles, Runes, Arcane Powder, Light Feathers, a druid's seeds and berries, a rogue's powders and more, from the game's own data. A spell counts once you have learned it.
- With a bow, crossbow or gun in your ranged slot, warriors and rogues too, it checks your arrows or bullets at your level. It wants enough to fill the quivers and ammo pouches you wear (200 a slot), else one stack, and warns once a whole stack is missing. A vendor card says how many stacks to buy.
- It checks water on a class with mana, and buff food that makes you Well Fed at your level. Plain food is a setting, off at first.
- At a vendor that sells something you are short on, the card names it: the reagent, or the best drink, food or ammo the vendor has for your level.
- `/kwsupplies` opens a window with everything it checks on this character, how many you carry and how many you want. Each wants 1 at first: - and + change that (Shift: 5 at a time), so you can ask for 20 water. Ammo moves a stack at a time. Untick a line to stop checking it. Your choices are kept per character.
- Drop any item on the box at the bottom of the window to watch it too, or type `/kwsupplies add`, shift-click the item and add a count.
- Hover the card to keep it, click it to hide it, right-click it for the window, shift-drag it to move it.
- Options: when it warns (leaving town, flight masters, vendors), what it checks (class reagents, ammo, water, buff food, food), the sound (Soft Chime, Page Turn or None), and a chat line as well.
- It counts your bags, not the bank. It never buys, uses or moves anything.
- `/kwsupplies list` puts the check in chat. `/kwsupplies test` shows the card.

Settings: Esc > Options > AddOns > KW Supplies Check.

Part of [Krool World Forever](https://www.curseforge.com/wow/addons/krool-world-ui), the bundle with every KW addon in one. Its page links each of them. Install one or the other: next to the bundle, this copy switches itself off.

**Found a bug, or want something added?** Comment on this page, or open an issue on [GitHub](https://github.com/Krool/KroolWorldForever/issues). For a bug, type `/kwsupplies errors` in game and include what it prints.

Open source (GPL-3.0): https://github.com/Krool/KroolWorldForever

[Donate](https://ko-fi.com/kroolworld)
