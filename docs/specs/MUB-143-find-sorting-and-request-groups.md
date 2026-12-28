# MUB-143: user-selectable Find sorting and requests grouping

Status: **open**. Design decided by the maintainer; implementation
has not started. No code, test, changelog, or `docs/VERIFICATION.md`
change ships with the refinement.

## Decisions

All decisions below were presented as rated options and answered by
the maintainer. The rationale is in the grounded behavior sections;
this list is the contract the implementation follows.

1. Sort options: **Cheapest** (default), **Highest rated**, **Name**.
   "Nearest" is dropped: no position data exists, only a zone
   string, and the here/elsewhere grouping is the only proximity
   signal. No separate "Default" option: with grouping preserved,
   cheapest-within-group is exactly today's order.
2. Layout: **Sort dropdown only on a second row**; the rest of the
   filter row is untouched (city icon buttons, Search, Price
   dropdown, Here-only checkbox, Rating dropdown). The one
   exception is decision 3.
3. **Favorites-first moves to the second row**, next to the Sort
   dropdown. It is an ordering modifier, not a filter: it never
   removes rows, unlike the price, rating, here-only, and search
   filters. It stays a one-click checkbox and stays runtime-only.
4. Persistence: **`MuberDB.settings.findSort`**, default
   `"Cheapest"`, sanitized on load so a corrupt value falls back
   instead of reaching the dropdown.
5. Favorites-first applies **within each zone group** (favorites
   first inside Here, then inside Elsewhere), so the list always
   renders one Here block then one Elsewhere block.
6. The Offer Rides requests section gets **Accepted / Pending
   section headers, Accepted first**, folded into this ticket.
   The now-redundant `"Accepted: "` row prefix is dropped
   (confirmed). The "Requests (N)" title row is dropped: the tab
   counter carries the total (accepted plus pending) and the section
   headers carry the breakdown.

## Requirement

The Request a Ride (Find) driver list has one fixed order. Let the
rider pick the order from a dropdown on the Find tab, with
favorites-first as its companion ordering control, and make the
Offer Rides requests section's implicit Accepted-then-Pending
order explicit with section headers like the Find tab's
"In your zone" / "Elsewhere" blocks. Everything is local to the
rider's or driver's client: no wire, protocol, beacon, or
saved-variable shape change beyond one new persisted preference.

## Grounded current behavior

### Find sorting

- `Services.ListingsForFinder(filterCode)`
  (`Services/PortalServices.lua:617-646`) is the single ordering
  site. It sorts by: (1) zone equality with `Util.ZoneName()`,
  here first; (2) the filtered city's price, or the lowest
  offered price when no city filter is set, `nil` as
  `math.huge`; (3) `canonicalKey` or `Util.NameKey(name)`. It
  drops expired listings and, with a `filterCode`, drivers not
  offering it. `UI:RefreshFind` (`UI/FindTab.lua:385`) calls it
  and never sorts itself; the render loop (`UI/FindTab.lua:488-499`)
  emits a section header whenever the zone group changes.
- `UI:RefreshFind` then applies, in order, here-only,
  rating-minimum, favorites-first (a global stable partition
  preserving the service order), price, and search filters
  (`UI/FindTab.lua:387-443`). The global partition can place a
  favorited away driver above a here driver and split the here
  block; existing tests pin favorites-first only in all-same-zone
  setups (`tests/trust_test.lua:21-45`).
- Driver ratings already reach the rider: beacon field 11 is the
  average and field 12 the count (`Core/Net/Beacons.lua:105`
  onward, `Services/PortalServices.lua:274-275`). `listing.rating`
  is `nil` when the driver has no reviews, and `listing.ratingCount`
  likewise. Find rows already render the average or "No rating"
  (`UI/FindTab.lua:573-589`). MUB-144 rates riders, not drivers,
  and is not a dependency.
- No distance data exists anywhere. Beacons carry only a zone
  string (`Core/Net/Beacons.lua:80`); no code reads player
  coordinates, a map id, or a driver position, and the harness
  fakes only `GetZoneText` (`tests/harness_client.lua:75,342`).
