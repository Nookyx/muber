# MUB-144: rating riders

Status: **open**. Design decided: request-time self-report, always
on, no opt-in or opt-out toggle. Implementation has not started.
Re-verified against current code: the wire and storage design still
holds; the display layer has moved since the first draft (see
"Display" below). Decided since: the `reviewSkipped` mirror, the
average-only suffix, the third collapsible `Completed` group
rating placement with a Rate menu, and folding a `Completed`-only Remove plus
status-aware trimming and terminal TTL cleanup into this issue
(see "Record retention"). Implementation has not started.

## Requirement

Once a ride is Accepted or Completed, a driver should be able to
rate the rider 1 to 5, and the rider's average rating should be
visible to the driver they request from. The rating must be visible
regardless of how long ago the rider was last seen online.

## Decided design

There are two packets, and no change to presence.

1. Driver to rider: a new whisper-only kind, for example `T`
   `{T, version, rating, faction}`. The driver sends it once the
   ride is `Accepted` or `Completed`, gated on an unreviewed
   incoming record for the recipient. The send side mirrors
   `Bookings.SendReview` (`Services/Bookings.lua:689`): scan the
   incoming records newest-first (insertion order at the head of
   the list) and take the first `Accepted` or `Completed`,
   unreviewed record. A row-bound control must instead rate its
   own record: with several unrated rides, a newest-first scan
   would rate a different rider than the row the driver clicked.
   The receive side mirrors
   `Bookings.HandleReview` (`Services/Bookings.lua:728`). One
   rating per ride, marked reviewed only in the send's `onDone`
   callback on an accepted transmit (`Core/Net/Transport.lua`
   fires `onDone` only when the transmit is accepted; a plain
   `SendWhisper` return of true only means queued). Whether a
   `target offline` failure sets a `reviewSkipped` flag on the
   record, as `SendReview` does at `Services/Bookings.lua:710-714`,
   is decided: mirror `reviewSkipped`. A `target offline` failure
   drops the pending rating permanently instead of leaving the
   ride retryable. Ordering assumption (decided): the rider's
   match requires an `Accepted` or `Completed` outgoing
   record, so a `T` that arrives before the accept packet
   lands is dropped and not retried, since the driver's
   record is already marked reviewed; this rare loss is
   accepted rather than matching still-`Pending` requests,
   which could rate a ride the driver cancels before
   casting it.
2. Rider side: the rider matches the sender against their outgoing
   `Accepted` or `Completed` record for that mage, marks it
   reviewed, and bumps `rider.reviewsReceived` and
   `rider.reviewPoints` (new counters under `stats.rider`,
   sanitized in `Core/Database.lua`). The average is computed the
   way `RatingWire` computes the driver average
   (`Core/Net/Beacons.lua:66-73`) as one decimal (`%.1f`), but
   `RatingWire` is a local function hard-coded to `stats.driver`,
   so the rider side needs its own rider-section variant, not a
   call into `Beacons`. Whether the rider-side `BumpStats` calls
   pass a portal code (as the driver side does at
   `Services/Bookings.lua:735-736`, which also writes unsanitized
   per-city extras) or omit it for a global-only counter is an
   implementation detail; only the global counters feed the
   average.
3. Rider to driver: the rider appends their own average and count
   as trailing fields on the `R` request packet itself, whenever
   they have at least one rating. The rating arrives with the
   request, to exactly the driver being asked, regardless of
   presence freshness or logout history. No presence entry, no
   directory, no cache, and no persistence problem: every request
   carries the current average.
