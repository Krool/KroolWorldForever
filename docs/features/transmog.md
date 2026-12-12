# Transmog Light (feature)

**Held since 2026-12-11** (the owner's install only, through the dev junction). Owner, that day:
"i think id like to make a transmog on/off indicator light. im thinking somewhere not annoying in
the character panel?", "can hovering the icon tell what it is? is there already a transmog icon?"

**A small light in the Character panel, beside the head slot, that says whether transmog is on
for this character.** Lit (full color) when on, grey and dim when off. Hover it for which.

- **Icon:** `poi-transmogrifier`, the map's Transmogrifier icon. In the forever atlas list
  (Ketho/BlizzardInterfaceResources forever, AtlasInfo.lua) and drawn by Map Icons since 0.45.0.
- **Place:** `TOPLEFT` of the light on `CharacterHeadSlot`'s `TOPRIGHT`, 6 right and 2 down: the
  model's top-left corner. Forever's Character panel is its own layout
  (`Blizzard_UIPanels_Game/Camelot/PaperDollFrame.xml`, forever branch): the head slot sits at the
  left pane's top-left (24, -60), the hands slot mirrors it on the right, the model's zoom and
  turn controls are at the top center (y -40) and the level line is in the strip above. Without
  the head slot it falls back to `PaperDollFrame` (72, -62). Frame level 110, above the slots' 100.
- **Tooltip:** "Transmog: On" or "Off"; when on, whether it shows an outfit or the equipped gear
  (`IsEquippedGearOutfitDisplayed`); "Talk to a Transmogrifier to turn it on or off"; with Map
  Icons on, `/kwmap transmog` names the nearest; "Also on for:" the tracked characters whose last
  reading was on.
- **Option Show When Off** (on): off shows the light only while transmog is on.
- `/kwtmog` prints this character's state and the others' (on, then off). The hub card says "On for
  this character; on for 2 others".
- Each character's last reading is kept in `ns.db.chars[<roster key>] = { on, at }`, dropped by
  `root.OnForgetChar`; untracked characters are left out of every list.

## How it reads the switch

- Forever's transmog is per character. Classic Mode starts a character with it off; a
  Transmogrifier's dialog turns it on or off (`Enum.GossipNpcOption.TransmogOptOut`, 69).
- `C_TransmogOutfitInfo.IsTransmogEnabled()` returns it. Blizzard's forever spellbook
  (`SpellBookTransmogCategoryMixin:IsAvailable`) shows the outfit spells only while it is true. The
  owner's `/dump` on a character with transmog on: `true`, and `IsEquippedGearOutfitDisplayed()`
  `false` (2026-12-11). **Still to see:** a character with it off reads `false`. Check that before
  lifting the hold.
- Read when the world loads, when a gossip dialog closes (after the switch),
  on `TRANSMOG_DISPLAYED_OUTFIT_CHANGED`, each time the Character panel opens (a hook on
  `PaperDollFrame`'s OnShow, which checks `ns.enabled`) and on hover. No timers.
- A secret or missing answer hides the light and keeps the last reading.

## Why it never switches

An addon can choose a gossip option only while that dialog is open, so the real switch needs the
Transmogrifier. `C_TransmogOutfitInfo.ClearDisplayedOutfit(Enum.TransmogSituationTrigger.Manual,
false)` (what the transmog window's "Show Equipped Gear" calls) is not restricted in the API docs
and might show the equipped gear away from the NPC; it changes only your own look and is untested.
Features are advice only: a click that calls it needs the owner's OK first.
