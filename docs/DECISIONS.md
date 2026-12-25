# Decisions log

Working surface for unattended sessions: holds only the current
cycle's unresolved decisions. Entries are deleted as resolutions
land; git history retains them. Durable facts move to
`docs/specs/KNOWLEDGE.md`. No history files are written.

## 2026-12-25 - beta.18 fix round, close-out, 0.18.0-beta.1

- Decision: retire `docs/archive/`; delete closed proof sections and
  decision entries on close, move durable facts to
  `docs/specs/KNOWLEDGE.md`, and rely on git history for the rest.
- Alternatives: keep the append-only archives (rating 5/10: they held
  ~170 KB of closed proof nobody browses, and the archive sweep was
  chronically lagging); delete the files but keep the policy (rating
  3/10: the policy would recreate them next round).
- Why: the user asked whether archiving serves a purpose against
  KNOWLEDGE.md as the persistent doc; git already preserves every
  deleted line, so the archives duplicated that at real maintenance
  cost.
- Revisit: if a future round needs an audit trail beyond git, revisit.
- Decision: release the beta.11 feedback batch as `0.18.0-beta.1`
  (minor bump).
- Alternatives: `0.17.0-beta.12` (rating 5/10: keeps the line but
  buries the feature batch - search-as-you-type, request-box labels,
  Classic row backfill); `0.18.0-beta.1` (rating 8/10: next minor
  after the feature batch, same pattern as 0.17.0 for the W-list).
- Why: `muber-release` skill section 1; the batch is feature work,
  not just fixes.
- Revisit: maintainer can rename the next release; this tag is
  immutable once pushed.
- Decision: Classic `RowFill` becomes a dark neutral at 0.35, matching
  the other themes; only the rune layer stays transparent in Classic.
- Alternatives: keep Classic rows transparent and rely on hover only
  (rating 3/10: data rows read as bare text against the themed
  window, the MUB-123 complaint); tint Classic rows with the panel
  fill (rating 4/10: rows would merge into the select-a-driver box).
- Why: playtest feedback on beta.11; the dark neutral keeps Classic
  neutral while giving rows the shared card backing.
- Revisit: if Classic's look drifts, tune the alpha, not the hue.
