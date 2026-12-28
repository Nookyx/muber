# MUB-137: driver busy state and capacity

Status: **open**. Design not decided; options below carry a recommendation.

## Requirement

A driver who has accepted a ride should not look identical to a driver
who is idle. Riders should be able to tell a busy driver apart, and a
driver should be able to limit how many rides they hold at once.
Accepted rides should stay visible on My Portals after acceptance.

## Grounded current behavior

- Availability is one boolean, `MuberDB.online`, set by
  `Services.SetOnline` (`Services/PortalServices.lua:205`).
- `Bookings.ReplyToRequest` (`Services/Bookings.lua:332`) accepts any
  `New` request; `HandleIncomingRequest` (`Services/Bookings.lua:91`)
  checks faction, portal, learned state and throttle, but never counts
  existing accepted rides.
- The `D` beacon (`Core/Net/Beacons.lua:74`, `BuildBeacon`) carries
  faction, version, channel flag, zone, the price summary, and the
  additive tail (food, water, note, rating, rating count). There is no
  busy or capacity field.
- Accepted requests disappear from the UI: My Portals renders only
  `PendingIncoming()`, which filters to status `New`
  (`Services/PortalServices.lua:553`, `UI/PortalsTab.lua:548`).

## Design options

1. Advisory busy flag only. Accepting sets a busy flag on the beacon;
   riders see a Busy badge but can still request. No enforcement.
   Lowest risk, but a rider can still send a request the driver
   ignores.
2. Busy flag with a concurrent-ride cap (recommended). Accepting sets
   busy; when the number of active (accepted, not completed or
   cancelled) rides reaches the cap, new requests are answered
   `Unavailable` with reason `Driver is busy`. Default cap 1, settable
   to 1 to 3. Busy clears automatically when the last active ride
   completes, is cancelled, or expires.
3. Manual busy toggle only, with no automatic state. Simple, but the
   driver has to remember to flip it, which is the failure this
   ticket exists to remove.

Recommendation: option 2, rate 8/10. Option 1 is the fallback if a
hard cap proves wrong in playtest (for example, if a shared portal
legitimately serves two riders at once).

## Wire and schema impact

- Additive field on the `D` beacon for the busy flag, after field 12,
  following the rating tail pattern in `Core/Net/Beacons.lua:104-118`.
  Older clients ignore it. No protocol version bump if the field is
  purely additive; state that explicitly at implementation time.
- A saved setting for the concurrent-ride cap, default 1. Additive
  saved-variables field under `settings`; `Database.Initialize`
  sanitizes it into 1..3.
- Active rides need a completed or cancelled state on incoming
  records, which this ticket shares with MUB-138 and MUB-139.

## Test plan

- Beacon carries the busy flag only while an accepted ride is active;
  clearing the last active ride removes it on the next beacon.
- With cap 1, a second request while one ride is active gets
  `Unavailable` / `Driver is busy` and no `New` record.
- With cap 3, three accepts succeed and the fourth is refused.
- My Portals shows accepted rides in an active section; completing or
  cancelling removes them.
- Failing test first for the capacity refusal; both gates green.

## Gates

`lua5.1 tools/check.lua` and `lua5.1 tests/run.lua`.
In-game proof: two-client accept flow with the busy badge and refusal.
