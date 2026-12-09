# Loot Browser, Sets tab (key `sets`, 2026-12-09, held)

Owner, 2026-12-09: "sounds like for atlas loot we need more tabs like pvp, rep, crafting, sets/world epics, etc."
The tab follows `Catalog.lua`'s contract (docs/features/lootbrowser.md, "Tabs"). Data file:
`Features/LootBrowser/TabSets.lua`, generated, about 176 KB.

## What it shows

- **Left:** set categories under headers. Dungeons: Dungeon Set 1 (9 sets, level 58), Dungeon Set 2 (9, level 60),
  Other Dungeon Sets (17). Raids: Tier 1, Tier 2, Tier 3 (9 each), Forever Tier (18), Zul'Gurub (15), Ahn'Qiraj (18).
  PvP: Lieutenant Commander and Champion (33), the same names at level 60 (11), Field Marshal and Warlord (30),
  Arathi Basin (13). Other: Crafted Sets (15), Other Sets (12). The right text is the number of sets.
- **Middle:** the sets of the category, class sets by class (Warrior first), the rest by level. The right text is the
  class ("Mage"), or the level when the set is for anyone, and "Horde" or "Alliance" for a faction set ("Warrior,
  Horde"). The tip has the class, the level and every set bonus ("3 pieces: ...") as the Forever client words them.
- **Right:** the pieces in slot order (Head, Shoulder, Back, Chest, Wrist, Hands, Waist, Legs, Feet, rings, trinkets,
  weapons). The column is the slot. The tip has the required level (when it differs from the set's) and where the piece
  comes from: "Drops from Darkmaster Gandling in Scholomance.", "Made with Blacksmithing.", "Sold by ...",
  "Quest: ...". A piece of a faction-only set (or an item only one side's races can use) carries the `a` or `h` flag, so
  Show Both Factions' Items hides the other side's.

## Where it comes from

- **ForeverDB** (GPL-3.0 with an attribution term; credit line verbatim in the file): `ForeverDB/Data/GearSets.lua`
  (set id, name, kind, class mask, side, level, pieces as item, slot, source index; the list of sources) and
  `GearSetBonus.lua` (the bonuses). The set id is the client's ItemSet id. Kinds: dungeon, t1, t2, t3, pvp, forever,
  other. "other" holds everything else and is split by a hand table in `gen-sets.js` (a set with no category stops
  the generator).
- **Drops:** the dungeons data (`Data.lua`), which already joins ForeverDB, EG Link, ATT and classic-db: a piece
  names every boss or trash list (up to 4 instances) that holds it. ForeverDB's own source (`d~Boss~seen`, `v~Vendor`,
  `q~Quest`, `c~Profession`, `o~Object`) is used when the dungeons data has none, with "Not seen in Forever yet." when
  ForeverDB's flag says players have not seen it.
- **Names, quality, level, class, race:** Forever's ItemSparse and Item tables; classic-db's `item_template` for the
  classic items ItemSparse lacks; ATT's name tables (common.js) for the items Forever added.
- **Cross-check:** ItemSparse's ItemSet column against ForeverDB's piece lists. They agree for every set but one (see
  below).

## Counts (build 1.60.1.71309)

227 sets in 15 groups, 1268 pieces; 621 pieces have a source in the tip, 647 have none (PvP rank gear, the AQ and
Naxxramas tiers and the quest sets: neither the dungeons data nor ForeverDB says).

## Decisions and limits

- **Forever Tier (2098 to 2115):** 18 sets, 108 pieces (items 280xxx). No table the generator reads has a name for
  them (not ItemSparse, not ATT's ItemSearchName or ItemDB). They are listed without a name in the data: `ns.Item`
  asks the game (`C_Item.GetItemNameByID`, a load request once) and the window refreshes when it arrives, so a row
  reads "Item 280xxx" only until then. (The first cut named them after the set and slot; the owner's rule is to
  advertise only what exists, and those names were made up.) ForeverDB labels the kind "Forever tier"; the tab says nothing more about where they come from.
  ItemSparse's ItemSet 2111 also holds four crafted Spiritcaller pieces (276538 to 276541) that ForeverDB's list does
  not; they are not listed. Recheck both when names land.
- **Left out:** sets 1576, 1593, 1662, 1663 (ForeverDB lists bonuses but no pieces); set 1969 (Goliaths' Adaptive
  Garments: no name for any piece) and piece 278476 of Scale of the Gods (no name; the set keeps its other piece and
  says so in its tip).
- **Class by hand:** ForeverDB gives no class for the 18 dungeon sets and for 9 tier sets and the pieces are wearable by
  anyone, so `HAND_CLASS` in the generator names it (Magister's is the Mage set and so on). Nothing else is by hand but
  the category table.
- **Faction:** only the PvP sets carry a side in ForeverDB. Items classic-db or ItemSparse limit by race get a flag too.
  The Highlander's (Samuel Hawke) and Defiler's (Rutherford Twing) Arathi Basin sets have no race limit in the tables,
  so they are unflagged: the names say which side's.
- **Level:** the set's level is ForeverDB's, else its pieces' highest required level (tier sets: 60). A piece's tip says
  its own required level when it differs.
- **Level 60 "Champion" sets** (537 to 551) and the older level 55 and 58 ones share names; the list names get "(Level N)"
  added where a group has two with one name, since the saved choice is by name.

## Regenerate

```
node tools/lootbrowser-data/gen-sets.js 1.60.1.71309
```

Needs ForeverDB's `GearSets.lua` and `GearSetBonus.lua` (cache/foreverdb), the CSVs in killvalue-data's cache and
Data.lua for the same build (run gen-data.js first). It prints the counts, the pieces and sets left out for want of a
name, and any ItemSet mismatch. A new set stops it until it has a category in `CAT`.
