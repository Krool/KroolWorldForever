# Map Icons (released in 0.45.0, 2026-12-10; KW Map Icons is CurseForge project 1866210)

The owner's decision (2026-12-08), after comparing Questie, OpenMap and the HandyNotes plugins
(docs/features/entrances.md, "Other addons"): they like controlling which icons show where, find
some of Questie's continent pins in the way, and want one map icon feature of their own that works
well with Questie, OpenMap and other popular addons.

## Decisions

- **The full feature is in Krool World Forever (the bundle).** Map Icons takes in Dungeon
  Entrances and draws boats and zeppelins too.
- **KW Boats And Zeppelins stays as it is,** its own lightweight addon and CurseForge page, for
  players who want only that.
- **KW Dungeon Entrances stays its own addon too, with a CurseForge page** (owner, 2026-12-10,
  replacing the 2026-12-08 call that folded it into Map Icons with no page). Three addons, then:
  the full one, dungeons only, and boats and zeppelins only.
- **KW Map Icons ships as its own addon too** (owner, 2026-12-08), like every feature, with its own
  CurseForge page (Map & Minimap; QuestieDB an optional relation, for the townsfolk). The name
  stays Map Icons (owner, 2026-12-10, asked between it and Map Pins).
- **No doubles:** KW Boats And Zeppelins and KW Dungeon Entrances yield to KW Map Icons as every
  standalone yields to the bundle (Startup in standalone/CLAUDE.md: today it checks only for the
  bundle), with one chat line saying so. KW Map Icons' page names the two as the lighter options,
  and theirs point to Map Icons for more.
