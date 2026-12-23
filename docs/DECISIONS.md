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

## 2026-12-23 - MUB-65: the rune icon is read from the item at runtime, not hardcoded
- Decision: the My Portals header rune icon is read live from the item itself through `C_Item.GetItemInfoInstant(17032)` (the fifth return, the icon), guarded with a type check and a pcall, instead of hardcoding a texture path that is not verified on this client. The count reads through `C_Item.GetItemCount`. A failed or missing read degrades to count 0 with no icon, never an error.
- Alternatives: hardcode `Interface\Icons\INV_Misc_Rune_01` (4/10: a name search could not confirm the rune's icon path exists on Forever and a wrong path fails silently; the KNOWLEDGE rule is proven-render art only); read the icon through `GetItemInfo` (5/10: heavier and may return nil for an uncached item, while GetItemInfoInstant is the light safe read).
- Why: rules 4/5 forbid load-time API access and require guarding optional APIs; reading the item's own icon means the art always matches the item and no unverified path is baked in. The harness gains a `C_Item` fake to drive this offline.
- Revisit: `NS.RuneOfPortalsId` is the only stable piece; if the item id ever changes, edit that one constant. The icon read is `RuneInfo()` in `UI/PortalsTab.lua`.

## 2026-12-23 - MUB-65: the rune count sits at the My Portals header top-right
- Decision: the rune count and icon go at the top-right of the My Portals header band (the y~-6 row, right edge), an 18x18 icon beside the count, both centered on one vertical line per the icon-plus-text UI rule. The count label auto-sizes with its right edge pinned to the list's right margin and the icon tracks the label's left edge, so the [icon][count] block stays right-aligned at any count width.
- Alternatives: place it beside the "Portal service:" state label on the left (4/10: that row already carries the state text and the header band's right edge is free); give it a full row of its own (3/10: it would spend vertical space the portal rows need).
- Why: the top-right of the y~-6 row is the only free area on the tab; the icon-plus-text centering rule and the right-pinned label keep the block aligned at any count.
- Revisit: the placement is the SetPoint calls in the PortalsTab build (`runeCountLabel` TOPRIGHT, `runeIcon` to the label TOPLEFT); a test pins the count and the icon.