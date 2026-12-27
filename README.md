# Krool World Forever

Small quality-of-life features for **World of Warcraft: Forever**, in one addon. Each feature has its
own on/off switch, so you keep what you want and turn off the rest.

**[Download the latest release](https://github.com/Krool/KroolWorldForever/releases/latest)**, or get it on
[CurseForge](https://www.curseforge.com/wow/addons/krool-world-ui).

`/kw` (or the addon button on the minimap) opens the **Krool World hub**: one card per feature with
what it is doing right now, its on/off switch, and the way in (its window or its settings). The
search box at its top finds features, recipes, materials, items and bosses, and the window resizes from its
bottom-right corner (right-click the corner for the normal size).

| Feature | What you get | Needs |
|---|---|---|
| **Quest Trash** | A keep or delete verdict on quest item tooltips, with the quests behind it and what each still asks of you. `/fqt` opens a window that sorts your bags (and bank) into Can Delete, No Quest Needs It, Keep and Still Checking. A line in chat after a turn-in names what you no longer need. | QuestieDB |
| **Kill Value** | Expected gold per kill on creature tooltips: coins plus each drop's chance times its price, plus the skinning if you can skin it. Learns real drop rates from what you loot. Enemies show what they are immune to (Nature, stun, bleed ...), with icons, for the spells your class has. Herbs, mining veins, fishing pools and things you click to pick up, such as Un'Goro's power crystals, show their value too. The search box (`/fkv search`) finds which creatures drop an item, best chance first, a creature's loot, and a zone's bosses and rares, from classic drop data. Drops Forever added to a creature are named on its tooltip and in the search, with no chance known yet. | Nothing (Auctionator optional; QuestieDB names creatures and zones in the search) |
| **Setups** | Save a character's action bars, keybindings, macros, Edit Mode layout, interface settings, chat text size, addon list and this addon's settings, then apply them to another character. A window shows which setup goes onto which character, and a check, warning or X per part afterwards. New characters can start from a saved setup. | Nothing |
| **Rare Alert** | A sound, a screen message and a chat line when a rare enemy is near, with what it is worth and its best drops, plus a marker button and a key that target it and mark it (a skull by default). One alert per spawn. The button goes once the rare has your marker or dies; right-click hides it, shift-right-click ignores that rare (the Stormwind canal crocolisk is ignored out of the box). Rares are noticed through enemy nameplates, which Forever starts with off: the hub's Plates On button turns them on. | Nothing |
| **Disenchant Value** | On weapon and armor tooltips (green and up): what the item disenchants into, and what that is worth at auction. Hold Shift for each material's chance and price. If Auctionator shows a Disenchant line of its own, this one steps aside. | Auctionator (for prices) |
| **Camp Guide** | Hover a campfire or a camp object (the chair, the lodestone and the rest) for the buff it gives at your level, and whether a class buff you already have covers it (the Lodestone does not stack with Blessing of Might). The campfire says how its buffs work and lists the objects you have hovered around it. The Camp Benefits buff names any bonus in it that one of your class buffs overlaps. | Nothing |
| **Skill-Up Odds** | In the crafting window: the chance each recipe gives a skill point, beside its arrow. It runs from 100% at yellow to 8% just before grey (the common straight line, lifted near grey to fit measured crafts), tuned by every yellow or green craft on your characters (hover for the numbers and what a point costs). A Next Skill Point panel ranks your learned recipes by the gold a point costs on average, and only reorders when a recipe is clearly cheaper. Tick Show recipes you don't know under it to rank the recipes you could learn at your skill too, with a grey icon, a blue name and where to learn them; with QuestieDB, the vendors of your side that sell one, nearest first (a recipe only the other side's vendors sell is left out), and a click on it for a map pin. With Auctionator, a recipe whose potion, bar or other stacking result sells for more than its reagents cost shows as a gain and ranks first. At your skill cap it names the next rank and who teaches it, nearest first; click one for a map pin. Materials are priced for the crafts of your next 10 points; at the auction house, Check Prices under the panel searches them and prices each at the cheapest listings that cover the grind. With Market Movers on, a listing far under the usual price is taken for bait (priced at the usual, marked "low listing"), and the panel's Usual prices box ranks by the median of a week instead. On a recipe's tooltip, Craft Profit says what one craft earns: the item it makes at its auction or vendor price, less its materials. Plan Route under the panel plans the cheapest expected way from your skill to the skill you pick (up to 300) at your saved prices: what to craft and how many, in parts of 75 points, each with its shopping list and trainer visits, as a checklist that ticks itself as you go. Two columns say what each row spends and what each craft nets (green when what it makes sells for more than its materials, red when it costs you), summed per part and for the route. After Check Prices at the auction house it prices what you buy along the listings, the cheapest first, and a click on an item there searches for it. Materials the route crafts on the way are used, not bought; vendor recipes count up to a price you set. For Mining it prices the smelts and says where only mining gives points. A recipe you don't know says who drops it and where, and whether it binds when picked up. The panel pages past its first 8 recipes (the < and > by its title, or the mouse wheel). | Nothing (Auctionator and QuestieDB optional) |
| **Sayge's Fortune** | When Sayge at the Darkmoon Faire can give you your next fortune. His wait is 4 hours from your last fortune, counted only while that character is logged in, and dying does not end it, but the game hides it: this counts it on every character and shows what is left on the hub, on Sayge's tooltip and on the fortune buff. If you die with the buff, a chat line says when you can get the next one. | Nothing |
| **Least Valuable** | A copper coin on the corner of the bag slot worth the least, so you know what to sell or drop first: its whole stack at the best of its vendor price, auction price and, on a character with Enchanting, disenchant value. It never marks quest items, keys, ammunition, class reagents, profession tools, unopened containers (clams, lockboxes), equipment-set gear, buff food (Well Fed), worthless items like the Hearthstone, or an unscanned green; plain food like stray apples counts like anything else. The coin shows in the default bags. `/kwl ignore` skips anything else you keep. When your bags are full and you try to loot, a card beside the loot window names that item and its value against the loot's, says whether the loot is worth making room for, and lets you browse the next cheapest or never mark one. For a potion, elixir, flask or scroll you can use, it says you could use it instead, and its Use button uses one when you click it (out of combat). The card keeps off your open bags. Its Delete button deletes the item it shows when you click it, after asking (both can be switched off); nothing is deleted or used by itself. | Nothing (Auctionator optional) |
| **Quest Reward Value** | A coin on the quest reward worth the most, at the quest giver and in the quest log, at the best of its vendor price, auction price and, for an enchanter, its disenchant value, and that value on each reward's tooltip. A reward that binds when picked up has no auction price. It never picks the reward for you. | Nothing (Auctionator optional) |
| **One-Button Fishing** | One key casts your line and, while it is out, reels in the bite. Set it under Key Bindings > AddOns > Krool World. With a fishing pole in your main hand, a double right-click does the same. Or pick a Pole Key, such as Space Bar, that fishes only while a pole is equipped and keeps its usual job otherwise, so Space still jumps. Every cast and reel is your own key press or click. | Nothing |
| **Reagent Uses** | Hold Ctrl (or the key you choose) over a crafting material and its tooltip lists every recipe that uses it, grouped by profession, yours first. Each recipe is colored by your skill, with how many of the material it takes, how many more recipes use what it makes, and who knows it (you, and each other character once it has opened its profession window) or where it is learned (Trainer 175, Vendor, Drop...). The hub's search box (or `/ru search`) finds any recipe or material in every profession: click one for its reagents, which profession makes each of them (click on through to that recipe), and what uses it. Built from Forever's own recipe data, including the recipes Forever added. | Nothing |
| **Market Movers** | After Auctionator scans the auction house, a window beside it shows what is priced unusually, in four tabs: materials and other items that rose or fell against their usual price (the middle price of up to a week), bargains listed under the vendor price or far under usual, and how the items in your bags stand. Each row has a small trend line. Click a row to search the item in Auctionator. Gear stays off the lists. It keeps its own daily record of the scans, so the first comparison comes the day after your first scan. When you look at one item to buy or sell, a graph beside the auction house shows its price on each recorded day, weapons and armor included, except those that roll random stats ("of the Bear"). It never buys, bids, posts or cancels. `/kwm` | Auctionator |
| **Boats And Zeppelins** | Part of Map Icons. A pin on the world map at every boat dock and zeppelin tower. Hover it for the town the boat or zeppelin goes to, whose town that is, how long a round trip takes and how long it waits at the dock. Click it to open the map where it goes. The routes come from Forever's own data, so the new ones (Stormwind to Darkshore) are there with the classic ones. Zone maps show their docks; continent maps and the world map can too. Two that leave from one place share a pin. Zone maps also show the Deeprun Tram, the portal between Rut'theran Village and Darnassus, and for High Order Skyborne Dalaran's portal to Stormwind. `/kwb` names the nearest dock and `/kwb go` puts the game's map pin on it. It shows every route in the game's data: it cannot tell when the next boat arrives, or whether a route is running yet. On the OpenMap addon's map these pins step aside, as OpenMap draws its own, unless you turn on Show On OpenMap's Map (also a switch in OpenMap's menu). `/kwb` | Nothing |
| **Food Reminder** | After a kill that gives you experience, when you have no food buff, a small card fades in with a soft chime and names the best buff food in your bags. Only kill experience counts: quest and exploration experience never bring it. It waits for combat to end and reminds at most once every 15 minutes (5 to 60, your choice). In Forever most cooked food and fish make you Well Fed, and it knows them all from the game's own data. Hover the card to keep it, click to hide it, shift-drag to move it. It never eats for you. Inside dungeons the game hides your buffs, so it stays quiet there, and at max level kills give no experience. `/kwfood` | Nothing |
| **Dungeon Entrances** | Part of Map Icons. A pin on the world map at the door of every dungeon and raid, which Forever's own map does not show. Hover it for the name, dungeon or raid, its levels (each wing's too, for Scarlet Monastery, Dire Maul and Blackrock Spire), and the zone. The doors come from Forever's own data, for the 28 dungeons and 4 raids its dungeon finder lists; Blackrock Mountain's four doors share one pin. Forever's nine new dungeons have no door in the game's data: their pins are placed from the OpenMap addon's map data. Dungeons and raids each have their own switches for zone maps and continent maps, an icon size and an opacity. `/kwe go <name>` puts the game's map pin on a door. With the OpenMap addon's map showing, these pins step aside: OpenMap draws its own. `/kwe` | Nothing |
| **Loot Browser** | `/kwloot` opens a window with every dungeon and raid, by level: the chosen one's bosses in order, then its rares, its trash and its zone drops, and what each drops, best first, with the chance per kill. Chances are measured in Forever where ForeverDB.net's or Drop Tables' players recorded 10 or more looted kills (a green star), else Classic's. Forever's nine new dungeons have their own lists; raids Forever has not opened sit last. Hover an item for its tooltip, shift-click to link it, ctrl-click to try it on; a check mark shows one you have. More tabs: Crafting (what each profession makes, every enchant, how the recipes are learned and what their materials cost), Factions (what each reputation sells, by standing), PvP, Sets (where each piece comes from, with Forever's own Tier 0.5 spec pieces), World Drops (with what Forever added to each zone, dungeon and elsewhere: rares' new drops, quest rewards, vendors' recipes, the Undermine Trader's relics), Upgrades: pick a slot, or All for the best 5 of every slot, and a level range and it lists what beats your gear for the stats you choose, the ones it reads from your gear, or your spec's stat weights (from your talents' biggest tree, measured by WoWSims), with where each comes from; and Wishlist: alt-click any item to put it there (a star marks it), listed by the dungeon or raid that drops it, each character its own. Every item tooltip (your bags, chat links, the auction house) says where the item drops, with chances, for gear its quests and vendors too, and whose wishlist it is on; hold Shift for more than three. Gear you could wear also says how many Upgrades points it adds or loses against what you wear in its slot (hold Shift for each stat's part). The search box looks through every tab at once, the one you are on first, for an item, a boss, a dungeon or a list by name (the hub's search finds dungeons, bosses, lists and items on every tab too). Tick Buyable and every tab lists only what has an auction price (Auctionator's), with the price beside it. Hover a boss or rare for what it is immune to (stun, fear, taunt, bleed, a school ...). With Dungeon Entrances on, right-click a dungeon to mark its door on your map. A minimap button opens and closes it: drag it around the edge, or hide it with Minimap Button. `/kwloot` | Nothing (Auctionator for Buyable and what materials cost) |
| **Map Icons** | Icons on your world map and minimap for every dungeon and raid door, boat dock, zeppelin tower and portal (Dungeon Entrances and Boats And Zeppelins are its parts), and with QuestieDB the townsfolk and vendors: flight masters, innkeepers, bankers, auctioneers, mailboxes, transmogrifiers, repair, your class's trainers, profession and riding trainers, weapon masters, battlemasters, barbers, spirit healers, forges, anvils, meeting stones, stable masters (hunters), portal trainers (mages), moonwells, and vendors of food, drink, your class's reagents, poisons, arrows and shot, trade supplies, bags and potions, in the game's own icons as Questie draws them (a cooking trainer shows Cooking's). A right click on the button in the world map's corner opens a menu with a checkbox per kind, as Questie's does; the map changes as you tick. One grid (`/kwmap`, or More Options in that menu) gives every kind its own switches for zone maps, continent maps and the minimap, a size and an opacity. Flight masters, innkeepers, mailboxes, meeting stones and the trainers of your class and professions start on for zone maps; the other townsfolk and the vendors start off. A left click on that button hides or shows them all on the world map, as Questie's does. Only your faction's townsfolk and your class's trainers show; with Only For My Professions (on at first), only your professions' trainers, forges to miners, anvils to blacksmiths and engineers and moonwells to tailors, and none until a character learns a profession. Forges and anvils show only in towns and cities (two settings, on at first). Hover a townsfolk icon for its name, title, zone and distance; click it for the game's map pin. On continent maps a town's townsfolk share one icon. `/kwmap bank` names the nearest banker and `/kwmap go mailbox` marks the nearest mailbox. Next to Questie, a kind Questie's Townsfolk menu already draws is left to it, so none shows twice (Show Both With Questie draws both). `/kwmap` | Nothing (QuestieDB for the townsfolk and vendors) |
| **Supplies Check** | As you walk out of a town or an inn's rest area, and as a flight map opens, a small card names what your bags are short of: the reagents of the spells you know (Ankh for Reincarnation, Fish Oil for Water Walking, Soul Shards, Symbols, Candles, Runes, Arcane Powder, Light Feathers, a druid's seeds, a rogue's powders and more), arrows or bullets for the bow, crossbow or gun you wear (enough to fill your quiver or ammo pouch, in stacks of 200, else one stack), a rogue's poisons once Poisons is learned, food for a hunter's pet (its own diet, none too low for its level), bandages once you know First Aid, water on a class with mana, buff food, plain food (off at first), gear worn below 50% (Repair Below sets it) and any item you add. A Spirit Healer's tooltip says what resurrecting there adds to your repair bill (25% off everything you wear and carry, priced from the game's repair tables; free below level 10), and chat says it as you ask. Each shows only where it applies: a shaman without Reincarnation is never asked for an Ankh. At a vendor that sells one, the card names it, or the best drink, food or ammo the vendor has for your level and how many stacks to buy, or that it repairs. It stays quiet when you hearth or port out, while you fly and while you are dead, and the same warning waits 10 minutes unless something new runs short. `/kwsupplies` opens a window: how many of each you carry and want (- and +, Shift for 5), a tick to stop or start checking one on that character, a tooltip with what counts in your bags, Shift-click to link, and a box to drop an item on to watch it. Bags only, not the bank. It never buys or uses anything. `/kwsupplies` | Nothing |

All nineteen are on by default.

**Your characters.** Reagent Uses, Sayge's Fortune and Setups list your other characters. Every
character is included by default. To leave out bank or mule alts, untick them in `/kw chars` (or
use the hub's Stop Tracking This Character button while on one). Nothing is deleted: tick a
character again and it is back.

**Only want one or two?** Every feature also comes as its own addon, named "KW" plus the feature
(KW Quest Trash, KW Kill Value, ...). They are attached to each
[release](https://github.com/Krool/KroolWorldForever/releases/latest) and listed on CurseForge.
Install either the bundle or the single ones: next to the bundle, a single one switches itself
off and says so.

## Screenshots

**The hub** (`/kw`): a card per feature with what it is doing now, its switch and its way in.

<img src="docs/media/bundle/hub.png" alt="Krool World hub: cards for Quest Trash, Kill Value, Setups, Rare Alert, Disenchant Value, Camp Guide, Skill-Up Odds, Sayge's Fortune, Least Valuable, Quest Reward Value and One-Button Fishing, each with its status and an On switch (taken before Reagent Uses, Market Movers, Boats And Zeppelins, Food Reminder and Dungeon Entrances joined)" width="420">

**Reagent Uses** with Ctrl held, and without it (the one-line hint). The Keep lines above are
Quest Trash's; Vendor and Auction are Auctionator's.

<img src="docs/media/reagents/ctrl-list.png" alt="Copper Bar tooltip with Ctrl: Mining 91, Smelt Bronze Trainer 65; Blacksmithing 90, 50 recipes, Runed Copper Bracers x10 Known and more, Sterling Silver Breastplate Recipe 125, +37 more" width="420"> <img src="docs/media/questtrash/keep-tooltip.png" alt="Copper Bar tooltip without Ctrl: Keep, needed for an active quest, four quests listed, Hold Ctrl: 64 recipes use this" width="420">

**Skill-Up Odds:** the chance per recipe in the crafting window, and the Next Skill Point panel
ranking your recipes by what a point costs.

<img src="docs/media/skillup/crafting-window.png" alt="Blacksmithing window with 83% and 97% skill-up chances beside the recipes" height="400"> <img src="docs/media/skillup/next-skill-point.png" alt="Next Skill Point panel: Rough Bronze Leggings 83%, 4s 51c a point, then seven more recipes by cost per point" height="400">

**Setups:** your characters on the left, what to copy on the right.

![Setups window: nine characters listed, Steel-God's auto snapshot going onto Steel, with Action Bars, Keybindings, Macros, Edit Mode Layout, Interface Settings, Addon List and Krool World Settings ticked](docs/media/setups/window.png)

**Disenchant Value** (the Vendor and Auction lines are Auctionator's):

![Inscribed Leather Boots tooltip: Vendor 4s 8c, Auction 4s 7c, Disenchant 3s 25c](docs/media/disenchant/tooltip.png)

**Least Valuable**, with the Reagent Uses hint at the bottom:

![Minor Healing Potion tooltip: Least valuable in your bags 15c, 3 x 5c at a vendor, Hold Ctrl: 1 recipe uses this](docs/media/leastvaluable/tooltip-and-bags.png)

**Camp Guide:**

![Basic Campfire tooltip: holds 3 camp objects; Camp Tent rested experience, First Aid Kit +8 Stamina (not with your Power Word: Fortitude), Lodestone +20 melee attack power](docs/media/camp/campfire-tooltip.png)

**Sayge's Fortune:**

![Sayge tooltip: Fortune of Damage, 1h 59m left; the next one after 3h 59m more online (6:38 PM if you stay on), even if you die](docs/media/fortune/sayge-tooltip.png)

**Boats And Zeppelins:** a dock's pin with its tooltip, and the docks on the continent map. The
small grey icons and the yellow quest marks are Questie's.

<img src="docs/media/transports/dock-tooltip.png" alt="World map of Hillsbrad: a boat pin on the coast with the tooltip Boat, To Wetlands, To Darkshore, Hillsbrad Foothills" height="330"> <img src="docs/media/transports/continent-map.png" alt="Eastern Kingdoms map with boat pins at Hillsbrad, Menethil, Stormwind, Booty Bay and the east coast, and zeppelin pins at Undercity and Grom'gol" height="330">

**Kill Value** (an earlier 1.12 version; a Forever shot is coming):

![Kill Value tooltip on a Sewer Beast: Kill value 6s 6c, Pointy Crocolisk Tooth x1.0 (vendor) 3s 16c, Reinforced Steel Lockbox 2% (opened) 2s 90c](docs/screenshots/killvalue-tooltip-1.12.png)

## How it behaves

- **Advice only.** Quest Trash, Kill Value, Rare Alert, Disenchant Value, Camp Guide, Skill-Up Odds, Sayge's Fortune, Least Valuable, Quest Reward Value, Reagent Uses, Market Movers, Boats And Zeppelins, Food Reminder, Dungeon Entrances, Loot Browser, Map Icons and Supplies Check never delete, sell, buy,
  loot, craft or click anything for you. Rare Alert's marker comes from your own click or key press: the game does not let an
  addon place one by itself. One-Button Fishing works the same way: it only points your key at the
  cast or the bobber, out of combat, and puts back the interact settings it borrows when the line is in.
  Its Pole Key goes back to its usual job by itself when you take the pole off or a fight starts. Least Valuable's Bags Full card has
  a Delete button: it deletes the one item the card shows, only when you click it, and asks first unless you
  switch the question off. Its Use button uses one potion, elixir, flask or scroll the card shows, only when you click it,
  out of combat. Nothing is ever deleted or used by a timer, a scan or a setting. Setups is the one feature that changes your UI: only out of combat,
  only when you click Apply (or for a brand-new level 1 character, if you marked a setup for that),
  and always with an undo snapshot first. A character with any experience is never changed without
  a click.
- **Plays by Forever's addon rules.** Nothing reads combat data Blizzard hides from addons. Every
  feature checks for hidden ("secret") values and steps aside instead of erroring. Inside instances,
  where creature tooltip data is hidden, Kill Value shows nothing.
- **Errors stay out of your way.** Tooltip and event code runs protected, so a bad value skips a line
  instead of throwing a Lua error.

## Install

1. Download `KroolWorldForever-<version>.zip` from the
   [releases page](https://github.com/Krool/KroolWorldForever/releases/latest).
2. Unzip it into your Forever AddOns folder, so you end up with
   `World of Warcraft\_forever_\Interface\AddOns\KroolWorldForever\KroolWorldForever_Forever.toc`.
3. Restart the game (or `/reload`) and check that **Krool World Forever** is enabled in the AddOns list
   on the character screen.

Optional companions:

- **QuestieDB** (the CurseForge app installs it with Questie; by hand it is its own download): required for Quest Trash. Without it Quest Trash says so at login
  and the other features work normally. Skill-Up Odds uses it to name who sells a recipe, and Kill Value's
  drop search to name creatures and zones; without it they leave those out. Map Icons draws the
  townsfolk and vendors from it; without it, only its dungeon, raid and travel icons show.
- **Auctionator**: auction house prices for Kill Value, Disenchant Value, Skill-Up Odds and Least
  Valuable. Without it Kill Value uses vendor prices, Disenchant Value names the materials without
  prices, Skill-Up Odds prices only the reagents it has seen at a vendor, and Least Valuable goes by
  vendor prices and leaves greens unmarked. All four mark auction prices more than 3 days old, and
  Kill Value, Skill-Up Odds and Least Valuable pick up new prices as soon as an Auctionator scan
  finishes. Market Movers needs it: its report is built from Auctionator's full scans. So does Loot
  Browser's Buyable box, which lists what has an auction price, and what a craft's materials cost on its Crafting tab;
  the rest of the window does not.

## Slash commands

| Command | What it does |
|---|---|
| `/kw` | Open the hub (again to close it) |
| `/kw settings` | Open the settings |
| `/kw search [words]` | Open the hub with its search box, searching those words |
| `/kw list` | List the features and whether each is on |
| `/kw errors` | List the errors the addon caught (`/kw errors clear` empties the list) |
| `/kw feedback` | Show the feedback link to copy into your browser (the hub's Send Feedback button does the same) |
| `/kw <feature>` | Open that feature's window, or its settings (`questtrash`, `killvalue`, `setups`, `rares`, `disenchant`, `camp`, `skillup`, `fortune`, `leastvaluable`, `rewardvalue`, `fishing`, `reagents`, `movers`, `transports`, `food`, `entrances`, `mapicons`, `lootbrowser`, `supplies`) |
| `/kw <feature> on` / `off` | Turn one feature on or off |
| `/kw chars` | Your characters, with a Track box each (untracked ones are left out of every character list) |
| `/kw untrack [name]` / `track [name]` | Leave a character out of the lists, or bring it back (no name: the one you are on) |
| `/kw forget <name>` | Drop a character from the list and from Reagent Uses and Sayge's Fortune (saved setups are kept) |
| `/fqt` | Open the Quest Trash window: your bags (and the bank while it is open), deletables first |
| `/fqt print` / `status` | The same list in chat; whether the quest data is ready |
| `/fkv` | Full value breakdown for your target |
| `/fkv id <npcId>` | Breakdown for any creature by id |
| `/fkv status` / `config` / `help` | Data sources, current settings, all commands |
| `/fkv reset learned` | Erase the drop rates learned from your loot |
| `/kws` | Open the Setups window |
| `/kws save [name]` | Save this character as a setup |
| `/kws list` | List saved setups |
| `/kws undo` | Undo the last apply on this character |
| `/kwr ignore` | Ignore your target (or the last rare seen) |
| `/kwr unignore <name or id>` / `list` | Stop ignoring one; show the ignore list |
| `/kwr test` | Show the mark button with a test entry, to place it (shift-drag) and try your key |
| `/kwr nameplates` | Turn enemy nameplates on (rares are noticed as soon as their nameplate shows) |
| `/kwd` | Disenchanting material prices from Auctionator (which ones still have none) |
| `/kwd seen` | Your disenchants, checked against the tables (what came out, and anything they do not list) |
| `/kwc` | Every camp buff at your level, which ones a class buff of yours covers, and your Camp Benefits time |
| `/kwu` | How your crafts sit against the curve, overall and range by range |
| `/kwu status` / `panel` | Where the numbers come from (data build, crafts logged); show or hide the Next Skill Point panel |
| `/sayge` | When Sayge gives your next fortune, on this character and your others this faire |
| `/kwl` | The five least valuable bag slots, and what was not counted (quest items, tools...) |
| `/kwl ignore` / `ignore <item>` | Never mark the marked item, or any item (shift-click it into the chat line) |
| `/kwl unignore <item>` / `ignored` | Mark it again (item, id or name); show the ignore list |
| `/kwfish` | Your fishing key, and whether a pole is equipped for double right-click |
| `/kwfood` | Your food buff and the best buff food in your bags (`/kwfood test` shows the card) |
| `/ru` | Reagent Uses' settings (`/ru chars` opens the character list, `/ru search [words]` the recipe search) |
| `/kwb` | The boats and zeppelins of the zone you are in, or the nearest dock (`/kwb <place>` lists what goes there, `/kwb go [place]` marks the nearest on your map, `/kwb all` lists every dock) |
| `/kwe` | The dungeons and raids of the zone you are in, or the nearest door (`/kwe <name>` finds one, `/kwe go [name]` marks its door on your map, `/kwe all` lists every one) |
| `/kwmap` | Open the Map Icons grid (`/kwmap <kind>` names the nearest, such as `/kwmap bank`; `/kwmap go <kind>` marks it on your map; `/kwmap help` lists the rest) |
| `/kwloot` | Open the Loot Browser (`/kwloot <name>` opens that dungeon, raid or boss, or searches for it) |
| `/kwm` | Open the Market Movers window (`/kwm bargains` and `/kwm bags` open those tabs, `/kwm print` puts the top moves in chat, `/kwm reset` puts the window and the price history back beside the auction house) |
| `/kwsupplies` | Open the Supplies Check window (`/kwsupplies list` puts the check in chat, `/kwsupplies add <item> [count]` watches an item, `/kwsupplies remove <item>` stops, `/kwsupplies test` shows the card) |

The mark key and the fishing key are under **Key Bindings > AddOns > Krool World** (in a KW addon, under its own name). `/kwf` and `/kroolworld` work like
`/kw`; `/questtrash`, `/killvalue`, `/kwsetups`, `/rarealert`, `/disenchantvalue`, `/campguide`,
`/skillup`, `/kwsayge`, `/leastvaluable`, `/reagentuses`, `/marketmovers`, `/kwboats`, `/foodreminder`, `/kwentrances`, `/kwmapicons`, `/lootbrowser` and `/suppliescheck` are long forms of `/fqt`, `/fkv`, `/kws`,
`/kwr`, `/kwd`, `/kwc`, `/kwu`, `/sayge`, `/kwl`, `/ru`, `/kwm`, `/kwb`, `/kwfood`, `/kwe`, `/kwmap`, `/kwloot` and `/kwsupplies`.

A single KW addon answers its own command (for example `/fqt` in KW Quest Trash), and also takes
`settings`, `errors`, `chars`, `track`, `untrack` and `forget` after it (`/fqt settings`).

## Settings

Every feature has a page under **Options > AddOns > Krool World Forever** with an Enabled switch and
its own settings. The tables below are generated from the features' own definitions by
`tools/settings-doc.js`. Do not edit them by hand.

<!-- settings:begin -->
### General

Settings for every feature at once, account-wide: on the top page of Options > AddOns > Krool World Forever, and at the end of a single addon's page. `/kw reset` puts every window you moved or resized back in the middle of the screen (the settings page has a Reset Windows button too).

| Setting | Default | What it does |
|---|---|---|
| Tooltip Lines | Always (one of Always, While Holding Shift, While Holding Ctrl, While Holding Alt) | When the lines this addon adds to tooltips show: always, or only while you hold a key as you point at something. Covers items, creatures, herbs, veins, camp objects and buffs. Bag items update as you press the key; elsewhere, hold it before you point. |
| Quiet Chat | Off | Leaves out the chat lines features print on their own: alerts, reminders and notices. Replies to your commands and clicks still show, and so does an error notice. |
| Window Sounds | On | The open, close and click sounds of this addon's windows. Alerts keep their own sound settings. |
| Window Scale | 100 (70 to 150) | The size of this addon's windows, in percent. |
| Lock Windows | Off | Windows stay where they are: dragging them does nothing. |
| Minimap Button | Off | A button on the minimap's edge: click to open, right-click for the settings, drag it around the edge to move it. It follows square minimaps too. With LibDBIcon loaded (Questie, BugSack and many other addons bring it), minimap addons and button bars can gather it like any other. |

### Quest Trash

Marks quest items you can safely delete on their tooltips. Needs QuestieDB.

On by default: yes. Toggle: `/kwf questtrash on|off`. Commands: `/fqt, /questtrash`.

| Setting | Default | What it does |
|---|---|---|
| Show Verdict On Tooltips | On | Adds a keep or delete line to quest item tooltips. |
| List The Quests Involved | On | Shows up to four quests and their status under the verdict. A quest not done yet also says its level, and a profession or reputation it needs that you do not have. |
| Tell Me After A Turn-In | On | After you hand in a quest, says in chat which items in your bags no quest needs anymore. |

### Kill Value

Adds the expected gold per kill to creature tooltips: coins plus drop table times vendor or Auctionator prices. Herbs, mining veins, fishing pools and things you click to pick up, such as Un'Goro's power crystals, show what they yield the same way. Enemies also show what they are immune to (Nature, stun, bleed ...), with icons, for the spells your class has. The search box finds where an item drops and what a creature or boss drops (classic drop data plus the loot you have seen).

On by default: yes. Toggle: `/kwf killvalue on|off`. Commands: `/fkv, /killvalue`.

| Setting | Default | What it does |
|---|---|---|
| Learn From My Loot | On | Records what corpses drop, and what you skin, herb or mine from them, so new or rebalanced creatures get real numbers. Playing solo, your kills that leave nothing to loot count too. |
| Use Vendor Prices | On | Vendor sell price as fallback and floor. |
| Use Auctionator Prices | On | If Auctionator is installed, price drops from the auction house minus the cut. |
| Add My Skinning To The Total | On | When you know Skinning (or Herbalism or Mining, for creatures gathered that way) with enough skill for the creature, its skinning value is part of the total. |
| Show Skinning Value | Off | Also shows the skinning value of creatures you cannot skin (not part of the total). A creature the 1.12 tables lack shows a guess from its kind (dragonkin, wolf, cat ...) at its level, marked (guess), until you have skinned it. |
| Show On Friendly Creatures | Off | Also adds the line to creatures you cannot attack. |
| Show On Herbs, Veins, Pools And Objects | On | Adds the expected value of a herb, mining vein, fishing pool or a thing anyone can click to pick up (Un'Goro's power crystals and dirt piles) to its tooltip: everything it yields at vendor or Auctionator prices. A vein counts all its mines (2 to 4), a pool all its catches. Says so when your Herbalism or Mining is too low. |
| Show On Creatures | On | Adds the kill value line to creature tooltips. Turn it off to keep the herb, vein, pool and object lines and the drop search without a line on every creature. |
| Minimum Value (Silver) | 0 (0 to 200) | Leaves out the creature line when the estimated kill is worth less than this many silver (100 silver = 1 gold). 0 shows every creature. A creature still being learned has no total yet, so it keeps its line. |
| Show Immunities | Ones My Class Uses (one of Ones My Class Uses, All, Off) | Adds what an enemy is immune to under its name, each with the icon of a spell it stops: a school (Nature, Fire, Frost ...) or an effect (stun, fear, root, slow, bleed ...). Ones My Class Uses leaves out what your class has no spell for. From VMaNGOS's Classic creature data, so Forever may differ. In dungeons and raids the game hides which creature it is, so no line shows there. |
| Login Message | On | Prints one line at login. |
| Contributor Lines | 3 (0 to 10) | Top drops listed under the total (0 = none). |
| Auction House Cut % | 5 (0 to 100) | Taken off Auctionator prices. |

### Setups

Save a character's action bars, keybindings, macros, Edit Mode layout, interface settings, chat text size, addon list and Krool World settings, and apply them to another character. /kws opens the window.

On by default: yes. Toggle: `/kwf setups on|off`. Commands: `/kws, /kwsetups`.

| Setting | Default | What it does |
|---|---|---|
| Offer A Setup On New Characters | On | The first time a character logs in with this addon, open the Setups window so you can start from a saved setup. Preselects the setup marked for new characters. |
| Apply The Default Setup Automatically | On | When a setup is marked Use For New Characters, a brand-new character (level 1, first login) gets it a few seconds after logging in, and the Setups window shows what changed. Characters that are not brand-new get the picker instead. Off: the picker opens instead. |
| Reload Automatically After Apply | On | Edit Mode layouts and the addon list take effect after a UI reload. On: Apply reloads by itself when needed. Off, and after the automatic apply on a new character (the game allows a reload only from a click): a Reload Now button appears. |
| Auto Snapshot Each Character | On | Keep one automatic setup per character, refreshed after login and shortly after you change bars, keybindings, macros, Edit Mode or settings, so any character can copy any other. |
| Clear Bar Slots The Setup Leaves Empty | On | On: an apply makes your bars match the setup exactly. Off: only fills slots, keeping anything already in a slot the setup leaves empty. |

### Rare Alert

Tells you when a rare enemy is near and gives you a button and a key that target it and put a raid marker on it. The game lets only a click or key press set a marker, so it never marks by itself.

On by default: yes. Toggle: `/kwf rares on|off`. Commands: `/kwr, /rarealert`.

| Setting | Default | What it does |
|---|---|---|
| Play A Sound | On | Plays the Alert Sound when a rare shows up. |
| Alert Sound | Raid Warning (one of Raid Warning, Ready Check, Map Ping, Alarm Clock, None) | Which sound plays for a rare. None keeps it silent even with Play A Sound on. |
| Minimum Value (Silver) | 0 (0 to 1000) | Only alerts for a rare whose estimated kill is worth at least this many silver (100 silver = 1 gold), by Kill Value's drop numbers. 0 alerts for every rare. A rare with no estimate always alerts. The button and the key still work for a rare that stays quiet. |
| Show A Screen Message | On | The rare's name in the middle of the screen, like a raid warning. |
| Chat Message | On | A chat line with the rare's name and level, and how to target it. A second line says what it is worth and its best drops. |
| Show The Mark Button | On | A marker button near the top of the screen while a rare is near. Click it to target the rare and mark it. It goes once the rare has your marker or dies, or a minute after you last saw it. Right-click hides it; shift-right-click ignores that rare; shift-drag moves it. The key in Key Bindings > AddOns > Krool World works either way. |
| Raid Marker | 8 (1 to 8) | Which marker the button puts on the rare: 8 skull, 7 cross, 6 square, 5 moon, 4 triangle, 3 diamond, 2 circle, 1 star. |

### Disenchant Value

On weapon and armor tooltips: what the item disenchants into, and what that is worth at Auctionator's prices.

On by default: yes. Toggle: `/kwf disenchant on|off`. Commands: `/kwd, /disenchantvalue`.

| Setting | Default | What it does |
|---|---|---|
| Show On Item Tooltips | On | Adds the disenchant value to weapon and armor tooltips (green, blue and purple). |
| Always List The Materials | Off | Lists each material with its chance and price. Off: hold Shift over the item to see them. |
| Hide When Auctionator Shows Its Own | On | Auctionator can add a Disenchant line of its own (its Tooltips settings). When it is on the tooltip, this addon adds nothing. Off: both show. |

### Camp Guide

Hover a campfire or a camp object (the chair, the lodestone and the rest) for the buff it gives at your level, and whether a class buff you already have covers it. The campfire lists the objects you have hovered around it.

On by default: yes. Toggle: `/kwf camp on|off`. Commands: `/kwc, /campguide`.

| Setting | Default | What it does |
|---|---|---|
| Show On Camp Objects | On | Adds each camp object's buff at your level to its tooltip, and on the campfire how its buffs work and the objects you have hovered there. Only while the game says a campfire is nearby. |
| Notes On Camp Benefits | On | On the Camp Benefits buff, names any camp bonus in it that does not stack with a class buff you have, such as the Lodestone with Blessing of Might. |

### Skill-Up Odds

In the crafting window: the chance each recipe gives a skill point, and a Next Skill Point panel that ranks your recipes by the gold a point costs. Blizzard never published the chance, so it runs from 100% at yellow to 8% just before grey (the common straight line, lifted near grey to fit 1,100 measured crafts), tuned by every yellow or green craft on your characters. Turn on Show Recipes You Don't Know to rank the recipes you could learn now as well, marked and with where to learn them: with QuestieDB installed, the vendors of your side that sell the recipe, nearest first, and a click puts a map pin on one. At your skill cap the panel names the rank to learn next and the nearest who teach it, with a map pin a click away. On a recipe's tooltip, Craft Profit says what one craft earns: the crafted item's price less its materials. Auction prices come from Auctionator. At the auction house, Check Prices under the panel searches the materials and prices each at what the grind's worth costs, cheapest listings first, so one cheap listing does not set the price. With Market Movers on (the bundle), a listing far under the usual price is marked low listing and priced at the usual, and Auction Prices can rank by the usual price (the median of a week) instead. The panel pages past its first 8 recipes. A recipe you don't know says who drops it and where, and whether it binds when picked up. Plan Route under the panel plans the cheapest expected way from your skill to the skill you pick (up to 300) at your saved prices: what to craft and how many, in parts of 75 points, each with its shopping list and trainer visits, as a checklist that ticks itself as you go: a Spend and a Net column, buying priced along the auction's listings after Check Prices, and the auction price of what you make fading a little with each one more you sell. Click an item on it at the auction house to search for it.

On by default: yes. Toggle: `/kwf skillup on|off`. Commands: `/kwu, /skillup`.

| Setting | Default | What it does |
|---|---|---|
| Show Odds In The Recipe List | On | Puts the skill-up chance beside each recipe's arrow. Hover it for how it is worked out and what a point costs. |
| Show The Next Skill Point Panel | On | Docks a panel beside the crafting window that ranks your learned recipes by the gold a skill point costs on average. At your skill cap it names the next rank and who teaches it, nearest first. |
| Show Recipes You Don't Know | Off | Adds the recipes you could learn at your skill but have not to the Next Skill Point panel, ranked by the same odds and costs, with a grey icon, a blue name and where to learn them. With QuestieDB installed, it names the vendors of your side that sell the recipe, nearest first, and leaves out a recipe only the other side's vendors sell; click one of these recipes for a map pin on the nearest. What learning one costs is not counted. The check box under the panel turns this on and off as well. |
| Auction Prices | Current (one of Current, Usual (Median Of A Week)) | Current: what buying the materials for the next 10 points costs now. A material searched at the auction house (Check Prices under the panel, or your own search) is priced at its cheapest listings that cover them; another at its lowest listing, unless that is far under its usual price: then it is taken for a lone low listing, priced at the usual and marked low listing. Usual: the median of up to a week of daily prices, so one cheap or costly listing does not reorder the panel. The usual price comes from Market Movers' record (the Krool World Forever bundle with Market Movers on) and needs a scan before today; until then the current price stands in. The check box under the panel switches this as well. |
| Show Craft Profit On Recipe Tooltips | On | On a recipe's tooltip (Plans, Patterns, Formulas and the like), under its Vendor and Auction lines: what one craft earns. That is the crafted item's Auctionator price after the 5% cut, or its vendor price when that is more, less its materials at the cheaper of their auction and vendor prices. Gear counts at its auction price here, where one listing can set it. |
| Subtract What The Result Sells For | On | Takes the crafted item's vendor price off the cost of a craft. |
| Value The Result At Auction | On | Uses the crafted item's Auctionator price (after the 5% cut) when it beats the vendor price and is at most 3 days old, for results that stack, like potions and bars. A craft that sells for more than its reagents shows in green. Turn it off if you vendor what you craft. |
| Value Gear At Auction Too | On | Also uses the auction price for a result that does not stack, like armor, weapons and bags, at no more than its usual price when Market Movers knows it. One listing can set the price of such an item, and it sells slower: turn this off to count gear at the vendor price. |
| Route: Buy Vendor Recipes | On | Lets Plan Route take up a recipe you buy from a vendor, at the vendor's price, up to Route: Most To Pay For A Recipe. Off: the route uses only the recipes you know and the ones trainers teach (and auction recipes when that is on). |
| Route: Buy Recipes At Auction | Off | Lets Plan Route take up a recipe that drops, or one no vendor of yours sells, when Auctionator has a price for its recipe item, at that price, up to Route: Most To Pay For A Recipe. Off by default: one listing may be all there is. |
| Route: Most To Pay For A Recipe (Gold) | 10 (1 to 100) | The most Plan Route pays for a recipe item, from a vendor or at auction. A dearer one is left out of the route. Trainer fees are not limited. |
| Measure Your Crafts | On | Records each craft's skill before and after, account-wide. Your yellow and green crafts tune the odds. |

### Sayge's Fortune

When Sayge at the Darkmoon Faire can give you your next fortune. His wait is 4 hours from your last fortune, counted only while that character is logged in, and dying does not end it, though the fortune itself is lost. The game hides that wait, so this counts it, on every character.

On by default: yes. Toggle: `/kwf fortune on|off`. Commands: `/sayge, /kwsayge`.

| Setting | Default | What it does |
|---|---|---|
| Show On Sayge And Your Fortune | On | Adds when you can get your next fortune to Sayge's tooltip and to the fortune buff's tooltip. |
| Tell Me If I Lose It | On | When your fortune goes early (you died), says in chat when Sayge gives the next one. |
| Tell Me When The Wait Is Over | On | Says in chat when Sayge's 4-hour wait ends while you are logged in. |

### Least Valuable

Marks the bag slot worth the least, so you know what to sell or drop first: its whole stack at the best of its vendor price, auction price and, on a character with Enchanting, disenchant value. An auction listing far under the usual price (with Market Movers' record) is taken for bait and valued at the usual price. It never marks quest items, keys, ammunition, class reagents, profession tools, unopened containers, equipment-set gear, buff food, items worth nothing (the Hearthstone), or anything you /kwl ignore.

On by default: yes. Toggle: `/kwf leastvaluable on|off`. Commands: `/kwl, /leastvaluable`.

| Setting | Default | What it does |
|---|---|---|
| Mark It In Your Bags | On | A copper coin in the top-right corner of the slot worth the least, in the default bags. Its value counts the whole stack. /kwl ignore <item> stops an item from being marked. |
| Say It On The Tooltip | On | Adds what the marked slot is worth, and at which price, to its tooltip. |
| Never Mark Consumables | Off | Potions, elixirs, food, scrolls and bandages are never marked, nor counted in the Bags Full card. Off: they are priced like any other item, and Never Mark keeps the ones you want. |
| Never Mark Buff Food | On | Food that gives a buff when you eat it (Well Fed and the like) is never marked, nor offered on the Bags Full card. Plain food that only restores health is priced like any other item. |
| Never Mark Crafting Materials | Off | Cloth, leather, ore, herbs and meat that any recipe this character knows uses are never marked, even when that recipe no longer gives skill (Linen Cloth for Linen Bandage). That takes Reagent Uses' data (the Krool World Forever bundle); without it, every item the game calls a crafting material is kept. Off: they are priced like any other item, and your ignore list keeps the ones you want. |
| Bags Full Card | On | When a full bag stops a pickup, shows a small card with your least valuable item and what the loot is worth, so you can decide what to make room for. It keeps off your open bags, and it never drops, sells, loots or deletes anything by itself. |
| Delete Button On The Card | On | Adds a Delete button to the Bags Full card. It deletes the item the card shows, to make room, and only when you click it. A deleted item cannot be brought back. Off: the card only shows text and a mark. |
| Confirm Before Deleting | On | The card's Delete button asks before it deletes. Off: one click deletes. A rare or better item always asks. |
| Use Button On The Card | On | Adds a Use button to the Bags Full card when its item is a potion, elixir, flask or scroll you can use. One click uses one, on you, as a right-click in your bags does. Out of combat only: the game locks it in a fight, so it greys out until the fight ends. Off: the card says to right-click it in your bags. |

### Quest Reward Value

Marks the quest reward choice worth the most, with a coin on its button, at the quest giver and in the quest log: each choice at the best of its vendor price, Auction House price (Auctionator) and, for an enchanter, disenchant value. It only marks; you still pick the reward. Without Auctionator it counts vendor prices only.

On by default: yes. Toggle: `/kwf rewardvalue on|off`.

| Setting | Default | What it does |
|---|---|---|
| Mark Best Reward | On | A gold coin on the reward choice worth the most, counting the whole stack at its best price (vendor, Auction House or disenchant). Nothing is marked when choices tie or are worth nothing. |
| Value On Reward Tooltips | On | Adds what a reward choice is worth, and at which price, to its tooltip, at the quest giver and in the quest log. |

### One-Button Fishing

One key casts your line and reels in the bite: set it in Key Bindings > AddOns > Krool World. With a fishing pole in your main hand a double right-click does the same, and so does the Pole Key you pick (such as Space Bar), which keeps its usual job without a pole. Every cast and reel is your own key press or click; the addon only re-points keys, and only out of combat (a fight gives the Pole Key back to its usual job).

On by default: yes. Toggle: `/kwf fishing on|off`. Commands: `/kwfish`.

| Setting | Default | What it does |
|---|---|---|
| Double Right-Click To Fish | On | While a fishing pole is in your main hand, a quick double right-click casts, and reels in when the line is out. Not while moving, mounted, swimming, stealthed, in a vehicle or in combat. |
| Pole Key | None (one of None, Space Bar, Middle Mouse Button, Mouse Button 4, Mouse Button 5) | A key that casts and reels in only while a fishing pole is in your main hand. Without a pole it keeps its usual job, so Space Bar still jumps. It also keeps its job in combat and while mounted, swimming or in a vehicle. Works alongside the key from Key Bindings. |

### Reagent Uses

Hold a key over a crafting material and its tooltip lists every recipe that uses it, grouped by profession and colored by your skill, with who knows each one or where it is learned. The hub's search box (or /ru search) finds any recipe or material: its reagents, who makes each one, and what uses it.

On by default: yes. Toggle: `/kwf reagents on|off`. Commands: `/ru, /reagentuses`.

| Setting | Default | What it does |
|---|---|---|
| Show With | Ctrl (one of Ctrl, Alt, Shift, Always Show) | The key to hold over a crafting material to list the recipes that use it. Always Show lists them on every material's tooltip. |
| Show Hint | On | While the key is up, one line on the tooltip says how many recipes use the material. |
| Show Other Characters | On | Names your other tracked characters who know each recipe. A character is remembered after it opens its own profession window with this on. |
| Hide Grey Recipes | Off | Leaves out recipes that can no longer give you a skill point. |
| Recipes Shown | 15 (5 to 50) | How many recipes the tooltip lists. Past that, each profession only shows its count. |

### Market Movers

After Auctionator scans the auction house, shows what is priced unusually: trade materials and other items that rose or fell against their usual price, bargains listed under the vendor price or far under usual, and how the items in your bags stand. Gear stays off the lists. It keeps its own daily record of the scans, so the first comparison comes the day after your first scan. When you look at one item to buy or sell, a graph beside the auction house shows its price on each recorded day, weapons and armor included, except those that roll random stats. Needs Auctionator.

On by default: yes. Toggle: `/kwf movers on|off`. Commands: `/kwm, /marketmovers`.

| Setting | Default | What it does |
|---|---|---|
| Open After A Full Scan | On | Opens the window beside the auction house when Auctionator finishes its first full scan of each visit, if anything moved or there is a bargain. It closes with the auction house. Later scans in the same visit only update it. |
| Button On The Auction House | On | A small button above the auction house's top right corner with the number of movers and bargains. A click opens or closes the window. |
| Price History On The Auction House | On | When you look at one item in the auction house, to buy or to sell, a small graph beside the house shows its lowest price on each day of Market Movers' record (up to two weeks), over its usual price. Hover a point for that day. An item with no recorded day gets no graph. Weapons and armor are recorded too (graph only, not on the movers lists), except the ones that roll random stats, "of the Bear" and the like. |
| Common At | 40 (10 to 200) | A trade material listed in at least this many units, now or usually, goes under Materials. Fewer, and it goes under Other. |
| Ignore Under (Listed) | 10 (1 to 50) | Other items listed in fewer units than this, now and usually, are left out: one odd listing of a rare item is not a market move. |
| Smallest Change (%) | 10 (5 to 50) | Price moves smaller than this are left out. |
| Bargain At (% Under Usual) | 30 (10 to 80) | An item this far under its usual price, that usually has stock, is listed under Bargains. |
| Ignore Under (Silver) | 1 (0 to 100) | Items cheaper than this both now and usually are left out: a few copper either way is not news. |
| Rows Per List | 8 (4 to 25) | How many items each list shows, biggest moves first. |

### Boats And Zeppelins

Puts a pin on the world map at every boat dock and zeppelin tower. Hover a pin for the town it goes to, whose town that is, how long a round trip takes and how long the boat waits at the dock. Click it to show where it goes. The routes come from the game's own data, so the new ones are there too. It cannot tell when the next one arrives. Zone maps also show the Deeprun Tram, the portal between Rut'theran Village and Darnassus, and for High Order Skyborne Dalaran's portal to Stormwind. On the OpenMap addon's map these pins step aside, as OpenMap draws its own, unless Show On OpenMap's Map is on.

On by default: yes. Part of Map Icons: on only while Map Icons is, its switch and settings on Map Icons' page. Toggle: `/kwf transports on|off`. Commands: `/kwb, /kwboats`.

| Setting | Default | What it does |
|---|---|---|
| Show On Zone Maps | On | Shows the boat, zeppelin and airship pins on zone maps. Set in Map Icons' grid (`/kwmap`). |
| Show On Continent Maps | On | Also shows the boat, zeppelin and airship pins on the continent maps and the world map. Set in Map Icons' grid (`/kwmap`). |
| Show Portals And The Tram | On | Shows the portals and the Deeprun Tram's stops on zone maps. Set in Map Icons' grid (`/kwmap`). |
| Pin Size | 18 (12 to 36) | How big a pin is on the map. Set in Map Icons' grid (`/kwmap`). |
| Pin Opacity | 100 (10 to 100) | How solid the pins are, in percent. Set in Map Icons' grid (`/kwmap`). |
| Show On OpenMap's Map | Off | With the OpenMap addon: shows these pins on its map too, all of it at once. Turn off Boats and Zeppelins in OpenMap's menu, or both show. This switch is also in OpenMap's menu. Off: OpenMap's own icons stand in there. |

### Food Reminder

After a kill that gives you experience, when you have no food buff, a small card says so and names the best buff food in your bags. Quest and exploration experience never count. It waits for combat to end, reminds at most once every 15 minutes (you set how often), and never eats for you. Inside instances the game hides your buffs, so it stays quiet there.

On by default: yes. Toggle: `/kwf food on|off`. Commands: `/kwfood, /foodreminder`.

| Setting | Default | What it does |
|---|---|---|
| Minutes Between Reminders | 15 (5 to 60) | After a reminder, the next one waits at least this long, kill or no kill. |
| Sound | Soft Chime (one of Soft Chime, Page Turn, None) | What plays as the card shows. |
| Only With Buff Food In Bags | Off | Reminds only when your bags hold buff food you can eat at your level. |
| Also Say It In Chat | Off | Prints the reminder in chat as well as on the card. |

### Supplies Check

As you walk out of a town or an inn's rest area, and as a flight map opens, a small card names what your bags are short of: the reagents your spells use (Ankh, Fish Oil, Soul Shards and the like), arrows or bullets for your bow or gun, poisons, pet food, bandages, water on a class with mana, buff food, gear that needs repairs, and any item you add. Each shows only where it applies. At a vendor that sells one of them, it says which. A Spirit Healer's tooltip says what resurrecting there adds to your repair bill. These settings are for every character; untick a line in the window to stop it on one. It never buys or uses anything for you.

On by default: yes. Toggle: `/kwf supplies on|off`. Commands: `/kwsupplies, /suppliescheck`.

| Setting | Default | What it does |
|---|---|---|
| When You Leave Town | On | Warns as you walk out of a town or an inn's rest area (where rested experience starts and stops). |
| At Flight Masters | On | Warns as a flight map opens, before you fly out. |
| At Vendors | On | When a vendor you talk to sells something you are short on, the card says which. |
| Class Reagents | On | Checks the reagents of the spells you know: Ankh for Reincarnation, Fish Oil for Water Walking, Soul Shards, Symbols, Runes, Candles, Powders and Seeds. |
| Ammo | On | With a bow, crossbow or gun in your ranged slot, checks its arrows or bullets at your level: enough to fill the quivers and ammo pouches you wear (200 a slot), else one stack. It warns once a whole stack is missing (half of it when it wants one stack). |
| Poisons | On | On a rogue who has learned Poisons, checks for poisons you can use at your level. Wants 10 at first. |
| Pet Food | On | On a hunter with a pet, checks for food your pet eats (its diet, read while the pet is out) that you can use at your level. Wants 10 at first. |
| Water | On | Checks for a drink you can use at your level, on a class with mana. |
| Buff Food | On | Checks for food that gives a Well Fed buff at your level. |
| Food | Off | Checks for any food you can eat at your level. |
| Bandages | On | Once you have learned First Aid, checks for bandages your First Aid can use (not the battleground ones). Wants 5 at first. |
| Repairs | On | Warns when a piece of gear you wear is worn below Repair Below, and says so at a vendor that repairs. |
| Repair Below | 50% (one of 25%, 50%, 75%) | How worn a piece of gear you wear may get before Repairs warns. |
| Spirit Healer Cost | On | Adds to the Spirit Healer's tooltip, and says in chat as you ask it to resurrect you, what that adds to your repair bill: everything you wear and carry loses 25% durability (an item at 10% loses only what it has left). Full price, before a vendor's reputation discount. Free below level 10. |
| Sound | Soft Chime (one of Soft Chime, Page Turn, None) | What plays as the card shows. |
| Also Say It In Chat | Off | Prints the warning in chat as well as on the card. |

### Dungeon Entrances

Puts a pin on the world map at the door of every dungeon and raid. Hover a pin for its name, its levels and the zone it is in. Forever's own map shows no entrances; the doors come from the game's own data. Dungeons and raids each have their own switches for zone maps and continent maps, an icon size and an opacity. Forever's nine new dungeons have no door in the game's data: their pins are placed from the OpenMap addon's map data. With the OpenMap addon's map showing, these pins step aside: OpenMap draws its own.

On by default: yes. Part of Map Icons: on only while Map Icons is, its switch and settings on Map Icons' page. Toggle: `/kwf entrances on|off`. Commands: `/kwe, /kwentrances`.

| Setting | Default | What it does |
|---|---|---|
| Dungeons On Zone Maps | On | Shows dungeon entrances on zone maps. Set in Map Icons' grid (`/kwmap`). |
| Dungeons On Continent Maps | On | Shows dungeon entrances on the continent maps and the world map. Set in Map Icons' grid (`/kwmap`). |
| Raids On Zone Maps | On | Shows raid entrances on zone maps. Set in Map Icons' grid (`/kwmap`). |
| Raids On Continent Maps | On | Shows raid entrances on the continent maps and the world map. Set in Map Icons' grid (`/kwmap`). |
| Dungeon Icon Size | 20 (12 to 40) | How big a dungeon's icon is on the map. A pin that holds a dungeon and a raid takes the dungeon's look. Set in Map Icons' grid (`/kwmap`). |
| Raid Icon Size | 20 (12 to 40) | How big a raid's icon is on the map. Set in Map Icons' grid (`/kwmap`). |
| Dungeon Icon Opacity | 100 (20 to 100) | 100 is solid. Lower lets the map show through a dungeon's icon. Set in Map Icons' grid (`/kwmap`). |
| Raid Icon Opacity | 100 (20 to 100) | 100 is solid. Lower lets the map show through a raid's icon. Set in Map Icons' grid (`/kwmap`). |

### Map Icons

Icons on your world map and minimap: dungeon and raid entrances, boat docks, zeppelin towers, portals and the tram, and with the QuestieDB addon the townsfolk and vendors: flight masters, innkeepers, bankers, auctioneers, mailboxes, transmogrifiers, trainers, food and drink, reagents and more. Every kind has its own switches for zone maps, continent maps and the minimap, a size and an opacity, all in one grid (/kwmap). A right click on the world map's button opens a quick menu of the kinds; a left click hides them all on the world map. Profession trainers, forges, anvils and moonwells show only for your professions, and forges and anvils only in towns (settings). Click a townsfolk icon to put the map pin on it; /kwmap bank names the nearest banker. Next to Questie, a kind Questie already draws is left to it. Turning Map Icons off takes every icon off.

On by default: yes. Toggle: `/kwf mapicons on|off`. Commands: `/kwmap, /kwmapicons`.

| Setting | Default | What it does |
|---|---|---|
| Minimap Icon Size | 16 (10 to 28) | How big the icons are on the minimap. |
| Only Your Faction's Townsfolk | On | Leaves out the townsfolk of the other faction. Off: they show too, their faction named in red. |
| Only For My Professions | On | Profession trainers show only for the professions this character has (riding trainers always), forges only to miners, anvils only to blacksmiths and engineers, and moonwells only to tailors, as Questie does. A character with no profession sees none of them until it learns one. Off: every one. Class trainers are always your class's. |
| Forges Only In Towns | On | Forges show only in towns and cities: within 250 yards of an innkeeper or a mailbox, or in a capital. Off: the ones at camps, mines, dig sites and ruins too. |
| Anvils Only In Towns | On | Anvils show only in towns and cities: within 250 yards of an innkeeper or a mailbox, or in a capital. Off: the ones at camps, mines, dig sites and ruins too. |
| Townsfolk As Towns On Continent Maps | On | On continent maps, the townsfolk of a town share one icon, its tooltip listing who is there; a click opens the town's zone map. Off: an icon each. |
| Nearest Townsfolk On The Minimap's Edge | Off | When none of a townsfolk kind you show on the minimap is in sight, its nearest one waits on the minimap's edge, the way to go. |
| Show Both With Questie | Off | Questie draws townsfolk too (the Townsfolk menu on its minimap button). Off: a kind Questie draws on a map is left to it there, so nothing shows twice. On: Map Icons draws its own as well. |
| Icons On The World Map | On | Every Map Icons icon on the world map: townsfolk, vendors, dungeons, raids, boats and portals. Off hides them all and keeps each kind's switches, as Questie's map button does. A left click on the world map's button turns this off and on. The minimap keeps its icons. |
| Button On The World Map | On | A small button in the world map's corner: a left click hides or shows Map Icons' icons on the world map, a right click opens a menu of every kind, which stays open while the map changes. |

### Loot Browser

Every dungeon and raid, its bosses in order, its rares and its trash, and what each drops with the chance per kill. /kwloot opens it; search finds an item, a boss or a dungeon by name. Hover an item for its tooltip, shift-click to link it, ctrl-click to try it on. Tabs under it: Crafting, Factions, PvP, Sets, World Drops, Upgrades (what beats your gear in your next few levels) and Wishlist. Alt-click any item to put it on your wishlist: its tab lists them by the dungeon or raid that drops them. Hover a boss or rare to see what it is immune to. Every item tooltip (your bags, chat links, the auction house) says where the item drops, and whose wishlist it is on, and gear how many Upgrades points it adds or loses against what you wear. Chances are measured in Forever where enough kills were recorded, else Classic data: Forever may have changed some drops.

On by default: yes. Toggle: `/kwf lootbrowser on|off`. Commands: `/kwloot, /lootbrowser`.

| Setting | Default | What it does |
|---|---|---|
| Show Trash Drops | On | List what the ordinary creatures of each dungeon and raid drop, at the best chance of any one of them, under the bosses, and the Zone Drops any creature there can give. |
| Hide Unlikely Drops | Off (one of Off, Under 1%, Under 5%) | Leave out drops below this chance per kill from the window's boss lists. Off lists every drop, down to the 0.05% ones. |
| Show Both Factions' Items | Off | Some bosses drop one item for the Alliance and another for the Horde. Off lists only your faction's; on lists both. |
| Show Only Buyable Items | Off | The window lists only items Auctionator has an auction price for, on every tab: gear, recipes, boss drops. Each item's price is beside it in the list. The Buyable box in the window is the same switch. Without Auctionator it does nothing. |
| Show Where Items Drop On Tooltips | On | Every item's tooltip (your bags, chat links, the auction house) lists the bosses, trash and zones that drop it with their chances, and for gear its quests, vendors and other sources. Three lines; hold Shift for more. |
| Show Upgrade Points On Tooltips | On | Gear you could wear shows, on its tooltip, how many points it would add or lose against what you wear in its slot, scored as the Upgrades tab scores (its spec weights or stats, the hit cap, and the set bonuses the swap breaks or completes). Hold Shift for each stat's part. |
| Show World Drops On Bosses | Off | A boss or rare also lists what creatures all over the world drop: random greens, gems and lockboxes at under 1%, and Forever's Waylaid Crates and Sealed Writs. Off leaves those out. The World Drops tab lists the rare and epic ones and the recipes either way. |
| Show Boss Immunities | On | A boss's or rare's tooltip in the window, and its search page, list what it is immune to (stun, fear, taunt, bleed, poison, a school ...), each with the icon of a spell it stops. From VMaNGOS's Classic creature data, so Forever may differ. |
| Item Tooltip Width | 360 (240 to 640) | How wide an item's tooltip is when you hover it in the window, at the least. Wider runs its long lines (where it comes from, upgrade points) across instead of down, so the tooltip is shorter. |
| Minimap Button | On | A Loot Browser button on the minimap's edge: click to open the Loot Browser, right-click for these settings, drag it around the edge to move it. It follows square minimaps too. With LibDBIcon loaded (Questie, BugSack and many other addons bring it), minimap addons and button bars can gather it like any other. |
<!-- settings:end -->

## FAQ

**Which game is this for?** World of Warcraft: Forever only (`_forever_` install folder, Interface
16001). It does not load on Classic Era, Anniversary or retail.

**Has it been tested in the live game?** Yes: it has run on the live game since launch on
Nov 4, 2026. Report anything odd as a
[GitHub issue](https://github.com/Krool/KroolWorldForever/issues) or a comment on the CurseForge page, with what
`/kw errors` prints. To send an idea or a complaint, use the Send Feedback button in the `/kw` hub (or
`/kw feedback`): it shows a link to copy into your browser.

**Where do Kill Value's numbers come from?** A vanilla 1.12 loot baseline (cmangos classic-db), blended
with the drop rates you record yourself as you loot. Forever has rebalanced some loot, so creatures
you farm get more accurate over time. Your loot also corrects shared drops (world greens, recipes,
bags) for every creature, killed or not. Skinning works the same way. A creature the 1.12 tables lack
gets a guess from creatures of its kind until you have skinned it.

**Why does Quest Trash say "keep" so often?** Every unknown fails toward keep. Tradable items are never
told "delete", and repeatable or seasonal quest items are always kept.

**Does Setups touch other characters?** Bars, macros, keybindings, the Edit Mode layout, the addon list
and per-character settings change only on the character you apply to (keybindings go to its own set).
What the game keeps for the whole account is left alone: account-wide interface settings and Edit
Mode's own checkboxes. The one exception is the Krool World Settings part, this addon's own options,
which are account-wide: it starts unticked.

**Where do Disenchant Value's tables come from?** The vanilla 1.12 disenchant tables (cmangos
classic-db): exact for classic items, and by quality, weapon or armor and item level for items new
to Forever. Forever's disenchanting looks the same so far (same dust, essence and shard tiers);
if you see it differ, please open an issue. Auctionator 348 and later can show a Disenchant line of its own (one of
its Tooltips settings); when it does, this addon steps aside unless you turn Hide When Auctionator Shows Its Own
off. Least Valuable and Quest Reward Value compare after the 5% auction
cut, and before any tip you give a disenchanter.

**Where do Camp Guide's numbers come from?** The camp objects' own tooltips in the 1.60.1.70790
client, level band by level band, as Endgame Tools lists them, and the camp spells in Forever's client
data (forever.warcraftdb.com). A camp buff does not stack with the class buff it copies (at level 60
the class buff gives more), so with Blessing of Might on you, the Lodestone's attack power does not
add to it.

**Why doesn't the campfire list its objects by itself?** The game gives addons no way to see the
objects around a fire. Camp Guide knows each one by the name its tooltip shows when you hover it, so
the campfire lists the ones you have hovered. It works only while you have Campfire Nearby (the aura
everyone close to a fire gets), so an inn's chair is left alone.

**Where do Skill-Up Odds' chances come from?** The game client knows each recipe's yellow and grey
skill (Skill-Up Odds reads them from Forever's own recipe data), but the chance of a point is rolled
on Blizzard's servers and has never been published. The common estimate is a straight line: 100% at
yellow, falling evenly to 0% at grey. Measured crafts sit on that line for yellow recipes but run
about 20% above it on green ones, so Skill-Up Odds lifts it near grey: 100% at yellow, 8% on the
last point before grey. It tunes that curve with every yellow or green craft on all your
characters: it adds up the chances the curve gave your crafts and compares that with the points you
actually got. If your crafts gave 10% more points than the curve expected, every chance is 10%
higher (never above 100%). The first 10 expected points are weighted toward the plain curve, so a
handful of crafts cannot swing it. On the owner's account, 1,157 yellow and green crafts gave 580
points where the curve expected 605. `/kwu` shows the comparison range by range. Orange
always gives a point and grey never does: that is the game's rule, and it is measured too. The gold
a point costs is a craft's cost (each reagent at the cheaper of its auction price and the vendor
price you have seen, minus what the result sells for) divided by the points a craft gives on
average. An auction price more than 3 days old is flagged, and it loses to any vendor price you
have seen.

**Is this allowed?** Yes. It uses only the standard addon API: tooltips, the loot window, and (for
Setups) the same bar, binding and macro calls any action bar profile addon uses, out of combat.

**Why doesn't Rare Alert just mark the rare?** Since Midnight, which Forever is built on, setting a
raid marker is protected: only a click or key press may do it. The button and key run
`/targetexact <rare>` and `/tm` for you, one press. They can change only out of combat, so a rare
found in combat gets the alert, and the button catches up when combat ends. If you already use
RareScanner or SilverDragon (both have Forever builds), turn off Rare Alert's sound and screen
message and keep the button.

## Development

```
.\scripts\link-addon.ps1 -AddOnsPath "<WoW>\_forever_\Interface\AddOns"   # junction for dev
cd tools\test; npm install; npm test                                       # all suites + API lint
.\scripts\build.ps1                                                        # dist\KroolWorldForever-<v>.zip
.\scripts\release.ps1 -Version x.y.z [-Publish]                            # see CLAUDE.md
```

- `KroolWorldForever/` is the shipped addon: `Core/` (registry, settings panel, lifecycle) and
  `Features/<Name>/` (one folder per feature).
- `tools/test/<feature>/` holds one suite per feature: a stub client plus behavior checks. Each suite
  loads the whole bundle under fengari.
- `tools/forever-api/` holds the API allowlist lint. It checks every `C_*` call, event and `Enum`
  against Forever's API docs.
- `tools/killvalue-data/` holds the Kill Value generators (cmangos classic-db: loot and gathering nodes;
  VMaNGOS: coins, missing drops and immunities) and Disenchant Value's tables.
- `tools/skillup-data/`, `tools/reagents-data/`, `tools/transports-data/`, `tools/food-data/`,
  `tools/entrances-data/`, `tools/questtrash-data/`, `tools/mapicons-data/`, `tools/supplies-data/` and
  `tools/lootbrowser-data/` regenerate the Skill-Up Odds, Reagent Uses, Boats And Zeppelins, Food
  Reminder, Dungeon Entrances, Quest Trash, Map Icons, Supplies Check and Loot Browser data from
  Forever's client tables (Loot Browser also from the sources in NOTICE). The test runner checks each
  against the API list's game build.
- `tools/standalone/` builds the KW addons from the bundle.
- `tools/bugs.js` prints the Lua errors !BugGrabber saved in your Forever install, and the ones the
  addon caught itself (`/kw errors`).
- `template/HelloForever` is a minimal addon skeleton.

### Research notes

| File | What it covers |
|---|---|
| [docs/01-game-overview.md](docs/01-game-overview.md) | What the game is, features, timeline, business model |
| [docs/02-addon-platform.md](docs/02-addon-platform.md) | Forever's technical facts: TOC, project ID, API base, restrictions, ecosystem |
| [docs/03-toolchain.md](docs/03-toolchain.md) | Addon anatomy, editor setup, in-game tools, libraries, packaging, addon policy |
| [docs/04-launch-checklist.md](docs/04-launch-checklist.md) | In-game checks, done and still open |
| [docs/05-opportunities.md](docs/05-opportunities.md) | Gaps and addon ideas |
| [docs/07-fog-control.md](docs/07-fog-control.md) | Fog/weather control: what Blizzard locked, what is left |
| [docs/08-darkmoon-faire.md](docs/08-darkmoon-faire.md) | Darkmoon Faire and Sayge's fortunes on Forever |
| [docs/09-hidden-timers.md](docs/09-hidden-timers.md) | Hidden timers in the client data |
| [docs/research/data-sources.md](docs/research/data-sources.md) | Data sources ranked by what the bundle can build on (2026-11-10), with the detail notes beside it |
| [docs/features/](docs/features) | Per-feature design notes and honest limits |
| [docs/sources.md](docs/sources.md) | Sources with confidence tags |

## License

[GPL-3.0](LICENSE), by Krool, since 0.41.1 (0.41.0 and earlier were MIT). Every zip carries the
license as `LICENSE.txt`, and the data sources below with their terms as `NOTICE.txt` (since 0.43.0).

Data from [cmangos classic-db](https://github.com/cmangos/classic-db) (GPL-3.0), credited to the
cmangos project: Kill Value's loot, herb, vein and fishing pool baseline, Disenchant Value's tables,
Skill-Up's trainers and recipe sellers, Reagent Uses' trainer levels and recipe sources, and Quest
Trash's repeatable quest list. Data from [VMaNGOS](https://github.com/vmangos/core)'s world database
(GPL-2.0-or-later, taken under GPL-3.0), credited to the VMaNGOS project: what creatures are immune to, on
Kill Value's enemy tooltips and Loot Browser's bosses and rares, and the coins and missing drops in Kill Value's
baseline. Which herbs and veins give the items Forever added comes from AllTheThings (MIT License; its notice is in
`NOTICE.txt`); how often, Data from [Efficient Games](https://efficient.games) (EG Link), licensed under
[CC BY 4.0](https://creativecommons.org/licenses/by/4.0/). Changed: added up per item. Recipe, material and map data come from WoW: Forever's own client
tables ([wago.tools](https://wago.tools)). Skill-Up's trainer fees are Data from
[ForeverDB.net](https://foreverdb.net) (GPL-3.0 with an attribution term): what its players saw
Forever's trainers ask. Quest data is read at runtime from [QuestieDB](https://github.com/Questie/QuestieDB), which is not bundled.
The doors of the nine dungeons Forever added are placed from [OpenMap](https://www.curseforge.com/wow/addons/openmap)'s
map data (MIT License, Copyright (c) 2026 OpenMap contributors; its notice is in `NOTICE.txt`).
Dungeon Entrances' level ranges are Data from [ForeverDB.net](https://foreverdb.net) (GPL-3.0 with an
attribution term): the levels the Forever client gives each instance, as Loot Browser shows them. For
five of Forever's new dungeons they are the range Blizzard lists, from AllTheThings (MIT License; its
notice is in `NOTICE.txt`).

Loot Browser's data also comes from:

- Data from [ForeverDB.net](https://foreverdb.net) (GPL-3.0 with an attribution term): the drops its
  players recorded in WoW: Forever and their measured chances, the vendors, prices and standings they
  saw, item sets, how recipes are learned, and its gear finder's sources.
- Drop counts from [Forever Drop Tables contributors](https://github.com/valcheffnet/DropTables), licensed
  under [CC BY-SA 4.0](https://creativecommons.org/licenses/by-sa/4.0/), with counts it took from EG Link,
  [Everloot](https://everloot.app) and Blackthornes Farmer (their notices are in `NOTICE.txt`). Changed: made
  into chances per kill, used where they rest on more kills than ForeverDB's.
- cmangos classic-db (above): bosses, rares, trash, Classic's chances, sellers and quest rewards.
- VMaNGOS (above): what each boss and rare is immune to, and the patch an item first appeared in.
- [QuestieDB](https://github.com/Questie/QuestieDB) (GPL-3.0): quest titles ForeverDB lacks, for
  Upgrades' quest rewards, through ForeverDB's copy.
- [Questie](https://github.com/Questie/Questie) (GPL-3.0): the mailbox, forge and anvil lists Map
  Icons draws (Questie's own), so its mailboxes are Forever's.
- Data from [Efficient Games](https://efficient.games) (EG Link), licensed under
  [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/). Changed: joined with other sources
  (boss names for the dungeons Forever added).
- AllTheThings (MIT License): the dungeons and items
  Forever added. Copyright (c) 2026 AllTheThings WoW Addon; its full MIT notice is in the header of
  `KroolWorldForever/Features/LootBrowser/Data.lua`.
- [WoWSims for Forever](https://wowsims.com/forever) ([source](https://github.com/wowsims/forever),
  MIT License, Copyright (c) 2022 wowsims team; its notice is in `NOTICE.txt`): Upgrades' spec
  weights, what a point of each stat is worth to each talent tree.

[Donate](https://ko-fi.com/kroolworld)
