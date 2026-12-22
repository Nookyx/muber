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

Recommended setup:

- **Client A**: a Mage (or any character) with Muber loaded.
- **Client B**: a second character/account, ideally also a Mage, in the same
  party/raid or nearby so channel/whisper delivery is realistic.
- **Client C** (optional): a non-Mage alt for negative tests.
- Keep the chat filter showing addon messages if the client has one, and watch
  for red error text (`/console scriptErrors 1`).

---

## 1. Load and basic wiring

- [x] Enable Muber in the addon list on the Forever client. The addon must load
      with **no "out of date" warning** (Interface 16001 matches) and no
      dependency errors.
- [x] `/console scriptErrors 1`, then `/reload`. No Lua errors on load.
- [x] `/muber help` prints the command list (open window, on/off, disconnect,
      test, scan, status, peers, price, free/paid, dest, accept/decline).
- [x] `/muber` opens the main window on the **Find a Portal** tab, the tab
      strip switches tabs (gold selected bar follows), tab clicks are blocked
      in combat, and reopening returns to Find. (Confirmed 2026-12-19 on
      0.12.0-beta.1 for the window opening; the tabbed-window steps were
      confirmed and MUB-7 closed 2026-12-21 on 0.13.0-beta.4, so the separate
      unchecked rows were removed as obsolete.)
- [x] `/muber status` reports network state and does not report join failures.
- [x] `/muber scan` completes and reports MuberNet/whisper contact refresh.
      (2026-12-19: confirms MUB-10 - no /who, no whisper burst; a fresh client
      with 0 contacts prints the whisper-discovery branch, the correct one.)
- [x] `/muber test` (single-client self-test) completes without errors.

The load, help, status, scan and test steps were confirmed 2026-12-19 on
0.12.0-beta.1 (results table below). The tabbed-window steps were confirmed
and MUB-7 closed 2026-12-21 on 0.13.0-beta.4.

## 2. Join, presence, and identity

- [ ] After load, `/muber status` shows the addon is on the MuberNet channel.
- [ ] `/muber peers` lists self only (no bogus entries).
- [ ] With client B also loaded, within one heartbeat each client sees the other
      listed as a **direct client** (whisper-verified), not just a suggestion.
- [ ] A third client joining later appears for existing clients without a
      `/reload` on either side.
- [ ] `/muber disconnect` removes the client from the network (others drop it
      from peers after the presence timeout); `/muber on` rejoins cleanly.

## 3. Offer/price lifecycle (single client, My Portals tab)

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

- [ ] Enter combat (or a BG/arena) as a client that is connected. No Lua errors
      from Muber during combat.
- [ ] While in combat, `/muber status` and `/muber peers` still work and report
      the connection as alive.
- [ ] A portal **request** while the requester is in combat is deferred or
      cleanly refused (no protected-frame error spam); verify the exact
      behavior matches Transport.lua's lockdown handling.
- [ ] After combat ends, the client is still on MuberNet without relogging.

## 8. Persistence and recovery

- [ ] Set a price and destination, then `/reload`: values persist (MuberDB
      saved variables).
- [ ] Disable and re-enable the addon (or `/reload`): rejoining happens
      automatically; peers reappear on other clients.
- [ ] Simulate a channel drop: `/muber disconnect` then `/muber on` - join
      succeeds, prefix re-registers, status clean.

## 9. WoW Forever client compatibility

- [ ] All of the above runs on the **WoW Forever** client (Interface 16001),
      not just a retail/era test client.
- [ ] Portal destinations resolve to Classic-era cities on Forever (no missing
      spell/tooltip errors for Classic portal spells).
- [ ] `C_UnitAuras`-style modern API availability: any aura-dependent code path
      (currently none in Muber core) must be availability-checked before use if
      added later - re-verify this checklist item if aura logic is introduced.

## 10. Icon checks

Use these to confirm a texture file or atlas exists on Forever before Muber
uses it. Type each line into chat exactly as shown (`/run` and `/dump` need
the doubled backslashes). Replace the path or atlas name to test others.
Record every result in `docs/specs/KNOWLEDGE.md`.

- [x] File exists: `/dump GetFileIDFromPath("Interface\\Icons\\INV_Misc_Map_01")`
      prints a number when the file exists and nothing (`nil`) when it does
      not. This is the reliable check; the visual check below is for seeing
      what the icon looks like.
