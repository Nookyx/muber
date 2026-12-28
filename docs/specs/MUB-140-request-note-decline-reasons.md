# MUB-140: decline reasons

Status: **awaiting confirmation**. The rider request note was
dropped; decline reasons remain. The picker is decided: Decline
opens a reason menu. Implemented and offline-tested; the driver
side is confirmed on 0.20.1-beta.15 and the rider-side print is
still outstanding (VERIFICATION.md section 33).

## Requirement

A driver should be able to say why a request was declined, instead
of the rider receiving a bare `Driver declined`.

## Grounded current behavior

- Declines send `{"N", version, portalCode, "Driver declined"}`
  (`Services/Bookings.lua:584-589`), and `UpdateOutgoing`
  (`Services/Bookings.lua:166-182`) stores and prints whatever
  reason arrives.
- Automatic refusals already use specific free-text reasons from
  `SendUnavailable` (`Services/Bookings.lua:79-82`): different
  faction, destination not available for the faction, driver
  offline, no runes, and portal not listed. Only the manual
  decline is opaque.
- `Protocol.Pack` caps each field at 64 bytes after field 2 and
  rejects packets over 250 bytes (`Core/Protocol.lua:23-34`).
  `MIN_FIELDS` lists `N = 4` (`Core/Protocol.lua:38`).
- The request packet `R` takes fields 1 to 5 for kind, version,
  portal code, price, and faction, field 6 for the Muber Eats
  flag, and fields 7 and 8 for the quoted food and water prices
  when eats are requested (`Services/Bookings.lua:497-525`,
  parsed at `Services/Bookings.lua:91-108`). There is no rider
  note field, and none is planned.

## Design

Fixed code set in field 4 of `N`, chosen by the driver at decline
time. Codes: `Busy`, `Wrong zone`, `No runes`, `Changed mind`,
`Other`. The rider side maps each code to display text; an unknown
code falls back to a generic message. Free-text decline reasons
are not allowed, so a decline cannot carry abuse or spam.

Picker: the Decline button stays a plain button, and clicking it
opens a `MenuUtil` context menu with one entry per code, following
the guarded context-menu pattern in `UI/Widgets.lua:65-72` (used
by the Find-tab row at `UI/FindRows.lua:66-68`).
Picking an entry declines with that code. The handler is rewired
on every refresh like Accept, so no stale row closure is possible,
and the row geometry is untouched. Without
`MenuUtil.CreateContextMenu`, Decline falls back to a plain
decline with the `Other` default, so it never becomes a dead
button. The code list lives once in `Core/Constants.lua` as
`{ code, display }` pairs, mirrored onto `Constants`, so the UI
menu and the service validation cannot drift apart.

`Bookings.ReplyToRequest(requestOrIndex, accept, reasonCode)`
validates the code against that list and defaults a missing or
invalid code to `Other`; the `Services.ReplyToRequest` wrapper
forwards the third argument. `/muber decline <n>` carries no code
and uses the `Other` default unchanged.

Automatic `SendUnavailable` reasons are unchanged by this ticket:
they are system facts, not driver-chosen explanations.

Rejected designs:

1. Free-text decline reasons. More expressive, but a decline
   becomes a chat-like channel with no moderation.
2. Plain-chat whisper instead of the `N` field. Rejected: the
   packet keeps the decline correlated with the booking, and a
   whisper is skipped during chat lockdown while the packet goes
   through the outbox.
3. Persistent per-row dropdown. The shared dropdown is 25px tall
   in a 22px row, every pending row would carry extra chrome,
   and a missing `MenuUtil` would leave Decline dead.
4. Two-step inline selection. Turning the row into a pick-then-
   confirm state machine risks accidental declines and refresh
   churn.
5. Always sending `Busy`. One click, but it defeats the point of
   the ticket.

Recommendation: fixed codes with a context-menu picker, rate
7/10. The value is actionable feedback (retry later versus pick
another driver); the cost is one extra click to choose a reason.

## Wire and schema impact

- No change to `R`. The earlier rider-note claim on field 7 is
  obsolete: fields 7 and 8 are the quoted Muber Eats prices, and
  the note is dropped, so that reservation is gone entirely. The
  next free trailing field on `R` is 9, which MUB-144 reserves
  for the rider rating average and count.
- Decline reason values in field 4 of `N` change from one fixed
  string to a small code set. Older clients print the raw code
  through `UpdateOutgoing`, which is readable, and this is
  acceptable for one release cycle. State the compatibility note
  explicitly at implementation time.
- No saved-variables change; the reason is stored on the existing
  outgoing request record.

## Test plan

- Each decline code renders its display text on the rider side,
  and no free text reaches the wire.
- A decline with an unknown code falls back to a generic message.
- A coded decline updates the outgoing record to `Declined` with
  the mapped reason.
- Clicking Decline records one context-menu entry per code, and
  picking an entry sends that code on `N`; without
  `MenuUtil.CreateContextMenu` the button declines with `Other`.
- `SendUnavailable` reasons are unchanged.
- Failing test first for the code mapping; both gates green.

## Gates

`lua5.1 tools/check.lua` and `lua5.1 tests/run.lua`.
In-game proof: two-client request with a coded decline.
