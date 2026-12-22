# Decision log

Decisions made without the user present, per the `implement-unattended`
skill (`.agents/skills/implement-unattended/SKILL.md`). A working
surface, not an archive: it only holds unresolved decisions from the
current open cycle, and its normal state is the "No entries yet." footer
below. When the user confirms or declines an entry, its durable facts move
to `docs/specs/KNOWLEDGE.md` or the relevant spec and the entry moves to
the archive (`docs/archive/DECISIONS-history.md`); an unattended iteration
starts a fresh cycle.

Entries are appended at the bottom, oldest first, one per decision. Each
entry carries:

- **Decision:** what was chosen.
- **Alternatives:** the options considered, each with its 1-10 rating.
- **Why:** the grounding that decided it.
- **Revisit:** how the user can change or undo it later.

## 2026-12-22 - beta.4 playtest round batch (unattended run)

- Decision: the withdrawn MUB-12 leaves the tracker: its `ISSUES.md` row is
  deleted and the spec carries the withdrawal record, instead of keeping a
  row with a "withdrawn" status.
- Alternatives:
  - Keep the MUB-12 row with a "withdrawn" status: 6/10. Visible, but the
    tracker header says "Live issues only" and a withdrawn feature is not a
    live issue; the row would sit awaiting a confirmation that can never
    come.
  - Delete the row and mark the spec withdrawn (chosen): 8/10. Follows the
    tracker's own rule; the full record stays in git history and the spec
    header, which is where the issue workflow already sends resolved issues.
- Why: the `muber-issues` skill has no withdrawal convention, so the
  grounding fell to the tracker's own header rule and the existing
  resolve-and-leave pattern. The user's decision ("remove it entirely")
  makes the feature dead, not pending.
- Revisit: if the user wants the withdrawal visible in the tracker, re-add
  a one-line row pointing at the spec; the spec header already carries the
  full record.

## 2026-12-22 - CHANGELOG section placement for the batch (unattended run)

- Decision: the `## 0.14.0-beta.5` CHANGELOG section (covering MUB-39
  through MUB-43, including the MUB-39 breaking-wire note) rides the
  `chore(release): 0.14.0-beta.5` commit, not the feature batch commit.
- Alternatives:
  - Add a CHANGELOG entry with the feature batch commit (the
    `implement-unattended` skill's letter): 7/10. But there is no version
    heading to put it under yet, and the MUB-39/MUB-43 commits earlier in
    this cycle already shipped without one; an "Unreleased" heading has no
    precedent here.
  - Release-commit section per repo convention (chosen): 8/10. Every past
    release in this repo (e.g. `2c295c5` for 0.14.0-beta.4) added its
    section in the `chore(release)` commit, and the release skill's step 1
    places the section there too.
- Why: grounding order put repo conventions above the skill's letter here;
  the section content is identical either way and the workflow publishes it
  verbatim as the release body.
- Revisit: none needed; if the user prefers entries-at-change-time, later
  sessions can add draft sections under a version heading as work lands and
  the release commit only reorders them.

Resolved entries accumulate in `docs/archive/DECISIONS-history.md`; the
23 entries of the 2026-12-21 cycle are already there.