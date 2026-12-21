# Muber In-Game Verification Checklist

Manual verification steps for MUBER on **WoW Forever** (Interface 16001, Classic
content on the modern Midnight-engine client). Run through this after any change
to networking, protocol, or UI code.

Confirmed steps are marked `[x]` and their outcome is recorded in the dated
results table at the bottom; nothing is deleted, so a re-run after a UI change
can still see what passed before.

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
      white, a Reset button appears, and the listing advertises that price.
      Clicking Reset (or emptying the box) returns it to the grey default.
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

## 11. Window and minimap UI (beta.5 proof)

The 2026-12-21 fix round (MUB-13/17/18/19/20/21) changed only geometry,
gating and the status indicator art. The beta.8 session (2026-12-21)
confirmed MUB-17, MUB-20 and MUB-21; MUB-13 got a revision-4 re-centering
and re-verifies on beta.9. All checks are out of combat unless stated
otherwise.

- [x] MUB-19: on a character with no saved minimap angle, the button appears
      at the bottom-left of the minimap circle (default angle 225).
      (2026-12-21 beta.6 playtest: confirmed.)
- [x] MUB-13: the tracking ring sits centered on the portal icon at the
      default position; after dragging the button to a new angle the ring
      stays centered; no black strip or offset edge beside the icon; the
      glyph reads bigger inside the ring, shrinks slightly (22x22 to 20x20)
      while the mouse button is held and springs back on release, like the
      other minimap icons.
      (2026-12-21 beta.8 playtest: the FDJ composition and the press shrink
      confirmed good, but the ring still read slightly off-center and the
      icon read small. Revision 4 (21d994f) re-centered the ring at
      TOPLEFT(-2, 1) - the measured hole offset, not a re-derivation - and
      enlarged the icon 20 -> 22 (pressed 18 -> 20). Re-check on beta.9.
      2026-12-21 beta.3 playtest: confirmed centered, the icon reads well,
      and the press shrink springs back; ticket closed.)
- [x] MUB-17: the window shows exactly one close X at the top-right and it
      closes the window out of combat; in combat the click is refused and the
      window stays open (the expected lockdown gate). The addon draws no
      close button of its own; the template's default CloseButton is the one
      shown.
      (2026-12-21 beta.5/beta.6 feedback: beta.5's choice hid the wrong
      button - the addon's own copy sat at TOPRIGHT(-5, -5), the wrong place
      for the inset frame. Per user instruction beta.7 wires the template's
      CloseButton and creates no duplicate. 2026-12-21 beta.8 playtest:
      confirmed; ticket closed.)
- [x] MUB-18: no window element reaches past the content's right margin
      (nothing runs off the 860px window); the Scan button sits on the city
      filter row, right-aligned; the mage list, the My Portals separator,
      the request rows and the Network text all span to near the right edge;
      nothing overlaps anywhere in the three tabs.
      (2026-12-21 beta.6 playtest: confirmed.)
- [x] MUB-20: unlearned portal rows show no checkbox; "Start offering" is
      greyed out while every portal is unlearned or none is selected, and
      becomes clickable once one portal is checked (it then starts offering);
      the "Free portals (all prices 0)" label is vertically centered on its
      checkbox; the Default Price row reads aligned - the "Default price"
      label sits above the price box, not beside it.
      (2026-12-21 beta.6 playtest: no complaint on the first three items;
      the Default Price row's side-by-side label and box read misaligned and
      is restacked for beta.7. 2026-12-21 beta.8 playtest: all four items
      confirmed; ticket closed.)
- [x] MUB-21: the Find tab's connection indicator is a circle (Blizzard's
      friends-frame presence art), green when connected and muted grey when
      disconnected; no neon square, no raw color tint; `/muber disconnect`
      turns it grey and stays grey (the client really leaves MuberNet), and
      `/muber on` turns it green again.
      (2026-12-21 beta.6 playtest: `/muber disconnect` did not leave the
      channel - the status dot kept showing Connected. Fixed for beta.7.
      2026-12-21 beta.8 playtest: the disconnect/rejoin legs confirmed;
      ticket closed.)

## 12. Network features and prices (beta.7 proof)

The beta.7 round adds the version warning (MUB-22), drops the rider offer in
favour of the listed price (MUB-23), adds sub-gold decimal prices (MUB-24),
and auto-whispers around a booking (MUB-25/26). Provider legs need a learned
portal; with the level-38 client still having none, run the single-client and
requester legs below. Client B's trial restriction blocks B's outgoing
whispers, which affects the MUB-26 leg only; check it with `/muber debug` if
the reply never arrives.

