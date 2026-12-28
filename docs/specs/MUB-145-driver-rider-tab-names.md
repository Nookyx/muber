# MUB-145: Driver/Rider wording in user-visible text

Status: **open**. All decisions made by the maintainer: tab pair
**H**, "Request a Ride" / "Offer Rides"; minimap tooltip first
line as the exact long title "Muber - Mage Uber" (state line
unchanged); request button "Request Ride"; identifier rename
mage to driver, provider to driver, customer to rider;
`Theme.Mage` / `MageCode()` stay; saved-variable keys **S1**
(rename the three keys, schema bump, fresh-save semantics).
Implementation has not started.
Lower-rated options were dropped (see the Dropped list at the
end). The precursor for this round: this is still a beta with no
installed clients, so breaking wire or saved-variable changes are
acceptable and cost churn only. No identifiers, saved-variable
fields, or wire fields have been renamed yet.

## Requirement

Unify user-visible wording around the Driver/Rider roles, keeping
"Mage" for class identity only (the addon is Mage-only, not a
Mage). The amendment adds the two tab names, currently "Find a
Portal" and "My Portals", which do not use either role word and do
not read like the real Uber: the rider-facing tab should read as
requesting a ride, and the driver-facing tab as driving or going
online. The second amendment question is whether the same
vocabulary should replace the mage-named identifiers and saved
fields that still name a role as a class (see Rename depth below).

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
- Minimap tooltip: the first line currently reads "Muber - Mage
  portal services" (`UI/MinimapButton.lua:35`) while the window
  title reads "Muber - Mage Uber" (`UI/MainFrame.lua:368`). The
  confirmed decision is that the minimap first line aligns to
  the exact long title; the second line ("Offering portals" /
  "Not offering") is unchanged.
- Identifier pockets still naming a role as a class (production
  code): `UI.selectedMage`, `mageRows`, `mageScroll` /
  `mageScrollChild`, `FindRows.CreateMageRow` / `SelectMage`,
  `row.mageName`, `Services.ScanForMages`,
  `Discovery.RememberMage`, `Sounds.PlayForMage`, the local and
  parameter `mage` in `Services/Bookings.lua` and
  `Services/PortalServices.lua`, `MuberDB.outgoing[].mage`
  (`Services/Bookings.lua:467`), `MuberDB.network.seenMages`
  (`Core/Constants.lua:378`, `Core/Database.lua:62`), and
  `Theme.Mage` / `Theme.MageCode()` (`Core/Theme.lua:25,128`).
  By contrast the codebase already uses role words heavily:
  "driver" 143 hits, "rider" 87, "provider" 45. The mage
  pockets are legacy naming, not the dominant vocabulary.
- Wire: no packet carries a mage field. The D beacon
  (`Core/Net/Beacons.lua:78-87`) carries faction, zone and the
  portal summary only. The H hello carries the raw game class
  token as field 5 (`Core/Net/Presence.lua:38`,
  `Util.PlayerClassToken()`), which is class ground truth, not a
  role name. `stats.provider` and `incoming[].customer` are
  neutral internal terms, not mage leaks.
- `Util.IsMage()` (`Core/Util.lua:203-205`) is the single class
  gate, and it is the honest predicate: only Mages learn portal
  spells. Every gating use (beacons, advertising, booking
  acceptance, Portals/Settings/Sounds build) is a class fact.

## Options

Rated 1 to 10 overall, judged on Driver/Rider fit, real-Uber
feel, and clarity about what the tab does. Only options rated 8
or above are listed. Find tab first, Portals tab second.

### H. "Request a Ride" / "Offer Rides" - 9/10 (recommended)

- Rider tab is the exact Uber action: find a driver, request a
  ride. Driver tab keeps the established offering vocabulary
  ("Start offering", Offer checkboxes) as a parallel verb phrase.
- Both halves are verb plus object, so the pair reads as two
  actions of one service, and it avoids both earlier weaknesses:
  no "Go Online" confusion with Connect/Disconnect, and no
  "Book" implying payment upfront.
- Weakness: "Offer Rides" is a slightly awkward tab noun, but
  the parallel shape with "Request a Ride" carries it. Lengths
  15 and 11 characters.

