# MUB-13: Minimap icon missing its border ring

Status: revised 2026-12-21 (revision 4: the ring is re-centered at
TOPLEFT(-2, 1) and the icon enlarged to 22px after the beta.8 playtest; see
the revision-4 section at the bottom); revised 2026-12-21 (ring placement
copied from ForeverDungeonJournal; see the reference-recipes and revision-2
sections at the bottom); revised 2026-12-20 (TOPLEFT anchor and glow); filed
2026-12-20 from user feedback on the minimap button: the icon has no
border/outer circle.

Note 2026-12-21: MUB-16 (0.13.0-beta.4) removed the LibDBIcon path entirely;
the own button is the only path and the orphaned `MinimapButtonIcon` constant
was deleted. The two-path discussion in "Current behavior" below (written
before MUB-16) is historical; the reference-recipes section's LibDBIcon
entries remain valid provenance for the copied geometry.

## Requirement

The own minimap button (the path used when LibDBIcon-1.0 is NOT installed)
carries the classic minimap tracking border ring, so it reads as a finished
minimap button and matches the look LibDBIcon-1.0 gives its own buttons.

## Current behavior (grounded)

- `UI/MinimapButton.lua:152-156`: the own button is a 30x30 Button parented to
  Minimap, MEDIUM strata level 8 (comment at lines 158-165), `SetNormalAtlas`
  with the faction portal atlas. No border texture is created anywhere in
  `Ensure()`: the button renders as bare art.
- The LibDBIcon path (`UI/MinimapButton.lua:129-146`) is untouched: when
  LibDBIcon-1.0 is installed it draws its own buttons with the classic border,
  so the two paths look different today.
- LibDBIcon-1.0 (r44) recipe, verified earlier this cycle: a 53x53 OVERLAY
  texture of `Interface\Minimap\MiniMap-TrackingBorder` around the button,
  plus an optional background/artwork circle and a highlight, on a 31x31
  button.

## Evidence

- Forever file index: `interface/minimap/minimap-trackingborder.blp` exists,
  FileDataID 136430 (file search, index build 1.60.1.71427).
- Blizzard's own Forever UI uses this exact ring as a border all over:
  `Blizzard_QueueStatusFrame/Mainline/QueueStatusFrame.xml:125` (`Border`),
  `Blizzard_ArtifactUI/Blizzard_ArtifactUI.xml:137`,
  `Blizzard_AzeriteEssenceUI/Blizzard_AzeriteEssenceUI.xml:574` (`Ring`),
  `Blizzard_HelpPlate/Blizzard_HelpPlate.xml:255`, and the spec-ring textures
  in `Blizzard_FrameXML/ItemDisplay.xml:84` and GroupLootFrame (ui_grep,
  Forever flavor). It renders reliably; it is not an exotic asset.

## Design options

| Option | Change | Rate |
| --- | --- | --- |
| A (recommended) | Add a 53x53 OVERLAY texture named `MuberMinimapBorder` in `Ensure()`, `SetTexture(136430)` (the FileDataID; the path `Interface\Minimap\MiniMap-TrackingBorder` named in a comment), `SetPoint("CENTER", button, "CENTER")`. Own-button path only; the LibDBIcon path stays untouched. | 9/10 |
| B | Use Forever's `UI-HUD-Minimap-Frame-Cycle` atlas (42x42) as the button's own art layer via `SetNormalAtlas`. | 5/10 |
| C | Do nothing; accept the bare art. | 2/10 |

- A detail: CENTER anchoring on the 30x30 button centers the 53x53 ring
  without fractional offsets (LibDBIcon's offsets are tuned for its 31x31
  button; re-deriving them here would be guesswork). The ring is a texture on
  the button, so it inherits the button's MEDIUM strata/level 8 and its drag
  and click behavior; it is not itself clickable.
- B: the cycle atlas is the minimap frame's own ring, not the classic tracking
  ring, and 42x42 on a 30x30 button still needs offsets; it also changes the
  art under the faction portal atlas. The classic ring is what the user asked
  for ("the border/outer circle").
- C: the user reported the missing border as a bug; doing nothing is not a fix.
- Scope note: border ring only. LibDBIcon's background circle, artwork and
  highlight are deliberately NOT added: the report was the missing ring, and
  the button already has its own faction art underneath. Adding the full
  LibDBIcon chrome is a separate cosmetic decision if the user wants it later.

