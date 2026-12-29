# MUB-148: Rating star from the Auction House atlas

Kind: design. Status: open (analysis only; no implementation yet).
Related: MUB-146 (frame/scrollbars), MUB-147 (search inputs).

## Management summary

| Question | Finding | Recommendation | Effort / risk |
| --- | --- | --- | --- |
| What is the star for? | `Media/Star.tga` is used in exactly four places, all ratings or statistics: Find row rating, Favorites row rating, the five-star rate row, and the Statistics reviews row. Favorites never used a star file. | Replace all four with the Blizzard star atlas and delete `Media/Star.tga` outright. Favorites stay the chocolate box, untouched. | Low: one constant rename, one shared helper, four call sites. |
| Where does the Auction House star live? | It is not a file: two atlas cells, `auctionhouse-icon-favorite` and `auctionhouse-icon-favorite-off`, 40x36 native on sheet 3046538 (`interface/auctionframe/auctionhouse.blp`). The AH draws the same cells at 20x18 and 13x12, so the 12/16/20px rating sizes are proven downscales. | Use the atlas pair directly with `SetAtlas`, never `useAtlasSize` (that would resize the icon to 40x36 and break the row geometry). | Low. |
| Does the on/off pair fit ratings? | Yes, and it is better than today's vertex-color dimming. Pixel-verified from the exported sheet: the lit cell is a filled gold star (alpha coverage 0.46, warm gold), the off cell is a grey outline star (coverage 0.29, neutral grey 0.43). The dim state is carried by the art, not by a 0.4 grey wash over gold. | Map rated / hovered to the lit cell, unrated / unhovered to the off cell, and delete every `SetVertexColor` dim call on rating icons. | Low. |
| Is there a better-sized alternative? | `tradeskills-star` / `tradeskills-star-off` (20x19) are native 1:1 for the rate buttons, but the off cell has the same coverage as the on cell (0.51) and reads as a bright grey star, not an unlit one. | Keep the AH pair as primary. Hold `tradeskills-star` as the fallback candidate only if the 12px Favorites star looks mushy in game. | None now; one in-game check decides. |
| Can the whole AH favorite template be reused? | No. `AuctionHouseFavoriteButtonBaseTemplate`'s mixin calls `C_AuctionHouse.IsFavoriteItem` / `SetFavoriteItem` with an item key; Muber ratings are local driver records. | Reuse only the atlas art, on Muber's own textures, wired to the existing refresh and `SendReview` paths. | Low. |
| What happens to `Star.tga` and the package? | `tools/package.lua:277` ships it explicitly, and `tests/package_test.lua` pins its presence. The constant `NS.StarIcon` (`Core/Constants.lua:248`) is the only path to it. | Drop the constant and its alias, remove `Media/Star.tga` from the packager list and delete the file, flip the package tests to assert absence. Wire and saved variables are untouched. | Low. |

Next steps: (1) implement per section 4, one commit; (2) both gates,
including the rewritten rating/star assertions; (3) in-game proof per
section 6, checking the 12px Favorites star first.

## 1. Requirement

Use Blizzard's Auction House star for the ratings (and statistics):
everywhere `Star.tga` is currently used, so that `Star.tga` becomes
obsolete and is removed. The favorite toggle is explicitly out of
scope: favorites stay the chocolate-box icon. Analysis only.

## 2. Grounded current behavior: four consumers, one dim mechanism

`NS.StarIcon` (`Core/Constants.lua:242-248`) is
`Interface\AddOns\Muber\Media\Star.tga`, original Muber-drawn art.
Every consumer draws it with `SetTexture` and then dims it with
`SetVertexColor(0.4, 0.4, 0.4)` when the state should read unlit:

| Consumer | Site | Size | Lit when | Unlit when |
| --- | --- | --- | --- | --- |
| Find row rating | `UI/FindRows.lua:144-148`, repainted `UI/FindTab.lua:600-619` | 16x16 | listing carries a rating | "No rating" |
| Favorites row rating | `UI/FavoritesTab.lua:135-141`, repainted `UI/FavoritesTab.lua:415-433` | 12x12 | state carries a rating | online "No rating" or offline "Unknown" |
| Rate-driver row | `UI/FindRequestPanel.lua:255-264`, painted by `PaintStars` at lines 246-254 | 20x20 x 5 | star index <= hovered | otherwise (initial state, after `OnLeave`) |
| Statistics reviews | `UI/StatsTab.lua:198-205` (both the >0 and the 0 branch) | 16x16 | always (positive indicator; `RefreshStats` resets vertex color to white for every line) | never |

Supporting facts:

- All five UI files that touch the star already hold
  `local WidgetsMod = NS.Mod("UI.Widgets")`, so one shared helper
  there reaches every repaint site without new load-order edges.
