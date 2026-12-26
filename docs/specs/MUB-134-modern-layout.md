# MUB-134: Three Settings axes: Appearance, Theme, Layout

Status: spec only, not implemented. Filed 2026-12-26, revised
twice: first to one whole-window Modern layout, then (this
revision) to three independent axes after the maintainer
proposed Appearance (Classic/Modern), Theme, and Layout
(Sidebar, Cards, Split, ...). No code, no saved-variable write,
and no wire change has been made for this ticket yet.

Mockups (1280x720 PNG, ImageMagick `convert`, same data
throughout):

- `docs/specs/drafts/MUB-134-default-dark-standard-find.png`
- `docs/specs/drafts/MUB-134-modern-midnight-standard-find.png`
- `docs/specs/drafts/MUB-134-modern-midnight-sidebar-find.png`
- `docs/specs/drafts/MUB-134-modern-warmtavern-split-find.png`
- `docs/specs/drafts/MUB-134-modern-midnight-cards-find.png`
- `docs/specs/drafts/MUB-134-default-midnight-sidebar-find.png`
- `docs/specs/drafts/MUB-134-default-dark-cards-find.png`
- `docs/specs/drafts/MUB-134-modern-midnight-standard-favorites.png`
- `docs/specs/drafts/MUB-134-modern-midnight-cards-favorites.png`
- `docs/specs/drafts/MUB-134-modern-warmtavern-split-favorites.png`
- `docs/specs/drafts/MUB-134-modern-midnight-standard-portals.png`
- `docs/specs/drafts/MUB-134-modern-midnight-standard-stats.png`
- `docs/specs/drafts/MUB-134-modern-midnight-standard-settings.png`
- `docs/specs/drafts/MUB-134-modern-light-standard-find.png`

The mockups are wireframes, not screenshots, drawn by the
committed generator `docs/specs/drafts/gen-mockups-v4.sh`.
Colors are the token values in section 7 and Appendix A.4,
rounded to hex for drawing. Geometry numbers in the mockups
match section 6 and Appendix A. The model cannot view
images in this environment, so the mockups were verified by
generation success and `identify` (all 1280x720 PNG), and
the ASCII art below plus Appendix A is the authoritative
check of what each mockup draws.

## 1. Requirement

1. The current window art (rock, marble, gold borders, stone
   buttons) reads old. Offer a modern variant.
2. Color choice stays: Midnight (blue-ish) and Warm Tavern
   (warm yellow/gold) are palettes. Dark and Light are
   palettes too, not layouts.
3. A second axis changes the whole window look: mainframe,
   every tab, all content. One general look per appearance,
   not a per-tab treatment.
4. A third axis changes arrangement: Sidebar, Cards, Split,
   ... It must work with both appearances.
5. Every combination offers the same UI features. Layouts and
   appearances may look different and move things; they must
   never remove, hide, or disable a control or a flow that
   another combination has (section 6.8, the parity contract).
   This is a hard requirement, not a nicety: a player who
   picks Cards must still be able to filter, whisper, edit
   notes, and request a portal exactly as in Standard.

## 2. Current state, grounded

### 2.1 Theme is color only, by design

`Core/Theme.lua:1-11` states the contract explicitly: "A theme
never changes geometry, layout, hit targets, or which texture
or atlas is drawn." Four palettes exist (Classic, Midnight,
Warm Tavern, High Contrast), each a token table. `WindowTint`,
`InsetTint`, and `BorderTint` multiply the shipped
`BasicFrameTemplateWithInset` textures via `SetVertexColor`
(`UI/MainFrame.lua:242-262`, `TintWindow`). Gold is a shared
constant, `Constants.GoldColor` (`Core/Constants.lua:245`),
used for money text, headers, and selection borders alike.

### 2.2 The shell is Blizzard Warcraft art

Window: `CreateFrame(..., "BasicFrameTemplateWithInset")` at
`UI/MainFrame.lua:267`, 1280x720 from `Core/Layout.lua:15`
(tab 150x30 gap 6, `TabTop -28`, content `14, -64`, header
gap 6), with rock `Bg`, marble `InsetBg`, gold border pieces,
its own `CloseButton`, a shadow offset texture, and a hidden
rune layer. Header: title plus a 24x24 `dungeon` atlas icon
(`MainFrame.lua:310-327`). Tabs: plain `Button` frames with a
20x20 icon, label, hover fill, and 2px gold selected
underline (`MainFrame.lua:45-91`), spread full-width after
all tabs are built (`406-420`). Controls:
`UIPanelButtonTemplate`, `UICheckButtonTemplate`,
`InputBoxTemplate`, `WowStyle1DropdownTemplate` + `MenuUtil`,
`UIPanelScrollFrameTemplate` (`UI/Widgets.lua`, all tabs).
Shared widgets: `AddHeader` (gold `GameFontNormal`),
`AddSelectionBorder` (four 1px gold strips), `AddRowHover`
(`RowFill` plus `HIGHLIGHT`), `CreateBoxedPanel` (1px strips
plus optional fill).

### 2.3 Each tab has a list or a form, and that bounds Layout

Tab geometry is file-local, not tokenized (only shell and
Find numbers live in `Core/Layout.lua:14-36`):

- Find (`UI/FindTab.lua:285-530`): status row with
  Connect/Disconnect and Scan, destination filter buttons
  (All plus one city button per own-faction portal), one
  filter row (search, price dropdown, here-only, favorites
  first, rating dropdown), a mage-row scroll list
  (`CreateMageRow`, 30/26), and a request panel below
  (portal checks, Muber Eats checks, rate row). Selection
  state is `UI.selectedMage` / `UI.selectedPortal`; a filter
  pick preselects its city.
- Favorites (`UI/FavoritesTab.lua:92-191, 197-311`): filter
  row (search, Online only, Offering only, rating dropdown)
  and 46/42 rows. Each row carries a presence dot, a
  name-button that opens a whisper, rating, zone, offering
  status, an editable private note (`CreateTextEditBox`,
  commit on Enter or focus loss), and a Remove button.
- My Portals (`UI/PortalsTab.lua:79-514`): header band
  (Portal Service state, Start/Stop offering, Rune of
  Portals count), then an incoming-requests band at the top
  (12-row pool, 28px pitch, Accept/Decline chained after
  each label), then the offer form (portal rows at 36/32,
  Muber Eats column, default price, driver note).
- Statistics (`UI/StatsTab.lua:50-118`): two fixed 600px
  columns (As a Driver, As a Rider), 22px label pool, and a
  ride-history list below. No selection, no forms.
- Settings (`UI/SettingsTab.lua:51-280`): four sections
  (Network, Behavior, Appearance, Diagnostics) of status
  lines, checks, dropdowns, and buttons. No list.

Consequence, grounded: Sidebar is shell-level and applies to
all tabs. Cards and Split only make sense where a list exists
(Find, Favorites; My Portals' offer and request rows are
secondary lists). Statistics and Settings have no list, so
Cards and Split leave their arrangement alone and only
Appearance and Theme change them. Any Layout that
pretends to rearrange those two tabs would be fiction.

### 2.4 The Settings surface today

