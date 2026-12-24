# 05 - Features: comparison

## Management summary

The two feature documents use colliding numbers
(`analysis F1` is a market price benchmark; `analysis2 F1`
is delivery confirmation) and different selection
criteria, so they look similar and are not. Analysis1
selected for no wire change, no new traffic, and full
offline testability, because the tracker already held
19 tickets awaiting in-game confirmation and adding
wire-change features would deepen the backlog. Its top
three (market benchmark, batch accept, ride history)
all read data the addon already collects. Analysis2
selected for trust and feedback - delivery confirmation,
price-match, ride count, usual price, favorites-first -
and was willing to accept one additive wire field
(ride count, field 12) and a Transport delivery
callback. Both documents reject the same four ideas:
automated casting, automated payment enforcement,
cross-faction or cross-realm discovery, and a web or
shared driver database. The merged view: analysis1's
local batch first (it clears the backlog without new
playtest shapes), then analysis2's trust batch, with
analysis2 F1 delivery confirmation pulled forward
because it fixes analysis2 B6, and analysis2 F3 ride
count sequenced after the Find redesign it feeds. The
only genuine disagreement is analysis1's no-wire
criterion versus analysis2's willingness to add field
12; the merged position accepts field 12 as additive
and low-risk, but not in the first batch.

## Crosswalk

### Agree on what not to build

- **Automated casting / auto-accept.** Analysis2 F9 is
  explicit: casting stays manual (the addon never
  automates the player), a "cast portal" button that
  selects the spell is a gray area, and the current
  manual flow with the auto-invite is the right
  stopping point. Analysis1 never proposes automation;
  its batch accept (F2) still goes through the normal
  per-request `A` whisper and invite. Agreement.
- **Automated payment enforcement.** Analysis2 F10
  rejects checking payment before casting, because it
  would trust `PLAYER_MONEY` deltas (analysis2 B7) and
  put the addon in the middle of a trade. Analysis1's
  market benchmark (F1) is informational only and
  explicitly does not enforce anything. Agreement on
  the manual payment model; analysis2's B7 plausibility
  fix improves the heuristic without enforcing.
- **Cross-faction or cross-realm discovery.** Analysis2
  F11 rejects it: portals are faction-locked, every
  packet is faction-filtered, and Forever has no realms.
  Analysis1's wire discipline and faction filtering
  imply the same rejection; availability windows (F7)
  and queue position (F8) are its deferrals, not
  cross-faction features. Agreement.
- **Web or shared database of drivers.** Analysis2 F12
  rejects it (network access forbidden, second source
  of truth, privacy). Analysis1's no-wire selection
  criterion rejects it implicitly. Agreement.

### Analysis1 only (all no-wire, offline-testable)

**analysis F1 - Market price benchmark in the request
box (value 9, cost S, risk low, RECOMMEND).** Shows
the lowest and median advertised price seen this
session for the selected destination, e.g. "Market:
0.50g - 2.00g (12 drivers)", computed from
`NS.State.listings` which already carries every
driver's per-city prices. Analysis2 has no equivalent:
its F2 price-match is the driver-side correctness
check (does the claim match the advertisement?), while
analysis F1 is the rider-side information (what is
fair for this city?). They are complements, not
alternatives. Analysis2 F2 should land first because
it fixes a defect; analysis F1 can land in the same
batch because it is a read-only label over existing
state. Take early, first batch.

**analysis F2 - Batch accept for busy drivers (value 8,
cost M, risk low, RECOMMEND).** An "Accept all (N)" or
per-city accept-all action over the `MaxVisibleRequests`
pool, looping the existing per-request
`ReplyToRequest`. Each accept still sends one priority-1
`A` whisper, so no new traffic shape. Analysis2 has no
equivalent (its F8 "request again" is the rider-side
mirror, for regulars, and it explicitly rates it below
its F5 favorites-first). Analysis1's sequencing note is
the important part: batch accept must land after
analysis B8 (the ungated invite), because batching
multiplies the lockdown exposure. Take, second batch,
after the invite gate.

**analysis F3 - Ride history in Statistics (value 7,
cost M, risk low, RECOMMEND).** A history section
listing recent rides (date, portal, price,
counterparty, status) from `MuberDB.outgoing`, which
already records status, portal code, price and
timestamps, trimmed by `TrimRequests`. No schema
change for the current 25-record window. Analysis2's
F6 per-day bucket and its 03 "today" view are
complements (aggregate today versus list of recent
rides). Take both in one Stats pass; history first
because it needs no schema change.

**analysis F4 - Muber directory: who is online (value 7,
cost S, risk low, optional).** A compact "on Muber now"
list (name, zone, class) built from `NS.State.presence`,
which `Presence.Receive` already populates from every
`H` packet. Analysis2 has no equivalent; its scaling
document mentions only a "Connected - 42 drivers
offering" status line. The privacy note is correct:
presence is already broadcast openly on the channel, so
a local directory surfaces existing data. Take as a
cheap optional, after the core batch.

**analysis F5 - Distinct sounds per event (value 6,
cost S, risk low, optional).** Extend the existing
request-sound infrastructure to booking accepted,
payment confirmed and review received, one kit per
event through the same Settings picker. Analysis2 has
no equivalent. Take as a cheap optional; it closes the
feedback loop for players with Muber in the background.

**analysis F6 - "Same zone only" filter (value 6, cost
S, risk low, optional).** A hard filter toggle over the
existing `ListingsForFinder` sort, which already puts
same-zone drivers first. Analysis2's 03 grouping
("Here now" then "Elsewhere") makes the same sort
visible without a hard filter; its F5 favorites-first
adds a rank. The grouping is presentation, the filter
is a predicate. Take grouping with the Find redesign
and the filter as an optional toggle on the same pass.
Note the language caveat both sides know: zone strings
match only when both clients share a game language.

