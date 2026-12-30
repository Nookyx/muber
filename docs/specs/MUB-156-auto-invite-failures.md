# MUB-156: auto-invite failures and an auto-invite setting

Status: **awaiting confirmation**. Implemented per the decided design
below (Option B, Re-invite only after a failed or deferred attempt,
scrollable Settings instead of space reclaiming); offline gates pass.
In-game proof is outstanding; see the proof list in the design.
Skills loaded: `muber-addon-workflow`, `muber-issues`.

## Requirement

When the auto-invite on accept does not work, the driver and the rider
should find out why and have a way to recover, instead of the booking
sitting in Accepted with no invite and no next step. The user also
asked for a setting to enable or disable auto-invite in the Behavior
section of Settings, with enough room on every theme and appearance.

## Grounded current behavior

- The only invite path is the accept delivery callback in
  `Bookings.ReplyToRequest` (`Services/Bookings.lua:971-978`). Every
  accept goes through it: the Offer Rides Accept button
  (`UI/PortalsRequests.lua:436`), `/muber accept` (`Core/Commands.lua:145-151`),
  and the service entry point. Declines never invite.
- `InvitePlayerDirect` (`Services/Bookings.lua:39-45`) calls
  `C_PartyInfo.InviteUnit` with a legacy `InviteUnit` fallback, wrapped
  in `pcall`, and returns `ok and result ~= false`. The error text is
  discarded; a sent invite is indistinguishable from a refused one, and
  a sent invite is not an accepted invite: nothing tracks whether the
  rider joined, declined, or never saw it.
- Driver combat is the one handled case. `InvitePlayer`
  (`Services/Bookings.lua:47-56`) defers through `Util.AfterCombat`
  under key `invite:<namekey>` (`Core/Util.lua:293-307`). On flush the
  raw `InvitePlayerDirect` runs and its result is thrown away: no chat
  print, no rider whisper, no retry if the flushed attempt fails.
  The accept whisper itself is skipped while chat messaging is locked
  (`ChatWhisper`, `Services/Bookings.lua:58-64`), so a combat accept
  can leave the rider with nothing at all.
- There is no pre-check anywhere: no `UnitInParty`, `UnitInRaid`,
  roster scan, or `GetNumGroupMembers` call on the invite path (the
  only `GetNumGroupMembers` use is version-broadcast sizing in
  `Core/Net/VersionCheck.lua:183-199`). A rider already in the
  driver's group and a full 5-player party both surface as the same
  generic print: "the invite could not be sent; invite them manually."
- The rider's only feedback on accept is the plain-chat terms whisper
  and, on the rider side, the print at `Services/Bookings.lua:389`
  ("Join their party or invite them so they can open the portal.")
  which does not say whether an invite was sent. A failed invite
  produces no whisper to the rider.
- Accepted rows offer only Cancel, Complete and Rate
  (`UI/PortalsRequests.lua:403-413`). There is no re-invite control
  and no invite state on the record, so recovery is a manual
  `/invite` typed by the driver.
- `C_PartyInfo.InviteUnit` is documented on Forever as requiring
  confirmation in some cases (for example a party converting to a
  raid). The current code never confirms a prompt, so that outcome
  is unobserved.
- There is no auto-invite setting. `MuberDB.settings` sanitizes
  `requestSound`, `responseSound`, `autoJoin`, `showMinimap` and
  `runeGuard` (`Core/Database.lua:70-73`, defaults in
  `Core/Constants.lua:414-427`). The Behavior rows are built in
  `UI/SettingsTab.lua:96-205`; driver-only rows (request sound,
  rune guard) are mage-gated with `UtilMod.IsMage()`.
- `README.md:20` still states the addon does not automatically invite
  players. That contradicts the code and should be corrected in the
  same change.

## Verification of two claims

The user raised two claims that reshape the failure list; both were
checked against the Forever client surface before refining this spec.