`UI/SettingsTab.lua:143-211`: the Appearance section has
exactly one control, the Theme dropdown, built through the
shared `Widgets.CreateDropdown` (`UI/Widgets.lua:138-204`).
Picking a theme writes `MuberDB.settings.theme` and calls
`UI:Rebuild()` (`SettingsTab.lua:194-203`), which hides and
rebuilds the whole window and defers to combat end when
locked (`UI/MainFrame.lua:123-134`). All three axes use that
same rebuild-on-pick mechanism: appearance and layout are
build-time state, like class is. `Core/Database.lua:82-91`
sanitizes a saved theme against `Theme.Names()` and falls
back to `"Classic"`; the default is
`Constants.Defaults.settings.theme = "Classic"`
(`Core/Constants.lua:367-374`, `schemaVersion = 20`).

### 2.5 What the offline harness can prove today

`tests/harness_client.lua:114-121` models only five templates
as name tables, and `206-235` gives
`BasicFrameTemplateWithInset` named texture children plus a
`CloseButton`. `tests/harness_world.lua` provides
`SetColorTexture`, `SetVertexColor` (Texture only),
`CreateTexture`, `CreateFontString`, and generic texture
setters. There is **no** `SetBackdrop` or `BackdropTemplate`
in the harness. All three axes below are built from plain
frames plus `SetColorTexture`, so they are testable today
with zero harness changes.

## 3. What is achievable on WoW Forever

Grounded with the `wow` MCP (Forever index, synced
2026-11-20):

- `BackdropTemplate` exists (`Blizzard_SharedXML/Backdrop.xml:5`;
  `SetBackdrop` at `Backdrop.lua:336`), and installed addons
  use it (ForeverDungeonJournal `Core/Journal.lua:1786`,
  Questie `AddonDialog/Dialog.lua:163`, Baganator
  `Skins/Dark.lua:127`). It is **not needed** for this ticket:
  hand-drawn 1px strips already work and are harness-proven.
- `UIPanelButtonTemplate`, `UIPanelScrollFrameTemplate`,
  `WowStyle1DropdownTemplate` all ship on Forever.
- **No rounded corners.** WoW frames are rectangular; a
  "card" is a rectangle with a solid fill and 1px border.
  A flat modern look means square corners, opaque fills,
  hairline borders, accent active states. That is the
  ElvUI / GW2-skin language installed addons already use.
- **No new font weights.** Headers change color (and case)
  through existing font objects only.
- **Checks, edit boxes, dropdown menus, and scroll bars keep
  Blizzard art** in the first implementation. `UICheckButtonTemplate`
  is already a plain grey box; `MenuUtil` owns menu behavior.
  Custom flat versions are stretch goals (section 8.4).

Conclusion: three axes are achievable with the current setup,
because each axis is build-time only and reuses existing
state: Appearance re-skins the shell and widgets, Color
Scheme supplies palette tokens, Layout re-parents existing
row builders under different geometry. No new data, no new
flows, no new API surface.

## 4. Naming (decided)

The maintainer's final naming, adopted here:

| Axis | Dropdown label | Saved key | Values |
| --- | --- | --- | --- |
| Art language | Appearance | `settings.appearance` | Default, Modern |
| Palette | Theme | `settings.theme` | Dark, Midnight, Warm Tavern, Light, High Contrast |
| Arrangement | Layout | `settings.layout` | Standard, Sidebar, Cards, Split |

Why this split: "Appearance" names the art language (rock
and marble versus flat), "Theme" names the palette and
matches the existing `Core/Theme.lua` module, and "Layout"
names the arrangement. "Color Scheme" was considered and
dropped: it implies schemes are interchangeable filters on
one art language, which is exactly what Theme already
describes. "Default" (not "Classic") for the old art
language was confirmed in the previous revision; the old
palette "Classic" becomes **Dark** (it is a neutral dark
scheme, and "Default" says nothing about color). Midnight
and Warm Tavern keep their names; Light is new; High
Contrast keeps its name. Only the saved values change;
`Core/Theme.lua` keeps its module name and token tables.

Saved variables become:

```lua
settings = {
    appearance = "Default",    -- Default | Modern
    theme      = "Dark",       -- Dark | Midnight | Warm Tavern | Light | High Contrast
    layout     = "Standard",   -- Standard | Sidebar | Cards | Split
}
```

Migration: `Database.Initialize` rewrites a saved
`settings.theme` of `"Classic"` to `"Dark"` (an alias, not
a fallback, so the look is preserved exactly) and
sanitizes all three keys on every load (unknown becomes
the default). `schemaVersion` bumps 20 to 21. Nothing from
earlier spec revisions has shipped, so no `settings.style`
migration is needed. `Theme.Get("Classic")` keeps aliasing
to the Dark table during the transition release.

## 5. Settings placement

All three dropdowns live in the Appearance section of the
Settings tab, stacked, using the identical
`Widgets.CreateDropdown` pattern and label-centering rule
(label `LEFT` to the button, y offset 0), each 200px wide,
each rebuilding the window on pick:

- Appearance: "Art language. Default or Modern."
- Theme: "Palette. Dark, Midnight, Warm Tavern,
  Light, High Contrast."
- Layout: "Arrangement. Standard, Sidebar, Cards, Split."

Mockup: `MUB-134-modern-midnight-standard-settings.png`.

## 6. The three axes, specified

### 6.1 Appearance: Default

The current window, unchanged except the rename: rock and
marble `BasicFrameTemplateWithInset`, tinted per Color
Scheme via `SetVertexColor`; tab strip above the content
with icons and a gold selected underline; `UIPanelButtonTemplate`
buttons; 1px gold selection borders; gold headers.

### 6.2 Appearance: Modern

Same data and flows, flat skin, whole window. Plain frame
with an opaque `Surface` fill and 1px `Border` strips; a
52px header bar (`SurfaceBar`, status pill right, flat `x`
close button); a 34px tab row with flat fills and an
`Accent` underline on the active tab; content left margin
16; window stays 1280x720, DIALOG strata, draggable from
the header. Status pill ownership (decided): the Find tab
keeps its status row and Connect/Disconnect toggle in both
appearances, as section 6.8 parity requires. The shell
pill is a read-only mirror of the same status string, with
no controls, refreshed alongside the Find status row in
`UI:Refresh`. Default appearance has no pill.

Shared rules: headers in `Accent`, uppercase;
buttons from plain `Button` with `SetColorTexture` states
(normal `SurfaceRaised`, hover `Accent` 0.15, pushed
`Accent` 0.25; primary actions filled `Accent` with
`AccentText`); selection borders in `Accent` with a
`SelectedFill` backing; rows on `SurfaceRaised` with a 1px
`Border` hairline between them and `Accent` 0.12 hover;
panels are raised cards (fill plus 1px border, 12px
padding). Checks, edit boxes, dropdowns, and scroll bars
keep their Blizzard templates. Modern branching is
decided once, at build time, inside `UI/Widgets.lua`
via `Appearance.IsModern()`; flat buttons are plain
`Button`s whose child textures carry the `SetColorTexture`
states (normal, hover, pushed, primary), and callers do
not thread an appearance parameter. Money text stays gold
in every appearance and scheme.

### 6.3 Layout: Standard

The arrangement today, under either appearance: top tab
strip, table lists (Find 30/26, Favorites 46/42, My Portals
36/32), request and offer forms below the lists, Statistics
two columns, Settings sections. In Modern, Standard lists
use the section 6.2 skin (Find rows 36/32, request panel
becomes a raised card, My Portals offers and requests
become raised cards, Favorites rows 48/44, Statistics two
cards plus a ride-history card, Settings four cards).
Modern Find keeps the second filter row (decided): row 1
is search plus destination chips plus Scan, and row 2 is
Price, here-only, favorites-first, and Rating, chained
from the left margin exactly as in Default. The status
row sits above row 1 in every layout, so Find always
stacks three bands: status, row 1, row 2. Exact
absolute geometry is in Appendix A.2.
Mockups: `MUB-134-modern-midnight-standard-*.png`,
`MUB-134-default-dark-standard-find.png`.

