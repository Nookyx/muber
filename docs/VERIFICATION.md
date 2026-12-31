# MuberX In-Game Verification Checklist

Manual verification steps for MUBERX on **WoW Forever** (Interface 16001, Classic
content on the modern Midnight-engine client). Run through this after any change
to networking, protocol, or UI code.

Proof rows leave the live checklist as they are confirmed: rows for
closed tickets are deleted (git history retains them) and a section
whose last unchecked row is resolved is deleted in the same commit,
whether or not its ticket closes; durable facts move to
`docs/specs/KNOWLEDGE.md` (per the `muberx-issues` skill §3). The live
checklist holds only items still awaiting a session. The results table
at the bottom records each session's outcome.

Closed proof sections are removed as their last row is confirmed;
section numbers are stable and may gap. The results table below still
references original section numbers for past sessions.

Recommended setup:

- **Client A**: a Mage (or any character) with MuberX loaded.
- **Client B**: a second character/account, ideally also a Mage, in the same
  party/raid or nearby so channel/addon-whisper delivery is realistic.
- **Client C** (optional): a non-Mage alt for negative tests.
- Keep the chat filter showing addon messages if the client has one, and watch
  for red error text (`/console scriptErrors 1`).

Terms used below: a **direct whisper** is a plain chat `/w`
(`SendChatMessage`, via the `ChatWhisper` helper) and shows in chat; an
**addon whisper** is an addon message on the WHISPER route
(`Transport.SendWhisper`, `SendAddonMessage`) and never shows in chat.
The trial restriction drops outgoing addon whispers only; direct
whispers from B arrive. Never use bare "whisper" for either.

---

## 2. Join, presence, and identity

The A->B addon whisper was received ungrouped and grouped on
0.23.0-beta.4, but B's outgoing addon messages (channel and whisper)
are dropped server-side and never reach A, so visibility is one-way:
B hears A directly, A hears B by channel only.

- [x] After load, `/muberx status` shows the addon is on the MuberXMesh channel.
      (confirmed.)
- [x] `/muberx peers` lists self only (no bogus entries).
      (confirmed.)
- [x] On B, after A sends a targeted addon whisper to Noken Token
      (the `Presence.Announce(true, "Noken Token")` probe), A appears
      listed as a **verified whisper contact**, not just a direct
      client via channel. A plain `/muberx peers` alone only shows the
      channel route; it does not prove whisper verification.
      (confirmed: "1 verified whisper contact(s)", Tinks Ashbourne
      via WHISPER.)
- [ ] On A, B appears listed as a direct client (addon-whisper-verified).
      Blocked: needs a B->A addon whisper, which the trial restriction
      drops; A sees B by channel hello only.
- [ ] A third client joining later appears for existing clients without a
      `/reload` on either side. Needs a third client in the setup (B
      cannot serve as one: its channel sends are dropped too).
- [x] `/muberx disconnect` removes the client from the network (others drop it
      from peers after the presence timeout); `/muberx on` rejoins cleanly.
      (confirmed; re-confirmed on with MUB-21.)

## 3. Offer/price lifecycle (single client, Offer Rides tab)

Blocked: A is a level 38 Mage with no portal spells learned (portals become
learnable at 40), so every item below needs a learned portal.

- [x] The SetDestination click guard still refuses any stray click on an
      unlearned row and prints the guidance line. (confirmed on the seed build.)
- [ ] `/muberx price 5000` → the default price box shows 5000; portals without
      their own price show the grey default number and a "default" label.
- [ ] Type a price into a portal's box and press Enter → the number turns
      white and the listing advertises that price (the MUB-40 batch removed
      the Reset button; the box tooltip says "Leave empty to use the default
      price."). Emptying the box returns it to the grey default: the box
      resyncs to the default number, it does not stay empty.
- [ ] Check "Free portals (all prices 0)" → the price boxes hide behind a
      green FREE label and the listing advertises 0; unchecking restores the
      boxes.
- [ ] `/muberx free` / `/muberx paid` → the free checkbox and the listings
      follow the same state.
- [ ] `/muberx dest Stormwind` (and each other supported destination) → the
      row's offer check reflects the destination (and vice versa).
- [ ] "Start offering" / "Stop offering" → the state label switches between
      OFFERING and NOT OFFERING; `/muberx off` keeps the network connected
      (`/muberx status` still shows connected) and other clients stop receiving
      this client's portal beacons; "Start offering" resumes.

## 4. Two-client portal flow (A = requester, B = driver)

Blocked as framed: B as driver needs a learned portal. The accept,
direct-whisper and invite portion is now provable with roles reversed
(A as driver accepting a seeded incoming request naming Humpdy Dumpdy;
see section 35); the portal-open legs still need a driver with a
learned portal. The Find filter-row geometry and city-filter narrowing
legs below are testable on A alone with seeded listings (`/muberx seed`).

- [ ] B offers portals ("Start offering" on the Offer Rides tab, at least one
      destination checked, a price set).
- [ ] A's Request a Ride tab lists B as a driver (via driver-only D
      beacons): the row shows B's name, zone, and one icon plus price per
      offered portal. The city filter buttons ("All" plus the own-faction
      portal icons) narrow the list to one destination.
