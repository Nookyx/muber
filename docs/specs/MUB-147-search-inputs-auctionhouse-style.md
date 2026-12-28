# MUB-147: Search inputs in Auction House style

Kind: feature (design decision first). Status: open (analysis only;
no implementation yet). Related: MUB-146 (scrollbars), MUB-148 (rating star).

## Management summary

| Question | Finding | Recommendation | Effort / risk |
| --- | --- | --- | --- |
| Is there a shipped control that already does magnifier + round clear + placeholder? | Yes: `SearchBoxTemplate` (`InputBoxTemplates.xml:209-257`) ships the placeholder (`Instructions`), the magnifier (`common-search-magnifyingglass`), and a hidden 17x17 clear button (`common-search-clearbutton`). The Auction House's `AuctionHouseSearchBoxTemplate` is a thin wrapper over it. Baganator's search widgets use it directly too. | Build both Muber search boxes from `SearchBoxTemplate`, not `InputBoxTemplate`. | Low: no new art, no new template file. |
| Can Muber keep its live-typing behavior on the template? | Partly. The template's `OnTextChanged` drives the clear button and icon tint and calls the instructions handler; Muber's current handlers overwrite `OnTextChanged`, `OnEditFocusLost`, and `OnEnterPressed` outright. | Chain the template handler: capture it before `SetScript`, or re-implement the clear-button/icon logic in the shared factory. Do not leave Muber's handler as a bare replacement. | Low-medium: one shared factory in `Widgets.lua`, two call sites. |
| Should the hover tooltip stay? | The placeholder replaces the *discoverability* job of the tooltip, and the template already shows the instructions text on hover when truncated (`InputBoxInstructions_ShowTooltipIfTruncated`). | Drop `SetControlTooltip` on both search boxes; keep the placeholder text as the sole explanation. | Low. |
| Should the separate "Search" label stay? | With a magnifier and placeholder inside the box, the external label is redundant and costs a filter-row slot. | Decided: keep both `Search` header labels. The placeholder goes inside the box as well, and the filter-row geometry is unchanged. | Low: no geometry change. |
| Placeholder text source? | `SearchBoxTemplate_OnLoad` sets `Instructions` from the edit box's `instructionText` field (default KeyValue `SEARCH`). | Set `instructionText` on the edit box before load, or set `Instructions` text directly after creation; verify which path the harness and client both honor. | Low. |
| What placeholder text? | The current tooltip texts are prose sentences: "Search drivers by name or zone." and "Search favorites by character name." A placeholder should read as a short field description, not a tooltip sentence. | Decided: Find `Name or zone`, Favorites `Character name` (the tooltip texts shortened by dropping the verb and the period). | None: string only. |

Next steps: (1) implement a shared `Widgets.CreateSearchBox`
factory used by both tabs; (2) both gates; (3) in-game proof:
type, clear, focus, placeholder, and filter behavior on Find and
Favorites.

## 1. Requirement

The two search inputs (Find tab, Favorites tab) should look and
behave like the Auction House search: a magnifying-glass icon at the
left, a round "x" clear button that appears once text is entered, and
placeholder text inside the box instead of a hover tooltip. The
filter semantics (live typing, Enter, case-insensitive matching,
runtime-only state) must not change. Placeholder wording is
decided (section 4, item 4): the current tooltip texts shortened
to placeholder style, and the external "Search" labels stay.

## 2. Grounded current behavior

- Find: `UI/FindTab.lua:202-227`. A `Search` header label, then
  `CreateFrame("EditBox", nil, find, "InputBoxTemplate")` 200x24.
  Handlers: `OnEditFocusLost`, `OnTextChanged` (both set
  `UI.findSearchQuery` and call `UI:Refresh()`), `OnEnterPressed`
  (same, plus `ClearFocus()`), then
  `SetControlTooltip(edit, "Search drivers by name or zone.")`.
  Search matches name or zone, case-insensitive (`FindTab.lua:461-481`).
