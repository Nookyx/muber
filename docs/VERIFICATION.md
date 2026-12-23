# Muber In-Game Verification Checklist

Manual verification steps for MUBER on **WoW Forever** (Interface 16001, Classic
content on the modern Midnight-engine client). Run through this after any change
to networking, protocol, or UI code.

Confirmed steps are marked `[x]` and their outcome is recorded in the dated
results table at the bottom. When a ticket closes, its proof rows move to
`docs/archive/VERIFICATION-history.md` (per the `muber-issues` skill §3),
so the live checklist holds only items still awaiting a session. Nothing
is deleted: the archive and the results table keep what passed before.

The closed per-beta proof sections (original sections 11-16) were archived
on 2026-12-21 to `docs/archive/VERIFICATION-history.md`; the open items they
held are renumbered as live sections 11-12 below. The results table at the
bottom still references the original section numbers; those references
resolve into the archive.
Sections 1 and 10 joined the archive on 2026-12-22 (every item confirmed,
every referenced ticket closed). Section 15 joined the same day (its
confirmed resize-batch items archived; MUB-49 and MUB-50 stay open).
Sections 8 and 9 joined the archive on 2026-12-23 (every item confirmed on
the 2026-12-19 session; no open ticket references them). Live
section numbers are stable: the gaps are intentional, and results-table
references to archived sections resolve into the archive as well.

Recommended setup:

- **Client A**: a Mage (or any character) with Muber loaded.
- **Client B**: a second character/account, ideally also a Mage, in the same
  party/raid or nearby so channel/whisper delivery is realistic.
- **Client C** (optional): a non-Mage alt for negative tests.
- Keep the chat filter showing addon messages if the client has one, and watch
  for red error text (`/console scriptErrors 1`).

---

## 2. Join, presence, and identity

Items 3 and 4 need two clients that see each other's traffic; B's trial
restriction (its sends never reach A) blocks them.

- [x] After load, `/muber status` shows the addon is on the MuberNet channel.
      (2026-12-19 beta.1: confirmed.)
- [x] `/muber peers` lists self only (no bogus entries).
      (2026-12-19 beta.1: confirmed.)
- [ ] With client B also loaded, within one heartbeat each client sees the other
      listed as a **direct client** (whisper-verified), not just a suggestion.
- [ ] A third client joining later appears for existing clients without a
      `/reload` on either side.
- [x] `/muber disconnect` removes the client from the network (others drop it
      from peers after the presence timeout); `/muber on` rejoins cleanly.
      (2026-12-19 beta.1: confirmed; re-confirmed on beta.8 with MUB-21.)

## 3. Offer/price lifecycle (single client, My Portals tab)

Blocked: A is a level 38 Mage with no portal spells learned (portals become
learnable at 40), so every item below needs a learned portal except item 1's
unlearned-row rendering, which the 2026-12-22 beta.1 session confirmed.

- [ ] The My Portals tab shows one row per learned own-faction portal with an
      offer check, a price box, and the service state label at the top.
      Unlearned portals show a grey name plus a separate "(unlearned)" marker,
      no price box, and no offer check at all (MUB-20: the beta.2 dimmed and
      mouse-disabled check was superseded); hovering the name explains the
      missing spell. The SetDestination click guard still refuses any stray
      click on an unlearned row and prints the guidance line.
- [ ] `/muber price 5000` → the default price box shows 5000; portals without
      their own price show the grey default number and a "default" label.
- [ ] Type a price into a portal's box and press Enter → the number turns
      white and the listing advertises that price (the MUB-40 batch removed
      the Reset button; the box tooltip says "Leave empty to use the default
      price."). Emptying the box returns it to the grey default: the box
      resyncs to the default number, it does not stay empty.
- [ ] Check "Free portals (all prices 0)" → the price boxes hide behind a
      green FREE label and the listing advertises 0; unchecking restores the
      boxes.
- [ ] `/muber free` / `/muber paid` → the free checkbox and the listings
      follow the same state.
- [ ] `/muber dest Stormwind` (and each other supported destination) → the
      row's offer check reflects the destination (and vice versa).
- [ ] "Start offering" / "Stop offering" → the state label switches between
      OFFERING and NOT OFFERING; `/muber off` keeps the network connected
      (`/muber status` still shows connected) and other clients stop receiving
      this client's portal beacons; "Start offering" resumes.

## 4. Two-client portal flow (A = requester, B = provider)

- [ ] B offers portals ("Start offering" on the My Portals tab, at least one
      destination checked, a price set).
- [ ] A's Find a Portal tab lists B as a provider (via provider-only D
      beacons): the row shows B's name, zone, and one icon plus price per
      offered portal. The city filter buttons ("All" plus the own-faction
      portal icons) narrow the list to one destination.
- [ ] The filter row never overlaps: "All" sits alone at the left edge and
      every city icon clears it (the first city used to land under "All";
      fixed in the 2026-12-19 feedback round). The Scan button sits at the
      right edge, clear of the status line.
- [ ] A selects B's row, picks a destination icon below the list (gold border
      marks the choice), optionally sets the offer, and clicks Request (or
      uses the request flow) → B receives the request and the My Portals tab
      badge counts it.
- [ ] `/muber accept <number>` on B → A gets the portal; A's portal actually
      opens/teleports correctly on the Forever client (Classic destination
      behavior - verify each supported destination at least once: Stormwind,
      Ironforge, Darnassus, Orgrimmar, Undercity, Thunder Bluff).
- [ ] `/muber decline <number>` on B → A is told the request was declined; no
      portal opens.
- [ ] **Sender-of-event identity**: with both A and B offering, B requests from
      A - the portal that opens must be **A's** (A's destination/price), never
      B's own or a spoofed third party's.
- [ ] Price shown to A matches B's current advertised price after B changes it
      with `/muber price` (update propagates without relogging).

## 5. Negative tests (provider-only beacons, untrusted senders)

- [ ] Client C (non-Mage / not offering) never appears as a portal provider for
      anyone, even if it sends channel chatter.
- [ ] A client that only *requests* portals does not advertise itself as a
      provider.
- [ ] Requests/beacons appearing to come from a character not in B's verified
      contacts are treated as **unverified suggestions** only - they never
      auto-populate the trusted portal list (check `/muber peers` source
      labels: verified contacts, direct clients, providers, unverified
      suggestions).

## 6. Message limits and pacing

Item 1 runs single-client (spam `/muber scan` and watch for chat errors).
Items 2-4 need several peers or a channel rejection, which the test setup
blocks.

- [ ] Send many messages rapidly (spam `/muber scan` / price toggles, or have
      many peers trigger beacons): no chat spam errors, no "message too long"
      failures - the 250-byte limit plus coalescing must keep every send
      under the limit.
- [ ] With several peers connected, watch that D beacons are coalesced (no
      per-peer message floods) and `/muber status` shows sends succeeding with
      drops/hard-fails at 0.
- [ ] If a channel send is ever rejected (`cantSend` set), the transport falls
      back to whispers for known contacts and recovers when the channel works
      again - observable as WHISPER route counters increasing in status.
- [ ] (MUB-4) As a provider, have a second client query you by whisper, then
      log that client out: after the first not-found line, `/muber debug` shows
      at most one beacon whisper to the gone rider. A rider that sends a
      goodbye instead is dropped immediately and never beaconed again.

## 7. Combat and lockdown behavior

- [x] Enter combat (or a BG/arena) as a client that is connected. No Lua errors
      from Muber during combat. (2026-12-19 beta.1: confirmed.)
- [x] While in combat, `/muber status` and `/muber peers` still work and report
      the connection as alive. (2026-12-19 beta.1: confirmed.)
- [ ] A portal **request** while the requester is in combat is deferred or
      cleanly refused (no protected-frame error spam); verify the exact
      behavior matches Transport.lua's lockdown handling. (Blocked on the
      2026-12-19 session: the request needs a provider. A seeded listing
      reaches the flow, but its send fails on the fake target, so only the
      no-error-spam leg is observable.)
