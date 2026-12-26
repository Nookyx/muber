# MUB-129: Favorites filter row

Status: implemented, unreleased. Filed 2026-12-26 from beta.3 playtest feedback. Distinct
from MUB-125/MUB-126 (Find tab): this targets the Favorites tab, which
today has no filters at all.

## Requirement

A filter row above the Favorites table, like the Find tab's filter
row:

- Search: filters by favorite character name only (not zone, not note).
- Online only: hides drivers whose presence/listing has expired.
- Offering only: hides drivers with no fresh listing.
- Rating select: Any / 4+ / 3+, the Find tab's rating dropdown options
  and semantics (unrated drivers drop out when a threshold is set).

## Current behavior (grounded)

- `UI/FavoritesTab.lua` `BuildFavoritesTab` draws headers at y=-14,
  a divider at -30, and a scroll frame at -37 with `FAV_VIEWPORT` 604
  (bottom -641, inside the 644px content height). `RefreshFavorites`
  renders every `MuberDB.favorites` record sorted by name, with no
  filtering.
- `Services.FavoriteState(name)` already returns `online`,
  `offering`, `zone` and `rating` per driver, so the filters read the
  same state the rows display; no service change is needed.
- The Find tab's chain pattern: `Filters:` label, then controls
  chained right via LEFT-to-RIGHT anchors with a TOP anchor at -36
  (24px row), `BuildFilterDropdown` for selects, CheckButtons with
  LEFT-anchored labels, search EditBox with OnTextChanged. Find's
  search and checkboxes are runtime-only (`UI.findSearchQuery` etc.).

## Design

- One 24px filter row at the top of the Favorites content frame:
  `Filters:` label, Search label + 200px edit box, Online only
  CheckButton + label, Offering only CheckButton + label, Rating
  label + `BuildFilterDropdown` (Any / 4+ / 3+). All state
  runtime-only on the UI table (`favSearchQuery`, `favOnlineOnly`,
  `favOfferingOnly`, `favRatingFilter`); the window always opens
  unfiltered.
- Headers move to y=-48, the divider to -64, the scroll frame to
  -71, and `FAV_VIEWPORT` shrinks 604 to 573 so the bottom still
  lands on -644. The header-to-first-row gap stays 6px.
- `RefreshFavorites` filters the sorted list before row assignment:
  search is a case-insensitive substring of the display name;
  Online only keeps `state.online`; Offering only keeps
  `state.offering`; a rating threshold keeps `state.rating >=
  threshold`. Filtering a row out also hides spare rows beyond the
  filtered count (the existing tail-hiding loop covers this).
- The filter controls resync from UI state on refresh (checkbox
  Checked, search text untouched while typing, dropdown text via its
  refresh callback).

## Test plan

- Failing first: seeded favorites in mixed states (online offering
  rated, online not offering, offline, unrated): each filter alone
  and combined drops the right rows; search matches name substring
  case-insensitively and ignores zone/note text; clearing restores
  all rows.
- Geometry: headers at -48, scroll top at -71, viewport 573.
- Both gates green; in-game proof on the next beta: filter the
  seeded favorites and confirm the row counts.
