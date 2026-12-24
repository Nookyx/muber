# 01 - Scaling: comparison

## Management summary

The two scaling documents agree on the architecture, the
constants, the steady-state shape, and the conclusion that
the client (refresh cost and outbox contention) breaks
before the wire does. They disagree on severity at
hundreds of users, and analysis2 is wrong on the mechanism
it uses to get there. Analysis2 claims that every client
pings the channel every 15 seconds, so a 200-client channel
sustains about 16 packets/second per client. In the code,
`PingChannel` has exactly one caller: `OnChannelJoined`
(`Core/Net/Beacons.lua:224`), with `force = true`. The
15-second quiet in `PingChannel` guards non-force calls
that do not exist. What the 15-second quiet actually
throttles is the reply to a received query, keyed
per-client for channel queries (`lastQueryReplyAt.channel`)
and per-sender for whisper queries. Channel queries
therefore cause a burst when they arrive (joins), not a
periodic stream. Analysis1's model is the correct one:
steady state is heartbeat-driven at roughly 1 packet
second per user at N=100, the wire is not the constraint
until the thousands, and the cliff is the join cascade,
which analysis1 measured and analysis2 only estimated.
Take analysis1's numbers and model, take analysis2's
deeper per-packet cost accounting (the `StatusText`
channel sweep inside every refresh), and drop analysis2's
periodic-ping claim and its "ceiling is a few dozen users"
framing.

## What both sets agree on (verified, keep)

- One hidden temporary channel (`MuberNet`) plus whispers.
  No HTTP, no shared database. Channel kinds are only
  `D X Q H G V`; bookings `R A N S` and gossip `K` are
  whisper-only.
- Outbox: `RATE` 1 message/second, `BURST` 4,
  `QUEUE_MAX` 40, priority-ordered (bookings first, then
  `H`/`D`/`Q`/`K`, then everything else). Retry with
  `tries * 0.3s` backoff, up to 10 tries. Throttle results
  3 (`AddonMessageThrottle`) and 8 (`ChannelThrottle`) are
  retryable.
- Heartbeats: `H` presence every 120 seconds (local
  `HEARTBEAT_SECONDS` in `Presence.lua`), `D` beacon every
  60 to 70 seconds. Whisper discovery cap 16 queries per
  70 seconds, 8 per round. Gossip cap 6 per 60 seconds,
  8 names per packet, 600 seconds per target.
- Rider heartbeat: `SendToRiders` caps at 24 whispers per
  beacon, riders kept 330 seconds. A 24-rider heartbeat
  plus the channel `D` is about 25 messages, which drains
  in about 25 seconds at 1 message/second, inside the
  60-second period. Analysis1 measured this and called it
  contention, not a bug; analysis2 agrees on the numbers
  and calls it no headroom for booking traffic. Both are
  right; the difference is emphasis, not fact.
- Worst-case `D` beacon is about 159 bytes against the
  250-byte cap (3 portals per faction maximum, zone and
  note capped at 48, prices at 5). Analysis1 computed this
  and closed its B1 overflow candidate; analysis2 does not
  claim an overflow. No disagreement.
- Saved state is capped: peers 30, direct 60, candidates
  60, offline 60, listings TTL 150 seconds channel /
  660 seconds whisper, presence TTL 15 minutes.
- UI refresh amplification is the dominant client cost:
  every inbound packet calls `UI:Refresh()`, which
  refreshes the minimap button and every built tab. Both
  sets call coalescing the highest-leverage scalability
  fix, and both say measure with `/muber debug` before
  tuning any pacing constant. Neither proposes raising the
  outbox rate or queue cap, or moving bookings to the
  channel.
- The Forever API documentation gives no numeric server
  throttle threshold. Analysis1 marked this "needs
  measurement" (web research was unavailable that session);
  analysis2 verified the `SendAddonMessageResult` enum
  through the `wow` MCP server but likewise found no
  numeric threshold. Agreement: do not invent a server
  number.

## Where they differ

### The periodic-ping claim (analysis2 wrong)

