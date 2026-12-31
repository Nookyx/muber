-- Request a Ride tab driver row tests: row rendering, portal cell pitch and
-- tooltip, the row context menu, and the driver's average rating.
-- Extracted from ui_find_test.lua; the helpers are duplicated here on
-- purpose so the files stay independent.

local T, H = ...

T.test("listing rows show name, zone, portal icons and prices", function()
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)
    local ui = H.openWindow(client)

    H.injectListings(client, {
        { name = "Test A", zone = "Thunder Bluff", prices = { SW = 5, IF = 0 } },
    })
    ui:Refresh()
    local row = ui.driverRows[1]
    T.ok(row.nameText.text:find("Test A", 1, true), "row names the driver")
    T.ok(row.nameText.text:find("|cff3FC7EB", 1, true), "the driver name rides in driver blue")
    T.eq(row.zoneText.text, "Thunder Bluff", "row shows the driver's zone")

    -- SW = 5g, IF = FREE, DN not offered.
    T.ok(row.cells[1].icon.shown, "first portal cell visible")
    T.eq(row.cells[1].icon.texture, client.env.MuberX.PortalByCode.SW.icon, "SW icon shown")
    T.ok(row.cells[1].price.text:find("5g", 1, true), "SW price shown")
    T.ok(row.cells[2].price.text:find("FREE", 1, true), "a 0 price renders as FREE")
    T.ok(row.cells[2].price.text:find("78c778", 1, true), "the FREE price uses the soft green")
    T.ok(not row.cells[3].icon.shown, "unoffered portals leave no cell")
    T.clean(world)
end)

T.test("the portal cells sit at the tightened pitch and three FREE prices still fit", function()
    -- The playtest found the 68px cell pitch still leaves too much
    -- space between portal cells. The pitch tightens to 62px, the tightest
    -- that keeps three cells disjoint when every price reads "FREE" (the
    -- widest price, ~38px at GameFontHighlight): icon 20 + 4px gap + FREE 38
    -- = 62. The column then ends ~552px, clear of the Note column at 566.
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)
    local ui = H.openWindow(client)

    H.injectListings(client, { { name = "Test A", prices = { SW = 5, IF = 0, DN = 0 } } })
    ui:Refresh()
    local row = ui.driverRows[1]

    T.eq(row.cells[1].icon.points[1][4], 448, "the first portal cell starts under the Portals header")
    T.eq(row.cells[2].icon.points[1][4], 448 + 62, "the second cell sits one 62px pitch right")
    T.eq(row.cells[3].icon.points[1][4], 448 + 124, "the third cell sits two pitches right")

    -- The tightened pitch still fits the widest price: the third cell's
    -- icon (20px) + 4px gap + the ~38px "FREE" price ends before the Note
    -- column, so three FREE cells never overlap.
    local pitch = row.cells[2].icon.points[1][4] - row.cells[1].icon.points[1][4]
    T.ok(pitch < 68, "the cell pitch tightened below the old 68px")
    T.ok(row.cells[5].icon.points[1][4] + 20 + 4 + 38 < row.noteText.points[1][4],
        "five FREE cells still fit before the Note column")
    T.clean(world)
end)

T.test("the portal icons carry a city-name hover tooltip", function()
    -- The playtest asked for a city-name tooltip on each portal icon.
    -- The icon texture stays visual-only: a Texture is not a script region, so
    -- EnableMouse/OnEnter on it would error in the live client. A transparent
    -- hover frame over the icon takes the mouse and carries the tooltip, and
    -- the text is the city name only.
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)
    local ui = H.openWindow(client)

    H.injectListings(client, { { name = "Test A", prices = { SW = 5, IF = 0 } } })
    ui:Refresh()
    local row = ui.driverRows[1]

    T.ok(not row.cells[1].icon.mouseEnabled, "the icon texture takes no mouse of its own")
    T.ok(row.cells[1].hover and row.cells[1].hover.mouseEnabled,
        "a hover frame over the icon takes the mouse so the tooltip fires in game")

    row.cells[1].hover:RunScript("OnEnter")
    local tip = client.env.GameTooltip.text or ""
    T.ok(tip:find("Stormwind", 1, true), "the first portal icon tooltip names Stormwind")
    T.eq(row.cells[1].icon.texture, client.env.MuberX.PortalByCode.SW.icon, "the icon shows the SW art")

    row.cells[2].hover:RunScript("OnEnter")
    tip = client.env.GameTooltip.text or ""
    T.ok(tip:find("Ironforge", 1, true), "the second portal icon tooltip names Ironforge")
    T.clean(world)
end)

