-- My Portals incoming request tests: the titled Requests section,
-- request row geometry, the band below the separator, and overflow
-- collapse. Extracted from ui_portals_test.lua; the helpers are
-- duplicated here on purpose so the files stay independent.

local T = ...

local ALLIANCE_MAGE_SPELLS = { 10059, 11416, 11419 } -- Portal: SW, IF, DN

local function openWindow(client)
    client.env.SlashCmdList.MUBER("")
    return client.env.Muber.UI
end

local function injectRequest(db, customer, portalCode, price)
    db.incoming[#db.incoming + 1] = {
        customer = customer, portalCode = portalCode, price = price or 0,
        status = "New", created = 0,
    }
end

T.test("incoming requests live in their own titled section", function()
    -- The Accept/Decline pair answers inbound
    -- requests under a "Requests (N)" title, N counting the pending ones,
    -- separated from the services column by a hairline.
    local world = T.newWorld()
    local client = world:addClient("Solo", { spells = ALLIANCE_MAGE_SPELLS })
    T.settle(world)
    local ui = openWindow(client)
    ui:SelectTab("portals")

    T.ok(ui.requestsTitle, "the requests section has a stored title")
    T.eq(ui.requestsTitle.text, "Requests (0)", "the title counts pending requests")
    T.ok(ui.requestSeparator and ui.requestSeparator.colorTexture, "a drawn separator marks the section")

    -- With no pending requests every pooled row is hidden.
    for index, row in ipairs(ui.requestRows) do
        T.ok(not row.shown, "request row " .. index .. " hidden with no pending request")
    end

    -- One pending request: the title counts it and the row appears with a
    -- live Accept handler (wired per refresh, never by a stale index).
    injectRequest(client.env.MuberDB, "Test B", "SW", 5)
    ui:Refresh()
    T.eq(ui.requestsTitle.text, "Requests (1)", "the title counts one pending request")
    T.ok(ui.requestRows[1].shown, "the request row appears")
    T.ok(ui.requestRows[1].label.text:find("Test B", 1, true), "the row names the customer")
    T.ok(ui.requestRows[1].label.text:find("|cff3FC7EB", 1, true), "the customer name rides in mage blue")
    -- A Muber Eats-flagged request names the food and water on its row.
    client.env.MuberDB.incoming[#client.env.MuberDB.incoming + 1] = {
        customer = "Test C", portalCode = "IF", price = 0, status = "New", created = 0, muberEats = "FW",
    }
    ui:Refresh()
    T.eq(ui.requestsTitle.text, "Requests (2)", "the title counts both pending requests")
    T.ok(ui.requestRows[2].label.text:find("+ food", 1, true), "the row names the food")
    T.ok(ui.requestRows[2].label.text:find("+ water", 1, true), "the row names the water")
    T.ok(ui.requestRows[2].label.text:find("FREE", 1, true), "unpriced eats render free")
    T.clean(world)
end)

T.test("the request row centres its text and buttons on the 22px row", function()
    -- The label anchors LEFT-to-LEFT: its edge midpoint sits on the row's
    -- vertical centre, so the text centres on the 22px row instead of
    -- hanging at its top, and the 16px Accept/Decline buttons chained to
    -- the label's RIGHT edge midpoint centre exactly on the row inside
    -- the hover highlight.
    local world = T.newWorld()
    local client = world:addClient("Solo", { spells = ALLIANCE_MAGE_SPELLS })
    T.settle(world)
    local ui = openWindow(client)
    ui:SelectTab("portals")

    local row = ui.requestRows[1]
    T.eq(row.height, 22, "the row holder is 22px tall")
    T.eq(row.label.points[1][1], "LEFT", "the label anchors its edge midpoint")
    T.eq(row.label.points[1][2], row, "to the row holder")
    T.eq(row.label.points[1][3], "LEFT", "left edge to left edge")
    T.eq(row.label.points[1][4], 0, "at the row's left edge")
    T.eq(row.label.points[1][5], 0, "on the row's vertical centre")
    T.eq(row.accept.points[1][1], "LEFT", "Accept anchors to the label edge")
    T.eq(row.accept.points[1][2], row.label, "Accept follows the label, not a fixed x")
    T.eq(row.accept.points[1][3], "RIGHT", "Accept sits right of the label text")
    T.eq(row.accept.points[1][4], 12, "Accept sits 12px after the label text")
    T.eq(row.accept.points[1][5], 0, "Accept rides the label's vertical centre")
    T.eq(row.accept.height, 16, "Accept sits inside the 22px row")
    T.eq(row.decline.points[1][2], row.accept, "Decline chains to Accept")
    T.eq(row.decline.height, 16, "Decline sits inside the 22px row")
    T.clean(world)
end)

