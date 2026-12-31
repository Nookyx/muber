-- Bootstrap seed/helper loading: loaded reports only a completed
-- scan, and a client without a faction early-returns unloaded.

local T = ...

T.test("Bootstrap.Initialize reports loaded after scanning the lists", function()
    local world = T.newWorld()
    local client = world:addClient("Solo", { faction = "Horde" })
    T.settle(world)
    T.eq(client.env.MuberX.Mesh.Bootstrap.Initialize(), 0, "no seeds are configured yet")
    local info = client.env.MuberX.Mesh.Bootstrap.Info()
    T.eq(info.loaded, true, "loaded after a completed scan")
    T.eq(info.faction, "Horde", "the scanned faction is recorded")
    T.clean(world)
end)

T.test("Bootstrap.Initialize leaves loaded false without a faction", function()
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)
    client.env.UnitFactionGroup = nil -- the faction is unavailable
    T.eq(client.env.MuberX.Mesh.Bootstrap.Initialize(), 0, "no faction means no scan")
    T.eq(client.env.MuberX.Mesh.Bootstrap.Info().loaded, false, "the early return is not a completed scan")
    T.clean(world)
end)
