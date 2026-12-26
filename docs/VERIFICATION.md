# Muber In-Game Verification Checklist

Manual verification steps for MUBER on **WoW Forever** (Interface 16001, Classic
content on the modern Midnight-engine client). Run through this after any change
to networking, protocol, or UI code.

When a ticket closes, its proof rows are deleted (git history retains them)
and its durable facts move to `docs/specs/KNOWLEDGE.md` (per the
`muber-issues` skill §3), so the live checklist holds only items still
awaiting a session. The dated results table at the bottom records each
session's outcome.

Closed proof sections are removed as their tickets close; section
numbers are stable and may gap. The results table below still
references original section numbers for past sessions.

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
version warning, the MUB-24 decimal prices) are recorded in the results
table below.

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

Walk the features on the current published beta (install its zip and
restart the client once). Client constraints as before: A is a level 38 Mage
with no portal spells learned (portals become learnable at 40, so the
provider legs that need a learned portal stay blocked); B is a trial account whose sends never reach A, so every
rider-side confirmation needs A and B to see each other's traffic, which the
trial restriction blocks. Everything below that says "B confirms" is expected
to be blocked; the single-client legs (all of MUB-33, the MUB-36 editor and
cap) still run fully on A.

The 2026-12-23 beta.1 session confirmed MUB-35 (the review rating gate);
the item numbers below keep their originals with the gap.

2. MUB-36 note line (needs two visible clients): with B seeing A's listing,
   B opens the Find tab, selects A's row, and the note line under the list
   reads "Note: <the note>". Deselect (or select a driver without a note):
   the line hides. With A offline or the listing expired, the line is gone.
   (Blocked on the wire leg - the B-to-A beacon needs a sending client. The
   rendering leg is seed-testable on A alone: a seeded listing carrying a
   note shows it in the Note column.)
6. MUB-32 payment confirmation (needs a real ride payment): when a driver's
   gold arrives (a money delta matched to a booking), the rider auto-whispers
   a thank-you. Unmatched money deltas stay silent. Blocked this session
   (no ride completes without B).
