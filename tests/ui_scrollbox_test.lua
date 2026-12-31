-- ScrollBox migration: the three lists run on WowScrollBox +
-- MinimalScrollBar. The scroll model is percentage based: the wheel
-- pans by the pan extent, FullUpdate retains the scroll position while
-- clamping it to the new range, and the managed visibility behavior
-- hides the bar when the content fits.

local T, H = ...

local function manyNames(count)
    local list = {}
    for index = 1, count do list[#list + 1] = { name = "Mage" .. index, prices = { SW = 5 } } end
    return list
end

local function wheelToEnd(scroll)
    local guard = 0
    while scroll:GetScrollPercentage() < 1 and guard < 200 do
        scroll:RunScript("OnMouseWheel", -1)
        guard = guard + 1
    end
end

T.test("scrollbox: Find bar hides when empty, shows on overflow, wheel reaches the end", function()
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)
    local ui = H.openWindow(client)

    T.ok(ui.driverScrollBar, "the driver list has a MinimalScrollBar")
    T.eq(ui.driverScrollBar.width, 8, "the MinimalScrollBar is 8px wide")
    T.eq(ui.driverScrollBar.points[1][2], ui.driverScroll, "the bar anchors to the scroll box")
    T.eq(ui.driverScrollBar.points[1][3], "TOPRIGHT", "the bar anchors to the scroll box right edge")
    T.ok(not ui.driverScrollBar:IsShown(), "the bar hides while the list is empty")
    T.eq(ui.driverScroll:GetDerivedScrollRange(), 0, "an empty list has no scroll range")

    H.injectListings(client, manyNames(12))
    ui:Refresh()
    T.eq(ui.driverScroll:GetDerivedScrollRange(), 12 * 30 + 28 - 353, "range is child extent minus viewport")
    T.ok(ui.driverScrollBar:IsShown(), "the bar shows when the list overflows")

    H.injectListings(client, manyNames(50))
    ui:Refresh()
    ui.driverScroll:RunScript("OnMouseWheel", -1)
    T.ok(ui.driverScroll:GetScrollPercentage() > 0, "one notch scrolls down")
    T.ok(ui.driverScroll:GetScrollPercentage() < 1, "one notch does not jump to the end")
    wheelToEnd(ui.driverScroll)
    T.eq(ui.driverScroll:GetScrollPercentage(), 1, "the wheel reaches the end")
    T.eq(ui.driverScroll:GetDerivedScrollOffset(), ui.driverScroll:GetDerivedScrollRange(), "the end offset equals the range")
    ui.driverScroll:RunScript("OnMouseWheel", 1)
    T.ok(ui.driverScroll:GetScrollPercentage() < 1, "wheel up scrolls back")

    -- A refresh with the same content retains the scroll position.
    ui.driverScroll:SetScrollPercentage(0.5)
    ui:Refresh()
    T.eq(ui.driverScroll:GetScrollPercentage(), 0.5, "refresh retains the scroll percentage")
    T.clean(world)
end)

T.test("scrollbox: Favorites bar follows fit and overflow", function()
    local world = T.newWorld()
    local client = world:addClient("Solo", { spells = H.ALLIANCE_MAGE_SPELLS })
    T.settle(world)
    local Services = client.env.MuberX.Services
    for index = 1, 30 do Services.ToggleFavorite("Fav Driver " .. index) end
    local ui = H.openWindow(client)
    ui:SelectTab("favorites")

    T.ok(ui.favScrollBar:IsShown(), "the bar shows for thirty favorites")
    T.eq(ui.favScroll:GetDerivedScrollRange(), 30 * 46 - 573, "range is child extent minus viewport")
    wheelToEnd(ui.favScroll)
    T.eq(ui.favScroll:GetScrollPercentage(), 1, "the wheel reaches the last favorite")

    for index = 30, 1, -1 do Services.ToggleFavorite("Fav Driver " .. index) end
    ui:Refresh()
    T.eq(ui.favScroll:GetScrollPercentage(), 0, "the percentage clamps to zero when the list empties")
    T.eq(ui.favScroll:GetDerivedScrollRange(), 0, "an empty list has no scroll range")
    T.ok(not ui.favScrollBar:IsShown(), "the bar hides again when the list fits")
    T.clean(world)
end)

T.test("scrollbox: requests wheel reaches the end and shrinking clamps the offset", function()
    local world = T.newWorld()
    local client = world:addClient("Solo", { spells = H.ALLIANCE_MAGE_SPELLS })
    T.settle(world)
    local ui = H.openWindow(client)
    ui:SelectTab("offerRides")
    for index = 1, 14 do
        client.env.MuberXDB.incoming[#client.env.MuberXDB.incoming + 1] = {
            rider = "Customer " .. index, portalCode = "SW", price = 5,
            status = "New", created = 0,
        }
    end
    ui:Refresh()

    T.ok(ui.requestScrollBar:IsShown(), "the bar shows for fourteen requests")
    T.eq(ui.requestScroll:GetDerivedScrollRange(), 15 * 28 - 364, "range is child extent minus the 13-row viewport")
    wheelToEnd(ui.requestScroll)
    T.eq(ui.requestScroll:GetScrollPercentage(), 1, "the wheel reaches the last request")

    client.env.MuberXDB.incoming[1].status = "Declined"
    client.env.MuberXDB.incoming[2].status = "Declined"
    ui:Refresh()
    T.eq(ui.requestScroll:GetDerivedScrollRange(), 0, "twelve rows plus the header fill the 13-row viewport")
    T.eq(ui.requestScroll:GetDerivedScrollOffset(), 0, "the offset clamps to zero when the list fits")
    T.clean(world)
end)
