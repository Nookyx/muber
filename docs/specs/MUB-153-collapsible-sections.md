# MUB-153: Collapsible section headers on Find and Offer Rides

Status: implemented in the local 0.23.0-beta.1 seed build, awaiting
in-game confirmation. The implementation follows the Design below
verbatim: `Widgets.CreateSectionHeader` in `UI/Widgets.lua`, wired
into `UI/FindTab.lua` and `UI/PortalsRequests.lua`, with harness
emulation of `ListHeaderVisualTemplate` and the header mixins in
`tests/harness_client.lua`.

## Requirement

The section headers in the first two tabs' content sections become
collapsible accordions with the same styling, behavior, and "-"/"+"
collapse as the categories in the game's profession window:

- Find (`UI/FindTab.lua`): "In your zone (N)" and "Elsewhere (N)".
- Offer Rides (`UI/PortalsRequests.lua`): "Accepted (N)" and
  "Pending (N)".

Use the exact Blizzard UI components where possible; do not reinvent
the wheel.

## Grounded current behavior

Both tabs render the same pattern, today as plain text:

- `UI/FindTab.lua` lines 478-508: a pool of at most two `FontString`s
  (`CreateLabel` on `driverScrollChild`, `GameFontNormal`, gold via
  `ThemeMod.Gold()`), anchored `TOPLEFT 0, -yOffset`, text set to
  `In your zone (N)` / `Elsewhere (N)`. Each header consumes one
  `Layout.FindSectionPitch` (28) in the single `yOffset` layout pass
  (lines 494-609); rows are pooled `driverRows` children of the same
  scroll child. Unused pool entries are hidden at lines 615-617; the
  scroll child is sized to `yOffset` at line 622. Headers are not
  clickable. Runtime view state precedent: `UI.findHereOnly` (line
  227), not saved.
- `UI/PortalsRequests.lua` lines 244-282: identical pool of gold
  `GameFontNormal` labels on `requestScrollChild`, consuming one
  `REQUEST_ROW_PITCH` (28, also `UI/PortalsTab.lua` line 35) per
  header, text `Accepted (N)` / `Pending (N)`. Accepted entries come
  first, then Pending (lines 147-165). Unused pool entries hidden at
  lines 321-323; scroll child sized at line 327.
- Tab order: `UI/MainFrame.lua` lines 637-658 build Find, then
  Portals (Offer Rides), then Favorites, Statistics, Settings.
- Existing tests read header `.text` and `.shown` on the pooled
  labels: `tests/ui_find_sort_test.lua` lines 163-165,
  `tests/ui_find_layout_test.lua` lines 39, 52-53,
  `tests/ui_portals_requests_groups_test.lua` lines 30-52,
  `tests/ui_portals_accepted_test.lua` line 53,
  `tests/ui_portals_incoming_test.lua` lines 39-48,
  `tests/ui_portals_scroll_test.lua` lines 28, 59-61. Any header
  replacement must keep those assertions meaningful (counts in the
  header text) and migrate them to the new header shape.

## Grounded Blizzard components (WoW Forever)

The profession category header is a composition, not a single
template:

- `ProfessionsRecipeListCategoryTemplate`
  (`Blizzard_ProfessionsTemplates/Blizzard_ProfessionsRecipeList.xml`,
  line 122) inherits only `ListHeaderVisualTemplate` and adds a
  `RankBar` (profession rank progress; Muber has no equivalent data).
  It is used through a ScrollBox tree view
  (`CreateScrollBoxListTreeListView`) whose element initializers call
  `button:Init(node)` and set `OnClick` to
  `ListHeaderMixin.OnClick(button)` then `node:ToggleCollapsed()` +
  `button:UpdateCollapsedState(node:IsCollapsed())`
  (`Blizzard_ProfessionsRecipeList.lua` lines 22-40). The
  data-provider tree hides children; the header only reports state.
