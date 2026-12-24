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

## 2026-12-24: MUB-36 re-test verdict (beta.5 round) (unattended run)

- **Decision:** the beta.5 session gave no verdict for the MUB-36 name-column
  re-test (the user annotated only MUB-71 "not tested" and MUB-72..77
  "confirmed"). Treat it as not re-run: MUB-36 stays awaiting confirmation and
  the name-column leg re-runs in the beta.6 round (VERIFICATION.md section 26
  item 9).
- **Alternatives:** treat as confirmed (8/10) - rejected: no verdict was given;
  claiming one would be ungrounded.
- **Why:** the tracker's close gate is user confirmation; an unannotated item
  is not a confirmation.
- **Revisit:** the user can close MUB-36 directly at any time, or report the
  beta.6 result.

## 2026-12-24: beta.5 review comments become new tickets, not reopens (unattended run)

- **Decision:** MUB-72..77 close as confirmed per the user's "technically
  confirmed"; the batch of review comments (pitch still too wide, city
  tooltip, whisper click, request label, favorites name width, status
  redesign, filter labels, My Portals harmonization) is filed as NEW tickets
  MUB-78..MUB-85. The "still too much space" comment refines MUB-73's 68px
  pitch but ships as new work (MUB-78), since MUB-73 shipped at that pitch
  and was seen.
- **Alternatives:** reopen MUB-73 (6/10) - rejected: the user explicitly
  confirmed it; the refinement is a different pitch target.
- **Why:** confirmation closes the ticket; new feedback is new scope, tracked
  separately per the issue workflow.
- **Revisit:** any of MUB-78..85 can be reopened if the beta.6 playtest
  rejects it.

## 2026-12-24: MUB-79 tooltip rides a hover frame, not the icon texture (unattended run)

- **Decision:** the Find portal icon stays a direct-child Texture; a
  transparent hover Frame over it takes the mouse and carries the city
  tooltip. Corrects the first MUB-79 cut (7f12920), which put
  EnableMouse/SetControlTooltip on the Texture.
- **Alternatives:** wrap the icon in a Button parent (5/10) - rejected: it
  changes cell.icon.points relative to the Button and breaks MUB-78's
  geometry; leave as-is (2/10) - rejected: a Texture is not a script region,
  EnableMouse errors in the live client (the offline harness hides this).
- **Why:** grounded in Blizzard's Forever source: all 19 EnableMouse calls are
  on frames/buttons, none on textures; FindTab already splits icon (Texture)
  from button (script region). The fix corrects an UNRELEASED commit, so no
  shipped behaviour changes.
- **Revisit:** if the hover frame ever blocks a needed click region, re-anchor
  it instead of reverting to a texture tooltip.

## 2026-12-24: Favorites restructure order - MUB-83 before MUB-82 (unattended run)

- **Decision:** implement MUB-83 (status-block restructure) first, then MUB-82
  (name-column widen + column shift), even though the tickets are numbered 82
  then 83. Final columns: col1 "Mage" (dot + name line 1, zone line 2), col2
  "Rating/Status" (rating line 1, offering line 2), col3 "Note", col4
  "Remove".
- **Alternatives:** MUB-82 first (4/10) - rejected: it shifts rating/offering
  to x positions MUB-83 then re-aligns, doing the move twice.
- **Why:** MUB-83 restructures at the current name width and MUB-82 becomes a
  pure constant bump (FAV_RS_X 135->263, Note 252->380, Remove 630->758;
  ratingText derived as FAV_RS_X+14). Ticket order does not dictate commit
  order.
- **Revisit:** none needed; the shipped geometry is what the beta.6 playtest
  checks.

## 2026-12-24: MUB-84 filter labels - portal codes on widened buttons (unattended run)

- **Decision:** city filter buttons widen 24->50px; the icon re-anchors
  CENTER->LEFT (+3) and a GameFontHighlight portal-code label (ORG/UC/TB)
  chains LEFT off the icon RIGHT +3, both centred on the 24px row. The user
  wrote "OG"; the codes are ORG/UC/TB, so the labels use the real codes.
- **Alternatives:** keep the user's literal "OG" label (4/10) - rejected: the
  portal codes are ORG/UC/TB everywhere else (tooltips, data); a mismatched
  label would confuse. Labels below the icons (5/10) - rejected: crowds the
  filter row vertically and breaks icon alignment.
- **Why:** the row ends ~x261, clear of Scan at 1164; the codes match the
  portal data and the existing tooltips.
- **Revisit:** label text or placement can change on user feedback.

## 2026-12-24: MUB-85 My Portals harmonization geometry (unattended run)

- **Decision:** all six My Portals icons (portal, coin, note, food, water,
  rune) harmonize to 28px (rune lift +6->+8 per the +3-per-growth optical
  rule); every left-column icon sits at abs x=14 (note 12->14); row labels
  (city name, "Default price", "Driver note") start at abs x=52 with a 10px
  icon-to-label gap; the default-price row shifts +8 (edit 146, g 190, check
  208); food/water shift +14 (label 672, check 720, edit 750, g/FREE 794);
  the note row drops to y=-215 for 4px coin-to-note clearance, and the
  separator/title/pool drop 8px (-249/-255/-277) keeping the 6px gaps.
- **Alternatives:** all icons 24px (5/10) - rejected: it moves the city name
  off x=52, the position the user called decent; no note-row shift (3/10) -
  rejected: the 28px coin would touch the note icon.
- **Why:** the portal column's 28px icon + 10px gap is the user's stated
  reference; every other row matches it exactly. A dedicated harmonization
  test pins the geometry.
- **Revisit:** individual x/y values can be nudged on user feedback; the test
  is the single place to change them.

