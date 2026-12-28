# MUB-146: Scrollbars first; Classic mainframe background held back

Kind: design. Status: open (analysis only; no implementation yet).
Related: MUB-147 (search inputs), MUB-148 (rating star). Same
modernization theme, separate implementations.

Scope order, per maintainer direction: scrollbars first. The frame
texture / background work is held back until the scrollbars are
proven in game, and the Auction House frame and textures are
scrapped for the mainframe entirely (section 4 records why they
were evaluated and rejected).

## Management summary

| Question | Finding | Recommendation | Effort / risk |
| --- | --- | --- | --- |
| What ships first? | The ticket originally bundled a frame skin and a ScrollBox migration; the ScrollBox half touches all three lists and needs a new harness emulation, while the frame skin is build-time texture work. | Scrollbars first, alone. Frame texture held back until the scrollbars are proven in game. | High for the ScrollBox half (see below); frame skin deferred. |
| Are the scrollbars the old Era ones? | Partly wrong premise. All three lists use `UIPanelScrollFrameTemplate`, whose bar is the 16px `UIPanelScrollBarTemplate` (`UI-ScrollBar-Knob`, arrow buttons at +/-16px). The file header calls the whole file deprecated and points at ScrollBox. `EraScrollBarTemplate` exists but is only a `MinimalScrollBar` alias. | Migrate the three lists to `WowScrollBox` + `MinimalScrollBar` (decided: Minimal everywhere, single-frame box, not the data-provider list). | High: the offline harness emulates `UIPanelScrollFrameTemplate` specifically; ScrollBox needs a new emulation and every scroll test re-grounding. |
| Does the migration apply to Modern too? | Yes. Find, Favorites, and Offer Rides lists are shared across appearances; only the shell differs. | Apply the ScrollBox plumbing to both appearances. The deferred frame skin, if revisited, stays Classic-only. | Low beyond the shared migration. |
| Can Baganator's background style be used? | Only its *technique* can. Its BlizzardBlack skin hides the template `Bg` and draws a `FlatPanelBackgroundTemplate` plus a `NineSlice` metal frame; its Dark skin uses Baganator-owned `.tga` art. | Deferred with the frame skin. If revisited, reproduce only the BlizzardBlack technique in Muber with Blizzard atlases; never copy Baganator art or depend on Baganator. | Deferred: medium when resumed. |
| Can the Auction House background be used? | No, not as a window skin. AH panels are fixed-size `auctionhouse-background-*` atlases (595x414 etc.) on a `PortraitFrameTemplate` shell, with a Classic fallback that is itself marble or a text background. | Scrapped. No AH frame or textures for the mainframe, now or as a fallback. Borrow only its search box (MUB-147) and rating star (MUB-148). | None. |
| Is the marble really dated on Forever, and does Forever ship a modernized classic frame? | Yes, and no. Forever ships `BasicFrameTemplateWithInset` verbatim from the Mainline XML: rock `Bg`, marble `InsetBg` (`Interface\FrameGeneral\UI-Background-Marble`), metal borders, no NineSlice variant. | Deferred with the frame skin; the current Classic shell stays as-is until scrollbars are proven. | Deferred. |

Next steps, in order: (1) implement the ScrollBox migration behind
a harness emulation, both gates, one commit; (2) in-game proof per
`docs/VERIFICATION.md` (new section), Classic and Modern; (3) frame
texture / background held back, to revisit only after step 2, with
the Baganator technique only and no AH art.

## 1. Requirement

The scrollbars look like the old classic ones. Migrate the three
lists (Find, Favorites, Offer Rides requests) to Forever's modern
ScrollBox scrollbars. The Classic appearance's marble inset and rock
background are also dated, but the frame texture work is held back
until the scrollbars are proven in game. The Auction House frame and
textures are scrapped for the mainframe. Decide before implementing;
this spec is the decision record. The frame-skin analysis in
sections 3 and 6a is kept only so the deferred half can resume
without re-grounding.

## 2. Grounded current behavior

### Window shell

- `UI/MainFrame.lua:313-340` (`UI:Show`): Modern builds a plain frame
  with a `Surface` fill texture and a 52px `SurfaceBar` header bar.
  Classic builds `CreateFrame("Frame", ..., "BasicFrameTemplateWithInset")`
  and calls `TintWindow(frame)` (`UI/MainFrame.lua:273-293`), which
  only multiplies the template's shipped textures via
  `SetVertexColor` on `Bg`, `TitleBg`, `TopTileStreaks`, `InsetBg`,
  and the border pieces.
