# Supplies Check (feature `supplies`, held)

Owner's request, 2026-12-17: "i want to know when i have no ankhs or fish oil on shaman or water or
food buff food before i leave town basically". Held until the owner sees the cards in game (below).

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
252 foods; every one of Food Reminder's 125 buff foods is a food or a drink here.

## To see in game before lifting the hold

- Walking out of Orgrimmar or an inn with no Ankh shows "Leaving town short on:" once, and not again
  for 10 minutes unless something new runs out.
- Hearthing out of town shows nothing (the loading screen guard).
- A reagent vendor (Ankh, Fish Oil) shows "This vendor sells what you are short on:".
- `IsSpellKnown` answers true for Reincarnation (20608) on a shaman who trained it.

Lifting it: remove `held` in `standalone/addons.json`, add the listing, logo, README and
`listings/bundle.md` lines, create the CurseForge project, then release.
