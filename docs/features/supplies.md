# Supplies Check (feature `supplies`)

Owner's request, 2026-12-17: "i want to know when i have no ankhs or fish oil on shaman or water or
food buff food before i leave town basically". Built held,
then released the same day in 0.54.0 (bundle and KW Supplies Check) once the owner had seen the
window and the flight-map card in game and asked for it to be published.

## What it does

As you walk out of a town or an inn's rest area, and as a flight map opens, a card names what your
bags are short of. At a vendor that sells one of those things, a card says which of its items to buy.
Advice only: it never buys, uses or moves anything.

What it checks, per character (`Lines()` in `Supplies.lua`):

- **Class reagents** of spells you know (`C_SpellBook.IsSpellKnown`): Ankh (Reincarnation), Fish
  Oil (Water Walking), Shiny Fish Scales (Water Breathing), Soul Shard, Infernal Stone, Demonic
  Figurine, Rune of Teleportation and of Portals, Arcane Powder, Light Feather, Holy and Sacred
  Candle, Symbol of Kings and of Divinity, Flash and Blinding Powder, Wild Berries and Thornroot,
  the five Rebirth seeds. Spells that share a reagent share a line (one Soul Shard line for every
  warlock spell). A spell with ranks names the reagent of your highest rank, and a lower rank's
  reagent still counts (a Maple Seed casts Rebirth rank 1).
