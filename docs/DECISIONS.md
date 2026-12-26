# Decisions log

Working surface for unattended sessions: holds only the current
cycle's unresolved decisions. Entries are deleted as resolutions
land; git history retains them. Durable facts move to
`docs/specs/KNOWLEDGE.md`. No history files are written.

## 2026-12-26 - MUB-134 Phases 3-5 layouts (unattended)
- Decision: Default Cards grid height is derived from the request
  card top (344px), not Appendix A.3's 538px viewport.
- Alternatives: literal 538px grid (rating 3/10: request card
  unreachable in Default Cards, breaking feature parity);
  derived height (rating 9/10: request card always visible,
  grid shorter than spec's Default number).
- Why: section 6.8 parity (same controls reachable) outranks the
  A.3 viewport table; Modern Cards keeps the spec'd 262px.
- Revisit: if Default Cards should hide the request card behind
  scrolling instead, restore 538 and drop the derivation.
- Decision: Split Modern puts destination chips in a 32px row at
  the top of the master pane; Split Default keeps the Standard
  single filter row.
- Alternatives: drop chips in Split (rating 2/10: breaks parity);
  chips inside the search row (rating 3/10: cannot fit 4 chips
  plus search plus Scan in 444px); master-pane chips row
  (rating 8/10: all controls present, master rows start 32px
  lower).
- Why: parity contract plus the 444px master width.
- Revisit: widen the master pane or shrink chips if the in-game
  look reads cramped.
- Decision: Split detail builds parallel request widgets sharing
  Services and UI.selected* state, instead of refactoring the
  Standard request panel into a shared builder.
- Alternatives: shared builder (rating 6/10: matches spec 6.6
  wording, but touches the proven Standard path); parallel
  widgets (rating 9/10: Standard path byte-for-byte untouched,
  removal is pure deletion).
- Why: the maintainer's stated goal is clean removability of the
  layout axis; duplication is cheaper to delete than a shared
  refactor is to unwind.
- Revisit: unify the builders once Phases 3-5 are playtested.
- Decision: My Portals Cards caps visible request cards at 4
  with a "+N more" overflow line, repositioning the offer rows
  and the whole form (Muber Eats, default prices, driver note)
  below the last visible card.
- Alternatives: all 12 pool rows (rating 3/10: offer form falls
  off the 620/644px content with more than 4 pending requests);
  cap at 4 (rating 8/10: offer form always reachable).
- Why: content height is fixed; the cap bounds the shift.
- Revisit: raise the cap if pending counts above 4 prove common.