- [x] The filter row never overlaps: "All" sits alone at the left edge and
      every city icon clears it (confirmed on 0.23.0-beta.5; the status
      now lives in the top band, not beside the filter row). The Scan
      button sits at the right edge.
- [ ] A selects B's row, picks a destination icon below the list (gold border
      marks the choice), optionally sets the offer, and clicks Request (or
      uses the request flow) → B receives the request and the Offer Rides tab
      badge counts it.
- [ ] `/muberx accept <number>` on B → A gets the portal; A's portal actually
      opens/teleports correctly on the Forever client (Classic destination
      behavior - verify each supported destination at least once: Stormwind,
      Ironforge, Darnassus, Orgrimmar, Undercity, Thunder Bluff).
- [ ] `/muberx decline <number>` on B → A is told the request was declined; no
      portal opens.
- [ ] **Sender-of-event identity**: with both A and B offering, B requests from
      A - the portal that opens must be **A's** (A's destination/price), never
      B's own or a spoofed third party's.
- [ ] Price shown to A matches B's current advertised price after B changes it
      with `/muberx price` (update propagates without relogging).

## 5. Negative tests (driver-only beacons, untrusted senders)

Needs a third client C in the setup; B cannot serve as one (its
channel sends are dropped server-side and it has no learned portal).

- [ ] Client C (non-Mage / not offering) never appears as a portal driver for
      anyone, even if it sends channel chatter.
- [ ] A client that only *requests* portals does not advertise itself as a
      driver.
- [ ] Requests/beacons appearing to come from a character not in B's verified
      contacts are treated as **unverified suggestions** only - they never
      auto-populate the trusted portal list (check `/muberx peers` source
      labels: verified contacts, direct clients, drivers, unverified
      suggestions).

## 6. Message limits and pacing

Items 2-4 need several peers or a channel rejection, which the test setup
blocks.

- [ ] With several peers connected, watch that D beacons are coalesced (no
      per-peer message floods) and `/muberx status` shows sends succeeding with
      drops/hard-fails at 0.
- [ ] If a channel send is ever rejected (`cantSend` set), the transport falls
      back to whispers for known contacts and recovers when the channel works
      again - observable as WHISPER route counters increasing in status.
- [ ] (MUB-4) As a driver, have a second client query you by whisper, then
      log that client out: after the first not-found line, `/muberx debug` shows
      at most one beacon whisper to the gone rider. A rider that sends a
      goodbye instead is dropped immediately and never beaconed again.
      Blocked: the rider query must arrive as an addon whisper (B->A is
      dropped) or the driver must be B with a learned portal, which it
      does not have.

## 12. MUB-32..36 features (payment direct whisper, stats, refreshments, reviews, driver note)

Walk the features on the local 0.23.0-beta.5 seed build (install per
the muberx-playtest skill §1, then restart the client once). Client constraints as before: A is a level 38 Mage
with no portal spells learned (portals become learnable at 40, so the
driver legs that need a learned portal stay blocked); B is a trial account
whose outgoing addon messages never reach A (A->B addon traffic and
direct whispers both work). Rider-side legs that need a B->A addon
packet stay blocked; legs that run with A as driver accepting a seeded
incoming request naming Humpdy Dumpdy (items 6 and 7) are testable now.
The single-client legs (all of MUB-33, the MUB-36 editor and cap)
still run fully on A.

The session confirmed MUB-35 (the review rating gate);
the item numbers below keep their originals with the gap.

2. MUB-36 note line (needs two visible clients): with B seeing A's listing,
   B opens the Find tab, selects A's row, and the note line under the list
   reads "Note: <the note>". Deselect (or select a driver without a note):
   the line hides. With A offline or the listing expired, the line is gone.
   Blocked on a learned portal: A->B channel beacons do arrive, but A
   cannot offer a listing without one. The rendering leg is
   seed-testable on A alone: a seeded listing carrying a note shows it
   in the Note column.
