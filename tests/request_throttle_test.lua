-- W-10: incoming requests throttle per sender.

local T, H = ...


T.test("W-10: a burst past three requests from one sender inside the window is dropped", function()
    local world = T.newWorld()
    local driver = world:addClient("A", { spells = H.ALLIANCE_MAGE_SPELLS })
    local rider = world:addClient("B")
    T.settle(world)
    T.ok(driver.env.MuberX.Services.SetOnline(true))
    T.settle(world)
    T.ok(rider.env.MuberX.Services.RequestPortal("Test A", "SW"))
    T.settle(world)
    T.eq(#driver.env.MuberXDB.incoming, 1, "first request lands")
    T.eq(driver.env.MuberXDB.incoming[1].advertisedPrice, nil, "no advertisedPrice stamp on the request")
    T.ok(rider.env.MuberX.Services.RequestPortal("Test A", "IF"))
    T.ok(rider.env.MuberX.Services.RequestPortal("Test A", "DN"))
    T.settle(world)
    T.eq(#driver.env.MuberXDB.incoming, 3, "three requests in the window land")
    -- Clear the rider's outgoing list so the duplicate guard allows the
    -- re-send; only the three Alliance portals exist, and the driver-side
    -- per-sender throttle is what this test exercises.
    rider.env.MuberXDB.outgoing = {}
    T.ok(rider.env.MuberX.Services.RequestPortal("Test A", "SW"))
    T.settle(world)
    T.eq(#driver.env.MuberXDB.incoming, 3, "the fourth request inside the window is throttled")
    T.clean(world)
end)
