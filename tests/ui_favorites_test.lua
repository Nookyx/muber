-- Favorites tab tests: the list, the private notes, the remove icon and
-- the scroll clamping (/49/55).

local T, H = ...


T.test("the Favorites tab lists, notes and removes favorites", function()
    local world = T.newWorld()
    local client = world:addClient("Solo", { spells = H.ALLIANCE_MAGE_SPELLS })
    T.settle(world)
    local Services = client.env.MuberX.Services
    local Util = client.env.MuberX.Util
    Services.ToggleFavorite("Zed Archer")
    Services.ToggleFavorite("Abel Stone")
    local ui = H.openWindow(client)

    T.eq(client.env.MuberX.Constants.TabIcons.favorites.Texture,
        client.env.MuberX.Constants.FavoriteIcon, "the tab icon is the chocolate box")

    -- The empty state hides once a favorite exists.
    ui:SelectTab("favorites")
    T.eq(ui.activeTab, "favorites", "the Favorites tab selects")
    T.eq(ui.favEmpty.shown, false, "the empty label hides with favorites present")

    -- Alphabetical by display name, whatever order they were added.
    local rows = ui.favRows
    T.eq(#rows, 2, "both favorites get a row")
    T.eq(rows[1].driverName, "Abel Stone", "rows sort alphabetically")
    T.eq(rows[2].driverName, "Zed Archer", "the second row is the later name")
    T.eq(rows[1].nameText.text, "|cff3FC7EBAbel Stone|r", "the row shows the short name in driver blue")

    -- The note editor commits on focus loss and keeps lastText in sync.
    rows[1].noteEdit:SetText("Always at the tavern")
    rows[1].noteEdit:RunScript("OnEditFocusLost")
    T.eq(client.env.MuberXDB.favorites[Util.NameKey("Abel Stone")].note,
        "Always at the tavern", "the favorite note commits")
    T.eq(rows[1].noteEdit.lastText, "Always at the tavern", "lastText stays in sync")

    -- Removing from the Favorites tab drops the record; the empty label
    -- returns only when the list empties.
    rows[2].removeButton:RunScript("OnClick")
    T.eq(client.env.MuberXDB.favorites[Util.NameKey("Zed Archer")], nil,
        "the remove button drops the favorite")
    T.eq(rows[1].shown, true, "the remaining row stays visible")
    T.eq(rows[2].shown, false, "the removed row hides")

    Services.ToggleFavorite("Abel Stone")
    T.eq(ui.favEmpty.shown, true, "the empty label returns when the list empties")
    T.clean(world)
end)

T.test("the Favorites empty state distinguishes no favorites from filtered-out favorites", function()
    local world = T.newWorld()
    local client = world:addClient("Solo", { spells = H.ALLIANCE_MAGE_SPELLS })
    T.settle(world)
    client.env.MuberX.Services.ToggleFavorite("Abel Stone")
    local ui = H.openWindow(client)
    ui:SelectTab("favorites")
    T.eq(ui.favEmpty.shown, false, "the empty label hides with a favorite present")

    ui.favSearchQuery = "no such driver"
    ui:Refresh()
    T.eq(ui.favEmpty.shown, true, "the empty label shows when filters hide every favorite")
    T.eq(ui.favEmpty.text, "No favorite drivers match these filters.",
        "filtered-out favorites do not read as no favorites yet")

    ui.favSearchQuery = nil
    ui:Refresh()
    T.eq(ui.favEmpty.shown, false, "the empty label hides again once the filter clears")
    T.clean(world)
end)

T.test("SetFavoriteNote refuses a driver that is not a favorite", function()
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)
    local Services = client.env.MuberX.Services
    T.eq(Services.SetFavoriteNote("Nobody", "text"), false, "no record, no note")
    Services.ToggleFavorite("Real Driver")
    T.eq(Services.SetFavoriteNote("Real Driver", "ok"), true, "a favorite takes its note")
    T.eq(client.env.MuberXDB.favorites[client.env.MuberX.Util.NameKey("Real Driver")].note,
        "ok", "the note lands on the record")
    T.clean(world)
end)