T.test("right-clicking a Find driver name opens a Whisper and Invite context menu; left click selects", function()
    -- The row takes left clicks only: left selects the driver (like
    -- every other column), right click does nothing on the row itself.
    -- The name carries a transparent button like the other tabs: left
    -- click selects, right click opens the native MenuUtil context
    -- menu. Whisper targets the listing's whisper address; Invite
    -- targets the display name in First Last form, never the address.
    -- SendTell only preps the edit box, so this is not a protected send.
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)
    local whispered = nil
    client.env.ChatFrameUtil = { SendTell = function(name) whispered = name end }
    local ui = H.openWindow(client)

    H.injectListings(client, {
        { name = "Test A", whisperAddress = "TestA-Realm", zone = "Stormwind City", prices = { SW = 5, IF = 3 } },
    })
    ui:Refresh()
    local row = ui.driverRows[1]
    T.ok(row.nameButton, "the Find row carries a name button")
    T.eq(row.clicksRegistered[1], "LeftButtonUp", "the row registers left clicks")
    T.eq(#row.clicksRegistered, 1, "the row registers no right click: right-clicking the row opens no menu")
    T.eq(row.nameButton.clicksRegistered[1], "LeftButtonUp", "the name button registers left clicks")
    T.eq(row.nameButton.clicksRegistered[2], "RightButtonUp", "the name button registers right clicks")

    -- Left click on the row selects and never whispers.
    row:RunScript("OnClick", "LeftButton")
    T.eq(ui.selectedDriver, "Test A", "left click selects the driver")
    T.eq(whispered, nil, "left click does not whisper")

    -- Right click on the row itself opens no menu.
    row:RunScript("OnClick", "RightButton")
    T.eq(row.contextMenuButtons, nil, "right-clicking outside the name opens no menu")

    -- Left click on the name selects too.
    ui.selectedDriver = nil
    row.nameButton:RunScript("OnClick", "LeftButton")
    T.eq(ui.selectedDriver, "Test A", "left-clicking the name selects the driver")
    T.eq(row.nameButton.contextMenuButtons, nil, "left-clicking the name opens no menu")

    -- Right click on the name opens the menu and invites by display name.
    row.nameButton:RunScript("OnClick", "RightButton")
    T.eq(#(row.nameButton.contextMenuButtons or {}), 2, "the context menu carries Whisper and Invite entries")
    T.eq(row.nameButton.contextMenuButtons[1].text, "Whisper", "the first context menu entry reads Whisper")
    T.eq(row.nameButton.contextMenuButtons[2].text, "Invite", "the second context menu entry reads Invite")
    T.eq(whispered, nil, "opening the menu does not whisper yet")
    T.eq(#(client.invites or {}), 0, "opening the menu does not invite yet")
    row.nameButton.contextMenuButtons[1].func()
    T.eq(whispered, "TestA-Realm", "the Whisper entry targets the listing's whisper address")
    row.nameButton.contextMenuButtons[2].func()
    T.eq(#(client.invites or {}), 1, "the Invite entry invites once")
    T.eq(client.invites[1], "Test A", "the Invite entry invites the display name, not the whisper address")

    -- Clicking a city icon in the row selects the driver too.
    ui.selectedDriver = nil
    row.cells[1].hover:RunScript("OnClick")
    T.eq(ui.selectedDriver, "Test A", "clicking a city icon selects the driver")

    -- Without a whisper address the display name is the fallback target.
    H.injectListings(client, { { name = "Test B", zone = "Stormwind City", prices = {} } })
    ui:Refresh()
    row = ui.driverRows[1]
    row.nameButton:RunScript("OnClick", "RightButton")
    row.nameButton.contextMenuButtons[1].func()
    T.eq(whispered, "Test B", "without an address the whisper falls back to the display name")
    row.nameButton.contextMenuButtons[2].func()
    T.eq(client.invites[2], "Test B", "without an address the invite still targets the display name")
    T.clean(world)
end)

T.test("listing rows show the driver's average rating", function()
    -- The rating rides beacon field 11 and is stored on every listing, so
    -- every user sees every driver's score while browsing - not only the
    -- favorites they track. A driver with no reviews yet shows the star
    -- dimmed grey beside a "No rating" label, never a blank cell.
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)
    local ui = H.openWindow(client)

    H.injectListings(client, {
        { name = "Rated Mage", prices = { SW = 5 }, rating = 4.7, ratingCount = 3 },
        { name = "Plain Mage", prices = { SW = 5 } },
    })
    ui:Refresh()

    -- Locate rows by name; listing order is the finder's job, not this test's.
    local ratedRow, plainRow
    for _, row in ipairs(ui.driverRows) do
        if row.driverName == "Rated Mage" then ratedRow = row
        elseif row.driverName == "Plain Mage" then plainRow = row end
    end
    T.ok(ratedRow and ratedRow.shown, "the rated driver is listed")
    T.ok(ratedRow.ratingIcon.shown, "the rated driver shows the star")
    T.eq(ratedRow.ratingText.text, "4.7", "the row shows the average to one decimal, with no ride count")
    T.eq(ratedRow.ratingIcon.atlas, "auctionhouse-icon-favorite", "the rated star is the lit Auction House cell")
    T.eq(ratedRow.ratingIcon.texture, nil, "the rated star draws no texture")
    T.ok(plainRow and plainRow.shown, "the unrated driver is listed")
    T.ok(plainRow.ratingIcon.shown, "an unrated driver shows the star")
    T.eq(plainRow.ratingIcon.atlas, "auctionhouse-icon-favorite-off", "the unrated star is the off cell")
    T.eq(plainRow.ratingText.text, "No rating", "the unrated row carries the label")
    T.eq(plainRow.ratingText.textColor[1], 136 / 255, "the label renders in the grey placeholder tone")
    T.clean(world)
end)