- [x] After combat ends, the client is still on MuberNet without relogging.
      (2026-12-19 beta.1: confirmed.)

## 11. Network features and prices (MUB-23, MUB-25/26)

Provider legs need a learned portal; the level-38 client still has none
(portals become learnable at 40), so run the single-client and requester
legs below. Client B's trial restriction
blocks B's outgoing whispers, which affects the MUB-26 leg only; check it with
`/muber debug` if the reply never arrives. The closed beta.7 items (the MUB-22
version warning, the MUB-24 decimal prices) live in
`docs/archive/VERIFICATION-history.md`.

- [ ] MUB-23 no rider offer: requesting a portal from a provider row no
      longer shows a "Your offer" step; the request carries the listing's
      price.
- [ ] MUB-25 auto-whisper on request: when A requests a portal, A's client
      whispers B a short friendly line naming the destination and the price A
      will pay: "Hi! I'd like a portal to Stormwind. Happy to pay 1g." It
      arrives as a normal whisper from A.
- [ ] MUB-26 auto-whisper on accept: when B accepts, B's client whispers A a
      short friendly line: "Sure! Portal to Stormwind for 1g." The portal
      opens as usual. (Blocked while B's trial restriction blocks outgoing
      whispers; confirm with `/muber debug` if it does not arrive.)
- [ ] No combat errors with the new whispers: requesting or accepting while in
      combat skips the auto-whisper cleanly (no message sent, no lockdown
      errors); the addon booking message still goes through the transport's
      normal lockdown handling.

## 12. MUB-32..36 features (payment whisper, stats, refreshments, reviews, driver note)

Walk the five features on the current published beta (install its zip and
restart the client once). Client constraints as before: A is a level 38 Mage
with no portal spells learned (portals become learnable at 40, so the
provider legs that need a learned portal stay blocked); B is a trial account whose sends never reach A, so every
rider-side confirmation needs A and B to see each other's traffic, which the
trial restriction blocks. Everything below that says "B confirms" is expected
to be blocked; the single-client legs (all of MUB-33, the MUB-36 editor and
cap) still run fully on A.

1. MUB-36 note editor (single client, My Portals tab):
   a. A "Driver note" row spans the full width between the free/default
      line and the Requests separator (the MUB-40 layout moved it out
      from under the Muber Eats column); no overlap anywhere on the tab
      (this also fixes the beta.2-era collision where the Requests
      section sat on the MUB-34 refreshment rows - check the food/water
      rows are clear too). (2026-12-21 beta.3 / 2026-12-22 beta.4: the
      note editor read good.)
   b. Type a note, press Enter or click away: the print says "Driver note
      saved."; the box keeps the text. Press Escape after editing: the box
      restores the last saved text. (confirmed, same sessions.)
   c. Superseded: the cap tightened from 64 to 48 characters in beta.10;
      the re-check lives in section 20 item 4 (the box accepts at most 48
      characters and trims the excess, not rejects it).
   d. Clear the box and commit: the print says "Driver note cleared." and
      `/muber status` shows no note. (confirmed, same sessions.)
2. MUB-36 note line (needs two visible clients): with B seeing A's listing,
   B opens the Find tab, selects A's row, and the note line under the list
   reads "Note: <the note>". Deselect (or select a driver without a note):
   the line hides. With A offline or the listing expired, the line is gone.
   (Blocked on the wire leg - the B-to-A beacon needs a sending client. The
   rendering leg is seed-testable on A alone: a seeded listing carrying a
   note shows the line under the list.)
3. MUB-34 refreshments (single client): My Portals shows the "Muber Eats"
   label (the MUB-39 rename) with food and water offer checks and price
   boxes, in the right column beside the portal rows (the MUB-40 layout);
   check food, set a price, and the print confirms the offer. Uncheck: the
   offer withdraws. An empty price means free.
4. MUB-35 review (needs a real accepted ride): after a ride completes, the
   rider is asked for a 1-5 star rating of the driver (stars in the print or
   the flow per the implemented UI); the driver's Stats tab shows the rating
   fold-in (average count). Blocked this session if B cannot whisper A.
5. MUB-33 Statistics tab (single client): the Statistics tab (note icon
   `INV_Misc_Note_01`, between My Portals and Network - the MUB-38 strip)
   shows portals requested/accepted/gold earned, total and per city, in
   provider and rider sections. On a fresh profile the counters read zero;
   after any local traffic (beacons, offers) the provider side moves.
6. MUB-32 payment confirmation (needs a real ride payment): when a driver's
   gold arrives (a money delta matched to a booking), the rider auto-whispers
   a thank-you. Unmatched money deltas stay silent. Blocked this session
   (no ride completes without B).
7. Regression sweep: Find tab list still scrolls (the viewport shrank to
   make room for the note line); the empty state stays centered; no new Lua
   errors on load, scan, or tab switches.

## 13. My Portals feedback round (MUB-39 outstanding item)

Walk the renamed copy and the amended My Portals layout on the current beta
(install its zip and restart the client once). Client constraints as before:
A is a level 38 Mage with no portal spells learned (the unlearned portal
rows stay greyed, so their checks cannot be ticked and show no tooltip on
Forever); B is a trial account whose sends never reach A. The wire rename
(request field 6 codes "W"/"FW") cannot be exercised on the test clients -
B's sends never reach A - so it rides on the code and the offline tests;
everything below runs single-client on A. The beta.5-confirmed items
(MUB-41/42/43) are closed, and the MUB-40 amendment (old item 2, with the
item 3 sweep) was confirmed on the 2026-12-22 beta.1 session and archived;
the dated results table below carries the session record, and this section
keeps only MUB-39's outstanding item.

1. MUB-39 copy rename (single client):
   a. My Portals shows the "Muber Eats" section label (not "Refreshments")
       and the offer rows read "Food" and "Water" (not "Drink").
       (2026-12-22 beta.5: confirmed.)
   b. The Statistics tab lines read "Muber Eats provided:" and
       "Muber Eats requested:" (counters still zero on a fresh profile).
       (2026-12-22 beta.5: confirmed.)
   c. The Find-tab "Water (<price>)" label and the offered food/water gold
       amounts are seed-testable: a seeded listing offering water (the
       beta.8 seed carries food=2, water=1) renders them on selection. The
       My Portals offer-side legs stay blocked on A: the water offer check
       is disabled without a learned portal (MUB-44), so its offer tooltip
       and the "Water will be offered with the portal service." print need
       a tickable check.

---

## 14. UI batch round (open items: MUB-45, MUB-47, MUB-48)

The 2026-12-22 beta.1 session confirmed MUB-44 (old item 1), MUB-46 (old
item 3) and the regression sweep (old item 7); the 2026-12-22 beta.5
session confirmed the status-line re-test (old item 5); those rows
archived at close, so the item numbers below keep their originals with
gaps. Client constraints as before: A is a level 38 Mage with no portal
spells learned; B is a trial account whose sends never reach A. The
favorites flow and the driver-row comparisons need a driver listing
visible to A; the beta.6/7/8 seed blocks provide one (a seeded listing
with a rating and offered food/water), so these checks are runnable
single-client.

