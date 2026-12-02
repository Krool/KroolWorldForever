# Food Reminder (feature)

**Owner's request, 2026-12-01:** "when you kill a mob and you dont have food buff it warns you and
then throttles pretty hard so its not overbearing. like once every 15 mins or something and let
them configure it. make it pleasant as a reminder", and "it should only care about you getting mob
kill xp not quest xp". Feature key `food`, folder `Features/FoodReminder`, standalone
KW Food Reminder (`KW_FoodReminder`), slash `/kwfood`.

## What it does

- On `CHAT_MSG_COMBAT_XP_GAIN` with a kill line, a reminder is pending. It is checked at once when
  you are out of combat, else on `PLAYER_REGEN_ENABLED`.
- The check, in order: the wait since the last reminder (option **Minutes Between Reminders**,
  5 to 60, default 15), dead or ghost, then the buffs. Any food buff, or eating a buff food, ends
  it without using up the wait. So does `root.AurasSecret()`: inside instances nothing is read.
- Then a card shows near the bottom of the screen (shift-drag moves it, `ns.db.pos`): "No food
  buff" and "Eat <food> (<count>): it is in your bags." or "No buff food in your bags." It is held
  unseen for a second after combat ends, rises in, holds 9 seconds and fades. Hover keeps it; it
  fades 2.5 seconds after the mouse leaves. A click hides it. One AnimationGroup for its life, one
  for the linger: no timers.
- Sound: **Soft Chime** (`UI_BNET_TOAST`, 18019), **Page Turn** (`IG_QUEST_LIST_OPEN`, 875) or
  None. Both are in the kit (`UI.Sound("chime")`, `"page"`), from SoundKitConstants on the forever
  branch.
- **Only With Buff Food In Bags** (off): no card unless the bags hold buff food you can eat.
  **Also Say It In Chat** (off): a chat line too.
- The wait is per character (`ns.db.last[<roster key>]`, real clock), so a reload or relog does not
  restart it. Forgetting a character drops its entry.
- Advice only: it never uses an item.

## Kill experience, not quest experience

Kill lines name the creature: `COMBATLOG_XPGAIN_FIRSTPERSON` "%s dies, you gain %d experience."
and its `_GROUP`, `_RAID` and `EXHAUSTION1/2/4/5` variants (rested bonus, penalty). Quest
experience is `COMBATLOG_XPGAIN_FIRSTPERSON_UNNAMED` / `COMBATLOG_XPGAIN_QUEST` ("You gain %d
experience."), exploration is `ERR_ZONE_EXPLORED_XP`. None of those match.

The patterns come from the client's own strings (`ns.Pattern`): `%s` and `%1$s` become any text,
`%d` a number, koKR's `|1이;가;` particle choice either one. Each locale needs its own: zhCN words
the plain kill "你获得%d" and the rested one "你获得了%d" (Ketho's GlobalStrings, forever branch,
2026-12-02). The text payload is not NeverSecret in the event docs, so a secret line is ignored.
At max level there is no kill experience, so no reminders.

## Food buffs (Data.lua, `tools/food-data/gen-data.js <build>`)

From Forever's tables at 71139: 35 buffs, 125 buff foods, 67 eating spells.

- Forever's food is not Classic's. Nearly every cooked food and fish uses a "Nutritious Food" spell
  (Slitherskin Mackerel, level 1, included): Effect 64 starts the Food regen aura, and an
  EffectAura 227 trigger lands a "Well Fed" buff after a few seconds. 30 spells are named Well Fed.
- Also counted: a periodic trigger (EffectAura 23, 226 or 227) from any food's use spell (Dirge's
  Kickin' Chimaerok Chops: "Increased Stamina" 25661), and a stat buff (EffectAura 29) that a food
  or drink starts at once (Effect 64) while its use spell is the eating or drinking aura itself
  (EffectAura 84 or 85): Blessed Sunfruit, Blessed Sunfruit Juice, Windblossom Berries, Bottled
  Alterac Spring Water. Those drinks are item subclass 8.
- Not counted: alcohol (Rumsey Rum), Dragonbreath Chili (a proc buff, no eating), Savory Deviate
  Delight, Scorpid Surprise, holiday food without a buff, and "Well Fed XP Boost" (1243969, no
  food reaches it).
- In game, one `GetAuraDataBySpellName("player", <Well Fed's name>, "HELPFUL")` comes first: the
  client gives the name in its own language, and it catches a later build's new Well Fed spells
  too. Then every BUFFS id, then the EATING ids.
- `FOODS[id] = { required level, English name }`. The card suggests the highest required level
  you can eat, then the biggest pile, by `C_Item.GetItemCount` (bags only).
- run.js fails until Data.lua's build matches the allowlist's, like the other generated data.

## Seen in game (2026-12-02)

- The owner's screenshot, level 41 in Stranglethorn Vale: after a kill in the open world the card
  showed "No food buff / Eat Spotted Yellowtail (12): it is in your bags." with the item's icon,
  centered just above the action bars, clear of the chat and the quest tracker. So the kill line
  is readable there, and the pick was the best food in the bags (level 35, the 12 on the bar).
- Not settled by it: whether the kill line came before or after `PLAYER_REGEN_ENABLED`. Either
  order works, so nothing waits on it.
