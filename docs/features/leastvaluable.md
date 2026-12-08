# Least Valuable

A copper coin on the corner of the bag slot worth the least, so you know what to sell or drop first when your
bags fill up. The mark is advice only: nothing is sold, moved, used or deleted by itself. The two
actions are the Bags Full card's Delete button (0.23.0) and Use button (0.32.0), each on the
player's own click (below).

```
[copper coin in the slot's top-right corner]
Least valuable in your bags                       30c
10 x 3c at a vendor
```

## What a slot is worth

- **The whole stack:** the item's best price times the stack size. Ten 3c fangs (30c) are worth
  more than one 5c scale, so the scale is marked.
- **Best price:** the highest of the vendor price, the item's own auction price (by link, so
  suffixes and item levels are told apart) and its disenchant value, with the 5% auction cut taken
  off the last two. This is Disenchant Value's `ns.Best`; it now also returns the copper.
- **A lone low listing is not believed** (owner, 2026-12-08, as Skill-Up Odds 0.39.0): Auctionator's
  price is its single lowest listing, and one bait listing could make a valuable item look like the
  least valuable thing carried (the card has a Delete button). With Market Movers' record
  (`root.PriceInfo`), a price under `root.LOW_LISTING` (0.75) x the usual price is valued at the
  usual price instead, and the tooltip, `/kwl` and the Bags Full card add "(low listing 75s,
  usually 1g 10s)". Without Market Movers (KW Least Valuable) nothing changes.
- **Bound items** have no auction price.
- **Disenchant value counts only when you can disenchant** (`C_SpellBook.ContainsAnyDisenchantSpell`),
  bound or not. Until 0.34.2 an unbound item's counted on every character; the owner (2026-12-05):
  "i wouldnt assume the bs is an enchanter". So on a character without Enchanting, an unbound green
  with no auction price is left out (Unpriced, below) instead of priced at its disenchant.
- **Low blues** (item level 20 or less): Forever's disenchant results for them are unmeasured. When
  the disenchant value is the one used, the detail text adds "(unconfirmed)".
- **Each slot on its own:** of two part stacks of one item, the smaller is the cheaper slot.
- **Ties:** the first slot in bag order (backpack slot 1 first).
- **Old prices** still count. The tooltip dates them ("price seen 5 days ago").
- **Bags only:** the backpack and the equipped bags (0 to `NUM_TOTAL_EQUIPPED_BAG_SLOTS`), never
  the bank. The reagent bag (bag 5, `ContainerFrame_IsReagentBag` in Mainline `ContainerFrame.lua`)
  counts too since 0.30.6 (owner, 2026-12-02: the cheapest thing you carry can sit there). From
  0.16 to 0.30.5 it was skipped as "kept for crafting", a code review's call, not the owner's.
  Never Mark Crafting Materials still keeps a known recipe's materials out, wherever they sit.
- **Rescans:** an open hub card refreshes after each bag change. An item still loading is noted by
  id, and only its own `GET_ITEM_INFO_RECEIVED` starts a rescan.

## Never marked

Without these rules the cheapest slot would often be something you keep.