T.test("a mutator Refresh repaints every tab, not just the active one", function()
    -- The playtest seeded favorites with the window open on another
    -- tab: the mutator's trailing Refresh() repainted only the active tab,
    -- so the favorite row only painted after a tab switch. Refresh() must
    -- repaint every built tab, so a data change is current from any tab.
    local world = T.newWorld()
    local client = world:addClient("Solo", { spells = H.ALLIANCE_MAGE_SPELLS })
    T.settle(world)
    local Services = client.env.MuberX.Services
    local ui = H.openWindow(client)
    ui:SelectTab("requestRide")

    -- The favorite mutator's internal Refresh() runs while Find is the
    -- active tab; the Favorites tab must still paint its row.
    Services.ToggleFavorite("Zed Archer")

    T.ok(ui.favRows[1], "the Favorites tab paints its row from another tab")
    T.eq(ui.favRows[1].driverName, "Zed Archer", "the row carries the seeded favorite")
    T.eq(ui.favRows[1].shown, true, "the row is visible")

    T.clean(world)
end)

T.test("the favorites list scrolls and clamps like the Find list", function()
    -- The favorites tab was reported as overflowing once the list grew. It
    -- already was a scroll frame; this test pins the behavior so a later
    -- tab rewrite cannot silently drop it. The two-line rows use
    -- the 46px pitch; the viewport height is unchanged.
    local world = T.newWorld()
    local client = world:addClient("Solo", { spells = H.ALLIANCE_MAGE_SPELLS })
    T.settle(world)
    local Services = client.env.MuberX.Services
    for index = 1, 30 do Services.ToggleFavorite("Fav Driver " .. index) end
    local ui = H.openWindow(client)
    ui:SelectTab("favorites")

    local scroll = ui.favScroll
    T.ok(scroll, "the favorites list lives in a scroll frame")
    T.ok(scroll.mouseWheelEnabled, "wheel dispatch is enabled at creation")
    T.eq(scroll.width, 1228, "the list spans the content width")
    T.eq(scroll.height, 573, "the viewport height shrinks for the filter row")

    T.eq(#ui.favRows, 30, "every favorite gets a row")
    T.eq(ui.favScrollChild.height, 30 * 46, "the scroll child spans every two-line row")
    T.eq(scroll:GetDerivedScrollRange(), 30 * 46 - 573, "range is child minus viewport")
    T.ok(ui.favScrollBar:IsShown(), "the bar shows when the list overflows")

    -- The wheel reaches the bottom and clamps to the range.
    local guard = 0
    while scroll:GetScrollPercentage() < 1 and guard < 200 do
        scroll:RunScript("OnMouseWheel", -1)
        guard = guard + 1
    end
    T.eq(scroll:GetScrollPercentage(), 1, "wheel reaches the last row")

    -- Shrink: the offset clamps to the new range and spare rows hide.
    for index = 30, 1, -1 do Services.ToggleFavorite("Fav Driver " .. index) end
    ui:Refresh()
    T.eq(scroll:GetScrollPercentage(), 0, "offset clamps to zero when the list empties")
    T.eq(scroll:GetDerivedScrollRange(), 0, "an empty list does not scroll")
    T.ok(not ui.favScrollBar:IsShown(), "the bar hides when the list fits again")
    T.ok(ui.favRows[1] and not ui.favRows[1].shown, "spare row 1 stays pooled but hidden")
    T.clean(world)
end)

T.test("the remove icon draws the close atlas tinted red", function()
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)
    local ui = H.openWindow(client)
    client.env.MuberX.Services.ToggleFavorite("Zed Archer")
    ui:SelectTab("favorites")
    local icon = ui.favRows[1].removeIcon
    T.eq(icon.atlas, "uitools-icon-close", "the remove icon draws the shared close X")
    local negative = client.env.MuberX.Theme.NegativeRGB()
    T.eq(icon.vertexColor[1], negative[1], "the close X tints with the theme negative red")
    T.eq(icon.vertexColor[2], negative[2], "the close X tints with the theme negative red")
    T.eq(icon.vertexColor[3], negative[3], "the close X tints with the theme negative red")
    T.clean(world)
end)