```
+======================================================================+
| Muber   Portal services          [ Connected 6 drivers ]        [x]  |
+======================================================================+
| [ Find a Portal ] [ My Portals ] [ Favorites ] [ Statistics ]        |
|  ^^^^^^^^^^^^^^                                                 |
+======================================================================+
|  MuberNet Status: Connected 6 drivers              [ Disconnect ]    |
|  +--------------------------------+ [All] [SW] [IF] [Org] [Scan]     |
|  | Search drivers...              |                                |
|  +--------------------------------+                                |
|  Price [ Any ] [ ] In your zone only  [ ] Favorites first  Rating [ Any ]|
|  MAGE             ZONE              PORTALS  NOTE           RATING  |
|  ------------------------------------------------------------------  |
|  Aelindra Moonwhisper  Stormwind City   [o] 1g  Always help  *****  |
|  Kael Thornblade       Ironforge        [o] FREE Rune stock *****  |
|  +----------------------------------------------------------------+  |
|  | REQUEST - Aelindra Moonwhisper                                 |  |
|  | [ ] Stormwind City - 1g      [ ] Food                         |  |
|  | [ ] Ironforge - FREE         [ ] Water                         |  |
|  |                                              [ Request Portal ] |  |
|  +----------------------------------------------------------------+  |
+======================================================================+
```

### 6.4 Layout: Sidebar

Shell only. A 190px left rail replaces the tab strip:
icon and label stacked per tab, selected tab raised with
`Accent` text (or gold in Default appearance), status
pinned at the rail bottom. Content starts at x 210. Every
tab's list keeps its Standard arrangement; only its x
origin and width change (Find list 1026 wide, note column
compresses; My Portals and Favorites tables shift right;
Statistics columns and Settings cards re-center to the
narrower content). Appearance and Theme are
unchanged in effect. Mockups:
`MUB-134-modern-midnight-sidebar-find.png`,
`MUB-134-default-midnight-sidebar-find.png` (the second
proves Sidebar works with Default art too).

```
+====================+=================================================+
| Muber              |  +------------------------------------------+  |
|                    |  | Search drivers...                  [Scan] |  |
| [ Find a Portal ]  |  +------------------------------------------+  |
|                    |  MAGE        ZONE          PORTALS NOTE RATING |
| My Portals         |  ---------------------------------------------- |
| Favorites          |  Aelindra   Stormwind     [o] 1g  Always  *****|
| Statistics         |  Kael       Ironforge     [o] FREE Rune   *****|
| Settings           |  Lyra       Orgrimmar     [o] 2g  Tips    *****|
|                    |  +------------------------------------------+  |
| Connected 6        |  | REQUEST                                  |  |
| drivers            |  | [ ] Stormwind City - 1g                  |  |
|                    |  | [ ] Ironforge - FREE   [ ] Food           |  |
|                    |  |                          [ Request Portal ]|  |
+====================+=================================================+
```

### 6.5 Layout: Cards

List presentation only. Find and Favorites lists become a
two-column grid of cards. The grid lives in a scroll
frame (`UIPanelScrollFrameTemplate`, same as the table
lists) whose child height is `ceil(count / 2) * 160`;
card *i* goes to column `(i - 1) % 2`, row
`floor((i - 1) / 2)`, at `x = col * 404`, `y = -row *
160` in the scroll child. Card size is 388x144 with a
16px gutter (pitch 404x160). The Find request card
stays fixed below the scroll frame, not inside it.
Find card internals (card-relative `TOPLEFT`): icon
tile 32x32 at (12, -12); name at x 56, y -12 (width
320); zone at x 56, y -36; note at x 56, y -58 (width
320, dim); portal chips at y -96: icon 20x20 at
`x = 12 + i * 28` with price text chained 2px right of
the icon; rating star plus number right-aligned at
x 300, y -96; favorite toggle 20x20 at x 344, y -96.
The selected card takes the `Accent` border (gold in
Default appearance). Favorites card internals: presence
dot 19px anchored `RIGHT` to the name, name at (12, -12)
width 320; zone at (12, -36); rating star plus number
and offering status on the line at y -58; editable note
box 332x24 at (12, -86) with the same commit discipline
as the table rows; Whisper button 120x28 at (12, -122);
Remove button 120x28 at (256, -122). Find Cards keeps
the second filter row (Price, here-only, favorites-first,
Rating) below the search row, as in Modern Standard.
The Find request card below the grid is the same card
as Modern Standard (window y 492, h 208).

Find Cards carries over row 1 (search, destination
chips, Scan) from the Standard layout of the active
appearance, with the status row above it. Grid
viewports (window-absolute y): Modern Find 218 to 480
(below row 2, above the request card; the first card
row is fully visible, the second peeks), Default Find
162 to 700, Favorites 162 to 700 (below the single
filter row, which reuses the Standard filter row of the
active appearance). The first card row starts at the
viewport top; further rows scroll.

My Portals in Cards: incoming request rows become
card rows of height 48 at pitch 52 starting at tab y
-84 (the Standard rows top), full list width, raised
fill plus 1px border; label at x 12, Accept 72x28
chained 12px right of the label, Decline 84x28 chained
8px right of Accept (same chain as the table rows).
Offer rows follow 12px below the last request card row
at pitch 52, height 48, full list width, raised fill
plus 1px border; the internal control x positions are
unchanged (icon 2, name 36, offer check 232, price
edit 266 relative to the row). The column header band
is omitted in Cards. Default price, Muber Eats, and
driver note keep the Standard tab offsets, shifted
below the last offer card row. Statistics and Settings
keep their arrangement; only Appearance and Theme
change them.
Mockups:
`MUB-134-modern-midnight-cards-find.png`,
`MUB-134-modern-midnight-cards-favorites.png`,
`MUB-134-default-dark-cards-find.png` (Cards with Default
art: card borders in gold, buttons in stone).

```
+======================================================================+
| Muber   Portal services          [ Connected 6 drivers ]        [x]  |
+======================================================================+
| [ Find a Portal ] [ My Portals ] [ Favorites ] [ Statistics ]        |
|  ^^^^^^^^^^^^^^                                                 |
+======================================================================+
|  +------------------------+  +------------------------+            |
|  | [icon] Aelindra        |  | [icon] Kael            |            |
|  | Stormwind City         |  | Ironforge              |            |
|  | Always happy to help   |  | Rune of Portals stock  |            |
|  | [o] 1g [o] FREE *****  |  | [o] FREE         ***** |            |
|  +------------------------+  +------------------------+            |
|  +------------------------+  +------------------------+            |
|  | [icon] Lyra            |  | [icon] Thistle         |            |
|  | Orgrimmar              |  | Darnassus              |            |
|  | Tips welcome           |  | Online since login     |            |
|  | [o] 2g           ***** |  | [o] 1g           ***** |            |
|  +------------------------+  +------------------------+            |
|  +----------------------------------------------------------------+  |
|  | REQUEST - Aelindra Moonwhisper  [ ] SW  [ ] IF  [ ] Food     |  |
|  |                                    [ ] Dar  [ ] Water  [ Request ]|
|  +----------------------------------------------------------------+  |
+======================================================================+
```

### 6.6 Layout: Split

