# Item 5: Accept/Decline button group purpose

Status: decided. The user asked what the fixed Accept/Decline button group
is for and whether it maps to the mage list; after the explanation they chose
Option C (move it into a dedicated Requests section).

## Requirement (user question)

"Explain the purpose of the fixed Accept/Decline button group and whether it
maps to the mage list." If it does not serve a purpose, the user likely wants
it removed or repurposed; that is a decision for them.

## Current behavior (grounded)

- `UI/MainFrame.lua` creates a request row area with Accept and Decline
  buttons near the bottom of the frame (the request rows region, around
  lines 348-358).
- These buttons act on incoming portal requests (`NS.State` incoming list,
  `MuberDB.incoming`), not on the Available Mages list: when another mage
  requests a portal from this player, the request appears and this player
  accepts or declines it.
- The Available Mages list (item 4) is a separate region driven by
  `NS.PortalServices.Listings()`; selecting a mage row fills the
  destination/request controls (`UI/MainFrame.lua:168-186`), which is a
  different flow (this player requests a portal FROM a listed mage).
- So the two are independent: Accept/Decline answers inbound requests; the
  mage list starts outbound requests. There is no mapping between a selected
  mage row and the Accept/Decline pair.

## Options

### Option A: Keep as-is, document in UI (recommended)

Keep the buttons; add a small header or tooltip clarifying they answer
incoming portal requests. Zero behavior change.

- Rate against goals: 7/10 (no risk, but does not address the user's
  confusion beyond text).

### Option B: Remove the group

If inbound requests are rare or handled elsewhere, remove the buttons and
their refresh code.

- Rate: 4/10 (loses functionality; inbound request handling would need a
  replacement flow; destructive without a confirmed user decision).

### Option C: Move the group into a dedicated "Requests" section

Restructure the frame: inbound requests get their own titled section,
visually separated from the outbound mage list.

- Rate: 8/10 (clears the confusion structurally; more layout work,
  interacts with item 4's layout changes).

## Decision (user, this session)

Option C: move Accept/Decline into a dedicated, titled "Requests" section,
visually separated from the outbound mage list. Inbound requests are a
feature the user keeps. Coordinate the layout with item 4 (both touch
`UI/MainFrame.lua`).

## Test plan

- No behavior change under A or C beyond labels; existing request-flow
  tests (`tests/`) must keep passing.
- Under B: remove the associated tests too, and add a check that the
  incoming-request data path still works if requests arrive while the UI is
  hidden (data-only path).

## Out of scope

- Changing the request protocol or booking flow.
- Item 4 layout work (coordinate; both touch `UI/MainFrame.lua`).

## Gates

`lua5.1 tools/check.lua` and `lua5.1 tests/run.lua` must both pass.