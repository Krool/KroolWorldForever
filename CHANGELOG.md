# Changelog

## 0.72.0

- **Loot Browser: upgrades with and without the hit cap.** When the hit cap changes what an item is worth to you, you see both
  numbers: "+29 (+44)" in the list, and "+29 points (+44 without the hit cap)" on an item's tooltip. The list is still sorted by
  the first.
- **Loot Browser: slow weapons count for Enhancement shamans.** Stormstrike hits for the weapon's damage every 8 seconds
  whatever its speed, and can set off Windfury Weapon, so a slow main hand is worth more once you know it. Hold Shift on a
  weapon to see its speed, yours, and what the difference is worth. The value is worked out from the spells' own numbers.
- **Kill Value: Heavy Thorium Veins have a value.** So do Poor Copper Veins, Wilted Peacebloom and Stunted Silverleaf, which
  only Forever has. A vein's is for each mine, since how many it takes is not known yet. Heavy Thorium's rests on few logs.
- **Supplies Check: knows Reagent Economy.** With that Legacy talent, reagents that vendors sell, such as Ankhs, read "not
  needed" and no longer set off a warning. Fish Oil, Shiny Fish Scales and Light Feathers are not sold by vendors, so they still do.

## 0.71.0

- **Loot Browser: wide searches no longer freeze the game.** Upgrades with Any Level picked had the game send every item
  in the list, thousands of them, and scored all fifteen slots again as each batch came in.
  - Item stats now come with the addon, so a list is there at once. Only the rows on screen are asked of the game, and
    its numbers replace the addon's as they arrive.
  - Long work is spread over many frames. A bar under the list says how far it is, and the slot you are looking at comes
    first. The search over every tab works the same way, a tab at a time.
  - Long lists draw only the rows in view, so scrolling and resizing are quicker too.
- **Loot Browser: an All slot in Upgrades.** It lists the best 5 upgrades for every slot, the slot with the biggest gain
  first. Click the last row under a slot to see the rest of it.
- **Loot Browser: a Buyable box** beside Both Factions, on every tab. Ticked, the window lists only items with an auction
  price in Auctionator, with that price beside it where the list says the item's slot or source otherwise. Without
  Auctionator the box is grey.
  - A price is from the last scan that saw the item, so it may be gone by now. The item's tooltip says how long ago that was.
  - Upgrades still leaves out gear with random stats ("of the Bear").
- **Loot Browser: what a craft's materials cost.** Hover an enchant or anything else on the Crafting tab: each material
  has its price beside it, then the total. Prices are Auctionator's, or the vendor's for what vendors always stock, such as
  thread and vials, when that is cheaper.
  - A material without a price is marked and the total says "at least". Auction prices more than 3 days old say how old.
- **Kill Value: drops that aren't there are gone.** Small Thorium Veins showed an Arcane Crystal chance, which at
  recent prices was more than half their value. The Classic database behind the numbers lists it, but a second one and
  AllTheThings' Forever data do not. All of its loot is now checked against those and against what players looted in Forever.
  - Small and Ooze Covered Thorium Veins lose the crystal. Rich Thorium Veins keep it.
  - About 1,300 creatures lose drops nobody has logged on them. Pyrewood Armorers no longer carry a vendor's stock of chainmail.
  - The Horde Supply Crate has no value line: every logged one gave only its quest item.
- **Kill Value: coins that match what falls.** From level 40 on, creatures drop 2 to 3 times the coins the addon expected.
  The amounts now come from VMaNGOS, a second Classic database, and are close at every level.
- **Kill Value: drops it did not know.** World gear, scrolls and some bosses' own loot were missing. Grand Crusader Dathrohan
  had none at all. Over 8,100 logged kills worth 444g, the addon expected 383g before and 450g now.
- **Kill Value: what Forever added to herbs and veins** counts too: Frilled Lichen, Rosecap, Stranglevine, Pyrite, Bauxite
  and herb seeds, at the chance players logged. Pitchblende and Unusual Herb Seeds are named without one for now.
- **Kill Value's drop search** says "World drop" for an item that drops all over, however its creatures are listed.
- **Loot Browser: the same check on boss and rare drops.** 84 rows are gone, among them Formula: Enchant Weapon - Superior
  Striking on 17 Blackrock Spire bosses and rares. No drop players have logged on a boss was removed.
- **Skill-Up Odds:** a recipe's "world drop" line counts only the creatures that drop it, by the same check.
- **Loot Browser: one school's spell damage** counts in upgrade points in every client language. It was read from the
  English tooltip.

## 0.70.1

- **Loot Browser: Forever's Dungeon Set 2 bonuses.** The nine class sets the upgrade quests give, such as The Five
  Thunders and Darkmantle Armor, now have their bonuses, from the game's own tables. The Sets tab lists them, and upgrade
  points count them when a swap breaks or completes one.

## 0.70.0

- **Loot Browser: upgrade points know your set bonuses.** Swapping out a piece of a set you wear now costs the bonus it
  breaks, and a piece that completes one gets credit for it, on item tooltips and in the Upgrades tab's lists and counts.
  - The tooltip says which: "Loses The Elements 3-piece bonus: -18, included". Hold Shift for what the bonus does.
  - Bonuses that are plain stats count: about half of them. Procs, resistances and bonuses to one spell are named but
    not counted.
  - Of two rings or trinkets, it compares with the one that is best to replace, set bonus included.
  - No source has the bonuses of Forever's own Dungeon Set 2 quest pieces yet. The tooltip says so when a swap touches
    two or more of them.
- **Loot Browser: Enriched Seal and Darkspear Voodoo Seal** get points for their mana per 5 seconds. They got none since 0.50.0.

## 0.69.0

- **Loot Browser: about half again as many drop chances measured in Forever.** 1,680 drops in open dungeons and raids now
  have one, up from 1,099. The new counts come from Forever Drop Tables' contributors
  (https://github.com/valcheffnet/DropTables, CC BY-SA 4.0), used where they rest on more kills than ForeverDB.net's.
  - Alcaz Prison, Blackmaw Hold, The Drowned City, Krol'dok Stronghold and The Shaper's Terrace had no chances at all.
    About half of their drops have one now.
  - The level 55 to 60 dungeons gain the most kills: a measured drop in Scholomance rests on 56 on average, up from 24.
  - More drops say they were seen in Forever, trash and zone drops too.
- **Loot Browser: Classic drops that are gone from Forever are off its lists.** Nobody has seen one drop in Forever, over
  enough kills to tell: the Argent Dawn's Bone Fragments, Core of Elements, Crypt Fiend Parts, Dark Iron Scraps and
  Savage Frond, and a few class books such as Book of Ferocious Bite V. If a player ever loots one, it comes back with the
  next data update.
- **Loot Browser: World Drops** lists 15 more items under Seen In Several Dungeons.
- **Supplies Check: the small icons on the card line up with their words.** The card also no longer drops a little when
  you move the mouse over it.

## 0.68.2

Fixes from a review of the whole addon.

- **Skill-Up Odds, Plan Route: better plans.** If you have a saved route, click Re-plan once to get these.
  - A crafted item the game had not loaded yet counted as worth nothing, and the plan was kept that way. The route now
    says when items are still loading, and plans again when they have. It never replaces a plan you have ticked.
  - With several recipes that sell for a profit, it could end on the last one it tried instead of the best one.
  - It no longer sends you to learn a recipe only the other faction's vendors sell (QuestieDB needed), even when
    the recipe can also be learned another way.
  - A material a vendor sells is never counted at dearer auction listings. When the cheap listings run out, the rest
    comes from the vendor, and the row's tooltip says how many.
- **Skill-Up Odds, Plan Route: the window.**
  - Shift-click on an item to buy links it, as its tooltip said.
  - An item to buy stays ticked once you have had enough of it, while your crafts use it up. Two parts that need the same
    item no longer both tick from one part's worth.
  - Clicking a Learn row always shows its message, and clicks no longer get lost while the list updates.
  - Opening one profession's route cannot change the End At you picked for another.
  - The message for a recipe that drops names the zone as well as the creature.
- **Loot Browser: searching in another language** no longer asks the game for every item's name at once. The names
  load a few at a time, and the search runs again when they are in. English names match as well.
- **Loot Browser: the upgrade line on item tooltips** no longer suggests your off hand before you can dual wield. For a
  two-hander against two weapons, Shift now shows each weapon's damage a second, and the parts add up to the total.
- **Loot Browser: "Click to open"** picks a boss whose list shows the item with your options. When they hide it
  everywhere, the tooltip says which option does.
- **Search (`/kw`):** hover a line that is cut off, like a boss's long list of immunities, to read all of it.
- **Kill Value:** a chest in a dungeon cannot show the value of an outdoor chest with the same name, and "Forever
  adds ..." leaves out drops you have already looted.
- **Supplies Check:** when everything you have is broken, the Spirit Healer line says so and what the repairs cost.
- **Market Movers:** it no longer looks up vendor prices for weapons and armor, which it never used.
- **Map Icons:** two identical icons in one place cannot pile up unused minimap pins.

## 0.68.1

- **Reagent Uses: build 71542's cheaper Alchemy.** The game's latest build (1.60.1.71542) cut the reagents of 26
  Alchemy recipes: the four flasks take 20 of their main herb and 6 of the second (were 30 and 10), Major Mana,
  Superior Mana and Mighty Rage Potions, Elixir of Shadow Power and Greater Arcane Elixir take one less of each herb, and
  Forever's own elixirs and potions take fewer herbs, five of them a Crystal Vial in place of an Imbued Vial.
  Reagent Uses lists the new counts.
- **Skill-Up Odds: Alchemy's new reagent counts** in what a craft costs, and where recipes drop from
  ForeverDB's latest release.
- **Loot Browser: more drop chances measured in Forever.** Its data now comes from ForeverDB 0.92.6, recorded on
  build 71542: 1,099 drops show a chance measured over 10 or more Forever kills, up from 836.
- Every data table rebuilt for build 1.60.1.71542. No game API changed.

## 0.68.0

- **Supplies Check: what a Spirit Healer costs.** Hover a Spirit Healer: its tooltip says what resurrecting there
  adds to your repair bill, and chat says it again as the game asks you to confirm. Everything you wear and carry
  in your bags loses 25% durability, so it prices every item from the game's own repair tables; an item at 10%
  loses only what it has left, and a broken one nothing. Full price, before a vendor's reputation discount. Below
  level 10 the game charges nothing and it says so. The Repairs row's tooltip in the window shows the same. A new
  setting, Spirit Healer Cost, turns it off.

## 0.67.0

- **Loot Browser: wider item tooltips.** An item you hover in the window now has a wider tooltip, so long lines such
  as where it comes from and upgrade points run across instead of down. A new setting, Item Tooltip Width, sets how
  wide (240 to 640, 360 by default). Bosses' and lists' tooltips, and item tooltips outside the window, keep their
  own width.

## 0.66.1

- **Loot Browser: Onyxia is no longer listed as immune to Fire or Taunt.** Forever's developers said no boss in its
  three launch raids (The Barrow Deeps, Hyjal Summit, Onyxia's Lair) has a damage immunity, so those raids' bosses
  show no school, bleed or poison immunity, and Forever's Onyxia can be taunted. Her crowd-control immunities stay.
  Raids Forever has not opened keep Classic's list.

## 0.66.0

- **Loot Browser: what each boss and rare is immune to.** Hover a boss or rare in the window: its tooltip lists
  every immunity, each with the icon of a spell it stops (stun, fear, taunt, bleed, poison, a school ...). Its
  search page shows them too. Every one is listed, not only your class's: a group fights it. A new setting, Show
  Boss Immunities, turns them off. 248 bosses and rares have some.
- **Kill Value: immunities from a better source.** Creature immunities now come from VMaNGOS, a Classic server
  database whose immunity fixes cite what landed on Blizzard's Classic servers, in place of cmangos'. It agrees with what
  Forever shows where cmangos did not: every kind of skeleton is immune to bleeds (Rend does not work on a Skeletal
  Mage), and Shadowfang Keep's ghosts bleed. The hand-kept list from 0.65.3 is gone.
- **Kill Value: more kinds of immunity.** Taunt (a warrior or druid sees it), cast slow (Curse of Tongues,
  Mind-numbing Poison), disease and curse, and the immunities some creatures always carry as an aura: a Lost
  Whelp is immune to Shadow, a Frostmaul Giant to Frost.

## 0.65.3

- **Kill Value: Skeletal Mages are immune to bleeds.** Forever changed them from Classic: Rend does not work
  on them. The immunity data now takes Forever's changes as they are seen in game, on top of Classic's.

## 0.65.2

- **Supplies Check: the card's small icons are centered on their words.** Raising them in 0.60.0 was not
  enough: they still sat below the text. They are now the text's own height.

## 0.65.1

- **Kill Value: poison immunity.** The immunity line now shows Poison for a rogue or a hunter on the creatures
  Classic's data makes immune to it: some elementals and golems, Toxic Horror, the Plaguelands' Blighted and
  Plague creatures, Dust Stormer and Desert Rumbler. That part of the data had not been read before.

## 0.65.0

- **Loot Browser: Upgrades counts health per 5, block value and expertise.** Three new rows in the stats list. Your
  spec's weights count them too, as WoWSims measured them: Protection weighs block value at 0.7 of a point of
  Stamina and expertise at 1.8, and health per 5 at 0.06 (in a long boss fight, health back is slow next to
  Stamina). Ticked yourself, a point of health per 5 is worth half a point of Strength.
- Spell penetration stays out: WoWSims prices it against a raid boss that resists, which would overrate it for
  levelling. A shield's own block value is not counted.

## 0.64.0

- **Market Movers: price history for weapons and armor.** The graph beside the auction house now draws weapons
  and armor too, crafted gear included, so you can tell when someone has pushed a piece's price up for a day.
  Pieces that roll random stats ("of the Bear" and the like) are still left out: one name sells at many prices.
  Gear stays off the four tabs, where one listing would move it. Its record starts with your next full scan.

## 0.63.1

- **Skill-Up Odds: the Next Skill Point panel no longer fades auction prices.** 0.63.0 averaged each result's
  price over the next 10 points' crafts, which turned a 15s profit into an 8s cost a point. The panel prices
  each result at its auction price again. Only Plan Route fades the price, over the crafts it plans, and more
  gently: gear halves its gain over the vendor every 20 sold, stacks every 100.
- **Kill Value: Forever's added drops everywhere they belong.** The "Forever adds" tooltip line now shows on
  Forever's own creatures (Zephras Isle's rares and the like), on creatures still being learned and under
  Minimum Value, and names items the game had not loaded yet instead of "item:284086". Those creatures are
  in the search now, their pages list their Forever drops, and an item page's creature rows open. Without
  QuestieDB, an item known only from Forever's additions opens its page.
- **Loot Browser: the hub search finds the item you typed.** Each tab showed its first 8 matches before
  leaving Kill Value's items out, so a 9th match such as Malignant Root could go missing. An item Kill Value
  cannot name yet stays in Loot Browser's results.
- **Loot Browser: removed rewards gone.** World Drops no longer lists the Diablo Stone, Panda Collar and
  Zergling Leash as rewards of Zephras Isle's "Welcome!" quest, and Upgrades no longer lists Essene's Hope:
  AllTheThings marks them removed or never added. A quest given to one faction keeps its faction.

## 0.63.0

- **Skill-Up Odds: selling many fades the price.** A result that sells at auction is no longer counted at
  the first sale's price for every craft. Each one more you sell brings a little less, sliding toward the
  vendor's price: the gain halves every 10 gear pieces sold, or every 40 of a stacking item, and more slowly
  when the house usually lists more of it. So a profitable recipe with poor odds no longer looks like a
  bargain because you would make 80 of it. The panel's tooltip gives the average over the crafts and what
  one craft alone makes.
- Skill-Up Odds now keeps a week of what each full auction scan shows of the items recipes make (gear
  included, which Market Movers leaves out): how many are listed and their price. That sets how fast the price
  fades, and gives gear its usual price.
- **Skill-Up Odds: Plan Route's money is clearer.** Two columns: Spend (the shopping list and recipe fees,
  the money that leaves your bags) and Net (each craft green "+" when what it makes sells for more than its
  materials, red "-" when it costs you). A part's heading sums both, and the top line reads Spend, Back
  (vendor and auction) and Net.
