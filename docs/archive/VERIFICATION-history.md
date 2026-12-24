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

## 2026-12-23 archive: sections 19 and 21 (the 0.16.0-beta.1 round)

Section 19 (beta.9 round: MUB-64 rating column, MUB-65 Rune of Portals count)
joined the archive on 2026-12-23: the 0.16.0-beta.1 session confirmed MUB-64
and MUB-65 (MUB-61, confirmed on beta.13, rides along in the section's item 5).
Section 21 (the 0.16.0-beta.1 round checklist) joined the same day: that
session confirmed MUB-35, MUB-45, MUB-47, MUB-49, MUB-62, MUB-64, MUB-65 and
MUB-69, and gave beta.2 feedback that rescoped MUB-8, MUB-9, MUB-36, MUB-63 and
MUB-68 and filed MUB-70; the beta.2 retests live in live section 22. The
confirmations belong to the dated results-table row for the 0.16.0-beta.1
session. The closed rows pruned from sections 12, 14 and 18 are recorded under
the dated proof heading below.

## 19. Beta.9 round (archived 2026-12-23: MUB-64, MUB-65 and MUB-61 confirmed)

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

Session results (2026-12-23 beta.1):

- [x] 1-2. MUB-64 rating column: confirmed at the 2026-12-23 beta.1 session
      (Zed's gold star and 4.5, Kara's dimmed grey star beside "(no rating)",
      no overlap, hover highlight intact); ticket closed.
- [x] 3-4. MUB-65 rune count: confirmed at the same session (the icon and
      count sit right-aligned at the header top-right, no overlap, the red
      zero reads correctly at level 38); ticket closed.
- [x] 5. MUB-61 carry-over: confirmed on the beta.13 session (clean login,
      no TOC media error); ticket closed.

## 21. 0.16.0-beta.1 round (archived 2026-12-23: the beta.1 session; rescoped retests live in section 22)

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

Session results (2026-12-23 beta.1; the confirmations also feed the dated
results-table row):

- [ ] 1. MUB-68 Settings tab: beta.2 feedback rescoped the sound selection -
      the single party-invite chime becomes a dropdown of curated request
      sounds with a Play audition button. The retest lives in live section
      22.
- [x] 2. MUB-45 favorites merge: confirmed (one row per driver keeping the
      note); ticket closed.
- [x] 3. Find tab: e (MUB-62 global font) and d (MUB-64 rating column)
      confirmed; both tickets closed.
- [ ] 3. Find tab: a (MUB-8 Filter alignment), b (MUB-63 toggle position)
      and c (MUB-36 note truncation) were rejected by beta.2 feedback and
      rescoped; the retests live in live section 22.
- [x] 4. My Portals: b (MUB-69 auto-invite on accept) and c (MUB-65 rune
      count) confirmed; both tickets closed. The Rune of Portals label colon
      tweak was waived ticket-filing per the user (it ships in beta.2).
- [ ] 4. My Portals: a (MUB-9 request-row centering) was rescoped; the
      retest lives in live section 22.
- [x] 5. MUB-35/47 rating gate: confirmed (no stars while pends, stars on
      the accepted flip, hover colours); both tickets closed.
- [x] Optional MUB-49: the 25-favorites seed scrolls clean; ticket closed.
      MUB-70 (the Remove header) was filed the same session; its retest
      lives in live section 22.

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

## 2026-12-23 proof (closed rows pruned from sections 12, 14 and 18)

The 0.16.0-beta.1 session closed MUB-35 (section 12 item 4), MUB-45 and MUB-47
(section 14 items 2 and 4) and MUB-62 (section 18 items 2 to 4); MUB-61
(section 18 item 1) had already closed on beta.13. Those rows left the live
file; the confirmations belong to the dated results-table row for the
0.16.0-beta.1 session.

- [x] Section 12 item 4 (MUB-35 review): the rating gate confirmed - a pending
      ride shows no stars, the accepted flip shows them (section 21 item 5);
      ticket closed.
- [x] Section 14 item 2 (MUB-45 favorites): the favorites merge confirmed -
      two records for one driver merge to one row keeping the note (section 21
      item 2); ticket closed.
- [x] Section 14 item 4 (MUB-47 star hover): the rating gate and star hover
      confirmed (section 21 item 5); ticket closed.
- [x] Section 18 items 2 to 4 (MUB-62 global table batch): the golden headers,
      the 6px header gap, the gold text and the hover highlight confirmed
      (section 21 item 3); ticket closed.
- [x] Section 18 item 1 (MUB-61 clean login): confirmed on the beta.13 session
      (no TOC media error); ticket closed.

## 2026-12-23 archive: sections 14, 16, 17, 18, 20 and 22 (the beta.2 round)

The 2026-12-23 0.16.0-beta.2 session plus the user's backlog review closed
the tickets these six sections carried, and they joined the archive the same
day. Two beta.2 items did not close and left open retests: MUB-36 (section
22 item 3 failed - the name column truncates real Forever names; the 12-char
cap assumption was wrong, the real cap is 25 chars per the client's own
character-creation XML) and MUB-68 (section 22 item 6 confirmed the picker
behaviourally, but the 29-kit list was reworked to 19 curated classic-era
notification kits on the user's criteria). Both fixes ship in 0.16.0-beta.3
and their retests live in live section 23.

Confirmed in the beta.2 session (section 22):

- MUB-8 (item 1): the filter row left-aligns with the table headers, the
  All/city buttons carry the 6px gaps and the row centres on the 24px band.
- MUB-63 (item 2): the Connect/Disconnect toggle keeps its connected-state
  position while the status reads "Disconnected" (the rescoped leg; the
  original beta.8 scope, section 18 items 5-7, had no recorded run and
  closed on the user's confirmation).
- MUB-9 (item 4): the request row centres on the 22px line and the
  Accept/Decline buttons sit inside the hover highlight.
- MUB-70 (item 5): the gold "Remove" header sits over the remove-icon
  column. Item 7 (the Rune of Portals colon) was confirmed done; the tweak
  was waived ticket-filing per the user.

Closed on the user's 2026-12-23 backlog confirmation (no new in-game run):

- MUB-48 (section 14): 6a/6b/6d confirmed on the 2026-12-22 beta.1 session;
  6c (header yellow against the selected driver row's gold box) closed
  without a recorded seed run.
- MUB-54 (section 16 item 1) and MUB-57 (section 16 item 4).
- MUB-55 v3 (section 18 item 8) and MUB-56 v3 (section 18 item 9); the
  MUB-55/56 v1 and v2 rows (section 16 items 2-3, section 17 items 1-2)
  were superseded and had already moved to the archive with their outcomes.
- MUB-60 (section 17 item 3, re-checked in section 18 item 10).
- MUB-66 (section 20): the wire tightening (realm dropped, caps right-sized,
  ProtocolVersion 2) closed with its two-client wire proof still blocked by
  the client constraints (A has no portal spells, B is a trial whose sends
  never reach A); the beta.10/beta.11 rounds were never run as sessions.

Also moot in these sections: MUB-49 (favorites overflow) closed in the
beta.1 session and MUB-50 was superseded by the MUB-55 redesign; section 16
item 11 (the MUB-54/57/49 carry-over) and section 18's already-pruned
MUB-61/MUB-62 rows belong to the earlier 2026-12-23 proof records above.
## 2026-12-24 archive: section 23 (the 0.16.0-beta.3 round)

The 2026-12-24 beta.3 session ran this round: MUB-68 confirmed and closed,
the regression sweep clean, and the MUB-36 re-test failed - the 25-char max
name renders in full but wraps to two lines (the 200px column assumed ~8px
per char; real uppercase glyphs are wider). The round's further findings
filed as MUB-72 through MUB-77 and all ship in 0.16.0-beta.5. The MUB-36
re-test runs again in the beta.5 round with the widened, no-wrap name
column; this section's seed also keyed the listing under a raw name, which
broke the selection lookup (seed-side only - production keys by canonical
key - and the new full-seed-set rule keys every listing by NameKey).

## 23. 0.16.0-beta.3 round (archived 2026-12-24: MUB-68 confirmed; MUB-36 re-test failed)

Version under test: 0.16.0-beta.3. Install is a fresh folder copy (delete the
old Muber folder, copy the unzipped one in) and then a FULL client restart.
Client constraints as before: A is a level 38 Horde Mage with no portal
spells learned; B is a trial whose sends never reach A. Everything below is
single-client; the state is seeded locally. Both items are closable out of
combat and each names the tab to open:

1. MUB-36 name column (Find a Portal): run the listing seed below, then open
   Find a Portal. The 25-char max-length name ("AAAAAAAAAAAA BBBBBBBBBBBB")
   renders IN FULL in the name column - no "..." truncation. The name column
   is sized for Forever's real name cap (character creation caps each name
   field at 12 letters, so the longest display name is 12 + 1 space + 12 =
   25 chars); the Zone, Portals, Note and Rating columns sit to its right
   with no collisions. The 46-char note still renders in full (the beta.2
   pass holds), and the seeded listing's Food/Water labels render on
   selection (this also clears MUB-39 item 1c's seed-testable leg).
2. MUB-68 request-sound list (Settings, Mage only): the sound kit menu button
   reads the saved sound's label ("Party Invite", IG_PLAYER_INVITE, the
   default). Opening it lists the 19 curated classic-era notification kits -
   the old 29-kit list is gone. Clicking a sound auditions it, selects it
   (gold border) and persists it across reopening the picker; the Play button
   auditions the saved kit. The chime's REAL trigger (an incoming request)
   stays blocked (A has no portal spells, B is a trial), so the picker is
   the verifiable leg.
3. Regression sweep: no Lua errors on load or tab switching; all five tabs
   render; the beta.2 confirmations hold (filter row margin, Find status
   row, toggle position, Remove header).

### 0.16.0-beta.3 seeds (Horde only, 255-char safe)

Client A is Horde, so every portal code below is a Horde destination. Each
`/run` line stays at or below the 255-character chat cap (KNOWLEDGE.md). The
seed writes `Muber.State` directly and bypasses the production mutator, so
it ends with a trailing `; Muber.UI:Refresh()` to force one redraw
(KNOWLEDGE.md); the window always opens on Find, so switch to the tab under
test after seeding. Seeded listings are runtime state: they expire with the
normal ListingTTL (~150s), so run the seed in the same session you type it.

The maximum-length-name listing (MUB-36): a 25-char name (12 + 1 + 12, the
real Forever cap), three Horde cities priced, a 46-char note, a 4.5 rating
and food/water offered (the MUB-39 item 1c leg):

    /run Muber.State.listings={maxname={name="AAAAAAAAAAAA BBBBBBBBBBBB",zone="Orgrimmar",prices={ORG=2,UC=3,TB=0},seen=time(),rating=4.5,note="Waits by the fire mast, whisper before casting",food=2,water=1}; Muber.UI:Refresh()}

Cleanup after the round (the line writes state directly, so the trailing
Refresh clears the rendered rows; a relog then restores the defaults):

    /run Muber.State.listings={}; Muber.UI:Refresh()

## 2026-12-24 archive: section 25 (the 0.16.0-beta.5 round)

The 2026-12-24 beta.5 session ran this round: MUB-72 through MUB-77 were
confirmed ("technically confirmed") and closed. The MUB-36 name-column
re-test (item 1) got no verdict - treated as not re-run, the ticket stays
open and the re-test carries to the beta.6 round. The MUB-71 pause proof
(item 8) was not run - it carries to the beta.6 round too (section 26
re-runs section 24's items). The session surfaced a UI review batch across
Find, Request, Favorites, Filters and My Portals, filed as MUB-78 through
MUB-85; all ship in 0.16.0-beta.6. This section is archived with the
round; the carried retests live in section 26.

## 25. 0.16.0-beta.5 round (archived 2026-12-24: MUB-72..77 confirmed; the MUB-36 and MUB-71 retests carry to section 26)

Version under test: 0.16.0-beta.5. Install is a fresh folder copy (delete the
old Muber folder, copy the unzipped one in) and then a FULL client restart.
Client constraints as before: A is a level 38 Horde Mage with no portal spells
learned; B is a trial whose sends never reach A. The MUB-71 pause proof (the
beta.4 round, never run) re-runs here on beta.5, which carries the beta.4 code
unchanged, alongside the MUB-36 re-test and the six beta.3 findings (MUB-72
through MUB-77). Everything below is single-client; the state is seeded locally
with the full seed set at the bottom.

1. MUB-36 name column re-test (Find a Portal): run the listing seed, then open
   Find a Portal. The 25-char max name ("AAAAAAAAAAAA BBBBBBBBBBBB") renders IN
   FULL on ONE line - no wrap onto a second line (the beta.3 failure) and no
   "..." truncation. The name column is 232px with word wrap off; the Zone,
   Portals, Note and Rating columns sit to its right, each cell left-aligned
   with its header (MUB-72). The 46-char note renders in full and the seeded
   Food/Water labels render on selection.
2. MUB-72 column alignment (Find + Favorites): on both tabs every data cell
   left-aligns with its column header (the same x). The Find favorite toggle
   sits at the Favorite header's left edge instead of hugging the row's right
   edge; the Favorites two-line name block aligns with the header (it used to
   sit 37px off).
3. MUB-73 Find portal spacing: the Find portal cells are tighter (68px pitch,
   was 76px); the dead space between portals is gone.
4. MUB-74 refresh repaints every tab: run the full seed set once with the
   window open, then visit Find, Favorites and Statistics - every seeded row is
   present on each tab. The seed's trailing Muber.UI:Refresh() now repaints all
   tabs (beta.3: it repainted only the visible one, so a seed "looked dead"
   until a tab switch or window reopen).
5. MUB-75 gold "g" (My Portals): open My Portals. The "g" price suffixes render
   in the shared gold, not white - the default-price, food and water "g"s are
   visible now; the per-portal-row "g" needs a learned portal (blocked on A).
6. MUB-76 note field width (My Portals + Favorites): the driver-note field
   (My Portals) and the note field (Favorites) are ~360px (sized to the
   48-char cap), not the full tab width (was ~1100px / ~940px). On Favorites
   the Remove column shifts left with the shortened field.
7. MUB-77 icon sizes + Requests spacing (My Portals): the portal-row icons are
   28px (down from 32) and every other icon - coin, food, water, note, rune -
   is 24px (harmonized). The driver-note row carries a 6px gap to its divider
   and the divider a 6px gap before the Requests title.
8. MUB-71 instance pause (re-run of section 24): beta.5 carries the beta.4 code
   unchanged, so the section 24 items re-run as written - the pause engages
   inside an instance (the yellow "Paused - Disabled in Instances" line, no chat
   print, the toggle still reads "Disconnect"), traffic stays silent past the
   60s heartbeat, it resumes on leaving, and a manual disconnect wins over
   auto-resume.
9. Regression sweep: no Lua errors on load or tab switching; all five tabs
   render; the beta.2/3/4 confirmations hold.

Blocked (not homework): MUB-1, MUB-4, MUB-23, MUB-25, MUB-26, MUB-32, MUB-33
and MUB-34 wire legs need a whisper-capable, non-trial second client (B's sends
never reach A) or real traffic, and A has no portal spells; MUB-36's B-to-A note
leg needs a sending client (the name-column re-test above is the closable leg);
MUB-39's water tooltip and Find-tab check need a learned portal.

### 0.16.0-beta.5 seeds (Horde only, 255-char safe)

Client A is Horde, so every portal code is a Horde destination (ORG, UC, TB).
Each /run line is at or below the 255-character chat cap. The seeds write
Muber.State/MuberDB directly and bypass the mutators, so each ends with a
trailing "; Muber.UI:Refresh()" (MUB-74: that now repaints every tab). OPEN THE
WINDOW ON FIND BEFORE SEEDING (Refresh early-returns while the window is
hidden), and seed in the same session you type: listings expire with the normal
ListingTTL (~150s). Every listing and favorite is keyed by NameKey(name)
(lowercase, spaces and hyphens stripped) - a hand-typed key breaks the
selection/favorites lookup (the beta.3 seed keyed under "maxname" and the
selection stayed empty).

The max-name listing (the MUB-36 re-test), offering EVERYTHING - three Horde
cities priced (TB free at 0), a 46-char note, a 4.5 rating, food and water:

    /run Muber.State.listings={aaaaaaaaaaaabbbbbbbbbbbb={name="AAAAAAAAAAAA BBBBBBBBBBBB",zone="Orgrimmar",prices={ORG=2,UC=3,TB=0},seen=time(),rating=4.5,note="Waits by the fire mast, whisper before casting",food=2,water=1}}; Muber.UI:Refresh()

Two more listings for combination variety - Zed (ORG only, rating 4, no
note/food/water) and Kara (TB only, water only, no rating):

    /run Muber.State.listings.zedarcher={name="Zed Archer",zone="Thunder Bluff",prices={ORG=5},seen=time(),rating=4}; Muber.UI:Refresh()
    /run Muber.State.listings.karavane={name="Kara Vane",zone="Orgrimmar",prices={TB=2},seen=time(),water=1}; Muber.UI:Refresh()

A presence entry (no listing) makes Old Friend an online-only favorite (online,
not offering, no rating):

    /run Muber.State.presence={oldfriend={zone="Orgrimmar",seen=time()}}; Muber.UI:Refresh()

The favorites in varied states - Zed (online via his listing, note "Fast
rides", rating 4 from the listing), Kara (online via her listing, no note, no
rating), Abel Stone (offline, no note) and Old Friend (online-only, no note):

    /run MuberDB.favorites={zedarcher={name="Zed Archer",note="Fast rides"},karavane={name="Kara Vane",note=""},abelstone={name="Abel Stone",note=""},oldfriend={name="Old Friend",note=""}}; Muber.UI:Refresh()

The Statistics tab counters (it reads MuberDB.stats directly): provider totals,
provider per-city, rider totals and rider per-city:

    /run MuberDB.stats={provider={portals=12,gold=34,reviewsReceived=3,reviewPoints=13,muberEats=5}}; Muber.UI:Refresh()
    /run MuberDB.stats.provider.perCity={ORG={portals=5,gold=14},UC={portals=4,gold=12},TB={portals=3,gold=8}}; Muber.UI:Refresh()
    /run MuberDB.stats.rider={requests=4,accepted=2,gold=9,muberEatsRequested=3}; Muber.UI:Refresh()
    /run MuberDB.stats.rider.perCity={ORG={requests=2,accepted=1,gold=4},UC={requests=1,accepted=1,gold=3},TB={requests=1,accepted=0,gold=2}}; Muber.UI:Refresh()

One incoming request (the My Portals gold counter and the request row) and one
Accepted, unreviewed outgoing ride (the Find "Latest request" line reads green
and the rate-driver stars show):

    /run MuberDB.incoming={ {customer="Seed Rider",portalCode="ORG",price=2,status="New",created=time()} }; Muber.UI:Refresh()
    /run MuberDB.outgoing={ {mage="Seed Mage 1",whisperAddress="Seed Mage 1",portalCode="ORG",price=2,transport="ADDON",status="Accepted",created=time()} }; Muber.UI:Refresh()

Reset when done (the lines write state directly, so a relog then restores the
defaults):

    /run Muber.State.listings={}; Muber.State.presence={}; MuberDB.favorites={}; MuberDB.stats={}; MuberDB.incoming={}; MuberDB.outgoing={}; Muber.UI:Refresh()
## 2026-12-24 archive: section 26 (the 0.16.0-beta.6 round)

The 2026-12-24 beta.6 session ran this round: MUB-78 through MUB-85 were
confirmed and closed, three of them with a follow-up the session requested -
the golden request label should show only with a mage selected (MUB-86), the
Favorites rows should never render blank (MUB-87), and the user preferred
24px icons over 28px (MUB-88). The MUB-36 name-column re-test confirmed the
display leg; the ticket stays open on the B-to-A wire leg, which needs a
sending client. The MUB-71 pause proof was not run a second time; it carries
to the beta.7 round (section 27 re-runs section 24's items, the third
attempt). Two more findings filed as MUB-89 (the request box Food/Water zero
price renders the green FREE) and MUB-90 (the rune count tiers by colour);
all ship in 0.16.0-beta.7. This section is archived with the round; the
carried retest lives in section 27.

## 26. 0.16.0-beta.6 round (archived 2026-12-24: MUB-78..85 confirmed; the MUB-71 retest carries to section 27)


Version under test: 0.16.0-beta.6. Install is a fresh folder copy (delete the
old Muber folder, copy the unzipped one in) and then a FULL client restart.
Client constraints as before: A is a level 38 Horde Mage with no portal spells
learned; B is a trial whose sends never reach A. This round carries the beta.5
UI review batch (MUB-78 through MUB-85) plus the two legs the beta.5 session
did not close: the MUB-36 name-column re-test (no verdict last run) and the
MUB-71 instance pause (never run). Everything below is single-client; the state
is seeded locally with the full seed set at the bottom.

1. MUB-78 Find portal spacing: run the listing seed, then open Find a Portal.
   The portal cells are tighter than beta.5 (62px pitch, was 68); the dead
   space between the three portal icons is gone. Freyja Frost's row is the
   tightest case the user asked about: three green "FREE" cells that still fit
   without overlapping at the tightened pitch.
2. MUB-79 city tooltip (Find): hover any Find portal icon - a tooltip with the
   city name (e.g. "Orgrimmar", "Thunder Bluff") appears, matching the filter
   buttons' tooltip style. The tooltip rides a transparent hover frame over the
   icon (a texture is not a mouse region), so it shows on hover.
3. MUB-80 whisper by name click (Find + Favorites): click a mage name in Find
   (e.g. "Zed Archer") - the chat edit box preps with "/w Zed Archer " (press
   Enter to send; the box prepping is the check). The same works on Favorites.
   The right-click unit popup is not available (listings are network rows, not
   local units), so left-click on the name is the whisper entry point.
4. MUB-81 golden request label: select a listing in Find - the request box shows
   the golden "Select Portal and optional Services:" label as a second row
   below "Request a portal from <name>"; the destination, services and rating
   rows shift down to make room, and the rating row still sits above the tab
   content bottom (nothing clipped).
5. MUB-82 Favorites name width: open Favorites (seeded). The 25-character name
   "AAAAAAAAAAAA BBBBBBBBBBBB" renders in full (no truncation); the name column
   is now the Find width (232px) and the Rating/Status, Note and Remove columns
   sit to its right.
6. MUB-83 Favorites status block: on each Favorites row the online/offline text
   is gone (the presence dot carries presence); the rating is on line 1 and the
   offering status on line 2 under the new "Rating/Status" column header;
   "Not Offering" renders explicitly in grey for the non-offering drivers
   (Abel Stone, Old Friend) and "Offering" for the rest.
7. MUB-84 filter city labels (Find): the filter row's city buttons (All, ORG,
   UC, TB) carry the portal-code labels beside the icons (the buttons widen to
   50px), aligned on the row with nothing overlapping or cramped. (The user
   wrote OG/UC/TB; the codes are ORG/UC/TB.)
8. MUB-85 My Portals harmonization: open My Portals. Every icon (portal rows,
   rune, coin, food, water, note) is 28px; the left-column icons align at x=14;
   the "Default price" and "Driver note" labels sit on the city-name x (52);
   the food/water icon-to-label spacing matches the portals column (10px) with
   the checkboxes, price boxes and "g" shifted right; the Requests separator,
   title and pool drop to keep their 6px gaps.
9. MUB-36 name column re-test (carried, Find a Portal): run the listing seed,
   then open Find a Portal. The 25-char max name ("AAAAAAAAAAAA BBBBBBBBBBBB")
   renders IN FULL on ONE line - no wrap onto a second line (the beta.3 failure)
   and no "..." truncation. The name column is 232px with word wrap off; the
   Zone, Portals, Note and Rating columns sit to its right, each cell
   left-aligned with its header. The 46-char note renders in full and the
   seeded Food/Water labels render on selection.
10. MUB-71 instance pause (re-run of section 24): beta.6 carries the beta.4
    pause code unchanged, so the section 24 items re-run as written - the pause
    engages inside an instance (the yellow "Paused - Disabled in Instances"
    line, no chat print, the toggle still reads "Disconnect"), traffic stays
    silent past the 60s heartbeat, it resumes on leaving, and a manual
    disconnect wins over auto-resume.
11. Regression sweep: no Lua errors on load or tab switching; all five tabs
    render; the beta.2/3/5 confirmations hold.

Blocked (not homework): MUB-1, MUB-4, MUB-23, MUB-25/26, MUB-32, MUB-33 and
MUB-34 wire legs need a whisper-capable, non-trial second client (B's sends
never reach A) or real traffic, and A has no portal spells; MUB-36's B-to-A
note leg needs a sending client (the name-column re-test above is the closable
leg); MUB-39's water tooltip and Find-tab check need a learned portal.

### 0.16.0-beta.6 seeds (Horde only, 255-char safe)

Client A is Horde, so every portal code is a Horde destination (ORG, UC, TB).
Each /run line is at or below the 255-character chat cap. The seeds write
Muber.State/MuberDB directly and bypass the mutators, so each ends with a
trailing "; Muber.UI:Refresh()" (that repaints every tab). OPEN THE WINDOW ON
FIND BEFORE SEEDING (Refresh early-returns while the window is hidden), and
seed in the same session you type: listings expire with the normal ListingTTL
(~150s). Every listing and favorite is keyed by NameKey(name) (lowercase,
spaces and hyphens stripped) - a hand-typed key breaks the selection/favorites
lookup.

The max-name listing (the MUB-36 re-test), offering EVERYTHING - three Horde
cities priced (TB free at 0), a 46-char note, a 4.5 rating, food and water:

    /run Muber.State.listings={aaaaaaaaaaaabbbbbbbbbbbb={name="AAAAAAAAAAAA BBBBBBBBBBBB",zone="Orgrimmar",prices={ORG=2,UC=3,TB=0},seen=time(),rating=4.5,note="Waits by the fire mast, whisper before casting",food=2,water=1}}; Muber.UI:Refresh()

The all-FREE listing (the MUB-78 tightest case - three green FREE cells at the
62px pitch):

    /run Muber.State.listings.freyjafrost={name="Freyja Frost",zone="Thunder Bluff",prices={ORG=0,UC=0,TB=0},seen=time()}; Muber.UI:Refresh()

Two more listings for combination variety - Zed (ORG only, rating 4, no
note/food/water) and Kara (TB only, water only, no rating):

    /run Muber.State.listings.zedarcher={name="Zed Archer",zone="Thunder Bluff",prices={ORG=5},seen=time(),rating=4}; Muber.UI:Refresh()
    /run Muber.State.listings.karavane={name="Kara Vane",zone="Orgrimmar",prices={TB=2},seen=time(),water=1}; Muber.UI:Refresh()

A presence entry (no listing) makes Old Friend an online-only favorite (online,
not offering, no rating):

    /run Muber.State.presence={oldfriend={zone="Orgrimmar",seen=time()}}; Muber.UI:Refresh()

The favorites in varied states - the max-name driver (online via his listing,
note, rating 4.5, the 25-char name that exercises MUB-82), Zed (online, note,
rating 4), Kara (online, no note, no rating), Abel Stone (offline, no note) and
Old Friend (online-only, no note). Split across two lines to stay under the
255-char cap:

    /run MuberDB.favorites={aaaaaaaaaaaabbbbbbbbbbbb={name="AAAAAAAAAAAA BBBBBBBBBBBB",note="Waits by the fire mast"},zedarcher={name="Zed Archer",note="Fast rides"}}; Muber.UI:Refresh()
    /run MuberDB.favorites.karavane={name="Kara Vane",note=""}; MuberDB.favorites.abelstone={name="Abel Stone",note=""}; MuberDB.favorites.oldfriend={name="Old Friend",note=""}; Muber.UI:Refresh()

The Statistics tab counters (it reads MuberDB.stats directly): provider totals,
provider per-city, rider totals and rider per-city:

    /run MuberDB.stats={provider={portals=12,gold=34,reviewsReceived=3,reviewPoints=13,muberEats=5}}; Muber.UI:Refresh()
    /run MuberDB.stats.provider.perCity={ORG={portals=5,gold=14},UC={portals=4,gold=12},TB={portals=3,gold=8}}; Muber.UI:Refresh()
    /run MuberDB.stats.rider={requests=4,accepted=2,gold=9,muberEatsRequested=3}; Muber.UI:Refresh()
    /run MuberDB.stats.rider.perCity={ORG={requests=2,accepted=1,gold=4},UC={requests=1,accepted=1,gold=3},TB={requests=1,accepted=0,gold=2}}; Muber.UI:Refresh()

One incoming request (the My Portals gold counter and the request row) and one
Accepted, unreviewed outgoing ride (the Find "Latest request" line reads green
and the rate-driver stars show):

    /run MuberDB.incoming={ {customer="Seed Rider",portalCode="ORG",price=2,status="New",created=time()} }; Muber.UI:Refresh()
    /run MuberDB.outgoing={ {mage="Seed Mage 1",whisperAddress="Seed Mage 1",portalCode="ORG",price=2,transport="ADDON",status="Accepted",created=time()} }; Muber.UI:Refresh()

Reset when done (the lines write state directly, so a relog then restores the
defaults):

    /run Muber.State.listings={}; Muber.State.presence={}; MuberDB.favorites={}; MuberDB.stats={}; MuberDB.incoming={}; MuberDB.outgoing={}; Muber.UI:Refresh()