| Left out | How it is told | Why |
|---|---|---|
| Worth nothing anywhere | no vendor, auction or disenchant value (`hasNoValue`, sell price 0) | Hearthstone, soul shards, conjured food: nothing to gain |
| Quest items | item class 12, or `GetContainerItemQuestInfo` says quest item or starts a quest | Quest Trash judges those |
| Keys | item class 13 | |
| Ammunition | item class 6 | arrows and shots are 0-2c each but in use |
| Class reagents | Miscellaneous > Reagent (15.1) or item class 5, plus Light Feather (17056) and Blinding Powder (5530) by id | Ankhs, candles, runes, seeds, powders, Flash Powder |
| Profession tools | weapon subclass 14 (Mining Pick, Skinning Knife, Blacksmith Hammer, Arclight Spanner), 20 (fishing poles), and by id: the five runed enchanting rods, Philosopher's Stone, Gyromatic Micro-Adjustor, Salt Shaker | tools sell for 3-24c |
| Consumables | item class 0, option Never Mark Consumables (default off since 0.31.2; on in 0.30.2 to 0.31.1, key `keepconsumables`) | a review's call from the owner's ignore list (potions, fish, a food). The owner, 2026-12-03: Goldenbark Apples never showed, though never ignored. Off, the ignore list keeps the ones the player chose. The new key `skipconsumables` drops the old saved default (Init writes every default into the saved slice, so a changed default alone reaches no one) |
| Buff food | Food Reminder's `Data.FOODS` (125 foods and drinks whose eating gives Well Fed or a stat buff, tools/food-data), option Never Mark Buff Food (default on, 0.31.3). Nil-safe; KW Least Valuable embeds Food Reminder for the list | owner, 2026-12-03: buff food is worth more; the stray apples, ham and mutton chops are the ones to delete. Anything else is the player's own Never Mark. On the Bags Full card buff food loot is worth taking, labeled "buff food" |
| Materials you craft with | option Never Mark Crafting Materials (default off since 0.30.4; 0.30.2 had it always on): a recipe this character knows uses the item (Reagent Uses' recipe data and its per-character known recipes; skipped when Reagent Uses is absent, as in a standalone build) | Silk and Wool Cloth, Shiny Fish Scales. Always on, it hid 52 materials on Stone-God (Linen Cloth, Copper Ore, Peacebloom...), grey recipes included |
| Flint and Tinder, Simple Wood | by id (4471, 4470) | |
| Unopened containers | `hasLoot` (clams, lockboxes) | what they are worth is inside |
| Equipment-set gear | `GetContainerItemEquipmentSetInfo` | |
| Unpriced uncommon or better | unbound, green or better, no auction price, and no disenchant value or no Enchanting | a BoE green's vendor price says nothing about its worth; scan the auction house |
| Ignored items | `/kwl ignore` | anything else you keep |

Classes and ids come from the 1.12 item data (`tools/killvalue-data`, checked 2026-11-10):
weapon subclass 14 holds only the tools and test items, and the rods and stones are trade goods
(class 7), so they go by id. **Class reagents moved on Forever (0.28.3):** in its Item table at
71139 only Ankh is still class 5; the rest are Miscellaneous > Reagent (15.1), and Blinding Powder
is Miscellaneous > Junk (15.0). Until then a rogue's Flash Powder (6c) was nearly always the slot
marked, with the Bags Full card offering to delete it.

A common (white) item with no auction price counts at its vendor price, and the tooltip says "no
auction price". Without Auctionator everything is vendor priced, so greens are never marked; the
hub says "vendor prices only".

Items whose info has not loaded yet are left out and counted once `GET_ITEM_INFO_RECEIVED` brings
them. A locked slot (on the cursor, in a trade) still counts, so the coin does not jump while you
move an item.

## The coin

- Art: `coin-copper`, the copper coin beside your money under the backpack (Mainline
  `MoneyFrame.xml`, forever branch; in the forever atlas list), 15 pixels, still, in the slot's
  top-right corner. Blizzard uses the other corners: top-left for the junk coin and the upgrade
  arrow, bottom-right for the stack count.
- 0.16.0 had a gold glow breathing over the whole slot (`bags-glow-white`); the owner could not
  see it and asked for a still icon in a corner (0.16.1).
- One frame of ours, parented to the marked slot's button and laid over it, above the cooldown
  swipe. It takes no mouse, so the button works as before. Nothing is written onto Blizzard's
  frames.
- Forever loads Mainline's bag code (`[Family]\ContainerFrame.lua`; the camelot override only has
  two small functions). Every default bag frame, combined or separate, redraws its buttons in
  `UpdateItems`; a `hooksecurefunc` on each frame moves the coin onto whatever button shows the
  slot after a redraw (buttons come from a pool, so a slot can change button).
  `ContainerFrameUtil_GetItemButtonAndContainer(bag, slot)` finds the button.
  `ContainerFrame.CloseBag` / `CloseAllBags` (EventRegistry) take the coin away. Item buttons are
  not protected, so this works in combat.
