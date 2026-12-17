# 17 - Minimap icon invisible in the user's minimap-button manager

Status: decided (root cause confirmed against the manager's source; fix is
to name Muber's own minimap button frame).

## Playtest report (beta.5)

> "the minimap icon is not visible at all in my minimapbuttonbutton addon.
> All other minimap icons from other addons are."

## Manager addon identity (resolved this round)

The user's "minimapbuttonbutton addon" is **MinimapButtonButton** (MBB), a
popular minimap-button manager. Its source was read for research (research
only; no code or identifiers copied, per hard rule 8's spirit and the
independence rule for Muber vs Wuber-style integrations).

Root cause, confirmed against MBB's source:

- MBB collects minimap buttons into its list with an `isMinimapButton`
  predicate that requires `frame:GetName()` to be **non-nil** (unnamed frames
  are skipped), plus additional shape checks.
- Muber's own-button path creates its frame **unnamed**:
  `CreateFrame("Button", nil, Minimap)` (`UI/MinimapButton.lua:148`).
  A nil `GetName()` means MBB never lists it - exactly "not visible at all",
  while every addon that names its button (or registers through LibDBIcon,
  whose buttons are named `LibDBIcon10_<Addon>`) shows up.
- The LibDBIcon path was already covered: MBB collects buttons whose name
  matches `^LibDBIcon10_`. Muber registers with LibDBIcon when the library is
  present (`UI/MinimapButton.lua:129-146`), so that path lists correctly.
- The other candidate causes from the beta.5 spec are ruled out: the icon
  texture path is vanilla-era art that resolves in the synced file index, and
  the button renders on the minimap itself (the user saw it outside the
  manager in earlier playtests).

## Fix (decided)

Name the own-button frame so MBB's name-based collection can see it:

```lua
local button = CreateFrame("Button", "MuberMinimapButton", Minimap)
```

- The name is a plain string argument to `CreateFrame`; it does not create a
  Lua global, so `tools/check.lua`'s global-write scan is unaffected. The
  harness passes the name through to `NewControl` (`tests/harness.lua:510`),
  so the test can assert `GetName()`.
- The LibDBIcon path is untouched: when the library is installed the library
  creates its own named button and Muber's frame is never built.

## Test plan

- New test in `tests/ui_test.lua` (after the existing minimap tests): build a
  world without LibStub, settle, and assert
  `Muber.UI.MinimapButton.button:GetName() == "MuberMinimapButton"`.
- The test fails before the fix (the frame is unnamed) and passes after.

## History

The beta.5/beta.6 phase-1 diagnostics (minimap status in `/muber debug`,
recorded registration errors) were planned but are **not needed**: the root
cause is confirmed at source level without in-game data. They are dropped.

## Gates

`lua5.1 tools/check.lua` and `lua5.1 tests/run.lua` must both pass.