- [x] Atlas exists: `/dump C_Texture.GetAtlasInfo("portalblue")` prints a
      table (width, height, file) when the atlas exists and `nil` when not.
- [x] See one icon large on screen (out of combat):
      `/run local f=MuberIconProbe or CreateFrame("Frame","MuberIconProbe",UIParent) f:SetSize(64,64) f:SetPoint("CENTER") f.t=f.t or f:CreateTexture() f.t:SetAllPoints() f.t:SetTexture("Interface\\Icons\\INV_Misc_Map_01") f:Show()`
      For an atlas, replace `SetTexture("...")` with `SetAtlas("portalblue")`.
      Hide it again with `/run MuberIconProbe:Hide()`; it is gone after
      `/reload`. (The two inline-print probe rows were removed 2026-12-21 as
      obsolete: on 2026-12-19 the chat echoed the command text instead of
      rendering the escape sequences, so they are unreliable on Forever; the
      large-frame probe above is the method. The MUB-14 spec that carried the
      full candidate probe set was deleted when MUB-14 closed.)

Icons to check for MUB-7 (tabbed window):

- [x] `Interface\Icons\INV_Misc_Map_01` (Find a Portal tab) - renders
      (2026-12-19).
- [x] `Interface\Icons\INV_Misc_Gear_01` (Network tab) - renders
      (2026-12-19).
- [x] `Interface\Icons\inv_12_mage_portal` (the former
      `Constants.MinimapButtonIcon`): settled 2026-12-19 - the file is in the
      Forever index (FileDataID 7294992) but the client renders nothing for
      it, which is the MUB-11 bug. The constant no longer points at it;
      LibDBIcon users now get `spell_arcane_portalstormwind`. (The LibDBIcon
      path and the orphaned constant itself were removed later, in
      0.13.0-beta.4, MUB-16.) See `KNOWLEDGE.md`.
- [x] MUB-14 (beta.7): the addon-list icon is the `dungeon` minimap atlas
      (objecticonsatlas.blp sheet 1121272). (2026-12-21 beta.8 playtest:
      confirmed rendering after a full client restart; ticket closed, its
      spec deleted.)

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
      price. On the provider side the per-city last-price memory (MUB-12)
      still updates from the mage's own price edits only.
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
      rows are clear too).
   b. Type a note, press Enter or click away: the print says "Driver note
      saved."; the box keeps the text. Press Escape after editing: the box
      restores the last saved text.
   c. Type more than 64 characters: the box refuses the excess
      (`SetMaxLetters`); paste a long string and confirm it is capped.
   d. Clear the box and commit: the print says "Driver note cleared." and
      `/muber status` shows no note.
2. MUB-36 note line (needs two visible clients): with B seeing A's listing,
   B opens the Find tab, selects A's row, and the note line under the list
   reads "Note: <the note>". Deselect (or select a driver without a note):
   the line hides. With A offline or the listing expired, the line is gone.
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
(request field 7 codes "W"/"FW") cannot be exercised on the test clients -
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
   c. Blocked on A (needs a learned portal): the water offer tooltip, the
       Find-tab "Water (<price>)" check label and its tooltip, and the
       "Water will be offered with the portal service." print - all need a
       tickable offer check or a listing that offers water.

---

## 14. UI batch round (open items: MUB-45, MUB-47, MUB-48, status line)

The 2026-12-22 beta.1 session confirmed MUB-44 (old item 1), MUB-46 (old
item 3) and the regression sweep (old item 7); those rows archived at
close, so the item numbers below keep their originals with gaps. Client
constraints as before: A is a level 38 Mage with no portal spells learned;
B is a trial account whose sends never reach A. The favorites flow and
the driver-row comparisons need a driver listing visible to A, which no
test client currently has.

2. MUB-45 favorites (single client; any class sees the Favorites tab;
   2026-12-22 beta.1 confirmed 2a and the empty-state line of 2c - the
   favoriting flow itself needs a driver listing visible to A):
   a. The tab strip reads Find a Portal, Favorites, My Portals, Statistics,
      Network (non-mages: Find, Favorites, Statistics, Network), and the
      Favorites tab icon is the chocolate box `Inv_valentinesboxofchocolates02`.
   b. With a driver listed, the Find row's right edge shows the chocolate
      box, dim while the driver is not a favorite; clicking it brightens
      the icon and does NOT select the driver.
   c. The Favorites tab starts with the empty-state line; after favoriting,
      the driver appears in alphabetical order with a private note box.
      Typing a note and pressing Enter (or clicking away) saves it; the
      note survives a window close/reopen. Escape restores the last saved
      text.
   d. The plain "Remove" button on a Favorites row removes the driver (the
      20x20 chocolate-box icon became a text button in 0.15.0-beta.3,
      MUB-50); the empty line returns when the last one is removed.
   e. Reload the client once: favorites and their notes persist (saved
      variables, local-only; nothing rides the wire).