## Test plan

- Structural regression (fails before the fix), `tests/ui_test.lua`, following
  the minimap pattern at lines 910-930: after `T.settle` with no LibStub,
  assert `client.controls["MuberMinimapBorder"]` exists, `.texture == 136430`,
  `.width == 53` and `.height == 53`, and that it is CENTER-anchored to the
  button (`points[1][1] == "CENTER"`, `points[1][2] == button`,
  `points[1][3] == "CENTER"`). The harness registers named `CreateTexture`
  results in `client.controls` (tests/harness.lua:212-214, 251-258) and
  `SetTexture` stores `.texture` (line 149), so a named texture is a
  legitimate test target.
- Placement and look cannot be proven offline: the in-game visual check below
  is the gate.

## Gates

- `lua5.1 tools/check.lua` and `lua5.1 tests/run.lua`.
- In game: the own minimap button shows the ring centered on the button, not
  clipped by the compass ring, at the default angle and after a drag; with
  LibDBIcon-1.0 installed, the library path is unchanged. No dedicated
  VERIFICATION.md section covers the border; the closest is section 10 (icon
  checks), so record the result there.
- `CHANGELOG.md` entry when the fix ships (no version bump).

## Revision 2026-12-20: ring anchor and hover glow (MUB-15 playtest)

Two changes from the 2026-12-20 playtest supersede the original design. Both
are grounded in pixel analysis of the Forever client's own textures
(`WOW_INSTALL_PATH` export of FileDataID 136430 and 136477).

1. **Ring anchor: CENTER becomes TOPLEFT(0,0).** The original CENTER design
   misaligned the ring: `MiniMap-TrackingBorder` (136430) is a 64x64 canvas
   whose visible ring occupies x[3..38], y[2..38], centered at about
   (20.5, 20.0), up-left of the canvas centre, not on it. At 53x53 a CENTER
   anchor on the 30x30 button pushed the ring roughly 9.5px off the icon.
   TOPLEFT(0,0), the LibDBIcon-1.0 r57 `ResetButtonBorder` recipe and the
   placement Blizzard's own UI uses for this ring, lands the visible ring
   about 1.5px off centre, which reads as centered. Implementation:
   `border:SetPoint("TOPLEFT", button, "TOPLEFT", 0, 0)`.

2. **Hover glow added.** The original scope note excluded LibDBIcon's chrome,
   but the playtest asked for the glow other addons show. LibDBIcon-1.0 r57
   `ResetButtonHighlightTexture` applies `SetHighlightTexture(136477)`: the
   32x32 `Interface\Minimap\UI-Minimap-ZoomButton-Highlight` art, confirmed
   centered in the Forever pixels. Implementation: the exact r57 call,
   `button:SetHighlightTexture(136477)`, on the own-button path only.

The test plan updates with the revision: the border test now pins the TOPLEFT
anchor with zero offsets, and asserts `button.highlightTexture == 136477` for
the glow. The in-game gate adds: the glow appears on hover and the ring stays
centered at the default angle and after a drag.

## Reference recipes (2026-12-21)

Beta.4 showed the TOPLEFT(0,0) anchor (the LibDBIcon recipe Muber copied) is
still visually off in game. Per user instruction, the geometry is copied from
working addons instead of re-derived. Sources: the `_forever_` client install
(`C:\Program Files (x86)\World of Warcraft\_forever_\Interface\AddOns`) plus
the wuber/AtlasLootClassic repos named by the user. Verbatim:

1. **ForeverDungeonJournal** (`Core/Journal.lua`, Forever-native, installed in
   the user's client; the strongest reference):
   - Button: `SetSize(31, 31)`, `SetFrameStrata("MEDIUM")`,
     `SetFrameLevel((Minimap:GetFrameLevel() or 0) + 8)`.
   - Background: 20x20 `Interface\Minimap\UI-Minimap-Background`, CENTER.
   - Icon: 20x20 ARTWORK, CENTER, `SetTexCoord(0.08, 0.92, 0.08, 0.92)`.
   - **Ring: 54x54 `Interface\Minimap\MiniMap-TrackingBorder`,
     `SetPoint("TOPLEFT", -1, 1)`** (Journal.lua:19562-19566).
   - Placement (`PositionMinimap`, Journal.lua:19355-19371): default angle
     **225** (confirms MUB-19), radius `max(w,h)/2 + 8`, CENTER-CENTER
     `cos/sin` offsets.
2. **LibDBIcon-1.0** (the copies shipped inside AtlasLootClassic and
   ForeverRecipeBook; identical code, Classic `else` branch): 31x31 button,
   MEDIUM/fixed strata+level, `SetHighlightTexture(136477)`, **53x53 ring
   TOPLEFT(0,0)** (136430), 20x20 background TOPLEFT(7,-5) (136467), 17x17
   icon TOPLEFT(7,-6). This is the recipe Muber already had, and beta.4 shows
   it renders off-center in Forever.
3. **Leatrix_Plus** (`Leatrix_Plus.lua:20184-20187`): 52x52 ring TOPLEFT(0,0)
   on a 30x30 button (expansion-button context, same family).
4. **OpenMap** (`Map/Launcher.lua:73-76, 88-90`): 53x53 ring TOPLEFT(),
   20x20 background TOPLEFT(7,-5), 17x17 icon TOPLEFT(7,-6).

Convergence: the ring is always 52-54px anchored at the button TOPLEFT with a
small offset; the Forever-native addon (FDJ) uses 54x54 at TOPLEFT(-1, 1) on a
31x31 button. Muber's 53x53 TOPLEFT(0,0) on a 30x30 button is the Classic
LibDBIcon variant, which beta.4 proves misaligns in Forever.

## Revision 2, 2026-12-21: ring placement copied from ForeverDungeonJournal

Implementation: copy the FDJ button+ring geometry verbatim.

- Button `SetSize(31, 31)` (was 30x30): the FDJ ring offsets are tuned for the
  31x31 button; copying the button size keeps the copied geometry exact.
- Border: `SetSize(54, 54)` and `SetPoint("TOPLEFT", button, "TOPLEFT", -1, 1)`
  (was 53x53 at TOPLEFT(0,0)), texture stays 136430.
- Kept unchanged: the faction portal atlas via `SetNormalAtlas` (Muber's icon
  identity; FDJ's separate 20x20 background+icon texture layers stay out of
  scope per the original scope note), the 136477 hover glow (confirmed good in
  beta.4), MEDIUM strata level 8, `Radius = 5`, `DefaultAngle = 225`.
- Deliberately NOT copied: FDJ's placement radius (`max/2 + 8` vs Muber's
  `+5`). That moves every saved button position, which is placement (MUB-19
  territory, angle confirmed by the user), not ring alignment. If the user
  wants FDJ's exact placement later, it is a one-constant change.

Test plan update: the border test pins 54x54, TOPLEFT offsets (-1, 1), and the
31x31 button size; the glow assertion stays. In-game gate: the ring reads
centered on the portal icon at the default angle and after a drag, with no
black strip beside it (the beta.4 symptom).

## Revision 3, 2026-12-21: full FDJ construction + press shrink (beta.7)

Beta.5/beta.6 feedback: the ring still reads off-center, and the user asked to
"look again how other addons do it" plus add the press-shrink every other
minimap icon shows while the mouse button is held. Root cause found by
measuring the exported ring pixels: the ring art is genuinely off-center in its
64x64 canvas (visible ring bbox [3..39, 2..38], center (21, 20) vs canvas
center (31.5, 31.5)); the FDJ 54x54 TOPLEFT(-1, 1) geometry compensates and
lands the visible ring within ~1.2px of the button center. Beta.6's actual
visual bug was the 31x31 full-button `SetNormalAtlas` icon overflowing the
ring's ~29.5px visible extent, breaking the composition - not the ring
placement.

Implementation (all in `UI/MinimapButton.lua`):

- Full FDJ construction copied from `CreateFallbackMinimap`
  (ForeverDungeonJournal/Core/Journal.lua:19527-19625):
  - 20x20 background disc, FileDataID 136467
    (`Interface\Minimap\UI-Minimap-Background`), CENTER on the button.
  - 20x20 ARTWORK icon, CENTER on the button, drawing the faction portal
    atlas via FDJ's guarded pattern (Journal.lua:2237-2244):
    `local ok = icon.SetAtlas and pcall(icon.SetAtlas, icon, atlas, false)`;
    `useAtlasSize = false` keeps the explicit 20x20 size (the 32x32 cell
    scales into it). Fallback when SetAtlas is missing or errors:
    `button:SetNormalAtlas(atlas)` (the beta.6 path, degraded but visible).
  - Ring stays 54x54 TOPLEFT(-1, 1) 136430; glow stays 136477; button stays
    31x31 MEDIUM/8.
