# KW Market Movers

- **Folder:** KW_MarketMovers
- **Main category:** Auction & Economy.
- **Relations:** Auctionator, required.
- **Logo:** `standalone/logos/movers.png`
- **CurseForge:** project 1815716 (created 2026-11-18).
- **Status:** released with 0.21.0 (2026-11-18).

## Summary

After Auctionator scans the auction house, see what is priced unusually: items that rose or fell against their usual price, bargains under the vendor price, how your bags stand, and a price graph for the item you look at, weapons and armor included.

## Description

- When Auctionator finishes a full scan of the auction house, a window beside it shows what is priced unusually, in four tabs:
  - **Materials:** cloth, herbs, ore, leather and the like that are listed in quantity, rising and falling.
  - **Other:** everything else that isn't gear, such as potions and recipes, rising and falling.
  - **Bargains:** items listed under what a vendor pays for them, and items far under their usual price. A bargain with fewer than 5 listed says so, such as "1 listed": it may be gone before you buy a stack.
  - **My Bags:** what you carry, against its usual price, the best to sell first.
- "Usual" is the median of the daily prices over the last week (fewer days at first), so one odd day does not move it.
- Each row shows a small trend line, the usual price, the price now, the change and the units listed. Hover a row for the days behind the usual price.
- Click a row to search that item in Auctionator. Shift-click to link it in chat.
- It keeps its own daily record of the scans, so the first comparison comes the day after your first scan.
- **Price history:** when you look at one item in the auction house, to buy or to sell, a small window beside the house draws its lowest price on each recorded day (up to two weeks), over a line at its usual price. Hover a point for that day. It goes away when you search for something else. Weapons and armor have a graph too, so you can tell when someone has pushed a piece's price up for a day, except the ones that roll random stats ("of the Bear" and the like), which sell at many prices. They stay off the four tabs: one listing moves their price.
- The window opens beside the auction house, not over it, once per visit and only when there is something to show. It closes with the auction house. Drag it and it stays where you put it.
- A small button on the auction house shows the number of movers and bargains and opens the window.
- Options:
  - opening the window after a full scan, on or off;
  - the auction house button, on or off;
  - what counts as "in quantity";
  - the fewest units listed for other items;
  - the smallest change shown;
  - how far under usual is a bargain;
  - a price floor, so a few copper either way stays out;
  - rows per list;
  - the price history graph on or off.
- It never buys, bids, posts or cancels anything.

**Needs:** [Auctionator](https://www.curseforge.com/wow/addons/auctionator): its full scans are what this reads. Without it the window says to install Auctionator and shows nothing else.

`/kwm` opens the window, `/kwm bargains` and `/kwm bags` open those tabs, `/kwm print` puts the top moves in chat, and `/kwm reset` puts the window and the price history back beside the auction house. Settings: Esc > Options > AddOns > KW Market Movers.

Part of [Krool World Forever](https://www.curseforge.com/wow/addons/krool-world-ui), the bundle with every KW addon in one. Its page links each of them. Install one or the other: next to the bundle, this copy switches itself off.

**Found a bug, or want something added?** Comment on this page, or open an issue on [GitHub](https://github.com/Krool/KroolWorldForever/issues). For a bug, type `/kwm errors` in game and include what it prints.

Open source (GPL-3.0): https://github.com/Krool/KroolWorldForever

[Donate](https://ko-fi.com/kroolworld)
