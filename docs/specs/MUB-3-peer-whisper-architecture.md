# MUB-3: peer and whisper communication architecture evaluation

Status: Option B (B1, B2, B3) implemented and shipped in 0.11.0-beta.11,
awaiting in-game confirmation. B4 stays deferred pending in-game API
probes. Filed 2026-12-18 after the beta.10 release, per the maintainer's
request to evaluate whether the current peer/whisper architecture is the
right fit, how Wuber and other addons solve the same problem, and whether
a library should replace any of it.

## Implementation status (beta.11)

- B1 (freshness gate): `Discovery.WhisperRound` skips non-contact,
  non-direct candidates whose latest suggestion is older than
  `ProbeFreshWHO` (30 min, WHO/LEGACY/UNKNOWN), `ProbeFreshHelper` (2 h,
  HELPER/SEED) or `ProbeFreshGossip` (2 h, GOSSIP). Contacts and directly
  heard peers keep their existing bounds. Regression test: "MUB-3 B1:
  stale WHO and helper candidates are not probed".
- B2 (escalating back-off): `Discovery.MarkOffline` counts consecutive
  not-found bounces per name key in `MuberDB.network.bounces` and cools
  down 300 s / 1800 s / 3600 s (first / second / third-or-later). Inbound
  traffic (`TouchOffline`) resets the count; records older than
  `OfflineBounceDecay` (24 h) start over. The offline prune TTL grew to
  `OfflineCooldownThird + 60` so an escalated record survives its own
  cooldown. Regression test: "MUB-3 B2: consecutive not-found bounces
  escalate the back-off and inbound resets it".
- B3 (runtime calibration): a not-found-shaped line that matches no
  recent whisper while a probe flowed within `ProbeFlowWindow` (120 s)
  builds a suspect streak; `NotFoundSuspectStreak` (3) in a row trips
  `NS.State.notFoundSuspectUntil` (pause 300 s), prints a warning, and
  pauses automatic `WhisperRound` calls (forced `/muber` scans still
  answer). A line with no recent probe behind it resets the streak, so
  user-caused lines never trip it. Observable in `NS.State`
  (`notFoundSuspectStreak`, `notFoundSuspectUntil`). Regression tests:
  "MUB-3 B3: unmatched not-found lines during active probing pause the
  rounds and warn" and "MUB-3 B3: a not-found line with no probe behind
  it never trips the suspect flag".
- B4 (pre-send `RequestCanLocalWhisperTarget` presence check): deferred
  until the open questions below are answered in game.

## Question

Muber discovers peers (channel, WHO, gossip, helper, seeds), probes them
with hidden addon whispers, and hides the game's "No player named 'X' is
currently playing." response with a chat filter plus whisper
correlation. MUB-1 showed the correlation path can fail silently for
releases (beta.5 through beta.9: lines visible, back-off never ran,
probe storm continued). Is the architecture itself the problem, or the
implementation? What do Wuber and other Forever addons do differently?

## Method and sources

- Wuber cloned at `55fb4fc` (2026-12-18) from github.com/wuberAddon/wuber
  and read directly: `Wuber/Net/Base.lua`, `Wuber/Net/Transport.lua`,
  `Wuber/Net/Discovery.lua`, `docs/POLITE-SENDING.md`,
  `docs/FIELD-NOTES-WOW-FOREVER.md`, `docs/THIRD-PARTY.md`,
  `ARCHITECTURE.md`.
- Muber side: `Core/Net/Discovery.lua`, `Core/Net/Transport.lua`,
  `Core/Constants.lua`, `KNOWLEDGE.md`, MUB-1 field data (beta.9).
- Forever API surface confirmed with the API tools on 2026-12-18:
  `C_ChatInfo.RequestCanLocalWhisperTarget` exists (callable as a
  global), and `CAN_LOCAL_WHISPER_TARGET_RESPONSE` exists with payload
  `(whisperTarget: WOWGUID, status: ChatWhisperTargetStatus)`.

## Findings: how Wuber solves it

Wuber runs the same problem domain (hidden-addon-whisper peer network on
Forever) at larger scale. Its not-found handling is layered; the chat
filter is the last layer, not the first.

### Layer 1: do not whisper to players you have not heard from lately

