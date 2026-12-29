# MUB-149: Start offering button on the Offering Status row

Kind: feature. Status: open (analysis only; no implementation yet).
Related: MUB-146 (scrollbars), MUB-147 (search inputs). Same tab,
different areas; no shared code beyond the tab build.

## Management summary

| Question | Finding | Recommendation | Effort / risk |
| --- | --- | --- | --- |
| Where does the button go? | Today it sits on its own row below the status line (`UI/PortalsTab.lua:92-95`): status at -12 (14px tall), button at -32, 130x24. | Put the button on the status row, chained horizontally to the *visible* status text and midpoint-centered vertically on the row, like other inline button/label pairs. | Low: one anchor change plus a re-anchor in `RefreshPortals`. |
| How much header space does that free? | Only 1px if the label stays 14px tall: a 24px button centered on a 14px label spans -31..-55, versus -32..-56 today. | Make the status row 24px tall (label height 24, text vertically centered) so the button's top lands on the row top (-12) and its bottom at -36. The header band then shrinks from 56px to 36px, freeing 20px. | Low: two label property changes. |
| What happens to the requests box and row count? | Viewport is `12 * REQUEST_ROW_PITCH` (28px) at -72, bottom -408, headers at -422. A 20px gain is not a full pitch. | Grow the viewport by one full row to 13 (`13 * 28`, top -52, bottom -416) and shift everything below the header up 8px, so every existing gap (14px below separator, 14px below viewport, 6px header-to-first-row) is preserved. The partial-row alternative (+20px, 356px viewport) is rejected: it shows 20px of a 13th row. | Medium: uniform -8 shift across the form's y literals, plus scroll-range test recomputation. |
| Does the button ever collide with the Rune block top-right? | No. The label box is capped at 600px wide, so the button's right edge stays at or below 12 + 600 + 8 + 130 = 750px even for the longest status line; the rune block starts around x=1040. | No change to the rune block (still top-right at -6). Add a bounds assertion for the worst-case status line. | None. |
| Is this a behavior change? | No. Click guard, text (`Start offering` / `Stop offering`), enable/disable, and wire traffic are untouched. | Layout only. Both gates plus one playtest line. | Low. |

Next steps: (1) implement, both gates, one commit; (2) in-game
proof per section 5. The 13-row / -8px sizing in section 4 is
confirmed.

## 1. Requirement

Move the "Start offering" button onto the row with the Offering
Status (`portalStateLabel`). Chain it to the status text so the gap
to the *visible* status text is fixed and small regardless of how
short the status text is, instead of anchoring to the label's fixed
600px box (which would leave a wide empty space after a short
line). Center the button vertically on the status row, like other
buttons inline with text labels. Move everything else up on the
tab accordingly and increase the requests section box size / row
count with the freed space.

## 2. Grounded current behavior

All in `UI/PortalsTab.lua`, `BuildPortalsTab` (Mage branch):

- Status line: `self.portalStateLabel`, `CreateLabel` at x=12,
  y=-12, width 600, `GameFontNormal`, `SetHeight(14)`, no word
  wrap (`lines 90-94`). `RefreshPortals` (`lines 539-549`) sets one
  of four texts with color codes: OFFERING (plus "(N portals)"),
  PAUSED - no Rune of Portals, NOT OFFERING (plus hint
  "(check a learned portal below)" when nothing is learned, the
  longest line at 59 visible characters). The 600px box is sized
  so the longest line fits at 10px/char.
- Button: `self.onlineButton`, `CreateButton` at x=12, y=-32,
  130x24 (`line 95`). Click guard and `SetOnline` unchanged by
  this ticket; `RefreshPortals` sets its text and enable state
  (`lines 550-557`).
- Separator: y=-58, 2px below the button's bottom edge.
  Requests viewport: y=-72, height `12 * REQUEST_ROW_PITCH`
  (28px pitch, `line 35`), bottom -408. Portal headers at -422,
  divider at -438, first portal row at -445 (`PORTAL_ROW_PITCH`
  36). Default/free line at -553/-560, Driver note row at
  -581/-588, Modern offer card from -410 (206 tall, bottom -616,
  4px above the content bottom of 620).
- Inline button/label precedent in this file: `noteLabel`
  anchors `LEFT` to the note edit box with y offset 0
  (`lines 473-475`) and `freePortalsLabel` anchors `LEFT` to its
  checkbox with y offset 0 (`lines 304-306`), so the label's
  midpoint rides the control's midpoint. The AGENTS UI layout
  rules require exactly this midpoint anchoring, never a
  hand-computed font offset.
- Tests pin the current geometry: `tests/ui_first_row_test.lua:16-18`
  (label -12, button -32, label height 14),
  `tests/ui_dropdown_test.lua:180-181` (viewport -72, `12 * 28`),
  `tests/ui_portals_incoming_test.lua:102-105` (separator -58,
  viewport -72 / `12 * 28`), and scroll-range assertions against
  the 336px viewport in `tests/ui_portals_scroll_test.lua`.

## 3. Design (recommended)

