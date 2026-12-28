# MUB-139: complete a ride and show unpaid bookings

Status: **open**. Design not decided; options below carry a recommendation.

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
2. Completion packet (recommended). Driver marks complete; a
   whisper-only packet to the rider moves the outgoing record to
   `Completed` and prompts the rating row. Payment visibility is
   local: render `paidAt` as a Paid / Unpaid marker on active rides
   on both sides, plus one polite payment-reminder whisper from the
   driver if an accepted ride stays unpaid past a tunable delay
   (proposed 5 minutes, open for tuning).
3. Completion inferred from payment only. A ride completes when
   `paidAt` is set. Rejected: free rides (price 0) never trigger the
   money watcher, and the heuristic can miss or mis-credit.

Recommendation: option 2, rate 8/10. Completion depends on the
active-ride lifecycle from MUB-137 and MUB-138; unpaid display can
ship independently of the packet.

## Wire and schema impact

- One new whisper-only completion kind, or reuse of an existing kind
  only if the gating stays unambiguous. Verify against
  `Core/Protocol.lua:38` and `Core/Net/Inbox.lua:150-155` at
  implementation time and state the compatibility decision.
- No saved-variables change beyond existing request records gaining
  a `Completed` status value.

## Test plan

- Driver completes an accepted ride: driver and rider records move
  to `Completed`; the rider's rate row offers that ride.
- A free (price 0) ride completes without any money event.
- Unpaid marker shows until `paidAt` is set, then flips to Paid;
  the payment reminder fires once, not repeatedly.
- Completing a record that is not `Accepted` is refused.
- Failing test first for the completion round-trip; both gates green.

## Gates

`lua5.1 tools/check.lua` and `lua5.1 tests/run.lua`.
In-game proof: two-client complete flow, free-ride completion, and
the unpaid marker flipping on a real trade.