- Favorites: `UI/FavoritesTab.lua:224-251`. Same shape: `Search`
  header, `InputBoxTemplate` 200x24, same three handlers writing
  `UI.favSearchQuery`, tooltip `"Search favorites by character name."`.
  Search matches character name only (`FavoritesTab.lua:353-361`).
- `Widgets.SetControlTooltip` (`UI/Widgets.lua:37-47`) assigns
  `OnEnter`/`OnLeave` outright, so a search box that keeps both the
  template's hover behavior and a tooltip would need the same
  capture-and-chain care the rate stars already use
  (`UI/FindRequestPanel.lua:270-282`).
- The harness stubs only `InputBoxTemplate`
  (`tests/harness_client.lua:123`); there is no `SearchBoxTemplate`
  emulation, and `tests/ui_dropdown_test.lua:82-93` and
  `tests/ui_favorites_test.lua:554-562` pin the current typing /
  Enter / clear-by-empty-text behavior through `RunScript`.

## 3. What the shipped template does

Verified in the Forever index.

`SearchBoxTemplate` (`Blizzard_SharedXML/Shared/InputBox/InputBoxTemplates.xml:209-257`):

- Inherits `InputBoxInstructionsTemplate` -> `InputBoxTemplate` ->
  `InputBoxScriptTemplate` -> `InputBoxVisualTemplate`, so it keeps
  the `common-search-border-*` chrome of the current boxes.
- KeyValue `instructionText` = `SEARCH`; an `Instructions`
  FontString (`GameFontDisableSmall`) sits inside the box.
- `searchIcon` texture: atlas `common-search-magnifyingglass`, 10x10,
  anchored LEFT x=1.
- `clearButton` child Button (mixin `ClearButtonMixin`), 17x17,
  hidden by default, anchored RIGHT x=-3; its `Icon` texture uses
  atlas `common-search-clearbutton`, 10x10, alpha 0.5.
- `TextInsets` left 16, right 20, so text clears both icons.
- Scripts: `OnLoad` = `SearchBoxTemplate_OnLoad` (icon tint 0.6,
  `Instructions` text from `instructionText`); `OnTextChanged` =
  `SearchBoxTemplate_OnTextChanged`; focus handlers brighten the
  icon and show/hide the clear button; `OnEscapePressed` /
  `OnEnterPressed` = `EditBox_ClearFocus`.

Handlers (`Shared/InputBox/InputBoxTemplates.lua:175-235`):

- `SearchBoxTemplate_OnTextChanged`: if unfocused and empty, dim the
  icon and hide the clear button; otherwise brighten and show it;
  then calls `InputBoxInstructions_OnTextChanged(self)`, which hides
  the placeholder when text is present.
- `SearchBoxTemplateClearButton_OnClick` -> `SearchBoxTemplate_ClearText`:
  `SetText("")` + `ClearFocus()`. The `SetText("")` fires
  `OnTextChanged`, so the clear button hides itself and Muber's
  filter refresh runs through the same path as typing an empty
  string. No special-case clear handling is needed.
- `InputBoxInstructions_OnEnter` shows a tooltip only when the
  placeholder is truncated; otherwise the placeholder itself is the
  explanation. That is the shipped replacement for Muber's hover
  tooltip.

The Auction House's `AuctionHouseSearchBoxTemplate`
(`Blizzard_AuctionHouseUI/Shared/Blizzard_AuctionHouseSearchBar.xml:4-9`)
inherits `SearchBoxTemplate` and only adds size 241x22 and an
`OnEnterPressed` mixin method. Nothing in the AH version is needed
here; inheriting the shared template directly is both simpler and
what Baganator does (`ItemViewCommon/Search.xml`,
`ItemViewCommon/CurrencyPanel.lua:64`: `CreateFrame("EditBox", nil,
self, "SearchBoxTemplate")`).

## 4. Design (recommended)