- **Rider in combat is a non-issue: confirmed.** The invite popup is
  `StaticPopupDialogs["PARTY_INVITE"]`
  (`Blizzard_StaticPopup_Game/GameDialogDefs.lua:1309-1334` on Forever):
  its Accept button calls `AcceptGroup()` and Decline calls
  `DeclineGroup()`, with no combat gate of any kind. The same file
  proves the absence is deliberate: teleport dialogs explicitly
  disable their button while `UnitAffectingCombat("player")` is true
  (`GameDialogDefs.lua:2469` and siblings), and the invite dialog has
  no such `OnUpdate`. The popup times out after
  `StaticPopupTimeoutSec` (60, `Blizzard_StaticPopup/StaticPopup.lua:22`)
  and auto-declines on hide. So a rider in combat receives the popup
  and can accept or decline like anyone else; only the *inviter's*
  combat blocks `InviteUnit`, which the existing deferral already
  handles. Rider combat is removed from the failure list.
- **A declined invite is visible to the inviter: confirmed for the
  human player, with one addon caveat.** The client string table
  carries `%s has declined your invitation.`, the popup cancel path
  calls `DeclineGroup()`, and no shipped-UI handler intercepts the
  result. Muber's only `CHAT_MSG_SYSTEM` filter is the not-found
  filter (`Core/Net/Channel.lua:369-378`), which targets not-found
  lines, not declines. The caveat: on the Midnight engine system
  lines can arrive as secret values to addons (see
  `Core/Net/NotFound.lua:134-157`), so Muber must not try to *parse*
  a decline; the driver sees it in chat as a human, which is all
  this design needs. The exact wording and the 60-second-timeout
  variant are in-game proof items, not assumed copy.
- Bonus finding: `C_PartyInfo.IsPartyFull()` and `C_PartyInfo.CanInvite()`
  exist on Forever (the API diff confirms `IsPartyFull` on every
  flavor), so the party-full pre-check prefers them over a
  `GetNumGroupMembers() >= 5` and `IsInRaid()` guess.

## Failure matrix

| Case | Detectable by the driver client? | Today | Proposed |
| --- | --- | --- | --- |
| Driver in combat lockdown | Yes (`InCombatLockdown`) | Deferred once, silently on flush, no retry | Keep deferral, but flush re-runs the full checked attempt and reports the real outcome |
| Rider in combat | Not a failure: the rider's invite popup has no combat gate and they can accept or decline (verified above) | Works as-is | No handling needed |
| Rider already in driver's party or raid | Yes, by roster scan (`GetNumGroupMembers` + `UnitName` on `partyN`/`raidN` tokens) | Generic failure print | Treat as success: no invite call, print that the rider is already in the group |
| Driver party full (5, not a raid) | Yes (`C_PartyInfo.IsPartyFull()`, falling back to `GetNumGroupMembers` and `IsInRaid`) | Generic failure print | Fail fast without calling `InviteUnit`, specific print plus rider whisper |
| Rider in another party | No reliable name-to-token lookup; `UnitInOtherParty` needs a unit token | Generic failure print | Generic failure path; the rider must leave their group, then Re-invite |
| Rider offline or not found | No (return value only) | Generic failure print | Generic failure path |
| Invite sent, rider declines or the 60-second popup times out | Driver-visible in system chat (decline notification); not reliably parseable by the addon (secret values) | Nothing happens in Muber; booking stays Accepted | No parsing; Re-invite button as the recovery |
| Party-to-raid conversion prompt | Prompt appears client-side | Unobserved | Unchanged (driver confirms in the client); Re-invite covers a missed prompt |

## Options

### A. Messaging only

Keep the single attempt, add distinct prints and a failure whisper,
no pre-checks, no re-invite. **Rate 6/10**: cheap, but "already in
group" and "party full" stay misdiagnosed, and the driver still has
no in-UI way to invite again.

### B. Pre-checks, honest reporting, manual re-invite, setting (recommended)

**Rate 8/10**: covers every detectable case with local checks, gives
the rider a whisper on failure, and puts a Re-invite button on
Accepted rows. No timed auto-retry, so no invite spam when a rider
is in combat; the combat deferral and the button are the retries.

### C. Full invite lifecycle

Persist invite state on the record, retry automatically on a timer,
correlate `CHAT_MSG_SYSTEM` results and re-invite on
`GROUP_ROSTER_UPDATE`. **Rate 4/10**: system lines are secret-prone
(the addon already treats them as untrustworthy in
`Core/Net/NotFound.lua`), retries risk invite spam, and persisted
state adds schema surface for a case the button already covers.
Declines are already visible to the inviter in chat, so correlating
them adds nothing the driver does not already see.

## Recommended design (Option B)

### Setting

