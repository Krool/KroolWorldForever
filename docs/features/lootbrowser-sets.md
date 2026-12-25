# Loot Browser, Sets tab (key `sets`, 2026-12-09, released in 0.43.0)

Owner, 2026-12-09: "sounds like for atlas loot we need more tabs like pvp, rep, crafting, sets/world epics, etc."
The tab follows `Catalog.lua`'s contract (docs/features/lootbrowser.md, "Tabs"). Data file:
`Features/LootBrowser/TabSets.lua`, generated, about 216 KB.

## What it shows

- **Left:** set categories under headers. Dungeons: Dungeon Set 1 (9 sets, level 58), Dungeon Set 2 (9, level 60),
  Forever's Dungeon Set 2 (9, 0.61.0), Other Dungeon Sets (17). Raids: Tier 1, Tier 2, Tier 3 (9 each), Zul'Gurub (15), Ahn'Qiraj (18). PvP: Lieutenant
  Commander and Champion (30), Field Marshal and Warlord (30), the level 60 Lieutenant Commander and Champion sets (11
  while the PvP tab still lists classic rank gear), Arathi Basin (13). Other: Forever Tier (18), Crafted Sets (15),
  Other Sets (11). The right text is the number of sets.
- **Middle:** the sets of the category, class sets by class (Warrior first, Dungeon Sets 1 and 2 too), the rest by
  level. The right text is the class ("Mage"), or the level when the set is for anyone, and "Horde" or "Alliance" for
  a faction set ("Warrior, Horde"). The tip has the class, the level and every set bonus ("3 pieces: ...").
- **Right:** the pieces in slot order (Head, Shoulder, Back, Chest, Wrist, Hands, Waist, Legs, Feet, rings, trinkets,
  weapons); the dim text under a piece is its slot. The column is the level the piece needs, blank when it needs none
  or no table says (Forever Tier). The tip says where the piece comes from: "Drops from Darkmaster Gandling in
  Scholomance.", "Made with Blacksmithing.", the PvP or Factions tab's seller and cost, "Quest: ...", or "Where it
  comes from is not known yet." A piece of a faction-only set (or an item only one side's races can use) carries the
  `a` or `h` flag, so Show Both Factions' Items hides the other side's.
