# MUB-40: My Portals two-column upper zone, full-width Requests, Reset removal

Filed 2026-12-22. Status: **implemented (amended 2026-12-22, see the
amendment section at the bottom), awaiting user confirmation** - the
design below was shaped with the user over the 2026-12-22 exchange (their
amendment of the first right-column sketch) and they gave the go-ahead the
same day. The beta.5 playtest read clean and the user filed a same-day
amendment, folded here per their instruction not to file new tickets. MUB-41 (smaller gold boxes) and MUB-42 (note row) land in the same
pass, so the geometry below already assumes their outcomes; the per-portal
Reset button removal and the last-price ("last: Xg") removal (the user's
additions, deliberately not filed as their own tickets - MUB-12 withdrawn)
ride here too.

## Requirement (evolved 2026-12-22)

1. Original ask: move the default price and refreshments right of the portals
   behind a vertical divider; tighten the icon/label/check/box gaps.
2. User amendment after seeing the first right-column sketch: the right column
   exists only beside the portal rows; the vertical divider stops before the
   free/default line; the free-portals check and the default price share one
   line (per `drafts/MUB-7-draft-A-my-portals.svg`); the note row takes the
   whole width; Requests moves below a full-width separator and takes as many
   rows as fit the space; overflow shows a "+N more" line (the user's pick over
   count-only).
3. User addition: remove the per-portal Reset buttons - they take space the row
   does not need.

The user rejected the first design's empty bottom band (-382..-524); the
Requests band now fills down to the content bottom.

## Current state (grounded, `UI/MainFrame.lua`)

The tab is one 808px-wide column; the content bottom is -524 (`:1157`,
`:1422`). `LIST_WIDTH = 808` (`:36`), portal rows use
`PORTAL_ROW_PITCH, PORTAL_ROW_HEIGHT = 34, 32` (`:50`), request rows use
`REQUEST_ROW_PITCH = 28` (`:52`).

- status label -6 (`:1191`); Start offering button -26..-50 (`:1192`).
- three portal rows -54..-154 (`:1207`, pitch 34). Row content ends at holder
  x=502 (lastLabel 392 + 110, `:1276`) = content x=514.
- freeCheck -160..-184 (`:1300`), label anchored to the check's RIGHT edge
  (`:1307-1309`) - the centering pattern MUB-42 reuses.
- Default price, stacked today: coin (12,-185) 14px (`:1322`), label (32,-186)
  (`:1326`), edit (12,-206) w52 (`:1327`), g (68,-208) (`:1333`).
- "Muber Eats" label (12,-238) (`:1360`, renamed by MUB-39).
- food row -260..-286: icon (14,-263) 18px (`:1362`), label (38,-266) w50
  (`:1366`), check (244,-260) (`:1367`), edit (278,-262) w52 (`:1374`), g
  (334,-264) (`:1380`).
- water row -290..-316: same offsets, renamed "Water" by MUB-39.
- note row -322..-346: label (12,-324) w80 (`:1397`), edit (96,-322) w320
  (`:1398`); recomposed by MUB-42.
- Requests: separator (12,-354) w808 (`:1423`), title (12,-360) (`:1416`),
  five rows -382..-516 (`:1417-1418`, pitch 28), pool from
  `Constants.MaxVisibleRequests = 5` (`Core/Constants.lua:21`).

## Design (revised 2026-12-22, agreed with the user)

```
  y     x=12                                      x=502 x=520  x=534                 x=808
  -6  | Status: offering 3 portals               |      |                          |
 -26  | [ Start offering ]                       |      | Muber Eats               |
 -54  | (i) Stormwind   [ ][ 25 ] g             |  :   | (i) Food    [ ][ 5 ] g   |
 -88  | (i) Ironforge   [ ][ 25 ] g             |  :   | (i) Water   [ ][ 2 ] g   |
-122  | (i) Orgrimmar   [ ][ 25 ] g             |  :   |                          |
      |       (divider ends ~-140)              |      |                          |
-160  | [ ] Free portals (all prices 0)         |      | (coin) Default price [ 1 ] g
-188  | (n) Driver note [________________full width_______________] |
-220  | ----------------------------------------------------------------- |
-226  | Requests (3)                                                    |
-248  | Grumsh   to Undercity   5g                  [Accept]  [Decline] |
 ...  | ... up to 10 rows fill the band ...                            |
-500  | +2 more    (only when more pending than rows)                  |
-524  +--------------------------------------------------------------- +
```

