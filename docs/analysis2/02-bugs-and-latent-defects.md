# 02 - Bugs and latent defects

## Management summary

Five defects are confirmed from the code (two of them with
verified Forever API data). Two more are likely and one is a
design hazard that will bite the first time a player pays with a
vendor, loot or a quest in between. None of the confirmed defects
needs a live client to prove, and all five have a small, local
fix plus a failing-test-first path. The rest of the findings are
robustness gaps (missing rate limits, enqueue-versus-delivery
conflation, inconsistent TTLs) that are individually survivable
but add up under load. Severity ratings use impact on a normal
user in a normal session, not worst-case theory.

Confidence labels: CONFIRMED means the code plus verified API
data prove it. LIKELY means the code path is clear and only one
in-game unknown remains. SUSPECT means it needs in-game
measurement to confirm.

## Confirmed defects

### B1 - The auto-join setting is bypassed by ordinary channel events (CONFIRMED, medium)

`Transport.OnChannelEvent()` (`Core/Net/Transport.lua:733`)
calls `Transport.CheckChannel(true)` unconditionally. It is
wired to `CHANNEL_UI_UPDATE`, `CHAT_MSG_CHANNEL_NOTICE`,
`CHAT_MSG_CHANNEL_NOTICE_USER` and `ZONE_CHANGED_NEW_AREA`
(`Muber.lua:112-122`). Every other automatic join path is gated
on `Transport.AutoJoinEnabled()` (login refresh, maintenance
ticker, `SendChannel`, instance-pause resume), and the Settings
tab copy promises "Join MuberNet automatically when you log in.
With this off, use the Connect button...".

With auto-join off, the first channel event after login rejoins
the client anyway. The setting is therefore only honoured for
the few seconds between login and the first channel event.
Fix: `CheckChannel(Transport.AutoJoinEnabled())` in
`OnChannelEvent`, or gate inside `CheckChannel` for the
`tryJoin` path and keep the explicit `Reconnect()` ungated.
Regression test: set `autoJoin = false`, fire a channel event,
assert no join attempt. The harness already models
`CheckChannel` joins, so this test can fail today.

### B2 - Three lifetime send failures trip listen-only mode and drop the whole queue (CONFIRMED, high)

`HardFailure` (`Core/Net/Transport.lua:375-388`) counts every
non-throttle, non-lockdown failure and, at `hardFails >= 3`,
sets `cantSend` for 300 s. `hardFails` is reset only by a
successful send, and there is no time window: three failures
spread over a whole session (for example three `TargetOffline`
or `InvalidChannel` returns) trip listen-only mode even though
sending is demonstrably working between them. While
`cantSend` is set, `FlushQueue` drops the entire remaining
queue (`Transport.lua:544-548`), including priority-1 whisper
bookings - the comment says "background traffic", the code
drops everything. And `Enqueue` resets `probeAt` on every
enqueue made while `cantSend` is set (`Transport.lua:592`), so
a steady stream of enqueues can postpone the probe indefinitely
(until `FlushQueue` happens to send something successfully).

Fix: make `hardFails` a sliding window (3 failures within 60 s);
on `cantSend`, drop only priority 3 (and 2 channel) items, keep
whisper bookings; set `probeAt` only when a send is actually
attempted, not on enqueue. Regression tests: failures at t=0,
t=200, t=400 must not trip; three within 60 s must; a queued
`R` must survive a `cantSend` trip.

### B3 - `TargetOffline` (12) is treated as a hard failure (CONFIRMED, medium-high)

The Forever `SendAddonMessageResult` enum (verified via the
`wow` API index) defines `12 = TargetOffline`. `SendRaw`
(`Transport.lua:445-469`) handles 11 (lockdown, retry), 3 and 8
(throttle, retry), accepts nil/true/0, and sends everything
else to `HardFailure`. Only 5 (`NotInGroup`) and 7
(`InvalidChannel`) are exempted there. So whispering a probe
to an offline player - the exact situation discovery exists to
detect - counts toward the three-strike listen-only trip in B2,
and the item is terminally dropped instead of marking the
target offline from the return code.

