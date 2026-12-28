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
    T.eq(ui.portalStateLabel.points[1][5], -12, "Offer Rides first row")
    T.eq(ui.onlineButton.points[1][5], -32, "the Start offering button sits 6px below the state line")
    T.eq(ui.portalStateLabel.height, 14, "the state line shares the first-row header height")
    T.eq(ui.runeCountLabel.points[1][5], -6, "Offer Rides rune count shares the first row")
    T.eq(ui.favFilterLabel.points[1][5], -12, "Favorites first label row")
    T.eq(ui.favFilterLabel.height, 14, "the Favorites Filters label shares the Find tab's header height")
    T.eq(ui.favSearchEdit.points[2][5], -6, "Favorites first control row")
    T.eq(ui.statsHeaders.driver.points[1][5], -12, "Statistics first header row")
    T.eq(ui.settingsSectionHeaders.Network.points[1][5], -12, "Settings first header row")
    T.clean(world)
end)
