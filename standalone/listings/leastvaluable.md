# KW Least Valuable

- **Folder:** KW_LeastValuable
- **Main category:** Bags & Inventory. **More:** Auction & Economy.
- **Relations:** Auctionator, optional.
- **Logo:** `standalone/logos/leastvaluable.png`

## Summary

A copper coin on the bag slot worth the least, so you know what to sell or drop first. When your bags are full and you loot, it says whether the loot is worth making room for.

## Description

- A copper coin marks the bag slot worth the least: its whole stack, at the best of its vendor price, auction price and, on a character with Enchanting, disenchant value.
- It never marks quest items, keys, ammunition, class reagents, profession tools, unopened containers (clams, lockboxes), equipment-set gear, buff food (Well Fed) or worthless items like the Hearthstone. Plain food, like the stray apples and ham you pick up, counts like anything else. `/kwl ignore` skips anything else you keep.
- When your bags are full and you try to loot, a card beside the loot window names that item and its value against the loot's, and says whether the loot is worth making room for. Its < and > buttons step through the next cheapest items, and Never Mark stops one from being marked (`/kwl unignore` brings it back). For a potion, elixir, flask or scroll you can use, it says so, with a Use button: one click uses one and frees the slot when it is the last (out of combat only).
- The coin shows in the default bags. With a bag addon, the tooltip line and `/kwl` still work.
- The card keeps off your open bags, and you can drag it.
- The card has a Delete button for the item it shows. It deletes only when you click it, and it asks first. You can switch the question off (a rare or better item still asks), or the button itself. Nothing is ever deleted or used by itself.
- Auction prices come from Auctionator. Without it, it goes by vendor prices and leaves tradable green or better items unmarked, since it cannot price them.
- In the Krool World Forever bundle, with Market Movers on, a lone listing far under an item's usual price is passed over: the item is valued at its usual price and marked "low listing", so one cheap listing can't make it look worthless.
- Never Mark Crafting Materials (off by default) keeps crafting materials from being marked: here, every item the game calls a crafting material. In the Krool World Forever bundle it keeps only the cloth, leather, ore, herbs and meat a recipe your character knows uses (from Reagent Uses).

**Works with:** [Auctionator](https://www.curseforge.com/wow/addons/auctionator) (optional) for auction prices; without it, vendor prices, and tradable green or better items are left unmarked.

`/kwl` lists the five least valuable slots. Settings: Esc > Options > AddOns > KW Least Valuable.

Part of [Krool World Forever](https://www.curseforge.com/wow/addons/krool-world-ui), the bundle with every KW addon in one. Its page links each of them. Install one or the other: next to the bundle, this copy switches itself off.

**Found a bug, or want something added?** Comment on this page, or open an issue on [GitHub](https://github.com/Krool/KroolWorldForever/issues). For a bug, type `/kwl errors` in game and include what it prints.

Open source (GPL-3.0): https://github.com/Krool/KroolWorldForever

[Donate](https://ko-fi.com/kroolworld)
