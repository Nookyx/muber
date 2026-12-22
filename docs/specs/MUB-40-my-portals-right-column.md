# MUB-40: My Portals right column for price, food and water

Filed 2026-12-22. Status: **open** - design pending the user's approval (the
move itself arrived as "consider moving ..."). MUB-39 (copy rename), MUB-41
(smaller gold boxes) and MUB-42 (note row) interact with this layout; they are
implemented in the same pass, so the geometry below already assumes their
outcomes.

## Requirement

From the 2026-12-22 playtest feedback on the My Portals tab:

1. Tighten the gaps between the food/water icon + label and the check + gold
   input.
2. Consider moving the default price and refreshments sections to the right of
   the portals, behind a vertical divider.

## Current state (grounded, `UI/MainFrame.lua`)

The tab is one 808px-wide column; the content bottom is -524
(`:1157`, `:1422`). `LIST_WIDTH = 808` (`:36`), portal rows use
`PORTAL_ROW_PITCH, PORTAL_ROW_HEIGHT = 34, 32` (`:50`), request rows use
`REQUEST_ROW_PITCH = 28` (`:52`).

- status label -6 (`:1191`); Start offering button -26..-50 (`:1192`).
- three portal rows -54..-154 (`:1207`, pitch 34). Row content ends at holder
  x=502 (lastLabel 392 + 110, `:1276`) = content x=514.
- freeCheck -160..-184 (`:1300`), label anchored to the check's RIGHT edge
  (`:1307-1309`) - the centering pattern MUB-42 reuses.
- Default price: coin (12,-185) 14px (`:1322`), label (32,-186) (`:1326`),
  edit (12,-206) w52 (`:1327`), g (68,-208) (`:1333`), "Set default" button
  (92,-207) (`:1340`, removed by MUB-43).
- "Refreshments" label (12,-238) (`:1360`, renamed "Muber Eats" by MUB-39).
- food row -260..-286: icon (14,-263) 18px (`:1362`), label (38,-266) w50
  (`:1366`), check (244,-260) (`:1367`), edit (278,-262) w52 (`:1374`), g
  (334,-264) (`:1380`).
- drink row -290..-316: icon (14,-293), label (38,-296), check (244,-290),
  edit (278,-292), g (334,-294) - same offsets, renamed "Water" by MUB-39.
- note row -322..-346: label (12,-324) w80 (`:1409`), edit (96,-322) w320
  (`:1410`); moves up and is recomposed by MUB-42.
- Requests: separator (12,-354) w808 (`:1423`), title (12,-360) (`:1428`),
  five rows -382..-516 (`:1430`, pitch 28).

The gap problem: the food/drink label (x=38, w50, ends x=88) sits 156px to the
left of the check (x=244). The rows span the full 808px but the offer controls
cluster at x=244..346, leaving a dead middle band.

## Design (recommended; the user's own direction)

Split the service area into two columns behind a vertical hairline divider.

- **Divider**: 1px vertical hairline at x=520, y=-54..-208, colour
  `(1,1,1,0.25)` - the same treatment as the Requests separator (`:1426`). The
  top aligns with the first portal row; the bottom sits 8px below the water
  row.
- **Left column (x=12..514)**: status, Start offering, portal rows, freeCheck,
  driver note row (moved up), then Requests.
- **Right column (x=532..~690)**: default price, "Muber Eats", food row, water
  row.

Right-column geometry (keeps the `<coin/label>` over `<box/g>` and
`<icon> <name> <check> <box> <g>` compositions, gaps tightened; box width 40
comes from MUB-41):

| element | position | size |
| --- | --- | --- |
| default-price coin | (532,-54) | 14px |
| "Default price" label | (552,-56) | w90 |
| defaultPriceEdit | (532,-78) | w40 h24 |
| default-price g | (576,-80) | w12 |
| "Muber Eats" label | (532,-126) | w120 |
| food icon | (532,-151) | 18px |
| food label | (556,-154) | w44 |
| offerFoodCheck | (604,-148) | 24px |
| foodEdit | (634,-150) | w40 h24 |
| food g | (678,-152) | w12 |
| water icon | (532,-179) | 18px |
| water label | (556,-182) | w44 |
| offerWaterCheck | (604,-176) | 24px |
| waterEdit | (634,-178) | w40 h24 |
| water g | (678,-180) | w12 |

The food/water labels narrow from w50 to w44 so they end at x=600, leaving an
8px gap to the check at x=604 (the old 156px gap is gone). The food row ends at
-172/-174; the water row top -176 keeps a 2-4px row gap (pitch 28, matching the
request pitch).

Left column after the move:

- freeCheck stays -160..-184.
- Driver note row moves up under freeCheck: noteEdit top -188. Its final x and
  icon are set by MUB-42 (this ticket only relocates the row).
- Requests moves up: separator (12,-220), title (12,-226), rows from -248 with
  pitch 28 (five rows end at -382).

**Trade-off to flag to the user:** the bottom band -382..-524 (~142px) becomes
empty. A compact top-down read beats a hole in the middle of the column, but if
it reads wrong in playtest it can be rebalanced (push Requests back down, or
widen the row pitch).

### Alternatives considered

- **A. Keep one column, only tighten gaps (no divider).** Rate 6/10. Fixes the
  gap complaint but ignores the user's divider idea; the offer controls still
  float in an 808px row.
- **B. Right column + divider (recommended).** Rate 9/10. The user's own
  proposal; tightens the gaps and groups the offer controls. Cost: the empty
  bottom band above.
- **C. Right column but leave Requests at the bottom.** Rate 5/10. Opens a
  larger hole (-212..-354) in the middle of the left column.

## Test plan

- Rewrite the MUB-37 geometry test (`tests/ui_test.lua` ~`:1237`): pin the
  right-column positions above and the tightened gaps; keep the icon texture
  pins (~`:1262`) and the offer/Find collision test (~`:1194`) untouched.
- New: divider exists at x=520, spans -54..-208, colour `(1,1,1,0.25)`.
- New: note row relocated (noteEdit top -188); Requests separator -220, rows
  from -248.
- Update the MUB-20 geometry test (~`:1027`) for the moved Default price row.
- MUB-34 behaviour tests stay position-free; only string pins change (MUB-39).

## Gates

`lua5.1 tools/check.lua` and `lua5.1 tests/run.lua` both green. No release
unless the user asks.