# Loot Browser: Upgrades tab (2026-12-09, released with the feature in 0.43.0)

Owner, 2026-12-09: "maybe another tab for searching for upgrade? like level bands around your current
level and you select slot and stats you want. could guess based on the stats they are wearing."

Files: `Features/LootBrowser/Upgrades.lua` (the tab), `TabUpgrades.lua` (generated data),
`tools/lootbrowser-data/gen-upgrades.js`, `tools/test/lootbrowser/tab_upgrades.lua`. The window calls
`ns.RefreshUpgrades(frame, query)` and lays out the three lists it returns (docs/features/lootbrowser.md,
"Tabs"). Advice only: nothing is equipped, bought or used from here.

## What it shows

- **Left, Slots**: All (0.71.0; owner, 2026-12-25: "lets add an All category for gear filter. only load the top ones from
  other categories"): the best 5 of every slot (`EACH`) under the slot's name, the slot with the biggest gain first, with a
  last row ("12 more for Head...") that opens the slot; its count is the slots' together. Then Head, Neck, Shoulder, Back, Chest, Wrist, Hands, Waist, Legs, Feet, Finger, Trinket,
  Main Hand (one-handers, main-hand-only and two-handers), Off Hand (one-handers and off-hand-only weapons
  when the class dual wields, shields, held items), Ranged (bows, guns, crossbows, thrown, wands, relics).
  The right text is how many items in the band beat what you wear for your stats (green; a dim 0 when none do; blank
  when there is nothing to count; "..." until the slot is read; a dim dash on Off Hand while you wear a two-hander). The tooltip names what you wear there with its item level.
- **Middle, Levels and Stats**:
  - Levels: Your Level (L-5 to L), Next 3 Levels (L-5 to L+3, the default), Next 5, Next 10, Any Level.
    L is `UnitLevel("player")` (1 when the game answers with a secret). A band is kept within 1 and 60:
    at level 1 "Your Level" reads 1 and "Next 3 Levels" 1-4; at 60 "Next 10 Levels" reads 55-60.
  - Stats: "From Your Gear" first, then Strength, Agility, Stamina, Intellect, Spirit, Armor, Attack Power,
    Spell Damage, Healing, Mana Per 5 Sec, Critical Strike, Hit, Defense, Dodge Parry Block, Weapon Damage
    Per Second. A check mark is a stat that counts. Resistances are left out.
- **Right**: the slot's items listed in the band that the class can use, that you do not wear already, and
  whose gain over what you wear is above zero, best first (ties: higher level first). Row: `<level> <name>`,
  the first source in the dim column, the gain in green (`+12`), the owned check mark (`ns.Owned`). The
  tooltip (gold title, like the other tabs) is the item's own, then "Gain", what it is compared with, each
  stat it or your worn piece has ("Strength: 4 (you have 4)"), the level it needs (or "No level needed.
  Listed with level 17 gear."), a note when the class wears the kind only from a later level, and every
  source you can use with its chance, zone and faction (a creature's: "Drops from Fernfeather (rare) in
  Zephras Isle"). A source only Classic's data has is grey with
  "(Classic data, not seen in Forever yet)". A plain click opens the item's boss on the Dungeons tab when one
  drops it (Window.lua).
  Items the data has no stats for and the game has not sent yet are one dim row, "Loading N more items from the game...".
  With Buyable on (docs/features/lootbrowser.md) the dim column is the auction price instead of the source, an item counts
  whatever its sources (the auction house is one), and the tooltip adds the price and when it was seen.
- An empty list says why: no stat picked; nothing matches the search; nothing in the band (and which wider
  band has items, with the count); nothing better among N items; or a two-hander fills the off hand.
- The search box filters the right pane by name (all words).
- Choices are saved in `ns.db.up` = `{ band, slot, stats = { [key] = true }, guess, weights }`; `weights` is
  "talents", a spec key from SpecWeights.lua, or nil (the Stats pane's choice scores). They are account-wide: a
  spec another class's character saved counts as "talents".
- **On item tooltips (0.51.0, `ns.SwapLines`, Tooltip.lua).** Owner, 2026-12-16: "when hovering gear to
  replace my gear, can we show the point value of the swap?" Every item tooltip (GameTooltip under the
  General page's Tooltip Lines, and chat links) for gear your class can wear gets one line first:
  "Upgrades: +151 points", green, or red for a loss, with the spec's name or "your stats" on the right. It
  is the tab's own score: the same choices (`Prepare`, which the tab uses too; a tooltip never writes the gear
  guess into `ns.db.up`), the hit cap, what you wear read fresh on each hover (the stats of worn items stay
  cached by link). The item's stats come from the tooltip's own link, so a random suffix counts, and its
  "Equip:" lines from the tooltip's data. Its slot and kind come from the data's line when Upgrades lists it
  (its class limit too), else from `GetItemInfoInstant` and its level from `GetItemInfo`; a bag, shirt,
  tabard, ammo or quiver has no line. A one-hander scores in the hand it gains most in ("..., off hand"
  when that is the off hand, where your class must dual wield), of the hands you can use now: before your
  class dual wields it is the main hand, even at a loss (0.68.2). A two-hander against two weapons shows both
  hands' damage a second, each part at its hand's worth. An off-hand item while you wear a
  two-hander says "Upgrades: you wear a two-handed weapon". Gear your class wears later says "(level 40)".
  No line for the item you wear (its link is worn in that slot), for gear your class cannot wear, or with no
  stat picked. Shift adds "Compared with ..." and each stat's line, as the tab's own tooltip has them. A set
  bonus the swap breaks or completes gets its own line without Shift (Set bonuses, below).
  Setting: Show Upgrade Points On Tooltips (`upTip`, on). It builds no index: a bag full of hovers reads
  only the hovered item.

## Which items count

- Level: an item is in a band by its listed level: the level it needs, or for one that needs none (1,686
  items, mostly quest rewards), the level its quest starts (ForeverDB's, else Classic's MinLevel), else its
  item level less 5 (38 items).
- Class: ForeverDB's `ns.prof` (below), the item's AllowableClass, and for a reward of class-only quests
  that class (Classic's RequiredClasses).
- Faction: a source of the other faction is hidden unless Show Both Factions' Items is on. Show World
  Drops is about the boss lists: Upgrades lists world drops whatever it says.
- Crafted gear that binds when picked up: only when you have the profession
  (`C_SkillInfo.GetSkillLineInfoByID` on the Classic and Forever skill lines: Alchemy 171/2937,
  Blacksmithing 164/2938, Enchanting 333/2940, Engineering 202/2941, Leatherworking 165/2945, Tailoring
  197/2948), with a line when your skill is short of the recipe's. Bind-on-equip crafted gear is for
  everyone.
- Weapons: a two-hander is compared with your main and off hand together; a one-hander with the main hand.
  An off-hand weapon (one-hander or off-hand-only) needs the class's dual wield level. With a two-hander
  worn, Off Hand lists nothing and says why.

## The stat guess

The first time (and whenever "From Your Gear" is on, the default), the chosen stats come from what you wear
on every equipment slot (1 to 3, 5 to 18): each stat's total times its weight, as a share of all of them. A
stat carries the gear from a 12% share (at most five; the largest always). Armor (it goes with the class)
and weapon damage (it goes with the weapon) never lead the guess; when the top stat is Strength, Agility or
Attack Power, weapon damage is added. The guess follows the gear until you click a stat. With nothing worn
that gives a number, the class's usual stats (`CLASS_STATS`) are used, with the same weapon rule.

## The score

Score = sum over chosen stats of weight x value. Weights (points of Strength per point of the stat):
Strength, Agility, Stamina, Intellect, Spirit 1; Armor 0.1; Attack Power 0.5; Spell Damage and Healing 1
(spell power gives both); Mana Per 5 Sec 2; Health Per 5 Sec 0.5; Critical Strike 1 per rating point (14 is
1%); Hit 1.5 per rating (10 is 1%); Dodge Parry Block 1 per rating (12, 15 and 10 are 1%); Block Value 1;
Expertise 1.5 per rating; Defense 1.5 per skill point; Weapon DPS 5. Forever's items give crit, hit and avoidance as rating (ItemSparse stat 32 and its kin: 845
of 1,065 crit items give 14 per old 1%). The same weights for every class: the choice of stats is what
makes it yours. The gain is the item's score minus the score of what it would replace (for Finger and
Trinket the lower of the two; an empty slot scores 0).

**Hit counts up to the cap (0.50.2).** Owner, 2026-12-16: "are you overcalculating hit? i see mask of unforgiven
with 151 points higher but i dont see why". Forever's Mask of the Unforgiven is 13 Stamina, 14 crit rating, 20 hit
rating and 6 defense (ForeverDB's Gear.lua). The units were right: WoWSims for Forever counts 10 hit rating and 14
crit rating to 1% (`base_stats_auto_gen.go`), as Upgrades does. The weight was the trouble: a spec's hit weight is
its worth below the cap (WoWSims measured Arms and Fury 2H at the 8% cap: "Hit is its value below it"), so 20 hit
came to 155 points by Retribution's or Enhancement's weights (7.76 and 7.7 a point) whatever hit the player had.
Now:
- Your hit comes from the game as Forever's character sheet adds it (`PaperDollFrameStats.lua`, Camelot):
  `GetCombatRatingBonus(CR_HIT_MELEE)` + `GetHitModifier()`, ranged for a hunter, spell
  (`CR_HIT_SPELL`, `GetSpellHitModifier`) when the weights are a caster's or a healer's, or the stats picked
  lead with spell damage or healing. The rating 1% takes is `GetCombatRating / GetCombatRatingBonus`, else 10.
  When the game cannot say (an error, a secret), the hit on your worn gear stands in, without talents.
- The cap: 8% for melee and ranged (WoWSims' number), 16% for spells (Classic's spell cap against a raid boss).
  The room a slot has is the cap less your hit without the slot's item; the candidate and what you wear there
  each count their hit only up to it (two hands share it). So swapping one hit piece for another past the cap
  gains nothing for hit, and a piece whose hit would pass the cap counts only the part below it.
- An item's tooltip splits the gain by stat ("Hit: 20 (you have 0), +155"), and says how much of its hit counts
  when the cap cuts it ("Your hit is 7.0% and the cap 8%: 10 of its 20 hit counts.").
- Not done: the cap against same-level creatures (5% for melee in Classic), which levelling meets more often
  than a raid boss; weapon skill; Forever's own per-class cap text (`CR_<CLASS>_HIT_CAP_TOOLTIP`, a client string).

## Spec weights (0.47.0)

Owner, 2026-12-13: "add another meta sort category on loot that looks at dominant tree and uses like something
like icy veins or some consensus best stat priorities for classes? maybe weighting for each stat that comes from
whatevers considered top dps or top healing or top tank basically". Icy Veins and Wowhead stay out (their terms
forbid bulk copying). The weights come from WoWSims for Forever (github.com/wowsims/forever, MIT), the
simulator built for this game: its stat weight presets, measured at level 60 on pre-raid gear.

- **The pane:** a Weights section between Levels and Stats. "From Your Talents" (right: the spec it picks, or
  "None Yet"), then each spec of your class in tree order with its role (Damage, Healing, Tank). Druid's Feral
  tree is two rows, Feral Cat and Feral Bear; its talents pick Cat. With weights on, each stat row shows its
  weight instead of a check mark, and its tooltip what a point is worth. Ticking a stat or From Your Gear
  leaves the weights. An item's tooltip says the gain's unit ("In points of Attack Power, by Fury's weights.").
- **The score:** weight x value over every stat the spec weighs, in the spec's unit: Attack Power for melee,
  Agility for hunters, Spell Damage for casters, Healing for healers, Stamina for tanks (each preset divided by
  that stat's weight). Weapon DPS is weighed by the hand it goes in (main hand, off hand, ranged slot), and a
  two-hander is compared with the main hand at the main hand's worth plus the off hand at the off hand's.
  Fury switches to its two-hander weights while you wear a two-hander.
- **The talents:** Forever's three trees are groups of one trait tree; Upgrades reads them the way the game's
  talent window does (Blizzard_PlayerSpells, `Camelot/ClassTalents`, forever branch): config
  `C_ClassTalents.GetActiveConfigID()` (else `C_SpecializationInfo.GetCombatConfigIDForSpecGroup` of
  `GetActiveSpecGroup()`), tree `C_Traits.GetConfigInfo(config).treeIDs[1]`, the trees
  `GetGroupDisplayInfoByTreeID` sorted by `orderIndex`, points `GetGroupCurrencyInfo(config, groups)`'s
  `currencyInfos[1].spent`. The most points wins (a tie: the earlier tree). `GetSpecialization` names only the
  class in Forever. Refreshes on `TRAIT_CONFIG_UPDATED`, `PLAYER_TALENT_UPDATE`, `ACTIVE_COMBAT_CONFIG_CHANGED`.
  Before the first point From Your Talents scores by the gear guess and says so. Forever's trees are the
  classic ones in the classic order (TraitNodeGroupDisplayInfo against SkillLine at 71309; the generator's
  header lists them). Not seen in game yet: that the read names the right tree.
- **Which preset:** Arms, Fury (dual wield; Fury 2H with a two-hander), Protection Warrior (Balanced),
  Retribution (Unsealed Wrath, WoWSims' default), Beast Mastery and Marksmanship (Turret: the ranged set),
  Survival (Weave, measured on its Survival build), the rogue's Assassination, Combat (Sinister Strike) and
  Subtlety, Discipline and Holy (single-target healing), Shadow, Elemental, Enhancement, Balance, Feral Cat
  and Feral Bear. WoWSims has none yet for Mage, Warlock, Holy and Protection Paladin, and Restoration Druid and
  Shaman: casters take Balance, Elemental and Shadow averaged; healers the two priest healing presets
  averaged (which WoWSims set by hand, not measured); Protection Paladin Protection Warrior's. Each says so in
  its tooltip.
- **Health per 5, block value and expertise (0.65.0).** Owner, 2026-12-21: "i feel like i should get some weight to
  hp per 5 on protection warrior? i dont see it in the stat list for loot browser", then "are there other missing
  stats we should be including?". All three were in WoWSims' presets and dropped because Upgrades had no stat for
  them. Forever's ItemSparse at 71427 gives health per 5 (stat 46) on 32 items, about a dozen of them levelling gear
  (Raven Hill Crest, Souvenir Sea Shell, Knucklebound Thimble, Enduring Chain Vest, Silverrune Greaves, Bloodsport
  Band), block value (48) on 12 (Clobrok's Block Rock, Sawyer Family Seal, The Immovable Object) and expertise
  (37) on 7 (Dwarven Tree Chopper, Servomechanic Sledgehammer, the Signets of Vigilance). Protection Warrior's
  worth per point, in Stamina: health per 5 0.061 (WoWSims measures a boss fight, where health back is slow
  next to a hit), block value 0.696, expertise 1.791; Feral Bear's health per 5 0.047 and expertise 1.935; the
  melee specs' expertise 0.64 (Survival) to 5.45 (Retribution) Attack Power. Like hit, expertise is weighed at
  its worth below its cap, which Upgrades does not model. A shield's own block value is not an item stat and is
  not counted. The stats pane's fixed worths (points of Strength): Health Per 5 Sec 0.5, Block Value 1,
  Expertise 1.5 (as Hit).
- **What it cannot count:** haste, armor penetration, spell penetration, feral skill and the sim's physical damage
  bonus (each spec's tooltip lists its own). Haste is on 4 of Forever's items, armor penetration on none.
  Spell penetration (stat 47, 24 items, nearly all level 60 raid and PvP gear) stays out on purpose: WoWSims'
  boss resists, so it weighs a point at up to 2.49 spell damage (Shadow), and the mobs a player levels on mostly
  do not resist. Also not read (ItemSparse 71427 and the on-equip spells): resistances (about 450 items, end
  game), weapon skill (stats 90 to 98, 8 items, no WoWSims weight), attack power against one creature type
  (about 25 items), run speed, stealth, profession skills, one spell's bonus, and armor or trinket procs. Hit counted in full until 0.50.2; it now counts only below the cap
  (The score, above). A hunter's ranged AP items count as AP (melee plus ranged weight), and each school's spell
  damage at the sim's worth for it (0.47.2: see the Equip lines above); dodge's weight stands for Dodge,
  Parry, Block.
- **The data:** `node tools\lootbrowser-data\gen-specweights.js <commit>` writes `SpecWeights.lua` from the
  presets at a pinned commit (b493565, 2026-12-13; WoWSims changes daily). Credit: the tab's footer, NOTICE
  and README.

## Chance on hit (0.53.0)

Owner, 2026-12-17, after The Unstoppable Force showed +266 over Princess Theradras' Scepter and neither weapon's
"Chance on hit:" counted: "we should try to account for proc on hit effects a little right? im not sure how best to
do it but it seems worth doing".

- **What a proc gives, on average over a fight** (`tools/lootbrowser-data/procstats.js`, written by gen-upgrades.js as
  `proc[id] = "dps=2.8,ppm=1"`): damage a second (direct damage, life drain, damage over time, and a spell the proc
  triggers, times the procs a minute, over 60); melee haste in percent (a haste buff times its uptime; an extra attack
  as the share of swings it adds, procs a minute x the weapon's speed / 60); and a buff's stats on the wielder times
  its uptime, `1 - e^(-rate x duration / 60)` (a proc refreshes the buff).
- **Amounts are Forever's own** (ItemEffect TriggerType 2, ItemXItemEffect, SpellEffect, SpellMisc, SpellDuration):
  Forever changed many. Princess Theradras' Scepter wounds for 168 (Classic's 160, and the tooltip in game says 168),
  the Fiery War Axe's Fireball averages 262 (Classic's 176), Hammer of the Northern Wind's Frostbolt 50 (Classic's 25).
- **The rate is not in the client's tables.** classic-db's `item_template.spellppmRate` where it has one (52 of
  Classic's 235 chance-on-hit spells; 50 of Forever's 455 proc spells match one), else 1 a minute. cmangos falls back
  to 1.8% x the weapon's speed a main-hand hit (1.08 a minute) when an item has none. Forever's own rates are unknown.
- **The score** (`ProcScore`, Upgrades.lua): a proc counts only for a weapon you swing, that is, when the spec weighs the
  hand's weapon damage (`dps`, `dpsOff`, `dpsRanged` above 0: not a caster's or healer's, not a Beast Mastery hunter's
  melee) or when Weapon Damage Per Second is ticked. Then:
  - damage a second at 3/4 of a point of main-hand weapon DPS (`PROC_SHARE`; ranged: the ranged weapon's). Weapon
    damage gains crits, talents and extra swings that a proc's spell mostly does not. Not the off hand's lower worth:
    a proc does not lose the off hand's half damage.
  - haste and extra attacks: that share more swings of the weapon, its DPS plus your attack power / 14
    (`UnitAttackPower`, ranged for the ranged slot), at the hand's worth.
  - a buff's average stats at the weights of those stats (crit percent as rating, 14 a percent).
  What you wear counts the same way, so a worn Scepter's 2.8 damage a second is part of what a new weapon must beat.
- **The tooltip** (the tab's and Shift on an item): "Chance On Hit: 2.8 damage a second, 1 proc a minute (you have
  none), +30", or grey "not counted, Elemental does not fight with this hand" / "not counted without Weapon Damage Per
  Second".
- **Counts at 71427:** 448 items have a chance on hit, 342 give something above (181 of them are Upgrades candidates).
  Left out, scoring nothing: stuns, slows, fears, silences, disarms; the target's armor (Annihilator, Bonereaver's
  Edge), resistances or spell damage taken lowered; heals, mana and rage; summons; hit (its cap is the player's);
  "Equip: chance on hit" auras (Hand of Justice: an equip spell, not a chance-on-hit one).
- Not checked in game: the rates, and that `UnitAttackPower` answers outside combat.

## With and without the hit cap (0.72.0)

Owner, 2026-12-30: "when we have hit cap issues, or any cap issues, we need to show upgrade value with and without the cap
concern". Each swap is scored a second time with no cap, what you wear included (`BaseBoth`, `NoCap`), against the same ring or
trinket. Where the two differ, the list shows "+29 (+44)", its tooltip "Without the hit cap: +44", and an item's tooltip
"Upgrades: +29 points (+44 without the hit cap)". Order and what is listed still go by the capped gain, so an item that is an
upgrade only without the cap is not in the list; its own tooltip shows both. Hit is the only cap Upgrades models (not expertise).

## Weapon speed for Enhancement (0.72.0)

Owner, 2026-12-30: "the loot browser doesnt take into account any value for slow attack speed for my enhance shaman. not sure
how to incorporate". At the same damage a second, swings and the Windfury they set off are worth the same at any speed.
Stormstrike is not: every 8 seconds it hits for the weapon's damage (100%, so DPS x speed), and it can set off Windfury too.
`SpeedScore` (Upgrades.lua) has the formula; its amounts are the client's, its rules WoWSims' (sim/shaman at b493565).

- **Worked out, not measured.** WoWSims has no weight for speed, and its test results cover too few weapons, nearly all 3.5 to
  3.7 speed, to check it. Its weights were measured with The Unstoppable Force (3.6 in Forever, 3.8 in Classic), so a 3.6 weapon scores as before.
- **Size:** a second slower at 50 DPS is worth 44 points with Stormstrike, 71 with Windfury Weapon rank 4 too (before your own
  attack power, which adds to it): 3 to 5 points of weapon DPS.
- **Counts only** with Enhancement's weights in use, in the main hand, once Stormstrike is known; Windfury once a rank is known
  (whatever imbue is up). Other specs with instant weapon strikes (Arms, Retribution, rogues) are not done.
- **Speeds:** `speed` in TabUpgrades.lua: ItemSparse's ItemDelay, else classic-db's (the client's table lacks 674 of the 1,131 melee
  weapons Upgrades lists; of 803 in both, Forever changed 49). 192 are in neither: read off the game's tooltip once it is
  loaded, and scored as 3.6 until then.
- Left out: Windfury's 1.5 second cooldown, Flurry, and the attack power a two-hander gets more of from Stormstrike.

## Set bonuses (0.70.0)

Owner, 2026-12-24: "in the gear compare score, it doesnt know about set bonus breaking like taking off my 3 piece
elements set for jumanza grips for healing". The score was the items' own stats: The Elements' 18 healing at 3 pieces
left with the gauntlets and nothing said so.

- **The swap** (`SetSwap`): the pieces of each set you wear, less what comes off (both hands for a two-hander), plus the
  new item. Every bonus between the two counts is lost or gained, scored like an item's stats at the same weights. A
  piece of the same set in the same slot changes nothing. Of two rings or trinkets, the one replaced is the one whose
  place gains the most with its bonus counted. The tab's lists, order and counts use the same score (`Gain`, `BaseFor`).
- **Hit** a lost bonus takes with it makes room under the cap for the new item's (`LostHit`). When the game cannot say
  your hit, the stand-in counts your sets' hit beside your gear's.
- **The line**, on item tooltips without Shift since it is why the points are what they are: "Loses The Elements 3-piece
  bonus: -18, included" (red), "Adds ..." (green), "not counted" for a bonus that is no flat stat and "no points" for one
  in a stat your weights do not count (yellow). Shift and the tab's own tooltip add what each bonus says.
- **What counts:** 331 of the 723 bonuses are a flat stat you always have (`tools/lootbrowser-data/setbonus.js`, whole
  wordings only). Resistances, procs, haste, one spell's bonus and "against ..." score nothing, as on an item.
- **The data:** `sets[id] = { name, "item,item,...", "pieces;stats;text", ... }`, from ForeverDB's `GearSets.lua` and
  `GearSetBonus.lua` (what the Sets tab shows) and ItemSparse's ItemSet column. An item neither lists asks the game: its
  set id is `C_Item.GetItemInfo`'s 16th return (`setID` in the forever branch's ItemDocumentation.lua). No language in it.
- **Forever's Dungeon Set 2 (0.70.1).** ForeverDB leaves out the nine sets of the quest pieces (ItemSet 1667, 1669, 1671,
  1673, 1675, 1676, 1679, 1681 and 1778). Their names and bonuses come from the client's ItemSet and ItemSetSpell tables
  (wago.tools; owner's OK, 2026-12-25), in ForeverDB's words for the same spell on another set, else the spell's own.
  ItemSparse lacks the 144 pieces, so each class's list on the Sets tab goes with the client's set of its name. The
  server's records of all 144, in the owner's game cache (`DBCache.bin`: the set id is the 16-bit number 36 bytes from an
  ItemSparse row's end, right for 643 of 643 known pieces), name those same nine sets.
- **Checked against the client (71542):** ForeverDB's bonuses take the same number of pieces as ItemSetSpell in every
  set that has pieces (the generator stops if not). Of the 314 it words as flat stats, 311 match SpellEffect's
  numbers; two more are ratings that come to the same percent (5 hit is 0.5%, 21 crit 1.5%), and one (set 530's Attack
  Power for you and your pet) is a script there.
- **Not known:** a set only the game names, and 1969, which has no bonus in any table. A swap that touches two or more
  pieces of one says "<set>, 2 to 1 pieces: its set bonuses are not known, so not counted" (the name from
  `C_Item.GetItemSetInfo`).
- **One swap at a time:** two pieces that only together complete a bonus each score without it.
- **Mana per 5 from the data** (fixed on the way): the reader's pattern took letters only, so `mp5=` in `equip` never
  matched and Enriched Seal and Darkspear Voodoo Seal (two versions each) scored nothing for it since 0.50.0.

## Reading the slots (0.71.0)

Until 0.70.1 the game gave every candidate's stats. Any Level is over 3,700 items for a warrior: each pass asked for 70,
each batch that came scored all fifteen slots again, and each pass asked `GetItemInfo` about every item still missing,
which has the client fetch it. That is what froze the game, by the counts (docs/features/lootbrowser.md, Wide lists); it
was not profiled in game.

- **The data's stats first.** `info`'s eighth field holds what each item gives, from ForeverDB's `Data/Gear.lua`
  (`ns.gear`: ItemSparse stat ids, damage a second times ten, armor): 6,908 of 7,023 items (31 of them have none of our
  stats). An item whose slot or kind differs between ForeverDB and Forever's tables is left without (12). `DataStats` adds
  `equip` and `proc`. Checked against classic-db (71542): 2,998 of 4,212 classic items have the same primary stats, and the
  differences looked at are Forever's own changes (caster weapons with spell power and less weapon damage).
- **Then the game's, for the rows shown** (`View`): only those are asked for, 40 at a time, best first. Its numbers replace
  the data's, and a row they move or drop lets another up. In All that is at most 75 items.
- **A run** (`RunFor`) is one reading of all slots, in slices (`ReadAll`, `ns.Work`), the slot shown first. It is kept while
  its signature holds: gear, band, level, class, stats or weights, hit, attack power, professions, faction option, Buyable
  and its scan. A wish, an arrival or a click on another slot draws from it and scores nothing again.
- **A set's pieces** come from the data for an item the data knows, never from the game (`SetOf`'s `known`), for the same
  reason: `GetItemInfo` on thousands of items is what must not happen.

## Where the stats come from

1. `C_Item.GetItemStats(link, table)` on the item's link (`C_Item.GetItemInfo(id)` gives it once the client
   has the item). `ITEM_MOD_*_SHORT` names for the primary stats, attack power, spell damage, healing, spell
   power, crit, hit (any variant; the largest), defense, dodge, parry, block, mana regeneration, damage per
   second, and `RESISTANCE0_NAME` (armor).
2. Stats the table leaves out: the tooltip's "Equip:" lines (`C_TooltipInfo.GetItemByID`, and
   `GetInventoryItem("player", slot)` for what you wear), only for a stat the table did not give. Since
   2026-12-12 a line counts only when it is one of Forever's own stat wordings, matched whole from the
   start (its `TOOLTIP_ITEM_STAT_*` formats: "+N Attack Power.", "Increases damage done by magical spells
   and effects by up to N.", "Restores N Mana per 5 sec.", crit, hit, defense, dodge, parry, block chance, and
   the older spell wordings of crit, hit and spell power). Every other line scores nothing: procs (a weapon's
   "Chance on hit:" counts from the data since 0.53.0: Chance on hit, above), one
   spell's bonus ("of your Holy Shock"), a pet's or an enemy's stat, "against", "when", "while", "in
   ... areas", expertise, "damage every time you block", "Spell Damage received". A percent becomes rating
   (crit 14, hit 10, dodge 12, parry 15, block 5 per 1%; block was 10 before 0.50.3, but Forever gives 5: 14 of the 15 Classic block items checked came out at 5 a percent). "Increases healing done by up to X and damage
   done by up to Y" is healing X, spell damage Y. A school damage line ("Increases damage done by Shadow
   spells and effects by up to 21.") is that school's stat (`sdShadow` and so on; a line listed twice counts
   once). Since 0.47.2 it counts only for spells of that school: Shadoweave Mask's Shadow damage scored as
   Spell Damage for a Shaman (owner, 2026-12-13). Spec weights weigh each school (WoWSims': Elemental's Fire
   0.31 and Nature 0.69, Balance's Arcane 0.62 and Nature 0.38, Enhancement's Fire and Nature 0.69 each,
   Retribution's Holy 1.59, Shadow's Shadow 1); the specs with borrowed caster weights take their own school
   at a full point (Arcane, Fire and Frost mages; Shadow for Affliction and Demonology; Shadow and Fire for
   Destruction). Ticked Spell Damage counts the largest of your spells' schools: the spec in use (or the one
   your talents lead) if it has schools, else every school of your class's specs (`MySchools`; a Shaman's
   Fire and Nature, none for a warrior, rogue or hunter). The item's tooltip names a school that does not
   count and why; the Spell Damage row's tooltip lists the schools that do. Health back ("Restores 15 health per 5 sec.", Unbridled Leggings)
   is Health Per 5 Sec since 0.65.0 (it counted nothing from 0.45.3, and as mana before); "Increases the block value
   of your shield by N." is Block Value and "Increases your expertise rating by N." Expertise. Ranged hit and ranged attack power
   (`ITEM_MOD_RANGED_ATTACK_POWER_SHORT`) count for a hunter only. `ITEM_MOD_EXTRA_ARMOR_SHORT` (bonus
   armor) counts as armor. Every value is checked with `issecretvalue` first.
   **Equip effects from the data first (2026-12-15).** Forever's items that give a stat through an on-equip spell
   are in `TabUpgrades.lua`'s `equip[id] = "ap=14,sd=8,critp=1"`, so they score on a client in any language
   (the English lines above are read only for an item the data does not cover). Source: Forever's ItemEffect
   (TriggerType 1, on equip), ItemXItemEffect and SpellEffect (Effect 6, apply aura; aura 99 attack power, 124
   ranged attack power, 13 damage done by school mask, 135 healing done, 85 mana per 5, 30 skill 95 defense,
   52/57/290 crit, 54 ranged hit, 55 spell hit, 49 dodge, 47 parry, 51 block), minus spells that need a form
   (SpellShapeshift) or an area (SpellCastingRequirements). Percents stay percent and become rating here
   (PER_PCT). At 71427 this is 28 items: Forever's own area-themed gear and a few classic items with ranged hit or spell power. Most classic stats (crit, hit, spell power, defense...) are ItemSparse stats,
   which `GetItemStats` gives. `tools/lootbrowser-data/equipstats.js` reads the tables,
   `compare-equipstats.js <build>` checks them against the English parser: 23 of 29 items agree; the data counts the
   base of "+30 Attack Power, doubled against Mechanical units" (the parser rejects the comma), "Increases spell damage and healing by up to 18" (a wording the parser lacks) and ranged hit, which shares its table shape with one off-hand hit item (278264), counted for hunters. Andonisus (22736) has
   no stat in its spell (aura 89) and stays on the English line.
   **Then the data's line** (0.71.0, `Collect`): a stat neither the table nor an "Equip:" line named, which is one
   school's damage (stats 84 to 89) on a client that does not speak English.
