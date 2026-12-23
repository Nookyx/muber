# MUB-59: rating stars throw a Lua error on click

## Requirement

The 2026-12-23 beta.6 playtest reports: clicking a rating star on the Find
tab throws a Lua error; the Favorites remove icon works. The error must not
occur, and if any refresh failure remains possible, it must be contained and
clearly attributed instead of surfacing from an unrelated control.

## Grounded current behavior (audit, 2026-12-23)

Every step of the star click path was audited; all of it is provably guarded:

1. `UI/FindTab.lua:401` - the star OnClick runs inside `Widgets.SafeClick`
   (`UI/Widgets.lua:17`), a pcall wrapper that prints
   "That action failed: <err>" instead of surfacing a Lua error.
2. `Services/PortalServices.lua:690` `SendReview` - validates the rating
   (1-5 integer), scans `MuberDB.outgoing` with the Accepted+unreviewed
   predicate, and returns false (printing a normal line) when there is
   nothing to rate.
3. `Core/Protocol.lua:23` `Pack` / `CleanField` - every field passes through
   `UtilMod.Plain` + `tostring` + gsub cleaning; `table.concat` only ever
   sees strings. Exception-free by construction.
4. `Core/Net/Transport.lua` `SendWhisper` -> `Enqueue` -> `FlushQueue` ->
   `Transmit` -> `SendRaw` - target validated, queue bounded,
   `SendAddonMessage` wrapped in pcall, combat/chat-lockdown deferred,
   CHAT_LOCKED and throttle results handled. No reachable throw.
5. `Util.ShortName` / `Util.NameKey` / `Util.FactionCode` / `Util.RealmName`
   - all nil-safe and pcall-guarded against the live identity APIs.
6. `UI/FindTab.lua:434` `RefreshFind`, `UI/FavoritesTab.lua:119`
   `RefreshFavorites`, `UI/StatsTab.lua:92` `RefreshStats` - defensive reads
   for every shape the VERIFICATION.md section 16 seeds and the live DB can
   hold (`or {}` guards, `tonumber` on read, `portal and portal.name or`
   fallbacks).
7. The bundled art: `Media/Star.tga` and `Media/Remove.tga` are byte-verified
   identical valid type-2 32-bit uncompressed TGAs (exact header layout,
   descriptor 0x08, pixel-data size = width*height*4 + 18 for both), and
   both ship in the published `Muber-0.15.0-beta.6.zip`. The remove icon
   renders in game, so the star texture loads too. A missing texture would
   be silent anyway, never a Lua error.
8. The offline test suite exercises the full flow (book, accept, click star
   4, driver folds the review) and passes: `tests/ui_find_reviews_test.lua`.

Conclusion: no reachable Lua error exists in the star click path as shipped
in beta.6. The reported error is therefore either environmental (another
addon, a stale install) or a tab-refresh failure surfacing through whatever
control happened to call `UI:Refresh()` - the star click is one of the few
user actions that triggers a full refresh synchronously.

## Root cause (partially grounded)

The surfacing mechanism is grounded in `UI/MainFrame.lua:122` `UI:Refresh()`:
it pcall-guards the minimap button refresh - the comment there records that
"a SetVertexColor error once took the location label down with it" - but it
calls `RefreshBadge()` and the active tab's refresh (`RefreshFind` and
friends) bare. Any throw inside a tab refresh therefore propagates to the
caller: inside a mutator's SafeClick it prints as "That action failed:
<refresh error>", misattributed to the clicked control; inside an event
handler it surfaces at the Muber.lua boundary. Neither attributes the error
to the tab that actually failed.

The specific data shape that would make a beta.6 tab refresh throw was not
found in the audit; the per-city rows, the listing reads and the seed shapes
are all guarded.

## Design (decided)

Harden `UI:Refresh()` so one tab's failure can never abort the panel or
surface from an unrelated action:

- pcall `RefreshBadge()` and the active-tab refresh inside `UI:Refresh()`,
  mirroring the existing minimap pcall.
- On failure, print one diagnostic line naming the tab and the error
  ("Muber's <Tab> tab refresh failed: <err>"), so a future report is
  attributed to the tab, not the control the user clicked.
- Keep the failure non-fatal: the remaining refreshes (none in the current
  dispatch, but the guard must not skip state the next refresh needs) and
  all state mutations stay intact; the next refresh retries.

This is containment plus attribution, not a root-cause fix for an error that
cannot be grounded offline. If the user's error recurs, the exact text plus
`/muber debug` identifies the failing refresh in one report.

## Test plan

- Regression test (fails before the fix): simulate a throwing tab refresh
  (temporarily replace the active tab's refresh method in the test world),
  trigger a mutator that refreshes (e.g. click a rating star on a seeded
  accepted ride), and assert:
  - the rating still completes (state mutates, review rides on),
  - no "That action failed" line is printed,
  - the tab-attributed diagnostic line prints instead.
- Existing star tests (MUB-35/47/58) keep passing unchanged.

## Gates

- `lua5.1 tools/check.lua` and `lua5.1 tests/run.lua` green.
- `wow_lua_lint` clean on the changed files (flavor forever).