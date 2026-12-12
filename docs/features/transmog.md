# Transmog Light (feature)

**Held since 2026-12-11** (the owner's install only, through the dev junction). Owner, that day:
"i think id like to make a transmog on/off indicator light. im thinking somewhere not annoying in
the character panel?", "can hovering the icon tell what it is? is there already a transmog icon?"

**A small light in the Character panel, beside the head slot, that says whether transmog is on
for this character.** Lit (full color) when on, grey and dim when off, faint with a "?" when no
Transmogrifier has said yet. Hover it for which.

- **Icon:** `poi-transmogrifier`, the map's Transmogrifier icon. In the forever atlas list
  (Ketho/BlizzardInterfaceResources forever, AtlasInfo.lua) and drawn by Map Icons since 0.45.0.
- **Place:** `TOPLEFT` of the light on `CharacterHeadSlot`'s `TOPRIGHT`, 6 right and 2 down: the
  model's top-left corner. Forever's Character panel is its own layout
  (`Blizzard_UIPanels_Game/Camelot/PaperDollFrame.xml`, forever branch): the head slot sits at the
  left pane's top-left (24, -60), the hands slot mirrors it on the right, the model's zoom and
  turn controls are at the top center (y -40) and the level line is in the strip above. Without
  the head slot it falls back to `PaperDollFrame` (72, -62). Frame level 110, above the slots' 100.
  The owner liked the look (2026-12-11).
- **Tooltip:** "Transmog: On", "Off" or "Not Known Yet"; when a Transmogrifier showed it ("today",
  "3 days ago"); "Talk to a Transmogrifier to turn it on or off"; with Map Icons on,
  `/kwmap transmog` names the nearest; "Also on for:" the tracked characters last seen on.
- **Option Show When Off** (on): off shows the light only while transmog is on or not known yet.
- `/kwtmog` prints this character's state and the others' (on, then off). The hub card says "On for
  this character; on for 2 others", or "Not known yet: visit a Transmogrifier".
- Each character's state is kept in `ns.db.chars[<roster key>] = { on, at, src = "npc" }`, dropped
  by `root.OnForgetChar`; untracked characters are left out of every list.

## How it learns the switch

- Forever's transmog is per character. A Transmogrifier's dialog offers to enable it (when off) or
  disable it (when on): `Enum.GossipNpcOption` 68 `TransmogOptIn` and 69 `TransmogOptOut`.
- **No call reads it.** `C_TransmogOutfitInfo.IsTransmogEnabled()` said `true` on the owner's
  shaman while Fyrenz Vishonar offered "I'd like to enable transmogrification." (2026-12-11,
  screenshot): it says the system is there (Blizzard's forever spellbook uses it with "has outfits"
  for the gamepad outfit tab), not that this character uses it. `IsEquippedGearOutfitDisplayed()`
  said `false` there too, so the "shows an outfit / your gear" line is gone. The forever API docs
  have `Enum.TransmogSettingsUpdateType.OptOut` but no call that returns it, and Blizzard's own UI
  code never asks.
- **So the dialog is the source.** `GossipOptionUIInfo` carries no option type, but its
  `gossipOptionID` does: Forever's `GossipNPCOption` table (wago.tools, build 1.60.1.71309, column
  `GossipIndex`) maps 141439 and 141520 to TransmogOptIn and 141440 and 141521 to TransmogOptOut
  (141522 is "change appearance", type 34). `ns.OPT_IN` / `ns.OPT_OUT` hold them. A new build can
  add menus: rerun `https://wago.tools/db2/GossipNPCOption/csv?build=<build>` and look for 68 and 69.
- On `GOSSIP_SHOW` and `GOSSIP_OPTIONS_REFRESHED` the light reads `C_GossipInfo.GetOptions()`; an
  opt-in option means off, an opt-out option on, saved with the time.
- The player's pick: `hooksecurefunc` on `C_GossipInfo.SelectOptionByIndex` (Blizzard's dialog,
  `GossipFrameShared.lua`, by `orderIndex`) and `SelectOption` (the confirm box's Accept, by id),
  set once, each checking `ns.enabled`. The pick waits for `GOSSIP_CLOSED`; a `GOSSIP_CONFIRM` drops
  it, since accepting the box picks again. The next visit corrects anything it got wrong.
- `IsTransmogEnabled()` answering `false` still counts as off. Saved readings from before this
  change (no `src`) are dropped at load: they came from `IsTransmogEnabled()`.
- Repainted when the world loads, when a dialog closes, on `TRANSMOG_DISPLAYED_OUTFIT_CHANGED`, each
  time the Character panel opens (a hook on `PaperDollFrame`'s OnShow, which checks `ns.enabled`)
  and on hover. No timers. Secret option ids or lists are ignored.
- **Still to see in game:** a Transmogrifier visit lights it right (off on the shaman), and enabling
  then disabling at the dialog moves the light. Then the hold can lift.

## Why it never switches

An addon can choose a gossip option only while that dialog is open, so the real switch needs the
Transmogrifier; the light only watches the dialog and never picks an option.
`C_TransmogOutfitInfo.ClearDisplayedOutfit(Enum.TransmogSituationTrigger.Manual, false)` (what the
transmog window's "Show Equipped Gear" calls) is not restricted in the API docs and might show the
equipped gear away from the NPC; it changes only your own look and is untested. Features are advice
only: a click that calls it needs the owner's OK first.

## Store images

`docs/media/transmog/not-known-tooltip.png` (owner, 2026-12-12): the light's "Transmog: Not Known Yet"
tooltip before any Transmogrifier visit.
