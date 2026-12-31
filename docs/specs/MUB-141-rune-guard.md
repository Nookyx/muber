# MUB-141: rune-aware offering guard

Status: **awaiting confirmation**. Design decided (Option A, soft runtime
pause, with the presentation leans) and implemented per this spec,
tested offline. Shipped in 0.20.1-beta.11. Single-client legs confirmed
in-game (header rune count live, Settings opt-out present, default on,
tooltip complete, persistence across /reload). Outstanding: the core
warn/pause/resume legs need a Mage with a learned portal; see
`docs/VERIFICATION.md` section 30.

## Requirement

A Portal cast consumes one Rune of Portals (item 17032). A Mage driver
advertising portals with no runes takes requests they cannot fulfill.
The guard pauses portal advertising when the bag holds zero runes,
warns at low counts, and resumes automatically when runes return.
Riders are unaffected except that the driver stops advertising (and
new requests are refused) while paused. Network presence is never
paused: the driver stays a discoverable peer, only portal advertising
stops. Existing pending and accepted bookings are never cancelled by
the guard.

## Grounded current behavior

- The rune count is display-only. `RuneInfo` in `UI/OfferRidesTab.lua:54-71`
  reads `C_Item.GetItemCount` (id 17032, `Core/Constants.lua:206`)
  guarded, and `RefreshOfferRides` (`UI/OfferRidesTab.lua:602-620`) tiers the
  header count red at 0, gold at 1-3, white at 4+.
- `Services.SetOnline` (`Services/PortalServices.lua:205-242`) gates
  advertising only on being a Mage with an enabled, learned portal.
  `Beacons.IsOnlineProvider` (`Core/Net/Beacons.lua:40-42`) gates every
  beacon on `MuberXDB.online`, Mage, and enabled portals.
- Incoming requests are refused only on faction, portal availability,
  and `not MuberXDB.online` (`Services/Bookings.lua:118-126`).
  `Bookings.ReplyToRequest` has no online gate, so accepting an
  existing request works regardless of advertising state.
- No `BAG_UPDATE` handler exists; `Muber.lua:7-14` registers the event
  list. `MuberXDB.online` is forced false on every login
  (`Core/Database.lua:164`), so offering always starts by an explicit
  action after login.
- Settings switches live in `MuberXDB.settings`, sanitized as booleans
  in `Core/Database.lua:70-73` and built as `UICheckButtonTemplate`
  rows in the Behavior section of `UI/SettingsTab.lua`.
- The status line is `portalStateLabel`, built at `UI/OfferRidesTab.lua:135`
  with width 400 and `GameFontNormal`. Its longest existing branch,
  the no-learned-portals hint, is 59 visible characters.

## Decided design

### State

- Runtime-only guard state in `Services`: a paused flag and the last
  rune band (`high` > 3, `low` 1-3, `zero`). Nothing is saved; the only
  persisted addition is `MuberXDB.settings.runeGuard`, default true,
  sanitized with the other boolean switches.
- One shared count reader, `Services.RuneCount()`, guarded exactly like
  `RuneInfo` (pcall, `Util.Plain`, missing API reads 0 for display).
  The guard distinguishes an unreadable API (no `C_Item.GetItemCount`)
  from a genuine zero: unreadable leaves the flag and band unchanged.
  The header keeps reading through the same helper.

### Evaluation

`Services.EvaluateRuneGuard()` is called from `BAG_UPDATE` (new event
in `Muber.lua`), from `Services.SetOnline(true)` after `online` is
set, from `RefreshAfterLogin`, and from the Settings opt-out handler.

- Guard off, not a Mage, not online, or no enabled portals: clear the
  paused flag, reset the band, and (when resuming from a guard pause
  via the opt-out) re-broadcast the listing.
- Count 0: set the paused flag. On the transition into zero, send an
  offline beacon immediately (so peers drop the listing at once
  instead of waiting out the listing TTL) and print the zero warning:
  advertising is paused, new requests will be refused, and it
  auto-resumes when runes return. Starting offering at zero takes the
  same path: `online` is set (intent), but no beacon goes out.
- Count 1-3: clear the paused flag (resuming from zero re-broadcasts
  and prints the resume line). On entering the low band from high or
  from first evaluation, print the low warning once. Entering low
  from zero prints only the resume line.
- Count 4+: clear the paused flag; silent. Transitions are the only
  print triggers, so `BAG_UPDATE` bursts never spam.

### Gates

- `Beacons.IsOnlineProvider` and `Services.BroadcastListing` refuse
  while paused (this covers the periodic tick, query replies, and
  every explicit re-broadcast).
- `Bookings.HandleIncomingRequest` refuses a new request while paused
  with the existing unavailable reply (`SendUnavailable`, no new
  packet kind, no wire change).
- `ReplyToRequest` is deliberately not gated: existing bookings
  survive a pause.

### UI

- `RefreshOfferRides` shows `Portal Service: PAUSED - no Rune of Portals`
  while `online` and paused, taking precedence over the OFFERING
  line. The button still reads Stop offering: intent is still on.
- Fit: the paused line is 43 visible characters and the longest
  existing state line is 59. The label is widened from 400 to 600px
  and `SetWordWrap(false)` is set at build time, giving over 10px per
  character for the worst branch (the rating-label precedent sizes
  at 10px/char). The label ends at x 612, well clear of the rune
  block pinned to the right margin.
- Settings: a Behavior-section checkbox, `runeGuard`, mage-only
  (it governs advertising), labeled for the pause and with a tooltip
  explaining the low warning, the zero pause, auto-resume, and that
  presence is unaffected. Toggling calls `EvaluateRuneGuard`.

### Warnings (exact intent, wording in code)

- Low (1-3): `Low on Runes of Portals: N left. Offering continues, but
  it pauses automatically at zero.`
- Zero: `Out of Runes of Portals: portal advertising is paused and new
  requests will be refused. It resumes automatically when you buy
  more Runes of Portals.`
- Resume: `Runes of Portals restocked: portal advertising resumed.`

## Test plan

New `tests/rune_guard_test.lua`, through the module boundary:

1. Starting offering at zero pauses, prints the zero warning, keeps
   `online` true, and sends no listing beacon; the state label reads
   PAUSED.
2. `BAG_UPDATE` 5 -> 2 prints the low warning once (repeated events
   do not re-print); 2 -> 0 pauses and prints the zero warning;
   0 -> 1 resumes, prints the resume line, and re-broadcasts.
3. With the guard off, zero runes does not pause and no warning prints;
   turning the opt-out on while paused resumes.
4. While paused, `BroadcastListing` refuses and a new incoming
   request is refused as unavailable; an existing New request can
   still be accepted.
5. The Settings checkbox exists, defaults on, sanitizes, and toggling
   it re-evaluates.
6. The status label is `wordWrap = false`, wide enough arithmetically
   for the paused line at 10px/char, and the paused state text fits
   inside that budget.

In-game proof (maintainer): a Mage with a learned portal, stockpiled
runes down to zero, observing the warnings, the PAUSED label, and
auto-resume on restock; plus a second client seeing the listing
disappear and return.

## Gates

`lua5.1 tools/check.lua` and `lua5.1 tests/run.lua` (full suite).
No wire or protocol change; the saved-variable addition is one
defaulted boolean, sanitized on load.
