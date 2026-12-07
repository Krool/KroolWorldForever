# Price robustness: one cheap listing should not set a value

Owner, 2026-12-07: "can we build in some protection in our pricing to look at like not just the
lowest price but maybe like the avg of the lowest 100 or somethign to help against someone trying
to manipulate the markets? im not sure the right number is a static one for all things."

Research first; what got built is under "Owner's call" below.

## What we read today

- `root.AuctionPrice` (`Core/Prices.lua`) is Auctionator's API v1 price: its `m`, the last-seen
  minimum unit price. Every write overwrites it, including a single search.
- Auctionator 357 (`Source/Database/Mixin.lua`) keeps per item: `m`; per day `h` (highest minimum
  seen that day), `l` (lowest, only when below `h`) and `a` (most units seen). It keeps 21 days, but
  the history is internal (`Auctionator.Database:GetPriceHistory`), not in API v1. Its
  `GetMeanPrice` reads `entry.h[i]` with a number key where the keys are strings, so its mean
  skips days.
- A full scan's price is the single lowest unit price over every auction (`ProcessScan`), so one
  1-unit listing sets it.
- The owner's Auctionator scans by browsing (replicate scan off): per item the client gives the
  lowest price and the total units (`C_AuctionHouse.GetBrowseResults`), never each auction.
  Market Movers already records that per day (sum and count of the scans' minimums, most units)
  and calls the median of up to 7 earlier days "usual" (`Features/MarketMovers/Core.lua`).
- The full list of listings for ONE item is in the client after a search for it (a click in the
  Buy tab, or each item of an Auctionator shopping list): `COMMODITY_SEARCH_RESULTS_UPDATED` /
  `GetCommoditySearchResultInfo` (unit price, quantity) and `ITEM_SEARCH_RESULTS_UPDATED` /
  `GetItemSearchResultInfo`. A whole-house list comes only from `ReplicateItems`
  (`REPLICATE_ITEM_LIST_UPDATE`, `GetReplicateItemInfo`), which Auctionator uses only with its
  replicate option on. All of these are in the Forever allowlist and none is restricted (only
  posting, bidding, buying and cancelling are).

## How deep Forever's markets are

The owner's Auctionator data, the Horde house, 2026-12-07 (one day: units listed per item):

| Units listed | Stackable items (7,166) | Gear entries (26,130) |
|---|---|---|
| 1 | 233 | 11,953 |
| 2-5 | 738 | 12,600 |
| 6-20 | 2,269 | 1,548 |
| 21-100 | 2,698 | 29 |
| 101-1,000 | 824 | 0 |
| over 1,000 | 404 | 0 |

A fixed "lowest 100" would mean something for about 1,200 of 7,166 stackables and for no gear.
Depth has to scale with supply.

## What others do

- **TSM AuctionDB market value** ([doc](https://support.tradeskillmaster.com/tsm-addon-documentation/auctiondb-market-value);
  older open code [data.lua](https://github.com/uladzimir-miadzinski/tsm-wotlk/blob/HEAD/TradeSkillMaster_AuctionDB/Modules/data.lua)):
  per unit, the cheapest 15% of units at least and 30% at most, stopping between them at the first
  rise of 20% (`MAX_JUMP = 1.2`); then points over 1.5 standard deviations from the mean are
  dropped and the rest averaged. Days combine as a weighted average over 15 days (half-life a
  little over 2 days). Its default minimum sell price is anchored on several sources and a vendor
  floor (`check(first(crafting,dbmarket,dbregionmarketavg), max(0.25*avg(...), 1.5*vendorsell))`),
  and its region price, which one player cannot move, is the usual cross-check.
- **The Undermine Journal** ([method](https://gist.github.com/erorus/09e2d19f1dd114c3588ff4141063a760)):
  the per-unit cost of buying the cheapest 15% of all units, whole auctions.
- **Oribos / Undermine Exchange** ([shatari](https://github.com/erorus/shatari)): the realm price is
  the median of the hourly minimum over the last 4 days; region is the median of realms. A fork's
  README says the official Oribos Exchange covers Forever per house (`OEMarketInfo()`); not checked.
- **Manipulation:** resets (buy the cheap supply, relist high; works best on thin stock), walls
  (many units at one price), crash listings (one unit far under). Goldmaking guides answer with
  multi-day averages, a region cross-check, sale rate, and floors from the vendor price.
- **Statistics:** a median ignores anything under half the data; a quantity-weighted percentile
  is that for an order book. A MAD (Hampel) filter, |x - median| > 3 x 1.4826 x MAD, is not fooled
  the way a mean and standard deviation are by one huge outlier.

## Proposal

1. **Over time, from what we already record.** Move Market Movers' daily record into Core so every
   feature (and every standalone) can read it. A "fair" price is the median of the daily minimums
   over up to 7 days, today included. Today's minimum is used when it sits within a MAD band of
   that median; outside it the median is used and the price is marked unsettled. A one-day crash
   or reset then needs 4 of 7 days to move a value. With no history yet, Auctionator's minimum, as
   now.
2. **Depth, where the client shows it.** When an item is searched (Buy tab, shopping list), price
   the cheapest 15% of its units: at least the 3 cheapest auctions (all of them when fewer), at
   most 30%, stopping at a 20% jump (TSM's and the Journal's numbers). Linen with 3,000 listed uses
   about 450 units; a BoE with 2 listed uses both. Recorded per day beside the minimum, and
   preferred when present.
3. **Thin markets.** Under about 3 units listed, or under 3 days seen, the price is "thin": the
   tooltip says so, and value features keep it as the asking price, not a sale price.

**Owner's call (2026-12-07):** lean heavily on current prices ("if im gonna go build this thing
right now i care a lot about current prices"): a toggle defaulting to current, with a warning on
low-volume listings, and the median on the other side, re-sorting. No single rule for every
feature. Built first in Skill-Up Odds (0.38.0, `docs/features/skillup.md`, "Current or usual
prices"): option Auction Prices (Current / Usual), and "few listed" under 5 units or under what one
craft needs. Other features keep the current price for now.

**Owner, on 0.38.0 (same day):** the threat is not a thin market ("the server is massive"), it is
one cheap listing under the usual price with no volume behind it. 0.39.0 builds proposal 2 for
Skill-Up Odds: a search's listings price the grind's worth (the cheapest that cover the next 10
points' crafts, `Features/SkillUp/Depth.lua`), Check Prices searches the panel's materials at the
auction house, and without a search a price under 75% of the usual is taken for bait and priced at
the usual. "Few listed" is gone.

Not proposed: running our own `ReplicateItems` (a second whole-house scan beside Auctionator's,
15-minute throttle) or reading Auctionator's internal history.
