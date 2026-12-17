# Muber playtest issue specs

Per-issue requirement and design documents for the v0.11.0-beta.4 playtest
issue batch (items 1-12), the v0.11.0-beta.5 playtest issue batch (items
13-18), and the v0.11.0-beta.7 fix batch (items 19-21, plus the resumed
items 13 and 17). Each file is self-contained: it records the requirement,
the grounded current behavior with file and line references, the root cause
(once confirmed), the design (decided, or options with a recommendation),
and the test plan. Implementation must not require re-analyzing the
project.

Status vocabulary:

- `decided`: root cause confirmed and design fixed; implement as written.
- `open`: requirements grounded, but a design choice awaits the user
  (listed under "Open questions" in the file).
- `blocked`: waiting on information (for example the item 3 requirement,
  lost during checkpoint compaction; see below).

| Item | Title | Status | Decision | File |
| --- | --- | --- | --- | --- |
| 1 | Minimap button runtime error (SetVertexColor) | decided (dimming superseded by 16) | SetAlpha on the button; dimming removed by item 16 | `01-minimap-refresh-error.md` |
| 2 | "No player named ..." chat lines | decided | Bug: harden suppression + diagnostics | `02-not-found-suppression.md` |
| 3 | Network self-test looks good | resolved | Informational; nothing to do | this file |
| 4 | "Available Mages" list scaling | decided | Scrollable list | `04-mage-list-scaling.md` |
| 5 | Accept/Decline button group purpose | decided | Move to a Requests section | `05-request-row-buttons.md` |
| 6 | Em dash hygiene | decided | Sweep + check.lua scan; SKILL.md in, references/ out | `06-dash-hygiene.md` |
| 7 | "Location: Unknown" in Thunder Bluff | decided | Cascade test + refresh hardening | `07-location-unknown.md` |
| 8 | Portal button hover font jump | decided | SetHighlightFontObject on portal buttons | `08-portal-hover-font.md` |
| 9 | Minimap button position and grouping | decided | Drag + per-char save + LibDBIcon grouping | `09-minimap-position.md` |
| 10 | AddOns menu icon | decided | Game-shipped inv_12_mage_portal | `10-addon-icon.md` |
| 11 | AddOns menu category | decided | Mage Services | `11-addon-category.md` |
| 12 | Version display suffix | decided | Show suffix in TOC during betas | `12-version-display.md` |
| 13 | Unresponsive peers re-probed every 60s | decided | Option B: park never-visible, bound storm via SilentProbeLimit; `/muber debug` counter fix | `13-not-found-reprobe-storm.md` |
| 14 | Main frame strata too low | decided | `SetFrameStrata("HIGH")` | `14-main-frame-strata.md` |
| 15 | Minimap button strata too low | decided | LibDBIcon recipe (MEDIUM + level 8) on the own-button path | `15-minimap-button-strata.md` |
| 16 | Minimap icon must always be 100% visible | decided | Remove alpha dimming entirely (supersedes item 1) | `16-minimap-icon-always-visible.md` |
| 17 | Minimap icon invisible in manager addon | decided | Manager is MinimapButtonButton; name the own button `MuberMinimapButton` | `17-minimap-manager-invisible.md` |
| 18 | Portal services layout holes | decided | Own-faction-only compact grid; price section up 32px | `18-portal-services-layout.md` |
| 19 | Unlearned portal button label overflows | decided | Grey `Name (unlearned)` label, stay enabled, dynamic tooltip | `19-portal-button-label.md` |
| 20 | Addon list shows no icon | decided | `## IconAtlas: portalblue` replaces the unresolvable IconTexture | `20-addon-list-icon.md` |
| 21 | Offering and requests must be Mage-only | decided | Build-time `IsMage()` branch hides the right column for non-mages | `21-mage-only-ui.md` |

## Decision log (user, this session)

- Item 2 trigger: the not-found lines appeared right after login with no
  manual whispers, so this is a suppression bug, not a policy change.
- Item 1 dim method: `SetAlpha` on the button (not `GetNormalTexture():
  SetVertexColor`).
- Item 4: scrollable list.
- Item 5: move Accept/Decline into a dedicated Requests section.
- Item 9: draggable, per-character saved position, plus optional
  type-guarded LibDBIcon grouping.
- Item 10: game-shipped `inv_12_mage_portal` icon.
- Item 11: category `Mage Services`.
- Item 12: carry the prerelease suffix in the TOC and `NS.Version` during
  betas; drop it for the final release.
- Item 3: informational only ("network self test looks good"); nothing to
  do. No spec file, no code change.

