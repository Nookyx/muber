-- The Search labels are dropped: the search boxes chain straight
-- from the preceding control, so the whole filter row shifts left
-- by the label's width.

local T, H = ...

T.test("Find search box chains from the last filter button, no Search label", function()
    local world = T.newWorld()
    local client = world:addClient("Solo", { spells = H.ALLIANCE_MAGE_SPELLS })
    T.settle(world)
    local ui = H.openWindow(client)
    T.eq(ui.searchLabel, nil, "Find carries no Search label")
    local last = ui.filterButtons[#ui.filterButtons].button
    T.eq(ui.findSearchEdit.points[1][1], "LEFT", "the search box chains left from the filter buttons")
    T.eq(ui.findSearchEdit.points[1][2], last, "the search box anchors to the last filter button")
    T.eq(ui.findSearchEdit.points[1][4], 14, "the search box sits 14px right of the last filter button")
    T.clean(world)
end)

T.test("Favorites search box chains from the Filters label, no Search label", function()
    local world = T.newWorld()
    local client = world:addClient("Solo", { spells = H.ALLIANCE_MAGE_SPELLS })
    T.settle(world)
    local ui = H.openWindow(client)
    ui:SelectTab("favorites")
    T.eq(ui.favSearchLabel, nil, "Favorites carries no Search label")
    T.eq(ui.favSearchEdit.points[1][1], "LEFT", "the search box chains left from the Filters label")
    T.eq(ui.favSearchEdit.points[1][2], ui.favFilterLabel, "the search box anchors to the Filters label")
    T.eq(ui.favSearchEdit.points[1][4], 14, "the search box sits 14px right of the Filters label")
    T.clean(world)
end)
