-- Protocol codec tests: round-trip, sanitizing, and the 250-byte cap.
local T = ...

local function protocol(client)
    return client.env.Muber.Protocol
end

T.test("encode and unpack round-trip", function()
    local world = T.newWorld()
    local client = world:addClient("Alice")
    local P = protocol(client)

    local text, err = P.Encode("D", "A", "0.10.1", "1", "Testrealm", "Stormwind City", "SW:1,IF:1,DN:1")
    T.ok(text, "encode succeeded: " .. tostring(err))
    local fields = P.Unpack(text)
    T.ok(fields, "unpack succeeded")
    T.eq(fields[1], "D")
    T.eq(fields[2], "1") -- Encode prepends the kind and the protocol version
    T.eq(fields[3], "A")
    T.eq(fields[6], "Testrealm")
    T.eq(fields[7], "Stormwind City")
    T.eq(fields[8], "SW:1,IF:1,DN:1")
    T.clean(world)
end)

T.test("pack rejects packets over 250 bytes", function()
    local world = T.newWorld()
    local client = world:addClient("Alice")
    local P = protocol(client)

    -- Header "D~1" is 3 bytes; each extra field adds 1 separator + up to 64
    -- chars, so five full fields (3 + 5*65 = 328) exceed the cap.
    local fields = { "D", "1" }
    for i = 1, 5 do fields[#fields + 1] = string.rep("x", 64) end
    local text, err = P.Pack(fields)
    T.eq(text, nil)
    T.ok(err and err:find("250"), "error mentions the 250-byte limit: " .. tostring(err))

    -- Within the cap (3 + 3*61 = 186) the same shape encodes fine.
    local okText = P.Pack({ "D", "1", string.rep("x", 60), string.rep("y", 60), string.rep("z", 60) })
    T.ok(okText and #okText <= 250, "a packet within the cap encodes")
    T.clean(world)
end)

T.test("unpack rejects malformed packets", function()
    local world = T.newWorld()
    local client = world:addClient("Alice")
    local P = protocol(client)

    T.eq(P.Unpack("D"), nil)             -- fewer than two fields
    T.eq(P.Unpack("d~1~x"), nil)         -- kind must be uppercase A-Z
    T.eq(P.Unpack("DD~1~x"), nil)        -- kind longer than one character
    T.eq(P.Unpack("D~x~y"), nil)         -- version must be numeric
    T.eq(P.Unpack("D~2~x"), nil)         -- future protocol version
    T.eq(P.Unpack(""), nil)
    T.eq(P.Unpack(nil), nil)
    T.clean(world)
end)

T.test("fields are sanitized to printable non-separator text", function()
    local world = T.newWorld()
    local client = world:addClient("Alice")
    local P = protocol(client)

    local text = P.Pack({ "K", "1", "a~b|c\td" })
    T.ok(text, "pack succeeded")
    local fields = P.Unpack(text)
    T.ok(fields, "unpack succeeded")
    T.eq(fields[3], "a b c d") -- ~ and | become spaces, tab collapses, runs merge
    T.clean(world)
end)

T.test("pack requires a kind", function()
    local world = T.newWorld()
    local client = world:addClient("Alice")
    local P = protocol(client)

    local text, err = P.Pack({ 42, "1" })
    T.eq(text, nil)
    T.ok(err, "error returned for a non-string kind")
    T.clean(world)
end)