# KW Rare Alert

- **Folder:** KW_RareAlert
- **Main category:** Map & Minimap. **More:** Combat.
- **Relations:** Auctionator, optional.
- **Logo:** `standalone/logos/rares.png`

## Summary

Rare spawn alert: a sound, a screen message and a chat line when a rare enemy is near, with what it is worth and its best drops. A button and a key target it and mark it.

## Description

- When a rare enemy shows up nearby: a sound, a message on screen and a line in chat, with what it is worth and its best drops. One alert per spawn.
- Rares are noticed through enemy nameplates, which this game starts with off: `/kwr nameplates` turns them on. Without them, only a rare you mouse over or target is noticed.
- A marker button and a key (Key Bindings > AddOns > KW Rare Alert) target the rare and mark it: a skull by default, or any of the eight markers. The game only lets you do that with your own click or key press.
- The button goes away once the rare has your marker or dies, or a minute after you last saw it. Right-click hides it; shift-right-click ignores that rare.
- `/kwr ignore` ignores your target or the last rare seen, `/kwr unignore <name or id>` undoes it, and `/kwr list` shows the list. The Sewer Beast in the Stormwind canals, always up, starts on it.
- Values use Auctionator's prices when you have it, else vendor prices. The drop chances come from Kill Value's built-in classic drop tables. In the Krool World Forever bundle, with Kill Value on, they also count what you have looted.
- Pick the sound: Raid Warning, Ready Check, Map Ping, Alarm Clock or None. Minimum Value (Silver) keeps it quiet for a rare worth less; the button and key still work for that rare, and a rare with no estimate always alerts.
- `/kwr test` shows the button so you can place it (shift-drag) and try your key.

**Works with:** [Auctionator](https://www.curseforge.com/wow/addons/auctionator) (optional) for auction prices; without it, vendor prices.

Settings: Esc > Options > AddOns > KW Rare Alert.

Part of [Krool World Forever](https://www.curseforge.com/wow/addons/krool-world-ui), the bundle with every KW addon in one. Its page links each of them. Install one or the other: next to the bundle, this copy switches itself off.

**Found a bug, or want something added?** Comment on this page, or open an issue on [GitHub](https://github.com/Krool/KroolWorldForever/issues). For a bug, type `/kwr errors` in game and include what it prints.

Open source (GPL-3.0): https://github.com/Krool/KroolWorldForever

[Donate](https://ko-fi.com/kroolworld)