- **Divider**: 1px vertical hairline at x=520, y=-54..-140, colour
  `(1,1,1,0.25)` - the Requests separator's treatment. It ends above the
  free/default line (-160), so that line and the note line below are one
  continuous full-width band with no divider between them.
- **Upper left column (x=12..~502)**: status (-6), Start offering (-26..-50),
  three portal rows (-54..-154, pitch 34), freeCheck (-160).
- **Upper right column (x=534..)**: "Muber Eats" label, food row top -54,
  water row top -88 (pitch 34, aligned with the first two portal rows). The
  tightened gaps: label w44 ends x=602, check x=606 (4px gutter), edit x=636,
  g x=680 - the old 156px dead band is gone.

| element | position | size |
| --- | --- | --- |
| "Muber Eats" label | (534,-28) | w120 |
| food icon | (534,-57) | 18px |
| food label | (558,-60) | w44 |
| offerFoodCheck | (606,-54) | 24px |
| foodEdit | (636,-56) | w40 h24 |
| food g | (680,-58) | w12 |
| water icon | (534,-91) | 18px |
| water label | (558,-94) | w44 |
| offerWaterCheck | (606,-88) | 24px |
| waterEdit | (636,-90) | w40 h24 |
| water g | (680,-92) | w12 |

- **Free/default line (-160, one band, no divider)**: freeCheck (12,-160) with
  its label anchored to the check's RIGHT edge (unchanged); the default price
  block sits at x=534 on the same line, ONE line - coin + label + box + "g",
  no label-above-box stacking:

| element | position | size |
| --- | --- | --- |
| default-price coin | (534,-163) | 14px |
| "Default price" label | (554,-165) | w90 |
| defaultPriceEdit | (648,-162) | w40 h24 |
| default-price g | (692,-165) | w12 |

  No text shortening is needed: "Free portals (all prices 0)" ends around
  x=262 and the price block starts at x=534.
- **Note row (-188, full width)**: per MUB-42 - icon (12,-191) 18px
  `inv_misc_note_04`, label anchored RIGHT -> noteEdit LEFT (-4,0), noteEdit
  (118,-188) stretched to w678 (ends x=796).
