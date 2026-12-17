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
  (
s.IsShort), so a nearly full quiver stays quiet. The window's - and + move a stack (Shift: 5); a
  set amount is kept, and setting it back to the quiver's own lets it follow the quiver again. A vendor
  card names its best ammo for your level and how many whole stacks fit.
- **Water** on a class with mana (druid, hunter, mage, paladin, priest, shaman, warlock): any drink
  usable at your level.
- **Buff food**: Food Reminder's list (the standalone embeds Food Reminder for it).
- **Food** (off by default): any food usable at your level.
- **Your own items**: drop one on the window's box, or `/kwsupplies add <shift-click> [count]`.

Each line wants 1 unless you raise it in the window (- and +, Shift for 5). Tick a line off there to
stop checking it. Wanted counts, lines off and added items are per character
(`db.chars[CharKey]`), dropped by `/kw forget`. Water, Buff Food, Food and Class Reagents are also
options, so Setups copies them.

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
252 foods, 9 arrows and 15 bullets (item class 6; test, creature and deprecated rows left out); every one of Food Reminder's 125 buff foods is a food or a drink here.

## Commands

`/kwsupplies` (and `/kw supplies` in the bundle) opens the window; `list` (or `status`) says the
check in chat; `add <item> [count]`, `remove <item>`, `test`, `options`. Any other word prints
the help. A bare `/kwsupplies` printed the list until 0.54.0: the standalone has no `/kw` to open
the window with.

## Seen in game (2026-12-17, the owner's shaman)

- The window: Ankh, Shiny Fish Scales and Fish Oil found as Reincarnation's, Water Breathing's and
  Water Walking's reagents (so `IsSpellKnown` answers for them), water wanted at 10, buff food at 5.
- The flight-map card: "Flying out short on: Ankh, Fish Oil".
- Not seen yet: the leaving-town card, the quiet hearth, and a vendor card; the ammo line (0.56.0).
