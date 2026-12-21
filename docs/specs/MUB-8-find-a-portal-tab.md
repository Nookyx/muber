# MUB-8: Find a Portal tab

Status: open. Depends on the MUB-7 shell. Layout: Draft A (decided
2026-12-18). Filed 2026-12-18 from a UI review.

## Requirement

Every class (Mages included) has a "Find a Portal" tab that lists the Mages
currently offering portals and lets the player request one.

## Current behavior (review findings)

All references are `UI/MainFrame.lua`.

- Mage rows (`CreateMageRow`) are full-width `UIPanelButtonTemplate` buttons
  with one text string: `Name - Zone - Stormwind 1g, Ironforge 1g`. There
  are no columns or icons, and the text can overflow the 396px row.
- The selected row is marked only by a `|cffffff00» |r` text prefix.
- The destination is picked by `UI:CycleDestination()`: a button labelled
  `Destination: <city> - <price>  ▾` that cycles on click. The `▾` suggests a
  dropdown that does not exist.
- Incoming request rows use `→` (U+2192). Whether the client font renders
  `▾` (U+25BE) and `→` is unverified; the WoW default fonts often lack
  arrow glyphs. The new layout uses neither.
- The latest outgoing request is one plain line (`self.outgoingInfo`) with
  no status color.
- No empty state: with no listings the list area is blank.

## Design

Layout per `docs/specs/drafts/MUB-7-draft-A-find.svg`: list columns Mage,
Zone, Portals; the request panel sits below the list.

- Status line: `Connected to MuberNet - N Mages offering` when
  `TransportMod.OnNetwork()` is true, else `Not connected to MuberNet` in
  red. N is `#ServicesMod.ListingsSorted()`, ignoring the destination
  filter. The dot is a small texture with `SetColorTexture` (green or red).
- "Scan" button: `ServicesMod.ScanForMages()` with no argument (MUB-10
  removes the WHO parameter; if MUB-10 has not landed yet, pass nothing so no
  WHO search runs).
- Destination filter (new, between the status line and the list header; the
  draft does not show it yet): an "All" button plus one 24x24 city icon
  button per own-faction portal (`portal.icon`). Exactly one is selected
  (gold border); the window always opens on "All" and the choice is not
  saved. Selecting a city shows only Mages who offer a portal to that city
  (`listing.prices[code] ~= nil`) and preselects that city in the request
  panel.
- The destination (where a portal leads) and the Mage's zone (where the Mage
  stands, `listing.zone`) are independent. Every offered portal is shown,
  even when the Mage stands in its destination city: the Mage can walk to
  the customer and open the portal there (user decision 2026-12-18). No
  portal name is ever compared with a zone name.
- Sort order (a service function next to `Services.ListingsSorted()` in
  `Services/PortalServices.lua`, for example
  `Services.ListingsForFinder(filterCode)`, so the UI never sorts or
  compares zones itself) (replaces the alphabetical order in `ListingsSorted()` for this
  list; keep `ListingsSorted()` for other callers or change it in place,
  whichever leaves fewer call sites):
  1. Mages whose `listing.zone` equals the customer's `UtilMod.ZoneName()`
     first: they are nearby, so the portal comes fastest. Both values are
     `GetZoneText()` results, so they match whenever both clients use the
     same game language; otherwise this step has no effect.
  2. Then the cheapest price: for the filtered city when a filter is set,
     else the lowest price the listing offers. FREE (0) is cheapest.
  3. Then the name key, as today. This keeps the order stable, so rows do
     not jump between beacon refreshes while the player is about to click.
- List: keep the existing scroll frame and on-demand row pool. Each row is a
  plain `Button` with:
  - name (`UtilMod.ShortName(listing.name)`), zone,
  - one 20x20 texture per offered portal (`portal.icon`, own-faction portals
    only, as `ListingsSorted` already filters) followed by its price
    (`FREE` in green when 0, else `<n>g`),
  - a highlight texture on hover and a selected texture (gold border) for
    `UI.selectedMage`. No text prefix.
- Empty state: when the list is empty, show one centered line:
  "No Mages are offering portals right now. Click Scan to ask the network."
- Request panel (below the list):
  - Title `Request a portal from <name>`, or "Select a Mage above to request
    a portal." when nothing is selected.
  - One 34x34 destination button per portal the selected listing offers
    (max 3), with the price below it. The selected destination
    (`UI.selectedPortal`) gets a gold border. Clicking selects it. This
    replaces `UI:CycleDestination()` and `self.destinationButton`.
  - "Your offer" numeric edit box (keep `CreateNumericEditBox`,
    `self.tipEdit`).
  - "Request Portal" button (`self.requestButton`), calling
    `ServicesMod.RequestPortal(UI.selectedMage, UI.selectedPortal, tip)` as
    today. It stays enabled (Forever cannot show tooltips on disabled
    buttons); with no selection the click does nothing, like today.
  - Latest request line from `MuberDB.outgoing[1]`:
    `Latest request: <name> - <city> - <status>`. Status colors: Pending and
    Queued yellow, Accepted green, Declined red, anything else white.
- Keep the selection rules from the current `UI:Refresh()`: a selection whose
  listing is older than `ListingTTL` is cleared, and a selected portal the
  listing no longer offers falls back to the filtered city if offered, else
  the first offered portal. A selected Mage hidden by the filter is cleared.
- Fixed sizes (row height, icon sizes) go into local named constants at the
  top of `UI/MainFrame.lua`.

## Test plan

Keep tests short (`tests/ui_test.lua`):

- Adapt "mage rows list peers and a request round-trips through the window"
  and "mage list scales past the old seven-row cap": rows show the name and
  one icon per offered portal; the request round-trip still works by clicking
  a row, a destination button and Request Portal.
- Replace "destination button cycles through the selected mage's portals"
  with: clicking a destination button sets `UI.selectedPortal`.
- Empty list shows the empty-state line.
- Service-level (`Services.ListingsForFinder`, no UI): a Mage in the
  customer's zone sorts before a cheaper Mage elsewhere; with a filter, the
  filtered city's price decides; equal zone and price sort by name; a Mage
  in Undercity offering Undercity is still listed with that portal.
- Selecting a city filter shows only Mages offering it and preselects it in
  the request panel.

## Gates

- `lua5.1 tools/check.lua`, `lua5.1 tests/run.lua` (disposable Docker
  container).
- `CHANGELOG.md` entry. `docs/VERIFICATION.md` section 4 (two-client portal flow)
  stays valid; update its wording from "destination button" to the
  destination icons.

## Decisions

- Destination filter plus the sort "customer's zone first, then cheapest,
  then name" (user decision 2026-12-18). Grouping by zone, a zone filter,
  sorting by offering start time and sortable column headers were rejected.
- No location rules (user decision 2026-12-18): a portal is shown even when
  the Mage or the customer stands in its destination city, because the Mage
  can walk to the customer. This also avoids comparing English portal names
  with localized zone names. The Mage's own tab (MUB-9) gets no location
  note either.
- The player's own listing is not shown (user decision 2026-12-18). Today
  the list already contains only other players (the Inbox self-echo guard
  drops the player's own packets); keep it that way.
