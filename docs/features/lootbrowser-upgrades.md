# Loot Browser: Upgrades tab (2026-12-09, held with the feature)

Owner, 2026-12-09: "maybe another tab for searching for upgrade? like level bands around your current
level and you select slot and stats you want. could guess based on the stats they are wearing."

Files: `Features/LootBrowser/Upgrades.lua` (the tab), `TabUpgrades.lua` (generated data),
`tools/lootbrowser-data/gen-upgrades.js`, `tools/test/lootbrowser/tab_upgrades.lua`. The window calls
`ns.RefreshUpgrades(frame, query)` and lays out the three lists it returns (docs/features/lootbrowser.md,
"Tabs"). Advice only: nothing is equipped, bought or used from here.

## What it shows

- **Left, Slots**: Head, Neck, Shoulder, Back, Chest, Wrist, Hands, Waist, Legs, Feet, Finger, Trinket,
  Main Hand (one-handers, main-hand-only and two-handers), Off Hand (one-handers when the class dual wields,
  off-hand-only, shields, held items), Ranged (bows, guns, crossbows, thrown, wands, relics). The right text
  is the item level you wear there (the lower of the two for Finger and Trinket), a dash when the slot is empty.
- **Middle, Levels and Stats**:
  - Levels: Your Level (L-5 to L), Next 3 Levels (L-5 to L+3, the default), Next 5, Next 10, Any Level.
    L is `UnitLevel("player")` (1 when the game answers with a secret). One click.
  - Stats: "From Your Gear" first, then Strength, Agility, Stamina, Intellect, Spirit, Armor, Attack Power,
    Spell Damage, Healing, Mana Per 5 Sec, Critical Strike, Hit, Defense, Dodge Parry Block, Weapon Damage
    Per Second. A check mark is a stat that counts. Resistances are left out (they matter at the end of the
    game; the stat table does give them if the owner wants a row).
- **Right**: the slot's items with a required level in the band that the class can use and whose gain over
  what you wear is above zero, best first (ties: higher level first). Row: `<level> <name>`, the source in
  the dim column, the gain in the right column in green (`+12`), the owned check mark (`ns.Owned`). The
  tooltip is the item's own, then "Gain", what it is compared with, each stat it or your worn piece has
  ("Strength: 4 (you have 4)"), the level, a note when the class wears the kind only from a later level, and
  every source you can use (with the chance for a drop, the zone for a quest or vendor, the faction).
  Items the game has not sent yet are listed last with "..." and cost nothing until they arrive.
- The hub-search box filters the right pane by name (all words).
- Choices are saved in `ns.db.up` = `{ band, slot, stats = { [key] = true }, guess }`.

## The stat guess

The first time (and whenever "From Your Gear" is on, which is the default), the chosen stats are computed
from what you wear on every equipment slot (1 to 3, 5 to 18): each stat's total across the worn items times
its weight, as a share of all of them. A stat carries the gear when its share is 12% or more (at most five;
the largest is always taken). Armor is left out of the guess (it goes with the class's armor type, not a
choice). The guess follows the gear: it is recomputed on every refresh and on equipment changes until you
click a stat (which turns the guess off and keeps the stats you have). Clicking "From Your Gear" returns to it.
When nothing worn gives a number (a new character) the class's usual stats are used and the tooltip says so
(`CLASS_STATS` in Upgrades.lua).

## The score

Score = sum over chosen stats of weight x value. Weights (points of Strength per point of the stat):
Strength, Agility, Stamina, Intellect, Spirit 1; Armor 0.1; Attack Power 0.5; Spell Damage and Healing 1
(a spell power item gives both); Mana Per 5 Sec 2; Critical Strike, Hit, Dodge Parry Block 3 per unit;
Defense 1.5; Weapon DPS 5 per point. They are a guess at relative worth, the same for every class: the
choice of stats is what makes it yours. The gain is the item's score minus the score of what you wear in the
slot (for Finger and Trinket the lower of the two; an empty slot scores 0). Compare with ForeverDB's finder
weights (`ns.weights` in its Gear.lua) if the owner wants per-spec weights.

## Where the stats come from (read at run time, not shipped)

