# MUB-157: Invite from the right-click context menu, and Find right-click on the name only

## Requirement

- Add an "Invite" entry to the right-click whisper context menu on the
  Find (Request a Ride), Offer Rides, and Favorites tabs, inviting the
  character whose row was right-clicked.
- The invite must go to the display name in `First Last` form, never to
  the whisper address (`ZedArcher-Realm`), a concatenated key
  (`firstlast`), or a hyphenated form (`First-Last`).
- On Find, right-click must work only on the mage name, like Offer
  Rides and Favorites, not on the whole row. Left click on Find still
  selects the driver anywhere on the row.

## Grounded current behavior

- All three tabs share one menu: `Widgets.OpenWhisperContextMenu(owner,
  whisperName)` in `UI/Widgets.lua:64`, a native `MenuUtil` context
  menu with a single `Whisper` entry (`ChatFrameUtil.SendTell`).
- Find: `UI/FindRows.lua:66-68` opens it from the row's `OnClick` when
  the button is `RightButton`; the row registers both buttons and left
  click selects. Callers pass `listing.whisperAddress or listing.name`
  (`UI/FindTab.lua:532`).
- Offer Rides: `UI/PortalsRequests.lua:90-96` opens it from a
  transparent `nameButton` over the name glyphs only;
  `whisperName = request.rider` (the packet sender, `UI/PortalsRequests.lua:374`).
- Favorites: `UI/FavoritesTab.lua:127-133` opens it from the name
  button; `whisperName = state.whisperAddress or record.name`
  (`UI/FavoritesTab.lua:389`), and `state.whisperAddress` is the live
  listing's address, which may be `ZedArcher-Realm` form.
- Whisper addresses are not invite targets. The display names are
  `listing.name`, `record.name`, and `request.rider`. The existing
  invite path already invites by display name: `Bookings.InviteRider`
  invites `request.rider` through `InvitePlayer` (`Services/Bookings.lua:378`),
  which pre-filters already-grouped and full-party cases and defers
  during combat lockdown to `PLAYER_REGEN_ENABLED`. That path requires
  an Accepted incoming record, so a generic name-based invite is needed.
- `C_PartyInfo.InviteUnit(targetName)` is published on Forever, with
  the legacy `InviteUnit` global as fallback (`Services/Bookings.lua:166-172`).
- `Util.CleanPlayerName` (`Core/Util.lua:117`) accepts only exactly two
  space-separated letter parts, so it rejects `firstlast`, `First-Last`,
  and `TestA-Realm` while passing `First Last`.

## Design

- `Widgets.OpenWhisperContextMenu(owner, whisperName, inviteName)`:
  keep the `Whisper` entry first, unchanged. Add an `Invite` entry
  second only when `Util.CleanPlayerName(inviteName)` passes; the entry
  invites the cleaned display name. A missing or malformed invite name
  yields a Whisper-only menu, never a wrong invite.
- New `Bookings.InviteName(name)`, re-exported as
  `Services.InviteName(name)`: cleans the name the same way, then runs
  the existing checked `InvitePlayer` (already-in-group, party-full,
  combat deferral, guarded `C_PartyInfo.InviteUnit` / `InviteUnit`
  fallback) and prints the same outcome lines the manual re-invite
  uses. It carries no request record, so it registers no invite-failure
  check and sets no `inviteState`; it never whispers the target.
- Callers pass the display name separately from the whisper address:
  Find passes `row.driverName`, Offer Rides passes `request.rider`,
  Favorites passes `record.name`. Unused pooled rows clear the new
  invite field with the existing whisper field.
- Find rows gain a transparent `nameButton` over the name column
  (`NAME_COL_X`, `NAME_COL_WIDTH`, full row height): left click selects
  the driver, right click opens the context menu. The row itself
  registers left clicks only, so right-clicking the zone, portal
  cells, note, rating, or favorite column opens nothing.
- Debug surface: none. No wire kind, saved variable, state, timer,
  channel or whisper traffic, or new failure surface; the invite
  outcome prints through the existing chat-line pattern.

## Test plan

- `tests/ui_find_rows_test.lua`: right-clicking the row opens no
  menu; right-clicking the name button opens Whisper + Invite; Whisper
  targets `TestA-Realm`, Invite calls `InviteUnit` with `Test A`;
  without a whisper address both target the display name; left click
  on the row and on the name selects.
- `tests/ui_favorites_test.lua`: two entries, Whisper targets the
  live listing address, Invite targets `Zed Archer`.
- `tests/ui_portals_incoming_test.lua`: two entries, Invite targets
  the rider.
- `tests/context_menu_invite_test.lua`: `Services.InviteName` invites
  exactly `First Last`, rejects `First-Last`, `firstlast`, and
  `FirstLast-Realm` with no invite call, and defers in combat lockdown
  until `PLAYER_REGEN_ENABLED`.
- `tests/ui_bounds_test.lua`: the Find name button stays inside its
  row and is disjoint from the first portal cell and the favorite
  button.

## Gates

`lua5.1 tools/check.lua` and `lua5.1 tests/run.lua`. In-game proof:
right-click a Find driver by name (and confirm right-click elsewhere
on the row does nothing), a Favorite, and an Offer Rides rider; pick
Invite and confirm the party invite popup names the `First Last`
character, and that Whisper still preps the whisper address.
