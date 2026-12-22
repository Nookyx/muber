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

## 2026-12-22 - beta.6 star asset: original bundled art, user-replaceable
- Decision: bundle an original Muber-drawn golden star at `Media/Star.tga` (128x128 32-bit TGA, point-up, warm-gold gradient, transparent background) instead of copying FDJ's `FavouriteStar.tga`; the user may replace it later by dropping a conforming file at the same path.
- Alternatives: copy FDJ's texture (1/10: unlicensed, violates the no-copied-assets rule); keep `Spell_priest_divinestar_holy` (3/10: the user explicitly asked for the FDJ-style star); wait for a user-drawn icon before shipping (4/10: blocks beta.6 on an external dependency).
- Why: the user asked for the FDJ look but FDJ's art carries no license, so Muber draws its own; ImageMagick produced a verified point-up stopgap (the TGA writer flips vertically, so the source was pre-flipped); the spec sheet is handed to the user for a future hand-drawn replacement, and the swap is a pure file drop because the art never rides the wire.
- Revisit: replace `Media/Star.tga` with any conforming TGA; no code change needed.

## 2026-12-22 - beta.6 non-Lua TOC entries skip the Lua tooling
- Decision: `tools/check.lua` and `tests/harness_methods.lua` skip non-`.lua` TOC entries for the parse/module/size checks, `Media` joins `RUNTIME_TOP` and the .pkgmeta ignore-guard loop, and the packager needs no change because TOC entries flow into the zip.
- Alternatives: keep binary art out of the TOC and hardcode the path (3/10: the TOC is the single load-order source of truth); a separate asset loader (2/10: extra machinery for one file).
- Why: the TOC must list the art for the client to load it, so the tooling that assumes every TOC line is Lua has to learn the exception; a `false` placeholder keeps check.lua's chunk alignment intact.
- Revisit: none needed; internal tooling only.

## 2026-12-22 - beta.6 Favorites redesign supersedes the plain Remove button
- Decision: rebuild the Favorites tab as a table (yellow headers, hairline divider, aligned columns) with a right-edge remove icon per row; MUB-50 stays open with a supersession note pointing at MUB-55.
- Alternatives: keep the plain button and only realign the columns (3/10: the user called the button odd and asked for icon-based removal); delete the MUB-50 row (2/10: the muber-issues rule forbids deleting an unconfirmed row).
- Why: the beta.5 feedback ("looks really boring", the left button "looks odd") reverses the D4 plain-button decision; the tracker rule keeps unconfirmed rows alive with a pointer instead of folding them.
- Revisit: the remove control is one widget; reverting to a text button is a local edit plus a test update.

## 2026-12-22 - beta.6 Statistics redesign: two-column table with coin icons
- Decision: rebuild the Statistics tab as a two-column table ("As a driver" / "As a rider" headers plus a divider row) with the native `inv_misc_coin_01` icon prefixing gold values; the per-city indented sub-rows stay.
- Alternatives: keep the current stacked lines (3/10: the user asked for the available width to be used); draw a coin icon (4/10: the native icon reads at row size and needs no new art).
- Why: the tab had unused width and no table structure while every other tab carries headers and a divider; the coin icon matches the user's "suitable small icons (e.g. gold coin)" ask with stock art.
- Revisit: layout constants live in StatsTab; a revert is local.

## 2026-12-22 - beta.6 tweak batch: one ticket MUB-54 for the seven tweaks
- Decision: file the seven Part 1 tweaks as a single ticket MUB-54; close MUB-51 (confirmed as built in beta.5; its appearance amendments fold into MUB-54).
- Alternatives: one ticket per tweak (4/10: seven tracker rows for cosmetic one-liners); folding everything into MUB-51 (3/10: MUB-51 is about the request box only).
- Why: the user left the filing choice open ("File only one issue for all of that or update existing ones"); the tweaks share one playtest source and one proof section.
- Revisit: split into per-tweak tickets if the user wants separate rows.

## 2026-12-22 - beta.6 request box: no fill, hairline border, hidden button
- Decision: the request box drops its background fill, its border takes the divider hairline color (white @0.25), its text gains a 12px inner inset, and the Request Portal button hides (not disables) while no mage is selected; this revises D7's filled draft-A box and the MUB-27-era disabled-button behavior.
- Alternatives: keep the fill and only recolor the border (4/10: the user asked for "no background color"); keep the disabled button (3/10: the user asked to "hide ... entirely").
- Why: direct beta.5 feedback on the shipped box; hiding is the user's explicit ask, and the OnClick guard stays as the safety net.
- Revisit: `CreateBoxedPanel` takes the fill and border color as arguments; the shown/hidden swap is one call pair, and the tests pin both states.

## 2026-12-22 - beta.6 tab order: Favorites after My Portals
- Decision: swap the build order so the strip reads Find a Portal, My Portals, Favorites, Statistics, Network.
- Alternatives: an explicit tab-order table (5/10: more machinery than the ask); leave the order as-is (2/10: direct user request).
- Why: the user asked for the swap; the build order is the tab order, so moving the `BuildFavoritesTab` call is the whole change.
- Revisit: move the call back; a test pins the order.

## 2026-12-22 - beta.6 test seeds: 255-char cap, Horde-only
- Decision: every `/run` injection line stays at or below 255 characters and targets Horde only (ORG/UC/TB prices, Horde zones); state that cannot fit gets exact SavedVariables-edit steps instead.
- Alternatives: longer injections via clipboard paste (4/10: the user runs them from chat); multi-line chunks (3/10: each chat line is capped independently).
- Why: the beta.5 session proved the 255-char chat cap truncates and throws; the fact is recorded in KNOWLEDGE.md under the Forever platform facts.
- Revisit: none needed; process choice for the seed writeup.

## 2026-12-22 - beta.6 remove icon: bundled original art; stats coin reuses the price coin
- Decision: the Favorites remove control bundles an original Muber-drawn X at `Media/Remove.tga` (64x64 32-bit TGA, dusty rose #CC7777 on transparent, mirroring the star's swap-by-file-drop pattern), and the Statistics gold-row coins reuse the existing `NS.CoinIcon` (the My Portals default-price coin) instead of adding a second coin constant.
- Alternatives: a native remove glyph (2/10: icon searches for remove/minus/cross/cancel/delete returned only unrelated art); reusing the chocolate-box icon for removal (3/10: it means "favorite", the exact confusion MUB-50 fixed); a new `inv_misc_coin_01` constant for Stats (4/10: two coin constants for one icon family invites drift, and the price coin is already the addon's gold-amount icon).
- Why: no clean native remove glyph exists in the Forever interface files, so the remove control follows the star precedent and ships original art; the Stats coin decision refines the earlier "inv_misc_coin_01" note in the Statistics redesign entry to what the implementation actually needs - one constant, consistent with My Portals.
- Revisit: replace `Media/Remove.tga` with any conforming TGA; the coin is one constant, change it in `Core/Constants.lua` if a different native coin is wanted.