Master-detail, Find and Favorites only. Geometry
(window-absolute y, Modern; in Default the same bands
use the Default content top): status row y 106 over the
left column only; search row y 142 h 40 over the left
column only; a full-width second filter row at y 188,
height 24 (Price, here-only, favorites-first, Rating,
chained from the left margin, as in Modern Standard);
panes from y 222 to y 700 (478 tall). Left: master list
444 wide, rows pitch 56 height 48, two lines (name;
zone plus best price or rating). Right: detail pane at
x +460, width 772, full pane height, always showing the
selected driver. Selection updates the right pane
immediately, so there is no scroll from list to request.
My Portals keeps its top requests band and offer form
below (it is already a top-priority band, and a split
there would hide offers); Statistics and Settings keep
their arrangement. Mockups:
`MUB-134-modern-warmtavern-split-find.png`,
`MUB-134-modern-warmtavern-split-favorites.png`.

Find detail (pane-relative TOPLEFT): name at y -12,
zone and note at y -36, rating at y -58 as star icon
plus number (the same StarIcon pattern as Find rows,
not prose), hairline at y -82. The request panel is
built by the same code as the Standard request box but
with pane-relative offsets: portal checks at x 12, y
-110, pitch 28; Muber Eats checks at x 460, y -110
(Food) and y -138 (Water); Request Portal 188x40 at
x 12, y -438 (bottom-left of the pane). Selection is
the existing `UI.selectedMage`; clicking a master row
calls the same selection path as clicking a table row.

Favorites detail (new state, decided here): Favorites
has no selection state today, so Split adds
`UI.favSelected`, a display-name key or nil, set by
clicking a master row. `RefreshFavorites` in Split:
when `UI.favSelected` is unset or no longer in the
filtered list, it selects the first visible favorite;
the detail pane is then rebuilt from
`Services.FavoriteState` for that driver (pane-relative
TOPLEFT): presence dot and name at y -12, zone and
offering status at y -36, rating line (star icon plus
number) at y -58, editable note box 480x24 at x 12,
y -86 with the same `CreateTextEditBox` commit
discipline, Whisper button 120x28 at x 12, y -122
calling `Widgets.OpenWhisper(name)`, and Remove button
120x28 at x 256, y -122 calling
`ServicesMod.ToggleFavorite(name)` (the same paths as
the table rows, no new services). With an empty
favorite list the detail pane shows the no-favorites
hint instead of stale data. `UI.favSelected` is
runtime-only, like the other `UI.fav*` filters.

```
+======================================================================+
| Muber   Portal services          [ Connected 6 drivers ]        [x]  |
+======================================================================+
| [ Find a Portal ] [ My Portals ] [ Favorites ] [ Statistics ]        |
|  ^^^^^^^^^^^^^^                                                 |
+======================================================================+
|  +------------------------+                                        |
|  | Search drivers...       |                                        |
|  +------------------------+                                        |
|  Price [ Any ] [ ] In your zone only  [ ] Favorites first  Rating [ Any ]|
|  +------------------------+  +--------------------------------------+  |
|  | Aelindra Moonwhisper    |  | Aelindra Moonwhisper                |  |
|  | Stormwind City - 1g     |  | Stormwind City  Always happy to help |  |
|  +------------------------+  | [star] 4.5                          |  |
|  | Kael Thornblade         |  +--------------------------------------+  |
|  | Ironforge - FREE        |  | REQUEST A PORTAL                     |  |
|  +------------------------+  | [ ] Stormwind City - 1g             |  |
|  | Lyra Dawnfall           |  | [ ] Ironforge - FREE                |  |
|  | Orgrimmar - 2g          |  | [ ] Darnassus - 1g                   |  |
|                              |  | [ ] Food     [ ] Water              |  |
|                              |  | [ Request Portal ]                   |  |
+======================================================================+
```

### 6.7 Layout x tab map

| Tab | Standard | Sidebar | Cards | Split |
| --- | --- | --- | --- | --- |
| Find | table + request below | table (x 210) | card grid + request card | master-detail |
| Favorites | table rows | table (x 210) | card grid | master-detail |
| My Portals | requests band + form | shifted right | card rows | same as Standard |
| Statistics | two columns + history | shifted right | same as Standard | same as Standard |
| Settings | sections | shifted right | same as Standard | same as Standard |

Sidebar changes only the shell; Cards and Split change
only list tabs. No tab loses a control in any layout.

### 6.8 Feature parity contract

Every combination of Appearance x Theme x Layout
must expose, per tab:

- **Find**: MuberNet status, Connect/Disconnect, Scan, All
  plus city filter buttons, search, price filter,
  here-only, favorites-first, rating filter, driver list
  with name, zone, portal chips with prices, note, rating,
  favorite toggle; request panel with portal checks, Muber
  Eats checks, rate row, and Request Portal. In Split the
  request panel lives in the detail pane; in Cards below
  the grid. Same `UI.selectedMage` state drives all three.
- **Favorites**: search, Online only, Offering only, rating
  dropdown; per driver: presence, name (click = whisper),
  rating, zone, offering status, editable note, Remove.
  In Split the note and Remove live in the detail pane; in
  Cards on the card itself.
- **My Portals**: Portal Service state, Start/Stop
  offering, Rune of Portals count, incoming requests with
  Accept/Decline, offer checks and prices, default price,
  Muber Eats offers, driver note.
- **Statistics**: every counter and ride-history line that
  Standard shows.
- **Settings**: every switch, dropdown (including all
  three axes), and button.

Tests assert this contract (section 9): for each layout,
the Find build exposes the same control set, and Favorites
rows expose note edit and Remove. A layout that drops a
control fails the gate, not the playtest.

### 6.9 Layout geometry API (decided)

Two new modules, mirroring `Core/Theme.lua`'s shape.
`Core/Appearance.lua` (TOC after `Core/Theme.lua`, before
`Core/Layout.lua`): `Names()` returns `Default`, `Modern`;
`Get(name)`, `Current()`, `CurrentName()`,
`IsModern(name)`. It owns no geometry; appearance changes
skin only.

`Core/Layout.lua` keeps its existing `Layout.*` constants
as the Default/Standard source and gains:
`Names()` returning `Standard`, `Sidebar`, `Cards`,
`Split`; `CurrentName()` sanitized from
`settings.layout`; `Geometry(appearance, layout)` returning
a fresh merged table; `CurrentGeometry()` calling
`Geometry(Appearance.CurrentName(), Layout.CurrentName())`.
Tabs call `CurrentGeometry()` once at build time (the
existing build-time-only pattern) and read fields from
that table; they never call `Geometry` per refresh.

The merged table always carries every shell and
Find/Favorites/Cards/Split field, with Defaults/
Standard values as the base. My Portals, Statistics,
and Settings keep their file-local constants and read
only `ContentLeft`, `ContentTop`, `ContentWidth`, and
`ContentHeight` from it:

| Field | Default/Standard | Modern/Standard | Sidebar (either) | Cards / Split |
| --- | --- | --- | --- | --- |
| ContentLeft, ContentTop | 14, -64 | 16, -100 | 210, -64 / -100 | as Standard |
| ContentWidth, ContentHeight | 1252, 656 | 1248, 620 | 1056, 656 / 620 | as Standard |
| HeaderHeight, TabRowHeight | template, 30 | 52, 34 | template, 30 / 52, 34 | as Standard |
| Margin, HeaderGap | 12, 6 | 12, 6 | 12, 6 | 12, 6 |
| FindListWidth, FindViewport | 1228, 340 | 1248, 242 | 1032, 340 / 242 | grid: see below |
| FindRowPitch, FindRowHeight | 30, 26 | 36, 32 | 30, 26 / 36, 32 | n/a |
| FindRequestCardTop, Height | -454, 180 | window 492, h 208 | -454, 180 / window 492, h 208 | window 492, h 208 (Cards) |
| FavoritesRowPitch, Height | 46, 42 | 48, 44 | 46, 42 / 48, 44 | n/a |
| SidebarWidth, RailTabHeight | - | - | 190, 48 | - |
| CardWidth, CardHeight, CardPitchX, CardPitchY | - | - | - | 388, 144, 404, 160 |
| SplitListWidth, SplitDetailX, SplitRowPitch | - | - | - | 444, 460, 56 |

