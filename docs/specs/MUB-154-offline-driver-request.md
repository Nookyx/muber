# MUB-154: requests to offline drivers: guards and rider-side transparency

Status: **awaiting confirmation**. Implemented locally after the
maintainer picked option 4 with the X/G settlement removed (see the
correction below); pending in-game proof in VERIFICATION.md
section 29. The previous turn's button fix (Cancel/Request again
follow the latest outgoing record) is landed uncommitted and is a
prerequisite, not this issue.

## Requirement

When a listing is still visible but the driver is offline (not
currently playing), a rider's request never reaches them. Muber should
guard against sending where it can, and be transparent where it cannot:
the rider must never sit on a phantom `Pending` request believing the
driver received it. The seeded mages reproduce this exactly (they are
fictional, so every request bounces), but the behavior is a production
one: any driver who logs off, crashes, or leaves the game between
beacon and request hits it.

## Grounded current behavior

- The only pre-send gate is listing freshness. `Bookings.RequestPortal`
  (`Services/Bookings.lua:771`) rejects a missing or expired listing
  (`NS.ListingTTL` 150s for channel beacons, `NS.WhisperListingTTL`
  660s for whisper-replied listings, `Core/Constants.lua:13-14`) and an
  unadvertised portal. There is no presence check, no
  `Discovery.IsOffline` check, and no listing-age check. `IsOffline`
  (`Core/Net/Discovery.lua:318`) gates probes, whisper rounds and
  beacon riders only. A pre-send `IsOffline` guard would be nearly
  dead code: a fresh beacon lifts the offline record
  (`RememberDriver` -> `RememberDirect` -> `TouchOffline`,
  `Core/Net/Discovery.lua:146-159, 187-202`), and `MarkOffline` itself
  drops the listing (`Discovery.lua:643-647`).
- Find rows show no per-driver online state (`UI/DriverRows.lua` has no
  presence use). Beacons refresh every 60s plus jitter
  (`Core/Net/Beacons.lua:159,178`); presence heartbeats run every
  120s with a 900s TTL (`Core/Net/Presence.lua:19,172`), so presence
  is weak liveness evidence on its own. A channel listing can be up
  to 150s old and a whisper listing up to 660s old while still
  requestable, and the rider cannot tell which.
- Acceptance is not delivery. `Transport.SendRaw` treats nil/true/0
  as accepted (`Core/Net/Transport.lua:192`); only result 12
  (`TargetOffline`) is terminal at send time, and `RequestPortal`'s
  `onFail` then drops the `Queued` record with a chat line
  (`Bookings.lua:833-838`). Retry exhaustion (10 tries) drops the
  `Queued` record silently, with no `onFail` call
  (`Transport.lua:278-285`).
- On acceptance the record goes `Pending`, "Portal request sent" prints,
  and a friendly plain-chat whisper is sent too
  (`Bookings.lua:822-832`). To the rider this reads as fully delivered.
- The not-found signal is strong but unused for bookings.
  `NotFound.OnSystemMessage` (`Core/Net/NotFound.lua:171-240`)
  correlates a "No player named ... is currently playing." line
  against `Transport.recentWhispers` (60s window), suppresses the
  line, and calls `Discovery.MarkOffline`, which drops the listing
  and presence. It never touches `MuberXDB.outgoing` and prints no
  addon chat line. Secret-value system lines skip `MarkOffline`
  entirely (`NotFound.lua:148-168`). The rider sees the listing vanish
  and a still-`Pending` latest request.
- Driver side, by contrast, is explicit when it can be:
  `HandleIncomingRequest` (`Bookings.lua:293-316`) declines with
  "Driver is offline" when online-but-not-offering, and with
  "No Runes of Portals" or "Portal not listed" for the other known
  unavailable states; the rider prints "cannot provide that portal".
  The exceptions are the per-sender throttle (3+ requests per 15s,
  `QueryQuiet`): dropped silently, and duplicates of an existing `New`
  request: silently absorbed (`Bookings.lua:311-321`).