2. MUB-45 favorites (single client; any class sees the Favorites tab;
   2026-12-22 beta.1 confirmed 2a and the empty-state line of 2c - the
   favoriting flow itself needs a driver listing visible to A):
   a. The tab strip reads Find a Portal, Favorites, My Portals, Statistics,
      Network (non-mages: Find, Favorites, Statistics, Network), and the
      Favorites tab icon is the chocolate box `Inv_valentinesboxofchocolates02`.
      (2026-12-22 beta.1: confirmed for the icon and the tab's presence.
      The order listed here predates MUB-57, shipped in beta.6: the strip
      now reads Find a Portal, My Portals, Favorites, Statistics, Network;
      the re-test lives in section 16 item 4.)
   b. With a driver listed, the Find row's right edge shows the chocolate
      box, dim while the driver is not a favorite; clicking it brightens
      the icon and does NOT select the driver.
   c. The Favorites tab starts with the empty-state line; after favoriting,
      the driver appears in alphabetical order with a private note box.
      Typing a note and pressing Enter (or clicking away) saves it; the
      note survives a window close/reopen. Escape restores the last saved
      text.
   d. Superseded by MUB-55: the plain "Remove" button (MUB-50, beta.3)
      became a right-edge remove icon in the beta.6 Favorites table; the
      beta.6 session saw the icon render and remove the driver, and the
      current re-test lives in section 18 item 8. The empty-state line
      returns when the last favorite is removed (seed-testable).
   e. Reload the client once: favorites and their notes persist (saved
      variables, local-only; nothing rides the wire).
4. MUB-47 star hover (single client; needs an accepted, unreviewed ride so
   the rate row shows - the beta.6/7/8 seed blocks carry one, so this is
   runnable single-client):
   a. The five stars appear dim grey, fully opaque (no transparency), not
      bright gold.
   b. Hovering star 3 turns stars 1, 2 and 3 gold and leaves 4 and 5 dim;
      hovering star 1 turns only star 1 gold.
   c. Moving the mouse off the stars dims all five again, and the tooltip
      ("Rate this driver N/5.") still appears on hover.
   d. Clicking a star still sends the rating and flips the row to
      "Rated N/5".
6. MUB-48 column headers (single client; walk both tabs; 2026-12-22
   beta.1 confirmed 6a, 6b and 6d - 6c needs a driver row visible):
   a. Find a Portal: the header row reads Mage / Zone / Portals in yellow
      (the first column no longer says "Driver"), with a faint horizontal
      line under the headers and above the first listing row.
   b. My Portals: Portal / Offer / Price read yellow, the "Muber Eats"
      label sits at the same height on the right, and a faint line runs
      under the whole band.
   c. The header yellow matches the gold of the selected driver row's
      bordered box on the Find tab. (Seed-testable: the seeded Zed listing
      gives the driver row; select it and compare.)
   d. Nothing collides: no header text overlaps the offer/price columns or
      the Muber Eats column, the third portal row clears the Default price
      / Free portals line, and the note row and Requests section are
      unchanged.

Record results below when run:

| Date | Client | Result | Notes |
| ---- | ------ | ------ | ----- |
| 2026-12-19 | WoW Forever (Interface 16001), Muber 0.12.0-beta.1. Client A: level 38 Mage, no portal spells learned. Client B: trial account. | Partial pass | Section 1: all pass; the scan check confirms MUB-10 (no /who, no whisper burst; a fresh client with 0 contacts prints the whisper-discovery branch, which is the correct one). Section 2: status, peers, and disconnect/rejoin pass (MUB-5 regression confirmed); mutual visibility inconclusive: B saw A but A saw nobody; B received 23 packets from A, A received 0 from B. The B-side `/muber debug` confirmed the suspicion: `restrictionFlag=true` (the game reports B's outgoing addon messages restricted) with `sent=3(channel=2 whisper=1) failed=2 hardFails=0` (the two failures are transport route-error codes, not account blocks), and no B send reached A. That is the pre-agreed `sent>0 failed>0` game-level-block branch: a trial-account send restriction at the game level, not an Muber defect. Two-way presence stays blocked until a non-trial second account is available. Sections 3 to 6 blocked: no learned portal spell (client is not a provider, no D beacons) and B cannot whisper (no riders); this includes the MUB-4 rider check and the in-combat portal request. Section 7: no Lua errors, status/peers work, still on MuberNet after combat. Section 8: persistence and rejoin pass. Section 9: passes on Forever. Section 10: `INV_Misc_Map_01` and `INV_Misc_Gear_01` render, the `portalblue` atlas resolves, `inv_12_mage_portal` renders nothing (filed as MUB-11); the two inline-print steps output literal escape sequences, a chat-frame quirk, not evidence. MUB-1 remains unconfirmed: this session sent zero whispers, so no not-found line could correlate. |
| 2026-12-21 | WoW Forever (Interface 16001), Muber 0.13.0-beta.6 (the beta.5 close-button behaviour was referenced for MUB-17). Client A: level 38 Mage, no portal spells learned. Client B: trial account. | Partial pass | Section 11: MUB-18 (content spans the full width, Scan on the city filter row, nothing overlapping) and MUB-19 (minimap button defaults to bottom-left) confirmed good; both rows closed. MUB-13: the tracking ring still read off-center; the user asked to copy how other addons do it (ForeverDungeonJournal) and to add the press shrink every other minimap icon shows while held; beta.7 rebuilds the button on the FDJ construction with that press behavior. MUB-17: beta.5's hide choice hid the wrong button (the addon's own copy sat at TOPRIGHT(-5, -5), wrong for the inset frame); per user instruction beta.7 shows the template's default CloseButton and the addon draws none. New findings folded into existing tickets: MUB-20 (d) the Default Price row's side-by-side label and box read misaligned (beta.7 stacks them); MUB-21 `/muber disconnect` did not leave MuberNet for real (the status dot kept showing Connected; beta.7 leaves the channel and re-joins on `/muber on`). Five new feature requests captured for filing: an outdated-addon warning synced over the network (modeled on ForeverDungeonJournal's version check), removal of the rider "your offer" flow (the requester pays the offered price; only the offering mage remembers last prices), sub-gold decimal prices (`0,50g` / `0.50g`, no `(50s / 1g)` style), an auto-whisper to the offering mage when requesting their portal (friendly, short, with destination and price), and an auto-whisper reply to the requester when a request is accepted (friendly, short, confirming destination and price). Client constraints unchanged; sections 3 to 6 provider/offer legs stay blocked (no learned portal, B cannot whisper). |
| 2026-12-21 | WoW Forever (Interface 16001), Muber 0.13.0-beta.8. Client A: level 38 Mage, no portal spells learned. Client B: trial account. | Partial pass | Section 10: MUB-14 confirmed - the `dungeon` minimap atlas renders as the addon-list icon after a full client restart; ticket closed. Section 11: MUB-17 (one template close X), MUB-20 (no checkboxes on unlearned rows, Start offering gating, label centering, restacked Default Price row) and MUB-21 (the disconnect/rejoin legs really leave and rejoin MuberNet) confirmed; all three tickets closed. MUB-13 partially confirmed: the FDJ composition and the press shrink read good, but the ring still read slightly off-center (the user perceived bottom-left) and the icon read small; revision 4 re-centered the ring at TOPLEFT(-2, 1) on the measured hole offset and enlarged the icon 20 -> 22 (pressed 18 -> 20); re-checks on beta.9. Section 12: the MUB-22 FDJ messaging model confirmed in game with the pure-version simulation (both `NS.Version` edits to 0.13.0/0.13.1 plus a full restart); the user asked whether the full-restart run confirms the behavior - it does, and the /reload leg's missing re-warn is explained by the peer being dormant (suffixed build) at announcement time, leaving the login scan nothing to re-warn. Wording change requested and implemented: the warning now reads "Muber Version <new> is available (you have <old>). Update on CurseForge."; ships from beta.9, ticket stays open until the new line is confirmed in game. MUB-24 decimal prices confirmed; ticket closed. Three new tickets filed from the session: MUB-27 (the Request Portal button must not be active without an offering mage selected), MUB-28 (a Set default price button keeping the Enter/focus-loss commit), MUB-29 (state control buttons for the on/off/disconnect states; placement options presented to the user, implementation gated on the answer). Client constraints unchanged: sections 3 to 6 provider/offer legs stay blocked (no learned portal, B cannot whisper). |
| 2026-12-21 | WoW Forever (Interface 16001), Muber 0.14.0-beta.3. Client A: level 38 Mage, no portal spells learned. Client B: trial account. | Partial pass | The cumulative beta.3 session. No separate beta.9/10, beta.1, or beta.2 rounds were run: those checklists (sections 13-15) stay unexecuted, and MUB-30 and MUB-31 were first confirmed here on beta.3, which supersedes those builds. Section 11: MUB-13 (the minimap tracking ring centered and the icon reading well, press shrink springs back) confirmed; ticket closed. Section 14.2: MUB-30 (disabled buttons keep only the native grey-out, no extra alpha wash) confirmed; ticket closed. Section 15: MUB-31 (the driver/rider wording unified everywhere) confirmed; ticket closed. Section 16 single-client legs: the MUB-36 note editor and the beta.2-era Requests/refreshments collision fix both read good; the MUB-34 refreshment rows sit clear of the Requests section (the full offer flow still needs a learned portal); the MUB-33 stats tab renders with zero counters (the counter increments still need real local traffic). Blocked this session: the MUB-32 payment whisper, the MUB-35 review, the MUB-36 note line B->A, and the MUB-34 broadcast leg; all need two visible clients or an actual completed ride, which B's trial restriction (its sends never reach A) and A's missing portal spell block. Client constraint: A is level 38 with no portal spell learned (portals become learnable at 40), so the provider/offer legs stay blocked. |
| 2026-12-22 | WoW Forever (Interface 16001), Muber 0.14.0-beta.4. Client A: level 38 Mage, no portal spells learned. Client B: trial account. | Partial pass | Section 12: MUB-38 confirmed - the tab strip shows Find a Portal, My Portals, Statistics, Network in that order, with the note icon `INV_Misc_Note_01` on the Statistics tab; ticket closed. MUB-37 confirmed - the offer rows mirror the portal row layout, the coin icon `Inv_misc_coin_02` and the drink icon `inv_drink_18` render, and the beta.2-era icon collision fix holds; ticket closed. MUB-1 reattempted: whisper traffic stayed near zero; `/muber debug` showed whisper=1 sent, failed, and there were no correlatable not-found lines, so nothing to confirm; MUB-1 stays open. New observation to flag to the user: client A's debug now shows `restrictionFlag=true` (previously only B had it), which would block A's outgoing whispers (MUB-25, MUB-1 probing). Feedback from the My Portals review was filed as five new tickets: MUB-39 (copy rename: "Refreshments" to "Muber Eats", "Drink" to "Water", code identifiers included), MUB-40 (right-column layout with divider plus tightened gaps), MUB-41 (smaller gold boxes), MUB-42 (driver note label centering plus an icon), MUB-43 (remove the "Set default" button, reversing MUB-28 on the user's explicit call). Client constraints unchanged: A is level 38 with no portal spell (provider/offer legs blocked), B's trial sends never reach A. |
| 2026-12-22 | WoW Forever (Interface 16001), Muber 0.14.0-beta.5. Client A: level 38 Mage, no portal spells learned. Client B: trial account. | Partial pass | Section 13: items 2 to 6 read clean "as far as I can test" - MUB-41 (all four price boxes 40px, rows reflow) confirmed, MUB-42 (note icon renders, label centered, box stretched) confirmed, MUB-43 (no Set default button; Enter and click-away commit; invalid amounts refused) confirmed; all three tickets closed. MUB-39 partial: 1a (Muber Eats section label, Food/Water rows) and 1b (Statistics tab lines) confirmed; 1c stays blocked on A learning a portal. MUB-40: the beta.5 two-column layout reads well, but the user requested a same-day amendment - move the free-portals check and the default price entirely into the LEFT column with the default price first (the right column holds only Muber Eats), and make the free behavior unmistakable on the Muber Eats rows (empty price plus checked offer shows a green FREE marker; the "0 means free" rule stated in every relevant tooltip). The amendment is implemented and awaits a beta.6 re-test, so MUB-40 stays open. Client constraints unchanged: A is level 38 with no portal spell (provider/offer legs blocked), B's trial sends never reach A. |
| 2026-12-22 | WoW Forever (Interface 16001), Muber 0.15.0-beta.1. Client A: level 38 Mage, no portal spells learned. Client B: trial account. | Partial pass | Section 14: MUB-44 confirmed (unlearned offer checks show disabled with the name tooltip kept and clicks inert) and MUB-46 confirmed (the tab strip spans the content width and the selection bars follow); both tickets closed and their rows archived. MUB-48 confirmed 6a/6b/6d (yellow headers and hairline dividers on both tabs, nothing collides); 6c (header yellow against the selected driver row's gold box) still needs a driver row visible, so MUB-48 stays open. MUB-45 partial: the Favorites tab presence, the chocolate-box tab icon and the empty-state line confirmed; the favoriting flow (row toggle, note box, removal, reload persistence) still needs a driver listing visible to A. Section 13: the MUB-40 amendment re-test confirmed (the left-column free/default line and the green FREE markers); ticket closed, its rows archived; MUB-39's water item stays blocked on a learned portal. Status line: the larger circle, the green/rose text and the shared row height confirmed, but the circle's vertical alignment with the text failed (it read low against GameFontNormal); fixed by anchoring the circle RIGHT-to-LEFT on the status text, shipping in 0.15.0-beta.2 for re-test (no ticket, per the user's instruction). Regression sweep clean; no new Lua errors. Client constraints unchanged. |
| 2026-12-22 | WoW Forever (Interface 16001), Muber 0.15.0-beta.5. Client A: level 38 Mage, no portal spells learned. Client B: trial account. | Partial pass | Section 15 (resize batch): MUB-52 (the 1280x720 window and the per-tab realignment) confirmed on every tab; MUB-51 (the bordered request box) confirmed rendering with no driver selected; MUB-53 (the DIALOG/HIGH strata) confirmed against the installed addon set; all three tickets closed and their rows archived. MUB-50 (the plain Remove button): the user called the left-edge plain button odd and asked for icon-based removal as part of a Favorites redesign; the ticket stays open, superseded by MUB-55. MUB-49 (favorites overflow): not testable this session, it needs 20+ favorites saved; stays open. Section 14 item 5 (status line): the circle's vertical-alignment fix confirmed centred in both states; row archived. Seven minor UI tweaks requested, filed as MUB-54: the My Portals city rows read clamped (a small gap wanted); the Find request box wants no background fill, its border matched to the divider hairline and left padding for its text; the Request Portal button should be hidden (not disabled) while no mage is selected; the Find empty-state message wants a larger text size; the Network Help button wants clearer tooltip wording; and the "Portal casting, grouping, and payment remain manual." sentence should move from the Network tab to the bottom of Find a Portal. Four UI redesign requests filed: MUB-55 (Favorites tab: table headers + divider + aligned columns and a right-edge remove icon, revising the MUB-50 plain-button decision), MUB-56 (Statistics tab: a table layout using the available width with suitable icons such as a gold coin), MUB-57 (swap the Favorites and My Portals tab positions) and MUB-58 (rating stars: an FDJ-style golden star instead of Spell_priest_divinestar_holy, drawn as original Muber art because FDJ's texture is unlicensed). The beta.5 test-injection snippets all exceeded the 255-character chat-input cap, truncated and threw, so no wire legs ran; the cap is recorded in KNOWLEDGE.md. Client constraints unchanged: A is level 38 with no portal spell (provider/offer legs blocked), B's trial sends never reach A. |
| 2026-12-23 | WoW Forever (Interface 16001), Muber 0.15.0-beta.6. Client A: level 38 Horde Mage, no portal spells learned. Client B: trial account. | Partial pass | Section 16: MUB-58 partially confirmed - the bundled golden stars render on the rate row (the remove icon also renders and removes), but clicking a star throws a Lua error; the error is filed as MUB-59 (the audit of the shipped click path finds no reachable error; beta.7 ships containment with a tab-attributed diagnostic). The MUB-55 and MUB-56 tables render but are rejected as "still boring"; both tickets reopen with v2 scope (MUB-55: two-row presence rows with dot, label, zone, rating and offering indicator; MUB-56: an icon on every stat row and a faction-specific city table), shipping in beta.7. MUB-54 tweaks and the MUB-57 tab order: not mentioned this session, still unconfirmed. New request filed: MUB-60 (mage-blue #3FC7EB names in every list), shipping in beta.7. The regression sweep is not clean because of the star error. Wire legs stay blocked (no learned portal; B's sends never reach A); client constraints unchanged. |
| 2026-12-23 | WoW Forever (Interface 16001), Muber 0.15.0-beta.7 (late session). Client A: level 38 Horde Mage, no portal spells learned. Client B: trial account. | Partial pass | Section 17: MUB-58 and MUB-59 confirmed - the bundled golden stars render on the rate row, clicking a star rates the ride and no Lua error fires (the MUB-59 containment diagnostic never printed); both tickets closed and their proof rows archived. MUB-55 v2 and MUB-56 v2 rejected: the favorites two-row block reads misaligned (the indicator/name and the status on top, the note box at the bottom reads off) and the statistics per-city text is indented away from its icons; both reopen with v3 scope (MUB-55: block alignment, per-block hairline dividers, 19px presence dot, red offline; MUB-56: city text un-indented, icon/text vertical centering), shipping in beta.8. MUB-60 not mentioned this session; it stays awaiting confirmation. Section 17 item 5 failed at login: "Muber.toc:36 Couldn't open Interface/AddOns/Muber/Media/Star.tga" (Count 1) - grounded as a transient load race during the addon folder copy (the file is a valid 128x128 RGBA TGA, byte-identical in repo, zip and install); filed as MUB-61, the mitigation is the fresh-copy install step now in the playtest skill. The session filed two more batches: MUB-62 (the global table batch: a 6px gap between every header divider and the first data row, header text sized like the "Portal Service:" status text, gold text golden everywhere, hover highlight on selectable rows) and MUB-63 (the Find status-area batch: a gold "MuberNet Status:" label, the Leave/Rejoin button moved to the Find tab renamed Connect/Disconnect, "Connected - x Drivers offering"/"Disconnected" wording, a red offline dot, the favorite column header, row alignment, gold prices, the rate row inside the request box); both ship in beta.8. One beta.7 seed had an extra closing brace (the rider stats line) and threw a parse error; fixed in place. MUB-54, MUB-57 and MUB-49 were not mentioned this session; they stay unconfirmed. Client constraints unchanged. |
| 2026-12-23 | WoW Forever (Interface 16001), Muber 0.15.0-beta.12. Client A: level 38 Horde Mage, no portal spells learned. Client B: trial account. | MUB-61 root cause identified | The beta.12 fresh-copy install (delete then copy) logged in and immediately reproduced the MUB-61 error on both Star.tga and Remove.tga ("Muber.toc:36/37 Couldn't open ..."), disproving the earlier "transient load race" diagnosis. Root cause: Muber.toc listed Media/Star.tga and Media/Remove.tga, and the Forever client's TOC loader cannot open a non-Lua entry; the files are valid (byte-identical in repo, zip and install) and the runtime SetTexture renders the star and remove icon fine. Fix (53703a6, ships in beta.13): the media left the TOC and now ship through tools/package.lua's explicit list; check.lua fails any non-Lua TOC entry; package_test asserts the zip still carries both icons. The full beta.13 playtest round (the delivered writeup) is pending a clean login and re-run. Client constraints unchanged. |
| 2026-12-23 | WoW Forever (Interface 16001), Muber 0.15.0-beta.13. Client A: level 38 Horde Mage, no portal spells learned. Client B: trial account. | MUB-61 confirmed; new window-open crash filed | The beta.13 clean login showed no TOC media error (MUB-61's fix confirmed: the TOC is Lua-only and the icons still ship via the packager), but opening the window (minimap or /muber) crashed with a bad argument #1 to SetColorTexture error at MainFrame.lua:77. Root cause (MUB-67): the gold selection underline and the selection borders called SetColorTexture(unpack(GoldColor), 1); Lua truncates a non-tail function call to a single value, so only (gold[1], 1) reached the client, which rejects the two-component call. The unpack form shipped in beta.8 (4232c84); no session opened the window until beta.13. Fix: index the gold components explicitly at both sites; the harness SetColorTexture fake now requires colorR/G/B so the truncation fails tests. Ships in beta.14. MUB-64 (grey star) stays unconfirmed - the window never opened. Client constraints unchanged. |
| 2026-12-23 | WoW Forever (Interface 16001), Muber 0.15.0-beta.14. Client A: level 38 Horde Mage, no portal spells learned. Client B: trial account. | Feedback round; MUB-67 confirmed | The beta.14 window opened with no SetColorTexture error (MUB-67 confirmed and closed). One bug found: the favorites seed keyed a favorite by the raw display name while the toggle keys by NameKey, so one driver showed two rows and the first could not be removed (folded into MUB-45; Initialize now re-keys and merges). Ten feedback items shipped as 0.16.0-beta.1: two new tickets (MUB-68 the Settings tab with the request-sound, auto-join and minimap switches; MUB-69 the auto-invite on accept) and eight updated (MUB-8 Filter label, MUB-9 gold counter and request-row alignment, MUB-35 rating-gate audit, MUB-36 Note column, MUB-45 favorites merge, MUB-62 font raise, MUB-63 status auto-width, MUB-65 rune label). The beta.14 seeds showed rating stars because they seeded an Accepted ride; the audit confirms the gate already requires an Accepted, unreviewed ride (no behavior change, a regression test pins it and the new seeds label the state). Client constraints unchanged. |

## 16. Beta.6 round (MUB-54..58 proof)

The 2026-12-22 beta.5 session confirmed MUB-51 (old section 15 item 2),
MUB-52 (old item 1) and MUB-53 (old item 5); those rows closed and moved
to `docs/archive/VERIFICATION-history.md`. MUB-50 (old item 3) stays
open, superseded by the MUB-55 redesign; MUB-49 (old item 4) stays open
and needs 20+ favorites saved to test (the beta.6 seed block carries a
25-row favorites seed for it). Client constraints as before: A is
a level 38 Mage with no portal spells learned; B is a trial account whose
sends never reach A. Everything below is single-client; the beta.5 wire
legs remain blocked.

1. MUB-54 tweak batch (single client; Find a Portal, My Portals and
   Network tabs):
    a. My Portals: the city portal rows carry a visible gap between them
       (4px), the price/label rows sit centred in their slots, and the
       separator above the Requests section still divides cleanly.
    b. Find a Portal: the request box has no background fill, its border
       matches the divider hairline colour, and its text keeps a visible
       left inset from the border.
    c. Find a Portal: with no mage selected, the Request Portal button is
       not visible at all (not greyed); selecting a mage makes it appear.
    d. Find a Portal: the "No Drivers are offering portals right now."
       empty-state message renders at the larger GameFontHighlight size;
       driver rows keep the normal size.
    e. Network: hovering the Help button shows the clearer tooltip
       wording; the Network footer no longer carries the manual sentence;
       the Find tab bottom shows "Portal casting, grouping, and payment
       remain manual."
2-3. Superseded: the beta.6 single-row Favorites and Statistics tables
   were rejected in the beta.6 session as "still boring" and reworked;
   the v2 re-test (section 17 items 1 and 2) was rejected again, and
   the current v3 re-tests live in section 18 items 8 and 9.
4. MUB-57 tab order: the strip reads Find a Portal, My Portals,
   Favorites, Statistics, Network; switching tabs still works and the
   selected tab highlight follows.
6. Regression sweep: no Lua errors on load or tab switching; both gates
   green before install.

### Beta.6 seeds (Horde only, 255-char safe)

Client A is Horde, so every portal code below is a Horde destination.
Each `/run` line stays at or below the 255-character chat cap
(KNOWLEDGE.md); the beta.5 snippets all exceeded it and truncated. Run
the lines in chat, then open the Muber window and switch to each tab
(every tab refreshes on show).

Favorites for the MUB-55 table and the MUB-49 scroll check (25 rows):

    /run for i=1,25 do MuberDB.favorites["seed"..i]={name="Seed Mage "..i,note="test note"} end

Statistics for the MUB-56 coin rows (two lines, Horde cities):

    /run MuberDB.stats={provider={portals=5,gold=12.5,reviewsReceived=3,reviewPoints=11,muberEats=2,perCity={ORG={portals=3,gold=7},TB={portals=2,gold=5.5}}}}
    /run MuberDB.stats.rider={requests=4,accepted=2,gold=6,muberEatsRequested=1,perCity={ORG={requests=2,accepted=1,gold=3},UC={requests=2,accepted=1,gold=3}}}

One accepted, unreviewed ride so the MUB-58 rate row shows its stars:

    /run MuberDB.outgoing={ {mage="Seed Mage 1",whisperAddress="Seed Mage 1",portalCode="ORG",price=2,transport="ADDON",status="Accepted",created=time()} }

One driver listing so the Find tab has a row to select. This serves
section 16 item 1c ("selecting a mage makes it appear") and the checks
that need a driver row visible to A: the MUB-45 favorite toggle, the
MUB-48 yellow-against-gold header check and the MUB-8 provider-row
rendering. It lives in runtime state, not the save: it expires with the
150s listing TTL (re-run the line if the row disappears) and is gone
after a reload or relog, so it needs no cleanup:

    /run Muber.State.listings={zedarcher={name="Zed Archer",zone="Orgrimmar",prices={ORG=2,UC=3,TB=5},seen=time()}}

Cleanup after the round (then relog; Initialize restores the defaults):

    /run MuberDB.favorites={}
    /run MuberDB.outgoing={}
    /run MuberDB.stats={provider={portals=0,gold=0,reviewsReceived=0,reviewPoints=0,muberEats=0,perCity={}},rider={requests=0,accepted=0,gold=0,muberEatsRequested=0,perCity={}}}

## 17. Beta.7 round (MUB-55 v2, MUB-56 v2, MUB-59, MUB-60 proof)

Beta.7 carries the 2026-12-23 playtest follow-ups: the MUB-59 tab-refresh
containment (a widget failure can no longer surface from an unrelated
control; any failure prints a tab-attributed diagnostic), the MUB-55 v2
two-row favorites rows (presence circle, online/offline label, location,
rating, offering indicator), the MUB-56 v2 statistics icons (every stat
row carries its own icon, the city table is faction-specific and always
shows the own-faction cities), and MUB-60 (mage-blue #3FC7EB names in
every list). Section 16 items 2 and 3 (the beta.6 single-row tables) are
superseded by the v2 items below. Client constraints as before: A is a
level 38 Horde Mage with no portal spells learned; B is a trial account
whose sends never reach A. The rating field rides the beacon, but the wire
legs stay blocked, so the rating is seeded locally instead. Everything
below is single-client.

The late 2026-12-23 session ran this checklist. Items 1, 2, 4 and 5
moved to the archive with their outcomes: items 1 and 2 were rejected
and reopen with v3 scope (MUB-55/MUB-56, re-tested in section 18), item
4 confirmed MUB-59 clean, and item 5 failed at login with the transient
Star.tga load error filed as MUB-61. Item 3 stays live until MUB-60
confirms.

3. MUB-60 mage-blue names: the Find row names, the "Request a portal
   from ..." selection label (select the seeded Zed Archer row), the
   "Latest request:" line, the My Portals request row customer name
   (Seed Rider) and the Favorites row names all render in mage blue.
### Beta.7 seeds (Horde only, 255-char safe)

Client A is Horde, so every portal code below is a Horde destination.
Each `/run` line stays at or below the 255-character chat cap
(KNOWLEDGE.md). Run the lines in chat, then open the Muber window and
switch to each tab (every tab refreshes on show). The listing and
presence lines live in runtime state: they expire with their TTLs and
are gone after a reload or relog, so they need no cleanup.

The three favorites for the MUB-55 v2 rows (one with a live listing and
rating, one with presence only, one nothing known):

    /run MuberDB.favorites={abel={name="Abel Stone",note="trusted"},kara={name="Kara Vane",note=""},zed={name="Zed Archer",note="fast rides"}}

Zed's live listing, with the beacon rating field the v2 rows render:

    /run Muber.State.listings={zedarcher={name="Zed Archer",zone="Orgrimmar",prices={ORG=2},seen=time(),rating=4.5}}

Abel's presence entry (online without an offer):

    /run Muber.State.presence={abelstone={name="Abel Stone",zone="Thunder Bluff",seen=time()}}

Statistics for the MUB-56 v2 rows, with a stray Alliance city record in
each column to prove the faction filter (two lines, Horde cities):

    /run MuberDB.stats={provider={portals=5,gold=12.5,reviewsReceived=3,reviewPoints=11,muberEats=2,perCity={ORG={portals=3,gold=7},TB={portals=2,gold=5.5},SW={portals=9,gold=99}}}}
    /run MuberDB.stats.rider={requests=4,accepted=2,gold=6,muberEatsRequested=1,perCity={ORG={requests=2,accepted=1,gold=3},UC={requests=2,accepted=1,gold=3},DN={requests=5,accepted=5,gold=50}}}

One accepted, unreviewed ride so the MUB-59 rate row shows its stars and
the MUB-60 latest-request line has a name to carry:

    /run MuberDB.outgoing={ {mage="Seed Mage 1",whisperAddress="Seed Mage 1",portalCode="ORG",price=2,transport="ADDON",status="Accepted",created=time()} }

One incoming request so the My Portals request row carries the MUB-60
blue customer name:

    /run MuberDB.incoming={ {customer="Seed Rider",portalCode="ORG",price=2,status="New",created=time()} }

Cleanup after the round (then relog; Initialize restores the defaults):

    /run MuberDB.favorites={}
    /run MuberDB.outgoing={}
    /run MuberDB.incoming={}
    /run MuberDB.stats={provider={portals=0,gold=0,reviewsReceived=0,reviewPoints=0,muberEats=0,perCity={}},rider={requests=0,accepted=0,gold=0,muberEatsRequested=0,perCity={}}}

## 18. Beta.8 round (MUB-62, MUB-63, MUB-55 v3, MUB-56 v3, MUB-60 re-check, MUB-61 clean login)

Beta.8 carries the 2026-12-23 beta.7 feedback. MUB-62 is the global table
batch: every table header renders at the golden status font (GameFontNormal,
#ffd100) with a 6px gap between the header divider and the first data row on
every tab, every gold/price amount renders in the shared selection gold, and
the Find-tab white hover highlight lands on the selectable data rows. MUB-63
is the Find status-area batch: a golden "MuberNet Status:" label, the state
value and the Connect/Disconnect toggle moved from the Network tab to sit
right of the indicator, the reworded status, the red offline dot, the
Favorite column header, the vertically-centred row text, the gold prices and
the rate row moved inside the bordered request box. MUB-55 v3 aligns the
favorites two-row block, adds a hairline divider per driver block, the 19px
presence dot and the red offline indicator. MUB-56 v3 un-indents the per-city
text, puts the "Per city:" label on the icon column and centres each row icon
on its label. MUB-60 re-checks the mage-blue names. MUB-61 re-checks a clean
login after the fresh-folder install. Client constraints as before: A is a
level 38 Horde Mage with no portal spells learned; B is a trial whose sends
never reach A. Everything below is single-client; the listing, presence,
stats and request rows are seeded locally.

1. MUB-61 clean login: install the fresh folder copy (delete the old Muber
   folder, then copy beta.8 in, per the playtest skill), log in, and watch
   for the "Couldn't open .../Media/Star.tga" error. A clean login (no
   error, the star still renders on the rate row) closes MUB-61.
2. MUB-62 header band: on every table tab (Find, My Portals, Favorites,
   Statistics) the column headers render in the golden status font
   (GameFontNormal, #ffd100), and a 6px gap sits between each header divider
   and the first data row. On My Portals the whole table (portal rows, the
   free/default line, the Muber Eats rows, the note row and the request
   band) sits lower than beta.7.
3. MUB-62 gold text: the Find mage-cell and request-panel prices (seed
   Zed), the Find food/water offered amounts (seed Zed's food/water), the
   Statistics gold earned/spent and per-city tails (seed stats) and the My
   Portals request-row amount (seed the incoming request) all render
   golden; the green FREE markers, the "g"/"default" suffixes and the
   numeric edit boxes stay plain.
4. MUB-62 hover: the white hover highlight shows on the Find mage listings
   (hover Zed), the My Portals request rows (hover the request) and the
   Favorites rows (hover a favorite); the Statistics rows do not highlight.
5. MUB-63 Find status area: the golden "MuberNet Status:" label, the
   presence circle, the state value ("Connected - N Drivers offering" /
   "Disconnected") and the Connect/Disconnect button right of the value;
   clicking it leaves/rejoins MuberNet and flips the value and the button
   text. The Network tab no longer carries the toggle; its Network Test and
   Help buttons sit at the left margin.
6. MUB-63 Find list: the "Favorite" column header over the toggle column,
   the row name/zone text vertically centred on each row, the prices gold.
7. MUB-63 rate row: with the seeded accepted ride, the "Rate the ride:" row
   and its stars sit inside the bordered request box (the box grew to
   contain them); the "Portal casting, grouping, and payment remain manual."
   sentence sits below the box.
8. MUB-55 v3 favorites: the two-row block aligned (presence circle, name and
   status on top; zone, rating, offering and the note box below), a hairline
   divider between each driver block, the 19px presence circle, and the red
   offline circle for the driver with nothing known (Kara). Wire legs stay
   blocked; the rating seeds locally.
9. MUB-56 v3 stats: the per-city text left-aligned with the city icons (no
   indent), the "Per city:" label on the icon column, and each row icon
   centred vertically on its label.
10. MUB-60 re-check: the mage-blue names render on the seeded rows (the
    Find row, the selection label, the latest-request line, the My Portals
    request customer and the Favorites names).
11. MUB-54/57/49 carry-over: note whether the beta.6 tweaks (MUB-54), the
    tab order (MUB-57) and the favorites overflow (MUB-49) read clean now;
    none were mentioned in the beta.7 session.

### Beta.8 seeds (Horde only, 255-char safe)

Client A is Horde, so every portal code below is a Horde destination. Each
`/run` line stays at or below the 255-character chat cap (KNOWLEDGE.md). Run
the lines in chat, then open the Muber window and switch to each tab. The
listing and presence lines live in runtime state: they expire with their
TTLs and are gone after a reload or relog, so they need no cleanup.

The three favorites for the MUB-55 v3 rows and the MUB-62/60 checks (one
with a live listing and rating, one with presence only, one nothing known):

    /run MuberDB.favorites={abel={name="Abel Stone",note="trusted"},kara={name="Kara Vane",note=""},zed={name="Zed Archer",note="fast rides"}}

Zed's live listing, with the beacon rating field and the offered food/water
the Find food/water gold wrap renders (beta.8 adds food/water to the beta.7
seed):

    /run Muber.State.listings={zedarcher={name="Zed Archer",zone="Orgrimmar",prices={ORG=2},seen=time(),rating=4.5,food=2,water=1}}

Abel's presence entry (online without an offer):

    /run Muber.State.presence={abelstone={name="Abel Stone",zone="Thunder Bluff",seen=time()}}

Statistics for the MUB-56 v3 rows, with a stray Alliance city record in each
column to prove the faction filter (two lines, Horde cities):

    /run MuberDB.stats={provider={portals=5,gold=12.5,reviewsReceived=3,reviewPoints=11,muberEats=2,perCity={ORG={portals=3,gold=7},TB={portals=2,gold=5.5},SW={portals=9,gold=99}}}}
    /run MuberDB.stats.rider={requests=4,accepted=2,gold=6,muberEatsRequested=1,perCity={ORG={requests=2,accepted=1,gold=3},UC={requests=2,accepted=1,gold=3},DN={requests=5,accepted=5,gold=50}}}

One accepted, unreviewed ride so the MUB-63 rate row shows its stars inside
the request box and the MUB-60 latest-request line has a name to carry:

    /run MuberDB.outgoing={ {mage="Seed Mage 1",whisperAddress="Seed Mage 1",portalCode="ORG",price=2,transport="ADDON",status="Accepted",created=time()} }

One incoming request so the My Portals request row carries the MUB-60 blue
customer name and the gold request amount:

    /run MuberDB.incoming={ {customer="Seed Rider",portalCode="ORG",price=2,status="New",created=time()} }

Cleanup after the round (then relog; Initialize restores the defaults):

    /run MuberDB.favorites={}
    /run MuberDB.outgoing={}
    /run MuberDB.incoming={}
    /run MuberDB.stats={provider={portals=0,gold=0,reviewsReceived=0,reviewPoints=0,muberEats=0,perCity={}},rider={requests=0,accepted=0,gold=0,muberEatsRequested=0,perCity={}}}
## 19. Beta.9 round (MUB-64 rating column, MUB-65 Rune of Portals count)

Beta.9 carries the post-beta.8 requests and is UI-only: no wire or schema
change (the 250-byte budget analysis found the worst-case D beacon at
201/250 bytes on Forever, so no packet change was needed). MUB-64 adds a
Rating column to the Find listing rows: each driver's average (star +
one-decimal) already rides beacon field 11 and is stored on every listing, so
the Find rows now render it for every user, not only the favorites they
track. MUB-65 adds the Rune of Portals bag count to the My Portals header:
the count reads live (C_Item.GetItemCount) and the item's own icon
(C_Item.GetItemInfoInstant) draws at the header top-right; a failed read
degrades to 0 with no icon. Client constraints as before: A is a level 38
Horde Mage with no portal spells learned; B is a trial whose sends never
reach A. Everything below is single-client; the listings are seeded locally.

1. MUB-64 rating column: open the Find tab. The rated listing (Zed, seeded
   with rating 4.5) shows a gold star and "4.5" in the Rating column between
   the Portals and Favorite columns; the unrated listing (Kara) shows the
   same star dimmed grey beside a "(no rating)" label - the beta.12 rework
   of the beta.9 design, the old "no star, no score" is rejected. The gold
   "Rating" column header sits above the column.
2. MUB-64 rating column fit: the star and score sit between the last portal
   price and the Favorite toggle with no overlap or clipping, and the row
   still highlights white on hover.
3. MUB-65 rune count: open the My Portals tab. The header top-right shows the
   Rune of Portals icon and the bag count. The count matches the number of
   Rune of Portals in the bags (a character carrying none shows 0), and the
   icon is the item's own rune art, not a placeholder or a blank.
4. MUB-65 rune count fit: the [icon][count] block is right-aligned at the
   header right edge, does not overlap the "Portal service:" state label or
   the column headers below it, and the icon and count center on one vertical
   line.
5. MUB-61 carry-over: this beta.9 install is a fresh folder copy (delete then
   copy, per the playtest skill). Log in and watch for the "Couldn't open
   .../Media/Star.tga" error. A clean login (no error, the star still renders
   on the rate row) closes MUB-61.

### Beta.9 seeds (Horde only, 255-char safe)

Client A is Horde, so every portal code below is a Horde destination. Each
`/run` line stays at or below the 255-character chat cap (KNOWLEDGE.md). Run
the line in chat, then open the Muber window and switch to the Find tab.

The two Find listings for the MUB-64 rating column: one rated (Zed, to prove
the star and average render) and one unrated (Kara, to prove the dimmed grey
star and "(no rating)" label). The listing is runtime state: it expires with its TTL and is
gone after a reload or relog, so it needs no cleanup. The rune count (MUB-65)
reads the character's real bags and cannot be seeded with `/run`; a character
carrying no Rune of Portals shows 0, so a positive count needs the mage to
carry the consumable.

    /run Muber.State.listings={zedarcher={name="Zed Archer",zone="Orgrimmar",prices={ORG=2},seen=time(),rating=4.5},karavane={name="Kara Vane",zone="Thunder Bluff",prices={ORG=3},seen=time()}}

## 20. Beta.10/beta.11 round (MUB-66 wire tightening)

Beta.10 tightens the wire: the realm field is dropped from every packet
build, the zone/note/price caps are right-sized, and the protocol version
bumps to 2. Beta.11 is a text-only correction to beta.10 (two tooltips said
"max 64" while the cap is 48, and stale wire comments were refreshed); the
checklist below applies to beta.11 unchanged. This is a breaking wire change
- a beta.9 or earlier client cannot exchange packets with beta.10 or
beta.11 - and the user waived compatibility for it. The two-client proof (a
beta.10 or beta.11 beacon or hello landing on another beta.11 client, which
would exercise the re-indexed consumers) stays blocked by the usual
constraints: A is a level 38 Horde Mage with no portal spells learned, B is
a trial whose sends never reach A. Everything below is single-client.

1. Version print: open the Muber window or run the version line; it shows
   0.15.0-beta.11.
2. Price ceiling: open My Portals and type 25 into the default price box,
   then click away. The commit is refused with the "from 0 to 9.99" message
   and the box keeps its previous value. A value like 7 or 0.50 still
   commits. The same ceiling applies to a per-portal price box.
3. Price box width: the price boxes are narrow (5 characters); a long number
   cannot be typed past the cap.
4. Note cap: type a note longer than 48 characters into the driver note box.
   The box accepts at most 48 characters (SetMaxLetters) and the stored note
   caps at 48 (SanitizeNote), so an overlong note is trimmed, not rejected.
5. Diagnostic: run /muber test. The local protocol test (the realm-free H
   packet Pack/Unpack round-trip) passes and the diagnostic prints no error.
6. No regression: the Find tab, the My Portals tab and a fresh login all
   render without errors after the wire re-index; the seeded listings still
   show (the re-indexed beacon consumer reads zone/summary/food/water/note/
   rating from the shifted slots).

### Beta.10 seeds

The listing seed from section 19 still applies for item 6 (it proves the
re-indexed listing render). The caps in items 2-4 are typed by hand and need
no seed. The zone truncation (a >48-character zone) cannot be produced on a
live client - real zone names are far shorter - so it is proven offline by
the util_test regression instead.
## 21. 0.16.0-beta.1 round (the beta.14 feedback implementation)

Version under test: 0.16.0-beta.1. Install is a fresh folder copy (delete the
old Muber folder, copy the unzipped one in); a FULL client restart is required
(TOC files changed: UI/NetworkTab.lua left, UI/SettingsTab.lua added).

Closable now (client A alone, out of combat):

1. MUB-68 Settings tab:
   a. The tab strip's last tab reads "Settings" (was Network) and carries
      three checkboxes: "Play a sound whenever there is a new request" (the
      row exists because A is a Mage), "Automatically join MuberNet on
      login" and "Show Minimap Button"; all three start checked.
   b. Uncheck "Show Minimap Button": the minimap button disappears at once;
      re-check it: it returns.
   c. With the sound checkbox checked, run
      `/run Muber.Services.PlayRequestSound()`: the party-invite chime plays.
      (The real trigger - an incoming request - needs a second client; see
      the blocked list.)
   d. Uncheck "Automatically join MuberNet on login", `/reload`: the status
      reads Disconnected (no automatic join). Re-check it, `/reload`: the
      addon auto-joins again. Connect/Disconnect work in either state.
   e. The checkboxes persist across a relog.
2. MUB-45 favorites merge: run the favorites seed below (two records for one
   driver, one keyed by the raw display name), then `/reload` and open the
   Favorites tab: exactly ONE Zed row, note "fast rides", and its remove
   icon removes it. (The merge runs on Initialize, hence the /reload.)
3. MUB-8/36/62/63/64 Find tab: run the two listing seeds below, then open
   Find a Portal:
   a. A gold "Filter" label sits left of the All button, centered on the
      button row (MUB-8).
   b. The "MuberNet Status:" label and the state value auto-size to their
      text; the gaps read tight, no dead space (MUB-63).
   c. A Note column sits between Portals and Rating: Zed reads "fast
      rides", Abel's long note truncates with "..." (MUB-36). The note line
      above the request box is gone.
   d. Ratings: Zed shows the gold star and 4.5; Abel (no rating) shows the
      dimmed grey star beside "(no rating)" (MUB-64 carry-over).
   e. No body text anywhere renders smaller than a table header (MUB-62).
4. MUB-9/65 My Portals: run the incoming-request seed, then open My Portals:
   a. The tab label carries a gold "(1)" (was a red corner badge); the
      request row's label auto-sizes and Accept/Decline sit right beside the
      text (MUB-9).
   b. Accepting the seeded request prints "Accepted Seed Rider and invited
      them; casting remains manual." with no Lua error (the whisper and the
      invite to a non-existent player cannot deliver; see the blocked list).
   c. The header top-right reads [icon] "Rune of Portals" + the bag count;
      the count reads white, or the dusty-rose red at 0 (MUB-65). A at
      level 38 likely carries no rune, so the red zero is the expected read.
5. MUB-35/47 rating gate: run the pending-ride seed, then open Find: the
   rate row shows NO stars while the ride pends. Then run the flip seed:
   the five stars appear; hovering colors stars 1..N (MUB-47 carry-over).

Optional (MUB-49): the 25-favorites seed below fills the Favorites tab past
one viewport; the list scrolls and nothing overflows the window.

Blocked (not homework): MUB-1/4/23/25/26/32/33/34 wire legs and MUB-66's
two-client session need a non-trial second client (B's sends never reach A);
MUB-69's invite delivery and the MUB-68 sound's real trigger need a real
incoming request; MUB-35's review send needs a real completed ride (A has no
portal spell).

### 0.16.0-beta.1 seeds (Horde only, 255-char safe)

Zed's listing (short note, rating 4.5) and Abel's (76-char note to prove the
Note column truncation, no rating):

    /run Muber.State.listings={zedarcher={name="Zed Archer",zone="Orgrimmar",prices={ORG=2},seen=time(),rating=4.5,note="fast rides"}}
    /run Muber.State.listings.abelstone={name="Abel Stone",zone="Thunder Bluff",prices={ORG=5},seen=time(),note="Waits by the fire mast, whisper first and always happy to help new travelers"}

The MUB-45 favorites seed: one driver, two records (raw-name key with an
empty note, NameKey with "fast rides"); after /reload the merge must leave
one row keeping "fast rides":

    /run MuberDB.favorites={["Zed Archer"]={name="Zed Archer",note=""},zedarcher={name="Zed Archer",note="fast rides"}}

One incoming request (the MUB-9 gold counter and the request row):

    /run MuberDB.incoming={ {customer="Seed Rider",portalCode="ORG",price=2,status="New",created=time()} }

One PENDING outgoing ride (the MUB-35 gate: no stars), then the flip:

    /run MuberDB.outgoing={ {mage="Seed Mage 1",whisperAddress="Seed Mage 1",portalCode="ORG",price=2,transport="ADDON",status="Pending",created=time()} }
    /run MuberDB.outgoing[1].status="Accepted"

Optional 25-row favorites seed (MUB-49):

    /run for i=1,25 do MuberDB.favorites["seed"..i]={name="Seed Mage "..i,note="test note"} end

Cleanup after the round (then relog; Initialize restores the defaults):

    /run MuberDB.favorites={}
    /run MuberDB.outgoing={}
    /run MuberDB.incoming={}
    /run Muber.State.listings={}
