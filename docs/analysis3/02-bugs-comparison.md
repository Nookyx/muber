# 02 - Bugs: comparison

## Management summary

The two bug hunts found almost disjoint sets, and that
is the headline. `analysis/` verified five substantive
findings with throwaway harness probes and recorded five
retracted candidates. Analysis2 found five confirmed
defects plus three likely ones by code reading and API
verification, with a larger latent sweep. Neither set is
a superset. The union is 12 substantive findings, of
which five were re-verified this pass against the code
where they were load-bearing, plus a cosmetic bundle
from both sets. Two findings are probe-verified
(refresh amplification and rider starvation); the rest
are code-provable, which is stronger than a suspicion
but weaker than a probe. The most dangerous single
defect in either set, the lifetime hard-fail counter
that drops the whole queue including bookings, was found
only by analysis2; the most dangerous lockdown defect,
the ungated auto-invite, was found only by analysis.
Any fix program that takes only one document will miss
real defects. The crosswalk below uses namespaced
labels throughout: `analysis B5` and `analysis2 B5` are
different bugs, and this document never drops the
namespace.

## Crosswalk: substantive findings

### Found by analysis only (take; analysis2 missed them)

**analysis B5 - UI refresh amplification (high,
performance). Probe-verified.** `UI:Refresh()`
(`UI/MainFrame.lua:141`) refreshes the minimap button,
the badge and every built tab, with no dirty flag or
coalescing. Probe: 10 `H` packets caused exactly 10
calls to each of `RefreshFind`, `RefreshPortals`,
`RefreshFavorites`, `RefreshStats` and `RefreshSettings`.
Join cascade: 5 joiners produced 11 Find-tab rebuilds,
10 joiners 35, 20 joiners 120. Analysis2 agrees on the
mechanism from code reading and adds the
`StatusText` channel-sweep cost and the
`Discovery.Maintain` idle cost (see `01`). Status:
verified by probe, adopt as the top performance item.
Analysis2's R1 (dirty flag plus active-tab-only) is a
more aggressive fix than analysis1's U1 (coalesce WHEN,
keep refreshing every built tab). Take U1 first; treat
active-tab-only as a measured second step.

**analysis B8 - auto-invite has no combat-lockdown gate
(medium).** `InvitePlayer` (`Services/PortalServices.lua:178-184`)
resolves `C_PartyInfo.InviteUnit` and calls it inside
`pcall`, with no `InCombatLockdown()` check. Party
invite is a protected action; `pcall` does not prevent
`ADDON_ACTION_BLOCKED` taint. The call site is
`ReplyToRequest` (line 771), reachable from the Accept
button and `/muber accept` - exactly when a driver
accepts in combat. Re-verified this pass: the function
has no lockdown check, while `ChatWhisper` in the same
file gates on `ChatMessagingLocked()`. Analysis2 missed
this entirely; its L8 covers only `SetEnabled` and a
minimap `Show()`. Status: verified by code, adopt
first. It also gates analysis F2 (batch accept) in `05`.

**analysis B2 - heartbeat rider cap starves
alphabetically-late riders (medium, fairness).
Probe-verified.** `SendToRiders` (`Core/Net/Beacons.lua:108-132`)
sorts rider names and sends to the first
`min(#names, 24)`, with no rotation. Probe: with 30
registered riders, Rider01 to Rider24 received heartbeat
whispers and Rider25 to Rider30 received zero, every
heartbeat, identically. Re-verified this pass: the sort
and cap are exactly as described. The channel `D` still
reaches channel members, which is why this is medium
not high; but the same cap governs the `X` offline
whisper path (`SendOffline`, line 159), so starved
riders also miss the offline signal. Analysis2 missed
this as a bug and instead proposed stopping rider
`D` heartbeats altogether (rejected in `01` as too
radical). Status: verified by probe and code, adopt the
rotation fix (round-robin cursor or recency sort), not
the removal.