Whether Forever returns 12 synchronously or prints the
"no player named" system line instead is an in-game unknown;
the enum exists, so the code must handle it. Fix: exempt 12
from `HardFailure`, return done (no retry), and let the caller
or `Transport` record an offline mark for the whisper target.
Regression test: harness `sendResult = 12`, assert
`hardFails` unchanged and the probe target marked offline.
The harness currently never returns 12 (`tests/harness_client.lua:381`),
which is why this is invisible offline.

### B4 - Whisper-acquired listings expire for requests at 150 s but stay visible for 660 s (CONFIRMED, low-medium)

`Services.RequestPortal` (`Services/PortalServices.lua:693`)
rejects a listing when `Now() - listing.seen > ListingTTL`
(150 s). Every other reader uses the via-dependent TTL:
`WhisperListingTTL` (660 s) for whisper-acquired listings and
`ListingTTL` for channel listings - `PruneListings` (828),
`ListingsSorted` (838), `ListingsForFinder` (855) and
`FavoriteState` (660). A rider who found a driver by whisper
sees the row, selects it, and gets "Select a current Driver
listing and destination first" after 150 s while the row is
still on screen for another 510 s.

Fix: one shared `ListingTTLFor(listing)` helper used by all
five sites. Regression test: whisper listing aged 300 s,
assert `RequestPortal` accepts it.

### B5 - Incoming requests have no rate limit, and the price is trusted (CONFIRMED, medium)

`HandleIncomingRequest` (`PortalServices.lua:251`) accepts a
whisper `R` from any sender at any rate. There is no per-sender
cooldown (contrast `HeardQuery`, which enforces a 15 s per-sender
quiet, and `Discovery.Probe`, which is capped). Each accepted
request inserts at the head of `incoming`, prints a chat line,
plays the chime and refreshes the UI. A spammer can flood the
driver's chat with prints and force a full UI repaint per
message; `TrimRequests` caps storage at 25 but does not slow
the flood. Separately, the request's price field is read from
the sender and clamped, but never compared with the price the
driver advertised in the beacon. A rider can request at 0.00 g
while the listing says 5 g; the driver sees "pays 0.00g" and
must notice manually. Payment is deliberately manual, so this
is not a theft vector, but the driver UI should not present a
sender-claimed price as the advertised one.

Fix: a per-sender `R` cooldown (e.g. 15 s, mirroring
`queryQuiet`) and a per-driver request rate cap (e.g. one new
request per sender per portal per 60 s, duplicate `New`
requests already dedupe via `FindIncoming`); show the advertised
price next to the claimed price when they differ, or reject
claims below the advertised price with an `N`. Regression tests:
two `R`s from one sender 1 s apart; one `R` claiming 0.00 g
against a 5 g listing.

## Likely defects

### B6 - Enqueue success is treated as delivery (LIKELY, high)

`Transport.SendWhisper` / `SendChannel` return the result of
`Enqueue`, i.e. "queued", not "sent". Callers act on that as if
the packet left:

- `Services.ReplyToRequest` marks the request Accepted or
  Declined, bumps stats, whispers and invites on enqueue
  success. If the queue later evicts, drops on `cantSend`, or
  is cleared by an instance-pause entry, the rider never gets
  the `A` but the driver thinks the ride is booked.
- `Services.SendReview` marks the ride `reviewed` on enqueue
  success, so a dropped review can never be re-sent.
- `Discovery.Probe` sets `lastQueryAt` and increments `tries`
  on enqueue success, so a dropped probe still burns the
  candidate's try budget.
- `Presence.Announce` sets `lastHelloAt` on enqueue success.
- `Beacons.SendBeacon` is worse: it sets `lastBeaconSignature`
  and `lastBeaconAt` unconditionally after attempting
  `SendChannel` and rider whispers, even when both return
  false (not joined). The next heartbeat is then suppressed
  for 60 s. `SendBeacon` returns `channelOK or whisperCount > 0`,
  so callers do see the failure, but the freshness state has
  already been updated.

