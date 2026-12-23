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

## 2026-12-23 - MUB-62: the header band, one font and one gap on every tab
- Decision: every table header in every tab renders at the golden status font the user named (GameFontNormal, the #ffd100 selection gold, through the shared `AddHeader`), and the header-divider-to-first-data-row gap becomes a fixed 6px with the divider itself sitting 16px below the header top edge (4px of clearance under the taller GameFontNormal box). Every `AddHeader` label switches from GameFontDisableSmall to GameFontNormal.
- Alternatives: keep the small disable font and only gold the text (4/10: the user asked to size the headers like the golden "Portal Service: <Status>" text, which is GameFontNormal); tune the gap per tab (3/10: the user asked for one consistent gap); compress the row bands to hold the old absolute geometry (5/10: see the My Portals cascade entry).
- Why: the user's directive ("size it like the golden Portal Service: <Status> text") plus the 6px gap ask; `AddHeader` is the single build path every header goes through, so one change lands it everywhere, and the two layout rules (the gap, the icon/text centering) entered the steering docs (AGENTS.md UI layout rules).
- Revisit: the font is the `AddHeader` default and the gap is the per-tab divider y-offset; a test pins the header font, the gold and the 6px gaps on every tab.

## 2026-12-23 - MUB-62: the My Portals +9 cascade, shift down not compress
- Decision: the 6px gap (and the taller header font) shifts the My Portals table down: the header divider moves -64 to -68, the portal rows -66 to -75, and the free/default, Muber Eats food/water, note and request bands all shift down with it (the request pool pitch stays 28). The bands keep their internal spacing; nothing is compressed to hold the old absolute positions.
- Alternatives: compress the free/default and note bands to absorb the shift (4/10: the internal spacing is the user-approved layout; compressing it would crowd the rows); move the request box up (3/10: the request box is test-pinned at top -454 and its bottom must stay above the content floor).
- Why: the user asked for the 6px gap on every table; the My Portals table is the tallest, so its bands cascade with the divider, and the request box top stays put so the request-row pins hold.
- Revisit: every y is a local constant at the top of `UI/PortalsTab.lua`; the `ui_portals` tests pin the cascade.

## 2026-12-23 - MUB-62: the gold-wrap scope, amounts not state
- Decision: every gold/price amount renders in the shared selection gold (`NS.GoldCode` "|cffffd100" / `NS.GoldColor`) wherever a font string renders an amount: the Find destination prices, the mage-cell prices, the food/water offered amounts, the Statistics gold earned/spent and per-city tails, and the My Portals request-row amount. State markers stay plain: the green FREE labels, the "g"/"default" suffix labels, the numeric edit boxes, and the status green/red.
- Alternatives: gold every number including the edit boxes and suffixes (3/10: the edit boxes are inputs, not amounts, and golding the "g" suffix doubles the color on every price); gold nothing but the headers (5/10: the user asked for "every gold/price text ... everywhere").
- Why: the user's ask ("make every gold/price text golden everywhere") read as the amounts a player reads as cost; the FREE marker and the status colors are state, not price, and `MuberEatsPriceText` returns "free" for the free case so only the non-free amount wraps (no test pins the exact food/water gold text, only `find("free")`/`find("2g")`).
- Revisit: the wrap is one concatenation per site; unwrapping any site is deleting the GoldCode prefix, and the ui tests pin the gold on the amount sites.

## 2026-12-23 - MUB-62: the hover-highlight scope, selectable rows only
- Decision: the Find-tab white hover highlight (the HIGHLIGHT texture, white @ 0.12) goes on every selectable data row: the Find mage listings, the My Portals request rows and the Favorites rows. Plain display rows (the Statistics rows, the city rows) do not get it. The extra selectable-row candidates found beyond the three named are flagged for the user in the playtest rather than silently added.
- Alternatives: hover on every row including display rows (4/10: a hover on a non-selectable row promises a click that does nothing); no hover anywhere (3/10: the user asked to bring the Find-tab hover to the other selectable rows).
- Why: the user's ask ("hover highlight for selectable data rows ... verify Find mages, add My Portals requests, Favorites rows, and point out any other selectable rows missed"); the mage-row pattern is the established selectable-row hover, and `AddRowHover` is the single build path.
- Revisit: `AddRowHover` is one call per row build; removing it from a row is deleting one call, and the ui tests pin the hover on the three named row kinds.

## 2026-12-23 - MUB-63: the red offline presence atlas
- Decision: the offline presence indicator draws Blizzard's red DND circle (the `friends-status-busy` atlas, via `NS.PresenceDots.Offline`) instead of the grey away state (`friends-status-offline`), so an offline driver reads as an alert the same way the offline text reads red. The online circle stays `friends-status-online`. Both atlases are confirmed present on the Forever client.
- Alternatives: keep the grey away circle (4/10: the user asked for the offline indicator red); tint the grey circle red at runtime (3/10: SetColorTexture on an atlas tints the whole art and the Friends UI draws these untinted).
- Why: the user's ask ("offline indicator red"); the DND busy state is the red state in Blizzard's own presence art, and the Constants comment records that an offline driver reads as an alert.
- Revisit: `NS.PresenceDots.Offline` is one constant; swapping the atlas is editing one line, and the ui tests pin the atlas on the offline state.

## 2026-12-23 - MUB-63: the Find status-area layout, one labelled line
- Decision: the Find status row reads as one labelled line: a golden "MuberNet Status:" `AddHeader` label at x=37, the 19px presence circle anchored RIGHT-to-LEFT on the label (so it stays vertically centred at any font height), the state value ("|cff78c778Connected - N Drivers offering|r" / "|cffcc7777Disconnected|r") anchored LEFT-to-RIGHT on the label in GameFontNormal, and the Connect/Disconnect toggle (moved from the Network tab, 110x24) anchored LEFT-to-RIGHT on the value. RefreshFind flips the button text and tooltip with the channel state; the Network tab loses its toggle and its Test/Help buttons shift left.
- Alternatives: keep the old hand-computed TOPLEFT dot offset (4/10: it assumed a taller line than GameFontNormal has and read low in game); leave the toggle on the Network tab (3/10: the user asked to move it right of the status indicator).
- Why: the user's ask (the golden label, the reworded status, the moved and renamed toggle); anchoring the dot and the value to the label keeps the whole row vertically consistent at the new font height, and the single leave/rejoin path stays shared with /muber connect and /muber disconnect.
- Revisit: the anchors are the SetPoint calls in the Find status build; the wording is two literals in RefreshFind, and the ui tests pin the label, the dot anchor, the toggle and the wording.