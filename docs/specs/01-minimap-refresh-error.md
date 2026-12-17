# Item 1: Minimap button runtime error (SetVertexColor)

Status: decided. Root cause confirmed against the Forever API index and the
 Forever client behavior observed in the v0.11.0-beta.4 playtest.

> **Superseded in part (v0.11.0-beta.5 playtest, item 16):** the `SetAlpha`
> dimming decided below is removed entirely; the minimap icon must always be
> 100% visible. The root-cause fix (never call `SetVertexColor` on a Button)
> stays valid; only the dimming behavior it enabled is gone. See
> `16-minimap-icon-always-visible.md`.

## Requirement

No runtime errors during play. The playtest logged:

```
UI/MinimapButton.lua:20: attempt to call a nil value (method 'SetVertexColor')
```

(line 18 has the same defect in the online branch).

## Root cause (confirmed)

1. `MinimapButton:Refresh()` (`UI/MinimapButton.lua:15-22`) calls
   `self.button:SetVertexColor(1, 1, 1, 1)` or `(0.4, 0.4, 0.4, 1)` to dim
   the button while offline.
2. On Forever, `SetVertexColor` belongs to `SimpleRegionAPI` only: it exists
   on regions and textures, not on `Button`. Verified against the Forever API
   index: `SetVertexColor` is listed under `SimpleRegionAPI`; `Button` has
   `GetNormalTexture()` (`SimpleButtonAPI`, returns `SimpleTexture`) and
   `SetAlpha` (`SimpleFrameAPI`).
3. Harness fidelity gap: `tests/harness.lua:157` defines
   `frameMeta:SetVertexColor` on the shared frame metatable, which every
   harness control inherits (Button, Frame, Texture, FontString alike). The
   real client's Button does not have the method, so tests passed while the
   game errored. This is the same class of gap as the no-op chat filter
   registry (item 2): the harness was more permissive than the client.
4. Cascade: `UI:Refresh()` (`UI/MainFrame.lua:113-119`) refreshes the minimap
   button before the frame-shown early return (line 120). The error aborts
   the rest of `UI:Refresh` on every call, so the status line, location
   label (item 7), mage rows (item 4), and request rows (item 5) stay in
   their initial state. Callers vary: some wrap the call in pcall
   (`Core/Net/Discovery.lua:578`), others call directly (`Muber.lua:85,90`,
   `UI/MainFrame.lua:302,368`), so the error surfaces once per refresh and
   the downstream updates are silently skipped.

## Design (decided)

### Production fix

Replace vertex-color dimming with `SetAlpha` on the button in
`UI/MinimapButton.lua:15-22`:

- online: `self.button:SetAlpha(1)`
- offline: `self.button:SetAlpha(0.4)`

Rationale:

- `SetAlpha` is `SimpleFrameAPI`: guaranteed on any frame on any client.
  No nil-guard chain is needed (hard rule 5 applies to optional modern
  APIs; this is core frame API).
- The alternative (`GetNormalTexture():SetVertexColor(...)`) also exists on
  Forever but requires a nil guard on `GetNormalTexture()` and a harness
  upgrade (the harness's `SetNormalTexture`/`SetNormalAtlas` currently store
  a plain string and return nothing; `tests/harness.lua:138-145`).
- Alpha dimming is the standard offline look for a minimap icon and is
  visually equivalent for an opaque atlas icon.
- Alpha mutation is not lockdown-sensitive (it is not a protected call), so
  the ungated refresh stays correct; update the comment at
  `UI/MinimapButton.lua:13-14` accordingly (it currently says "Vertex
  colouring").

### Harness fidelity fix

- Remove `frameMeta:SetVertexColor` (`tests/harness.lua:157`). This is what
  makes the regression test fail before the production fix: the pre-fix code
  calls a method the harness (now faithful) does not provide.
- Keep the client's truth available where it belongs: attach `SetVertexColor`
  only to Texture-kind controls in `NewControl` (`tests/harness.lua:218-238`),
  for example by setting a per-kind method when `kind == "Texture"`. The real
  client's Texture has `SetVertexColor` (`SimpleRegionAPI`); the Button does
  not.

### Test updates

- `tests/ui_test.lua` (around lines 119-122) asserts `button.vertexColor`;
  change to `button.alpha` (1 when `MuberDB.online`, 0.4 otherwise).
- New regression test in `tests/ui_test.lua`:
  1. Build a world, log a client in, ensure the minimap button exists (the
     harness already fakes the `Minimap` global; `tests/ui_test.lua:86`
     proves the button is created).
  2. Call `NS.MinimapButton:Refresh()` directly, not through a pcall-wrapped
     path, so any error propagates to the runner.
  3. Assert no error and `button.alpha` matches `MuberDB.online`.
  4. Before the production fix this fails with "attempt to call a nil value
     (method 'SetVertexColor')", satisfying the fails-before-fix rule.

## Out of scope

- The hardcoded `TOPRIGHT` anchor (`UI/MinimapButton.lua:31`): item 9.
- The em dashes in the tooltip strings (`UI/MinimapButton.lua:43-44`): item 6.

## Gates

`lua5.1 tools/check.lua` and `lua5.1 tests/run.lua` must both pass.