- The filter row is one 24px line (`UI/FindTab.lua:195-276`):
  city buttons, Search, Price dropdown, two checkboxes, Rating
  dropdown, ending about 20px short of the Scan button at
  `CONTENT_WIDTH - 88` (`UI/FindTab.lua:127`). No free horizontal
  room fits a labelled Sort dropdown.
- Vertical budget: headers at `headerY = -66`, divider `-82`,
  list at `-89` (`UI/FindTab.lua:284,300,311`); Classic viewport
  340 and Modern viewport 302 (`Core/Layout.lua:23,80`), so both
  viewports end at the same tab-relative bottom (-429 Classic,
  -391 Modern) just above the request card. A second row at a
  28px pitch fits only by shifting the list down 28px and
  shrinking both viewports by 28px, leaving both bottoms
  unchanged.
- Persistence precedent: `MuberDB.settings.findPriceFilter`
  defaults to `"Any"` in `Core/Constants.lua:402` and is read
  with an `or` fallback and written from the dropdown `setKey`
  (`UI/FindTab.lua:233-234,415`). It is not sanitized on load.
  Other axes (sound kits, theme, appearance) are sanitized in
  `Core/Database.lua:77-92` via a `sanitizeAxis` helper.
  `Core/Database.lua` runs on every login and
  `Util.CopyDefaults` fills missing defaults for old saves.

### Requests grouping

- The requests section is the incoming list on Offer Rides
  (`UI/PortalsTab.lua:830-990`); the Find tab shows only a
  single "latest request" line (`UI/FindRequestPanel.lua:415-436`).
  The section is already ordered Accepted first (grouped by
  destination in first-seen `portalCode` order), then Pending,
  but with **no section headers**: the distinction is only the
  `"Accepted: "` label prefix, Paid/Unpaid, and Cancel/Complete
  vs Accept/Decline buttons. The title reads
  `"Requests (N)"` counting pending only (`UI/PortalsTab.lua:857`).
  Only two statuses ever show: `"Accepted"` and `"New"` (called
  "Pending" in the UI); Declined/Completed/Expired leave the list
  via `Services.PendingIncoming` / `Services.ActiveIncoming`
  (`Services/PortalServices.lua:648-664`).
- Rows anchor only at creation (`CreateRequestRow`,
  `UI/PortalsTab.lua:89-92`); refresh rewires labels and buttons
  by index without re-anchoring. The Find tab's section headers
  (`UI/FindTab.lua:469-499`) instead re-anchor rows on every
  refresh and consume one `FindSectionPitch` (28px) each.
  `REQUEST_ROW_PITCH` is also 28 (`UI/PortalsTab.lua:36`), and
  the viewport holds 12 rows (`UI/PortalsTab.lua:598`), so two
  headers cut visible rows to 10-11. Accepted-first has a stated
  reason (`UI/PortalsTab.lua:830-835`): an accepted cast must
  stay visible even when the pending pool fills.

## Decided design

### Sort keys and tie-breaks

The zone test is comparator step 1 for every key (here first),
so the render loop always sees one here block then one away
block. Within a group:

- **Cheapest**: price ascending, then name key. Price is the
  filtered city's price when a city filter is set, else the
  lowest offered price, `nil` as `math.huge` (the existing
  `lowestPrice` helper in `ListingsForFinder`).
- **Highest rated**: rating descending, then price ascending,
  then name key. Unrated drivers (`nil` rating) rank below any
  numeric average, never as zero; among unrated drivers the
  price then name tie-breaks decide. The rating count
  (`listing.ratingCount`) is deliberately not a tie-break: it
  would rank long-time drivers above new ones at the same
  average, which starves new drivers of the bookings that earn
  them ratings. Price is the next differentiator riders care
  about, and name only keeps the order deterministic.
- **Name**: name key ascending only.

"Name key" is the existing tie-break everywhere:
`canonicalKey` or `Util.NameKey(name)`. It makes the comparator
a total order over the unique-by-key listing set, so
`table.sort` (not stable in Lua 5.1) never decides anything.