- **Requests (full width below a full-width separator)**: separator (12,-220)
  w808 (today's element, moved); title (12,-226); rows from -248 with pitch 28.
  `Constants.MaxVisibleRequests` 5 -> 10: row tops -248..-500, the last row
  ends at the -524 content bottom, no empty band.
- **Overflow**: when pending exceeds the 10 visible slots, slot 10 becomes a
  "+N more" line (N = pending - 9; 12 pending -> 9 rows + "+3 more"). The title
  keeps the true count.

### Reset button and last-price removal (folded in, not separate tickets)

- The `resetButton` widget (`:1260-1262`) goes; the priceEdit tooltip becomes
  "Leave empty to use the default price." (`:1246`).
- The capability stays: emptying the price box calls
  `ServicesMod.ResetPrice` (`:1248-1251`), and the service is untouched. The
  empty-box path now also resyncs the box to the effective price itself (the
  refresh's typing guard still sees the pre-commit text there and would not).
- The "last: Xg" affordance is removed entirely, by the user's decision
  (MUB-12 withdrawn): the `lastLabel`/`lastLabelButton` widgets, the
  lastPrices write in `Services.SetPrice`, the `Services.LastPrice`
  accessor, the `MuberDB.lastPrices` default and sanitize pass. The user's
  model: the box prefills the effective price (custom-or-default), typing
  saves it, clearing restores the default - no second memory, no button.
- With MUB-41's w40 box the row reflows: priceEdit (266,-4) w40, g (310,-6),
  "default" (324,-6) w50. The row ends at the "default" label.

### Decisions from the exchange (2026-12-22)

- Overflow: "+N more" line chosen over count-only (the user's pick).
- Default price placement: the user's sketch put it top-right beside Start
  offering, their text put it on the free-check line; resolved as the
  full-width band's one line (text-faithful), aligned at x=534 under the
  Muber Eats column as sketched.
- Muber Eats beside the portal rows (the user's "D" variant), with the divider
  pulled up so the free/default and note lines run undivided.

## Test plan

- Rewrite the MUB-37 geometry test (`tests/ui_test.lua` ~`:1237`): pin the
  right-column positions and tightened gaps above; keep the icon texture pins
  and the offer/Find collision test untouched.
- New: divider at x=520 spanning -54..-140; freeCheck and the default-price
  block share the -160 band; note row full width (noteEdit w678) with the
  MUB-42 anchor; gold boxes w40 at all four call sites (MUB-41); request rows
  pinned at 10 with the -248 start.
- New behaviour test: 12 pending requests render 9 rows + a "+3 more" line;
  10 pending render 10 rows and no overflow line.
- Reset removal: the Reset button is absent in both price states and the
  tooltip reads "Leave empty to use the default price."; emptying the box
  still resets (the existing path, re-pinned). The ResetPrice service test
  (`:1432`) stays - the function survives. The MUB-12 tests (service and UI)
  are removed with the withdrawn feature.
- Update the MUB-20 geometry test (~`:1027`) for the one-line Default price.
- MUB-34 behaviour tests stay position-free; only string pins change (MUB-39).

## Gates

`lua5.1 tools/check.lua` and `lua5.1 tests/run.lua` both green. No release
unless the user asks.
## Amendment (2026-12-22, beta.5 review feedback, same ticket)

The beta.5 build read clean in game ("as far as I can test"), and the user
filed two comments the same day, folded into this ticket on their
instruction ("do not file new issues, update the existing ones"):

1. The free-portals check and the default price move entirely into the
   LEFT column, with the default price FIRST: `<coin> Default price <box> g`
   then `<check> Free portals (all prices 0)`, all x<520. The right column
   holds only the Muber Eats label and its Food and Water rows.
2. The "empty means free" transparency problem is not only about free
   portals but "more importantly about free food/water (muber eats)": make
   the free behavior very clear to the user.

### Design (implemented 2026-12-22, unattended)

- Geometry: the -160 line rebuilds left-first - coin (14,-163) 14x14, label
  "Default price" (34,-165) w90, edit box (128,-162) w40, "g" (172,-165),
  then freeCheck (200,-160) 24x24 with its label anchored LEFT to the
  check's RIGHT edge +4,0 as before. Gaps mirror the old block (6/4/4) with
  a 16px group gap before the check; the label ends near x=468, clear of
  the divider at x=520. The divider itself is unchanged (-54..-140).
- The one rule, "0 means free", is stated in every relevant tooltip: the
  food/water offer checks ("0 means free. Checking with an empty box sets
  the price to 0."), the food/water price boxes ("0 means free."), the
  free-portals check (what unchecking restores), and the default-price box.
- Free visibility on the Eats rows: per-row green `FREE` labels
  (`foodFreeLabel`/`waterFreeLabel`, `|cff78c778FREE|r`, at the "g"
  position (680,-58)/(680,-92) w50) built hidden. A row shows FREE while
  its offer is checked AND its stored price reads free to the rider
  (`MuberEatsIsFree`: `tonumber(price)` nil or <= 0, covering "" and "0."),
  replacing the "g" suffix; typing a price returns the "g"; unchecking
  hides the marker. The condition mirrors the portal free mode's existing
  green FREE label, so the visual language is already in the UI.
- `MuberEatsPriceText` refactored to use `MuberEatsIsFree` as the single
  free rule (the rider-side "free" text and the marker condition agree by
  construction).
- No wire or behavior change beyond the marker: `MuberEatsWirePrice`
  already rides ""/"0" as "0", and `SetMuberEats` already normalizes a
  checked empty box to 0, so the marker only renders what the wire already
  carries.

### Tests (red-first)

The MUB-40 geometry test was rewritten for the new left-column order and
coordinates; the Eats behavior test pins the FREE-marker show/hide cycle
(check empty -> FREE, type price -> "g", uncheck -> hidden); the
right-column geometry test pins the two FREE labels at the "g" positions.
All three failed before the implementation and pass after.

### What stays from the original design

Everything else stands: the two-column upper zone, the divider, the
full-width note row, the full-width separator, the Requests band
(ten visible rows, "+N more" overflow), the Reset removal and the
last-price removal. The beta.5 confirmation covered those legs; only the
free/default line and the Eats free clarity were amended.