- The template, verified in the Forever index
  (`Blizzard_UIPanelTemplates/Mainline/UIPanelTemplates.xml:514-663`):
  `BaseBasicFrameTemplate` draws metal corners/borders; `BasicFrameTemplate`
  adds `Bg` = `Interface\FrameGeneral\UI-Background-Rock` and a title
  tile; `BasicFrameTemplateWithInset` adds `InsetBg` =
  `Interface\FrameGeneral\UI-Background-Marble`, tiled. No NineSlice,
  no flat variant of this template exists in the index.
- Appearance is a build-time axis (`Core/Appearance.lua`: Classic /
  Modern, default Classic, saved in `MuberDB.settings.appearance`);
  switching rebuilds the window via `UI:Rebuild()`
  (`UI/SettingsTab.lua:349-362`). Themes (`Core/Theme.lua`) tint
  Classic through `WindowTint` / `InsetTint` / `BorderTint`, so any
  skin change must keep a tint story per theme or deliberately drop it.

### Scrollbars

- Three call sites, all `UIPanelScrollFrameTemplate` plus
  `EnableMouseWheel(true)`: Find driver list
  (`UI/FindTab.lua:330-338`), Favorites list
  (`UI/FavoritesTab.lua:323-331`), Offer Rides request band
  (`UI/PortalsTab.lua:493-501`).
- The template (`Blizzard_SharedXML/SecureScrollTemplates.xml:44-53`)
  attaches a `UIPanelScrollBarTemplate` slider (16px wide,
  `Interface\Buttons\UI-ScrollBar-Knob` thumb, up/down buttons
  anchored +/-16px, `UI/ScrollBar` art). The file header (lines 3-6)
  states all templates in the file are deprecated and directs users
  to ScrollBox, or to `ScrollFrameTemplate` when ScrollBox is not
  suitable.
- The harness emulates exactly this chain (`tests/harness_scroll.lua`):
  template scripts, `ScrollBar` slider, `OnScrollRangeChanged` clamping
  on child resize, wheel step = bar height / 2. The template stub is
  a bare `{ Name = ... }` in `tests/harness_client.lua:121`. Tests
  pin behavior through `GetVerticalScroll` / `GetVerticalScrollRange`
  (e.g. `tests/ui_favorites_test.lua:88-123`,
  `tests/ui_portals_scroll_test.lua`), not through the bar's art.

## 3. What Baganator actually does (read-only reference)

Installed at the Forever client's `Interface/AddOns/Baganator`
(version 878, `## Interface: ..., 16001, ...`, so it explicitly
supports Forever). Never a runtime dependency (AGENTS.md
independence rule); only its shipped patterns were read.

- `Skins/BlizzardBlack.lua`: hides `frame.Bg`, creates a new child
  `Frame` with `FlatPanelBackgroundTemplate`, then calls
  `NineSliceUtil.ApplyLayout(frame.NineSlice, layout, ...)` with a
  layout of `UI-Frame-Metal-*` corner/edge atlases. On Forever it
  also nudges the NineSlice bottom anchor. This is the modernized
  classic look: metal frame, flat panel, no marble/rock.
  `FlatPanelBackgroundTemplate`
  (`SharedUIPanelTemplates.xml:404-435`) is a `PANEL_BACKGROUND_COLOR`
  nine-slice with only bottom corners and edges drawn; the metal
  NineSlice supplies the border.
- `Skins/Blizzard.lua`: keeps the classic template but only adjusts
  alpha and optionally hides border pieces. That is the closest
  existing analog to Muber's `TintWindow`, and it confirms the
  marble/rock is what stays unless the textures are replaced.
