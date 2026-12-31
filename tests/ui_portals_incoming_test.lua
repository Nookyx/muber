-- Offer Rides incoming request tests: the titled Requests section,
-- request row geometry, the band below the separator, and the
-- scrolling band. Extracted from ui_portals_test.lua; the helpers are
-- duplicated here on purpose so the files stay independent.

local T, H = ...


local function injectRequest(db, rider, portalCode, price)
    db.incoming[#db.incoming + 1] = {
        rider = rider, portalCode = portalCode, price = price or 0,
        status = "New", created = 0,
    }
end

T.test("incoming requests live in their own section under the separator", function()
    -- The Accept/Decline pair answers inbound requests under the
    -- Accepted and Pending section headers, separated from the services
    -- column by a hairline. No title row: the tab counter carries the
    -- total and the headers carry the breakdown.
    local world = T.newWorld()
    local client = world:addClient("Solo", { spells = H.ALLIANCE_MAGE_SPELLS })
    T.settle(world)
    local ui = H.openWindow(client)
    ui:SelectTab("offerRides")

    T.eq(ui.requestsTitle, nil, "the requests section has no title row")
    T.ok(ui.requestSeparator and ui.requestSeparator.colorTexture, "a drawn separator marks the section")

    -- With no pending requests every pooled row is hidden.
    for index, row in ipairs(ui.requestRows) do
        T.ok(not row.shown, "request row " .. index .. " hidden with no pending request")
    end

    -- One pending request: the row appears under the Pending header with
    -- a live Accept handler (wired per refresh, never by a stale index).
    injectRequest(client.env.MuberXDB, "Test B", "SW", 5)
    ui:Refresh()
    T.eq(ui.requestSectionHeaders[1].text, "Pending (1)", "the Pending header counts the request")
    T.ok(ui.requestRows[1].shown, "the request row appears")
    T.ok(ui.requestRows[1].label.text:find("Test B", 1, true), "the row names the rider")
    T.ok(ui.requestRows[1].label.text:find("|cff3FC7EB", 1, true), "the rider name rides in driver blue")
    -- A Muber Eats-flagged request names the food and water on its row.
    client.env.MuberXDB.incoming[#client.env.MuberXDB.incoming + 1] = {
        rider = "Test C", portalCode = "IF", price = 0, status = "New", created = 0, muberxXEats = "FW",
    }
    ui:Refresh()
    T.eq(ui.requestSectionHeaders[1].text, "Pending (2)", "the Pending header counts both requests")
    T.ok(ui.requestRows[2].label.text:find("+ food", 1, true), "the row names the food")
    T.ok(ui.requestRows[2].label.text:find("+ water", 1, true), "the row names the water")
    T.ok(ui.requestRows[2].label.text:find("FREE", 1, true), "unpriced eats render free")
    T.clean(world)
end)

T.test("the request row centres its text and buttons on the 22px row", function()
    -- The label anchors LEFT-to-LEFT: its edge midpoint sits on the row's
    -- vertical centre, so the text centres on the 22px row instead of
    -- hanging at its top, and the 16px Accept/Decline buttons chained
    -- past the star pair (itself chained to the label) centre exactly
    -- on the row inside the hover highlight.
    local world = T.newWorld()
    local client = world:addClient("Solo", { spells = H.ALLIANCE_MAGE_SPELLS })
    T.settle(world)
    local ui = H.openWindow(client)
    ui:SelectTab("offerRides")
    injectRequest(client.env.MuberXDB, "Test B", "SW", 5)
    ui:Refresh()

    local row = ui.requestRows[1]
    T.eq(row.height, 22, "the row holder is 22px tall")
    T.eq(row.label.points[1][1], "LEFT", "the label anchors its edge midpoint")
    T.eq(row.label.points[1][2], row, "to the row holder")
    T.eq(row.label.points[1][3], "LEFT", "left edge to left edge")
    T.eq(row.label.points[1][4], 0, "at the row's left edge")
    T.eq(row.label.points[1][5], 0, "on the row's vertical centre")
    T.eq(row.ratingIcon.points[1][2], row.label, "the rating star follows the label, not a fixed x")
    T.eq(row.ratingText.points[1][2], row.ratingIcon, "the rating text follows the star")
    T.eq(row.accept.points[1][1], "LEFT", "Accept anchors to the rating text edge")
    T.eq(row.accept.points[1][2], row.ratingText, "Accept follows the star pair on pending rows, not a fixed x")
    T.eq(row.accept.points[1][3], "RIGHT", "Accept sits right of the rating text")
    T.eq(row.accept.points[1][4], 12, "Accept sits 12px after the rating text")
    T.eq(row.accept.points[1][5], 0, "Accept rides the rating text's vertical centre")
    T.eq(row.accept.height, 16, "Accept sits inside the 22px row")
    T.eq(row.decline.points[1][2], row.accept, "Decline chains to Accept")
    T.eq(row.decline.height, 16, "Decline sits inside the 22px row")
    T.clean(world)
end)

