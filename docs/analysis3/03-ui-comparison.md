# 03 - UI: comparison

## Management summary

Both UI documents agree on what is good, on the
refresh-amplification problem, on row recycling, on
missing filter persistence and sort controls, and on
not redesigning all five tabs at once. They differ in
scope and sequencing, not in facts. Analysis1 is a
conservative engineering pass: coalesce refreshes,
move geometry into layout tokens, recycle rows only if
profiling still shows cost, then ergonomics, scaling
and accessibility - explicitly without changing tab
order or the recently playtested MUB-57/81/84/85
geometry. Analysis2 is a redesign pass: group Find by
"Here now" versus "Elsewhere", two-line driver cards,
search plus price filter, a sticky request bar, and
reordered My Portals, Settings sections, and a Stats
"today" view. Analysis2's diagnosis of the Find tab
(invisible sort, 340-pixel eye travel between row and
request box, no search) is real and analysis1 never
evaluated it. But analysis2's redesign built on today's
hand-positioned literals and per-packet rebuilds would
recreate exactly the geometry churn analysis1 measured
(MUB-36 took 12 commits across 4 beta rounds).
Sequencing resolves the tension: analysis1's U1 and U2
first (coalesce, then layout tokens), then analysis2's
Find redesign on pooled rows and token geometry, then
the rest. The maintainer has adopted the draft layout:
`docs/analysis2/img/02-proposed-find.png` (with the ASCII
sketch at `docs/analysis2/03-ui-improvement.md:85-111`)
is the acceptance target for the Find tab, not a mood
board. Every theme renders that layout; themes vary
color and alpha only. One factual correction: analysis1's
row numbers are right (pitch 30 pixels, height 26,
viewport 340 pixels showing 11 rows, note column 430
pixels); analysis2's "26 px rows" conflates height with
pitch.

## Agree (take from both)

- The palette and rules are good and should be kept:
  gold headers and selection, the 6-pixel
  header-to-first-row gap, hover highlight plus gold
  selection border on selectable rows, presence dots
  from Blizzard atlases, the tab strip spanning the
  content width, and the typing guard (`lastText`) that
  keeps My Portals price boxes from being clobbered by
  a refresh. Analysis2 additionally lists the name-opens-
  whisper affordance and the minimap button as keepers;
  analysis1 does not object.
- Refresh is 1:1 with inbound packets and rebuilds every
  built tab, re-wiring tooltips and re-reading live item
  APIs per row (see `02`, analysis B5). This is the
  single biggest UI win, pure engineering, no design
  change, and the prerequisite for everything else.
  Analysis1's U1 (dirty flag plus one rebuild per frame
  or 0.2 seconds, keeping "refresh every built tab"
  semantics) and analysis2's R1 (dirty flag plus
  active-tab-only flush plus pooled rows) agree on the
  trigger; they differ on the target set. Take U1's
  target set first (it preserves the MUB-74 semantics
  and is the smaller change), then measure whether
  active-tab-only is still needed.
- Rows are created on demand and never recycled, and
  tooltips are re-assigned per row per refresh. Both
  sets propose a row pool sized to the viewport. They
  differ on timing: analysis1's U3 says do it only if
  post-U1 profiling still shows rebuild cost;
  analysis2's R1 bundles pooling into the first refactor
  and its 03 says build the card list on a pool from the
  start. Merged position: pool the Find list when the
  card redesign lands (it is the scale bottleneck), and
  do not do a standalone pooling refactor before U1,
  because U1 may make it unnecessary. Analysis1's
  caution wins on timing; analysis2's "pool from the
  start" wins once the redesign is actually being built.
- The requests pool caps at `MaxVisibleRequests = 10`
  with a "+N more" line that hides actionable rows.
  Analysis1 wants the cap raised when the viewport
  allows, or "+N more" made a click target that expands
  the pool. Analysis2 reorders My Portals so Requests
  come first, which makes the pool more visible but does
  not raise the cap. Take both: reorder first (cheap),
  then raise or expand the pool when the viewport is
  re-laid out.
- No sort controls beyond the existing zone-aware sort,
  and the destination filter plus food/water toggles do
  not persist across sessions. Both sets want persistence
  in `MuberDB.settings` (analysis1 U4; analysis2 03
  persists search and sort). Take both, one settings
  migration, one schema bump.
