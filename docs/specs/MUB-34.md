# MUB-34: food and drink refreshments

Filed 2026-12-21. Status: **implemented, awaiting in-game confirmation**.

## Requirement

Mages can optionally offer food and/or drink with their portals, free or at a
price. Riders can optionally request food and/or drink with a portal request.
Use the highest-level conjured food and drink icons.

## Design (approved by the user on the filing turn)

- `MuberDB` gains `offerFood`, `offerDrink` (booleans) and `foodPrice`,
  `drinkPrice` (gold strings, "" = not offered).
- My Portals tab: two refreshment rows with a checkbox and a price edit box
  each (the existing numeric edit box, optional now).
- D beacon gains fields 9 (food) and 10 (drink): each "" or a price string
  ("0" = free). Old clients read only fields 3-8 and ignore the tail.
- R packet gains field 7: the refreshment flag, nil (none), "F" (food), "D"
  (drink) or "FD" (both). Old clients read fields 3-6 only.
- Find tab: a food/drink request row whose checkboxes enable only when the
  selected listing offers that refreshment; the request carries the flag.
- Provider side: on accepting, the beacon-advertised prices ride along in the
  accept flow already (the rider sees the price from the listing); the
  provider's stats count refreshments (MUB-33).
- Icons: food `INV_Misc_Food_73CinnamonRoll` (FileDataID 134029, Conjured
  Cinnamon Roll, item 22895, req 55 - the highest conjured food on Forever),
  drink `inv_drink_18` (FileDataID 132805; revised 2026-12-21 on the beta.3
  playtest, replacing the `INV_Drink_15` teacup 132802 the filing turn
  picked). Static texture paths, verified present on Forever by direct
  export.
- The rider's request flag is informational for the provider; no wire change
  to A/N.

## Implementation (2026-12-21)

- `Core/Constants.lua`: `NS.Defaults` gains `offerFood`/`offerDrink` (false)
  and `foodPrice`/`drinkPrice` (""); `schemaVersion` 14 -> 15. `NS.RefreshmentIcons`
  (food cinnamon roll, drink teacup) exported on the module table.
- `Core/Database.lua`: a sanitize pass on every Initialize coerces the two
  booleans and runs both price strings through `Util.SanitizeGoldText`
  (empty stays empty: it means "free when offered").
- `Core/Net/Beacons.lua`: `BuildBeacon` exposed as `Beacons.BuildBeacon`;
  the additive refreshment tail (fields 9 food, 10 drink) rides only once
  either offer stands, both fields together (the unused one as ""); with
  neither offered the beacon keeps exactly eight fields. `RefreshmentWirePrice`
  renders "" as "0" (free) and passes any other price verbatim.
- `Services/PortalServices.lua`: `SetRefreshment(kind, offered)` (checking
  normalizes an empty price to "0"; broadcasts and refreshes when online)
  and `SetRefreshmentPrice(kind, text)` (stores the raw sanitized text, not
  a FormatGold rendering, so "2.5" never becomes "2.50"); `RequestPortal`
  takes the refreshment flag, validates it to "F"/"D"/"FD" (anything else
  dropped so a malformed flag cannot sink the booking), appends wire field 7
  only when set, and bumps `rider.refreshmentsRequested` on send; the accept
  branch bumps `provider.refreshments` alongside `provider.portals`.
  `ReceiveBeacon` reads fields 9/10 into `listing.food`/`listing.drink`
  ("" -> nil); `HandleIncomingRequest` reads and validates field 7.
- `UI/MainFrame.lua`: My Portals gets a "Refreshments" block (offer check +
  icon + label + price box per refreshment, `offerFoodCheck`/`offerDrinkCheck`
  so the Find tab's bare `foodCheck`/`drinkCheck` names stay free for the
  request row; the price boxes reuse the numeric-edit-box typing guard).
  Find gets a request row below the Request Portal button, each check shown
  only when the selected listing offers that refreshment, the label carrying
  the offered price ("free" or "<n>g"); a hidden check clears its flag so a
  stale tick can never ride. Both check rows resync their checked state from
  the DB/flag on refresh (the harness does not toggle on click). The driver's
  request row names the refreshments ("+ food"/"+ drink"). `outgoingInfo`
  shifted down to clear the new row.
- Tests: beacon tail shape and price rendering, request flag round-trip and
  the both-sides stats bumps (network_test); the offer rows, the Find request
  gating with stale-tick clearing, and the end-to-end ticked-refreshment
  booking (ui_test); schema assertions bumped to 15 (database_test/
  module_test/ui_test migration).