- **The reply to antarek** (KW Boats And Zeppelins' page, 2026-12-07) waits until Map Icons ships;
  the owner posts it, or approves its text.

## Steps

1. **Boats (0.42.0, done):** a click shows where a pin goes, and Show On OpenMap's Map puts the
   pins on OpenMap's map (docs/features/transports.md).
2. **Map Icons (built 2026-12-10, held; 599727d, and 5734db3 for the new dungeons' doors; as
   built, see the next section: no grid, and the OpenMap dungeon option not yet):** Dungeon
   Entrances and the boats in one feature, with one settings grid: a row per
   kind, a column each for continent maps, zone maps and the minimap, and a size and an opacity per
   kind. On OpenMap's map, per kind, whose icons show: ours or OpenMap's (defaults: OpenMap's
   dungeons, which have level ranges; our boats). Minimap pins
   as Questie's copy of HereBeDragons-Pins does them (`C_Minimap.GetViewRadius`, `GetPlayerFacing`).
3. **Townsfolk, the grid and the rest:** see "The full plan" below. The owner wants it all before
   Map Icons ships (2026-12-10). Built the same day (held, in the owner's test):
   - `Kinds.lua`: every row and how it is found (an NPC flag, an English subtitle, a trainer's
     class or profession, object names), its art, which feature's option each cell is. The art
     is Questie's (owner, 2026-12-13, "can we match the questie icons?"): the files Questie 12.19.1
     draws (QuestieMenu.lua's texture map, and `Interface\Minimap\tracking\<key>` for the rest:
     flight masters, innkeepers, bankers, auctioneers, mailboxes, transmogrifiers, repair, class and
     profession trainers, battlemasters, stable masters, reagents, poisons, ammunition; `raidframe\
     raid-icon-rez` for spirit healers; the item icons for food, drink, bags, potions and trade supplies by file id,
     their dark border kept on the map as Questie's are, so they read on the parchment, and cropped
     inline in text; 0.49.0, from the owner's side-by-side shots).
     Each file is in the client's file list (wago.tools `/api/files`, 2026-12-13). Where Questie
     draws a picture of its own (weapon masters, barbers, meeting stones: its `Icons\*.blp`) the
     kind keeps a proven atlas, as do the parts' kinds; weapon masters, which shared the class
     trainers' book, wear `Ability_DualWield` since 0.49.0 (in the file list). Moonwells (0.49.0,
     for a tailor's Mooncloth; Questie's station list kept to Forever spawns, 16 entries) wear
     `INV_Fabric_Moonrag_01`, Mooncloth's. Questie's Alchemy Labs stand only in Scholomance and
     Blackwing Lair, which have no open-world map, so they are not a row. Forges and anvils (0.48.0, two kinds) take
     the game's icons that Questie's station pictures copy: `Spell_Fire_FlameBlades` (Smelting's)
     and `INV_Hammer_20`. A spot can wear its own (`ns.SpotArt`): a profession trainer its
     profession's icon, Forever's `SkillLine.SpellIconFileID` (build 71309; Riding's is line 762's;
     Questie's name for Skinning's, `INV_Misc_Pelt_Wolf_01`, is not in the file list, the id is), a
     class trainer `Interface\Icons\ClassIcon_<Class>`. So do portal trainers:
     Questie's `Interface\Minimap\vehicle-alliancemageportal` is not in the client's file list.
   - Options the grid sets are kept off Blizzard's page: `hidden` (never there) and `grid` (not
     there on a host's page), in the Registry contract. Setups saves them like any other.
   - `Grid.lua`: the window (`/kwmap`, the settings page's button, the quick menu's More Options),
     the parts' own switches heading the first group, Only For My Professions heading the townsfolk.
     The quick menu (0.49.0, owner beside Questie's: "theirs is responsive when i select things the
     maps changes"): the button's right click opens Blizzard's context menu (`MenuUtil`, Blizzard_Menu,
     LoadFirst on Mainline and Forever) at the cursor, so it covers the map's corner, not the map. A
     checkbox per kind for zone maps (townsfolk in the menu, vendors and dungeons and travel in
     submenus), Icons On The World Map and Only For My Professions on top; a checkbox answers
     `MenuResponse.Refresh`, so the menu stays open while the map redraws. Without `MenuUtil` the
     right click opens the grid. The button's left click flips Icons On The World Map
     (`worldMapIcons`, 0.48.0, owner: "a main toggle here", as Questie's): off hides every Map Icons
     icon on the world map, the parts' too (each part's Refresh asks `H.WorldMapOn()` of its host;
     alone it has none). The minimap keeps its icons, as Questie's button keeps its own.
   - `Townsfolk.lua`: the QuestieDB scan (250 ids a frame on one ticker, once per session, only
     once a townsfolk kind is on), world map pins (zone and continent), the minimap's, tooltips, a
     click for the game's map pin, `/kwmap <kind>` and `/kwmap go <kind>`.
   - `Zones.lua` from `tools/mapicons-data/gen-zones.js <build>`: each area's map rectangle, so a
     spawn reaches the world with no client call. The minimap files its icons in 500-yard squares.
   - Boats: Show On Zone Maps, Show Portals And The Tram, Pin Opacity; portals their own row.
   - Vendors by what they sell: a short list of the standard vendor goods per row (`ns.SELLS` in
     Kinds.lua), their sellers read from QuestieDB's `lib.Item.vendors`, not a scan of every item.
     On 71309 data: 284 food and drink vendors, 324 trade suppliers, 127 for arrows and shot, 53
     for poisons, 40 for each class's reagents, 72 for bags, 34 for potions.
   - Review (2026-12-10) against the real data and Questie's menu:
     - Class trainers by any title with a class word ("High Priest", "Grand Master Rogue"), a
       hunter's Pet Trainer, a warlock's Demon Trainer (a vendor, no trainer flag): 267, every class.
     - Riding trainers join Profession Trainers (10) and stay with Only For My Professions.
     - Only For My Professions (`folkProfessions`; Only Trainers Of My Professions before 0.48.0,
       off then, on since: the load had written the old off into every slice, so `MigrateSaved`
       takes a saved off back once, marked `mine048`) reads Forever's child skill lines (Alchemy
       2937 and so on), where the rank is; the classic ids alone read nothing. Since 0.48.0 it also
       keeps forges to miners and anvils to blacksmiths and engineers (`forProf`): Forever's
       recipes say so (SpellCastingRequirements.RequiresSpellFocus on 71309: focus 1, the anvil, for
       Blacksmithing and Engineering; focus 3, the forge, for Mining's smelting and one SoD-era
       engineering spell), and Questie's ProfessionStations.lua gates them the same way.
     - No profession is none (0.49.5, owner 2026-12-14: "hide trainers until they learn a profession
       if they have that checked"): with Only For My Professions a character with no profession sees no
       profession trainer (riding's stay), forge, anvil or moonwell. Until 0.49.5 it saw them all.
       `ns.MyProfessions` answers nil (all show) only when the client has no `C_SkillInfo`.
       SKILL_LINES_CHANGED re-reads the professions and redraws when they changed (a profession
       learned at the trainer shows its icons at once; a skill-up redraws nothing).
     - Forges Only In Towns and Anvils Only In Towns (0.49.5, `forgeTowns`, `anvilTowns`, on at
       first; owner: "i want them split out as separate options"): a station is in a town when it
       stands in a capital or within `ns.TOWN_LINK` (250 yards, the towns' own link) of an innkeeper
       or a mailbox of either side (`ns.InTown`, kept on the spot; flight masters alone do not
       count: Thorium Point is an outpost). Measured on QuestieDB's Forever data (2026-12-14,
       5-yard merge): 51 of 78 forges and 90 of 156 anvils are in towns, and the count stays the
       same out to 400 yards; the closest left out stand 445 yards off (Westfall's Moonbrook). The
       rest are at camps, mines, dig sites and ruins (Ironband's Excavation, Hillsbrad Fields).
       Both are in the world map button's menu too.
     - Forges and anvils come from Questie's lists (ProfessionStations.lua), kept to the entries
       with Forever spawns: 68 forges, 160 anvils. Every object QuestieDB names "Forge" or "Anvil"
       is on them; they add 4 forges and 10 anvils named otherwise. The anvils took the old Forges
       And Anvils row's switches.
     - Winter Veil's Smokywood Pastures vendors are left out (6 sold food). No other holiday NPC
       was among the spots.
     - A spawn listed twice is one; an NPC of several kinds is one icon (the first kind), its
       tooltip naming the rest. 57 NPCs were arrows, food and trade at once.
     - Zone maps show only their own zone's townsfolk (Questie's way): a city's are on the city.
     - Objects (mailboxes, forges) have no side; in the six capitals they take the city's.
       **Elsewhere they take their town's (0.51.0, `ns.SideObjects`, run when the scan ends).** Owner,
       2026-12-16: "a mailbox icon shows for me as alliance in the west horde city in desolace". An
       object takes a side when the townsfolk NPCs within `ns.TOWN_LINK` (250 yards) include at least 2 of
       that side, more than twice all the others together (the other side's and neutral "AH" ones). Then
       Only Your Faction's Townsfolk hides it from the other faction, and with that off its tooltip names
       the side in red. On QuestieDB's Forever data (2026-12-16, mailboxes only, NPCs with any flag past
       gossip and quests): 26 Alliance, 21 Horde (Shadowprey Village's among them, Nijel's Point's
       Alliance), 7 left to both (Booty Bay's two, Gadgetzan, Ratchet, Everlook, Cenarion Hold, Light's
       Hope: all neutral townsfolk), none on the wrong side.
     - Objects of one kind within 5 yards of each other are one (0.45.4, `ns.MERGE_YARDS`).
       NPCs are never merged.
     - Mailboxes are only the 55 entries Questie draws (0.47.1, `ns.MAILBOXES`, from Questie
       12.19.1's `Modules/QuestieMenu/Mailboxes.lua`, GPL-3.0). QuestieDB names 149 objects
       "Mailbox": 76 classic entries (under 200000), 14 between 200000 and 600000 and 59 above,
       131 spawns among those 73, from later versions of the game (602722 stands in Mount Hyjal).
       Taking every "Mailbox" gave Stormwind 42 (0.45.4 called them real; the owner's map with
       Questie's mailboxes on, 2026-12-13, shows 4: 142075, 144128, 144129, 144131). Questie's list
       is 54 spawns, every entry in QuestieDB. The one classic entry with a spawn that Questie
       leaves out is 144179 (1 spawn), left out here too. Darnassus (the owner's report of a
       missing mailbox, rechecked 2026-12-14 on QuestieDB 1.1.14): Questie's list has one, 142110
       outside the bank (41.6, 41.9), placed on Darnassus' map (1457), nothing drawn over it. QuestieDB
       adds 703896, four spawns around the auction house and Tradesmen's Terrace (54 to 62, 52 to 56),
       one of the later-version entries, like Stormwind's 696264 to 696751 that the owner's map showed
       Forever does not have. If Forever has mailboxes there after all, 703896 is the entry to add.
       Forges, anvils and meeting stones are
       classic entries but one (617854, a forge in area 16651, which Zones.lua does not place).
       NPCs need no list: the high ids with townsfolk flags are Forever's own (its barbers,
       transmogrifiers and capital battlemasters), and Questie draws the same NPCs from the same
       flags.
     - QuestieDB's language (0.45.1; its API doc keeps `GetRaw` for tooling, uncached and without
       corrections): titles and object names are matched with the getters while
       `l10n.currentLocale` is English, with `GetRaw` only otherwise, and only the getter's text is
       shown. Questie sets the language at login (`QuestieInit` stage 1), mostly mid-scan, so the
       check is per read and a listener on `l10n.onLocaleChanged` reads again. QuestieDB calls
       listeners bare: ours runs under `root.Try`. Real data: the same counts in English and German.
     - Bags and Potions added (Questie has both). Pet food is the food vendors. Not added, as not
       Forever's: Archaeology, Inscription, Jewelcrafting, Battle Pet Trainers, Arcane Reforgers.
   - Towns on continent maps (a zone's townsfolk chained within 250 yards share a `poi-town` icon:
     every capital is one town; 75 towns with the defaults), the
     nearest of each minimap kind on the minimap's edge (a setting, off), the hub search ("transmog",
     a name), and one chat note beside Questie.
   - Beside Questie (0.47.1, `ns.QuestieDraws` in MapIcons.lua): a kind Questie draws on a map is
     left to it there, so nothing shows twice. Questie draws a kind when `Questie.db.profile` has
     `enabled`, `enableMapIcons` (zone and continent maps; continent maps not with
     `hideIconsOnContinents`) or `enableMiniMapIcons` (the minimap), and every key in the kind's
     `questie` list is ticked in `townsfolkConfig` (Questie 12.19.1, MapIconVisibility.lua and
     QuestieMenu.lua). Forges answer to Forge and Anvils to Anvil (one row until 0.48.0), Food to Food
     and Drink to Drink (one row, Food And Drink, until 0.49.0). Profession Trainers has no key: Questie
     ticks each profession by its skill line (`townsfolkConfig[171]`, Alchemy; Riding 762), and its
     Known Professions (`townsfolkKnownProfessions`) adds the character's own. Since 0.49.1
     `ns.QuestieTrainers` names those professions and their trainers are left to it, trainer by
     trainer, on the zone map, the continent map's towns and the minimap (0.49.0 turned Profession
     Trainers on at first, and a Questie user saw their own trainers twice). Show Both With Questie
     (`questieBoth`, off) draws ours as well. Read under pcall, never changed. The grid dims a cell
     Questie has and says so in its tooltip; the minimap ticker keeps running while any minimap
     switch is on, since Questie's menu can change at any time.
   - The real scan (`probe-questiedb.js` with the bundle's own Townsfolk.lua): 2,530 spots placed,
     2.9 s in fengari for every NPC, object and vendor item, a small part of that in the client.
   - To check in the game: the grid's columns line up, the world map button sits under Questie's
     (0.49.2) and its round mask and border look like theirs, and the scan does not hitch.

## The full plan (owner, 2026-12-10)

Asked after testing step 2: "didnt we want it all, with like toggles for on minimap vs on continent
map vs on region map?", then for the final plan, what it needs, and how to be as complete as
Questie. Questie's Townsfolk menu on Forever (the owner's screenshot) is the bar.

**Goal.** Every icon a player looks for on a map, in one feature, each kind with its own switches
for zone maps, continent maps and the minimap, and its own size and opacity.

**Rows (the kinds).**

- Built: Dungeons; Raids; Boats, Zeppelins and Airships; Portals and the Tram (now inside the boats'
  switches: to become its own row).
- Townsfolk, the rows of Questie's menu on Forever: Flight Master, Innkeeper, Banker, Auctioneer,
  Mailbox, Repair, Class Trainer (the player's class), Weapon Master, Profession Trainers (a row per
  profession), Battlemaster, Barber, Transmogrifier, Spirit Healer, Forge (and Anvil); for one class
  only, Stable Master (hunters) and Portal Trainer (mages). Vendors: Food, Drink, Reagents, Poisons,
  Ammo, Bags, Trade Goods, Potions, Pet Food.
- Not ours: quest icons (Available Quest, Trivial Quest, Objective). Questie keeps them.

**Columns.** Zone Maps, Continent Maps, Minimap, Size, Opacity, on every row. Map Icons' own switch
still takes everything off; a part's switch takes its rows off.

**Where the player sets them.**

- A grid window (`/kwmap`, the hub card): one checkbox per cell, built with `root.UI`. Blizzard's
  page is one column and 30 rows of five would not read there; it keeps the main switches and opens
  the grid. Core needs options that Setups saves but Blizzard's page leaves out (a flag on the
  option), and Setups' `Fit()` already knows toggles and ranges.
- A quick menu from a button on the world map, as Questie's: tick a kind on or off everywhere, and
  open the grid from it. Built with Blizzard's menu code in the forever branch (to check:
  `MenuUtil` is FrameXML, outside the API lint).

**Data.**

- Townsfolk NPCs from QuestieDB at runtime (`root.QuestieDB()`; `lib.Npc.GetAllIds()`, then
  `npcFlags` against `lib.Enum.npcFlags`, which has Forever's own TRANSMOGRIFIER bit, `spawns`,
  `zoneID`, `friendlyToFaction`, `subName`, `name`). Read, never copied. KW Map Icons lists
  QuestieDB as an optional dependency; without it the townsfolk rows say so and the rest works.
- Spawns are percent on a zone (area id): an area id to uiMapID table generated from Forever's
  UiMapAssignment (already cached for Dungeon Entrances), then `C_Map.GetWorldPosFromMapPos` (in
  the API list) for the minimap's world spot.
- Profession trainers: Skill-Up's `Trainers.lua` already holds who teaches each rank and where,
  Forever's added teachers too, so a trainer's tooltip can say which ranks it teaches.
- Mailboxes, forges and anvils are objects: QuestieDB's `lib.Object` if it holds them for Forever
  (to check: Questie keeps its mailbox lists in its own code), else classic-db's gameobjects
  (mailbox type 19, forge and anvil spell focus), which miss Forever's new towns.
- Vendors by what they sell: QuestieDB items' vendor lists (Questie's way) or Loot Browser's
  ForeverDB vendors, whichever is fuller for Forever (to check).