Fix: split the return into `queued, sent` (or have `FlushQueue`
record delivery callbacks), and only advance freshness state on
an actual `SendRaw` success. At minimum, fix `SendBeacon` to
update signature/freshness only when at least one route
accepted. Regression tests: force `SendChannel` to return
false (not joined), assert `lastBeaconAt` unchanged and the
next `SendBeacon(false)` retries.

### B7 - Payment detection credits any gold gain to the first unpaid booking (LIKELY, medium)

`RecordPaymentReceived` (`PortalServices.lua:335`) takes the
first `Accepted` incoming request without `paidAt` and credits
whatever positive `GetMoney()` delta occurred - quest rewards,
loot, vendor refunds, auction sales - as payment, bumps
provider gold by that amount and whispers the customer a
confirmation. `RecordPaymentSent` does the mirror image for
any gold loss: repairs, vendors, auction deposits. The design
is documented as a heuristic, but "first accepted booking" is
sticky: if the driver accepts two riders, the first money
movement of any kind pays the first booking and sends a
confirmation to the wrong person. The amount is also never
checked against the agreed price.

Fix (cheap): only consider deltas within a factor of the
agreed price (for example 50% to 150%), and prefer the booking
whose price matches the delta best; do not mark `paidAt` on a
mismatch, just ignore the delta. Fix (proper): drop the
heuristic and rely on the driver's manual check, which the
addon already says is the rule. Regression tests: a 100 g quest
delta with a 2 g accepted booking must not mark paid; a 2 g
delta must.

### B8 - Jitter is re-rolled every tick (CONFIRMED behaviour, low)

`Presence.Tick` (`Presence.lua:153`) and `Beacons.Tick`
(`Beacons.lua:233`) evaluate `elapsed >= base + math.random(...)`
on every 5-second tick. The jitter is therefore re-drawn until
the condition happens to pass, giving an expected interval of
about base + half the jitter range rather than a once-chosen
jittered delay. Harmless for correctness, slightly wrong for
the stated "heartbeat plus jitter" intent, and it makes
heartbeat intervals non-deterministic in tests. Fix: draw the
next due time once (`nextDue = now + base + random`), compare
against that.

## Latent and robustness findings

### L1 - `OnChannelEvent` join is also the only path that can re-join after a manual disconnect guard check

Related to B1: `CheckChannel` correctly refuses to re-join when
`Transport.disconnected` is set, so a manual disconnect is safe.
The auto-join bypass only affects the `autoJoin` setting. Worth
stating because the two guards look identical at a glance.

### L2 - `Discovery.Probe` and `SendGossip` default a nil faction to Horde

`UtilMod.Faction() == "Alliance" and "A" or "H"` sends `"H"`
when the faction is not yet known, producing a packet every
same-faction peer filters out. `Presence` instead gates on
`FactionCode() == ""`. Minor, but the two styles should be one
helper. Same pattern in `Discovery.Probe` and
`Discovery.SendGossip`.

### L3 - `Presence.Receive` treats a missing field 7 as active

`local active = fields[7] ~= "0"` - a malformed `H` with only
three fields marks the sender present. Inbox only requires two
fields. Require `#fields >= 7` for `H` (and `>= 4` for `G`,
`>= 7` for `D`) before dispatch, or treat a missing active flag
as inactive. Low impact, since `H` senders are already
`RememberDirect`-ed, but the presence entry is user-visible.

### L4 - `Protocol.Unpack` truncates over-long packets instead of rejecting them

`Util.Str(text, MAX_BYTES)` cuts a 251+ byte packet to 250
bytes, after which the truncated final field can still parse
as valid. Enqueue rejects over-long outbound packets; inbound
should reject, not truncate. Fix: return nil when `#text >
MAX_BYTES`. Low impact, since `Pack` on the sender side
guarantees length, but it weakens the 250-byte invariant that
`AGENTS.md` hard rule 9 relies on.

### L5 - `Util.PlayerName` can build a `First-Last` string from a surname

`Util.PlayerName` joins `UnitFullName`'s second return value
with a dash. On Forever that second value is the surname, not a
realm (the code already knows this in `Util.RealmName`, which
deliberately avoids the fallback). The result is only used as
an alias in `IsPlayerName` and as a last-resort fallback in
`PlayerKey`, so it is harmless today, but it is a trap for the
next reader. Delete the dash-join or document it as an alias.