- **Skill-Up Odds: Plan Route buys along the listings.** 100 iron is priced as the cheapest 100 listed, not
  100 at the lowest price, once Check Prices has searched it. The route window has its own Check Prices at
  the auction house, which searches the shopping list and plans again. A price not yet searched shows "~".
- **Skill-Up Odds: click an item on the route to search for it.** At the auction house, the item's name goes
  into the search box and is searched. Away from it, the name shows selected for Ctrl+C: the game lets no
  addon write to the clipboard.
- Skill-Up Odds: an item the game has not loaded yet showed as "item 2459" on the route and in tooltips. It
  now asks for the item and shows its name when it arrives.

## 0.62.0

- **Skill-Up Odds: Plan Route.** A new button under the Next Skill Point panel (or `/kwu route`) plans the
  cheapest expected way from your skill to 300 at your saved prices. It says what to craft and about how
  many, in parts of 75 points from where you are. Each part has a shopping list and its trainer visits: the
  next rank, the recipes to learn there and their fees, and who trains nearby. Materials the route crafts on
  the way, such as bolts for a later pattern, are used instead of bought. It is a checklist: crafts tick
  themselves as your skill passes them, ranks and recipes once you have them, and the shopping list once
  your bags hold it. Re-plan after an auction scan. For Mining it prices the smelts and says where only
  mining gives points. Crafting professions, Cooking and First Aid; it only plans and buys nothing.
- The route ends where you pick: drag End At (the next 75 points until you do). The banner says what it takes
  up front (materials and recipe fees), and the line under it what comes back from vendors at once and at
  auction if it sells.
- Vendor recipes are on the route up to a price you set (10 gold to start); recipes bought at auction are an
  option, never one that binds when picked up.
- **Skill-Up Odds: where a recipe drops.** A recipe you don't know now says who drops it and where (Plans:
  Sterling Silver Breastplate: Grimtotem Bandit, Thousand Needles), summed up when many creatures do, and
  whether it binds when picked up. Click it in the panel for a map pin on the dropper.
- **Skill-Up Odds: more of the panel.** Turn the Next Skill Point panel's pages with the < and > buttons
  by its title or the mouse wheel, to see the recipes past the first 8.

## 0.61.0