(Modern/Standard and Cards request cards are
window-absolute, see Appendix A.2; every other Find
field is content-relative as today. `Geometry` returns
the request card in the same coordinate system the
calling tab uses, so the two representations are
converted once, in `Geometry`, not at each call site.)

## 7. Token design

Palettes gain modern surface tokens. Default appearance
does not read them, so existing behavior is untouched.
Values are the mockup values (RGB 0..1).

| Token | Dark | Midnight | Warm Tavern | High Contrast | Light |
| --- | --- | --- | --- | --- | --- |
| Surface | 0.078,0.078,0.078 | 0.055,0.075,0.125 | 0.102,0.078,0.055 | 0.039,0.039,0.039 | 0.949,0.941,0.922 |
| SurfaceRaised | 0.137,0.137,0.137 | 0.137,0.184,0.322 | 0.204,0.149,0.090 | 0.122,0.122,0.122 | 1,1,1 |
| SurfaceBar | 0.122,0.122,0.122 | 0.086,0.114,0.200 | 0.165,0.125,0.075 | 0.098,0.098,0.098 | 1,1,1 |
| Border | 0.35,0.35,0.35 | 0.200,0.251,0.431 | 0.42,0.322,0.153 | 0.45,0.45,0.45 | 0.847,0.824,0.769 |
| TextPrimary | 0.93,0.93,0.93 | 0.91,0.925,0.96 | 0.96,0.918,0.839 | 1,1,1 | 0.118,0.141,0.188 |
| TextSecondary | 0.65,0.65,0.65 | 0.604,0.639,0.722 | 0.722,0.666,0.549 | 0.72,0.72,0.72 | 0.42,0.45,0.50 |
| Accent | 0.85,0.85,0.85 | 0.498,0.722,1 | 1,0.812,0.478 | 1,1,1 | 0.184,0.435,0.871 |
| AccentText | black | white | white | black | white |

Rules: money text keeps `Constants.GoldColor` in every
appearance, scheme, and layout, including Light. Modern
headers and active states use `Accent`, not gold; Default
appearance keeps gold headers and selection borders. In
Default appearance, the new palette entries map to
`WindowTint` / `InsetTint` / `BorderTint` as today (Dark
stays white tints, Light uses pale grey tints, Midnight
and Warm Tavern keep their tints). `Core/Theme.lua` keeps
the legacy token names; new surface accessors sit beside
them.

Geometry: a new `Core/Appearance.lua` (Names, Current,
IsModern; it owns no geometry) and `Core/Layout.lua`
extended with layout names and the merged geometry
table of section 6.9. `Core/Layout.lua` remains the
Default/Standard geometry source.

## 8. Implementation plan (for the later session)

No code in this spec session. Phases, each passing both
gates (`lua5.1 tools/check.lua`, `lua5.1 tests/run.lua`),
one commit per phase at minimum:

1. **Axes and palettes.** `Core/Theme.lua`: rename Classic
   entry to Dark (same tokens), add Light, add surface
   tokens and accessors, alias `"Classic" -> Dark`. New
   `Core/Appearance.lua` (Default, Modern) and layout names
   in `Core/Layout.lua` (add `Core.Appearance` to its
   module dependencies). `Core/Database.lua`: pre-map
   saved `settings.theme` `"Classic"` to `"Dark"` before
   validation, add `settings.appearance` and
   `settings.layout`, `schemaVersion = 21`. The addon is
   still beta with no real users: no data migration beyond
   this value alias is needed, and deleting old
   SavedVariables is an acceptable fallback. Settings:
   three dropdowns, all rebuilding on pick.
2. **Modern appearance, Standard layout.** Shell branch in
   `UI/MainFrame.lua`, flat widgets in `UI/Widgets.lua`
   (build-time `Appearance.IsModern()` branch, child
   textures with `SetColorTexture` states), and the
   Standard Modern pass for all five tabs (section 6.3,
   geometry Appendix A.2).
3. **Sidebar.** Rail builder in `MainFrame.lua`; every tab
   takes `ContentLeft` from `Layout.Geometry()`. Lists
   unchanged.
4. **Cards.** Scroll-frame grid builders for Find and
   Favorites per section 6.5 (card internals and the
   `ceil(count / 2) * 160` child height); the Find
   request card stays fixed below the scroll frame.
   Card rows (height 48, pitch 52) for My Portals
   offers and requests.
5. **Split.** Master-detail for Find and Favorites per
   section 6.6: `UI.selectedMage` for Find; new
   `UI.favSelected` state for Favorites, defaulting to
   the first visible favorite, with the detail pane
   reusing `Services.FavoriteState`, `Widgets.OpenWhisper`
   and `ServicesMod.ToggleFavorite`.

### 8.1 BackdropTemplate: not used

A backdrop is Blizzard's helper for drawing a panel
background and border in one call. Rejected: hand-drawn
1px strips already work and are harness-proven. If a
future panel wants one consistent inset treatment, adopt
it then, guarded by `type(frame.SetBackdrop) == "function"`,
with the strip path as fallback.

### 8.2 Stretch (only if wanted)

Custom flat check buttons, a thin custom scroll bar, a
minimap button restyle, combining Sidebar with Cards or
Split (a second layout dimension, not this ticket).

## 9. Test plan

Offline, through the module boundary (`NS.Theme`,
`NS.Appearance`, `NS.Layout`, `UI:Rebuild`, the three
dropdowns):

- Sanitization and migration: legacy `settings.theme =
  "Classic"` becomes `theme = "Dark"`; unknown
  values fall back to Default / Dark / Standard.
- Each dropdown lists its axis values, saves the pick,
  rebuilds, preserves the active tab, and defers in
  combat.
- Shell: Default uses `BasicFrameTemplateWithInset`;
  Modern uses a plain frame, header 52, tab row 34;
  Sidebar puts content at x 210 for every tab.
- Parity (the contract, section 6.8): for each of the
  four layouts, the Find build exposes search, price,
  here-only, favorites-first, rating controls, and a
  request panel with the same check counts; Favorites
  rows expose note edit and Remove; My Portals exposes
  Accept/Decline per request row.
- Golden geometry: `Layout.Geometry(appearance, layout)`
  equals the section 6 / 6.9 numbers for each
  appearance and layout; `Layout.CurrentGeometry()`
  follows the saved settings.
- Cards: the scroll child height is `ceil(count / 2) *
  160` and card *i* lands at column `(i - 1) % 2`, row
  `floor((i - 1) / 2)`; the request card stays fixed
  below the scroll frame.
- Split: clicking a master row updates the detail pane
  immediately; `UI.favSelected` falls back to the first
  visible favorite when unset or stale, and the empty
  list shows the no-favorites hint.
- Both gates green after every commit; no test-only
  branches in production code.

