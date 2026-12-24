# 03 - UI improvement

## Management summary

The UI is coherent, consistent and heavily playtested: gold
headers, 6 px header-to-first-row gaps, mage-blue names,
gold prices, hover highlights on selectable rows, and a tab
strip that always spans the window. It does not need a
rethink. It needs subtraction. The Find tab is a dense
six-column spreadsheet (Mage, Zone, Portals, Note, Rating,
Favorite) in a 1280x720 window, and the request flow lives in
a separate boxed panel 340 px below the list, so the user
selects a row, scrolls mentally, and re-reads the driver name
in a second place. The proposal below groups drivers by
"Here now" versus "Elsewhere", shows one line per driver with
prices inline, adds search and a price filter, and makes the
request bar sticky at the bottom of the window so the driver
name, destination prices, Muber Eats and the request button
stay in view while scrolling. My Portals needs a queue-first
reordering (requests above the offer form) and a single
"you are offering X portals" summary; Settings needs sections
instead of a flat checkbox list; Stats needs a "today" view
before lifetime totals. All of this is layout and state
presentation - no wire changes, no new SavedVariables beyond
two preferences (last search, last sort). The current tab
stays available behind the theme/layout switch if the
maintainer wants a conservative rollout.

## What is good today (keep)

- One visual language: gold `#ffd100` headers and selection,
  mage blue `#3FC7EB` for names, soft-green FREE, presence
  dots from Blizzard's own atlases.
- The tab strip spans the full content width and the window
  always opens on Find, with a gold pending counter on the
  My Portals tab as the only work hint. Good.
- Rows are selectable, hover-highlighted, and the name itself
  opens a whisper without selecting. Good affordance, keep it.
- My Portals price boxes never get clobbered by a refresh
  while typing (the `lastText` typing guard). Any redesign
  must preserve this.
- The minimap button is a clean 31 px button with a saved
  angle and a tooltip; leave it alone.

## What hurts (evidence from the code)

- Find tab: six columns, 26 px rows, 340 px viewport showing
  11 rows. The Note column is 430 px wide and the Portal
  column is three 62 px cells - a 48-character note and three
  prices dominate the row, while the decision-relevant data
  (price for the filtered city, zone match, rating) is
  scattered. `Services.ListingsForFinder` already sorts
  nearby-first and cheapest-first, but the grouping is
  invisible: a nearby 5 g driver and a far 0.50 g driver look
  identical apart from a zone string.
- The request box (`REQUEST_BOX_TOP = -454`, 175 px tall)
  sits below the list. Selecting a row refreshes the whole
  window (`UI:Refresh`), so the user's eye travels from the
  row to the bottom of the window on every selection.
- No search, no price filter. The city filter exists, but
  "cheapest" requires reading every row. With 40+ drivers
  this is the tab's main usability cost.
- `RefreshFind` repaints every row on every inbound packet
  (see `01`). A visual redesign that keeps the repaint model
  will feel as slow as today; the layout and the refresh
  model should be fixed together (`06`).
- My Portals: the offer form (portal rows, free/default,
  Muber Eats, note) comes before the Requests section, even
  though requests are time-sensitive and the tab counter is
  the only hint. A driver with 10 pending requests scrolls
  past the whole form to answer them.
- Settings is a flat list: three network status lines, then
  checkboxes, then a sound picker, then two buttons and a
  footer paragraph. There is no grouping, and the sound
  picker popup overlaps the buttons below it.
- Stats shows lifetime totals only. "How did I do today" is
  the question a driver actually asks.

## Proposed Find tab

![Current Find tab, schematic](img/01-current-find.png)

![Proposed Find tab, schematic](img/02-proposed-find.png)

ASCII sketch of the proposed layout (1280x720):

```
+==============================================================================+
| Muber - Mage Uber                                        Connected 42 drivers |
+==============================================================================+
| [ Find ] [ My Portals ] [ Favorites ] [ Stats ] [ Settings ]                  |
+==============================================================================+
| [ Search name or zone... ]              Sort: [Nearby first v]   Scan        |
| City: [All] [SW] [IF] [DN] [ORG] [UC] [TB]   Price: [Any] [Free] [<=1g]      |
+------------------------------------------------------------------------------+
| Here now (3)                                                                 |
| +--------------------------------------------------------------------------+ |
| | Aldric Moonwhisper   Stormwind                star 4.3 (12 rides)  [heart] | |
| | SW FREE   IF 2g   DN 2g    fast, bring gold                             | |
| +--------------------------------------------------------------------------+ |
| | Brianna Stormfall   Elwynn Forest              star (no rating yet)       | |
| | SW 1g   IF 1g                                                             | |
| +--------------------------------------------------------------------------+ |
| Elsewhere (39)                                                               |
| ...                                                                          |
+==============================================================================+
| Request: Aldric Moonwhisper                                                  |
| [SW FREE] [IF 2g] [DN 2g]   [x] Food FREE   [ ] Water 1g     [ Request ]    |
| Rate after a ride: star star star star star                                   |
+==============================================================================+
```

Changes, in order of value:

1. **Group by proximity.** `ListingsForFinder` already knows
   the zone match; render "Here now" then "Elsewhere" as
   section headers. This turns an invisible sort into a
   visible one and matches how players actually choose.
2. **Two-line driver cards instead of one table row.** Line 1:
   name (mage blue), zone, rating with ride count, favorite
   heart. Line 2: one icon + price per offered portal, then
   the note. A card is 60 px, so the viewport shows fewer
   drivers - acceptable, because the grouping and search do
   the filtering work. Cards also fix the note column: notes
   get their own line instead of competing with prices.
3. **Search box + price filter.** Search matches name and
   zone (local, case-insensitive, on `NameKey`-style
   normalization). Price filter: Any / Free / at most 1 g /
   at most 2 g, applied to the filtered city when one is
   selected, else to the driver's cheapest offer. Persist
   search and sort in `MuberDB.settings` (two new fields,
   schema bump).
4. **Sticky request bar.** The request section becomes a
   bottom bar that always shows the selected driver, the
   destination buttons with prices, Muber Eats, and the
   request button. It hides the "Select a Driver" hint only
   when nothing is selected, as today. This removes the
   340 px eye travel.
5. **Ride count next to the rating.** The beacon carries an
   average only (`field 11`). Sending the review count as
   field 12 (additive, one release cycle, older clients
   ignore it) lets the UI show "4.3 (12 rides)" - a bare 4.3
   from one ride is not comparable to 4.3 from fifty.
6. **Keyboard: up/down moves selection, Enter requests.**
   The list is a `ScrollFrame` of buttons today; adding
   arrow-key navigation is a small `OnKeyDown` on the scroll
   child. High value for a player who lives in chat.

## Proposed My Portals tab

```
+==============================================================================+
| Portal service: OFFERING  (3 portals)        Rune of Portals: 2             |
| [ Stop offering ]                                                            |
+------------------------------------------------------------------------------+
| Requests (2)                                                                 |
| +--------------------------------------------------------------------------+ |
| | Aldric Moonwhisper  -> Stormwind  2g  + food    [ Accept ] [ Decline ]   | |
| +--------------------------------------------------------------------------+ |
| | Brianna Stormfall   -> Ironforge  1g            [ Accept ] [ Decline ]   | |
| +--------------------------------------------------------------------------+ |
| Portal offers                                                                |
| [icon] Stormwind     [x] Offer   [ 2 ] g   (default)                         |
| [icon] Ironforge     [x] Offer   [ 1 ] g                                     |
| [icon] Darnassus     [ ] Offer   [ 2 ] g                                     |
| [x] Free portals (all prices 0)      Default price: [coin] [ 1 ] g           |
| Muber Eats:  [icon] Food [x] [ 0 ] g (FREE)   [icon] Water [ ] [ 1 ] g      |
| Note: [ fast, bring gold                                             ]       |
+==============================================================================+
```

- Requests move above the offer form, with a gold header
  carrying the count (the tab counter already does this;
  make the in-tab header match).
- The state line gains "(3 portals)" so the driver sees at a
  glance what the beacon advertises. One `EnabledPortals`
  count, already computed in `RefreshPortals`.
- Everything else (price boxes, typing guard, Muber Eats,
  note) keeps its current behaviour and positions relative
  to each other.

## Proposed Settings tab

Sections with gold headers, same as the other tabs:

```
Network          Connected - 42 drivers offering / channel / discovery lines
Behavior         [x] Automatically join MuberNet on login
                 [x] Show minimap button
                 [x] Play a sound when a new request arrives
                 [ Sound: Party Invite v ] [ Play ]
Appearance       [ Theme: Midnight v ]   (see 04)
Diagnostics      [ Network Test ] [ Help ]
```

The sound picker popup currently overlaps the buttons below
it because it is anchored under the menu button with no
reserved space. A section layout with reserved space, or a
dropdown that opens upward, fixes this without a popup
redesign.

## Proposed Stats tab

- Add a "Today" column pair (or a toggle: Lifetime / Today)
  using a per-day bucket in `stats` keyed by `Util.Now()`
  day boundary. This is a SavedVariables change, not a wire
  change. The per-city table stays.
- Show acceptance rate (accepted / requests) for riders and
  average price earned for drivers. Both are derivable from
  counters that already exist.

## What not to change

- Do not remove the 6 px header-to-first-row gap, the
  icon-plus-text centering, or the gold price rule. They are
  the visual identity, and `AGENTS.md` makes them rules for a
  reason.
- Do not make the window resizable in this pass. A fixed
  1280x720 layout with a pooled card list is predictable;
  resize introduces a second layout to test.
- Do not redesign all five tabs at once. Find first (it is
  the default tab and the scale bottleneck), then My Portals,
  then Settings, then Stats, then Favorites. Each is one
  commit with its own tests.

## Effort estimate

Find tab: 2 to 3 days including tests, mostly card
construction and the sticky bar. My Portals reordering:
half a day. Settings sections: half a day. Stats "Today":
one day (schema + migration + tests). Row pooling (which
the card list should use from the start): one day, shared
with `06`. None of these touch the wire except the optional
rating-count field 12.
