# Muber playtest issue specs

Per-issue requirement and design documents for the v0.11.0-beta.4 playtest
issue batch. Each file is self-contained: it records the requirement, the
grounded current behavior with file and line references, the root cause (once
confirmed), the design (decided, or options with a recommendation), and the
test plan. Implementation must not require re-analyzing the project.

Status vocabulary:

- `decided`: root cause confirmed and design fixed; implement as written.
- `open`: requirements grounded, but a design choice awaits the user
  (listed under "Open questions" in the file).
- `blocked`: waiting on information (for example the item 3 requirement,
  lost during checkpoint compaction; see below).

| Item | Title | Status | Decision | File |
| --- | --- | --- | --- | --- |
| 1 | Minimap button runtime error (SetVertexColor) | decided | SetAlpha on the button | `01-minimap-refresh-error.md` |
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
