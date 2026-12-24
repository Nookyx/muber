-- Combat-lockdown behaviour: protected actions defer to
-- PLAYER_REGEN_ENABLED instead of firing (and tainting) in combat.
local T = ...

local ALLIANCE_MAGE_SPELLS = { 10059, 11416, 11419 }

local function mageAndCustomer(world)
    local mage = world:addClient("A", { spells = ALLIANCE_MAGE_SPELLS })
    local customer = world:addClient("B")
    T.settle(world)
    T.ok(mage.env.Muber.Services.SetOnline(true))
    T.settle(world)
    return mage, customer
end

T.test("W-01: accept in combat defers the invite until PLAYER_REGEN_ENABLED", function()
    local world = T.newWorld()
    local mage, customer = mageAndCustomer(world)
    T.ok(customer.env.Muber.Services.RequestPortal("Test A", "SW"))
    T.settle(world)

    mage.env.SetInCombatLockdownForTests(true)
    T.ok(mage.env.Muber.Services.ReplyToRequest(1, true))
    T.settle(world)
    T.eq(#(mage.invites or {}), 0, "no invite fires during combat lockdown")

    mage.env.SetInCombatLockdownForTests(false)
    mage:fire("PLAYER_REGEN_ENABLED")
    T.settle(world)
    T.eq(#(mage.invites or {}), 1, "the deferred invite fires once combat ends")
    T.eq(mage.invites[1], "Test B", "the deferred invite names the requester")
    T.clean(world)
end)

T.test("W-01: accept out of combat still invites immediately", function()
    local world = T.newWorld()
    local mage, customer = mageAndCustomer(world)
    T.ok(customer.env.Muber.Services.RequestPortal("Test A", "SW"))
    T.settle(world)
    T.ok(mage.env.Muber.Services.ReplyToRequest(1, true))
    T.settle(world)
    T.eq(#(mage.invites or {}), 1, "out-of-combat accept invites at once")
    T.clean(world)
end)

T.test("W-02: HideChannel defers in combat and StatusText has no channel side effect", function()
    local world = T.newWorld()
    local client = world:addClient("Solo", { class = "MAGE", faction = "Horde" })
    T.settle(world)
    local transport = client.env.Muber.Transport
    T.ok(transport.CheckChannel(true), "joins MuberNet out of combat")
    T.settle(world)
    client.env.SetInCombatLockdownForTests(true)
    local before = #(client.removedChannels or {})
    transport.StatusText()
    transport.CheckChannel(false)
    T.eq(#(client.removedChannels or {}), before, "no Blizzard chat-frame mutation in combat")
    client.env.SetInCombatLockdownForTests(false)
    client:fire("PLAYER_REGEN_ENABLED")
    T.ok(#(client.removedChannels or {}) > before, "deferred HideChannel runs after combat")
    T.clean(world)
end)

T.test("W-01: repeated AfterCombat requests for one key collapse into one run", function()
    local world = T.newWorld()
    local client = world:addClient("Solo", { class = "MAGE", faction = "Horde" })
    T.settle(world)
    local runs = 0
    local util = client.env.Muber.Util
    client.env.SetInCombatLockdownForTests(true)
    util.AfterCombat("invite:testb", function() runs = runs + 1 end)
    util.AfterCombat("invite:testb", function() runs = runs + 1 end)
    client.env.SetInCombatLockdownForTests(false)
    client:fire("PLAYER_REGEN_ENABLED")
    T.eq(runs, 1, "duplicate keys run once")
    T.clean(world)
end)
