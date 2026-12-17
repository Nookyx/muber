# 18 - "Your Portal Services" layout leaves holes for the other faction

Status: open (decision points: layout approach and whether the price section
moves up; see below).

## Playtest report (beta.5)

> "layout of 'Your portal services' is a bit off. It looks like a 2 column
> layout. On the first row, there is nothing in the first (left) column,
> right is (not learned) Orgrimmar, second column is both (not learned)
> undercity and thunderbluff."

(Horde player: the visible buttons are Orgrimmar alone on one row with a hole
beside it, then Undercity + Thunder Bluff on the next row, with a fully empty
grid row above.)

## Mechanism grounded in the code

- Six buttons are created at frame build for all six portals in
  `ConstantsMod.Portals` order (SW, IF, DN, ORG, UC, TB), at six fixed
  2-column x 3-row slots (`UI/MainFrame.lua:362-379`):
  row 1 y=-170, row 2 y=-202, row 3 y=-234; columns x=445 / x=647.
- Slot index = global portal index. `UI:Refresh`'s faction loop
  (`UI/MainFrame.lua:223-244`) `Hide()`s the other faction's buttons in
  place, leaving holes: for a Horde player, slots 1-3 (SW/IF/DN) are hidden
  and ORG/UC/TB sit in slots 4-6 - row 1 fully empty, ORG alone on row 2
  right, UC/TB on row 3. Exactly the reported jagged layout.
- The price section below the grid is anchored to fixed offsets
  (`UI/MainFrame.lua:381-388`: label -272, edit -288, buttons -290/-322),
  so it assumes the full 3-row grid.
- Every faction has exactly three portals, so a compacted own-faction grid is
  always 2 columns x 2 rows (two on row 1, one bottom-left). The layout is
  deterministic per faction; no dynamic sizing is required.

## Existing tests affected

- `tests/ui_test.lua:44-75` "portal buttons carry city icons and disable
  unlearned portals" - iterates all six buttons and asserts per-faction
  shown/hidden; must be updated to the chosen approach.
- `tests/ui_test.lua:77-90` (highlight font) - iterates `portalButtons`;
  survives either approach.

## Options

- **(A) Create only own-faction buttons, compacted (recommended)**: at frame
  build, create three buttons for the player's faction in compact slots
  (445,-170), (647,-170), (445,-202); the Refresh faction loop loses its
  other-faction branch (or keeps a defensive hide). Pro: no dead frames, no
  `Hide()` calls for other-faction buttons at all (slightly less
  lockdown-exposed), cleanest result. Con: bigger refactor of the button
  pool (indexed by global portal id today) and of the test above.
- **(B) Create all six, compact own-faction into slots 1-3 at build**: only
  the position assignment changes; other-faction buttons stay hidden at
  their old slots. Pro: smallest diff, Refresh untouched. Con: three dead
  hidden frames; the hidden-elsewhere slots are invisible anyway.
- **(C) Re-anchor on every Refresh**: most flexible, but faction never
  changes within a login and the layout is deterministic; unnecessary
  complexity and extra protected calls. Not recommended.

Both A and B produce the identical visual result. The difference is only how
many button frames exist.

### Second decision: the vacated grid row

With three buttons the grid ends at y=-230 (row 2 bottom). Options:

- **Move the price section up 32px** (label -240, edit -256, Set default
  -258, Free/Paid -290), closing the gap; everything below (separator,
  Requests title, rows) shifts up too, or stays and keeps the slack at the
  frame bottom.
- **Leave the offsets as-is**: a ~42px gap between the grid and "Default
  price". Simpler diff, slightly airier right column.

Recommendation: move the price section up (the user is already reporting the
layout as "off"; a dangling gap invites the next report). The frame is 600px
tall with slack at the bottom, so no resize is needed.

## Open questions for the user

1. Layout approach: A (recommended), B, or C?
2. Price section: move up 32px (recommended) or leave the gap?

## Test plan

- Failing test first (Horde client via `world:addClient("H", { faction =
  "Horde" })`, harness-supported): the portal grid shows exactly three
  buttons, all own-faction, in compacted slots with no hole - e.g. assert
  `#ui.portalButtons == 3` and the visible buttons' recorded positions
  (the harness records anchors; if it does not record SetPoint offsets, add
  that recording to `tests/harness.lua` as part of this spec).
- Update `tests/ui_test.lua:44-75` for the chosen approach: own-faction
  buttons visible and functional, no other-faction buttons created (A) or
  hidden (B).
- Alliance client keeps the existing look (three Alliance portals compacted).

## Gates

`lua5.1 tools/check.lua` and `lua5.1 tests/run.lua` must both pass.