# 06 - Why implementation is slow, and what to change

## Management summary

Implementation is slow for structural reasons, and the
evidence is in the repository itself: 322 commits, most of
them small pixel and wording fixes to the same five tabs,
with a 55 KB `docs/VERIFICATION.md` and a tracker where
almost every shipped item still says "awaiting confirmation"
because in-game proof needs two live clients and a mage
with portal spells. Four structural causes dominate:

1. **Layout is asserted as behaviour.** Two test files
   exceed the 900-line warning (1160 and 1036 lines), and
   they pin absolute pixel coordinates for nearly every
   control. A 4 px spacing change therefore means editing
   the feature, the tests, and the playtest notes, three
   times, for one visual decision. The harness measures
   geometry precisely, so the tests reward pixel-perfect
   churn instead of behaviour.
2. **Every refresh repaints everything.** `UI:Refresh`
   refreshes all built tabs on every inbound packet and on
   every service mutation, so a tab cannot be changed in
   isolation: touching Find can break the Portals typing
   guard, and a refresh bug surfaces in whichever tab the
   user happens to be on. This makes UI work slow and
   regression-prone.
3. **The harness cannot model several real client
   behaviours.** It never returns `SendAddonMessageResult`
   12 (`TargetOffline`), it models the not-found system
   line as a plain string, and its font metrics are not
   the client's. The three most expensive classes of bug
   in the history (name column width, not-found clock
   origin, hover-frame on a texture) were all discovered
   in game, after passing every offline test.
4. **Process gates are heavy relative to the change.**
   Every feature needs a spec, a ticket, a changelog
   entry, a release, and a playtest round with two
   clients. That is right for wire changes and excessive
   for a spacing fix. The backlog shows it: MUB-86 to
   MUB-90 are all single-line visual fixes, each with its
   own release and verification section.

The recommended refactorings are, in order: (a) a dirty-flag,
active-tab-only refresh with a pooled row model; (b) test
refactor from coordinates to behaviour, with a small set of
"golden" geometry tests kept for the shell only; (c) a
`SendAddonMessageResult` matrix in the harness (return
codes 0 to 12, secret not-found, throttle windows) so B2
and B3 become testable; (d) a two-tier process: layout-only
changes skip the spec and release gates, wire and saved-
variable changes keep them. None of these changes product
behaviour; all four shorten the next feature.

## Evidence

### The commit history is a layout treadmill

`git log` shows the last fifteen commits: five "re-harmonize
/ tighten / align" UI commits, three documentation-only
round-closing commits, two releases. `docs/specs/ISSUES.md`
has 14 live tickets, 13 of them "Implemented ... awaiting
confirmation". The bottleneck is not writing Lua; it is the
proof loop. `docs/VERIFICATION.md` is 471 lines and still
growing by a section per beta, with closed sections archived
to `docs/archive/` only after a whole round closes.

### Tests pin pixels, not behaviour

