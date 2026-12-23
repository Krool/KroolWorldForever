# Skill-Up Odds

Folder: `KroolWorldForever/Features/SkillUp/` (key `skillup`, `/kwu`, `/skillup`).

The chance that a craft gives a skill point, shown in the crafting window, and a Next Skill Point
panel that ranks learned recipes by the gold a point costs on average.

## The odds: the curve, tuned by the account's crafts (0.13.0, curve 0.30.2)

- The crafting window (Forever uses the modern `Blizzard_Professions` UI) shows one of three
  skill-up arrows from `recipeInfo.relativeDifficulty`: Optimal (orange), Medium (yellow), Easy
  (green). Nothing finer reaches the client.
- Each recipe's yellow and grey skill are client data: `SkillLineAbility.TrivialSkillLineRankLow`
  and `TrivialSkillLineRankHigh` (wago.tools, build 1.60.1.70862). Green is
  `floor((yellow + grey) / 2)`; every recipe sampled against the classic tables matched.
  `recipeInfo.maxTrivialLevel` carries the grey value too; yellow is not in the API.
- The chance itself is rolled on the server and appears in no client table or API. Blizzard never
  published it; the wiki calls only orange (always) and grey (never) certain. The common community
  estimate is a straight line: `line = (grey - skill) / (grey - yellow)`, 1 at yellow.
- **Chance = min(1, k x curve)**, `curve = 0.08 + 0.92 x line` (100% at yellow, 8% on the last
  point before grey), `k = (points + 10) / (expected + 10)` over every yellow and green craft on
  the account: `expected` adds up the curve's chance for each craft (`ns.Expected`: 0.08 n +
  0.92 x the line's sum, which the counters keep as `exp`). `ns.PRIOR` (10) holds k near 1 until
  there are real numbers. Points a craft = chance: Forever gives no double points.
