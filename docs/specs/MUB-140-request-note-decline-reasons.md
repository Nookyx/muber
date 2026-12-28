# MUB-140: rider request note and decline reasons

Status: **open**. Design not decided; options below carry a recommendation.

## Requirement

A rider should be able to say a few words with a request, and a
driver should be able to say why a request was declined, instead of
the rider receiving a bare `Driver declined`.

## Grounded current behavior

- The request packet `R` is `{R, version, portalCode, price, faction}`
  plus optional field 6 for Muber Eats (`Services/Bookings.lua:307-308`).
  There is no rider note field.
- Declines send `{"N", version, portalCode, "Driver declined"}`
  (`Services/Bookings.lua:351`), and `UpdateOutgoing`
  (`Services/Bookings.lua:150`) prints whatever reason arrives.
  Unavailable responses use free-text reasons from
  `SendUnavailable` (`Services/Bookings.lua:79-82`).
- `Protocol.Pack` caps each field at 64 bytes after field 2 and
  rejects packets over 250 bytes (`Core/Protocol.lua:23-34`).
  `Util.SanitizeNote` (`Core/Util.lua:372`) already caps and
  collapses free text at `NS.NoteMaxChars` (48).

## Design options

1. Rider note as additive field 7 on `R`, sanitized to 48 characters
   like the driver note; decline reasons as a fixed code set in
   field 4 of `N` (recommended). Codes: `Busy`, `Wrong zone`,
   `No runes`, `Changed mind`, `Other`, mapped to display text on
   the rider side. Free-text decline reasons are not allowed, so a
   decline cannot carry abuse or spam.
2. Free-text decline reasons like the request note. More expressive,
   but a decline becomes a chat-like channel with no moderation.
3. Both texts as plain-chat whispers instead of protocol fields.
   Rejected: protocol fields keep the decline correlated with the
   booking, and plain-chat whispers are the courtesy layer only.

Recommendation: option 1, rate 8/10. The rider note displays in the
Offer Rides request row and in the accept whisper's context; it is
never stored beyond the request record.

## Wire and schema impact

- Additive trailing field 7 on `R` (no placeholder needed, it is
  last). Decline reason values change from one fixed string to a
  small code set; older clients display the raw code, which is
  acceptable for one release cycle. State the compatibility note
  explicitly at implementation time.
- No saved-variables change; the note lives on the request record.

## Test plan

- A request with a note round-trips; an over-long note is truncated
  to 48 characters; a malformed note never sinks the request.
- Each decline code renders its display text on the rider side and
  no free text reaches the wire.
- A decline with an unknown code falls back to a generic message.
- Failing test first for the note round-trip; both gates green.

## Gates

`lua5.1 tools/check.lua` and `lua5.1 tests/run.lua`.
In-game proof: two-client request with a note and a coded decline.