- No resize in this pass (analysis2 explicit; analysis1
  never proposes resize either). Keep the fixed
  1280x720 window.

## Differ: scope and sequencing

### Find-tab redesign (analysis2 only)

Analysis2 proposes, and the maintainer has adopted, the
layout drawn in `docs/analysis2/img/02-proposed-find.png`
(1280x720, schematic not screenshot) and sketched in
ASCII at `docs/analysis2/03-ui-improvement.md:85-111`:
a search / sort / Scan row, then a City plus Price
filter row (Any / Free / at most 1 gold / at most 2
gold), then "Here now" and "Elsewhere" section headers
with counts, then 60-pixel two-line driver cards (line 1:
name, zone, rating with ride count, favorite heart;
line 2: one icon and price per offered portal, then the
note), then a sticky bottom request bar carrying the
selected driver, destination buttons with prices, Muber
Eats, the Request button and the rate row. Ride count
next to the rating needs analysis2 F3 (wire field 12),
and up/down plus Enter keyboard navigation completes the
proposal (`docs/analysis2/03-ui-improvement.md:113-147`).

Analysis1 never evaluates any of this. Its U4 sort
controls and same-zone filter gesture at the same pain
(header clicks for name/zone/rating/price sort;
"same zone only" toggle), but analysis1's framing is
"keep the table, add controls", while analysis2's is
"the table's invisible sort and scattered decision data
are the problem; make the sort visible as sections and
give the note its own line". The evidence analysis2
cites is checkable and checks out, with one correction:
the note column is 430 pixels wide (`FindTab.lua:55`)
and the portal column is three 20-pixel cells at 62-pixel
pitch (`FindTab.lua:51`), so a 48-character note
dominates a row whose decision-relevant data (price for
the filtered city, zone match, rating) is scattered. The
34-pixel / 46-pixel figures belong to the request-panel
destination buttons (`FindTab.lua:75`), not the list.
The request box sits 454 pixels below the top
(`FindTab.lua:82`) in a 340-pixel viewport, so
selection sends the eye 340 pixels down. Adopt analysis2's
diagnosis and its draft layout as the target. The
question is only sequencing, below.

### Layout tokens (analysis1 only)

Analysis1's U2 proposes a `UI/Layout.lua` (or a Widgets
section) holding shared constants: row pitch per tab,
column x-offsets by role, the 6-pixel header gap as a
token, a name-column width sized from the measured
25-character cap, and padding tokens. The payoff is
that the harness geometry assertions become a regression
net, so "does it fit" is answered offline. Analysis2
has no layout token layer; its 06 R2 instead proposes
moving coordinate assertions into two small golden
geometry test files and converting the rest of the
1160-line and 1036-line test files to behaviour tests.

These are not mutually exclusive, and the merged
position is: adopt analysis1's production token layer
AND analysis2's test-shape change (golden files for
shell invariants only, behaviour tests elsewhere).
Tokens make the Find redesign a data edit plus a green
harness run; golden tests keep a redesign from turning
into a hundreds-of-expected-coordinates rewrite.
Analysis2's R2 without U2 would only reduce test churn
while leaving production geometry as scattered
literals; U2 without R2 would centralize geometry while
leaving the test files pinning every pixel. Take both,
in that order.

### My Portals, Settings, Stats

- **My Portals:** analysis2 moves Requests above the
  offer form and adds "(3 portals)" to the state line
  from the already-computed `EnabledPortals` count.
  Analysis1 does not propose this. It is a low-risk
  reorder with real value (requests are time-sensitive,
  the tab counter is the only hint today). Take it,
  preserving the typing guard and relative positions
  within the offer form.
- **Settings:** analysis2 proposes sections with gold
  headers (Network, Behavior, Appearance, Diagnostics)
  and fixes the sound-picker popup overlapping the
  buttons below it. Analysis1 does not mention the
  popup overlap. Take analysis2's version; it is
  presentation only.