The harness proves geometry, token wiring, and control
presence. It cannot prove the flat look reads as modern,
that Cards and Split are pleasant at real UI scale, or
that Light contrast holds. Those are in-game proof
(section 11).

## 10. Wire and schema impact

- Wire: none. All three axes are local UI state; no
  packet, prefix, or codec change. Compatible with every
  previous version.
- Saved variables: `settings.appearance` and
  `settings.layout` (new), `settings.theme` (value alias
  `"Classic"` to `"Dark"`), `schemaVersion` 20 to 21.
  `Database.Initialize` sanitizes all three on every load,
  so old, corrupt, and seed saves all land valid.

## 11. In-game verification (to add to docs/VERIFICATION.md)

1. Default appearance: unchanged look, all tabs.
2. Modern, Standard: whole window flat, every tab.
3. Sidebar with Default, then with Modern: rail only,
   lists intact.
4. Cards, then Split: every Find and Favorites control
   from section 6.8 still reachable; request and note
   edit end to end (two-client for requests).
5. Midnight, then Warm Tavern, then Light, in Modern:
   only colors change.
6. In combat, pick any axis: no error, rebuild at combat
   end.
7. `/reload`: all three axes persist.

## 12. Decisions

1. Appearance values **Default / Modern**: Default confirmed
   in the previous revision and kept here; "Classic" was
   the alternative in this revision's proposal.
2. Naming: **Appearance / Theme / Layout** (section 4).
   The internal `Core/Theme.lua` module keeps its name;
   only the saved values change (`"Classic"` to `"Dark"`).
3. Palette set: **Dark / Midnight / Warm Tavern / Light /
   High Contrast**, with "Dark" replacing "Classic".
4. `schemaVersion` bump to 21: confirmed.
5. `BackdropTemplate`: **not used** (section 8.1).
6. Sidebar keeps table lists; Cards and Split rearrange
   list tabs only. My Portals, Statistics, and Settings
   keep their arrangement under Cards and Split.
7. Combining Sidebar with Cards or Split is **out of
   scope**: Layout is a single choice.

## 13. Out of scope

- Any change to network, discovery, booking, pricing, or
  wire format. Any new saved data beyond the three axis
  keys and the `"Classic"` to `"Dark"` value alias. Minimap
  button restyle. Re-skinning `MenuUtil` menus, custom
  check buttons, custom scroll bars. Localization of the
  new entries. Responsive or resizable windows: every
  combination stays 1280x720, as today. Combining layouts.

## 14. Layout discipline: absolute origins, relative siblings

Added after the maintainer asked whether the absolute
positions and sizes everywhere are best practice. Verdict:
the current hybrid is right, and it should be made
explicit, tokenized, and enforced. "Everything relative"
is not achievable or desirable in WoW Lua:

- There is no percentage, flex, or auto-layout API.
  `Frame:SetSize` takes pixels only, and nothing in the
  addon uses `SetScale` or screen-size queries. Relative
  sizing can only mean *derived* sizing (a width computed
  from a parent or token), as the tab strip already does.
- Grid geometry needs a common absolute origin. Find
  column x positions must agree between the header row
  (anchored at x + 12) and the scroll-child rows (bare x);
  chaining rows to each other would drift whenever a row
  is hidden or conditional (mage-only rows in Settings,
  unlearned markers in My Portals). That is why Settings
  already uses a `y` accumulator and rows use
  `base - (index - 1) * pitch` formulas.

### 14.1 The two-tier anchor rule

1. **Origin anchors (absolute, tokenized).** A frame's
   first anchor is `TOPLEFT` on its container (content
   frame, scroll child, or row holder) and may use only
   named tokens: `*_TOP` for the first row, `*_COL_X` /
   `*_X` for columns, `*_WIDTH` / derived widths for
   sizes, `*_PITCH` / `*_HEIGHT` for rows. Raw numeric
   literals in origin anchors are banned except `0` and
   the shared `CONTENT_MARGIN = 12` (and `14` where the
   shell already uses it). The magic y bases in the code
   today (`-445`, `-553`, `-581` in PortalsTab) become
   named constants in Phase 1.
2. **Sibling anchors (relative).** Every control after
   the first in a line anchors `LEFT` to the previous
   control's `RIGHT` edge with `y = 0` (midpoint
   centering, already the AGENTS rule). No second
   vertical anchor, no hand-computed font offset. Gaps
   come from a small named set, codifying the values
   already in use: `GAP_LABEL = 4`, `GAP_CHAIN = 6`,
   `GAP_ACCEPT = 12`, `GAP_ICON = 10`, `GAP_CONTROL = 12`.
   Do not force a single 4px grid: the existing 4/6/8/10/12
   values are load-bearing for text fit and are kept.
3. **Sizes derive, never duplicate.** `ROW_WIDTH =
   LIST_WIDTH`, tab width from the even-share formula,
   card width from `(contentWidth - gutters) / columns`,
   row height from `pitch - 4`. A width that is a copy
   of another width is a lint warning, not a style.
4. **Factories keep forcing `(x, y)` today** (`CreateLabel`,
   `CreateButton`, `AddHeader`); Phase 1 adds chained
   variants (`CreateLabelRightOf(control, gap, ...)` /
   `CreateButtonRightOf(...)`) so call sites stop
   hand-writing the `ClearAllPoints` + `SetPoint` pair
   after a provisional placement.

### 14.2 Persistence: rules, lint, tests

The AGENTS UI layout rules (6px header gap, icon/text
vertical centering, `LEFT`-to-`RIGHT` only, gold color,
hover pattern) already persist the prose version. This
section formalizes them; Phase 1 copies the two-tier rule
into AGENTS.md verbatim. Enforcement, in three layers:

- **Lint in `tools/check.lua`** (text scan, as today).
  New `layout` check: fail on a `LEFT` chain with
  `y ~= 0`; fail on a frame receiving both a `LEFT` and a
  `TOP`/`TOPLEFT` anchor without `ClearAllPoints` between
  them; fail on an inline gold triple `(1, 0.82, 0)`
  outside `Core/Constants.lua`; warn (ratchet to fail
  once clean) on origin `SetPoint` calls with raw numeric
  x/y literals, and on `CreateLabel`/`CreateButton`
  calls with raw numeric coordinates. The warn-first
  ratchet matters: the existing code has dozens of
  literals, and a fail-first lint would block unrelated
  work.
- **Harness geometry tests** (no harness change needed:
  `tests/harness_world.lua:26-34` already records
  `points` and `width`/`height`). Extend the
  `golden_geometry_test.lua` pattern from literals to
  *relationships*: divider is 16px below the header top
  and the first row is `HeaderGap` below the divider, on
  every tab; consecutive rows differ by exactly the pitch
  token; every sibling label's first point is `LEFT` to
  its control's `RIGHT` with `y == 0`; list widths equal
  content width minus `2 * CONTENT_MARGIN`; card counts
  and widths derive from the Layout tokens. Tests that
  pin absolute literals (e.g. `ui_find_request_test.lua`)
  stay as regression pins, but new coverage asserts
  relationships so a layout change that preserves them
  passes.
- **Row builders as the persistence layer.** The manual
  constructions already live in `CreateMageRow`,
  `CreateFavoriteRow`, and the Portals row loops, built
  once with pitch formulas. That pattern is the rule:
  new rows join an existing builder or add one; no
  hand-placed one-off rows in tab code.

### 14.3 What this means for MUB-134

