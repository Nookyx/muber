-- Cancel and expiry: the rider cancel of a pending request, the driver
-- cancel of an accepted ride, stale-cancel rejection, and session TTL
-- expiry of unanswered requests. Everything runs through the module
-- boundary in two-client worlds.
local T, H = ...

local function setupBooking(world)
    local driver = world:addClient("A", { spells = H.ALLIANCE_MAGE_SPELLS })
    local rider = world:addClient("B")
    T.settle(world)
    local driverServices = driver.env.MuberX.Services
    T.ok(driverServices.SetOnline(true))
    T.settle(world)
    local customerServices = rider.env.MuberX.Services
    T.ok(customerServices.RequestPortal("Test A", "SW"))
    T.settle(world)
    T.eq(driver.env.MuberXDB.incoming[1].status, "New")
    T.eq(rider.env.MuberXDB.outgoing[1].status, "Pending")
    return driver, rider, driverServices, customerServices
end

T.test("rider cancels a pending request and the driver side drops it", function()
    local world = T.newWorld()
    local driver, rider, _, customerServices = setupBooking(world)

    T.ok(customerServices.CancelOutgoingRequest("Test A", "SW"))
    T.settle(world)

    T.eq(rider.env.MuberXDB.outgoing[1].status, "Cancelled")
    T.eq(driver.env.MuberXDB.incoming[1].status, "Cancelled")
    T.eq(#driver.env.MuberX.Services.PendingIncoming(), 0, "cancelled request leaves the pending pool")
end)

T.test("driver cancels an accepted ride and the rider side follows", function()
    local world = T.newWorld()
    local driver, rider, driverServices, _ = setupBooking(world)

    T.ok(driverServices.ReplyToRequest(1, true))
    T.settle(world)
    T.eq(rider.env.MuberXDB.outgoing[1].status, "Accepted")

    T.ok(driverServices.CancelIncomingRide(1))
    T.settle(world)

    T.eq(driver.env.MuberXDB.incoming[1].status, "Cancelled")
    T.eq(rider.env.MuberXDB.outgoing[1].status, "Cancelled")
    T.eq(#driver.env.MuberX.Services.ActiveIncoming(), 0, "cancelled ride leaves the active list")
end)

T.test("a hard-failed cancel leaves the request pending on both sides", function()
    local world = T.newWorld()
    local driver, rider, _, customerServices = setupBooking(world)

    rider.env.SetSendResultForTests(9)
    T.ok(customerServices.CancelOutgoingRequest("Test A", "SW"), "enqueue accepted the cancel")
    T.settle(world)
    T.eq(rider.env.MuberXDB.outgoing[1].status, "Pending", "hard failure does not mark the request cancelled")
    T.eq(driver.env.MuberXDB.incoming[1].status, "New")
    rider.env.SetSendResultForTests(0)
end)

T.test("driver cannot cancel a request that is still New", function()
    local world = T.newWorld()
    local driver, _, driverServices, _ = setupBooking(world)

    T.eq(driverServices.CancelIncomingRide(1), false)
    T.settle(world)
    T.eq(driver.env.MuberXDB.incoming[1].status, "New")
end)

T.test("a second cancel of a settled booking is refused", function()
    local world = T.newWorld()
    local _, rider, _, customerServices = setupBooking(world)

    T.ok(customerServices.CancelOutgoingRequest("Test A", "SW"))
    T.settle(world)
    T.eq(rider.env.MuberXDB.outgoing[1].status, "Cancelled")
    T.eq(customerServices.CancelOutgoingRequest("Test A", "SW"), false)
end)

T.test("cancel for an unknown booking is ignored", function()
    local world = T.newWorld()
    local _, rider, _, customerServices = setupBooking(world)

    T.eq(customerServices.CancelOutgoingRequest("Nobody", "SW"), false)
    T.eq(customerServices.CancelOutgoingRequest("Test A", "IF"), false)
    T.settle(world)
    T.eq(rider.env.MuberXDB.outgoing[1].status, "Pending")
end)

T.test("a stale cancel packet from a stranger changes nothing", function()
    local world = T.newWorld()
    local driver, rider, _, _ = setupBooking(world)
    local version = driver.env.MuberX.Constants.ProtocolVersion

    driver.env.MuberX.Services.HandleBookingMessage("Stranger", { "C", version, "SW" })
    T.eq(driver.env.MuberXDB.incoming[1].status, "New")
    T.eq(rider.env.MuberXDB.outgoing[1].status, "Pending")
end)

T.test("an unanswered request expires during the session", function()
    local world = T.newWorld()
    local driver, rider, _, _ = setupBooking(world)

    world:advance(299)
    T.eq(driver.env.MuberXDB.incoming[1].status, "New")
    T.eq(rider.env.MuberXDB.outgoing[1].status, "Pending")

    world:advance(10)
    T.eq(driver.env.MuberXDB.incoming[1].status, "Expired")
    T.eq(rider.env.MuberXDB.outgoing[1].status, "Expired")
end)

T.test("an accepted ride never expires on the TTL", function()
    local world = T.newWorld()
    local driver, rider, driverServices, _ = setupBooking(world)

    T.ok(driverServices.ReplyToRequest(1, true))
    T.settle(world)
    world:advance(600)
    T.eq(driver.env.MuberXDB.incoming[1].status, "Accepted")
    T.eq(rider.env.MuberXDB.outgoing[1].status, "Accepted")
end)

T.test("the cancel packet is decoded under the bumped protocol version", function()
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)
    local version = client.env.MuberX.Constants.ProtocolVersion

    T.ok(version ~= "1", "protocol version was bumped for the cancel kind")
    local fields = client.env.MuberX.Protocol.Unpack("C~" .. version .. "~SW")
    T.ok(fields, "C packet unpacks")
    T.eq(fields[1], "C")
    T.eq(fields[3], "SW")

    -- A cancel under the old version is dropped by the booking handler.
    client.env.MuberXDB.incoming = { { rider = "Test B", portalCode = "SW", status = "New" } }
    client.env.MuberX.Services.HandleBookingMessage("Test B", { "C", "1", "SW" })
    T.eq(client.env.MuberXDB.incoming[1].status, "New")
end)

T.test("the Find cancel button shows only for a pending request", function()
    local world = T.newWorld()
    local client = world:addClient("B")
    T.settle(world)
    H.injectListings(client, { { name = "Mage One", prices = { SW = 5 } } })
    local ui = H.openWindow(client)
    ui.driverRows[1]:RunScript("OnClick")
    T.ok(client.env.MuberX.Services.RequestPortal("Mage One", "SW"))
    ui:Refresh()
    T.eq(ui.cancelRequestButton.shown, true, "cancel shows for a pending request")
    ui:Refresh()
    T.ok(client.env.MuberX.Services.CancelOutgoingRequest("Mage One", "SW"))
    ui:Refresh()
    T.eq(ui.cancelRequestButton.shown, false, "cancel hides once the request is cancelled")
end)

T.test("accepted rows show Cancel and hide Accept and Decline; pending rows reverse", function()
    local world = T.newWorld()
    local client = world:addClient("A", { spells = H.ALLIANCE_MAGE_SPELLS })
    T.settle(world)
    local ui = H.openWindow(client)
    client.env.MuberXDB.incoming = {
        { rider = "Rider One", portalCode = "SW", price = 1, status = "Accepted", created = 0 },
        { rider = "Rider Two", portalCode = "IF", price = 2, status = "New", created = 0 },
    }
    ui:SelectTab("offerRides")
    T.eq(ui.requestRows[1].cancel.shown, true, "accepted row shows Cancel")
    T.eq(ui.requestRows[1].accept.shown, false, "accepted row hides Accept")
    T.eq(ui.requestRows[1].decline.shown, false, "accepted row hides Decline")
    T.eq(ui.requestRows[2].cancel.shown, false, "pending row hides Cancel")
    T.eq(ui.requestRows[2].accept.shown, true, "pending row shows Accept")
end)
