-- Decline reasons: the driver picks a fixed code, the rider sees
-- the mapped reason, and a missing or unknown code defaults safely.
-- Everything runs through the module boundary in two-client worlds.
local T, H = ...

local function setupPending(world)
    local driver = world:addClient("A", { spells = H.ALLIANCE_MAGE_SPELLS })
    local rider = world:addClient("B")
    T.settle(world)
    local driverServices = driver.env.MuberX.Services
    T.ok(driverServices.SetOnline(true))
    T.settle(world)
    T.ok(rider.env.MuberX.Services.RequestPortal("Test A", "SW"))
    T.settle(world)
    T.eq(driver.env.MuberXDB.incoming[1].status, "New")
    return driver, rider, driverServices
end

local function containsPrint(world, clientName, needle)
    for _, text in ipairs(world:visibleTexts(clientName)) do
        if text:find(needle, 1, true) then return true end
    end
    return false
end

T.test("the decline reason list is the fixed code set, Busy first", function()
    local world = T.newWorld()
    local client = world:addClient("A")
    local reasons = client.env.MuberX.Constants.DeclineReasons
    T.eq(#reasons, 5)
    T.eq(reasons[1].code, "Busy")
    T.eq(reasons[2].code, "Wrong zone")
    T.eq(reasons[3].code, "No runes")
    T.eq(reasons[4].code, "Changed mind")
    T.eq(reasons[5].code, "Other")
    T.eq(reasons[5].display, "Driver declined")
    T.clean(world)
end)

T.test("a coded decline reaches the rider with the mapped reason", function()
    local world = T.newWorld()
    local driver, rider, driverServices = setupPending(world)

    T.ok(driverServices.ReplyToRequest(1, false, "Busy"))
    T.settle(world)

    T.eq(driver.env.MuberXDB.incoming[1].status, "Declined")
    T.eq(rider.env.MuberXDB.outgoing[1].status, "Declined")
    T.eq(rider.env.MuberXDB.outgoing[1].response, "Busy")
    T.ok(containsPrint(world, "B", "declined that portal: Busy."), "the rider hears the reason")
    T.ok(containsPrint(world, "A", "Declined Test B's request (Busy)."), "the driver hears the code")
    T.clean(world)
end)

T.test("a decline without a code defaults to Other", function()
    local world = T.newWorld()
    local driver, rider, driverServices = setupPending(world)

    T.ok(driverServices.ReplyToRequest(1, false))
    T.settle(world)

    T.eq(rider.env.MuberXDB.outgoing[1].response, "Other")
    T.ok(containsPrint(world, "B", "Driver declined"), "the rider hears the generic decline")
    T.clean(world)
end)

T.test("an unknown decline code defaults to Other on the wire", function()
    local world = T.newWorld()
    local driver, rider, driverServices = setupPending(world)

    T.ok(driverServices.ReplyToRequest(1, false, "Made up"))
    T.settle(world)

    T.eq(rider.env.MuberXDB.outgoing[1].response, "Other")
    T.ok(containsPrint(world, "B", "Driver declined"), "the rider never sees free text")
    T.clean(world)
end)

T.test("clicking Decline opens a reason menu and picking one declines", function()
    local world = T.newWorld()
    local driver, rider = setupPending(world)

    local ui = H.openWindow(driver)
    ui:SelectTab("offerRides")
    T.ok(ui.requestRows[1].decline.shown, "a pending row shows Decline")
    ui.requestRows[1].decline:RunScript("OnClick")

    local entries = ui.requestRows[1].decline.contextMenuButtons
    T.eq(#entries, 5, "the menu carries one entry per code")
    T.eq(entries[1].text, "Busy")
    T.eq(entries[5].text, "Other")
    T.eq(driver.env.MuberXDB.incoming[1].status, "New", "opening the menu declines nothing")
    entries[2].func()
    T.settle(world)

    T.eq(driver.env.MuberXDB.incoming[1].status, "Declined")
    T.eq(rider.env.MuberXDB.outgoing[1].response, "Wrong zone")
    T.clean(world)
end)

T.test("without MenuUtil the Decline button declines with Other", function()
    local world = T.newWorld()
    local driver, rider = setupPending(world)

    local ui = H.openWindow(driver)
    ui:SelectTab("offerRides")
    driver.env.MenuUtil.CreateContextMenu = nil
    ui.requestRows[1].decline:RunScript("OnClick")
    T.settle(world)

    T.eq(driver.env.MuberXDB.incoming[1].status, "Declined")
    T.eq(rider.env.MuberXDB.outgoing[1].response, "Other")
    T.clean(world)
end)
