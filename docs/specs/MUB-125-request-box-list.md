# MUB-125: Find request box as a checkbox list

Status: beta.2 playtest confirmed the two-column list; feedback round
implemented, unreleased. Filed 2026-12-25 from beta.1 playtest
feedback (the current request box was confirmed working; the user
wants a redesign of the same section). Decision (2026-12-25): option
A, two-column list from the start, headings "Portal" / "Muber Eats".

Feedback round (2026-12-26, beta.2): the Muber Eats column moves
directly right of the portal rows (x=346), the Request Portal button
rides the driver line at (470, -462), a driver offering neither Food
nor Water gets a "No Food/Water offered" note in the first eats row,
and the Latest request and rate rows move down (outgoing -594, rate
-616) behind a grown box. The destination filter preselects its city
on driver choice as well as on filter click. Driver rows select on
any left click (city icons included); right click opens a native
MenuUtil context menu with a single Whisper entry. Ratings show the
average only (no "(x rides)" suffix).
Beta.3 feedback round (2026-12-26): the Request Portal button stays
hidden with no mage selected (visible-but-disabled only once a driver
is chosen), restoring the pre-beta.2 behaviour.

## Requirement

- Replace the destination-button row and the packed Muber Eats row in
  the Find request box with a top-to-down list:
  `<checkbox> <city icon> <City Full Name> (<price>g/FREE)`.
- Same tooltip as today, shown when hovering the checkbox. Today the
  portal tooltip ("Request a portal to <name>.") sits on the button
  and the eats tooltips ("Request conjured food/water with the
  portal.") sit on the checks; both move to / stay on the checkboxes.
- Same row layout for optional Food / Water.
- Portals start unchecked when a driver is selected. Checking a portal
  deselects all other portals. Food/Water toggle independently (none,
  one, or both).
- The Request Portal button is disabled (visible, greyed) until a
  portal is checked. Food/Water alone never enables it.
- If the full list does not fit vertically in the box, Food/Water
  become a "Muber Eats" section beside the portals, separated by a
  vertical divider, with gold headings like My Portals.

## Grounded current behavior

- `UI/FindTab.lua` build: golden heading "Select Portal and optional
  Services:" at y=-478; three destination buttons (52x34, pitch 58) at
  y=-498 with the portal code beside a 16px icon and the price label
  below at y=-534; food/water checks packed on one row at y=-550
  (`serviceSlotX` packing, `FindTab.lua:1031-1079`); Request Portal at
  (210, -501); `outgoingInfo` at y=-582; rate row below it.
- Request box: `Layout.FindRequestBoxTop, Layout.FindRequestBoxHeight
  = -454, 175` (`Core/Layout.lua:32`), so the box bottom is -629.
  Below the heading (-478) there are ~104px before `outgoingInfo`
  (-582): three portal rows at a 30px pitch plus two eats rows at a
  30px pitch need ~150px, so a single-column five-row list does not
  fit in the current box with the outgoing and rate rows inside.
- Selection state is runtime-only: `UI.selectedPortal`, `UI.findFood`,
  `UI.findWater`. `RefreshFind` clears `selectedPortal` only when no
  driver is selected (`FindTab.lua:988`); a portal check can survive a
  driver change. The request button currently hides entirely when no
  mage+portal (`FindTab.lua:1140-1141`, MUB-54), with the OnClick guard
  as defense.
- My Portals precedent: `AddHeader` gold "Muber Eats" at (634, -422)
  with a 1px `ThemeMod.Hairline()` vertical divider at x=620 spanning
  the rows (`UI/PortalsTab.lua:298-324`); rows are
  `<icon> <name> <check> ...` at a 34px pitch, labels midpoint-anchored
  `LEFT` to the icon (`PortalsTab.lua:334-336`).
- Wire is unchanged by any option: `Services.RequestPortal(mage,
  portalCode, muberEats)` with the F/W flag built from the two checks.
  No saved-variable change; no protocol change.

## Options

### A. Two-column list from the start (recommended)

Left column under a gold "Portal" heading: up to three portal rows.
Right column under a gold "Muber Eats" heading: food, then water.
1px hairline vertical divider between the columns, spanning the rows
(My Portals precedent). Rows at a 30px pitch; Request Portal button
below the lists (disabled until a portal is checked). Everything fits
the current 175px box with `outgoingInfo` and the rate row below the
lists or kept under the button as today.

- Fits without growing the box or moving the outgoing/rate rows.
- Mirrors My Portals, where the rider's choices read the same way as
  the driver's offers.
- Rate: 9/10.

### B. Single-column list, box grows

One list top-to-down: portal rows, then food, then water, under one
gold heading ("Select Portal and optional Services:" or two
headings). Box grows by ~55px and `outgoingInfo` / rate row stay
inside at the bottom, or move below the box.

- Closest literal reading of "a list (top to down)".
- Costs window height: the box bottom would reach ~-684, leaving
  ~36px to the content bottom, and the Find list viewport is already
  340px above the box; any future row inside the box pushes again.
- Rate: 6/10.

### C. Single-column list, outgoing and rate rows move out of the box

Like B, but `outgoingInfo` and the rate row move below the box (the
tab bottom note already lives there), so the box grows only ~30px.

- Keeps the list, avoids the worst height cost.
- Splits the request state (latest request / rating) from the box
  that acts on it; the rate row currently reads as part of the
  request flow.
- Rate: 5/10.

### D. Horizontal portal checkboxes + eats row (no list)

Keep the row layout, only swap buttons for checkboxes and keep the
packed eats row.

- Cheapest, but it is not the list the user asked for.
- Rate: 3/10.

## Heading names (applies to A and B)

- "Portal" / "Muber Eats" (My Portals precedent; gold `AddHeader`).
  Rate: 9/10.
- "Destination" / "Muber Eats". Rate: 7/10 (clear, but breaks the
  Portal vocabulary used in the listing columns).
- Keep one combined heading "Select Portal and optional Services:"
  over a single column. Rate: 6/10 (only works for B/C).

## Behavior notes for whichever option

- "Initially unchecked": when `selectedMage` changes (a different
  driver row is clicked), clear `selectedPortal`, `findFood` and
  `findWater` before the next refresh, so checks never carry over
  between drivers. Unchecking the only checked portal disables the
  button again.
- The request button becomes disabled-but-visible instead of hidden
  (user's explicit ask, superseding MUB-54's hide rule for this
  button only). Keep the OnClick guard.
- Portal row label: full city name from `ConstantsMod.PortalByCode`
  (e.g. "Orgrimmar"), price in shared gold, FREE in the green
  positive code for price 0, exactly as today.
- Eats rows only show when the selected listing offers them; a hidden
  eats check clears its flag (current behavior, keep).

## Test plan

- Failing tests first: exclusive portal checking (checking a second
  portal unchecks the first; unchecking the checked one clears the
  selection), driver change clears portal and eats checks, request
  button disabled with no portal checked and enabled with one,
  food/water alone never enables it, label text carries full city
  name + gold price / FREE, eats rows show only when offered.
- Both gates after the row; update the `ui_find_test.lua` request-box
  geometry assertions (destButtons / price labels / packed row) and
  the `ui_portals_test.lua` MUB-54 inset assertion if the button
  moves.
