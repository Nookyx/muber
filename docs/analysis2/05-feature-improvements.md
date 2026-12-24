# 05 - Feature improvements and new features

## Management summary

The core loop (find driver, request, accept, pay manually,
rate) is complete. The missing pieces are mostly trust and
feedback, not new mechanics: the rider never learns whether
an accept actually arrived, the driver never learns whether
payment arrived except through a heuristic that fires on any
gold change, and there is no way to remember a driver's
usual price or to see how many rides a 4.3 rating stands
for. Recommend, in order: (1) delivery confirmation for
booking replies and reviews; (2) a price-match check on
incoming requests; (3) ride-count in the rating beacon
(field 12, additive); (4) driver "usual price" memory per
customer; (5) a Favorites-first Find mode and a "hide
drivers I have rated poorly" filter; (6) a per-day Stats
view; (7) an opt-in "back in 5 minutes" away state for
drivers. All seven are local or additive-wire; none needs a
server, a new SavedVariable schema family beyond two fields,
or a protocol break. The two features explicitly not
recommended: automated payment enforcement (the addon
correctly never automates the player) and cross-faction or
cross-server discovery (the channel is one server, and the
wire already carries faction for a reason).

## Inventory: what exists

- Find, filter by city, request with advertised price,
  optional Muber Eats, rating after the ride.
- Driver: offer form (per-portal prices, free mode, default
  price, Muber Eats, note), incoming request queue with
  accept/decline and auto-invite, payment whisper heuristic.
- Favorites: local-only, with private notes, presence and
  rating state.
- Stats: lifetime provider/rider counters and per-city rows.
- Network: presence, beacon, gossip discovery, whisper
  discovery with offline back-off, version warnings,
  instance pause, request sound, auto-join and minimap
  toggles.
- Slash commands: on/off, connect/disconnect, scan, peers,
  status, price, dest, free/paid, accept/decline, debug,
  test, minimap reset.

## Proposals rated

Rating scale 1 to 10: value, effort (10 is cheap), risk
(10 is safe). Recommendation is the highest-value set that
fits the current architecture.

### F1 - Delivery confirmation for booking replies and reviews (RECOMMENDED, first)

Value 9, effort 6, risk 7.

`ReplyToRequest` and `SendReview` mark state on enqueue
success (`02`, B6). The fix is a small acknowledgement: on
accept/decline the driver sends `A`/`N` as today; the rider
already sends nothing back, but the driver can treat a
subsequent `Q` reply or `H` from that customer within 15 s
as confirmation, and otherwise mark the request
"sent, unconfirmed" and retry once after 30 s. Simpler
variant that needs no new packet: `Transport` records
delivery per queue item (a `sent` callback), and Services
only advances state on delivery. The callback variant is
better: it fixes `SendBeacon` freshness and `Probe` try
accounting at the same time. Effort is in `Transport`,
which is the most carefully built module in the codebase,
so this is a contained, well-tested change.

### F2 - Price-match check on incoming requests (RECOMMENDED)

Value 8, effort 8, risk 9.