Wuber's own field notes state the rule (FIELD-NOTES 4.8): "do not whisper
players you have not heard from lately. Break it: system-line spam on the
sender's screen." The targeting code enforces it with freshness gates
(`docs/POLITE-SENDING.md`, `Wuber/Net/Discovery.lua`):

- Gossip-passed names are only asked when seen within 10 minutes
  (`GOSSIP_AGED_ASK = 600`).
- A driver heard on the channel within 90 s gets no whispered Q
  (`CHANNEL_FRESH = 90`).
- Stale saved drivers (heard over 24 h ago, `SEEN_STALE = 86400`) are
  not asked while the window is closed.
- Unconfirmed names get at most 2 Qs, then are dropped
  (`UNCONFIRMED_TRIES = 2`).
- A round asks at most 8 names, 1 s apart (`ROUND_MAX`, `ROUND_STEP`).

Wuber deliberately does NOT use /who for production discovery
(FIELD-NOTES 14.2: click-only, 50-row cap, 2 s server refusal, the Who
window can open by itself). Its pools are channel traffic, gossip, a
bundled starter list, community lists, and the founders' directory.

### Layer 2: ask the game before whispering (pre-send presence check)

`Wuber/Net/Transport.lua` (around lines 780-895): where a GUID is known
(Drive customer record, or a party/raid unit with the same name key),
Wuber calls `C_ChatInfo.RequestCanLocalWhisperTarget(guid)` before the
whisper and holds the message until `CAN_LOCAL_WHISPER_TARGET_RESPONSE`
answers (status: 0 can, 1 can (guild), 2 offline, 3 wrong faction) or a
timeout. An offline answer, once proven, means the message is not sent
at all: the not-found line never exists to hide.

### Layer 3: runtime self-calibration (never trust the mechanism)

Wuber does not trust the pre-check until the game proves it
(`ask.proven` / `ask.gaveUp`): the first "offline" answer still sends the
whisper, and that whisper becomes a test. If the game's not-found line
comes back within `NOT_FOUND_WINDOW` (10 s, `Wuber/Net/Base.lua:646`),
offline answers are PROVEN and suppression starts. If the line never
comes, the answer was wrong, asking is given up for the session, and
everything goes back to sending as always. The code's own words:
"Giving up beats proven." When a message is suppressed after proof,
Wuber injects a synthetic not-found event into its own handler
(`tellNotFound`) so its internal back-off bookkeeping runs exactly as
if the line had printed, while the chat frame never sees it.

### Layer 4: chat filter as the fallback (the layer the maintainer guessed)

Confirmed: Wuber registers `ChatFrame_AddMessageEventFilter` (or the
`ChatFrameUtil.AddMessageEventFilter` fallback) on `CHAT_MSG_SYSTEM`
(`Wuber/Net/Base.lua`, `addFilters`). The filter (`W.SystemFilter`)
hides a not-found line when the name is a known Wuber driver, or was
whispered to within the last 10 s. Two details matter:

- The name pattern is built from the client's OWN format string:
  `ERR_CHAT_PLAYER_NOT_FOUND_S` when present (locale-aware), escaped,
  `%s` replaced with `(.+)`, anchored `^...$`; hardcoded English only as
  fallback (`W.NotFoundName`, `Wuber/Net/Base.lua:521-534`). Because the
  pattern comes from the client's own string, it cannot drift from the
  client's quote style or wording.