- New `MuberDB.settings.autoInvite`, default `true`, sanitized in the
  same boolean list as the other switches. Old saves get `true` from
  the missing-value rule; no schema version change, no wire change.
- Behavior row, mage-only (only drivers invite), after the rune
  guard row, same checkbox geometry as the other switches.
- When off, accept still sends the terms whisper and prints
  "Accepted <name>; auto-invite is off, invite them manually."
  The Re-invite button stays available: it is an explicit manual
  action, not auto-invite.
- Label: "Invite the requester automatically when accepting".
  Tooltip: "Invite a rider to your party when you accept their
  request. With this off, accept still sends the terms whisper but
  no invite goes out; use the Invite button on the Accepted row to
  invite by hand. Casting remains manual."

### Invite attempt

- One checked attempt function returning an outcome:
  `invited`, `already`, `deferred`, `full`, `failed`. Pre-checks are
  guarded `pcall` calls: roster scan for the rider by `NameKey`
  against `partyN`/`raidN` names, and a party-full check that prefers
  `C_PartyInfo.IsPartyFull()` and falls back to
  `GetNumGroupMembers() >= 5` and not `IsInRaid()`. A failed or
  missing API reads as "unknown" and falls through to `InviteUnit`,
  matching the codebase's guarded-API rule.
- Combat deferral queues the checked attempt, not the raw call, and
  the flush reports the outcome with the same prints as an immediate
  attempt. The existing dedup key is kept.
- Outcome reporting in the accept callback: `already` prints that
  the rider is already in the group; `full` prints the party is full;
  `failed` keeps the generic wording; `invited` and `deferred` keep
  their current wording.
- Rider whisper on `full` and `failed` only, through the existing
  `ChatWhisper` (lockdown-gated, one per attempt, never in a loop):
  a short note that the invite did not go through and the driver
  will invite again. These are the only remaining `failed` causes:
  offline or not-found, rider in another party, or a server-side
  rejection (rider combat is not one). Wording lands with
  implementation; it is a new plain-chat template, so it joins the
  inventory in `docs/specs/MUB-155-real-whisper-messages.md` rather
  than pre-empting that decision.
- New service entry point `Services.InviteRider(request)` (Bookings
  implementation) for manual re-invites: validates the record is an
  incoming Accepted ride, runs the same checked attempt, prints and
  whispers the outcome. It ignores the `autoInvite` setting.

### Re-invite button

- Accepted rows get an `Invite` button (72x16 like its neighbours),
  chained after Complete and before Rate, so `showRatingControls`
  chains off it on Accepted rows. Tooltip: "Invite this rider to
  your party again". Hidden on Pending and Completed rows.
- Open sub-question for confirmation: show it on **all** Accepted
  rows (no new state, driver can see whether the rider left) or
  only after a failed or deferred attempt (needs invite state on
  the record). Recommendation: all Accepted rows, no state.

### Diagnostics

- A trigger applies (new failure surface the UI does not show), so
  `/muber debug` gains one line from a pure-read report: auto-invite
  on/off and failed invite attempts this session with the last
  reason. Counters live in `NS.State` and reset in
  `Database.Initialize`. Pinned by a test. No placeholder counters
  beyond this feature's own attempts.

### Harness

- `tests/harness_client.lua` currently records every `InviteUnit`
  call unconditionally and provides no group roster. Add guarded
  fakes: `GetNumGroupMembers`, `IsInRaid`, `UnitName` over
  `partyN`/`raidN` tokens, and a test setter for invite results
  (success, `false`, error). This is harness strictness for the
  failure modes, per the AGENTS.md rule that in-game crashes and
  silent misreads become harness tests, not just fixes.

### Test plan

- Setting defaults on, sanitizes corrupt values, toggling the
  checkbox writes `MuberDB.settings.autoInvite` and refresh syncs
  the check; the row builds for a Mage and not for a non-Mage.
- Auto-invite off: accept sends no invite and prints the manual
  wording. On: current behaviour preserved.
- Already in group: no `InviteUnit` call, "already in your group"
  print. Party full: no `InviteUnit` call, full print and rider
  whisper. Generic failure: failure print and rider whisper.
- Combat accept followed by `PLAYER_REGEN_ENABLED`: the flushed
  attempt reports its outcome (success and failure cases).