- **The curve (owner's go-ahead, 2026-12-02).** With the race below fixed, the owner's 1,157 yellow
  and green crafts (rebuilt from the log) gave 580 points: yellow sits on the line (0.99 of it),
  green about 20% above it, in both halves of the log and in 6 of 7 professions. `a + b x line`
  fits better than `k x line` (a 0.07, b 0.90 by likelihood, p about 0.004); the curve fixes
  a + b = 1 and leaves the level to k (0.959 on the owner's crafts). Since k scales every recipe
  alike it changes no ranking; the shape does: the line overstated a point's gold deep in green
  (x1.33 at line 0.15, x1.9 at 0.07).
- **Why (owner's decision, 2026-11-09).** 0.11.0 to 0.12.2 showed ten separately measured ranges
  (position between yellow and grey) and ?% under 10 crafts. With 10 to 30 crafts a range, next
  ranges disagreed wildly (50-60%: 7 of 10; 60-70%: 8 of 26), so one skill point could double a
  recipe's gold a point and reorder the panel, and a recipe that had just turned yellow showed ?%
  and sorted below nearly-grey ones. The owner's 174 yellow and green crafts then fit the line: 67
  points where it expected 62.7 (k 1.059), every range within noise of it but one.
- The ten ranges are still counted as the check on the curve: `/kwu` prints got against expected
  per range, and the tooltip shows the range the skill is in.

## How it measures

- `UNIT_SPELLCAST_START` for a known recipe reads the skill (before); `UNIT_SPELLCAST_SUCCEEDED`
  queues the craft. The skill after is read at the first skill change that raises it, at the next
  craft's success (a craft's own point never arrives before its success), or 4 s later. The gain is
  after minus before. While a newer craft is casting the timer waits for its success, up to 3
  rounds. When a point is counted, the craft still casting has its reading moved up: it started
  before that point arrived.
- **The race this fixes (0.30.2).** Until 0.30.1 the craft was read at the next craft's start.
  Crafting several at once, that start often comes before the server's skill update: the point
  went to the next craft (every logged +2 was a 0 then a 2), and when the 1.5 s timer read first,
  it was lost (39 points in 1,827 crafts). Orange read "83% measured". The counts are rebuilt
  once from the log: a craft's gain is the next craft's starting skill on the same profession
  (within 30 s) minus its own, and a 2's extra point goes to a 0 in the same run, an orange 0 first
  (orange never misses), else the nearest. `st.v = 3` (0.30.2) looked only two crafts each way and
  left 20 orange 0s and 4 orange 2s in the owner's log, where a run read late from its first craft
  (0, 1, 1, 1, 2); `st.v = 4` (0.30.4) rebuilds again with the whole run. Owner's log after it:
  orange 370 of 380, yellow and green 574 points, no 2 left. The 10 orange 0s left have no 2 in
  their run: the old code read the run's last craft before its point came, so the log never saw
  it. Orange at 370 of 380 is partly by construction (the extra points go to orange first), so it
  checks the rule only loosely. Crafts older than the log are dropped.
- Skipped, not counted: crafts with no reading from before the cast (instant crafts), crafts at the
  skill cap, crafts when the skill could not be read.
- The skill compared with the thresholds is the base skill, or base plus bonus (racials), whichever
  gives the arrow the client shows. When neither does, the craft is logged but not put in a range
  (`mismatch`, in `/kwu status`).
- Pooled account-wide (`SavedVariables`, not per character: every character on the WoW account
  adds to it; it reaches disk on logout, `/reload` or a clean exit, so a crash loses that session).
  Yellow and green crafts go into ten ranges by position `(skill - yellow) / (grey - yellow)`, each
  counting crafts, crafts that gave a point, points and the line's expectation. Orange and grey have
  a counter each; a measured orange rate replaces the rule only after 100 crafts whose 95% Wilson
  span ends below 95% (it was 10 crafts until 0.30.1, which let the race's 83% replace it). Per-recipe counts are kept too.
- `ns.db.stats.log` keeps the last 4,000 crafts raw (`recipe:skill:bonus:gain:arrow:time`), so the
  pooling (by position, across professions) can be checked later against per-profession data.
- The skill is read through `C_TradeSkillUI.GetProfessionInfoByRecipeID`, then
  `GetProfessionInfoBySkillLineID(child line)`, then `C_SkillInfo.GetSkillLineInfoByID` (the
  higher of the base and child line). `/kwu status` names the one that answered.

## Cost per point

- A craft: each Basic reagent slot at the cheaper of Auctionator's price and the vendor price seen
  at a merchant (`MERCHANT_SHOW`: trade goods and reagents, not extended cost). Optional reagents are
  left out. A reagent with no price leaves the cost unknown and is named.
- Minus the result's vendor price (option `resale`), or its auction price after the 5% cut when
  higher (option `resaleAH`).
- Gold a point = net cost / points a craft gives on average (orange counts 1 until measured).

## The result at auction (0.28.0)

- **On by default.** Until 0.27.0 `resaleAH` was off by default, so the panel never showed that a
  craft paid for itself. The owner hit it on Swim Speed Potion (2026-11-29): Swiftthistle 3s 87c,
  Blackmouth Oil 2s 70c and a vial against a potion listed at 15s 99c, about 8s 58c gained a
  craft, shown as a cost of 6s.
- **The one-time switch.** Defaults are written into the slice on first load, so a saved "off"
  cannot be told from the old default. `OnLoad` turns it on once and marks `db.auctionDefault = 1`
  (learned data, not an option); an "off" set after that stays.
- **Gear, capped at its usual price.** Many sellers make the price of a potion or a bar (stack size
  from `C_Item.GetItemInfo`); one listing can make the price of a piece of armor, and Auctionator's
  API gives the lowest listing only, with no count. Until 0.42.3 a result that did not stack counted
  at the vendor price unless `resaleGear` was on. The owner (2026-12-08): "just using vendor for
  gear feels wrong", so `resaleGear` is on by default (turned on once with `db.gearDefault`, like
  `auctionDefault`) and gear counts at its auction price after the cut, but never above Market
  Movers' usual price for it (`resaleCapped`), so one high listing does not make a craft look
  cheap. The tooltip says gear sells slower. With the option off, `CraftCost` keeps what the
  auction would bring in `unsold` and the tooltip says it is not counted.
- **A result not in the item cache** has no stack size. It counts for nothing, its id goes in
  `ns.waiting`, and `GET_ITEM_INFO_RECEIVED` for it re-prices the panel.
- **Below zero.** A net below zero gives a gold a point below zero, shown green with a plus. A
  paying recipe near grey shows a bigger gain a point than one at yellow: it takes more crafts to
  the point and each one pays. Grey recipes are not listed, however well they pay.
- **Not there:** how many are listed, or how fast they sell. Market Movers keeps the listed count
  from full scans, but only in the bundle; the standalone has no such data.
- Not seen in the game yet.

## Auctionator (0.13.0)

- `root.AuctionPrice` is Auctionator's last-seen minimum buyout. `root.AuctionAge`
  (`API.v1.GetAuctionAgeByItemID`) is the days since the item was last seen at auction.
- Stale = older than `root.STALE_DAYS` (3, `Core/Prices.lua`, shared with Kill Value and
  Disenchant Value since 0.13.1). A stale reagent price still prices the craft (better than
  no cost) but loses to any known vendor price, and the tooltip ("Auction prices up to N days old")
  and the panel row ("old prices") say so. A stale price never values the result (resale option).
  Each reagent's source in the tooltip carries its age ("auction, today").
- `root.OnAuctionPrices(fn)` registers once with `API.v1.RegisterForDBUpdate` (full and
  incremental scans) and fans out; Skill-Up Odds re-prices the open panel. `/kwu status` says
  whether the hook took.
- Auctionator keeps only a daily minimum, so one cheap listing sets the price. Its mean price
  (`Database:GetMeanPrice`) is internal, not `API.v1`, and skips days (it reads a string-keyed
  table with a number), so it is not used. 0.38.0 answers this from Market Movers' record instead.

## Current or usual prices (0.38.0), and the grind's worth (0.39.0)

Owner, 2026-12-07, after the research in `docs/research/data-sources/price-robustness.md`: "we
need to like heavily lean toward the current prices tho because if im gonna go build this thing
right now i care a lot about current prices. maybe its a toggle defaulted to current but with some
protection or warning about low volume low price listings. the other side of the toggle would show
the median and resort the items accordingly."

Then, on 0.38.0's "few listed" mark (under 5 units): "its really not an issue of being too few
listed, its like if the mithril bar is usually 1g10s or whatever, someone lists one for 75s trying
to get other people to list that low but theres no volume to actually buy enough mithril for your
craft grinding. the server is massive, the low volume as in theres not enough on the auction house
at all is a pretty unlikely case for most resources." So 0.39.0 prices what buying the grind's
materials costs, and "few listed" is gone.

- **The grind:** `ns.BatchCrafts(o)`, the crafts the next `BATCH_POINTS` (10) points take with the
  recipe at its odds (a craft a point on orange; 1 / chance after; fewer points when grey comes
  first). `Evaluate` passes it to `CraftCost(id, unknown, sch, crafts)`, and each reagent is
  priced for `qty x crafts` units (`rg.need`). Without odds (a recipe's tooltip, the cap)
  `BATCH_CRAFTS` (10).
- **The depth (`Depth.lua`):** the full list of listings for one item is in the client only after a
  search for it. Every `COMMODITY_SEARCH_RESULTS_UPDATED`/`_ADDED` (the Buy tab, Auctionator, or
  Check Prices) is kept in `ns.db.depth[faction][item] = { at, p = {prices}, q = {units}, full }`,
  cheapest first, the player's own listings (`numOwnerItems`) left out, at most 60 prices from 1,000
  rows, for `DEPTH_HOURS` (12; pruned at load). `ns.BuyCost(id, need)` averages the cheapest that
  cover `need`; units past the list are priced at its dearest price, and `short` is set only
  when the list was complete (`HasFullCommoditySearchResults`). One 75s bar among hundreds at
  1g 10s barely moves the price of 40.
- **Check Prices:** a button over the panel's footer while the auction house is open (`/kwu check`
  too). It searches the ranked recipes' materials, best recipe first, not vendor-bought, not
  searched in the last 10 minutes, at most 12: `SendSearchQuery(MakeItemKey(id), price ascending)`,
  one at a time; the next goes when the results come, `AUCTION_HOUSE_THROTTLED_SYSTEM_READY` when
  throttled, or after 4 seconds without an answer. The button counts ("Checking 3 of 12"); closing
  the auction house stops it. It only searches: buying, bidding and posting are restricted calls and
  never made.
- **Without a search:** Auctionator's lowest listing, unless it is under `LOW` (0.75) x the usual
  price from Market Movers' record: then it is taken for bait, priced at the usual, and marked
  "low listing" (row tag, tooltip "Low listing: Mithril Bar 75s, usually 1g 10s", Craft Profit
  "(low listing)"). The search, when it comes, settles it either way.
- **Not enough listed:** fewer units than the grind needs, from a complete search or the record's
  latest scan. Row tag, tooltip "Not enough listed: Mithril Bar 12 of 40 for 40 crafts", Craft
  Profit "(not enough listed)". The row tag order: old prices, not enough listed, low listing.
- **What the result sells for** is the item's lowest listing as it is (`AuctionOf(id)` with no
  need): to sell, you list under the cheapest, bait or not.
- **The record:** `root.PriceInfo(id)` (`Core/Prices.lua`) asks Market Movers
  (`MarketMovers/Core.lua` `ns.PriceInfo`): the units its latest full scan listed (nil once that scan
  is over `root.STALE_DAYS` old) and the usual price, the median daily average of up to 7 days
  before it (Market Movers' own "usual").
- **Option `prices`** ("Auction Prices", a choice, default `now`): `usual` takes the record's
  median when it has one (the current price stands in before a day is behind it), and no depth or
  bait check. Its age is the days since the record's scan, so an old record loses to a vendor price
  like an old auction price. The "Usual prices" check box under the panel shows only while Market
  Movers is on (`ns.HasUsual`); `/kwu prices` switches it, or says it needs Market Movers.
- **The standalone** (KW Skill-Up Odds) has no Market Movers: OnLoad takes the `prices` option out of
  `ns.options` before the settings panel is built, so there is no usual price and no bait check.
  The depth and Check Prices work the same.

## A steady panel (0.13.0)

- `ns.Rank` is the plain ranking: tier (odds and cost known, cost only, neither), then gold a point
  (or craft cost), then name.
- The panel passes it through `ns.Steady(list, previous order)`: recipes start in the order on
  screen (new ones after), then each moves up past every recipe it clearly beats: a better tier, or
  a gold a point cheaper by more than `ns.STEADY` (10%, at least 1 copper). Opening the panel or
  switching profession starts from the plain ranking.

## Window hooks

- Rows: `ScrollUtil.AddInitializedFrameCallback` on `ProfessionsFrame.CraftingPage.RecipeList.ScrollBox`
  (fires after Blizzard's own row init; the source says it is there for addons). A FontString at the
  row's right edge, the name shortened to clear it, a hover-only hit frame (`SetMouseMotionEnabled(true)`,
  `SetMouseClickEnabled(false)`) so a click still selects the recipe. Not
  `SetPropagateMouseClicks`: Blizzard flags it `HasRestrictions`, and the game blocked it when the
  list filled in combat (BugGrabber, 2026-11-27; fixed in 0.28.5).
- Forever's `ProfessionsFrame` has a column of profession tabs down its right edge (Camelot
  `Blizzard_ProfessionsFrame.xml`: `ProfessionsOverviewTab` at TOPRIGHT y -60, then the shown
  `rightProfessionTabs`, each a `LargeSideTabButtonTemplate` sized to the `common-sidetab` atlas).
  0.12.0 docked the panel over that column; seen in game 2026-11-07.
- Panel: a `ButtonFrameTemplate` parented to `ProfessionsFrame`, docked at its TOPRIGHT plus the
  overview tab's width, so it sits past the tab column. Closing it sets the Panel option off
  (`root.SetOption`). Its toggle is our own `LargeSideTabButtonTemplate` tab under the lowest
  shown profession tab (re-placed after `RefreshRightTabs`), unchecked so it never looks like the
  open profession. Row click: `C_TradeSkillUI.OpenRecipe` (below).
- **Row click (0.34.2).** The owner (2026-12-05): a click "sometimes ... shows it and sometimes it
  doesnt". Blizzard's code (wow-ui-source forever 71309) handles the client's answer,
  `OPEN_RECIPE_RESPONSE`, by rebuilding the list (`CraftingPage:Init`), and two things made it miss:
  - **Collapsed categories.** The rebuild collapses the categories that were collapsed when the
    window last closed (`CraftingPage.collapses`, stored only on hide), not the ones collapsed now.
    The list then selects among expanded rows only (`SelectElementDataByPredicate`, through the
    tree view's `ExcludeCollapsed`). So a recipe under a category collapsed at the last close was
    never selected, and the window kept the old recipe. The click now finds the recipe in the
    list with collapsed rows included and removes its categories from that stored set first. It
    only removes entries: what the player collapsed elsewhere stays.
  - **Search and filters.** A recipe the search box or a filter leaves out is not in the list at
    all. Those are the player's settings, so nothing is opened and a toast says what hides it: the
    search, the Unlearned filter (for an unknown recipe) or the filters.
  - The selection itself stays Blizzard's: the addon only asks the client and edits that one
    table, so a click cannot select a recipe the window would not. **Unseen in game:** that
    removing the entry leaves crafting unaffected (`CraftRecipe` carries no restriction in the
    API docs).
- **Clicks lost to refreshes (0.34.3).** After 0.34.2 the owner still found the panel slow to answer
  clicks ("doesnt respond to clicks well"), with nothing in BugSack. `RefreshPanel` hid every row
  and showed the used ones again, and the client drops a click when its button hides while the
  mouse is down. Refreshes come 0.2 s after each bag change (every craft), each Auctionator scan,
  each skill or list update and each result the client loads, so clicks were lost now and then.
  Now the rows are filled in place, only rows left unused are hidden, and a row with its tooltip up
  redraws the tooltip.
- **Click record (0.34.3).** `ns.db.clicks` keeps the last 20 clicks: the recipe, what the click
  did (`list`: see the next bullet), and the recipe the window showed half a second later
  (`showing`, `landed`). Read it from SavedVariables before guessing at a click report.
- **The list selects it (0.35.2).** Owner, 2026-12-06: "i still click recipes and it doesnt
  properly select the recipe in the ui". The click record had Green Iron Shoulders found in the list
  on 11 of 13 clicks, and the window still on Sharpening Wheel (the recipe shown before) half a second
  later. Blizzard's `OPEN_RECIPE_RESPONSE` handler puts the answer off until the next
  `TRADE_SKILL_LIST_UPDATE` while `IsDataSourceChanging()`, or when the answer's expansion line is
  neither the one shown nor its parent's child; which of the two held is not known. Now a click on
  a recipe the list holds opens that row's collapsed categories in the list as it stands
  (`node.parent:SetCollapsed(false)` up the tree), then calls the list's own
  `RecipeList:SelectRecipe(recipeInfo, true)`. That fires the same selection event a click on the
  row does (`ProfessionsRecipeListMixin.Event.OnRecipeSelected`, which the crafting page answers
  with its schematic) and scrolls to it. `OpenRecipe` is the fallback when the list cannot be
  read or does not select it. The stored collapses are still cleared, so a later rebuild keeps the
  categories open. Taint: this runs Blizzard's selection from addon code. `CraftRecipe` is not
  restricted (the API docs, 71309), so crafting after it is not blocked. **Unseen in game.**
  Logged `list` values: `selected`, `found` (in the list, the client asked), `unread` (no list,
  the client asked), `hidden`, `unknown`.
- **Unknown recipes are never in the list (0.35.2).** Forever's Camelot
  `Professions.GenerateCraftingDataProvider` calls `C_TradeSkillUI.SetShowUnlearned(false)` on every
  rebuild, and its filter menu (Camelot `SetupFilterMenu`) has no Unlearned entry. 0.34.2's toast
  ("tick Unlearned in the list's filter") could not be followed. A click on an unknown recipe now
  says how it is learned, from the data's source letters, and asks nothing of the client.
- Recipes are enumerated from the data (the profession's line), not `GetAllRecipeIDs` /
  `GetFilteredRecipeIDs`: those are not in the generated API docs, so the lint rejects them.

## Recipes you do not know (0.34.0)

**Owner's request, 2026-12-05:** "can the skill thing have like a toggle for unknown recipes and
you could see the skill gain from those and make it clear whats known/not and allow you to toggle
it off/on".

- **Option `unknown`** (Show Recipes You Don't Know, off by default). A check box under the panel
  (`UI.Check`, Show recipes you don't know) sets it too, through `root.SetOption`, and so does
  `/kwu unknown`. The panel grew 24 px for it.
- **Which recipes.** Reagent Uses' generated data (`root.features.reagents.Data.recipes`), not
  Skill-Up's own table: that one is all of SkillLineAbility, so it still holds recipes nothing
  teaches (vanilla's never-learnable ones), which Reagent Uses' generator drops. A recipe is offered
  when the client does not know it (`GetRecipeInfo` is nil or `learned` is false), it is in
  Skill-Up's table, and the base skill has reached the skill it is learned at. That is Reagent Uses'
  learn skill (Forever's recipe item, else the classic-db trainer level moved with Forever's
  yellow). When the data has none (51 recipes since 0.34.1's hand-read sources), the yellow skill
  stands in, since a recipe can always be learned by then, and the tooltip says so. Recipes the
  profession starts with (`S`) are never offered. KW Skill-Up Odds embeds Reagent Uses for this
  (`standalone/addons.json`).
- **Its odds.** An unknown recipe has no arrow, so it is held against one skill: the base skill, or
  base plus bonus when more of the learned recipes' arrows matched that (counted in each `ns.Rank`,
  only where the two give different bands; `ns.UnknownSkill`). Then the same curve and scale as a
  learned recipe.
- **Its cost.** `GetRecipeSchematic` as for any recipe. If the client gives none for a recipe the
  player does not know (unverified in game), its reagents come from Reagent Uses' `uses` table,
  turned around once (`ns.DataSchematic`). The result is then not counted, because the data has no
  count for it, and the tooltip says so. What learning costs (a trainer's fee, a recipe item) is
  never counted, and the tooltip says that too.
- **How it looks.** It is ranked with the learned recipes by the same rules, so it can come first.
  Its icon is desaturated, its name blue (`ff7fbfff`), its rank number grey, and its detail line starts
  `not known: trainer` (or vendor, drop, fishing, quest, recipe, or "where unknown"). The tooltip
  title ends `(not known)` and its first line says how and from what skill it is learned.
- **The crafting window's list.** Blizzard's own Unlearned filter (`C_TradeSkillUI.SetShowUnlearned`,
  the window's filter menu) lists unlearned recipes. With the option on, such a row gets odds when
  the player could learn it now. The addon never changes that filter.
- **Not handled:** specialization recipes (Gnomish or Goblin Engineering, Dragonscale, Elemental
  or Tribal Leatherworking, Armorsmith or Weaponsmith) are offered to everyone who has the skill.
  A trainer's level requirement is not checked either.
- **Unverified in game:** whether `GetRecipeInfo` and `GetRecipeSchematic` answer for recipes the
  player does not know, the check box's place under the rows, and that a click on an unknown row
  (`C_TradeSkillUI.OpenRecipe`) does nothing harmful.

## Craft profit on recipe tooltips (0.35.0)

Owner, 2026-12-06: "when i look at a recipe, i see vendor price, auctino price, but i also want to
see recipe profit listed below that". `Profit.lua`, option Show Craft Profit On Recipe Tooltips
(on by default).

- **Which recipe:** Reagent Uses' `Data.teaches[recipe item] = recipe`, written by its generator
  from Forever's ItemEffect (the same teaching effects it already used to drop recipes nothing
  teaches). 1,682 recipe items at 71309; none teaches two kept recipes (the generator would leave
  such an item out).
- **The line:** `Craft Profit  +1g 20s` (green) or `-30s` (red), then a grey line with what the
  result sells for and what the materials cost. It is added by an Item tooltip post-call, after
  Auctionator's (it loads first), so it sits under its Vendor and Auction lines.
- **Materials:** `ns.CraftCost`, as the panel prices them: the cheaper of a vendor price seen at a
  merchant and Auctionator's, the cheapest of a slot's alternatives. The client's schematic first;
  when it has none (`GetRecipeSchematic` on another profession's recipe may return nothing), Reagent
  Uses' data, and then a craft is taken to make one.
- **The result:** its Auctionator price after the 5% cut, or its vendor price when that is more,
  times the average a craft makes. Unlike the panel, gear's auction price counts here (Value Gear At
  Auction Too is about ranking skill points; on a recipe's tooltip it is the only price there is).
  An old auction price (over 3 days) is used and marked "(old prices)", as Disenchant Value does.
- **No number:** "no price for <item>" names the material or result with no price; without
  Auctionator, "needs Auctionator prices". An enchant makes no item: no line.
- **Not seen in the game yet:** where the lines land on a recipe tooltip next to Auctionator's, and
  whether `GetRecipeSchematic` answers for a recipe of a profession the character lacks.

## Who sells a recipe you have not learned (0.36.0)

Owner, 2026-12-06: "i dont see rapter hide harness on my night elf in darnassus, how can we clarify
where to learn it", then "same with forceful armor kit". `Sellers.lua`.

- **What was wrong:** the panel said "not known: vendor" (Raptor Hide Harness) or "not known:
  recipe" (the Forceful kits, Forever's own patterns, which neither the client tables nor the
  classic-db place). Wowhead's Forever pages (read 2026-12-06): Pattern: Raptor Hide Harness is
  sold only by Tunkk (Hammerfall, Horde, one in stock); Wowhead says it becomes Pattern: Raptor
  Hide Belt on a move to the Alliance. Pattern: Forceful Heavy Armor Kit: Saenorion (Darnassus) and
  Nioma (The Hinterlands) for the Alliance, Mahu (Thunder Bluff) and Jangdor Swiftstrider (Feralas)
  for the Horde. Pattern: Forceful Medium Armor Kit: eight vendors, both capitals of each side.
- **Source: QuestieDB, read in game.** Its Forever data (1.1.7) carries `vendors` (item field 14)
  for these patterns, Forever's new ones included: Forceful Medium's eight match Wowhead's; Forceful
  Heavy's has three of the four (no Nioma). Nothing is baked from it: the addon reads its public
  `Item.vendors(item)` and `Npc.name / spawns / friendlyToFaction(npc)`, from the library
  `root.QuestieDB()` gets (QuestieDB is GPL-3.0; Quest Trash reads it the same way). Without QuestieDB the panel shows the source letters as
  before, and the tooltip says QuestieDB would name the vendors. The standalone lists QuestieDB as
  an optional dependency (TOC OptionalDeps and the CurseForge relation).
- **Which items:** Reagent Uses' `Data.teaches`, turned around (recipe -> its recipe items).
- **Where they stand:** `spawns` is `{ [AreaTable id] = { { x, y }, ... } }`, x and y in percent
  of that zone's map. `C_Map.GetAreaInfo(area)` names the zone; the zone's map is the Zone map of
  that name found by walking `C_Map.GetMapChildrenInfo` down from Azeroth (947), Kalimdor and the
  Eastern Kingdoms (both names are the client's, so it holds in any language).
  `C_Map.GetWorldPosFromMapPos` turns the spot into a world position for the distance and the map
  pin (`Core/Map.lua`). A zone with no map found keeps its name and no distance. The pin goes on
  the vendor's own zone map first (Darnassus lies inside Teldrassil's outline), then where the
  client places it.
- **Sides:** `friendlyToFaction` "A", "H", "AH" (both); nil (hostile to both) is left out. The
  player's side's vendors are listed nearest first (another continent's after, by name); when only
  the other side's sell it, the row reads "Horde vendor" and the tooltip "Only Horde vendors sell
  it: Tunkk, Arathi Highlands." Since 0.37.0 (owner, 2026-12-07: "its still showing raptor hide
  harness on my Night elf") such a recipe is left out of the panel (`ns.OtherSideOnly`) unless its
  letters also hold a trainer, drop, fishing or quest; so the tag shows only on those. Nothing is
  hidden without QuestieDB or for a recipe no vendor sells. A neutral auction house may still sell
  the pattern; the panel does not count on it.
- **The panel:** an unknown row's tag is "not known: vendor, <nearest's zone>". Its tooltip adds
  "Sold by:" and the nearest three (zone and distance), then "Click for a map pin on the nearest."
  A click pins the nearest and toasts "Map pin on Saenorion, Darnassus (40 yards): sells Pattern:
  Forceful Heavy Armor Kit." (click log: `pinned`). The learn line says "a recipe a vendor sells"
  where QuestieDB names a vendor and the data had only "R".
- **Cost:** each recipe's vendors and each NPC's spots are read once a session (`ForgetSellers`
  clears them); the distance is worked out on each panel fill, from one `PlayerSpot`.
- **Unseen in game:** that QuestieDB's `Item` and `Npc` tables answer these fields as Quest
  Trash's do, that `GetAreaInfo` and the map names agree for every zone, and Forever's map tree
  under 947.

## Recipes only a few trainers teach (0.42.4)

Owner, 2026-12-08: "where is dragonscale gauntlets learned? i dont see where its from", then "addon
isnt clear". The tooltip said "Learn it from a trainer, from skill 200", which reads as any
Leatherworking trainer. Only Peter Galen (Azshara, Alliance) and Thorkaf Dragoneye (Badlands, Horde)
teach it, and only to Dragonscale Leatherworkers, a specialization their own quest grants at level 40
and Leatherworking 225.

- **Data** (`Trainers.lua`, from `gen-trainers.js`): `taught[recipe] = { npc, ..., spec = }` for every
  recipe whose source in ReagentUses' Data.lua is `T` alone and that 6 or fewer trainers teach (209
  at build 71309, 29 with a specialization). `specs[spell] = { name, who =, line =, { npc, level,
  skill, quest title }, ... }`. Every NPC named is in `npcs`, which also gained `title` (the
  subtitle: "Master Dragonscale Leatherworker"). A recipe not in `taught` is taught by every trainer
  of its rank and keeps "a trainer".
- **Who teaches it:** npc_trainer and npc_trainer_template list the teach spell (10620), which
  learns the recipe (10619) through its learn effect (effect 36 in classic-db's spell_template, as
  reagents-data does). Profession trainers only (trainer type 2), standing somewhere, not hostile to
  both sides. Forever's own added teachers (`forever-teachers.json`) teach ranks only, so a recipe
  Forever also lets someone else teach would be named by the classic-db's trainers alone.
- **The specialization is derived, not named.** A spec is a trade skill spell (effect 47) that a quest
  rewards (rewspell or rewspellcast), at rank 5 or later of a trade skill's spell chain (the chain
  rules out Poisons, Cooking and First Aid), and in Forever's SpellName. Its own NPCs give that
  quest, carry it as `creature_template.trainerspell` (Armorsmith 9788, Weaponsmith 9787), or share
  a subtitle with one that does (Vazario Linkgrease, Master Goblin Engineer, beside Nixx
  Sprocketspring, who gives the quest). A recipe needs a spec when every teacher is that spec's
  own. Found: Armorsmith, Weaponsmith, Dragonscale, Elemental and Tribal Leatherworking, Gnomish and
  Goblin Engineer. Not found: Master Swordsmith, Hammersmith, Axesmith (no quest or trainer spell
  in the dump) and Master Shadoweave Tailor (not a spec in vanilla data), so those recipes show their
  teachers without a specialization line. The classic-db holds no recipe-to-spec link; this is the
  rule's reading of it, checked by `Trainers.lua`'s data sentinel in the suite.
- **Tooltip** (`ns.WhereTaught`, `ns.TeacherLines`, `ns.LearnLine`; NextRank.lua and UI.lua):
  "Only Dragonscale Leatherworkers can learn it, from skill 225." The skill is the later of the
  recipe's learn skill and the quest's (Gauntlets: 200 and 225), while the character lacks the
  spec. Then, when they lack it, "Needs Dragonscale Leatherworking first: a quest from Peter Galen,
  Azshara at level 40 and Leatherworking 225." (the quest's own level and skill; givers of the
  player's side, nearest, two at most), and "Taught by:" with the nearest three
  ("Peter Galen, Master Dragonscale Leatherworker, Azshara (1,240 yards)"), "and N more", and "Click
  for a map pin on the nearest." A recipe with teachers but no spec reads "Only some trainers teach
  it, from skill N". When only the other side's trainers teach it: "Only Horde trainers teach it:
  ...". The player's spec comes from `C_SpellBook.IsSpellKnown`; if the client will not say, the
  answer is unknown and nothing is hidden.
- **Panel and click:** a row's tag reads "needs Dragonscale Leatherworking", "trainer, Azshara" or
  "Horde trainer". A click pins the nearest teacher (if no vendor sells it), toast "Map pin on
  Peter Galen, ...: teaches ...". The ranking of recipes you could learn now leaves out a recipe
  that needs a specialization you lack, or that only the other side's trainers teach
  (`ns.CannotLearn`), as it does for vendors' (`ns.OtherSideOnly`).
- **What learning it costs** (owner: "on these unknown things like tough scorpoid breastplate that is
  a buyable recipe i wish it showed the recipe cost when hovered"): the tooltip line "Learning it costs
  40s at a vendor, 1g 20s at auction, not counted in a point's cost." (`ns.CostText`; no line when
  nothing is known; it replaced "Not counted: what learning it costs."). `Trainers.lua` `costs.buy[recipe]`
  is Forever's ItemSparse BuyPrice of the item that teaches it (the lowest; the client has no buy
  price outside a merchant window), shown where the source has V or QuestieDB names a seller;
  `costs.fee[recipe]` is the fee ForeverDB.net's players saw at Forever's trainers (`Data/Recipes.lua`,
  recipeInfo `tc`; 0.42.5), else the lowest classic-db `spellcost`, shown where the source has T. On 71309
  classic-db's was a tenth lower on 230 of 416 recipes (45c where Forever asks 50c) and far off on a few;
  ForeverDB has a fee for all 434. Its credit line is in Trainers.lua's header and README's License section. The auction price is Auctionator's for the cheapest teaching
  item (`root.AuctionPrice`, marked "(old)" past `root.AuctionStale`). Tough Scorpid Breastplate's
  pattern, 8395, is 40s.
- **Unseen in game:** that `C_SpellBook.IsSpellKnown(10656)` answers for a specialization in Forever,
  and whether Forever lets other trainers teach these recipes.

## Where to learn the next rank (0.30.0)

**Owner's request, 2026-12-02:** at the cap the panel said only "train the next rank"; "i would
love to know the nearest person to do that from if possible."

- Each rank adds 75 to the cap, so the cap names the next rank: 75 Journeyman, 150 Expert, 225
  Artisan, 300 the top. A cap that is not a multiple of 75, or a skill with no trainer ranks
  (Poisons, whose cap grows with level), keeps the old line.
- At the cap the panel shows "At your cap: learn Expert Blacksmith." over up to three teachers,
  nearest first: the NPC, the town or zone, the distance on your continent, and the level they ask
  for when you are under it. A click puts the game's map pin on them (`root.Map.Pin`, the same
  call as `/kwb go`); hover says who, how and where. A capped recipe's tooltip names the rank and
  the nearest teacher. At 300 the panel says it is the top rank.
- Data: `Features/SkillUp/Trainers.lua`, from `tools/skillup-data/gen-trainers.js <build>`:
  - Forever's own tables: the rank spells (SpellEffect 44, skill step: skill line and step), the
    books that teach a rank (ItemEffect: Expert Cookbook, Expert First Aid - Under Wraps, Expert
    Fishing - The Bass and You), flight masters (TaxiNodes with Flags 1 or 2, within 250 yards
    name the town), whose side an NPC is on (FactionTemplate's enemy group and list), and a
    dungeon's entrance (Map: Corpse_0/1 on CorpseMapID).
  - The cmangos classic-db: who teaches each rank and at what level (npc_trainer, npc_trainer_template,
    only trainer type 2), who sells the book (npc_vendor, npc_vendor_template), which quest teaches
    one (quest_template RewSpell/RewSpellCast, its giver in creature_questrelation), and where each
    NPC stands (creature; event-only spawns and GM Island left out).
  - `tools/skillup-data/forever-teachers.json`: the teachers Forever added (0.30.1, below).
  - 2026-12-02 at 71139: 301 sources, 176 NPCs from the classic-db; with Forever's own (0.30.1)
    351 sources, 210 NPCs. Expert Cooking, First Aid and Fishing are books;
    Artisan Cooking (Clamlette Surprise, Dirge Quikcleave), First Aid (Triage) and Fishing (Nat
    Pagle; Katoom the Angler also trains it) are quests. Artisan Enchanting is Annora, inside
    Uldaman: she counts at the dungeon's entrance and the row says so.
- The rank's name is the client's (`C_Spell.GetSpellName` of the rank spell); NPC names, towns
  and quest titles are English. The zone comes from the client (`root.Map.ZoneAt`).
- Side: `UnitFactionGroup`. An NPC hostile to one side is shown only to the other; neutral ones
  (Booty Bay, Gadgetzan) to both.

## Checked against Forever (0.30.1, 2026-12-02)

The owner asked for a review of whether 0.30.0's data holds for Forever. Three Forever sources:

- **QuestieDB's Forever data** (the installed QuestieDB 1.1.7, `QuestieDB_Forever.toc`; its zone
  files say "Reviewed Forever DBC relationships through build 1.60.1.70291"). Its NPC rows are
  CBOR in the TOC metadata (`## X-Npc-<id>-S` name, side, flags; `-7` spawns as zone percentages).
  Every one of 0.30.0's 176 NPCs is there, serves the same side, and stands where Trainers.lua
  puts them: within 1% of the zone map once the world coordinates go through Forever's
  `UiMapAssignment` (wago.tools, 71139). Its trainer flags add nothing on ranks.
- **Warcraft Tavern's Forever trainer guide** (warcrafttavern.com/forever/guides/profession-trainers,
  read 2026-12-02): every profession's trainers by rank and town. It agrees with the classic-db on
  the classic NPCs nearly everywhere, says outright that cooking, fishing and first aid trainers
  teach only Apprentice and Journeyman (Expert a book, Artisan a quest), and that gathering
  trainers outside the starting areas teach every rank. It also lists 34 teachers Forever added:
  Dalaran in Alterac Mountains (Expert Alchemy, Blacksmithing, Enchanting and Tailoring;
  Journeyman Cooking and First Aid; Herbalism), Riverglades (Farholde Keep, Rog'mar, Powderfuse
  Port), Zephras Isle (its own map, 2991), Mount Hyjal (Kaylaena Springwhisper, Artisan
  Engineering), Felwood's Master Mycologist Shurome (Artisan Alchemy, both sides), Tirisfal's
  Angus Hammerhand and William Pickman, Hillsbrad's Hunter Moore. Those are now in
  `tools/skillup-data/forever-teachers.json` (id, spot and side from QuestieDB), which the
  generator adds. A crafting teacher gets only the rank the guide names, since an Expert trainer
  does not always teach Journeyman (the classic-db's Telonis and Una teach only Expert).
- **The trainer window itself.** Forever's `Blizzard_TrainerUI` (Mainline, forever branch) shows
  the rank a profession trainer offers the player as a separate "skill step"
  (`GetTrainerServiceStepIndex`, then `GetTrainerServiceInfo`). On `TRAINER_SHOW` the addon names
  that step by the rank spell's client name and, when the data does not credit that NPC with it,
  keeps it in `ns.db.taught` (account-wide: NPC, rank, the level asked, where the player stood,
  `UnitFactionGroup("npc")`). Only an offered rank is kept: a rank a trainer does not offer may be
  one the player has. A step it cannot name goes to `ns.db.taughtMiss`, shown by `/kwu status`.

Left as the classic-db has them, pending the trainer windows: the guide's extra ranks for Jaxin
Chong and Bena Winterhoof (Journeyman Alchemy), Finbus Geargrind (Journeyman Engineering),
Sylvanna Forestmoon (Expert Alchemy) and Lawrence Schneider (Expert Tailoring; he stands beside
Georgio Bolero); Katoom the Angler's Artisan Fishing, which the guide does not give him; and the
leatherworking specialists, whom the guide leaves out. Left out of the guide's list: Ortak Lomgok
and Cook Torka (QuestieDB has an innkeeper and a quest giver, not trainers). A wrong teacher sends
the player to someone who cannot help; a missing one only to someone farther.

## The route (0.62.0)

Owner, 2026-12-20: "how hard would it be to look at the best expected route to max a profession right now, what
youd be crafting, etc. like a button available on the crafting cost menu", then "maybe break it up into 75 point
chunks", "base on points remaining, not a 0-300", "just use last snapshot of prices", "price the other things as
being bought unless they are crafted in the process of the leveling", "have a checklist?", "this is about crafting
professions", for Mining "what it would cost to buy mining points at the proper times", and "a blurb about trainers
would be reasonable". `Route.lua`.

- **The button.** Plan Route, on a row under the panel's rows that is always there (the panel grew 26 px; Check
  Prices shares the row at the auction house). Also `/kwu route`. Shown for a profession with recipes trained in
  ranks to 300 (`ns.Routable`: Trainers.lua has its ranks): every crafting profession, Cooking, First Aid and
  Mining (its smelts). Not Herbalism, Skinning or Fishing (no recipes), nor Poisons (its cap follows your level).
- **The recipes.** The ones you know (`GetRecipeInfo` learned, not disabled), and the ones a trainer or vendor of
  your side teaches (Reagent Uses' data through `ns.LearnAt`, a vendor QuestieDB names counting as V; not one only
  the other side sells, nor one `ns.CannotLearn` rules out). Drops, quests and fishing are left out: nothing says
  when you would have one. An unknown recipe is usable from its learn skill.
- **Buying recipes** (owner: "we will need toggles about buying recipes and threshold willing to pay for a recipe").
  Options Route: Buy Vendor Recipes (on), Route: Buy Recipes At Auction (off) and Route: Most To Pay For A Recipe
  (10 gold), also as two checks and a slider over the window's footer. A vendor recipe costs its vendor price; an
  auction one (any recipe whose item Auctionator has priced, a drop's too) its last scan's price, never one whose
  item binds when picked up (Trainers.lua `bound`). Either is left out above the most to pay; a trainer's fee is
  never limited. A change plans again once it settles, quietly.
- **The end** (owner: "id like a slider i can drag to pick what level i want to end at instead of showing the up to
  300. i cant afford that"). End At, a slider in the footer (5 a step, from just above your skill to 300), kept per
  character and profession (`<slice>.routes[CharKey].ends`); the next 75 points until one is picked. It plans
  again half a second after the drag stops (`Settle`), with no toast: the window's toasts sit under it now
  (`UI.ToastAt(frame, 0, -36)`; owner: "the popup telling me information is also obscuring sliders im interacting
  with").
- **The prices.** `ns.CraftCost`, the panel's own: materials at the saved prices (Auctionator's last scan, vendor
  prices seen, option Auction Prices; no search), less what the result sells for. A material with no price that one
  of these recipes makes is priced at what making it costs. Learning costs the trainer's fee or the recipe's vendor
  price (Trainers.lua `costs`), the cheaper.
- **The odds.** The panel's: orange as measured (`ns.Odds`), yellow and green `min(1, k x curve)`, grey 0, read at
  the skill plus the racial bonus the known recipes' arrows chose (`ns.UnknownSkill`).
- **The solver** (`ns.SolveRoute`): every point from your skill to 300 is a stop. A recipe costs its net craft
  cost over the chance a point; taking up another costs its fee and one more point's worth, so the route does not
  hop between two that run close. A recipe with no price counts 1e9 copper a point and a point no recipe gives 1e12:
  each is taken only where nothing better is. A dynamic program over (point, recipe), linear in both. A fee is
  counted again if the route goes back to a recipe it left; it rarely does.
- **Legs and parts.** One recipe over a run of points, cut every 75 points from your skill (parts: 142-217,
  217-292, 292-300) and at a rank's cap: at 75, 150 and 225, when your cap is there or below, a Train step names
  the rank (`ns.NextRank`, `ns.RankName`) and the lowest level a teacher of it asks. The first use of a recipe you
  do not know gets a Learn step.
- **Made in the process.** In route order, each craft's materials come first from what earlier crafts made (their
  result count x the crafts), the rest bought. Units used that way are not counted as sold by the craft that made
  them. A row says "keep N" and "N from your earlier crafts"; the shopping list counts only what is bought.
- **Up front and back** (owner: "i need a sum of component parts because i wont get the sale return quickly unless
  its a vendor sale"). The banner says what the route takes up front: every material bought at its saved price
  (the shopping lists) and the recipes' fees. The line under it, what comes back: what the crafts make, less what a
  later step uses, at the vendor (money at once) or at auction after the cut (when it sells), as `ns.CraftCost`
  valued it (`resaleSource`). A part's heading shows its up-front cost, its tooltip all four; a craft row its
  materials. The net (up front less all of it back) still picks the recipes, as on the panel: turn off Value The
  Result At Auction to plan on vendor sales alone.
- **The window** (`Skill-Up Route`, a checklist). The banner: the profession, the points, the parts and the
  up-front cost, "+?" when a step has no price. Each part: its heading (up-front cost; "you are here"), a Trainer line (the
  rank and the trainer recipes of the part, their fees; the tooltip lists the nearest who train the part's rank, from
  `ns.WhereToLearn`), its shopping list (Buy N item, with what the bags and bank hold), then its steps in order:
  Train, Learn (the tooltip as the panel's: how, who teaches, who sells), Craft about N (skill range, cost; a click
  opens it in the crafting window, or pins the vendor or trainer for one you do not know), Mine from X to Y (Mining
  where no smelt gives a point), "No recipe gives a point" elsewhere. A step ticks itself: a craft once your skill
  passes it, a rank once your cap does, a recipe once you know it, a buy once the bags hold it or the part is done.
  Others are ticked by hand and kept. Since 0.68.2 a buy row stays ticked once met (the plan's `got`; it can be
  unticked when the bags no longer hold it), and what the bags hold goes to the parts before first (`before`).
- **Saved** per character and profession (`<slice>.routes[CharKey][line]`, with its ticks) until Re-plan, which
  plans again from the skill and prices now and clears the ticks (needs the crafting window open). Opening the
  window again shows the saved plan.
- **Mining.** Forever's data gives most smelts the same yellow and grey skill (Thorium 250/250, Mithril 175/175), so
  in the odds they never give a point: the route uses the ones whose yellow and grey differ (Copper 25/70, Tin 50/75,
  Bronze 65/115, Silver 100/125, Iron 130/140, Gold 170/185) and says to mine elsewhere: from 185 to 300 that is all
  mining. If Forever's smelts give points past their yellow, the data (SkillLineAbility) does not say so.
- **Not handled:** specialization and tool steps (Enchanting rods, Engineering tools) beyond what the recipe data
  holds; a recipe's own result reused when it is not a material of a later step. (The price moving as you buy
  hundreds: handled since 0.63.0, below.)
- **Recipes that drop** (owner: "on the tooltip for sterling silver breastplate i could find its origin and it comes
  from thousand needles mob drop, why dont we say that?", "and for other recipes like that where they are bop",
  "if the list is long we can try to summarize"). Trainers.lua's `drops` (gen-trainers.js): the classic-db's loot
  tables (references followed) and ForeverDB's `dr`/`dn` (Forever's own recipes: Plans: Sterling Silver
  Breastplate, Grimtotem Bandit), each dropper at its most crowded spawn, an instance's at its entrance with its
  name. 688 recipes, 251 of them world drops (more than 12 kinds of creature, or ForeverDB's "world drop (level a-b
  creatures)"). `bound`: recipe items with Bonding 1 in Forever's ItemSparse, 928 of 1,688 (250 of the 759 classic
  ones; AllTheThings agrees on all but 2). On a recipe you do not know: the tooltip says who drops it and where (up to
  3 kinds by place; 4 to 12 counted with their first 3 places and the commonest names; a world drop by its count and
  levels) and whether it binds when picked up; the tag says "drop, <place>"; a click pins the commonest dropper when
  no seller or teacher of your side is there (so the Raptor Hide Harness, sold only by Horde vendors, points an
  Alliance player at Dragonmaw Centurion). A recipe item of unknown source (R) that drops reads as a drop.
- **Unverified in game:** all of it. The route's numbers are averages; the window's layout, the button's place under
  the panel, and `GetRecipeInfo` and `GetProfessionInfoBySkillLineID` answering with the crafting window closed
  (the checklist's ticks rely on them; without them a step is ticked by hand).

## Selling many, the market record and the route's money (0.63.0)

Owner, 2026-12-20: "when an item is profitable, and it has a really low craft chance, it thinks its a smart thing
to craft but i dont want to craft 80 poignards, it will drive the price down", "can the vendor value decay a
little with each subsequent craft insted of a harsh cliff? i dont nkow the market tolernace/liquidity for any
particular weapon / armor etc.", "potions probably have less of a problem than a 2h mace", "is there value in
keeping track of gear data with market movers even if we dont dispaly it?", "theres also availability of a
component ... if i need 100 iron, its not 100x lowest price its sum of lowest 100", "the current skill up route is
pretty confusing about what is profitable vs costing and the sum etc.", "when i click an item in the planner, add
its name to my clipboard", "is it possible to populate teh auctionhouse window search with the itme name if both
windows are open when its clicked?" and "when i hover swiftness potion it says item 2534 or whatever".

- **The fade** (`Market.lua`, `ns.DecayTotal`). The k-th result sold at auction is worth the vendor price plus
  the auction price's gain over it times `d^k`, `d = 0.5^(1/half)`. `half` is twice the units usually listed,
  at least `HALF_GEAR` 20 (gear) or `HALF_STACK` 100 (stacks), which is also what it is before any scan. Only
  Plan Route fades, over the crafts it makes (`ns.CraftCost(id, unknown, sch, crafts, sold)`; without `sold` no
  fade). Thirty gear pieces keep about two thirds of the gain, eighty about a third. History: the first try
  halved gear every 2 sold (never released); 0.63.0 halved it every 10 and faded the panel over its 10-point
  batch, so an Iron Hammer at 77% read 8s a point against a 15s profit. Owner: "it would be 1.3 expected
  crafts", "it wouldnt have that big of a drop off", "dont do it over ten points, only in the planner when we
  know how many points to go for". Since 0.63.1 the panel prices each result at its auction price again.
- **The record** (`ns.RecordMarket`, `ns.MarketOf`). After each full scan (a hook on
  `C_AuctionHouse.SendBrowseQuery` sees an empty, unfiltered query, as Market Movers does; without the hook a
  browse of 200 or more rows), per faction and day: for each item a recipe makes (Reagent Uses' outputs), the
  sum and count of its lowest prices and the most units listed. Kept 7 days in `<slice>.market`. `listed` is
  the median over the scanned days (0 on a day it was absent), `usual` the median day's average price, which
  also caps gear's auction price (Market Movers has none for gear). Nothing shows it.
- **The route's prices.** It solves, prices each recipe it used for the crafts it does there, and solves again
  (`ns.SettleRoute`, `ROUTE_ROUNDS` 5 at most). Only recipes a round used carry their real price, so a later round
  can move to a worse one not priced yet: since 0.68.2 each round's route is costed at its own prices and the cheapest
  is kept (three sellable gear recipes had ended on the last tried, 20g where 51g was there). What it buys is priced along the latest search's listings (`ns.BuyRange`: the units after
  those earlier steps took), else at the saved price for every unit (a grey "~" on the row). What comes back
  fades across the whole route (an offset carries the units already sold), at the vendor price at once and the
  gain at auction.
- **The money.** Spend column: shopping rows and Learn fees (the part's heading sums them). Net column: each
  craft's results sold less its materials bought, green "+" or red "-", and a Learn row's fee as a minus; the
  heading sums the column. The top line: Spend, Back (vendor + auction), Net. The trainer line shows no money.
- **Check Prices on the route** (`ns.RouteCheck`, `ns.CheckItems`): at the auction house, the shopping list's
  materials, dearest first, any not searched in 10 minutes, at most 20; then it plans again when the crafting
  window shows the profession, else says to open it and Re-plan.
- **A click on an item** (a buy row, or an auction recipe's Learn row): at the auction house on a Buy tab,
  `AuctionHouseFrame:SetSearchText(name)` (Blizzard's own, forever branch) and `SearchBar:StartSearch()`;
  otherwise a box over the list with the name selected for Ctrl+C. `CopyToClipboard` is restricted in Forever's
  API docs, so no addon can copy for the player. Shift-click still links it.
- **Names not loaded yet**: `ns.ItemName` asks `C_Item.RequestLoadItemDataByID` and `GET_ITEM_INFO_RECEIVED`
  redraws the panel and the route; a craft row saved as "item <id>" reads the name when it shows.
- **Vendor goods** (0.68.2): a material a merchant sells at a price you have seen is bought unit by unit where it is
  cheaper: listings under the vendor's price, then the vendor (`ns.BuyRange`'s `vendorPrice`; a row's `vend` counts
  the vendor's units). Only auction units move the next step up the listings. Before, a second step could pay the
  listings left at any price.
- **Results not loaded yet** (0.68.2): `ns.CraftCost` values a result the client has not cached at nothing and names
  it in `loading`. The plan keeps `loading = true`, the window says so, and `GET_ITEM_INFO_RECEIVED` plans again half
  a second after the last answer (`ns.OnRouteItem`), or the next opening does. An id is waited for once a session, so
  an item with no answer cannot loop. A plan with ticks is left alone and says to Re-plan.
- **Recipes only the other side's vendors sell** (0.68.2, `ns.OtherSideSells`): never bought from a vendor by the
  route, whatever else teaches them (Kendor Kabonka's 12 Cooking recipes, Tari'qa's Strider Stew). Needs QuestieDB.
- **Refreshes** (0.68.2): the client's events go through `ns.QueueRoute` (once in 0.2 s), and rows are refilled in place.
  A row hidden under the mouse loses its click, as the panel's did until 0.34.3.
- **Unverified in game:** the search box and StartSearch at a real auction house (and beside Auctionator's tabs),
  the record's scan detection, and whether the floors feel right.

## Regenerating the data

```
Invoke-WebRequest "https://wago.tools/db2/SkillLineAbility/csv?build=<build>" -OutFile sla.csv
node tools/skillup-data/gen-skillup.js sla.csv <build>
```

The trainers: `node tools/skillup-data/gen-trainers.js <build>` (it shares killvalue-data's CSV
cache and classic-db dump, and adds `forever-teachers.json`). A teacher Forever adds later goes in
that file by hand: its "about" says how the 2026-12-02 entries were made. The same run writes the
few-teachers tables (`taught`, `specs`); it reads which recipes are trainer-only from
ReagentUses/Data.lua, so regenerate that first.

`tools/test/run.js` fails while `Data.lua`'s or `Trainers.lua`'s build differs from the API allowlist's
(`tools/forever-api/forever-api.json`), so rebuilding the allowlist for a new client forces this
step too. Build 70938 (2026-11-13) changed 26 recipes: Coarse Grinding Stone went from 50/75 to
50/90, and most camp objects and the Journeyman and Expert campfires now go grey at the skill
they turn yellow.

## Unverified in-game

- 0.30.0/0.30.1: which rank each trainer teaches in Forever (the classic-db's, plus the Forever
  guide's new teachers), and the levels; the teacher rows and their map pins; that a trainer
  window's skill step reads as the rank spell's name (if not, `/kwu status` shows what it said).
  Where the NPCs stand is checked (QuestieDB's Forever data, above).

0.11.0:

- Which API reads the skill on Forever. Since 0.30.2: that a craft's point never arrives before its
  own `UNIT_SPELLCAST_SUCCEEDED` (if it did, the last craft would read 2 and this one 0; the log's
  gains would show it).
- That the rows look right (the odds at the right edge, the name not overlapping) and the panel
  docks cleanly beside the window.
- Whether racial bonuses count toward the arrows (the mismatch count says).
- Working Overtime (Legacy perk, +4% a rank): guides disagree whether it raises the chance or adds
  a second point. The log's gains of 2 were not second points (review of 1,827 crafts,
  2026-12-01): each was a point read one craft late, fixed in 0.30.2 (above). No sign that it
  differs between the owner's characters.