4. Display: Offer Rides request rows live in
   `UI/OfferRequests.lua` (split out of `UI/OfferRidesTab.lua`, which
   is now 771 lines), rendered by `RequestLineText`
   (`UI/OfferRequests.lua:172-242`): rider name, destination,
   portal price, Muber Eats notes, total, and a Paid/Unpaid suffix
   on accepted rows. The rating suffix appears there from the
   stored request fields, on both `New` (pending) and `Accepted`
   rows, since both render the same record. The suffix is the
   one-decimal average only (decided), following the Find
   precedent at `UI/RequestRideTab.lua:597`; the count still rides in
   field 10 but is not shown on the row. No rating is shown when the rider
   has no reviews; absence means unrated, not zero. The buttons
   chain off the label's measured right edge
   (`UI/OfferRequests.lua:295-297`), so a suffix pushes Cancel
   and Complete right rather than overlapping them; a bounds
   assertion in `tests/ui_bounds_test.lua` must prove the pushed
   buttons stay inside the row. Statistics (`UI/StatisticsTab.lua`)
   currently shows no rider reviews line at all: the rider
   column tops out at exactly the `STATS_LABELS_PER_COLUMN = 12`
   pool (4 base rows, plus acceptance rate, plus a per-city
   header and 6 city rows). Decided: raise
   `STATS_LABELS_PER_COLUMN` to 13 and add the rider reviews
   line as the first rider row, mirroring the driver line
   ("Reviews received: N (avg X.X/5)", or "Reviews
   received: 0" with no reviews), so no per-city row drops. The driver-side rating control is not yet placed:
   accepted rows currently carry only Cancel and Complete
   (`UI/OfferRequests.lua:306-314`, 72x16 each, Complete
   chained 8px right of Cancel), and `Completed` incoming rides
   are not rendered at all - `Services.ActiveIncoming` only
   returns `Accepted` records (`Services/PortalServices.lua:672-678`)
   - unlike the rider side, where the rate row scans both
   `Accepted` and `Completed` outgoing rides
   (`UI/RequestRidePanel.lua:456-466`). The record itself
   survives completion in `MuberXDB.incoming` (only trimmed past
   `RequestLimit` on insert), so the data predicate can match
   `Completed` rides; the UI surface cannot. The asymmetry
   with the Request a Ride tab is structural, not a data difference:
   the rider's rate row is a separate section below the
   request box that scans `MuberXDB.outgoing`, so it still
   shows after the driver completes the ride and flips the
   outgoing record to `Completed`
   (`Services/Bookings.lua:348-352`). The driver's requests,
   by contrast, are a status-filtered list: clicking Complete
   flips the record to `Completed` and the row vanishes on
   the next refresh, before any rating control could be used.
   Placement decided: third collapsible `Completed` group
   with a Rate menu.
   An Accepted row carries Cancel, Complete, and a Rate
   button chained after Complete, following the
   `OpenDeclineMenu` pattern (`UI/OfferRequests.lua:123-135`):
   the menu offers 1/5 to 5/5 for that row's record, and the
   harness already models `CreateContextMenu` and the
   decline tests exercise it. After Complete, the row moves
   to a third collapsible `Completed` group (grouped by
   destination within the group, header `Completed (n)`
   counting unrated `Completed` only, collapse runtime-only
   like the other groups) and Cancel and Complete swap
   for Rate and Remove; a `Completed` row
   exits only when rated or removed. Rating an `Accepted`
   row hides only the Rate button (the record is marked
   reviewed in `onDone`, or `reviewSkipped` on a
   `target offline` failure); the row stays with Cancel
   and Complete until Complete flips it. Without `MenuUtil` the Rate button
   gives way to five inline stars (built with the row, shown
   exclusively), since a rating has no neutral fallback
   default the way Decline's `Other` does. Rejected
   alternatives: stars on Accepted rows only (Complete-first
   loses the rating), a non-collapsible separate Completed
   group (sparse, noise), a standalone Find-style rate row (no free row:
   29px to the content bottom in Modern, about 57px in
   Classic), a rate row inside the requests scroll (pushes
   request rows down, newest-only), a modal prompt on
   Complete (no dialog infrastructure or harness model), and
   a Rate entry in the rider name's whisper menu (poor
   discoverability). The control must not displace Cancel
   or Complete or burn a ride when a rating send fails.
   5. Record retention: a `Completed`-only Remove on the
   `Completed`-group row, plus status-aware trimming and terminal
   TTL cleanup of both lists. See "Record retention".
   6. Skip rating drivers: the rider-side rate row gains Skip
   and Skip all. See "Skip rating drivers".

Always on means the `T` packet is sent after every ride and the
`R` fields are included whenever the rider has reviews. There is
no setting for this. The exposure is narrower than a presence
broadcast would be: only a driver the rider actually requests from
ever sees the rating, and only at request time, as an average and
a count, with no per-driver breakdown and no text.