- Hiding is claim-based (`W.ExpectNotFound` / `W.OwnNotFound`): each
  whisper makes one claim on one line; the filter hides one line per
  claim and spends it, with per-frame dedup so every chat frame gives
  the same answer for the same line. A line after the claims (the
  player's own /w to the same person) stays visible.

### Layer 5: escalating back-off

After "No player named": no Q for 300 s (`OFFLINE_FOR`); 1800 s for a
founder seed or a second consecutive bounce (`OFFLINE_FOUNDER`); 3600 s
from the third bounce, during which only a ride's own messages may go
(`OFFLINE_AGAIN`). Any whisper from that player ends the back-off.

### Ecosystem corroboration

FIELD-NOTES 13.9: two other Forever addons hide the not-found line
"only within a few seconds of their own whisper" - the same
correlate-then-hide shape, short window. FIELD-NOTES 13.3: hidden addon
whispers are the message type the live realms still carry between
strangers, budgeted about 10 per prefix then about 1/s. The ecosystem
pattern is: pace hard, correlate tightly, hide briefly, back off.

## Findings: Muber's current architecture

Already aligned with Wuber (no change needed):

- Same filter surface: `Transport.InstallFilters` registers
  `CHAT_MSG_SYSTEM` + `CHAT_MSG_CHANNEL` filters through the same two
  APIs (`Core/Net/Transport.lua:594-641`).
- Same pacing budget family: QueryCap 16/70 s, QueryGap 45 s, GossipCap
  6/60 s, GossipFresh 1800 s, MaxPeers 30, OfflineCooldown 300 s mirror
  Wuber's Q_CAP, Q_GAP, GOSSIP_CAP, GOSSIP_FRESH, PEERS_MAX, OFFLINE_FOR.
- Same name-key normalization on both sides of the correlation
  (`UtilMod.NameKey`), format-string-first exact match
  (`ExpectedNotFound`), tolerant regex fallback (beta.10).
- Gossip is freshness-gated: only names seen within GossipFresh are
  passed on (`Discovery.GossipNames`).
- SilentProbeLimit gives a trusted silent peer one probe per episode,
  the same "one Q then leave alone" discipline Wuber applies.

Gaps, in the order they cost Muber:

1. **No freshness gate on the probe path.** `WhisperRound` selects from
   every candidate source (GOSSIP, HELPER, SEED, WHO, LEGACY) with only
   offline/maxed/gap checks; `seenAt` is used for sorting, never for
   eligibility. A WHO snapshot name that logged out before the probe is
   whispered to anyway, and re-whispered every CandidateRetryGap (300 s)
   until CandidateTries runs out. The beta.9 field session showed
   exactly this: 49 WHO candidates, stale names re-probed in batches
   every ~60 s, names repeating on the ~5 min retry gap. This is the
   storm, and it is Wuber's rule 4.8 broken on purpose (WHO is a
   production source in Muber).
2. **Correlation is a single point of failure with no runtime
   awareness.** Suppression, back-off, and the SILENT path all depend on
   `MatchRecentNotFound` matching. When it stopped matching (cause under
   confirmation via beta.10 diagnostics), every defense died silently:
   five betas of visible lines and a probe storm surfaced only through
   manual playtest reports. Wuber's calibration layer exists precisely
   so a broken not-found mechanism announces itself and degrades to
   "send as always" instead of failing invisibly.
3. **Flat back-off.** OfflineCooldown is 300 s regardless of bounce
   count; Wuber escalates 300 / 1800 / 3600.
4. **No pre-send presence check.** Muber never asks the game whether a
   whisper target can receive. Applicability is limited (see options),
   but the API exists on Forever (confirmed above) and Wuber proves the
   pattern works there.

## Design options

### Option A: keep the current architecture, harden reactively

Fix correlation as beta.10 does, tune from the diagnostics, stop.

- Rating: 6/10. Fixes the known failure but keeps the single point of
  failure and the reactive-only defense. MUB-1's history is the evidence
  that reactive-only defenses fail silently.

### Option B: adopt Wuber's defense-in-depth (recommended)

Four additive changes, no wire-format changes, no new dependencies:

- B1. Freshness gate on probe targets: a candidate is probe-eligible
  only when `seenAt` is within a bounded age (suggested: 30 min for
  WHO/LEGACY, 2 h for HELPER/SEED, gossip already gated). Kills the
  storm at the source: fewer whispers to dead names, fewer lines.
- B2. Escalating back-off: 300 s first bounce, 1800 s second, 3600 s
  third; any inbound traffic from the name resets. Mirrors Wuber's
  OFFLINE_FOR / OFFLINE_FOUNDER / OFFLINE_AGAIN.