Analysis2 `01`, "Ingress: amplification on the channel",
states that `PingChannel` fires every 15 seconds from
every idle client, producing roughly 200 `H` plus 40 `D`
packets every 15 seconds in a 200-client channel, about
16 packets/second sustained. Re-verified this pass:
`grep PingChannel` finds exactly one call site,
`Beacons.OnChannelJoined` (line 224), always with
`force = true`. The `QueryQuiet` check at line 168 only
applies when `force` is false, and no caller passes
false. The 15-second quiet that exists in practice lives
in `HeardQuery` (lines 182-210): a per-sender key for
whisper queries, and the single `"channel"` key for
channel queries, each with a 0.5 to 3.0 second reply
delay (`0.5 + math.random() * 2.5`). So one received `Q`
does trigger up to one `H` (and one `D` for providers)
per client, but only once per 15 seconds per client, and
only when a `Q` actually arrives. In steady state, `Q`s
arrive only from joins and explicit scans, so the
steady-state load is the heartbeat model of analysis1,
not analysis2's periodic-ping model.

The burst half of analysis2's claim is correct and is
analysis1's Cliff 1: one `Q` makes every client answer
with `H` (and providers with `D`) inside a 0.5 to 3.0
second window, and join waves therefore cost
superlinearly. Analysis1 measured it in the harness:
5 joiners produced 16 inbound packets and 11 Find-tab
rebuilds on the incumbent; 10 joiners, 45 and 35; 20
joiners, 140 and 120. Analysis2 estimated the same shape
without probing. The probe numbers outrank the estimate.

### Ceiling framing (analysis2 too pessimistic)

Analysis2's management summary says the honest ceiling
is "a few dozen active mages" and that the addon "does
not scale to hundreds or thousands". Analysis1's table
gives per-user receive rates of 0.57 packets/second at
N=50, 1.13 at N=100, 2.82 at N=250, 5.64 at N=500, and
concludes the wire is not a constraint until the
thousands. Both are describing different ceilings.
Analysis2's "few dozen" is a comfort ceiling for join
bursts and UI jank; analysis1's "thousands" is a wire
ceiling. Corrected statement: the wire scales to
hundreds comfortably and to the low thousands before
throttle retries dominate; the UI janks at join waves
well before that; the outbox saturates a single busy
client in 40 seconds of sustained 1-per-second drain
against a 40-item queue. The practical ceiling is
"busy zone, join waves hurt", not "hundreds of users
break the network".

### Outbox contention under `cantSend` (both right, different states)

Analysis1 says queue-full eviction drops the
lowest-priority tail and bookings survive by design
(priority 1). Analysis2 says `FlushQueue` drops the
whole queue including priority-1 bookings. Both are
true, in different states, and neither document states
the distinction explicitly. Re-verified: queue-full
eviction (line 585 onwards) picks the worst-priority
tail item and refuses to evict a higher-priority booking;
the `cantSend` branch (lines 544-548) removes every
queued item. Analysis2's B2 defect is the `cantSend`
branch, not the eviction logic. Merged statement:
normal queue-full pressure is booking-safe; listen-only
mode is not, and that is a defect to fix (see `02`).

### Global whisper-query extraction (analysis2 only)

Analysis2 notes that the 15-second whisper quiet is
per-sender, so 100 distinct senders can each extract an
`H` plus `D` reply from one provider every 15 seconds,
with the provider's 1-per-second outbox as the only real
brake. Analysis1 covers the per-sender quiet but not the
global extraction shape. The claim is mechanistically
correct from the `HeardQuery` code. Keep it as a
secondary scaling note; the outbox brake makes it a
slowdown, not a flood.

### Shared-rider whisper multiplier (analysis2 only)

Analysis2 notes that a rider probed by 20 providers in
the last 330 seconds receives about 20 beacon whispers
per minute, making this the largest whisper multiplier.
Analysis1 does not model this. Plausible from
`SendToRiders` and `riderKeep = 330`, not probed.
Keep as a hypothesis to measure with per-kind inbound
counters (both sets propose adding counters, analysis2
more specifically).

## What analysis2 adds on per-packet cost (take)

- `RefreshSettings` calls `Transport.StatusText()`
  (verified: `UI/SettingsTab.lua:245`), which calls
  `CheckChannel(false)` (verified:
  `Core/Net/Transport.lua:637`), which runs `HideChannel()`
  and `KeepAfterGameChannels()` - ten chat-frame pcalls
  and repeated `GetChannelList` lookups - on every refresh
  while the Settings tab is built, not just when the user
  opens it. Analysis1's B5 probe counted refresh calls;
  analysis2 traced what one refresh costs inside
  `RefreshSettings`. Both are needed for a real fix:
  coalescing reduces call count, but `StatusText` should
  not sweep channels per refresh.