T.test("the Favorites tab is a table with a remove icon column", function()
    -- Beta.5 playtest: the favorites rows were plain stacked controls and
    -- the user called the left-edge Remove button odd. The tab
    -- becomes a table like the others: gold column headers over a hairline
    -- divider, aligned name/note columns, and the remove control becomes an
    -- icon button (revises ; the Find-row toggle keeps the chocolate
    -- box icon). The round moves the icon off the row's right edge:
    -- every cell left-aligns with its header and the note field
    -- shrinks to the 48-char cap with the remove column following it
    --.
    local world = T.newWorld()
    local client = world:addClient("Solo", { spells = H.ALLIANCE_MAGE_SPELLS })
    T.settle(world)
    client.env.MuberX.Services.ToggleFavorite("Zed Archer")
    local ui = H.openWindow(client)
    ui:SelectTab("favorites")

    -- Table headers over a hairline divider. adds the Rating/Status
    -- column between the name and Note: the two-line driver block reads the
    -- rating on line 1 and the offering status on line 2 under one header.
    -- renames the name header Mage/Zone: the block carries name over
    -- location, so the header names both lines.
    T.eq(#ui.favHeaders, 4, "the favorites table carries four headers")
    T.eq(ui.favHeaders[1].text, "Driver/Zone", "the name column header reads Driver/Zone")
    T.eq(ui.favHeaders[2].text, "Rating/Status", "the status column header reads Rating/Status")
    T.eq(ui.favHeaders[3].text, "Note", "the note column header reads Note")
    T.eq(ui.favHeaders[4].text, "Remove", "the remove column header reads Remove")
    for index = 1, 4 do
        T.eq(ui.favHeaders[index].points[1][5], -48, "header " .. index .. " sits on the header row")
        T.eq(ui.favHeaders[index].textColor[1], 1, "header " .. index .. " is gold")
        T.eq(ui.favHeaders[index].textColor[2], 0.82, "header " .. index .. " keeps the selection gold")
    end
    -- The Rating/Status header fronts the status column (shifted
    -- right by ): the rating and offering cells sit at row-local 263,
    -- the header at 12+263.
    T.eq(ui.favHeaders[2].points[1][4], 275, "the Rating/Status header starts at the status column")
    -- The Remove header left-aligns with the icon column like every cell
    -- (shifted right by ): the icon sits at row-local
    -- 758..778, the content frame's 770..790 past the scroll frame's 12px
    -- offset; the 60px header box at x=770 starts its text on it.
    T.eq(ui.favHeaders[4].justifyH, "LEFT", "the Remove header left-aligns with the icon")
    T.eq(ui.favHeaders[4].width, 60, "the Remove header box is 60px wide")
    T.eq(ui.favHeaders[4].points[1][4], 770, "the header starts at the icon column")
    T.eq(ui.favHeaderDivider.width, 1228, "the divider spans the content width")
    T.eq(ui.favHeaderDivider.points[1][5], -64, "the divider sits below the headers")
    T.eq(ui.favHeaderDivider.colorTexture[4], 0.25, "the divider uses the hairline treatment")

    -- The list starts below the divider and the columns align with the headers.
    T.eq(ui.favScroll.points[1][5], -71, "the list starts below the divider")
    local row = ui.favRows[1]
    T.eq(row.nameText.points[1][4], 25, "the name sits past the presence dot at the list margin")
    T.eq(row.nameText.width, 232, "the name column matches Find's width")
    T.eq(row.noteEdit.points[1][4], 380, "the note column aligns with the Note header")
    T.eq(row.noteEdit.width, 360, "the note box is sized to the 48-char cap with buffer")

    -- The columns align with the headers: the scroll frame's 12px
    -- offset puts a cell at row-local x twelve pixels right of the content
    -- frame, so the header at 12 + colX shares the cell's absolute x.
    T.eq(ui.favHeaders[3].points[1][4] - 12, row.noteEdit.points[1][4],
        "the Note header and the note box share one x")
    T.eq(row.nameText.points[1][4] + row.presenceDot.points[1][4] - row.presenceDot.width, 0,
        "the presence dot starts the name column at the list margin")
    T.eq(row.ratingIcon.points[1][4], 263, "the rating star sits at the Rating/Status column")
    T.eq(row.offeringText.points[1][4], 263, "the offering status aligns under the rating")

    -- The remove control is an icon button in its own column, not a text
    -- button on the row's right edge.
    local remove = row.removeButton
    T.ok(remove, "the row keeps the removeButton handle")
    T.eq(remove.kind, "Button", "the remove control is a real button")
    T.eq(remove.width, 20, "the remove button is a 20px icon button")
    T.eq(remove.height, 20, "the remove button is 20px tall")
    T.eq(remove.points[1][1], "TOPLEFT", "the remove button anchors to its column")
    T.eq(remove.points[1][2], row, "relative to the row itself")
    T.eq(remove.points[1][4], 758, "eighteen pixels past the shortened note box")
    T.eq(remove.points[1][5], -11, "and centered in the two-line row")
    T.eq(ui.favHeaders[4].points[1][4] - 12, remove.points[1][4],
        "the Remove header and the icon share one x")
    T.eq(row.removeIcon.atlas, client.env.MuberX.Constants.RemoveAtlas,
        "the icon is the shared UI-tools close X")
    T.eq(row.removeIcon.texture, nil, "the remove icon draws no texture")

    -- The icon still removes the favorite.
    remove:RunScript("OnClick")
    T.eq(client.env.MuberXDB.favorites[client.env.MuberX.Util.NameKey("Zed Archer")], nil,
        "the remove icon removes the favorite")
    T.clean(world)
end)

T.test("FavoriteState reads offering, online and rating from the live tables", function()
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)
    local Services = client.env.MuberX.Services
    local Util = client.env.MuberX.Util
    local Constants = client.env.MuberX.Constants
    local NS = client.env.MuberX

    -- Nothing known: offline, not offering, no zone, no rating.
    local state = Services.FavoriteState("Nobody")
    T.eq(state.online, false, "an unknown driver is offline")
    T.eq(state.offering, false, "an unknown driver is not offering")
    T.eq(state.zone, nil, "an unknown driver has no zone")
    T.eq(state.rating, nil, "an unknown driver has no rating")

    -- A fresh listing: offering right now, zone and rating from the beacon.
    NS.State.listings = NS.State.listings or {}
    local key = Util.NameKey("Zed Archer")
    NS.State.listings[key] = {
        name = "Zed Archer", canonicalKey = key, zone = "Orgrimmar",
        prices = { ORG = 2 }, seen = Util.Now(), rating = 4.5,
    }
    state = Services.FavoriteState("Zed Archer")
    T.eq(state.online, true, "a fresh listing is online")
    T.eq(state.offering, true, "a fresh listing is offering")
    T.eq(state.zone, "Orgrimmar", "the listing zone shows")
    T.eq(state.rating, 4.5, "the beacon rating shows")

    -- A stale listing stops being an offer...
    NS.State.listings[key].seen = Util.Now() - (Constants.ListingTTL + 1)
    state = Services.FavoriteState("Zed Archer")
    T.eq(state.offering, false, "a stale listing is no longer offering")
    T.eq(state.online, false, "a stale listing alone is not online")

    -- ...but a fresh presence entry still reads online with its zone.
    NS.State.presence = NS.State.presence or {}
    NS.State.presence[key] = { name = "Zed Archer", zone = "Thunder Bluff", seen = Util.Now() }
    state = Services.FavoriteState("Zed Archer")
    T.eq(state.online, true, "fresh presence reads online without an offer")
    T.eq(state.offering, false, "presence alone is not an offer")
    T.eq(state.zone, "Thunder Bluff", "the presence zone shows while not offering")
    T.eq(state.rating, nil, "no rating without a fresh listing")

    -- Presence older than the TTL reads offline again.
    NS.State.presence[key].seen = Util.Now() - (Constants.PresenceTTL + 1)
    state = Services.FavoriteState("Zed Archer")
    T.eq(state.online, false, "stale presence reads offline")
    T.clean(world)
end)

