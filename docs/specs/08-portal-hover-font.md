# Item 8: Portal button hover font jump

Status: decided.

## Requirement

The city portal buttons grow their font on hover. The user wants the normal
hover behavior only (no font-size change), matching the rest of the UI.

## Root cause (grounded)

- `UI/MainFrame.lua:328-336`: portal buttons call
  `SetNormalFontObject("GameFontHighlightSmall")` but never call
  `SetHighlightFontObject`. On hover, the button falls back to the default
  highlight font, which is larger than `GameFontHighlightSmall`, so the text
  visibly grows.
- Mage rows do this correctly: `UI/MainFrame.lua:304-305` sets both normal
  and highlight font objects to `GameFontHighlightSmall`.
- The harness already tracks both (`tests/harness.lua:188-189`), so the fix
  is directly testable.

## Design (decided)

Add `button:SetHighlightFontObject("GameFontHighlightSmall")` next to the
existing `SetNormalFontObject` call in the portal button creation loop
(`UI/MainFrame.lua:328-336`), mirroring the mage-row pattern.

Rate against goals: 9/10 (one line, matches existing in-repo idiom, zero
risk). Alternative (a shared helper for button font setup) rejected: only
two call sites, no duplication worth abstracting.

## Test plan

- Extend the existing portal-button UI test: assert
  `button.highlightFontObject == "GameFontHighlightSmall"` after creation.
- Fails-before-fix: the portal button currently has no highlight font
  object, so the assertion fails until the fix lands.

## Out of scope

- Any other button in the frame (only the portal buttons were reported).
- Hover art changes (atlas/texture): not requested.

## Gates

`lua5.1 tools/check.lua` and `lua5.1 tests/run.lua` must both pass.