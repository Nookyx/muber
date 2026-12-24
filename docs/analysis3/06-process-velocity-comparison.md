# 06 - Process and velocity: comparison

## Management summary

The two process documents agree on the diagnosis
almost completely: implementation is the fastest part
of this project, the serial human in-game confirmation
loop is the bottleneck, geometry rework is the largest
single class of churn, and the gates, decision log,
`KNOWLEDGE.md` and rule 1 should be kept. They differ
in what they prescribe, and the differences are worth
resolving rather than averaging. Analysis1 prescribes
batching verification by proof shape, enforcing
tracker-only rows for small tickets, building a layout
token layer with a width-measurement helper, and
porting more two-client logic into the harness.
Analysis2 prescribes a dirty-flag active-tab-only
refresh plus pooled rows, behaviour tests with golden
geometry only for the shell, a send-result matrix in
the harness, a two-tier process that skips release
gates for layout-only changes, splitting the two fat
modules, and a scale smoke test. Take both sets except
one: reject analysis2's release-skipping tier. Batching
verification by proof shape (analysis1) and enforcing
tracker-only rows achieve most of the same throughput
gain without making changes unshipped and invisible.
The snapshot numbers differ only by time: analysis1 was
written at 03:51 with 314 commits, 19 tickets and 237
tests; analysis2 at 12:37 with 322 commits, 14 tickets
and 238 tests. Analysis2's counts supersede; neither
set contradicts the other's history.

## Agree (take from both)

- **Implementation is fast; confirmation is slow.**
  Analysis1 measured 314 commits in 8 days (88 docs,
  33 features, 22 fixes, 23 beta releases) with a
  237-test suite green offline in seconds, and 19
  tickets every one at "awaiting confirmation". Analysis2
  measured 322 commits, a 55 KB `VERIFICATION.md` of
  471 lines, and 13 of 14 live tickets "implemented,
  awaiting confirmation" at beta.7. The agent side
  outruns the single maintainer's in-game session by an
  order of magnitude; the queue is stuck on proof, not
  on code. This is the central fact both documents
  state.
- **Geometry rework dominates.** Analysis1: MUB-36
  (driver note visible to riders) took 12 commits
  across 4 beta rounds for one fact (a 200-pixel
  column assumed 8 pixels per character for a 25-char
  name). Analysis2: the last fifteen commits were five
  "re-harmonize / tighten / align" UI commits, three
  documentation-only round-closing commits and two
  releases, and MUB-86 to MUB-90 are five consecutive
  single-line visual fixes each with its own release.
  Same phenomenon, later snapshot.
- **Keep the gates and the knowledge base.** Analysis1's
  "what the process buys" section: no fix-commit
  regression survived into a beta; `KNOWLEDGE.md` keeps
  the MUB-1 not-found saga from being re-derived;
  `DECISIONS.md` keeps unattended decisions from being
  re-litigated; rule 1 (ask, do not guess) keeps rework
  geometry-class rather than direction-class. Analysis2
  says the same about `AGENTS.md` hard rules and the
  harness architecture. No disagreement. Analysis1's
  R6 ("do not cut: the gates, the decision log,
  `KNOWLEDGE.md`, rule 1, and the confirmation-before-
  close rule") and analysis2's "leave alone" list
  (module registry and TOC, the single event frame,
  hard rules, harness architecture) are compatible.
- **The harness should carry more proof.** Analysis1's
  C4 and R4: `tests/harness.lua` already runs
  multi-client worlds (the booking request-accept
  round-trip is offline-testable), so logic-level
  two-client scenarios should move into the harness
  and leave only platform fidelity (secret values,
  lockdown, throttle, real chat) for in-game legs.
  Analysis2's R3 (send-result matrix 0 to 12, throttle
  windows, secret not-found delivery) and R6 (scale
  smoke test with 120 listings) are specific instances.
  Take all of it; R3 is the highest-value harness work
  because it makes analysis2 B2/B3 testable (the
  harness already supports arbitrary `sendResult`
  values, verified this pass; no test sets 12).
- **Refresh coalescing is also a velocity fix, not
  only a performance fix.** Analysis1's R5: a UI that
  rebuilds 120 times per join wave makes every playtest
  session feel slower than it is, corrupting the
  maintainer's feedback signal. Analysis2's 06 makes
  the same point structurally: every refresh repaints
  everything, so a tab cannot be changed in isolation
  and the typing guards exist because refreshes are
  indiscriminate. Take both framings; they point at the
  same U1 work.

## Differ: remedies

### Layout tokens versus golden-geometry-only tests

