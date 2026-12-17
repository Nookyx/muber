# 21 - Offering and requests must be Mage-only

Status: decided.

## Playtest report (beta.7 batch, verbatim)

> "the requests section must only be shown and active for Mages; offering
> the service is mage-only; other classes can only ask available mages to
> use their portals."

## Mechanism grounded in the code

The main window is built once, lazily, in `UI:Show()`
(`UI/MainFrame.lua:290-433`):

- Left column (request side, kept for everyone): "Available Mages" header
  (:331), mage scroll list (:339-351), selected-info label (:353),
  Destination button (:354), tip edit (:355-357), Request Portal button
  (:358-363), outgoing info (:364).
- Right column (offering side, Mage-only per the requirement):
  "Your Portal Services" header (:332), portal button grid (:370-388),
  price section (:392-399), separator (:403-407), "Requests" title
  (:408), request rows (:409-422).
- Footer (:424) is full-width explanatory text; kept for everyone.
- `UI:Refresh` iterates `self.portalButtons` (:227) and `self.requestRows`
  (:247); both are plain tables, so an empty table is a safe no-op.
  `defaultPriceEdit` is only touched at build; `requestsTitle` and
  `requestSeparator` are only asserted in tests, never in Refresh.
- `Services.SetOnline` already guards non-mages
  (`Services/PortalServices.lua:267-272`): presence is enabled,
  `MuberDB.online` is forced false, and an explanatory message is printed.
  No logic change is needed there.
- `Services.InitializeLearnedPortals` returns early for non-mages
  (`Services/PortalServices.lua:35`), so no destinations are ever enabled
  for them.
- The Go Online tooltip (:324-326) reads "Offer or stop offering portal
  services. Network presence is unaffected." - misleading for a non-mage,
  whose click can never turn advertising on.

## Design (decided)

Branch the right-column build on `UtilMod.IsMage()` inside `UI:Show()`.
Class cannot change during a session, so a build-time branch is safe; no
Refresh-time gating is needed.

### Mage (unchanged)

Build the right column exactly as today.

### Non-mage

- Do not create: the "Your Portal Services" header, the portal grid, the
  price section, the separator, the "Requests" title, and the request
  rows. Keep `self.portalButtons = {}` and `self.requestRows = {}` so
  Refresh's loops stay valid no-ops.
- Create a note label in the right-column area (x 445, y -170, width 380,
  `GameFontHighlight`), stored as `self.serviceNote`, explaining:
  "Portal services are Mage-only. You can still join the Muber network,
  browse the Available Mages list, and request portals from a Mage."
- Keep the left column (Available Mages, destination/tip, Request Portal),
  the Go Online button, and the footer untouched: "other classes can only
  ask available mages to use their portals" is exactly the request side.
- Make the Go Online tooltip class-aware at build:
  - mage: the existing text;
  - non-mage: "Connect to the Muber network to find Mages and request
    portals. Portal advertising is Mage-only."

### Behavior notes

- Incoming requests from Mages can still arrive for a non-mage (network
  traffic is class-agnostic) and sit unread in the request store; with no
  rows built they are simply not shown and cannot be accepted, which is
  the requirement ("shown and active for Mages" only). No inbox logic
  changes.
- Clicking Go Online as a non-mage hits the existing `SetOnline` guard:
  presence on, advertising forced off, explanatory message. Unchanged.

## Test plan

New test in `tests/ui_test.lua` with `world:addClient("Grunt", { class =
"Warrior" })` (the harness `UnitClass` fake honors `opts.class`,
`tests/harness.lua:419,553-560`; default is "Mage"):

1. `ui.portalButtons` and `ui.requestRows` are empty tables.
2. `ui.requestsTitle` and `ui.requestSeparator` are nil (never built).
3. `ui.serviceNote` exists and its text mentions "Mage-only".
4. The request side survives: `ui.mageScroll`, `ui.requestButton` and
   `ui.destinationButton` exist.
5. Go Online tooltip is class-aware: run `OnEnter` on `ui.onlineButton`
   and assert `GameTooltip.text` mentions "Mage-only".
6. Clicking Go Online keeps `MuberDB.online` false and prints the
   existing non-mage message (regression guard on `SetOnline`).

The test fails before the fix (right column is built for every class,
tooltip is the generic text) and passes after.

The existing mage-path tests (portal grid, requests section at
`tests/ui_test.lua:56-138,582-584`) are unaffected: the harness default
class is "Mage", so they exercise the unchanged branch.

## Gates

`lua5.1 tools/check.lua` and `lua5.1 tests/run.lua` must both pass.