## Grounded current behavior

- Driver rating is the model to mirror. The rider rates 1 to 5
  through `Bookings.SendReview` (`Services/Bookings.lua:689`):
  only the newest `Accepted` or `Completed`, unreviewed outgoing
  ride (excluding `reviewSkipped` records), whisper-only `S`
  packet, marked reviewed only in the `onDone` callback on an
  accepted transmit, with a `target offline` failure setting
  `reviewSkipped` instead. `Services.SendReview` is the
  `PortalServices` forwarder (`Services/PortalServices.lua:755-757`);
  the reverse `T` flow needs matching forwarders.
- `Bookings.HandleReview` (`Services/Bookings.lua:728`) scans all
  incoming records (insertion order, newest first) for an
  `Accepted` or `Completed`, unreviewed record whose rider
  matches the sender by name key, then bumps
  `driver.reviewsReceived` and `driver.reviewPoints` and marks
  the record reviewed, so a duplicate packet cannot double-count.
- The driver average rides in the `D` beacon as field 11, the count
  as field 12 (`Core/Net/Beacons.lua:104-118`), and is parsed into
  `listing.rating` and `listing.ratingCount`
  (`Services/PortalServices.lua:274-275`). The rating persists in
  the driver's saved `stats.driver` counters, so it survives any
  logout; only the peer-side listing expires (150 seconds on the
  channel, 660 seconds by whisper).
- The request packet `R` takes fields 1 to 5 for kind, version,
  portal code, price, and faction, field 6 for the Muber Eats
  flag, and fields 7 and 8 for the quoted food and water prices
  when eats are requested (`Services/Bookings.lua:554-564`,
  parsed at `Services/Bookings.lua:91-108`). Fields 7 and 8 are
  only read when field 6 is a valid eats flag, and fields 6 to
  8 are only written when an eats flag is present, so rating
  fields 9 and 10 need their own unconditional parse and a
  placeholder-writing send branch. There is no rider rating
  field, and `Protocol.MIN_FIELDS` lists `R = 5`
  (`Core/Protocol.lua:38`).
- `Protocol.Pack` caps each field at 64 bytes after field 2 and
  rejects packets over 250 bytes (`Core/Protocol.lua:23-34`).

## Wire and schema impact

- New whisper-only kind `T`, added to `VALID_KINDS` with
  `MIN_FIELDS.T = 4`. `IsSameFactionPacket` needs a `T` branch
  checking field 4 against the local faction, like `S`; without
  it the fallthrough compares field 3 (the rating) to the faction
  code. Dispatch is a whisper-only branch like `S` in
  `Core/Net/Inbox.lua`, and the header comment there listing the
  whisper-only kinds needs `T` added. The handler matches the
  sender against outgoing records itself, so no
  `HasPendingOutgoing`-style inbox gate applies. `S` must not be
  reused in reverse: `HandleReview` matches the sender against
  the receiver's incoming records, so a driver sending `S` to a
  rider would be ignored by the rider's handler. Unknown kinds
  are already dropped by `Inbox`, so older clients ignore `T`
  without error. Compatibility is additive with no
  `ProtocolVersion` bump: `T` is unknown to older clients and
  extra `R` fields are ignored by older parsers, while
  `MIN_FIELDS` and the version check stay as they are. No
  transport priority change is needed: whisper sends default to
  priority 1 (`Core/Net/Transport.lua:219-223`).
- `R` gains trailing fields 9 and 10, the rider average and
  count, after fields 6 to 8 for the Muber Eats flag and quoted
  prices. The rider request note that once claimed field 7 is
  dropped (MUB-140), and fields 7 and 8 are the eats quotes, so
  no note placeholder exists. When the rating rides without
  eats, fields 6, 7, and 8 ride as empty placeholders so fields
  9 and 10 stay contiguous, since `Protocol.Pack` packs to the
  last field (`Core/Protocol.lua:28`). Fields 9 and 10 are
  parsed unconditionally (not gated on the eats flag), but
  stored on the record only when both are well-formed: the
  average numeric in (0, 5] and the count an integer of at
  least 1; otherwise neither is stored. `MIN_FIELDS` for `R`
  stays 5; the rating is optional, and an unrated request
  carries no trailing fields.
  A rating sent to an older driver is ignored by that driver,
  which is acceptable for one release cycle.
