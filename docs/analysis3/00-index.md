# Muber analysis 3 - comparison of analysis and analysis2

Analysis only. No production code, no tests, no commits, no release.
This directory is temporary scratch for review, like `docs/analysis/`
and `docs/analysis2/`. Nothing here supersedes the code; it supersedes
neither set of findings on its own. Where the two sets disagree, this
pass re-checked the code and says which claim survives.

## Management summary

- **The two passes are complementary, not redundant.** Each found
  real problems the other missed. The bug lists barely overlap:
  `analysis/` verified five findings with throwaway harness probes
  (refresh amplification, invite lockdown gate, rider starvation,
  whisper stamp, false accept message) and analysis2 found five
  different confirmed defects by code reading plus API verification
  (auto-join bypass, lifetime hard-fail counter, `TargetOffline`
  handling, whisper listing TTL, unthrottled trusted-price requests).
  Treating either set alone as "the" findings would miss half the
  substantive defects. The union, adjudicated below, is 12
  substantive findings plus a cosmetic bundle.
- **One material disagreement was adjudicated against analysis2.**
  Analysis2's scaling document claims a 200-client channel
  sustains about 16 packets/second from periodic channel pings.
  That is wrong: `PingChannel` is only ever called on channel join
  (`Core/Net/Beacons.lua:224`), so channel queries produce a burst
  on joins, not a steady stream. Analysis1's steady-state model
  (about 1 packet/second per user at N=100, wire not the constraint
  until the thousands) is correct, and its probe-measured join
  cascade (20 joins, 140 inbound packets, 120 Find-tab rebuilds)
  is the right picture of what actually hurts. Both agree on the
  real ceiling: the client, specifically refresh amplification
  and outbox contention, not server bandwidth.
- **The themes decision was made by the maintainer after this
  pass and supersedes it.** Palette token layer plus a Settings
  dropdown with selectable built-in themes now (Classic,
  Midnight, Warm Tavern, High Contrast), no custom textures,
  built-in Blizzard textures and atlases only. See the updated
  `04` and rank 6 in `07`. The token layer still lands first
  inside that work, with a zero-visual-change proof.
- **The feature lists use colliding numbers and different
  selection criteria.** Analysis1's `F1` to `F8` (market price
  benchmark, batch accept, ride history, directory, sounds,
  same-zone filter, two deferrals) are all no-wire-change and
  offline-testable. Analysis2's `F1` to `F12` (delivery
  confirmation, price-match, ride-count wire field, usual price,
  favorites-first, per-day stats, away state, request-again, four
  rejections) are trust-focused, one of them a wire change. Both
  reject auto-casting, payment enforcement, cross-faction
  discovery and a shared database. The merged roadmap in `07`
  sequences analysis1's local batch first, then analysis2's
  trust batch, because the confirmation backlog is the binding
  constraint analysis1 measured.
- **The process conclusions agree on the diagnosis and split
  on one remedy.** Both: implementation is fast, human in-game
  confirmation is the bottleneck, geometry rework is the largest
  single class of churn, keep the gates and decision log.
  Analysis1 prescribes batching verification by proof shape and
  enforcing tracker-only rows for small tickets. Analysis2
  prescribes a two-tier process in which layout-only changes
  skip release gates. This pass takes analysis1's remedy and
  rejects analysis2's release-skipping tier: a tag-triggered
  publisher cannot ship unbatched, unreleased changes, and the
  confirmation-before-close rule is exactly what keeps the
  history clean.
- **Method matters for weighting.** Analysis1 used harness
  probes, so its performance numbers outrank analysis2's
  estimates. Analysis2 verified the Forever
  `SendAddonMessageResult` enum through the `wow` MCP server,
  so its claim that result 12 exists outranks analysis1's
  "needs measurement" for that specific fact. Analysis1 also
  recorded five retracted candidates; analysis2 did not
  re-chase them, and this pass respects those retractions.
  Absence of a finding in one set is not evidence of absence:
  analysis1's verified-only filter excluded exactly the class
  of code-provable defects analysis2 swept up.

## Documents

