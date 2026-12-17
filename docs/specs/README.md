# Muber playtest issue specs

Index for the per-issue spec workflow used in playtest fix rounds. The
spec files for items 1-21 (the beta.4, beta.5, beta.6 and beta.7 rounds)
are all resolved and have been removed from the tree; they remain in git
history (`git log --oneline -- docs/specs/`). Decisions for resolved
items live in `CHANGELOG.md` and the shipped code; this README no longer
repeats them. Grounded facts that must be retained (platform quirks,
parked goals, and why) live in `KNOWLEDGE.md`; keep that file compact.
What follows is everything a future spec iteration needs.

## Numbering

- Findings continue one item numbering across playtest rounds. The last
  issued item is 21 (beta.7 round); the next spec file is
  `22-<topic>.md`.
- The missing `03-*.md` is intentional: item 3 was informational (the
  network self-test "looked good"), not a bug. Do not fill the gap.

## Ground rules for spec work

- Both gates must pass before a spec counts as done:
  `lua5.1 tools/check.lua` and `lua5.1 tests/run.lua`.
- Every bug fix gets a regression test that fails before the fix
  (AGENTS.md testing rules).
- No em dashes in any new or edited Muber text (AGENTS.md hard rule 12);
  specs follow the same rule.
- `docs/` is dev-only: it is listed under `ignore:` in `.pkgmeta`, so it
  never ships.

## Spec file conventions

- One file per item: `docs/specs/<NN>-<topic>.md`, two-digit number.
- Self-contained: requirement, grounded current behavior with file and
  line references, root cause (once confirmed), design (decided, or
  options with a recommendation and a rate), test plan, gates.
  Implementation must not require re-analyzing the project.
- Status vocabulary: `decided` (design fixed, implement as written),
  `open` (a design choice awaits the user, listed under "Open
  questions"), `blocked` (waiting on information).