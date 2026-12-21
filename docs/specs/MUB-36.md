# MUB-36: driver note for riders

Filed 2026-12-21. Status: **in implementation**.

## Requirement

Drivers can set a note (default, plus optional per-city notes) that riders
see when browsing listings. The text field is size-limited.

## Design (approved by the user on the filing turn)

- `MuberDB.note` (default note, max 64 chars) and `MuberDB.cityNotes`
  (map city code -> text, max 64 chars each), sanitized in
  `Database.Initialize`.
- My Portals tab gains a note editor: one default-note edit box and one
  edit box per learned city, both capped at 64 characters
  (`SetMaxLetters`), committed on Enter/focus loss like the price boxes.
- Wire: D beacon gains field 11 (default note) and field 12 (city notes as
  `CODE=text,CODE=text,...`), both best-effort within the 64-char
  `CleanField` cap (truncation accepted and logged).
- Notes must NOT go inside the summary field (field 8): the old clients'
  `^([%u]+):([%d.]+)$` price parse would break.
- Find tab: when a mage is selected, the note for the selected portal's city
  shows under the listing, falling back to the default note.
- Old clients read fields 3-8 only and ignore the tail (wire-compatible for
  one cycle, hard rule 13).