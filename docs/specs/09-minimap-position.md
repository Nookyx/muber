# Item 9: Minimap button position and grouping

Status: decided. The user chose draggable + per-character saved position,
plus the optional type-guarded LibDBIcon grouping (9a + 9b).

## Requirements

9a. The minimap button position must be changeable by the user and saved.
    Today it is hardcoded `TOPRIGHT` (`UI/MinimapButton.lua:31`).
9b. Support grouping the Muber button with other addons' minimap buttons
    (LibDBIcon-style), optionally and with type guards. No hard dependency
    allowed (hard rule 3: dependency-free).

## Current behavior (grounded)

- `UI/MinimapButton.lua:31`: hardcoded anchor
  (`button:SetPoint("TOPRIGHT", "Minimap", "TOPRIGHT", ...)` or similar;
  verify exact line when implementing).
- `MuberDB` is `SavedVariablesPerCharacter`
  (`Muber.toc`), so a per-character position is the natural home. Note:
  minimap buttons are conventionally account-wide; per-character is what
  this addon's DB offers without a new SavedVariables entry. Adding a new
  SV table (e.g. `MuberCharDB`) is possible but expands scope; flag to the
  user if they want account-wide.
- `MuberDB` schema is at `schemaVersion = 11`
  (`Core/Constants.lua:80`); new fields go through `Core/Database.lua`
  defaults plus migration (`Database.Initialize`).
- No drag handling exists anywhere in the UI today.

## Design

### 9a: draggable, saved position (recommended shape)

- Make the button draggable: `RegisterForDrag("LeftButton")` plus
  `OnDragStart`/`OnDragStop` handlers that update the anchor from the
  cursor position relative to the minimap.
- Save the position in `MuberDB.minimap` (e.g.
  `{ point = "TOPRIGHT", x = -18, y = -18 }` or raw offset from minimap
  center). Defaults in `Core/Constants.lua` + migration in
  `Core/Database.lua`; bump `schemaVersion` to 12.
- Combat lockdown: `RegisterForDrag`, `SetPoint`, and frame creation are
  all lockdown-sensitive. The button is created at init (outside combat,
  like today). Dragging happens on user input, which is never in combat
  lockdown for the drag itself, but the refresh path must not re-anchor the
  button while locked. Follow the `Core/Net/Transport.lua` deferral pattern
  if any re-anchor could occur during lockdown (it should not: anchors are
  set once at init and on drag end).
- Reset command: `/muber minimap reset` (or similar) restores the default
  position; add to `Core/Commands.lua`.

### 9b: optional LibDBIcon-style grouping

- Type-guarded integration: at init, check
  `type(LibDBIcon) == "table" and type(LibDBIcon.Register) == "function"`
  (or the actual LibDBIcon-1.0 API surface: `LibDBIcon:CreateButton` /
  `LibDBIcon:Register`), and if present, hand the button data to it instead
  of creating our own frame.
- If absent (the normal case for Muber users), keep the current own-button
  path. Zero behavior change without the library.
- The exact API shape must be verified against the real LibDBIcon-1.0
  (web search or the user's installed copy) before implementing; do not
  code from memory.
- Rate against goals: 6/10 (useful for users who run LibDBIcon, but it is
  an optional path that Muber's own test harness cannot exercise; keep it
  small and guarded).

## Decision (user, this session)

9a + 9b together: draggable button with a per-character saved position in
`MuberDB.minimap` (schemaVersion 11 -> 12), a reset command, and optional
type-guarded LibDBIcon grouping (own-button path when the library is
absent). Left-button drag. Verify the exact LibDBIcon-1.0 API surface
before coding 9b; do not code it from memory.

## Test plan

- Harness: fake `RegisterForDrag`/`OnDragStart`/`OnDragStop` support and a
  minimap anchor model; simulate a drag and assert the saved position
  round-trips through `Database.Initialize`.
- Tests: default position on first run; saved position restored on second
  run; reset command restores default; migration from schemaVersion 11 (no
  `minimap` field) does not error.
- 9b: a fake `LibDBIcon` global in the harness proving the guard takes the
  library path when present and the own-button path when absent.

## Out of scope

- Minimaps other than the default minimap (TomTom/Bongo style): not
  requested.
- Item 1's alpha fix (tracked there); the drag work touches the same file.

## Gates

`lua5.1 tools/check.lua` and `lua5.1 tests/run.lua` must both pass.