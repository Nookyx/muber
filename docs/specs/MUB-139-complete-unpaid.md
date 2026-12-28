# MUB-139: complete a ride and show unpaid bookings

Status: **in progress**. Design decided: option 2 minus the payment
reminder whisper (dropped by the maintainer: cancel and the Paid/Unpaid
marker cover it, and an automatic nag adds timer state for no new
capability). No old-client compatibility is required: this is a beta
with no installed base, so the wire may break.

## Requirement

A ride should have an end state. A driver should be able to mark an
accepted ride complete, a rider should learn that the ride is done,
and both sides should be able to see whether payment has been
confirmed.

## Grounded current behavior

- `Accepted` is terminal. `Bookings.ReplyToRequest`
  (`Services/Bookings.lua:332`) moves a record to `Accepted` or
  `Declined` on delivery; nothing ever moves it further.
- Offer Rides shows only `New` requests (`PendingIncoming`,
  `Services/PortalServices.lua:553`), so an accepted ride is
  invisible after acceptance.
- Payment is heuristic: `Bookings.OnPlayerMoney`
  (`Services/Bookings.lua:234`) diffs `GetMoney()` and
  `BestPaymentMatch` (`Services/Bookings.lua:185`) credits an
  `Accepted` booking when the delta is within 50% to 150% of the
  price, setting `paidAt`. `paidAt` is never rendered in the UI; it
  exists only in the payment tests.
- The rating flow (`Bookings.SendReview`, `Services/Bookings.lua:402`)
  already offers stars for `Accepted` unreviewed outgoing rides, but
  nothing tells the rider the ride is finished.

## Design options

1. Local completion only. A Complete button on the driver's active
   ride sets local status `Completed`; no packet. Rider learns
   nothing new, so the rating prompt still appears only from the
   existing accepted-ride queue.
2. Completion packet (decided). Driver marks complete; a
   whisper-only packet to the rider moves the outgoing record to
   `Completed` and prompts the rating row. Payment visibility is
   local: render `paidAt` as a Paid / Unpaid marker on active rides
   on both sides. No payment-reminder whisper: the driver already
   has manual cancel, and an automatic nag adds a timer and a
   one-shot flag for no new capability.
3. Completion inferred from payment only. A ride completes when
   `paidAt` is set. Rejected: free rides (price 0) never trigger the
   money watcher, and the heuristic can miss or mis-credit.

Completion depends on the active-ride lifecycle from MUB-137 and
MUB-138; unpaid display can ship independently of the packet.

## Wire and schema impact

- One new whisper-only completion kind `E`, `{E, version, portalCode}`,
  added to `MIN_FIELDS` and `VALID_KINDS` and gated in the Inbox on a
  live `Accepted` outgoing ride for the sender (the driver), mirroring
  the `C` gate. `ProtocolVersion` bumps from `2` to `3`: a mixed pair
  drops all traffic instead of half-applying it. Breaking, by
  decision: this is a beta with no installed base.
- No saved-variables change beyond existing request records gaining
  a `Completed` status value. The rating queue widens from `Accepted`
  to `Accepted` or `Completed`, so completing a ride never closes
  the rating prompt before the rider has used it.
- Paid/Unpaid markers render only for paid rides (accepted total
  above 0): a free ride never sets `paidAt`, so marking it Unpaid
  would be wrong. Paid rides show `Paid` once `paidAt` is set and
  `Unpaid` until then, on the driver's Accepted rows and the rider's
  latest-request line.

## Test plan

- Driver completes an accepted ride: driver and rider records move
  to `Completed`; the rider's rate row offers that ride.
- A free (price 0) ride completes without any money event.
- Unpaid marker shows until `paidAt` is set, then flips to Paid;
  a free ride shows no marker.
- Completing a record that is not `Accepted` is refused.
- A stale completion packet from a stranger changes nothing.
- Failing test first for the completion round-trip; both gates green.

## Gates

`lua5.1 tools/check.lua` and `lua5.1 tests/run.lua`.
In-game proof: two-client complete flow, free-ride completion, and
the unpaid marker flipping on a real trade.