### Where the sort lives

`Services.ListingsForFinder(filterCode, sortKey)` gains a second
parameter; `nil` or an unknown key means `"Cheapest"`, so every
existing call and test keeps passing. `RefreshFind` passes
`MuberDB.settings.findSort` (fallback `"Cheapest"`). Sorting
stays in the service; the UI still never sorts or compares zones
itself. `Services.ListingsSorted()` is a separate name-only
helper used for the status count and is untouched.

### Second row: Sort dropdown and Favorites-first

A second row at the left margin (x=12), 28px below the first
row: the `Sort` label top `-70` and the dropdown top `-64`
(width 130; the longest label "Highest rated", 13 chars, at the
9.2px-per-char pitch used for the name column is 119.6px,
inside 130 with chrome). The Favorites-first checkbox chains
`LEFT` of the dropdown button's `RIGHT` with a 12px gap at the
same `-64` top, its label `LEFT` of the checkbox at y 0 (the
midpoint-centering rule). Then the list block shifts down 28px:
`headerY -94`, divider `-110`, list top `-117`, and both
viewports shrink by 28 (`Core/Layout.lua`: Classic 340 to 312,
Modern 302 to 274), so both viewport bottoms and the request
card are unchanged. The empty-state label re-centers on the new
list extent instead of the hard-coded `-259`
(`UI/FindTab.lua:328-332`).

The dropdown uses `Widgets.CreateDropdown` (`UI/Widgets.lua:306`)
like the Price and Rating dropdowns: `self.sortDropdown`, entries
`{ key = "Cheapest", label = "Cheapest" }`,
`{ key = "Highest rated", label = "Highest rated" }`,
`{ key = "Name", label = "Name" }`. `getKey` reads
`MuberDB.settings.findSort` guarded with the Price dropdown's
`or "Cheapest"` fallback; `setKey` writes the value guarded on
`MuberDB.settings` and calls `UI:Refresh()`. `RefreshFind`
re-syncs the button with `self.sortDropdown:refresh()` beside
the Price and Rating re-syncs (`UI/FindTab.lua:464-465`).
Tooltip: "Sort Drivers within each zone group: cheapest price,
highest average rating, or name."

The Favorites-first checkbox moves verbatim from its current
position (same `UI.findFavoritesFirst` runtime state, same
`RefreshFind` re-sync of `SetChecked`): only its anchor changes,
from the here-only label to the sort dropdown button. Its
RefreshFind partition becomes within-group: favorites before
others inside the here group and inside the away group, then
here concatenated before away. The here-only checkbox and its
label do not move.

### Persistence

`findSort = "Cheapest"` in `Core/Constants.lua`
`Defaults.settings`, next to `findPriceFilter`. It is sanitized
on load: a `sanitizeAxis("findSort", { "Cheapest", "Highest rated",
"Name" }, "Cheapest")` call in `Core/Database.lua`, so a corrupt
or unknown saved value falls back instead of reaching the
dropdown. No `schemaVersion` bump: the field is additive,
defaulted, and sanitized on every login, exactly like
`findPriceFilter`. Favorites-first, here-only, search, and the
rating filter stay runtime-only as today.

### Requests section headers

In `RefreshPortals` (`UI/PortalsTab.lua:830-990`), render
in-scroll section headers above each non-empty group, mirroring
the Find tab's pool (`UI/FindTab.lua:469-499`): a
`self.requestSectionHeaders` pool of two gold `GameFontNormal`
labels, `"Accepted (n)"` then `"Pending (n)"`, counts from
`ActiveIncoming` and `PendingIncoming`. A header appears only
when its group is non-empty and consumes one `REQUEST_ROW_PITCH`
(28px) slot. The entry order does not change: accepted (still
grouped by destination, first-seen code order) then pending.

Rows re-anchor on every refresh, Find-style: iterate entries
with a running `yOffset`, emitting a header and advancing by
28px when the group changes, then anchoring each row holder
`TOPLEFT` at `-yOffset` and advancing by 28px. The scroll
child's size becomes `max(yOffset, REQUEST_ROW_PITCH)`, the
same empty-case floor as today. `CreateRequestRow` keeps its
creation-time anchor as an initial placement only.