6. MUB-32 payment confirmation (needs a real ride payment): when a driver's
   gold arrives (a money delta matched to a booking), the rider auto-sends a
   direct-whisper thank-you. The positive leg is blocked: trial accounts
   cannot trade, so no real payment can ever reach the driver from B.
   The negative leg is testable on A alone: with no Accepted incoming
   ride, gain gold (quest turn-in) and confirm no thank-you whisper or
   print appears.
7. Regression sweep: Find tab list still scrolls (the viewport shrank to
   make room for the note line); the empty state stays centered; no new Lua
   errors on load, scan, or tab switches.

Record results below when run. All sessions: WoW Forever (Interface 16001);
client A is a level 38 Horde Mage with no portal spells learned, client B a
trial account (outgoing addon messages dropped server-side; plain
whispers and A->B addon traffic work). Full session narratives are in git
history; this table keeps one outcome line per session.

| Version | Result | Confirmed | Outstanding |
| ------- | ------ | --------- | ----------- |
| unversioned | Partial pass | MUB-18, MUB-19. | MUB-13 ring off-center; MUB-17 close button; MUB-20(d); MUB-21 disconnect. Filed: version warning, decimal prices, auto-whispers. |
| unversioned | Partial pass | MUB-14, MUB-17, MUB-20, MUB-21, MUB-24; MUB-22 model (restart leg); MUB-13 partial. | MUB-22 warning wording unconfirmed; MUB-13 re-check. Filed MUB-27/28/29. |
| unversioned | Partial pass | MUB-13, MUB-30, MUB-31; Sec. 16 single-client legs: MUB-36 editor, MUB-34, MUB-33. | MUB-32, MUB-35, MUB-36 wire, MUB-34 broadcast blocked. |
| unversioned | Partial pass | MUB-41, MUB-42, MUB-43; MUB-39 1a/1b. | MUB-39 1c blocked; MUB-40 amendment awaiting re-test. |
| unversioned | Partial pass | MUB-44, MUB-46, MUB-48 6a/6b/6d, MUB-45 partial, MUB-40 amendment. | MUB-48 6c, MUB-45 favoriting flow; status circle alignment failed (fixed, re-test pending). |
| unversioned | Partial pass | MUB-52, MUB-51, MUB-53, Sec. 14.5 status circle. | MUB-50 superseded by MUB-55; MUB-49 untested. Filed MUB-54, MUB-55 to MUB-58. |
| unversioned | Partial pass | MUB-58/59 partial: stars render/remove; MUB-55/56 tables render. | Star click Lua error (MUB-59); MUB-55/56 v2 reopened; MUB-54/57/60 unconfirmed. |
| unversioned | Partial pass | MUB-58, MUB-59. | MUB-55/56 v2 rejected (reopened v3). Failed: Sec. 17.5 TOC Star.tga error (MUB-61). Filed MUB-62/63. |
| unversioned | MUB-61 root cause identified | MUB-61 reproduced on fresh copy; TOC non-Lua entries are the cause. Fix shipped (media via packager). | Clean-login re-run pending. |
| unversioned | MUB-61 confirmed; new window-open crash filed | MUB-61: no TOC media error. | Window-open SetColorTexture crash (MUB-67). MUB-64 unconfirmed. |
| unversioned | Feedback round; MUB-67 confirmed | MUB-67: window opens, no error. Favorites seed-key bug found (folded into MUB-45). | Feedback batch shipped: MUB-68/69 plus 8 updates. |
| unversioned | Feedback round; 8 tickets confirmed | Closed: MUB-35, MUB-45, MUB-47, MUB-49, MUB-62, MUB-64, MUB-65, MUB-69. | Rescoped: MUB-8, MUB-9, MUB-36, MUB-63, MUB-68. Filed MUB-70. |
| unversioned | Feedback round; 4 tickets confirmed | Closed: MUB-8, MUB-63, MUB-9, MUB-70. | MUB-36 failed (25-char names truncate); MUB-68 kit list reworked. Backlog closed: MUB-48, MUB-54, MUB-55, MUB-56, MUB-57, MUB-60, MUB-66. |
| unversioned | Feedback round; MUB-68 confirmed | MUB-68 picker; regression sweep clean. | MUB-36 failed (name wraps two lines). Filed MUB-72 to MUB-77. |
| unversioned | Feedback round; MUB-72..77 confirmed | Closed: MUB-72 to MUB-77 (Sec. 25 items 2-7). | MUB-36 re-test and MUB-71 not run. Filed MUB-78 to MUB-85. |
| unversioned | Feedback round; MUB-78..85 confirmed | Closed: MUB-78 to MUB-85 (Sec. 26 items 1-8); MUB-36 name on one line. | Follow-ups filed: MUB-86, MUB-87, MUB-88, MUB-89, MUB-90. MUB-71 not run. |
| unversioned | Partial pass | Closed: MUB-118, 120 to 124, 119, 86 to 90, 106 to 109, 96, 23; MUB-36/39 single-client legs; sweep. | Not tested: MUB-71, MUB-104. |
| unversioned | Partial pass | Closed: MUB-123, MUB-119, MUB-124, request-box labels, Requests (2) seed; sweep. | Not tested: MUB-71, MUB-104. Filed MUB-125. |
| unversioned | Partial pass | MUB-125 mostly (eats column, preselect, Whisper menu); MUB-126 cells. MUB-127 negative (rune invisible). | MUB-125 button-hidden, MUB-126 clipping outstanding. Feedback: MUB-128 to MUB-130. |
| unversioned | Partial pass | Closed: MUB-125, MUB-128, MUB-129, MUB-131. MUB-126 clipping fixed; MUB-127 star removed/closed. | MUB-130 negative (seed brace). Feedback: MUB-126 zone/note, MUB-132, MUB-133. |
| unversioned | Partial pass | MUB-132 FREE/eats confirmed (totals, fixed buttons, whisper totals requested). | MUB-133 negative (FREE overlap, low line). MUB-126 no verdict. |
| local seed build | Partial pass | MUB-130 seed builds; MUB-33, MUB-34/39 legs, Sec. 12 sweep; 4 tickets closed. | Feedback: MUB-132 buttons, MUB-133 overlap, MUB-126 zone/gap. Not tested: MUB-71, MUB-104. Two-client legs blocked. |
| local seed build | Partial pass | MUB-126 and Favorites; MUB-132/133 feedback addressed (worst-case row, default-box alignment). | Not tested: MUB-71, MUB-104. Two-client legs blocked. |
| local seed build | Partial pass | MUB-132 worst-case at fixed x (owner wants label-following buttons, restored); MUB-133 alignment; free-eats switch; diagnostics label. | Not tested: MUB-71, MUB-104. Two-client legs blocked. |
| local seed build | Partial pass | Closed: MUB-132, MUB-133. | Not tested: MUB-71, MUB-104. Two-client legs blocked. |
| local seed build | Partial pass | Single-client re-confirmation: login/presence, Find, My Portals, Favorites/Statistics/Settings, combat lockdown; no Lua errors. | MUB-71 not tested. Two-client legs blocked. |
| local seed build | Pass | ESC closes the window, no game menu; repeated cycles clean. | Ticket closed. |
| 0.20.1-beta.4 | Partial pass | Full seeded round; MUB-105 closed; MUB-25/36 rendering legs. | MUB-71 not tested. Two-client flows blocked. |
| 0.20.1-beta.5 | Partial pass | Find split (R-04); accept chime removal; regression sweep. | MUB-71 not tested. Two-client flows blocked. |
| 0.20.1-beta.6 | Partial pass | Settings dropdowns/audition; My Portals setters; `/muber price`; Find and regression sweeps. | MUB-71 not tested. Two-client flows blocked. |
| 0.20.1-beta.7 | Partial pass | Rune layer gone; channel join/leave; combat lockdown; Find and regression sweeps. | MUB-71 not tested. Two-client flows blocked. |
| 0.20.1-beta.10 | Partial pass | MUB-138 single-client legs: Cancel visibility, expiry, Accepted immunity. | Cancel packet round-trips blocked. Ticket awaiting confirmation. |
| 0.20.1-beta.11 | Partial pass | MUB-141 single-client legs; Sec. 28 legs 1/2/3/6. | Sec. 28.5 failed as written (disconnected request claimed sent/Pending). MUB-71 not tested. |
| 0.20.1-beta.11 | Partial pass | Sec. 28.5 (MUB-95) re-proof confirmed while disconnected; Queued/hard-fail offline-proven. | Items 2-6 pending. |
| 0.20.1-beta.11 | Partial pass | Closed: MUB-102, MUB-103, MUB-111, MUB-100 local; MUB-91/92/93/97 from prior session. | MUB-71 not tested. MUB-99, MUB-101 blocked. |
| 0.20.1-beta.12 | Pass | Sec. 31 (MUB-145): all five steps. | None. |
| 0.20.1-beta.14 | Partial pass | Whisper-by-name (request rows and Favorites). | Sec. 32 not run this session. |
| 0.20.1-beta.14 | Partial pass | MUB-142 Settings, checkmark, badge clearing; MUB-139 4a/4b/4c. | Pending badge failed (solid square). Blocked: 4d, chime, non-Mage. |
| 0.20.1-beta.14 | Partial pass | Re-test: pending clock corner/green-ish. Fixed to centered `perks-clock`. | Re-proof outstanding. |
| 0.20.1-beta.14 | Partial pass | Pending clock confirmed. Fixed: both badges at BadgeSize. | Checkmark leaked at natural size; re-proof outstanding. |
| 0.20.1-beta.14 | Partial pass | Checkmark at 14px inside the border but too small. Fixed to `AcceptedBadgeSize` 20. | Re-proof outstanding. |
| 0.20.1-beta.14 | Partial pass | Checkmark at 20px confirmed; all single-client Sec. 32 rows confirmed. | Only blocked row left: switch-off chime silence. MUB-139 rider-side/Paid flip blocked. |
| 0.20.1-beta.15 | Partial pass | MUB-140 Sec. 33 driver side: reason menu, pick, driver print, row leaves. | Rider-side print blocked (needs B->A addon packet). |
| 0.20.1-beta.15 | Partial pass | MUB-142 minimap checkmark nudge (2px left) reads centered. | Switch-off chime silence still blocked (needs B->A addon packet). |
| 0.20.1-beta.18 | Partial pass | Sec. 35: MUB-146 scrollbars, MUB-147 search inputs confirmed; MUB-149/148 main legs confirmed. | MUB-149 status-row y alignment and Modern card leak; MUB-148 rate-star size and Favorites centering. Two-client flows blocked. |
| 0.20.1-beta.18 | Pass (round 2) | Sec. 35: MUB-149 pitch/card, MUB-148 star centering and red remove icon, MUB-150 coin_01, MUB-151 Diagnostics gap, Search labels dropped. | Favorites search gap too tight. Two-client flows blocked. |
| 0.23.0-beta.1 | Partial pass | MUB-144 single-client legs: rider reviews line, Skip/Skip all, Rated-only-latest. | Two-client T rating, rider average on next request, Completed both sides, presence-TTL logout blocked. Ticket awaiting confirmation. |
| 0.23.0-beta.3 | Partial pass | Seed names confirmed on the local seed build: generated Title Case First Last names within the Forever cap, 25-char maxima and short rate-queue name render as expected. | `/muber debug` version/presence line not reported this round. Two-client flows blocked. |
| 0.23.0-beta.4 | Partial pass | Addon whisper probes ungrouped and grouped: B->A dropped server-side both ways, A->B received both ways; B direct-whisper initiation confirmed; A invites B. | MUB-156 invite legs outstanding. |
| 0.23.0-beta.4 | Partial pass | MUB-140, MUB-143, Classic top band, Settings scroll, MUB-156 combat/already-grouped/auto-invite-off, MUB-26 confirmed. | MUB-156 offline-invite failure detection failed; Sec. 2, chime, Sec. 24, trade legs blocked. |
| 0.23.0-beta.4 | Partial pass | Sec. 2 whisper-verified, already-grouped print, and 2c offline-invite failure detection confirmed. | Chime leg blocked (no B outgoing record); Sec. 24 untested; Invite-button spam tripped the not-found suspect pause (fixed after this pass); party-full legs blocked. |
| 0.23.0-beta.4 | Partial pass | Invite-button spam retest on the fixed build: repeated offline invites, no suspect warning. | Sec. 24 held by the user, kept awaiting confirmation; party-full legs blocked. |
| 0.23.0-beta.4 | Pass | Local seed build: Classic title and connection bubble confirmed visible in the top band; first-tab hover still passes under the portrait disc and the portrait icon still shows under the metal border. | Rest of beta.4 still outstanding (see row above). |
| 0.23.0-beta.5 | Pass | Sec. 36 (MUB-157): context-menu Invite on Find, Favorites and Offer Rides, and Find name-only right-click, both legs confirmed. | None for MUB-157. |
| 0.23.0-beta.5 | Partial pass | MUB-142 chime; MUB-25; MUB-138 cancel; MUB-139/144 Complete and rating; filter geometry, note, MUB-32 negative, sweep. | Request-again and rating-independence retests pending; MUB-71 held. |
| 0.23.0-beta.6 | Partial pass | Rating independence both orders; Request again re-sends and settles Expired on offline seeded driver; driver rating no longer clobbers rider average. | MUB-71 held; MUB-144 average-on-next-request and presence-TTL logout still blocked. |
| 0.23.0-beta.6 | Partial pass | Offer Rides star-pair blend: Pending, Accepted (with and without average), and Completed rows; tooltips per state; 12px star. | MUB-144 average-on-next-request and presence-TTL logout still blocked (B->A trial drop); MUB-71 held. |
| 0.23.0-beta.6 | Partial pass | Inline rating stars: Accepted (after Complete, hover lighting, click rates), Completed (stars after Remove), rider-side Request a Ride rate row at 12px. | MUB-144 average-on-next-request and presence-TTL logout still blocked (B->A trial drop); MUB-71 held. |
| 0.24.0-beta.1 | Partial pass | MUB-158 rebrand proof legs 1-4 and leg 5 display (Muber Eats under MuberX title); MuberXMesh joined, other clients heard. | Leg 5 whisper blocked (seed mages); legs 6-7 blocked (trial B, no old-build client). MUB-158 awaiting confirmation. |
| 0.24.0-beta.1 | Partial pass | MUB-158 leg 5 confirmed both passes (plain and food/water whisper copy on B); leg 6 B status Accepted and A outgoing stays Pending. | Leg 6 accept whisper not seen on A; control re-run pending. MUB-158 awaiting confirmation. |
## 24. Instance pause (MUB-71, pending in-game)