- **Closed content** (common.js `CLOSED_MAPS` and `CLOSED_NPCS`: Molten Core, Blackwing Lair, Zul'Gurub, both
  Ahn'Qiraj raids, Naxxramas, the world bosses; and the Scourge Invasion) is kept and marked, not left out: a piece
  whose only source is closed gets flag `x`, a set of such pieces and a group of such sets `closed = true`, and the
  window dims them and says "Not in Forever yet". Tier 1, Tier 3, Zul'Gurub and Ahn'Qiraj are closed groups; Tier 2 is
  open (Onyxia's helms), its Blackwing Lair and Ragnaros pieces marked one by one; the four Undead Slaying sets are
  closed; Spirit of Eskhandar is open (the collar is Onyxia's) with its claws and pelt marked.

- **Forever's Dungeon Set 2** (0.61.0; owner, 2026-12-20, "Do it all"): Forever's upgrade quests for Dungeon Set 1
  (An Earnest Proposition, Just Compensation, Anthion's Parting Words, Saving the Best for Last; both factions' copies)
  give spec pieces (226xxx and 227xxx, Season of Discovery's), not classic's Dungeon Set 2. ForeverDB's set list has
  none of them; ATT lists them in `dungeons & raids/0.5 - dungeon sets.lua` under TIER_ZERO_POINT_FIVE_SETS, each
  under its class (`cl(PALADIN)`) and quest, most in a choice bundle ("Radiant Helm and Chestpiece Set"). One list a
  class, named after its classic set, in slot order; the column is blank (ATT gives no required level). A piece's tip:
  "Quest: Saving the Best for Last (in the Radiant Helm and Chestpiece choice).", "(one of 3 to choose)" for pieces a
  quest offers in one slot (the bracers), nothing more for pieces a quest gives together (the mage's). Their
  bonuses are the client's own since 0.70.1 (ItemSet and ItemSetSpell; docs/features/lootbrowser-upgrades.md, "Set
  bonuses"). Classic's Dungeon Set 2 is now closed: its pieces' only source is classic's quest (ForeverDB
  labels it Classic data, ATT's Forever lists do not have them), and their tip says Forever's quest of that name gives
  the spec pieces.

## Where it comes from

A piece takes the first of these that places it:

1. **Drops:** the dungeons data (`Data.lua`), which already joins ForeverDB, EG Link, ATT and classic-db: every boss
   or trash list (up to 4 instances) that holds it. A drop Forever added (flag `n`) that is logged from under 10 kills
   is a thin credit: left out when the piece has another drop, else the text says "logged from only N kills" (none
   does at 71309; 7 pieces lost such a credit: Quartermaster Zigris's three, Balnazzar's two, Gizrul's and Doctor
   Theolen Krastinov's).
2. **The PvP and Factions tabs** (`TabPvP.lua`, `TabFactions.lua`, read as data): their tip, without the "Part of the
   ... set" line; a tip that names no seller or quest gets "On the PvP tab under <group>." The PvP tab's `a`/`h` flag
   becomes the piece's (the Arathi Basin sets: Highlander's Alliance, Defiler's Horde).
3. **ForeverDB's own source** (`d~Boss~seen`, `v~Vendor`, `q~Quest`, `c~Profession`, `o~Object`), with "Not seen in
   Forever yet." when its flag says players have not seen it. Not for a PvP set's pieces (below).
4. **The Crafting tab** (`TabCrafting.lua`): "Made with <profession>." (the four Spiritcaller pieces).
5. **ATT by hand** (`ATT_HAND`): 277117 Savage Gladiator Shoulders (Grizzle, Blackrock Depths) and 285331 Mark of the
   Pack Leader (Humar the Pridelord, The Barrens). Each run reads ATT's file and takes the creature the item sits
   under; a change there stops the generator. Data.lua lacks both (a gen-data matter).
6. **classic-db:** the closed world bosses' loot (references followed: Eskhandar's Left Claw, Azuregos; Pelt, Lord
   Kazzak), then quest rewards (the Ahn'Qiraj and Naxxramas token quests, the Argent Dawn Gloves).
7. **A closed group's raid:** "From Zul'Gurub." (the nine Zul'Gurub trinkets, made from a doll that drops there).

- **Sets, bonuses:** ForeverDB (GPL-3.0 with an attribution term; credit line verbatim in the file)
  `ForeverDB/Data/GearSets.lua` (set id, name, kind, class mask, side, level, pieces as item, slot, source index; the
  list of sources) and `GearSetBonus.lua`. The set id is the client's ItemSet id. Kinds: dungeon, t1, t2, t3, pvp,
  forever, other; "other" is split by the hand table `CAT` in `gen-sets.js` (a set with no category stops the
  generator). A bonus the client words with "?" for a computed number reads "an unknown amount of" (Chain of the
  Scarlet Crusade's 6 pieces); any other "?" stops the generator.
- **Names, quality, level, class, race:** Forever's ItemSparse and Item tables; for an item ItemSparse lacks, the level
  from ATT's ItemDB export (`lvl`, what Forever's server sends) and the rest from classic-db's `item_template`; ATT's
  name tables (common.js) for the items Forever added.
- **ItemSparse's ItemSet column** against ForeverDB's piece lists: a named item ItemSparse adds to a set is listed
  (ItemSet 2111, The Spiritcaller's Storm: the four crafted Spiritcaller pieces 276538 to 276541, beside ForeverDB's six
  unnamed 2809xx pieces, so the set shows four slots twice). An unnamed one stops the generator.

## Counts (build 1.60.1.71309)

223 sets in 15 groups, 1246 pieces; 1127 have a source in the tip, 119 do not (108 Forever Tier, 6 Garb of
Thero-shan, 3 Rider of the Plaguelands, 284716 of Partners in Crime, 272491 that the PvP tab lacks). Closed: 360
pieces, 55 sets, 4 groups. (Before this pass: 227 sets, 1268 pieces, 621 with a source.)

## Decisions and limits

- **Forever Tier (2098 to 2115):** 18 sets, 108 unnamed pieces (items 280xxx), under Other, not Raids: where they come
  from is not known yet, and the group's tip says so. No table the generator reads has a name for them. They are listed
  without a name in the data: `ns.Item` asks the game (`C_Item.GetItemNameByID`, a load request once) and the window
  refreshes when it arrives, so a row reads "Item 280xxx" only until then. (The first cut named them after the set and
  slot; the owner's rule is to advertise only what exists, and those names were made up.)
- **PvP sets** take their source from the PvP tab only: Forever's quartermasters sell the Premier pieces, and
  ForeverDB's classic sellers for the classic ids are unseen. A PvP set none of whose pieces is on the PvP tab is left
  out: 341, 342 and 347 (the old Blood Guard's and Legionnaire's Horde sets, no seller in any source) at 71309, and the
  level 60 classic-id sets (537 to 550) too once the PvP tab stops listing classic rank gear.
- **Left out:** 1963 Inquisition Shockplate (`LEFT_OUT`: a Season of Discovery set, ATT lists its pieces at Season of
  Discovery's item levels, no Forever source); sets 1576, 1593, 1662, 1663 (bonuses but no pieces); set 1969
  (Goliaths' Adaptive Garments: no name for any piece) and piece 278476 of Scale of the Gods (no name; the set keeps
  its other piece and says so).
- **Garb of Thero-shan** has no source in any table here: "Where it comes from is not known yet." Not guessed.
- **Class by hand:** ForeverDB gives no class for the 18 dungeon sets and the pieces are wearable by anyone, so
  `HAND_CLASS` in the generator names it (Magister's is the Mage set and so on).
- **Faction:** the PvP sets carry a side in ForeverDB; the Arathi Basin sets take theirs from the PvP tab, and items
  classic-db or ItemSparse limit by race get a flag too. A set whose pieces all share a side says it.
- **Level:** the set's level is ForeverDB's, else its pieces' highest required level (tier sets: 60).
- **Two sets with one name in a group** get "(Level N)" added to the list name, since the saved choice is by name.
- **Not decided here:** Twilight Trappings (Silithus cultists, AQ war era) and the Zul'Gurub crafted sets (their
  patterns or materials may need Zul'Gurub) are shown open.

## Regenerate

```
node tools/lootbrowser-data/gen-sets.js 1.60.1.71309
```

`setbonus.js` reads ForeverDB's two set files and the client's ItemSet and ItemSetSpell tables (CSVs in killvalue-data's
cache, needed for each new build), for this generator and for gen-upgrades.js (what a swap does to the set
you wear, docs/features/lootbrowser-upgrades.md, "Set bonuses").

Needs ForeverDB's `GearSets.lua` and `GearSetBonus.lua` (cache/foreverdb), the CSVs in killvalue-data's cache, ATT's
cache, and Data.lua, TabPvP.lua, TabFactions.lua and TabCrafting.lua for the same build: run gen-data, gen-crafting,
gen-factions and gen-pvp first. It prints the counts, where the pieces' sources came from, the closed pieces and sets,
the thin credits, the sets and pieces left out and why, the pieces ItemSparse adds, and every piece placed by a late
source (crafting, ATT, classic-db, the Factions tab). A new set stops it until it has a category in `CAT`.