- Rescans: `BAG_UPDATE_DELAYED` and `EQUIPMENT_SETS_CHANGED` while the bags are open (else on the
  next look), after each Auctionator scan, and on `SPELLS_CHANGED` at the next look (learning
  Enchanting reprices bound gear).
- Bag addons that replace the default frames get the tooltip line and the hub card, but no coin. `/kwl` says when the bags are open but the coin found no button for the slot.

## Bags Full card

Owner's request, 2026-11-12 (a better take on One For All's bags-full helper, which ranks by vendor
price only). `Features/LeastValuable/BagsFull.lua`.
**Nothing acts by itself.** No event, timer or scan picks up, deletes or loots. It never calls
`LootSlot`, `ConfirmLootSlot`, `UseContainerItem` or `SellCursorItem`; the suite stubs each to
fail if it is ever reached. The two actions are the Delete and Use buttons, below; Use's item is
used by Blizzard's secure code, never by a call of ours.

- **Trigger:** `UI_ERROR_MESSAGE` whose message is `ERR_INV_FULL` or `ERR_LOOT_NO_SPACE`, and only
  when the general bags (`Layout` in BagsFull.lua: bag family 0 and not a reagent bag; 0.30.6 left
  out bag 5 by its id) have zero free slots (`C_Container.GetContainerNumFreeSlots`). Both arguments are checked with
  `issecretvalue` first; an unreadable free count counts as "not full".
- **Card:** a `UI.Window` ("Bags Full"), docked to the right of `LootFrame` while it is shown, else
  near the top of the screen (herbs, quest objects, mail). It hides on `LOOT_CLOSED`, on
  `BAG_UPDATE_DELAYED` once a slot is free, when Escape or the close button is used, and when
  the feature or the option is switched off.
