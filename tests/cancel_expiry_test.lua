-- Cancel and expiry: the rider cancel of a pending request, the driver
-- cancel of an accepted ride, stale-cancel rejection, and session TTL
-- expiry of unanswered requests. Everything runs through the module
-- boundary in two-client worlds.
local T, H = ...

local function setupBooking(world)
    local mage = world:addClient("A", { spells = H.ALLIANCE_MAGE_SPELLS })
    local customer = world:addClient("B")
    T.settle(world)
    local mageServices = mage.env.Muber.Services
    T.ok(mageServices.SetOnline(true))
    T.settle(world)
    local customerServices = customer.env.Muber.Services
    T.ok(customerServices.RequestPortal("Test A", "SW"))
    T.settle(world)
    T.eq(mage.env.MuberDB.incoming[1].status, "New")
    T.eq(customer.env.MuberDB.outgoing[1].status, "Pending")
    return mage, customer, mageServices, customerServices
end

T.test("rider cancels a pending request and the driver side drops it", function()
    local world = T.newWorld()
    local mage, customer, _, customerServices = setupBooking(world)

    T.ok(customerServices.CancelOutgoingRequest("Test A", "SW"))
    T.settle(world)

    T.eq(customer.env.MuberDB.outgoing[1].status, "Cancelled")
    T.eq(mage.env.MuberDB.incoming[1].status, "Cancelled")
    T.eq(#mage.env.Muber.Services.PendingIncoming(), 0, "cancelled request leaves the pending pool")
end)

T.test("driver cancels an accepted ride and the rider side follows", function()
    local world = T.newWorld()
    local mage, customer, mageServices, _ = setupBooking(world)

    T.ok(mageServices.ReplyToRequest(1, true))
    T.settle(world)
    T.eq(customer.env.MuberDB.outgoing[1].status, "Accepted")

    T.ok(mageServices.CancelIncomingRide(1))
    T.settle(world)

    T.eq(mage.env.MuberDB.incoming[1].status, "Cancelled")
    T.eq(customer.env.MuberDB.outgoing[1].status, "Cancelled")
    T.eq(#mage.env.Muber.Services.ActiveIncoming(), 0, "cancelled ride leaves the active list")
end)

T.test("a hard-failed cancel leaves the request pending on both sides", function()
    local world = T.newWorld()
    local mage, customer, _, customerServices = setupBooking(world)

    customer.env.SetSendResultForTests(9)
    T.ok(customerServices.CancelOutgoingRequest("Test A", "SW"), "enqueue accepted the cancel")
    T.settle(world)
    T.eq(customer.env.MuberDB.outgoing[1].status, "Pending", "hard failure does not mark the request cancelled")
    T.eq(mage.env.MuberDB.incoming[1].status, "New")
    customer.env.SetSendResultForTests(0)
end)

T.test("driver cannot cancel a request that is still New", function()
    local world = T.newWorld()
    local mage, _, mageServices, _ = setupBooking(world)

    T.eq(mageServices.CancelIncomingRide(1), false)
    T.settle(world)
    T.eq(mage.env.MuberDB.incoming[1].status, "New")
end)

T.test("a second cancel of a settled booking is refused", function()
    local world = T.newWorld()
    local _, customer, _, customerServices = setupBooking(world)

    T.ok(customerServices.CancelOutgoingRequest("Test A", "SW"))
    T.settle(world)
    T.eq(customer.env.MuberDB.outgoing[1].status, "Cancelled")
    T.eq(customerServices.CancelOutgoingRequest("Test A", "SW"), false)
end)

T.test("cancel for an unknown booking is ignored", function()
    local world = T.newWorld()
    local _, customer, _, customerServices = setupBooking(world)

    T.eq(customerServices.CancelOutgoingRequest("Nobody", "SW"), false)
    T.eq(customerServices.CancelOutgoingRequest("Test A", "IF"), false)
    T.settle(world)
    T.eq(customer.env.MuberDB.outgoing[1].status, "Pending")
end)

T.test("a stale cancel packet from a stranger changes nothing", function()
    local world = T.newWorld()
    local mage, customer, _, _ = setupBooking(world)
    local version = mage.env.Muber.Constants.ProtocolVersion

    mage.env.Muber.Services.HandleBookingMessage("Stranger", { "C", version, "SW" })
    T.eq(mage.env.MuberDB.incoming[1].status, "New")
    T.eq(customer.env.MuberDB.outgoing[1].status, "Pending")
end)

T.test("an unanswered request expires during the session", function()
    local world = T.newWorld()
    local mage, customer, _, _ = setupBooking(world)

    world:advance(299)
    T.eq(mage.env.MuberDB.incoming[1].status, "New")
    T.eq(customer.env.MuberDB.outgoing[1].status, "Pending")

    world:advance(10)
    T.eq(mage.env.MuberDB.incoming[1].status, "Expired")
    T.eq(customer.env.MuberDB.outgoing[1].status, "Expired")
end)

T.test("an accepted ride never expires on the TTL", function()
    local world = T.newWorld()
    local mage, customer, mageServices, _ = setupBooking(world)

    T.ok(mageServices.ReplyToRequest(1, true))
    T.settle(world)
    world:advance(600)
    T.eq(mage.env.MuberDB.incoming[1].status, "Accepted")
    T.eq(customer.env.MuberDB.outgoing[1].status, "Accepted")
end)

T.test("the cancel packet is decoded under the bumped protocol version", function()
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)
    local version = client.env.Muber.Constants.ProtocolVersion

    T.ok(version ~= "1", "protocol version was bumped for the cancel kind")
    local fields = client.env.Muber.Protocol.Unpack("C~" .. version .. "~SW")
    T.ok(fields, "C packet unpacks")
    T.eq(fields[1], "C")
    T.eq(fields[3], "SW")

    -- A cancel under the old version is dropped by the booking handler.
    client.env.MuberDB.incoming = { { customer = "Test B", portalCode = "SW", status = "New" } }
    client.env.Muber.Services.HandleBookingMessage("Test B", { "C", "1", "SW" })
    T.eq(client.env.MuberDB.incoming[1].status, "New")
end)

T.test("the Find cancel button shows only for a pending request to the selected driver", function()
    local world = T.newWorld()
    local client = world:addClient("B")
    T.settle(world)
    H.injectListings(client, { { name = "Mage One", prices = { SW = 5 } } })
    local ui = H.openWindow(client)
    ui.mageRows[1]:RunScript("OnClick")
    T.ok(client.env.Muber.Services.RequestPortal("Mage One", "SW"))
    ui:Refresh()
    T.eq(ui.cancelRequestButton.shown, true, "cancel shows for a pending request")
    ui:Refresh()
    T.ok(client.env.Muber.Services.CancelOutgoingRequest("Mage One", "SW"))
    ui:Refresh()
    T.eq(ui.cancelRequestButton.shown, false, "cancel hides once the request is cancelled")
end)

T.test("accepted rows show Cancel and hide Accept and Decline; pending rows reverse", function()
    local world = T.newWorld()
    local client = world:addClient("A", { spells = H.ALLIANCE_MAGE_SPELLS })
    T.settle(world)
    local ui = H.openWindow(client)
    client.env.MuberDB.incoming = {
        { customer = "Rider One", portalCode = "SW", price = 1, status = "Accepted", created = 0 },
        { customer = "Rider Two", portalCode = "IF", price = 2, status = "New", created = 0 },
    }
    ui:SelectTab("portals")
    T.eq(ui.requestRows[1].cancel.shown, true, "accepted row shows Cancel")
    T.eq(ui.requestRows[1].accept.shown, false, "accepted row hides Accept")
    T.eq(ui.requestRows[1].decline.shown, false, "accepted row hides Decline")
    T.eq(ui.requestRows[2].cancel.shown, false, "pending row hides Cancel")
    T.eq(ui.requestRows[2].accept.shown, true, "pending row shows Accept")
end)
