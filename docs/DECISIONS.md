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

## 2026-12-22 - MUB-40 amendment: the free-state clarity design (unattended run)

- Decision: the amended My Portals free state gets a green `FREE` label per
  Muber Eats row (replacing the "g" suffix whenever the checked offer's
  price reads free) and one rule, "0 means free", stated in all four
  relevant tooltips (food/water check, food/water box, free-portals check,
  default-price box).
- Alternatives:
  - Keep only the rider-side "free" price text: 4/10. The user called the
    empty-box transparency problem the main clarity gap; the small "free"
    suffix shows where a rider reads a price, not where an offerer sets
    one, and says nothing about the empty box committing 0.
  - Grey-out or placeholder the price box when empty: 5/10. It flags an
    empty box, but not that empty means free for a checked offer, and it
    would touch box rendering the offline harness barely models.
  - Green FREE marker plus the one tooltip rule (chosen): 8/10. The portal
    free mode already renders the same green `|cff78c778FREE|r` label, so
    the marker reuses the UI's existing "costs nothing" visual language,
    and the tooltip rule matches what `SetMuberEats` already does (checking
    with an empty box commits 0).
- Why: the user's clarification put Muber Eats first ("not only about free
  portals, but more importantly about free food/water") and asked to "make
  it very clear"; the portal free-mode label is the in-UI precedent, and
  the helper refactor (`MuberEatsIsFree`, shared by the price text and the
  marker condition) keeps one free rule in code.
- Revisit: if the marker reads noisy in game, dropping it is a delete of
  the two label builds and the Refresh swap; the geometry and behavior
  tests isolate it. The tooltip wording is four literal strings.

## 2026-12-22 - beta.5 resolution gate: what "Section 13 looks clean" confirms (unattended run)

- Decision: the user's "Section 13 of the verifications looks clean as far
  as I can test" closes MUB-41, MUB-42 and MUB-43 (their checklist items
  are all single-client and fully testable on beta.5), and partially
  confirms MUB-39: items 1a/1b are confirmed, item 1c stays blocked on a
  learned portal, so the ticket remains awaiting confirmation. MUB-40 stays
  open: the beta.5 layout read clean, but the same-day amendment replaces
  its checklist, and the amended design awaits a beta.6 re-test.
- Alternatives:
  - Close all of MUB-39 through MUB-43 on the statement (4/10): MUB-40's
    checklist describes the layout the amendment supersedes, and closing it
    would skip the confirmation gate for untested code.
  - Keep MUB-39 fully open as if nothing were confirmed (5/10): 1a/1b were
    visibly confirmed this session; the tracker row records what is
    confirmed and what is outstanding instead.
  - Close 41/42/43, partially confirm 39, keep 40 open (chosen): 8/10. It
    matches the muber-issues resolution gate (close only on user
    confirmation, name the outstanding part) and the standing client
    constraint that 1c needs a learned portal.
- Why: the user's sentence is scoped to what they could test; the dated
  results row in `docs/VERIFICATION.md` carries the session record, and
  section 13 keeps only the still-open items.
- Revisit: a future learned-portal session's results row confirms MUB-39
  1c; nothing here needs undoing otherwise.

## 2026-12-22 - UI batch scope: version, ticket mapping and the checkbox re-evaluation (unattended run)

- Decision: this batch ships as 0.15.0-beta.1 (tag `v0.15.0-beta.1`, the
  repo's existing convention). The five filed tickets map to the task order:
  MUB-44 (checkbox re-evaluation), MUB-45 (favorites), MUB-46 (full-width
  tabs), MUB-47 (star hover), MUB-48 (table headers and bordered selection);
  the status-circle/text styling task gets no ticket (cosmetic, committed
  separately per the user's instruction). MUB-44 implements the user's
  research direction: unlearned offer checks show disabled
  (`SetEnabled(false)`, native grey-out) instead of hidden, because
  CheckButton inherits `Button:SetEnabled` and it works on Forever; the
  refresh keeps an explicit `Show()` re-sync so the harness state matches
  the game's always-visible default.
- Alternatives:
  - File a ticket for the status styling too (3/10): the user explicitly
    said not to file it, and it rides the same release.
  - Keep hiding the unlearned check (2/10): the user's research and request
    supersede the MUB-20 hide choice; the grey-out reads as "present but
    inert", which is the clearer state.
  - Disable-and-hide both (4/10): contradictory states; the user asked for
    one.
- Why: the user's message is the directive for all five tickets and the
  version; the checkbox direction comes with their research citation.
- Revisit: if the disabled check reads worse than the hole in game, the
  revert is the two-line Show/Enable swap in RefreshPortals; the test pins
  both states explicitly.

Resolved entries accumulate in `docs/archive/DECISIONS-history.md`; the
23 entries of the 2026-12-21 cycle and the two approved 2026-12-22 entries
are already there.