**analysis B4 - whisper attempt stamped before the send
(low).** `SendRaw` (`Core/Net/Transport.lua:435`) calls
`RememberWhisperAttempt(target)` before the `pcall(api, ...)`
at line 436. A throttled, locked or errored send leaves
the stamp in `recentWhispers` for the 60-second
`WhisperNotFoundWindow`, so a genuine user-caused
not-found line for the same name can be wrongly
suppressed and a peer marked offline off an address
Muber never whispered to. Re-verified this pass: the
stamp is at line 435, the call at 436. Analysis2's
analysis2 B6 (enqueue success treated as delivery) is
the same family but does not name this stamp or the
`NotFound` correlation. Status: verified by code,
adopt (move the stamp to the accepted-result branch).
Analysis2 B6 should be fixed in the same Transport
pass; they share the root idea that "attempted" is not
"delivered".

**analysis B9 - accept message claims an invite that may
not have happened (low, UX).** `ReplyToRequest` (line
763) prints "Accepted X and invited them; casting
remains manual." unconditionally, then calls
`InvitePlayer` at line 771 and ignores its return.
Re-verified this pass. Analysis2 missed this; its B6
notes the state machine is fine without flagging the
wording. Status: verified by code, one-line fix (branch
the print on the return, or word it neutrally). Bundle
with analysis B8.

### Found by analysis2 only (take; analysis missed them)

**analysis2 B1 - auto-join setting bypassed by ordinary
channel events (medium).** `Transport.OnChannelEvent()`
(`Core/Net/Transport.lua:733`) calls
`Transport.CheckChannel(true)` unconditionally. Every
other automatic join site gates on
`Transport.AutoJoinEnabled()` (verified: `Transport.lua:332`
and `:609`, `Muber.lua:40` and `:66`, `SettingsTab.lua:106`).
Re-verified: `CheckChannel` itself contains no
`AutoJoinEnabled` check, so the `OnChannelEvent` path
rejoins within the first channel event after login
even with auto-join off. Analysis missed this entirely.
Status: verified by code, adopt (one-line gate in
`OnChannelEvent`, keep explicit `Reconnect()` ungated).

**analysis2 B2 - three lifetime send failures trip
listen-only mode and drop the whole queue (high).**
`HardFailure` (`Transport.lua:381`) increments
`hardFails` on every non-throttle, non-lockdown failure
except result codes 5 and 7, and at 3 sets `cantSend`
for 300 seconds. `hardFails` is reset only by a
successful send, with no time window, so three failures
spread across a session trip listen-only mode. While
`cantSend` is set, `FlushQueue` (lines 544-548) removes
every queued item including priority-1 bookings, and
`Enqueue` (line 592) resets `probeAt` on every enqueue,
starving the recovery probe. Re-verified all three
mechanisms this pass. Analysis mentioned listen-only
mode in its scaling document but never traced the
counter. Status: verified by code, adopt first (sliding
window of 3 failures in 60 seconds, drop only
priority 3 and channel priority 2 on `cantSend`, set
`probeAt` on send attempt only).

**analysis2 B3 - `TargetOffline` (12) treated as a hard
failure (medium-high).** The Forever
`SendAddonMessageResult` enum defines 12 as
`TargetOffline` (verified by analysis2 through the
`wow` MCP server; analysis1 marked server thresholds
"needs measurement" and never enumerated the full
result set). `SendRaw` handles 11 (lockdown, retry)
and 3/8 (throttle, retry), accepts nil/true/0, and
sends everything else to `HardFailure`, which exempts
only 5 and 7. Re-verified this pass. So whispering a
probe to an offline player - the exact situation
discovery exists to detect - counts toward the
three-strike trip in analysis2 B2, and the item is
terminally dropped instead of marking the target
offline from the return code. Caveat both sets share:
whether Forever returns 12 synchronously or prints the
"no player named" system line instead is an in-game
unknown. The harness supports arbitrary `sendResult`
values (verified: `tests/harness_client.lua:387-388`),
so this is testable without a client once a test sets
12. Status: verified by code plus enum, adopt with
analysis2 B2 in one Transport pass.

