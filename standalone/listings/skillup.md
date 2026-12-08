# KW Skill-Up Odds

- **Folder:** KW_SkillUpOdds
- **Main category:** Professions. **More:** Auction & Economy.
- **Relations:** Auctionator, optional. QuestieDB, optional.
- **Logo:** `standalone/logos/skillup.png`

## Summary

In the crafting window: each recipe's chance of a skill point, a panel ranking recipes by what a point costs, who sells the recipes you lack, the nearest teacher of your next rank, and craft profit on recipe tooltips.

## Description

- Beside each recipe's arrow in the crafting window: the chance it gives a skill point.
- The chance runs from 100% at yellow to 8% just before grey: the usual straight line, lifted near grey to fit 1,100 measured crafts. Every yellow or green craft on your characters tunes it. Hover for the numbers and what a point costs.
- A Next Skill Point panel ranks your learned recipes by the gold a point costs on average, and only reorders when a recipe is clearly cheaper.
- Tick Show recipes you don't know under the panel to rank the recipes you could learn at your skill as well. They get a grey icon, a blue name and where to learn them (trainer, vendor, drop or quest). Untick it to hide them again.
- With [QuestieDB](https://www.curseforge.com/wow/addons/questiedb) installed, a recipe you don't know names the vendors of your side that sell it, nearest first, with zone and distance. Forever's new patterns included. Click it for a map pin on the nearest. A recipe only the other side's vendors sell is left out, unless a trainer, a drop or a quest also teaches it.
- At your skill cap the panel names the rank to learn next and who teaches it, nearest first: trainers (Forever's new ones included), the vendors of the Expert cooking, first aid and fishing books, and the Artisan quest givers. Click one for a map pin. A trainer you visit who teaches a rank it did not know about is added.
- Prices come from Auctionator when you have it, and from the vendor prices it has seen. Materials are priced for the crafts of your next 10 points.
- At the auction house, Check Prices under the panel searches those materials and prices each at the cheapest listings that cover the grind, so one cheap listing does not set the price. A search of your own in the Buy tab counts too.
- In the Krool World Forever bundle, Market Movers' scan record adds two things. A listing far under the usual price is taken for bait: priced at the usual and marked low listing until a search shows more sell that low. And the Usual prices box under the panel ranks by the median of a week instead.
- A potion, bar or other stacking result that sells at auction for more than its reagents cost shows as a gain, and ranks ahead of every recipe that costs gold.
- On a recipe's tooltip (Plans, Patterns, Formulas and the like), Craft Profit under Auctionator's lines says what one craft earns: what the item it makes sells for, at auction after the 5% cut or to a vendor, less its materials.
- `/kwu` shows how your crafts sit against the curve, overall and range by range.

**Works with:** [Auctionator](https://www.curseforge.com/wow/addons/auctionator) (optional) for auction prices; without it, only the vendor prices it has seen. [QuestieDB](https://www.curseforge.com/wow/addons/questiedb) (optional) to name who sells a recipe; without it, the panel says a vendor sells it, not which one.

Settings: Esc > Options > AddOns > KW Skill-Up Odds.

Part of [Krool World Forever](https://www.curseforge.com/wow/addons/krool-world-ui), the bundle with every KW addon in one. Its page links each of them. Install one or the other: next to the bundle, this copy switches itself off.

**Found a bug, or want something added?** Comment on this page, or open an issue on [GitHub](https://github.com/Krool/KroolWorldForever/issues). For a bug, type `/kwu errors` in game and include what it prints.

Open source (GPL-3.0): https://github.com/Krool/KroolWorldForever

[Donate](https://ko-fi.com/kroolworld)
