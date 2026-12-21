# KW Skill-Up Odds

- **Folder:** KW_SkillUpOdds
- **Main category:** Professions. **More:** Auction & Economy.
- **Relations:** Auctionator, optional. QuestieDB, optional.
- **Logo:** `standalone/logos/skillup.png`

## Summary

In the crafting window: each recipe's chance of a skill point, a panel ranking recipes by what a point costs, a planned route to 300 with shopping lists, who sells the recipes you lack, the nearest teacher of your next rank, and craft profit.

## Description

- Beside each recipe's arrow in the crafting window: the chance it gives a skill point.
- The chance falls in a straight line from 100% at yellow to 8% just before grey, nudged up near grey to match 1,100 measured crafts. Every yellow or green craft on your characters tunes it further. Hover for the numbers and what a point costs.
- A Next Skill Point panel ranks your learned recipes by the gold a point costs on average. A recipe moves up only when its point is at least 10% cheaper, so the list does not jump around.
- Tick Show recipes you don't know under the panel to rank the recipes you could learn at your skill as well. They get a grey icon, a blue name and where to learn them (trainer, vendor, drop or quest). Untick it to hide them again.
- With [QuestieDB](https://www.curseforge.com/wow/addons/questiedb) installed, a recipe you don't know names the vendors of your side that sell it, nearest first, with zone and distance, including the patterns Forever added. Click it for a map pin on the nearest. A recipe only the other side's vendors sell is left out, unless a trainer, a drop or a quest also teaches it.
- At your skill cap the panel names the rank to learn next and who teaches it, nearest first: trainers (including the ones Forever added), the vendors of the Expert cooking, first aid and fishing books, and the Artisan quest givers. Click one for a map pin. A trainer you visit who teaches a rank it did not know about is added. With [TomTom](https://www.curseforge.com/wow/addons/tomtom) installed, the map pin also points its arrow there.
- Prices come from Auctionator when you have it, and from the vendor prices it has seen. Materials are priced for the crafts of your next 10 points.
- At the auction house, Check Prices under the panel searches those materials and prices each at the cheapest listings that cover the grind, so one cheap listing does not set the price. A search of your own in the Buy tab counts too.
- In the Krool World Forever bundle, Market Movers' scan record adds two things. A lone listing far under the usual price is passed over: the material is priced at the usual and marked "low listing" until a search shows more selling that low. And the Usual prices box under the panel ranks by the median of a week instead.
- A potion, bar or other result that sells at auction for more than its reagents cost shows as a gain, and ranks ahead of every recipe that costs gold. Gear counts too, at no more than its usual price.
- On a recipe's tooltip (Plans, Patterns, Formulas and the like), Craft Profit under Auctionator's lines says what one craft earns: what the item it makes sells for, at auction after the 5% cut or to a vendor, less its materials.
- Plan Route under the panel plans the cheapest expected way from your skill to the skill you pick with its End At slider (up to 300), at your saved prices: what to craft and how many, in parts of 75 points from where you are. Each part has its shopping list and its trainer visits (the next rank, the recipes to learn and their fees), and the whole route is a checklist: crafts tick themselves as your skill passes them, ranks and recipes once you have them. A Spend column says what each row costs you and a Net column what each craft comes to: green when what it makes sells for more than its materials, red when it costs you, summed per part and for the route. On the route, each one more you would sell brings a little less, sliding toward the vendor's price, more slowly for what the auction house usually lists many of: a profitable recipe you would make 80 of does not look like a bargain. Materials the route crafts on the way are used, not bought. At the auction house, its own Check Prices searches the shopping list so what you buy is priced along the listings (100 iron is the cheapest 100 listed), and a click on an item puts it in the auction house's search. Vendor recipes count up to a price you set; recipes from the auction house are an option. For Mining it prices the smelts and says where only mining gives points. It only plans: it buys nothing. `/kwu route` opens it too.
- A recipe you don't know says who drops it and where (Plans: Sterling Silver Breastplate: Grimtotem Bandit, Thousand Needles), summed up when many creatures do, and whether it binds when picked up. Click it in the panel for a map pin on the dropper.
- The panel shows 8 recipes at a time: the < and > by its title, or the mouse wheel over it, turn the page.
- `/kwu` shows how your crafts sit against the curve, overall and range by range. `/kwu panel` shows or hides the panel, and `/kwu check` runs Check Prices.

**Works with:** [Auctionator](https://www.curseforge.com/wow/addons/auctionator) (optional) for auction prices; without it, only the vendor prices it has seen. [QuestieDB](https://www.curseforge.com/wow/addons/questiedb) (optional) to name who sells a recipe; without it, the panel says a vendor sells it, not which one.

Settings: Esc > Options > AddOns > KW Skill-Up Odds.

Part of [Krool World Forever](https://www.curseforge.com/wow/addons/krool-world-ui), the bundle with every KW addon in one. Its page links each of them. Install one or the other: next to the bundle, this copy switches itself off.

**Found a bug, or want something added?** Comment on this page, or open an issue on [GitHub](https://github.com/Krool/KroolWorldForever/issues). For a bug, type `/kwu errors` in game and include what it prints.

Open source (GPL-3.0): https://github.com/Krool/KroolWorldForever

[Donate](https://ko-fi.com/kroolworld)
