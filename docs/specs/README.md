# MuberX issue workflow

Overview of how issues (new features, bugs, and design questions) are
handled. The full method is the `muberx-issues` agent skill
(`.agents/skills/muberx-issues/SKILL.md`); AGENTS.md applies in full.

- Every filed issue gets a unique ticket id (sequential, of the form
  `MUB-<number>`) that the agent assigns. Ids are the primary key: never
  reused, and never taken from the numbering of a list the issue arrived
  in, so those numbers stay free for reuse. Ticket ids belong in this
  directory's tracking files only, never in code or other docs.
- Live issues and their status are tracked in `ISSUES.md` in this directory,
  and only there. An issue leaves the tracker when the user confirms it is
  resolved; nothing is closed on the agent's own judgment.
- An issue that needs analysis gets a spec file here,
  `MUB-<id>-<topic>.md`, holding the full analysis; the tracker links to it.
  Simple issues live in the tracker row alone.
- On confirmation the row and the spec file leave the tree: durable facts
  move to `KNOWLEDGE.md` in this directory, shipped behavior to
  `CHANGELOG.md` at the repository root, and the full record stays in git
  history.

## Not-found correlation

The "never visible" not-found goal is in progress: field data showed
the lines are plain and matchable, and the correlation fix shipped
with split mismatch diagnostics. Its durable facts and the rejected
designs live in `KNOWLEDGE.md`.

`docs/` is dev-only (listed under `ignore:` in `.pkgmeta`), so none of this
ships.