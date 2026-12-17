# 16 - Minimap icon must always be 100% visible (remove alpha dimming)

Status: decided (supersedes the item-1 dimming decision).

## Playtest report (beta.5)

> "the minimap icon should always be 100% visible. Remove the 'not offering'
> alpha dimming."

(User decision recorded in the playtest round; this supersedes the
`SetAlpha` dimming decision in `01-minimap-refresh-error.md`.)

## Current behavior grounded in the code

- `MinimapButton:Refresh()` (`UI/MinimapButton.lua:44-51`) sets
  `self.button:SetAlpha(1)` while offering and `SetAlpha(0.4)` otherwise.
- Callers: `UI:SetMinimapButton` (`UI/MainFrame.lua:127`), `UI:Refresh`
  (`UI/MainFrame.lua:136-138`, pcall-wrapped as item-7 hardening), and
  `MinimapButton:Ensure` (`UI/MinimapButton.lua:201`).
- Tests that assert the dimming (must change with the fix):
  - `tests/ui_test.lua:324-336` "minimap button tracks the online state while
    the window is hidden" - asserts `alpha < 1` offline, `== 1` online.
  - `tests/ui_test.lua:338-357` "minimap Refresh runs without error and dims
    via alpha, not vertex color" - asserts 0.4 / 1.
- The item-7 hardening test (`tests/ui_test.lua:376-393`) monkey-patches
  `MinimapButton.Refresh` to error and asserts `UI:Refresh()` survives; it
  depends on the refresh call site existing in `UI:Refresh`.

## Design (decided)

- Remove the alpha dimming: `MinimapButton:Refresh()` no longer calls
  `SetAlpha`. The icon is always fully opaque; the online state stays
  communicated by the tooltip text (`ShowTooltip`, `UI/MinimapButton.lua:32-38`)
  and the frame's status line.
- Keep the `Refresh()` method and its call sites as a documented no-op hook:
  the `SetMinimapButton`/`Refresh` contract and the item-7 pcall hardening
  stay intact, and the hardening test keeps passing unchanged. (Alternative
  - deleting the method and all call sites - was rejected: it would also
  delete the item-7 hardening test's subject for a cosmetic change.)
- Update the comment at `UI/MinimapButton.lua:40-43` to state the icon is
  always fully visible per the beta.5 playtest.

## Test plan

- Rewrite `tests/ui_test.lua:324-336` as the regression test: the icon's
  alpha is never below 1 in either online state (assert
  `button.alpha == nil or button.alpha == 1` after refresh in both states).
  Before the fix this fails (offline alpha is 0.4), satisfying
  fails-before-fix.
- Update `tests/ui_test.lua:338-357`: direct `Refresh()` calls still run
  without error and no longer dim.
- The item-7 hardening test stays unchanged.

## Supersession note

`01-minimap-refresh-error.md` item-1 decided `SetAlpha` dimming as the
replacement for the broken `SetVertexColor` path. That root-cause fix stays
historically valid, but the dimming behavior itself is removed by this item:
the icon is always 100% visible. The README item table and that spec carry
the supersession note.

## Gates

`lua5.1 tools/check.lua` and `lua5.1 tests/run.lua` must both pass.