T.test("Requests fills the band below a full-width separator", function()
    local world = T.newWorld()
    local client = world:addClient("Solo", { spells = ALLIANCE_MAGE_SPELLS })
    T.settle(world)
    local ui = openWindow(client)
    ui:SelectTab("portals")

    -- The separator moved below the note row and spans the content; the
    -- title sits under it; the twelve-row pool starts at -84 with the 28px
    -- pitch and the last row ends well inside the resized content bottom.
    -- opened the note-row-to-separator gap to 6px; the separator,
    -- title and pool rise 8px with the note row's smaller icons (the note
    -- icon's bottom edge now ends 8px higher) so the 6px note-to-separator
    -- gap holds, keeping the 6px separator-to-title and the 22px title-to-row
    -- gaps.
    T.eq(ui.requestSeparator.points[1][4], 12, "the separator spans the content from the left margin")
    T.eq(ui.requestSeparator.points[1][5], -56, "the separator sits 6px below the header band")
    T.eq(ui.requestSeparator.width, 1228, "the separator is full width")
    T.eq(ui.requestsTitle.points[1][4], 12, "the title sits on the left margin")
    T.eq(ui.requestsTitle.points[1][5], -62, "the title sits 6px below the separator")
    T.eq(#ui.requestRows, 12, "the pool carries twelve rows")
    T.eq(ui.requestRows[1].points[1][5], -84, "the first row starts below the title")
    T.eq(ui.requestRows[2].points[1][5], -84 - 28, "the rows keep the 28px pitch")
    T.eq(ui.requestRows[12].points[1][5], -84 - 11 * 28, "the last row stays inside the content bottom")
    T.clean(world)
end)

T.test("overflow requests collapse into a +N more line", function()
    local world = T.newWorld()
    local client = world:addClient("Solo", { spells = ALLIANCE_MAGE_SPELLS })
    T.settle(world)
    local ui = openWindow(client)
    ui:SelectTab("portals")

    -- Twelve pending fit the pool exactly: every row shows, no overflow line.
    for index = 1, 12 do
        injectRequest(client.env.MuberDB, "Customer " .. index, "SW", 5)
    end
    ui:Refresh()
    T.eq(ui.requestsTitle.text, "Requests (12)", "the title counts all twelve")
    for index = 1, 12 do
        T.ok(ui.requestRows[index].shown, "row " .. index .. " shows at twelve pending")
    end
    T.ok(not ui.requestRows[12].label.text:find("more", 1, true), "no overflow line at twelve pending")

    -- Two more: rows 1..11 stay real, slot 12 becomes the "+3 more" line
    -- (N = pending - 11), its answer buttons hidden, title keeps the truth.
    injectRequest(client.env.MuberDB, "Customer 13", "SW", 5)
    injectRequest(client.env.MuberDB, "Customer 14", "SW", 5)
    ui:Refresh()
    T.eq(ui.requestsTitle.text, "Requests (14)", "the title keeps the true count")
    for index = 1, 11 do
        T.ok(ui.requestRows[index].shown, "row " .. index .. " stays a real row")
        T.ok(ui.requestRows[index].accept.shown, "row " .. index .. " keeps its answer buttons")
    end
    T.ok(ui.requestRows[12].shown, "the overflow line shows")
    T.ok(ui.requestRows[12].label.text:find("+3 more", 1, true),
        "the overflow line counts the hidden requests: " .. tostring(ui.requestRows[12].label.text))
    T.ok(not ui.requestRows[12].accept.shown, "the overflow line hides Accept")
    T.ok(not ui.requestRows[12].decline.shown, "the overflow line hides Decline")

    -- Back to twelve pending: the overflow line becomes a real row again, with
    -- its answer buttons restored.
    client.env.MuberDB.incoming[13].status = "Declined"
    client.env.MuberDB.incoming[14].status = "Declined"
    ui:Refresh()
    T.eq(ui.requestsTitle.text, "Requests (12)", "the title recounts the pending twelve")
    T.ok(not ui.requestRows[12].label.text:find("more", 1, true), "the overflow line is gone")
    T.ok(ui.requestRows[12].accept.shown, "the restored row shows Accept again")
    T.clean(world)
end)