The Layout axis (section 6) is a change of tokens and
origins only: Sidebar moves `ContentLeft` and list
widths, Cards replaces row pitch with a card grid, Split
re-parents the request panel. Under the two-tier rule,
each layout is a different token table plus different
origin anchors, with sibling chains untouched. That is
the concrete reason the layout changes are achievable
without rewriting every tab.

### 14.4 No overlap, no cutoff (built, not just planned)

Implemented as test infrastructure (not MUB-134 UI code):
`tests/harness_rect.lua` resolves each frame's first anchor
through the recorded point chain into an absolute rect
(`T.rect`, `T.overlaps`, `T.within`), because the harness
records points and sizes but never resolves them and
`CreateFrame` does not record parents. `tests/ui_bounds_test.lua`
asserts the current invariants: tab strip and content frames
inside the window, Find filter row disjoint and inside the
Find content, request box and controls inside the content,
My Portals offer controls inside their holders, Settings
switch rows disjoint. The AGENTS UI layout rules carry the
checklist for new controls.

Honest limits, recorded so the tests are not over-trusted:

- Auto-sized labels resolve to zero width (the harness does
  not measure text), so chains through them shift downstream
  rects uniformly. Disjointness and within-container checks
  survive that shift; text fit stays an arithmetic argument
  from pitch constants, as in `ui_find_test.lua` MUB-78.
- Scroll children are excluded: they intentionally overflow
  the viewport. Decorative children (hover fills, selection
  borders, divider strips) are excluded: they overlap their
  host by design. A new control that needs an exception must
  name it in the test, not silently skip it.
- Static lint cannot decide overlap or cutoff (sizes live
  away from the anchor call), so the lint in section 14.2
  enforces anchor discipline only; resolved-geometry tests
  enforce bounds. A future `tools/check.lua` check that
  flags raw-literal origin anchors feeds the same rule from
  the other side.

## Appendix A: sufficiency audit (added after maintainer challenge)

Honest answer first: **the body alone did not suffice** to
replicate the drafts in game. The mockups are wireframes
drawn by a generator script in `/tmp`, they carried no
exact numbers, and the ASCII art is schematic. This
appendix closes the gaps it can close, and states what
still needs a human eye in game. An implementer must use
Appendix A plus the committed generator
(`docs/specs/drafts/gen-mockups-v4.sh`), not the PNGs
alone.

Conventions: all offsets are `TOPLEFT` on the tab content
frame unless marked "window". Content frame origin in
Default/Standard is window `(14, -64)`; in Modern it is
`(16, -100)` (window absolute y = 100 + tab offset).
Fonts are only `GameFontNormal`, `GameFontHighlight`,
`GameFontDisable`. Header gap to first data row: 6px
everywhere (`Layout.HeaderGap`).

### A.1 Default baseline (grounded, current code)

Shell (`Core/Layout.lua:15-19`, `UI/MainFrame.lua:349-420`):
frame 1280x720, template `BasicFrameTemplateWithInset`,
tab 150x30 gap 6 at `TabTop -28`, content 1252x656 at
`(14, -64)`. Tab strip spreads full-width after all tabs
are built; selected bar is 2px gold.

Find (`Core/Layout.lua:24-36`, `UI/FindTab.lua:32-102`):
list width 1228, viewport 340, row pitch/height 30/26,
section header pitch 28. Columns (scroll-child x, header
at x+12): Name 0/232, Zone 240/200, Portals 448 (icon
20, cell pitch 62, max 5 cells), Note 766/322, Rating
1088 (icon 16), Favorite 1180. Status row y -6, search
200x24 at y -36, filter row y -36/-42 (Price dropdown
110, here-only, favorites-first, Rating dropdown 90),
headers y -66, divider y -82, scroll y -89, request box
y -454 h 180 inset 12, portal rows top -498 pitch 28,
Muber Eats column x 346.

My Portals (`UI/PortalsTab.lua:31-35, 95-158, 253-359,
478-513`): state label y -6, Start/Stop 130x24 at y -26,
Rune count top-right -12/-7. Requests band: separator
y -56, title y -62, rows top -84 pitch 28, holder
1228x22, Accept 72x22 chained 12px right of label,
Decline 84x22 chained 8px right of Accept. Offer headers
y -422, divider y -438, rows top -445 pitch 36 height 32
(width 1228, x 12): icon 24 at holder x 2, name x 36,
offer check x 232, price edit 40 wide x 266. Default
price row y -553 (coin 24 at x 14, edit x 142, free check
x 244). Muber Eats headers x 634/716/762 y -422, rows
top -445 pitch 34 (food y -445, water y -479), check
x 716, price edit x 762. Column divider x 620 y -445
h 104. Driver note edit x 132 y -581.

Favorites (`UI/FavoritesTab.lua:32-79`): list width 1228,
viewport 573, row pitch/height 46/42. Columns: Name
x 12 w 236 (dot 19, name x 25 w 232, line1 y -3, line2
y -21), Rating/Status x 263 (star 12, text w 90),
Note x 380 w 360, Remove x 758. Filter row at y -12.

Statistics (`UI/StatsTab.lua:33-36, 62-70`): columns
x 34 and 662, coin x 12 and 640, label width 566, line
pitch 22, 12 labels per column, headers y -14, divider
16px below header top. Ride history below (y -300 band).

Settings (`UI/SettingsTab.lua:33, 46-47`): width 1228,
check 24px, row pitch 28, sections Network / Behavior /
Appearance / Diagnostics.

### A.2 Modern / Standard deltas (new tokens)

Shell (window coordinates): header bar 0-52
(`SurfaceBar`, 1px `Border` bottom), title left, status
pill 160x28 at x 1052-1212, y 12-40 (raised box with
1px border, read-only mirror of the Find status
string), flat `x` close button 28x28 at x 1224-1252,
y 12-40. Tab row y 56-90 (34px), equal-share boxes
across the 1248px content width with 6px gaps (the
same even-share pass as Default, generalizing to four
tabs for non-mages), active underline 2px `Accent` at
y 90-92. Content frame `(16, -100)`, width 1248. No
`TintWindow`, no rune layer.

Find (window-absolute y, content top at 100; tab
offset = window y - 100): three bands. Status row at
y 106 (tab -6): "MuberNet Status:" label, value, and
Connect/Disconnect 110x24 chained right of the value,
exactly as Default. Row 1 at y 142, h 40: search
494x40, destination chips 40x40 chained 46px apart
from x 612, Scan right (right edge at the content
right margin). Row 2 at y 188, h 24: Price label plus
110px dropdown, here-only check plus label,
favorites-first check plus label, Rating label plus
90px dropdown, chained from the left margin with the
usual gaps (12 before a control, 4 after a check).
Headers at y 224 (tab -124, uppercase `Accent`),
divider at y 232, rows pitch/height 36/32 starting at
y 238 in a scroll viewport 238-480 (six full rows, the
seventh peeking). Request card window y 492 h 208,
inner padding 12, portal checks left, Muber Eats
checks right, primary Request Portal button
bottom-left. The status row is what pushes the stack
down; it is required by section 6.8 parity and is not
optional in Modern.

Favorites (tab-relative, window = 100 + |y|): filter
row reuses the Default chain (search, Online only,
Offering only, Rating) on one 40px band at tab -6:
search edit 284x40, checks 24x24 and the 120px rating
dropdown vertically centered on the band. Headers at
tab -54, divider at tab -70, scroll frame at tab -77
with viewport 531. Rows pitch/height 48/44, raised
fill, 1px `Border` hairline between rows; Remove is a
flat secondary button.

