# Loot Browser: Factions tab (2026-12-09, held with the feature)

Owner, 2026-12-09: "we need more tabs like pvp, rep, crafting, sets/world epics". This is the rep tab.
Contract and window: `docs/features/lootbrowser.md` ("Tabs"), `Catalog.lua`. Data file
`Features/LootBrowser/TabFactions.lua`, written by `tools/lootbrowser-data/gen-factions.js <build>`.

## What it shows

- **Left**: factions under five headers: Kalimdor, Eastern Kingdoms, Raids and Dungeons, Added in Forever
  (factions with no classic id: Barkskin Burrow, Guardians of Hyjal, The Watchers, Nightclaw Druids, Kirin
  Tor, Earthen Ring, Powderfuse, the two trade factions), Cities. The
  sections are a hand table in the generator (`SECTIONS`); a faction with items that is in none throws.
  Each shows its item count; the tooltip gives the standings it covers and its main vendors.
- **Middle**: the standings that have items, Neutral to Exalted (Brood of Nozdormu's rings start at
  Neutral).
- **Right**: the items, best quality first. The column is the short price: `18g`, `1.5g` (one decimal
  under 10g), `60s`, `36c`, a token cost as a count and the item's last word (`10 Beads`, `60 Totem`,
  `200 Favor`), with `+` when more than one thing is owed (tokens and gold). `Quest` or `Drop` when
  nobody sells the item and a quest or creature gives it; blank when no source is known. Hover for the
  full text: the standing, `Cost: 10 Deadwood Tribal Beads.` or `Cost: 60s for 5.`, and up to two sellers
  with title and zone (`and N more`).
- Recipes, patterns, plans and formulas are plain items here, so they list like the rest. Alliance or
  Horde items carry `a`/`h` (Show Both Factions' Items applies).

## Where each piece comes from

- **Standing** (faction and rank), first source to name an item wins: Forever's ItemSparse
  `MinFactionID`/`MinReputation` (the authority, 468 items), classic-db `item_template.requiredreputation*`
  (items the client table lacks), AllTheThings' `minReputation` on items and on the quests that reward
  them (Forever's own, including the Hyjal, Riverglades and Shen'dralas vendors), ForeverDB's `r` fact
  (`Argent Dawn~5`: faction name and rank). Ranks are 0 to 7, Friendly 4, Honored 5, Revered 6, Exalted 7.
  An item that ATT lists under both centaur clans or both trade factions sits under both.
- **Faction names**: there is no Faction table cached. `FACTION_IDS` in the generator is a hand table of
  every id the client or classic-db uses; each pairing is checked against ForeverDB's name for the same
  item (a mismatch throws) and an id not in it throws. ATT's `FACTION_*` names are a second hand table;
  three ids ATT leaves bare (471, 2782, 2826) are named by ATT's own `faction()` comments.
- **Sellers**: ATT vendor nodes (with their zone from the node's `coord`), ForeverDB's `ns.sold`
  (vendors players saw in Forever, with the price they saw) and classic-db `npc_vendor` plus
  `npc_vendor_template` through `creature_template.vendortemplateid`. Names and titles: ForeverDB's NPC
  list, else classic-db's creature_template, else ATT's comment. Zones: ATT's `MAP.*` name, else
  ForeverDB's map id turned into a zone name by pairing each item's first vendor with its recorded zone;
  one vendor (Lokhtos Darkbargainer, Blackrock Depths) is by hand (`VENDOR_ZONES`).
- **Price**: ItemSparse `BuyPrice` (what the client has), else the price ForeverDB saw, else classic-db's.
  When ATT lists a token cost the vendor charges that (plus gold only if ATT lists gold): the BuyPrice of
  an item sold for tokens is not paid and is ignored. A price shows only where somebody sells the item;
  a quest reward's BuyPrice is not what anyone pays.
- **No seller**: a quest reward (ATT's quest, else classic-db quest_template rewards, else ForeverDB's
  `q` fact) or a drop (ForeverDB's `d` fact), else the tip says "No seller or source known yet."
- **Side**: classic-db's `allowablerace` when it is exactly one faction's races, else all sellers on one
  side (ForeverDB's side flag, ATT's `races`).

## Counts (build 1.60.1.71309)

32 factions, 80 standings, 476 entries, 461 items; 93 KB. Standing sources: the client table 264 items,
classic-db 33, ATT 125, ForeverDB 39. Sellers known for 307 items, quest rewards 58, drops 1,
**no source known 95** (mostly Forever's own recipes, The Watchers' signets, Argent Dawn and Cenarion
Circle patterns: no source we hold says who sells them). No zone is missing. No two sources disagree.

## Decisions and limits

- Skipped on purpose: the eight battleground factions (336 entries, PvP's tab); "Alliance" and "Horde"
  at Neutral (a tradeskill signpost and Flayed Demon Skin: not reputation rewards); two test items
  (Sam's Tome 1164, Test Item 1 4996) that ItemSparse puts behind Argent Dawn with no source anywhere.
- City factions (Stormwind, Orgrimmar...) come only from ATT, which lists reward items under standing
  quests; their sellers are the vendors ATT places there.
- The price is the base price. Reputation discounts are not applied. ForeverDB's seen price differed from
  `BuyPrice` for 31 of 333 items with a seen price (mostly Forever's Theramore gear); the client's wins.
- Items sold by a vendor that only classic-db knows are listed with that vendor even if Forever moved or
  removed it; ForeverDB's seen vendors and ATT's nodes come first in the tooltip.
- Rep-gated items with `MinFactionID` 0 (the battleground vendors' gear) belong to PvP.

## Regenerate

`node tools/lootbrowser-data/gen-factions.js <build>` (about 15 seconds; reads `tools/lootbrowser-data/cache/`,
`tools/killvalue-data/cache/<build>/` and classic-db's sqlcache; downloads nothing). run.js fails when the
file's build is not the allowlist's. `gen-pvp.js` requires this file's readers, so keep its exports.
