# Quest Trash (feature)

**Know which quest items you can safely delete.**

Hover any item. Quest items, and items any quest uses, get a verdict line:

| Verdict | Meaning |
|---|---|
| **Can be deleted** (red) | A quest item: every quest that uses it is completed or closed to you for good, and none of them is repeatable or seasonal. |
| **No quest needs this anymore** (orange) | The same, for an item that is not a quest item. It says what the client knows of it: tradable (sell or AH it), soulbound with what a vendor pays, or soulbound with no vendor value. Never "delete". |
| **Keep - a key** (green) | A key (item class Key) whose quests are over but which Forever's Lock table names, so it still opens something. A key no lock names reads "No quest needs this anymore", never "delete". |
| **Keep - needed for an active quest** (green) | A quest in your log wants it. |
| **Keep - a quest still wants this** (yellow) | A quest you have not done yet needs it. Its line says the quest's level, the level it opens at when you are below it, and a profession or reputation it needs that you do not have. |
| **Keep - a repeatable/seasonal quest wants this** (blue) | Turn-in farms, dailies, holiday and Darkmoon quests. Never flagged deletable. |
| **No use to you** (orange) | Only quests your race/class can never take use it. Stated as that, not as "completed", and never "Can be deleted", even for a quest item: the race masks are an Era scrape, so they alone do not prove a quest closed. Listed under No Quest Needs It. |
| **Keep - needed for an active quest** (green), by your log | The quest log itself is read too (`FQT.LogNeeds`): an item whose name starts an objective ("Name: 3/8") of a quest in your log is kept, even when QuestieDB links no such quest (Forever's own, ids 90000+). So is one its objectives text names (0.42.6): a delivery has no item objective ("Deliver Friz's Secret Stash to Tazzik in Steamwheedle Port."), read with the global `GetQuestLogQuestText(logIndex)`, which needs no selected quest (ForeverDB's Companion reads it in Forever the same way; not in the API docs, so probed). Names under 4 letters are not matched. It wins over every delete verdict; while the item is unnamed it waits as "Checking" (only when the log has item objectives). Rebuilt on each QUEST_LOG_UPDATE. |
| **No quest data - keep to be safe** (gray) | Quest item the database has no link for, or whose only quests it does not have. |
| **Checking quest data... keep for now** (gray) | Shown for a few seconds after login while the quest index builds. |

Only quest items are told "delete" (0.27.0: in the window, the hub card and `/fqt print` too; before,
those listed trade goods under Can Delete). Up to four quests and their status are listed under the
verdict.

`/fqt` (or `/questtrash`, `/kw questtrash`, the hub card) opens the **Quest Trash window** (0.7.0):
every quest item in your bags, and the bank while it is open, one row per item with its icon,
stack total and a few words of why, grouped into Can Delete, No Quest Needs It, Keep and Still
Checking. Hovering a
row shows the item's tooltip with the verdict and its quests. It refreshes on bag, bank and quest
changes while open. Advice only: it deletes nothing. `/fqt print` lists the same in chat,
`/fqt status` shows the data source state, `/fqt options` opens the settings.

**After a turn-in** (0.27.0, option **Tell Me After A Turn-In**, on by default) one or two chat lines
name the bag items no quest needs anymore: "Can be deleted now" for quest items, "No quest needs
these now" for the rest. It looks 1.5 seconds after `QUEST_TURNED_IN`, once the client has marked
the quest done and taken its items, and names what joined the unneeded set since the last look
(the first look is when the quest index finishes after login, and says nothing). So an item of a
quest the turn-in closed is named too, and old junk is not announced again.

## Requires

**QuestieDB** (the database addon Questie uses; the CurseForge app installs it with Questie, and by hand it is its own download). Without it
the feature says so at login and `/fqt status` reports it; the rest of the bundle is unaffected.

## How it decides

- **Completion comes from the client** (`C_QuestLog.IsQuestFlaggedCompleted`), so there is no
  history to backfill or repair.
- **Quest links come from QuestieDB**: collect objectives, spell-objective items,
  required carried items, items handed out on accept, quest-starting items, and QuestieDB's own
  `relatedQuests`. The client fills in quest-starting items QuestieDB has no entry for: the quest
  a bag item starts (`C_Container.GetContainerItemQuestInfo`, the "!" on its slot) is learned when
  the window, the hub or a bag-slot tooltip reads the bags (0.18.0). The quest itself must still be
  in QuestieDB, or the item reads "No quest data".
- **Closed for good** (0.18.0): a quest you can never take counts like a completed one. Each reason
  rests on your own progress, and the tooltip names it:
  - a mutually exclusive version is done (`exclusiveTo`);
  - it is a breadcrumb and you took or finished the quest it leads to (`breadcrumbForQuestId`);
  - it was offered only until another quest is done, and that one is (`availableUntilCompleted`);
  - you are over its level cap (`requiredMaxLevel`; levels only go up);
  - a quest it needs (`preQuestGroup`), or every one it could use (`preQuestSingle`), is closed for
    one of these reasons, followed up to six steps back. A prerequisite that is only race/class-locked
    does not close the quest after it, so a wrong race mask cannot spread down a chain.
- **The next quest in a chain** (0.50.1): when a quest that used the item is done, the quest after
  it (`nextQuestInChain`) counts as a link too ("may be delivered in"), but only while that quest is
  not done, closed or race-locked, and only when it has no objectives of its own in QuestieDB (a
  "return to someone" quest). The owner found Ruzzgot's Shipment (268810) read "Can be deleted":
  QuestieDB links it to The Big Payback (95326) only, and the quest after it, All's Well That Ends
  Well (95327, "Return to Friz Frazzlespark at Powderfuse Port in the Riverglades"), carries it there
  with no objective, no item link and a text that does not name it. A game takes a quest's items at
  the turn-in, so one still in the bags after it may be owed to the next quest. A next quest
  QuestieDB lacks reads "No quest data" (keep). One step only: once the next quest is done too,
  an item still in the bags was not needed.
- **Grey quests stay Keep** (owner's call, 2026-11-13): a quest you have outleveled but not done is
  still "a quest still wants this". Since 0.27.0 its line says the quest's level, so the player
  can judge. The notes (`FQT.QuestNotes`: `questLevel`, `requiredLevel`, `requiredSkill`,
  `requiredMinRep`) never change a verdict: a profession can be learned and a reputation earned.
- **What to do with an unneeded item** (`FQT.Advice`, 0.27.0): `delete` for item class Quest;
  otherwise `C_Item.GetItemInfo`'s bind type and vendor price give `trade`, `vendor` or `bound`,
  and `wait` until the client has the item. A bind-on-equip item reads tradable even after it was
  worn: the item id alone cannot say.
- **Crafting materials** (0.28.3): a reagent whose quests are done, closed or not yours reads
  "Keep - a crafting material", listed under Keep, never "No use to you", "No quest needs this
  anymore" or "Can be deleted". Before, Fine Thread (its one quest is Alliance only) told every
  Horde character "No use to you", and Dig Rat (a quest item, Dig Rat Stew's material) read "Can
  be deleted". A reagent is the client's `isCraftingReagent` (GetItemInfo's 17th value), or in
  the bundle a material in Reagent Uses' data. A quest item is told to delete only once the
  client has it, since until then it cannot say whether it is a reagent.
- **Keys** (0.27.0, sharpened in 0.28.4): a key (item class Key) whose quests are over reads Keep
  only while Forever's own Lock table names it (`Locks.lua`: every item a Lock row lists, generated
  per build by `tools/questtrash-data/gen-locks.js`; `FQT.OpensLock`). At 71139 the table names 171
  items, and 14 keys with quest links are not among them (Small Brass Key, Shackle Key, the three
  Arathi binding keys, Defias Tower Key, Fenris Isle Key and others). Those read "No quest needs
  this anymore" with the bound/vendor advice, never "delete". Without lock data every key reads
  Keep, as before. Quest items a Lock row names (Rod of Helcular, Blood of Innocents) are objects
  used once on one thing, so the table does not keep them; the never-delete list keeps the
  reusable ones.
- **Repeatables:** QuestieDB's repeatable/daily/weekly/monthly flags plus a list of
  repeatable quest ids from cmangos classic-db as an extra guard. Holiday and Darkmoon quest categories count as seasonal,
  and so do 16 holiday quests QuestieDB files elsewhere (`EXTRA_EVENT`, 0.28.4): the 14 Children's Week quests under
  -284 Special and the two Darkmoon Faire flyer quests, filed under Thunder Bluff and Ironforge. The list came from
  comparing Questie's own holiday lists with QuestieDB 1.1.7's Forever data; every other holiday quest Forever's
  QuestieDB has is already under a holiday sort or flagged repeatable.
- **Bag addons** can call `KroolWorldForever.QuestTrash.GetVerdict(itemID)`, which returns a verdict string and the quest links.

## Honest limits

- **Forever's new content** (Skyborne zones, new dungeons and quests) is only as complete as
  QuestieDB's Forever data. QuestieDB 1.1.0 (2026-11-12) rebuilt Forever's quest relations from
  players' QuestieTrace uploads, so keep QuestieDB current. Items with no link read
  "No quest data - keep", never "delete".
- **Coverage, measured 2026-12-01** (QuestieDB 1.1.7 against Forever's Item table at 71139):
  Forever has 4,068 quest-class items and QuestieDB links 2,974 of them to a quest. Most of the
  1,093 it does not link are items no one can get (deprecated, unused, Season of Discovery
  leftovers). Of the 158 quest items the owner had looted on live (Kill Value's learned loot), 157
  are linked; the one that is not is Fel-Tainted Flesh (249695). Forever's ItemSparse names a
  quest that 120 unlinked quest items start (`StartQuestID`); the bag-slot learning above picks
  those up once the item is in the bags or the open bank.
- **Skyborne characters** skip the race test: QuestieDB has not live-validated Skyborne race masks yet, and a
  wrong mask would read "not for your race". This errs toward keep.
- **Quest rewards** (keys, attunement items) have no quest that consumes them, so they get no
  verdict. A built-in never-delete list guards the famous ones.
- The addon only advises. Nothing is ever deleted automatically.
- **Not used yet:** `C_QuestLog.IsRepeatableQuest` as a third repeatable guard (the cmangos list
  stops at classic's ids). What it answers for a quest outside the log is not known: ask it in
  game for a known repeatable first. QuestieDB's `startedBy`/`finishedBy` and an item's
  `npcDrops`/`vendors` are also unread.
- Running on live since launch (2026-11-04) with no errors logged. Tests run against a stubbed
  client and the Forever API allowlist (build 1.60.1.71139). The 0.27.0 changes are not seen in
  the game yet (2026-11-27).

## Development

```
cd tools\test
npm install
npm test
```

`tools/test/run.js` syntax-checks the bundle (Lua 5.1 grammar), then the `questtrash` suite loads the whole
bundle under fengari with a stubbed Forever client and a fake QuestieDB (`tools/test/questtrash/stubs.lua`)
and runs `test.lua` (191 checks, including the bundle on/off switch).
Then `tools/forever-api/api-lint.js` (repo root) checks every `C_*` call, event and `Enum` name
against Forever's generated API docs.

Design rules (keep them when changing things):

- Every unknown fails toward keep. A verdict that permits deletion is never issued before the quest
  index is complete (`pending`).
- Most protective verdict wins: active > farm > maybe > unknown > safe > notyours.
- "Closed" needs proof from the player's own progress (a done quest, a level). Never close a quest
  on static data alone.
- Race/class masks can exceed 32 bits (Skyborne). Use `HasBit` (arithmetic), never `bit.band`.
- QuestieDB numeric fields read `0`, not nil. Test `~= 0`.
- Tooltip work runs under `pcall` and skips secret values.

Data credits: [QuestieDB](https://github.com/Questie/QuestieDB) (Questie team; read at runtime, not
bundled) and [cmangos classic-db](https://github.com/cmangos/classic-db) (GPL-3.0; the repeatable quest
ids in `Repeatables.lua`). `Locks.lua` comes from Forever's own Lock table (client data, read from wago.tools), and the
16 quest ids in `EXTRA_EVENT` from Questie's holiday lists (GPL-3.0). The addon is GPL-3.0 since 0.41.1 (MIT before).