7. Regression sweep: Find tab list still scrolls (the viewport shrank to
   make room for the note line); the empty state stays centered; no new Lua
   errors on load, scan, or tab switches.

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
| 2026-12-23 | WoW Forever (Interface 16001), Muber 0.16.0-beta.1. Client A: level 38 Horde Mage, no portal spells learned. Client B: trial account. | Feedback round; 8 tickets confirmed | The beta.1 session confirmed and closed eight tickets: MUB-35 (rating gate), MUB-45 (favorites merge), MUB-47 (star hover), MUB-49 (favorites overflow), MUB-62 (font raise), MUB-64 (grey star), MUB-65 (rune count) and MUB-69 (auto-invite on accept). Beta.2 feedback rescoped five: MUB-8 (the Filter label and the city buttons left-align with the table headers), MUB-9 (the request-row text and the Accept/Decline buttons centre on the 22px line), MUB-36 (the note column never truncates; the name, rating and portal columns tighten against it), MUB-63 (the Connect/Disconnect button keeps its connected-state position when the status reads "Disconnected") and MUB-68 (the chime becomes a dropdown of curated sounds with a Play audition button); MUB-70 was filed (a "Remove" column header over the Favorites remove icon). The Rune of Portals colon tweak was waived ticket-filing per the user. All ten items shipped as 0.16.0-beta.2. The seed-refresh question was answered: the seed commands write Muber.State/MuberDB directly and bypass the mutators, so they are seed-only and the new seeds carry a trailing Muber.UI:Refresh() (KNOWLEDGE.md). Client constraints unchanged. |
| 2026-12-23 | WoW Forever (Interface 16001), Muber 0.16.0-beta.2. Client A: level 38 Horde Mage, no portal spells learned. Client B: trial account. | Feedback round; 4 tickets confirmed | The beta.2 session confirmed and closed four tickets: MUB-8 (section 22 item 1, the filter row left-aligns with the table headers), MUB-63 (item 2, the Connect/Disconnect toggle keeps its connected-state position), MUB-9 (item 4, the request row centres and the Accept/Decline buttons sit inside the hover highlight) and MUB-70 (item 5, the gold Remove header); the waived Rune-colon tweak (item 7) was confirmed done with no ticket. Two items stayed open: MUB-36 (item 3) failed - the 12-char name cap was an ungrounded assumption; Forever's character creation caps each name field at 12 letters (letters="12" in the client's own CharacterCreate XML), so display names reach 25 chars and the name column truncates them (the user's own 14-char name was cut); the column widens to the 25-char cap in 0.16.0-beta.3. MUB-68 (item 6) confirmed the picker behaviourally, but the 29-kit list did not fit the era/theme criteria; the list was reworked to 19 curated classic-era notification kits (the user approved the final list) and ships in 0.16.0-beta.3. The user also closed the older backlog on review: MUB-48 (6a/6b/6d confirmed on beta.1; 6c closed without a recorded run), MUB-54, MUB-55, MUB-56, MUB-57, MUB-60 and MUB-66 (its two-client wire proof stays blocked by the client constraints). Sections 14, 16, 17, 18, 20 and 22 archived; the MUB-36 and MUB-68 re-tests are in section 23. Client constraints unchanged. |
| 2026-12-24 | WoW Forever (Interface 16001), Muber 0.16.0-beta.3. Client A: level 38 Horde Mage, no portal spells learned. Client B: trial account. | Feedback round; MUB-68 confirmed | The beta.3 session confirmed and closed MUB-68 (section 23 item 2, the 19-kit picker); the regression sweep (item 3) is clean. The MUB-36 re-test (item 1) failed and the ticket stays open: the 25-char max name renders in full but wraps to two lines - the 200px column assumed ~8px per char and real uppercase glyphs are wider. The session surfaced six more findings, filed as MUB-72 (Find and Favorites data cells do not left-align with their headers - the rows sit in the scroll child 12px right of the tab-frame headers and the Favorites name block is 37px off), MUB-73 (the Find portal cell pitch leaves too much space between portals), MUB-74 (UI:Refresh() repaints only the active tab, so a seed's trailing refresh looks dead until a tab switch or window reopen), MUB-75 (the My Portals "g" suffix labels render white instead of gold), MUB-76 (the driver-note and Favorites note fields run ~1100px/940px wide against the 48-char cap; the Favorites Remove column shifts left with the shortened field) and MUB-77 (the My Portals icon sizes are inconsistent - portals 32px, coin 14px, the rest 18px - plus 6px spacing wanted around the Requests divider). The "select a driver box stays empty after seeding the max-name listing" observation was investigated and is seed-side, not an addon bug: the seed keyed the listing under "maxname" while the selection resolves by NameKey(display name); production keys every listing by its canonical key, so the mismatch only occurs with a hand-keyed seed. The playtest skill now requires a full seed set on request (Horde only, several mages incl. one offering everything, favourites in varied states, stats data, reset instructions) and every seeded listing keys by NameKey. All items ship in 0.16.0-beta.5; section 23 is archived with the round. Client constraints unchanged. |
| 2026-12-24 | WoW Forever (Interface 16001), Muber 0.16.0-beta.5. Client A: level 38 Horde Mage, no portal spells learned. Client B: trial account. | Feedback round; MUB-72..77 confirmed | The beta.5 session confirmed MUB-72 through MUB-77 (section 25 items 2-7, "technically confirmed") and closed them. The MUB-36 name-column re-test (item 1) got no verdict - treated as not re-run, the ticket stays open and the re-test carries to the beta.6 round (section 26). The MUB-71 pause proof (item 8) was not run - it carries to the beta.6 round (section 26 re-runs section 24's items). The session surfaced a UI review batch, filed as MUB-78 (Find portal cells still too wide - pitch 68 to 62), MUB-79 (city-name tooltip on Find portal-icon hover), MUB-80 (click the mage name to whisper, Find and Favorites), MUB-81 (golden "Select Portal and optional Services:" row in the request box), MUB-82 (Favorites name column cut off - widen to Find width), MUB-83 (Favorites status-block redesign: drop the online/offline text, a Rating/Status header, explicit "Not Offering"), MUB-84 (Find filter buttons need city labels ORG/UC/TB) and MUB-85 (My Portals icon sizes, left-alignment and label-spacing harmonized). All ship in 0.16.0-beta.6; section 25 is archived with the round. Client constraints unchanged. |
| 2026-12-24 | WoW Forever (Interface 16001), Muber 0.16.0-beta.6. Client A: level 38 Horde Mage, no portal spells learned. Client B: trial account. | Feedback round; MUB-78..85 confirmed | The beta.6 session confirmed and closed MUB-78 through MUB-85 (section 26 items 1-8): the tightened Find pitch, the city tooltip on portal-icon hover, the whisper-by-name click, the golden request label, the Favorites name width, the Favorites status block, the filter city labels and the 28px My Portals harmonization. Three confirmed items carried a follow-up the session requested, filed as new tickets: MUB-81 -> MUB-86 (the golden label should show only while a mage is selected), MUB-83 -> MUB-87 (the offline Favorites rows should read "Unknown" for zone and rating, the name header should read "Mage/Zone", and an online unrated driver should show the Find greyed star beside "(no rating)"), MUB-85 -> MUB-88 (the user preferred all icons at 24px with tighter spacing over the 28px harmonization). The MUB-36 name-column re-test confirmed - the 25-char name renders in full on one line - the ticket stays open on the B-to-A wire leg (it needs a sending client), like MUB-34. The MUB-71 pause proof was not run a second time; it carries to the beta.7 round (section 27 re-runs section 24's items, the third attempt). Two new findings filed: MUB-89 (the request box should render a zero Food/Water price as the green FREE, not a white "free") and MUB-90 (the rune count should tier by colour: red at 0, gold at 1-3, white at 4+). The session also seeded a second max-name listing ("AAAAAAAAAAAA CCCCCCCCCCCC", rating 4) beside the standard set; the beta.7 seed set keeps it. The regression sweep is clean. All items ship in 0.16.0-beta.7; section 26 is archived with the round. Client constraints unchanged. |

| 2026-12-25 | WoW Forever (Interface 16001), Muber 0.17.0-beta.11. Client A (Tinks-Ashbourne): level 38 Horde Mage, no portal spells learned. Client B: trial account. | Partial pass | Confirmed and closed: MUB-118, 120, 121, 122, 123 (backfill), 124 (gating), 119 (search/labels/layout), 86, 87, 88, 89, 90, 106 (search/price filter; two-line cards and keyboard reverted), 107, 108, 109, 96, 23, plus the MUB-36/39 single-client legs and the regression sweep. Not tested: MUB-71 (instance pause) and MUB-104 (combat proof). Feedback fixed in 0.18.0-beta.1: Classic row fills, stale selection when a listing vanishes, search-as-you-type, packed request box with portal-code labels, and pending-request seeding moved to runtime lines because Database.Initialize expires New/Pending records on login. Client constraints unchanged. |

| 2026-12-25 | WoW Forever (Interface 16001), Muber 0.18.0-beta.1. Client A (Tinks-Ashbourne): level 38 Horde Mage, no portal spells learned. Client B: trial account. | Partial pass | Confirmed and closed: MUB-123 (Classic row backfill), MUB-119 (search-as-you-type), MUB-124 (Request again gating), the request-box code labels and packed Muber Eats row, the My Portals Requests (2) seed, and the regression sweep. The seed line 7 in the chat writeup carried an extra closing brace (the skill file was correct); fixed by copying lines verbatim. Not tested: MUB-71 (instance pause) and MUB-104 (combat proof). Feedback filed as MUB-125: redesign the request box as a checkbox list. Client constraints unchanged. |

| 2026-12-26 | WoW Forever (Interface 16001), Muber 0.18.0-beta.3. Client A (Tinks-Ashbourne): level 38 Horde Mage, no portal spells learned. Client B: trial account. | Partial pass | MUB-125: confirmed the eats column next to the portals, the no-offer note, filter preselect in both click orders, latest/rate spacing, and the right-click Whisper menu. Outstanding: the Request Portal button must stay hidden with no mage selected (beta.3 regression). MUB-126: confirmed the five packed cells, packing and hover tooltips. Outstanding: the rating text clips against the favorite toggle and the Favorite header clips at the window edge; the note column reads too wide for a 48-char note. MUB-127: negative, the rune motif is not visible at all in any theme. Favorites "No rating" placeholder confirmed. Feedback round shipped unreleased: MUB-125 button-hidden fix, MUB-126 column reclamation, MUB-127 ARTWORK-layer rune at 0.30 alpha, MUB-128 My Portals FREE suffix and row alignment, MUB-129 Favorites filter row, MUB-130 seed-line lint in tools/check.lua. Client constraints unchanged. |
| 2026-12-26 | WoW Forever (Interface 16001), Muber 0.18.0-beta.4. Client A (Tinks-Ashbourne): level 38 Horde Mage, no portal spells learned. Client B: trial account. | Partial pass | Confirmed and closed: MUB-125 (Request Portal hidden with no selection), MUB-128 (My Portals FREE suffix and row alignment), MUB-129 (Favorites filter row), MUB-131 (header dungeon icon). MUB-126: confirmed the clipping fix; feedback: Zone column needs a 32-char width ("Stranglethorn Vale" barely fits), note column can tighten. MUB-127: star now shows, user dislikes it; removed (build and theme tokens kept), issue closed. MUB-130: negative, line 7 pasted with an extra closing brace again; seed lines now generated by tools/seedlines.lua with byte-equality and sandbox-execution lint. Feedback round shipped unreleased: MUB-126 zone/note re-balance, MUB-127 rune hidden, MUB-132 request-row FREE and eats prices, MUB-133 eats default price and free switch. Client constraints unchanged. |
| 2026-12-26 | WoW Forever (Interface 16001), Muber 0.18.0-beta.5. Client A (Tinks-Ashbourne): level 38 Horde Mage, no portal spells learned. Client B: trial account. | Partial pass | MUB-132: confirmed the FREE/eats-price rendering, with additions requested: row total, fixed-position buttons, total in automatic whispers. MUB-133: negative, FREE text overlapped the free checkbox on both default lines and the eats default line sat too low. MUB-126: no explicit confirmation recorded. Feedback round shipped unreleased: MUB-132 totals and fixed buttons, whisper totals, MUB-133 check and line spacing. Client constraints unchanged. |

| 2026-12-26 | WoW Forever (Interface 16001), Muber 0.18.0-beta.7 (local seed build). Client A (Tinks-Ashbourne): level 38 Horde Mage, no portal spells learned. Client B: trial account. | Partial pass | MUB-130 seed builds confirmed (auto-seed on login, /muber seed re-applies); MUB-33 stats, MUB-34/39 single-client legs, and the section 12 sweep confirmed; all four tickets closed. MUB-132 confirmed with buttons still too far right (moved to the worst-case row width); MUB-133 feedback on the eats Default Price overlap (box and free check moved right); MUB-126 feedback on the zone width and cell gap (tightened). The Find scroll check could not run on 5 seeded listings, so the seed set grew to 14. MUB-71 and MUB-104 not tested. Blocked: whisper totals, MUB-25/26/32, MUB-1, MUB-4, MUB-36 wire leg, provider legs (B trial, A has no portal spells). |

| 2026-12-26 | WoW Forever (Interface 16001), Muber 0.18.0-beta.8 (local seed build). Client A (Tinks-Ashbourne): level 38 Horde Mage, no portal spells learned. Client B: trial account. | Partial pass | MUB-126 and Favorites confirmed. MUB-132 confirmed with a large empty space left of the buttons on short rows (worst-case seed row added to judge the fixed x); MUB-133 confirmed with food/water boxes to align on the default box x. MUB-71 and MUB-104 not tested. Blocked: whisper totals, MUB-25/26/32, MUB-1, MUB-4, MUB-36 wire leg, provider legs (B trial, A has no portal spells). |

| 2026-12-26 | WoW Forever (Interface 16001), Muber 0.18.0-beta.9 (local seed build). Client A (Tinks-Ashbourne): level 38 Horde Mage, no portal spells learned. Client B: trial account. | Partial pass | MUB-132 worst-case row confirmed at the fixed x, but the owner wants the label-following buttons back (restored); MUB-133 food/water alignment confirmed; the free-eats switch behaviour confirmed as intended (default only). Diagnostics installed-version label confirmed. MUB-71 and MUB-104 not tested. Blocked: whisper totals, MUB-25/26/32, MUB-1, MUB-4, MUB-36 wire leg, provider legs (B trial, A has no portal spells). |

| 2026-12-26 | WoW Forever (Interface 16001), Muber 0.18.0-beta.10 (local seed build). Client A (Tinks-Ashbourne): level 38 Horde Mage, no portal spells learned. Client B: trial account. | Partial pass | MUB-132 confirmed (Accept/Decline follow the row text again, no clipping on short or worst-case rows); MUB-133 confirmed (free Muber Eats flips the request rows to FREE, Find shows free/mixed eats). Both tickets closed. MUB-71 and MUB-104 not tested. Blocked: whisper totals, MUB-25/26/32, MUB-1, MUB-4, MUB-36 wire leg, provider legs (B trial, A has no portal spells). |

## 24. 0.16.0-beta.4 round (MUB-71 instance pause)

Version under test: 0.16.0-beta.4 (the beta.5 round re-runs these items on
beta.5, which carries the beta.4 code unchanged). Install is a fresh folder
copy (delete the old Muber folder, copy the unzipped one in) and then a FULL
client restart. Client constraints as before: A is a level 38 Horde Mage with
no portal spells learned; B is a trial whose sends never reach A. The MUB-71
items need no portal spells and no second client, so they are the closable
leg. The MUB-36 re-test left this section for the beta.5 round, which
re-tests it with the widened name column and the corrected full seed set.

1. MUB-71 pause engages inside an instance. Before entering, open Find a
   Portal and note the status line (the normal Connected/Disconnected
   reading) and the `sent=` number in `/muber debug`. Enter any dungeon or
   battleground available at your level (every kind - party dungeon, raid,
   battleground - shows the same line). Inside, the status line flips to
   the yellow away dot plus "Paused - Disabled in Instances" in yellow,
   with no chat print on entry (by design), and the Connect/Disconnect
   toggle still reads "Disconnect" because the client stays joined.
2. MUB-71 silence while paused. Stay inside past the 60s heartbeat and the
   discovery round (a couple of minutes is enough). No Muber whispers or
   channel messages appear in chat while inside. Run `/muber debug` again:
   the `sent=` number (and both the channel and whisper sub-counters) is
   unchanged from the pre-entry value.
3. MUB-71 resume on leaving. Leave the instance. The status line returns
   to the normal reading and traffic resumes: a fresh `/muber debug` shows
   `sent=` climbing again (heartbeat/discovery), and the listing re-appears
   to peers once one is broadcast (the re-list leg needs a learned portal
   or a seeded listing, so on client A alone verify the status flip and
   the counter restart only).
4. MUB-71 manual disconnect wins over auto-resume. `/muber disconnect`,
   enter an instance (the status line shows Paused even while manually
   disconnected), then leave: the status returns to "Disconnected", not
   "Connected" - the pause never overrides the manual disconnect.
5. Regression sweep: no Lua errors on load or tab switching; all five tabs
   render; the Find status row and toggle behave as in the beta.2/3 rounds.

## 27. MUB-71 instance pause (re-run of section 24)

Version under test: 0.18.0-beta.1. The beta.7 batch items in this
section were confirmed in the 2026-12-25 beta.11 session and their
rows removed; only the instance pause remains, and it was not run
in that session. Re-run section 24 items 1-5 as written.

## 28. 0.17.0-beta.1 combat lockdown proof (MUB-104, pending in-game)

The offline harness cannot prove these; each needs a live `taintLog` pass
on Client A (Horde Mage) before the W-01..W-13 lockdown fixes count as
closed. Enable `/console taintLog 1` first, then:

- [ ] In combat, join MuberNet (`/muber on` or leave/rejoin the channel):
      no `ADDON_ACTION_BLOCKED` and no Lua errors.
- [ ] In combat, leave MuberNet: no errors; the channel slot swap
      defers and completes after combat.
- [ ] In combat, open the main window with `/muber`: it opens after
      combat (or without protected-frame errors), never mid-combat.
- [ ] In combat, hover tabs, request rows and minimap button (tooltip
      `SetOwner`): no `ADDON_ACTION_BLOCKED` spam.
- [ ] In combat, accept a booking: the invite defers to
      `PLAYER_REGEN_ENABLED` and the print reports the deferral.
- [ ] After combat, `taintLog` shows no Muber-tainted protected call and
      the client is still on MuberNet without relogging.

## 29. 0.19.0-beta.1 Settings axes (MUB-134 Phase 1)

Single client A, out of combat. Phase 1 adds the three Settings
dropdowns only: Appearance and Layout picks rebuild the window with
the current Default skin (Modern, Sidebar, Cards and Split land in
later phases), and the Theme dropdown now offers Dark (the renamed
Classic) and Light.

- [ ] `/muber`, Settings tab: Appearance, Theme and Layout rows show
      Default, Dark, Standard.
- [ ] Pick Theme Dark / Light / Midnight / Warm Tavern / High
      Contrast: the window tints change and the pick survives
      `/reload`.
- [ ] Pick Appearance Modern, then Layout Cards: both rebuild and
      return to Settings, but the window still looks Default (the
      skin and layouts are later phases). Pick Default / Standard
      back.
- [ ] Pick each axis, then fully restart the client: the picks
      persist.


## 30. 0.19.0-beta.2 Modern appearance, Standard layout (MUB-134 Phase 2)

Single client A, out of combat. Seed build installed; listings and
presence stay runtime-only, so use `/muber seed` after login (seeded
listings expire after about 150 seconds). The Layout dropdown still
rebuilds with the Standard arrangement: only Standard exists until
Phases 3-5.

- [ ] `/muber`, Settings tab: pick Appearance Modern, then Layout
      Standard: the window rebuilds flat: header bar, status pill at
      the top right, flat x close, Accent tab underline, no rune or
      Warcraft frame art.
- [ ] Find tab: status row with Connect/Disconnect stays above two
      filter rows (search, chips and Scan on row 1; Price, zone-only,
      favorites-first and Rating on row 2), headers uppercase Accent,
      36px rows, request card below with a filled Accent Request
      Portal button. The shell pill mirrors Connected/Disconnected.
- [ ] Favorites, My Portals, Statistics, Settings tabs: raised cards,
      48px Favorites rows with flat Remove buttons, My Portals offer
      cards, Statistics two cards plus a ride-history card, Settings
      four stacked cards with an Accent-bordered Appearance card.
      Nothing overlaps or clips.
- [ ] Theme Dark vs Light in Modern: Dark is near-black surfaces,
      Light is near-white; in Default, Dark reads distinctly darker
      than Light (frame art and fills), not two shades of one art.
- [ ] Pick Appearance Default back: the Warcraft shell returns with
      its rune, gold headers and template buttons.

## 31. 0.19.0-beta.5 Modern alignment and Classic restore (MUB-134 Phase 2 fix round)

Single client A, out of combat. Seed build installed; use `/muber seed`
after login. Beta.4 loaded without Lua errors, but Modern alignment,
spacing and button text were reported broken, and Light was replaced
by the restored Classic palette.

- [ ] `/muber`, Settings: Appearance Modern, Layout Standard, Theme
      Dark: every button shows its label (Scan, Request Portal,
      Connect/Disconnect, Request again, Accept/Decline, Remove).
      Tab labels and the status pill read clearly on the surface.
- [ ] Find tab: the driver line and Request Portal button sit inside
      the request card, on its first inner row; row 2 (Price, zone-only,
      favorites-first, Rating) sits on one line with no label floating
      above its dropdown. Headers, rows and the request card keep the
      6px divider gap and no control overlaps or clips.
- [ ] My Portals: the free-portals check aligns with the default-price
      row; rune count and name read clearly. Statistics: the
      ride-history header, divider and first line sit inside the
      ride-history card. Settings: four cards, headers inside their
      cards.
- [ ] Theme Classic (the former Light, now restored): Appearance
      Default, Layout Standard reads exactly like the pre-MUB-134
      Classic window (full-brightness frame art, gold headers, panel
      fills at their original alphas). In Modern, Classic reads as a
      neutral mid-grey, lighter than Dark.
- [ ] Appearance Default back with Theme Dark: the darkened Dark
      palette returns, distinctly darker than Classic.

## 32. 0.19.0-beta.6 Layouts: Sidebar, Cards, Split (MUB-134 Phases 3-5)

Single client A, out of combat. Seed build installed; use `/muber seed`
after login. All three layouts work with Default and Modern appearance;
feature parity: same controls and flows in every combination, only
positions and styling change.

- [ ] Settings Layout Sidebar: tabs stack down a left rail with the
      icon over the label, the active tab marked by the left strip and
      accent text, and the connection status pinned at the rail bottom.
      Content starts right of the rail; Find still shows Mage, Zone,
      Portals, Note, Rating and Favorite columns. Try Sidebar with
      Modern too: rail rows stay 48px and the status pill remains.
- [ ] Settings Layout Cards: Find shows a two-column card grid
      (name, zone, note, portal chips with prices, rating, favorite
      toggle) above the fixed request card; scrolling shows more
      cards. Favorites shows cards with presence dot, zone, rating,
      offering status, editable note, Whisper and Remove. My Portals
      request rows are 48px cards; offer rows and the form stay
      reachable with several pending requests.
- [ ] Settings Layout Split: Find shows a 444px master list (name
      over zone and best price) and a detail pane at x 460; clicking a
      master row updates the detail and its request controls at once.
      Favorites shows a master list and a detail pane with presence,
      rating, editable note, Whisper and Remove; with no click the
      first favorite shows. Try Split with Modern: destination chips
      sit above the master list and row 2 stays full width.