Analysis1's C2 and U2: geometry lives in code, not in
data; every tab re-anchors by hand with literals, so
each geometry guess is tested in-game. The fix is a
`UI/Layout.lua` token layer plus a width-measurement
helper (a harness check that candidate strings fit
column widths against the documented caps). Analysis2
has no layout token layer; its R2 moves coordinate
assertions out of the two over-limit test files
(1160 and 1036 lines against a 900-line warning) into
two small golden files (shell invariants only: window
size, tab strip spans content width, 6-pixel header
gap, content fits) and converts the rest to behaviour
tests ("a selected driver shows its prices in the
request bar", "a free driver shows FREE, not 0g").

These are compatible and both are needed: tokens in
production make geometry edits offline-checkable;
golden tests keep the test files from pinning every
pixel. Analysis2's R2 without U2 reduces test churn
while leaving production literals scattered; U2
without R2 centralizes geometry while leaving 2000
lines of coordinate assertions. Merged position: U2
first (zero visual change, prove with both gates), then
R2. Analysis2's R1 active-tab-only refresh is a
separate, more aggressive step: analysis1's U1 keeps
"refresh every built tab" semantics and changes only
WHEN; analysis2 changes WHAT (active tab plus badge).
Take U1 first, measure, then consider active-tab-only.
Analysis1's U3 applies the same discipline to pooling:
only if post-U1 profiling still shows rebuild cost.

### Two-tier process: take analysis1's batching, reject analysis2's release-skipping

Analysis1's R1: batch verification sessions by proof
shape, not by ticket - single-client UI legs in one
session, two-client legs in another, negative tests in
a third. The MUB-78 to MUB-85 UI batch (8 tickets, one
round) already proves the pattern. Its R3: enforce
tracker-only rows for small tickets more strictly
(copy changes, single-constant tweaks, comment fixes
should not spawn spec files), reserving specs for
design decisions or wire impact - the workflow README
already permits this, but practice drifts.

Analysis2's R4: Tier 1 (layout, copy, color, geometry)
gets a behaviour test or none, both gates, a changelog
line, no spec, no new `VERIFICATION.md` section beyond
one playtest line, and "batch several Tier 1 changes
into one release". Tier 2 (wire, saved variables,
network, behaviour) keeps the full process.

The overlap is real (batching, lighter ceremony for
small changes). The difference is "batch into one
release" versus "skip release gates". Reject the
second half. Releases here are tag-triggered and the
`muber-release` skill is the publisher cockpit; a
Tier 1 change that skips the release does not ship,
it accumulates invisibly, and the confirmation-before-
close rule (which analysis1 explicitly says not to cut)
becomes unenforceable. The merged position: analysis1's
batch-by-proof-shape plus tracker-only enforcement,
with analysis2's Tier 1 reduced to "no spec, one
playtest line, batched into the next release" - which
is analysis1's R1/R3 with the tier vocabulary kept.
`AGENTS.md` already distinguishes wire changes by
requiring a compatibility statement; making the
process tiers explicit the same way is worth one
paragraph, as analysis2 suggests, but the paragraph
must not exempt Tier 1 from the release.

### Module splits (analysis2 only)

Analysis2's R5 proposes extracting `Core/Net/Channel.lua`
(join/leave, filters, slot swaps) from
`Core/Net/Transport.lua` (738 lines) and
`Services/Bookings.lua` (incoming, outgoing, payment,
reviews) from `Services/PortalServices.lua` (892 lines),
as pure moves with a green gate before and after, only
after R1 to R3 strengthen the safety net. Analysis1
never proposes this. It is sound - both files are the
only production files over 700 lines and both are
already separated by comment banners - and it directly
helps the Transport pass (analysis2 B2/B3/B6, analysis
B4) and the booking work (batch accept, delivery
confirmation). Take it, sequenced after the safety-net
work, not before. Analysis1's U2 token layer reduces
the need slightly but does not remove it.

### Release-train batching (analysis1 only)

Analysis1's C5: batching is correct for playtest
economics (one session covers many tickets) but a
one-line fix waits behind the train, and the
beta-review-comments-become-tickets rule grows the
queue faster than it drains. Analysis2's evidence
(MUB-86 to MUB-90, each single-line visual fix with
its own release) is the same observation from the
other side. Merged position: keep the train, but let
Tier 1 changes ride it in batches (see above), and let
the playtest skill batch by proof shape. Do not add
release frequency for single fixes.

## Snapshot drift (not disagreement)

| Measure | analysis (03:51) | analysis2 (12:37) |
| --- | --- | --- |
| Commits | 314 | 322 |
| Open tickets | 19 | 14 |
| Tests passing | 237 | 238 |
| Version | 0.16.0-beta.6 | 0.16.0-beta.7 |
| `VERIFICATION.md` | 26 numbered sections | 471 lines, 55 KB |

Analysis2's five MUB-86 to MUB-90 tickets are the
beta.7 round that analysis1 predates; its "19 tickets
awaiting confirmation" and analysis2's "13 of 14" are
the same backlog at different times. Use analysis2's
numbers for anything current, analysis1's commit-type
breakdown (88 docs, 33 features, 22 fixes, 23
releases) for the shape of the history, which
analysis2 does not repeat.

## Merged velocity sequence

1. analysis1 U1 coalescing (WHEN only) and analysis2
   R3 send-result matrix - no production behaviour
   change in R3, performance fix in U1, both make
   everything after safer.
2. analysis1 U2 layout tokens plus analysis2 R2 golden
   geometry tests.
3. The Transport bug pass (analysis2 B1/B2/B3/B6,
   analysis B4/B8) and analysis B2 rider rotation,
   with analysis2 R5 module splits as pure moves
   around it.
4. analysis2 R6 scale smoke test to pin the refresh
   and pooling behaviour.
5. Process: batch verification by proof shape,
   tracker-only enforcement for small tickets, explicit
   tiers in `AGENTS.md` without release exemption.
