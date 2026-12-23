# Muber verification history

Snapshot of the per-beta proof sections (original sections 11-16) of
`docs/VERIFICATION.md`, archived 2026-12-21 in the context-slim round. Every
ticket these sections cover is closed; the live checklist keeps only the open
items (renumbered as sections 11-12 of `docs/VERIFICATION.md`) and the dated
results table. Do not update this file: it is a historical record.

The section numbers below are the original ones, so the results table's
references to "Section 11" through "Section 16" resolve into this file.

---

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

## 2026-12-22 proof (MUB-40 amendment, MUB-44, MUB-46 confirmed on 0.15.0-beta.1)

Archived at close per the `muber-issues` skill section 3 step 5. The
2026-12-22 playtest on 0.15.0-beta.1 confirmed the MUB-40 amendment re-test
(old live section 13 item 2, with its item 3 sweep), MUB-44 (old section
14.1) and MUB-46 (old section 14.3); the rows are preserved verbatim from
the live checklist at close time. The session record lives in the dated
results table in `docs/VERIFICATION.md`.

### Old section 13, items 2-3: the My Portals feedback round (MUB-40 amendment)

 2. MUB-40 amendment (beta.6, single client, My Portals tab):
    a. The free/default line runs entirely in the LEFT column: the default
        price block first (coin, "Default price" label, box, "g"), then the
        "Free portals (all prices 0)" check with its label. Nothing from
        this line sits right of the divider; the right column holds only
        the Muber Eats label and its Food and Water rows.
    b. The free state is unmistakable on the Muber Eats rows: checking food
        or water with an empty price box commits 0 and the row shows a
        green FREE marker in place of the "g" suffix; typing a price
        returns the "g"; unchecking hides the marker. The tooltips state
        the one rule everywhere - "0 means free" - and the offer-check
        tooltips add that checking with an empty box sets the price to 0;
        the free-portals check's tooltip adds that unchecking restores the
        saved prices.
 3. Regression sweep: nothing overlaps on the amended free/default line; no
    new Lua errors on load or tab switches; `/muber status` still lists the
    default price.

### Old section 14, item 1: MUB-44

 1. MUB-44 (single client, My Portals tab):
    a. Unlearned portal rows show their offer check DISABLED (greyed out),
       not missing: the check is still drawn in its column, just inert.
    b. Hovering an unlearned row's city name still prints the "You haven't
       learned Portal: ..." tooltip (the name label keeps the mouse).
    c. Clicking does nothing on the disabled check, and no error prints.

### Old section 14, item 3: MUB-46

 3. MUB-46 full-width tabs (single client; check both a mage and a non-mage
    if available):
    a. The tab strip spans the full window content width edge to edge: the
       tabs are evenly wide and the last tab's right edge sits at the same
       right margin the content columns reach (no dead space on the right).
    b. Mage (five tabs) and non-mage (four tabs) both fill the width; the
       tabs are wider than the old fixed 150px and none overlaps its
       neighbour.
    c. Selecting each tab still shows its content and the gold underline
       tracks the full tab width.

### Old section 14, item 7: regression sweep

 7. Regression sweep: no new Lua errors on load, tab switches or portal-row
    refreshes.

---

## Round 2026-12-22 (context-audit): sections 1 and 10

Both sections were fully confirmed (every item checked, every referenced
ticket closed: MUB-7, MUB-10, MUB-11, MUB-14, MUB-16) and moved out of the
live checklist on 2026-12-22. The original section numbers are kept, so
the live results table's references to sections 1 and 10 resolve into
this file.

### 1. Load and basic wiring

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

### 10. Icon checks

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

## 2026-12-22 proof (MUB-51, MUB-52, MUB-53 confirmed on 0.15.0-beta.5)

The 2026-12-22 beta.5 session confirmed three of the five resize-batch
items from live section 15. MUB-50 (the plain Remove button, old item 3)
stays open, superseded by the MUB-55 Favorites redesign; MUB-49 (old
item 4) stays open, it needs 20+ favorites saved to test. The confirmed
items below keep their section-15 scope with outcomes.

- [x] 1. MUB-52 resize: confirmed on every tab at the 2026-12-22 beta.5
      session: the 1280x720 window, the tab strip spanning the content
      width and the per-tab realignment all read clean, nothing clipped
      or overlapping. Ticket closed; its rows moved out of the live
      checklist.
