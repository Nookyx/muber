# MUB-42: driver note row - centered label and an icon

Filed 2026-12-22. Status: **implemented, awaiting user confirmation** - the
icon is picked (2026-12-22: inv_misc_note_04, FileDataID 134330, confirmed in
the Forever files); the implementation rides with MUB-40/41. MUB-40 relocates
this row; the three are implemented in the same pass so the geometry below is
the final composition.

## Requirement

From the 2026-12-22 playtest feedback:

1. The "Driver note" label sits at the top of the row, not vertically centered
   on the input box. Center it.
2. Add an icon for the driver note. The user asked for suggestions; on
   2026-12-22 they picked `inv_misc_note_04` (134330) over the four proposed
   candidates.

## Current state (grounded, `UI/MainFrame.lua:1409-1415`)

- `noteLabel` (12,-324) w80 `GameFontNormalSmall`; `noteEdit` (96,-322) w320
  h24.
- The label top (-324) sits above the edit-box top (-322), so the label reads
  top-aligned with the row instead of centered on the 24px box. The box spans
  -322..-346 (center -334); the label spans roughly -324..-312 (center ~-318).
- The food/water offer rows already carry an 18px icon in the row's left
  column (`:1362`, `:1382`), so a note icon matches the established row
  composition.
- After MUB-40 the row moves up under freeCheck to noteEdit top -188 (left
  column).

## Design

- **Center the label** on the edit box by anchoring the label's RIGHT edge to
  the box's LEFT edge with a 4px gap: `noteLabel:SetPoint("RIGHT", noteEdit,
  "LEFT", -4, 0)`. This is the same pattern as `freePortalsLabel`
  (`:1307-1309`), which anchors LEFT to a check's RIGHT edge to match its
  vertical center; anchoring to the box centers the label on the box's vertical
  center regardless of font metrics, and keeps the label glued to the box if
  the box moves.
- **Add an 18px icon** to the left of the label, in the row's left column
  (x=12), aligned with the food/water icons. The edit box shifts right to make
  room.
- **Icon candidates** (the user picks; recommendation first):
  1. `inv_scroll_01` (FileDataID 134937) - a classic parchment scroll; reads as
     a written notice. **Recommended.**
  2. `inv_letter_01` (133457) - an envelope/letter; reads as a message to
     riders.
  3. `inv_misc_note_02` (134328) - a note-paper variant; the most literal, but
     its sibling `inv_misc_note_01` is the Statistics tab icon, so the family
     may read as stats-adjacent.
  4. `inv_inscription_parchment` (237133) - a loose parchment sheet; less
     "note"-like than the scroll.
  - `inv_misc_note_01` (134327) is deliberately excluded: it is already the
    Statistics tab icon (MUB-38), and reusing it would conflate the two.
- The texture path rides in `ConstantsMod` next to `MuberEatsIcons` /
  `CoinIcon` / `StarIcon` (no raw path in MainFrame).

### Final row geometry (after the MUB-40 move + the icon)

| element | position | size |
| --- | --- | --- |
| note icon | (12,-191) | 18px |
| noteLabel | anchored RIGHT -> noteEdit LEFT, (-4, 0) | w80 |
| noteEdit | (118,-188) | w678 h24 |

The icon (center -200) and the edit box (center -200) align; the label centers
on the box. The icon ends at x=30, the label (w80, right edge at x=114) spans
x=34..114, and the box starts at x=118 - a 4px gutter between label and box,
matching the food/water rows. Per the MUB-40 full-width band the box stretches
to x=796 (w678), not the w320 it carries today.

## Test plan

- New: `noteLabel` is anchored to `noteEdit` (RIGHT -> LEFT, offset -4, 0);
  pin the anchor and offset (the harness records points; the freePortalsLabel
  centering test is the precedent).
- New: `noteIcon` exists at (12,-191), 18px, with the chosen texture.
- Update: `noteEdit` sits at (118,-188) (supersedes the MUB-40 relocation pin;
  because both tickets land together, pin the final composition once).
- Keep the MUB-36 note behaviour tests (commit-on-focus-loss, 64-char cap,
  Escape restore) untouched - this ticket is layout only.

## Gates

`lua5.1 tools/check.lua` and `lua5.1 tests/run.lua` both green. No release
unless the user asks.