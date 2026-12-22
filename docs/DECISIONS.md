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

## 2026-12-22 - MUB-45 favorites: local-only storage and the UI split

- Decision: favorites live entirely in `MuberDB.favorites` (keyed by
  `Util.NameKey`, each record `{ name, note }`, note capped at 64 chars by
  `Util.SanitizeNote`), schemaVersion 16 -> 17 with a sanitize pass in
  `Database.Initialize` that drops malformed records. Nothing rides the
  wire: no protocol field, no beacon change. The Favorites tab sits between
  Find and My Portals for every class; the Find-row toggle uses
  `Inv_valentinesboxofchocolates02` (FileDataID 135450) per the user's icon
  choice. Because the additions pushed `UI/MainFrame.lua` to 1645 lines
  (over the 1600 FAIL cap in `tools/check.lua`, whose comment mandates
  splitting tabs rather than raising the cap), the shared widget helpers
  (SafeClick, SetControlTooltip, CreateLabel, CreateTextEditBox) moved to a
  new `UI/Widgets.lua` and the Favorites tab's build/refresh to
  `UI/FavoritesTab.lua`; the tab-file methods live on the same `NS.UI`
  table so the Refresh dispatch and tests keep working.
- Alternatives:
  - Raise the size cap to fit (2/10): the cap comment explicitly says to
    split tabs into their own files; raising it hides the growth instead of
    managing it.
  - Send favorites over the wire so they sync between characters (3/10):
    the user asked for a private local list; wire changes cost compatibility
    budget (rule 13) for no stated need.
  - Keep the favorites code inline in MainFrame and split something else
    (4/10): the favorites block is the newest and most self-contained; the
    widget helpers are the natural shared seam.
- Why: the user's request is a local convenience feature; the split follows
  the repo's own stated rule for the size cap.
- Revisit: if the user ever wants favorites to follow the character across
  installations, that is a new ticket with its own wire-compat analysis.

## 2026-12-22 - MUB-46/47: the layout pass and the star-paint texture

- Decision: the full-width tab strip is laid out in one pass after the last
  `AddTab` (the tab count is only final there), resizing each button,
  highlight and selection bar to `floor((CONTENT_WIDTH - (n-1)*gap)/n)` and
  re-anchoring from `CONTENT_LEFT`; `CreateTabButton` keeps its provisional
  fixed width. The rate stars paint through a per-star texture child with a
  vertex color (dim 0.4 grey default, natural on hover up to the hovered
  star) instead of the button's normal texture, and the hover handlers wrap
  the tooltip pair `SetControlTooltip` installs.
- Alternatives:
  - Pass the final width into `AddTab` up front (3/10): the mage tab count
    is a build-time branch, but threading it through every `AddTab` call
    site adds a parameter that only one caller can answer.
  - Dim the stars with alpha (2/10): the ticket explicitly asks for a dim
    color, not transparency, and alpha would let the background show through
    the star silhouette.
  - Keep `SetNormalTexture` and tint it some other way (3/10): the client's
    `SetVertexColor` exists on textures and regions, not on Buttons; a
    texture child is the direct route and the test harness mirrors that
    split on purpose.
- Why: both follow from measured client constraints (tab count known only
  after the build; `SetVertexColor` not on Buttons; `SetControlTooltip`
  assigns OnEnter/OnLeave outright, so the paint handlers must wrap them).
- Revisit: none expected; the star paint is self-contained in the Find tab
  build block.

## 2026-12-22 - Status line styling (no ticket)

- Decision: the Find tab's presence circle draws at the atlas's native
  19x19 (the `friends-status-online/offline` elements are 19px in
  `uifriends.blp`; the old 10px draw downscaled them) and centers on the
  status text; the text moves to `GameFontNormal` at y -6, the same row the
  My Portals offering-state label uses, so the two tabs' first rows line
  up; the connected text takes the `78c778` green the offering label uses
  for OFFERING.
- Alternatives:
  - Draw the dot at 38px from the `-2x` atlas (4/10): double the native
    size reads oversized next to 12px text; the ticket asked for "larger",
    and native size already is the enlargement (10 -> 19).
  - Size the font in pixels (3/10): font heights are scale-dependent at
    runtime; picking the client's own font object is the stable route.
  - Keep `GameFontHighlightSmall` and only move the y (5/10): the ticket
    explicitly asked for a larger text size and color, and the small font
    is the addon-wide row font the status line was meant to stand out from.
- Why: the ticket asked for a bigger dot, bigger/colored text, and
  alignment with the My Portals offering-state row; all three land without
  touching any layout pin the tests hold (the status row has no column
  neighbours).
- Revisit: if the 19px dot reads too large or small in playtest, the size
  is a one-line change; the atlas choice stays either way.

## 2026-12-22 - MUB-48: the My Portals header band and the 32px row pitch

