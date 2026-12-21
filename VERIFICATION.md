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
- [ ] `/muber` opens the main window on the **Find a Portal** tab.
      (The window opening was confirmed 2026-12-19 on 0.12.0-beta.1; the
      "opens on Find" part is new in 0.13.0-beta.1 and awaits the tab
      re-run.)
- [ ] (MUB-7) The tab strip shows Find a Portal, My Portals (Mage only) and
      Network. Clicking each tab shows its content and the gold selected bar
      follows. Every tab icon renders (no question marks): the map icon, the
      gear icon, and the faction portal atlas on My Portals.
- [ ] (MUB-7) In combat, clicking a tab does nothing (the switch is blocked
      silently, like the close button); out of combat it works again.
- [ ] (MUB-7) Reopening the window returns to the Find tab; the My Portals
      tab shows a red count badge when portal requests are pending.
- [x] `/muber status` reports network state and does not report join failures.
- [x] `/muber scan` completes and reports MuberNet/whisper contact refresh.
      (2026-12-19: confirms MUB-10 - no /who, no whisper burst; a fresh client
      with 0 contacts prints the whisper-discovery branch, the correct one.)
- [x] `/muber test` (single-client self-test) completes without errors.

The load, help, status, scan and test steps were confirmed 2026-12-19 on
0.12.0-beta.1 (results table below). The tab-related steps are new in
0.13.0-beta.1: the 2026-12-19 feedback session exercised the tabbed UI
(window size, Find filters, My Portals rows) but did not formally re-run this
section, so they await the re-run after the 860x600 relayout fix round.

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
      Unlearned portals show a grey name plus a separate "(unlearned)" marker
      and no price box; their offer check is dimmed and mouse-disabled, and
      hovering the name explains the missing spell (a mouse-disabled check can
      never show a tooltip on Forever). The SetDestination click guard still
      refuses any click on an unlearned check and prints the guidance line.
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
      not. This is the reliable check; the two visual checks below are for
      seeing what the icon looks like.
- [x] Atlas exists: `/dump C_Texture.GetAtlasInfo("portalblue")` prints a
      table (width, height, file) when the atlas exists and `nil` when not.
- [ ] See file icons inline in chat:
      `/run print("|TInterface\\Icons\\INV_Misc_Map_01:32|t |TInterface\\Icons\\INV_Misc_Gear_01:32|t |TInterface\\Icons\\inv_12_mage_portal:32|t")`
- [ ] See atlases inline in chat:
      `/run print("|A:portalblue:32:32|a |A:mageportalalliance:32:32|a |A:mageportalhorde:32:32|a")`

      2026-12-19: both inline-print probes are inconclusive, left unchecked:
      the chat echoed the command text instead of rendering the escape
      sequences (a chat-frame quirk, not evidence about the textures). Use
      the large-frame probe below or the `/dump` checks instead.
- [x] See one icon large on screen (out of combat):
      `/run local f=MuberIconProbe or CreateFrame("Frame","MuberIconProbe",UIParent) f:SetSize(64,64) f:SetPoint("CENTER") f.t=f.t or f:CreateTexture() f.t:SetAllPoints() f.t:SetTexture("Interface\\Icons\\INV_Misc_Map_01") f:Show()`
      For an atlas, replace `SetTexture("...")` with `SetAtlas("portalblue")`.
      Hide it again with `/run MuberIconProbe:Hide()`; it is gone after
      `/reload`.

Icons to check for MUB-7 (tabbed window):

- [x] `Interface\Icons\INV_Misc_Map_01` (Find a Portal tab) - renders
      (2026-12-19).
- [x] `Interface\Icons\INV_Misc_Gear_01` (Network tab) - renders
      (2026-12-19).
- [x] `Interface\Icons\inv_12_mage_portal` (the former
      `Constants.MinimapButtonIcon`): settled 2026-12-19 - the file is in the
      Forever index (FileDataID 7294992) but the client renders nothing for
      it, which is the MUB-11 bug. The constant no longer points at it;
      LibDBIcon users now get `spell_arcane_portalstormwind`. See
      `KNOWLEDGE.md`.

## 11. Window and minimap UI (beta.5 proof)

The 2026-12-21 fix round (MUB-13/17/18/19/20/21) changed only geometry,
gating and the status indicator art; every item below needs the maintainer's
eyes on the next beta. All checks are out of combat unless stated otherwise.

- [ ] MUB-19: on a character with no saved minimap angle, the button appears
      at the bottom-left of the minimap circle (default angle 225).
- [ ] MUB-13: the tracking ring sits centered on the portal icon at the
      default position; after dragging the button to a new angle the ring
      stays centered; no black strip or offset edge beside the icon.
- [ ] MUB-17: the window shows exactly one close X at the top-right (the
      template's duplicate is hidden) and that X still closes the window.
- [ ] MUB-18: no window element reaches past the content's right margin
      (nothing runs off the 860px window); the Scan button sits on the city
      filter row, right-aligned; the mage list, the My Portals separator,
      the request rows and the Network text all span to near the right edge;
      nothing overlaps anywhere in the three tabs.
- [ ] MUB-20: unlearned portal rows show no checkbox; "Start offering" is
      greyed out while every portal is unlearned or none is selected, and
      becomes clickable once one portal is checked (it then starts offering);
      the "Free portals (all prices 0)" label is vertically centered on its
      checkbox.
- [ ] MUB-21: the Find tab's connection indicator is a circle (Blizzard's
      friends-frame presence art), green when connected and muted grey when
      disconnected; no neon square, no raw color tint.

---

Record results below when run:

| Date | Client | Result | Notes |
| ---- | ------ | ------ | ----- |
| 2026-12-19 | WoW Forever (Interface 16001), Muber 0.12.0-beta.1. Client A: level 38 Mage, no portal spells learned. Client B: trial account. | Partial pass | Section 1: all pass; the scan check confirms MUB-10 (no /who, no whisper burst; a fresh client with 0 contacts prints the whisper-discovery branch, which is the correct one). Section 2: status, peers, and disconnect/rejoin pass (MUB-5 regression confirmed); mutual visibility inconclusive: B saw A but A saw nobody; B received 23 packets from A, A received 0 from B. The B-side `/muber debug` confirmed the suspicion: `restrictionFlag=true` (the game reports B's outgoing addon messages restricted) with `sent=3(channel=2 whisper=1) failed=2 hardFails=0` (the two failures are transport route-error codes, not account blocks), and no B send reached A. That is the pre-agreed `sent>0 failed>0` game-level-block branch: a trial-account send restriction at the game level, not an Muber defect. Two-way presence stays blocked until a non-trial second account is available. Sections 3 to 6 blocked: no learned portal spell (client is not a provider, no D beacons) and B cannot whisper (no riders); this includes the MUB-4 rider check and the in-combat portal request. Section 7: no Lua errors, status/peers work, still on MuberNet after combat. Section 8: persistence and rejoin pass. Section 9: passes on Forever. Section 10: `INV_Misc_Map_01` and `INV_Misc_Gear_01` render, the `portalblue` atlas resolves, `inv_12_mage_portal` renders nothing (filed as MUB-11); the two inline-print steps output literal escape sequences, a chat-frame quirk, not evidence. MUB-1 remains unconfirmed: this session sent zero whispers, so no not-found line could correlate. |