- No presence change: `H` stays at seven fields, and `NS.PresenceTTL`
  (15 minutes) is irrelevant to rider ratings. No setting is added.
  The rider counter lists in `Core/Constants.lua` defaults
  (`Core/Constants.lua:382-388`) and `Core/Database.lua`
  `StatsShape` (`Core/Database.lua:24`) currently hold only
  `requests`, `accepted`, `gold` and `muberEatsRequested`, so the
  two new counters are purely additive there.
- Saved variables: additive `rider.reviewsReceived` and
  `rider.reviewPoints` counters under `stats.rider` in
  `Core/Constants.lua` defaults and the rider counter list in
  `Core/Database.lua` `StatsShape`, plus fields 9 and 10 parsed in
  `HandleIncomingRequest` and stored on the incoming request
  record (currently inserted without rating fields at
  `Services/Bookings.lua:148-152`) for display.

## Record retention

Folded into this issue: the `Completed` row makes a
cleanup affordance natural, and both lists currently retain
settled records until the history cap evicts them. The two
lists are not the same kind of store, so they do not share
one cap: `incoming` is a work queue, `outgoing` is history.

- Remove (`Completed`-only, incoming): a `Remove` button on
  the `Completed`-group row, next to Rate. Local-only:
  no packet, no stats change (stats already bumped at
  accept, complete, and payment). The handler takes the row's
  table reference and refuses any record whose status is not
  `Completed`; deleting an unrated `Completed` record is an
  explicit forfeit of its rating opportunity. `New`,
  `Pending`, `Queued`, and `Accepted` records never get a
  Remove: they have wire actions (Decline, Cancel, Complete)
  and local deletion would desync the peer and break payment
  and rating matching. Outgoing records get no Remove surface
  (no per-record row exists on the Find or Stats tabs);
  outgoing cleanup is trim and TTL only.
- Incoming trim (work queue): live `New` and `Accepted`
  records are exempt from trimming, so a burst of requests
  from distinct senders (for example a 39-person raid) all
  remain until the driver acts; the per-sender throttle
  does not apply across senders. Only terminal history
  counts toward `NS.RequestLimit` (50): `Declined`,
  `Cancelled`, `Expired`, and `Completed` with `reviewed`
  or `reviewSkipped`, oldest first. An unrated `Completed`
  record does not count toward the history cap either,
  while its rating opportunity is open. A safety valve
  bounds the live queue: when `New` plus `Accepted` plus
  unrated `Completed` records exceed a new
  `NS.LiveIncomingLimit` of 100, the oldest such record is
  evicted and the loud print below names it. `TrimRequests`
  still runs only on insert.
- Outgoing trim (history): `TrimRequests` still caps the
  list at `NS.RequestLimit` (50) on insert, but evicts by
  class, oldest within a class first:
  `Declined`/`Cancelled`/`Expired`, then `Completed` with
  `reviewed` or `reviewSkipped`, then unrated `Completed`,
  then live statuses (`Queued`, `Pending`, `Accepted`)
  last. The current status-blind FIFO can evict a
  live unpaid `Accepted` ride or an unrated `Completed` ride
  while dead records remain.