3. Unsent items (the rows shown, and those the data does not know): `C_Item.RequestLoadItemDataByID`, at most 40 per pass, each id once. A run of
   `GET_ITEM_INFO_RECEIVED` / `ITEM_DATA_LOAD_RESULT` makes one `C_Timer.After(0.3)` refresh, which asks for
   the next 40. A load that fails (`success == false`) is asked for once more on the next pass, then
   dropped from the lists. `PLAYER_EQUIPMENT_CHANGED` and `PLAYER_LEVEL_UP` refresh the same way. No ticker.

## Who can use what (the class table)

From ForeverDB's `ns.prof` (Data/Gear.lua), copied into the data as `prof[CLASS] = { a, w, dw }`:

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

Rings, necks, trinkets, cloaks and held items fit everyone. Relics: Paladin libram, Druid idol, Shaman
totem. Fishing poles are never an upgrade. An item is listed when its level is in the band and the level its
class wears the kind from is no higher than the band's top (a warrior sees a level-28 plate helm in "Next 10
Levels" from level 30, with "wears this kind from level 40").

## The data (`tools/lootbrowser-data/gen-upgrades.js <build>`)

```
node tools\lootbrowser-data\gen-upgrades.js 1.60.1.71309
```

Run it after the other Loot Browser generators: it reads their files. Local files only; the downloads are
read as text, never run:

- ForeverDB's `Data/GearSources.lua` (`id(base 36)|name|groups|flags|side|twin|limit|sources`; sources `~`,
  fields `^`; labels `s` seen, `f` Forever client, `c` clue, `k` Classic data), `Data/Gear.lua`'s `ns.prof` and `ns.gear`,
  `Data/QuestForever.lua` (quest titles and levels, creature names) and `Data/QuestQuestie.lua` (QuestieDB:
  titles and creature names the others leave as "Quest 97169" or "NPC 258042").
- Forever's Item and ItemSparse tables: name, quality, RequiredLevel, ItemLevel, InventoryType,
  AllowableClass, Bonding, RequiredPVPRank. Items the client lacks: ATT's item export, then classic-db.
- Loot Browser's `Data.lua` (boss and rare drops; a `w` flag is a world drop, `q`/`t`/`x` are skipped),
  `TabCrafting.lua` (crafted, with skill), `TabFactions.lua` (reputation and standing), `TabPvP.lua`
  (battleground reputation, Premier gear with its honor cost; its Rank Gear is classic rank gear), and
  `TabWorld.lua` (world drops). TabSets.lua for names only.
- cmangos classic-db: quest rewards GearSources lacks (only items Forever's ItemSparse has; marked Classic
  data), each quest's RequiredClasses, RequiredRaces and zone, vendors' factions (with Forever's
  FactionTemplate: 32 faction vendors got their side), random suffixes, honor ranks.