**Better than Questie.**

1. Switches per map, per kind. Questie has one switch per kind, and Hide Icons On Continents for
   every icon at once, its quest icons too.
2. Size and opacity per kind. Questie has one townsfolk scale for the map and one for the minimap.
3. Towns on continent maps: one pin per town listing its services, not a stack of icons.
4. Nearest: `/kwmap bank` names the nearest banker, `/kwmap go mailbox` puts the game's waypoint on
   the nearest mailbox, and the hub's search finds "transmog".
5. Filters: the player's faction (Skyborne included), class trainers for the player's class,
   profession trainers for the player's professions (a switch), hunters' and mages' rows only for them.
6. Tooltips: name, title, zone and distance; a trainer's ranks; a click puts the game's waypoint on
   it (the player's click, as `/kwb go`).
7. Minimap rim arrows for chosen kinds, as Questie floats its icons on the minimap's edge.
8. OpenMap: per kind, ours on its stitched map or OpenMap's own.
9. Fast and light: the scan runs once per session in the background, a slice per frame; icons are
   pooled and made only for the map in view; the minimap reads a grid of nearby cells. Inside the
   client's per-addon caps (10,000 frames, 5,000 FontStrings, 500 timers).
10. Beside Questie: one note naming Questie's townsfolk types that now show twice (read from its
    choices, never changed).

