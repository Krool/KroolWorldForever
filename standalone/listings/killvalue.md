# KW Kill Value

- **Folder:** KW_KillValue
- **Main category:** Tooltip. **More:** Auction & Economy.
- **Relations:** Auctionator, optional. QuestieDB, optional.
- **Logo:** `standalone/logos/killvalue.png`

## Summary

Expected gold per kill on creature tooltips: coins, each drop's chance times its price, and skinning, learned from your loot. Enemies show their immunities. Herbs, veins, pools and power crystals too. Search what drops an item, or a creature's loot.

## Description

Hover a creature and its tooltip says what one kill is worth on average.

- Coins, plus each drop's chance times its price, plus the skinning if you can skin it.
- A dropped container that opens without a key, such as a clam, a sack of gems or the Pirate's Footlocker in Tanaris, counts at the coin and items inside when that beats selling it, marked (contents). Lockboxes are left out.
- Prices come from Auctionator when you have it, else from vendor prices.
- Drop search: `/fkv search linen` (in the Krool World Forever bundle, the /kw search box too). Search an item for the creatures that drop it, best chance first, and with QuestieDB the chests and containers that hold it and the vendors that sell it. Search a creature for its loot, or a zone or dungeon for its bosses and rares.
- The search covers classic drop data plus the loot you have seen, so a drop Forever added shows up once you have looted it, with how many of your kills dropped it. Forever's drops may differ from the classic data.
- Drops Forever added to 406 creatures, from AllTheThings' lists, are named on the tooltip and in the search: Scarlet Executioner's Guise on the Scarlet Executioner, for one. Their chances are not known yet, so they stay out of the value.
- It starts from two Vanilla databases, less the drops this game's players never saw, and learns this game's real drop rates from what you loot. Your loot also corrects shared drops (world greens, recipes, bags) for creatures you have never killed.
- It learns what you skin too. A creature this game added, such as a Riverglades dragonkin, gets a skinning guess from creatures of its kind until you have skinned it.
- Herbs, mining veins and fishing pools show what one is worth: everything it yields, every mine of a vein counted, and the Herbalism or Mining it needs when yours is too low. The herbs, ores and seeds this game added count too, such as Frilled Lichen and Pyrite, at the chance players logged. `/fkv node <name>` gives the breakdown.
- So do things anyone can click to pick up: Un'Goro's power crystals and dirt piles, a Box of Assorted Parts, a Shellfish Trap. A name that covers chests of many levels, such as Solid Chest, is left out.
- `/fkv` gives the full breakdown for your target; `/fkv id <npcId>` for any creature.
- Enemies show what they are immune to, under their name, each with the icon of a spell it stops: a school (Nature, Fire, Frost ...) or an effect (stun, fear, root, slow, bleed ...). Only the ones your class has a spell for, unless you set Show Immunities to All. A Whirlwind Stormwalker, for one, is immune to Nature, and no skeleton bleeds. From [VMaNGOS](https://github.com/vmangos/core)'s Classic creature data (GPL-2.0-or-later), so Forever may differ.
- Show On Creatures turns the creature line off and keeps the herb, vein, pool and object values and the search. Minimum Value (Silver) leaves out creatures worth less.
- Inside instances the game hides creature tooltip data from addons, so it shows nothing there.

**Works with:** [Auctionator](https://www.curseforge.com/wow/addons/auctionator) (optional) for auction prices; without it, vendor prices. [QuestieDB](https://www.curseforge.com/wow/addons/questiedb) (optional) for creature names and zones in the search; without it, the search finds items only.

Settings: Esc > Options > AddOns > KW Kill Value.

Part of [Krool World Forever](https://www.curseforge.com/wow/addons/krool-world-ui), the bundle with every KW addon in one. Its page links each of them. Install one or the other: next to the bundle, this copy switches itself off.

**Found a bug, or want something added?** Comment on this page, or open an issue on [GitHub](https://github.com/Krool/KroolWorldForever/issues). For a bug, type `/fkv errors` in game and include what it prints.

Coins and part of the drops come from [VMaNGOS](https://github.com/vmangos/core) (GPL-2.0-or-later), the rest of the baseline from [cmangos classic-db](https://github.com/cmangos/classic-db) (GPL-3.0). The herbs, ores and seeds this game added: AllTheThings (MIT) for where, Data from [Efficient Games](https://efficient.games) (EG Link), licensed under [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/), added up per item, for how often.

Open source (GPL-3.0): https://github.com/Krool/KroolWorldForever

[Donate](https://ko-fi.com/kroolworld)
