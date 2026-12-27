# Loot Browser (feature `lootbrowser`, started 2026-12-08, released 0.43.0 on 2026-12-09)

Owner, 2026-12-08: "can we just rebuild atlas?" An AtlasLoot Classic Forever fork could not take the
best Forever data (AtlasLoot is GPLv2-only), so the bundle was relicensed GPL-3.0 (0.41.1) and the
browser is written here from scratch. No AtlasLoot code or tables are used. Held on the owner's
install until 0.43.0 (2026-12-09), when the owner lifted the hold.

## What it shows

- **Window** (`/kwloot`, `/lootbrowser`, the hub card): dungeons then raids by level on the left;
  the chosen one's bosses in encounter order (under their wing where the data has wings), then its
  rares, then its trash and Zone Drops in the middle; the chosen list's drops on the right, best
  quality first, then likeliest, with the chance per kill. Hover an item for its tooltip;
  shift-click links it and ctrl-click tries it on, through the game's `HandleModifiedItemClick`.
  The last choice is kept as `ns.db.map` / `ns.db.src` (the entry's stable id; older saves kept
  `npc` / `name`, still read as a fallback). The 9 dungeons Forever added have their own lists now;
  `Data.newer` (greyed, no loot) holds Forever's raids with no loot data yet (The Barrow Deeps, Hyjal
  Summit). Raids Forever has not opened (Molten Core, Blackwing Lair, Zul'Gurub) sit last, under
  "Not Open Yet".
- **Marks**: a green star beside a chance measured in Forever ("Measured in Forever: N kills.");
  "Seen dropping in Forever." (the chance is Classic's); a dim "?" with "No drop rate yet."; "Added in
  Forever." for an item Forever put on a classic boss. A boss's `note` shows in its tooltip ("One of
  these each run." on Ring of Law's six and Edge of Madness's four).
- **Options**: Show Trash Drops (also Zone Drops), Hide Unlikely Drops, Show Both Factions' Items (off:
  the other faction's version of an item is hidden, `UnitFactionGroup("player")`), Show Where Items
  Drop On Tooltips (on), Show World Drops On Bosses (off; the World Drops tab is not affected), Show Boss Immunities (`immune`, on),
  Item Tooltip Width (`tipWidth`, 240 to 640, 360 by default; 0.67.0, owner, 2026-12-21: "make it slightly wider so its not a
  pillar of text", "make it wider on demand"): an item's or enchant's row in the window draws GameTooltip at least that wide
  (`SetMinimumWidth`), so wrapped lines run across. Window.lua's `Widen`/`Unwiden` put it back to 0 on the row's OnLeave, on
  any other row, and in a `GameTooltip` OnHide hook (GameTooltip is everyone's); tooltips elsewhere keep their width. The footer's Opacity slider is the kit's
  (`UI.OpacitySlider`, kept in `<db>.opacity` by window name since 0.44.2; 0.44.1 had it as a setting, taken over once).
- **Immunities** (0.66.0; owner, 2026-12-21, of creature immunities: "applies to bosses and raids too"): a boss's or
  rare's row tooltip ends with "Immune:" and every immunity it has, each with the icon of a spell it stops
  (`ns.ImmuneLine`, Core/Immunity.lua's names and icons, the same as Kill Value's), and its search page (`b:`) has
  the line under Open in Loot Browser. Every one, not the player's class's only: a group fights a boss. Kill
  Value cannot show these, since the game hides a creature's id inside instances. Data.lua's `imm` (letters),
  from VMaNGOS's world database through tools/killvalue-data/immunities.js (docs/features/killvalue.md,
  Immunities): 248 bosses and rares. The 9 dungeons Forever added have none (their creatures are new).
  **Launch raids (0.66.1, owner's OK 2026-12-21):** Forever's developers said "no bosses in any of the three launch
  raids will have damage immunities, though trash mobs might be another story" (WoW Forever Podcast episode 9,
  2026-12-03, about 16:30; reported by Warcraft Tavern, and by Gamingcy as "no bleed or poison immunities"). So
  gen-data.js (`LAUNCH_RAIDS`: The Barrow Deeps, Hyjal Summit, Onyxia's Lair, checked against ForeverDB_Helper's
  Raids.lua) drops the school letters, Bleed and Poison from those raids' bosses, and Taunt from Onyxia (Warcraft
  Tavern's Forever Onyxia guide: Classic's taunt immunity is "not the case in Forever"). Today that changes only
  Onyxia (Fire and Taunt gone, crowd control kept): the other two are Forever's own raids, with no data. A raid
  Forever opens later keeps VMaNGOS's letters (Baron Geddon, Ragnaros: Fire and Bleed) until Forever says otherwise.
  Checked 2026-12-21: no player report of fire or a bleed landing on Onyxia was found either way; the podcast is the
  first-hand source.
- **Not open yet** (2026-12-09): raids Forever has not opened (`common.js` CLOSED_MAPS: Zul'Gurub, Molten Core,
  Blackwing Lair, the Ahn'Qiraj raids, Naxxramas; ForeverDB's raid list says the first are The Barrow Deeps, Hyjal
  Summit and Onyxia's Lair) are filed last under "Not Open Yet", dimmed, and say so in every tooltip. Catalogs mark a
  group or list `closed` and an item `x` the same way.
- **Hub search**: an item, a boss or a dungeon by name. Pages: `i:<item>`, `b:<map>:<id>` (id: a
  creature id, `go<entry>` for a chest, `trash`, `zone`; stable across builds), `m:<map>`. Since 0.61.0 it also
  lists the other tabs' items by name (`CatalogItems`, up to 8 a tab; owner, 2026-12-20, after "i dont see malignant
  root anywhere"), each opening the window on its list. An item a dungeon row lists, or Kill Value's search lists
  (`SearchHasItem`), is left to that row: one row an item.
- The footer says "Forever-measured chances where there are enough kills, else Classic data."; its
  tooltip lists the sources' credits.

- **Buyable** (0.71.0; owner, 2026-12-25: "lets add a toggle near both factions on loot browser that is 'Buyable' which
  means it has an auction value"): the footer's box and Show Only Buyable Items (`buyable`, off). Every list in the window
  keeps only items `root.AuctionPrice` has a price for (`ns.LeftOut`, `ns.WindowLoot`, the search, Upgrades). A boss, group
  or list with none stays in its place, dimmed, with "0 items". An enchant is no item, so it goes. The hub's search and the
  item tooltips take no notice of it (`ns.Hidden` alone). Without Auctionator the box is grey and the option does nothing.
  - The dim column is the price in every list (owner, 2026-12-26: "if buyable is toggled, show auction value instead of
    source text in the list"), in place of the slot, a search result's place or an upgrade's source (`SubText`, Window.lua),
    in the narrowest window too. The tooltip adds "Auction house: 12g 50s 0c, seen 5 days ago"; a search result's still
    says where it is, in the click's hint.
  - Prices are kept per item id (`ns.Price`) until Auctionator's next scan (`root.OnAuctionPrices`), since a wide list asks
    for thousands. "No price" is kept only once some item had one, in case Auctionator is still loading.
  - Any price counts, however old: the owner's scans (2026-12-25) hold one for 2,148 of Upgrades' 7,023 items, 892 of
    2,733 dungeon drops and 1,295 of 2,000 crafted items. An Upgrades row's tooltip says how long ago it was seen.
  - Auctionator prices "of the Bear" gear per suffix ("gr:<id>:<n>", 1,608 items there) and Upgrades does not list any
    random-suffix item, so those are not shown.

## Wide lists (0.71.0)

Owner, 2026-12-25: "consider ways to improve the load times on wide searches", "or make it not lock up and have nice
feedback".

- **Work in slices** (`ns.Work`, LootBrowser.lua): a coroutine gets 8 ms of a frame, then `C_Timer.After(0)`. Its loops call
  `ns.Breathe()`, which yields when the slice is used up. Never inside a pcall or a sort: Lua 5.1 cannot yield through
  those, and the tests (Lua 5.3) would not notice. One job at a time; a new one drops the old, and a dropped job never
  resumes, so whatever it builds must be whole at each `Breathe`. It stops when the window closes, the tab changes or the
  feature goes off. Without a clock (`GetTimePreciseSec`) it runs in one go, as in most of the tests.
- **Who uses it:** the search over every tab (`SearchAll`: a tab's matches are listed when that tab is through) and
  Upgrades' reading of the slots (docs/features/lootbrowser-upgrades.md).
- **The bar** (`ns.ShowBusy`): "Scoring gear: 45%" or "Searching Crafting: 40%" over the foot of the items' pane, for work
  that takes longer than 150 ms.
- **Rows in view** (Window.lua `Fill` and `Paint`): a pane keeps every entry's place and draws those in view plus four rows
  past each edge. Row n sits on widget n modulo what the pane holds, so a row keeps its widget, and its tooltip, while it
  is in view. A pane whose height is not known draws them all (most tests).
- **Searching a catalog** reads one flat run of its entries (`Run`, Catalog.lua) and lower-case names kept per item
  (`ns.LowItem`), where each letter typed went through every list and every data file again.
- Measured under fengari (much slower than the client, so only the ratio counts), Any Level, a level 30 warrior: opening
  asked the game for item info 5,720 times and now 234; a redraw went from 341 ms to 58, a search of every tab from about
  500 ms to between 234 and 312, both in slices now. Not timed in game.

## Tabs (owner, 2026-12-09)

"sounds like for atlas loot we need more tabs like pvp, rep, crafting, sets/world epics, etc." and
"maybe another tab for searching for upgrade? like level bands around your current level and you select
slot and stats you want. could guess based on the stats they are wearing."

- Tabs hang under the window (`PanelTabButtonTemplate`, Forever's SharedXML), in the order Dungeons,
  Crafting, Factions, PvP, Sets, World Drops, Upgrades, Wishlist. A tab shows only when its data loaded, so the
  bar grows as the generators land. The choice is `ns.db.tab`; a catalog's group and list are saved by
  name in `ns.db.sel[key]`.
- Every tab but Dungeons and Upgrades is a catalog: `Catalog.lua`'s header is the contract its data
  file fills (`ns.TabData[key]`: groups on the left, a group's lists in the middle, a list's items
  `id:col[:flags]` on the right, with the column header, footer, credits and search hint per tab).
  The search box looks in every tab at once (0.60.0, owner: "a meta search option that checks all the tabs"):
  Window.lua's `SearchAll` lists the shown tab's matches first, then each other tab's under the tab's name, up to
  60 lists and 60 items a tab; a click opens the match on its tab. Upgrades filters its own list instead, and the
  wishlist is searched only from its own tab. The data's per-tab `search` hint is unused since. Show Both Factions' Items applies (`a`, `h`). An entry
  `s<spell>` is a recipe that makes no item (Crafting's enchants, 0.46.0): the window shows the spell's name, icon
  and tooltip, and `subs` gives the dim text after a name. A tip's line "@item:count,..." is what a craft uses, written out
  with what it costs as the row is hovered (0.71.0, docs/features/lootbrowser-crafting.md).
- Data files are `Features/LootBrowser/Tab<Name>.lua`, one generator each
  (`tools/lootbrowser-data/gen-<key>.js <build>`). Until one runs, its file is a placeholder that sets no
  tab; run.js checks the build of every one that does.
- Upgrades (`Upgrades.lua`, `TabUpgrades.lua`, `SpecWeights.lua`) builds its own rows: `ns.RefreshUpgrades(frame, query)`
  returns left, mid, right, the empty text and, while slots are still being read, how far that is and its job, and sets
  the pane titles; the window lays them out.
  `ns.WindowKit()` gives the item tooltip and click; `ns.UpgradesVisible(frame, shown)` shows or hides
  any control of its own. Its data sets `ns.TabData.upgrades` without `groups` (not a catalog).
- Each tab's own notes: docs/features/lootbrowser-<key>.md.

## Wishlist and tooltip lines (owner, 2026-12-09: "sure i like wishlist, and the where it drops")

- **Wishlist** (`Wishlist.lua`, 0.44.0). Alt-click any item row in the window, on any tab, to toggle it
  (`ns.ToggleWish`). Saved per character: `ns.db.wish[<roster key>] = { [item id] = time added }`; an
  empty list is removed, and `root.OnForgetChar` drops a forgotten character's. A star (the raid star
  file Rare Alert's markers use) goes before the right column of every row the player wishes for
  (`ns.Marks`), and the row's tooltip says so and how to undo it.
- The **Wishlist tab** is always in the bar (the bar is built once), and says how to fill it when empty
  (`d.empty`). It is a catalog built at run time (`ns.WishTab()` sets `ns.TabData.wishlist`, rebuilt after a
  wish, an option or a roster change): a group per character (you first as "You", then the other
  tracked characters), each with All Items (best chance of an open instance), a list per dungeon or raid
  that drops some of them (Dungeons' order; that instance's best chance), and Elsewhere for items no
  boss drops. Its `tips` are the where-it-drops lines. The hub search leaves it out.
- **Where it drops** (`Tooltip.lua`, 0.44.0): an item post-call on GameTooltip and ItemRefTooltip, never
  on the window's own rows (they have their own lines). `ns.WhereLines(id)`: the Dungeons data's drops
  (open instances first, likeliest first; world drops left out, or a lockbox would list every boss), then
  `ns.GearSources(id)` from the Upgrades data (its quests, vendors, crafting, reputation, PvP and outdoor
  creature sources, without its dungeon bosses, the other faction's hidden like the lists). Three lines,
  twelve with Shift. The wishlist lines show even with Show Where Items Drop On Tooltips off.
  `GearSources` reads one item's record, never the Upgrades index, so hovering bags costs little.

## Minimap button (owner, 2026-12-17: "a minimap radial button for the loot window", "handling peoples ui who dont have the minimap like that")

- 0.55.0. Option Minimap Button (`minimap`, on by default). `ns.launcher` hands it to `Core/Launchers.lua`:
  a click runs `ns.ToggleWindow` (open, or close when open), a right-click opens the settings, a drag moves
  it around the rim. It is gone while Loot Browser is off.
- Its place is `ns.db.minimapIcon.minimapPos` (degrees, 200 at first; the hub's sits at LibDBIcon's 225).
- With LibDBIcon loaded (Questie, BugSack and others carry it) it is LibDBIcon's button, named
  `KroolWorldForever_lootbrowser`, so minimap addons and button bars can gather it. Without, the addon's own
  (`KroolWorldForeverMinimapButtonlootbrowser`, a child of `Minimap` that button collectors find), drawn
  with LibDBIcon's Forever textures and placed by `root.MinimapShape` (circle or square sides).
- A UI without a minimap: the LibDataBroker launcher (Titan Panel, ElvUI data texts), `/kwloot`, the hub.
- KW Loot Browser: this is the addon's one launcher, named `KW_LootBrowser`; its General settings have no
  Minimap Button.
- Not seen in game yet: the own button's look and drag, and the LibDBIcon one beside Questie's.

## Data (`tools/lootbrowser-data/gen-data.js <build>`)

The generator reads text only (`luatext.js` parses ATT's Lua as data, nothing is executed) and throws
on a shape it does not know. Downloads go by hand into `tools/lootbrowser-data/cache/` (git-ignored):
ForeverDB's `ForeverDB/Data/Loot.lua` and `ForeverDB_Helper/Data/Dungeons.lua` and `Raids.lua`, EG Link's
`data/wowf/<build>/encounters.json`, ATT's `.contrib/.db/forever/dungeons & raids`, `world drops` and
`expansion features`. Where from
(2026-12-08): `foreverdb/ForeverDB.zip` from https://foreverdb.net/api/dl/companion (8.7 MB, extracted
beside it); `eglink/` from github.com/JIVESCORP/eg-link-output-wowf; `att/` the files under
`.contrib/.db/forever/` of github.com/ATTWoWAddon/AllTheThings (12.8 MB). Forever's Item,
ItemSparse and LFGDungeons CSVs come from wago.tools into killvalue-data's cache (quoted newlines
handled).

Bosses' and rares' immunities (0.66.0) come from VMaNGOS's world database, downloaded by hand into
`tools/killvalue-data/cache/vmangos/` (2026-12-21, owner's OK: `db-89a0aef.zip`, 30.5 MB, release db_latest of
github.com/vmangos/core; how to refresh it is in `vmangos.js`'s header). The generator prints how many entries
got an `imm` and any creature VMaNGOS names otherwise (none at 71427: the ids are the same creatures).

For 71427 (2026-12-14, owner's OK): ForeverDB 0.91.0 (9.3 MB; `/api/dl/companion` answered 502, its
target `https://foreverdb.net/downloads/ForeverDB.zip` worked), whose data is 71346's: ForeverDB extracts a
build some days after it ships, so `gen-sets.js` takes an older GearSets.lua with a warning and keeps its credit
line (a newer one still stops it). 0.91.0 calls Forever's class sets (2098 to 2115) "other" where 0.89.0
said "forever": they are put in Forever Tier by id. `common.js` names what is still nameless from ForeverDB's
`NewData.lua` (items new in an update, many encrypted in the client: 42 at 71427, the Gray Warden Saber Mount
among them). ATT had no 71427 tables yet: `att/.config/.wago/ItemSearchName.<build>.csv` and
`AreaTable.<build>.csv` were fetched from wago.tools with `&useHotfixes`, as ATT's own `.wago.update.bat`
does; without it the export lacks the items the server sends (6,728 rows against 12,787), and boss lists
lose classic drops (Rethilgore's Rugged Spaulders). The other generators' missing tables (Spell,
ContentTuning, UiMap, UiTextureAtlasMember) went into killvalue-data's cache from wago.tools.

For 71542 (2026-12-22, owner's OK): ForeverDB 0.92.6 (9.2 MB, the same `downloads/ForeverDB.zip`), whose data is
71542's own. Measured chances in Data.lua went from 836 to 1,099. The same wago.tools fetches as 71427
(ItemSearchName and AreaTable with `&useHotfixes`, 12,836 rows; Spell, SpellMisc, SpellAuraOptions, SpellDuration,
SpellShapeshift, ContentTuning, UiMap, UiTextureAtlasMember). 0.92.6's `NewData.lua` lists only that update's
items, so the Gray Warden Saber Mount (still encrypted) lost its name: `common.js` now reads the `NewData.lua` of
any older ForeverDB kept in `cache/` as `foreverdb-<version>` after the current one, newest first. Keep
`foreverdb-0.91.0` there until the client names the saber. 0.92.6 calls Forever's class sets "forever" again, and
`gen-sets.js` accepts a ForeverDB kind that agrees with its own placement. 0.92.6 also names the Ahn'Qiraj war effort's supplies (21512, an event ATT's Forever data comments out) as a
source of the Umbral Crystal: `common.js` CLOSED_CONTAINERS lists that box, and Upgrades leaves the source out.

### Drop Tables, and drops that are gone (0.69.0, 2026-12-22, owner's OK)

- **Downloads** (2026-12-22, owner's OK): `cache/droptables/shared.json` (8.8 MB, data/shared.json of
  github.com/valcheffnet/DropTables, CC BY-SA 4.0: 249 submissions plus EG Link, Everloot and Blackthornes Farmer,
  rebuilt daily) and `cache/eglink-loot/loot-<build>.json` (EG Link's 21 per-build `loot.json`, 18.5 MB). The
  reader stops when Drop Tables' license, credit or list of imports changes: a new import's notice goes in NOTICE first.
- **Which source gives a chance** (`sources.js` `joinRows`): one source per item, never the sum (a player with both
  addons is in both). ForeverDB's, unless its row has under 10 kills, or Drop Tables watched 1.5 times as many.
- **Why 1.5 times:** Drop Tables runs low in a party. Drops ForeverDB saw on every kill of a boss are on 96% of the
  corpses its solo players opened (22 of 23) but 81% of a party of five's (179 of 220); a rolled item may never show
  in the window. So a sure drop (95% or more by ForeverDB, or by Classic) stays sure while Drop Tables' count is within
  what its windows miss (Lich's Index Finger: 100% over 26, not 84% over 62).
- **When the larger count never saw it** (59 Classic drops), the item keeps Classic's chance and is `s`.
- **Trash and Zone Drops** keep Classic's chances, but a row a player saw drop in that instance is now `s` (194).
- **World drops:** "seen in 3 or more instances" counts both sources (`seenInstances`, shared with gen-world.js).
- **Gone** (`GONE` in gen-data.js): a Classic drop nobody has seen anywhere in Forever, when one source alone watched
  so many corpses that missing it is under 1 in 1,000. Judged by itself, or with its kind: the items of its class that
  first appeared in the same patch (VMaNGOS's `item_template.patch`), when nobody has seen any of them. "Seen" reads
  every source: ForeverDB's boss rows and its Items.lua `s` facts (Formula: Enchant Weapon - Superior Striking is only
  there), Drop Tables, EG Link's windows and rolls. No list by hand: the first sighting puts an item back at the next run.
  - Drop Tables never records quest items, so its silence counts for nothing on them; EG Link and ForeverDB do.
  - 71542: the five Argent Dawn turn-ins of patch 1.11 (51 rows; EG Link's corpses should have given 634, and gave
    none) and four class books of 1.11 and 1.12. Not the whole patch: players have seen 1.11's idols, totems and librams.
  - Data.lua's header names every one (`gone:`); gen-world.js and gen-upgrades.js read it and drop the same Classic sources.
- **Backed by something else** (0.71.0, owner 2026-12-27: "if its not there dont show it"): classic-db's loot comes through
  `tools/killvalue-data/checked.js`, which takes out what VMaNGOS, ATT and every Forever log lack
  (docs/features/killvalue.md, "Classic drops nothing else backs"). 84 rows went here, none of them seen by a player:
  Superior Striking on 17 Blackrock Spire bosses and rares (VMaNGOS and ForeverDB both name Spirestone Warlord), Pet
  Bombling and Lil' Smoky on Gnomeregan's (they come in the engineers' renewal gifts), class books on Sunken Temple's.
  Which instance a pool belongs to is still counted over the whole of classic-db.
- **Counts for 71542, open instances, before that:** 1,680 measured rows (1,099 before), 705 Classic-only (1,000), 143 with no
  chance known (266). Scholomance's measured rows rest on 56 kills on average (24 before).

- Instances: Dungeon Entrances' Data.lua (Forever's dungeon finder), plus its 9 `missing` dungeons.
  32 for 71309 (23 before). Levels are the Forever client's from ForeverDB_Helper (`lvSrc` "f"), else
  Loot.lua's, else classic-db's `instance_template` (Razorfen Kraul 29-38, was 24-40; no instance is
  open-ended any more, Blackrock Spire reads 55-60).
- Closed content: an instance in `common.js` CLOSED_MAPS (Zul'Gurub, Molten Core, Blackwing Lair; the
  AQ raids and Naxxramas are not in the dungeon finder) is written with `closed = true`.
- `newer`: Forever's raids in ForeverDB_Helper's `Raids.lua` whose map has no instance here (The Barrow
  Deeps, Hyjal Summit; Onyxia's Lair has its list).
- Classic bosses: classic-db `instance_dungeon_encounters` (order) and `instance_encounters`, named by
  the creature (not the encounter). Spawns come from `creature`, `creature_spawn_entry` and
  `spawn_group_spawn`; creatures only an event spawns are skipped. Every encounter must produce an
  entry (the generator throws otherwise). Empty-list encounter bosses are kept. Stand-ins and a
  hand table (by creature or chest id, per map; `after` or `before` an entry) cover bosses no spawn row
  places (Mograine, Doomgrip, the Dire Maul chests...); an unresolved id throws. Named creatures with
  their own loot have entries so their drops do not land in Trash at their own rate: Sneed's Shredder,
  Pusillin, Ogom the Wretched, Plaguemaw the Rotting, Sergeant Bly, Ruuzlu, Fras Siabi, Crimson
  Hammersmith, Black Guard Swordsmith (fixed 2026-12-09: Runn Tum Tuber Surprise read 100% in Dire Maul
  Trash). Scorn is not listed: he spawns only in the Scourge Invasion.
- Wings: `instance_encounters.lastencounterdungeon` marks a wing's last boss. Names come from
  Forever's LFGDungeons where it has them, else a hand table. Deviation: Forever has no LFG id for some
  wings (Scarlet Monastery, Dire Maul), so those names are by hand.
- Rares and extra bosses: creatures spawned in the map with rank 2 to 4 that have loot.
- Trash: what the map's other creatures drop that no creature outside the dungeons and raids drops.
- Zone Drops: the "<Dungeon> - Zone Drop" reference pools (30001-30010), pooled by name or majority
  use, exempt from the chance floor.
- Chances follow cmangos' `LootTemplate::Process` for the dump `ClassicDB_1_12_1_z2815` (pre-2024
  model, the generator asserts the dump name): ungrouped rows roll alone; a group gives at most one
  item (chances take slices, chance-0 rows share the rest); a reference row rolls on its own and
  then processes the referenced template `max` times, so an item reached `n` times has
  1 - (1 - q)^n. A group over 100% throws. Quest-only and condition-dropped rows still take their
  group slice. A reference is filtered by where its pool belongs at every depth, not only on the
  creature's own rows.
- Conditions: team conditions tag the item for one faction (`a`, `h`); a quest in your log (type 9)
  tags it `q` (Draconic for Dummies, the Red Scepter Shard); instance-script conditions (Gordok Tribute)
  pass. Every other condition drops the row: a quest already done (type 8: Princess Moira's items, Head
  of Balnazzar, A Crumpled Up Note), a profession skill (7), an event (12, 26), and the Argent Dawn
  Commission aura (10). Scourgestones are left out on purpose: ATT says they drop from any undead in the
  Plaguelands and their dungeons, only for a wearer of the Argent Dawn trinket, so no boss list is their
  place (ForeverDB had them on 47 boss rows at 78-100%, from a kill or two).
- Quest drops (owner, 2026-12-09: "the unsent letter doesnt understand it always drops if you need it"):
  a quest-only row (negative chance) is listed at its size, tagged `q`; an item that starts a quest
  (ItemSparse `StartQuestID`, else classic-db `startquest`) is tagged `t`. ForeverDB's rate never
  replaces Classic's for them, since it counts every looted kill (An Unsent Letter measured 34% over
  41 kills, Head of VanCleef 27%: both are 100% for whoever needs them). The chance reads `! 100%` and
  the tooltip names the quest (`quests` in Data.lua, from classic-db's quest_template). Before this,
  Head of VanCleef and about 120 other classic quest drops were shown as Forever additions.
- World drops (`w`, hidden unless Show World Drops is on): an item ATT says drops all over Azeroth (the
  Waylaid Crates and Sealed Writs, at any rate), or one under 1%, never a recipe, that creatures outside
  the dungeons and raids (classic-db) or ATT's world drop list also have. Also (owner's call,
  2026-12-09) a Forever item ATT places in no instance that ForeverDB saw in 3 or more instances, at any
  rate (`sources.js` fdbSeenIn, SEEN_WIDE): Forever's blue Plans and Patterns and the Scroll of Imbue
  Flame, 113 rows of 41 items that were `n`. The World Drops tab lists the recipes (not the
  uncommon scroll) under Seen In Several Dungeons.
- ForeverDB (GPL-3.0 with an attribution term): per boss and trash, `item:pct:src:h:kills:seen`. A row
  with 10 or more looted kills of its own and a chance replaces Classic's (`m`, 528 rows; the boss's
  best-watched row used to stand for all, which let 148 rows rest on 1 to 9 kills); otherwise it marks
  the item `s` (947). The `h` field is about tooltip stats, not drops.
- ForeverDB additions (rows Classic lacks on that creature), fixed 2026-12-09: ForeverDB credits a boss
  with what creatures, objects and disenchants nearby give (Gyth's loot on Rend, The Book of Ur on
  Fenrus, Greater Magic Essence on 9 bosses). So a classic-db item is never added from ForeverDB (452
  rows were); a Forever item is added only when ATT lists it on that creature, or when ATT places it
  nowhere else and the row has 10+ looted kills; a trade good with no ATT drop listing is skinning or
  gathering loot (Pristine Leather, Frilled Lichen) and stays out. 71309: 327 kept (113 on ATT's list,
  71 on ForeverDB alone, 9 world drops, 134 seen in 3+ instances and so world drops); left out 482 classic items, 35 ATT places elsewhere, 152 under
  10 kills, 8 gathering loot.
- ATT (MIT): the nine dungeons' bosses, rares and loose creatures (Deathless Marrow, Bossman Toof, Gill,
  Umbra), its COMMON_BOSS_DROPS groups (to every creature they name: Linken's Boots of Iron), its zone
  drops as their Trash; ForeverDB rows ATT lacks join under the same rule as above, and an item
  ForeverDB saw anywhere in the instance is `s`. On classic instances: 150 Forever additions matched by
  creature id (encounters, creatures inside an encounter such as the Ring of Law's six, loose creatures,
  common drops), and 17 Forever additions to the zone drops (8 epic patterns and plans) in the
  instance's Trash, at ForeverDB's trash rate where it has one. Item names fall back from ItemSparse to
  ATT's ItemSearchName and ItemDB, then classic-db.
- Per-item flags are documented in Data.lua's header. Its header also carries the credits: ForeverDB's
  line verbatim, EG Link's CC BY 4.0 credit with "Changed: joined with other sources", ATT's full MIT
  notice and classic-db. README's License section repeats them. **When the hold lifts:** that section
  says QuestieDB "is not bundled", but TabUpgrades.lua bundles quest titles taken from ForeverDB's
  QuestQuestie.lua (QuestieDB, GPL-3.0): credit it there as bundled data.
- Counts for 71309: 32 instances, 371 loot lists, 4224 loot rows, 2713 items; 866 `w` rows, 237 `n`,
  628 `m` (before the 2026-12-09 fixes: 359 lists, 4518 rows, 1115 `w`, 452 `n`, 928 `m`).
- run.js fails when Data.lua's build is not the allowlist's, like the other generated files.

## Limits and next steps

- The Dungeons tab's search matches the English names in the generated data, so on a client in another language
  the instance, boss and item names a player types do not match (0.58.1 folds case in every language, which
  is not the same thing). The other tabs match the game's own item names as well as the English ones. Those load
  through a queue, 50 every 0.2 s (0.68.2, `QueueName`; until 0.68.1 one search asked for all 5,000 at once), and the
  search runs again when it is through. Adding the Dungeons tab's names to that queue is the next step.
- Chances are measured only where a row has 10 or more looted kills; the rest is Classic data,
  which Forever may have changed. The footer says so. A rate over 10-40 kills can still rest on one or
  two drops (a Forever recipe at 4-11% is usually one drop).
- The nine new dungeons: 109 of 268 rows still have no chance (`u`). ForeverDB 0.92.6 measures none in five of them
  (Alcaz Prison, Blackmaw Hold, The Drowned City, Krol'dok Stronghold, The Shaper's Terrace); Drop Tables gives 89 of
  their 173 rows a rate (0.69.0).
- The Shaper's Terrace shares items between bosses in ATT's data; they are listed as given.
- Bosses with no known drops stay empty (Deathless Guardians, Mana Wraith).
- Summoned bosses that no spawn row places in the map are missing unless an encounter or the hand
  table names them. ATT still names one creature with a Forever item that has no entry: Ambassador
  Bloodrage (spawns outside Razorfen Downs).
- A Forever item ATT places in no instance that players saw in only one or two instances stays `n`
  on each boss with 10+ kills, though it may be a world drop: most Scroll of Imbue drops (Striking,
  Quickening, Greater Flame...) and a few Plans and Patterns. More ForeverDB data may move them to `w`.
- Left out by design: condition-dropped rows (above), ForeverDB rows under 10 kills (Dalaran trash's
  Guardian's Emblem, 4 kills, and City Guard's Tarnished Blade, 2), white letters such as From the Desk
  of Lord Victor Nefarius (the list's quality floor).
- Hidden flag: not used. ForeverDB's `h` marks hidden item stats, not hidden drops.
- The other tabs (sets, factions, PvP, crafting, world drops, upgrades) landed 2026-12-09: see "Tabs" and
  docs/features/lootbrowser-<key>.md. Regenerate after a build in this order: Entrances, Reagent Uses, then
  gen-data.js, then gen-crafting, gen-factions, gen-pvp, gen-sets, gen-world, gen-upgrades (sets and
  upgrades read Data.lua; crafting reads Reagent Uses' Data.lua). Sources and licenses:
  docs/features/killvalue.md, "Outside Forever loot data".
