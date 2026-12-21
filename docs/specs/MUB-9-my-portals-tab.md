# MUB-9: My Portals tab (Mages)

Status: open. Depends on the MUB-7 shell. Layout: Draft A (decided
2026-12-18). Filed 2026-12-18 from a UI review.

## Requirement

Mages have a "My Portals" tab where they turn their portal service on and
off, choose which portals they offer and at which price, and answer
requests. Non-mages never see this tab.

## Current behavior (review findings)

All references are `UI/MainFrame.lua` unless stated otherwise.

- Portal toggles are text buttons with `[ON]` / `[OFF]` color prefixes and
  the price in the label (`self.portalButtons`, 192px wide).
- Pricing offers only a default price (`self.defaultPriceEdit` + "Set
  default") and two buttons "Free portals" / "Paid portals". The current
  free state is not visible on the buttons.
- Per-portal prices are supported by `Services.SetPrice(portalCode, amount)`
  and `Services.PortalPrice(portalCode)` (`Services/PortalServices.lua`),
  but the UI never sets them; only `/muber price` can.
- "Go Online" / "Go Offline" sits in the header, far from the portals it
  advertises.
- Requests (`self.requestRows`, max `MaxVisibleRequests` = 5) show
  `Name → City (tip g)`, using the unverified `→` glyph (see MUB-8).

## Design

Layout per `docs/specs/drafts/MUB-7-draft-A-my-portals.svg`.

- Header: "Portal service" plus a state label:
  - `OFFERING` (green) when `MuberDB.online`,
  - `NOT OFFERING` (amber) with the hint "check a learned portal below" when
    `#ServicesMod.EnabledPortals() == 0` (same condition as today's "no
    learned portals yet" text in `UI:Refresh()`),
  - `NOT OFFERING` (red) otherwise.
- Toggle button `self.onlineButton`, text "Start offering" / "Stop
  offering", calling `ServicesMod.SetOnline(not MuberDB.online)`. The field
  name stays so existing tests keep their handle.
- One row per own-faction portal (keep the compact own-faction loop over
  `ConstantsMod.Portals`):
  - 32x32 icon (`portal.icon`), city name.
  - "Offer" check button (`UICheckButtonTemplate`) bound to
    `MuberDB.destinations[code]`, calling
    `ServicesMod.SetDestination(code, checked)`.
  - Price edit box (numeric, `CreateNumericEditBox`), always prefilled with
    `ServicesMod.PortalPrice(code)`, so it is never empty. Two states:
    - Uses the default (`MuberDB.prices[code] == nil`): the number is grey
      and a grey label `default` sits right of the `g`.
    - Own price: the number is white and the `default` label is replaced by
      a small "Reset" button (tooltip: "Use the default price again").
    - Enter or focus loss with a number calls
      `ServicesMod.SetPrice(code, text)`. Enter or focus loss with an empty
      box, or a click on "Reset", calls `ServicesMod.ResetPrice(code)`. The
      next refresh prefills the default again.
    - The edit box tooltip says: "Leave empty or click Reset to use the
      default price."
  - Unlearned portal (`ServicesMod.IsPortalLearned(portal) == false`): grey
    name with "(not learned)", no price box. The check button stays enabled
    (Forever cannot show tooltips on disabled controls, `KNOWLEDGE.md`); its
    tooltip explains why, and `SetDestination` already refuses the click and
    prints guidance. Keep `PortalTooltip`.
  - While `MuberDB.free` is true the price boxes are hidden and a green
    `FREE` label shows instead.
- "Free portals (all prices 0)" check button calling
  `ServicesMod.SetFree(checked)`; replaces the two Free/Paid buttons.
- "Default price" edit box: Enter or focus loss calls
  `ServicesMod.SetPrice(nil, text)`; replaces the "Set default" button. Note
  for the tooltip: a portal with its own price ignores the default. Portal
  rows in the default state show the new value after the refresh.
- New service function `Services.ResetPrice(portalCode)` in
  `Services/PortalServices.lua`, next to `Services.SetPrice`: ignores an
  unknown code, sets `MuberDB.prices[portalCode] = nil`, prints
  "<City> price reset to the default (<n>g).", rebroadcasts the listing when
  `MuberDB.online` (same as `SetPrice`), and calls the UI refresh. The UI
  never writes `MuberDB.prices` itself.
- Chat messages stay (user decision 2026-12-18): `SetPrice`, `ResetPrice`,
  `SetFree` and `SetDestination` keep printing their chat line for edits made
  in the window too.
- Requests section: title `Requests (N)` with
  N = `#ServicesMod.PendingIncoming()`; up to `MaxVisibleRequests` rows
  `<name>  to <city>  <tip>g` with Accept / Decline. Keep the per-refresh
  wiring of the click handlers (no stale row index).
- The tab badge (MUB-7) uses the same N.

## Test plan

Keep tests short (`tests/ui_test.lua`):

- Adapt "online toggle button flips the service state and its label" to the
  new texts.
- Adapt the portal-button tests (city icons, unlearned explanation, compact
  Horde grid, highlight font) to the rows and check buttons.
- Typing a price in a portal row and pressing Enter sets
  `MuberDB.prices[code]`; clearing the box and pressing Enter (or clicking
  Reset) sets it back to nil and the box shows the default again.
- `Services.ResetPrice(code)` clears `MuberDB.prices[code]` (service-level
  test, no UI).
- Checking "Free portals" sets `MuberDB.free` and hides the price boxes.
- "incoming requests live in their own titled section": the title shows the
  count.
- "non-mages get no offering or requests column" becomes: a non-mage has no
  "portals" tab and no `onlineButton`.

## Gates

- `lua5.1 tools/check.lua`, `lua5.1 tests/run.lua` (disposable Docker
  container).
- `CHANGELOG.md` entry. `docs/VERIFICATION.md` section 3 (offer/price lifecycle):
  add the per-portal price and the free checkbox.

## Open questions

- `UICheckButtonTemplate` is assumed to exist on Forever (it exists on every
  Classic and retail client), but it is not verified in-game. Fallback: a
  plain button with a check texture. In-game check (out of combat):
  `/run print(pcall(CreateFrame,"CheckButton",nil,UIParent,"UICheckButtonTemplate"))`
  prints `true` and a frame when the template exists, `false` and an error
  when not.