### L6 - `Database.Initialize` does not sanitize request tables

`prices`, `destinations`, `incoming` and `outgoing` are
ensured as tables but their entries are not validated beyond
the tip-to-price rename. A corrupt or hand-edited save with a
non-table entry or an unknown `status` can reach `ReplyToRequest`
and `PendingIncoming`. `SanitizeStats` shows the pattern to
copy. Low impact, since only the local user edits their own
save.

### L7 - `hardFails` and `probeAt` reset behaviour in `FlushQueue`

Covered under B2. Stated separately because `probeAt` being
reset on enqueue (not on send attempt) means the listen-only
probe can be starved by exactly the traffic it is meant to
recover from.

### L8 - Combat lockdown and UI refresh

`UI:Refresh` mutates frames (text, show/hide, `SetChecked`,
`SetEnabled` on some controls) on every inbound packet and on
every 5-second tick, with only two `CanMutateUI` gates in the
tabs (`FindTab` request button, `PortalsTab` online button).
`AGENTS.md` rule 6 records that `UI/MainFrame.lua` has no
combat gating by design and that the only deferrals live in
`Transport`. This analysis agrees with the rule's intent
(text and visibility changes are not protected), but notes
that `PortalsTab.RefreshPortals` calls `entry.check:SetEnabled`
ungated while the comment above it says `SetEnabled` is
lockdown-sensitive - the code and its own comment disagree.
Either gate it or fix the comment. The minimap `Show()` at
`MinimapButton:UpdateVisibility` (`UI/MinimapButton.lua:145`)
is likewise ungated while the branch above it is gated.

### L9 - Stale comments that will mislead the next editor

- `Inbox.lua:107`: "This build only defines protocol v1." The
  protocol version is `"2"`.
- `Constants.lua:17` / `Presence.lua:15`: `HeartbeatSeconds`
  is 60 in Constants and unused by Presence, which has its own
  120. Either use the constant or rename it
  `BeaconHeartbeatSeconds`.
- `Services.HandleIncomingRequest` comment says field 3 keeps
  its wire position but its meaning changed from tip to price,
  while the code reads price from `fields[4]`. The comment is
  about history; the code is right, but the comment invites a
  wrong "fix".

## What was checked and found sound

- Identity: only the event sender is trusted everywhere; no
  payload name becomes an identity. `IsSameFactionPacket`
  gates `A`/`N` on a pending outgoing request, so spoofed
  accept/decline packets are dropped.
- Wire safety: `CleanField` scrubs control characters, `~` and
  `|`; every field is capped; `Pack` refuses over-250-byte
  packets; gossip names are dropped from the tail until the
  packet fits.
- Secret values: `Util.Plain` guards every live read that feeds
  a comparison or a string operation; `NotFound.OnSystemMessage`
  counts secret lines without storing them.
- Clocks: the `GetTime` (boot) versus `time` (epoch) split is
  documented and consistent at module boundaries after the
  `recentWhispers` fix; `Transport` pacing uses boot time only
  internally, `Discovery`/`Presence`/`Beacons` use epoch.
- Instance pause: `Enqueue` is the single send chokepoint and
  the pause gate is there; incoming packets are dropped before
  validation. The resume path re-announces and re-beacons.
- Saved variables: defaults are deep-copied, settings coerced,
  favorites re-keyed by `NameKey`, stats sanitized. The
  migration passes are idempotent.

## Recommended fix order

1. B1 (auto-join bypass) - one line, one test.
2. B4 (whisper TTL) - one helper, one test.
3. B2 + B3 (hard-fail window, result 12) - one module, three
   tests, needs the harness to return 12.
4. B6 (`SendBeacon` freshness on failure; then the
   enqueue-versus-delivery split).
5. B5 (request rate limit and price display).
6. B7 (payment delta plausibility check).
7. B8, L2, L3, L4, L8, L9 - cleanups, bundle into one
   hardening commit.