## Decision log (v0.11.0-beta.5 playtest batch)

- Numbering: the beta.5 findings continue the existing item numbering as
  items 13-18 (the user restarted at 1 in the report; the README table is
  the source of truth).
- Item 16: the minimap icon must always be 100% visible; the "not offering"
  alpha dimming is removed entirely. This supersedes the item 1 dimming
  decision (the item 1 root-cause fix itself stays valid as history).
- Item 13: requirement changed this round - the failed whisper messages must
  never be visible at all; back-off is rejected because it would only delay
  how often they are seen. The canaccessvalue gate in Blizzard's filter
  registry is confirmed (ChatFrameFilters.lua:112-124), so a secret-argument
  line cannot be suppressed addon-side. Item is parked per the user's
  instruction; the beta.6 round lands the `secretNotFoundSuspected`
  correlation diagnostic, and the user's `/muber debug` output decides the
  remaining branches (investigation plan in the spec).
- Item 14: decided - main frame strata `HIGH` (option A).
- Item 15: decided - the LibDBIcon recipe (`SetFrameStrata("MEDIUM")` +
  `SetFrameLevel(8)`) on the own-button path only; when LibDBIcon is present
  the library's own recipe governs.
- Item 16: decided - alpha dimming removed entirely; the icon is always 100%
  visible.
- Item 17: blocked on the identity of the user's minimap-button manager
  addon ("minimapbuttonbutton addon" as written); the diagnostics fix
  (minimap status in `/muber debug`, recorded registration errors) can land
  regardless but awaits the user's approval (spec open question 3).
  (Superseded this round: the manager is MinimapButtonButton and the fix is
  decided; see the beta.7 log below.)
- Item 18: decided - own-faction-only compact grid (option A) and the price
  section moves up 32px, with everything below the grid shifting up by the
  same amount so the right column stays contiguous.

## Decision log (v0.11.0-beta.7 fix batch)

- Numbering: the beta.7 findings continue as items 19-21; items 13 and 17
  were resumed and unblocked this round.
- Item 13: the user chose option B - park the "never visible" goal (the
  canaccessvalue gate makes secret lines unhidable addon-side, and Forever
  exposes no guid or name-to-guid API to build a stronger filter) and bound
  the storm instead. Design: `NS.Network.SilentProbeLimit = 1`; trusted
  (contact/direct) peers that hit the cap are marked offline by Discovery
  instead of re-probed, dropping the visible storm to at most one line per
  silent episode; inbound traffic re-establishes the peer. Plus the
  `/muber debug` counter placement fix (the beta.6 counters only printed
  via the Network Test button).
- Item 17: the manager addon is MinimapButtonButton (MBB), identified by
  reading its source for research. MBB's collection predicate requires a
  non-nil `frame:GetName()`; Muber's own button is unnamed. Fix: name the
  frame `MuberMinimapButton`. The beta.6-era diagnostics plan is dropped as
  unnecessary.
- Item 19: decided - grey `Name (unlearned)` label, button stays enabled,
  dynamic tooltip per learned state. `SetMotionScriptsWhileAllowed` does
  not exist on Forever, so a disabled button cannot show a tooltip at all.
- Item 20: decided - `## IconAtlas: portalblue` replaces
  `## IconTexture: Interface\Icons\inv_12_mage_portal`. The atlas is
  verified in Forever's atlas index; the texture path is not verifiable on
  Forever and does not render in the playtest. Supersedes item 10's icon
  choice; item 11's category decision is unaffected.
- Item 21: decided - build-time `IsMage()` branch in `UI:Show()`; non-mages
  get no right column (services header, portal grid, price section,
  separator, Requests title, request rows) and a note label in its place.
  The request side (Available Mages, destination/tip, Request Portal), the
  Go Online button and the footer stay for everyone. `Services.SetOnline`
  already guards non-mages; only the Go Online tooltip becomes class-aware.

## Item 3

Resolved by the user: item 3 was informational ("network self test looks
good"), not a bug. There is nothing to implement and no spec file for it.
The numbering gap (no `03-*.md`) is intentional.

## Ground rules for these specs

- Both gates must pass before any of these changes counts as done:
  `lua5.1 tools/check.lua` and `lua5.1 tests/run.lua`.
- Every bug fix gets a regression test that fails before the fix
  (AGENTS.md testing rules).
- No em dashes in any new or edited Muber text (item 6); these specs follow
  the same rule.
- `docs/` is dev-only: it is listed under `ignore:` in `.pkgmeta` so it never
  ships.
