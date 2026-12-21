# MUB-35: rider review of the driver

Filed 2026-12-21. Status: **implemented, awaiting in-game confirmation**.

## Requirement

After a ride, the rider can rate the driver 1-5 stars. The driver's rating
feeds their stats (MUB-33).

## Design (approved by the user on the filing turn)

- New whisper-only packet kind `S` (reviews are private between the two
  players; the channel never sees them): fields
  `{S, ver, rating, factionCode, realm}`, rating an integer 1-5.
- The rider sends it after an outgoing request reaches `Accepted`; the
  request record is marked `reviewed` so one ride gets at most one review.
- Trigger (implemented shape): the Find tab gains a rate row under the
  latest-request line. Five star buttons (`Spell_priest_divinestar_holy`,
  FileDataID 608954, verified on Forever, drawn via `SetNormalTexture`;
  revised 2026-12-21 on the beta.3 playtest from `Spell_Nature_StarFall`
  136096) show while any outgoing ride is Accepted and unreviewed - the
  same newest-first predicate `Services.SendReview` scans with; clicking
  star N sends N directly. Once no ride pends and the newest outgoing is
  reviewed, the row reads "Rated N/5" as text (stars-as-text-glyphs is not
  possible in the harness/text world); otherwise the row hides.
- The driver matches the sender name (NameKey, rule 12: the sender, never a
  payload name) against their most recent unreviewed `Accepted` incoming
  request and folds the rating into `stats.provider.reviewsReceived` /
  `reviewPoints` (MUB-33). Unmatched reviews are counted by the inbox
  diagnostics but not attributed (DECISIONS.md); the matched record is also
  marked `reviewed` driver-side, so a duplicate S packet cannot double-count.
- Inbox: kind `S` needs its own faction check on fields[4] (the default
  `fields[3]` check does not fit the S layout); version check as usual;
  whisper-only dispatch.
- No schema bump: `reviewed`/`rating` live on the request records, which
  are not field-sanitized (the `paidAt` precedent), and are validated on
  read (DECISIONS.md).
- Global count and average only; no per-city ratings (logged decision).

## Implementation notes

- `Services.SendReview(rating)` / `Services.HandleReview(sender, fields)`
  in `Services/PortalServices.lua`; the rating is re-validated 1-5 on both
  sides.
- Rate row built in the Find tab's free band (stars at y=-505, 20px, ending
  at the content bottom -524); gating in `UI:RefreshFind`.
- Tests: four network tests (round-trip with stats, invalid/premature
  refusal, unmatched counted-not-attributed, cross-faction drop) and two UI
  tests (end-to-end rate through the window, rate-row state machine).
- The MUB-33 stats tab already renders "Reviews received: N (avg X/5)".