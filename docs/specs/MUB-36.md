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
- Wire (redesigned 2026-12-21, user freed the compatibility constraint:
  Muber is unreleased, current betas may break older betas, so hard rule
  13's one-cycle compatibility does not bind these). The D beacon's 8-field
  body grows additively, sharing the tail with MUB-34's refreshments:
  field 9 food, field 10 drink (MUB-34), field 11 the default note, field
  12 the city notes packed as `CODE=text,CODE=text,...`. Fields 11-12 stay
  inside the 64-char `CleanField` cap; a long city-note list truncates
  best-effort (accepted and logged). Notes never ride inside the summary
  field (8) - that field stays the bare `CODE:price` list MUBER parses.
- The note is visible to riders in the Find tab's "available mages"
  section: a dedicated note line sits directly under the driver list and
  shows the selected driver's note - the per-city note for the selected
  portal's city when that driver set one, else the default note. Selecting
  a different driver updates it; no note means the line hides.
- Older beta clients read fields 3-8 only and ignore the tail; breaking
  them is accepted per the user's 2026-12-21 instruction.