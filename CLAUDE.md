# WoWForeverMods

Ships one addon, **Krool World Forever** (`KroolWorldForever/`), for World of Warcraft: Forever
(launch 2026-11-04): a bundle of small features, each behind its own Enabled switch. Same shape as
the owner's Valheim mod KroolWorldUI. Research lives in `docs/`; read `docs/02-addon-platform.md`
before writing addon code.

## Platform facts (verified 2026-10-20 on beta 1.60.1.70450; live rechecked 2026-11-05, 2026-11-07 and 2026-11-18)

- Forever is a **Mainline** game type (same client/API as Midnight 12.1.5), NOT Classic Era. Use
  retail docs and the `forever` branch of Gethe/wow-ui-source.
- Midnight addon restrictions apply: **secret values** (combo points, threat, combat log, some chat,
  all unit tooltip data inside instances). Never compare or do math on a value that may be secret;
  check `issecretvalue` first. That includes boolean tests (`if x`, `x and y or z`): **UNIT_AURA's
  `updateInfo.isFullUpdate` is secret inside instances** (seen in the Deadmines, 2026-11-09). Aura
  reads there error ("Auras cannot be accessed when secret while tainted"): gate every aura read on
  `root.AurasSecret()` (`C_Secrets.ShouldAurasBeSecret`).
- `## Interface: 16001`, TOC `KroolWorldForever_Forever.toc`, detect with
  `WOW_PROJECT_ID == WOW_PROJECT_CAMELOT` (18).
- Creature GUIDs: the NPC id is the 6th field and reads fine in-game (stress test 2026-10-21:
  `Creature-0-6834-0-2-299-5CD49D4332` = Diseased Young Wolf). The bundle loaded with zero Lua
  errors there, and `_Forever.toc` is picked up. Since build 71037 (2026-11-20) the server, zone
  and spawn fields are scrambled; the NPC id still reads right (Kill Value's log, 2026-12-01).
- **An empty requirement in Forever's item data is not "none".** ItemSparse rows for Alterac Valley's
  gear name no standing, yet the vendors ask classic's (Don Julio's Band needs Exalted, seen in game
  2026-12-17; Loot Browser listed 43 such items under Any Standing until 0.52.1). ATT's vendor nodes
  omit it too. A generator keeps classic-db's requirement (standing, rank, skill) unless the game shows
  otherwise. The server's hotfix for Don Julio's Band (`Cache\ADB\enUS\DBCache.bin`) names none either:
  the red "Requires Stormpike Guard - Exalted" is the vendor's own check, shown only at the vendor and
  only while unmet (an Honored player sees no line on the Honored cloak), so a missing line proves nothing.