- Forever's AreaTable: a quest filed in a zone inside a closed map is closed.
- AllTheThings' zone files (`cache/att/zones`, MIT; parsed by `luatext.js`, which drops comments, so ATT's
  commented-out content never counts): the gear ATT lists directly on an outdoor creature in a RARES,
  WORLD_BOSSES or SPECIAL header, or on the one to three creatures (`cr`, `crs`) a ZONE_DROPS item names.
  Never a creature under QUESTS, VENDORS, PROFESSIONS or the like (those lists are rewards, wares and
  recipes), never an item inside a quest or another item, never a node stamped REMOVED (or CREATED but not
  ADDED), never CLOSED_NPCS. The zone is the file's `maproot` map, a uiMap id (`constants/maps.lua`); a
  header's `races` gives the side. An item counts when Forever's ItemSparse has it, or when ATT stamps it
  ADDED_1_60_1 and Forever's Item table has it: ItemSparse never has Forever's own items (the server sends
  them), and those are the ones only ATT places, Zephras Isle's and Mount Hyjal's. Such a source is added
  only when the item has nothing better (a quest, vendor, recipe, boss, reputation, PvP, container or
  object); the same creature already listed gains ATT's zone and rare mark instead of a second line. It
  reads "Drops from Fernfeather (rare) in Zephras Isle" (the zone from `C_Map.GetMapInfo`), as every
  creature source now does. A rare drop with Forever's id (250000 and up) counts without the stamp (0.61.0: Razza's Heart).