- `Discovery.Maintain` runs every 5 seconds and
  re-sanitizes and re-sorts six saved tables, calling
  `IsPlayerName` (several `Unit*` pcalls) per entry.
  Analysis1 does not mention this idle cost. Keep as a
  secondary optimization target after coalescing.
- Coalescing by queue key (`channel:D`, `channel:H`,
  `booking:<key>:R`) replaces queued payloads instead of
  appending, which is what keeps heartbeats from flooding
  the queue. Analysis1's bug hunt retracted a priority
  sub-issue at the same branch; the coalescing design
  itself is sound and analysis2 states it plainly. Keep.

## What analysis1 adds (take)

- The quantitative steady-state table and the
  O(N) per-user derivation, with query traffic bounded
  by `QueryCap` 16 per 70 seconds per sender. Analysis2
  has no steady-state table and its ingress section is
  built on the wrong periodic-ping premise.
- Probe-measured join-cascade numbers (see above). Use
  these as the regression baseline for any coalescing
  work; analysis2's "10 to 20x less UI work" estimate for
  a dirty-flag ticker is unmeasured and should not be
  quoted as a result.
- The Q-answer dedupe idea: answer a channel `Q` with
  the already-sent `H` when the query is younger than
  the quiet window, instead of a fresh `H`. Analysis2's
  recommendation 4 (per-sender quiet for channel replies)
  muddles this: channel replies already use one global
  key, so "per sender" does not apply to the channel
  path. The dedupe idea is the sharper version and is
  cheaper than analysis2's framing. Keep, as a
  measure-first candidate only.
- Widening reply jitter under burst load, scaled with
  recent inbound rate. Analysis2's "jitter channel `Q`
  replies per sender, not globally" is weaker and partly
  confused (see above). Keep analysis1's version.
- Throttle telemetry as a named deliverable: count
  result-3/8 occurrences per minute in `/muber debug`,
  because `Transport` already keeps `lastError` but no
  counts. Analysis2's recommendation 7 (per-kind inbound
  counter plus refresh-cost counter) is complementary,
  not a substitute. Take both.

## What analysis2 gets wrong or overstates (drop)

1. Periodic `PingChannel` every 15 seconds from every
   idle client, and the derived 16 packets/second at
   N=200. Wrong mechanism (see above).
2. "Does not scale to hundreds or thousands" as a wire
   statement. The wire scales; the UI and outbox do not,
   and they break earlier and differently. Replace with
   the corrected ceiling statement in this document.
3. Recommendation 3, "stop whispering `D` heartbeats to
   riders; send only on change and on `Q`". This would
   remove the only freshness push for riders who are not
   channel members, and it interacts with the offline
   `X` whisper path (`SendOffline` also uses
   `SendToRiders`, verified at `Beacons.lua:159`). The
   analysis1 fix for the same cap (rotation, see `02`
   analysis B2) is safer. Do not adopt wholesale; if
   measured rider whisper volume is the dominant throttle
   source, revisit as a measured experiment, not a
   recommendation.
4. "No unbounded structure found" is analysis1's line;
   analysis2's exceptions (unbounded `favorites`,
   `versionNotified` pruned only on load) are real:
   `Core/Database.lua:116-130` re-keys favorites with no
   cap. Neither is a scale risk at realistic use. Keep
   analysis2's note, drop analysis1's absolute.

## Corrected scaling model (take forward)

- Steady state: heartbeat-driven. Per-user receive rate
  is about `N/120 + p*N/65` packets/second (H from all,
  D from providers). At N=100, p=0.2: about 1.1
  packets/second. Bandwidth is not the constraint until
  the thousands.
- Burst: join-driven. Each joiner pings the channel
  once on join; every existing client answers with `H`
  (providers also `D`) after 0.5 to 3.0 seconds, once
  per 15 seconds per client. Cost grows superlinearly
  with wave size in both packets and (today) UI rebuilds.
- Outbox: one client sustains 60 messages/minute. A
  24-rider heartbeat drains in about 25 seconds, inside
  the 60-second period, with no headroom. Queue-full
  eviction is booking-safe; `cantSend` flush is not.
- Client cost per packet is the real ceiling: full
  refresh of every built tab, plus `StatusText` channel
  sweep when Settings is built, plus row creation on
  demand. Fix order: coalesce first (WHEN), then
  active-tab-only and `StatusText` caching (WHAT), then
  row pooling, then Q-answer dedupe only if measured
  join waves still hurt.
