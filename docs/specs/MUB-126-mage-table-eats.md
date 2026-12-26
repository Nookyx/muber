# MUB-126: Food/Water icons and prices in the available mages table

Status: beta.4 confirmed the clipping fix; zone/note re-balance implemented, unreleased. Filed 2026-12-26 from beta.2 playtest feedback. Distinct
from MUB-125 (the selected driver's request box): this targets the
driver list rows.

## Requirement

In the Find tab's driver list ("available mages" table), each row shows
one icon plus price per offered portal in the Portals column. A driver
who offers Food and/or Water should show those too, in the same column:
food icon plus price, water icon plus price, in the same icon-plus-price
cell shape as a portal cell.

## Current behavior (grounded)

- `UI/FindTab.lua` `CreateMageRow` builds `row.cells` with
  `PORTAL_MAX` (3) slots at `PORTAL_COL_X` (366) and `CELL_PITCH` (62);
  RefreshFind fills slots in `Constants.Portals` order, own faction only.
- The Note column starts at `NOTE_COL_X` 566, width 430, rating at 1006,
  favorite at 1164. There is no room for two more 62px cells before the
  note column.
- Listings already carry `food` / `water` (nil when not offered, the
  price string otherwise, `"0"` = free); `Util.MuberEatsIsFree` and the
  request box already render them with the same gold / FREE treatment.
- MUB-36 pins a 48-char wire-max note rendering in full in the list.

## Design

- Cell system grows from 3 to 5 slots (`CELL_MAX = 5`): offered portals
  first (existing order), then Food, then Water, packed in offer order
  like the request box. A cell with no offer hides (icon, hover, price).
- Food/Water cells use the same 20px icon, 62px pitch and price text
  (gold `FormatGold` or soft-green `FREE` when free) as portal cells.
  Hover tooltip names "Food" / "Water". The hover button (see the
  MUB-125 row-click work) selects the driver, same as portal cells.
- The Note column moves right to `NOTE_COL_X` 690 (slot 5 icon at 614,
  its price to ~676) and keeps width 430, so the 48-char wire-max note
  still renders in full (MUB-36 unchanged). The Rating column moves to
  `RATING_COL_X` 1128 and the Favorite toggle to `FAV_COL_X` 1196, and
  the unrated placeholder shortens from "(no rating)" to "No rating" so
  the rating text clears the favorite toggle. No truncation anywhere;
  the fit comes from tightening the rating and favorite columns, not
  the note column.
- Column header stays "Portals" (the column still leads with portals);
  no new header. `Layout.FindNoteColX` / `FindNoteColWidth` change in
  `Core/Layout.lua`.

Beta.3 feedback round (2026-12-26): the rating text clipped against
the favorite toggle (48px between star and toggle) and the Favorite
header ran past the content edge. The columns reclaim 10px from the
left: `FindPortalColX` 366 to 356, note 690 to 680 (width 430 to 408),
rating icon 1128 to 1088, favorite toggle 1196 to 1180 (header width
60 ends on the content edge), and the note text no longer wraps.

## Test plan

- Failing first: a listing offering two portals, food and water renders
  five cells in portal-then-food-then-water order with gold prices and
  FREE for a `"0"` offer; a listing offering only water packs water into
  slot 1 (no portals offered) / into the first free slot after portals;
  a listing offering neither shows no eats cells.
- Layout test: fifth cell x = 366 + 4*62; note x = 690, width 300;
  note truncates at 32 chars.
- Both gates green after the change; in-game proof on the next beta:
  seed a driver offering everything and check the row.

Beta.4 feedback round (2026-12-26): the Zone column needs a
32-char name ("Stranglethorn Vale" barely fit 118px) and the note
column tightens. Zone width 118 to 210, portal cells 458, note
776/312: the fifth cell's widest FREE price still clears the note.

Beta.7 feedback round (2026-12-26): the note lives in the table's
Note column (the under-list note line was removed in MUB-36); the
Zone column (210px) reads too wide and the icon-to-price gap is
tight. Zone 210 to 200, portal cells 458 to 448, note 776/322,
cell price gap 4 to 2px; proof pending on the next beta.
