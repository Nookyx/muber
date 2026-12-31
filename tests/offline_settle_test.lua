-- Offline settlement: a Pending request to a driver who has gone
-- expires at once with an explanation, instead of hanging until
-- the 300s RequestTTL. Only the not-found line is proof the
-- request was not delivered, so only it settles: X and G drop the
-- listing but leave the request alone, because the driver can
-- still accept an existing booking (a rune pause, a deliberate
-- stop and a disconnect all withdraw the listing without ending
-- the booking). A SILENT probe timeout leaves a live request alone
-- too.

local T, H = ...

local function textsContaining(world, needle)
    local found = {}
    for _, text in ipairs(world:visibleTexts()) do
        if text:find(needle, 1, true) then found[#found + 1] = text end
    end
    return found
end

local function injectMage(client, name, prices)
    H.injectListings(client, { { name = name, prices = prices or { SW = 1 } } })
end

T.test("an X offline beacon drops the listing but leaves a Pending request alone", function()
    local world = T.newWorld()
    local driver = world:addClient("A", { spells = H.ALLIANCE_MAGE_SPELLS })
    local rider = world:addClient("B")
    T.settle(world)
    T.ok(driver.env.MuberX.Services.SetOnline(true), "driver starts offering")
    T.settle(world)
    T.ok(rider.env.MuberX.State.listings.testa, "rider sees the listing")
    T.ok(rider.env.MuberX.Services.RequestPortal("Test A", "SW"), "rider requests a portal")
    T.eq(rider.env.MuberXDB.outgoing[1].status, "Pending", "request is Pending")
    T.settle(world)
    driver.env.MuberX.Services.SetOnline(false)
    T.settle(world)
    T.eq(rider.env.MuberX.State.listings.testa, nil, "the X beacon drops the listing")
    T.eq(rider.env.MuberXDB.outgoing[1].status, "Pending", "the X beacon does not settle the Pending request")
    T.clean(world)
end)

T.test("a G goodbye drops the listing but leaves a Pending request alone", function()
    local world = T.newWorld()
    local rider = world:addClient("Rider", { faction = "Alliance" })
    T.settle(world)
    injectMage(rider, "Test Mage")
    T.ok(rider.env.MuberX.Services.RequestPortal("Test Mage", "SW"), "rider requests a portal")
    T.eq(rider.env.MuberXDB.outgoing[1].status, "Pending", "request is Pending")
    rider.env.MuberX.Mesh.Presence.ReceiveGoodbye("Test Mage", { "G", "1", "A" })
    T.eq(rider.env.MuberX.State.listings[rider.env.MuberX.Util.NameKey("Test Mage")], nil, "the goodbye drops the listing")
    T.eq(rider.env.MuberXDB.outgoing[1].status, "Pending", "the goodbye does not settle the Pending request")
    T.clean(world)
end)

T.test("a SILENT probe timeout does not settle a Pending request", function()
    local world = T.newWorld()
    local rider = world:addClient("Rider", { faction = "Alliance" })
    T.settle(world)
    injectMage(rider, "Test Mage")
    T.ok(rider.env.MuberX.Services.RequestPortal("Test Mage", "SW"), "rider requests a portal")
    T.eq(rider.env.MuberXDB.outgoing[1].status, "Pending", "request is Pending")
    rider.env.MuberX.Mesh.Discovery.MarkOffline("Test Mage", "SILENT")
    T.eq(rider.env.MuberXDB.outgoing[1].status, "Pending", "silence alone is not proof the driver is gone")
    T.clean(world)
end)

T.test("a duplicate Pending request to the same driver and portal is refused", function()
    local world = T.newWorld()
    local rider = world:addClient("Rider", { faction = "Alliance" })
    T.settle(world)
    injectMage(rider, "Test Mage", { SW = 1, IF = 2 })
    T.ok(rider.env.MuberX.Services.RequestPortal("Test Mage", "SW"), "first request sends")
    T.eq(rider.env.MuberX.Services.RequestPortal("Test Mage", "SW"), false, "a second Pending request is refused")
    T.eq(#rider.env.MuberXDB.outgoing, 1, "only one record exists")
    T.ok(#textsContaining(world, "already have a pending request") > 0, "a chat line explains the refusal")
    T.ok(rider.env.MuberX.Services.RequestPortal("Test Mage", "IF"), "a different portal still sends")
    for _, request in ipairs(rider.env.MuberXDB.outgoing) do
        if request.portalCode == "SW" then request.status = "Declined" end
    end
    T.ok(rider.env.MuberX.Services.RequestPortal("Test Mage", "SW"), "a settled request does not block a new one")
    T.clean(world)
end)