- **Realms are hidden** since 71037: other authors report `GetRealmName`/`GetNormalizedRealmName`
  answer "" or nil and `GetRealmID` 0 (CraftWise #382, 2026-11-21; not checked here), and the WTF
  realm folder is a number. Forever names are first and last (`Stone-God`); `root.CharKey()` gives
  that, the last name where the realm was (the owner's roster kept its keys across the change). Never key data on
  the realm alone, and remember "" is truthy.
- The client has per-addon Lua resource caps (`LimitedLuaResources`: 500 timers, 10000 frames, 5000
  FontStrings per addon), off (`Enabled = false`) during the stress test. Keep tickers few.
- Fog cannot be reduced: `volumeFog 0` reverts since the Sept 24 beta, and the stress test
  (2026-10-21) showed no lasting change from `ffxGlow`, horizon/farclip, `volumeFogLevel` or
  Compute Effects. No fog feature. See docs/07.
- Install folder is `World of Warcraft\_forever_`, Battle.net product `wowf` (confirmed 2026-10-20).
  Live launched (2026-11-04) on 1.60.1.70790. **Live is now 71542 (installed by 2026-12-22, the
  `.build.info`), Interface still 16001.** The allowlist is built from wow-ui-source `forever` at
  71542 (it tracks `wowf` since Nov 2); the build history is in docs/02. Builds drop every few
  days: rebuilding the allowlist makes `run.js` fail until Skill-Up's, Reagent Uses', Boats And
  Zeppelins', Food Reminder's, Dungeon Entrances' and Loot Browser's `Data.lua` (and its `Tab*.lua`), Skill-Up's `Trainers.lua`, Quest Trash's `Locks.lua`, Map Icons' `Zones.lua`, Flight Times' and Supplies Check's `Data.lua`
  are regenerated for the same build (commands in each generator's header);
  `tools/test/reagents/test.lua` pins the build too, and `tools/test/skillup/test.lua` pins the
  recipe count. Still no `WOW_PROJECT_FOREVER`.
- **Protected calls need a click.** `C_UI.Reload` (and anything else hardware-event restricted) is
  blocked with `ADDON_ACTION_BLOCKED` from a timer or event handler; the API docs carry no flag for
  it, so the lint cannot see it. The Setups test stubs model this (`HardwareDepth`, `BlockedCalls`).
  What the docs do flag (`HasRestrictions`: 281 calls, widget methods like
  `SetPropagateMouseClicks` included, blocked in combat on insecure frames too) the lint rejects.
  `SetRaidTarget` is protected outright (secure code only): mark through a
  `SecureActionButtonTemplate` macro (Rare Alert), whose attributes can change only out of combat.

## Bundle rules

- **One folder per feature** in `KroolWorldForever/Features/<Name>/`. Every file starts
  `local _, root = ...` / `local ns = root.Feature("<key>")`. The contract (title, description,
  options, slash, OnLoad/OnEnable/OnDisable/OnOptionChanged, ns:RegisterEvent) is documented at
  the top of `Core/Registry.lua`. Add the files to the TOC before `Core\Hub.lua` and `Core\Init.lua`.
  The `/kw` hub (`Core/Hub.lua`) shows a card per feature from `ns.icon`, `ns.blurb` and
  `ns.HubStatus()`; give a new feature all three. Feature windows use `root.UI` (`Core/Widgets.lua`);
  Auctionator prices and money text come from `root.AuctionPrice` / `root.Money` (`Core/Prices.lua`);
  a price's age from `root.AuctionAge` (mark it old with `root.AuctionStale`, over 3 days), and a
  refresh after each scan from `root.OnAuctionPrices`. World positions, zone names and the game's
  map pin come from `root.Map` (`Core/Map.lua`: Boats And Zeppelins, Skill-Up's trainers).
  The hub's search box takes results from any feature that defines `F.Search`/`F.SearchPage`
  (contract atop `Core/Search.lua`; Reagent Uses, Kill Value's drop search, Loot Browser and Map Icons' townsfolk). A resizable window calls
  `UI.Resizable(frame, key, minW, minH, onSize)`, which saves the size in `<db>.sizes`; `UI.Window` keeps
  where it was dragged in `<db>.positions` (a window with its own OnDragStop keeps its own). Every
  window has an Opacity slider in its footer: `UI.OpacitySlider(frame)`, kept in `<db>.opacity` by
  window name (0.44.2; not the Bags Full card or windows docked to Blizzard's). Give a new one the same.
  A feature can be another's *part* (`root.ID.parts`; Map Icons' Dungeon Entrances and Boats And
  Zeppelins): no hub card or page of its own, its switch and options on the host's page, on only
  while the host is (`root.HostOf`, `root.PartsOf`, `root.CardOrder`). Loop over
  `root.CardOrder()`, not `featureOrder`, for anything per card or per page.
- **Polish comes from the kit** (0.12.0): `UI.Window`/`UI.Polish` (open animation and sounds),
  `UI.Toast` for "done", `UI.Hover`/`UI.Selected`/`UI.Divider`/`UI.Empty`, `UI.FadeIn`/`Flash`/
  `Pop`/`Pulse`, `UI.Sound`, inline `UI.ItemIcon`/`InlineAtlas`. Animations are AnimationGroups
  only (no OnUpdate, no timers). A missing texture shows as a green square: use only atlases in
  `UI.ATLAS` or ones you prove in the forever atlas list and Blizzard's forever code, and note where.
- **Test stubs chain tooltip post-calls** like the client (every feature's hook runs), so a new
  tooltip feature must leave other features' tooltips alone and survive their fixture items.
- **No game calls at file scope** in feature files. `tools/settings-doc.js` and every test suite
  load all features outside the client. Do the work in OnLoad/OnEnable.
- **Settings come from `ns.options`.** The panel (`Core/Settings.lua`) is generic. Never hand-build
  Settings UI in a feature. Labels are Title Case and player-facing; the tooltip is the help text.
  Setups saves and applies every declared option automatically ("Krool World Settings" part), so:
  keep player choices in `ns.options` and learned data or caches out of them; change an option
  in code with `root.SetOption(F, key, value)`, never by writing `F.db` directly (it keeps the panel
  and `OnOptionChanged` in sync); a new option `type` needs a case in Setups' `Fit()`. Types:
  `toggle`, `range`, and `choice` (a dropdown: `choices = {{value=, label=}, ...}`, string values,
  checked with `root.ChoiceHas`). A feature that takes over another addon's saved data defines
  `F.MigrateSaved(sv)`; Init runs it before the roster and the slices read the table. Init writes
  every default into the slice, so a changed default needs one too: set `F.MIGRATED = N` (a new
  slice gets `db.migrated = N`) and move only values still at the old default (Map Icons, 0.49.0).
- **Tooltip hooks cannot be removed.** Register once in OnEnable and check `ns.enabled` inside.
- **General settings** (`Core/General.lua`, 0.50.0; `<db>.general`, account-wide, not a feature slice,
  so Setups never copies them). A tooltip hook on GameTooltip also returns early unless
  `root.TipsShown()` (Tooltip Lines: Always or while Shift/Ctrl/Alt is held; ItemRefTooltip always
  shows; a window's own row tooltips are not gated). Quiet Chat drops `ns:Print`/`root.Print` lines
  unless they answer the player: slash handlers, `UI.Safe` clicks and the compartment run under
  `root.Answer`. A raw `print` that can run unprompted (an event, a timer) goes through `root.Say`;
  error notices always print. `UI.Window`/`UI.Polish` windows take Window Scale and Lock Windows
  (`UI.Track`); `/kw reset` and Reset Windows clear `<db>.positions`/`sizes`. Launchers
  (`Core/Launchers.lua`, 0.55.0): the hub's and any feature's that sets `ns.launcher` (Loot Browser; a
  standalone keeps one, its feature's). LibDataBroker and LibDBIcon only through `LibStub` at login, never
  embedded; without LibDBIcon the addon draws its own button on the minimap's rim, none without a `Minimap`.
- **Advice only.** Features never delete, sell, loot or click for the player. Any action needs the
  owner's explicit OK. The one approved exception (2026-10-21) is **Setups**: it changes bars,
  bindings, macros, layouts, CVars and the addon list, only out of combat, with an undo snapshot
  taken first, and either on a confirmed click or (owner's request) automatically on a brand-new
  character's first login when the player has marked a setup "Use For New Characters". Brand-new
  means level 1 with zero XP, not merely "not seen by the addon yet" (that is the picker only). It
  may reload the UI by itself after a clicked apply that needs it (option, default on); the
  automatic apply opens the window on its result with Reload Now instead. Keep those guards.
  Brand-new also needs 0 money (0.18.0: level 1 bank alts). Setups applies only per-character state:
  account CVars, Edit Mode's account settings and `KroolWorldForeverDB` are shared by every
  character already, so "copying" them only rolls them back (Undo excepted). Never add an
  account-scoped part to an apply, least of all the automatic one.
  Rare Alert (owner's request, 2026-11-05) is not an exception: its target-and-mark runs only from
  the player's click or key on the secure button; the addon only points the button at the rare.
  One-Button Fishing (owner's request, 2026-11-12) is the same: it casts and reels only from the
  player's key or double right-click through bindings it re-points out of combat. It sets the
  soft-interact CVars only while the bobber is out and puts them back. Its Pole Key (owner's
  request, 2026-12-02) is the one binding that changes in combat: a secure state driver, with
  `[combat]` first, can there only hand the key back to its own job (Space jumps). The owner refuses any
  auto-delete ("definitely dont want auto delete anywhere"). The one delete (owner's request,
  2026-11-18) is the Delete button on Least Valuable's Bags Full card: `DeleteNow` in
  `BagsFull.lua` is the only caller of `DeleteCursorItem`, reached only from the player's click
  on Delete or Yes, Delete, one item per click, asked first by default (a rare or better item
  always). Never call it from an event, timer, scan or option, and never add a second caller.
  The card's Use button (owner's OK, 2026-12-04) is like Rare Alert: a secure item button the
  player clicks, out of combat; the addon only points it at the card's slot and never calls
  `UseContainerItem` itself.
- **Never let an error reach the client.** Tooltip and event work runs under pcall (the core
  dispatcher already wraps events).
- Saved data: `KroolWorldForeverDB.features.<key>` is the feature's slice (`ns.db`). Option values
  live directly on it.
- **Every feature also ships standalone** (owner, 2026-11-14), as "KW <Title>" in folder
  `KW_<Name>`, generated from this source by `tools/standalone/build.js`. So **never hard-wire a
  name**: globals, the saved-variable table, slash ids, frame and secure-button names, bindings,
  popups and Settings variables all come from `root.ID` (`Core/Identity.lua`); help text uses
  `root.cmd`. The collision suite fails on a name two copies would both write. A new feature needs
  an entry in `standalone/addons.json` and its folder in Identity.lua's `family` list (a test
  checks), a listing and logo, and a CurseForge project. Details: `standalone/CLAUDE.md`.
- **License: GPL-3.0 since 0.41.1** (owner, 2026-12-08; MIT before). Data may come from GPL-3.0,
  MIT, CC BY and CC BY-SA 4.0 sources, credited in README's License section; never Wowhead or Icy
  Veins (their terms forbid bulk copying). Every zip carries `LICENSE.txt` and `NOTICE.txt` (the repo's `NOTICE`: each data source and its terms, where the ForeverDB lines' "see NOTICE.txt" points; add a new source there too) (build.ps1, build.js).
- **Characters:** `Core/Characters.lua` is the only roster (`<db>.chars`, keyed by
  `root.CharKey()`, normalized realm). Every character is tracked by default, level 1s included;
  the owner opts bank and mule alts out (owner, 2026-11-14: `/kw chars`, `/kw untrack`, the hub
  button). A feature that lists characters filters with `root.Tracked(key)` and registers
  `root.OnForgetChar` to drop its own records. Untracking hides; it never deletes saved data.

## Tests and lint

- `cd tools\test; npm test` runs one fengari suite per folder (`tools/test/<feature>/stubs.lua` +
  `test.lua`). Each suite loads the whole bundle in TOC order. Then `tools/forever-api/api-lint.js`
  rejects any `C_*` reference, event or `Enum` not in Forever's API docs. It follows
  `local T = C_TradeSkillUI` aliases; an event name passed as a variable must come from a literal
  list in the loop just above. It also rejects a restricted call (`restricted` in the JSON); a use
  that only runs from the player's click, out of combat, says so with `-- restricted-ok: <why>`
  on that line or the one above (BagsFull's `DeleteCursorItem`). Verify an API by grepping
  `tools/forever-api/forever-api.json` before using it. Regenerate the allowlist with `build-allowlist.js` when a new build drops.
  `node run.js <suite> --verbose` runs one suite and prints its passing lines too. GitHub Actions
  runs `npm test` on every push (`.github/workflows/test.yml`).
- A new feature gets its own suite folder, including a check that `/kwf <key> off` silences it
  (run.js fails without one, and fails a suite that ran zero checks). `tools/test/core` covers
  Core with a made-up feature; a `stubs.lua` can build on another with `__include("camp/stubs.lua")`.
- `Secret()` and `issecretvalue` come from `tools/test/common.lua` for every suite. The stub errors
  when a secret is indexed, called, concatenated, ordered or used in math. Lua cannot trap a truth
  test (`if v`) or `v == 5`, so the suites cannot catch those: in feature code, `issecretvalue`
  comes first, before any other test of the value.
- Most suites' stub widgets return a no-op function for ANY unset key, so `frame.myField` reads
  truthy under test. Check fields with `type(x) == "table"`, or use a stub that returns nil for
  lowercase keys (the skillup suite does).
- Quest data comes from QuestieDB through `root.QuestieDB()` (`Core/QuestieDB.lua`): read
  `lib.Quest/Npc/Item/Object`, never the `LibQuestieDB`/`QuestDB`/`NpcDB`/`ItemDB`/`ObjectDB`
  globals. Since 0.44.3 it asks `GetLibQuestieDB(6, addonName)` (QuestieDB 1.1.12, contract 6;
  its maintainer asked in KroolWorldForever issue #1), so QuestieDB can name the addon to update,
  and reads the global only from a QuestieDB older than that. Tests stub `GetLibQuestieDB` and call
  `root._ForgetQuestieDB()` when they add or remove it (github.com/Questie/QuestieDB docs/api.md).
  Numeric fields read 0, not nil. Race masks exceed 32 bits: use arithmetic, not `bit.band`.
  Read the field getters: they answer in QuestieDB's language (`l10n.currentLocale`, set by
  Questie at login), and its docs keep `GetRaw` for tooling. Map Icons reads `GetRaw` only to
  match an English title while that language is not English (docs/features/mapicons.md).
- **In-game errors:** the dev install (`_forever_\Interface\AddOns`) has !BugGrabber and BugSack.
  After the owner `/reload`s, `node tools\bugs.js [filter]` prints the latest session's errors with
  stacks (`--all` for every session, `--locals` for locals). Read it before guessing at a bug report.
  BugSack never sees the bundle's own errors (every handler is caught), so bugs.js also prints the
  bundle's log (`KroolWorldForeverDB.errors`, `/kw errors` in game). Wrap feature code in
  `root.Try(F, where, fn, ...)` (prints once per session) or `root.TryQuiet` (tooltips: log only),
  not a bare `pcall` that drops the error; bare `pcall` is for probing an API.

## Releases (same rules as KroolWorldUI)

- **Every change to the addon gets a new version and a commit.** Patch for fixes, minor for a new
  feature. Write the `## x.y.z` CHANGELOG section, then `scripts\release.ps1 -Version x.y.z`
  (`-Publish` once project ids and tokens exist). **Commit the addon changes first**: it refuses
  while `KroolWorldForever\`, `standalone\` or `tools\standalone\` has uncommitted files, because the zip is built from the tagged commit
  (`build.ps1 -Ref`), not the shared working tree. It syncs the TOC version (and puts it back if
  the gate fails), runs the tests, regenerates the README settings tables, commits only
  TOC/CHANGELOG/README by pathspec, tags `vx.y.z`, builds `dist\KroolWorldForever-x.y.z.zip` from
  the tag, pushes, and creates the GitHub release with the zip attached. Never ship two builds
  under one version. The same run builds every standalone from the tag
  (`dist\<Folder>-x.y.z.zip`, attached too); versions are lockstep.
- **Held features ship to nobody.** An `addons.json` entry with `"held": true` is on the owner's
  game only, through the dev junction to this tree. Held now: Transmog Light (2026-12-11, until the
  owner sees it learn on and off from a Transmogrifier's dialog; docs/features/transmog.md), Flight
  Times (2026-12-12, until a timed flight shows how far the estimate ran and the grey undiscovered
  flight points show and sit right; the line under the cost is seen on Forever's flight map, the old
  TaxiFrame; docs/features/flights.md). Market Movers, Boats And Zeppelins, Dungeon Entrances, Loot
  Browser, Map Icons and Supplies Check were, until 0.21.0, 0.22.0, 0.40.0, 0.43.0, 0.45.0 and 0.54.0.
  - **What the hold does:** `build.ps1` drops held feature folders and their TOC lines from the
    bundle zip, `build.js --release` skips the standalone, `publish.ps1` never uploads it, and
    `settings-doc.js` keeps it out of the README.
  - **Other releases still run.** Leave the hold alone, and write no CHANGELOG bullet, TOC
    `## Notes` text, README feature line or `listings/bundle.md` line for a held feature.
  - **Lifting it is the owner's call:** remove `held`, add those lines, create the CurseForge
    project, then release.
  - **Local test builds:** `build.ps1` without `-Ref` writes `dist\*-<TOC version>.zip` and
    replaces the released zips of that version. Rebuild them with `build.ps1 -Ref v<version>`
    afterwards.
- The public download is that GitHub release; the README links `releases/latest`. `dist/` is
  git-ignored. If the push or `gh release create` fails, the script prints the commands that
  finish the release by hand; do not rerun it for the same version. If a standalone upload failed
  after the bundle went up, finish with `publish.ps1 ... -SkipBundle` (`standalone/CLAUDE.md`).
- `scripts\publish.ps1` (CurseForge + Wago): ids go in the TOC (`X-Curse-Project-ID`, `X-Wago-ID`);
  tokens are the user env vars `CF_API_KEY` and `WAGO_API_TOKEN`. Never write them to a file or
  echo them. CurseForge project 1804317 (slug `krool-world-ui`, created and approved 2026-11-14,
  public at https://www.curseforge.com/wow/addons/krool-world-ui); `CF_API_KEY` is set and verified against `/api/game/wow/versions` (Forever 1.60.1
  is id 17053). Uploads go through the API since 0.19.0 and come out tagged Forever 1.60.1; a new
  file shows as Processing in the authors console until CurseForge approves it, and the public
  page lists the older file until then. (0.18.0 went up by hand and the web uploader tagged it
  Retail 12.1.7.) Check the game version on every file. The page text is not uploaded by
  anything: see `standalone/CLAUDE.md`. Automatic Packaging stays off: release.ps1 uploads the tested zip itself. No Wago
  project yet. Standalones: publish uploads each manifest entry with a `curseId` only when its
  files changed (ledger `standalone/published.json`, committed by release.ps1); `-DryRun` shows
  the plan without the API. Wago Addons accepts Forever uploads now (checked 2026-11-16: its
  game list has `"forever":["1.60.1"]`, upload key `supported_forever_patches`; docs.wago.io
  does not show it yet).
- Commit with `git commit -F <file>`: PowerShell 5.1 mangles embedded quotes in native arguments.
  Write the file without a BOM: 5.1's `Set-Content -Encoding utf8` adds one, and it lands in the
  subject (0.47.1). Use `[IO.File]::WriteAllText($f, $text, (New-Object Text.UTF8Encoding $false))`.
- Stage only paths you touched (shared tree; never `git add -A`).

## Layout

- `KroolWorldForever/` shipped addon: `Core/` registry, settings, widgets, hub, lifecycle; `Features/`
  one folder each; `Bindings.xml` (Rare Alert's and One-Button Fishing's keys, loads by itself, not in the TOC).
- `tools/test/` test runner + suites; `tools/forever-api/` lint; `tools/killvalue-data/` the cmangos
  classic-db generators (`classicdb.js` reader; `checked.js` the same reader less the drops nothing else backs, which every
  generator that reads loot must load instead (0.71.0; docs/features/killvalue.md); `gen-data.js` Kill Value loot, `gen-nodes.js <build>`
  Kill Value's herbs, veins, fishing pools and loot objects (power crystals) with Forever's Lock skills, `gen-disenchant.js`
  Disenchant Value tables, `gen-immune.js` Kill Value's `Immune.lua`, creature immunities (since 0.66.0 from VMaNGOS's
  world db, not classic-db: `vmangos.js` reads the zip downloaded by hand into `cache/vmangos/`, `immunities.js` builds
  the letters, which lootbrowser-data's `gen-data.js` also puts on bosses and rares; names and icons in `Core/Immunity.lua`), `gen-added.js` its `Added.lua`,
  the drops Forever added to outdoor creatures, from ATT's zone files: run after lootbrowser-data's ATT cache changes); `tools/skillup-data/gen-skillup.js` Skill-Up Odds recipe thresholds from
  wago.tools `SkillLineAbility` (regenerate when a build changes recipes);
  `tools/skillup-data/gen-trainers.js <build>` Skill-Up's `Trainers.lua`, who teaches each rank and
  where (Forever's rank spells, books, flight masters and factions; classic-db trainers, vendors,
  quests and spawns; the teachers Forever added, by hand in `forever-teachers.json`; trainer fees from
  ForeverDB's Recipes.lua in Loot Browser's cache; same build check);
  `tools/reagents-data/gen-data.js <build>` Reagent Uses' recipe data (Forever's own tables from
  wago.tools, trainer levels and recipe sources from killvalue-data's classic-db sqlcache; run.js
  fails until it matches the allowlist's build, like Skill-Up's);
  `tools/transports-data/gen-data.js <TaxiPathNode.csv> <build> <TaxiNodes.csv>` the boat and
  zeppelin stops, their waits, each route's round trip and the flight master beside each dock (same build check; it needs
  both tables since 0.27.0); `tools/questtrash-data/gen-locks.js <build>` Quest Trash's
  `Locks.lua`, every item Forever's Lock table names (same build check; it shares killvalue-data's
  CSV cache); `tools/food-data/gen-data.js <build>` Food Reminder's food buffs and buff foods
  (same build check and cache; docs/features/food.md); `tools/entrances-data/gen-data.js <build>`
  Dungeon Entrances' doors, from Forever's Map and LFGDungeons tables (same build check and cache;
  docs/features/entrances.md); `tools/flights-data/gen-data.js <build>` Flight Times' flight path
  lengths, from TaxiPath, TaxiPathNode and TaxiNodes (same build check and cache; docs/features/flights.md);
  `tools/supplies-data/gen-data.js <build>` Supplies Check's class reagents, drinks, foods and ammunition (same
  build check and cache; docs/features/supplies.md);
  `tools/lootbrowser-data/gen-data.js <build>` Loot Browser's
  instances, bosses, rares, trash, zone drops and chances (Dungeon Entrances' list plus classic-db,
  joined with ForeverDB, Drop Tables, EG Link and ATT downloaded by hand into its `cache/`; regenerate after
  Entrances; same build check; docs/features/lootbrowser.md); its `gen-<tab>.js <build>` write the other tabs' `Tab*.lua`
  (`gen-upgrades.js` also writes each item's stats from ForeverDB's `Gear.lua` (`info`'s eighth field, 0.71.0), `equip`, the stats of items' on-equip spells, through `equipstats.js`: it needs
  SpellEffect, ItemEffect, ItemXItemEffect, SpellShapeshift and SpellCastingRequirements in killvalue-data's
  cache; `compare-equipstats.js <build>` checks them against the English tooltip parser; and `sets`, the item sets' pieces and
  bonuses, through `setbonus.js`, which gen-sets.js reads too and which needs ItemSet and ItemSetSpell in that cache)
  (order and inputs: docs/features/lootbrowser.md, "Limits and next steps"); `tools/mapicons-data/gen-zones.js
  <build>` Map Icons' `Zones.lua`, each area's map rectangle for placing QuestieDB's townsfolk (same build
  check and cache), and `probe-questiedb.js`, a dev tool that runs a Lua script against the installed
  QuestieDB outside the game; `tools/settings-doc.js` README
  settings tables; `tools/standalone/` the standalone generator and its tests.
- Reagent Uses (feature `reagents`, 2026-11-14) came from the separate repo Krool/ReagentUses,
  now archived; it keeps per-character `ns.db.known` / `ns.db.skills` keyed by the roster key.
- Skill-up chances are server-side and unpublished. Skill-Up Odds uses `0.08 + 0.92 x line` (yellow
  100%, 8% just below grey) scaled by the account's measured crafts. The owner's call 2026-11-09 was
  the straight line (174 crafts); 0.30.2 moved to this curve on 1,900 logged crafts (green ran 1.19x
  the line). The per-range counts stay as the check. Change the model only on new data; see
  docs/features/skillup.md.
- `scripts/` link-addon (dev junction), build, release, publish. `template/HelloForever` minimal skeleton.
- Format config: `stylua.toml` (tabs, Lua51). No luacheck: the static checks are run.js's syntax
  pass, its Lua slips check (no global written; no `local a, b = x and f()`) and the API lint.
- The hub (`Core/Hub.lua`) shows as many cards as the screen fits (`root.HubRows`) and scrolls the
  rest, and sets them side by side when widened (`root.HubColumns`: a column per 450-wide card), so a
  new feature needs no hub layout work.