- **Ammo** (0.56.0; owner: "arrows?", "know what kind of bow/gun you are using", "if you have a quiver or
  bandolier equipped", "a reasonable check for warriors / rogues too"): any character whose ranged slot (18) holds a
  bow or crossbow (arrows) or a gun (bullets), by GetItemInfoInstant's class 2 subclass; thrown and wands
  take none. Counts the data's ARROWS or BULLETS usable at your level. Wants the quivers (class 11 sub 2)
  or ammo pouches (sub 3) of that kind worn in bags 1-4 full: their slots times 200, every arrow's and
  bullet's stack (ItemSparse, 71427). Without one, one stack. Short only once a whole stack is missing
  (`ns.IsShort`), so a nearly full quiver stays quiet; when it wants just one stack, once half of it is
  missing (0.58.0: before, a bow with no quiver warned after a single shot, 199 of 200; the edge-case
  review found it). The window's - and + move a stack (Shift: 5); a
  set amount is kept, and setting it back to the quiver's own lets it follow the quiver again. A vendor
  card names its best ammo for your level and how many whole stacks fit.
- **Poisons, pet food, bandages, repairs** (0.57.0; owner: "let it be customizable with the sensible things
  included", "activate only at relevant levels so a shaman without reincarnate doesn't get notified"). Each
  is an option, on at first, and shows only where it applies:
  - Poisons: a rogue whose Poisons skill (C_SkillInfo, lines 40 and 2988) has a rank. Counts the data's
    POISONS (made by the Poisons line, rogue-only; not Blinding Powder) at your level. Wants 10.
  - Pet food: a hunter who has had a pet. While one is out, C_PetInfo.GetPetFoodTypes names its diet
    (ItemPetFood's English names: Meat, Fish, Cheese, Bread, Fungus, Fruit) and UnitName("pet") its name,
    kept as chars[key].pet for when it is not out (on UNIT_PET and every check). A client naming none of
    them in English counts every kind. Counts PET_FOODS of those types usable at your level. Wants 10.
    A pet refuses food whose item level is 15 or more below its own (cmangos-classic
    Pet::GetCurrentFoodBenefitLevel, read line by line: full benefit to 5 below, less to 14 below, 0 from
    15, "food too low level"; that Feed Pet's SPELL_FAILED_FOOD_LOWLEVEL check passes it the item's
    ItemLevel, not RequiredLevel, comes from a summary of Spell.cpp, not a line-by-line read). 0.58.0 leaves that
    food out of the count and the vendor's pick (PET_FOOD_ILVL from ItemSparse) and names it in the
    tooltip; the pet's level is read while it is out and kept (a dismissed pet does not level), else
    the player's. The rule is classic's; not seen in Forever yet. Hunters only: a warlock's demon is
    not saved (0.58.0). Abandoning the pet forgets it, so the line goes: a hooksecurefunc on
    C_PetInfo.PetAbandon and the global PetAbandon, whichever the client has (which one Forever's abandon
    popup calls is not checked; not seen in game). Saved pet fields of the wrong type are dropped.
  - Bandages: First Aid learned (lines 2942, Forever's, and 129). Counts BANDAGES your rank can use (the
    battleground ones, whose spell needs an area, are left out). Wants 5.
  - Repairs: the most worn piece you wear (GetInventoryItemDurability, slots 1-19) against Repair Below
    (25, 50 or 75%; 50 at first). A vendor where CanMerchantRepair answers true says "Repair here" (0.58.0: also one that sells nothing).
    Percent is floor(cur * 100 / most): cur / most * 100 read 29 of 100 as 28 (0.58.0).
  - Reagents were already gated: a reagent's line needs a spell of it known (IsSpellKnown), so a shaman
    without Reincarnation is never asked for an Ankh. Ammo needs a bow, crossbow or gun worn.
- **Water** on a class with mana (druid, hunter, mage, paladin, priest, shaman, warlock): any drink
  usable at your level.
- **Buff food**: Food Reminder's list (the standalone embeds Food Reminder for it).
- **Food** (off by default): any food usable at your level.
- **Your own items**: drop one on the window's box, or `/kwsupplies add <shift-click> [count]`.

Each line wants 1 unless you raise it in the window (- and +, Shift for 5). Wanted counts, the window's
ticks and added items are per character (`db.chars[CharKey]`), dropped by `/kw forget`. Since 0.58.0
the window's tick is the character's own for every line: `skip[key]` true is off here, false on here
(even with its setting off: plain food on a warrior only), nil follows the setting (Water, Ammo,
Class Reagents for every reagent, and so on; an added item is on). A tick that matches the setting is
stored as nil, so a later change of the setting reaches it. Before 0.58.0 the tick of an
options-backed line changed the setting for every character while its tooltip said "on this
character". The settings are options, so Setups copies them; the ticks are not.

Window details (0.58.0, matching Loot Browser and Market Movers): a row's tooltip lists what in the
bags counts (most first), the pieces worn (worst first, for repairs) and a pet's diet and level rule.
A reagent or added item shows the item's own tooltip with those lines added through the item
post-call (`TooltipDataProcessor`), so the game redrawing it (the item arriving, a modifier key) keeps
them. Shift-click a row links its best item in the bags, or the most worn piece. The repairs row's
- and + step Repair Below (25, 50, 75%; a setting, every character), and its count reads "33% / 50%".

- **Spirit Healer Cost** (0.68.0; owner, 2026-12-22: "shows the cost of doing the res at the spirit healer",
  "account for being at like 10% and for inventory items that get the effect"; option `spirit`, on at first).
  Forever's own prompt says a Spirit Healer's resurrection costs "25% durability damage (equipped and
  inventory)" and that below level 10 there is no penalty (GlobalStrings CONFIRM_XP_LOSS and
  CONFIRM_XP_LOSS_NO_SICKNESS_NO_DURABILITY; the handler compares UnitLevel with
  Constants.LevelConstsExposed.MIN_RES_SICKNESS_LEVEL). The rules are the server's, from VMaNGOS:
  WorldSession::SendSpiritResurrect calls DurabilityLossAll(0.25, true), worn gear, the backpack and the bags (not
  the bank, not the keyring); DurabilityLoss takes uint32(most x 0.25), at least 1, and DurabilityPointsLoss stops
  at 0, so an item at 10% loses only what it has left and a broken one nothing. DurabilityRepair prices the points
  lost: uint32(points x DurabilityCosts[item level].multiplier[subclass] x DurabilityQuality[(quality + 1) x 2]),
  at least 1 copper, the weapon subclass as its column and an armor subclass plus 21 (ItemPrototype.h
  ItemSubClassToDurabilityMultiplierId). `ns.SpiritCost()` sums that before and after for every item with
  durability (GetInventoryItemDurability, C_Container.GetContainerItemDurability, C_Item.GetItemInfo for quality,
  item level, class and subclass); an item the client has not loaded, or a level or column the table lacks, is
  counted as not priced and left out of the sums. Full price: a vendor's reputation discount comes off it. When
  everything is broken already the line says that and what is owed (0.68.2; it had said nothing wears down).
  Shown three ways: a line on the Spirit Healer's tooltip (creature 6491, classic-db's npcflag 0x20; the
  battlegrounds' Spirit Guides, 13116 and 13117, cost nothing), a chat line as the game asks to resurrect you
  (CONFIRM_XP_LOSS, under `root.Answer` so quiet chat shows it; none below level 10, where the game's prompt
  says free), and a line in the window's Repairs row tooltip. Not seen in game yet.

- **Reagent Economy** (0.72.0; owner, 2026-12-30: "i have the legacy talent to not need reagents sold by vendor"): Legacy
  talent, spell 1225503, "Your class abilities no longer require reagents purchaseable from vendors." With it, a reagent in
  the data's SOLD is never short: the window and the list say "not needed". SOLD is classic-db's vendor lists, creatures that
  stand in the world only: Ankhs, candles, runes, seeds, symbols, Flash Powder and so on. **Fish Oil, Shiny Fish Scales and Light
  Feathers have no vendor there, so they are still asked for.** The spell's effect names no spells, so the server decides which
  reagents it frees: not checked in game. Read by `IsSpellKnown`, else the talent's node (110309, tree 1189) in `C_Traits`; which
  of the two answers is not seen in game either.

## When it warns

- **Leaving town**: `PLAYER_UPDATE_RESTING` with `IsResting()` going from true to false. Not on a
  flight (`UnitOnTaxi`), and not between `PLAYER_LEAVING_WORLD` and `PLAYER_ENTERING_WORLD`, so a
  hearth or portal out of town stays quiet. Not while dead or a ghost.
- **Flight map**: `TAXIMAP_OPENED`.
- The same warning waits `ns.QUIET` (10 minutes) unless something new is short.
- **Vendor**: `MERCHANT_SHOW`, and `MERCHANT_UPDATE` while the list was still empty. One card per
  visit, plus one if a later update shows something new. For water and food it names the best item
  the vendor sells for your level.

## Data

`tools/supplies-data/gen-data.js <build>` writes `Features/Supplies/Data.lua` from Forever's tables:
SpellReagents joined with SkillLineAbility's class skill lines (CategoryID 7) for the reagents;
Item, ItemSparse, ItemEffect, ItemXItemEffect and SpellEffect for drinks (aura 85, mana) and foods
(aura 84). Many of Forever's foods eat through a trigger aura (Slitherskin Mackerel's use spell is
aura 227, which sets off the eating spell), so the generator follows one trigger. It reads
killvalue-data's cache, and reagents-data's for the skill and reagent tables. run.js fails until its
build matches the allowlist's. Build 1.60.1.71427: 45 reagent spells (23 reagents), 61 drinks,
252 foods, 9 arrows and 15 bullets (item class 6; test, creature and deprecated rows left out), 383 pet foods,
12 bandages and 25 poisons; every one of Food Reminder's 125 buff foods is a food or a drink here.
Since 0.68.0 it also writes REPAIR_COSTS (DurabilityCosts: per item level, the copper a point costs, weapon
subclasses 0-20 then armor 0-7) and REPAIR_QUALITY (DurabilityQuality row (quality + 1) x 2), for the Spirit
Healer's cost; it fails if row 6 (uncommon) is not 1 or the table has fewer than 60 item levels.