My Portals (tab-relative): state label tab -6,
Start/Stop 130x24 tab -26, Rune count tab -12/-7
(as Default). Requests card at tab -48, height 28*n
for n request rows (minimum 1), title tab -62, rows
top tab -84 pitch 28. Offer cards at tab -434:
Portals card x 12, width 784, height 118 (headers
-422, divider -438, rows -445 pitch 36); Muber Eats
card x 800, width 448, height 100 (headers -422, rows
-445/-479, default price -507). Default price row
tab -560 and driver note tab -588 (shifted 7px below
their Default offsets to clear the card borders).

Statistics (tab-relative): two raised cards at tab -12,
height 356, width 604 each at x 12 and x 632 (16px
gap, 12px margins), header tab -24, label/value rows
pitch 28 starting tab -48, values right-aligned.
Ride-history card at tab -380, height 192, full
content width.

Settings (tab-relative): four raised cards stacked,
each card top 12px above its section header and 12px
below its last row; Appearance card highlighted with
an `Accent` border; three dropdowns 200 wide. Mage
case: Network card -12 h 96, Behavior card -120 h
168, Appearance card -300 h 112, Diagnostics card
-424 h 192. Non-mage case: Behavior h 112, Appearance
-244, Diagnostics -368 (same heights otherwise).

### A.3 Layout deltas

Sidebar: rail 190 wide (window x 0-190), vertical 1px
`Border` at x 190, title top, tab rows 166x48 stacked
from y 60 with the icon above the label inside each
row, status line 28 tall at window y 672-700 pinned
at the rail bottom. Content frame `(210, -100)` in
Modern, `(210, -64)` in Default, width 1056 (14px
right margin preserved). Find list width 1032 (1228 -
196, the content shift), note column width compresses
to 218; every other tab shifts x by +196 relative to
its Standard origin, keeping its Standard pitch for
the active appearance (Modern 36/32, viewport 242;
Default 30/26, viewport 340).

Cards: Find and Favorites grids in a scroll frame,
2 columns, card 388x144, pitch 404x160 (16px
gutters), child height `ceil(count / 2) * 160`, card
*i* at column `(i - 1) % 2`, row `floor((i - 1) / 2)`.
Find card internals: icon tile 32x32 at (12, -12),
name x 56 y -12, zone y -36, note y -58, portal chips
20x20 at `x = 12 + i * 28`, y -96 with price chained
2px right of the icon, rating star plus number at
x 300, y -96, favorite toggle 20x20 at x 344, y -96.
Favorites card internals: presence dot `RIGHT` of the
name, name (12, -12), zone (12, -36), rating and
offering status y -58, editable note box 332x24 at
(12, -86), Whisper 120x28 at (12, -122), Remove
120x28 at (256, -122). Modern Find grid viewport y
218-480, Default Find 162-700, Favorites 162-700.
The Find request card stays fixed below the scroll
frame at window y 492, h 208. My Portals: request
card rows from tab -84, offer card rows 12px below
the last request card row, height 48 at pitch 52
(see section 6.5). Statistics and Settings:
unchanged.

Split: Find and Favorites only. Status row y 106 over
the left column, search row y 142 h 40 over the left
column; full-width second filter row at y 188, h 24.
Panes y 222-700. Left master list 444 wide, rows
pitch 56 height 48, two lines (name; zone plus best
price or rating). Right detail pane x +460, width
772, full pane height. Find detail (pane-relative):
name y -12, zone and note y -36, rating y -58 as
star icon plus number, hairline y -82, portal checks
x 12 y -110 pitch 28, Muber Eats checks x 460 y
-110/-138, Request Portal 188x40 at x 12, y -438,
driven by `UI.selectedMage`. Favorites detail is
new: `UI.favSelected` (display-name key, runtime
only) defaults to the first visible favorite when
unset or stale; the pane rebuilds from
`Services.FavoriteState` (pane-relative: name y -12,
zone and offering status y -36, rating y -58, note
box 480x24 at (12, -86), Whisper 120x28 at
(12, -122), Remove 120x28 at (256, -122)) and shows
the no-favorites hint when the list is empty. No
control is lost, only re-parented.

### A.4 Legacy token tables (verbatim from `Core/Theme.lua`)

Dark (renamed from "Classic"), Midnight, Warm Tavern,
High Contrast are byte-identical to today; only the Dark
name changes. Gold is `Constants.GoldColor {1, 0.82, 0}`
for all. Hex tokens (Mage, Positive, Negative, Warning,
Dim) and RGBA tables (Hairline, PanelFill, PanelBorder,
RowFill, Hover, Rune) plus RGB tints (WindowTint,
InsetTint, BorderTint):

| Palette | Mage | Positive | Negative | Warning | Dim | Hairline | PanelFill | RowFill | Hover | Rune | WindowTint | InsetTint | BorderTint |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| Dark | 3FC7EB | 78c778 | cc7777 | ffcc66 | 888888 | 1,1,1,0.25 | 0,0,0,0.55 | 0,0,0,0.45 | 1,1,1,0.12 | 0.7,0.75,0.85,0.30 | 0.55,0.55,0.55 | 0.5,0.5,0.5 | 0.7,0.7,0.7 |
| Midnight | 7fb8ff | 7fd4a0 | d98a8a | ffd98a | 9aa3b8 | 0.6,0.7,1,0.35 | 0.08,0.10,0.20,0.45 | 0.08,0.10,0.20,0.35 | 0.6,0.7,1,0.12 | 0.6,0.7,1,0.30 | 0.55,0.65,1 | 0.45,0.55,0.95 | 0.7,0.8,1 |
| Warm Tavern | ffb27a | 9ed88a | e08a6a | ffcf7a | b8a88c | 1,0.85,0.6,0.30 | 0.25,0.18,0.10,0.45 | 0.25,0.18,0.10,0.35 | 1,0.85,0.6,0.12 | 1,0.85,0.6,0.30 | 1,0.78,0.5 | 1,0.82,0.55 | 1,0.85,0.6 |
| High Contrast | 6fd8ff | 8fe08f | e08f8f | ffe08a | b8b8b8 | 1,1,1,0.45 | 0,0,0,0.55 | 0,0,0,0.35 | 1,1,1,0.20 | 1,1,1,0.30 | 0.6,0.6,0.6 | 0.55,0.55,0.55 | 1,1,1 |

PanelBorder is Hairline with alpha 0.25 (0.35 for High
Contrast) for every palette. Light is proposed, not yet
measured: Mage `2f6fde`, Positive `2e7d4f`, Negative
`b34040`, Warning `b8860b`, Dim `6b7280`, Hairline
`0.1,0.1,0.1,0.25`, PanelFill `1,1,1,0.6`, PanelBorder
`0.1,0.1,0.1,0.25`, RowFill `1,1,1,0.55`, Hover
`0.18,0.43,0.87,0.12`, Rune `0.18,0.43,0.87,0.30`,
WindowTint `1,1,1`, InsetTint `1,1,1`,
BorderTint `0.85,0.85,0.85`. The Modern surface tokens are
in section 7. The generator script holds the same
values as hex (`set_midnight`, `set_warm`, `set_light`,
`set_dark_classic`, `set_midnight_classic`).

### A.5 What still needs a human eye

The spec plus generator plus this appendix pins the
numbers, but not the taste: whether flat `SetColorTexture`
buttons read well next to Blizzard templates, whether
Light contrast holds at default UI scale, whether Cards
and Split feel pleasant with real data, and whether the
Modern skin actually reads "modern" on a real screen.
Those are in-game proof (section 11), not spec claims.