1. **Status row becomes 24px tall.** `portalStateLabel` keeps top
   -12 and width 600; `SetHeight(14)` becomes `SetHeight(24)` and
   the text is vertically centered with `SetJustifyV("MIDDLE")`
   (guarded by a type check). The row now spans -12..-36, the same
   height as the button.
2. **Button chains to the visible text.** At build, and in
   `RefreshPortals` immediately after `SetText` on the label, the
   button re-anchors:
   `onlineButton:SetPoint("LEFT", portalStateLabel, "LEFT",
   12 + measuredStatusWidth + 8, 0)`.
   The y offset of 0 is the midpoint anchoring: the button's
   center rides the label frame's center, i.e. the row center.
   The fixed gap is 8px, and it is measured from the *visible*
   text, not the 600px box, so a short "OFFERING" line pulls the
   button in instead of leaving empty space.
   - Measurement: use a hidden measure FontString in the same
     font object (`GameFontNormal`) holding the *plain* status
     text (color codes stripped), following the
     `MeasureTextWidth` pattern in `UI/PortalsRequests.lua:39-45`.
     Do not measure the coded label directly: the client's
     `GetStringWidth` handles color codes, the harness's does not
     (`tests/harness_world.lua:212-222` counts every character),
     so measuring the coded text would over-gap in tests and
     diverge from in-game behavior (rule 19).
   - Fallback when `GetStringWidth` is unavailable: 10px/char
     over the plain text, the advance the rune-guard tests already
     use for this label's font (`tests/rune_guard_test.lua:170-177`).
   - Button size and text stay 130x24; build-time creation still
     goes through `CreateButton`, then the anchor is set by the
     same re-anchor routine (initial text is the build default).
3. **Everything below shifts.** Separator -58 to -38 (2px below
   the button's new bottom, as today). Viewport -72 to -52 (14px
   below the separator, as today) and height `12 *` to
   `13 * REQUEST_ROW_PITCH` (364px, bottom -416). Everything
   below the viewport shifts up exactly 8px, preserving every
   internal gap: portal headers -422 to -430, header divider
   -438 to -446, portal row base -445 to -453, column divider
   -445 to -453, Muber Eats rows -445/-479/-507 to
   -453/-487/-515, default/free lines -553/-560 to -561/-568,
   Driver note row -581/-588 to -589/-596, and the Modern offer
   card top -410 to -418 with height 206 to 198 (bottom stays
   -616). The Rune of Portals block (top-right, -6) does not move.
   The scroll child sizing in `RefreshPortals` is unchanged; only
   the viewport height changes, so the scroll range grows by one
   pitch automatically.
4. Nothing else changes: click guard, button text, enable logic,
   `SetOnline`, requests row creation, and wire traffic are
   untouched. No saved-variable change.

## 4. Sizing decision (confirmed: 13-row uniform shift)

The 20px header gain is not a whole pitch, so the viewport can
only grow by a full row if 8px comes from below the viewport.
The design above takes that 8px from the whole form below the
headers (uniform shift, all gaps preserved, Modern card bottom
unchanged). The rejected alternative was a 356px viewport (12
full rows plus a 20px sliver of a 13th) with the form unmoved:
less churn, but a permanently half-visible row at the bottom of
the requests band. No other part of the design depends on this
choice.

## 5a. Playtest feedback (0.20.1-beta.18)

Main leg confirmed, but the whole status row does not sit on the same y
as the Favorites labels on the other tabs. Move Portal Service up to that
y, divider and requests list up accordingly; on Modern the bottom box
leaks out of the window by a few pixels, fixed by the heading y and
moving everything below a few pixels up.

## 5b. Playtest feedback round 2 (0.20.1-beta.18)

Modern Driver Note icon cut the offer-form card. Offer-form rows use
inconsistent pitches: pitch everything uniformly at 28px with 4px
gaps and size the card to contain the Driver note row.

## 5. Test plan and in-game proof

- `tests/ui_first_row_test.lua`: label height 24, button anchored
  `LEFT` to the label with y offset 0; after a refresh the
  button's x equals `12 + ceil(measuredWidth) + 8` for both a
  short (OFFERING) and the longest (no-learned-portals hint)
  status line, i.e. the gap stays 8px in both states.
- `tests/ui_dropdown_test.lua` and `tests/ui_portals_incoming_test.lua`:
  separator -38, viewport top -52, height `13 * 28`.
- `tests/ui_portals_scroll_test.lua`: scroll-range assertions
  recomputed against the 364px viewport (child minus 364); the
  shrink-clamp case re-expressed against 13 rows.
- Bounds: at the longest status line the button's right edge
  stays left of the rune icon; button and label stay inside the
  content frame and disjoint from the rune block
  (`tests/ui_bounds_test.lua` or the portals test, following the
  existing bounds-assertion pattern).
- Both gates; one commit. Tier 1 in shape, Tier 2 discipline for
  the geometry sweep (every shifted y literal is pinned by the
  existing point assertions).
- In-game proof: both appearances, all four status states;
  button hugs the status text with the same small gap in each
  state and centers on the row; 13 request rows visible; portal
  form, Muber Eats, default/free lines, and Driver note row all
  intact with the Modern card still covering the form.
