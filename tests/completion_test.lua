-- Ride completion and Paid/Unpaid markers: the driver completes an
-- accepted ride, the rider side follows, the rating row offers the
-- completed ride, and paidAt renders as a marker on both sides.
-- Everything runs through the module boundary in two-client worlds.
local T, H = ...

local function setupAccepted(world)
    local driver = world:addClient("A", { spells = H.ALLIANCE_MAGE_SPELLS })
    local rider = world:addClient("B")
    T.settle(world)
    local driverServices = driver.env.Muber.Services
    T.ok(driverServices.SetOnline(true))
    T.settle(world)
    local customerServices = rider.env.Muber.Services
    T.ok(customerServices.RequestPortal("Test A", "SW"))
    T.settle(world)
    T.ok(driverServices.ReplyToRequest(1, true))
    T.settle(world)
    T.eq(driver.env.MuberDB.incoming[1].status, "Accepted")
    T.eq(rider.env.MuberDB.outgoing[1].status, "Accepted")
    return driver, rider, driverServices
end

T.test("driver completes an accepted ride and the rider side follows", function()
    local world = T.newWorld()
    local driver, rider, driverServices = setupAccepted(world)

    T.ok(driverServices.CompleteIncomingRide(1))
    T.settle(world)

    T.eq(driver.env.MuberDB.incoming[1].status, "Completed")
    T.eq(rider.env.MuberDB.outgoing[1].status, "Completed")
    T.eq(#driver.env.Muber.Services.ActiveIncoming(), 0, "completed ride leaves the active list")

    local ui = H.openWindow(rider)
    ui:Refresh()
    T.eq(ui.rateLabel.text, "Rate Test A:", "the completed ride is still rateable")
    T.ok(ui.rateStars[1].shown, "the stars show for the completed ride")
    T.clean(world)
end)

T.test("the Complete button on an accepted row completes the ride", function()
    local world = T.newWorld()
    local driver, rider = setupAccepted(world)

    local ui = H.openWindow(driver)
    ui:SelectTab("offerRides")
    T.ok(ui.requestRows[1].complete.shown, "an accepted row shows Complete")
    T.ok(ui.requestRows[1].cancel.shown, "an accepted row still shows Cancel")
    ui.requestRows[1].complete:RunScript("OnClick")
    T.settle(world)

    T.eq(driver.env.MuberDB.incoming[1].status, "Completed")
    T.eq(rider.env.MuberDB.outgoing[1].status, "Completed")
    T.clean(world)
end)

T.test("a free ride completes without any money event", function()
    local world = T.newWorld()
    local driver = world:addClient("A", { spells = H.ALLIANCE_MAGE_SPELLS })
    local rider = world:addClient("B")
    T.settle(world)
    driver.env.MuberDB.defaultPrice = 0
    local driverServices = driver.env.Muber.Services
    T.ok(driverServices.SetOnline(true))
    T.settle(world)
    T.ok(rider.env.Muber.Services.RequestPortal("Test A", "SW"))
    T.settle(world)
    T.ok(driverServices.ReplyToRequest(1, true))
    T.settle(world)
    T.eq(driver.env.MuberDB.incoming[1].price, 0, "the setup ride is free")
    T.ok(driverServices.CompleteIncomingRide(1))
    T.settle(world)

    T.eq(driver.env.MuberDB.incoming[1].status, "Completed")
    T.eq(rider.env.MuberDB.outgoing[1].status, "Completed")
    T.eq(driver.env.MuberDB.incoming[1].paidAt, nil, "no payment was recorded")
    T.clean(world)
end)

T.test("completing a record that is not Accepted is refused", function()
    local world = T.newWorld()
    local driver = world:addClient("A", { spells = H.ALLIANCE_MAGE_SPELLS })
    local rider = world:addClient("B")
    T.settle(world)
    local driverServices = driver.env.Muber.Services
    T.ok(driverServices.SetOnline(true))
    T.settle(world)
    T.ok(rider.env.Muber.Services.RequestPortal("Test A", "SW"))
    T.settle(world)
    T.eq(driver.env.MuberDB.incoming[1].status, "New")

    T.eq(driverServices.CompleteIncomingRide(1), false)
    T.settle(world)
    T.eq(driver.env.MuberDB.incoming[1].status, "New")
    T.clean(world)
end)

T.test("a second completion of a settled booking is refused", function()
    local world = T.newWorld()
    local _, _, driverServices = setupAccepted(world)

    T.ok(driverServices.CompleteIncomingRide(1))
    T.settle(world)
    T.eq(driverServices.CompleteIncomingRide(1), false)
    T.clean(world)
end)

T.test("a stale completion packet from a stranger changes nothing", function()
    local world = T.newWorld()
    local _, rider = setupAccepted(world)
    local version = rider.env.Muber.Constants.ProtocolVersion

    rider.env.Muber.Services.HandleBookingMessage("Stranger", { "E", version, "SW" })
    T.eq(rider.env.MuberDB.outgoing[1].status, "Accepted")
    T.clean(world)
end)

T.test("the completion packet decodes under the bumped protocol version", function()
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)
    local version = client.env.Muber.Constants.ProtocolVersion

    T.ok(version ~= "2", "protocol version was bumped for the completion kind")
    local fields = client.env.Muber.Protocol.Unpack("E~" .. version .. "~SW")
    T.ok(fields, "E packet unpacks")
    T.eq(fields[1], "E")
    T.eq(fields[3], "SW")

    client.env.MuberDB.outgoing = { { driver = "Test A", portalCode = "SW", status = "Accepted" } }
    client.env.Muber.Services.HandleBookingMessage("Test A", { "E", "2", "SW" })
    T.eq(client.env.MuberDB.outgoing[1].status, "Accepted", "a completion under the old version is dropped")
    T.clean(world)
end)

