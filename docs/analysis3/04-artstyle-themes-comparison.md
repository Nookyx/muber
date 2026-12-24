# 04 - Art style and themes: comparison, updated with the maintainer decision

## Management summary

The maintainer has decided this question, so this document
now records the decision instead of adjudicating between
the two source sets. The decision: build the palette token
layer and ship a Settings dropdown with selectable built-in
themes now, in the shape analysis2 proposed. No custom
textures. Built-in Blizzard textures and atlases only.

That reverses the previous synthesis, which recommended
analysis1's sequence (one formalized theme plus a
high-contrast toggle, themes only after a token layer
proves out). The reversal is cheap to make safely because
both source sets agree on the prerequisite, and the code
already has the two pieces the decision needs: a
partially centralized palette and a reusable dropdown
pattern. What the code does not have is any theme module
at all, and roughly 64 inline color literals across the
UI files (grep count this pass). The token layer is
therefore the substance of the work; the dropdown is a
small Settings addition on top of it.

High contrast becomes a fourth built-in theme entry in
the same dropdown, not a separate toggle, so there is one
selection mechanism and one saved field. Faction-accent
themes stay deferred. Custom frame art, custom XML
templates and any new `.tga` asset are rejected for this
pass, by decision, not deferred to a later date.

The layout question is separate from the palette
question, and it is also decided: the Find tab takes
the updated layout from the draft image
`docs/analysis2/img/02-proposed-find.png` (search/sort
row, City plus Price filter row, "Here now" / "Elsewhere"
headers, 60-pixel two-line cards, sticky bottom request
bar). All four themes render that layout. Themes vary
color and alpha only; the layout is a one-time geometry
change shared by every theme, carried by layout tokens
(see `03` and `07` W-07, W-16). Nothing in this
document reintroduces the old six-column table.

## What the code actually has today (grounded)

| Fact | Evidence |
| --- | --- |
| No theme module exists. No `Core/Theme.lua`, no `Theme` symbol, no `settings.theme` anywhere. | `grep -rn "Theme\|theme" Core UI Services Muber.toc` returns nothing; `Muber.toc` load order has `Core/Constants.lua` then `Core/Util.lua` then `Core/Database.lua`. |
| Gold is already centralized. `NS.GoldColor = { 1, 0.82, 0 }` and `NS.GoldCode = "\|cffffd100"` at `Core/Constants.lua:238-239`; `Widgets.AddHeader` reads `ConstantsMod.GoldColor` at `UI/Widgets.lua:113`; selection borders read it at `UI/Widgets.lua:128`. | Header and selection gold is already a token in effect; the rest is not. |
| Mage blue is centralized as a text prefix only: `NS.MageNameColor = "\|cff3FC7EB"` at `Core/Constants.lua:232`. | Usable as a token value, but it is a string, not an RGB triple. |
| State accents are inline hex everywhere: `78c778` (online, FREE, OFFERING) and `cc7777` (disconnected, errors) appear as literal `\|cff...` strings in `UI/FindTab.lua`, `UI/PortalsTab.lua`, `UI/FavoritesTab.lua`, `UI/StatsTab.lua`. | Roughly 64 inline color-literal matches across `UI/*.lua` in this pass (analysis2 counted 37 places; the difference is counting method, not substance). |
| Hairlines are inline `{ 1, 1, 1, 0.25 }`: `REQUEST_BOX_BORDER` at `UI/FindTab.lua:75`, the divider at `UI/FindTab.lua:371`, and `CreateBoxedPanel` callers. | One token value, written repeatedly. |
| Secondary text is inline `888888` and `8c8c8c`. | `UI/PortalsTab.lua:484`, `UI/FavoritesTab.lua:308`, and others. |
| Warning amber `ffffcc66` exists for one state only: `UI/PortalsTab.lua:439` (NOT OFFERING with no learned portals). | A real fourth accent the token list must include, or Midnight and Warm Tavern will have nowhere to put it. |
| Panel fills are inline black `0.75` in the sound popup (`UI/SettingsTab.lua:173, 190`) and white `0.12` hover highlights in `UI/Widgets.lua:150`. | Panel and hover alphas are theme-relevant and currently hard-coded. |
| A dropdown pattern already exists and is proven: the sound-kit popup at `UI/SettingsTab.lua:161-241` (build, gold-border selection, toggle, hide, refresh sync). | The theme dropdown clones this shape; it is not new UI machinery. |
| Saved settings are sanitized against known lists at load: `Core/Database.lua:71-81` validates `settings.requestSoundKit` against `Constants.RequestSounds` and falls back to the default. | `settings.theme` should be sanitized the same way, against `Theme` names, with Classic as fallback. |
| Art is already Blizzard-native except two shipped files: `BasicFrameTemplateWithInset` window template (`UI/MainFrame.lua:178`), `friends-status-*` presence atlases (`Core/Constants.lua:220-227`), faction portal atlases, `Interface\\Icons\\...` tab icons (`Core/Constants.lua:167-173`), minimap FileDataIDs 136467 and 136430 (`UI/MinimapButton.lua:181, 220`). The only addon textures are `Media/Star.tga` and `Media/Remove.tga`. | Themes can vary color and alpha only; every texture and atlas stays as shipped. |