T.test("Requests fills the band below a full-width separator", function()
    local world = T.newWorld()
    local client = world:addClient("Solo", { spells = H.ALLIANCE_MAGE_SPELLS })
    T.settle(world)
    local ui = H.openWindow(client)
    ui:SelectTab("offerRides")

    -- The separator moved below the note row and spans the content; the
    -- scroll viewport starts at -70 with the 28px pitch and its twelve-row
    -- extent ends well inside the resized content bottom. opened the
    -- note-row-to-separator gap to 6px; the separator and viewport rise
    -- 8px with the note row's smaller icons (the note
    -- icon's bottom edge now ends 8px higher) so the 6px note-to-separator
    -- gap holds, keeping the 14px separator-to-viewport gap.
    T.eq(ui.requestSeparator.points[1][4], 12, "the separator spans the content from the left margin")
    T.eq(ui.requestSeparator.points[1][5], -16, "the separator heads the requests at the top of the tab")
    T.eq(ui.requestSeparator.width, 1228, "the separator is full width")
    T.eq(ui.requestScroll.points[1][5], -22, "the scroll viewport starts 6px below the separator")
    T.eq(ui.requestScroll.height, 14 * 28, "the viewport holds fourteen rows")
    injectRequest(client.env.MuberXDB, "Test B", "SW", 5)
    injectRequest(client.env.MuberXDB, "Test C", "SW", 5)
    ui:Refresh()
    T.eq(ui.requestRows[1].points[1][5], -28, "the first row sits one pitch below the Pending header")
    T.eq(ui.requestRows[2].points[1][5], -56, "the rows keep the 28px pitch")
    T.clean(world)
end)