`tests/ui_find_test.lua` is 1160 lines and
`tests/ui_portals_test.lua` 1036 lines, against a 900-line
warning and a 1600-line failure in `tools/check.lua`. The
tests assert things like "the name header sits at 12 + colX"
and "the divider sits 16 px below the header top edge".
Those assertions are correct today, but they make a
legitimate redesign (see `03`) a test-rewriting exercise:
every moved control needs a new expected coordinate, and
the reviewer cannot tell a real regression from a moved
header without reading both diffs. Behaviour tests ("a
selected driver shows its prices in the request bar", "a
free driver shows FREE, not 0g") survive redesigns;
coordinate tests do not.

### The refresh model couples every tab

`UI:Refresh` (`UI/MainFrame.lua:141`) refreshes the
minimap button and then every built tab under separate
`pcall`s. The comment is honest about the intent: a
mutator event must leave every tab current. The cost is
that any tab's refresh can error, print, or clobber an
edit in any other tab, and the typing guards (`lastText`)
in three places exist precisely because refreshes are
indiscriminate. `Discovery.Maintain` runs on a 5-second
tick and re-sanitizes six tables; `Presence.Receive` and
`Beacons.ReceiveBeacon` each call `Refresh()` per packet.
Adding a feature to one tab therefore risks breaking the
others, and the only safe change is a very small one.

### The harness is a guess, and the history proves it

`tests/harness.lua` says it plainly: "The fake game is a
guess." The gaps that have cost real time:

- `tests/harness_client.lua` returns only result codes 0,
  3 and 11 from `SendAddonMessage`. Codes 1, 2, 4, 6, 7,
  9, 10 and 12 are untestable, so `HardFailure`'s
  exemption list is untested and B3 is invisible.
- Font metrics: the harness cannot tell that a 200 px
  column wraps a 25-character name at real glyph widths.
  The name column has been fixed at least three times
  (MUB-36, beta.3, beta.5) for exactly this reason.
- The not-found system line is modelled as a plain string,
  while the real client delivers it as a secret value
  sometimes. The entire `NotFound` suspect-streak
  calibration exists to handle what the harness could not
  reproduce.

### Process overhead is uniform, not risk-based

`AGENTS.md` hard rules are good, but the workflow applies
the same gates to a 1-line color change as to a wire-format
change: spec, failing test, both gates, changelog, release,
playtest section. `muber-release` is a multi-step cockpit
with `gh` verification. For a visual fix that only a human
eye can verify, the offline gates prove nothing about the
change, yet the change still pays full process cost. The
tracker reflects this: five consecutive tickets (MUB-86 to
MUB-90) are all single visual decisions, each released
separately.

## Recommended refactorings

### R1 - Dirty-flag, active-tab refresh with pooled rows (do first)

Shape: inbound packets and service mutations set
`NS.State.uiDirty = true` (or a per-tab dirty flag) instead
of calling `UI:Refresh()` directly. A 0.25 s ticker in the
existing 5-second maintenance loop (or a dedicated
`C_Timer.NewTicker(0.25)`) calls a new `UI:FlushDirty()`
that refreshes only the active tab plus the My Portals
badge, and skips `Transport.StatusText()` when the
Settings tab is hidden. Find and Favorites rows become a
fixed pool (15 rows) reused by index, with the scroll child
sized to the viewport, not to the row count.

Why it speeds implementation: a tab can be changed without
repainting the others, the typing guards become
defense-in-depth instead of load-bearing, and row creation
stops being a side effect of refresh. Why it speeds the
player: see `01` - refresh cost under load drops by an
order of magnitude. Risk: medium. The `pcall`-per-tab
pattern is retained; only the trigger changes. Tests:
existing UI tests call `UI:Refresh()` directly, which stays
as a synchronous flush; new tests assert that a packet
marks dirty and a flush repaints only the active tab.

### R2 - Behaviour tests, golden geometry only for the shell

Move coordinate assertions out of `ui_find_test.lua` and
`ui_portals_test.lua` into two small golden files
(`tests/ui_shell_geometry_test.lua`, `tests/ui_find_geometry_test.lua`)
that assert the shell invariants only: window size, tab
strip spans content width, header-to-first-row gap is 6 px,
content fits in the frame. Convert the rest to behaviour:
selection shows prices, free mode shows FREE, unlearned
portal check is disabled, request button hides without a
selection, overflow shows "+N more" and keeps the true
count. Split the two over-limit test files by area (Find
list, request box, rate row) as `AGENTS.md` already directs
for production files.

Why it speeds implementation: a redesign changes a handful
of golden expectations, not hundreds of coordinates, and a
failing test then means behaviour broke, which is what the
reviewer cares about. Effort: one focused session, no
production change.

### R3 - A send-result matrix in the harness

Extend `tests/harness_client.lua` so `addClient` accepts
`sendResult` (already supported) and a `sendResults`
sequence, and add a test helper that drives `Transport`
through codes 0 to 12. Add: a throttle window that returns
3 for N seconds then 0; a `TargetOffline` case that also
delivers no system line; and a secret-not-found delivery
that the production code already models but no test pins.
Then B2 (sliding-window hard fails) and B3 (result 12)
become failing-test-first fixes instead of in-game
discoveries.

Why it speeds implementation: the transport is the most
complex module (738 lines) and the one with the most
history of field bugs. Making its failure modes testable
removes the biggest unknown from future network work.
Effort: half a day, harness only.

### R4 - Two-tier process

- **Tier 1 (layout, copy, color, geometry):** behaviour
  test or none, both gates, changelog line, no spec, no
  new `VERIFICATION.md` section beyond one playtest line
  ("open the tab, check the spacing"). Batch several
  Tier 1 changes into one release.
- **Tier 2 (wire, saved variables, network, behaviour):**
  the full current process - spec, failing test first,
  both gates, changelog, release, verification section.

Why it speeds implementation: it matches process cost to
verification cost. A spacing fix cannot be proven by the
harness, so requiring a spec for it only manufactures
paperwork. `AGENTS.md` already distinguishes the two by
saying wire changes need a compatibility statement; make
the process distinction explicit the same way.

### R5 - Split the two fat modules along existing seams

`Core/Net/Transport.lua` (738 lines) and
`Services/PortalServices.lua` (892 lines) are the only
production files over 700 lines. They are already internally
separated by comment banners: Transport has channel
management, the outbox, and chat filters; PortalServices has
learned-portals/pricing, bookings, payment, reviews and
favorites. Extract `Core/Net/Channel.lua` (join/leave,
filters, slot swaps) and `Services/Bookings.lua` (incoming,
outgoing, payment, reviews) without changing behaviour,
registering them as `Later` dependencies the way
`Transport` already declares `Beacons`/`Discovery` as later.

Why it speeds implementation: a feature that touches
bookings no longer means reading 892 lines to find the
seam, and the `check.lua` size warning stays dormant
instead of becoming a reason to avoid the file. Do this
only after R1 to R3, when the test safety net is stronger,
and as pure moves with a green gate before and after.

### R6 - A scale smoke test

Add one test that loads 120 listings (the existing
`ui_find_test.lua` already injects 120) and asserts: row
pool size is bounded, one packet marks dirty rather than
repainting, and `Discovery.Maintain` completes within a
budget measured in harness operations (not wall time).
This pins the `01` recommendations so a future change
cannot quietly reintroduce per-packet full refreshes.

## What to leave alone

- The module registry and TOC load order. It is simple,
  enforced by `tools/check.lua`, and has never caused a
  slowdown. Do not replace it with a plugin system.
- The single `Muber.lua` event frame with boundary `pcall`.
  It is the right shape; the problem is what handlers
  trigger (full refresh), not the wiring.
- The `AGENTS.md` hard rules. They are mostly correct and
  several exist because a rule was violated once and the
  client punished it. R4 changes process tiers, not rules.
- The harness architecture (one `newWorld`, two clients).
  It is the right model for this addon. R3 extends it; do
  not replace it.

## Sequencing

1. R2 (tests) and R3 (harness matrix) - no production
   change, makes everything after it safer.
2. R1 (dirty-flag refresh + row pool) - the one refactor
   that also fixes a performance problem.
3. R4 (two-tier process) - a one-paragraph `AGENTS.md`
   addition, adopted with the next release.
4. R5 (module splits) - pure moves, green gate before and
   after.
5. R6 (scale smoke test) - pins R1.