T.test("the driver row shows Unpaid until paidAt is set, then Paid", function()
    local world = T.newWorld()
    local client = world:addClient("Solo", { spells = H.ALLIANCE_MAGE_SPELLS })
    T.settle(world)
    local ui = H.openWindow(client)
    client.env.MuberDB.incoming = {
        { rider = "Rider One", portalCode = "SW", price = 5, status = "Accepted", created = 0 },
    }
    ui:SelectTab("offerRides")
    T.ok(ui.requestRows[1].label.text:find("Unpaid", 1, true), "an unpaid accepted row reads Unpaid")

    client.env.MuberDB.incoming[1].paidAt = client.env.Muber.Util.Now()
    ui:Refresh()
    T.ok(ui.requestRows[1].label.text:find("Paid", 1, true), "a paid row reads Paid")
    T.ok(not ui.requestRows[1].label.text:find("Unpaid", 1, true), "a paid row drops Unpaid")
    T.clean(world)
end)

T.test("a free accepted row shows no payment marker", function()
    local world = T.newWorld()
    local client = world:addClient("Solo", { spells = H.ALLIANCE_MAGE_SPELLS })
    T.settle(world)
    local ui = H.openWindow(client)
    client.env.MuberDB.incoming = {
        { rider = "Rider One", portalCode = "SW", price = 0, status = "Accepted", created = 0 },
    }
    ui:SelectTab("offerRides")
    T.ok(not ui.requestRows[1].label.text:find("Unpaid", 1, true), "a free row is not Unpaid")
    T.ok(not ui.requestRows[1].label.text:find("Paid", 1, true), "a free row is not Paid")
    T.clean(world)
end)

T.test("the rider latest-request line shows Unpaid until paidAt is set, then Paid", function()
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)
    local ui = H.openWindow(client)
    client.env.MuberDB.outgoing = {
        { driver = "Mage One", portalCode = "SW", price = 5, status = "Accepted", created = 0 },
    }
    ui:Refresh()
    T.ok(ui.outgoingInfo.text:find("Unpaid", 1, true), "an unpaid accepted ride reads Unpaid")

    client.env.MuberDB.outgoing[1].paidAt = client.env.Muber.Util.Now()
    ui:Refresh()
    T.ok(ui.outgoingInfo.text:find("Paid", 1, true), "a paid ride reads Paid")
    T.ok(not ui.outgoingInfo.text:find("Unpaid", 1, true), "a paid ride drops Unpaid")
    T.clean(world)
end)