- `Pending`/`Queued` outgoing records expire after `NS.RequestTTL`
  (300s) on the maintenance ticker with a chat line
  (`Bookings.lua:691-733`), then terminal records are deleted after a
  further 300s. Silence is ambiguous: online-but-ignoring, no Muber,
  Muber off, or a throttled drop all look the same, and nothing
  distinguishes them.

## Design options

Ratings are against the maintainer's goals (rider-side transparency
and guards, minimal code, no wire churn) and this repo's rules.

1. **Do nothing beyond the button fix** (rate 3/10). Buttons stay
   visible, but the rider still waits up to 300s on a request that
   provably never arrived, with no explanation.
2. **Pre-send blocking only** (rate 4/10). Block on `IsOffline` or on
   listing age. `IsOffline` is nearly dead code (see above); an age
   block risks false refusals when beacons are throttled, locked, or
   paused in an instance. It does nothing for the post-send case.
3. **Settle the record on not-found** (rate 8/10). When a correlated
   not-found line arrives, expire every live `Queued`/`Pending`
   outgoing record to that driver and print: the driver is not
   currently playing, the request did not reach them, and it has been
   withdrawn. Uses the strongest signal that exists; a not-found
   line cannot be a false positive. No wire change, no new status:
   reuse `Expired`. Hook in `NotFound.OnSystemMessage` at the single
   `NOT_FOUND` site, so `SILENT`/`NO_REPLY` probe timeouts never
   settle a real request. Secret lines still leave the 300s expiry
   as the backstop.
4. **Option 3 plus rider-side guards** (rate 9/10, recommended).
   Add a duplicate guard in `RequestPortal`: refuse a second
   `Queued`/`Pending` request to the same driver and portal with a
   chat line ("You already have a pending request..."). Tighten
   Request again to `Pending`/`Queued`/`Declined` only, so an
   `Expired` record after a not-found settlement has no cryptic
   re-send that fails on the dropped listing. Reword the 300s expiry
   line to say the request expired without an answer. All local,
   all testable offline with the harness's not-found delivery.
5. **Full transparency UI** (rate 6/10). Option 4 plus listing-age
   display ("last seen 1m ago") in the request box or rows, and
   possibly a shorter `Pending` timeout. Age display genuinely helps,
   but row geometry is tight and bounds tests are expensive; cutting
   the 300s timeout reopens the MUB-138 decision and risks expiring
   requests a slow driver would accept. Split this out: age display
   as a follow-up, keep 300s.
6. **Probe before requesting** (rate 2/10). Send a probe and wait for
   a reply before sending `R`. Adds latency and whisper traffic the
   pacing constants exist to prevent, for a question the not-found
   correlation already answers within seconds after the fact.

## Listing lifecycle when a driver quits

The not-found path above is only one of several ways a listing dies.
The distinction matters: announced withdrawals remove the listing
immediately but leave a `Pending` request hanging, while silent
disappearances leave both.

- **Announced withdrawal** (listing gone at once, if the rider hears
  it): `/muberx off` sends the `X` offline beacon
  (`Services.SetOnline`, `Beacons.SendOffline`: channel plus whispers
  to queryers seen within 330s, cap 24 rotating); `/muberx
  disconnect` also sends the `G` goodbye (`Presence.SetEnabled`,
  `Presence.SendGoodbye`: channel plus whispers to peers heard
  within 1800s); running out of Runes of Portals sends `X` too
  (`Services.EvaluateRuneGuard`). `X`/`G` delete the listing on
  receipt (`Services.ReceiveOffline`, `Presence.ReceiveGoodbye`).
  Neither settles a `Pending` outgoing request: it waits the full
  300s `RequestTTL`. A failed `X` send falls back to TTL expiry.
- **Silent disappearance** (listing gone only by TTL): there is no
  `PLAYER_LOGOUT` handler anywhere, so clean logout, `/reload`,
  alt-F4, crash, power off and network loss are identical from the
  rider's side. The 5s maintenance ticker prunes listings past
  `ListingTTL` (150s channel / 660s whisper); Find rows already
  filter by the same bound. Presence entries linger up to 900s
  (`Presence.Tick`, pruned only while the rider is on the channel).