## Commands

`/kwsupplies` (and `/kw supplies` in the bundle) opens the window; `list` (or `status`) says the
check in chat; `add <item> [count]`, `remove <item>`, `test`, `options`. Any other word prints
the help. A bare `/kwsupplies` printed the list until 0.54.0: the standalone has no `/kw` to open
the window with.

## Seen in game (2026-12-17, the owner's shaman)

- The window: Ankh, Shiny Fish Scales and Fish Oil found as Reincarnation's, Water Breathing's and
  Water Walking's reagents (so `IsSpellKnown` answers for them), water wanted at 10, buff food at 5.
- The flight-map card: "Flying out short on: Ankh, Fish Oil".
- Not seen yet: the leaving-town card, the quiet hearth, and a vendor card; the ammo line (0.56.0); pet food,
  poisons, bandages and repairs (0.57.0); the pet's level rule in Forever, a row tooltip's lines through a
  redraw, Shift-click links and the worn pieces' links (0.58.0).
- The card's small icons sat about 10 pixels low through three tries at their size (owner, 2026-12-20 to 12-22). The
  card rises 10 pixels as it appears; an icon written into its text (`|T...|t`) looks to stay behind while the words
  rise. That cause is worked out from the offset and the screenshots, not proved in the client. Since 0.69.0 each
  icon is a texture of its own, centered on its words (`ns.LayEntries`), and the card starts low and rises into its place, so a
  mouse over it no longer drops it. Not seen in game yet. Use `UI.InlineIcon` only in chat, tooltips and still windows.