T.test(" v2: the two-line driver block shows presence, location, rating and offering", function()
    -- The playtest rejected the single-line table ("still boring"):
    -- the name column becomes a two-line block (name over location) carrying
    -- the presence circle, the online/offline label, the rating and the
    -- offering indicator, all driven by Services.FavoriteState.
    local world = T.newWorld()
    local client = world:addClient("Solo", { spells = H.ALLIANCE_MAGE_SPELLS })
    T.settle(world)
    local Services = client.env.MuberX.Services
    local Util = client.env.MuberX.Util
    local NS = client.env.MuberX
    Services.ToggleFavorite("Zed Archer")   -- fresh listing: offering
    Services.ToggleFavorite("Abel Stone")   -- fresh presence only: online
    Services.ToggleFavorite("Kara Vane")    -- nothing known: offline
    local ui = H.openWindow(client)
    ui:SelectTab("favorites")

    -- Rows: alphabetically Abel Stone, Kara Vane, Zed Archer.
    T.eq(#ui.favRows, 3, "every favorite gets a two-line row")
    T.eq(ui.favRows[1].height, 42, "the row is two text lines tall")

    local abel, kara, zed = ui.favRows[1], ui.favRows[2], ui.favRows[3]

    -- Zed: fresh listing with a rating - online, offering, zone and star.
    local zedKey = Util.NameKey("Zed Archer")
    NS.State.listings = NS.State.listings or {}
    NS.State.listings[zedKey] = {
        name = "Zed Archer", canonicalKey = zedKey, zone = "Orgrimmar",
        prices = { ORG = 2 }, seen = Util.Now(), rating = 4.5,
    }
    -- Abel: fresh presence only - online, not offering, presence zone.
    NS.State.presence = NS.State.presence or {}
    NS.State.presence[Util.NameKey("Abel Stone")] = {
        name = "Abel Stone", zone = "Thunder Bluff", seen = Util.Now(),
    }
    ui:Refresh()

    -- Zed: the offering block reads complete. drops the online/offline
    -- text (the dot carries presence) and moves the rating onto line 1, with
    -- the offering status on line 2 under the Rating/Status column.
    T.eq(zed.presenceDot.atlas, "friends-status-online", "Zed's dot reads online")
    T.eq(zed.nameText.text, "|cff3FC7EBZed Archer|r", "the name rides in driver blue")
    T.ok(zed.statusText == nil, "the online/offline label is gone")
    T.eq(zed.zoneText.text, "Orgrimmar", "the listing zone shows")
    T.ok(zed.zoneText.shown, "the zone shows while online")
    T.ok(zed.ratingIcon.shown and zed.ratingText.shown, "the rating shows with the star icon")
    T.eq(zed.ratingText.points[1][1], "LEFT", "the rating text midpoint-anchors to the star")
    T.eq(zed.ratingText.points[1][2], zed.ratingIcon, "the rating text anchors to the star icon")
    T.eq(zed.ratingText.points[1][5], 0, "the rating text centres on the star")
    T.eq(zed.ratingText.text, "4.5", "the rating renders to one decimal")
    T.eq(zed.ratingIcon.atlas, client.env.MuberX.Constants.StarAtlasLit, "the rating star is the lit Auction House cell")
    T.eq(zed.ratingIcon.texture, nil, "the rating star draws no texture")
    T.eq(zed.ratingText.textColor[1], 1, "the rated text renders white")
    T.eq(zed.zoneText.textColor[1], 1, "the grounded zone renders white")
    T.eq(zed.offeringText.points[1][5], -21, "the offering status sits on line 2")
    T.eq(zed.offeringText.text, "|cff78c778Offering|r", "the offering indicator reads green")
    T.ok(zed.offeringText.shown, "the offering indicator shows with a fresh listing")

    -- Abel: online without an offer - zone from presence, and the rating row
    -- never renders blank: the Request a Ride table's dimmed star beside
    -- "No rating", with the explicit "Not Offering" status (the dot still
    -- reads online).
    T.eq(abel.presenceDot.atlas, "friends-status-online", "Abel's dot reads online")
    T.eq(abel.zoneText.text, "Thunder Bluff", "the presence zone shows")
    T.ok(abel.zoneText.shown, "the zone shows while online")
    T.eq(abel.zoneText.textColor[1], 1, "the grounded zone renders white")
    T.ok(abel.ratingIcon.shown, "the no-rating row still shows the star")
    T.eq(abel.ratingIcon.atlas, client.env.MuberX.Constants.StarAtlasUnlit, "the no-rating star is the off cell")
    T.ok(abel.ratingText.shown, "the no-rating row still shows text")
    T.eq(abel.ratingText.text, "No rating", "the online row without a rating reads No rating")
    T.eq(abel.ratingText.textColor[1], NS.Theme.DimRGB()[1], "the no-rating label uses the palette grey (F4)")
    T.eq(abel.offeringText.text, NS.Theme.DimCode() .. "Not Offering|r", "online without a listing reads Not Offering in the palette grey (F4)")
    T.ok(abel.offeringText.shown, "the offering status always shows")

    -- Kara: nothing known - offline, and both rows still render:
    -- the zone and rating read "Unknown" in the placeholder tone beside the
    -- dimmed star, with the explicit Not Offering status.
    T.eq(kara.presenceDot.atlas, "friends-status-busy", "Kara's dot reads offline in red")
    T.ok(kara.zoneText.shown, "the offline row still shows the zone line")
    T.eq(kara.zoneText.text, "Unknown", "the offline zone reads Unknown")
    T.eq(kara.zoneText.textColor[1], NS.Theme.DimRGB()[1], "the Unknown zone uses the palette grey (F4)")
    T.ok(kara.ratingIcon.shown, "the offline row still shows the star")
    T.eq(kara.ratingIcon.atlas, client.env.MuberX.Constants.StarAtlasUnlit, "the offline star is the off cell")
    T.ok(kara.ratingText.shown, "the offline row still shows the rating line")
    T.eq(kara.ratingText.text, "Unknown", "the offline rating reads Unknown")
    T.eq(kara.ratingText.textColor[1], NS.Theme.DimRGB()[1], "the Unknown rating uses the palette grey (F4)")
    T.eq(kara.offeringText.text, NS.Theme.DimCode() .. "Not Offering|r", "offline reads Not Offering in the palette grey (F4)")
    T.ok(kara.offeringText.shown, "the offering status always shows")

    -- The note box centers on the two-line content block and the geometry
    -- constants hold.
    T.eq(abel.noteEdit.points[1][5], -5, "the note box centers on the driver block")
    T.eq(abel.noteEdit.points[1][4], 380, "the note column starts past the driver block")
    T.clean(world)
end)

T.test(" v3: the driver block aligns, divides and reads offline in red", function()
    -- Beta.7 playtest: the two-line block read off - the 12px dot sat beside
    -- the name at a hand-computed offset, the note box hung low in the row,
    -- the blocks ran together with no divider between them, and the offline
    -- circle was the grey away state. The dot grows to the Find status
    -- circle's native 19px and centers on the name line through its anchor,
    -- the note box centers on the content block, each block carries a
    -- hairline divider at its bottom (the last block none), and the offline
    -- circle is the red DND state.
    local world = T.newWorld()
    local client = world:addClient("Solo", { spells = H.ALLIANCE_MAGE_SPELLS })
    T.settle(world)
    local Services = client.env.MuberX.Services
    Services.ToggleFavorite("Zed Archer")
    Services.ToggleFavorite("Abel Stone")
    Services.ToggleFavorite("Kara Vane")
    local ui = H.openWindow(client)
    ui:SelectTab("favorites")

    local abel, kara = ui.favRows[1], ui.favRows[2]

    -- The dot: the native 19px circle, centered on the name line through
    -- the RIGHT-to-LEFT anchor (the Find status circle's pattern), at the
    -- content's left margin.
    T.eq(abel.presenceDot.width, 19, "the presence dot is the native 19px circle")
    T.eq(abel.presenceDot.height, 19, "the presence dot is square")
    T.eq(abel.presenceDot.points[1][1], "RIGHT", "the dot anchors to the name's left edge")
    T.eq(abel.presenceDot.points[1][2], abel.nameText, "the dot anchors to the name text")
    T.eq(abel.presenceDot.points[1][3], "LEFT", "the dot's right edge meets the name")
    T.eq(abel.presenceDot.points[1][4], -6, "six pixels of gap between dot and name")
    T.eq(abel.presenceDot.points[1][5], 0, "the dot centers on the name line")

    -- The block columns align: the name and the zone share the left edge
    -- past the dot, at the content's left margin.
    T.eq(abel.nameText.points[1][4], 25, "the name starts past the 19px dot at the margin")
    T.eq(abel.zoneText.points[1][4], 25, "the zone aligns with the name")
    T.eq(abel.zoneText.width, 232, "the zone column carries the longest zone names on one line")

    -- The note box centers on the two-line content block, not the row.
    T.eq(abel.noteEdit.points[1][5], -5, "the note box centers on the content block")

    -- The per-block hairline: shown between blocks, hidden after the last.
    T.ok(abel.divider, "the block carries a divider handle")
    T.eq(abel.divider.width, 1228, "the block divider spans the content width")
    T.eq(abel.divider.points[1][5], -42, "the divider sits at the block's bottom edge")
    T.eq(abel.divider.colorTexture[4], 0.25, "the divider uses the hairline treatment")
    T.ok(abel.divider.shown, "the first block divides from the second")
    T.ok(kara.divider.shown, "the middle block divides from the last")
    T.ok(not ui.favRows[3].divider.shown, "the last block carries no divider")

    -- The offline circle is the red DND state, shared with the Find status.
    T.eq(client.env.MuberX.Constants.PresenceDots.Offline, "friends-status-busy",
        "the offline atlas is the red DND circle")
    T.eq(kara.presenceDot.atlas, client.env.MuberX.Constants.PresenceDots.Offline,
        "the offline row draws the shared red circle")
    T.clean(world)
end)

T.test("clicking a favorite's name opens a whisper", function()
    -- The Favorites name button whispers to the favorite's live listing
    -- address when one stands, and falls back to the stored display name
    -- when the driver has no fresh listing.
    local world = T.newWorld()
    local client = world:addClient("Solo", { spells = H.ALLIANCE_MAGE_SPELLS })
    T.settle(world)
    local NS = client.env.MuberX
    local whispered = nil
    client.env.ChatFrameUtil = { SendTell = function(name) whispered = name end }

    -- Abel has a fresh listing (a whisper address); Zed does not (name).
    NS.Services.ToggleFavorite("Zed Archer")
    NS.Services.ToggleFavorite("Abel Stone")
    NS.State.listings[NS.Util.NameKey("Abel Stone")] = {
        name = "Abel Stone", zone = "Ironforge", seen = NS.Util.Now(),
        whisperAddress = "AbelStone-Realm", prices = {},
    }
    local ui = H.openWindow(client)
    ui:SelectTab("favorites")

    -- Rows sort alphabetically: Abel first, Zed second.
    local abel, zed = ui.favRows[1], ui.favRows[2]
    T.ok(abel.nameButton and zed.nameButton, "both favorite rows carry a name click button")

    abel.nameButton:RunScript("OnClick")
    T.eq(whispered, "AbelStone-Realm", "a favorite with a listing whispers its address")

    zed.nameButton:RunScript("OnClick")
    T.eq(whispered, "Zed Archer", "a favorite without a listing falls back to the name")
    T.clean(world)
end)

T.test("right-clicking a favorite's name opens a Whisper popup; left click whispers directly", function()
    -- The name button whispers on left click; right click opens the
    -- Whisper context menu, the same one the Find driver rows open,
    -- and does not whisper until its entry is picked.
    local world = T.newWorld()
    local client = world:addClient("Solo", { spells = H.ALLIANCE_MAGE_SPELLS })
    T.settle(world)
    local NS = client.env.MuberX
    local whispered = nil
    client.env.ChatFrameUtil = { SendTell = function(name) whispered = name end }

    NS.Services.ToggleFavorite("Zed Archer")
    NS.State.listings[NS.Util.NameKey("Zed Archer")] = {
        name = "Zed Archer", zone = "Ironforge", seen = NS.Util.Now(),
        whisperAddress = "ZedArcher-Realm", prices = {},
    }
    local ui = H.openWindow(client)
    ui:SelectTab("favorites")
    local row = ui.favRows[1]
    T.eq(row.nameButton.clicksRegistered[1], "LeftButtonUp", "the name button registers left clicks")
    T.eq(row.nameButton.clicksRegistered[2], "RightButtonUp", "the name button registers right clicks")

    row.nameButton:RunScript("OnClick", "RightButton")
    T.eq(whispered, nil, "right click alone does not whisper")
    T.eq(#(client.invites or {}), 0, "right click alone does not invite")
    T.eq(#(row.nameButton.contextMenuButtons or {}), 2, "the context menu carries Whisper and Invite entries")
    T.eq(row.nameButton.contextMenuButtons[1].text, "Whisper", "the first context menu entry reads Whisper")
    T.eq(row.nameButton.contextMenuButtons[2].text, "Invite", "the second context menu entry reads Invite")
    row.nameButton.contextMenuButtons[1].func()
    T.eq(whispered, "ZedArcher-Realm", "the Whisper entry targets the live listing address")
    row.nameButton.contextMenuButtons[2].func()
    T.eq(#(client.invites or {}), 1, "the Invite entry invites once")
    T.eq(client.invites[1], "Zed Archer", "the Invite entry targets the display name, not the listing address")

    whispered = nil
    row.nameButton.contextMenuButtons = nil
    row.nameButton:RunScript("OnClick", "LeftButton")
    T.eq(whispered, "ZedArcher-Realm", "left click still whispers directly")
    T.eq(row.nameButton.contextMenuButtons, nil, "left click opens no context menu")
    T.clean(world)
end)

T.test("F4: offline rating placeholders stay on line one in the palette grey", function()
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)
    local NS = client.env.MuberX
    client.env.MuberX.Services.ToggleFavorite("Abel Stone") -- nothing known: offline
    local ui = H.openWindow(client)
    ui:SelectTab("favorites")
    local row = ui.favRows[1]
    T.eq(row.ratingText.width, 90, "the rating column fits '(no rating)' on one line")
    T.eq(row.ratingText.wordWrap, false, "the rating text never wraps into line two")
    T.eq(row.ratingText.text, "Unknown", "an offline driver reads Unknown")
    T.eq(row.zoneText.text, "Unknown", "an offline driver reads Unknown for the zone")
    local dim = NS.Theme.DimRGB()
    T.eq(row.ratingText.textColor[1], dim[1], "the rating placeholder uses the palette grey")
    T.eq(row.zoneText.textColor[2], dim[2], "the zone placeholder uses the palette grey")
    T.ok(row.offeringText.text:find(NS.Theme.DimCode(), 1, true), "Not Offering uses the same palette grey")
    T.clean(world)
end)

T.test("the Favorites filter row sits above the table", function()
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)
    local ui = H.openWindow(client)
    ui:SelectTab("favorites")
    T.eq(ui.favHeaders[1].points[1][5], -48, "the headers move below the filter row")
    T.eq(ui.favScroll.points[1][5], -71, "the list starts below the headers")
    T.eq(ui.favScroll.height, 573, "the viewport shrinks to hold the filter row")
    T.ok(ui.favSearchEdit and ui.favOnlineCheck and ui.favOfferingCheck and ui.favRatingDropdown,
        "the filter row carries search, two checkboxes and the rating select")
    T.clean(world)
end)

T.test("Favorites filters by name, online, offering and rating", function()
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)
    local NS = client.env.MuberX
    local Services, Util = NS.Services, NS.Util
    for _, name in ipairs({ "Ava Online", "Bryn Offering", "Cleo Presence", "Dorn Offline" }) do
        Services.ToggleFavorite(name)
    end
    local function inject(name, rating)
        NS.State.listings[Util.NameKey(name)] = {
            name = name, zone = "Stormwind City", prices = { SW = 5 },
            rating = rating, seen = Util.Now(),
        }
    end
    inject("Ava Online", 4.5)
    inject("Bryn Offering", 2.5)
    NS.State.presence[Util.NameKey("Cleo Presence")] = {
        name = "Cleo Presence", zone = "Ironforge", seen = Util.Now(),
    }
    local ui = H.openWindow(client)
    ui:SelectTab("favorites")
    local function shownNames()
        local names = {}
        for _, row in ipairs(ui.favRows) do
            if row.shown and row.driverName then names[#names + 1] = row.driverName end
        end
        return table.concat(names, ",")
    end
    T.eq(shownNames(), "Ava Online,Bryn Offering,Cleo Presence,Dorn Offline", "all favorites show unfiltered")

    -- Search matches the character name only, case-insensitively.
    ui.favSearchEdit:SetText("AVA")
    ui.favSearchEdit:RunScript("OnTextChanged")
    T.eq(shownNames(), "Ava Online", "search finds by name, case-insensitively")
    ui.favSearchEdit:SetText("Stormwind")
    ui.favSearchEdit:RunScript("OnTextChanged")
    T.eq(shownNames(), "", "search does not match zones")
    ui.favSearchEdit:SetText("")
    ui.favSearchEdit:RunScript("OnTextChanged")

    -- Online only drops the offline driver; offering only drops presence-only.
    ui.favOnlineCheck:RunScript("OnClick")
    T.eq(shownNames(), "Ava Online,Bryn Offering,Cleo Presence", "online only drops the offline driver")
    ui.favOfferingCheck:RunScript("OnClick")
    T.eq(shownNames(), "Ava Online,Bryn Offering", "offering only drops the presence-only driver")
    ui.favOnlineCheck:RunScript("OnClick")
    ui.favOfferingCheck:RunScript("OnClick")

    -- Rating thresholds keep only grounded ratings at or above them.
    ui.favRatingDropdown:select("4")
    T.eq(shownNames(), "Ava Online", "4+ keeps only the highly rated driver")
    ui.favRatingDropdown:select("3")
    T.eq(shownNames(), "Ava Online", "3+ still drops the 2.5 driver")
    ui.favRatingDropdown:select("Any")
    T.eq(shownNames(), "Ava Online,Bryn Offering,Cleo Presence,Dorn Offline", "Any restores every row")
    T.clean(world)
end)