- Trimming prints: evicting a terminal or rated record is
  silent, as nothing actionable is lost. Evicting an
  unrated `Completed` record or a live record prints a
  named, consequence-specific chat line in player words
  (names render through `Util.ShortName`, as in other
  prints):
  - Incoming safety valve, `New`: "The oldest
    unanswered request, from <rider> to <portal name>,
    is no longer on your list. The list keeps the 100
    most recent open requests, so ask <rider> to
    request again."
  - Incoming safety valve, `Accepted`: "The oldest
    accepted ride, from <rider> to <portal name>, is
    no longer on your list. The list keeps the 100
    most recent open requests, so you cannot cast the
    portal for it from Muber."
  - Incoming safety valve, unrated `Completed`: "The
    oldest finished ride, from <rider> to <portal
    name>, is no longer on your list. The list keeps
    the 100 most recent open requests; this ride will
    stay unrated."
  - Outgoing trim, unrated `Completed`: "The oldest
    finished ride, to <driver> for <portal name>, is
    no longer in your history. Your history keeps the
    latest 50 requests; this ride will stay unrated."
  - Outgoing trim, still waiting (`Queued` or
    `Pending`): "The oldest open request, to <driver>
    for <portal name>, is no longer in your history.
    Your history keeps the latest 50 requests; the
    driver may still reply, but you will not see it
    here."
  - Outgoing trim, `Accepted`: "The oldest accepted
    ride, to <driver> for <portal name>, is no longer
    in your history. Your history keeps the latest 50
    requests; you can no longer rate this driver from
    Muber."
- Cap visibility: no persistent counter is added (the tab
  badge counts open driver work, not history use). A
  one-time chat notice fires when a list approaches its
  limit and re-arms when the count falls back below the
  threshold, evaluated on insert only (the
  `HandleIncomingRequest` and `RequestPortal` paths,
  alongside `TrimRequests`), with a per-side latch in
  `NS.State` that re-arms at the next insert when the
  count is below the threshold: incoming open requests
  (`New` plus `Accepted` plus unrated `Completed`) at
  90 of 100:
  "Your list of open requests is nearly full: 90 of
  100. The oldest open requests will be removed as new
  ones arrive." Outgoing still-open requests (`Queued`
  plus `Pending` plus `Accepted`) at 45 of 50: "Your
  sent requests are piling up: 45 of 50 are still
  open. The oldest open requests will be removed as
  new ones arrive." The `/muberx debug` report also
  shows both list sizes, their open counts, and
  session eviction counts by class, reset with the
  other session state in `NS.State`.
- Terminal TTL: `ExpireStaleRequests` deletes (rather than
  flips) `Declined`/`Cancelled`/`Expired` records from both
  lists once `RequestTTL` has passed since `updated`
  (falling back to `created`, numeric only), iterating
  backwards. `Completed` records never TTL-delete, rated or
  not: an unrated one is still a rating opportunity, and a
  rated one is history until the cap or Remove takes it.
  The existing flip-to-`Expired` behavior for unanswered
  `New` incoming and `Pending`/`Queued` outgoing records is
  unchanged, so a record flipped to `Expired` is deleted by
  the next pass after a further `RequestTTL`.

## Skip rating drivers

Folded into this issue: the rider-side rate row in the Find
request box (`UI/RequestRidePanel.lua:456-505`) targets only
the newest unreviewed `Accepted`/`Completed` outgoing ride
and offers no way past it, so unrated rides queue up
indefinitely. The treatment mirrors the driver-side Rate and
Remove row, with one difference: skip flags the record
instead of deleting it, because `MuberXDB.outgoing` is the
rider's history (Stats Ride History and the latest-request
line read it), whereas incoming terminal records have no
history tab.

- Skip sets `reviewSkipped` on the ride the rate row names
  (the newest unreviewed `Accepted`/`Completed` outgoing
  record, the same predicate `SendReview` scans). Skip all
  sets it on every such record. Both are local-only: no
  packet, no stats change, and the flag is permanent, since
  `SendReview` and the rate row already exclude
  `reviewSkipped` records. The change is a `Services`
  forwarder pair over `Bookings.SkipReview` and
  `Bookings.SkipAllReviews`. When the newest outgoing record
  is skipped, the rate row hides entirely instead of falling
  back to the `Rated N/5` state: the latest rateable action
  was a skip, so an older rating would read as if it belonged
  to the ride just skipped.
- Two buttons chain `LEFT` to the last star's `RIGHT` edge
  (8px gap, no computed pitch arithmetic) and show and
  hide with the stars: never in
  the `Rated N/5` state, never with no rateable ride. The
  Skip tooltip names the consequence (the ride leaves the
  rate queue permanently); the Skip all tooltip names the
  scope (every unrated ride).
- No wire or saved-variable shape change: `reviewSkipped`
  already exists on outgoing records and is set today only
  by a `target offline` rating failure.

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

