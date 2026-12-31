-- Combat-lockdown behaviour: protected actions defer to
-- PLAYER_REGEN_ENABLED instead of firing (and tainting) in combat.
local T, H = ...


local function driverAndRider(world)
    local driver = world:addClient("A", { spells = H.ALLIANCE_MAGE_SPELLS })
    local rider = world:addClient("B")
    T.settle(world)
    T.ok(driver.env.MuberX.Services.SetOnline(true))
    T.settle(world)
    return driver, rider
end

T.test("W-01: accept in combat defers the invite until PLAYER_REGEN_ENABLED", function()
    local world = T.newWorld()
    local driver, rider = driverAndRider(world)
    T.ok(rider.env.MuberX.Services.RequestPortal("Test A", "SW"))
    T.settle(world)

    driver.env.SetInCombatLockdownForTests(true)
    T.ok(driver.env.MuberX.Services.ReplyToRequest(1, true))
    T.settle(world)
    T.eq(#(driver.invites or {}), 0, "no invite fires during combat lockdown")

    driver.env.SetInCombatLockdownForTests(false)
    driver:fire("PLAYER_REGEN_ENABLED")
    T.settle(world)
    T.eq(#(driver.invites or {}), 1, "the deferred invite fires once combat ends")
    T.eq(driver.invites[1], "Test B", "the deferred invite names the requester")
    T.clean(world)
end)

T.test("W-01: accept out of combat still invites immediately", function()
    local world = T.newWorld()
    local driver, rider = driverAndRider(world)
    T.ok(rider.env.MuberX.Services.RequestPortal("Test A", "SW"))
    T.settle(world)
    T.ok(driver.env.MuberX.Services.ReplyToRequest(1, true))
    T.settle(world)
    T.eq(#(driver.invites or {}), 1, "out-of-combat accept invites at once")
    T.clean(world)
end)

T.test("W-02: HideChannel defers in combat and StatusText has no channel side effect", function()
    local world = T.newWorld()
    local client = world:addClient("Solo", { class = "MAGE", faction = "Horde" })
    T.settle(world)
    local transport = client.env.MuberX.Transport
    local channel = client.env.MuberX.Mesh.Channel
    T.ok(channel.CheckChannel(true), "joins MuberXMesh out of combat")
    T.settle(world)
    client.env.SetInCombatLockdownForTests(true)
    local before = #(client.removedChannels or {})
    transport.StatusText()
    channel.CheckChannel(false)
    T.eq(#(client.removedChannels or {}), before, "no Blizzard chat-frame mutation in combat")
    client.env.SetInCombatLockdownForTests(false)
    client:fire("PLAYER_REGEN_ENABLED")
    T.ok(#(client.removedChannels or {}) > before, "deferred HideChannel runs after combat")
    T.clean(world)
end)

T.test("W-03: RequestRefresh coalesces a burst into one refresh", function()
    local world = T.newWorld()
    local client = world:addClient("Solo", { class = "MAGE", faction = "Horde" })
    T.settle(world)
    local ui = client.env.MuberX.UI
    client.env.SlashCmdList.MUBERX("")
    local runs = 0
    local original = ui.RefreshRequestRide
    ui.RefreshRequestRide = function(self) runs = runs + 1 return original(self) end
    ui:RequestRefresh()
    ui:RequestRefresh()
    ui:RequestRefresh()
    T.settle(world)
    T.eq(runs, 1, "three RequestRefresh calls flush once")
    ui.RefreshRequestRide = original
    T.clean(world)
end)

T.test("W-03: Refresh in combat defers the full tab refresh until combat ends", function()
    local world = T.newWorld()
    local client = world:addClient("Solo", { class = "MAGE", faction = "Horde" })
    T.settle(world)
    local ui = client.env.MuberX.UI
    client.env.SlashCmdList.MUBERX("")
    local runs = 0
    local original = ui.RefreshRequestRide
    ui.RefreshRequestRide = function(self) runs = runs + 1 return original(self) end
    client.env.SetInCombatLockdownForTests(true)
    ui:Refresh()
    T.eq(runs, 0, "no tab refresh runs during combat lockdown")
    client.env.SetInCombatLockdownForTests(false)
    client:fire("PLAYER_REGEN_ENABLED")
    T.ok(runs >= 1, "the deferred refresh runs after combat")
    ui.RefreshRequestRide = original
    T.clean(world)
end)

T.test("W-01: repeated AfterCombat requests for one key collapse into one run", function()
    local world = T.newWorld()
    local client = world:addClient("Solo", { class = "MAGE", faction = "Horde" })
    T.settle(world)
    local runs = 0
    local util = client.env.MuberX.Util
    client.env.SetInCombatLockdownForTests(true)
    util.AfterCombat("invite:testb", function() runs = runs + 1 end)
    util.AfterCombat("invite:testb", function() runs = runs + 1 end)
    client.env.SetInCombatLockdownForTests(false)
    client:fire("PLAYER_REGEN_ENABLED")
    T.eq(runs, 1, "duplicate keys run once")
    T.clean(world)
end)

T.test("packet handlers coalesce through RequestRefresh instead of refreshing per packet", function()
    local world = T.newWorld()
    local client = world:addClient("Solo", { class = "MAGE", faction = "Horde" })
    T.settle(world)
    local ui = client.env.MuberX.UI
    client.env.SlashCmdList.MUBERX("")
    local runs = 0
    local original = ui.RefreshRequestRide
    ui.RefreshRequestRide = function(self) runs = runs + 1 return original(self) end
    local presence = client.env.MuberX.Mesh.Presence
    for _, sender in ipairs({ "Peer One", "Peer Two", "Peer Three" }) do
        T.ok(presence.Receive(sender, { "H", "1", "H", "", "", "", "1" }, "CHANNEL"))
    end
    T.eq(runs, 0, "no synchronous tab refresh on packet receipt")
    T.settle(world)
    T.eq(runs, 1, "the packet burst flushes once through RequestRefresh")
    ui.RefreshRequestRide = original
    T.clean(world)
end)
