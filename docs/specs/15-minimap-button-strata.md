# 15 - Minimap button strata too low (half hidden behind the minimap)

Status: open (decision point: recipe; interacts with spec 17).

## Playtest report (beta.5)

> "the frame strata is also too low for the minimap button. The icon can be
> seen and is movable, but half the icon is hidden 'behind' the actual minimap
> circle."

## Mechanism grounded in the code

- The own-button fallback path creates the button at
  `UI/MinimapButton.lua:152`, parented to `Minimap`, with no strata or level
  set (verified: no `SetFrameStrata`/`SetFrameLevel` anywhere in the addon).
- `MinimapCluster` is `frameStrata="LOW"`
  (`Blizzard_Minimap/Mainline/Minimap.xml:3`). `MinimapBackdrop` - the
  compass-ring art that draws the visible minimap circle - is a child frame of
  the cluster (`Minimap.xml:101`), drawn above the `Minimap` frame itself.
- A button parented to `Minimap` at default level therefore renders *below*
  `MinimapBackdrop`: the icon shows, but the ring covers part of it. This
  matches the report exactly.

## Facts

- `SetFrameStrata`, `SetFixedFrameStrata`, `SetFrameLevel`,
  `SetFixedFrameLevel` all exist on Forever (API search).
- The widely-used LibDBIcon recipe lifts its buttons out of the LOW cluster:
  `SetFrameStrata("MEDIUM")` + `SetFrameLevel(8)` (verified from the library
  source). Setting MEDIUM escapes the cluster's LOW strata entirely, so the
  button renders above `MinimapBackdrop` regardless of cluster-internal
  levels.
- The harness stubs `SetFrameStrata`/`SetFrameLevel` (records
  `frame.strata`/`frame.level`, `tests/harness.lua:80-81`) but does **not**
  stub `SetFixedFrameStrata`/`SetFixedFrameLevel`. If the fix uses the
  `SetFixed*` variants, the harness needs stubs or the calls need type-check
  guards (hard rule 5).

## Options

- **(A) LibDBIcon recipe on the own-button path**: `SetFrameStrata("MEDIUM")`
  + `SetFrameLevel(8)`. Proven in the wild, escapes the LOW cluster.
  Recommended.
- **(B) Stay in-cluster, raise level above `MinimapBackdrop`**: keeps the
  button inside the LOW cluster but needs knowledge of the backdrop's level,
  which Blizzard can change; fragile.
- **(C) Same strata as the main frame (HIGH)**: consistent with spec 14 but
  departs from the minimap-button convention every other addon follows; a
  manager addon (spec 17) may reposition/reparent anyway.

Recommendation: **(A)** for the own-button path. If LibDBIcon is present
(spec 17), the library's own recipe governs and Muber should not fight it.

## Open questions for the user

1. Recipe choice: A (recommended), B, or C?
2. Should the own-button path also adopt `SetFixedFrameStrata(true)` /
   `SetFixedFrameLevel(true)` (hardening against manager addons re-setting
   strata)? If yes, add harness stubs for them.

## Test plan

- Failing test first: assert the own-button's `strata == "MEDIUM"` and
  `level == 8` after `Initialize`; fails before the fix (neither is set).