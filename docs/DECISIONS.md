# Decisions log

Working surface for unattended sessions: holds only the current
cycle's unresolved decisions. Entries are deleted as resolutions
land; git history retains them. Durable facts move to
`docs/specs/KNOWLEDGE.md`. No history files are written.

## 2026-12-27 - code audit
- Decision: deliver the audit as `docs/REFACTORING-AUDIT.md` only, with
  no production code changes and no new MUB tickets; findings are
  numbered R-01 to R-23 in the document and promoted to tickets only
  when work on them starts.
- Alternatives: fix the findings inline (rating 3/10, contradicts the
  analysis-only brief and would mix 23 unrelated changes); file one
  ticket per finding now (rating 3/10, tracker noise for work not
  started); write the analysis only (rating 9/10).
- Why: the request asked for a refactoring-ready analysis with a
  tabled management summary, not refactoring; the audit's phased plan
  is executable from the document alone.
- Revisit: start any phase from the audit's section 5 and file its
  tickets then; do not re-audit.
- Decision: treat the Presence heartbeat divergence (120s local vs
  60s `NS.HeartbeatSeconds`) and the `Beacons.ChannelFlag` 180
  hardcode as flag-and-name, never silently merge, until the user
  confirms intent (recorded as R-13 in the audit).
- Alternatives: unify both onto the named constants now (rating
  4/10, doubles H traffic and changes freshness behaviour with no
  evidence of intent); leave both untouched (rating 5/10); name and
  document them, decide later (rating 8/10).
- Why: both predate the current tuning and may be intentional
  distinctions between H presence and D beacon traffic.
- Revisit: confirm or decline R-13; if unified, re-check the 5s
  maintenance-tick budget.
- Decision: cut an internal docs-only release as `0.20.1-beta.3`
  (next suffix on the current base) carrying the audit document.
- Alternatives: hold the release until refactoring starts (rating
  5/10, leaves the audit unshipped and untagged); bump the base
  version (rating 3/10, overstates a docs change).
- Why: the unattended contract requires a release at close, and a
  docs-only session still gets one, labelled internal.
- Revisit: none needed; the audit document is the durable record.
