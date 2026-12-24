# 01 - Scaling and network limits

## Management summary

Muber scales fine to a few dozen concurrent users on one channel and
degrades gracefully, but it does not scale to hundreds or thousands.
The wire format is not the problem: every packet is at most 250 bytes,
bookings are whisper-only, and discovery is whisper-based with strict
caps. The problems are three: (1) the egress outbox is 1 message per
second with a 40-item queue, so one busy client saturates it in 40
seconds; (2) channel queries are broadcast amplification - one `Q`
makes every client on the channel answer with `H` (and providers
with `D`), so a 200-client channel turns one ping into 200 replies
in a 0.5 to 3 second burst; and (3) the client-side cost grows with
the number of senders, because every inbound packet repaints every
tab and Find-tab rows are created on demand and never recycled. At
1000 users the addon would be mostly dropping queued traffic, the
chat frame would be flooded with self-replies, and the UI would
jank - while the server itself would barely notice, because the
addon already self-throttles. The honest ceiling today is roughly
"one busy zone, a few dozen active mages", which matches the
single-server Forever setting it was built for.

## What the network actually is

- One hidden temporary channel, `MuberNet`, plus whispers. No HTTP,
  no addon database, no server component. All state is in
  `MuberDB` (per character) and transient `NS.State`.
- Packet kinds are single letters: `H` hello, `G` goodbye, `D`
  provider beacon, `X` withdraw, `Q` query, `K` gossip, `R` request,
  `A` accept, `N` decline, `S` review, `V` version. Channel kinds are
  only `D X Q H G V`; `K R A N S` are whisper-only (`Core/Net/Inbox.lua`).
- Codec (`Core/Protocol.lua`): fields joined by `~`, control
  characters and `~`/`|` scrubbed, every field capped at 64 bytes,
  whole packet capped at 250 bytes. Enqueue rejects anything longer.
  Gossip of 8 names therefore fits only because names cap at 25
  characters; `SendGossip` drops trailing names until `Pack` succeeds.
- Only the event sender is trusted for identity (hard rule 12).
  Payload names are never used as identity. This is sound and
  scale-independent.

## The hard limits, as far as they can be grounded

Verified on the Forever client via the `wow` API index:

- `C_ChatInfo.SendAddonMessage` returns a `SendAddonMessageResult`
  enum: 0 Success, 1 InvalidPrefix, 2 InvalidMessage, 3
  AddonMessageThrottle, 4 InvalidChatType, 5 NotInGroup,
  6 TargetRequired, 7 InvalidChannel, 8 ChannelThrottle,
  9 GeneralError, 10 NotInGuild, 11 AddOnMessageLockdown,
  12 TargetOffline. The code handles 3, 8 and 11 as retryable and
  5 and 7 as non-poisoning route errors. Result 12 is not handled
  specially - see `02`, bug B3.
- `C_ChatInfo.AreOutgoingAddonChatMessagesRestricted` exists and is
  realm-dependent (tournament realms). Muber only reads it for
  diagnostics (`/muber debug`, `Transport.DebugText`); nothing gates
  sending on it. On a restricted realm every send fails and the
  client degrades to listen-only after three failures (see below).
- The API documentation retrieved gives no numeric server throttle
  (messages per second, channel size, whisper rate). Anyone quoting
  a precise server number for Forever is guessing. What is observable
  is the throttle return codes, which the outbox already retries.
- The addon imposes its own, stricter limits, all in
  `Core/Constants.lua` (`NS.Network`) and `Core/Net/Transport.lua`:
  outbox 1/sec, burst 4, queue 40; presence heartbeat 120 to 140 s
  (local constant in `Presence.lua`, not the 60 s
  `NS.HeartbeatSeconds` - that one is the beacon interval);
  beacon heartbeat 60 to 70 s; whisper discovery cap 16 queries per
  70 s, 8 per round, round gap 60 s; gossip cap 6 per 60 s,
  8 names per gossip, 600 s per target; rider heartbeat cap
  24 whispers per beacon, riders expire after 330 s; saved tables
  capped at 30 peers, 60 direct, 60 candidates, 60 offline.

## The scaling math

### Egress: the outbox is the ceiling

`Transport.FlushQueue` sends at most one queued item per second
after a burst of 4. Queue cap is 40. Any burst above 40 items
evicts the lowest-priority tail item (channel `Q` is priority 3,
`H`/`D` priority 2, whisper bookings priority 1). Consequences:

- A driver joining an instance pause resume, or a client re-joining
  after a drop, can legitimately enqueue: 1 `H`, 1 `D`, up to 24
  rider whispers, up to 8 discovery probes, a `V`, plus a `Q` ping.
  That is ~35 items - most of one queue. A second trigger during
  the same second drops background traffic.
- When `cantSend` (listen-only) trips, `FlushQueue` drops the
  entire remaining queue, including priority-1 bookings. See `02`,
  bug B2.
- Coalescing by key (`channel:D`, `channel:H`, `booking:<key>:R`)
  replaces queued payloads instead of appending, which is what
  keeps heartbeats from flooding the queue. This is good design
  and the main reason the addon works at all at scale.

Per-client egress is therefore bounded at 60 messages/minute
sustained. A single client cannot flood the server. That is the
right posture, and it means "thousands of users" is not a
server-capacity problem for MuberNet - it is a per-client
self-strangulation problem: each client sees `N` senders and can
only answer a fraction of them.

### Ingress: amplification on the channel

- `Beacons.HeardQuery` on a channel `Q` replies once per 15 s per
  client: an `H`, and a `D` if the client is an offering provider.
  With `N` clients, one `Q` produces up to `N` replies inside a
  0.5 to 3 s jitter window. `PingChannel` itself fires every 15 s
  (`QueryQuiet`) from every client that is on the channel and
  idle. In a 200-client channel that is roughly 200 `H` plus
  ~40 `D` packets every 15 s, i.e. ~16 packets/second sustained,
  all landing on every client. WoW addon messages do not show in
  chat, but each one still runs the full Inbox chain.