## Draft layout versus palette tokens

Two token layers, two different jobs. Conflating them is
what made the first revision read as palette-only:

- **Layout tokens** (one-time, shared by all themes):
  the draft geometry from `02-proposed-find.png` and the
  ASCII sketch at `docs/analysis2/03-ui-improvement.md:85-111`
  - search/sort/Scan row, City plus Price filter row,
    "Here now" / "Elsewhere" headers with counts,
    60-pixel two-line cards, sticky bottom request bar
    with the rate row. Today the Find tab is a 30-pixel
    pitch table (`UI/FindTab.lua:34-35`) with a request
    box at -454 (`UI/FindTab.lua:82`); the draft replaces
    both. `Services.ListingsForFinder`
    (`Services/PortalServices.lua:855-885`) already sorts
    zone-first then price-first, which is what makes the
    "Here now" / "Elsewhere" grouping a render of
    existing order, not a new sort.
- **Palette tokens** (per-theme): header gold, hairline
  alpha, positive/negative/warning accents, dim text,
  mage blue, panel fills and hover highlights. A theme
  changes these and nothing else.

So a theme switch repaints the draft cards (panel fill,
hairline, selected border, FREE and price colors) and
never moves them. The old rule "a theme must not change
geometry" is kept, but it now means "a theme switch must
not change geometry", not "the Find tab keeps the old
layout". The draft layout is the geometry every theme
renders from day one.

## Decision applied

Build one feature, in one pass, in this order:

1. **Token layer first, in the same change.** New
   `Core/Theme.lua`, loaded in `Muber.toc` after
   `Core/Constants.lua` and before `Core/Util.lua`, so
   `UI/Widgets.lua` (which depends on `Core.Constants` and
   `Core.Util`) and every tab file can read it through
   `NS.Mod("Core.Theme")`. Export `Theme.Get(name)` and
   `Theme.Names()` (an ordered list). Classic tokens must
   equal today's literals exactly: header gold from
   `Constants.GoldColor`, hairline `{ 1, 1, 1, 0.25 }`,
   positive `78c778`, negative `cc7777`, warning
   `ffffcc66`, text dim `888888` / `8c8c8c`, mage
   `3FC7EB`, panel fill black `0.75`, hover white `0.12`.
   Prove zero visual change with both gates green before
   touching the dropdown.
2. **Replace the inline literals with token reads.** The
   mechanical pass: `UI/Widgets.lua` (`AddHeader`,
   `AddSelectionBorder`, `AddRowHover`), then the tab
   files. Tab files read the theme once per refresh into a
   local, not per widget. Keep `Constants.GoldColor` and
   `Constants.GoldCode` as the Classic source of truth
   during the migration, or migrate them into Theme in
   the same commit and leave no second gold constant.
   The AGENTS gold rule (never inline the gold triple)
   extends to every token: no inline hex for state
   accents after this pass.
3. **Dropdown second, in the same change.** Settings gets
   a theme row next to the existing switches, using the
   sound-popup pattern from `UI/SettingsTab.lua:161-241`:
   a menu button reading the current theme's label, a
   popup with one item per theme, gold-border selection,
   `UI:Refresh()` on pick. Persist as
   `MuberDB.settings.theme`, sanitized in
   `Database.Initialize` against `Theme.Names()` with
   Classic fallback, mirroring `requestSoundKit`.
