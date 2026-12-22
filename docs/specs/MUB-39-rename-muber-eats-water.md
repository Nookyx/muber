# MUB-39: rename "Refreshments" to "Muber Eats" and "Drink" to "Water"

Filed 2026-12-22 (follow-up to the MUB-37 playtest feedback). Status:
**implemented, partially confirmed** - fully decided 2026-12-22 after two
scope expansions at intake. The 2026-12-22 beta.5 playtest confirmed the
renamed copy in My Portals and on the Statistics tab (verification items
1a/1b); item 1c (the water offer tooltip, the Find-tab water check and its
print) stays blocked on client A learning a portal, so the ticket remains
awaiting confirmation on that leg.

## Requirement

Rename the refreshment vocabulary everywhere, for consistency:

1. User-facing strings: "Refreshments" becomes "Muber Eats", "Drink" and
   "Drinks" become "Water". "Food" is not renamed. Icon filepaths are
   unchanged (the texture files keep their names).
2. Code identifiers rename for consistency (user's expansion): the umbrella
   word in identifiers is **MuberEats**; `drink` becomes `water`.
3. Persisted MuberDB keys rename too (user's decision). **No migration**:
   the maintainer wipes SavedVariables and starts fresh, and there are no
   other Muber users yet (2026-12-22).
4. Wire codes may break (user: "I do not care about compatibility. We're
   still in beta."): request field 7 `"D"` becomes `"W"` and `"FD"` becomes
   `"FW"`. This is a breaking wire change; hard rule 13 requires saying so
   explicitly, which the CHANGELOG does at release. Old and new builds will
   not interoperate on field 7; the maintainer waived compatibility.

## Decisions (2026-12-22)

- Umbrella identifier: "MuberEats" (the user's pick, over "Eats" or a
  per-item split).
- MuberDB keys: rename in place, no migration code.
- Wire field 7: rename the codes; the beacon **packet kind** `"D"` is a
  different letter with a different meaning (the provider beacon type,
  routed in `Core/Net/Inbox.lua:137`, channel rules in
  `Core/Net/Transport.lua:422,425`, `Core/Net/Discovery.lua:208`, sent in
  `Core/Net/Beacons.lua:55`) and stays `"D"`.

## Mapping

### User-facing strings

| Site | Old | New |
| --- | --- | --- |
| `UI/MainFrame.lua:1360` My Portals section label | "Refreshments" | "Muber Eats" |
| `UI/MainFrame.lua:846` stats line | "Refreshments provided: " | "Muber Eats provided: " |
| `UI/MainFrame.lua:868` stats line | "Refreshments requested: " | "Muber Eats requested: " |
| `UI/MainFrame.lua:555` Find checkbox label | "Drink (" .. price .. ")" | "Water (" .. price .. ")" |
| `UI/MainFrame.lua:769` request note tail | "+ drink" | "+ water" |
| `UI/MainFrame.lua:1393` My Portals drink tooltip | "Offer conjured drink ..." | "Offer conjured water ..." |
| `UI/MainFrame.lua:1136` Find drink tooltip | drink wording | water wording |
| `Services/PortalServices.lua:530` offer-set print label | "Drink" | "Water" |

The food strings ("Food", "Offer conjured food", "+ food") do not change.

### Code identifiers

| Old | New |
| --- | --- |
| `Services.SetRefreshment` | `Services.SetMuberEats` |
| `Services.SetRefreshmentPrice` | `Services.SetMuberEatsPrice` |
| `NS.RefreshmentIcons` / `Constants.RefreshmentIcons` | `NS.MuberEatsIcons` / `Constants.MuberEatsIcons` |
| `RefreshmentIcons.Food` / `.Drink` members | `.Food` (unchanged) / `.Water` |
| `RefreshmentPriceText` (MainFrame local) | `MuberEatsPriceText` |
| `RefreshmentWirePrice` (Beacons local) | `MuberEatsWirePrice` |
| kind value `"drink"` | `"water"` (dispatch and call sites) |
| `listing.drink` | `listing.water` (parse and readers) |
| booking/request/outgoing field `refreshments` | `muberEats` |
| locals and params named `refreshments` | `muberEats` |
| `refreshNote` local (MainFrame:767) | `muberEatsNote` |
| widgets `refreshmentsLabel`, `offerDrinkCheck`, `drinkEdit`, `drinkIcon`, `findDrinkLabel`, `findDrinkIcon` | `muberEatsLabel`, `offerWaterCheck`, `waterEdit`, `waterIcon`, `findWaterLabel`, `findWaterIcon` |
| comments carrying "refreshment"/"drink" wording | "Muber Eats"/"water" wording, keeping wire-code letters accurate |

Tests follow the same renames (call sites, widget names, test names,
comments).

### MuberDB keys (no migration)

| Old key | New key |
| --- | --- |
| `offerDrink` | `offerWater` |
| `drinkPrice` | `waterPrice` |
| `stats.provider.refreshments` | `stats.provider.muberEats` |
| `stats.rider.refreshmentsRequested` | `stats.rider.muberEatsRequested` |
| `outgoing[i].refreshments` | `outgoing[i].muberEats` (values are wire codes, now "FW") |

`offerFood` and `foodPrice` are unchanged ("Food" is not renamed). Files
carrying the old keys: `Core/Constants.lua` defaults (and the rider counter
list), `Core/Database.lua` (counter field list and the offer-key
normalization), `Core/Net/Beacons.lua` (price key strings),
`UI/MainFrame.lua` (check synchronization), `Services/PortalServices.lua`
(priceKey/offerKey dispatch, BumpStats calls), tests. The maintainer wipes
SavedVariables; no migration code is written.

### Wire (breaking; flagged per hard rule 13)

- Request field 7 carries the rider's Muber Eats request: `"F"` stays,
  `"D"` becomes `"W"`, `"FD"` becomes `"FW"`. Sites: the booking parse and
  validation (`Services/PortalServices.lua:206,595`), the Find checkbox
  composition (`UI/MainFrame.lua:1098-1100`), and the request readback
  (`UI/MainFrame.lua:768-769`, `find("D")` becomes `find("W")`).
- Beacon fields 9/10 carry price strings; their numbers and content are
  unchanged.
- The packet kind `"D"` (provider beacon) is untouched; it is not the
  drink code.
- Compatibility: old and new builds do not interoperate on field 7. The
  maintainer waived compatibility (beta, no users); the CHANGELOG states
  the break explicitly at release.

## Test plan

- Failing tests first (workflow rule): the renames below fail before the
  code lands.
- `tests/database_test.lua`: defaults use the new keys; no migration
  expectations.
- `tests/network_test.lua`: `SetMuberEats`/`SetMuberEatsPrice`,
  `listing.water`, `outgoing[i].muberEats = "FW"`,
  `RequestPortal(..., "FW")`.
- `tests/ui_test.lua`: widget names, string pins ("Muber Eats", "Water"),
  stats lines, Find label "Water (".
- The MUB-34 behaviour tests stay otherwise untouched; only names and
  strings change.

## Gates

`lua5.1 tools/check.lua` and `lua5.1 tests/run.lua` both green. No release
unless the user asks; the CHANGELOG notes the breaking wire change at the
next release.