# MUB-142: rider accept/decline alerts

Status: **awaiting confirmation**. Implemented on top of MUB-139
(0.20.1-beta.14); first playtest round found the decline default,
the picker layout and the pending badge art wrong, all fixed in the
follow-up round below.

## Requirement

A rider waiting on a request should hear when the driver answers and
see the wait on the minimap button, instead of only reading a chat
print. Accept and decline must sound different, and the alerts must
work for every class, not only Mages.

## Grounded current behavior

- The driver chimes on a new request only
  (`Services/Bookings.lua` `HandleIncomingRequest` calls
  `SoundsMod.PlayRequestSound()`). The rider side, `UpdateOutgoing`,
  only prints and refreshes; the driver clicking Accept/Decline is
  also silent (pinned by a settings test).
- `Services/Sounds.lua` gates every play on `Util.IsMage()`, and the
  Settings sound rows build only for Mages. Riders are any class.
- Accept and decline already ride distinct packets, `A` and `N`, and
  `UpdateOutgoing` only acts on a live `Pending` or `Queued` outgoing
  record; stale or spoofed replies are ignored silently. Every `N`,
  including `SendUnavailable` refusals, lands in the same branch.
- `UI/MinimapButton.lua` `Refresh()` is a no-op hook called from
  `UI:Refresh()` before that method's combat-lockdown deferral, so
  badge mutations need the `Util.CanMutateUI()` gate and an
  `Util.AfterCombat` deferral.
- MUB-139 shipped: completion kind `E` moves only an `Accepted`
  outgoing record to `Completed` (`HandleComplete`), protocol
  version 3, and Paid/Unpaid markers render from `paidAt` in the
  ride rows. `A` and `N` are untouched, so this ticket needs no
  wire change.

## Design (decided)

1. **Separate accept and decline kits, one master toggle.** New
   settings `responseSound` (default on), `acceptSoundKit`
   (default `IG_QUEST_LIST_COMPLETE`), `declineSoundKit`
   (default `IG_QUEST_LOG_ABANDON_QUEST`). All three sanitize like
   the existing request-sound fields.
2. **Quest-abandon default for decline.** The first cut used
   `IG_QUEST_CANCEL`, which playtest heard as a page turn. The
   grounded abandon sting is `IG_QUEST_LOG_ABANDON_QUEST`, played
   by Blizzard's `ABANDON_QUEST` dialog on `C_QuestLog.AbandonQuest()`
   (verified in the Forever UI source). It joins
   `Constants.RequestSounds` as "Quest Abandoned", so every picker
   offers it.
3. **Rider-only chime.** `Sounds.PlayResponseSound(status)` fires
   inside the matched branch of `UpdateOutgoing`, ungated by class.
   The driver gets no chime on clicking Accept/Decline. Every `N`
   alerts as a decline; unavailable refusals stay distinguished by
   the chat text only. The completion packet `E` gets no chime.
4. **Minimap badge, status-computed.** A badge texture centered on
   the minimap button: an amber `perks-clock` atlas at `BadgeSize`
   while any outgoing record is `Pending` or `Queued`; checkmark
   atlas, green, at `AcceptedBadgeSize` (20) while any is `Accepted`;
   hidden
   otherwise. The clock art is neutral grey with a transparent
   background, so the amber tint reads amber. The first cut drew a
   natively green clock at natural size in the corner, leaking
   past the button ring; the second cut used a solid fill, which
   kept the checkmark's oversized texture and covered the button.
   The current shape resets the size before drawing the clock,
   without `useAtlasSize`, and anchors it CENTER like the
   checkmark. `Refresh()` derives the state from
   `MuberDB.outgoing` each call, so `Completed` (MUB-139),
   `Cancelled`, `Declined` and `Expired` clear it automatically.
   Paid/Unpaid is never encoded in the badge. The tooltip lists
   pending and accepted counts.
5. **Settings for every class.** The `responseSound` row plus
   accept and decline kit pickers (each with a Play audition that
   works for non-Mages) build outside the Mage-only block. The
   pickers sit on indented subrows under the toggle, labelled
   `accepted:` and `declined:`.