- Decision: the My Portals column headers (Portal / Offer / Price, with the
  "Muber Eats" label moved into the same band on the right) sit at y -52
  under the online button, a full-width hairline divider at -64, and the
  portal rows start at -66 with the pitch tightened from 34 to 32 so the
  three-row stack ends at -162, clear of the free/default line, which moves
  to -166 and takes the note row (-194) with it. The Find tab keeps its
  header row at -66 and only gains the divider at -80 above the list.
- Alternatives:
  - Keep the rows at -54 and squeeze the header band above them (4/10):
    the online button ends at -50, leaving 4px; a header plus divider needs
    ~12px, so something had to move either way.
  - Reclaim space at the bottom instead (shrink the request pitch 28 -> 26
    or the pool 10 -> 9) (2/10): the requests band ends 2px above the
    content bottom already; cutting there degrades the densest interactive
    rows to solve a problem the 32px pitch solves for free.
  - Move the online button up into the state row (3/10): churns the
    MUB-37/40 button geometry and its pins for no visual gain.
  - Keep the "Muber Eats" label at -28 above the rows (4/10): it would
    float 38px above the food row once the rows moved; the header band is
    what the label is for.
- Why: the vertical budget was the only constraint; 32px pitch keeps the
  stack above the free/default line with the existing 4px-gap pattern, and
  every shifted band keeps its 2px gaps (the note row to the separator).
  All affected test pins were updated in the same commit.
- Revisit: if the band reads cramped or the 32px pitch feels tight in
  playtest, the band y and the pitch are single-constant changes.

## 2026-12-22 - beta.1 playtest triage (unattended run)