Single client A, out of combat for the setup. Client A is a level 38 Horde
Mage with no portal spells learned; B is a trial account whose outgoing
addon messages never reach A. The MUB-71 items need no portal spells and no second
client, so they are the closable leg. This section has not been run in
any session since
.

1. MUB-71 pause engages inside an instance. Before entering, open Find a
   Portal and note the status line (the normal Connected/Disconnected
   reading) and the `sent=` number in `/muberx debug`. Enter any dungeon or
   battleground available at your level (every kind - party dungeon, raid,
   battleground - shows the same line). Inside, the status line flips to
   the yellow away dot plus "Paused - Disabled in Instances" in yellow,
   with no chat print on entry (by design), and the Connect/Disconnect
   toggle still reads "Disconnect" because the client stays joined.
2. MUB-71 silence while paused. Stay inside past the 60s heartbeat and the
   discovery round (a couple of minutes is enough). No MuberX addon
   whispers or channel messages appear in chat while inside. Run `/muberx debug` again:
   the `sent=` number (and both the channel and addon-whisper sub-counters) is
   unchanged from the pre-entry value.
3. MUB-71 resume on leaving. Leave the instance. The status line returns
   to the normal reading and traffic resumes: a fresh `/muberx debug` shows
   `sent=` climbing again (heartbeat/discovery), and the listing re-appears
   to peers once one is broadcast (the re-list leg needs a learned portal
   or a seeded listing, so on client A alone verify the status flip and
   the counter restart only).