The `"Accepted: "` prefix is dropped from `RequestLineText`
(`UI/PortalsTab.lua:932`) and the name-button offset measurement
(`UI/PortalsTab.lua:956-957`) no longer adds it; the `accepted`
flag still drives Paid/Unpaid, Cancel/Complete vs Accept/Decline,
and the `acceptedTotal` snapshot pricing. The `requestsTitle`
label is removed entirely; the tab counter in `UI:RefreshBadge`
counts accepted plus pending.

## Explicitly out of scope

No wire, protocol, beacon, or seed change. No Settings-tab
entry. No Favorites-tab sorting or grouping. No slash command.
No change to the rating filter, price filter, here-only, or
search behavior. No "nearest" option. No change to the
destination (city) filter buttons. MUB-144 is unaffected.

## Test plan

New file `tests/ui_find_sort_test.lua` (registered through the
TOC-derived runner; no second load-order list) and a new file
`tests/ui_portals_requests_groups_test.lua`:

- Service: `ListingsForFinder` with each key, two zones present,
  proving the here block first in every mode and the key order
  inside each block; price uses the filtered city when a filter
  is set. `nil` and unknown keys give the old order.
- Highest rated: unrated drivers last within a group, then
  price, then name; a high-count and a low-count driver at the
  same average order by price, not by count.
- UI: picking the dropdown (via `dropdown:select`, as in
  `tests/ui_dropdown_test.lua:11-19`) saves `settings.findSort`,
  re-syncs the button label, and reorders `ui.driverRows` /
  `ui.findVisible`. The Favorites-first checkbox sits on the
  second row, chains right of the sort dropdown, and still
  reorders within a group only: an away favorite does not move
  above a here non-favorite, and the section headers appear
  once each, here then away.
- Database: a corrupt `settings.findSort` sanitizes to
  `"Cheapest"` on `Database.Initialize`; a missing value
  defaults to `"Cheapest"`; a valid `"Name"` survives.
- Requests: with accepted and pending requests present, two
  headers read `"Accepted (n)"` then `"Pending (n)"`, rows sit
  below their headers at one 28px pitch, and the scroll child
  extent includes the header pitches. With only one group
  present, only its header shows. Accepting a pending request
  moves its row into the Accepted block under the header on
  refresh. No row label carries the `"Accepted: "` prefix.
  Destination grouping inside Accepted is unchanged.
- Bounds: `tests/ui_bounds_test.lua` gains the sort dropdown
  and the moved favorites checkbox in both the Classic and
  Modern lists, and the pinned geometry tests asserting
  `-66` / `-82` / `-89` / viewport 340 / 302 are updated to
  `-94` / `-110` / `-117` / 312 / 274, including the
  `ui_find_layout_test.lua` scroll-range arithmetic.
- Regression: existing `ui_find_test.lua`,
  `ui_find_filters_test.lua`, `trust_test.lua`,
  `ui_dropdown_test.lua`, `ui_portals_accepted_test.lua`,
  `ui_portals_incoming_test.lua`, and `modern_geometry_test.lua`
  pass with only the geometry pins above changed.

Failing-first: the service key tests, the dropdown-pick test,
and the requests-header tests fail against today's code (no
second parameter, no `sortDropdown`, no request headers); write
them before the implementation.

## Gates and proof

- `lua5.1 tools/check.lua` and `lua5.1 tests/run.lua` green.
- Single-client in-game proof: open Find with seeded listings,
  pick each sort, confirm row order, section headers, and the
  favorites-first move; reload and confirm the sort persists.
  On Offer Rides, accept one request and confirm the Accepted
  header appears above it and the Pending header above the rest,
  with no "Accepted: " prefix. Add this as a new section 34 in
  `docs/VERIFICATION.md` at implementation time.
- `CHANGELOG.md`: one player-facing line under the next version
  heading at implementation time (Find sort dropdown with
  favorites-first beside it; Accepted/Pending headers on
  requests; local only, no wire change).