- **Stats:** analysis1's F3 (ride history list from
  `MuberDB.outgoing`, which already records status,
  portal, price and timestamps) and analysis2's 03
  "today" bucket plus acceptance rate and average price
  earned are complementary, not alternatives. Analysis1
  keeps lifetime totals; analysis2 puts "today" before
  lifetime. Merged: add the per-day bucket and the
  history list in the same Stats pass, history capped to
  what `TrimRequests` already keeps (25) so no schema
  change is needed for history itself.

### Analysis1-only ergonomics (take; analysis2 omits)

- **U5 window scaling and anchor robustness:** respect
  `UIScale` (guarded per rule 5) and optionally remember
  the frame's last anchor/position per character, the
  same pattern the minimap button already uses. Analysis2
  says "do not make the window resizable", which does
  not preclude saved position or UI scale. Take U5 as a
  cheap batch item, verified in the playtest checklist
  at 0.7 to 1.0 scale.
- **U6 accessibility and readability:** a Settings UI
  scale slider (0.8 to 1.2 via `SetScale`, gated with
  `CanMutateUI`), pairing color-coded state with a text
  label (already mostly true: FREE, OFFERING,
  Disconnected), and Esc-to-close through the existing
  `SafeClick` gate. Analysis2's theme document covers
  high-contrast through the palette layer (see `04`);
  U6's slider and Esc are independent and cheap. Take
  them in the next natural UI batch.

### Factual corrections

- Row pitch: `ROW_PITCH, ROW_HEIGHT = 30, 26`
  (`FindTab.lua:34-35`), viewport 340 pixels, 11 rows.
  Analysis1 states this correctly; analysis2's 03 says
  "26 px rows", conflating height with pitch. Use 30.
- Note column 430 pixels: verified (`FindTab.lua:55`).
  Portal list cells are 20 pixels (`PORTAL_ICON_SIZE`,
  `FindTab.lua:51`) at `CELL_PITCH` 62, not 34 pixels at
  46. The 34-pixel / 46-pixel figures are the request
  panel's destination buttons (`DEST_SIZE` / `DEST_PITCH`,
  `FindTab.lua:75`), a different row. Analysis2's 03
  conflates the two; this pass corrects it.
- `DEST_MAX = 3` hides extra destinations in the request
  panel: verified (`FindTab.lua:75`). Analysis2 states
  this; analysis1 does not mention it. Keep as a known
  limit, not a defect (the portal list is capped at 3
  per faction by design).
- Analysis2's effort estimates (Find tab 2 to 3 days,
  row pooling 1 day, Stats "today" 1 day) are
  unmeasured. Analysis1's effort ratings (U1 effort S,
  U2 effort M, U3 effort M) are on a different scale
  and cannot be merged into one number. Keep both as
  relative ordering only: U1 smallest, U2 next, Find
  redesign largest.

## Merged UI sequence

1. analysis1 U1 coalescing, keeping every-built-tab
   semantics. Probe baseline: the 20-joiner cascade
   should drop from 120 Find rebuilds to about one per
   settle window.
2. analysis1 U2 layout tokens plus analysis2 R2 golden
   geometry tests. Zero visual change; prove with both
   gates green. The palette token layer and theme
   dropdown ride in the same safety-net pass, per the
   maintainer decision recorded in `04` (token values
   equal today's literals first, dropdown second).
3. analysis2 My Portals reorder (Requests first) and
   Settings sections, as one Tier-1-style batch.
4. Implement `docs/analysis2/img/02-proposed-find.png`
   (ASCII sketch at `docs/analysis2/03-ui-improvement.md:85-111`):
   search/sort/Scan row, City plus Price filter row,
   "Here now" / "Elsewhere" headers with counts, 60-pixel
   two-line cards, sticky bottom request bar with the
   rate row, keyboard navigation, built on pooled rows
   and layout tokens, with analysis2 F3 ride-count
   display when the wire field lands. Acceptance is the
   draft geometry, checked against the golden-geometry
   tests from step 2, not a freehand approximation.
   Keep the current tab available behind a switch only
   if the maintainer wants a conservative rollout;
   analysis2 proposes this, and it is cheap insurance
   for one beta.
5. analysis1 U5/U6 (UIScale, saved position, UI scale
   slider, Esc-to-close) folded into the next UI batch.
6. Stats: history list (analysis1 F3) plus per-day
   bucket and rates (analysis2 03) in one pass.
