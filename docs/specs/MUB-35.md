# MUB-35: rider review of the driver

Filed 2026-12-21. Status: **in implementation**.

## Requirement

After a ride, the rider can rate the driver 1-5 stars. The driver's rating
feeds their stats (MUB-33).

## Design (approved by the user on the filing turn)

- New whisper-only packet kind `S` (reviews are private between the two
  players; the channel never sees them): fields
  `{S, ver, rating, factionCode, realm}`, rating an integer 1-5.
- The rider sends it after an outgoing request reaches `Accepted`; the
  request record is marked `reviewed` so one ride gets at most one review.
- Trigger: the rider's Find-tab request row gains a "Rate driver" button
  once the selected ride is accepted (and not yet reviewed).
- The driver matches the sender name (NameKey, rule 12: the sender, never a
  payload name) against their most recent `Accepted` incoming request and
  folds the rating into `stats.provider.reviewsReceived` / `reviewPoints`
  (MUB-33). Unmatched reviews are counted but not attributed.
- Inbox: kind `S` needs its own faction check on fields[4] (the default
  `fields[3]` check does not fit the S layout); version check as usual.
- Stars drawn with `Spell_Nature_StarFall` (FileDataID 136096, verified on
  Forever) as text glyphs is not possible; the review line is text
  ("Rated 4/5") and the stats tab shows the average.
- Global count and average only; no per-city ratings (logged decision).