- [ ] MUB-22 version warning: the check only participates on bare `X.Y.Z`
      versions (MUB-22 redesign, FDJ model), and every beta build is
      suffixed, so simulate pure versions on both installs: edit
      `NS.Version` in `Core/Constants.lua` of both AddOns copies to
      `0.13.0` and `0.13.1`, then restart both clients near each other on
      MuberNet. Within ~15 seconds of login the older client prints once a
      line naming both versions, e.g. "Muber Version 0.13.1 is available
      (you have 0.13.0). Update on CurseForge." The newer client answers
      with one jittered re-broadcast (1-5s) and otherwise stays silent; the
      older client never answers. The warning does not repeat while the
      newer client's version is unchanged (keep-alive refresh), and a
      version change re-warns once. After `/reload` the login scan re-warns
      the still-newer peer once, but only for peers it already remembers: a
      peer that was dormant (suffixed build) at announcement time leaves
      nothing to re-warn (measured in the beta.8 session). `/muber debug`
      shows no V-packet traffic while disconnected.
      (2026-12-21 beta.8 playtest: the FDJ messaging model confirmed in game
      with the pure-version simulation and a full restart. The warning
      wording changed on the user's request and ships from beta.9
      (3a31a94); the ticket stays open until the user confirms the new
      CurseForge line in game.)
- [ ] MUB-22 group leg: invite a third client into a group (with the pure
      versions above, since a suffixed build broadcasts nothing); the roster
      growth fires a throttled version broadcast (minimum: no errors in
      `/muber debug` after grouping, and no duplicate warnings).
- [ ] MUB-23 no rider offer: requesting a portal from a provider row no
      longer shows a "Your offer" step; the request carries the listing's
      price. On the provider side the per-city last-price memory (MUB-12)
      still updates from the mage's own price edits only.
- [x] MUB-24 decimal prices: type `0,50g` and `0.50g` into a price box; both
      commit as 0.50g and the listing advertises the decimal price (the mage
      cell, the destination button and the provider row all render "0.50g").
      Whole numbers still render plainly. Expected degradation: a beta.6-or-older
      client drops a decimal-priced entry from a newer client's summary instead
      of breaking. (2026-12-21 beta.8 playtest: confirmed; ticket closed.)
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

## 13. Beta.9 proof (MUB-13 revision 4, MUB-22 wording, MUB-27, MUB-28, MUB-29)

Recorded 2026-12-21 in the results table: MUB-22, MUB-27, MUB-28, MUB-29
confirmed. MUB-13 revision 4 read good except the icon mass, 1px low, so
the icon anchors 1px up (see section 14).

## 14. Beta.1 proof (MUB-13 revision 5, MUB-30)

Built for the two beta.10 results: the minimap icon lift (MUB-13) and the
native-only disabled buttons (MUB-30). Install `Muber-0.14.0-beta.1.zip`
on client A (the main character) and check:

### 14.1 MUB-13 revision 5: the icon sits centered

1. `/reload`. Open the minimap button and look at the portal icon inside
   the tracking ring.
2. The icon mass should now read centered: the ring was confirmed good on
   beta.10, and the glyph was lifted 1px (the ring's measured geometry
   reads 1px low). Check at the default angle and after dragging the
   button somewhere else.
3. If it now reads 1px high, that is the expected over-shoot; report it
   and 2px becomes the next step (or it may land as-is).

### 14.2 MUB-30: disabled buttons keep only the native grey-out

1. Open the window with nothing selected: the Find tab's Request Portal
   button should look natively disabled (greyed out), with no extra alpha
   wash over it, and the My Portals toggle likewise when nothing is
   learned.
2. Click Request Portal anyway: nothing should happen (the OnClick guard
   stays as defense).
3. Select an offering mage and a portal: the button should look normally
   enabled again, with no alpha jump.
4. Optional lockdown check: enter combat with the window open, watch the
   disabled buttons stay grey (the SetEnabled state persists; the next
   refresh re-applies it), and confirm no `ADDON_ACTION_BLOCKED` from the
   reload cycle.

## 15. Beta.2 proof (MUB-31 driver/rider wording)

Install `Muber-0.14.0-beta.2.zip` on client A, restart the client once, then
check the wording. One vocabulary everywhere: drivers offer portals, riders
request and use them.

1. Find tab: the list column header reads "Driver"; the empty state reads
   "No Drivers are offering portals right now..."; the hint above the button
   reads "Select a Driver above to request a portal."; the status line reads
   "Connected to MuberNet - N Drivers offering".
2. Tooltips: Scan says "Ask the network for Drivers offering portals."; the
   city filters say "Show every Driver..." / "Show only Drivers offering a
   portal to <city>."
3. `/muber help`: the peers line says "...direct clients, drivers and
   unverified suggestions by source". `/muber peers` and `/muber status`
   print "portal driver(s)" / "drivers" instead of providers.
