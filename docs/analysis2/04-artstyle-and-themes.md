# 04 - Modern art style and themes

## Management summary

Yes, Muber can and should look more modern, but only after a
theme layer exists. Today the window is a stock Blizzard
`BasicFrameTemplateWithInset` frame, buttons are
`UIPanelButtonTemplate`, checks are `UICheckButtonTemplate`,
and colors are inline literals in 37 places (gold headers,
white 0.25 hairlines, 0.55 grey text, three status colors,
plus the shared `GoldColor` and `MageNameColor` constants
that are already used correctly in the hot paths). Restyling
by editing tabs one by one would take longer than the
redesign in `03` and would be undone by the next layout pass.
The recommended path is: (1) extract a `Core/Theme.lua`
palette module with named tokens (`header`, `accent`,
`panel`, `panelBorder`, `text`, `textDim`, `success`,
`warning`, `danger`, `mage`); (2) ship three built-in
themes - Classic (today's look, the default), Midnight
(deep navy, soft panels, gold accent), and Warm Tavern
(warm browns, parchment tint); (3) add a theme dropdown in
Settings, persisted as `MuberDB.settings.theme`; (4) have
`Widgets` and the tab files read tokens instead of literals.
Themes change skin only - never layout, geometry, or wire
data - so a theme switch is a repaint, not a rebuild, and
the existing layout tests keep passing. Score: this
approach rates 8/10, hand-restyling the tabs rates 4/10,
and a full custom frame art set rates 6/10 on impact but
3/10 on effort and maintenance. Do not do a texture-heavy
art pass first; the palette is 80% of the perceived
modernity at 20% of the cost.

![Three proposed themes, schematic](img/03-themes.png)

## What "modern" would mean here

The Midnight-engine client itself uses dark translucent
panels, rounded corners, and restrained accent color. A
modern Muber look, on the client's own terms:

- Dark, slightly blue-tinted panel background instead of the
  template's flat grey inset.
- 1 px soft borders (white 0.12 to 0.18) instead of hairlines
  at 0.25, with a soft drop shadow (a 2 px black 0.35
  rectangle offset down-right - the only shadow technique
  that works with plain textures).
- Cards for driver rows (see `03`) with a subtle panel fill
  (`panel` token at alpha 0.35) and a 1 px border, instead
  of full-width hairline rows.
- Accent used sparingly: gold for headers, selection and
  prices; mage blue for names; green/red/yellow only for
  status. This is already the discipline; a theme layer
  makes it enforceable.
- 24 px icons (already harmonized on My Portals), 28 to 30 px
  row pitch, larger hit targets (the current 20 px favorite
  toggle is below comfortable mouse size).
- A faint portal-rune background texture on the window
  behind the panels, at low alpha (0.06 to 0.10), drawn from
  a bundled TGA like `Media/Star.tga`. Texture work is the
  only genuinely new art asset; everything else is color
  and geometry.

What "modern" should not mean: flat gradients, neon, or a
redesigned Blizzard template copy. The template's CloseButton
art and button states are free and tested; replacing them
reopens every template-risk problem the code comments
deliberately avoided.

## Options rated

Ratings 1 to 10 against: visual impact, effort (inverted:
10 is cheap), maintenance burden (inverted), and risk to
existing layout tests.

### Option A - Theme tokens plus three built-in themes (RECOMMENDED)

Score: impact 8, effort 7, maintenance 8, test risk 8.

- New `Core/Theme.lua` (TOC after `Constants`, before `Util`):
  `Theme.Get(name)`, `Theme.Apply()` returning a token table,
  and the three built-in palettes as data.
- `Widgets.AddHeader`, `AddSelectionBorder`, `CreateBoxedPanel`,
  `AddRowHover` and the divider sites read tokens. The
  ~37 inline literals collapse to token references.
- `UI:Show` sets the window background from the theme
  (a background texture on the frame, drawn behind the
  template inset) and a shadow texture. Tab files read
  `UI.theme` once per refresh, not per widget, to avoid
  re-querying.
- Settings gains a Theme dropdown (reuse the sound-picker
  popup pattern, `UI/SettingsTab.lua:161`), persisted in
  `MuberDB.settings.theme`, sanitized in
  `Database.Initialize` against the known theme list.
- Changing the theme repaints via `UI:Refresh()`; no rebuild,
  no saved-position loss. The default theme is Classic, so
  existing users see no change until they opt in.

Work: one new module, one settings row, a mechanical pass
over tab files replacing literals. About 2 days including
tests. This also pays down the debt that makes every future
restyle expensive.

### Option B - Hand-restyle the tabs, no theme system

Score: impact 6, effort 4, maintenance 3, test risk 6.

- Edit `SetColorTexture` / `SetTextColor` call sites directly
  to a new palette. Fast for one look, but the next look is
  another full pass, and the 37 literals drift apart again
  (the `0.55, 0.55, 0.55` grey is already spelled four
  different ways in the codebase).
- Rejected as the primary path. It is what happens if the
  theme module is deferred, and it is why the UI currently
  looks like five tabs from five different eras.

### Option C - Custom frame art: XML templates plus bundled textures

Score: impact 9, effort 3, maintenance 4, test risk 4.

- Replace `BasicFrameTemplateWithInset`, `UIPanelButtonTemplate`
  and `UICheckButtonTemplate` with addon-owned XML templates
  and bundled `.tga` art (rounded corners, custom button
  states, a window background).
- This is the "real" modern look and the one used by
  ForeverDungeonJournal-style addons. It is also a large,
  in-game-only surface: button states, disabled states,
  focus rings, and the CloseButton all need live verification,
  and the offline harness cannot render any of it. XML files
  also need `tools/package.lua` and `.pkgmeta` coverage.
- Rejected as the first step; revisit after Option A, using
  the theme tokens as the template's colors so the art pass
  does not fork the palette again.

### Option D - Follow the client's own modern templates only

Score: impact 5, effort 8, maintenance 8, test risk 7.

- Switch the shell to a newer Blizzard template family
  (the client ships several) and keep everything else.
- Cheap and safe, but the Forever client's template set is
  what it is; there is no guarantee a "modern" template
  exists or matches the 1280x720 layout, and the CloseButton
  and tab-strip work in `UI/MainFrame.lua` would be redone
  for a marginal gain. Keep as a fallback if Option A stalls.

### Option E - Per-faction themes (Alliance blue / Horde red)

Score: impact 5, effort 5, maintenance 5, test risk 6.

- Tint the accent by faction. Tempting, but faction is
  already encoded in the portal atlas and the `A`/`H` wire
  field; a red accent for Horde users would fight the gold
  price discipline and the mage-blue name rule. Skip unless
  the community asks for it.

## Recommended sequence

1. `Core/Theme.lua` with Classic tokens only, wired through
   `Widgets` and all tab files. Prove `check` + tests green
   with zero visual change (tokens equal today's literals).
2. Add Midnight and Warm Tavern palettes as data. Add the
   Settings dropdown. This is the whole feature.
3. With themes in place, do the Find card redesign from `03`
   reading theme tokens, so cards look right in all three
   themes from day one.
4. Only then consider Option C art: window background
   texture, then button states, one template at a time,
   each with an in-game proof step in `VERIFICATION.md`.

## Risks and guardrails

- Themes must never change geometry: no different paddings,
  pitches or widths per theme. The layout tests assert
  coordinates; a theme that moves a control breaks them and
  should be rejected.
- Secret values: theme application reads only `MuberDB` and
  constants, never live API data, so it is safe under
  lockdown except for the frame mutations it triggers
  (background texture show/hide). Gate the repaint with
  `Util.CanMutateUI()` the same way `UI:Show` does.
- Saved-variable migration: `theme` is a new `settings`
  field; `Database.Initialize` sanitizes it to a known name
  with Classic as fallback, mirroring `requestSoundKit`.
  Schema bump, one line in the changelog.
- Do not ship user-importable theme strings in this pass.
  A palette is a table of numbers; free-form input is a
  sanitization surface with no payoff yet.
- Art assets: the only new texture is a window background
  TGA, drawn in-house like `Media/Star.tga` (no unlicensed
  Blizzard art, per the existing MUB-58 precedent). Verify
  the file with `wow_file_search` / `wow_lua_lint` before
  referencing it, per the `wow` MCP guidance.
