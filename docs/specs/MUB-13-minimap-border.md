# MUB-13: Minimap icon missing its border ring

Status: revised 2026-12-20 (see the revision section at the bottom); filed
2026-12-20 from user feedback on the minimap button: the icon has no
border/outer circle.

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
   (20.5, 20.0) — up-left of the canvas centre, not on it. At 53x53 a CENTER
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