# Muber playtest issue specs

Index for the per-issue spec workflow used in playtest fix rounds. The
spec files for items 1-21 (the beta.4, beta.5, beta.6 and beta.7 rounds)
are all resolved and have been removed from the tree; they remain in git
history (`git log --oneline -- docs/specs/`). Decisions for resolved
items live in `CHANGELOG.md` and the shipped code; this README no longer
repeats them. What follows is everything a future spec iteration needs.

## Numbering

- Findings continue one item numbering across playtest rounds. The last
  issued item is 21 (beta.7 round); the next spec file is
  `22-<topic>.md`.
- The missing `03-*.md` is intentional: item 3 was informational (the
  network self-test "looked good"), not a bug. Do not fill the gap.

## Item 13 archive: the parked "never visible" not-found goal

Item 13 (bounded in v0.11.0-beta.7 via `NS.Network.SilentProbeLimit`)
parked its "never visible" goal at an engine-level wall. Durable facts:

- On WoW Forever the "No player named X" not-found line arrives with
  secret (unreadable) event arguments. Blizzard's chat-filter registry
  gates every filter callback behind `canaccessvalue` (shipped source
  `ChatFrameFilters.lua:112-124`), so no addon filter can match or hide
  such a line; the line renders anyway from the client-side event data.
  `ChatFrame_AddMessageEventFilter` inserts into the same registry, so
  there is no alternative registration surface.
- A stronger filter is impossible: Forever's `CHAT_MSG_ADDON` carries no
  guid and the client exposes no name-to-guid API.
- The only true "never visible" fix is upstream: the not-found line
  should be readable, or the whisper-to-unknown path should not fire for
  addon whispers. That is a report to the Forever client team.
- Proactive back-off (N silent probes, then a 5/15/60 min schedule) was
  rejected by the user as insufficient: it delays but does not eliminate
  the visible lines.
- Current bounded behavior: a trusted silent peer gets at most one probe
  per silent episode, then goes offline with reason `SILENT` and a
  five-minute cooldown; inbound traffic or rediscovery restores it with
  a fresh budget. The first line of an episode may still be visible.
- Full investigation, the branch-by-branch `/muber debug` revisit
  playbook, and the rejected design:
  `git show 59fd533:docs/specs/13-not-found-reprobe-storm.md`.

## Ground rules for spec work

- Both gates must pass before a spec counts as done:
  `lua5.1 tools/check.lua` and `lua5.1 tests/run.lua`.
- Every bug fix gets a regression test that fails before the fix
  (AGENTS.md testing rules).
- No em dashes in any new or edited Muber text; specs follow the same
  rule (`tools/check.lua` scans every `.md` file in the repo).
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