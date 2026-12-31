-- W-07: shell invariants pinned against Core.Layout tokens.
-- These are golden geometry assertions: a token change that
-- moves the window or the tab strip fails here, not in playtest.

local T = ...

T.test("W-07: window shell geometry matches Layout tokens", function()
    local world = T.newWorld()
    local client = world:addClient("Solo", { class = "MAGE", faction = "Horde" })
    T.settle(world)
    client.env.SlashCmdList.MUBERX("")
    local ui = client.env.MuberX.UI
    local layout = client.env.MuberX.Layout
    T.eq(ui.frame.width, layout.FrameWidth, "window width is the Layout token")
    T.eq(ui.frame.height, layout.FrameHeight, "window height is the Layout token")
    local count = #ui.tabOrder
    local expectedWidth = math.floor((layout.FrameWidth - 2 * layout.ContentLeft - (count - 1) * layout.TabGap) / count)
    for _, id in ipairs(ui.tabOrder) do
        local entry = ui.tabs[id]
        T.eq(entry.button.width, expectedWidth, id .. " tab takes the even share")
        T.eq(entry.button.height, layout.TabHeight, id .. " tab height is the Layout token")
    end
    local last = ui.tabs[ui.tabOrder[count]]
    local expectedRight = layout.ContentLeft + (count - 1) * (expectedWidth + layout.TabGap) + expectedWidth
    T.eq(last.button.points[1][4] + last.button.width, expectedRight,
        "tab strip is left-aligned with even shares and the Layout gap")
    T.clean(world)
end)

T.test("W-07: header dividers keep the 6px gap to the first data row", function()
    local world = T.newWorld()
    local client = world:addClient("Solo", { class = "MAGE", faction = "Horde" })
    T.settle(world)
    client.env.SlashCmdList.MUBERX("")
    local ui = client.env.MuberX.UI
    T.eq((ui.findHeaderDivider.points[1][5] - 1) - ui.driverScroll.points[1][5], client.env.MuberX.Layout.HeaderGap,
        "Find header gap is the Layout token")
    T.clean(world)
end)