- A driver rates an `Accepted` or `Completed` ride once; a
  duplicate rating packet does not double-count, and rating a
  ride that is neither `Accepted` nor `Completed`, or already
  rated, is refused.
- A `T` packet on the channel or from another faction is dropped
  by the inbox before dispatch, and a `T` for a still-`Pending`
  outgoing request is dropped by the rider's match.
- The rider matches the rating by sender against the outgoing
  `Accepted` or `Completed` record, marks it reviewed, and the
  rider average updates in Statistics.
- A request from a rated rider carries fields 9 and 10; a request
  from an unrated rider carries neither, and a rated request
  without eats packs fields 6, 7, and 8 as empty placeholders.
- The request row shows the rating suffix on both pending and
  accepted rows; an unrated request shows none.
- The rider reviews line in Statistics does not drop the last
  per-city row when the column is at full pool size, and a
  bounds assertion proves the rating suffix keeps the answer
  buttons inside the request row.
- A `Completed` ride moves to the third collapsible
  `Completed` group after Complete (grouped by destination,
  header counting unrated `Completed` only, collapseable
  like the other groups) with Rate and Remove in place of
  Cancel and Complete, and exits on rating or removal; a
  `target offline` rating failure sets `reviewSkipped` on
  the record, mirroring `SendReview`.
  Without `MenuUtil` the inline stars rate the same record.
  Rating an `Accepted` row hides only the Rate button; the
  row stays with Cancel and Complete until Complete flips
  it.
- Remove deletes only a `Completed` incoming record, locally
  (no packet, no stats change), and refuses `New`, `Pending`,
  `Queued`, and `Accepted` records.
- Incoming trimming never evicts a live `New` or `Accepted`
  record: 39 simultaneous requests from distinct senders
  all remain, and only terminal history counts toward 50.
  The 100-record safety valve evicts the oldest live or
  unrated-`Completed` record and prints its name.
- Outgoing trimming past 50 evicts
  `Declined`/`Cancelled`/`Expired` before rated
  `Completed`, unrated `Completed`, and live records,
  oldest first within a class; evicting an unrated
  `Completed` or live record prints its name, and
  evicting a terminal or rated record stays silent.
- The cap threshold notice prints once at 90 incoming
  open requests and once at 45 outgoing still-open
  requests, re-arms below each threshold, and the
  `/muberx debug` report shows both list sizes, open
  counts, and session eviction counts by class.
- `ExpireStaleRequests` deletes `Declined`/`Cancelled`/
  `Expired` records past `RequestTTL` from `updated` (or
  `created`) and never deletes `Completed` records.
- The rating packet is sent after every ride and the `R` fields
  are included whenever the rider has reviews: no setting gates
  either.
- A rider who has been offline for days still shows their rating
  on the next request, because the rating travels with `R`.
- Skip advances the rate row to the next unrated ride and Skip
  all clears every unrated `Accepted`/`Completed` ride, locally
  (no packet, no stats change, rated and `Pending` records
  untouched); a skipped ride is never picked by `SendReview`
  again. The Skip buttons show only with the stars and stay
  inside the request box.
- Failing test first for the one-rating-per-ride rule; both gates
  green.

## Gates

`lua5.1 tools/check.lua` and `lua5.1 tests/run.lua`.
In-game proof: two-client ride, driver rates the rider, rider's
next request shows the average, a `Completed` row stays until
rated or removed, and a rating survives a logout longer than
the presence TTL. The trim and TTL deletion rules are
offline-proven; a 300-second TTL wait is not an in-game step.

## Offer Rides star-pair blend (placement A)

Follow-up to the rating-independence split. The driver side showed
the rider's request-time average in two different places: a 16px
star pair after the label on Pending rows, and a `%.1f/5` text
suffix inside the label on Accepted and Completed rows. Once the
driver rates a rider, the average must stay visible alongside the
rating just given, without the two values looking interchangeable.

Decided design:

- One star pair, immediately after the label and before the
  buttons, on Pending, Accepted and Completed rows. The star is
  12x12px (the Favorites rating-star precedent; the same 16px
  stars elsewhere stay as they are). The first button re-anchors
  past the rating text on every kind, as Pending's Accept already
  does.