- Press shrink (LibDBIcon-1.0's held-button behavior, AtlasLootClassic's
  bundled r57): `SetPressed(pressed)` resizes the icon texture between
  `MinimapLayout.IconSize` (20) and `MinimapLayout.PressedIconSize` (18),
  wired to `OnMouseDown`/`OnMouseUp` (LibDBIcon's exact handler shape) plus a
  reset in `OnDragStop` (a drag can end off-button, where OnMouseUp never
  fires). Texture:SetSize is a region operation, not a protected frame
  operation, so it runs ungated like LibDBIcon's own handlers.
- The atlas cell art was verified on the Forever export: both
  `mageportalalliance`/`mageportalhorde` cells (sheet 1121272,
  `interface/minimap/objecticonsatlas.blp`, 1024x1024 px) contain a 28x27 px
  glyph centered in the 32x32 cell, so the 20x20 draw keeps the glyph inside
  the ring with natural padding - FDJ's 0.08/0.92 texcoord inset is not needed
  (that inset trims the thick transparent border of standalone INV_ icons,
  which atlas cells do not have).

Tests (`tests/ui_test.lua`): the atlas pin moves from `button.normalAtlas` to
`MinimapButton.icon.atlas` (and pins `normalAtlas == nil` on the main path);
new pins for the FDJ composition (bg 20x20 CENTER 136467, icon 20x20 CENTER),
the press shrink (hold -> 18x18, release -> 20x20, drag-stop reset), and the
fallback path via a new harness option `noTextureSetAtlas` (shadows
`SetAtlas` with a non-function value so an unguarded call would error).

In-game gate: the portal glyph sits centered inside the ring at the default
angle and after a drag; the icon visibly shrinks while the mouse button is
held and restores on release, including after a drag that ends off-button.

## Revision 4, 2026-12-21: ring re-centered and icon enlarged (beta.9)

Beta.8 playtest: the FDJ composition and the press shrink are confirmed good,
but the ring still read slightly off-center - the user perceived it bottom-left
- and the icon read small inside the ring.

Measured, not re-derived (the lesson of revisions 1-2): FDJ's own 54x54
TOPLEFT(-1, 1) anchor on the 31x31 button lands the ring's visible hole 1.2px
right of the button center (WoW `SetPoint` offsetY is y-up, so the -1 x-offset
does not cancel the hole's canvas bias the way it appears to), and the
`mageportalalliance`/`mageportalhorde` atlas cell's glyph mass centroid sits
0.675px left and 1.3px below the cell center - which reads as a bottom-left
bias even when the frame geometry is centered. The background disc (136467)
is perfectly centered and was never the problem.

Implementation (in `UI/MinimapButton.lua` and `Core/Constants.lua`):

- Ring: `SetPoint("TOPLEFT", button, "TOPLEFT", -2, 1)` (was -1, 1); still
  54x54, texture 136430, OVERLAY. The -2 x-offset centers the hole to within
  0.2px of the button center.
- Icon: `NS.MinimapLayout.IconSize` 20 -> 22 and `PressedIconSize` 18 -> 20
  (the user asked for a bigger glyph). The ring is an OVERLAY drawn on top of
  the ARTWORK icon, so its stroke clips the enlarged glyph's outer edge; the
  22px glyph still sits inside the ~31.2px visible hole (54px draw, scale
  0.84375) with the stroke grazing it - accepted.
- Background disc stays 20x20 CENTER; the button stays 31x31; the glow stays
  136477; the placement radius and default angle stay MUB-19's.

Tests (`tests/ui_test.lua`): the border pin moves to the (-2, 1) offsets; the
composition and press-shrink pins move to 22/20. Gates green.

In-game gate (beta.9): the ring reads centered on the portal icon at the
default angle and after a drag; the glyph reads bigger inside the ring; the
press shrink still works.