- `Skins/Dark.lua`: strips every template texture and applies a
  `BackdropTemplateMixin` backdrop from Baganator-owned art
  (`Assets/Skins/dark-backgroundfile`, `dark-edgefile`, `tileSize`
  32, `edgeSize` 6-9). The technique is generic; the art is not
  reusable (addon-owned, GPL terms aside, it is Baganator's identity).
- Scrollbars: `ItemViewCommon/Utilities.lua` `AddScrollBar` builds
  `WowScrollBox` + `MinimalScrollBar`, parents the existing container
  into a `scrollable` child frame, and wires
  `ScrollUtil.InitScrollBoxWithScrollBar(...)` plus
  `ScrollUtil.AddManagedScrollBarVisibilityBehavior`. The
  CustomiseDialog uses `WowScrollBoxList` + `MinimalScrollBar` or
  `WowTrimScrollBar` the same way. Baganator never uses
  `UIPanelScrollFrameTemplate` in its Forever build.

## 4. What the Auction House actually ships (evaluated, scrapped)

The AH frame and its textures are not candidates for the mainframe.
This section records why, so the rejection is not re-litigated; no
design below uses them.

- The AH main frame is `AuctionHouseFrame`
  (`Shared/Blizzard_AuctionHouseFrame.xml:4`): a `PortraitFrameTemplate`
  (800x538), not a window template an addon can inherit for a
  1280x720 tabbed shell. `PortraitFrameTemplate` carries a player
  portrait and its own header; Muber's title, status pill, and tab
  strip do not fit it.
- AH panels use `AuctionHouseBackgroundTemplate`
  (`Shared/Blizzard_AuctionHouseSharedTemplates.xml:3-32`): one
  `Background` texture set from a `backgroundAtlas` KeyValue plus a
  `NineSlice` (`NineSlicePanelTemplate`). The atlases are fixed-size
  art for the AH's own panels, e.g. `auctionhouse-background-index`
  (595x414), `auctionhouse-background-auctions` (595x315),
  `auctionhouse-background-categories` (138x434)
  (`interface/auctionframe/auctionhousebackgrounds.blp`).
- On Classic builds each panel also carries `backgroundTextureClassic`
  (marble for the index/WoW Token lists, `UI-TextBackground-BackdropBackground`
  elsewhere) and explicit `textureWidthClassic`/`textureHeightClassic`.
  In other words, Forever's AH Classic skin *is* marble under the
  hood; its modern look comes from the fixed art, which cannot
  stretch to a tabbed window of Muber's geometry without cropping.
- The `AuctionHouseBackgroundMixin:OnLoad` (`Shared/Blizzard_AuctionHouseSharedTemplates.lua:25-34`)
  shows the only transferable idea: atlas background + NineSlice
  overlay, applied via KeyValues. The NineSlice part is already
  available generically; the atlas part is not.

## 5. Forever's modern scrollbars

Three shipped families, all under `Blizzard_SharedXML/Shared/Scroll/`:

| Family | Template | Bar | Fit for Muber |
| --- | --- | --- | --- |
| Thin, modern | `MinimalScrollBar` (EventFrame, 8px) | `minimal-scrollbar-*` atlases, 11px steppers, hit insets | Baganator's choice; auto-hide via `AddManagedScrollBarVisibilityBehavior`. Narrowest, most modern. |
| Trim, modern | `WowTrimScrollBar` (25px) | `UI-ScrollBar-*` atlases, 16px steppers, 23px min thumb | The retail-modern trim bar; wider than Minimal, keeps arrow buttons. |
| Trim, classic-look | `WowClassicScrollBar` (25px) | `UI-ClassicScrollBar-*` atlases, fixed 24px thumb, `canInterpolateScroll=false` | The closest "classic" member of the modern family; what `DummyAuctionHouseScrollBarTemplate` (Classic AH) inherits. |
| Legacy | `UIPanelScrollFrameTemplate` | `UI-ScrollBar-Knob`, 16px | Current Muber. Deprecated file header. |
| Alias | `EraScrollBarTemplate` (`Mainline/ScrollDefine.xml:3`) | inherits `MinimalScrollBar` | Not a distinct look; the name alone should not be used as evidence of an "Era" scrollbar. |

ScrollBox plumbing (grounded in `Shared/Scroll/ScrollUtil.lua` and
`ScrollBoxLinearView.lua`): `WowScrollBox` is the single-frame scroll
box (`CreateScrollBoxLinearView()`); `WowScrollBoxList` is the
data-provider list variant. `ScrollTemplates.xml:3-12` says it
plainly: the list is "Intended for scroll boxes using a data
provider", the plain box for "static scroll boxes such as a scroll
box with a single frame". `MinimalScrollBar` is a
`VerticalScrollBarTemplate` EventFrame independent of the box kind:
`ScrollUtil.InitScrollBoxWithScrollBar` and
`ScrollUtil.InitScrollBoxListWithScrollBar` both delegate to the
same internal initializer (`ScrollUtil.lua:137-148`), and Baganator
uses the same bar with both boxes (its `AddScrollBar` uses
`WowScrollBox`, its CustomiseDialog uses `WowScrollBoxList`). The
pairing is therefore decided by the row model, not by the bar:
Muber's imperative row pools take `WowScrollBox`. These are client
globals defined in SharedXML Lua, not in the API index, so each call
needs a type guard (AGENTS.md rule 5) and a harness emulation.

Cost of migrating: the lists are currently created on demand in
`RefreshFind` / `RefreshFavorites` / `RefreshPortals` against a
manually sized scroll child, with `GetVerticalScrollRange()` clamping
after each refresh. ScrollBox replaces manual child sizing with
`FullUpdate` / data-provider refresh and a percentage-based scroll
model; `ScrollUtil.AddManagedScrollBarVisibilityBehavior` hides the
bar when content fits. Every scroll test that walks the wheel to the
range end must be re-expressed against the new model, and
`tests/harness_scroll.lua` must emulate `WowScrollBox` +
`MinimalScrollBar` faithfully enough that a bad migration fails
offline (AGENTS.md rule 19). This is the expensive half of this
ticket. The frame skin is deferred, not part of this first change.

## 6. Design

### 6a. Scrollbars (current work)

- Migrate all three lists from `UIPanelScrollFrameTemplate` to
  `WowScrollBox` + a scrollbar created as an `EventFrame`.
- Variant decided: `MinimalScrollBar` everywhere, paired with
  `WowScrollBox` (not `WowScrollBoxList`). The bar is independent
  of the box kind (see section 5), so the pairing follows the row
  model: Muber builds row pools imperatively on refresh, with no
  data provider, which is exactly what the plain box is for. The
  8px bar auto-hides when the list fits and costs no list width to
  a 25px track. No `WowClassicScrollBar` variant: one bar, one
  harness emulation path, both appearances.
- Keep `ScrollUtil.AddManagedScrollBarVisibilityBehavior`; keep the
  existing refresh-time clamping semantics by re-running
  `FullUpdate(ScrollBoxConstants.UpdateImmediately)` after each
  refresh instead of resizing a scroll child by hand.
- Do not use `WowScrollBoxList` with data providers: the row pools
  are created on demand and refreshed imperatively; the single-frame
  `WowScrollBox` + `scrollable` child matches Baganator's
  `AddScrollBar` and keeps row creation where it is today.

### 6b. Classic frame skin (deferred, not current work)

Held back until the scrollbars are proven in game. If revisited,
the only candidate is the Baganator BlizzardBlack technique
(section 3): keep `BasicFrameTemplateWithInset` as the Classic base
for its close button, title band, and drag geometry; hide
`frame.Bg` and `frame.InsetBg`, draw a flat theme-tinted fill over
the inset, and overlay a `NineSlicePanelTemplate` laid out with the
`UI-Frame-Metal-*` atlases via a guarded `NineSliceUtil.ApplyLayout`,
falling back to today's tinted template if unavailable. No AH
frame or textures. Geometry, tab strip, and content frames stay
unchanged; Modern stays untouched. The tests below are deferred
with it.

## 7. Test plan

Scrollbars (Tier 2, current work):

- Harness emulation for `WowScrollBox` + `MinimalScrollBar`
  (new `tests/harness_scrollbox.lua` part): `InitScrollBoxWithScrollBar`,
  `FullUpdate`, percentage scroll, `AddManagedScrollBarVisibilityBehavior`
  show/hide on fit vs overflow, and `ScrollBoxConstants`. A wrong
  emulation here is the main false-green risk; pin the bar's
  visibility and the extent against row counts.
- Rewrite `tests/ui_favorites_test.lua` scroll block,
  `tests/ui_portals_scroll_test.lua`, and the Find scroll assertions
  against the new model: empty list hides the bar, overflow shows
  it, wheel reaches the last row, shrinking the list re-clamps.
- Both gates after the change; one commit. Deferred frame-skin tests:
  harness stub for `NineSlicePanelTemplate` and a recording
  `NineSliceUtil.ApplyLayout` (Classic hides `Bg`/`InsetBg`, Modern
  does not, missing `NineSliceUtil` still builds), theme tints on
  the surviving border pieces, and NineSlice bounds in
  `tests/ui_bounds_test.lua`.

## 8. In-game proof

New `docs/VERIFICATION.md` section: Classic and Modern, each list
(Find, Favorites, Offer Rides) with few and many rows; bar hides
when content fits; wheel, drag, and arrow buttons scroll; window
still drags, closes with ESC, and opens from the minimap button.
The frame texture is not part of this proof pass.

## 9. Risks and open questions

- ScrollBox changes how refresh interacts with scroll position;
  a refresh that resets the scroll to top would be a regression the
  old `GetVerticalScrollRange` clamp prevented. Pin this in a test.
- Wire and saved variables are untouched by the scrollbar change.
  (Deferred frame-skin risk, recorded for when it resumes:
  `NineSliceUtil.ApplyLayout` and `PANEL_BACKGROUND_COLOR` are
  SharedXML globals; the metal layout must render at 1280x720
  without the portrait offset Baganator applies.)
