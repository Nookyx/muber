# 14 - Main frame strata too low (covered by other addons)

Status: decided (user chose option A: `HIGH`).

## Playtest report (beta.5)

> "the frames all seem to have too low strata. Other addons are always at the
> front (in front of action bars, minimap, questie quest tracker, personal
> resource display, ...)"

## Mechanism grounded in the code

- `UI/MainFrame.lua:290-299` creates the frame with
  `CreateFrame("Frame", "MuberMainFrame", UIParent, "BasicFrameTemplateWithInset")`.
  Neither the template nor Muber sets a strata, so the frame inherits the
  default `MEDIUM`.
- No `SetFrameStrata` / `SetFrameLevel` call exists anywhere in the addon
  code (verified by grep).
- `MinimapCluster` is `frameStrata="LOW"`
  (`Blizzard_Minimap/Mainline/Minimap.xml:3`), so the minimap is not the
  culprit for frame-over-frame overlaps; other addons' frames at `MEDIUM` or
  above win the tie-break by creation/level order.

## Facts

- `SetFrameStrata` / `SetFixedFrameStrata` / `SetFixedFrameLevel` exist on
  all clients including Forever (verified via API search).
- Blizzard's own standalone windows use `HIGH` (flyouts, addon list panels) or
  `DIALOG` (popups, spell flyout, edit boxes).
- The harness stub records `frame.strata` / `frame.level`
  (`tests/harness.lua:80-81`), so a regression test can assert the strata
  without any harness change.

## Options

- **(A) `HIGH`** - above most addon frames (which mostly sit at `MEDIUM`);
  below Blizzard popups. Recommended: matches "other addons are always at the
  front" complaint - Muber should be in front of them, not behind.
- **(B) `DIALOG`** - above everything Blizzard shows, including their own
  popups. More aggressive; risks overlapping Blizzard dialogs the user expects
  on top.
- **(C) `MEDIUM` + raised `SetFrameLevel`** - keeps strata but wins level
  ties. Weaker: a `HIGH`-strata addon still covers it.

Decision: **(A) `HIGH`** (user, this round). The minimap button follows the
LibDBIcon recipe instead (spec 15, also decided).

Implementation note: only `SetFrameStrata("HIGH")` lands; the optional
`SetFixedFrameLevel` hardening is dropped because the harness does not stub
the `SetFixed*` variants and strata is the dominant factor for the reported
symptom (other addons covering the frame). If a level tie ever becomes a
report, add harness stubs first.

## Test plan

- Failing test first: assert `MuberMainFrame.strata == "HIGH"` after the
  frame is created; fails before the fix because no strata is set. The
  harness records `frame.strata` (`tests/harness.lua:80`), no harness change
  needed.