- `StatsTab` already has an atlas branch: `RefreshStats` sets
  `icon:SetAtlas(line.atlas)` when a stat line carries `atlas`
  instead of `icon` (`UI/StatsTab.lua:301-306`), used today by the
  accepted checkmark. The reviews row only needs `icon = ...`
  changed to `atlas = ...`.
- The harness records both surfaces (`tests/harness_world.lua:176,
  188-195`: `SetTexture` sets `.texture`, `SetAtlas` sets `.atlas`),
  and `tests/ui_stats_test.lua:129, 144` already asserts on `.atlas`.
  But the fake is asymmetric: `SetAtlas` clears `colorTexture` only,
  and `SetTexture` clears nothing, so a texture swapped to an atlas
  keeps a stale `.texture` in the fake. Rule 19 applies: the fake
  must clear the other surface on both calls, as the client does.
- Tests pin the bundled art and the dim: `tests/ui_find_reviews_test.lua:40,
  249-250`, `tests/ui_favorites_test.lua:315-347`,
  `tests/ui_find_rows_test.lua:165-170`,
  `tests/ui_find_reviews_test.lua:149-181` (hover paint),
  `tests/ui_stats_test.lua:133`, and the package pins at
  `tests/package_test.lua:83-84, 103`. All of these flip to atlas
  assertions in section 5.
- Favorites, for contrast (unchanged by this ticket):
  `NS.FavoriteIcon` is the chocolate-box icon
  (`Core/Constants.lua:181`), drawn in `UI/FindRows.lua:161-171`,
  tinted in `UI/FindTab.lua:622-628`, and reused as the Favorites
  tab icon (`Core/Constants.lua:201`) and the empty-state text
  (`UI/FavoritesTab.lua:333-335`).

## 3. Where the Auction House star lives

Verified in the Forever index and by exporting sheet 3046538.

- Atlas pair on sheet 3046538 (`interface/auctionframe/auctionhouse.blp`):
  `auctionhouse-icon-favorite` (coords 963-1003 x 49-85) and
  `auctionhouse-icon-favorite-off` (963-1003 x 87-123), 40x36 each.
- Template: `AuctionHouseFavoriteButtonBaseTemplate`
  (`Blizzard_AuctionHouseUI/Shared/Blizzard_AuctionHouseSharedTemplates.xml:165-174`)
  is a 20x18 button with the lit cell as `NormalTexture` and the off
  cell as `HighlightTexture`; `UpdateFavoriteState`
  (`Shared/Blizzard_AuctionHouseSharedTemplates.lua:786-790`) swaps
  both from the favorite state. The table-cell variant
  (`AuctionHouseTableCellFavoriteTemplate`) draws the same button at
  13x12. Both are smaller than or equal to Muber's 12/16/20px sizes,
  so downscaling the cells is the shipped behavior, not a guess.
- Pixel verification (sheet exported, cells cropped, alpha/RGB
  sampled): lit cell alpha coverage 0.46, warm gold (R 0.79, G 0.73,
  B 0.36); off cell coverage 0.29, neutral grey (0.43 across RGB).
  The off cell is an outline, not a dimmed fill, which is why the
  pair reads as lit/unlit at a glance instead of needing a vertex
  grey wash.
- The `tradeskills-star` pair (sheet 1319046,
  `interface/tradeskillframe/tradeskills.blp`, 20x19) is the only
  other on/off pair found. Its off cell has identical coverage to
  the on cell (0.51) in bright grey (0.52), so it reads as a grey
  star rather than an unlit one. `bonus-objective-star` and
  `rare-elite-star` (32x32, world-quest sheet) have no off cell at
  all. The AH pair is the only candidate with a true lit/unlit
  read at all four sizes.

## 4. Design (recommended)

1. Constants: replace `NS.StarIcon` with two atlas names,
   `NS.StarAtlasLit = "auctionhouse-icon-favorite"` and
   `NS.StarAtlasUnlit = "auctionhouse-icon-favorite-off"`, with a
   comment citing sheet 3046538. Drop `Constants.StarIcon`
   (`Core/Constants.lua:463`); add the two aliases beside it.
   `NS.FavoriteIcon` is untouched.
2. One helper, `Widgets.SetStar(tex, lit)`, used by the three
   repaint sites (Find, Favorites, rate row):
   - If `type(tex.SetAtlas) == "function"`, `pcall` it with the lit
     or unlit atlas name (no second argument, so the explicit
     `SetSize` at each site stands), then reset vertex color to
     white so no stale dim survives a state change.
   - If `SetAtlas` is missing or errors, skip silently: the icon
     draws nothing rather than erroring, following the
     `MinimapButton` guard precedent (`UI/MinimapButton.lua:101-115`).
     There is no texture fallback, because `Star.tga` is being
     deleted; every other Muber atlas consumer already accepts this
     trade.
