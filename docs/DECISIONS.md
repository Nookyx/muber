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

## 2026-12-23 - MUB-64: the rating propagates to every user through the Find rows
- Decision: "propagate driver ratings so all Muber users see them" lands by rendering each listing's rating in the Find-tab row for every driver (a star plus the one-decimal average). The rating already rides beacon field 11 and is stored on every listing, so this is UI-only rendering of data already on the wire. The driver's own rating stays in Statistics ("Reviews received: N (avg X/5)"); a driver with no reviews shows no star.
- Alternatives: a new rating broadcast packet (3/10: field 11 already carries the rating, and a new packet adds traffic and pacing for no new data); rating only in Favorites (5/10: that is the status quo and the user asked for all users to see all drivers).
- Why: the data is already stored on every listing (`Services/PortalServices.lua` ReceiveBeacon reads field 11); the Find row is the browsing surface where a rider evaluates a driver, and the FavoritesTab star-plus-average pair is the established display pattern to mirror.
- Revisit: the Rating column is `RATING_COL_X` and the row ratingIcon/ratingText in `UI/FindTab.lua`; removing it deletes the header plus the row widgets, and a test pins the column.
- Rework (user, 2026-12-23 Q&A): the "a driver with no reviews shows no star" design is rejected; an unrated driver shows one star dimmed grey (the rated row's single-star layout mirrored, the 0.4 dim tint) beside a "(no rating)" label in the 0.55 grey placeholder tone. The five-star alternative was rejected in favor of the one-star mirror. Shipped in beta.12; the entry stays live until the in-game confirmation (VERIFICATION.md section 19 item 1).