- `ListHeaderVisualTemplate`
  (`Blizzard_SharedXML/ListTemplates.xml`, line 22): a `Button` with
  a 20x20 `CollapseButton` (`CollapseButtonTemplate`, anchored
  `RIGHT x=-6`) and a `ButtonText` (`LEFT x=8`, right edge at the
  collapse button), normal/highlight atlas
  `common-button-list-collapseExpand`, fonts `Game15Font_Shadow`.
  No `<Size>`; `ProfessionsRecipeListCategoryTemplate` sets
  `Size y="25"`.
- `CollapseButtonMixin:UpdateCollapsedState(collapsed)`
  (`ListTemplates.lua`, line 11): icon atlas is
  `common-button-list-plus` when collapsed, `common-button-list-minus`
  when expanded (both atlases exist on Forever, sheet 8033673).
- `ListHeaderCodeTemplate` (`ListTemplates.xml`, line 45) bundles
  `ListHeaderMixin` scripts: `OnLoad`, `OnClick` (forwards to a
  `SetClickHandler` custom handler), `OnEnter`/`OnLeave` (title
  highlight color), `OnMouseDown`/`OnMouseUp` (pressed text offset
  and collapse-button pressed state). `ListHeaderMixin:UpdateCollapsedState`
  forwards to the collapse button. `ListHeaderVisualMixin` provides
  `SetHeaderText`, `SetTitleColor`, `GetTitleRegion`, `GetCollapseButton`.
- `ProfessionsRecipeListCategoryMixin = CreateFromMixins(ListHeaderMixin)`
  (`Blizzard_ProfessionsRecipeList.lua`, line 188): the code mixin is
  attached in Lua, the visual mixin comes from the template. Its
  `OnLoad` sets title color `NORMAL_FONT_COLOR`.
- `ListHeaderThreeSliceTemplate` is a different look (Options_ListExpand
  three-slice bar, 26px, used by TokenHeader); not the profession
  category look.
- `ListHeaderMixin`, `ListHeaderVisualMixin`, and `CollapseButtonMixin`
  are `Blizzard_SharedXML` Lua globals, absent from the API-surface
  index (same situation as `NineSliceUtil`); `CreateFromMixins` is
  indexed. They are shipped Forever UI, so they are used directly
  (see the root-cause note below).

Conclusion: the exact profession header cannot be dropped in whole,
because it carries a RankBar and expects tree-view nodes. Its visual
template plus its code mixin can, and that is the shipped pair the
profession categories themselves compose from.

## Design