- B3. Runtime calibration of the correlation: when a not-found-shaped
  line arrives that matches no recent whisper while probes are flowing
  (beta.10's new counters already detect this), Muber flags the
  mechanism as broken: pauses the probe class that produced the
  mismatch, prints a prominent `/muber debug` warning, and keeps the
  reactive path from pretending to work. This is the layer whose
  absence let beta.5-beta.9 ship broken.
- B4. Pre-send presence check where a GUID is known (party/raid units
  matched by name; never for name-only strangers, since no name-to-guid
  API exists on Forever): `RequestCanLocalWhisperTarget` +
  `CAN_LOCAL_WHISPER_TARGET_RESPONSE`, with Wuber's calibration (first
  offline answer still sends and tests; unproven means give up) and
  synthetic-event injection for internal bookkeeping. Ship behind the
  same guard-everything pattern as MUB-2's pending API probes, because
  Forever behavior is unmeasured.

- Rating: 9/10. B1 removes most bounces before they happen; B3 makes a
  broken mechanism loud instead of silent; B2 caps the residual storm;
  B4 removes lines entirely where GUIDs exist. All patterns are proven
  in a sister addon running the same client. Cost: moderate
  implementation and test surface; B4 needs in-game probing first.

### Option C: full Wuber parity

Option B plus claim-based hiding (one line per whisper, spent), the
permissive hide rule (hide not-found for any KNOWN name even without a
recent whisper), and Wuber's channel-copy fallback.

- Rating: 7/10. The permissive hide rule contradicts the maintainer's
  beta.10 decision (user-caused not-found lines stay visible);
  claim-based hiding is a marginal gain over the current receipt
  approach; the channel-copy fallback solves a problem Muber has not
  observed. Complexity high, benefit low for this addon's scale.

### Option D: replace with a library

- Rating: not applicable, 2/10 as a direction. No library solves this
  problem domain: Wuber, the more mature reference in the same
  ecosystem, bundles zero Lua libraries ("Lua libraries (Ace3,
  LibStub, CallbackHandler and the like): none", `docs/THIRD-PARTY.md`).
  AceComm and friends route addon messages; they do not do presence,
  not-found correlation, or chat filtering. The ecosystem pattern IS
  hand-rolled channel + paced whispers + filters. Adding a dependency
  would also require relaxing AGENTS.md hard rule 3 for zero benefit.

## Recommendation

Option B, in order B1, B3, B2, then B4 after in-game API probes.
Option A's beta.10 fix stays as the correlation hardening underneath;
B3 is what keeps the next format drift from shipping silent.

What beta.10's playtest adds to this decision: the split counters
(extract-failed / whisper-missing / whisper-stale) will name the beta.9
failure cause. If extract-failed dominates, the quote theory is
confirmed and B3's calibration is proven valuable by history alone. If
whisper-missing dominates, the whisper entry never existed at line
time, which points harder at B1 (probe targets that were never really
whispered to, or addresses that diverge from names) and at the
diagnostics' ring-buffer excerpts.

## Open questions

- Does Forever deliver `CAN_LOCAL_WHISPER_TARGET_RESPONSE` at all, and
  with which statuses? Wuber has "not yet seen this call in the real
  game" (their comment); Muber must probe before shipping B4, the same
  way MUB-2 is parked pending probes.
- What probe-target age bound fits Muber's WHO-driven discovery? The
  beta.9 session (49 candidates, ~60 s batches) suggests 30 min is
  already generous; measure first.
- Should the calibration pause be per-source (WHO only) or global?
  Per-source keeps gossip and contacts flowing; global is simpler.

## Grounded facts worth keeping (candidate for KNOWLEDGE.md on resolution)

- Wuber hides not-found lines with a CHAT_MSG_SYSTEM chat filter built
  from the client's own `ERR_CHAT_PLAYER_NOT_FOUND_S` format string,
  claim-based, 10 s window, plus a pre-send `RequestCanLocalWhisperTarget`
  check with runtime calibration. (wuber@55fb4fc, Net/Base.lua,
  Net/Transport.lua)
- `C_ChatInfo.RequestCanLocalWhisperTarget` and
  `CAN_LOCAL_WHISPER_TARGET_RESPONSE` exist on Forever per the API
  tools (2026-12-18); in-game behavior unmeasured by either addon.
- Wuber bundles no Lua libraries; the ecosystem pattern for
  addon-to-addon presence is hand-rolled. (wuber@55fb4fc,
  docs/THIRD-PARTY.md)