### A. "Request a Ride" / "Go Online" - 9/10

- Rider tab is the exact Uber action, and the driver tab is the
  exact Uber driver-app action: the offering toggle is literally
  going online for rides, and the tab also carries the incoming
  requests.
- Weakness: "Go Online" can be misread as the network
  Connect/Disconnect control, and `MuberDB.online` already means
  offering. Mitigation if picked: keep "Start offering" /
  "Stop offering" on the button and the "Portal Service:"
  state line as-is, so the tab names the mode and the controls
  still name the action. Lengths 15 and 10 characters.

### B. "Book a Ride" / "Offer Rides" - 8/10

- Parallel verb pair, and "Offer" matches the established
  offering vocabulary (Offer checkboxes, "Start offering").
  "Book" is rider-app language, though less iconic than
  "Request" in Uber's own copy.
- Weakness: "Book" implies payment upfront, which Muber does
  not do. Lengths 13 and 11 characters.

### C. "Find a Driver" / "Drive" - 8/10

- Minimal change: keeps the current "Find a ..." pattern and
  swaps the noun to the role. "Drive" is short, unambiguous
  about the role, and memorable.
- Weakness: "Drive" loses the action (going online, setting
  prices, answering requests) and reads as a mode, not a
  control surface. Asymmetric: Find is a verb phrase, Drive is
  a single word. Lengths 14 and 5 characters.

### I. "Book a Portal" / "Offer Portals" - 8/10

- Domain-anchored: both halves keep the Portal noun, so a
  first-time user never wonders what a "ride" is in a Mage
  addon, and both match the portal rows, prices and Muber Eats
  vocabulary already on the tabs.
- Weakness: loses the Uber "ride" recognisability, and "Book"
  still implies payment upfront. Lengths 14 and 13 characters.

### J. "Take a Ride" / "Give Rides" - 8/10

- Shortest natural pair: perfectly parallel (Take/Give),
  unmistakable role split, fits any tab width with room to
  spare.
- Weakness: "Take" reads as departing, not requesting, and
  "Give Rides" undersells pricing and incoming requests. Less
  Uber-iconic than "Request". Lengths 12 and 10 characters.

## Rename depth

The identifier rename is decided in shape; only the
saved-variable keys remain open (see Saved-variable keys
below). All of it keeps the class gate and the H packet class
token untouched, and the wire needs no change.

Decided:

- Rename every role-flavoured mage identifier to driver:
  `selectedMage` to `selectedDriver`, `mageName` to
  `driverName`, `mageRows` to `driverRows`, `CreateMageRow` to
  `CreateDriverRow`, `ScanForMages` to `ScanForDrivers`,
  `RememberMage` to `RememberDriver`, `PlayForMage` to
  `PlayForDriver`, and the `mage` parameters and locals in
  Bookings and PortalServices to `driver`.
- Provider is dropped in favour of driver throughout, because
  it names the same role in every use: `stats.provider` versus
  `stats.rider` (whose header already reads "As a Driver"),
  `IsOnlineProvider()` (online, Mage, enabled portals),
  `Discovery.Providers()` (D-beacon senders), and
  `ForgetProvider` on goodbye. Methods and locals follow:
  `Discovery.Providers()` / `ForgetProvider` to `Drivers()` /
  `ForgetDriver`, and `IsOnlineProvider` to `IsOnlineDriver`.
  The `"PROVIDER"` mode string in `Discovery.ListFromTable` is
  internal only (only `"CONTACT"` is ever tested), so the wire
  is untouched. One trap: `UI/StatsTab.lua` also uses
  `provider` as a layout slot key, and `slotKey()` maps the
  rider-only widened column onto the `provider` slot, so the
  geometry tables (`STATS_COLUMN_X` and siblings) should be
  re-keyed to `left` / `right` slots rather than blindly to
  `driver`, or the rider-only column still pretends to be a
  driver column.
- Customer is renamed to rider: every production use of
  `incoming[].customer` (and its locals) is the requester,
  i.e. the rider, and the seed fixtures already name those
  characters "Seed Rider". `customer = sender` in
  `Services/Bookings.lua:149` becomes `rider = sender`.
