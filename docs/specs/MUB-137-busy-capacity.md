# MUB-137: accepted rides stay visible, grouped by portal

Status: **awaiting confirmation**. Design decided: visibility only,
grouped by destination, one line per accepted rider, eats/total
snapshotted at acceptance. Implemented offline; in-game proof
outstanding.

## Requirement

Accepted rides should stay visible on My Portals after acceptance, so a
driver can see who they have promised a portal to and cast for the
right destination. A driver who has accepted a ride is not busy: one
cast serves the whole group, so accepting must not lock out further
requests.

Each accepted rider's line also shows the price to be paid and whether
Muber Eats were booked, and if so which ones (food, water, or both).
Grouping is by destination, but the detail is per rider: portal price
and eats vary per request, so a group cannot be collapsed into one
aggregate line without losing who owes what.

## Why the original design is retired

The original design (busy flag on the `D` beacon, concurrent-ride cap
default 1, `Unavailable` / `Driver is busy` refusal) assumed one rider
per ride. That premise is wrong for portals:

- A portal lasts a minute and a whole raid of 39 other people can go
  through it. The batch unit is the portal cast, not the rider.
- Accepting invites the rider and leaves casting manual
  (`Services/Bookings.lua:332`, `ReplyToRequest`). Accepting ten riders
  for the same destination is one cast; accepting one rider for each of
  six destinations is six serial casts, which the driver sequences by
  casting, not by refusing requests.

So the busy flag and the ride-count cap are dropped, not tuned. A
cap of 1 refuses a raid; a cap of 40 would never refuse anything and
would only add a setting and a wire field for no effect.

## Grounded current behavior

- Availability is one boolean, `MuberDB.online`, set by
  `Services.SetOnline` (`Services/PortalServices.lua:205`).
- `Bookings.ReplyToRequest` (`Services/Bookings.lua:332`) accepts any
  `New` request and invites that rider; it never counts existing
  accepted rides.
- `HandleIncomingRequest` (`Services/Bookings.lua:91`) checks faction,
  portal, learned state and throttle, but never counts existing
  accepted rides.
- The `D` beacon (`Core/Net/Beacons.lua:74`, `BuildBeacon`) carries
  faction, version, channel flag, zone, the price summary, and the
  additive tail (food, water, note, rating, rating count). No busy or
  capacity field exists, and none should be added.
- Accepted requests disappear from the UI: My Portals renders only
  `PendingIncoming()`, which filters to status `New`
  (`Services/PortalServices.lua:553`, `UI/PortalsTab.lua:749`).
  Accepted records do persist in `MuberDB.incoming`; they are just
  never rendered.
- Overload controls already exist without a cap: the driver can decline
  a request, or go offline. The incoming pool is bounded by
  `NS.RequestLimit` (25) in `TrimRequests`.
- An incoming record stores only `customer`, `portalCode`, `price`
  (the advertised portal price at request time) and `muberEats`
  (`"F"`, `"W"`, `"FW"` or absent), per `HandleIncomingRequest`.
  There is no stored eats-price or total snapshot. The pending request
  row renders eats and the total from the driver's *current*
  `Services.EatsPrice` (`UI/PortalsTab.lua:777-804`), and the accept
  whisper computes the same total at delivery time
  (`Services/Bookings.lua:276`, `RequestTotal`). The decided design
  freezes the amount promised on accept: the accept delivery callback
  stores the computed total and eats prices on the record.

## Design options

1. Visibility only, grouped by destination (recommended, rate 8/10).
   Add an `ActiveIncoming()` reader next to `PendingIncoming()` that
   returns `Accepted` records. My Portals renders one line per accepted
   rider, first in the existing Requests band and grouped by
   `portalCode` (same-destination riders together, per-destination
   count visible from the grouping), each line carrying the
   same detail shape as a pending request row: rider name,
   destination, portal price, each booked Muber Eats with its price,
   and the total due, minus the Accept/Decline buttons. Grouping only
   orders the lines; it does not aggregate them, because price and
   eats differ per rider. No beacon field, no setting, no refusal,
   and no wire change. Riders see no Busy badge, because the driver
   is still available for other destinations and for more riders on
   the same one.
   Eats pricing on accepted lines is a snapshot at acceptance: the
   accept delivery callback stores the computed total and the booked
   eats prices on the record, so the line always shows the amount
   whispered on accept even if the driver's eats prices change
   afterwards. Accepted records written before the snapshot existed
   fall back to live `EatsPrice` rendering.
2. Visibility plus a distinct-destination cap (rate 5/10). As option 1,
   plus a setting limiting how many different destinations can hold
   accepted rides at once, refusing a new destination with
   `Unavailable` when it is reached. Addresses serial-cast overload,
   but invents an arbitrary limit (any value 2 to 6 is a guess), adds
   a setting and a refusal path, and blocks a driver who plans to cast
   sequentially. Only worth revisiting if playtest shows drivers
   accepting destinations they never cast for.
3. Busy flag with a concurrent-ride cap, default 1 (rate 1/10,
   retired). The original design. Refuses the second rider of a raid
   on a portal that holds 39.
4. Manual "portal open" state (rate 3/10, out of scope). The driver
   marks a cast as open and the beacon advertises it, so riders can
   join the running cast without a request. A genuinely new
   request-free flow; not a repair of this ticket, and it should get
   its own ticket if wanted.

## Wire and schema impact

- No `D` beacon field and no protocol version bump under option 1.
  `Accepted` already persists. The snapshot adds additive fields on
  accepted incoming records only, set once at acceptance; older
  records without them fall back to live pricing.
- Removal from the accepted lines follows the lifecycle tickets:
  decline already removes a record from `New`; cancel (MUB-138) and
  completion (MUB-139) remove it from `Accepted`. This ticket renders
  `Accepted` records; it does not invent their exit states.

## Downstream effects

- MUB-139 completion stays per rider (payment and rating are per
  person), even though the cast is shared; grouping by destination
  makes completing a batch quicker. MUB-139's dependency on this
  ticket becomes "accepted rides are visible", not "busy clears".
- MUB-138's rule that `Accepted` records never expire by TTL matters
  more now, since a driver can hold many accepted rides. Unchanged
  here; flagged so the TTL work does not reintroduce a busy-like
  expiry.

## Test plan

- Accepting two riders for the same portal leaves both `Accepted` and
  both returned by the new active reader, grouped under one
  destination count.
- Accepting riders for different portals leaves all of them active;
  no request is refused for capacity.
- The `D` beacon is unchanged by an active accepted ride (no new
  field, same signature as before the accept).
- My Portals renders accepted lines first in the Requests band with
  the destination grouping; a bounds assertion keeps them inside the
  tab and disjoint from neighbouring rows.
- An accepted rider with `muberEats = "FW"` shows food and water with
  prices and the portal-plus-eats total; one without the flag shows
  no eats and a total equal to the portal price; a zero total renders
  FREE.
- Changing the driver's eats price after acceptance does not change
  the shown total or eats prices; an accepted record without a
  snapshot falls back to live `EatsPrice` rendering.
- Failing test first for the active reader, the grouping and the
  per-rider detail; both gates green.

## Gates

`lua5.1 tools/check.lua` and `lua5.1 tests/run.lua`.
In-game proof: two-client accept flow showing two riders for one
destination in the Requests band, and a second destination
accepted without any busy refusal.