- [x] 2. MUB-51 request box: confirmed rendering with no driver selected
      at the same session; the box, title, pool text and button all sat
      inside the bordered draft-A box. Ticket closed; the appearance
      amendments (no fill, hairline border, inner padding) filed under
      MUB-54.
- [x] 5. MUB-53 strata: confirmed against the installed addon set at the
      same session: the main window drew above the other addons' frames
      and the minimap button above their minimap-cluster buttons. Ticket
      closed.
- [x] Section 14 item 5 (status line re-test): the circle's vertical
      alignment fix (anchored RIGHT-to-LEFT on the status text) confirmed
      centred in both the connected and not-connected states at the
      2026-12-22 beta.5 session; no ticket, per the user's instruction.

## 2026-12-23 proof (MUB-58, MUB-59 confirmed on 0.15.0-beta.7)

The late 2026-12-23 beta.7 session confirmed the bundled golden star end
to end: the stars render on the rate row and the review rows, clicking a
star rates the ride, and no Lua error fires (the MUB-59 containment
diagnostic never printed). Both tickets closed. The same session rejected
the MUB-55 v2 and MUB-56 v2 geometries (both reopen with v3 scope) and
filed the global table batch (MUB-62) and the Find status-area batch
(MUB-63); the v3 re-tests live in live section 18.

- [x] Section 16 item 5 (MUB-58 rating stars): the rate row and the
      review stars render the bundled golden star (Media/Star.tga) with
      the hover/click behaviour unchanged, at the 2026-12-23 beta.7
      session; ticket closed.
- [x] Section 17 item 4 (MUB-59 star click): confirmed clean at the same
      session - the rate row showed its stars, clicking rated the ride
      and no Lua error (bare or contained diagnostic) fired; ticket
      closed. The audit and the containment record stay in git history.
- [ ] Section 17 item 1 (MUB-55 v2 favorites rows): rejected by the user
      the same session - the two-row block reads misaligned (the
      indicator and the name on top, the status on top, the note box at
      the bottom reads off). Reopens with v3 scope (block alignment,
      per-block hairline dividers, 19px presence dot, red offline); the
      re-test lives in section 18.
- [ ] Section 17 item 2 (MUB-56 v2 statistics): rejected by the user the
      same session - the per-city text is indented away from the icons
      and the icon/text rows do not align. Reopens with v3 scope (city
      text un-indented, icon/text vertical centering); the re-test lives
      in section 18.
- [ ] Section 17 item 5 (regression sweep): failed at login with the
      transient TOC "Couldn't open Media/Star.tga" error, filed as
      MUB-61; no other errors were reported. The clean-login re-test
      lives in section 18.

## 2026-12-23 archive: sections 8 and 9 (confirmed 2026-12-19)

Sections 8 and 9 joined the archive on 2026-12-23: every item was confirmed
on the 2026-12-19 beta.1 session (the results-table row records "Section 8:
persistence and rejoin pass. Section 9: passes on Forever.") and no open
ticket references them. The one blocked leg of the old section 7 (the
in-combat portal request) stays in the live file. The aura guard (section 9
item 3) lives on as agent rule 7 in AGENTS.md, so archiving loses nothing.

## 8. Persistence and recovery (archived 2026-12-23)

- [x] Set a price and destination, then `/reload`: values persist (MuberDB
      saved variables). (2026-12-19 beta.1: confirmed.)
- [x] Disable and re-enable the addon (or `/reload`): rejoining happens
      automatically; peers reappear on other clients. (2026-12-19 beta.1:
      confirmed.)
- [x] Simulate a channel drop: `/muber disconnect` then `/muber on` - join
      succeeds, prefix re-registers, status clean. (2026-12-19 beta.1:
      confirmed.)

## 9. WoW Forever client compatibility (archived 2026-12-23)

- [x] All of the above runs on the **WoW Forever** client (Interface 16001),
      not just a retail/era test client. (2026-12-19 beta.1: confirmed.)
- [x] Portal destinations resolve to Classic-era cities on Forever (no missing
      spell/tooltip errors for Classic portal spells). (2026-12-19 beta.1:
      confirmed.)
- [x] `C_UnitAuras`-style modern API availability: any aura-dependent code path
      (currently none in Muber core) must be availability-checked before use if
      added later - re-verify this checklist item if aura logic is introduced.
      (Standing guard, not a session item; lives on as agent rule 7.)