- Decision: the 2026-12-22 beta.1 session closes MUB-40 (the amendment
  re-test read clean), MUB-44 and MUB-46, and their checklist rows archive
  per the muber-issues skill section 3 step 5. MUB-45 stays open with the
  favoriting flow named as the outstanding part (the tab presence, the
  chocolate-box icon and the empty-state line are confirmed; the flow
  needs a driver listing visible to A). MUB-48 stays open too: 14.6a/b/d
  confirmed, 14.6c (header yellow against the driver row's gold box)
  untestable without a driver row. MUB-39 is unchanged (1c still blocked
  on a learned portal).
- Alternatives:
  - Close MUB-48 treating 14.6c as structurally guaranteed (6/10): both
    colors come from the same selection-border gold constant, but the
    skill's wording is explicit that a partial confirmation stays open,
    and MUB-39 set the precedent of keeping a partially-confirmed ticket
    with its blocked sub-item named.
- Why: the resolution gate closes only on user confirmation, and the
  user's report confirmed the batch items outright while naming the
  favorites flow and the status-line alignment as the gaps.
- Revisit: the user can close MUB-45 or MUB-48 in one word once a driver
  row is checkable; the rows then archive with their checklist items.

## 2026-12-22 - status-line alignment fix without a ticket (unattended run)

- Decision: fix the Find status circle's vertical misalignment without a
  ticket (the user's explicit instruction), by anchoring the circle
  RIGHT-to-LEFT on the status text instead of TOPLEFT on the tab content
  at a hand-computed offset, and ship it as 0.15.0-beta.2 (the next
  prerelease suffix, per the release invariant).
- Alternatives:
  - Runtime GetHeight() offset math to centre the dot on the label
    (5/10): more code and a re-run hook for the same result, and the
    offline harness does not model font metrics, so a test could not pin
    it.
  - CENTER-to-CENTER anchor with a width-derived x offset (3/10): works
    vertically but entangles the horizontal span with the text width.
- Why: the text's LEFT edge midpoint is the label's vertical centre by
  definition, so RIGHT-to-LEFT keeps the circle centred at any font
  height with one anchor and no measurement; the old TOPLEFT offset had
  assumed a taller line than GameFontNormal has, which is why it read low
  in game.
- Revisit: if the circle reads off horizontally, the -6 gap constant is
  the single knob; the vertical centring needs no knob.

## 2026-12-22 - MUB-50: plain "Remove" button on favorites rows

- Decision: the Favorites tab row's removal control becomes a plain text
  "Remove" button (UIPanelButtonTemplate, 74x22) at the row's left edge,
  keeping the same `ToggleFavorite` write and per-row tooltip. The
  chocolate-box icon stays as the Favorites tab icon and the Find-row
  favorite toggle.
- Alternatives:
  - Keep the 20x20 chocolate-box icon button (2/10): the user named the
    plain form as sufficient, so the icon-only control does not match the
    request even though removal already worked.
  - Keep the icon and add a text button beside it (3/10): two controls for
    one action reads noisy and doubles the row's left-edge clutter.
  - Replace with the text button (chosen): 8/10, the user's stated
    acceptable form.
- Why: the user's sentence ("a plain 'remove' button in each favorite row
  in the favorites tab suffices") endorses the replacement outright; the
  icon's meaning survives on the tab icon and the Find-row toggle.
- Revisit: reverting is swapping the button's texture back and shrinking
  it; the write path is identical either way.

## 2026-12-22 - MUB-49: favorites overflow needs no new mechanism

- Decision: the Favorites tab keeps its existing ScrollFrame (wheel
  dispatch, rows on demand, clamped scroll child) as the overflow answer;
  no new scrolling code. A regression test pins the scroll behavior so a
  future layout change cannot silently drop it, and the 1280x720 resize
  grows the viewport 262 -> 620 (20 rows visible).
- Alternatives:
  - Add a second scroll mechanism or pagination (2/10): the list already
    scrolls; new machinery would duplicate tested behavior.
  - Leave the list untested and just widen it (5/10): the resize touches
    the row/child geometry, which is exactly where a silent regression
    would hide.
- Why: grounding shows the favorites list is a full ScrollFrame with the
  Find list's recipe; the user's question ("does it overflow?") is answered
  by existing code, and the ticket closes on the grounding.
- Revisit: the viewport height is one constant in `UI/FavoritesTab.lua`.

## 2026-12-22 - MUB-52: exact 1280x720 and the column redistribution

- Decision: take "maybe something like 1280x720" literally: the window
  becomes 1280x720 (content 1252x644). The extra width goes to the lists
  (1228), the Find columns spread (name 290, zone 180, portal column at
  496), the My Portals divider moves to x=620 with the Muber Eats block
  and note box following, the request rows' Accept/Decline right-align,
  and the Stats columns split at x=640. Because `UI/MainFrame.lua` sits
  at its 1600-line cap, the four generic factories (CreateButton,
  AddHeader, AddSelectionBorder, CreateNumericEditBox) move to
  `UI/Widgets.lua`, the same split precedent as MUB-45.
- Alternatives:
  - A slightly smaller window that leaves taskbar headroom (5/10): the
    user picked the size; second-guessing it hides a decision the user
    can reverse with one constant pair.
  - Keep the columns where they are and center the content (3/10): long
    mage names and notes are exactly what the extra width is for.
- Why: the request is explicit about the size; the redistribution keeps
  every existing gap pattern (6px right margin, 2px row gaps) so the
  realignment is one rule, not per-tab improvisation.
- Revisit: `FRAME_WIDTH`/`FRAME_HEIGHT` are the single knobs; if 1280x720
  reads too large on the playtest monitor, shrinking them is safe because
  every dependent width derives from them or the content width.

## 2026-12-22 - MUB-51: request box scope and colors

- Decision: the bordered box around the Find tab's request section spans
  the selection header, destination buttons with prices, the Request
  Portal button, the Muber Eats row and the latest-request line; the rate
  row stays outside. Colors come from the draft the user referenced
  (`MUB-7-draft-A-find.svg`): #1f1a13 fill, #5a4a2a 1px border, drawn as
  the four hairline strips the existing selection border already uses.
  The box is always shown because the section is always present (it
  carries the no-selection hint).
- Alternatives:
  - Include the rate row in the box (4/10): the draft puts "Latest
    request" inside and shows no rate row in the box; rating a driver is
    meta, not part of the request.
  - A native single-piece border (3/10): no such template guarantee on
    Forever; the four-strip border is the codebase's own proven route
    (`AddSelectionBorder`) and the harness models it.
- Why: the user pointed at the draft as the reference, so its scope and
  palette are the spec; the strip border reuses tested code instead of
  inventing a drawing path.
- Revisit: the box geometry and colors are constants in the Find build;
  hiding it for a state is one Show call.

## 2026-12-22 - MUB-53: one-stratum steps for the frame and minimap button

- Decision: the main window steps HIGH -> DIALOG and the minimap button
  steps MEDIUM -> HIGH, one stratum each.
- Alternatives:
  - Jump the main window to FULLSCREEN (3/10): that strata band is for
    fullscreen overlays; sharing it with Blizzard's own popups would put
    Muber above dialogs that should own the screen.
  - Keep HIGH and chase the overlapping addons (4/10): the user reported
    residual overlap at HIGH; other addons' DIALOG frames (e.g. bag or
    map addons) would still draw over it.
- Why: DIALOG sits above every normal addon frame while staying below
  Blizzard's fullscreen UI, which matches "raise it so minor things stop
  overlapping"; the minimap button's HIGH clears the LOW-strata minimap
  cluster and other addons' MEDIUM buttons without leaving the minimap.
- Revisit: both are single `SetFrameStrata` lines; the tests pin the
  values, so a step back is a one-line revert with a pin update.

Resolved entries accumulate in `docs/archive/DECISIONS-history.md`; the
23 entries of the 2026-12-21 cycle and the three approved 2026-12-22
entries are already there.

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