1. `C_Item.GetItemStats(link, table)` on the item's link (`C_Item.GetItemInfo(id)` gives the link once the
   client has the item). Names mapped: `ITEM_MOD_*_SHORT` for the primary stats, attack power, spell damage,
   spell healing, spell power, crit, hit (any variant; the largest), defense, dodge, parry, block, mana
   regeneration, damage per second, and `RESISTANCE0_NAME` (armor). The same keys ForeverDB's addon reads
   (Auto.lua), so they exist in Forever's client.
2. Stats the table leaves out: the item tooltip's "Equip:" lines (`C_TooltipInfo.GetItemByID`, and
   `GetInventoryItem("player", slot)` for what you wear). Matched by plain phrases (attack power, damage and
   healing, healing, spell damage, mana per 5, critical strike, chance to hit, dodge, parry, block, defense;
   the first number in the line), only for a stat the table did not give, and never a line with "against",
   "when", "while" or "chance to ... on". Every text is checked with `issecretvalue` before use.
3. Unsent items: `C_Item.RequestLoadItemDataByID`, at most 40 per pass and each id once. The tab registers
   `GET_ITEM_INFO_RECEIVED` and `ITEM_DATA_LOAD_RESULT` (lazily, when first shown), and a run of arrivals
   makes one `C_Timer.After(0.3)` refresh, which asks for the next 40. `PLAYER_EQUIPMENT_CHANGED` and
   `PLAYER_LEVEL_UP` refresh the same way. No ticker.

A random-suffix item ("of the Bear") is scored on its base stats: the data has the base item only.

## Who can use what (the class table)

From ForeverDB's `ns.prof` (Data/Gear.lua: the armor and weapon kinds each class may use in Forever, and
from which level), copied into the data as `prof[CLASS] = { a, w, dw }`:

| Class | Armor (from level) | Weapon subclass (from level) | Dual wield |
| --- | --- | --- | --- |
| Warrior | cloth, leather, mail 1; plate 40; shield 1 | axes, maces, swords (1h and 2h), daggers, fist, staves, bows, guns, crossbows, thrown 1; polearms 20 | 20 |
| Paladin | cloth, leather, mail 1; plate 40; shield 1 | axes, maces, swords (1h and 2h) 1; polearms 20 | no |
| Hunter | cloth, leather 1; mail 40 | axes, swords (1h and 2h), daggers, fist, staves, bows, guns, crossbows, thrown 1; polearms 20 | 20 |
| Rogue | cloth, leather 1 | daggers, fist, 1h swords, 1h maces, bows, guns, crossbows, thrown 1 | 10 |
| Priest | cloth 1 | 1h maces, staves, daggers, wands 1 | no |
| Shaman | cloth, leather 1; mail 40; shield 1 | 1h and 2h axes, 1h and 2h maces, staves, daggers, fist 1 | no |
| Mage, Warlock | cloth 1 | 1h swords, staves, daggers, wands 1 | no |
| Druid | cloth, leather 1 | 1h and 2h maces, staves, daggers, fist 1; polearms 20 | no |