- **Loot Browser: Forever's Tier 0.5.** Sets has a new group, Forever's Dungeon Set 2. Forever's upgrade
  quests for Dungeon Set 1 (An Earnest Proposition, Just Compensation, Anthion's Parting Words, Saving the
  Best for Last) give spec pieces, such as the Soulforge Greathelm, not classic's Dungeon Set 2. Each class
  has a list, and each piece says which quest gives it and which choice it is in ("Radiant Helm and
  Chestpiece"). Classic's Dungeon Set 2 is greyed out: no Forever source is known for it.
- **Loot Browser: more of what Forever added.** World Drops has two new groups. Added To Dungeons: 64
  rare and epic dungeon quest rewards no boss list had, such as Blackmaw Hold's four rings and Scarlet
  Monastery's Pauldrons of Vindication. Added Elsewhere: 51 more, such as the Undermine Trader's relics and
  belts, the library books' rewards and the Master Angler's Fishing Hat. Upgrades now knows where 108 more
  of Forever's items come from, greens too, and keeps Tier 0.5's spec pieces to their class.
- **Krool World search finds items on every Loot Browser tab.** Type "malignant" in the /kw search and
  Malignant Root shows; a click opens Loot Browser on its list. An item Kill Value's search already
  lists keeps its one row.
- **Kill Value: Forever's new drops on 406 creatures.** The tooltip names them under the value, such as
  Scarlet Executioner's Guise on the Scarlet Executioner, and the search finds them by name. No source
  gives their chances yet, so they say "chance not known" and stay out of the value.

## 0.60.0

- **Loot Browser: search every tab at once.** The search box looks through every tab, the one you are on
  first, then each other tab under its name: type "malignant" on Dungeons and the ring shows under World
  Drops. A click opens the match on its tab. Upgrades still filters its own list.
- **Loot Browser: what Forever added to each zone.** World Drops has a new group, Added To Zones: 473 items
  Forever added outdoors, zone by zone, from AllTheThings' zone lists. Rares' new drops (Scarlet
  Executioner's Guise), quest rewards, vendors' recipes and trades such as Malignant Root (bring the
  Rotheap Innards to Rethiel the Greenwarden in the Wetlands). Each tooltip says who drops, sells or gives
  it and where. Rare and epic items, and recipes from uncommon up, as on the rest of the tab.
- **Supplies Check: the card's small icons sit level with their words.** They were drawn too low beside
  the card's small text.

## 0.59.0

- **Kill Value: power crystals and other pickups show their value.** Hover a Blue, Green, Red or
  Yellow Power Crystal or an Un'Goro Dirt Pile and its tooltip says what it is worth at Auctionator
  or vendor prices ("Loot value"), with what it gives: about two crystals or 2.5 Un'Goro Soil a pick.
  So do 20 other things anyone can click to open, such as supply crates, a Shellfish Trap and the
  holiday objects. Chests that share one name across many zone levels (Solid Chest, Battered Chest)
  are left out: the tooltip gives only the name, so it cannot tell which one you hover. The option
  is now Show On Herbs, Veins, Pools And Objects, and `/fkv node blue power crystal` gives the
  breakdown.

## 0.58.1

- **Reagent Uses: Forever's new trainer recipes are re-sourced.** Their learn levels now come from
  ForeverDB and AllTheThings, the addon's allowed sources. Four changed: the Discolored Healing Potions are
  learned at 85, 135, 175 and 230 (they read 55, 110, 155 and 215).
- **Search ignores case in every language.** On a German, French, Spanish, Italian, Portuguese or Russian
  client, capitals such as Ä, É, Ñ and Д now match their small letters in the hub's search, Kill Value's
  drop search, Reagent Uses and Map Icons.
- **Setups: Undo is safer.** Undo after two applies in one session puts your keybindings back in the
  set they came from. An Undo that could not finish one part (Edit Mode open) keeps that part, so
  Undo can try it again. A refused apply or undo says why on its toast.
- **Clicks that did nothing now say so.** Shift-click links a row's item in Quest Trash's window. A
  Shift-click on an item the game has not loaded (Quest Trash, Market Movers, the hub's search) asks
  for it and says to click again. Market Movers' row click says why it could not search. Bags Full's
  card says what happened (Deleted, Never marked again, or why not) beside the chat line. Open in a
  feature's settings says to tick Enabled first when the feature is off.
- **Fixes.** Bags Full's Use button follows the card after Window Scale or Reset Windows. One-Button
  Fishing turned off with a loot window open no longer keeps the key on interact afterwards. Market
  Movers counts a scan between midnight and one o'clock under summer time for its own day. Map Icons:
  a townsfolk pin's right-click no longer tries to open the map in combat, and minimap pins are kept
  rather than redrawn each time the list refreshes. Loot Browser's upgrade lines wait for an item the
  game has not loaded, and its tooltip cache is capped. Food Reminder's card clicks like a button.
  Supplies Check's remove button lights up on hover.

## 0.58.0

- **Supplies Check: pet food follows the pet's level.** A pet refuses food 15 or more levels below its
  own, so that food no longer counts, and a vendor's card no longer suggests it. The pet food tooltip
  names what in your bags is too low. Only hunters' pets are kept: a warlock's demon is not.
- **Supplies Check: the window's tick is per character for every line.** Untick Water, Ammo, Repairs or
  any other line to stop it on one character only; tick Food on a warrior without turning it on
  for your mage. A line you have not changed follows its setting. Before, unticking those lines
  changed the setting for every character.
- **Supplies Check: the window's rows say more.** Hover a row to see what in your bags counts toward
  it, most first, or your worn pieces, most worn first. Shift-click a row to link its item in chat,
  as in the other windows. The Repairs row reads "33% / 50%", and its - and + change Repair Below.
  A reagent's tooltip keeps its lines when the game redraws it.
- **Supplies Check fixes.** Ammo wanted by the stack (no quiver) warns once half of it is gone, not
  after one shot. A vendor that repairs but sells nothing says so. Abandoning your pet takes its pet
  food line away. `/kwsupplies add` refuses a number that is no item. Durability no longer reads 1%
  low (29 of 100 is 29%). The window's banner says when it warns as your settings have it.

## 0.57.0

- **Supplies Check: poisons, pet food, bandages and repairs.** Four new checks, each a setting, on at first, and
  each shown only where it applies. A rogue who has learned Poisons is asked for poisons usable at their level.
  A hunter is asked for food their pet eats, by the pet's own diet (read while it is out and kept for when it is
  not); a vendor's card names its best meat, fish or other food for that diet. Anyone who knows First Aid is
  asked for bandages their First Aid can use, not the battleground ones. And it warns when a piece of gear you
  wear is worn below 50% (Repair Below: 25%, 50% or 75%), and a vendor that repairs says so. Poisons and pet
  food want 10 at first and bandages 5; - and + change that per character. As before, a spell's reagent is
  asked for only once you know the spell: a shaman without Reincarnation is never asked for an Ankh.

## 0.56.0

- **Supplies Check: arrows and bullets.** With a bow, crossbow or gun in your ranged slot (warriors and rogues
  too), Supplies Check counts your arrows or bullets usable at your level. It wants enough to fill the quivers
  and ammo pouches you wear (200 a slot), else one stack, and warns once a whole stack is missing, so a quiver a
  few shots from full stays quiet. At a vendor the card names its best ammo for your level and how many stacks to
  buy. In the window, - and + move a stack at a time (Shift: 5 stacks). An Ammo setting turns it off.

## 0.55.0

- **Loot Browser: a minimap button.** Click it to open or close the Loot Browser, right-click for its settings,
  and drag it around the minimap's edge to move it. It is on at first; Minimap Button in Loot Browser's settings
  hides it. It follows a square minimap too. Where another addon has loaded LibDBIcon (Questie, BugSack and
  many more bring it), it is LibDBIcon's button, so minimap addons and button bars gather and hide it like
  their others. Titan Panel, ElvUI's data texts and other LibDataBroker displays list it as well, a way in for
  a UI without a minimap.
- **The hub's Minimap Button no longer needs LibDBIcon.** Without it, turning on General > Minimap Button puts
  the addon's own button on the minimap, made and moved the same way.

## 0.54.0

- **Supplies Check: warns before you leave town short of reagents, water or food.** A new feature, and its
  own addon, KW Supplies Check. As you walk out of a town or an inn's rest area, and as a flight map opens, a
  small card names what your bags are short of: the reagents of the spells you know (Ankh for Reincarnation,
  Fish Oil for Water Walking, Soul Shards, Symbols, Candles, Runes, Arcane Powder, Light Feathers, a druid's
  seeds, a rogue's powders and more, from the game's own data), water on a class with mana, buff food, plain
  food (off at first) and any item you add. At a vendor that sells one of them, the card names it, or the best
  drink or food the vendor has for your level. It stays quiet when you hearth or port out, while you fly and
  while you are dead, and the same warning waits 10 minutes unless something new runs short. `/kwsupplies`
  (or `/kw supplies`) opens a window: how many of each you carry and how many you want (- and +, Shift for 5),
  a tick to stop checking one, and a box to drop an item on to watch it. `/kwsupplies list` says it in chat.
  Bags only, not the bank. It never buys or uses anything.

## 0.53.0

- **Send Feedback from the hub.** A "Send Feedback" button in the `/kw` hub's title bar (or `/kw feedback`)
  opens a small window with a link to the feedback page. The game cannot open a browser, so the link is
  selected for you: press Ctrl+C (Cmd+C on a Mac) and paste it into your browser. Escape closes it.
- **Loot Browser: Upgrades counts a weapon's "Chance on hit:".** A proc is scored by what it gives on average
  over a fight: its damage a second (Princess Theradras' Scepter's 168 once a minute is 2.8), its haste or extra
  attacks as more swings, and a buff's stats times how long it is up (Arcanite Champion's +120 Strength averages
  47). Damage counts at three quarters of a point of weapon damage per second, since weapon hits gain crits and
  talents a proc's spell mostly does not. A proc counts only on a weapon you swing: not for a caster's or
  healer's weights, and with your own stats only when Weapon Damage Per Second is ticked. The weapon you wear
  counts its proc too. Hold Shift on an item for its "Chance On Hit" line. Stuns, slows and lowered armor still
  count nothing. The amounts are Forever's own; how often a proc fires is Classic's where it set one, else once a
  minute.

## 0.52.1

- **Loot Browser: Alterac Valley gear shows the reputation it needs again.** The PvP tab listed 43 Alterac
  Valley rewards under Any Standing, because Forever's item data names no standing for them, but the supply
  officers still ask Classic's: Don Julio's Band needs Exalted, the Stormpike and Frostwolf cloaks, belts
  and necks need Honored. They are back under Honored, Revered and Exalted. The same mistake had left five
  Mantles of the Dawn (Revered with Argent Dawn) off the Factions tab. The war mounts and battle standards
  now say Classic's rank requirement has not been checked in Forever, instead of saying there is none.

## 0.52.0

- **Kill Value: enemies show what they are immune to.** Under an enemy's name, "Immune:" lists each school
  (Nature, Fire, Frost ...) and effect (stun, fear, root, slow, bleed ...) it shrugs off, each with the icon
  of a spell it stops. At first only the ones your class has a spell for: a shaman sees that a Whirlwind
  Stormwalker is immune to Nature. Setting: Show Immunities (Ones My Class Uses, All, Off). From Classic's
  creature data, so Forever may differ, and only in the open world: inside dungeons the game hides which
  creature it is.

## 0.51.0

- **Gear tooltips show the Upgrades points of the swap.** Hover a piece of gear you could wear, in your
  bags, a quest reward, a vendor or a chat link, and Loot Browser says how many points it would add or lose
  against what you wear in its slot: "Upgrades: +151 points", with the spec whose weights it used. It scores
  the way the Upgrades tab does, hit cap included. Hold Shift for each stat's part. Setting: Show Upgrade
  Points On Tooltips.
- **Map Icons: the other faction's mailboxes stay off your map.** A mailbox, forge or anvil now belongs to the
  faction of the townsfolk around it, so an Alliance player no longer sees Shadowprey Village's mailbox.
  Neutral towns such as Booty Bay and Gadgetzan keep theirs for both.

## 0.50.3

- **Kill Value counts kills that leave nothing to loot.** A corpse with nothing on it opens no loot
  window, so those kills never counted. A creature that drops no coin read too high, and a drop Forever
  removed never faded. Whirlwind Stormwalkers in Desolace showed Classic's 84% Elemental Air after kills
  that dropped none. Playing solo, your own kills with an empty corpse now count, and `/fkv status`
  says how many.
- **Upgrades counts a percent of block as 5 rating, not 10.** That is what Forever's items give
  (2% block became 10 block rating). No item shows block as a percent today.

## 0.50.2

- **Loot Browser's Upgrades lists only gear you can get.** 85 items from raids Forever has not opened got
  in another way and are gone: the Four Horsemen Chest's rings, Molten Core and Ahn'Qiraj trash drops,
  Zul'Gurub's Paragons of Power, The Perfect Poison, the Ahn'Qiraj rings, Atiesh, the Ring of the Eternal
  Flame and the Frozen Rune crafts (Glacial, Polar, Icy Scale, Icebane).
- **Upgrades counts hit only up to the hit cap.** Your hit comes from the game, as the character sheet
  adds it, and hit past 8% (16% for spells) now counts for nothing. Spec weights value hit highly below the
  cap: 20 hit was worth 155 points by Retribution's or Enhancement's weights, even for a player already
  capped. An item's tooltip now shows how much of the gain each stat gives, and how much of its hit
  counts when the cap cuts it.

## 0.50.1

- **Quest Trash: an item the next quest still carries is kept.** Ruzzgot's Shipment read "Can be
  deleted" once The Big Payback was turned in, though All's Well That Ends Well still takes it to the
  Riverglades. When the quest after a finished one asks for nothing of its own, such as a "return to
  someone" quest, its item now reads Keep until that quest is done too. The tooltip names it: "may
  be delivered in All's Well That Ends Well".

## 0.50.0

- **General settings for the whole addon.** A General section on the top settings page, and at the end
  of each single addon's page:
  - **Tooltip Lines:** always, or only while you hold Shift, Ctrl or Alt. It covers every line the
    addon adds to items, creatures, herbs, veins, camp objects and buffs. Bag items update as you press
    the key; elsewhere, hold it before you point. A link you click open in chat always shows them.
  - **Quiet Chat:** leaves out the lines features print on their own, such as alerts, reminders and
    notices. Replies to your commands and clicks, and error notices, still print.
  - **Window Sounds:** the open, close and click sounds of the addon's windows. Alert sounds keep their
    own settings.
  - **Window Scale** (70% to 150%) and **Lock Windows**.
  - **Reset Windows**, or `/kw reset`: every window you moved or resized goes back to the middle of
    the screen at its own size.
  - **Minimap Button**, off at first: click to open, right-click for the settings. It needs LibDBIcon,
    which Questie, BugSack and many other addons load.
- **A launcher for Titan Panel, ElvUI and other LibDataBroker displays**, whenever one of your addons
  loads LibDataBroker.
- **The hub takes columns.** Widen the /kw window and the cards sit side by side: two once two cards of
  its usual width fit, three after that.
- **TomTom.** With TomTom installed, putting the map pin on something also points TomTom's arrow there,
  with its name: Map Icons' townsfolk, Dungeon Entrances' doors, Boats And Zeppelins' docks, and
  Skill-Up Odds' trainers and recipe sellers.
- **Map Icons on square minimaps.** With an addon that squares the minimap (ElvUI, SexyMap and
  others), icons reach the corners, and an icon out of range waits on the square's edge.
- **Kill Value: Show On Creatures and Minimum Value (Silver).** Turn the creature line off and keep
  the herb, vein and pool values and the drop search, or leave out creatures worth less than a number
  of silver.
- **Rare Alert: Alert Sound and Minimum Value (Silver).** Pick Raid Warning, Ready Check, Map Ping,
  Alarm Clock or None, and stay quiet for a rare Kill Value prices under a number of silver. The mark
  button and key still work for it, and a rare with no estimate still alerts.
- **Other client languages.**
  - Camp Guide finds your class buffs by spell, so "does not stack with" works in any language, and
    names them in yours.
  - Sayge's Fortune notices his offer on a client that is not English.
  - Loot Browser shows item names in your language, and Skill-Up Odds the specialization's name.
  - Loot Browser's Upgrades reads the stats Forever's items give through equip effects from the game's
    data, not the English tooltip text. Four items it missed before count now.
  - Camp Guide and Kill Value note what the game says about camp objects, herbs and veins, so a later
    version can find them without their English names.
- **The addon list's description fits.** The bundle's description in the AddOns list was longer than
  the game shows. It is shorter now.

## 0.49.5

- **Map Icons: no profession, no profession icons.** With Only For My Professions on, a character with
  no profession sees no profession trainers, forges, anvils or moonwells until it learns one (riding
  trainers stay). Learning a profession puts its icons on the map at once.
- **Map Icons: Forges Only In Towns and Anvils Only In Towns.** Two new settings, on at first, also in
  the world map button's menu. A forge or anvil shows only in a capital or within 250 yards of an
  innkeeper or a mailbox, so the ones at camps, mines, dig sites and ruins stay off the map. That keeps
  51 of 78 forges and 90 of 156 anvils.

## 0.49.4

- **Kill Value counts what's inside containers.** A dropped container that opens without a key is
  worth its coin and contents when that beats selling it, and its line says "(contents)". Tanaris'
  pirates now count their Pirate's Footlocker by its Map Fragments, Captain's Key and coin; clams,
  Sacks of Gems and the oozes' bags count the same way. Lockboxes are still left out. An unbound
  Quest-class item like a Map Fragment now takes its auction price instead of counting as 0.

## 0.49.3

- **Data for game build 71427.** No game functions changed. Reagent Uses, Skill-Up Odds and Loot
  Browser's Crafting tab know six new level 300 recipes: Blessed Moonwell Water, Dark Iron Brazier,
  Wisplight Lantern, Moongazer's Lens, Drums of Glory and Shroud of Stars. Forever's own recipes take
  fewer Elemental Earth, Air and Water, Globes of Water and Black Pearls. Disenchant Value knows four
  more items that cannot be disenchanted.
- **ForeverDB's newer data.** Loot Browser's boss loot and faction rewards, and Skill-Up Odds' trainer
  fees, follow ForeverDB's latest export. The Watchers list the Gray Warden Saber Mount at Exalted, Forever
  Tier's pieces have their names, and Loot Browser's Upgrades tab is rebuilt on today's tables.

## 0.49.2

- **Map Icons: the world map button moved beside Questie's.** It sat on the map's quest log toggle in
  the bottom right corner. Now it stands in the top left column under the map pin button and Questie's
  buttons, round like theirs, and moves up when one of theirs is hidden. A right click plays only the
  menu's sound.

## 0.49.1

- **Map Icons: profession trainers no longer show twice beside Questie.** When Questie draws a
  profession's trainers (ticked in its Profession Trainers menu, or yours with its Known Professions),
  Map Icons leaves those trainers to it on the world map and the minimap, as it already did for every
  other kind Questie draws. Show Both With Questie still draws both.

## 0.49.0

- **Map Icons: a quick menu on the world map button.** A right click on the button in the world map's
  corner opens a menu, as Questie's does: a checkbox per townsfolk kind, the vendors and the dungeons
  and travel in their own submenus, Icons On The World Map and Only For My Professions. It stays open,
  and the map changes under it as you tick. More Options opens the grid, for continent maps, the
  minimap, size and opacity.
- **Map Icons: fewer icons at first, and smaller.** On at first: flight masters, innkeepers, mailboxes
  and meeting stones (Questie's four), and the trainers of your class and professions. Bankers,
  auctioneers and transmogrifiers now start off. Townsfolk icons are 12 instead of 16, dungeons and raids
  20 instead of 24, and boats 18 instead of 22. A switch or size you never changed takes the new
  default once; one you set yourself stays.
- **Map Icons: drink and moonwells.** Drink is its own row now (water, milk and juice), apart from
  food, and starts with the old Food And Drink row's switches. Moonwells, where tailors make Mooncloth,
  are a new row that shows to tailors with Only For My Professions.
- **Map Icons: icons that read on the map.** Item icons keep their dark border, as Questie's do, and
  weapon masters show crossed swords instead of the class trainer's book.
- **Map Icons: the world map button sits further in.** The map's frame no longer hides its bottom edge.

## 0.48.0

- **Map Icons: hide every icon from the world map button.** Like Questie's map button, a left click on
  Map Icons' button in the world map's corner hides or shows every Map Icons icon on the world map:
  townsfolk, vendors, dungeons, raids, boats and portals. A right click opens the grid. The minimap
  keeps its icons. The setting is Icons On The World Map.
- **Map Icons: only for your professions.** Only For My Professions is now on at first and sits in the
  grid above the townsfolk. Profession trainers show only for the professions you have, forges only
  to miners, and anvils only to blacksmiths and engineers, as Forever's recipes need them and as
  Questie does. Class trainers were already only your class's.
- **Map Icons: forges and anvils are separate rows.** Forges wear Smelting's icon and anvils a smith's
  hammer, and both come from Questie's lists, which add a few named otherwise. Anvils start with the
  old row's switches.
- **Map Icons: each trainer in its own icon.** A profession trainer shows its profession's icon from
  the game (a cooking trainer, Cooking's) and a class trainer your class's.

## 0.47.4

- **Map Icons: smooth on the minimap.** Minimap icons now follow you every frame as you walk, turn
  or zoom, as Questie's do, instead of stepping ten times a second. Each icon keeps its own pin
  from one moment to the next, so none blinks or swaps pictures.
- **Map Icons: Questie's icons.** Townsfolk and vendors use the pictures Questie draws for them:
  the game's minimap tracking icons for flight masters, innkeepers, bankers, auctioneers, mailboxes,
  trainers and the rest, the resurrection icon for spirit healers, and item icons for food, bags,
  potions and trade supplies. Weapon masters, barbers, forges, meeting stones and portal trainers
  keep theirs: Questie draws its own art for most of those, and its portal icon is missing on Forever.

## 0.47.3

- **Market Movers: bags and quivers have a price history.** They were left out with gear, so a
  Runecloth Bag had no graph and no place in the report. Bags, quivers and ammo pouches have no
  random suffix, so they are recorded now; the graph fills in from your next Auctionator scan. Weapons
  and armor are still left out.

## 0.47.2

- **Loot Browser: one school's spell damage counts only for its spells.** An item's "Increases damage
  done by Shadow spells" no longer counts as Spell Damage for a class that casts no Shadow (Shadoweave
  Mask for a Shaman). Spec weights give each school its worth from WoWSims (Elemental: Nature and some
  Fire), a Fire or Frost mage counts its own school, and with Spell Damage ticked the schools of your
  spec or class count. An item's tooltip says when its school does not count, and the Spell Damage
  row says which schools do.

## 0.47.1

- **Map Icons: mailboxes as Questie draws them.** QuestieDB lists 73 mailboxes from later versions
  of the game, which put 42 on Stormwind's map. Map Icons now draws only the mailboxes Questie
  does (its own list), so Stormwind shows 4, and `/kwmap go mailbox` finds only real ones.
- **Map Icons: no doubles beside Questie.** A townsfolk kind Questie's Townsfolk menu already
  draws on a map (the zone map, continent map or minimap, as Questie's own settings say) is left
  to Questie there. The grid dims those cells and says why. Turn on Show Both With Questie to draw
  both.

## 0.47.0

- **Loot Browser: spec weights in Upgrades.** A new Weights choice scores gear by what each stat is
  worth to your spec. From Your Talents reads which talent tree has your most points and uses that
  spec's weights, and follows your talents when you change them; or pick any spec of your class
  (Druid's Feral is Cat or Bear) to gear for it. Damage, healing and tank weights come from
  WoWSims for Forever, measured at level 60 on pre-raid gear: Fury rates hit, crit and Strength,
  Protection rates Stamina, a healer Healing. Each stat shows its weight, and a spec's tooltip
  lists its stats by worth, where its numbers come from and what Upgrades cannot count (haste,
  expertise). Weapon damage counts at the worth of the hand it goes in. WoWSims has no weights
  yet for Mages, Warlocks, Holy and Protection Paladins, and Restoration Druids and Shamans: those
  use the nearest specs' weights and say so.

## 0.46.0

- **Loot Browser: the enchants.** Crafting's Enchanting lists its 170 enchants, by the slot they
  go on (weapon, two-hand weapon, off-hand, shield, chest, cloak, bracer, gloves, boots,
  necklace), each with what it does beside its name and the skill it is learned at. Hover one for
  how its recipe is learned and what it uses: Enchant 2H Weapon - Spellblasting adds 65 Spell
  Power, its Formula costs 240 Merchant's Favor, and it uses 6 Purple Lotus, 1 Blood of Heroes, 24
  Illusion Dust and 3 Nexus Crystal. Shift-click links one in chat. Search finds them by name.
- **Loot Browser: Forever's class sets in Crafting.** 70 recipes were missing because Forever's
  client files lack the items they make (the server sends them): the Justice, Glory, Grovekeeper,
  Wildstalker's, Manaflare, Conviction, Grimstitch, Spiritcaller and Demonheart pieces, Demon
  Forged Breastplate and Smoking Heart of the Mountain. They are listed under their armor type and
  slot like the rest.
- **Loot Browser: Upgrades counts only real stats.** It read an item's "Equip:" lines by keyword,
  so a proc, a bonus to one spell, a pet's stat or an enemy's debuff counted as a stat of yours:
  Blade of Eternal Darkness scored +112 Spell Damage, Libram of Infusion +84 Critical Strike and
  Howling Hide +60 Attack Power. Now only the game's own stat wordings count. "Healing by up to 11
  and damage by up to 4" counts 4 Spell Damage, not 11; several schools' spell damage lines count
  once; ranged hit and ranged attack power count for hunters only; expertise, block damage and
  "in Haunted areas" lines count nothing; Bonus Armor counts as armor.

## 0.45.4

- **Dungeon Entrances: levels on hover.** A dungeon or raid pin now says its levels, "Dungeon,
  levels 15-24" or "Raid, level 60", the same levels Loot Browser shows. Scarlet Monastery, Dire
  Maul and Blackrock Spire list each wing's levels too, and `/kwe` names them in its lines.
- **Map Icons: a dungeon's levels on hover,** on the world map and the minimap, with each wing's
  for Scarlet Monastery, Dire Maul and Blackrock Spire.
- **Map Icons: the world map button's icon sits centered.** Its parchment sat toward the top left.
- **Map Icons: no doubled mailboxes.** QuestieDB lists some mailboxes twice, a few yards apart, so
  Stormwind showed pairs of icons on one spot. Mailboxes, forges, anvils and meeting stones of one
  kind within 5 yards of each other are now one icon: Stormwind's 48 are 42.

## 0.45.3

- **Loot Browser: health per 5 sec is not mana.** Upgrades read an item's "Restores 15 health per
  5 sec." as 15 Mana Per 5 Sec, worth 30 points with that stat picked, so pants like Unbridled
  Leggings ranked as an upgrade over better ones. Only a line that names mana counts as Mana Per 5
  Sec now; health back counts nothing.

## 0.45.2

- **Boats And Zeppelins: one round trip for the Southshore boat.** The Menethil and Auberdine pins
  said "about 5 or 8 min round trip" to each other, counting classic's direct boat as well. In
  Forever one boat sails the loop Auberdine, Menethil Harbor, Southshore and back, so every dock on
  it now says about 8 minutes, the time from leaving a dock to coming back to it.
- **Boats And Zeppelins: a boat with three stops reads as one trip.** Its pin lists the stops in
  the order the boat sails them from that dock, then "back to" where you are, with the round trip
  once, instead of a separate line per town that looked like two boats.

## 0.45.1

- **Map Icons: townsfolk titles in your language.** On a client in another language, a townsfolk
  tooltip could show its title in English, when Questie set QuestieDB's language after Map Icons
  had read it. Map Icons now reads the townsfolk again when that language changes.
- **Map Icons: QuestieDB's corrections count.** In English, NPC titles and object names come
  through QuestieDB's normal reads, its corrections included. Its raw data is read only in other
  languages, to recognize an English title, and is never shown.

## 0.45.0

- **Map Icons: new.** Icons on your world map and minimap for every dungeon and raid door, boat
  dock, zeppelin tower and portal, and with the QuestieDB addon the townsfolk and vendors: flight
  masters, innkeepers, bankers, auctioneers, mailboxes, transmogrifiers, repair, your class's
  trainers, profession and riding trainers, weapon masters, battlemasters, barbers, spirit healers,
  forges and anvils, meeting stones, stable masters (hunters) and portal trainers (mages), and
  vendors of food and drink, your class's reagents, poisons, arrows and shot, trade supplies, bags
  and potions. Without QuestieDB the dungeon, raid and travel icons still work.
- **Map Icons: one grid sets every kind.** `/kwmap`, or the button in the world map's corner,
  opens it: a row per kind with switches for zone maps, continent maps and the minimap, a size and
  an opacity. Flight masters, innkeepers, bankers, auctioneers, mailboxes and transmogrifiers start
  on for zone maps; the other townsfolk and the vendors start off. Only your faction's townsfolk
  and your class's trainers show.
- **Map Icons: find the nearest.** Hover a townsfolk icon for its name, title, zone and how far it
  is; click it for the game's map pin. `/kwmap bank` names the nearest banker and `/kwmap go
  mailbox` marks the nearest mailbox. On continent maps a town's townsfolk share one icon that
  lists who is there. The hub's search finds a kind or a name. Questie draws townsfolk too: where
  you see one twice, turn that kind off in either.
- **Map Icons: Dungeon Entrances and Boats And Zeppelins are part of it now.** They lose their own
  hub cards: their switches and settings are on Map Icons' page and in its grid, and they run while
  Map Icons is on. Your settings for them carry over. Their icons now show on the minimap too when
  a door or dock is near; the grid's Minimap column turns that off.
- **Dungeon Entrances: Forever's nine new dungeons have doors,** such as the City of Dalaran and
  Blackmaw Hold. The game's data has none, so they are placed from the OpenMap addon's map data
  (MIT License).
- **Dungeon Entrances: steps aside for KW Map Icons.** The single addon KW Dungeon Entrances
  switches itself off next to KW Map Icons, which holds it, and says so in chat.
- **Boats And Zeppelins: new settings.** Show On Zone Maps, Show Portals And The Tram (the portals
  and the Deeprun Tram's stops) and Pin Opacity.
- **Boats And Zeppelins: steps aside for KW Map Icons.** The single addon KW Boats And Zeppelins
  switches itself off next to KW Map Icons, which holds it, and says so in chat.

## 0.44.3

- **QuestieDB: asked for its data the new way.** Quest Trash, Kill Value's search and Skill-Up
  Odds' recipe sellers ask QuestieDB 1.1.12 and later for its data by name, as QuestieDB's
  maintainer asked. When QuestieDB changes, it can tell you this addon needs an update instead of
  breaking it. Nothing changes in game, and an older QuestieDB still works.

## 0.44.2

- **Every window: an Opacity slider.** The hub, Search, Characters, Loot Browser, Market Movers,
  Quest Trash and Setups windows each have one at the bottom. Drag it, or turn the mouse wheel over
  it, to let the world show through, down to 30%. Each window keeps its own, like its size and place.
- **Loot Browser: opacity moves into the window.** 0.44.1's Window Opacity setting is gone from the
  settings page; the slider in the window keeps it now, and what you set carries over.
- **Market Movers: an Opacity slider** at the bottom of its window, beside the settings button.
- **Quest Trash: an Opacity slider** at the bottom of its window, which is a little wider to fit it.
- **Setups: an Opacity slider** at the bottom of its window, beside New Setup.

## 0.44.1

- **Loot Browser: Window Opacity.** A slider at the bottom of the window, beside Both Factions,
  lets the world show through it, down to 30%, so you can keep browsing and still see what is
  walking up. Drag it or turn the mouse wheel over it. The same setting is in the addon's settings.

## 0.44.0

- **Loot Browser: where an item drops, on every item tooltip.** Your bags, chat links and the
  auction house now say where an item comes from: the dungeon and raid bosses, trash and zones that
  drop it, likeliest first, with the chance per kill, and for gear its quests, vendors, crafting and
  reputation sources. Three lines; hold Shift for up to twelve. Show Where Items Drop On Tooltips
  (on by default) turns them off.
- **Loot Browser: a wishlist.** Alt-click any item in the window to put it on your wishlist, and
  again to take it off; a star marks it in every list and on the bosses that drop it. The new Wishlist tab lists it under each
  dungeon or raid that drops it, with the chance, and under Elsewhere when no boss does. Each
  character keeps its own list, and the tab and the item's tooltip show your other tracked
  characters' wishes too.

## 0.43.0

- **Loot Browser (new, also as KW Loot Browser):** what every dungeon and raid boss in WoW Forever
  drops. `/kwloot` opens a window: dungeons and raids by level on the left, the chosen one's bosses
  in order, then its rares, its trash and its zone drops, and on the right what each drops, best
  first, with the chance per kill.
  - Chances are measured in Forever where ForeverDB.net's players recorded 10 or more looted kills
    (a green star); elsewhere they are Classic's, which Forever may have changed. An item Forever
    added to a classic boss says so.
  - Forever's nine new dungeons have their own lists. Raids Forever has not opened yet sit last,
    under Not Open Yet.
  - Hover an item for its tooltip, shift-click to link it, ctrl-click to try it on. A check mark
    shows an item you already have.
  - Tabs: Crafting (what each profession makes, and how each recipe is learned), Factions (what
    each reputation sells, by standing), PvP, Sets (where each piece comes from), World Drops, and
    Upgrades: pick a slot and a level range and it lists the items that beat what you wear, for the
    stats you choose or the ones it reads from your gear, with where each comes from.
  - The search box, and the hub's, finds an item, a boss or a dungeon by name. `/kwloot <name>`
    opens that dungeon, raid or boss.
  - With Dungeon Entrances on, right-click a dungeon to mark its door on your map.
  - Data from ForeverDB.net, Efficient Games (EG Link, CC BY 4.0), cmangos classic-db,
    AllTheThings and QuestieDB: README's License section.
- **All addons:** every zip now carries NOTICE.txt beside LICENSE.txt: where the data comes from and
  under which terms. The ForeverDB data files' notices point to it.

## 0.42.6

- **Quest Trash: items you are delivering.** A quest that asks you to carry an item somewhere
  ("Deliver Friz's Secret Stash to Tazzik in Steamwheedle Port") has no item objective, so a Forever
  quest QuestieDB does not know left the item at "No quest data - keep to be safe". Quest Trash now
  reads the quest's objectives text in your log too, and says the item is needed for that quest.

## 0.42.5

- **Windows open where you left them.** The hub, Search, Characters and Quest Trash windows now
  come back where you dragged them, after a reload too (Market Movers already did). Right-click the
  hub's or Search's resize grip for the normal size, in the middle of the screen.
- **Skill-Up Odds: Forever's trainer fees.** The fee a trainer asks came from classic's data and was
  a tenth low on most recipes (45c where Forever's trainers ask 50c), and far off on a few. It is
  now what players saw Forever's trainers ask, from ForeverDB.net.
- **Skill-Up Odds: Goblin Mortar** read as taught by any Engineering trainer; only Goblin Engineers
  can learn it. One trainer spell teaches it and The Mortar: Reloaded, and only the second was read.
- **Reagent Uses: the skill a recipe needs** no longer comes from a retired copy of its pattern.
  Guardian Cloak said 125 from an old pattern; it needs 160.

## 0.42.4

- **Skill-Up Odds: unknown recipes name who teaches them.** "Learn it from a trainer" read as any
  trainer of the profession, but about 200 recipes (the Artisan and Master trainers' and the
  specialization masters') are taught by six or fewer. The tooltip now says "Taught by:" with the
  nearest three, their title and place (Peter Galen, Master Dragonscale Leatherworker, Azshara), and
  a click puts the map pin on the nearest. A recipe that needs a specialization says so (Dragonscale
  Gauntlets: only Dragonscale Leatherworkers can learn it), says whether you have it, and if not
  names the quest, its level and its skill, so the skill shown is the one that quest asks (225), not
  the recipe's own (200). When only the other side's trainers teach a recipe, it says so. The Next
  Skill Point panel no longer lists a recipe that needs a specialization you lack, or that only the
  other side's trainers teach.
- **Skill-Up Odds: what learning a recipe costs.** An unknown recipe's tooltip now says "Learning it
  costs 40s at a vendor, 1g 20s at auction": the pattern's vendor price, the trainer's fee, and the
  auction price when Auctionator has one (marked old when stale). It is still not counted in a point's
  cost. Nothing is shown where none of these is known.

## 0.42.3

- **Skill-Up Odds: crafted gear counts at its auction price.** Armor, weapons and bags you craft
  were valued at the vendor price, since one listing can set the price of an item that does not
  stack. Now they count at their auction price after the 5% cut, like potions and bars, but never
  above the item's usual price when Market Movers knows it, so one high listing does not make a
  craft look cheap. The tooltip notes that gear sells slower. Value Gear At Auction Too is now on
  by default (turned on once); turn it off to count gear at the vendor price again.

## 0.42.2

- **Search: a cleaner list.** The faded magnifying glass no longer sits behind the results once
  something matches. In a single KW addon (Kill Value, Reagent Uses), the search box's hint and
  empty line name what that addon searches, instead of recipes and materials in every one.

## 0.42.1

- **Boats And Zeppelins: clearer clicks.** A pin under the cursor now lights up a little, since a
  click does something. Its tooltip names where a click goes, and for two destinations both:
  "Click: show Grom'gol.  Again: Undercity." The hint is grey like the other click hints and is
  left off in combat, when a click does nothing. Each time you close the map, clicks start again
  at a dock's first destination. A destination the game has not named yet is skipped instead of
  stopping the clicks.
- **Boats And Zeppelins: OpenMap.** Turning on Show On OpenMap's Map now says in chat to turn off
  OpenMap's own Boats and Zeppelins (or that OpenMap is not loaded). A right-click on its switch in
  OpenMap's menu opens these settings. During a fight OpenMap hides the game's map under its own,
  so these pins don't show on its map until the fight ends.

## 0.42.0

- **Boats And Zeppelins: click a pin to see where it goes.** A click on a dock opens the world map
  on the zone its boat or zeppelin goes to. A dock with two destinations, like Orgrimmar's
  zeppelin tower, shows each in turn, and its tooltip names the next. A portal's or the tram's pin
  opens the city it leads to. A right-click on a pin zooms out, as it does anywhere on the map.
  Clicks do nothing in combat.
- **Boats And Zeppelins: on OpenMap's map, if you prefer these.** OpenMap draws its own boats and
  zeppelins, so these pins still step aside on its map. The new setting Show On OpenMap's Map, also
  a switch in OpenMap's own menu, puts them there instead, across the whole map at once, with every
  stop and the round trips in the tooltip; a click glides OpenMap's map to the destination. Turn
  off Boats and Zeppelins in OpenMap's menu so they don't show twice.

## 0.41.1

- **Krool World Forever is now licensed GPL-3.0** (0.41.0 and earlier were MIT). Every zip, the
  bundle and each KW addon, now carries the license as LICENSE.txt. Nothing in game changes.

## 0.41.0

- **Least Valuable: one cheap listing no longer makes an item look worthless.** With Market Movers'
  record (the bundle), an auction listing under three quarters of an item's usual price is taken
  for bait, as Skill-Up Odds has done since 0.39.0: the item is valued at its usual price, so it is
  not marked least valuable for it, and its value reads "(low listing 75s, usually 1g 10s)" on the
  tooltip, in /kwl and on the Bags Full card. The single KW Least Valuable addon has no Market
  Movers record and is unchanged.
- **Market Movers: few-listed bargains.** A bargain with fewer than 5 listed shows "1 listed" (or
  2, 3, 4) in its Listed column, and its tooltip says a bargain that thin may be gone before you
  buy a stack. The price shown is still the lowest listing.
- **Kill Value: your own loot in the drop search.** The search now adds the drops you have looted
  to the classic data, so creatures and items Forever added are found once you have looted them.
  Rows from your loot say "seen by you: 3 of 40 kills", and an item's chance from a creature you
  have killed is the same blended number its tooltip shows. Creature names the classic data and
  QuestieDB lack come from the creature's tooltip, recorded from now on; until you see one again
  it shows as "Creature <id>".

## 0.40.0

- **Dungeon Entrances: a pin at every dungeon and raid door.** A new feature, and a new single
  addon, KW Dungeon Entrances. Forever's world map shows no dungeon entrances. This puts a pin at
  the door of each of the 19 dungeons and 4 raids Forever's dungeon finder lists, read from the
  game's own data. Hover a pin for the name, dungeon or raid, and the zone; Blackrock Mountain's
  four doors share one pin. Dungeons and raids each have their own switches for zone maps and
  continent maps, an icon size and an opacity. `/kwe` names the dungeons of your zone or the
  nearest door, `/kwe go <name>` puts the game's map pin on a door, and `/kwe all` lists every one.
  Forever's new dungeons have no door in the game's data yet, so they have no pin. With the
  OpenMap addon's map showing, these pins step aside: OpenMap draws its own entrances.
- **Boats And Zeppelins: steps aside for OpenMap.** OpenMap's stitched map draws its own boats and
  zeppelins, and a pin of ours showed only for the zone under its view. While OpenMap's map shows,
  these pins hide; on the game's own map they are back.

## 0.39.0

- **Skill-Up Odds: priced on what the grind's materials cost.** "Few listed" is gone: on a busy
  server the trap is one cheap listing well under the usual price, not a thin market. Materials
  are now priced for the crafts of your next 10 points. At the auction house, a new Check Prices
  button under the Next Skill Point panel (or `/kwu check`) searches the panel's materials, one at a
  time, and prices each at the cheapest listings that cover those crafts: one bar at 75s among
  hundreds at 1g 10s barely moves the price of 40. Your own searches in the Buy tab count too, for
  12 hours. Without a search, with Market Movers on, a price under three quarters of the usual one
  is taken for bait: priced at the usual and marked "low listing". Fewer listed than the grind
  needs is marked "not enough listed". Craft Profit on recipe tooltips prices 10 crafts' worth the
  same way. Check Prices only searches; it never buys. The single KW Skill-Up Odds, which has no
  Market Movers, no longer offers the Auction Prices setting it could not use.
- **Kill Value: where items drop.** The search box (the hub's, or `/fkv search`) now finds items
  and creatures from Kill Value's drop data. An item's page lists the creatures that drop it, best
  chance first, with level, zone and elite, rare or boss, and with QuestieDB the chests and
  containers that hold it and the vendors that sell it. A creature's page is its loot, best chance
  first, like a boss page; a zone or dungeon lists its bosses, rare elites and rares. Classic drop
  data: Forever may differ, and the pages say so. Without QuestieDB it finds items only, and says
  what is missing.
- **Least Valuable: Never Mark Crafting Materials works in the single addon.** KW Least Valuable
  carries no Reagent Uses, so the option did nothing there. It now keeps every item the game calls
  a crafting material; the bundle still keeps only what a recipe your character knows uses.
- **The CurseForge pages say what each addon works with.** Each page with another addon behind a
  feature names it, required or optional, and what you get without it. KW Kill Value now lists
  QuestieDB as optional, for the drop search.

## 0.38.0

- **Skill-Up Odds: few listed, and current or usual prices.** Costs still use today's lowest
  auction price, but a material with fewer than 5 listed, or fewer than one craft needs, is marked
  "few listed" on its panel row, and the tooltip names it with its usual price: a cheap price a
  couple of listings hold up may be gone after the first buy. A new Usual prices box under the
  Next Skill Point panel (setting Auction Prices, or `/kwu prices`) ranks by each material's usual
  price instead, the median of up to a week of scans, so one cheap or costly listing no longer
  reorders the panel; Craft Profit on recipe tooltips follows it. Both read Market Movers' scan
  record, so they need Market Movers on (in the bundle) and, for usual prices, a scan before today.

## 0.37.0

- **Reagent Uses: search any recipe or material.** Type part of a name in the search box at the
  top of the Krool World hub (or `/ru search`, `/kw search`): every profession is searched, not
  just the one you have open. Click a result for its page: the profession and skill that make it,
  where the recipe is learned, its yellow and grey levels, who of your characters knows it, and its
  reagents with how many of each and which profession makes them. Click a reagent to go on to its
  own page (Inlaid Mithril Cylinder to Mithril Bar to Smelt Mithril); Back returns. Each page also
  lists what uses the item, as the tooltip does. Shift-click a result to link it in chat. The
  single KW Reagent Uses opens its own search window.
- **The hub: search and resize.** The same box finds features by name: click one to open it, as
  its card does. Drag the hub's bottom-right corner to make it bigger or smaller; the cards widen
  with it, and it keeps the size. Right-click the corner to go back to the normal size.
- **Skill-Up Odds: a recipe only the other side can buy is no longer suggested.** With Show
  Recipes You Don't Know on and QuestieDB installed, the Next Skill Point panel leaves out a recipe
  that only the other side's vendors sell, unless a trainer, a drop or a quest also teaches it. A
  Night Elf leatherworker is no longer offered Raptor Hide Harness, whose pattern only Tunkk, a
  Horde vendor, sells.

## 0.36.1

- **Market Movers: the price history graph no longer covers the auction house tabs.** It docks
  under the row of tabs (Buy, Sell, Auctions and Auctionator's) instead of right under the window,
  so they stay clickable. A graph you dragged somewhere stays there; `/kwm reset` puts it back.

## 0.36.0

- **Skill-Up Odds: who sells a recipe you have not learned.** With QuestieDB installed, an unknown
  recipe in the Next Skill Point panel names the vendors of your side that sell its recipe,
  nearest first, with their zone and distance. Its row reads "vendor, Darnassus", and a click puts
  a map pin on the nearest. Forever's new patterns, which the data could only call "a recipe
  item", are covered too: Pattern: Forceful Heavy Armor Kit is sold by Saenorion in Darnassus. When
  only the other side's vendors sell it, it says so: Raptor Hide Harness's pattern is sold only by
  Tunkk, a Horde vendor in Arathi Highlands. Without QuestieDB the panel shows what it did before.

## 0.35.2

- **Skill-Up Odds: a click on a recipe in the Next Skill Point panel selects it.** The panel used
  to ask the game to open the recipe, and the game often put that off, so the window stayed on the
  recipe it showed before. Now the click selects the recipe's row in the list itself, opening its
  categories and scrolling to it, as your own click on the row would.
- **Skill-Up Odds: a recipe you have not learned says how to learn it when clicked.** Forever's
  recipe list never shows unlearned recipes and has no filter to show them, so the old advice to
  tick Unlearned could not be followed.

## 0.35.1

- **Market Movers: no empty price history window.** Looking at an item Market Movers has no
  recorded day for (gear, or an item no scan has seen yet) no longer opens the Price History
  window with a message. Nothing shows, and the previous item's graph goes away.

## 0.35.0

- **Market Movers: a price history graph.** When you look at one item in the auction house, to buy
  it or to sell it, a small window beside the house draws its lowest price on each day of Market
  Movers' record (up to two weeks), over a line at its usual price. Hover a point for that day's
  price, scans and units listed. It goes away when you search for something else or leave the
  auction house. Drag it and it stays where you put it; `/kwm reset` puts it back. Gear is not
  recorded, so it has no graph. Turn it off with Price History On The Auction House.
- **Skill-Up Odds: craft profit on recipe tooltips.** A recipe's tooltip (Plans, Patterns,
  Formulas and the like) now shows Craft Profit under Auctionator's Vendor and Auction lines: what
  the item it makes sells for, at auction after the 5% cut or to a vendor, less its materials. A
  line under it gives both numbers. Enchants make no item and get no line. Turn it off with Show
  Craft Profit On Recipe Tooltips.

## 0.34.3

- **Skill-Up Odds: clicks on the Next Skill Point panel no longer get lost.** The panel updated
  after every craft, bag change, auction scan and item load by hiding its rows for a moment, and
  a click that landed then did nothing. The rows now update in place.

## 0.34.2

- **Skill-Up Odds: clicking a recipe in the Next Skill Point panel now always opens it.** It
  missed for a recipe under a category that was collapsed when you last closed the crafting
  window. That category now opens to show it. When your search or a filter hides the recipe, a
  message says which, instead of nothing happening.
- **Least Valuable and Quest Reward Value: disenchanting counts only if you can disenchant.** An
  item that doesn't bind used to count its disenchant value on every character, as if each one
  were an enchanter. Now a character without Enchanting goes by the vendor and auction prices.
  An unscanned green (no auction price) is then left unmarked, as before.

## 0.34.1

- **Reagent Uses: where Forever's new recipes are learned.** The dyes, Sulfuric Acid, Sandpaper, Smelt
  Azerothium, Smelt Heavy Thorium, the healing potions First Aid makes, Simple Poultice, Woolen
  Tourniquet and the Discolored Healing Potions now say who teaches them (trainers, or Apothecary
  Renferrel for the Discolored Healing Potions) and from what skill.
  Skill-Up Odds uses this for recipes you don't know.
- **Reagent Uses: game update 71309.** SAF-T Tabs and SAF-T Copper Bomb now use Linen Cloth
  where they used a Linen Cloak. Skywall Souffle and Pincer Bites no longer use Simple Flour, and
  Skywall Souffle takes one Small Egg instead of two.
- All game data checked against build 71309: recipes and their skill levels, trainers, boats and
  zeppelins, lockboxes, food buffs, disenchanting and herb and ore skills. Nothing else changed.

## 0.34.0

- **Skill-Up Odds: recipes you don't know.** Tick **Show recipes you don't know** under the Next
  Skill Point panel (or in its settings, or type `/kwu unknown`) to rank the recipes you could
  learn at your skill alongside the ones you know, by the same odds and gold a point. They are easy
  to tell apart: a grey icon, a blue name, and "not known: trainer" (or vendor, drop, quest) under
  it. The tooltip says where to learn one and from what skill. What learning it costs is not
  counted. Recipes that need more skill than you have stay hidden. With the crafting window's own
  Unlearned filter on, those recipes get odds in its list too. Untick the box to hide them again.

## 0.33.0

- **Kill Value: skinning for creatures the old tables lack.** Riverglades' Cinderscale dragonkin,
  like other creatures Forever added, showed no skinning value though you can skin them. Now:
  - **A guess from its kind.** A dragonkin, wolf, cat, bear, boar, raptor or other kind of beast
    that nearly always skinned in 1.12 gets a skinning value from that kind's creatures at its
    level, marked `skinning (guess)`. Spiders, crabs, carrion birds and owls get none: they
    almost never skinned.
  - **What you skin.** Kill Value now learns what each creature skins into (herbs and ore too),
    and the line says `skinning (4 corpses)`. Forever's own leathers (Fel and Pristine) count as
    skinning.
  - A creature you have never looted but can skin gets a line that says `no loot seen yet`, with
    its skinning value.
- **Kill Value: drop rates corrected from your own loot.** Shared loot tables run off on Forever:
  from 6,368 looted corpses, green world drops came 2 to 4.7 times as often as the old tables
  say, white world gear a fifth to a third as often, world recipes and bags almost never, and
  1.12's ore drops on miners and kobolds not at all. Kill Value now works out a factor for each
  shared table and each creature drop from your creatures with 10 or more kills. It applies them
  to every creature that shares them, including ones you have never killed. The factors are
  worked out again at every login.

## 0.32.0

- **Least Valuable: a Use button on the Bags Full card.** When the item the card shows is a
  potion, elixir, flask or scroll you can use, a Use button sits at the end of the "Or use it"
  line. One click uses one, on you (a scroll buffs you, not your target), the same as a
  right-click in your bags. Out of combat only: the game locks addon buttons in a fight, so Use
  greys out until it ends, and the line says to right-click it in your bags instead. New option
  Use Button On The Card (on); off, the card only says it.

## 0.31.4

- **Least Valuable: "Or use it" on the Bags Full card.** When the item the card offers to
  delete is a potion, elixir, flask or scroll you can use, the card says so: right-click it in
  your bags and the slot frees up as well, without throwing its worth away. For a stack it says
  how many uses that takes. Food is left out: the stray apples are the ones to delete.

## 0.31.3

- **Least Valuable: buff food is kept, plain food is fair game.** Food that gives a buff when you
  eat it (Well Fed and the like: Spiced Wolf Meat, Westfall Stew, Crab Cake) is never marked and
  never offered on the Bags Full card, so the coin goes to the stray apples, ham and mutton chops
  instead. Buff food you loot with full bags counts as worth taking. New option Never Mark Buff
  Food (on). Anything else you want kept, Never Mark it on the card or `/kwl ignore` it.

## 0.31.2

- **Least Valuable: food and potions can be marked again.** Never Mark Consumables is now off by
  default, so food like Goldenbark Apples counts like any other item, in the bag mark and the
  Bags Full card. Since 0.30.2 it was on for everyone and hid every potion, food, scroll and
  bandage. Items you told it to ignore stay ignored, and the option is still there for anyone
  who wants every consumable left out.

## 0.31.1

- **Boats And Zeppelins: round trips.** Each destination in a pin's tooltip now says how long
  the round trip takes, to the nearest minute: about 6 min from Ratchet to Booty Bay and back.
  Where two boats go to one place, it gives both (about 5 or 8 min from Menethil to Auberdine).
  It is worked out from the route's length at the classic boats' speed; on the eight classic
  routes that matches the classic game's own timings, and on Forever's five new routes it is an
  estimate.

## 0.31.0

- **One-Button Fishing: a Pole Key, such as Space Bar.** A new setting, Pole Key, picks a key
  that casts and reels in only while a fishing pole is in your main hand: Space Bar, the middle
  mouse button, or mouse button 4 or 5. Without a pole the key keeps its usual job, so Space
  still jumps. It also keeps its job in combat and while you are mounted, swimming or in a
  vehicle, and a fight gives it back at once, even if you swap weapons mid-fight. It reels in and
  waits for the loot window like the Key Bindings key, which still works alongside it. Off by
  default.

## 0.30.7

- **Bags Full: soul bags and mining bags.** The reagent bag slot can also hold a warlock's soul
  bag or a mining bag, and 0.30.6 treated whatever sat there as a reagent bag. With a soul bag it
  could say to move cloth into it, or offer a soul shard to delete for loot that could never go
  in the freed slot. The card now goes by the bag itself. A mining bag gets the same help as the
  reagent bag: "move Copper Ore into your Apprentice's Mining Pack". So does a herb, skinning,
  enchanting or soul bag in any slot, and the card names the bag.
- **Bags Full: a reagent bag in a normal bag slot** no longer counts as room for any loot.
- The card is 12 pixels taller, for a bag name in the line above the verdict.

## 0.30.6

- **Least Valuable looks in the reagent bag.** The cheapest thing you carry can be marked there now,
  as anywhere else in your bags.
- **Bags Full: room through the reagent bag.** When your bags are full and the reagent bag has room
  while a crafting reagent sits in a normal bag, the card says to move it there: no delete needed.
  When the reagent bag is full too, its items show up as things to delete only when that makes
  room, and the card says which reagent to move into the freed slot (or that the loot goes there,
  when the loot is a reagent).

## 0.30.5

- **Quest Reward Value marks the best reward with a gold coin.** It used Least Valuable's copper
  coin, so the same icon meant "worth the most" on a quest reward and "worth the least" in your
  bags. Gold now marks the most and copper the least.

## 0.30.4

- **Least Valuable: crafting materials can be marked again.** 0.30.2 stopped marking any material a
  recipe you know uses, with no way to turn it off. That hid Linen Cloth, Copper Ore and dozens more
  for good, even for recipes that no longer give skill. It is now the option Never Mark Crafting
  Materials, off by default. Your ignore list still keeps the ones you want.
- **Market Movers keeps two weeks of prices again.** 0.30.2 trimmed it to eight days to shrink the
  saved file, which deleted history you had collected.
- **Skill-Up Odds: older crafts recounted once more.** The 0.30.2 recount looked only two crafts
  either side for a point read late, so long runs kept some orange crafts at 0. It now looks
  across the whole run.

## 0.30.3

- **Kill Value: rare drops count again.** 0.30.2 stopped counting a drop the classic data expects
  once you had gone many kills without it. It misjudged drops that come in stacks, and loot a party
  member took, so it is gone. A drop you never see fades out as your own kills outweigh the classic
  data, as before.

## 0.30.2

- **Skill-Up Odds: each craft gets its own point.** Crafting several at once, the next craft often
  started before the server reported the last one's point, so the point was counted one craft
  late (a 0, then a 2) or lost. A craft is now counted when its point arrives or the next craft
  finishes. Your saved counts are rebuilt once from the craft log, so orange reads 100% again
  instead of "83% measured".
- **Skill-Up Odds: truer odds on green recipes.** Measured crafts sit on the straight line for
  yellow recipes but run about 20% above it on green ones. The odds now fall from 100% at yellow to
  8% on the last point before grey, still tuned by your own crafts, so a deep-green recipe's point
  no longer looks up to twice as dear.
- **Setups: Undo no longer touches your account keybindings.** An apply saves keys only to the
  character's own set. Undo puts a character that started on the account set back on it, instead
  of overwriting the keys of every character on that set. The "Applied Keybindings Are Per
  Character" option is gone: an apply never writes the account set now.
- **Setups: a second apply keeps your real Undo point.** The first apply of a login keeps its undo
  point, and a later one (like the button after a new character's automatic apply, now "Apply
  Again") only adds what it lacks. Undo no longer puts back Edit Mode's account-wide settings,
  which no apply changes. Krool World Settings starts unticked, since it changes every character.
  The Undo question says how old the undo point is, changes made just before combat are saved when
  it ends, and an apply where every part failed no longer says "Applied".
- **Quest Trash: an item your quest log still needs is never told "Can be deleted".** It now reads
  your own quest log, so an item a Forever-only quest asks for stays Keep even when QuestieDB has
  no link for it. An item only race- or class-locked quests use reads an orange "No use to you"
  instead of red.
- **Least Valuable: it stops marking what you keep.** Flint and Tinder, Simple Wood, and any
  material a recipe your character knows uses are never marked. New option Never Mark Consumables
  (on): potions, food, scrolls and bandages stay out of the mark and the Bags Full card.
- **Kill Value: estimates follow your own kills.** Coin for creatures you have not killed is scaled
  by level band from the ones you have (low levels read too high before, level 20 and up too low).
  A drop the classic data expects but you never saw in 10 or more kills (Copper Ore on some Deadmines
  creatures) stops counting. The School of Fish pool no longer shows 20 Peacebloom.
- **One-Button Fishing: the key no longer sticks after a loading screen.** If a loading screen
  swallowed the end of a cast, the key goes back to casting. A /reload with the line out keeps the
  key reeling, and settings left from last session are put back after combat.
- **Reagent Uses: a login hiccup no longer wipes known recipes.** A profession that fails to read
  once only loses its skill number; its recipes go only if it stays missing for 10 seconds.
- **Sayge's Fortune: a /reload no longer slows the countdown.** The reload's time now counts, as it
  does on the server. Question pages, the "Your fortune is cast" page and repeated talks no longer
  count as offers.
- **Market Movers: a smaller saved file.** It keeps eight days of prices instead of fourteen;
  nothing read further back.
- **Boats And Zeppelins: lighter refreshes.** When the game cannot name a dock's zone, the list is
  built once and only the unnamed docks are asked again.
- Damaged saved data no longer stops the addon loading, and `/kw` and the minimap button can no
  longer show a Lua error. The character list also updates a level when the game reports a change.

## 0.30.1

- **Skill-Up Odds: Forever's own trainers.** The next-rank list now has the 34 teachers Forever
  added: Dalaran in Alterac Mountains (Expert Alchemy, Blacksmithing, Enchanting and Tailoring),
  Riverglades, Zephras Isle, Mount Hyjal (Artisan Engineering) and Felwood's Master Mycologist
  Shurome (Artisan Alchemy, both sides), among others. Where every trainer stands was checked
  against Forever's data. When you open a profession trainer who teaches a rank the addon did not
  know about, it adds them for all your characters.
- Skill-Up Odds: an error in a recipe's odds tooltip now shows in `/kw errors` instead of being
  dropped.

## 0.30.0

- **Skill-Up Odds: where to learn the next rank (new).** At your skill cap the Next Skill Point
  panel names the rank to learn next and lists who teaches it, nearest first, with the town and the
  distance. Expert Cooking, First Aid and Fishing come from a book, so it lists the vendors; their
  Artisan ranks come from a quest, so it lists the quest giver. Only NPCs your side can use. Click
  one to put a pin on your map. A capped recipe's tooltip names the nearest one too. The trainers
  come from the classic world, so one Forever moved may be off.

## 0.29.0

- **Food Reminder: a gentle nudge to eat (new).** After a kill that gives you experience, when you
  have no food buff, a small card fades in with a soft chime and names the best buff food in your
  bags. Only kill experience counts, never quest or exploration experience. It waits for combat to
  end and reminds at most once every 15 minutes (5 to 60 in its settings). In Forever most cooked
  food and fish make you Well Fed, and it knows them all from the game's own data. Hover the card
  to keep it, click it to hide it, shift-drag it to move it. It never eats for you. Inside
  dungeons the game hides your buffs, so it stays quiet there. Also its own addon, KW Food
  Reminder. `/kwfood`

## 0.28.5

- **Skill-Up Odds: no blocked-action error in combat.** Opening a profession in combat could raise
  "KroolWorldForever tried to call the protected function SetPropagateMouseClicks". The chance at
  each recipe's edge now takes hover only, and a click still selects the recipe.
- **Smoother looting after opening /kw.** Once the hub had been opened, every bag change made each
  card work out its line again with the hub closed: a full bag scan for Least Valuable and every
  auction price for Market Movers. Cards now update only while the hub is on screen.
- **Market Movers: lighter after a scan.** An auction search no longer reads the whole last scan
  (up to about 28,000 listings) before deciding it is not a scan.
- **Quest Trash: keys on your keyring are checked.** A key whose quests are done now shows in the
  list and on the hub card, not only when you hover it.
- **Quest Trash and Quest Reward Value: account-bound items are not "tradable".** They read as bound,
  like soulbound items, and are never valued at auction.
- **Sayge's Fortune: the reminder starts when you turn it on.** Turning on "Tell Me When The Wait Is
  Over" in the middle of a wait set nothing until your next loading screen.
- **Setups: the Addon List is never changed without a character.** In the first moment of a login
  the game may not have named the character yet. The Addon List part is then skipped with "apply
  again in a moment", and never written for every character at once.

## 0.28.4

- **Quest Trash: a quest key that opens nothing is no longer kept forever.** A key read "Keep"
  after its quests were done because it might still open a lock. Quest Trash now reads Forever's
  own lock data: a key that opens a door or chest in Forever still reads Keep, and says so. One that
  opens nothing, like the Small Brass Key, the Shackle Key or the Fenris Isle Key, now reads "No
  quest needs this anymore". It is still never told to delete.
- **Quest Trash: Children's Week quests count as seasonal.** QuestieDB files them outside the
  holiday categories, so Jaina's Autograph and Cairne's Hoofprint could read "Can be deleted" after
  the quests were done, and an Orphan Whistle "No quest needs this anymore". They now read "Keep - a
  repeatable/seasonal quest wants this", like every other holiday's items. The two Darkmoon Faire flyer quests get the same
  treatment.

## 0.28.3

- **Least Valuable: class reagents are never marked.** Forever moved Flash Powder, the candles,
  runes, powders, seeds and poison reagents to another item class, so a rogue's Flash Powder was
  nearly always the slot marked, and the Bags Full card offered to delete it. They are left out
  again, with Blinding Powder.
- **Quest Trash: crafting materials are never trash.** Fine Thread told every Horde character "No
  use to you" because its one quest is Alliance only, and Dig Rat read "Can be deleted" although it
  is what Dig Rat Stew is made of. A crafting material whose quests are over or not yours now reads
  "Keep - a crafting material".
- **Kill Value: no value on totems or players' summons.** Totems, an enemy warlock's Infernal and a
  Battle Chicken showed a kill value but drop nothing. A friendly corpse has no line either.
- **Kill Value: Incendicite and Indurium veins have no line.** Their ore is a quest item on
  Forever, so they read "0c".
- **Reagent Uses: five recipes no one can learn are gone.** Goblin Radio, Gnomish Ham Radio, Goblin
  "Boom" Box, Mobile Alarm and Explosive Arrow were listed on Mithril Bar and seven other materials.

## 0.28.2

- **Disenchant Value: no value on gear that cannot be disenchanted.** Over 750 items showed a
  disenchant value although the game marks them as unable to be disenchanted, most of them
  Forever's new rewards such as Theramore Signet, Militant's Band and Seal of the Expedition.
  Tabards, shirts and cosmetic gear lost the line too. Least Valuable and Quest Reward Value no
  longer count a disenchant for them either.

## 0.28.1

- **Disenchant Value: recipes no longer show a value.** A recipe at a vendor, at the auction house
  or in a chat link showed the disenchant value of the gear it makes. Recipes cannot be
  disenchanted, so they get no line now.

## 0.28.0

- **Skill-Up Odds: a craft that sells for more than it costs now shows.** The Next Skill Point
  panel priced reagents from Auctionator but valued what you make at its vendor price, unless you
  had found the option Value The Result At Auction. That option is now on by default. A recipe
  like Swim Speed Potion, whose potion sells at auction for more than its herbs cost, shows its
  gain in green and ranks ahead of every recipe that costs gold.
  - This update turns the option on once for everyone. Turn it off in the options if you vendor
    what you craft, and it stays off.
- **Skill-Up Odds: gear still counts at its vendor price.** An auction price counts only for a
  result that stacks (potions, bars, bolts). One listing sets the price of a piece of armor, a
  weapon or a bag, so those count at auction only with the new option Value Gear At Auction Too.
  The tooltip says what the auction lists it for.
- **Skill-Up Odds: the tooltip says how old the result's auction price is**, and the side tab's
  tooltip says how results are valued.
- **Skill-Up Odds: a result the game had not loaded yet** counted for nothing until something else
  refreshed the panel. It is priced as soon as the item loads.

## 0.27.0

- **Quest Trash: only quest items are told to delete.** The window listed every item no quest
  needs under Can Delete, trade goods included, while the tooltip said to sell them. Trade goods
  and soulbound items now have their own group, No Quest Needs It, and the hub card and the
  banner count quest items only.
- **Quest Trash: no "sell or AH it" on an item you cannot sell.** A soulbound item no quest needs
  now says what a vendor pays for it, or that it has no vendor value.
- **Quest Trash: a key reads Keep.** A key whose quests are over is never told to sell or delete:
  it may still open a lock.
- **Quest Trash: what a quest asks of you.** A quest not done yet shows its level, the level it
  opens at when you are below it, and a profession or reputation it needs that you do not have.
  So you can tell a quest you skipped long ago from one still ahead.
- **Quest Trash: a line in chat after a turn-in**, naming the items in your bags no quest needs
  anymore. Option Tell Me After A Turn-In, on by default.
- **Boats And Zeppelins: towns, not only zones.** A pin says To Booty Bay, Stranglethorn Vale.
  The town is the flight master's beside the dock, in your language when the game names it.
  Docks with no flight master near (Tanaris' coast, Riverglades, Zephras Isle) show their zone.
- **Boats And Zeppelins: whose town it is.** (Horde) or (Alliance) follows a town that belongs to
  one side, in red when it is not yours. It comes from the flight masters there. It does not say
  who may ride.
- **Boats And Zeppelins: how long the boat waits** at the dock: one minute everywhere in the
  game's data. It still cannot tell when the next one arrives.
- **Boats And Zeppelins: the nearest dock.** `/kwb` names it, with the distance, when your zone
  has none. `/kwb <place>` lists what goes to a place, nearest first. `/kwb go` puts the game's
  map pin on the nearest dock, and `/kwb go <place>` on the nearest that goes there.
- **Boats And Zeppelins: the Deeprun Tram, and the portal between Rut'theran Village and
  Darnassus**, have pins on zone maps. Their places are from Forever's own data; where they lead
  is classic's.

## 0.26.0

- **Quest Reward Value: works in the quest log.** Select a quest in the log, or in the map's quest
  view, and the coin marks the reward choice worth the most, with Best value or Worth on each
  choice's tooltip, the same as at the quest giver. You can see the best reward before you hand
  the quest in. Asked for in a comment on the addon's page.
- It still only marks. Nothing is marked for a single choice, a tie, or rewards worth nothing.

## 0.25.0

- **Boats And Zeppelins: Dalaran's portal to Stormwind.** High Order Skyborne get a portal pin in
  the Sky Enclave on the Alterac Mountains map, with To Stormwind City in its tooltip, and
  `/kwb` lists it there. Other races do not see it: guides say only Skyborne can use it, and the
  enclave is the High Order's. Continent maps and the world map leave it off, so it does not
  cover the airship stop beside it. No game table holds a portal's place, so this one was read
  in the game at the portal: tell Krool about another portal and where it stands.

## 0.24.1

- **Recipe data follows game build 71139 (Nov 25).** Reagent Uses and Skill-Up Odds now know the
  new Leatherworking recipe, Centaur Hoofwarmers. Reagent Uses also shows that Orcish War
  Leggings can be learned from a recipe item at Blacksmithing 205, not only from the quest.
- Kill Value's node skills and the boat and zeppelin stops were checked against the same build:
  nothing changed.

## 0.24.0

- **Kill Value: herbs, mining veins and fishing pools show what they are worth.** Hover one and
  its tooltip gets Herb value, Vein value or Pool value: everything it yields at vendor or
  Auctionator prices, with the top items listed. A vein counts all its mines (about 3) and a pool
  all its catches, and the label says how many. When your Herbalism or Mining is too low, or you
  do not have it, a line says what it needs. `/fkv node <name>` prints the breakdown. A new
  option, Show On Herbs, Veins And Pools (on), turns it off.
- **Where the numbers come from:** Vanilla node loot, as for creatures, and the skill each node
  needs from this game's own data. Nodes are not learned from your loot yet.

- **Least Valuable: the Bags Full card keeps off your open bags.** When its place would cover a
  bag, it goes beside them, and it moves when you open your bags under it. Drag it and it stays
  where you put it until it closes. Opening your bags now puts the coin on the card's item at
  once.
- **Least Valuable: a Delete button on the Bags Full card.** It deletes the item the card shows,
  to make room, and only when you click it. It asks first; a new option, Confirm Before
  Deleting, turns the question off, and a rare or better item always asks. A deleted item
  cannot be brought back. Another new option, Delete Button On The Card, takes the button away.
- **Least Valuable: nothing is ever deleted by itself.** The delete happens only on your own
  click, one item per click. It reads the slot again first, and leaves it alone when the item
  changed, is locked, or your cursor already holds something.

## 0.22.2

- **Disenchant Value: steps aside when Auctionator shows its own Disenchant line.** Auctionator 348
  and later can show one on Forever (an option in its Tooltips settings). When its line is on the
  tooltip, this addon adds nothing. A new option, Hide When Auctionator Shows Its Own, turns that
  off if you want both.
- **Setups: a new character's automatic setup creates character macros only.** An account-wide
  macro you deleted on purpose no longer comes back when a new character starts from an older
  setup. The report says how many were left out; applying the setup yourself still adds them.

## 0.22.1

- **Setups: a new character's automatic setup always saves keybindings for that character only.**
  With Per-Character Keybindings off, it could save them for the whole account.
- **Setups: the Addon List part waits for the character.** If the game has not given the addon
  your character yet, the part is skipped and says so; it can no longer change the addon list for
  every character.
- **Rare Alert: a line break in a rare's name cannot add a line to the mark macro.**
- **Skill-Up Odds: recipe data checked against game build 70959** (Nov 17). Nothing changed.
- **Reagent Uses: recipe data checked against game build 70959.** Nothing changed.
- **Boats And Zeppelins: route data checked against game build 70959.** Nothing changed.

## 0.22.0

- **Boats And Zeppelins: new feature.** A pin on the world map at every boat dock and zeppelin
  tower. Hover it for where the boat or zeppelin goes. The routes are read from Forever's own
  data, so the new ones, such as Stormwind to Darkshore, are there with the classic ones.
- **Boats And Zeppelins: zone maps always show their docks.** Continent maps and the world map
  show them too (Show On Continent Maps, on by default). Two boats or zeppelins that leave from
  one place share a pin, which lists both destinations.
- **Boats And Zeppelins: `/kwb` lists the boats and zeppelins of your zone,** `/kwb all` every
  dock. A Pin Size setting, 12 to 36.
- **Boats And Zeppelins: it shows every route in the game's data.** It cannot tell when the next
  boat arrives, or whether a route is running yet.

## 0.21.0

- **Market Movers: new feature.** After Auctionator finishes a full scan of the auction house, a
  window beside it shows what is priced unusually, in four tabs: Materials and Other (rising and
  falling against the usual price), Bargains (listed under what a vendor pays, or far under the
  usual price) and My Bags (what you carry, the best to sell first). Gear is left out. Needs
  Auctionator.
- **Market Movers: "usual" is the middle price of up to a week of your own scans.** It keeps its
  own daily record, so the first comparison comes the day after your first scan.
- **Market Movers: each row has a small trend line,** the usual price, the price now, the change
  and the units listed. Hover for the days behind it. Click to search the item in Auctionator,
  shift-click to link it.
- **Market Movers: the window opens once per auction house visit,** only when something moved or
  there is a bargain, and closes with the auction house. A small button on the auction house
  opens it too. `/kwm`, `/kwm bargains`, `/kwm bags`, `/kwm print`.
- **Market Movers: it never buys, bids, posts or cancels anything.**

## 0.20.0

- **Setups: another class's spells stay off your bars.** Applying a shaman's setup to a paladin or a
  rogue put Stormstrike on their bars: Forever lets an addon pick up any spell, known or not. A
  spell is now placed only when the character knows it, as the Action Bars tooltip always said; the
  rest are listed as not available. A Stormstrike already there stays until you drag it off.
- **Setups: chat text size is copied,** per chat window, as a new part, Chat Text Size. The game
  keeps it per character, so new characters started at the default size. A setup saved before
  this version gets the part the next time it is saved (auto snapshots refresh at each login).
- **Disenchant Value: no more "Best: ..." line,** and no icon on the Disenchant label. The value
  and the item's own Auctionator and vendor lines already show which pays most. The Say What Pays
  Best option is gone with it.
- **Setups: no reload when nothing changed.** Applying a setup whose Edit Mode layout was already
  the active one reloaded the UI anyway. It now says the layout is already active.
- **Setups: a part with no undo point is not applied.** If saving the undo point for a part fails,
  that part is skipped and reported, and the error is in the log.
- **Setups: Undo puts back every spell that was on your bars,** including one the new known-spell
  check would turn away.
- **Setups: a chat text size change refreshes the auto snapshot.** The window title in KW Setups
  reads KW Setups.
- **Rare Alert: a rare seen in combat says "after combat".** The button and the key cannot be
  pointed at a new rare until combat ends, and the chat line now says so. The Chat Message
  tooltip mentions the value line.
- **Rare Alert: the key binding path is right in KW Rare Alert.** The tooltip and `/kwr` sent
  you to Key Bindings > AddOns > Krool World; a KW addon's heading is its own name.
- **One-Button Fishing: the key binding path is right in KW One-Button Fishing,** as above.
- **Reagent Uses: `/ru` help names the right command** for track, untrack and forget in KW
  Reagent Uses.
- **Quest Trash: clearer text when QuestieDB is missing.** The CurseForge app installs it with
  Questie; installed by hand, it is its own download.

## 0.19.1

- **Skill-Up Odds: the Next Skill Point tab has its own icon,** a plus, so it no longer looks like
  a second Blacksmithing tab in the crafting window's column of profession tabs.

## 0.19.0

Reagent Uses joins the bundle, a character list you can trim, and every feature as its own addon.

- **Reagent Uses joins the bundle.** Hold Ctrl over a crafting material and its tooltip lists every
  recipe that uses it, grouped by profession, yours first. Recipes are colored by your skill, with
  how many of the material each takes, how many more recipes use what it makes, and who knows it or
  where it is learned. Settings: the key (Ctrl, Alt, Shift or always), the hint line, other
  characters, hiding grey recipes, how many to list. `/ru`. It was a separate addon; it now also
  ships as KW Reagent Uses, which updates the old one in place.
- **Characters.** One list of your characters for the whole addon (`/kw chars`, or the hub's
  Characters button). Everyone is included by default. Untick a bank or mule alt to leave it out of
  Reagent Uses, Sayge's Fortune and the Setups character list; nothing is deleted, and ticking it
  brings it back. `/kw untrack`, `/kw track`, `/kw forget <name>`.
- **Setups: untracked characters.** No automatic snapshot for an untracked character, and its old
  snapshots are hidden from the Characters list until it is tracked again.
- **Sayge's Fortune: untracked characters** are left out of `/sayge`'s other characters. Realm
  names with spaces now match across features.
- **Every feature as its own addon.** Each feature also ships alone as "KW <feature>" (KW Quest
  Trash, KW Kill Value, ...), attached to the GitHub release and on CurseForge. Next to the bundle
  a single one switches itself off and says so in chat.

## 0.18.0

More quest items Quest Trash can call deletable, and fixes from a review of every feature against
build 70938.

- **Quest Trash: quests closed for good count as done.** An item for a quest you can never take now
  reads Can be deleted, and its quest line says why:
  - you are over the quest's level cap;
  - it was offered only until another quest was done, and that one is;
  - a quest it needs is closed to you, followed up to six steps back.
  A quest that is only locked to another race or class does not close the quests after it. Grey
  quests you skipped still count as wanted.
- **Quest Trash: items that start a quest.** The game marks which quest a bag item starts. Quest
  Trash now uses that when QuestieDB has no entry for the item. A quest QuestieDB does not have now
  reads "No quest data" instead of "not done yet", and breadcrumbs no longer say "closed by an
  alternate version".
- **Setups no longer rolls back account-wide settings.** Interface settings saved for the whole
  account, Edit Mode's own checkboxes and (on a new character) this addon's settings are shared by
  every character already. Applying an older setup used to put them back to how they were when it
  was saved. Now only per-character settings are applied. Undo still reverses an older version's
  apply.
- **Setups: other fixes.**
  - A setup from another class leaves stance, stealth and form bars alone instead of clearing them.
  - The automatic apply on a new character also needs 0 gold, so an old level 1 bank alt gets the
    picker instead.
  - A character on its own keybinding set saves applied keys there, and Undo puts them back there.
  - A setting the game refuses is reported as refused, not changed.
  - The addon list is changed for this character only, even with a same-named character on
    another realm.
  - Fishing's temporary settings are never saved into a snapshot.
- **One-Button Fishing fixes.**
  - A quick double right-click on a bag or vendor item no longer leaves your right button set to
    cast Fishing on the next right-click.
  - After a catch, the key keeps reeling until the loot window closes, so pressing it over the
    loot does not cast a new line.
  - The soft-interact settings come back after a reload, crash or logout in combat with the line
    out.
  - The key acts on the press, so its release never recasts. The highest Fishing rank you know is
    cast.
- **Skill-Up Odds: recipe data for build 70938.** 26 recipes changed. Coarse Grinding Stone now goes
  grey at 90, and most camp objects and the Journeyman and Expert campfires go grey at the skill
  they turn yellow.
- **Least Valuable: the Bags Full card names only items in your general bags.** An item in a herb,
  enchanting or soul bag frees no slot your loot can use.
- **Quest Reward Value hooks the call the quest window really makes** when it lays out rewards.
  Before, the coin relied on event order to find the buttons. It also skips the quest log's map
  view.
- **Kill Value: drops Forever added get their real rate.** An item missing from a creature's classic
  loot table no longer shrinks toward zero once you have looted a few of that creature.
- **Disenchant-based values for low blues say "(unconfirmed)"** in Least Valuable and Quest Reward
  Value: those disenchant tables are still a guess.
- **Rare Alert: a rare still on screen keeps its button**, even through a fight longer than a
  minute.
- Several reads now check that the game is not hiding a value before testing it, as the rest of the
  bundle does.

## 0.17.0

Two new features and a bags-full card, after a look at what Forever players like in other addons.

- **New: One-Button Fishing.**
  - Bind one key under Key Bindings > AddOns > Krool World. It casts your line; while the line is
    out, the same key reels in the bite.
  - With a fishing pole in your main hand, a double right-click does the same. It doesn't work
    while you are moving, mounted, swimming, stealthed or in combat. Option: Double Right-Click To
    Fish.
  - Every cast and reel is your own key press or click. The addon only points the key at the cast
    or at the bobber, and only out of combat.
  - While the line is out it turns on the soft-interact settings that find the bobber, then puts
    them back. If you change one of them yourself in the meantime, your value stays.
  - `/kwfish` shows your key and whether a pole is equipped.
- **New: Quest Reward Value.** When a quest asks you to pick a reward, a coin marks the one worth
  the most: its stack at the best of vendor price, auction price and disenchant value. Each
  reward's tooltip shows its value and how it was priced.
  - A reward that binds on pickup counts no auction price.
  - Only items count; a currency choice is left out.
  - A tie, or rewards still loading, shows no coin.
  - It never picks the reward for you.
- **Least Valuable: Bags Full card.** When your bags are full and you try to loot, a card opens
  beside the loot window.
  - It names your least valuable item, priced the same way as the bag coin, and the best item in
    the loot.
  - It says whether the loot is "Worth making room" or "Not worth picking up". Quest items and loot
    with no known price always count as worth taking.
  - Browse the next cheapest items with < and >. Never Mark adds one to the ignore list.
  - It never deletes, picks up or loots anything. Option: Bags Full Card.

## 0.16.4

Fixes from a review of the whole project.

- **Sayge's Fortune no longer counts time logged out when it was switched off.** A session spent
  with the feature off from login to logout counted the whole time away as played, so the next
  fortune could show as ready hours early.
- **Setups leaves equipment set and flyout buttons alone.** Undo cannot put those back, so Apply
  no longer replaces or clears a bar slot that holds one. The report counts the slots it left.
- **Setups: a refused Undo says so.** With something on the cursor, or in combat, the message was
  "Undo finished". It now says "Nothing undone".
- **Setups no longer gets stuck on "still loading".** Switching it off in the first seconds after
  login and on again later left Apply refusing until a reload.
- **Skill-Up Odds shows a craft that pays as a gain.** When the result sells for more than its
  reagents, the row said something like "99s 70c a craft". It now says "+30c a craft" in green.
- **Rare Alert takes its button down after a fight.** Switching Rare Alert off in combat could
  leave the faded button on screen, still pointed at the old rare.
- **`/kwr test` says "a minute"**, which is how long the test button stays, and in combat it only
  asks you to leave combat instead of showing the button afterwards.
- **A feature window that fails to open no longer raises a Lua error** from `/kw <feature>` or the
  settings page's Open button. It is reported and logged like every other error.
- **Item tooltips check for hidden values first** in Least Valuable, Disenchant Value and Quest
  Trash, before any other test of the item id.
- **The `/kw` hub scrolls when it has more features than the screen fits**, instead of growing
  past the screen. Nothing changes at today's nine features on a default-size screen.

## 0.16.3

- **Disenchant Value uses Forever's changes to classic items.** Forever kept the item ids but
  changed some items. Some dungeon greens are blue now, such as Cloak of Blight, and some item
  levels moved.
  - A classic item now uses its 1.12 table only when Forever still shows it with that table's
    quality.
  - The 27 items whose quality or item level Forever's game data changed go by their Forever values.
  - Blue items of item level 20 or below say "(unconfirmed on Forever)". Forever added new
    disenchant results for them, and nobody has measured what they give yet.
- **Disenchant Value records what your disenchants actually give.** Each disenchant is kept with
  the item and the materials that came out. `/kwd seen` lists them and flags anything the tables
  don't list, so the tables get checked against the game as you play. It only reads the loot
  window.
- **Skill-Up Odds checked against build 70888:** no recipe skill levels changed.

## 0.16.2

Fixes from a review of 0.16.0 and 0.16.1.

- **Sayge's Fortune:**
  - Time played with the feature turned off now counts toward Sayge's wait. It is saved at logout
    either way, and counted from the login even if you turn the feature on later.
  - A fortune first seen partway through its time says "first seen" instead of a guessed start
    time.
  - An older record whose fortune is still on keeps its history; the fortune's time left corrects
    the count.
  - An older record where Sayge offered after turning you away now reads ready.
  - `/sayge` lists another character from an earlier faire if its wait isn't used up, since the
    wait stands still while that character is logged out.
- **Least Valuable:**
  - The reagent bag is never counted.
  - An open hub card updates when your bags change.
  - Only the item still loading starts a rescan when its info arrives, not every item the game
    loads.

## 0.16.1

- **Least Valuable: a copper coin instead of the glow.** The slot worth the least now has a small
  copper coin in its top-right corner, still, in Blizzard's own coin art. The breathing glow was
  hard to see. The top-right corner is free: Blizzard puts the junk coin and the upgrade arrow
  top-left and the stack count bottom-right. `/kwl` says so if your bags are open but the coin
  found no button for the slot.
- **Sayge's Fortune counts his wait only while you are logged in.** On Forever both the fortune and
  Sayge's hidden 4-hour wait stop while you are logged out. Your visits showed it: a fortune taken
  at 1:35 AM outlasted a night logged out, and Sayge still refused 12 hours later, about 3h 20m of
  play in.
  - The wait now counts time online on each character, saved at logout. Other characters' waits
    stand still. While the fortune is on you, its own time left sets the wait exactly.
  - It reads "Next fortune after 1h 30m more online (2:40 PM if you stay on)".
  - A fortune still on you after a night away is no longer taken for a new one.
  - His "Here is your fortune" page is no longer counted as a refusal.
  - Each talk with Sayge now records the count, to check it.

## 0.16.0

- **New feature: Least Valuable.** A soft gold glow on the bag slot worth the least, so you know
  what to sell or drop first.
  - A slot is worth its whole stack at the best of its vendor price, auction price and disenchant
    value (the last two after the 5% cut). A bound item's disenchant counts only if you can
    disenchant it yourself.
  - It never marks quest items, keys, ammunition, class reagents, profession tools (pick, knife,
    hammer, enchanting rods, fishing poles), unopened clams and lockboxes, equipment-set gear,
    items worth nothing like the Hearthstone, or a green with no auction price yet.
    `/kwl ignore` skips anything else you keep.
  - Its tooltip says what it is worth and at which price. `/kwl` lists the five cheapest slots and
    what was not counted. The hub card names the item.
  - Works in combined and separate bags. It only marks: nothing is sold or moved.

## 0.15.0

- **Errors are logged, and printed once.** The addon catches its own errors so they never reach the
  game, which also kept them out of BugSack. Each one is now saved with its stack and a count.
  `/kw errors` lists them (`/kw errors clear` empties the list), and the chat line shows once per
  session instead of on every repeat, as it did in the Deadmines.
- Tooltip lines, hub card lines, Kill Value's loot learning, the Skill-Up panel and Rare Alert's
  button used to drop an error without a word. They log it now: tooltips and the hub quietly,
  the others with one chat line.

## 0.14.1

- **Sayge's Fortune:** no more "error in UNIT_AURA" lines inside dungeons. The game hides buff details
  from addons in instances, and the feature tested one of those hidden values on every buff change.
  It now leaves buffs alone while they are hidden, and catches up when you leave: a fortune lost in
  there is reported then.
- **Camp Guide:** the same care. It no longer tries to read your buffs while the game hides them.

## 0.14.0

- **New feature: Sayge's Fortune.** When Sayge at the Darkmoon Faire can give you your next
  fortune.
  - Sayge makes you wait 4 hours from your last fortune, and dying does not end the wait, though
    the fortune itself is lost. The game hides that wait from you and from addons, so this notes
    when you got each fortune, on every character, and counts from there.
  - The time shows on the hub card, on Sayge's tooltip and on the fortune buff's tooltip.
  - Die with the buff and a chat line says when you can get the next one. Another says when the
    wait is over, if you are logged in.
  - `/sayge` lists this character and your others for this faire.
  - It records what Sayge says each time you talk to him, to check the 4 hours against real visits.
    The 4 hours come from the game's data and are not yet confirmed on Forever.

## 0.13.2

- **Hub:** the On/Off checkboxes line up in one column on every card, whether or not the card has
  an Open button.

## 0.13.1

- **Disenchant Value: old auction prices are marked.**
  - When the item's own auction price is more than 3 days old, the Best line says so: "Best: sell
    it at auction (price seen 6 days ago)". The old price still counts; you decide.
  - When a main material's price is more than 3 days old, the value says "(old prices)".
  - Shift dates old materials, `/kwd` shows when each material was last seen, and the hub card
    counts the old ones.
- **Kill Value:**
  - New prices show as soon as an Auctionator scan finishes. Before, they waited until you closed
    the auction house.
  - When a tenth or more of a kill value comes from auction prices more than 3 days old, the total
    says "old prices", the drop lines show "(AH, seen 5 days ago)", and `/fkv` says how much.

## 0.13.0

- **Skill-Up Odds: steadier odds.**
  - Every yellow and green recipe now has a chance from its first craft. No more ?%.
  - The chance is the common straight line, 100% at yellow down to 0% at grey, tuned by your own
    crafts on every character. If your crafts gave 6% more points than the line expected, every
    chance is 6% higher (never above 100%). Your crafts so far fit the line: 67 points where it
    expected 63.
  - It changes a little with each skill point instead of jumping between ten separately measured
    ranges. Before, one skill point could double a recipe's gold a point.
  - Hover a chance for the line at your skill, how your crafts move it, and how that part of the
    range has gone for you. `/kwu` sets each range against the line.
- **Next Skill Point panel: no more reshuffling.** Two recipes only swap places when one's point is
  more than 10% cheaper. Opening the panel or switching profession starts from a fresh ranking.
- **Auctionator:**
  - The panel re-prices as soon as an Auctionator scan finishes.
  - Each auction price in the tooltip shows its age ("auction, today"). Prices more than 3 days old
    are flagged in the tooltip and on the panel ("old prices"). A vendor price you have seen beats
    an old auction price, and an old price is never used for what the result sells for.

## 0.12.2

- **Skill-Up Odds:** the Next Skill Point panel is just its title and the recipe rows, and it is as
  tall as the rows it lists, so there is no empty space.
  - The skill heading is gone (the crafting window already shows it). So are the explainer and the
    price footer: each row's tooltip shows prices, and hovering the side tab shows the explainer
    and how many ranges are measured.
  - "Odds ready" notes now appear just under the panel.

## 0.12.1

- **Skill-Up Odds:**
  - The Next Skill Point panel no longer covers the profession tabs down the right edge of the
    crafting window: it docks past them.
  - The panel's button is now a tab at the bottom of that column, in the same style as the
    profession tabs. Click it to hide or show the panel. Its old spot was on top of the
    Professions tab.

## 0.12.0

- **Polish everywhere.**
  - **Windows:** they fade and grow in when they open, with Blizzard's own open, close, click and
    checkbox sounds.
  - **Done messages:** a short note rises in at the bottom of a window and fades: "Applied",
    "Saved", "Rechecked: 3 to delete", "Rare Alert off".
  - **Rows and cards:** they use Blizzard's list highlights, and icons sink a little when pressed.
- **Hub:**
  - Cards arrive one after another. Each has a hover highlight and a green bar down its edge while
    the feature is on.
  - Flipping a switch flashes the card's status line.
  - Right-click a card for its settings.
- **Quest Trash window:**
  - Group headers carry an icon (red X, check mark, magnifying glass) and a divider.
  - Rows are striped, and each reason takes its group's color.
  - An empty list shows a picture.
- **Setups window:**
  - A note confirms apply, undo, save, rename, update, delete and the new-character star.
  - Result icons pop in, and the Reload Now bar glows while a reload is waiting.
- **Rare Alert:**
  - The rare or rare-elite badge Blizzard's nameplates use shows beside the name, in the tooltip
    and in the chat alert.
  - A gold ring breathes behind the skull, and the skull pops in when the button appears.
  - Only colors and art change: the button never moves, so combat is unaffected.
- **Item icons** on Kill Value drop lines, Disenchant Value materials, Rare Alert's drop list and
  Skill-Up Odds' reagents. Chat lines start with the addon's icon.
- **Skill-Up Odds:**
  - The Next Skill Point panel animates in, and its rows arrive one after another.
  - The cheapest point is highlighted, and the row of the recipe you just crafted flashes.
  - A note says when a range has enough crafts to show its odds.

## 0.11.0

- **Skill-Up Odds** (new): the real chance a craft gives a skill point, and the cheapest way to your
  next one. The game shows only three skill-up arrows, and the chance behind them is rolled on
  Blizzard's servers and was never published, so Skill-Up Odds measures it: every craft on every
  character of your account records your skill before it and the points it gave, pooled by where
  your skill sat between the recipe's yellow and grey (ten ranges). Each recipe in the crafting
  window shows the measured chance beside its arrow once its range has ten crafts (?% until then);
  hover it for the crafts behind it, the likely span, the yellow, green and grey skills, and what a
  craft and a point cost. Orange shows 100% and grey 0%, the game's rule, measured as well.
- **Next Skill Point panel**, docked beside the crafting window: your learned recipes ranked by the
  gold a point costs on average (a craft's reagents at the cheaper of their auction and vendor
  price, minus what the result sells for, divided by the points a craft gives). Click a row to
  select the recipe. Vendor prices are learned from the merchants you visit. `/kwu` lists the
  measured odds range by range; `/kwu status` says where the numbers come from.
- Recipe thresholds come from Forever's own recipe data (build 1.60.1.70862, 2,544 recipes).

## 0.10.1

- **Rare Alert: the mark button goes when its work is done.** It used to stay two minutes after
  the last sighting, even after the kill. Now it hides once the rare carries your marker (the key
  still retargets it), and goes when the rare dies: seen when its nameplate leaves, on its corpse
  under your target or mouse, or when combat ends. In a fight it fades and hides once combat ends
  (the game locks it in combat). Otherwise it goes a minute after you last saw the rare.
- **Rare Alert: right-click hides the button** for that spawn; it stays quiet even if you see the
  rare again. Shift-right-click now ignores the rare for good (right-click did before).
- **Rare Alert: one alert per spawn.** Seeing the same rare again no longer replays the sound and
  message every 5 minutes; a new spawn still alerts.

- **Camp Guide** (new): what a campfire gives you. Hover a camp object (the chair, the lodestone
  and the rest) for its buff at your level, and whether a class buff you already have covers it:
  "Does not stack with your Blessing of Might". Objects from skill 140 and 300 show the buff they
  keep and what else they do. Hover the campfire for its slot count, how sitting works (a minute,
  crafting counts, objects placed later need another sit) and the objects you have hovered around
  it. The Camp Benefits buff names any bonus in it that one of your class buffs overlaps. `/kwc`
  lists all ten camp buffs at your level. Lines show only while you have Campfire Nearby, so an
  inn's chair is left alone. The game cannot list a fire's objects for an addon: the campfire
  lists the ones you hover.

## 0.9.0

- **Disenchant Value** (new): weapon and armor tooltips (green and up) show what the item is worth
  disenchanted, at Auctionator's prices for its dust, essences and shards, and a Best line:
  disenchant it, sell it at auction, or sell it to a vendor, after the 5% auction cut. Hold Shift
  for each material's chance and price. Bound items skip the auction compare and get the Best line
  only if you can disenchant. The tables are the 1.12 ones: exact for classic items, by quality,
  weapon or armor and item level for Forever's new items. Auctionator's own disenchant line does
  not cover classic-level items on Forever (it loads its retail tables). `/kwd` lists the material
  prices, so you can see which still need an auction scan.

## 0.8.0

- **Rare Alert: turn enemy nameplates on in one click.** Rares are noticed as soon as their
  nameplate shows, but Forever starts with enemy nameplates off (and a 45 yard range), so only
  rares you mouse over or target were found. While they are off, the hub card says so and shows a
  Plates On button; the settings page has Turn On Enemy Nameplates, and `/kwr nameplates` does
  the same. It turns them on and asks for the longest range; chat says the range you got. A
  one-time tip at login points to it.
- **Rare Alert: what a rare is worth.** The alert's chat line is followed by its kill value and
  best drops from Kill Value ("worth about 1g 20s: ..."), and the skull button's tooltip lists the
  kill value and top drops with their chance.
- Hub: a feature without its own window can show one fix-it button on its card.

## 0.7.0

- **`/kw` opens the new Krool World hub** (so does the minimap addon button): one card per feature
  with its icon, what it is doing right now (items you can delete, creatures learned, your
  setups, the last rare), an On switch, and the way in: Open for features with a window, and a
  gear for settings. `/kw settings` opens the settings; `/kwf` still works.
- **Rare Alert** (new): a sound, a screen message and a chat line when a rare enemy is near (from
  its nameplate, your mouseover or your target), once per rare every 5 minutes. A skull button and
  a key (Key Bindings > AddOns > Krool World) target it and mark it with one press; the game lets
  only a click or key press set a marker, so it never marks by itself. Right-click the button to
  ignore a rare; Sewer Beast in the Stormwind canals is ignored out of the box. `/kwr test` shows
  the button to place it (shift-drag). Options for the sound, screen message, chat line, button
  and which marker.
- **Quest Trash window.** `/fqt` opens a window instead of printing to chat: your bag items (and
  bank items while it is open) in Can Delete, Keep and Still Checking, with stack totals and why.
  Hover a row for the item's tooltip and its quests. `/fqt print` keeps the chat list.

## 0.6.1

- **Quest Trash: no stale verdicts after turning it off and on.** While off it does not see
  quests accepted or turned in, and turning it back on kept the verdicts from before, so an item
  from a quest finished in the meantime could still read "keep". Turning it on now rechecks.

## 0.6.0

- **Kill Value: skinning is no longer learned as loot.** Skinning a corpse that had nothing to
  loot opened the skinning window first, and its leather was recorded as that creature's drops,
  which inflated beast values. A window with no coins and only gathering yields (skinning,
  herbalism, mining) is now skipped when you know that profession. A one-time cleanup removes
  the leather already learned and says so at login.
- **Kill Value: your skinning counts in the total.** If you know Skinning (or Herbalism or Mining,
  for creatures gathered that way) with enough skill for the creature, its skinning value is
  added to the total and listed under it. Too low a skill shows "skinning, needs N". New option
  Add My Skinning To The Total (on). Show Skinning Value now covers creatures you cannot skin.
- `/fkv status` shows your gathering skills.
- `/fkv` commands change settings through the settings panel, so the panel stays in sync, and
  `/fkv detail` stops at 10 like the slider.

## 0.5.0

- **Setups: redesigned window.** A card at the top shows the setup, an arrow, and the character it
  goes onto. The list has class icons and levels, grouped into Saved Setups and Characters, with a
  star on the setup used for new characters. Each part has its own icon and row, and the whole row
  is clickable. After an apply the rows show a check, a warning or an X with that part's result;
  hover a row for the details. Click a setup's name to rename it; Update and Delete are icons. Help
  text moved into tooltips.
- **Setups: fixed the blocked reload after a new character's automatic apply.** The game allows a
  UI reload only from a click, so the reload after the automatic apply was blocked with an error,
  and the Edit Mode layout and addon list never finished. Now the window opens on the result with a
  Reload Now button.
- **Setups: automatic apply only on brand-new characters** (level 1, no experience). Before, any
  character the addon had not seen yet counted as new, so an existing character logging in for the
  first time after you marked a default got it applied. Those characters get the picker instead.
- Setups: asks for a reload only when Edit Mode or the addon list actually changed.
- Setups: snapshots filter the game's CVar list once per session instead of on every snapshot.
- `/kws undo` says when a reload is needed.
- API allowlist rebuilt for the live build, 1.60.1.70790 (lint clean).

## 0.4.1

- Removed legacy repeatable-quest ids not in cmangos; doc cleanup.

## 0.4.0

- **Setups: new characters get the default automatically.** With a setup marked Use For New
  Characters, a brand-new character applies it a few seconds after its first login and reloads; no
  picker (option, on by default; off brings the picker back).
- **Setups: reloads by itself** after an apply that needs it (Edit Mode, addon list) and prints the
  report again after the reload (option, on by default).
- **Setups: which action bars are switched on** (Action Bars 2-8) is now part of the Action Bars part.
- **Setups: Edit Mode's own checkboxes** (show target and focus, cast bar, party frames, pet frame,
  grid, snap...) are now part of the Edit Mode part. The window names the built-in layout (Modern or
  Classic).
- Setups' own options are no longer copied by the Krool World Settings part: an old setup could
  switch auto reload or the picker off.

## 0.3.0

- **Setups: Krool World Settings part.** A setup now also holds every bundle feature's Enabled switch
  and settings (Kill Value, Quest Trash, Setups), and applying it restores them. New settings any
  feature adds are included automatically. Learned data such as Kill Value's loot counts is not.
  The settings are account-wide today, so this part works as a backup and restore.
- Core: `root.SetOption` changes a setting the way the settings panel does, so the panel and the
  feature stay in sync.

## 0.2.3

Setups review fixes:

- A name that comes back as a different character (deleted and remade, or a stress-test name reused
  at launch) no longer overwrites the earlier character's snapshot: it is kept as a named setup
  "(earlier character)", and the new character gets the picker. Characters are told apart by GUID.
- Opening the window now refreshes the character's snapshot (a declaration-order bug skipped it).
- Undo can restore bars that were empty; a setup with no keybindings no longer clears yours.
- Interface settings skip game state (tutorial and "seen" flags, collapsed lists, tracked quests,
  "last selected" values): 84 Forever CVars excluded, real preferences kept.
- Edit Mode: refuses while Edit Mode is open, and checks the layout name is valid.
- Apply waits until the character has finished loading. The full report is also printed to chat.
- Closing the new-character picker, or logging in during combat, asks again next login.
- Long setup names no longer wrap in the list.

## 0.2.2

- **Setups:** applying an Edit Mode layout the character already has (for example re-applying its own
  setup) switches to that layout instead of adding a numbered copy.

## 0.2.1

- **Setups fix:** the auto snapshot no longer refreshes at logout. The client has already emptied the
  action bars and reset Edit Mode by then, so 0.2.0 saved empty bars and the built-in layout over
  the real setup. It now refreshes after login, when the window opens, and shortly after you change
  bars, keybindings, macros, Edit Mode or settings.
- An auto refresh that reads empty bars keeps the previously saved bars.
- Applying a setup with no saved bar slots now leaves your bars alone instead of clearing them.

## 0.2.0

- **Setups** (new): save a character's action bars, keybindings, macros, Edit Mode layout,
  interface settings and addon list, and apply them to another character from a window (`/kws`).
  Auto snapshot of every character, a picker on a new character's first login, a default setup for
  new characters, and one-level undo. Refuses in combat; reports anything it could not restore.
- `/kwf <feature>` opens a feature's own window when it has one; its settings page gets an Open button.
- Stress test (2026-10-21): the bundle loads on Forever with no Lua errors; Kill Value reads NPC ids
  and records loot correctly.

## 0.1.0

First bundle build, not yet released or run in the live game.

- **Krool World Forever** bundle: one addon with a settings page per feature, each with an Enabled
  switch. `/kwf` opens settings, `/kwf list` shows features, `/kwf <feature> on|off` toggles one.
- **Quest Trash**: keep/delete verdicts on quest item tooltips, `/fqt` bag and bank scan. Uses
  QuestieDB data and the client's own completed-quest flags.
- **Kill Value**: expected gold per kill on creature tooltips from a 1.12 loot baseline, blended with
  drop rates learned from your own looting. Vendor and Auctionator prices.
