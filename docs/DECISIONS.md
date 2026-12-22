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

## 2026-12-22 - context-optimizations: work directly on main
- Decision: the audit-optimization series (items #1, #3, #4, #7-#14) lands as sequential commits on main, closed by a 0.15.0-beta.4 release.
- Alternatives: a dedicated feature branch merged later (7/10); continuing on analysis/pseudo-feature-join-leave-move (3/10).
- Why: the implement-unattended pre-check requires a clean main; the series is one logical stream; the analysis branch stays local per the user's decision; beta.4 was never published, so the number is free.
- Revisit: reset main to origin/main (00251fb) and cherry-pick what to keep; every commit is independently revertable.

## 2026-12-22 - context-optimizations: no MUB ticket ceremony
- Decision: no MUB tickets filed for this internal series; items are tracked in the task WORKING file and commit messages.
- Alternatives: one MUB ticket per item (6/10).
- Why: the user gave a direct list from the audit; the items are internal quality work, not user-filed issues; the pseudo-feature run set the no-ceremony precedent by user decision.
- Revisit: file tickets retroactively if the user wants tracker rows.

## 2026-12-22 - context-optimizations: sequential in-session execution, no sub-agent delegation
- Decision: execute every item sequentially in this session.
- Alternatives: delegate the ui_test split to a sub-agent in parallel (6/10).
- Why: parallel commits to main race the git index and half-done sub-agent edits would poison gate runs; the 192K window with 48K keep plus the WORKING-file discipline absorbs the context load.
- Revisit: none needed; process choice only.

## 2026-12-22 - context-optimizations: no per-item CHANGELOG entries
- Decision: no CHANGELOG entries per item; the 0.15.0-beta.4 release section summarizes the series, labeled internal.
- Alternatives: a CHANGELOG bullet per item (4/10).
- Why: the repo rule updates the CHANGELOG "when behavior changes"; every item is refactor, docs, or steering with identical behavior; the 0.11.0-beta.8 internal-label precedent covers docs-only releases.
- Revisit: add entries if the user wants per-item history in the CHANGELOG.

## 2026-12-22 - context-optimizations: skip loading muber-addon-workflow
- Decision: do not load the muber-addon-workflow skill for this series.
- Alternatives: load it (5/10).
- Why: the series has no bug fixes, so its failing-test-first procedure does not apply; the unattended contract plus both gates cover the procedure; the skill load costs about 13K tokens.
- Revisit: load it if a fix round becomes necessary mid-series.

## 2026-12-22 - context-optimizations: prior-cycle entries archive at the cycle boundary
- Decision: the fourteen pre-cycle 2026-12-22 entries moved to docs/archive/DECISIONS-history.md under a dated heading when this iteration started, explicitly marked awaiting the user's verdict; the live log keeps only this cycle's entries, and the implement-unattended lifecycle codifies the cycle-bound move.
- Alternatives: keep earlier-cycle entries in place until verdict (5/10: the live log grows to 21 KB and every session re-reads it); delete them (2/10: loses the audit trail before any verdict).
- Why: the DECISIONS.md intro already defines the live file as holding the current open cycle's unresolved decisions; audit item #10 quantifies 21K to 8K; the archive keeps the entries and their order, so verdicts and supersession chains stay readable.
- Revisit: move any entry back to the live log; the move is a pure cut and paste.
