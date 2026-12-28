# MUB-144: rating riders

Status: **open**. Design decided: request-time self-report, always
on, no opt-in or opt-out toggle. Implementation has not started.

## Requirement

After a completed ride, a driver should be able to rate the rider
1 to 5, and the rider's average rating should be visible to the
driver they request from. The rating must be visible regardless of
how long ago the rider was last seen online.

## Decided design

There are two packets, and no change to presence.

1. Driver to rider: a new whisper-only kind, for example `T`
   `{T, version, rating, faction}`. The driver sends it after the
   ride, gated on an `Accepted`, unreviewed incoming record for the
   recipient, mirroring the `A`/`N` gate on `HasPendingOutgoing`
   (`Core/Net/Inbox.lua:34-38`) in reverse. One rating per ride,
   marked reviewed only when the send is accepted, mirroring
   `Bookings.SendReview` (`Services/Bookings.lua:583`).
2. Rider side: the rider matches the sender against their outgoing
   `Accepted` record for that mage, marks it reviewed, and bumps
   `rider.reviewsReceived` and `rider.reviewPoints` (new counters
   under `stats.rider`, sanitized in `Core/Database.lua`). The
   average is computed the way `RatingWire` computes the driver
   average (`Core/Net/Beacons.lua:65-72`).
3. Rider to driver: the rider appends their own average and count
   as trailing fields on the `R` request packet itself, whenever
   they have at least one rating. The rating arrives with the
   request, to exactly the driver being asked, regardless of
   presence freshness or logout history. No presence entry, no
   directory, no cache, and no persistence problem: every request
   carries the current average.
4. Display: Offer Rides request rows currently render name,
   destination, price and total (`UI/PortalsTab.lua:807-809`). A
   rating suffix appears there from the request fields, and
   Statistics shows the rider's own rating received. No rating is
   shown when the rider has no reviews; absence means unrated, not
   zero.

Always on means the `T` packet is sent after every ride and the
`R` fields are included whenever the rider has reviews. There is
no setting for this. The exposure is narrower than a presence
broadcast would be: only a driver the rider actually requests from
ever sees the rating, and only at request time, as an average and
a count, with no per-driver breakdown and no text.

## Grounded current behavior

- Driver rating is the model to mirror. The rider rates 1 to 5
  through `Bookings.SendReview` (`Services/Bookings.lua:583`):
  only the newest `Accepted`, unreviewed outgoing ride, whisper-only
  `S` packet, marked reviewed only when the send is accepted.
- `Bookings.HandleReview` (`Services/Bookings.lua:622`) matches the
  sender by name key against an `Accepted`, unreviewed incoming
  record, then bumps `driver.reviewsReceived` and
  `driver.reviewPoints` and marks the record reviewed, so a
  duplicate packet cannot double-count.
- The driver average rides in the `D` beacon as field 11, the count
  as field 12 (`Core/Net/Beacons.lua:104-118`), and is parsed into
  `listing.rating` and `listing.ratingCount`
  (`Services/PortalServices.lua:189-190`). The rating persists in
  the driver's saved `stats.driver` counters, so it survives any
  logout; only the peer-side listing expires (150 seconds on the
  channel, 660 seconds by whisper).
- The request packet `R` takes fields 1 to 5 for kind, version,
  portal code, price, and faction, field 6 for the Muber Eats
  flag, and fields 7 and 8 for the quoted food and water prices
  when eats are requested (`Services/Bookings.lua:449-459`,
  parsed at `Services/Bookings.lua:91-108`). There is no rider
  rating field, and `Protocol.MIN_FIELDS` lists `R = 5`
  (`Core/Protocol.lua:38`).
- `Protocol.Pack` caps each field at 64 bytes after field 2 and
  rejects packets over 250 bytes (`Core/Protocol.lua:23-34`).

## Wire and schema impact

- New whisper-only kind `T`, added to `VALID_KINDS` and `MIN_FIELDS`.
  `S` must not be reused in reverse: `HandleReview` matches the
  sender against the receiver's incoming records, so a driver
  sending `S` to a rider would be ignored by the rider's handler.
  Unknown kinds are already dropped by `Inbox`, so older clients
  ignore `T` without error. State the compatibility decision
  explicitly at implementation time.
- `R` gains trailing fields 9 and 10, the rider average and
  count, after fields 6 to 8 for the Muber Eats flag and quoted
  prices. The rider request note that once claimed field 7 is
  dropped (MUB-140), and fields 7 and 8 are the eats quotes, so
  no note placeholder exists. When the rating rides without
  eats, fields 6, 7, and 8 ride as empty placeholders so fields
  9 and 10 stay contiguous, since `Protocol.Pack` packs to the
  last field (`Core/Protocol.lua:28`). `MIN_FIELDS` for `R`
  stays 5; the rating is optional, and an unrated request
  carries no trailing fields.
  A rating sent to an older driver is ignored by that driver,
  which is acceptable for one release cycle.
- No presence change: `H` stays at seven fields, and `NS.PresenceTTL`
  (15 minutes) is irrelevant to rider ratings. No setting is added.
- Saved variables: additive `rider.reviewsReceived` and
  `rider.reviewPoints` counters under `stats.rider` in
  `Core/Constants.lua` defaults and `Core/Database.lua` sanitization,
  plus a rating value on incoming request records for display.

## Rejected designs

- Shared rating through presence (`H` fields 8 and 9). The rating
  would vanish after 15 minutes of silence and a driver who had
  never heard from the rider would see nothing on the first
  request, which is the only moment it matters.
- Gossip reputation. In this codebase gossip is the `K` packet
  (`Discovery.SendGossip`, `Core/Net/Discovery.lua:550-590`): a
  client forwards up to 8 freshly heard names, and received names
  become unverified candidates only, trusted only by answering a
  MUBER whisper. Relaying ratings about riders second-hand would
  break that: the receiver cannot tell who rated whom, a false or
  stale rating propagates with no retraction, and it contradicts
  the rule that only the sender of an event is trusted. The decided
  design is first-person self-report instead.
- Local-only driver-side ratings. Simpler, but the rating never
  reaches the driver who actually needs it, which is the point of
  the feature.

## Test plan

- A driver rates an accepted ride once; a duplicate rating packet
  does not double-count, and rating a ride that is not accepted or
  already rated is refused.
- The rider matches the rating by sender against the outgoing
  record, marks it reviewed, and the rider average updates in
  Statistics.
- A request from a rated rider carries fields 9 and 10; a request
  from an unrated rider carries neither, and a rated request
  without eats packs fields 6, 7, and 8 as empty placeholders.
- The request row shows the rating suffix; an unrated request
  shows none.
- The rating packet is sent after every ride and the `R` fields
  are included whenever the rider has reviews: no setting gates
  either.
- A rider who has been offline for days still shows their rating
  on the next request, because the rating travels with `R`.
- Failing test first for the one-rating-per-ride rule; both gates
  green.

## Gates

`lua5.1 tools/check.lua` and `lua5.1 tests/run.lua`.
In-game proof: two-client ride, driver rates the rider, rider's
next request shows the average, and a rating survives a logout
longer than the presence TTL.