- Re-invite: works with auto-invite off, only on Accepted records,
  defers in combat.
- Bounds: `autoInviteCheck` disjoint and inside Settings content on
  both appearances; Accepted-row Invite button disjoint and inside
  the row, with Rate re-chained after it.

### In-game proof (maintainer, after implementation)

1. Accept while in combat, leave combat: invite fires and a print
   confirms it. Accept in combat and make the flushed attempt fail
   (party full): the failure print and whisper appear.
2. Accept a rider already in your party: no invite prompt, print
   says already in group, portal casts normally.
3. Fill the party to 5, accept: full print, rider whisper, then
   free a slot and use the Invite button: invite goes out.
4. Accept with auto-invite off: no invite, terms whisper still
   arrives; Invite button on the Accepted row invites by hand.
5. Rider in combat accepts the invite: it works, confirming the
   verified claim on this client. Rider declines: the driver sees
   the decline line in system chat, then Re-invites successfully.
6. Settings: the row appears for a Mage on Classic and Modern and
   every theme, with the footer still inside the window.

## Settings layout and room

Themes change colour and alpha only (`Core/Theme.lua:1-9`); geometry
is shared, so "all themes" reduces to Classic vs Modern appearance
(`Core/Layout.lua` `Geometry`: content height 644 Classic, 620
Modern; window 1280x720 both). Arithmetic from the `y` chain in
`UI/SettingsTab.lua:65-305`:

- Mage + Classic (worst case: request-sound picker and Classic
  background rows both present): the Modern-style card bottom lands
  at `y - 88 = -640`, 4px inside the 644px content height. The
  footer is two wrapped lines.
- Mage + Modern: card bottom `-612`, 8px inside the 620px content.
- Non-Mage (any appearance): the three mage-only rows are absent,
  leaving 84px of spare room.

A naive extra 28px row overflows both mage appearances, so the row
must reclaim exactly 28px. Options:

### L1. Reclaim in place (recommended)

Insert the row after rune guard. Reclaim 28px by: footer shortened
to fit one line (footer at `y - 48`, card bottom `y - 72`, saves
16), Appearance and Diagnostics top gaps 36 to 32 (saves 8), and
the 8px gap under Connect reduced to 4 (saves 4). The Behavior top
gap stays 36 and every row pitch stays 28, so the section rhythm
is untouched where it is most visible. **Rate 8/10**. The one-line
footer must be verified in-game; if it still wraps, the card
bottom reverts to `y - 88` and the 28px is reclaimed from the
Diagnostics bottom gap instead, at the cost of a tighter footer.

### L2. Second column beside the rune guard row

The Behavior labels use only the left 560px of a 1228px content
width, so the checkbox could sit at x 660 on the rune guard row's
line. Zero vertical cost on every appearance and theme. **Rate
5/10**: it breaks the single-column rhythm every other Behavior
row follows and reads as a stray control.

### L3. Compress pitches and gaps everywhere

Tighten the 28px row pitch or all section gaps to fund the row.
**Rate 4/10**: touches pinned spacing on every section for one
checkbox and degrades the tab for all classes.

### L4. Scrollable Settings

**Rate 3/10**: no precedent in the tab, a large build change for
one row.

Layout tests to update under L1: the pinned 36px Appearance and
Diagnostics gaps become 32, the first network line offset becomes
48, and a bounds test asserts `autoInviteCheck` plus the footer
stay inside the content on both appearances (the Modern card
bounds test already covers the card; Classic needs the footer
assertion).

## Decisions (user-confirmed)

1. Failure handling: **Option B**, with the roster scan covering the
   full 40-member raid roster, not just 5-man parties.
2. Re-invite button: **only after a failed or deferred attempt**,
   which requires invite state on the record (`inviteState`:
   `failed`, `deferred`, or `off` when auto-invite is disabled at
   accept time; cleared on a sent invite). A declined invite needs
   no state: the driver sees it in chat.
3. Settings layout: **scrollable Settings content** on both
   appearances using the shared `Widgets.CreateScrollBox` pair,
   instead of reclaiming space. The auto-invite row is a normal
   Behavior row; the scroll child is sized to the final extent, so
   future rows need no compression. The Modern card fits the scroll
   child (width `SETTINGS_WIDTH - 8`) rather than the viewport.

Implemented accordingly; the L1/L2 layout options below are superseded.