1. Header construction: Classic creates the header as
   `CreateFrame("Button", nil, scrollChild, "ListHeaderVisualTemplate")`.
   Modern instead builds a flat plain button (white8x8 asset tinted
   from `SurfaceRaised`, accent hover/pushed, gold `GameFontNormal`
   label, text plus/minus glyph) like `Widgets.CreateButton`, since
   the Blizzard collapseExpand art does not fit the flat theme.
   height 25 (the profession template's height), width the list width,
   and attach `CreateFromMixins(ListHeaderMixin)` in Lua, mirroring
   `ProfessionsRecipeListCategoryMixin` (visual mixin already comes
   from the template). Wire `OnClick` like the profession initializer:
   `ListHeaderMixin.OnClick` for the pressed/hover bookkeeping, then
   toggle local state and call `UpdateCollapsedState`. Set text with
   `SetHeaderText` (keeps the `(N)` count). Set scripts for
   `OnEnter`/`OnLeave`/`OnMouseDown`/`OnMouseUp` from `ListHeaderMixin`,
   as `ListHeaderCodeTemplate` does, since the visual template alone
   has no scripts.
2. Layout integration (no data provider, no tree view): keep the
   single `yOffset` pass in each refresh. When a group is collapsed,
   still show its header (consuming one pitch), but skip its rows:
   do not advance `yOffset` for them and let the existing tail-hide
   loops hide pooled rows. The scroll child sizing and
   `RefreshScrollBox` calls are unchanged. Collapsing therefore only
   shrinks `yOffset` by the group's row pitches.
3. State: runtime-only, keyed by group identity (`"here"`/`"away"`,
   `"accepted"`/`"pending"`), stored on `UI` alongside `findHereOnly`
   (e.g. `UI.findCollapsed = {}`), default expanded. No
   saved-variable or wire change. State survives `UI:Rebuild()` if
   stored on `UI` (headers are recreated from it); resets on relog.
   An empty group hides its header as today; its state is harmless.
4. No fallback: the template and mixins ship with the Forever
   client, so the header is created directly and a missing piece
   errors loudly instead of degrading to the old label. (An earlier
   fallback design was removed after the first install showed it
   hid the template-global bug.)
5. Bounds: the header button spans the list width at `TOPLEFT 0,
   -yOffset` inside the scroll child; its 20x20 collapse button sits
   6px inside the right edge by template anchor, and its height 25
   fits the 28px pitch. No new overlap with the column headers above
   the scroll box (they live outside `driverScrollChild`).

## Decisions

- Title color: theme gold in both hover states via
  `SetTitleColor(false/true, gold)` (maintainer confirmed). The font
  changes from `GameFontNormal` to the template's
  `Game15Font_Shadow` either way.
- Collapse-state persistence: runtime-only (maintainer confirmed),
  stored on `UI` alongside `findHereOnly`, no saved-variable change.
- Header height: 25px button in the existing 28px slot (maintainer
  confirmed). The profession template's control height is 25px; the
  slot pitch stays 28px in both tabs, leaving 3px of breathing room
  below the header and keeping the Offer Rides row rhythm (22px rows
  at a 28px pitch, 6px gaps) and the 13 x 28 viewport untouched.

## Test plan

- Harness: emulate `ListHeaderVisualTemplate` in
  `tests/harness_client.lua` as a Button with a `CollapseButton`
  child and a `ButtonText`, and emulate `ListHeaderMixin` /
  `ListHeaderVisualMixin` / `CollapseButtonMixin` enough to pin:
  `SetHeaderText` writes the ButtonText, `UpdateCollapsedState` sets
  the collapse icon atlas (`plus` when collapsed, `minus` when
  expanded), and the click handler toggles. Keep a `.text` accessor
  on the header (via the ButtonText) so existing count assertions
  survive migration.
- Find: default expanded; click the "In your zone" header collapses
  its rows (scroll child height drops by the group's row pitches,
  header text still counts, icon flips to plus); click again
  re-expands. Same for "Elsewhere". Collapse survives a refresh
  with new listings.
- Offer Rides: same for Accepted and Pending; a collapsed Accepted
  block does not hide the Pending header below it, and vice versa.
- Fallback: with the template/mixins absent from the harness env,
  headers render as the old non-collapsible labels and refresh does
  not error.
- Migrate existing header `.text`/`.shown` assertions to the new
  header shape without weakening them.

## Root cause of the first install (fixed)

The first 0.23.0-beta.1 install showed the old labels unchanged.
`Widgets.CreateSectionHeader` guarded on
`type(ListHeaderVisualTemplate) == "table"`, but a virtual XML
template is a registry entry resolved by `CreateFrame`'s template
argument, not a Lua global (only the three mixins are globals, per
`Blizzard_SharedXML/ListTemplates.lua`). The check therefore always
failed in game and every header took the fallback label. The harness
masked this by faking the global. Fix: guard on the mixins only and
prove template availability with `pcall(CreateFrame, ...)`, falling
back on a rejected template name. That fallback was then removed:
the addon targets only the Forever client, where the template and
mixins are shipped Blizzard_SharedXML, so there is no second client
to fall back for, and the fallback hid the original failure. The
header is now created directly and a missing piece errors loudly.

## Gates

`lua5.1 tools/check.lua` and `lua5.1 tests/run.lua` green after each
row, one Conventional Commits commit per row. No wire or saved
variable change (runtime-only state), so no protocol or schema note
is needed; if persistence is chosen, that changes and needs a
spec revision first. In-game proof: expand/collapse on both tabs
with seed data, hover and pressed states, and the header counts
while collapsed. No dates, ticket ids, or release references in
code comments.