4. MUB-71 manual disconnect wins over auto-resume. `/muberx disconnect`,
   enter an instance (the status line shows Paused even while manually
   disconnected), then leave: the status returns to "Disconnected", not
   "Connected" - the pause never overrides the manual disconnect.
5. Regression sweep: no Lua errors on load or tab switching; all five tabs
   render; the Find status row and toggle behave as in recent rounds.

## 28. W-list lockdown, transport and hardening proof (MUB-91..103, MUB-111)

Single client A where a leg allows it; the two-client legs stay blocked
while B's outgoing addon messages never reach A and A has
no portal spells. Every item below was implemented and proven offline
(harness tests); this section is the in-game confirmation only.

1. MUB-94 (W-04) hard-fail window. If `/muberx debug` ever shows
   `LISTEN-ONLY` (`cantSend`), confirm MuberX keeps listening and retries
   after the probe interval instead of dropping the channel. Forcing a
   server rejection (result codes 5/7/12 are exempt from the window) is
   not possible single-client; that sub-leg stays offline-proven only.
3. MUB-99 (W-09) heartbeat rotation. Blocked: needs an offering driver
   (a learned portal, so neither A nor B can be one) whose heartbeats
   rotate past alphabetically-late riders. Offline cursor-rotation
   tests stand until a driver with a learned portal is available.