4. MUB-47 star hover (single client; needs an accepted, unreviewed ride so
   the rate row shows):
   a. The five stars appear dim grey, fully opaque (no transparency), not
      bright gold.
   b. Hovering star 3 turns stars 1, 2 and 3 gold and leaves 4 and 5 dim;
      hovering star 1 turns only star 1 gold.
   c. Moving the mouse off the stars dims all five again, and the tooltip
      ("Rate this driver N/5.") still appears on hover.
   d. Clicking a star still sends the rating and flips the row to
      "Rated N/5".
5. Status line re-test (single client, Find a Portal tab; on
   0.15.0-beta.2): the 2026-12-22 beta.1 session confirmed the larger 19px
   circle, the green ("Connected to MuberNet - N Drivers offering") /
   dusty rose ("Not connected to MuberNet") text and the shared row height
   with My Portals, but the circle's vertical alignment failed - it read
   low against the text. The fix anchors the circle RIGHT-to-LEFT on the
   status text (the text's LEFT edge midpoint is the label's vertical
   centre); check on beta.2 that the circle is vertically centred on the
   text in both states.
6. MUB-48 column headers (single client; walk both tabs; 2026-12-22
   beta.1 confirmed 6a, 6b and 6d - 6c needs a driver row visible):
   a. Find a Portal: the header row reads Mage / Zone / Portals in yellow
      (the first column no longer says "Driver"), with a faint horizontal
      line under the headers and above the first listing row.
   b. My Portals: Portal / Offer / Price read yellow, the "Muber Eats"
      label sits at the same height on the right, and a faint line runs
      under the whole band.
   c. The header yellow matches the gold of the selected driver row's
      bordered box on the Find tab. (Blocked: needs a driver row visible.)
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

## 15. Resize batch (MUB-49..53, 0.15.0-beta.3)

Client constraints as before: A is a level 38 Mage with no portal spells
learned; B is a trial account whose sends never reach A. Everything in this
section is single-client; the favorites items only need local favorites
(the Favorites tab and its rows work without any driver listing).

1. MUB-52 resize (single client; open the window and walk every tab):
   a. The window shows at 1280x720 and opens near the screen centre; the
      template close button stays top-right.
   b. The tab strip still spans the content width at the new size
      (MUB-46 holds) and the selection bar follows the highlighted tab.
   c. Find a Portal: the list spans the content width, the Mage / Zone /
      Portals columns spread out, the status line's text reaches the right
      margin with the circle on its left, and Scan stays on the city
      filter row.
   d. My Portals: the portal rows sit in the left column, the Muber Eats
      block right of the vertical divider, the driver note box stretches
      to the right margin, and the Requests rows' Accept/Decline buttons
      right-align at the content's right edge.
   e. Statistics: the provider column sits left and the rider column
      right, with no line overlapping the other column.
   f. Nothing overflows the window on any tab: no control pokes past the
      content edge and no row collides with the next.
2. MUB-51 request box (Find tab): the "Request a portal from <mage>"
   section sits inside a dark-filled box with a thin brown border, from
   the selection header through the latest-request line; the rate row
   stays outside the box. The box is visible with no driver selected
   (the no-selection hint sits inside it).
3. MUB-50 Remove button (Favorites tab): each favorites row carries a
   plain text "Remove" button at its left edge (no icon); clicking it
   removes the driver and the empty-state line returns when the last one
   goes. The Find-row favorite toggle keeps the chocolate-box icon.
4. MUB-49 favorites scrolling: with more than 20 favorites saved, the
   list scrolls with the mouse wheel and clamps at the last row; nothing
   overflows below the viewport.
5. MUB-53 strata: with other addons' frames and buttons visible (the
   installed addon set is the natural test bed), the Muber window draws
   above them, and the Muber minimap button draws above the other
   addons' minimap-cluster buttons.
