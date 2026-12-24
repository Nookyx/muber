-- W-05: booking state and freshness advance only on an accepted
-- send, never on enqueue.

local T = ...

local ALLIANCE_MAGE_SPELLS = { 10059, 11416, 11419 }

T.test("W-05: a hard-failed accept leaves the request pending", function()
    local world = T.newWorld()
    local mage = world:addClient("A", { spells = ALLIANCE_MAGE_SPELLS })
    local customer = world:addClient("B")
    T.settle(world)
    T.ok(mage.env.Muber.Services.SetOnline(true))
    T.settle(world)
    T.ok(customer.env.Muber.Services.RequestPortal("Test A", "SW"))
    T.settle(world)
    mage.env.SetSendResultForTests(9)
    T.ok(mage.env.Muber.Services.ReplyToRequest(1, true), "enqueue accepted the reply")
    T.settle(world)
    T.eq(mage.env.MuberDB.incoming[1].status, "New", "hard failure does not mark the request accepted")
    T.eq(#(mage.invites or {}), 0, "no invite follows a failed accept")
    T.clean(world)
end)

T.test("W-05: a healthy accept marks the request accepted on delivery", function()
    local world = T.newWorld()
    local mage = world:addClient("A", { spells = ALLIANCE_MAGE_SPELLS })
    local customer = world:addClient("B")
    T.settle(world)
    T.ok(mage.env.Muber.Services.SetOnline(true))
    T.settle(world)
    T.ok(customer.env.Muber.Services.RequestPortal("Test A", "SW"))
    T.settle(world)
    T.ok(mage.env.Muber.Services.ReplyToRequest(1, true))
    T.settle(world)
    T.eq(mage.env.MuberDB.incoming[1].status, "Accepted", "accepted delivery marks the request")
    T.eq(#(mage.invites or {}), 1, "accepted delivery invites")
    T.clean(world)
end)
