# Decisions log

Working surface for unattended sessions: holds only the current
cycle's unresolved decisions. Entries move to
`docs/archive/DECISIONS-history.md` when reviewed.

## 2026-12-24 - W-01..W-22 unattended implementation
- Decision: release as `0.17.0-beta.1`, tag `v0.17.0-beta.1`.
- Alternatives: `0.17.0.beta.1` as written in the request (rating 4/10:
  literal, but breaks the tag/TOC exact-match convention and
  CurseForge beta detection); `0.16.0-beta.8` (rating 2/10: W-16 and
  the theme work are feature work, a new minor is the honest signal);
  `0.17.0-beta.1` (rating 9/10: Policy B dash form, next minor after
  the feature batch).
- Why: `muber-release` skill section 1 and section 3; `tools/check.lua`
  enforces TOC/Constants sync on the full suffixed form.
- Revisit: maintainer can rename the next release; this tag is
  immutable once pushed.
- Decision: file MUB-91..MUB-112, one per W row, with `docs/analysis3/`
  as the analysis-spec record instead of 22 new spec files.
- Alternatives: one spec per ticket (rating 3/10: duplicates grounded
  analysis already written); one grouped ticket (rating 4/10: loses
  per-row proof tracking).
- Why: `muber-issues` section 2 allows the record to live where the
  analysis lives; the tracker Spec column points at the analysis3
  documents per row.
- Revisit: split or merge rows freely in the tracker; ids are stable.
- Decision: W-14 is implemented as documentation only (AGENTS.md
  correction, VERIFICATION.md pending combat section); the in-game
  combat proof itself stays pending for the maintainer.
- Alternatives: gate join/leave and window creation by guess
  (rating 2/10: exactly what analysis3 08 forbids); skip W-14
  (rating 3/10: the AGENTS drift is real and cheap to fix).
- Why: section 5 of the unattended skill: live-game work is the one
  legitimate stop; everything else is finished first.
- Revisit: run the VERIFICATION combat section and close W-14 then.
- Decision: W-20 (away preset, request-again) is implemented despite
  its "only if playtests ask" caveat.
- Alternatives: skip as optional (rating 4/10); implement (rating 7/10:
  the user explicitly ordered W-01..W-22, and both pieces are local
  and wire-free).
- Why: the explicit order in the request outranks the caveat in the
  analysis.
- Revisit: the preset and request-again are each a few lines to
  remove; playtest feedback can drop either.
