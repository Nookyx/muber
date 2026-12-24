-- W-10: incoming requests throttle per sender and keep the
-- advertised price beside the claimed one.

local T = ...

local ALLIANCE_MAGE_SPELLS = { 10059, 11416, 11419 }

T.test("W-10: a burst past three requests from one sender inside the window is dropped", function()
    local world = T.newWorld()
    local mage = world:addClient("A", { spells = ALLIANCE_MAGE_SPELLS })
    local customer = world:addClient("B")
    T.settle(world)
    T.ok(mage.env.Muber.Services.SetOnline(true))
    T.settle(world)
    T.ok(customer.env.Muber.Services.RequestPortal("Test A", "SW"))
    T.settle(world)
    T.eq(#mage.env.MuberDB.incoming, 1, "first request lands")
    T.ok(mage.env.MuberDB.incoming[1].advertisedPrice ~= nil, "advertised price recorded")
    T.ok(customer.env.Muber.Services.RequestPortal("Test A", "IF"))
    T.ok(customer.env.Muber.Services.RequestPortal("Test A", "DN"))
    T.settle(world)
    T.eq(#mage.env.MuberDB.incoming, 3, "three requests in the window land")
    T.ok(customer.env.Muber.Services.RequestPortal("Test A", "SW"))
    T.settle(world)
    T.eq(#mage.env.MuberDB.incoming, 3, "the fourth request inside the window is throttled")
    T.clean(world)
end)
