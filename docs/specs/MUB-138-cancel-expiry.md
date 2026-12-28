# MUB-138: cancel a request and expire requests during the session

Status: **awaiting confirmation**. Design decided by the maintainer:
option 1 with a protocol bump to `2`, minimal `C` shape, driver-only
`Accepted` cancel, delivery-confirmed state changes, and a single
300-second `RequestTTL` on the maintenance ticker.

## Requirement

A rider should be able to withdraw a pending request, and a driver
should be able to withdraw an accepted ride. Unanswered requests
should not linger for the whole session.

## Grounded current behavior

- There is no cancel kind. `Protocol.MIN_FIELDS`
  (`Core/Protocol.lua:38`) lists `H, G, V, D, X, Q, K, R, A, N, S`;
  `Inbox` dispatches `R` (request), `A` (accept), `N` (decline),
  `S` (review) by whisper (`Core/Net/Inbox.lua:150-155`).
- `Bookings.ReplyToRequest` (`Services/Bookings.lua:332`) only handles
  `New` incoming records. `UpdateOutgoing`
  (`Services/Bookings.lua:150`) only moves `Pending` or `Queued`
  outgoing records.
- Expiry happens only on login: `Database.Initialize` converts
  incoming `New` and outgoing `Pending` records to `Expired`
  (`Core/Database.lua:167-174`). During a session nothing ages out.
- Request pools are capped at `NS.RequestLimit` (25) by
  `TrimRequests` (`Services/Bookings.lua:66`), which drops the oldest
  records silently.

## Design options

1. New whisper-only cancel kind (recommended), for example `C` with
   fields `{C, version, portalCode, reason}`. Rider cancels a
   `Pending` request; driver cancels an `Accepted` ride. Inbox gates
   on a live booking with the sender, mirroring the `A`/`N` gate on
   `HasPendingOutgoing` (`Core/Net/Inbox.lua:34-38`).
2. Reuse `N` with reason `Cancelled`. No new kind, but a decline and
   a cancellation are different events and sharing the packet invites
   mis-handling (a rider's outgoing record would read `Declined`).
3. Local-only cancel: change local state, no packet. The other side
   would still show the request until its own expiry.

Recommendation: option 1, rate 8/10. Expiry should be independent of
cancellation: a session TTL (proposed 300 seconds for `New` and
`Pending` records, open for tuning) applied on the maintenance tick,
with a chat line only when the local player's own request expires.
`Accepted` records expire only through completion or cancellation,
never through the TTL.

## Wire and schema impact

- New kind `C`, whisper-only, added to `VALID_KINDS` and `MIN_FIELDS`.
  `ProtocolVersion` bumped from `1` to `2`: a mixed pair drops all
  traffic instead of half-applying it (a stale client would otherwise
  silently ignore `C`). Breaking, by decision: this is a beta with no
  installed base.
- No saved-variables change beyond the existing request records
  gaining a `Cancelled` status value.

## Test plan

- Rider cancels a pending request: driver side drops the `New`
  record; rider side shows `Cancelled`.
- Driver cancels an accepted ride: rider side moves from `Accepted`
  to `Cancelled`; a pending rating for that ride is not offered.
- Cancel for an unknown or settled booking is ignored.
- A `Pending` request past the TTL becomes `Expired` during the
  session, not only after a reload.
- Failing test first for the cancel round-trip; both gates green.

## Gates

`lua5.1 tools/check.lua` and `lua5.1 tests/run.lua`.
In-game proof: two-client cancel in both directions and a TTL expiry.