4. MUB-100 (W-10) incoming throttle and claimed price. The local leg
   (seeded incoming rows show the claimed price, accepting one never
   enforces payment) is confirmed. The per-sender throttle sub-leg is
   blocked: B refuses incoming requests before the throttle is
   reached (not a Mage, so "Driver is offline"), so no request ever
   reaches B's throttle; it needs an offering driver.
5. MUB-101 (W-11) addon-whisper listing TTL. Blocked: an addon-whisper-delivered
   listing must stay requestable for 660s while a channel listing
   expires at 150s, and a whisper-delivered listing needs an offering
   driver (a learned portal) replying by whisper. Offline
   `ListingTTLFor` tests stand until then.

## 29. Cancel and session expiry (MUB-138, pending in-game)

- [x] Rider cancels a pending request from the Request a Ride tab: the
      rider's latest request reads `Cancelled`. (confirmed on
      0.23.0-beta.5: `/muberx seed`, Cancel the Pending Zevkarin
      Thunvel row.) The driver's pending row disappearing still
      needs a request that actually arrived on the driver, which
      needs a B->A addon packet.
- [x] Driver cancels an accepted ride from Offer Rides: B-side row
      confirmed on 0.23.0-beta.5 via a Pending-first seed on B
      (Pending, then A accepts, then Cancel on A: B's row went
      Pending to Accepted to Cancelled, with the direct whisper).