## Wire and schema impact

- No wire change. `A` and `N` are unchanged; protocol version stays 3.
- Saved variables: three new additive `settings` fields with
  defaults, sanitized on load. Existing saves gain them.

## Test plan

- Two-client: rider hears the accept kit on `A` and the decline kit
  on `N`; a non-Mage rider hears both; the toggle off silences both;
  picked kits play instead of the defaults; a reply matching no live
  record stays silent; the driver hears nothing on Accept/Decline.
- Badge: hidden with no outgoing records; pending with a `Pending`
  record; accepted with an `Accepted` record; accepted wins over
  pending; hidden again after `Completed`, `Declined` and
  `Cancelled`.
- Settings: response row and both pickers exist for a Warrior and
  for a Mage; pickers persist and audition; defaults sanitize.

## Playtest round 1 (0.20.1-beta.14 seed build)

Confirmed: green checkmark for an accepted ride and the tooltip
counts. Failed: the decline default sounded like a page turn (fixed
to `IG_QUEST_LOG_ABANDON_QUEST`); the accept picker rode the toggle
row instead of sitting on an indented subrow (fixed, with
`accepted:` / `declined:` labels); the pending clock atlas leaked
the button ring (fixed to a solid amber dot). The report that the
badge and tooltip survived "emptying the list" and `/muber seed`
traced to the two lists: the completion flow empties `incoming`
(driver side), while the badge reads `outgoing`, and the seed's
outgoing set is exactly one `Pending` plus fifteen `Accepted`, so
the counts were correct. Section 32 now separates the two lists.

## Playtest round 2 (0.20.1-beta.14 seed build)

Confirmed: Settings subrows and the Quest Abandoned Play, the
accepted checkmark and tooltip counts, badge clearing on empty
outgoing and on re-seed, and the MUB-139 driver legs 4a to 4c.
Failed: the pending badge rendered as a square amber texture
covering the whole button. Root cause: the accepted checkmark
draws at its natural 30x29 atlas size, and the solid-fill pending
branch never reset the size. Fixed by drawing a transparent clock atlas at `BadgeSize` after
an explicit `SetSize`, without `useAtlasSize`; the harness now
models `SetAtlas` resizing so the regression test can see it.
Outstanding: pending clock re-proof, plus the blocked two-client
chime and non-Mage legs.

## Playtest round 3 (0.20.1-beta.14 seed build)

Failed: the pending clock sat in the corner instead of centered
like the checkmark, and read green-ish. Root causes: the badge
was anchored `TOPRIGHT` and the `clock-icon` art is natively
green, so the amber vertex tint still read green. Fixed by
centering the badge on the button and switching to the neutral
grey `perks-clock` art. Outstanding: pending badge re-proof,
plus the blocked two-client chime and non-Mage legs.

## Playtest round 4 (0.20.1-beta.14 seed build)

Confirmed: the pending clock, centered and amber. Failed: the
accepted checkmark drew at its natural 30x29 atlas size and
leaked top right past the border. Fixed by drawing both badges
at `BadgeSize` after an explicit `SetSize`, with `useAtlasSize`
off. Outstanding: checkmark re-proof, plus the blocked
two-client chime and non-Mage legs.

## Playtest round 5 (0.20.1-beta.14 seed build)

Confirmed: the checkmark at `BadgeSize` stays inside the border,
but reads too small. Fixed by giving the accepted badge its own
`AcceptedBadgeSize` of 20 while the pending clock stays at 14.

## Playtest round 6 (0.20.1-beta.14 seed build)

Confirmed: the checkmark at `AcceptedBadgeSize` (20), centered
and inside the ring, with the 1 pending, 1 accepted tooltip.
Every single-client section 32 row is now confirmed. Outstanding:
only the blocked two-client chime leg (switch-off silence and
restore) and the non-Mage rider leg, both needing a
whisper-capable second client.

## Gates

`lua5.1 tools/check.lua` and `lua5.1 tests/run.lua`.
In-game proof: combined MUB-139 + MUB-142 playtest, VERIFICATION
section 32.