- `Theme.Mage` / `MageCode()` stay as is: the token colours a
  Mage class character, and the one call site that paints a
  rider name (`UI/PortalsTab.lua:857`) is a colour reuse, not
  a role name. `Util.IsMage()` and `PlayerClassToken()` stay,
  as do the "not a Mage" and "Mage-only" messages and the
  brand.
- Cost: roughly 40 to 60 production renames plus tests and
  seed fixtures. No protocol version bump.

### Saved-variable keys (decided: S1)

#### S1. Rename the saved fields - 9/10 (recommended)

- `outgoing[].mage` to `driver`, `network.seenMages` to
  `seenDrivers`, and `stats.provider` to `driver` (with the
  `Database` shape and every `BumpStats` literal). A schema
  bump with fresh-save semantics, free because no installs
  exist to migrate.

#### S2. Keep the saved field names - 8/10

- Identifiers and methods rename as decided above, but the
  three saved keys keep their names, since saved keys are
  opaque to the player and only seed fixtures and tests read
  them.
- Weakness: the saved data still names the role as a class,
  and the next seed or test writer copies `.mage` again. The
  precursor makes the schema bump in S1 free, so this option
  saves little.

## Decision and recommendation

**Decided:** tab pair **H**, "Request a Ride" / "Offer Rides",
the minimap first line as "Muber - Mage Uber" (state line
unchanged), the request button as "Request Ride", the
identifier rename shape (mage to driver, provider to driver,
customer to rider), and `Theme.Mage` / `MageCode()` staying.

**Decided:** saved-variable keys **S1** (rename the three keys,
schema bump, fresh-save semantics) over S2.

## Scope

- Rename the two `addTab` labels to the decided pair H,
  "Request a Ride" and "Offer Rides", and the two `TAB_REFRESH`
  display names. Update the three user-visible cross-references
  above to the new names. Align the minimap first line to
  "Muber - Mage Uber". Change the Find name header "Mage" to
  "Driver" and the Favorites header "Mage/Zone" to
  "Driver/Zone".
- Rename the request button to "Request Ride" (decided).
  The "Start offering" / "Stop offering" button and the
  "Portal Service:" state line stay.
- Apply the decided identifier rename (mage to driver,
  provider to driver, customer to rider) and the decided
  saved-variable keys (S1), with tests and seed fixtures
  following. Do not rename tab ids, refresh methods, file
  names, TabIcons keys, `Theme.Mage` / `MageCode()`,
  `Util.IsMage()`, or any wire field. `sender` parameters stay:
  `sender` is the live event sender (the trust boundary), while
  `rider` is the persisted role field stored from it.
- Test plan: pin both new labels on `button.label` in
  `tests/ui_test.lua` (the Statistics label precedent at
  `tests/ui_test.lua:92`), update the refresh-failure
  diagnostic expectation in `tests/ui_find_reviews_test.lua:217`
  and the Favorites empty-state text where asserted, and rename
  test references that pin the old identifiers. No geometry
  test change: candidate lengths are within the current tab
  widths.
- Gates: `lua5.1 tools/check.lua` and `lua5.1 tests/run.lua`.
  In-game proof: single-client, both appearances, tab strip
  reads the new names, pending counter still rides the driver
  tab label, and the Find tooltips name the new driver tab.

## Dropped

Tab pairs below 8/10: G "Ride" / "Drive" (7/10, least
descriptive), D "Find Drivers" / "Driver Dashboard" (6/10,
"Dashboard" is generic software language), E "Request a Trip" /
"Driver Trips" (6/10, "Driver Trips" implies ride history),
F "As a Rider" / "As a Driver" (5/10, restates perspective, no
action). Rename depths below 8/10: strings only (6/10, leaves
the identifier pockets contradicting the user-visible
vocabulary), purge "Mage" everywhere including the class gate
and the H class token (3/10, hides the concrete class rule).
`incoming[].customer` is not part of this ticket: it names the
requester accurately, and the rider word is already used for
the same person in Statistics, so folding it in is a separate
call, not a consequence of the provider decision.
