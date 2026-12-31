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
    T.eq(ui.portalStateLabel.points[1][5], -6, "Offer Rides first row")
    T.eq(ui.portalStateLabel.height, 24, "the state row is 24px tall, the button's height")
    T.eq(ui.onlineButton.points[1][1], "LEFT", "the Start offering button chains to the status text")
    T.eq(ui.onlineButton.points[1][2], ui.portalStateLabel, "the button anchors to the status label")
    T.eq(ui.onlineButton.points[1][5], 0, "the button midpoint-centers on the status row")
    T.eq(ui.runeCountLabel.points[1][5], -6, "Offer Rides rune count shares the first row")
    T.eq(ui.favFilterLabel.points[1][5], -12, "Favorites first label row")
    T.eq(ui.favFilterLabel.height, 14, "the Favorites Filters label shares the Request a Ride tab's header height")
    T.eq(ui.favSearchEdit.points[2][5], -6, "Favorites first control row")
    T.eq(ui.statsHeaders.driver.points[1][5], -12, "Statistics first header row")
    T.eq(ui.settingsSectionHeaders.Behavior.points[1][5], -12, "Settings first header row")
    T.clean(world)
end)

T.test("the Start offering button keeps a fixed 8px gap from the visible status text", function()
    local world = T.newWorld()
    local client = world:addClient("Solo", { spells = H.ALLIANCE_MAGE_SPELLS })
    T.settle(world)
    local ui = H.openWindow(client)

    local function expectedX()
        ui.statusMeasure:SetText(ui.statusMeasure.text)
        return 12 + math.ceil(ui.statusMeasure:GetStringWidth()) + 8
    end
    -- Default state: the longest line, the no-learned-portals hint.
    T.eq(ui.onlineButton.points[1][4], expectedX(), "the gap is 8px past the longest status line")
    local longX = ui.onlineButton.points[1][4]
    T.ok(T.rect(ui.onlineButton).right < T.rect(ui.runeIcon).left, "the button stays left of the Rune block at the longest line")

    -- Short state: OFFERING pulls the button in by the text difference.
    client.env.MuberXDB.online = true
    ui:Refresh()
    T.eq(ui.portalStateLabel.text:find("OFFERING", 1, true) and true or false, true, "the status reads OFFERING")
    T.eq(ui.onlineButton.points[1][4], expectedX(), "the gap stays 8px past the short status line")
    T.ok(ui.onlineButton.points[1][4] < longX, "a shorter status line pulls the button left")
    T.clean(world)
end)
