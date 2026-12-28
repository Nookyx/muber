# MUB-145: Driver/Rider wording in user-visible text

Status: **open**. The minimap wording is confirmed. The tab-name
rename added by this amendment is a design question: options are
rated below, a recommendation is made, and implementation waits for
the maintainer to pick a pair. Nothing in this amendment changes
identifiers, saved-variable fields, or the wire.

## Requirement

Unify user-visible wording around the Driver/Rider roles, keeping
"Mage" for class identity only (the addon is Mage-only, not a
Mage). The amendment adds the two tab names, currently "Find a
Portal" and "My Portals", which do not use either role word and do
not read like the real Uber: the rider-facing tab should read as
requesting a ride, and the driver-facing tab as driving or going
online.

## Grounded current behavior

- Tab labels are passed at build time: `addTab("find", "Find a
  Portal", ...)` in `UI/FindTab.lua:114` and `addTab("portals",
  "My Portals", ...)` in `UI/PortalsTab.lua:118`. The internal ids
  `find` and `portals`, the refresh methods `RefreshFind` and
  `RefreshPortals`, and the `TAB_REFRESH` dispatch names at
  `UI/MainFrame.lua:187-188` (diagnostics only) stay untouched.
- `CreateTabButton` (`UI/MainFrame.lua:46`) sets `button.label`
  from the passed label and derives the tab tooltip as "Show the
  <label> tab." (`UI/MainFrame.lua:105`), so a label change moves
  the tooltip automatically.
- The Find tab is rider-facing for everyone: driver listings,
  destination filters, and the request panel. The Portals tab is
  Mage-only: offering controls ("Start offering" /
  "Stop offering", `UI/PortalsTab.lua:130`), portal rows, Muber
  Eats offers, and incoming requests. It is built only for Mages
  (`UI/PortalsTab.lua:117`).
- Role wording already exists elsewhere: "As a Driver" / "As a
  Rider" in `UI/StatsTab.lua:90`, "Driver note" in
  `UI/PortalsTab.lua:508`, and "Select a Driver above" in
  `UI/FindRequestPanel.lua:75`. The Find request button still
  reads "Request Portal" (`UI/FindRequestPanel.lua:128`).
- User-visible cross-references to the old tab names, beyond the
  two labels and the dispatch names: the Find connect/disconnect
  tooltips mention "My Portals" (`UI/FindTab.lua:366,370`) and the
  Favorites empty state mentions "Find a Portal"
  (`UI/FavoritesTab.lua:325`). All other hits are comments or
  test names.
- Geometry: tabs share `ContentWidth` 1252 (`Core/Layout.lua:52`)
  with 6px gaps (`Core/Layout.lua:14`), so a mage's five tabs
  are 245px wide and a non-mage's four are 308px; the label
  starts 36px in (`UI/MainFrame.lua:77`). Every candidate below
  is 17 characters or fewer, close to the current 14 and 11, so
  no geometry change is needed.
- `MuberDB.online` is the offering flag toggled by the Portals
  tab, not the network connection (Connect/Disconnect lives on
  the Find tab, `UI/FindTab.lua:366`). Any "Go Online" naming
  must not blur that distinction.

## Options

Rated 1 to 10 overall, judged on Driver/Rider fit, real-Uber
feel, and clarity about what the tab does. Find tab first,
Portals tab second.

### A. "Request a Ride" / "Go Online" - 9/10 (recommended)

- Rider tab is the exact Uber action: find a driver, request a
  ride. Driver tab is the exact Uber driver-app action: the
  offering toggle is literally going online for rides, and the
  tab also carries the incoming requests.
- Weakness: "Go Online" can be misread as the network
  Connect/Disconnect control, and `MuberDB.online` already means
  offering. Mitigation if picked: keep "Start offering" /
  "Stop offering" on the button and the "Portal Service:"
  state line as-is, so the tab names the mode and the controls
  still name the action.

### B. "Book a Ride" / "Offer Rides" - 8/10

- Parallel verb pair, and "Offer" matches the established
  offering vocabulary (Offer checkboxes, "Start offering").
  "Book" is rider-app language, though less iconic than
  "Request" in Uber's own copy.
- Weakness: "Offer Rides" is slightly awkward as a tab noun,
  and "Book" implies payment upfront, which Muber does not do.

### C. "Find a Driver" / "Drive" - 8/10

- Minimal change: keeps the current "Find a ..." pattern and
  swaps the noun to the role. "Drive" is short, unambiguous
  about the role, and memorable.
- Weakness: "Drive" loses the action (going online, setting
  prices, answering requests) and reads as a mode, not a
  control surface. Asymmetric: Find is a verb phrase, Drive is
  a single word.

### D. "Find Drivers" / "Driver Dashboard" - 6/10

- Clear roles, and "Dashboard" does describe the offering and
  requests surface.
- Weakness: "Dashboard" is generic software language, not Uber
  language. "Find Drivers" drops the article and reads like a
  directory, not a request flow.

### E. "Request a Trip" / "Driver Trips" - 6/10

- "Trip" is genuine Uber vocabulary (trip receipt, trip
  history), and "Request a Trip" fits the Find tab.
- Weakness: "Driver Trips" suggests ride history, but the
  Portals tab is where you go online and set prices, not where
  past trips are reviewed (that is Statistics).

### F. "As a Rider" / "As a Driver" - 5/10

- Matches the Statistics headers exactly and is unambiguous
  about role.
- Weakness: no Uber feel and no action. It restates perspective
  instead of what the tab does, and duplicates Statistics
  wording on the tab strip.

### G. "Ride" / "Drive" - 7/10

- Ultra-short, memorable, and perfectly role-split. Fits any
  tab width with room to spare.
- Weakness: least descriptive. A first-time rider may not learn
  from "Ride" that the tab is where they browse drivers and
  request portals.

## Recommendation

Pick A, "Request a Ride" / "Go Online". It is the only pair
that uses both roles, both verbs, and Uber's own action
language, and it describes what each tab is for rather than
who is looking at it. Pick B if "Go Online" proves confusing
against the network connection in playtest; B is the safe
parallel-verb fallback.

## Scope once a pair is picked

- Rename the two `addTab` labels and the two `TAB_REFRESH`
  display names. Update the three user-visible cross-references
  above to the new names. The "Request Portal" button, the
  "Start offering" / "Stop offering" button, and the "Portal
  Service:" state line stay unless separately decided.
- Do not rename tab ids, refresh methods, file names, TabIcons
  keys, saved-variable fields, or any wire field.
- Test plan: pin both new labels on `button.label` in
  `tests/ui_test.lua` (the Statistics label precedent at
  `tests/ui_test.lua:92`), update the refresh-failure
  diagnostic expectation in `tests/ui_find_reviews_test.lua:217`
  and the Favorites empty-state text where asserted. No
  geometry test change: candidate lengths are within the
  current tab widths.
- Gates: `lua5.1 tools/check.lua` and `lua5.1 tests/run.lua`.
  In-game proof: single-client, both appearances, tab strip
  reads the new names, pending counter still rides the driver
  tab label, and the Find tooltips name the new driver tab.