`HandleIncomingRequest` currently trusts the sender's price
field. Compare the claimed price with `Services.PortalPrice`
for that portal (the price the beacon advertises, honoring
free mode). On mismatch, either reject with `N` ("price
changed") and refresh the beacon, or accept and show the
driver both prices on the request row. Rejecting is cleaner
but can annoy riders whose listing was stale; showing both
is safer and still fixes the "pays 0.00g" surprise. Effort:
one comparison plus a row label. This also makes the
advertised price meaningful, which the price UI already
promises.

### F3 - Ride count in the rating beacon (RECOMMENDED)

Value 7, effort 8, risk 9.

Beacon field 11 carries the average only. Add field 12
carrying `reviewsReceived` (integer). Additive: older
clients ignore it, `ReceiveBeacon` stores it, the Find and
Favorites rows show "4.3 (12 rides)". One-release-cycle
compatibility is preserved exactly as the field 8/9/10/11
history shows. This is the cheapest trust improvement in
the list and it makes the rating column in `03` honest.

### F4 - Driver "usual price" memory per customer (RECOMMENDED, after F2)

Value 7, effort 7, risk 8.

Drivers currently set one price per portal for everyone.
A per-customer override table (`MuberDB.customerPrices`
keyed by `NameKey`, capped at, say, 30 entries, pruned with
the other network tables) lets a driver charge a friend 0 g
and strangers 2 g without touching the public price. The
beacon still advertises the public price; the request row
shows the override. Careful: if the override differs from
the advertised price, F2 must use the override, not the
advertised price, or every friend request gets rejected.
Implement F2 and F4 together, or F4 first with the row
display only.

### F5 - Favorites-first Find mode and rating filter (RECOMMENDED)

Value 8, effort 7, risk 9.

Two local preferences on the Find tab: a "Favorites first"
toggle that sorts favorited drivers above all others
(the sort already exists in `ListingsForFinder`; favorites
just need a rank), and a minimum-rating filter ("show 4.0
and up", default off). No wire change, no new packets.
This turns Favorites from a separate tab into the default
view for repeat users, which is the actual usage pattern
for a portal service. Persist both in `MuberDB.settings`.

### F6 - Per-day Stats (RECOMMENDED, low priority)

Value 6, effort 6, risk 8.

A `stats.today = { date = <day index>, ... }` bucket that
`BumpStats` updates alongside lifetime counters, resetting
when the day index changes. Powers the "Today" view in
`03`. One schema bump, no wire change. Worth doing with
the Stats tab work, not before.

### F7 - Driver "away" state (OPTIONAL)

Value 6, effort 7, risk 6.

A driver who is mid-dungeon but not in an instance-pause
kind, or who simply wants a break, can set "Back in 5
minutes" from My Portals. The beacon gains an additive
`away` field (or the driver goes offline and the note says
"back soon" - the note already rides). Riders see the note
and the row is deprioritized in the sort. The instance
pause already covers the dungeon case, so this is only for
the voluntary break. Implement as a note preset plus a
sort deprioritization, not a new packet kind.

### F8 - Request history and "request again" (OPTIONAL)

Value 6, effort 6, risk 8.

The outgoing list already persists 25 requests. A
"Request again" button on the Find request bar, reusing the
last successful driver and portal, is a small UI addition
on top of `RequestPortal`. Useful for regulars; the
Favorites tab covers most of the same need, so this is
lower priority than F5.

### F9 - Group invite / auto-cast assist (NOT RECOMMENDED)

Value 7, effort 4, risk 3.

The accept already invites. Casting the portal is
deliberately manual (hard rule: the addon never automates
the player, and `AGENTS.md` says casting remains manual).
Do not automate casting, and do not auto-accept requests.
A "cast portal" button that selects the spell for the
driver is a gray area; the current manual flow with the
auto-invite is the right stopping point.

### F10 - Automated payment enforcement (NOT RECOMMENDED)

Value 4, effort 3, risk 2.

Checking that the rider paid before the driver casts would
require trusting `PLAYER_MONEY` deltas (see `02`, B7) and
would put the addon in the middle of a trade. The manual
payment model with the confirmation whisper is correct.
Improve the heuristic's plausibility check (B7) and stop
there.

### F11 - Cross-faction or cross-realm discovery (NOT RECOMMENDED)

Value 3, effort 2, risk 2.

Portals are faction-locked (`Constants.Portals` carries
`faction`, and every packet is faction-filtered). A
cross-faction discovery feature would surface drivers who
cannot serve the request. Forever has no realms, so there
is nothing to discover across. The gossip and whisper
model is sufficient for one server.

### F12 - A web or shared database of drivers (NOT RECOMMENDED)

Value 5, effort 2, risk 2.

`AGENTS.md` forbids network access and external
dependencies. The decentralised gossip model is the
design; a shared database would be a second source of
truth and a privacy problem (player names published
externally). Keep discovery peer-to-peer.

## Recommended roadmap

1. F1 delivery confirmation (also fixes B6).
2. F2 price-match check, then F4 usual-price memory.
3. F3 ride count field 12 (additive wire change).
4. F5 Favorites-first and rating filter (with the `03`
   Find redesign).
5. F6 per-day Stats (with the Stats tab work).
6. F7 away state only if F1 to F6 land and playtests ask
   for it. F8 if there is spare capacity.

Each item is one commit, one ticket, failing test first
for the logic, and one `VERIFICATION.md` section for the
in-game leg. None needs a protocol version bump except
F3, which is additive and stays on protocol version 2.
