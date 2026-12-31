-- Identity tests for the MuberX brand: prefix, channel, protocol version,
-- slash registration, TOC directives, and the saved-variables clean break.
-- These pin the new identity so a partial rename fails loudly instead of
-- silently splitting the network.
local T = ...

T.test("wire identity constants and transport channel cache", function()
    local world = T.newWorld()
    local client = world:addClient("Alice")
    local NS = client.env.MuberX
    T.eq(NS.Constants.AddonMessagePrefix, "MUBERX")
    T.eq(NS.Constants.NetworkChannel, "MuberXMesh")
    T.eq(NS.Constants.ProtocolVersion, "4")
    T.eq(NS.Modules["Core.Mesh.Transport"].channelName, "MuberXMesh")
    T.clean(world)
end)

T.test("slash registration ships only the new commands", function()
    local world = T.newWorld()
    local client = world:addClient("Alice")
    T.eq(client.env.SLASH_MUBERX1, "/muberx")
    T.eq(client.env.SLASH_MUBERX2, "/mx")
    T.ok(type(client.env.SlashCmdList.MUBERX) == "function", "SlashCmdList.MUBERX is a function")
    T.eq(client.env.SlashCmdList.MUBER, nil, "no legacy SlashCmdList.MUBER handler")
    T.eq(client.env.SLASH_MUBER1, nil, "no legacy SLASH_MUBER1")
    T.eq(client.env.SLASH_MUBER2, nil, "no legacy SLASH_MUBER2")
    T.clean(world)
end)

T.test("TOC carries the MuberX title, category, saved variables and main file", function()
    local fh = assert(io.open(T.rootDir .. "/MuberX.toc", "r"), "MuberX.toc exists")
    local lines = {}
    for line in fh:lines() do lines[#lines + 1] = line end
    fh:close()
    local found = {}
    local lastFile = nil
    for _, line in ipairs(lines) do
        found[line] = true
        local trimmed = line:match("^%s*(.-)%s*$")
        if trimmed ~= "" and not trimmed:match("^#") then lastFile = trimmed end
    end
    T.ok(found["## Title: MuberX - Mage Uber"], "TOC title")
    T.ok(found["## Category: Portal & Travel Services"], "TOC category")
    T.ok(found["## SavedVariablesPerCharacter: MuberXDB"], "TOC saved variables")
    T.eq(lastFile, "MuberX.lua")
    for _, line in ipairs(lines) do
        T.ok(not line:find("Core/Net/", 1, true), "TOC has no Core/Net entry: " .. line)
    end
end)

T.test("protocol version gate accepts 3 and 4, drops 5", function()
    local world = T.newWorld()
    local client = world:addClient("Alice")
    local P = client.env.MuberX.Modules["Core.Protocol"]
    local current = P.Unpack("D~4~Alice~1~Stormwind City~SW:1~note")
    T.ok(current, "version 4 packet unpacks")
    T.eq(current[2], "4")
    local older = P.Unpack("D~3~Alice~1~Stormwind City~SW:1~note")
    T.ok(older, "version 3 packet still unpacks by layout")
    T.eq(older[2], "3")
    T.eq(P.Unpack("D~5~Alice~1~Stormwind City~SW:1~note"), nil, "version 5 packet is dropped")
    T.clean(world)
end)

T.test("saved variables initialize from MuberXDB defaults, ignoring any old MuberDB", function()
    local world = T.newWorld()
    local client = world:addClient("Alice")
    -- An old saved-variables global present at load must never be read
    -- or written: the new build starts from defaults.
    client.env.MuberDB = { defaultPrice = 99, schemaVersion = 99 }
    T.settle(world)
    local db = client.env.MuberXDB
    T.ok(type(db) == "table", "MuberXDB is a table")
    T.eq(db.defaultPrice, 1, "defaults come from MuberXDB, not the old global")
    T.eq(db.schemaVersion, 2)
    T.eq(client.env.MuberDB.defaultPrice, 99, "old MuberDB global is left untouched")
    T.eq(client.env.MuberDB.schemaVersion, 99, "old MuberDB global is left untouched")
    T.clean(world)
end)
