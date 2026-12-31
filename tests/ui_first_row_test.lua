-- First-row alignment: every tab's first content row starts at the
-- same tab-relative y, so switching tabs does not shift the top of
-- the content by a couple of pixels. Labels and headers sit at -12;
-- 24px controls sit at -6.

local T, H = ...

T.test("every tab's first row starts at the same y", function()
    local world = T.newWorld()
    local client = world:addClient("Solo", { spells = H.ALLIANCE_MAGE_SPELLS })
    T.settle(world)
    local ui = H.openWindow(client)

    T.eq(ui.filterLabel.points[1][5], -12, "Find first label row")
    T.eq(ui.scanButton.points[1][5], -6, "Find first control row")
    -- Offer Rides opens on the requests: the status and rune count
    -- live in the top band, so the tab has no first control row.
    T.ok(ui.portalStateLabel == nil, "Offer Rides carries no state line of its own")
    T.eq(ui.favFilterLabel.points[1][5], -12, "Favorites first label row")
    T.eq(ui.favFilterLabel.height, 14, "the Favorites Filters label shares the Request a Ride tab's header height")
    T.eq(ui.favSearchEdit.points[2][5], -6, "Favorites first control row")
    T.eq(ui.statsHeaders.driver.points[1][5], -12, "Statistics first header row")
    T.eq(ui.settingsSectionHeaders.Behavior.points[1][5], -12, "Settings first header row")
    T.clean(world)
end)

T.test("the Start offering button is the Driver note row footer", function()
    local world = T.newWorld()
    local client = world:addClient("Solo", { spells = H.ALLIANCE_MAGE_SPELLS })
    T.settle(world)
    local ui = H.openWindow(client)

    T.eq(ui.onlineButton.width, 130, "the offering button keeps its 130px width")
    T.eq(ui.onlineButton.height, 24, "the offering button is 24px tall")
    T.eq(ui.onlineButton.points[1][1], "TOPRIGHT", "the button anchors by its right edge")
    T.eq(ui.onlineButton.points[1][2], ui.tabs.offerRides.content, "the button anchors to the tab content")
    T.eq(ui.onlineButton.points[1][4], -12, "the button sits on the right margin")
    T.eq(ui.onlineButton.points[1][5], -563, "the button shares the Driver note row")
    T.eq(ui.onlineButton.points[1][5], ui.noteEdit.points[1][5], "the button tops up with the note box")
    T.ok(T.rect(ui.onlineButton).right <= T.rect(ui.tabs.offerRides.content).right - 12,
        "the button stays inside the content")
    T.ok(T.rect(ui.onlineButton).left > T.rect(ui.noteEdit).right,
        "the button clears the note box")

    -- The bubble carries the state; the button only carries the action.
    T.eq(ui.statusPillText.text, "Connected - Not offering", "the bubble starts not offering")
    client.env.MuberXDB.online = true
    ui:Refresh()
    T.eq(ui.statusPillText.text, "Connected - Offering", "the bubble reads offering")
    T.eq(ui.onlineButton.text, "Stop offering", "the button flips to Stop offering")
    T.clean(world)
end)
