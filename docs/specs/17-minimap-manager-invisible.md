# 17 - Minimap icon invisible in the user's minimap-button manager

Status: blocked (waiting on the manager addon's identity; diagnostics fix
can land regardless).

## Playtest report (beta.5)

> "the minimap icon is not visible at all in my minimapbuttonbutton addon.
> All other minimap icons from other addons are."

The manager addon's real name is unknown (the user wrote "minimapbuttonbutton
addon"); it must be identified before a targeted fix.

## Mechanism grounded in the code

- `MinimapButton:Ensure()` (`UI/MinimapButton.lua:123-150`) tries
  LibDBIcon-1.0 first: `LibStub("LibDBIcon-1.0", true)` inside pcall, then
  `lib.Register(lib, NS.Name, {icon, OnClick, OnEnter, OnLeave}, MuberDB.minimap)`
  inside pcall.
- **Every failure is silent**: no LibStub, no library, a library without
  `Register`, or a throwing `Register` all fall through to the own-button
  path (`UI/MinimapButton.lua:152-203`) with no log and no recorded state.
- The own-button path creates a plain frame parented to `Minimap`. A manager
  addon that lists icons via LibDBIcon/LDB would not show it at all - which
  matches "not visible at all" (as opposed to spec 15's "half hidden").
- The icon handed to LibDBIcon is a texture path
  (`ConstantsMod.MinimapButtonIcon = "Interface\\Icons\\inv_12_mage_portal"`),
  applied by the library with `SetTexture`. The path resolves in the synced
  file index (FileDataID 7294992); a Forever-specific in-game check is still
  advisable (`/run print(GetTextureInfo("Interface\\Icons\\inv_12_mage_portal"))`).
- Diagnostics gap: `/muber debug` (`Core/Net/Diagnostics.lua:124-163`) has
  network sections only - no minimap status at all. A playtest cannot tell
  which path was taken or why registration failed.

## Candidate causes (in order of likelihood)

1. **LibDBIcon registration failed or the library is absent** - Muber fell
   back to the own button, which the manager does not list. Most likely if
   the manager is LibDBIcon-based but something in `Register` threw (e.g. the
   db table shape, or a library version that expects different options).
2. **The manager does not use LibDBIcon** - it lists LDB objects or its own
   registry; Muber's integration surface does not reach it. Needs the
   manager's identity to answer.
3. **Icon texture missing on Forever** - the button exists but renders blank.
   Less likely (the icon is vanilla-era art) but cheap to rule out in-game.

## Fix plan

### Phase 1 (unblocked, do first): diagnostics

- Add a minimap status section to `/muber debug`: which path was taken
  (library vs own button), the library minor version if present, and the
  registration error string when `Register` threw.
- Record the LibDBIcon registration outcome on the module (e.g.
  `MinimapButton.libraryError`) instead of swallowing it silently; print it
  once via `UtilMod.Print` on failure so a playtest surfaces it without
  `/muber debug`.
- Test: harness fake `LibStub` whose `Register` throws - assert the error is
  recorded and the own-button path still works (no regression of the
  fallback).

### Phase 2 (blocked): targeted fix

- With the manager addon's name (and whether it embeds LibDBIcon), decide:
  keep LibDBIcon (fix the registration), or add the manager's own
  integration surface behind a type guard (hard rule 3: optional, guarded).
- Verify the icon texture in-game on Forever before concluding.

## Open questions for the user

1. What is the exact name of the minimap-button manager addon? (And does it
   advertise LibDBIcon-1.0 support?)
2. Does the icon appear on the minimap itself (outside the manager), or is
   it invisible everywhere? This separates cause 1/2 from cause 3.
3. Phase 1 diagnostics: approve landing it in the beta.6 round?

## Gates

`lua5.1 tools/check.lua` and `lua5.1 tests/run.lua` must both pass.