- AllTheThings' Forever additions (0.61.0; owner, 2026-12-20, "Do it all", after a sweep found 108 such items
  on no list): the quest rewards, vendors' wares, trades, objects' items and zone drops of the zone files
  (readAttZones) and of the dungeon, expansion feature, holiday, PvP, secrets and character folders
  (readAttForever), for an item stamped ADDED_1_60_1 (on it or above it) or with Forever's ids. "Quest: Blackmaw
  Reclamation", "Vendor: Pix Xizzix", "Vendor: Rethiel the Greenwarden, for Rotheap Innards" (a trade names what it
  takes), "Drops from creatures in Zephras Isle" (a zone drop no creature is named for). A quest ForeverDB or
  classic-db already gives is not repeated. A quest ATT files under one class (`cl(PALADIN)`, Tier 0.5's) limits the
  reward to that class, ForeverDB's copy of the quest too: Tier 0.5's spec pieces were open to every class before.
  2,366 items, 1,260 of them upgrade gear; the record count went from 6,829 to 7,028.

Left out: content Forever has not opened (common.js `CLOSED_MAPS`, `CLOSED_NPCS`, a `closed = true` in
Data.lua or a catalog, an `x` item flag; and the Zandalar Tribe and Brood of Nozdormu, whose standing comes
only from closed raids); honor rank gear (Forever's quartermasters sell only Premier gear: any item with a
RequiredPVPRank, and ForeverDB's rank sources, which are guesses from the name); random-suffix items (the
client scores the base item, which has no stats); quests marked not in the game; an item left with no source.
A boss chance from Classic's data on an item ForeverDB calls a world drop becomes a world drop.
Since 0.69.0 Drop Tables' counts (CC BY-SA 4.0) clear the Classic-data mark on a creature its players saw give the item,
and give a named creature's chance where no source has one, over 10 or more corpses (`seenOnCreature`).

Closed content the lists do not name (0.50.2; owner, 2026-12-16: "i see a bunch of loot in loot browser i cant
get like four horseman or aq gear"). ForeverDB's Classic guesses (`k`) reached closed raids other ways: the Four
Horsemen Chest (an object source), Molten Core's Flamewaker and Ahn'Qiraj's Qiraji Lasher (creature drops),
Zul'Gurub's Paragons of Power and The Heart of Hakkar, The Perfect Poison, The Path of the Protector and The
Changing of Paths (quests in open zones), Naxxramas' Ring of the Eternal Flame (a world drop), and the Frozen Rune
crafts (Glacial, Polar, Icy Scale, Icebane). gen-upgrades now reads classic-db for them ("closed content the lists
do not name" in the generator): a creature or chest every spawn of which is in a closed map; an item whose every
spawned creature or chest drop is closed and that no vendor sells or container holds (a closed drop: Frozen Rune,
the Primal Hakkari pieces, the venom sacs); a quest that asks for more Brood of Nozdormu or Zandalar Tribe standing
than a character starts with, asks for a closed drop, is given only in a closed raid, or follows such a quest; a
summoned creature (no spawn row) when the item is a closed drop. These close only `k` sources, never one ForeverDB
saw in Forever. The pieces `FROZEN_RUNE_PATTERNS` (common.js, shared with gen-factions) teach are matched by name
("Pattern: Glacial Vest" makes Glacial Vest): Forever teaches them through other spell ids than Classic's.
85 items left the list at 71427 (6,914 to 6,829), all from those raids; nothing else changed. The suite checks
that none of their sources is back and that Mask of the Unforgiven stays.

Shape: `ns.TabData.upgrades = { build, col, colTip, search, note, credits, prof, src, items, info }`.
`src[n]` is a source string `<side><kind><text>[^<uiMap>[^<chance>[^k]]]`; `info[id]` is
`"level;band;slot;kind;mask;flags;i,j"` (band empty when it equals the level; flags `b` binds on pickup).
`items` holds only names no other Loot Browser file has: `ns.Item` looks in every file, and TabUpgrades.lua
loads after them. So regenerate this file after any other tab, or the suite's "every item has a name"
check fails. The file header has the exact shape. No `groups`, so it is not a catalog.

Counts for 1.60.1.71309: 6,888 items (2,996 uncommon, 3,117 rare, 770 epic, 5 legendary), 490 KB (was
7,996 items, 759 KB). Bands: 1,191 under 20, 1,935 at 20 to 39, 3,107 at 40 to 59, 655 at 60. 752 are
class-limited, 4,359 bind on pickup. ATT's zone files: 379 creatures in 52 files, 897 items on them; 188
creature-drop sources added to 173 items (169 of them new to the list), 111 creature sources gained a zone
or rare mark. Dropped: 469 closed boss sources, 216 closed quest sources, 9 world boss sources;
364 items whose every source was closed; 406 rank gear items; 45 more whose only source was ForeverDB's
rank guess from the name (mostly Season of Discovery ids; Forever's Scout Ranger's gear came back through
ATT's Zephras Isle rares); 786 random-suffix items; 443 with no source.
Items a level-1 character sees in "Next 3 Levels" (levels 1 to 4), before and after: Head 75 to 9, Chest
137 to 5, Finger 104 to 5, Main Hand 314 to 28.

Credits (file header and the tab's footer): ForeverDB.net (GPL-3.0 with its attribution term, NOTICE.txt),
QuestieDB (GPL-3.0), AllTheThings (MIT, its license in the header), cmangos classic-db (GPL-3.0).

## Needs a check in the game

Not verifiable outside the client (the suite stubs `C_Item`, `C_TooltipInfo`, `C_Map`, `C_SkillInfo`):

1. What `C_Item.GetItemStats` returns for crit and hit on a real Forever item: rating (the weights assume
   it) or nothing (then the tooltip lines supply it).
   `/dump C_Item.GetItemStats(GetInventoryItemLink("player", 1))` shows it.
2. School damage (ItemSparse stats 84 to 89, 221 items, for example Gravestone Scepter's stat 88 at 6):
   the `GetItemStats` key names are not in forever-api.json or any doc here, so the stat table is not read
   for them. If the tooltip shows an "Equip:" line, it counts as Spell Damage; if it shows a green
   "+6 Shadow Spell Damage" line, it is not counted.
3. The wording of Forever's "Equip:" lines and `C_TooltipInfo.GetItemByID(id).lines[i].leftText`.
4. `GetInventoryItemLink` and `GetInventoryItemID` are not in forever-api.json (other features already use
   `GetInventoryItemID`). Both are called under pcall.
5. `C_SkillInfo.GetSkillLineInfoByID(id).rank` for a learned profession (Kill Value reads it the same way).
6. `C_Item.GetDetailedItemLevelInfo(link)` for the worn item level in the slot tooltip.
7. That a failed load sends `ITEM_DATA_LOAD_RESULT` with `false` (the retry and drop rely on it).
8. The `GetItemStats` keys for health per 5, block value and expertise (0.65.0): read as
   `ITEM_MOD_HEALTH_REGEN_SHORT` or `ITEM_MOD_HEALTH_REGENERATION_SHORT`, `ITEM_MOD_BLOCK_VALUE_SHORT` and
   `ITEM_MOD_EXPERTISE_RATING_SHORT`, retail's names, not in forever-api.json. If Forever names them otherwise,
   the item's English "Equip:" line still counts. `/dump C_Item.GetItemStats(select(2, C_Item.GetItemInfo(277229)))`
   (Enduring Chain Vest) shows it.

9. Set bonuses (0.70.0): that `C_Item.GetItemInfo`'s 16th return is the set id, as documented, and that the hit
   functions include a set's hit. `/dump select(16, C_Item.GetItemInfo(16672))` should say 187 (The Elements).

Not done: resistances, enchants on worn gear, unique-equipped limits, and
the player's honor rank (`UnitPVPRank` is not allowlisted; `GetPVPLifetimeStats` is, but its Forever return
values are unchecked; nothing needs it now that rank gear is out).