**analysis F7 - Structured availability windows (value
4, cost L, risk high, defer) and F8 - Queue position
for popular drivers (value 3, cost L, risk high,
defer).** Both are wire-heavy and speculative. Analysis2
has no equivalents, but its F7 "away" state (a note
preset plus sort deprioritization, no new packet kind)
is the light version of F7's intent. Take analysis2's
light version only if playtests ask; keep analysis1's
F7 and F8 unfiled until the network is measurably
large.

### Analysis2 only (trust and feedback)

**analysis2 F1 - Delivery confirmation for booking
replies and reviews (value 9, effort 6, risk 7,
RECOMMENDED first).** This is analysis2 B6 as a
feature: `ReplyToRequest` and `SendReview` mark state
on enqueue success, so a dropped packet leaves the
driver believing a ride is booked. The preferred fix
is a `Transport` delivery callback (advance state on
actual `SendRaw` success), which also fixes
`SendBeacon` freshness and `Discovery.Probe` try
accounting. Analysis1 has no equivalent; its process
document's R4 (port more two-client logic into the
harness) is the test-side complement. Take, pulled
forward into the Transport pass with analysis2 B2/B3,
not as a standalone feature.

**analysis2 F2 - Price-match check on incoming requests
(value 8, effort 8, risk 9, RECOMMENDED).** Compare the
claimed price with `Services.PortalPrice` for that
portal (verified: `Services.PortalPrice` exists at
`PortalServices.lua:55`), honoring free mode. On
mismatch, either reject with `N` ("price changed") or
show the driver both prices on the request row.
Analysis1 has no equivalent; its F1 benchmark is
informational, this is correctness. Take, with
analysis2 B5 (see `02`). Analysis2's warning that
analysis2 F4 (usual price) must be implemented with
this or the price check will reject friend requests is
correct and important.

**analysis2 F3 - Ride count in the rating beacon
(value 7, effort 8, risk 9, RECOMMENDED).** Add beacon
field 12 carrying `reviewsReceived`, additive: older
clients ignore it, `ReceiveBeacon` stores it, Find and
Favorites show "4.3 (12 rides)". This is the only wire
proposal in either set that is not a deferral, and it
breaks analysis1's no-wire selection criterion. The
merged position accepts it because it is additive,
stays on protocol version 2, and the field 8/9/10/11
history shows this pattern works. But it should land
with the Find redesign that displays it, not in the
first local-only batch. Take, fourth batch.

**analysis2 F4 - Driver "usual price" memory per
customer (value 7, effort 7, risk 8, RECOMMENDED after
F2).** A per-customer override table
(`MuberDB.customerPrices` keyed by `NameKey`, capped at
30) so a driver can charge a friend 0 gold and
strangers 2 gold without touching the public price.
Analysis1 has no equivalent. Take after F2, with the
interaction flagged above. Medium priority; it is a
new SavedVariables family and a privacy-adjacent
per-customer record, so it deserves its own ticket and
spec even under the lighter process tier.

**analysis2 F5 - Favorites-first Find mode and rating
filter (value 8, effort 7, risk 9, RECOMMENDED).** A
"Favorites first" toggle ranking favorited drivers
above others, plus a minimum-rating filter. No wire
change. Analysis1 has no equivalent (its U4 sort
controls are header-click sorts, a different
mechanism). Take with the Find redesign; it turns
Favorites from a separate tab into the default view
for repeat users.

**analysis2 F6 - Per-day Stats (value 6, effort 6, risk
8, RECOMMENDED low priority).** A `stats.today` bucket
keyed by day index, updated alongside lifetime
counters. Complements analysis F3 (history list). One
schema bump. Take with the Stats pass, after F3.

**analysis2 F7 - Driver "away" state (value 6, effort
7, risk 6, OPTIONAL).** "Back in 5 minutes" from My
Portals, implemented as a note preset plus sort
deprioritization, not a new packet kind. Lighter than
analysis F7's scheduled windows and covers the
voluntary-break case the instance pause does not.
Take only if F1 to F6 land and playtests ask for it.

**analysis2 F8 - Request history and "request again"
(value 6, effort 6, risk 8, OPTIONAL).** A "Request
again" button reusing the last successful driver and
portal. Analysis1 has no equivalent; analysis2 itself
rates it below F5 because Favorites covers most of the
same need. Defer.

### The selection-criterion disagreement

Analysis1's criterion (no wire change, no new traffic,
offline-testable) is a backlog argument: with 19
tickets awaiting confirmation, wire-change features
would add two-client playtest legs. Analysis2's
criterion (trust and feedback first) is a product
argument: the rider never learns whether an accept
arrived, the driver never learns whether payment
arrived except through a heuristic, and a bare 4.3
from one ride is not comparable to 4.3 from fifty.
Both arguments are sound and they conflict only on
ordering. The merged roadmap in `07` resolves it by
time, not by principle: local batch first (analysis1),
trust batch second (analysis2), field 12 third (with
the Find redesign). The one exception is analysis2 F1
delivery confirmation, which is a defect fix in
`Transport` and belongs with the bug pass, not the
feature batches.

### Rating scales are not comparable

Analysis1 rates Value / Cost (S, M, L) / Risk (low,
high). Analysis2 rates value / effort (10 is cheap) /
risk (10 is safe). "Value 9" means the same thing in
both (analysis F1 market benchmark and analysis2 F1
delivery confirmation are both top-of-list by value),
but effort and risk numbers do not map across. This
pass compares verdicts (RECOMMEND, optional, defer,
NOT RECOMMENDED), not raw scores.
