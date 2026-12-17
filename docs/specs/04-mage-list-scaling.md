# Item 4: "Available Mages" list scaling

Status: decided. The user chose Option A (scrollable list).

## Requirement

The "Available Mages" list currently shows at most 7 rows
(`MaxVisibleMages = 7`, `Core/Constants.lua`). The user wants it to handle
any count: 1, 13, 37, 50, 100, more.

## Current behavior (grounded)

- `UI/MainFrame.lua:137-162`: `UI:Refresh()` iterates
  `NS.PortalServices.Listings()`; rows are pre-created pool buttons
  (`rowPool`), and only the first `MaxVisibleMages` entries get shown.
  Listings beyond 7 are silently invisible.
- The frame has a fixed size; rows are stacked below the status line.
- There is no scroll mechanism anywhere in the UI today.

## Options

### Option A: Fixed frame + scroll area (recommended)

Wrap the mage rows in a scrollable child frame (Forever has
`ScrollFrameTemplate` / `ScrollBox` templates; Blizzard's own addon list uses
the tree pattern). Rows pool as today; the scroll area shows as many as fit
and the user scrolls for the rest.

- Pros: fixed frame size, works for any count, standard client idiom, no
  per-row art needed.
- Cons: more code than a cap bump; scroll interaction must be tested in the
  harness (scroll offsets are easy to fake); combat-lockdown rules must be
  respected for frame creation (create the scroll area at init, outside
  lockdown, like the rest of the UI).

### Option B: Raise the cap

Change `MaxVisibleMages` to a larger number (e.g. 50) and grow the frame.

- Pros: trivial.
- Cons: not "any count" (user said 100+); a very tall frame covers the game
  world and may exceed screen height; the user explicitly asked for
  unbounded handling, so this likely fails the requirement.

### Option C: Sort and paginate

Keep 7 visible rows, add page arrows.

- Pros: small frame.
- Cons: pagination is more clicks and more UI than scrolling; no standard
  template benefit; feels worse than A for 13-37 entries.

## Recommendation

Option A. Rate against goals: A 8/10 (right-sized, standard, testable),
B 3/10 (does not meet "any count"), C 5/10 (workable but non-standard).

## Decision (user, this session)

Option A (scrollable list). No search/filter (not requested); row content
unchanged (name, destination, price).

## Test plan (once decided)

- Harness: fake scroll frame support (SetVerticalScroll/GetVerticalScroll or
  the template's API subset actually used).
- Tests: 1 listing, 7, 8, 50, 100+ listings; assert all listings are
  reachable (row pool covers them; scroll offset reveals the last one).
- Fails-before-fix: with the 7-cap still in place, the 8-listing test
  asserts a visible 8th row and fails.

## Out of scope

- Item 5 (request row buttons) touches the same region of
  `UI/MainFrame.lua`; coordinate the edits.
- Item 7's refresh chain must be fixed first (item 1), otherwise the list
  never renders at all in the game.

## Gates

`lua5.1 tools/check.lua` and `lua5.1 tests/run.lua` must both pass.