- [x] An unanswered request expires during the session (about five
      minutes) without a `/reload`: the rider gets a chat line, the
      driver's pending row disappears.
- [x] An accepted ride does not expire on the timer.
- [x] Seed retest: request a portal from a seeded (fictional) driver and
      confirm a chat line says the driver is not currently playing and
      the request did not reach them, the latest request reads
      `Expired` at once (not after five minutes), the listing drops,
      and both Cancel and Request again hide. Cancel shows briefly
      while the request is genuinely Pending, then hides when the
      not-found line arrives; that brief show is accepted behavior.
- [x] Duplicate-pending refusal: a second request to the same driver
      and destination prints "You already have a pending request ..."
      and sends nothing. (observed during the MUB-100 throttle probe.)
- [ ] Two-client offline legs: request from a live driver, then the
      driver runs `/muberx off` - the listing drops, the rider gets the
      "stopped offering portals" line, but the request stays `Pending`
      with Cancel available. Blocked: the driver's withdrawal packet
      never reaches the rider (B->A addon traffic is dropped), and
      neither client can offer a listing.
- [x] Request again after a decline: confirmed on 0.23.0-beta.6.
      Request again acts only on `MuberXDB.outgoing[1]`, so the test
      seeds a Declined row first (after `/muberx seed` for listings),
      clicks Request again, and the request re-sends; it then
      expires at once because the seeded driver is not playing,
      which is the expected not-found settlement.
- [ ] Rune-pause reason: with a request `Pending` to a live driver,
      spend their last Rune of Portals - the rider gets the "paused
      offering: out of Runes of Portals" line, the listing drops, and
      the request stays `Pending` and can still be accepted by the
      driver.
- [ ] Rune grace hold (blocked by client constraints): send a
      request against a stale listing after the driver hits zero
      runes - it stays `Pending`/`New` for 90 seconds; restock in
      time and the driver accepts it, or stay out of runes and it
      declines with the "may be back shortly" line and Request
      again appears.

## 30. Rune-aware offering guard (MUB-141, pending in-game)

Needs a Mage with a learned portal. The trial client B's outgoing
addon messages never reach A, so the two-client legs stay blocked;
the single-client legs cover the guard itself.

- [ ] Start offering with 4+ Runes of Portals, then spend or remove
      runes down to 3: a single "Low on Runes of Portals" chat line
      prints, offering continues, no repeat warnings at 2 or 1.
- [ ] Drop to zero: a chat line says advertising is paused and
      resumes automatically, the Offer Rides state line reads
      `PAUSED - no Rune of Portals` on one line without wrapping or
      running into the rune count, and the button still reads
      Stop offering. Presence stays connected.
- [ ] Buy or receive one rune: a resume chat line prints, the state
      line returns to OFFERING, and (if a second client can see the
      channel) the listing reappears.
- [ ] Start offering with zero runes: the pause engages immediately
      with the zero warning and no listing is advertised.
- [ ] Settings Behavior: "Pause offering when out of Runes of
      Portals" is on by default; turning it off while paused resumes
      offering, turning it back on at zero pauses again.

## 31. Ride completion and Paid/Unpaid markers (MUB-139, pending in-game)

- [x] Driver clicks Complete on an accepted ride in Offer Rides:
      B-side row confirmed on 0.23.0-beta.5 (Pending-first seed on B,
      A accepts, Complete on A: B's row reads `Completed` with a rate
      row).
- [x] Driver rates the rider (MUB-144): confirmed on 0.23.0-beta.5
      ("Tinks Ashbourne rated you 5/5." on B). Inbound and outbound
      ratings are independent since the ratedByRider/ratedByDriver
      split; retest the rider rating the driver after a driver rating
      once the fix ships.
- [x] Inline rating stars (MUB-144): confirmed on
      0.23.0-beta.6, all legs, 12px stars on both sides. Accepted rows rate with five
      12px stars at the far right after Complete (or Invite), Completed
      rows rate with stars after Remove, hovering star N lights stars
      1..N, and clicking one rates. The Request a Ride rate row uses
      the same 12px stars.