1. One shared factory, `Widgets.CreateSearchBox(parent, width, placeholder, onTextChanged)`:
   creates the `SearchBoxTemplate` edit box, sets
   `instructionText` to the placeholder before the template's
   `OnLoad` reads it (or sets `edit.Instructions` text right after
   creation if the load handler has already run), sets size and
   `SetAutoFocus(false)` / `SetMaxLetters(48)`, and wires
   `OnTextChanged` to call the template handler first, then Muber's
   `onTextChanged`. Prefer capturing the current `OnTextChanged`
   script at factory time over re-implementing icon/clear logic, so
   a client-side template change keeps working. Same for
   `OnEditFocusLost` and `OnEnterPressed`: chain the template's
   `EditBox_ClearFocus` behavior (Muber already clears focus on
   Enter; the template does too, so keep one path).
2. Find and Favorites call the factory with their existing query
   fields and refresh calls. `UI.findSearchQuery` / `UI.favSearchQuery`
   handling, Enter behavior, and the "not saved" property
   (`tests/ui_dropdown_test.lua:93`) are unchanged.
3. Remove `SetControlTooltip` on both boxes; keep both external
   `Search` header labels. The price/rating controls keep chaining
   from the edit box's RIGHT edge as today (`FindTab.lua:232`,
   `FavoritesTab.lua:256`); no filter-row geometry changes. Keep the
   200x24 size unless bounds tests show a conflict.
4. Placeholder strings (decided): Find `Name or zone`, Favorites
   `Character name`. These are the current tooltip texts shortened
   from prose sentences to field descriptions (no verb, no period).
   The factory takes the placeholder as a parameter; tests pin the
   `Instructions` text to these exact strings.
5. Harness: add a `SearchBoxTemplate` stub with `searchIcon`,
   `clearButton`, and `Instructions` children, and emulate
   `SearchBoxTemplate_OnTextChanged` visibility rules
   (`clearButton` shown when focused or non-empty, hidden when
   unfocused and empty). Keep the existing `RunScript("OnTextChanged")`
   tests working by firing the chained handler.

## 5. Test plan

- Factory test: both tabs build a `SearchBoxTemplate` edit box with
  the placeholder, `Instructions` text set, and no hover tooltip
  script installed by `SetControlTooltip`.
- Behavior: typing fires the filter (existing tests, unchanged);
  clearing via `clearButton` `OnClick` empties the query and refreshes
  (new); focus shows the clear button, unfocused-empty hides it
  (new, harness-emulated); Enter clears focus and applies (existing).
- Bounds: with the labels kept, the edit boxes and the following
  controls stay disjoint inside the content frame exactly as today
  (`tests/ui_bounds_test.lua`, `tests/ui_first_row_test.lua`,
  `tests/modern_test.lua` size pins).
- Both gates; one commit. Tier 1 in shape, but the script-chaining
  makes it Tier 2 for test purposes: the failing-first test is the
  clear-button visibility one.

## 6. In-game proof

Find and Favorites: placeholder visible when empty; magnifier
brightens on focus; round x appears with text, hides when empty or
on focus loss with empty text; clicking x clears and refilters;
typing filters live; Enter clears focus. Both appearances.

## 7. Risks

- The template's `OnLoad` reads `instructionText`; if Muber sets it
  after creation, the placeholder may show `SEARCH` until the next
  load. The factory must set it before the client's `OnLoad` fires
  (i.e. immediately after `CreateFrame`, before any other script
  runs) or call the handler explicitly. Verify in game.
- `TextInsets` 16/20 shift the text start versus the current
  `InputBoxTemplate` (no insets); row geometry tests that pin the
  edit box's position do not cover text start, so this is cosmetic
  only.
- If a future client removes `SearchBoxTemplate` (it is shipped
  SharedXML, used by the AH, bags, and spellbook), the fallback is
  to keep `InputBoxTemplate` and re-add a manual icon; the factory
  should guard template presence by checking the created box has
  `clearButton` before relying on it.
