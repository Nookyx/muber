# MUB-142: rider accept/decline alerts

Status: **in progress**. Design decided; implementation on top of
MUB-139 (0.20.1-beta.14).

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
   (default `IG_QUEST_CANCEL`). All three sanitize like the
   existing request-sound fields.
2. **Failed-quest default for decline.** Forever's
   `SoundKitConstants` has no dedicated failed-quest kit in any
   flavor (checked with `wow_ui_grep`). `IG_QUEST_CANCEL` is the
   grounded quest-failure sting and joins `Constants.RequestSounds`
   as "Quest Failed", so every picker offers it.
3. **Rider-only chime.** `Sounds.PlayResponseSound(status)` fires
   inside the matched branch of `UpdateOutgoing`, ungated by class.
   The driver gets no chime on clicking Accept/Decline. Every `N`
   alerts as a decline; unavailable refusals stay distinguished by
   the chat text only. The completion packet `E` gets no chime.
4. **Minimap badge, status-computed.** A badge texture on the
   minimap button: clock atlas, amber, while any outgoing record
   is `Pending` or `Queued`; checkmark atlas, green, while any is
   `Accepted`; hidden otherwise. `Refresh()` derives the state from
   `MuberDB.outgoing` each call, so `Completed` (MUB-139),
   `Cancelled`, `Declined` and `Expired` clear it automatically.
   Paid/Unpaid is never encoded in the badge. The tooltip lists
   pending and accepted counts.
5. **Settings for every class.** The `responseSound` row plus
   accept and decline kit pickers (each with a Play audition that
   works for non-Mages) build outside the Mage-only block.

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

## Gates

`lua5.1 tools/check.lua` and `lua5.1 tests/run.lua`.
In-game proof: combined MUB-139 + MUB-142 playtest, VERIFICATION
section 32.