- The label carries no rating suffix any more. The rating text
  beside the star is:
  - average present, not rated by the driver: `%.1f/5`, lit star.
  - no average, not rated: `No rating`, dimmed star.
  - rated by the driver, average present: `%.1f/5 - Rated N/5`,
    lit star. The decimal form is always the average, the
    integer form always the rating just given.
  - rated by the driver, no average: `Rated N/5`, lit star.
  - A rated record without a stored given rating (rated before
    this display landed) falls back to the average or `No rating`
    form; it never prints a guessed rating.
- `SendRiderReview` stores the rating just given on the incoming
  record as `givenRating` in the send-success callback, alongside
  the existing `reviewed` gate. `request.rating` keeps holding
  only the request-time average. A skipped rating stores neither.
- A transparent hover button spans the star and the rating text
  and carries the tooltip (a Texture takes no mouse or scripts,
  so the tooltip cannot ride on the star directly). The tooltip
  changes with the state:
  - average present: "This rider's average rating from previous
    rides, as of this request."
  - no average: "This rider has not been rated yet."
  - rated, average present: "You rated this rider N/5. Their
    average rating from previous rides, as of this request, was
    X/5."
  - rated, no average: "You rated this rider N/5."
- Completed rows that are rated or skipped still leave the
  Completed group, so the blend is only reachable on Accepted
  rows; the star pair still shows on unrated Completed rows.
- Debug surface: none. The rating state is directly visible on
  the row and in its tooltip; no new counter, wire traffic, or
  background behaviour is added. `givenRating` is a display-only
  record field, not a stats counter.

Test plan (failing first):

- Pending, Accepted and Completed rows all carry the 12px star
  pair after the label, with the first button chained past it.
- Blend text after a real `SendRiderReview`: average plus
  `Rated N/5`, average field untouched, `givenRating` stored;
  without a prior average the text is `Rated N/5` only.
- Tooltip text for each of the four states, and the hover region
  spanning star plus rating text.
- Bounds: star pair and first button inside the row and disjoint
  on a worst-case row (25-char name, both eats at the cap, blend
  text, full Accepted button set).
- Existing suffix and anchor tests updated to the unified pair.

## Inline rating stars (supersedes the Rate menu)

The text-only `MenuUtil` Rate menu and the no-`MenuUtil` inline-star
fallback are both dropped. Forever is the only supported client and
always has `MenuUtil`, but the menu cannot render stars or hover
lighting, so the inline stars become the only rating control on
Offer Rides rows.

Decided design:

- Accepted and Completed rows carry five 12x12px star buttons at
  the far right of the row, after every other rendered button:
  Cancel, Complete and Invite (when shown) first on Accepted rows;
  Remove first on Completed rows. The stars are never interleaved
  between action buttons. The star pair showing the average or
  blend stays after the label, before the first action button.
- Hovering star N lights stars 1..N and shows the
  "Rate this rider N/5" tooltip; leaving the block resets all
  five to dimmed. Clicking a star sends that rating for the row's
  record, exactly as the menu did. A rated or skipped record
  hides the stars; the row stays actionable as before.
- The rider-side rate row in the Request a Ride tab uses the
  same 12px stars. Its hover lighting, label chaining, Skip and
  Skip all behaviour are unchanged apart from the star size.
- Debug surface: none. The rating control is directly visible on
  the row, as before; no new counter, wire traffic, or background
  behaviour is added.

Test plan (failing first):

- Accepted rows show five 12px stars chained after Complete (or
  after Invite when Invite is rendered), with no Rate button;
  Completed rows show Remove chained past the star pair and the
  five stars chained after Remove.
- Hovering star N lights stars 1..N (checked on the star
  textures) and leaving resets all to dimmed; clicking a star
  marks the record reviewed and does not clobber the average.
- The rider-side rate row stars are 12px and keep their pitch
  geometry relative to the label and Skip.
- Bounds: the star block stays inside the row and disjoint from
  the action buttons on a worst-case Accepted row (long name,
  star pair, Cancel, Complete) and on a Completed row.
