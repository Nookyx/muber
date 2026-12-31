-- W-08: ordinary channel events must not bypass the auto-join switch.

local T = ...

T.test("W-08: OnChannelEvent respects autoJoin off, joins when on", function()
    local world = T.newWorld()
    local client = world:addClient("Solo", { db = { settings = { autoJoin = false } } })
    T.settle(world)
    client:fire("CHANNEL_UI_UPDATE")
    T.ok(not client.env.MuberX.Mesh.Channel.OnNetwork(), "no automatic join while autoJoin is off")
    client.env.MuberXDB.settings.autoJoin = true
    client:fire("CHANNEL_UI_UPDATE")
    T.ok(client.env.MuberX.Mesh.Channel.OnNetwork(), "channel event joins when autoJoin is on")
    T.clean(world)
end)