4. Branding is unchanged on purpose: the window title stays "Muber - Mage
   Uber", the minimap tooltip stays "Muber - Mage portal services", and the
   class lines keep "Mage" ("This character is not a Mage...", "Portal
   advertising is Mage-only...").

## 16. Beta.3 proof (MUB-32 payment whisper, MUB-33 stats, MUB-34 refreshments, MUB-35 reviews, MUB-36 driver note)

Install `Muber-0.14.0-beta.3.zip` on client A, restart the client once, then
walk the five features. Client constraints as before: A is a level 38 Mage
with no portal spells learned (the provider legs that need a learned portal
stay blocked, as in earlier betas); B is a trial account whose sends never
reach A, so every rider-side confirmation needs A and B to see each other's
traffic, which the trial restriction blocks. Everything below that says
"B confirms" is expected to be blocked this session; the single-client legs
(all of MUB-33, the MUB-36 editor and cap) still run fully on A.

1. MUB-36 note editor (single client, My Portals tab):
   a. A "Driver note" row sits between the drink row and the Requests
      separator; no overlap anywhere on the tab (this also fixes the
      beta.2-era collision where the Requests section sat on the
      MUB-34 refreshment rows - check the food/drink rows are clear too).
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
3. MUB-34 refreshments (single client): My Portals shows a "Refreshments"
   label with food and drink offer checks and price boxes; check food, set
   a price, and the print confirms the offer. Uncheck: the offer withdraws.
   An empty price means free.
4. MUB-35 review (needs a real accepted ride): after a ride completes, the
   rider is asked for a 1-5 star rating of the driver (stars in the print or
   the flow per the implemented UI); the driver's Stats tab shows the rating
   fold-in (average count). Blocked this session if B cannot whisper A.
5. MUB-33 stats tab (single client): a fourth tab (ledger icon
   `INV_Misc_Book_02`) shows portals requested/accepted/gold earned, total
   and per city, in provider and rider sections. On a fresh profile the
   counters read zero; after any local traffic (beacons, offers) the
   provider side moves.
6. MUB-32 payment confirmation (needs a real ride payment): when a driver's
   gold arrives (a money delta matched to a booking), the rider auto-whispers
   a thank-you. Unmatched money deltas stay silent. Blocked this session
   (no ride completes without B).
7. Regression sweep: Find tab list still scrolls (the viewport shrank to
   make room for the note line); the empty state stays centered; no new Lua
   errors on load, scan, or tab switches.

---

Record results below when run:

| Date | Client | Result | Notes |
| ---- | ------ | ------ | ----- |
| 2026-12-19 | WoW Forever (Interface 16001), Muber 0.12.0-beta.1. Client A: level 38 Mage, no portal spells learned. Client B: trial account. | Partial pass | Section 1: all pass; the scan check confirms MUB-10 (no /who, no whisper burst; a fresh client with 0 contacts prints the whisper-discovery branch, which is the correct one). Section 2: status, peers, and disconnect/rejoin pass (MUB-5 regression confirmed); mutual visibility inconclusive: B saw A but A saw nobody; B received 23 packets from A, A received 0 from B. The B-side `/muber debug` confirmed the suspicion: `restrictionFlag=true` (the game reports B's outgoing addon messages restricted) with `sent=3(channel=2 whisper=1) failed=2 hardFails=0` (the two failures are transport route-error codes, not account blocks), and no B send reached A. That is the pre-agreed `sent>0 failed>0` game-level-block branch: a trial-account send restriction at the game level, not an Muber defect. Two-way presence stays blocked until a non-trial second account is available. Sections 3 to 6 blocked: no learned portal spell (client is not a provider, no D beacons) and B cannot whisper (no riders); this includes the MUB-4 rider check and the in-combat portal request. Section 7: no Lua errors, status/peers work, still on MuberNet after combat. Section 8: persistence and rejoin pass. Section 9: passes on Forever. Section 10: `INV_Misc_Map_01` and `INV_Misc_Gear_01` render, the `portalblue` atlas resolves, `inv_12_mage_portal` renders nothing (filed as MUB-11); the two inline-print steps output literal escape sequences, a chat-frame quirk, not evidence. MUB-1 remains unconfirmed: this session sent zero whispers, so no not-found line could correlate. |
| 2026-12-21 | WoW Forever (Interface 16001), Muber 0.13.0-beta.6 (the beta.5 close-button behaviour was referenced for MUB-17). Client A: level 38 Mage, no portal spells learned. Client B: trial account. | Partial pass | Section 11: MUB-18 (content spans the full width, Scan on the city filter row, nothing overlapping) and MUB-19 (minimap button defaults to bottom-left) confirmed good; both rows closed. MUB-13: the tracking ring still read off-center; the user asked to copy how other addons do it (ForeverDungeonJournal) and to add the press shrink every other minimap icon shows while held; beta.7 rebuilds the button on the FDJ construction with that press behavior. MUB-17: beta.5's hide choice hid the wrong button (the addon's own copy sat at TOPRIGHT(-5, -5), wrong for the inset frame); per user instruction beta.7 shows the template's default CloseButton and the addon draws none. New findings folded into existing tickets: MUB-20 (d) the Default Price row's side-by-side label and box read misaligned (beta.7 stacks them); MUB-21 `/muber disconnect` did not leave MuberNet for real (the status dot kept showing Connected; beta.7 leaves the channel and re-joins on `/muber on`). Five new feature requests captured for filing: an outdated-addon warning synced over the network (modeled on ForeverDungeonJournal's version check), removal of the rider "your offer" flow (the requester pays the offered price; only the offering mage remembers last prices), sub-gold decimal prices (`0,50g` / `0.50g`, no `(50s / 1g)` style), an auto-whisper to the offering mage when requesting their portal (friendly, short, with destination and price), and an auto-whisper reply to the requester when a request is accepted (friendly, short, confirming destination and price). Client constraints unchanged; sections 3 to 6 provider/offer legs stay blocked (no learned portal, B cannot whisper). |
| 2026-12-21 | WoW Forever (Interface 16001), Muber 0.13.0-beta.8. Client A: level 38 Mage, no portal spells learned. Client B: trial account. | Partial pass | Section 10: MUB-14 confirmed - the `dungeon` minimap atlas renders as the addon-list icon after a full client restart; ticket closed. Section 11: MUB-17 (one template close X), MUB-20 (no checkboxes on unlearned rows, Start offering gating, label centering, restacked Default Price row) and MUB-21 (the disconnect/rejoin legs really leave and rejoin MuberNet) confirmed; all three tickets closed. MUB-13 partially confirmed: the FDJ composition and the press shrink read good, but the ring still read slightly off-center (the user perceived bottom-left) and the icon read small; revision 4 re-centered the ring at TOPLEFT(-2, 1) on the measured hole offset and enlarged the icon 20 -> 22 (pressed 18 -> 20); re-checks on beta.9. Section 12: the MUB-22 FDJ messaging model confirmed in game with the pure-version simulation (both `NS.Version` edits to 0.13.0/0.13.1 plus a full restart); the user asked whether the full-restart run confirms the behavior - it does, and the /reload leg's missing re-warn is explained by the peer being dormant (suffixed build) at announcement time, leaving the login scan nothing to re-warn. Wording change requested and implemented: the warning now reads "Muber Version <new> is available (you have <old>). Update on CurseForge."; ships from beta.9, ticket stays open until the new line is confirmed in game. MUB-24 decimal prices confirmed; ticket closed. Three new tickets filed from the session: MUB-27 (the Request Portal button must not be active without an offering mage selected), MUB-28 (a Set default price button keeping the Enter/focus-loss commit), MUB-29 (state control buttons for the on/off/disconnect states; placement options presented to the user, implementation gated on the answer). Client constraints unchanged: sections 3 to 6 provider/offer legs stay blocked (no learned portal, B cannot whisper). |
| 2026-12-21 | WoW Forever (Interface 16001), Muber 0.14.0-beta.3. Client A: level 20 Mage, no portal spells learned. Client B: trial account. | Partial pass | The cumulative beta.3 session. No separate beta.9/10, beta.1, or beta.2 rounds were run: those checklists (sections 13-15) stay unexecuted, and MUB-30 and MUB-31 were first confirmed here on beta.3, which supersedes those builds. Section 11: MUB-13 (the minimap tracking ring centered and the icon reading well, press shrink springs back) confirmed; ticket closed. Section 14.2: MUB-30 (disabled buttons keep only the native grey-out, no extra alpha wash) confirmed; ticket closed. Section 15: MUB-31 (the driver/rider wording unified everywhere) confirmed; ticket closed. Section 16 single-client legs: the MUB-36 note editor and the beta.2-era Requests/refreshments collision fix both read good; the MUB-34 refreshment rows sit clear of the Requests section (the full offer flow still needs a learned portal); the MUB-33 stats tab renders with zero counters (the counter increments still need real local traffic). Blocked this session: the MUB-32 payment whisper, the MUB-35 review, the MUB-36 note line B->A, and the MUB-34 broadcast leg; all need two visible clients or an actual completed ride, which B's trial restriction (its sends never reach A) and A's missing portal spell block. Client constraint change: A is now level 20 (was level 38); still no portal spell learned, so the provider/offer legs stay blocked. |