T.test("requests beyond the viewport render as real rows, not a collapse line", function()
    local world = T.newWorld()
    local client = world:addClient("Solo", { spells = H.ALLIANCE_MAGE_SPELLS })
    T.settle(world)
    local ui = H.openWindow(client)
    ui:SelectTab("offerRides")

    for index = 1, 14 do
        injectRequest(client.env.MuberXDB, "Customer " .. index, "SW", 5)
    end
    ui:Refresh()
    T.eq(ui.requestSectionHeaders[1].text, "Pending (14)", "the Pending header counts all fourteen")
    T.eq(#ui.requestRows, 14, "every pending request gets a row")
    for index, row in ipairs(ui.requestRows) do
        T.ok(row.shown, "row " .. index .. " shows")
        T.ok(row.accept.shown and row.decline.shown, "row " .. index .. " keeps its answer buttons")
        T.ok(not row.label.text:find("more", 1, true), "no '+N more' line exists")
    end

    -- Declining two shrinks the list back to twelve: the rows stay real.
    client.env.MuberXDB.incoming[13].status = "Declined"
    client.env.MuberXDB.incoming[14].status = "Declined"
    ui:Refresh()
    T.eq(ui.requestSectionHeaders[1].text, "Pending (12)", "the Pending header recounts the twelve")
    T.ok(ui.requestRows[12].accept.shown, "the twelfth row shows Accept again")
    T.ok(not ui.requestRows[13].shown, "the spare thirteenth row hides")
    T.clean(world)
end)

T.test("the request row mage name whispers on left click and opens a Whisper menu on right click", function()
    -- The name is the only whisper hit area on the row: a transparent
    -- button over the mage-name glyphs only, so the destination, price
    -- and the answer buttons keep their own clicks. Left click preps a
    -- whisper straight away; right click opens the same Whisper
    -- context menu the Find driver rows open. The row itself, and the
    -- answer buttons, never whisper.
    local world = T.newWorld()
    local client = world:addClient("Solo", { spells = H.ALLIANCE_MAGE_SPELLS })
    T.settle(world)
    local whispered = nil
    client.env.ChatFrameUtil = { SendTell = function(name) whispered = name end }
    local ui = H.openWindow(client)
    ui:SelectTab("offerRides")

    injectRequest(client.env.MuberXDB, "Test B", "SW", 5)
    ui:Refresh()
    local row = ui.requestRows[1]
    T.ok(row.nameButton, "a pending request row carries a mage-name button")
    T.eq(row.nameButton.clicksRegistered[1], "LeftButtonUp", "the name button registers left clicks")
    T.eq(row.nameButton.clicksRegistered[2], "RightButtonUp", "the name button registers right clicks")
    T.eq(row.nameButton.whisperName, "Test B", "the name button whispers to the rider")
    -- The hit area is invisible: the name still renders as the row
    -- label's plain text, with no button textures of its own.
    T.ok(row.label.text:find("Test B", 1, true), "the mage name still reads as row text")
    T.eq(row.nameButton.normalTexture, nil, "the name hit area draws no normal texture")
    T.eq(row.nameButton.highlightTexture, nil, "the name hit area draws no highlight texture")

    -- Left click on the name whispers and opens no menu.
    row.nameButton:RunScript("OnClick", "LeftButton")
    T.eq(whispered, "Test B", "left-clicking the mage name preps a whisper to the rider")
    T.eq(row.nameButton.contextMenuButtons, nil, "left click opens no context menu")

    -- Right click on the name opens the Whisper context menu and does
    -- not whisper until its entry is picked.
    whispered = nil
    row.nameButton:RunScript("OnClick", "RightButton")
    T.eq(whispered, nil, "right click alone does not whisper")
    T.eq(#(client.invites or {}), 0, "right click alone does not invite")
    T.eq(#(row.nameButton.contextMenuButtons or {}), 2, "the context menu carries Whisper and Invite entries")
    T.eq(row.nameButton.contextMenuButtons[1].text, "Whisper", "the first context menu entry reads Whisper")
    T.eq(row.nameButton.contextMenuButtons[2].text, "Invite", "the second context menu entry reads Invite")
    row.nameButton.contextMenuButtons[1].func()
    T.eq(whispered, "Test B", "the Whisper entry targets the rider")
    row.nameButton.contextMenuButtons[2].func()
    T.eq(#(client.invites or {}), 1, "the Invite entry invites once")
    T.eq(client.invites[1], "Test B", "the Invite entry targets the rider by display name")

    -- Clicking the row itself (destination, price, empty space) whispers
    -- nothing and opens no menu.
    whispered = nil
    row:RunScript("OnClick", "LeftButton")
    row:RunScript("OnClick", "RightButton")
    T.eq(whispered, nil, "clicking the row outside the mage name does not whisper")
    T.eq(row.contextMenuButtons, nil, "clicking the row outside the mage name opens no menu")

    -- The name button hugs the name glyphs: it starts at the line's
    -- left edge for a pending row and its width is the measured name
    -- width, so it never reaches the destination or price text.
    T.eq(row.nameButton.points[1][2], row.label, "the name button anchors to the line")
    T.eq(row.nameButton.points[1][4], 0, "a pending row's name starts at the line's left edge")
    row.nameMeasure:SetText("Test B")
    T.eq(row.nameButton.width, math.ceil(row.nameMeasure:GetStringWidth()),
        "the name button is exactly the measured name width")

    -- Accepted rows keep the hit area on the name, at the line's
    -- left edge like pending rows (no prefix anymore).
    client.env.MuberXDB.incoming[1].status = "Accepted"
    ui:Refresh()
    row = ui.requestRows[1]
    T.eq(row.nameButton.points[1][4], 0, "an accepted row's name starts at the line's left edge")
    whispered = nil
    row.nameButton:RunScript("OnClick", "LeftButton")
    T.eq(whispered, "Test B", "left-clicking an accepted row's mage name whispers to the rider")
    T.clean(world)
end)