- **Keeps off the bags (0.23.0; the owner: the card covered the bag items to delete):**
  - After it is docked, `KeepOffBags` compares the card's place with every open default bag
    frame (`GetScaledRect`, screen pixels; the card's own size times its effective scale).
  - When it would cover a bag, or would not fit the screen, it tries in order: the loot window's
    other side, left of the bags, left of them level with their top, above them, right of them.
    The first place that is on the screen, over no bag and (but for the first) clear of the
    loot window wins. None: it stays where it was docked.
  - It runs again when a default bag frame redraws or closes (`ns.BagsFullBagsChanged`, from
    the coin's own hooks) and once more on the next frame, so opening the bags under the card
    moves it. The same call puts the coin on the browsed slot.
  - A rectangle the client will not give (hidden, secret, missing) leaves the card where it is.
    Bag addons' frames are not known to it.
  - A card the player drags stays there until it closes (`state.moved`).
- **Least valuable:** icon, link, count, value and how it was priced, from `ns.Scan` (so it is the
  bag mark's own item), but only from general bags (bag family 0, the second return of
  `GetContainerNumFreeSlots`): loot cannot go into a herb, enchanting or soul bag, so what sits
  there makes no room. The bag mark itself still looks at every bag.
  - **Special bags (0.30.7; 0.30.6 had the reagent bag in bag 5 alone):** `Layout` sorts every
    bag by what it takes. A specialty bag goes by its bag family; a reagent bag has family 0 like
    a plain bag, so it goes by the bag item (`C_Container.ContainerIDToInventoryID`,
    `GetInventoryItemID`, `C_Item.GetItemInfoInstant`: class 1, subclass 11; unreadable, bag 5 is
    one and bags 1 to 4 are not). An item fits a reagent bag by `isCraftingReagent`
    (`C_Item.GetItemInfo`'s 17th return) and a specialty bag by its own family
    (`C_Item.GetItemFamily`, compared bit by bit with arithmetic).
  - A special bag's items join only when deleting one makes room: it is full, and either the loot
    all fits it (it goes into the freed slot) or an item in a general bag fits it (the first in
    bag order) and can move into the freed slot. A line above the verdict says which: "It is in
    your <bag>. Then move <item> into the freed slot", or "the loot goes into the freed slot".
    With a free slot in a special bag and an item for it in a general bag, it says "No need to
    delete: move <item> into your <bag>" instead. An item two bags take goes to the first in bag
    order. A slot freeing up in a special bag the loot all fits hides the card. The bag's name
    comes from `C_Container.GetBagName`, else "reagent bag" or "specialty bag".
  - **Or use it (0.31.4; owner, 2026-12-03: "OR USE scroll of stamina"):** for a potion,
    elixir, flask or scroll (consumable subclasses 1 to 4 in Forever's Item table: Minor Healing
    Potion 1, Elixir of Lion's Strength 2, Scroll of Stamina 4) that `C_Item.IsUsableItem` says
    this character can use, the hint line reads "Or use it: right-click it in your bags to free
    the slot", or "(3 uses free the slot)" for a stack. Not food (5: the owner deletes the stray
    apples), bandages (7) or oils and stones (8). A special bag's hint comes first. With the Use
    button (0.32.0, below) out of combat, the line reads "Or use it: one use frees the slot" (or
    "3 uses free the slot") and the button sits at its right end.
  - `<` and `>` walk the candidates in `/kwl` order (cheapest first, ties in bag order). Never
    Mark calls `ns.Ignore` and shows the next one. With the default bags open, the browsed slot
    is flashed with the same copper coin (a second frame; the bag mark stays put).
  - **What the reagent bag takes (research, 2026-12-02, data not seen in game):** an item with
    `ITEM_FLAG2_USED_IN_A_TRADESKILL`, ItemSparse `Flags_1` 0x80000000 (TrinityCore `Item.cpp`,
    `ITEM_SUBCLASS_REAGENT_CONTAINER` -> `IsCraftingReagent()`), the flag `isCraftingReagent` reads.
    In Forever's ItemSparse at 71139 every classic material checked has it: cloth and bolts, herbs,
    ore, bars, stone, coal, leather and hides, dust and shards, gems, meat and fish, elementals,
    vendor thread, vials and dyes. Trade goods without it: Dark Iron Ore, clams, Runed rods, oils,
    Forever's poultices and herb seeds, Waylaid Supplies. Forever's reagent bags (class 1/11, bag
    family 0): Linen 6, Light Leather 6, Shipwright's Satchel 6, Woolen 8, Silk 10, Spidersilk Sack
    10, Mageweave 12, Runecloth 14, Mooncloth 18, Bottomless 20.
  - **What else the reagent bag slot holds (fixed in 0.30.7):** Method and Warcraft Tavern say a
    warlock's soul bag; the owner says mining bags (2026-12-02). 0.30.6 read anything in bag 5 as a
    reagent bag: "move Linen Cloth into your reagent bag" with a soul bag there, or soul shards
    offered with "the loot goes into the freed slot". Warcraft Tavern also says reagent bags fit
    the four normal slots, where 0.30.6 counted one as room for any loot (not seen in game).
    Specialty bag families in Forever's ItemSparse (71139): herbs 0x20 (Herb Pouch, Cenarion Herb
    Bag, Apprentice's Herb Pouch 4), enchanting 0x40, mining 0x400 (ore, bars, stone, gems, Mining
    Pick; Apprentice's Mining Pack 4), skinning 0x2000000 (leather, hides, Skinning Knife;
    Apprentice's Skinning Satchel 4, subclass 7), soul shards 0x4. Cloth and coal have none.
  - The card opens only on the client's own bags-full error (`UI_ERROR_MESSAGE`), so whether loot
    routes itself into the reagent bag never changes when it opens.
- **Loot:** each item slot of the open loot window (`GetNumLootItems`, `GetLootSlotLink`,
  `GetLootSlotInfo`) is priced like a bag slot (`ns.Facts` / `ns.Best`: vendor, auction and
  disenchant, after the cut; a bind-on-pickup item has no auction price). Money and currency slots
  are ignored.
- **Verdict:** "Worth making room" when the best loot is worth more than the cheapest bag item,
  else "Not worth picking up" (a tie is not worth it). Quest items, kept items (tools, reagents)
  and loot with no price we can know (uncached, or an unbound green with no auction price and no
  disenchant value) always count as worth taking, labeled "quest item" or "value unknown". An
  uncached item re-prices on `GET_ITEM_INFO_RECEIVED`.
- **Option:** Bags Full Card (default on).

### The Delete button (0.23.0)

Owner's request, 2026-11-18: "is it reasonable for that popup to have a delete option with a
confirmation and you can disable the confirmation?" The earlier rule ("i definitely dont want
auto delete anywhere", 2026-11-12) still holds: nothing deletes by itself.

- **What the game allows** (warcraft.wiki.gg `API_DeleteCursorItem`; Forever's
  `GameCursorDocumentation.lua` marks it `HasRestrictions`): `DeleteCursorItem` needs a hardware
  event, one item per event, and cannot run from a macro or `/run`. One For All's card does the
  same from a click on Forever, in combat too.
- **Delete** deletes the stack the card shows (the browsed candidate). With **Confirm Before
  Deleting** on (default) the row gives way to "Delete this? It cannot be brought back." with
  **Yes, Delete** and **Cancel**. Yes, Delete sits on the left, away from where Delete was, so a
  double click on Delete cannot land on it. Off: one click deletes. A rare or better item
  (quality 3 and up) always asks, as the game makes you type DELETE for those.
- **The question is about one stack.** Browsing, Cancel, closing the card or switching the
  button off drops it. A bag update keeps it only when the slot still holds the same item and
  count.
- **`DeleteNow`** is the only caller of `C_Container.PickupContainerItem`, `DeleteCursorItem`
  and `ClearCursor`, and only the two click handlers reach it. In order:
  1. The feature, the card option and the button option are on.
  2. The cursor holds nothing (`GetCursorInfo`); otherwise it says "put down what your cursor
     holds first" and touches nothing.
  3. `ns.SlotValue` reads the slot again: the same item and count, and still one that can be
     marked (so never a quest item, an ignored item or set gear).
  4. The slot is not locked.
  5. It picks the slot up and checks the cursor holds that item.
  6. It deletes, and checks the cursor is empty.
  A step that fails calls `ClearCursor` (the item goes back), prints why and redraws the card.
- **After a delete** a chat line names the item and its value, and the button is off until the
  bags report the change (`state.busy`). `BAG_UPDATE_DELAYED` then hides the card, as a slot is
  free. It never loots for the player: click the loot again.
- **Options:** Delete Button On The Card (default on; off takes the button away) and Confirm
  Before Deleting (default on).
- **Tests** (`tools/test/leastvaluable`): the stubs model the cursor, and `DeleteCursorItem`
  does nothing outside `Click(button)`, as the client does. Checked: nothing is picked up or
  deleted before a Delete click; each refusal above; one click with the question off; a rare
  still asks.

### The Use button (0.32.0)

Owner, 2026-12-04, offered a Use button that cannot change items in combat: "could disable when it
doesnt work, but yea lets try it".

- **What the game allows:** using an item is protected (`C_Container.UseContainerItem`). Addon code
  cannot call it; a `SecureActionButtonTemplate` button can, from the player's click. Blizzard's
  `SECURE_ACTIONS.item` (forever `SecureTemplates.lua`) takes `item = "bag slot"`, parses it in
  `SecureCmdItemParse` (`ChatFrameUtil.lua`) and calls `SecureCmdUseItem`, which is
  `C_Container.UseContainerItem(bag, slot, unit)`: the same call a right-click in the bags makes.
- **The button:** `<prefix>BagsFullUse`, `type1 = "item"`, `item1 = "<bag> <slot>"` of the
  browsed candidate, `unit1 = "player"` (a scroll goes on you, not on your target). It registers
  `LeftButtonUp` and `LeftButtonDown`, so it fires once whichever way `ActionButtonUseKeyDown` is
  set. It has no art: it lies over the card's own Use button (a plain `UI.Button`, which shows the
  look, the hover, the press and the tooltip) and takes its clicks.
- **Never anchored to the card.** It is parented to UIParent and placed by position (`Rect` of the
  card's Use, in its own units), strata `FULLSCREEN_DIALOG` (the card raises itself when clicked).
  A frame that a protected frame is parented or anchored to can become protected too, and then
  its show, hide and moves fail in combat; placing by position keeps the card out of that. It follows the card on every `Dock` and drag stop,
  hides while the card is dragged, and hides with the card.
- **Combat:** its attributes, place and visibility are locked. `PLAYER_REGEN_DISABLED` fires
  before the lockdown starts: the card hides the button there, and a `[combat] hide` visibility
  driver hides it from secure code as well (`SecureStateDriver.lua`: out of combat no clause
  matches, so it does nothing). In combat the card's Use greys out, its tooltip says it is locked,
  and the line goes back to "right-click it in your bags". Nothing touches the secure button until
  `PLAYER_REGEN_ENABLED`, which points it again. A card first opened in combat builds it then.
- **A slot that changed:** PreClick (out of combat) checks the slot still holds the card's item.
  If it does not, that click uses nothing (`item1` cleared) and the card reads the bags again
  when the click ends.
- **When it shows:** option Use Button On The Card (default on), the hint line is the "Or use it"
  one, and the card is not asking about a delete. Off: the line says right-click.
- **Tests:** the stubs make secure-template frames protected (in combat, a show, hide, move or
  attribute from addon code is logged in `BlockedCalls` and refused), model the visibility
  driver and `StartCombat`/`EndCombat` in the client's order, and `SecureClick` plays Blizzard's
  part (PreClick, the "item" action on the press, PostClick, then the release). Checked: placement
  and its units, one use per click, the last use closing the card, a changed slot, nothing
  touched in combat, the driver alone hiding it, and each thing that takes it away.

## Settings and commands

Mark It In Your Bags, Say It On The Tooltip, Bags Full Card, Delete Button On The Card, Confirm
Before Deleting, Use Button On The Card. `/kwl` lists the five least valuable slots and what was
not counted, by reason. `/kwl ignore` ignores the marked item, `/kwl ignore <item>` any item
(shift-click it into the chat line), `/kwl unignore <item, id or name>`, `/kwl ignored`.

## To check in game

- Open the bags: one slot has a copper coin in its top-right corner, and its tooltip says "Least valuable in your bags".
- Sell it at a vendor: the coin moves to the next one.
- Switch combined and separate bags (bag menu): the coin follows the slot.
- The Hearthstone, a Mining Pick, an enchanting rod, arrows and quest items never get the coin.
- An unscanned BoE green gets no coin; after an auction scan it counts at its price.
- Fill the bags, then loot a corpse: the card appears beside the loot window with the verdict.
  Herb a node or take mail with full bags: it appears at the top of the screen. Open the bags and
  browse with `<` `>`: the coin flashes on each slot. Nothing is picked up or dropped by itself.
  Seen in game by the owner (2026-11-18): the card appears on a full bag, and it covered the bags.
- 0.23.0, unverified in game:
  - With the card up, open the bags: the card should sit beside them, not over them.
  - Delete, then Yes, Delete: the item goes, a chat line names it, the card closes.
  - Delete, then Cancel: nothing happens.
  - Confirm Before Deleting off: one click deletes a grey or white item.
  - The row's layout at the card's new width (330): `<` `>` "1 of 16", Delete, Never Mark.
- 0.32.0, unverified in game:
  - With a usable potion or scroll as the card's item, out of combat: Use sits at the right end of
    the "Or use it" line; one click uses one (a scroll buffs you), and the card counts down.
  - Hovering Use highlights it and shows its tooltip; the press darkens it.
  - Drag the card: Use works where it lands. Open the bags so the card moves: the same.
  - Get into a fight with the card up: Use greys out, and no "Interface action failed" error
    appears. After the fight it works again.
  - Loot into full bags during a fight: the card still opens, shows and hides without errors.
- A still-locked lockbox: unverified whether the game reports `hasLoot` before it is picked. If it
  does not, the box counts at its vendor or auction price (`/kwl ignore` it if you pick locks).