**Work, in order.**

1. Core: grid-only options; the grid window; the world map quick menu.
2. Boats: a zone map switch and an opacity; Portals and the Tram their own row.
3. The townsfolk engine: scan, positions, filters, world map pins (zone and continent), minimap
   pins, tooltips, click to waypoint. Its own suite with a QuestieDB stub (flags, spawns, factions,
   and a few thousand NPCs to time the scan).
4. Rows, easiest first: flight master, innkeeper, banker, auctioneer, repair, transmogrifier,
   barber, battlemaster, spirit healer; class trainer, weapon master, stable master, portal
   trainer; profession trainers (Skill-Up's data); mailbox, forge and anvil; vendors.
5. Towns on continent maps, nearest and waypoint, rim arrows.
6. Ship: listings (KW Map Icons, and the bundle's, KW Dungeon Entrances' and KW Boats And
   Zeppelins' pointing to it), CHANGELOG, the hold lifted, the CurseForge project, a release.

**The owner's calls.**

- Three store pages (2026-12-10): KW Boats And Zeppelins, KW Dungeon Entrances, and KW Map Icons
  with everything, which is what the bundle carries. One release with everything, vendors in it.
- Which rows start on: since 0.49.0 (owner, 2026-12-13: "our default on icons is probably a bit too
  much"), Questie's four (flight masters, innkeepers, mailboxes, meeting stones) and the trainers of
  your class and professions, on zone maps; nothing of the townsfolk on the minimap; the rest off.
  Before, the proposal: flight master, innkeeper, banker, auctioneer, mailbox and transmogrifier.
  Sizes ("a little too big"): townsfolk 12 (Questie draws its at 16 x 1.2 x its 0.6 townsfolk scale,
  about 11.5), dungeons and raids 20, boats 18. Init writes every default into the saved slice, so a
  changed default needs a migration: `ns.MIGRATED` (the Registry contract) marks a new slice done,
  and `MigrateSaved` moves a value still at the old default to the new one.
- The quick menu: a button in the world map's corner (a setting hides it). Profession trainers are
  one row, with Only For My Professions, not a row each. Since 0.48.0 its left click hides every icon
  on the world map, as Questie's; since 0.49.0 its right click opens a menu of the kinds that stays
  open while the map changes, as Questie's (it opened the grid, which covered the map).
- Its place (0.49.2, owner's screenshot 2026-12-14: in the bottom right corner it sat on Blizzard's
  quest log toggle; "can we be near the questie spot?"): the top left column of map buttons. Forever
  moves Blizzard's map pin button to the canvas container's top left (Blizzard's forever code,
  `Blizzard_WorldMap/Camelot/Blizzard_WorldMap.lua`: TOPLEFT, 3, 0), and Questie's map and Journey
  buttons stack under it, 32 apart, through Krowi_WorldMapButtons-1.4. `StackSpot` (Grid.lua) counts
  the shown buttons in that library's list, reading its offsets, and takes the next place; with no
  library, the place under the pin button. It looks again each time the map opens or changes, as
  the library does. The library's license is All Rights Reserved: it is read where Questie loaded
  it, never copied. The button is built as Blizzard's pin button (32 square, the minimap's round
  background, the tracking border, the zoom button's highlight, a round mask on the map icon), and
  a right click no longer plays a click under the menu's own sound.

## Working with the others

- **Questie:** its data is read, never copied; its settings are never changed. Hide Icons On
  Continents is all or nothing (quest icons too), which is what Map Icons' per-kind columns fix.
- **OpenMap:** its API places pins over its whole map (`CanvasFromWorldPos`), puts our switches in
  its menu (`RegisterMenuToggle`) and glides its map (`ShowWorld`). It cannot read or change
  OpenMap's own switches, so the player turns off OpenMap's matching kinds. In a fight it hides
  Blizzard's canvas under a view of its own and carries only HereBeDragons' pins onto it, so pins
  placed the way Boats And Zeppelins' are vanish on its map until the fight ends (0.42.1).
  HereBeDragons-Pins was weighed for that and for the minimap: BSD, but Map Icons draws its own
  minimap pins (below) and stays free of a library; OpenMap's fight view is the one thing lost.
- **HandyNotes: MapNotes Forever** draws the same kinds: say so on the page, nothing more.

## How the three addons share the code (step 2 design, 2026-12-10)

**Parts.** Dungeon Entrances and Boats And Zeppelins stay whole features, with their own files,
options, saved slices, slash words and suites. Where Map Icons is loaded (the bundle and KW Map
Icons), they are its *parts*: `root.ID.parts = { entrances = "mapicons", transports = "mapicons" }`
(the bundle's Identity.lua; build.js writes it for a standalone from the manifest's `parts`). A part:

- has no hub card and no settings page of its own: its Enabled box and options show on Map Icons'
  page, under its title. Its search, slash words (`/kwe`, `/kwb`) and public functions stay.
- is on only while Map Icons is on and its own Enabled box is ticked, so Map Icons' switch turns
  every map icon off, and `/kwf entrances off` still works.
- keeps its saved slice, so nothing migrates: a bundle player's dungeon and boat settings are
  already Map Icons' settings. Setups keeps saving them as before.

So the bundle has one Map Icons card where Dungeon Entrances and Boats And Zeppelins were, and
nothing is drawn twice. In KW Boats And Zeppelins and KW Dungeon Entrances nothing changes, except
that they also yield to KW Map Icons (manifest `yieldTo`, checked at PLAYER_LOGIN beside the
bundle).

**Map Icons' own code** (Features/MapIcons): the page, the hub card, `/kwmap` (it names `/kwe` and
`/kwb`), and the minimap. A part hands it what to draw (`F.MinimapPins()`: world spot, icon, size,
opacity, tooltip lines), and Map Icons' options say which kinds show there (Dungeons, Raids, Boats
And Zeppelins On The Minimap) and how big. Townsfolk (step 3) come as a third part.

**The minimap** is drawn by our own code, with the same math as HereBeDragons-Pins (BSD,
`X-License: BSD` in Questie's copy, not embedded): the player's spot and the pin's, divided by
`C_Minimap.GetViewRadius()`, turned by `GetPlayerFacing()` when `rotateMinimap` is on, placed from
the minimap's center. East is the drop in the world's second coordinate, north the rise in its
first (the corpse points' order). None inside an instance (the game hides the position there).
**Smooth, as HereBeDragons-Pins does it** (owner, 2026-12-13: "learn how they display them smoothly";
0.47.4). HBD sweeps once a second for the pins in range (Questie's fix: 500 yards), and between sweeps
an OnUpdate moves the pins it holds, only when the player's x, y, facing, the zoom or the minimap's
scale changed. Ours: one ticker every `ns.TICK` (0.5 s) while a minimap kind is on and the minimap
shows sweeps for the icons within the view radius plus `ns.MARGIN` (150 yards), each held by a pin
of its own (its art set once; a pin keeps its icon from sweep to sweep), and the edge's nearest per
kind in key order. A frame on the minimap (`ns.MinimapDriver()`) moves the held pins each frame,
only when something moved. Before 0.47.4 a 0.1 s ticker re-placed every pin in loop order, so icons
stepped ten times a second and a pin could change icons between ticks. The OnUpdate is for following
the player, not an animation (those stay AnimationGroups); it stops with the ticker. An icon past 0.9 of the radius hides: no
arrow on the rim pointing the way (HereBeDragons' floatOnEdge), not built.

**Not in step 2:** the grid. The Settings panel lays a page out in one column; the kinds are
sections down that column instead. A real grid would need a custom control in Blizzard's panel.

**OpenMap, per kind:** Boats And Zeppelins already has Show On OpenMap's Map (off by default).
Dungeon Entrances gets the same option (off: OpenMap's own dungeons stand in), in its standalone too.
Not built yet; asked the owner 2026-12-10 whether before or after Map Icons ships (no answer yet).