| File | Question answered |
| --- | --- |
| `01-scaling-comparison.md` | Where the two scaling models agree, where analysis2 overstates, and the corrected model. |
| `02-bugs-comparison.md` | Full crosswalk of the two bug lists, adjudicated, with retractions respected. |
| `03-ui-comparison.md` | Conservative engineering pass versus Find-tab redesign: what to sequence first. |
| `04-artstyle-themes-comparison.md` | Theme comparison, updated with the maintainer decision: token layer plus dropdown now, no custom textures. |
| `05-features-comparison.md` | Two differently numbered feature lists mapped onto one merged, sequenced set. |
| `06-process-velocity-comparison.md` | Same diagnosis, different remedies: batching and tokens versus two-tier process. |
| `07-synthesis-what-to-take-forward.md` | The single ranked, rated master work list: one row per implementable item, with code evidence, recommendation, proof and dependencies. |
| `08-combat-lockdown-audit.md` | Combat-guard audit against the code: confirmed defects, structural gaps, unknowns to verify in game, and what is gated correctly. |

## Baseline evidence for this pass

- `lua5.1 tools/check.lua`: PASS. `lua5.1 tests/run.lua`: 238
  passed, 0 failed. Same baseline as analysis2 (analysis1
  recorded 237 at 03:51; one test was added by the beta.7
  round).
- Snapshot drift: analysis1 is dated 2026-12-24 03:50-03:52
  (314 commits, 19 open tickets, version 0.16.0-beta.6);
  analysis2 is dated 12:37-12:43 (322 commits, 14 live tickets,
  version 0.16.0-beta.7). Count differences are time drift,
  not contradiction. Analysis2's counts supersede for
  anything dated after its write time.
- Disputed claims re-verified this pass against the code by
  grep and slice reads: `InvitePlayer` gating, `SendToRiders`
  sort and cap, `RememberWhisperAttempt` position,
  `OnChannelEvent`, `HardFailure`, `FlushQueue` cantSend
  handling, `Enqueue` probeAt reset, `PingChannel` callers,
  `HeardQuery` quiet keys and delays, `RequestPortal` TTL,
  `SendRaw` result fallthrough, `HandleIncomingRequest` price
  handling, `RecordPaymentReceived`, `SendBeacon` freshness
  update, `Protocol.Unpack`, `Presence.Receive`, `StatusText`,
  minimap `Show()` gating, Find-tab pitch and note width,
  `FindIncoming` dedupe, harness `sendResult` support. A few
  analysis2 latent items (L2, L5, L6, L9) are reported as
  analysis2-only and were not re-verified; they are labelled
  as such wherever they appear.
- Iteration pass (2026-12-24, after the maintainer's theme
  decision): all `07` rows re-grounded in `file:line`
  evidence; the Find-tab cell pitch corrected (portal cells
  are 20px at pitch 62, the 34px/46px figures belong to the
  request-panel destination buttons); a full combat-guard
  audit added as `08`, which found the `AGENTS.md`
  description of `UI/MainFrame.lua` stale (it has combat
  gating via `Util.CanMutateUI`), one unguarded protected
  action (auto-invite), and `HideChannel` mutating Blizzard
  chat frames on every refresh.

## Decisions made in the user's place (unattended)

1. Analysis only, no release, no commits, no
   `docs/DECISIONS.md` edits, mirroring the analysis2 pass.
   Decisions are recorded here and in `07`.
2. One comparison document per topic plus this index and a
   synthesis document, each opening with a management
   summary. The two source sets are cited as `analysis/`
   (dated 2026-12-24, written first) and `analysis2/`
   (written second, same day).
3. Bug and feature numbering from the source sets is kept
   verbatim but always namespaced (`analysis B5`,
   `analysis2 B5`, `analysis F1`, `analysis2 F1`), because
   the two sets use the same labels for different things.
   The synthesis proposes fresh labels for any future
   tickets so the collision cannot recur.
4. Where a claim could not be re-verified this pass, the
   document says so instead of laundering it into a fact.
5. No em dashes anywhere (AGENTS hard rule 11).
6. Iteration decisions (maintainer, 2026-12-24): themes are
   token layer plus dropdown now, no custom textures,
   built-in Blizzard textures and atlases only. The
   synthesis is a ranked, rated master list (`07`) rather
   than batch prose, and a combat-lockdown audit (`08`)
   was added because the first pass never audited guards
   systematically.
7. Draft layout adopted (maintainer, 2026-12-24):
   `docs/analysis2/img/02-proposed-find.png` is the Find
   tab acceptance target, not a mood board. Palette
   tokens vary color and alpha per theme; layout tokens
   carry the draft geometry once, shared by all themes
   (see `03`, `04`, `07` W-06, W-07, W-16).