- Whisper queries are better behaved: per-sender reply quiet 15 s,
  discovery rounds capped at 16/70 s, candidate freshness gates,
  and offline back-off escalating to 5 or 60 minutes. A Q-spammer
  is bounded per sender, but not globally: 100 distinct senders can
  each extract an `H` + `D` reply from one provider every 15 s.
  The provider's outbox (1/s) is the only real brake.
- `SendToRiders` whispers the beacon to up to 24 riders every
  60 to 70 s per provider. Riders are added by any whisper `Q`,
  kept for 330 s. If 20 providers each probed the same rider in
  the last 5 minutes, that rider receives ~20 beacon whispers per
  minute and every provider refreshes its `D` reply on each `Q`.
  This is the largest whisper multiplier in the system and the
  one most likely to hit `AddonMessageThrottle` (3) in practice.

### Storage: bounded, with two exceptions

- `peers` 30, `direct` 60, `candidates` 60, `offline` 60,
  `seenMages` 30 (via `PruneTable`), incoming/outgoing requests
  trimmed to 25 on insert. Presence, listings and incoming
  diagnostics are transient `NS.State` and TTL-pruned.
- Exceptions: `favorites` is unbounded (local only, harmless until
  a user favorites hundreds of drivers), and `versionNotified`
  is pruned only on the 8-second login scan, not during a session.
  Neither is a scale risk at realistic use, but both are one line
  to cap if a cap is wanted.

### Client-side cost: the real ceiling

- Every inbound packet that passes validation calls
  `UI:Refresh()`, which refreshes the minimap button and then
  **every built tab**, not just the active one
  (`UI/MainFrame.lua`, `UI:Refresh`). `RefreshSettings` calls
  `Transport.StatusText()`, which calls `CheckChannel(false)`,
  which calls `HideChannel()` (10 chat-frame `pcall`s) and
  `KeepAfterGameChannels()` (repeated `GetChannelList` plus
  per-channel shortcut lookups). So one inbound `H` costs: one
  `RememberDirect` with pruning sorts, one full UI repaint of all
  tabs, and a channel-list sweep. At 16 packets/second the client
  is spending a large fraction of its frame budget on Muber
  housekeeping. This, not the server, is what breaks first.
- Find-tab rows are created on demand in `RefreshFind` and kept
  forever; a 120-listing test already builds 120 rows of about
  15 widgets each (~1,800 frames). 500 drivers means ~7,500
  frames in one scroll child, plus one `SetControlTooltip` script
  assignment per cell per refresh. There is no row pool.
- `Discovery.Maintain` runs on every 5-second maintenance tick
  and re-sanitizes and re-sorts six saved tables, calling
  `IsPlayerName` (several `Unit*` pcalls) per entry. At the caps
  this is a few hundred API calls every 5 s, even when idle.

## What scales, and what does not

| Aspect | 10 users | 100 users | 1000 users |
| --- | --- | --- | --- |
| Wire format | fine | fine | fine |
| Egress per client | fine | queue pressure | mostly dropped background traffic |
| Channel replies to one `Q` | 10 | 100 burst | 1000 burst, throttle retries |
| UI refresh cost | negligible | noticeable jank | dominant frame cost |
| Saved state | fine | at caps | at caps (good) |
| Whisper discovery | fine | capped, works | capped, works slowly |

## Recommendations (in order)

1. **Refresh on a dirty flag, throttled.** Inbound packets set
   `NS.State.uiDirty`; one 0.25 s ticker refreshes, and only the
   active tab plus the badge. Expected win: 10 to 20x less UI work
   under load, and `CheckChannel`/`HideChannel` stop running per
   packet. See `06` for the refactor shape.
2. **Row pooling for Find and Favorites.** Fixed pool of ~15 rows,
   reuse on scroll. Caps frame count at ~225 regardless of driver
   count. This is the single biggest memory/frame win.
3. **Stop whispering `D` heartbeats to riders.** A rider that got
   one `D` reply needs no 60 s refresh; send `D` whispers only on
   change (price, note, offers) and on `Q`. Channel `D` already
   covers discovery. Halves to quarters whisper volume.
4. **Jitter channel `Q` replies per sender, not globally.** The
   15 s global quiet already exists; add a per-sender `H` reply
   quiet so one chatty channel cannot force one reply per client
   per 15 s indefinitely. Or make `PingChannel` fire only when the
   local listing set has been empty for a while.
5. **Handle `TargetOffline` (12) as a route error**, like 5 and 7,
   and mark the target offline from the return code instead of
   waiting for a system line. See `02`, bug B3.
6. **Make `hardFails` a sliding window** (e.g. 3 failures in 60 s),
   not a lifetime counter. See `02`, bug B2.
7. **Measure before guessing.** `Transport.DebugText` already
   exposes sent/failed/dropped/hardFails/lastResult. Add a
   per-kind inbound counter and a refresh-cost counter so a
   playtest at 20+ users can show which recommendation matters.
   Do not tune constants from theory.

## What not to do

- Do not raise the outbox rate or queue cap to "fix" scale. The
  caps are the throttle the server would otherwise impose
  unpredictably, with `AddonMessageThrottle` retries and
  listen-only trips as the cost. Raising them trades a predictable
  local drop for an unpredictable global one.
- Do not move bookings to the channel. Whisper-only bookings are
  what makes accept/decline attributable to one sender and
  spoof-resistant. Channel bookings would be O(N) per request.
- Do not add a persistent server or a shared database. The
  gossip model is the right decentralised answer for one server.
