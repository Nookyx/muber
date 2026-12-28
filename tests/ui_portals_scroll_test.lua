-- My Portals Requests band scrolls: every pending and accepted line
-- gets a row, and the scroll frame reaches the last one. There is no
-- "+N more" collapse: the band scrolls like the Find and Favorites lists.

local T, H = ...

local function injectRequest(db, rider, status)
    db.incoming[#db.incoming + 1] = {
        rider = rider, portalCode = "SW", price = 5,
        status = status or "New", created = 0,
    }
end

local function openPortals(world)
    local client = world:addClient("Solo", { spells = H.ALLIANCE_MAGE_SPELLS })
    T.settle(world)
    local ui = H.openWindow(client)
    ui:SelectTab("portals")
    return client, ui
end

T.test("requests scroll: fourteen pending all get rows and the wheel reaches the last", function()
    local world = T.newWorld()
    local client, ui = openPortals(world)
    for index = 1, 14 do injectRequest(client.env.MuberDB, "Customer " .. index) end
    ui:Refresh()

    T.eq(ui.requestSectionHeaders[1].text, "Pending (14)", "the Pending header counts all fourteen")
    T.ok(ui.requestScroll, "the requests band lives in a scroll frame")
    T.ok(ui.requestScroll.mouseWheelEnabled, "wheel dispatch is enabled once at creation")
    T.eq(#ui.requestRows, 14, "rows are created on demand for every pending request")
    for index, row in ipairs(ui.requestRows) do
        T.ok(row.shown, "row " .. index .. " shows")
        T.ok(not row.label.text:find("more", 1, true), "no '+N more' collapse line remains")
    end
    T.eq(ui.requestScrollChild.height, 15 * 28, "scroll child spans the Pending header and every row")
    T.eq(ui.requestScroll:GetVerticalScrollRange(), 15 * 28 - 336, "range is child minus the 12-row viewport")
    T.eq(ui.requestRows[1].points[1][5], -28, "the first row sits below the Pending header")
    T.eq(ui.requestRows[14].points[1][5], -14 * 28, "the fourteenth row keeps the 28px pitch")

    local guard = 0
    while ui.requestScroll:GetVerticalScroll() < ui.requestScroll:GetVerticalScrollRange() and guard < 200 do
        ui.requestScroll:RunScript("OnMouseWheel", -1)
        guard = guard + 1
    end
    T.eq(ui.requestScroll:GetVerticalScroll(), ui.requestScroll:GetVerticalScrollRange(), "wheel reaches the last row")
    ui.requestScroll:RunScript("OnMouseWheel", 1)
    T.ok(ui.requestScroll:GetVerticalScroll() < ui.requestScroll:GetVerticalScrollRange(), "wheel up scrolls back")
    T.clean(world)
end)

T.test("requests scroll: accepted lines count toward the scroll range", function()
    local world = T.newWorld()
    local client, ui = openPortals(world)
    for index = 1, 3 do injectRequest(client.env.MuberDB, "Accepted " .. index, "Accepted") end
    for index = 1, 12 do injectRequest(client.env.MuberDB, "Pending " .. index) end
    ui:Refresh()

    T.eq(ui.requestSectionHeaders[2].text, "Pending (12)", "the Pending header counts the twelve below the Accepted block")
    T.eq(#ui.requestRows, 15, "accepted and pending lines all get rows")
    T.eq(ui.requestSectionHeaders[1].text, "Accepted (3)", "the Accepted header leads the band")
    T.ok(ui.requestRows[1].label.text:find("Accepted 1", 1, true), "accepted lines still come first")
    T.eq(ui.requestScroll:GetVerticalScrollRange(), 17 * 28 - 336, "range covers both headers and all lines")
    T.clean(world)
end)

T.test("requests scroll: shrinking the list clamps the offset and hides spare rows", function()
    local world = T.newWorld()
    local client, ui = openPortals(world)
    for index = 1, 14 do injectRequest(client.env.MuberDB, "Customer " .. index) end
    ui:Refresh()
    ui.requestScroll:SetVerticalScroll(ui.requestScroll:GetVerticalScrollRange())
    T.ok(ui.requestScroll:GetVerticalScroll() > 0, "the list is scrolled down")

    client.env.MuberDB.incoming[1].status = "Declined"
    client.env.MuberDB.incoming[2].status = "Declined"
    ui:Refresh()
    T.eq(ui.requestScroll:GetVerticalScroll(), 28, "offset clamps to the shrunken range")
    T.eq(ui.requestScroll:GetVerticalScrollRange(), 28, "twelve rows plus the Pending header overflow by one pitch")
    T.ok(not ui.requestRows[13].shown, "spare row 13 hides")
    T.clean(world)
end)