- **Instance pause**: beacons and presence are muted, no `X` is
  sent; listings expire on peers by TTL and the driver re-beacons
  on exit.
- **Channel lost, driver online**: the channel beacon fails but
  whisper beacons still refresh the riders list, so recent
  queryers' listings live on (with the longer whisper TTL).
- **Idle/AFK**: nothing stops beacons or presence; the listing
  stays indefinitely. Server force-logout after an idle timeout
  (duration server-side, unmeasured) then looks exactly like a
  crash: TTL only. An online-but-not-responding driver is
  indistinguishable from one who never got the request until the
  300s expiry.

Correction after the maintainer's rune-pause question: `X`/`G`
receipt must NOT settle `Pending`/`Queued` outgoing records. The
rune pause is the proof: `EvaluateRuneGuard` withdraws the listing
at zero runes, but existing bookings are deliberately untouched
(the driver can still accept a `New` request; the accept path has
no rune check, only new requests are declined with "No Runes of
Portals"). Settling on `X` would expire a request the driver can
still fulfil, and the rider cannot distinguish a temporary rune
pause from a deliberate `/muberx off` because `X` carries only the
faction field. `G` is likewise not proof a request is unfulfillable:
the driver's `MuberXDB.incoming` survives a disconnect, and they can
rejoin and accept. Only the not-found line is proof of
non-delivery, so only it settles. What `X`/`G` should do instead is
explain themselves: an optional additive trailing reason field on
`X` (minimum field count, so old clients ignore it and new clients
accept a 3-field `X`) could let the rider hear "out of runes, still
pending" versus "stopped offering". That is a wire change, decided
separately; the core settlement stays wire-free. A `PLAYER_LOGOUT`
goodbye remains measure-first, not assumed.

## X reason field (follow-up, decided)

Decided by the maintainer after the rune-pause flow question. The
`X` packet gains one additive trailing field, reason code 4:

- `RUNES`: the rune guard paused advertising at zero Runes of
  Portals (`Services.EvaluateRuneGuard`).
- `OFF`: the driver stopped offering deliberately (`SetOnline(false)`,
  no portals left enabled, or `Disconnect`).
- Absent or unknown: no reason (old clients send 3 fields; `MIN_FIELDS`
  keeps `X` at 3, so old and new clients interoperate without a
  `ProtocolVersion` bump, exactly like the additive rating tail on `D`).

`Beacons.SendOffline(reason)` appends field 4 only for a known code;
`Services.BroadcastOffline(quiet, reason)` passes it through. On
receipt, `Services.ReceiveOffline` drops the listing as before and,
when a reason rides and the rider had the listing, prints one chat
line: rune pause names the zero-rune cause, `OFF` names the stopped
offering. Both lines state the pending request is still on the
driver's list and can still be accepted. Receipt never settles a
`Pending`/`Queued` record: the accept path (`Bookings.ReplyToRequest`)
has no rune or online check, so a booking that arrived before the
withdrawal remains acceptable. A request sent after the pause but
before the rider's listing updates is declined by the driver with
"No Runes of Portals" (`HandleIncomingRequest`), or, once the listing
is gone, refused locally by `RequestPortal` for lack of a current
listing.

## Rune-pause decline: hold versus decline (decided: option 3)

Decided by the maintainer and implemented locally: 90s grace hold
via `Constants.RuneHoldSeconds`, piggybacking in
`ExpireStaleRequests`. The instant-decline branch in
`HandleIncomingRequest` is gone; arriving requests stamp
`runeHoldUntil` while paused. Pending in-game proof stays blocked
by the standing client constraints.

The `No Runes of Portals` decline is the only decline a driver
cannot choose: `HandleIncomingRequest` (`Bookings.lua:297-301`)
sends `N` with the free-text reason the moment a request arrives
while `RunePaused()`, and the rider hears "cannot provide that
portal: No Runes of Portals." Grounded facts that frame the choice:

- Runes are restockable at a vendor, often within a minute in town.
  The guard already warns once at 1-3 runes and pauses only at zero
  (`EvaluateRuneGuard`, `PortalServices.lua:105-140`); restock
  resumes advertising immediately with a fresh beacon
  (`BroadcastListing`), so a rider who watches the list sees the
  driver return. Decline is not terminal for the rider: `Declined`
  shows Request again, and a re-send works once the listing is back.
- Requests that arrived before the pause are already held: they
  stay `New` on the driver and `Pending` on the rider, and the
  accept path has no rune check, so they survive the pause. The
  instant decline treats a request that lands one second after the
  pause as unfulfillable even though the driver may restock in
  thirty seconds.
- Holding has a natural bound: `ExpireStaleRequests` ages `New`
  incoming and `Pending`/`Queued` outgoing records out after
  `RequestTTL` (300s), so a held request cannot hang forever even
  with no new code. The driver-side `New` rows stay visible and
  acceptable while paused; only the state line reads PAUSED.
- No town/vendor proximity signal exists on this client (no
  `IsInTown` in the Forever API index), and vendor presence alone
  would not prove gold or willingness to restock. A grace window
  keyed on time covers the in-town case without guessing location.

Options, rated against rider transparency, driver protection, and
code cost:

1. **Keep the instant decline** (rate 5/10). Fast and honest, and
   the guard's original purpose ("advertising with an empty bag
   takes requests the driver cannot fulfill"). But it discards
   riders the driver could serve a minute later, and the decline
   copy says nothing about restocking or Request again.
2. **Hold while paused, no bound beyond RequestTTL** (rate 5/10).
   Every zero-rune request stays `New` and acceptable, matching
   pre-pause requests. But a driver out in the field can sit at
   zero for the full 300s with a queue of requests they cannot
   serve, and the rider waits the full TTL with no explanation.
3. **Hold for a grace window, then decline** (rate 9/10,
   recommended). Requests arriving while paused become `New`
   normally; a maintenance-ticker pass declines them with
   "No Runes of Portals" if the driver is still paused when the
   window closes (proposed 90s, new `Constants` value), so the
   rider gets a Declined, not a silent TTL expiry, and Request
   again appears. Restock inside the window resumes advertising
   and the driver can accept the held request as usual. Covers
   the vendor trip, bounds the rider's wait, and reuses the
   existing accept and decline machinery.
4. **Decline, but with restock copy** (rate 6/10). Keep option 1
   and reword the rider line to say the driver may be back
   shortly and to use Request again when their listing returns.
   Cheapest, and strictly better than the status quo, but still
   discards the request and leaves the rider polling the list.
5. **Vendor/town detection** (rate 2/10). Hold only when the
   driver is in town. No API signal exists on this client, and
   proximity would not prove the driver can or will restock.
6. **Stop pausing at zero; take requests and sort it out
   manually** (rate 2/10). Listing would promise what the driver
   cannot do, undoing the guard, and the `X` RUNES line would
   never fire.

Recommendation: option 3, with option 4's copy folded into the
auto-decline (the rider should hear that the driver was out of
runes and may be back shortly). No wire change: the hold reuses
`New`, the auto-decline reuses the `N` packet and the existing
reason, and the grace is a local constant. The accept path and
the pre-pause request behavior do not change. Timer note: the
addon has exactly one `C_Timer` (the 5s maintenance ticker in
`Muber.lua`); every other "timer" is a duration constant checked
against `Now()` inside it. The grace check piggybacks in
`ExpireStaleRequests`, so option 3 adds no timer mechanism, only
one constant. Consolidating the duplicated 300s constants
(`OfflineCooldown`, `RequestTTL`, `CandidateRetryGap`,
`MaintainClosedInterval`) was considered and rejected: they are
domain-distinct knobs, and merging them trades tuning freedom
for no behavior gain.

Test plan for option 3:

- Request arriving while paused stays `New` (not declined) and
  `Pending` on the rider; the driver can still accept it.
- Restock inside the grace window resumes advertising and the
  held request accepts normally.
- Still paused at grace expiry: the driver sends the decline,
  the rider's record becomes `Declined` with the runes reason,
  and Request again shows. No silent TTL expiry.
- A request arriving while paused but after a restock decline
  for an earlier one behaves normally (no latch).
- Gates: `lua5.1 tools/check.lua`, full `lua5.1 tests/run.lua`;
  in-game proof stays blocked by the standing client constraints
  (level-38 driver, trial rider), so offline proof carries it.

## Recommendation

Option 4 now, with the X/G settlement removed: not-found settlement
plus duplicate guard, Request again status gate, and expiry
wording. Keep `NS.RequestTTL` at 300s. Keep the friendly whisper
unconditional: no signal exists before the send that could gate
it, and option 3 explains the bounce after the fact. Option 5's
age display and the `X` reason field are follow-ups if wanted.

## Wire and schema impact

Core settlement: none. No protocol kind or field change, no
`ProtocolVersion` bump, no new outgoing status (`Expired` already
exists), no saved-variable shape change. The X reason field is the
one additive wire change: field 4 on `X` only, accepted by new
clients and ignored by old ones, with no version bump.

## Test plan

- Failing test first: request to a listing with no peer client,
  settle so the harness delivers the not-found line; assert the
  outgoing record becomes `Expired` (not still `Pending`), the
  listing is dropped, and a chat line names the driver as not
  currently playing. Before the fix this fails on the status.
- Playtest feedback: the seed retest confirmed the settlement but
  Cancel lingered for a split second. Settlement first refreshed
  through the coalesced 0.2s `RequestRefresh` while `MarkOffline`
  (called just before it) refreshed synchronously, so settlement
  was switched to `UI:Refresh()` directly, mirroring `MarkOffline`.
  Re-test still flashed: Cancel's only setter reads the record at
  refresh time, so the flash is the pre-settlement window, not a
  re-show after `Expired`. `RequestPortal` and its delivery
  callback refresh synchronously, so Cancel shows for
  `Queued`/`Pending` until the not-found line arrives a server
  round-trip later. The harness delivers that line at the send
  instant, so this window is not decidable offline. Decided by
  the maintainer: accept the brief Cancel. Only the not-found
  path settles instantly, and only for drivers not in game at
  all (seeded fictional drivers always; real drivers only after
  logging out within a listing's TTL with their X beacon
  missed), so the flash is a playtest artifact while a grace
  window would tax every real request. Cancel stays instant;
  the synchronous settlement refresh stays.
- Duplicate guard: a second `RequestPortal` to the same
  driver+portal while one is `Pending` returns false and leaves one
  record; a different portal or a settled record still sends.
- `SILENT`/`NO_REPLY` `MarkOffline` calls do not settle outgoing
  records (only the not-found-line path does).
- `X` and `G` receipt drop the listing but leave `Pending` requests
  to that driver untouched (rune pause, deliberate stop and
  disconnect can all still accept an existing booking).
- Request again shows only for `Declined` (a live `Pending`/`Queued`
  request is already on its way, and the duplicate guard refuses a
  second one); Cancel still shows only for `Pending`/`Queued`.
- X reason field: a rune pause prints the pause line and a deliberate
  stop prints the stopped-offering line on the rider, both leaving
  `Pending` untouched; a 3-field X drops the listing with no line;
  `SendOffline("RUNES")` packs field 4 and an unknown reason packs a
  3-field X.
- `result 12` at send time keeps the existing `onFail` drop test
  green; retry-exhaustion silence is documented, not changed in
  this issue.
- Gates: `lua5.1 tools/check.lua`, full `lua5.1 tests/run.lua`.
  In-game proof: seed build, request from a seeded driver, watch for
  the not-found chat line and `Expired` state; two-client control:
  request to a live driver and confirm `Pending` survives untouched.