**analysis2 B4 - whisper-acquired listings expire for
requests at 150 seconds but stay visible for 660
(low-medium).** `Services.RequestPortal` (line 693)
rejects a listing when `Now() - listing.seen >
ListingTTL` (150 seconds), while every other reader
uses the via-dependent TTL: `WhisperListingTTL` (660)
for whisper-acquired listings and `ListingTTL` for
channel listings (lines 668, 832, 841, 859).
Re-verified this pass. A rider who found a driver by
whisper sees the row for 510 seconds after it becomes
unrequestable, and gets "Select a current Driver
listing and destination first". Analysis missed this.
Status: verified by code, adopt (one shared
`ListingTTLFor(listing)` helper used by all sites).

**analysis2 B5 - incoming requests have no rate limit,
and the price is trusted (medium).** `HandleIncomingRequest`
(line 251) accepts a whisper `R` from any sender at any
rate; the only dedupe is `FindIncoming` (lines 238-244),
which matches only existing `New` requests for the same
sender and portal. The price is `UtilMod.ClampGold(fields[4], 0)`
with no comparison against the advertised price, and the
code comment at lines 280-281 says the advertised price
is "informational". Each accepted request prints, chimes
and refreshes the UI. Re-verified this pass. A spammer
can flood the driver's chat and force a full UI repaint
per message; a rider can request at 0.00 gold against a
5 gold listing and the driver sees "pays 0.00g".
Analysis missed this. Status: verified by code, adopt
(per-sender cooldown mirroring `queryQuiet`, and
analysis2 F2 price-match display or rejection, see
`05`).

**analysis2 B6 - enqueue success treated as delivery
(high, likely).** `Transport.SendWhisper` and
`SendChannel` return the result of `Enqueue`, i.e.
"queued", not "sent". Callers act on that as delivery:
`ReplyToRequest` marks Accepted/Declined and bumps
stats, `SendReview` marks the ride `reviewed`,
`Discovery.Probe` burns the candidate's try budget, and
`Presence.Announce` advances `lastHelloAt`. Worst,
`SendBeacon` sets `lastBeaconSignature` and
`lastBeaconAt` unconditionally after attempting the
channel send and rider whispers, even when both return
false (not joined) - verified this pass at lines
148-150, which suppresses the next heartbeat for 60
seconds. Analysis has no general version of this; its
B4 is one narrow instance. Status: likely (the
`SendBeacon` freshness update is verified; the
eviction-on-`cantSend` consequences depend on queue
pressure). Adopt the `SendBeacon` fix immediately and
the delivery-callback split in the same Transport pass
as analysis2 B2/B3 and analysis B4.

**analysis2 B7 - payment detection credits any gold gain
to the first unpaid booking (medium, likely).**
`RecordPaymentReceived` (lines 335-347) takes the first
`Accepted` incoming request without `paidAt` and credits
whatever positive `GetMoney()` delta occurred, bumping
provider gold and whispering a confirmation.
`RecordPaymentSent` mirrors this for any gold loss.
Re-verified this pass: no amount check, first-match only.
Quest rewards, loot, vendor refunds and repairs all
qualify. Analysis missed this entirely (its feature
document's market benchmark is informational only and
does not touch payment detection). Status: likely,
adopt the cheap fix (only consider deltas within 50% to
150% of the agreed price, prefer the best-matching
booking). Analysis2's "proper fix" of dropping the
heuristic conflicts with the shipped MUB-32 payment
confirmation whisper; that is a maintainer decision,
not an obvious fix. Flag it, do not decide it here.

**analysis2 B8 - jitter re-rolled every tick (low).**
`Presence.Tick` (line 153) and `Beacons.Tick` (line
233) evaluate `elapsed >= base + math.random(...)` on
every 5-second tick, so the jitter is re-drawn until
the condition passes. Re-verified this pass. The
expected interval is about base plus half the jitter
range rather than a once-chosen jittered delay, and
heartbeat intervals are non-deterministic in tests.
Analysis missed this; its analysis B6 is a different
dead condition in the same `Beacons.Tick` (see below).
Status: verified by code, adopt (draw `nextDue` once).

