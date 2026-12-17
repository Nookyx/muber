# Item 7: "Location: Unknown" in Thunder Bluff

Status: decided. This is a downstream symptom of item 1, not an independent
bug. Fix item 1 first; verify item 7 closes with it.

## Requirement

While in Thunder Bluff, the main frame showed `Location: Unknown` instead of
the player's zone.

## Root cause (grounded)

- `Util.ZoneName()` (`Core/Util.lua:219-223`) is correct and pcall-guarded;
  it returns the real zone name.
- `UI:Refresh()` (`UI/MainFrame.lua:113-120`) refreshes the minimap button
  FIRST (lines 117-119), before the frame-shown early return (line 120) and
  before the location label update (line 134).
- The item 1 error (`SetVertexColor` nil call on the minimap button) aborts
  `UI:Refresh()` every time it is called. Everything after the minimap
  refresh, including the location label (line 134) and the mage rows
  (lines 137-162), never executes. The location label stays at its initial
  state, which reads `Location: Unknown` (or whatever the initial text is).
- Callers of `UI:Refresh` vary: some pcall-wrap it
  (`Core/Net/Discovery.lua:578`), others call directly (`Muber.lua:85,90`,
  `UI/MainFrame.lua:302,368`). The error surfaces once per refresh and the
  downstream updates are silently skipped, which is exactly the observed
  symptom: a stale `Unknown` while the real zone is known.

## Design (decided)

No independent code change. Two verification steps:

1. Fix item 1 (see `01-minimap-refresh-error.md`). The location label then
   updates on every refresh as designed.
2. Add a regression test proving the chain: after login in a known zone
   (harness fakes `GetZoneText`/`GetRealZoneText`), `UI:Refresh()` must
   leave the location label showing the zone name, not the initial text.
   This test fails before the item 1 fix (the error aborts the refresh) and
   passes after. It guards the cascade, not just the label.
3. Optional hardening (recommend YES): reorder `UI:Refresh()` so the
   minimap refresh happens after the frame-shown early return, or wrap it in
   pcall at the call site, so one widget's failure can never take down the
   whole panel again. Rate: hardening 7/10 (defense in depth), no-hardening
   4/10 (leaves the single-point-of-failure pattern in place).

## Test plan

- New test in `tests/ui_test.lua`: location label shows the fake zone after
  refresh (fails before item 1 fix, passes after).
- Existing UI tests must keep passing.

## Out of scope

- Zone-name localization or realm-suffix handling: not requested.
- Item 1's production fix itself (tracked there).

## Gates

`lua5.1 tools/check.lua` and `lua5.1 tests/run.lua` must both pass.