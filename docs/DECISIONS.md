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

## 2026-12-24: MUB-36 stays open - the name-column leg is confirmed, the wire leg is not (unattended run)

- **Decision:** the beta.6 session confirmed the MUB-36 name-column/display
  leg (the 25-char name renders in full on one line), but MUB-36 is NOT
  closed: its B-to-A wire leg (a rider actually receiving the driver's note)
  stays blocked by the client constraints (B is a trial whose sends never
  reach A), exactly like MUB-34's broadcast leg. The tracker row is updated
  to record the display confirmation and keep the wire leg as the sole
  outstanding item.
- **Alternatives:** close MUB-36 on the display confirmation (7/10) -
  rejected: the ticket is "driver note visible to riders", and visibility
  needs the note to arrive over the wire, which is unverified; closing it
  would drop the only tracking of the blocked wire leg, against the MUB-34 /
  MUB-4 / MUB-32 precedent where a blocked wire leg keeps its ticket open.
- **Why:** the repo's close gate is full user confirmation of the feature,
  and a wire leg that cannot be tested with the current clients is not
  confirmed; the precedent tickets in the same blocked state stay open.
- **Revisit:** the user can close MUB-36 directly if they consider the wire
  leg permanently out of scope, or confirm it once a sending client exists.

## 2026-12-24: MUB-87 offline rating row shows a greyed star beside "Unknown" (unattended run)

- **Decision:** in the Favorites tab an offline driver's rating row shows a
  greyed-out star (0.4 tint) beside "Unknown" in the 0.55 placeholder tone,
  mirroring the Find table's "(no rating)" treatment; the zone row shows
  "Unknown" in the same tone. Nothing in the two-line block ever renders
  blank. An online driver without a rating shows the greyed star beside
  "(no rating)" per the user's spec.
- **Alternatives:** hide the star on the offline row and show only the
  "Unknown" text (6/10) - rejected: the user's spec (c) attached a greyed
  star to the no-rating case, and the Find table's stated principle is that
  the column "never renders a blank cell"; a star-less offline row would read
  inconsistent next to the online "(no rating)" row and next to Find.
- **Why:** the user's offline spec named only the text ("Unknown ... so not
  empty"); the star choice is my call, made for consistency with the Find
  never-blank principle and the user's own greyed-star spec for the adjacent
  case.
- **Revisit:** if the user wanted the offline rating to be text-only (no
  star), drop the `ratingIcon:Show()` on the offline branch in
  `UI/FavoritesTab.lua`; the test pins the current choice.

## 2026-12-24: MUB-88 24px rework restores the designed vertical gaps (unattended run)

- **Decision:** MUB-88 shrinks every My Portals icon 28->24px and, per the
  user's "less vertical/horizontal spacing to make up for the smaller
  icons", pulls the associated controls back: horizontally every row label
  and chained control moves 4px left (icon 4px narrower, 10px gap held), and
  vertically the note row rises 4px (-215->-211) to hold MUB-85's 4px
  coin-to-note clearance, with the separator/title/pool rising 8px
  (-249/-255/-277 -> -241/-247/-269) to hold the 6px note-to-separator and
  separator-to-title gaps and the 22px title-to-row gap.
- **Alternatives:** shrink the icons but leave every vertical anchor where
  MUB-85 put it (4/10) - rejected: that leaves the coin-to-note gap at 8px
  and the note-to-separator gap at 10px, the loose spacing the user asked to
  tighten; the gaps MUB-85 designed are restored at the smaller icon size.
- **Why:** the user explicitly asked for less spacing to compensate; the
  gap values (4px clearance, 6px dividers, 22px title) are the ones MUB-85
  and MUB-77 established, so the rework re-applies them at 24px rather than
  inventing new ones.
- **Revisit:** any single x/y can be nudged on user feedback; the MUB-88
  harmonization test in `tests/ui_portals_test.lua` is the one place to
  change them.