### Latent and robustness findings (analysis2 only, lower confidence)

- **analysis2 L3 - `Presence.Receive` treats a missing
  field 7 as active.** `local active = fields[7] ~=
  "0"` (verified, `Presence.lua:106`): a malformed `H`
  with fewer than 7 fields marks the sender present.
  Inbox requires only 2 fields. Low impact, adopt
  field-count validation per kind.
- **analysis2 L4 - `Protocol.Unpack` truncates over-long
  packets instead of rejecting them.** `text =
  UtilMod.Str(text, MAX_BYTES)` (verified,
  `Protocol.lua:37`) cuts a 251+ byte packet to 250
  bytes, after which the truncated final field can still
  parse as valid. Outbound `Pack` rejects over-length
  packets. Low impact, adopt (return nil when `#text >
  MAX_BYTES`). This is distinct from analysis B7's
  retracted trailing-tilde candidate; see retractions
  below.
- **analysis2 L8 - lockdown/UI disagreements.**
  `PortalsTab.RefreshPortals` calls `entry.check:SetEnabled`
  ungated while its own comment says `SetEnabled` is
  lockdown-sensitive, and `MinimapButton:UpdateVisibility`
  calls `self.button:Show()` ungated at line 145 while
  the `Hide()` branch above it is gated on
  `CanMutateUI()` (verified this pass, lines 142-146).
  Low, and subordinate to analysis B8, which is the
  protected-action version. Bundle in one lockdown pass.
- **analysis2 L2 - faction defaults to Horde when nil**
  (`Discovery.Probe` and `SendGossip` use
  `Faction() == "Alliance" and "A" or "H"`, while
  `Presence` gates on `FactionCode() == ""`).
  Not re-verified this pass; reported as analysis2-only,
  likely, low. Unify on one helper.
- **analysis2 L5 - `Util.PlayerName` can build a
  `First-Last` string from a surname** (the second
  return of `UnitFullName` is a surname on Forever, not
  a realm). Not re-verified; reported as analysis2-only,
  harmless today, a trap for the next reader.
- **analysis2 L6 - `Database.Initialize` does not
  sanitize request-table entries** (`incoming`,
  `outgoing`, `prices`, `destinations` are ensured as
  tables but entries are not validated). Not
  re-verified; reported as analysis2-only, low. Note
  analysis2's own "checked and found sound" section
  praises saved-variable sanitization - the gap is
  specifically the request tables, and the two
  statements are compatible only if read that narrowly.
- **analysis2 L9 - stale comments:** `Inbox.lua:107`
  says "This build only defines protocol v1" while the
  protocol version is `"2"`; `Constants.lua:17` /
  `Presence.lua:15` have `HeartbeatSeconds` 60 unused
  by `Presence` (which uses its own 120); the
  `HandleIncomingRequest` comment describes field 3 as
  keeping its wire position with a changed meaning
  while the code reads price from `fields[4]`.
  Not re-verified; reported as analysis2-only, cosmetic.

### Cosmetic findings (both sets, bundle)

- **analysis B6 - dead condition in `Beacons.Tick`.**
  The rider-cooldown purge is gated on
  `now - lastOfflineAt > 10`, but `lastOfflineAt`
  initializes to 0 (line 27) and `now` is the epoch
  clock, so the condition is always true and the purge
  runs every tick. Harmless (the inner 3600-second cap
  bounds the table). Verified this pass. Distinct from
  analysis2 B8's jitter re-roll, which is two lines
  above in the same function.