3. Per consumer:
   - `FindRows.lua` creation: delete the `SetTexture(StarIcon)`
     call; the icon stays hidden until the first `RefreshFind`.
     `FindTab.lua` repaint: replace the two `SetVertexColor` calls
     with `WidgetsMod.SetStar(row.ratingIcon, rating ~= nil)`.
   - `FavoritesTab.lua` creation: delete the `SetTexture` call.
     Repaint: replace the three `SetVertexColor` calls with
     `WidgetsMod.SetStar(row.ratingIcon, state.rating ~= nil)`.
   - `FindRequestPanel.lua`: delete `SetTexture` and the initial
     dim at creation; paint the off cell at creation. `PaintStars`
     swaps the atlas instead of the vertex color; `STAR_DIM` goes.
     Hover behavior (1..N lit, rest unlit, all unlit on leave) is
     unchanged, only its mechanism.
   - `StatsTab.lua` driver lines: `icon = ConstantsMod.StarIcon`
     becomes `atlas = ConstantsMod.StarAtlasLit` in both reviews
     branches (lit for the 0 case too, matching today's white
     vertex reset). Add the same `type(icon.SetAtlas) == "function"`
     guard to the existing `line.atlas` branch at line 305.
4. Remove the media: delete `Media/Star.tga` from disk and from
   the packager's explicit list (`tools/package.lua:277`). The
   comment above that list (TOC loader cannot open non-Lua entries)
   still stands for the remaining two assets. History in
   `CHANGELOG.md` and `KNOWLEDGE.md` is not rewritten.
5. Harness: `SetAtlas` clears `self.texture`; `SetTexture` clears
   `self.atlas` (mirroring the client, and making pooled Stats
   icons provably swap surfaces). No other harness change: `.atlas`
   recording already exists.

## 5. Test plan

- `tests/ui_find_rows_test.lua:165-170`: assert `.atlas` is the lit
  cell for a rated driver and the off cell for an unrated one;
  drop the `vertexColor` assertions.
- `tests/ui_favorites_test.lua:315-347`: same atlas assertions for
  rated, online-unrated, and offline rows.
- `tests/ui_find_reviews_test.lua`: star textures assert the off
  cell at rest (line 40), the hover paint asserts 1..N lit and the
  rest unlit, all unlit after `OnLeave` (lines 149-181), and the
  constant pin at lines 249-250 becomes pins on
  `StarAtlasLit` / `StarAtlasUnlit`. Failing-first: these atlas
  assertions fail against today's `SetTexture` + vertex dim before
  the helper lands.
- `tests/ui_stats_test.lua:133`: assert
  `ui.statsIcons.driver[4].atlas == Icons.StarAtlasLit` and
  `.texture == nil`, for both the >0 and 0 reviews lines.
- `tests/package_test.lua`: `Media/Star.tga` is absent from the zip
  and dropped from the expected runtime set; `Remove.tga` and
  `MuberPortal.tga` pins stay.
- Guard test: a client built with `noTextureSetAtlas` opens the
  window and shows the rate row without error, with no atlas
  recorded (the `tests/ui_minimap_test.lua:139-141` pattern).
- Both gates after the change; one commit. Tier 2: the change
  touches five UI files, the constants alias layer, the packager,
  and the harness fake.

## 5a. Playtest feedback (0.20.1-beta.18)

Main legs confirmed. Rate <name> stars too big: shrink them. Favorites star
vertical center is off against the rating value: midpoint-anchor the
rating text to the star.

## 5b. Playtest feedback round 2 (0.20.1-beta.18)

Rate stars still not vertically centred on the label: midpoint-anchor
the stars to the label instead of an absolute y. The remove close
icon also lost its SetAtlas fallback and takes a red tint.

## 6. In-game proof

Find: a rated driver shows the gold star beside the score, an
unrated one the grey outline beside "No rating". Favorites: the
same pair for rated / "No rating" / "Unknown" rows (check the 12px
star first; if it reads mushy, switch to `tradeskills-star`).
Rate row: all five outline stars at rest, 1..N gold on hover, all
outline again on leave, click still sends. Statistics: the reviews
row carries the gold star with and without reviews. Both
appearances. The favorite toggle still reads the chocolate box,
natural when favorited, dim when not.

## 7. Risks

- The 40x36 cells squeezed into square 12/16/20px boxes stretch
  vertically by about 11 percent; the AH does the same at 13x12,
  so this is accepted, but the 12px Favorites star is the one to
  eyeball.
- `SetAtlas` without `useAtlasSize` preserves the explicit size;
  passing `true` anywhere would resize icons to 40x36 and break
  the row geometry tests. The helper is the only caller, by design.
- Wire and saved variables are untouched by every half of this.
