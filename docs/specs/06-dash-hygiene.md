# Item 6: Em dash hygiene

Status: decided. Mechanical; no design choice.

## Requirement

Remove ALL em dashes (U+2014) from everything that ships or is
maintained in this repository: addon text, `.toc`, README, and docs. Use a
normal hyphen (`-`) or rephrase where a hyphen reads wrong.

## Scope (grounded inventory)

Files containing U+2014 (count of lines, excluding `.git/` and `dist/`):

- `UI/MainFrame.lua`: 8
- `Core/Commands.lua`: 7
- `README.md`: 8
- `VERIFICATION.md`: 7
- `UI/MinimapButton.lua`: 2
- `tools/package.lua`: 1 (a code comment, line 6)

Explicitly EXCLUDED (decision):

- `.agents/skills/muber-addon-workflow/references/**` (5 files, 17 lines):
  copied verbatim from an external project with attribution; changing them
  breaks the verbatim promise.
- `.agents/skills/muber-release/SKILL.md` and
  `.agents/skills/muber-addon-workflow/SKILL.md`: these are maintained in
  this repo, not verbatim copies. DECISION: include them (the user said
  "everywhere" and they are repo-maintained text). The `references/`
  subfolder stays excluded (verbatim copies with attribution).
- `dist/*.zip`: generated artifacts, never edited; rebuilt at release.
- `Muber.toc`: no em dashes found (verified).

## Design (decided)

1. Replace U+2014 with `-` in all in-scope files. Check each replacement
   reads correctly in context (e.g. `"Destination: Darnassus - 5g"`;
   sentence dashes become `-` or `; ` where a hyphen would be wrong).
2. The new spec files under `docs/specs/` must also contain no em dashes
   (self-imposed rule; verified at write time).
3. Add a guard so this never regresses: extend `tools/check.lua` with an
   em-dash scan over the in-scope files (skip `.agents/skills/**/references/`,
   `dist/`, `.git/`). Fails the gate on any U+2014 found. This is cheap and
   makes the rule permanent.

## Test plan

- `tools/check.lua` new scan: run it after the sweep; it must pass.
- Add a temporary U+2014 to a scanned file in a scratch copy to prove the scan
  fails (manual verification; the scan itself is the gate).

## Out of scope

- En dashes (`–`) and minus signs (`−`): not requested. If found, report,
  do not change.
- The `▾` dropdown glyph and other non-ASCII punctuation: not em dashes,
  keep.

## Gates

`lua5.1 tools/check.lua` and `lua5.1 tests/run.lua` must both pass.