- **analysis B11 - corrupted comment in `MainFrame`**
  (lines 202-204, a duplicated phrase "and which
  carries no lockdown gate"). Comment-only.
- **analysis2 L9** stale comments above. Comment-only.
  Analysis2 also lists the `HeartbeatSeconds` confusion;
  analysis's scaling document uses the 120/60-70
  numbers correctly without noticing the unused
  constant.

## Retractions respected (do not re-chase)

Analysis1 verified and retracted five candidates. This
pass confirmed analysis2 did not re-open any of them,
and they stay closed:

- **analysis B1 (D beacon can exceed 250 bytes): closed.**
  Worst case about 159 bytes, field-by-field. Analysis2
  independently computes headroom and claims no
  overflow. Closed.
- **analysis B3 (coalesce updates payload/kind but not
  priority): downgraded to latent fragility.** All 12
  `SendWhisper`/`SendChannel` call sites encode the kind
  in the coalesce key, so the stale-priority state is
  unreachable today. Worth a comment at the coalesce
  branch, not a fix. Analysis2 does not flag it. Keep
  closed.
- **analysis B7 (Unpack trailing "~" yields an empty
  field): downgraded to robustness note.** No current
  sender emits a trailing tilde, and Inbox validates
  field counts. Analysis2's L4 (truncation of over-long
  packets) is a different sub-issue in the same function
  and is kept as hardening; do not conflate the two.
- **analysis B10 ("+N more" uses error red): retracted.**
  `PortalsTab.lua:583` uses `|cff78c778`, the green
  accent, not the error red `|cffcc7777`. Consistent,
  not a defect. Analysis2 never claims otherwise.
- **Beacon overflow of the outbox under 24-rider
  heartbeats: measured, not a bug.** 25 messages drain
  in about 25 seconds, inside the 60-second period.
  It is contention context, handled in `01`.

## What analysis2 checked and found sound (corroborating)

Analysis2's "checked and found sound" section states:
only the event sender is trusted for identity; `A`/`N`
are gated on a pending outgoing request; `CleanField`
scrubs control characters, `~` and `|`; every field is
capped; gossip names are dropped from the tail until
the packet fits; `Util.Plain` guards live reads feeding
comparisons; the `GetTime` (boot) versus `time` (epoch)
clock split is consistent at module boundaries;
instance pause gates at the single `Enqueue` chokepoint;
saved-variable defaults are deep-copied and migrations
idempotent. Analysis1 did not systematically list sound
areas (except through its retractions), so this is
independent corroboration rather than disagreement.
One qualification: the saved-variable praise needs the
analysis2 L6 qualification for request tables (above).

## Why the two hunts missed each other's findings

The methods explain the disjointness, and neither
method is strictly better. Analysis1 probed the harness
and kept only what survived a probe or an exact code
citation, recording retractions. Probing surfaces
emergent behaviour (join cascades, rider starvation
sets) that pure reading tends to state as "cap 24" and
move on, which is exactly what analysis2 did with the
rider cap. Analysis1's verified-only filter also means
its absence of a finding is not evidence of absence.
Analysis2 read slices and verified the API enum, which
surfaces static defects (unconditional `CheckChannel(true)`,
lifetime counter, TTL mismatch, missing field checks)
that analysis1's probe-driven pass did not target.
Analysis2's lack of probes is why its scaling numbers
were estimates and why one of them was wrong.
Future passes should do both: code-cite everything,
probe the performance and fairness claims.

## Merged fix order (adopt; details in `07`)

1. analysis B5 coalescing (probe-verified, both sets
   agree) - WHEN first, then active-tab-only measured.
2. analysis2 B2 plus analysis2 B3 (hard-fail window,
   result 12) - one Transport pass, needs the harness
   to return 12 (capability exists; no test sets it).
3. analysis B8 invite lockdown gate - before any batch
   accept work.
4. analysis B2 rider rotation.
5. analysis2 B1 auto-join gate.
6. analysis2 B4 whisper TTL helper.
7. analysis2 B5 request rate limit plus analysis2 F2
   price-match display.
8. analysis2 B6 `SendBeacon` freshness, then the
   delivery-callback split, together with analysis B4
   whisper stamp.
9. analysis2 B7 payment plausibility check.
10. Bundle: analysis B9 wording, analysis2 B8 jitter,
    analysis B6 dead condition, analysis2 L3, L4, L8,
    L9, analysis B11.