- [x] Offer Rides star-pair blend (MUB-144, placement A): confirmed on
      0.23.0-beta.6, all four legs, 12px star confirmed. Pending,
      Accepted and Completed rows show a 12px star plus the average
      (or dimmed "No rating"); after the driver rates an Accepted
      rider the row blends both, like `4.5/5 - Rated 5/5`, and
      hovering the star names the average, the missing rating, or
      the rating given. See section 31 steps in the playtest writeup.
- [x] A free (price 0) ride completes with no money change, and its
      row shows no Paid or Unpaid marker.
- [ ] A paid ride reads Unpaid on the driver's row (confirmed) and
      flips to Paid on both sides only after a real trade. Blocked:
      trial accounts cannot trade.
- [x] Completing a request that is still pending is impossible: the
      row shows Accept and Decline, not Complete.

## 35. Auto-invite failures and setting (MUB-156, pending in-game)

A is the driver. Paste the seeded incoming line on A each time (New
incoming records expire on login), then accept with `/muberx accept 1`
or the Accept button. The accept path needs no learned portal; B is
Humpdy Dumpdy. Each leg needs a fresh seeded request.

- [x] Accept while in combat, then leave combat: the invite fires
      and a print confirms it. (confirmed.)
- [ ] Accept in combat and make the flushed attempt fail (party
      full): the failure print and rider direct whisper appear.
      Blocked: needs a full 5-player party; only two clients are
      available. The offline flush tests stand until then.
- [x] Accept a rider already in your party: no invite prompt.
      (confirmed: "they are already in your group." print on the
      roster-scan fix.)
- [x] Accept with the rider offline: first print says the invite
      was sent (not that it landed); within ten seconds the failure
      print appears, the rider gets a direct whisper, and an Invite
      button shows on the Accepted row. (confirmed: "sent them an
      invite" then "could not be sent" with the "Cannot find player"
      line, and the Invite button usable. Manual re-invites correlate
      too. If the failure line arrives as a secret value, the invite
      stays unverified and no button appears.)
      Side effect fixed after this pass and retested: spamming the
      Invite button printed both "Cannot find player" and "No player
      named" lines, and the latter used to trip the not-found suspect
      pause. On the fixed build the button was spammed repeatedly
      with the rider offline and no suspect warning appeared.
- [ ] Fill the party to 5, accept: full print and rider direct
      whisper, then free a slot and use the Invite button on the
      Accepted row: the invite goes out. Blocked as above. The
      button appearing only after a failed/deferred attempt is
      proven by the auto-invite-off leg below and the offline-invite
      leg.
- [x] Accept with auto-invite off: no invite, the terms direct
      whisper still arrives, and the Invite button on the Accepted
      row invites by hand. (confirmed.)
- [x] Rider in combat accepts the invite: it works. Rider declines:
      the driver sees the decline line in system chat, then
      Re-invites manually (no button after a decline, by design).
      (confirmed.)
- [x] Settings: the auto-invite row appears for a Mage on Classic
      and Modern and every theme, and Settings scrolls with the
      footer reachable. (confirmed.)

## 36. Rebrand proof: MuberX (0.24.0-beta.1, local seed build)

The rebrand is a hard network cut: the old build and MuberX never see each
other, and saved variables start fresh. Single-client legs first; both
clients need the rebranded install before the two-client legs mean anything.

- [x] AddOns list shows `MuberX - Mage Uber` and no `Muber` entry. Proves the old folder is gone and the new TOC loads. (confirmed.)
- [x] On login the load print says `Type /muberx to open the window`, and `/muberx` opens the window; `/muber` does nothing. Proves the slash rename. (confirmed.)
- [x] `/muberx debug` first line reads `MuberX version:` with protocol 4, `Addon prefix MUBERX: registered`, and `MuberXMesh: joined`. Proves wire identity. (confirmed.)
- [x] With the client closed, `SavedVariables/MuberX.lua` exists and contains `MuberXDB`; `SavedVariables/Muber.lua` is untouched or absent. Proves the persistence cut. (confirmed.)
- [x] Offer Rides still shows `Muber Eats` (display unchanged) under the `MuberX` window title; a request whisper reads `a MuberX ride`. Proves the feature rename end to end. (confirmed, both passes: plain and food/water.)
- [ ] A and B complete a request and accept flow with `MuberX` whisper copy, using `/run` seeds for presence, listings and incoming requests on each client. Proves the new network works. (Payment-confirmation excluded: trial accounts cannot trade, tracked by MUB-32.) (Partial: B's seeded incoming flips to Accepted and A's outgoing stays Pending as expected; the accept whisper was not seen on A. Re-run with a plain-whisper control pending.)
