-- Util.FactionCode: the wire faction code shared by beacons, presence and
-- version-check packets (consolidated from five per-module copies).
local T = ...

T.test("Util.FactionCode maps Alliance to A", function()
    local world = T.newWorld()
    local client = world:addClient("Ally")
    T.settle(world)
    T.eq(client.env.MuberX.Util.FactionCode(), "A")
    T.clean(world)
end)

T.test("Util.FactionCode maps Horde to H", function()
    local world = T.newWorld()
    local client = world:addClient("Hordie", { faction = "Horde" })
    T.settle(world)
    T.eq(client.env.MuberX.Util.FactionCode(), "H")
    T.clean(world)
end)

T.test("Util.FactionCode returns an empty code when the faction is unavailable", function()
    local world = T.newWorld()
    local client = world:addClient("NoFaction")
    T.settle(world)
    client.env.UnitFactionGroup = nil
    T.eq(client.env.MuberX.Util.FactionCode(), "")
    T.clean(world)
end)