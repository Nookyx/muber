-- W-21: Unpack rejects over-long and short packets; presence
-- only counts an explicit active flag.

local T = ...

T.test("W-21: Unpack rejects packets over 250 bytes instead of truncating them", function()
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)
    local P = client.env.MuberX.Protocol
    local long = "D~1~A~Stormwind City~SW:1~" .. string.rep("x", 260)
    T.eq(P.Unpack(long), nil, "an over-long packet is rejected")
    T.ok(P.Unpack("D~1~A~0.1.0~1~Stormwind City~SW:1"), "a well-formed beacon still unpacks")
    T.clean(world)
end)

T.test("W-21: Unpack rejects a hello missing its active flag", function()
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)
    local P = client.env.MuberX.Protocol
    T.eq(P.Unpack("H~1~A~Stormwind City~MAGE~60"), nil, "a six-field hello is malformed")
    T.ok(P.Unpack("H~1~A~Stormwind City~MAGE~60~1"), "a seven-field hello unpacks")
    T.clean(world)
end)