4. **Four built-in themes, all data.** Classic (today's
   look, the default), Midnight (deep navy panel tints,
   soft borders, gold accent retained), Warm Tavern
   (warm browns, parchment-tinted panels, gold accent
   retained), High Contrast (analysis1's T3 values:
   dim text `b8b8b8`, hairline alpha `0.45`, brighter
   state accents `8fe08f` / `e08f8f`). All four render
   the draft layout and change color and alpha only.
   None changes geometry, layout, wire data, hit
   targets, or which texture or atlas is drawn.
   High Contrast is a theme entry, not a second
   toggle, so there is exactly one theme mechanism.
5. **Apply on refresh, not on rebuild.** A theme change
   repaints via `UI:Refresh()` (text colors, borders,
   fills), which is the same chokepoint every other
   settings change uses. No frame is rebuilt.

## Hard boundaries for this pass

- **No custom textures.** No new `.tga`, no custom XML
  templates, no window background texture. `Media/Star.tga`
  and `Media/Remove.tga` stay as they are; themes do not
  touch them. If a future pass wants a background, it
  uses a Blizzard texture or atlas (the minimap already
  proves FileDataID textures work) and gets its own
  in-game render proof.
- **No user-importable theme strings.** The dropdown
  offers only the four built-in names. Free-form palette
  input is a sanitization surface with no payoff.
- **No faction-accent themes.** Both source sets deferred
  them, and the code confirms the risk: a Horde-red accent
  would sit next to the `cc7777` "Disconnected" state
  (`UI/FindTab.lua:605`) and muddy state reading, and
  faction is already encoded in the portal atlas and the
  `A` / `H` wire field. Revisit only if a user asks, after
  the token layer exists.
- **No layout or geometry changes from a theme switch.**
  A theme that moves a control breaks the layout tests
  and is rejected by definition. This does not freeze
  the base layout: the draft layout
  (`docs/analysis2/img/02-proposed-find.png`) is the
  one-time geometry change, shared by all themes and
  carried by layout tokens, implemented in `07` W-16.
- **Theme application is a settings-commit operation.**
  It reads `MuberDB` and `Core.Theme` only, never live
  API data, and it goes through the same `UI:Refresh()`
  chokepoint as every other setting.

## What this supersedes

- Analysis1's "do not build a theme-switching system yet"
  and its one-theme-plus-toggle recommendation are
  superseded by the maintainer decision. The token
  formalization (analysis1 T1) and the high-contrast
  values (analysis1 T3) are taken, as data.
- Analysis2's Option A (token module plus three built-in
  themes plus a dropdown) is taken as the shape, with two
  changes: High Contrast is added as a fourth entry, and
  the window-background texture experiment is removed
  entirely (no custom textures, by decision).
- The previous synthesis sequence (tokens, then
  high-contrast toggle, then Midnight and Warm Tavern
  "only if the maintainer wants more than one look") is
  superseded. All four ship together, after the
  zero-visual-change proof in step 1.

## Proof for the implementation

- Offline: harness tests that `Theme.Get("Classic")`
  returns today's literals, that an unknown saved
  `settings.theme` falls back to Classic at
  `Database.Initialize`, that picking a theme in the
  Settings popup writes `MuberDB.settings.theme` and
  repaints (text color changes, geometry assertions
  unchanged), and that all four themes resolve every
  token key the UI reads (no theme can leave a widget
  reading nil).
- In game: one single-client pass switching through all
  four themes, confirming state colors still read
  correctly in each (online green, disconnected red,
  FREE green, warning amber) and that no control moves.
  This is a `VERIFICATION.md` line, not a spec.
- Gates: `lua5.1 tools/check.lua` and `lua5.1 tests/run.lua`
  green, with the Classic proof in step 1 done before
  the dropdown lands, so a visual regression is
  attributable to one step.

## Rating (this pass's scale, see `07`)

Impact 4/5 (removes a whole class of restyle churn and
closes the accessibility gap), confidence 5/5 (token
values are today's literals; the dropdown pattern exists
at `UI/SettingsTab.lua:161-241`), effort M, proof offline
plus one single-client in-game pass. Ranked in `07`.