(The exact list is in the generated file's `prof` table; the table above is a reading of it.) Rings, necks,
trinkets, cloaks and held items (armor subclass 0 or those slots) fit everyone. Relics: Paladin libram,
Druid idol, Shaman totem. Fishing poles are never an upgrade. `AllowableClass` (a bitmask) limits an item
when it does not list all nine classes. An item is listed when its required level is in the band and the
level its class wears the kind from is no higher than the top of the band (a warrior sees a level-28 plate
helm in "Next 10 Levels" from level 30, with the note "wears this kind from level 40").
The other faction's sources are hidden unless Show Both Factions' Items is on (`ns.Hidden`, per source);
a pure world drop (`w`) follows Show World Drops. An item with no known source is listed with "Source unknown".

## The data (`tools/lootbrowser-data/gen-upgrades.js <build>`)

```
node tools\lootbrowser-data\gen-upgrades.js 1.60.1.71309
```

Local files only (nothing is downloaded; `common.js`'s fetch stays off); the downloads are read as text:

- ForeverDB's `Data/GearSources.lua` (`ns.gfItemText`: `id(base 36)|name|groups|flags|side|twin|limit|sources`;
  sources joined by `~`, fields by `^`: `q` quest, `V` vendor (name and spot in `ns.gfVendor`), `d` dungeon or
  raid boss (instance in `ns.gfInst`), `m` creature drop, `R` rare, `w` world drop, `x` container, `o` object,
  `c` crafted, `p` PvP rank, `r` reputation (0 Hated .. 7 Exalted); labels `s` seen in Forever, `c` clue, `f`
  Forever client, `k` Classic data) and `Data/Gear.lua`'s `ns.prof`. 8,363 items; every source shape is
  checked by field count and the generator throws on one it does not know.
- Forever's Item and ItemSparse tables (killvalue-data's cache): name, quality, RequiredLevel, InventoryType,
  AllowableClass, class and subclass. Items the client lacks (about 3,900 of the finder's) come from ATT's item
  export (`.config/exports/ItemDB.lua`: class, subclass, slot, level), then classic-db's `item_template`.
- Loot Browser's own `Data.lua`: every boss and rare drop of uncommon or better equippable gear becomes a
  `d` source when GearSources lacks it (1,032 sources, 565 items GearSources did not have).

Kept: quality uncommon or better, an equipment slot above, armor or weapon. Per item up to 4 sources, ordered
quest, vendor, crafted, boss, creature, rare, container, object, reputation, PvP, world.

`ns.TabData.upgrades = { build, col, colTip, search, note, credits, prof, items = { [id] = "<quality><name>" },
info = { [id] = "level;slot;kind;mask;sources" } }`. The header of the file has the exact shape. No `groups`
field, so it is not a catalog (Catalog.lua) and run.js only checks its build.

Counts for 1.60.1.71309: 7,996 items (3,639 uncommon, 3,388 rare, 969 epic), 742 KB. Levels: 1,016 under 20,
1,510 at 20 to 39, 2,912 at 40 to 59, 884 at 60. 985 are class-limited. 508 have no known source. Of the
9,201 candidates, 857 were poor or unnamed, 346 not gear, 2 had no level anywhere.
Sources of the item rows: 3,768 from ItemSparse, 2,910 from ATT, 1,318 from classic-db.

Credits (in the file's header and the tab's footer tooltip): ForeverDB.net (GPL-3.0 with its attribution term,
NOTICE.txt), AllTheThings (MIT), cmangos classic-db (GPL-3.0). README's License section already lists them.

## Needs a check in the game

Not verifiable outside the client (the suite stubs `C_Item`, `C_TooltipInfo`, `C_Map`):

1. What `C_Item.GetItemStats` returns for crit, hit, attack power and spell damage on a real Forever item:
   a rating (14 for about 1%), a percent, or nothing (then the tooltip lines supply it). The weights for
   Critical Strike, Hit and Dodge Parry Block (3) assume about a percent; if it is a rating they overweight
   and want 0.2 to 0.3. `/dump C_Item.GetItemStats(GetInventoryItemLink("player", 1))` shows it.
2. The wording of Forever's "Equip:" lines and the shape of `C_TooltipInfo.GetItemByID(id).lines[i].leftText`
   (and `ITEM_SPELL_TRIGGER_ONEQUIP`). The parser is a handful of `find`s in `EquipLine`.
3. `GetInventoryItemLink` and `GetInventoryItemID` are not in forever-api.json (the doc list has no global
   inventory calls; Fishing and Least Valuable already use `GetInventoryItemID`). Both are called under pcall;
   if the link is missing the tab falls back to the item id's link, and worn stats read empty.
4. `C_Item.GetDetailedItemLevelInfo(link)`'s first value as the worn item level in the left column.
5. `C_Map.GetMapInfo(uiMapID).name` for the zone beside a quest or vendor (ForeverDB's map ids are the
   modern ones: 1431 is Duskwood).
6. Whether `RequestLoadItemDataByID` for 40 ids at once is fine (no throttle seen in other features).
7. Whether the three-event refresh settles quickly on a slot with hundreds of candidates ("Any Level").

Not done: resistances, per-spec weights, set bonuses and enchants on worn gear, comparing a two-hander with
a pair of one-handers, hiding two-handers for a class that wears a shield in the off hand.
